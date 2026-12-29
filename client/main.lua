-- ============================================================================
-- RS Car Gun v1.0.0 | client/main.lua
-- Vehicle Cannon Physics, Dynamic Server Vehicle Catalog, Mini Menu Bridge
-- ============================================================================

local menuOpen        = false
local gunArmed        = false
local hasPerm         = not Config.RequireAce
local permChecked     = not Config.RequireAce
local catalogBuilt    = false
local vehicleCatalog  = {} -- { { model, hash, label, classId, category, catLabel, color } }
local categoryIndex   = {} -- categoryId -> list of vehicle entries

-- Active Shooter Configuration (live-tunable via mini menu)
local state = {
    model       = Config.DefaultModel or 'adder',
    label       = 'Adder',
    category    = 'super',
    catLabel    = 'Super',
    launchSpeed = Config.DefaultLaunchSpeed or 95.0,
    cooldownMs  = Config.FireCooldownMs or 220,
    randomColor = Config.DefaultRandomColor ~= false,
    spinShot    = Config.DefaultSpinShot == true,
    explodeHit  = Config.DefaultExplodeHit == true,
    randomMode  = Config.DefaultRandomMode == true,
    randomCat   = 'all',
}

local lastShotAt       = 0
local spawnedVehicles  = {} -- FIFO: { { veh = handle, spawnedAt = ms, explodeArmed = bool } }
local activeExplosionChecks = {}

-- ============================================================================
-- NOTIFY & PERMISSION HELPERS
-- ============================================================================
local function notify(msg)
    BeginTextCommandThefeedPost('STRING')
    AddTextComponentSubstringPlayerName('~b~[RS Car Gun]~s~ ' .. tostring(msg))
    EndTextCommandThefeedPostTicker(false, false)
end

RegisterNetEvent('rs-cargun:client:permResult', function(allowed)
    hasPerm = allowed == true
    permChecked = true
end)

local function ensurePermission()
    if not Config.RequireAce then return true end
    if not permChecked then
        TriggerServerEvent('rs-cargun:server:requestPerm')
        local deadline = GetGameTimer() + 1500
        while not permChecked and GetGameTimer() < deadline do
            Wait(15)
        end
    end
    if not hasPerm then
        notify('~r~Permission denied.~s~ Admin ACE required.')
        return false
    end
    return true
end

-- ============================================================================
-- DYNAMIC VEHICLE CATALOG (Discovers ALL Base, DLC & Custom Add-On Vehicles)
-- ============================================================================
local function formatDisplayName(modelName, hash)
    local gameName = GetDisplayNameFromVehicleModel(hash)
    if gameName and gameName ~= '' and gameName ~= 'CARNOTFOUND' then
        local localized = GetLabelText(gameName)
        if localized and localized ~= 'NULL' and localized ~= '' then
            return localized
        end
        return gameName:sub(1, 1):upper() .. gameName:sub(2):lower()
    end
    return modelName:sub(1, 1):upper() .. modelName:sub(2)
end

