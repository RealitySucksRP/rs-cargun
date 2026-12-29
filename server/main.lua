-- ============================================================================
-- RS Car Gun v1.0.0 | server/main.lua
-- Optional ACE permission validation (server-authoritative when enabled)
-- ============================================================================

local function hasPermission(src)
    if not Config.RequireAce then return true end
    if src == 0 then return true end
    for _, ace in ipairs(Config.AdminAces or {}) do
        if IsPlayerAceAllowed(src, ace) then
            return true
        end
    end
    return false
end

RegisterNetEvent('rs-cargun:server:requestPerm', function()
    local src = source
    TriggerClientEvent('rs-cargun:client:permResult', src, hasPermission(src))
end)
