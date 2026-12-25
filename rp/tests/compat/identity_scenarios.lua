-- tests/compat/identity_scenarios.lua: rp_identity's real server script, offline.
--
-- String globals from the runner: ROOT_DIR.

local SCRIPT = ROOT_DIR .. "/rp_identity/server/main.lua"
local PLAYER = 7

local ROW = {
    id = 12, identifier = "id-vale", first_name = "Robin", last_name = "Vale",
    birth = "2050-04-12", sex = "x", origin = "night_city",
}

-- The CREATE TABLE answers after `createDelay` seconds; a citizen lookup before that is the
-- "table doesn't exist" error the wait in storeLoad is there to avoid.
local function boot(createDelay)
    local created, early = false, 0
    H.sql = function(sql)
        if sql:find("CREATE TABLE", 1, true) then
            created = true
            return true
        end
        if sql:find("^SELECT id, identifier") then
            if not created then early = early + 1 end
            return ROW
        end
        error("identity_scenarios: unexpected statement " .. sql)
    end
    Open77.notifications = { send = function() return 1 end }
    -- H.boot emits onPlayerReady at once, so the player is already in the world at boot.
    local real = Open77.database.query
    Open77.database.query = function(sql, params, cb)
        if not sql:find("CREATE TABLE", 1, true) or createDelay == 0 then return real(sql, params, cb) end
        CreateThread(function()
            Wait(createDelay * 1000)
            real(sql, params, cb)
        end)
        return true
    end
    local started = H.now
    H.boot("rp_identity", SCRIPT, "sql", { [PLAYER] = { identifier = "id-vale", name = "acct" } }, 0.25)
    local loadedAfter
    while H.now - started < 30 do
        if H.exports.isRegistered(PLAYER) then loadedAfter = H.now - started break end
        H.run(0.25)
    end
    Open77.database.query = real
    return { loaded_after = loadedAfter or -1, early = early }
end

local SCENARIOS = {
    schema_ready = function() return boot(0) end,
    schema_late = function() return boot(2) end,
}

function RUN_SCENARIO(name)
    local result = assert(SCENARIOS[name], "unknown scenario " .. tostring(name))()
    local lines = {}
    for key, value in pairs(result) do lines[#lines + 1] = key .. "=" .. tostring(value) end
    return table.concat(lines, "\n")
end