local function buildVehicleCatalog()
    if catalogBuilt then return end
    vehicleCatalog = {}
    categoryIndex = {}

    local rawModels = (type(GetAllVehicleModels) == 'function') and GetAllVehicleModels() or {}
    local skipClasses = Config.SkipClasses or {}
    local blacklist = Config.BlacklistModels or {}

    for i = 1, #rawModels do
        local modelName = tostring(rawModels[i]):lower()
        if modelName ~= '' and not blacklist[modelName] then
            local hash = joaat(modelName)
            if IsModelInCdimage(hash) and IsModelAVehicle(hash) then
                local classId = GetVehicleClassFromName(hash)
                if not skipClasses[classId] then
                    local classMeta = (Config.VehicleClasses and Config.VehicleClasses[classId]) or {
                        id = 'other', label = 'Other', color = '#94a3b8'
                    }
                    local entry = {
                        model    = modelName,
                        label    = formatDisplayName(modelName, hash),
                        classId  = classId,
                        category = classMeta.id,
                        catLabel = classMeta.label,
                        color    = classMeta.color,
                    }
                    vehicleCatalog[#vehicleCatalog + 1] = entry
                    categoryIndex[classMeta.id] = categoryIndex[classMeta.id] or {}
                    categoryIndex[classMeta.id][#categoryIndex[classMeta.id] + 1] = entry
                end
            end
        end
    end

    table.sort(vehicleCatalog, function(a, b)
        if a.label == b.label then return a.model < b.model end
        return a.label:lower() < b.label:lower()
    end)

    -- Sync initial selected vehicle metadata if present
    for i = 1, #vehicleCatalog do
        if vehicleCatalog[i].model == state.model then
            state.label    = vehicleCatalog[i].label
            state.category = vehicleCatalog[i].category
            state.catLabel = vehicleCatalog[i].catLabel
            break
        end
    end

    catalogBuilt = true
end

-- ============================================================================
-- MATH & AIM VECTOR (3D Camera Ray Direction — Inspired by Vehicle Cannon 2.0)
-- ============================================================================
local function rotationToDirection(rot)
    local radZ = math.rad(rot.z)
    local radX = math.rad(rot.x)
    local cosX = math.abs(math.cos(radX))
    return vector3(
        -math.sin(radZ) * cosX,
        math.cos(radZ) * cosX,
        math.sin(radX)
    )
end

-- ============================================================================
-- ENTITY POOL & CLEANUP (OneSync-Safe FIFO Cap + Auto-Despawn)
-- ============================================================================
local function deleteVehicleSafe(veh)
    if not veh or veh == 0 or not DoesEntityExist(veh) then return end
    if NetworkGetEntityIsNetworked(veh) and not NetworkHasControlOfEntity(veh) then
        NetworkRequestControlOfEntity(veh)
    end
    SetEntityAsMissionEntity(veh, true, true)
    DeleteVehicle(veh)
    if DoesEntityExist(veh) then
        DeleteEntity(veh)
    end
end

local function pushHudSync()
    SendNUIMessage({
        action      = 'syncState',
        armed       = gunArmed,
        showHud     = Config.ShowMiniHudWhenArmed ~= false,
        state       = state,
        activeCount = #spawnedVehicles,
        maxActive   = Config.MaxActiveVehicles or 18,
    })
end

local function clearAllSpawnedVehicles(silent)
    local cleared = 0
    for i = #spawnedVehicles, 1, -1 do
        local rec = spawnedVehicles[i]
        if rec and rec.veh and DoesEntityExist(rec.veh) then
            deleteVehicleSafe(rec.veh)
            cleared = cleared + 1
        end
        spawnedVehicles[i] = nil
    end
    activeExplosionChecks = {}
    pushHudSync()
    if not silent then
        notify(('Cleared %d launched vehicle(s).'):format(cleared))
    end
    return cleared
end

local function pruneSpawnedList()
    local now = GetGameTimer()
    local ttlMs = (tonumber(Config.AutoCleanupSeconds) or 25) * 1000
    local changed = false
    for i = #spawnedVehicles, 1, -1 do
        local rec = spawnedVehicles[i]
        if not rec or not rec.veh or not DoesEntityExist(rec.veh) then
            table.remove(spawnedVehicles, i)
            changed = true
        elseif ttlMs > 0 and (now - rec.spawnedAt) >= ttlMs then
            deleteVehicleSafe(rec.veh)
            table.remove(spawnedVehicles, i)
            changed = true
        end
    end
    if changed then pushHudSync() end
end

-- ============================================================================
-- CORE VEHICLE CANNON LAUNCHER
-- ============================================================================
local function pickModelToFire()
    if state.randomMode and #vehicleCatalog > 0 then
        local pool = (state.randomCat and state.randomCat ~= 'all' and categoryIndex[state.randomCat] and #categoryIndex[state.randomCat] > 0)
            and categoryIndex[state.randomCat]
            or vehicleCatalog
        local pick = pool[math.random(1, #pool)]
        return pick.model, pick.label
    end
    return state.model, state.label
end

local function launchVehicleFromGun(ped)
    local modelName = pickModelToFire()
    local hash = joaat(modelName)
    if not IsModelInCdimage(hash) or not IsModelAVehicle(hash) then
        return
    end

    if not HasModelLoaded(hash) then
        RequestModel(hash)
        local deadline = GetGameTimer() + 1800
        while not HasModelLoaded(hash) and GetGameTimer() < deadline do
            Wait(0)
        end
        if not HasModelLoaded(hash) then return end
    end

    -- Enforce FIFO entity cap so rapid-firing never floods OneSync
    local maxActive = Config.MaxActiveVehicles or 18
    while #spawnedVehicles >= maxActive do
        local oldest = table.remove(spawnedVehicles, 1)
        if oldest and oldest.veh then
            deleteVehicleSafe(oldest.veh)
        end
    end

    -- Exact 3D aim direction from gameplay camera
    local camRot = GetGameplayCamRot(2)
    local dir    = rotationToDirection(camRot)
    local pedPos = GetEntityCoords(ped)

    -- Measure bounding box with GetModelDimensions so big planes/trucks never spawn on top of the player!
    local minDim, maxDim = GetModelDimensions(hash)
    local halfLen = math.max(1.2, (maxDim.y - minDim.y) * 0.5)
    local halfH   = math.max(0.6, (maxDim.z - minDim.z) * 0.5)
    local spawnDist = halfLen + (Config.SpawnPaddingMeters or 2.6)

    local muzzleBase = GetPedBoneCoords(ped, 57005, 0.0, 0.0, 0.0)
    if #(muzzleBase - pedPos) > 3.0 then
        muzzleBase = vector3(pedPos.x, pedPos.y, pedPos.z + 0.55)
    end

    local spawnPos = vector3(
        muzzleBase.x + dir.x * spawnDist,
        muzzleBase.y + dir.y * spawnDist,
        muzzleBase.z + dir.z * spawnDist + math.min(halfH * 0.35, 1.2)
    )

    -- Heading aligned to aim direction
    local heading = camRot.z
    local networked = Config.NetworkedVehicles ~= false
    local veh = CreateVehicle(hash, spawnPos.x, spawnPos.y, spawnPos.z, heading, networked, false)
    SetModelAsNoLongerNeeded(hash)

    if not veh or veh == 0 or not DoesEntityExist(veh) then return end

    -- Temporary no-collision with shooter so vehicle leaves muzzle cleanly
    SetEntityNoCollisionEntity(veh, ped, false)
    SetEntityNoCollisionEntity(ped, veh, false)
    SetVehicleEngineOn(veh, true, true, false)

    if state.randomColor then
        SetVehicleColours(veh, math.random(0, 159), math.random(0, 159))
    end

    -- Align pitch & yaw in 3D so car shoots nose-first along aim ray
    SetEntityRotation(veh, camRot.x, 0.0, camRot.z, 2, true)
    SetEntityVelocity(veh, dir.x * state.launchSpeed, dir.y * state.launchSpeed, dir.z * state.launchSpeed)

    if state.spinShot then
        ApplyForceToEntity(
            veh, 1,
            0.0, 0.0, 0.0,
            (math.random() - 0.5) * 2.4,
            (math.random() - 0.5) * 2.4,
            (math.random() - 0.5) * 2.4,
            0, true, true, true, false, true
        )
    end

    local now = GetGameTimer()
    local rec = {
        veh          = veh,
        spawnedAt    = now,
        explodeArmed = state.explodeHit == true,
    }
    spawnedVehicles[#spawnedVehicles + 1] = rec

    if state.explodeHit then
        activeExplosionChecks[#activeExplosionChecks + 1] = {
            veh = veh,
            expiresAt = now + 3500,
        }
    end

    -- Re-enable collision with shooter shortly after launch
    SetTimeout(380, function()
        if DoesEntityExist(veh) and DoesEntityExist(ped) then
            SetEntityNoCollisionEntity(veh, ped, true)
            SetEntityNoCollisionEntity(ped, veh, true)
        end
    end)

    pushHudSync()
end

-- ============================================================================
-- SHOOTING MONITOR & EXPLOSION-ON-IMPACT THREADS (0.00ms when disarmed!)
-- ============================================================================
CreateThread(function()
    local lastPrune = 0
    while true do
        local now = GetGameTimer()
        if #spawnedVehicles > 0 and (now - lastPrune) >= 2000 then
            lastPrune = now
            pruneSpawnedList()
        end

        if gunArmed and not menuOpen then
            local ped = PlayerPedId()
            if DoesEntityExist(ped) and not IsEntityDead(ped) and not IsPedInAnyVehicle(ped, false) then
                local weapon = GetSelectedPedWeapon(ped)
                local wGroup = GetWeapontypeGroup(weapon)
                if Config.AllowedWeaponGroups[wGroup] then
                    if IsPedShooting(ped) and (now - lastShotAt) >= (state.cooldownMs or 220) then
                        lastShotAt = now
                        CreateThread(function()
                            launchVehicleFromGun(ped)
                        end)
                    end
                end
            end
            Wait(0)
        else
            Wait(250)
        end
    end
end)

CreateThread(function()
    while true do
        if #activeExplosionChecks > 0 then
            local now = GetGameTimer()
            for i = #activeExplosionChecks, 1, -1 do
                local item = activeExplosionChecks[i]
                if not item.veh or not DoesEntityExist(item.veh) or now >= item.expiresAt then
                    table.remove(activeExplosionChecks, i)
                elseif HasEntityCollidedWithAnything(item.veh) then
                    local c = GetEntityCoords(item.veh)
                    AddExplosion(c.x, c.y, c.z, 2, 1.0, true, false, 0.6)
                    table.remove(activeExplosionChecks, i)
                end
            end
            Wait(35)
        else
            Wait(300)
        end
    end
end)

-- ============================================================================
-- MINI MENU NUI OPEN / CLOSE & STRICT NUI CALLBACKS
-- ============================================================================
local function buildCategoryList()
    local order = { 7, 6, 4, 5, 9, 8, 2, 1, 3, 0, 18, 19, 16, 15, 14, 22, 12, 20, 10, 11, 17, 13 }
    local out = {}
    for _, cid in ipairs(order) do
        local meta = Config.VehicleClasses[cid]
        if meta and categoryIndex[meta.id] and #categoryIndex[meta.id] > 0 then
            out[#out + 1] = {
                id    = meta.id,
                label = meta.label,
                color = meta.color,
                count = #categoryIndex[meta.id],
            }
        end
    end
    return out
end

local function openMenu()
    if not ensurePermission() then return end
    if not catalogBuilt then
        buildVehicleCatalog()
    end
    menuOpen = true
    SetNuiFocus(true, true)
    SendNUIMessage({
        action      = 'open',
        armed       = gunArmed,
        showHud     = Config.ShowMiniHudWhenArmed ~= false,
        state       = state,
        activeCount = #spawnedVehicles,
        maxActive   = Config.MaxActiveVehicles or 18,
        minSpeed    = Config.MinLaunchSpeed or 30.0,
        maxSpeed    = Config.MaxLaunchSpeed or 220.0,
        categories  = buildCategoryList(),
        vehicles    = vehicleCatalog,
    })
end

local function closeMenu()
    if not menuOpen then return end
    menuOpen = false
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
    pushHudSync()
end

RegisterNUICallback('close', function(_, cb)
    closeMenu()
    cb({ ok = true })
end)

RegisterNUICallback('toggleArmed', function(data, cb)
    if not ensurePermission() then cb({ ok = false }) return end
    if type(data) == 'table' and data.armed ~= nil then
        gunArmed = data.armed == true
    else
        gunArmed = not gunArmed
    end
    pushHudSync()
    cb({ ok = true, armed = gunArmed })
end)

RegisterNUICallback('selectVehicle', function(data, cb)
    if not ensurePermission() then cb({ ok = false }) return end
    if type(data) ~= 'table' or type(data.model) ~= 'string' then cb({ ok = false }) return end
    local m = data.model:lower()
    local found = false
    for i = 1, #vehicleCatalog do
        if vehicleCatalog[i].model == m then
            found = true
            state.model    = vehicleCatalog[i].model
            state.label    = vehicleCatalog[i].label
            state.category = vehicleCatalog[i].category
            state.catLabel = vehicleCatalog[i].catLabel
            state.randomMode = false
            break
        end
    end
    if not found then cb({ ok = false }) return end
    -- Auto-arm when user picks a vehicle so they can immediately shoot!
    if not gunArmed then gunArmed = true end
    pushHudSync()
    cb({ ok = true, state = state, armed = gunArmed })
end)

RegisterNUICallback('updateSetting', function(data, cb)
    if not ensurePermission() then cb({ ok = false }) return end
    if type(data) ~= 'table' then cb({ ok = false }) return end
    local k, v = data.key, data.value
    if k == 'launchSpeed' then
        local num = tonumber(v) or state.launchSpeed
        state.launchSpeed = math.max(Config.MinLaunchSpeed or 30.0, math.min(Config.MaxLaunchSpeed or 220.0, num))
    elseif k == 'cooldownMs' then
        local num = tonumber(v) or state.cooldownMs
        state.cooldownMs = math.max(80, math.min(1500, math.floor(num)))
    elseif k == 'randomColor' then
        state.randomColor = v == true
    elseif k == 'spinShot' then
        state.spinShot = v == true
    elseif k == 'explodeHit' then
        state.explodeHit = v == true
    elseif k == 'randomMode' then
        state.randomMode = v == true
        if state.randomMode and not gunArmed then gunArmed = true end
    elseif k == 'randomCat' and type(v) == 'string' then
        state.randomCat = v
    end
    pushHudSync()
    cb({ ok = true, state = state })
end)

RegisterNUICallback('clearVehicles', function(_, cb)
    local cleared = clearAllSpawnedVehicles(false)
    cb({ ok = true, cleared = cleared, activeCount = #spawnedVehicles })
end)

-- ============================================================================
-- COMMANDS, KEYBIND & CLEANUP
-- ============================================================================
RegisterCommand(Config.MenuCommand or 'cargun', function()
    if menuOpen then closeMenu() else openMenu() end
end, false)

if Config.DefaultKey and Config.DefaultKey ~= '' then
    RegisterKeyMapping(Config.MenuCommand or 'cargun', 'Open RS Car Gun Mini Menu', 'keyboard', Config.DefaultKey)
end

RegisterCommand(Config.ToggleCommand or 'carguntoggle', function()
    if not ensurePermission() then return end
    if not catalogBuilt then buildVehicleCatalog() end
    gunArmed = not gunArmed
    pushHudSync()
    notify(gunArmed and ('~g~ARMED~s~ (' .. (state.randomMode and 'RANDOM' or state.label) .. ')') or '~y~DISARMED')
end, false)

RegisterCommand(Config.ClearCommand or 'cargunclear', function()
    clearAllSpawnedVehicles(false)
end, false)

RegisterCommand(Config.ModelCommand or 'cargunmodel', function(_, args)
    if not ensurePermission() then return end
    local m = tostring(args and args[1] or ''):lower()
    if m == '' then
        notify('Usage: /' .. (Config.ModelCommand or 'cargunmodel') .. ' <spawnName>')
        return
    end
    local hash = joaat(m)
    if not IsModelInCdimage(hash) or not IsModelAVehicle(hash) then
        notify('~r~Invalid vehicle model:~s~ ' .. m)
        return
    end
    if not catalogBuilt then buildVehicleCatalog() end
    state.model = m
    state.label = formatDisplayName(m, hash)
    state.randomMode = false
    gunArmed = true
    pushHudSync()
    notify(('Loaded ~g~%s~s~ (%s) — Car Gun ARMED!'):format(state.label, m))
end, false)

AddEventHandler('onResourceStop', function(resName)
    if resName ~= GetCurrentResourceName() then return end
    if menuOpen then
        SetNuiFocus(false, false)
    end
    clearAllSpawnedVehicles(true)
end)
