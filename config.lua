-- ============================================================================
-- RS Car Gun v1.0.0 | config.lua
-- RealitySucksRP — Standalone (Works on Qbox, QBCore, ESX, or Standalone)
-- ============================================================================
Config = {}

-- Commands & Keybind
Config.MenuCommand   = 'cargun'        -- Opens the searchable mini vehicle picker UI
Config.ToggleCommand = 'carguntoggle'  -- Quick-toggle Car Gun armed ON/OFF
Config.ClearCommand  = 'cargunclear'   -- Deletes all vehicles spawned by your Car Gun
Config.ModelCommand  = 'cargunmodel'   -- /cargunmodel <spawnName> (e.g. /cargunmodel adder)
Config.DefaultKey    = 'F9'            -- Default RegisterKeyMapping bind for /cargun

-- Permissions (enabled by default; disable only on trusted private servers)
Config.RequireAce = true
Config.AdminAces  = {
    'command.cargun',
    'rs.cargun.admin',
}

-- Default Firing Physics & Safety Limits
Config.DefaultModel        = 'adder'   -- Initial vehicle loaded in the chamber
Config.DefaultLaunchSpeed  = 95.0      -- Launch speed in m/s (adjustable in mini menu: 30..220)
Config.MinLaunchSpeed      = 30.0
Config.MaxLaunchSpeed      = 220.0
Config.FireCooldownMs      = 220       -- Min ms between vehicle shots (prevents instant entity flood)
Config.SpawnPaddingMeters  = 2.6       -- Extra clearance ahead of vehicle's measured bounding box
Config.NetworkedVehicles   = true      -- true = synced to all players (OneSync); false = local-only
Config.MaxActiveVehicles   = 18        -- Max live cars per shooter (FIFO deletes oldest automatically)
Config.AutoCleanupSeconds  = 25        -- Auto-delete shot cars after N seconds (0 = manual/FIFO only)
Config.DefaultRandomColor  = true      -- Randomize primary/secondary paint on each shot
Config.DefaultSpinShot     = false     -- Adds chaotic barrel-roll/yaw torque on launch
Config.DefaultExplodeHit   = false     -- Detonates launched vehicle on first hard collision
Config.DefaultRandomMode   = false     -- Shoots a random vehicle from active category per bullet
Config.ShowMiniHudWhenArmed = true     -- Shows compact corner ammo indicator when armed & menu closed

-- Official GTA V Engine Vehicle Classes (0..22 from GetVehicleClassFromName)
Config.VehicleClasses = {
    [0]  = { id = 'compacts',       label = 'Compacts',       color = '#38bdf8' },
    [1]  = { id = 'sedans',         label = 'Sedans',         color = '#60a5fa' },
    [2]  = { id = 'suvs',           label = 'SUVs',           color = '#818cf8' },
    [3]  = { id = 'coupes',         label = 'Coupes',         color = '#a78bfa' },
    [4]  = { id = 'muscle',         label = 'Muscle',         color = '#f97316' },
    [5]  = { id = 'sportsclassics', label = 'Classics',       color = '#fbbf24' },
    [6]  = { id = 'sports',         label = 'Sports',         color = '#34d399' },
    [7]  = { id = 'super',          label = 'Super',          color = '#f43f5e' },
    [8]  = { id = 'motorcycles',    label = 'Bikes',          color = '#2dd4bf' },
    [9]  = { id = 'offroad',        label = 'Off-Road',       color = '#a3e635' },
    [10] = { id = 'industrial',     label = 'Industrial',     color = '#f59e0b' },
    [11] = { id = 'utility',        label = 'Utility',        color = '#94a3b8' },
    [12] = { id = 'vans',           label = 'Vans',           color = '#38bdf8' },
    [13] = { id = 'cycles',         label = 'Cycles',         color = '#22c55e' },
    [14] = { id = 'boats',          label = 'Boats',          color = '#0ea5e9' },
    [15] = { id = 'helicopters',    label = 'Helis',          color = '#c084fc' },
    [16] = { id = 'planes',         label = 'Planes',         color = '#fb7185' },
    [17] = { id = 'service',        label = 'Service',        color = '#cbd5e1' },
    [18] = { id = 'emergency',      label = 'Emergency',      color = '#ef4444' },
    [19] = { id = 'military',       label = 'Military',       color = '#84cc16' },
    [20] = { id = 'commercial',     label = 'Commercial',     color = '#fb923c' },
    [21] = { id = 'trains',         label = 'Trains',         color = '#64748b' },
    [22] = { id = 'openwheel',      label = 'Open Wheel',     color = '#ec4899' },
}

-- Skip classes that cannot be spawned normally via CreateVehicle (21 = trains)
Config.SkipClasses = {
    [21] = true,
}

-- Specific broken/trailer/freight models to exclude from the picker
Config.BlacklistModels = {
    freight = true,
    freightcar = true,
    freightcar2 = true,
    freightcont1 = true,
    freightcont2 = true,
    freightgrain = true,
    metrotrain = true,
    tankercar = true,
    cablecar = true,
}

-- Weapon groups allowed to shoot cars (excludes melee, unarmed, thrown)
Config.AllowedWeaponGroups = {
    [416676503]   = true, -- GROUP_PISTOL
    [3337201093]  = true, -- GROUP_SMG
    [860033945]   = true, -- GROUP_SHOTGUN
    [970310034]   = true, -- GROUP_RIFLE
    [1159398588]  = true, -- GROUP_MG
    [3082541095]  = true, -- GROUP_SNIPER
    [2725924767]  = true, -- GROUP_HEAVY
    [690389602]   = true, -- GROUP_STUNGUN
}
