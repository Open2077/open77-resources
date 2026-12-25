-- tests/compat/avtilt_scenarios.lua: rp_avtilt's real client scripts over a stand-in RTTI bridge.
--
-- String globals from the runner: ROOT_DIR.

local out = {}
local function put(key, value) out[key] = tostring(value) end

local vehicles, seat = {}, nil
local handles, writes, refuse = 0, 0, false
local worst = 0

local function install()
    H.handlers, H.threads, H.logs, H.wake, H.resource = {}, {}, {}, {}, "rp_avtilt"
    Open77 = {
        time = { monotonic = function() return H.now end },
        world = { entityGeometry = function() return { bounds = { min = { z = -1 }, max = { z = 2.2 } } } end },
        vehicles = {
            getPlayerSeat = function() return seat end,
            get = function(id) return vehicles[id] end,
            nearby = function()
                local rows = {}
                for id, v in pairs(vehicles) do rows[#rows + 1] = { id = id, record = v.record } end
                table.sort(rows, function(a, b) return a.id < b.id end)
                return rows
            end,
        },
        rtti = {
            gameInstance = function() return "game" end,
            release = function() handles = handles - 1 end,
            call = function(class, name, self, ...)
                local a, b = ...
                if class == "ScriptGameInstance" and name == "FindEntityByID" and self == nil and a == "game" then
                    for _, v in pairs(vehicles) do
                        if v.engineEntity == b then handles = handles + 1 return { of = v } end
                    end
                    return nil, "no entity"
                elseif class == "entEntity" and name == "FindComponentByName" and a == "deformation_rig" then
                    handles = handles + 1
                    return { part = self.of }
                elseif class == "entIPlacedComponent" and name == "SetLocalTransform" then
                    if refuse then return nil, "refused" end
                    writes = writes + 1
                    self.part.drawn = { at = a, q = b }
                    self.part.writes = (self.part.writes or 0) + 1
                    return nil
                end
                return nil, "unknown " .. class .. "." .. name
            end,
        },
    }
    for _, file in ipairs({ "shared/config.lua", "client/tilt.lua", "client/main.lua" }) do
        assert(loadfile(ROOT_DIR .. "/rp_avtilt/" .. file, "t"))()
    end
end

-- One frame: every aircraft flown (yaw, flat speed along it), then the resource's thread, resume by
-- resume, counting the instructions of each: a client kills a resume at 10 000 on a loaded frame.
local function frame(yaw, speed)
    H.now = H.now + 0.033
    local r = math.rad(yaw)
    for _, v in pairs(vehicles) do
        v.orientation = { x = 0, y = 0, z = math.sin(r / 2), w = math.cos(r / 2) }
        v.velocity = { x = -speed * math.sin(r), y = speed * math.cos(r), z = 0 }
    end
    for _, co in ipairs(H.threads) do
        repeat
            local count = 0
            debug.sethook(co, function() count = count + 100 end, "", 100)
            local ok, err = coroutine.resume(co)
            debug.sethook(co)
            assert(ok, err)
            worst = math.max(worst, count)
        until coroutine.status(co) == "dead" or (H.wake[co] or 0) > H.now
    end
end

local function plane(id, record)
    vehicles[id] = { id = id, record = record or "Vehicle.av_rayfield_excalibur", engineEntity = id + 1000 }
    return vehicles[id]
end

local SCENARIOS = {}

function SCENARIOS.turn()
    install()
    local av, car = plane(1), plane(2, "Vehicle.v_standard2_archer_hella_player")
    local yaw = 0
    for _ = 1, 60 do yaw = yaw + 0.66 frame(yaw, 30) end
    put("left_roll", av.drawn.q.j)
    put("offset_z", av.drawn.at.z)
    for _ = 1, 90 do yaw = yaw - 0.66 frame(yaw, 30) end
    put("right_roll", av.drawn.q.j)
    put("car_writes", car.writes or 0)
    for _ = 1, 200 do frame(yaw, 0) end
    put("hover_r", av.drawn.q.r)
    local before = writes
    for _ = 1, 60 do frame(yaw, 0) end
    put("hover_writes", writes - before)
    for _ = 1, 30 do yaw = yaw + 0.66 frame(yaw, 30) end
    put("banked_again", av.drawn.q.r < 0.9999)
    H.handlers.onClientResourceStop[1]("rp_avtilt")
    put("stopped_r", av.drawn.q.r)
    put("open_handles", handles)
    put("worst_resume", worst)
end

function SCENARIOS.refused()
    install()
    plane(1)
    refuse = true
    local asked = 0
    local real = Open77.rtti.call
    Open77.rtti.call = function(class, name, ...)
        if name == "SetLocalTransform" then asked = asked + 1 end
        return real(class, name, ...)
    end
    local yaw = 0
    for _ = 1, 200 do yaw = yaw + 0.66 frame(yaw, 30) end
    put("asked", asked)
    refuse = false
    for _ = 1, 1000 do yaw = yaw + 0.66 frame(yaw, 30) end
    put("written_later", writes > 0)
    put("logs", #H.logs)
    put("open_handles", handles)
end

function SCENARIOS.crowd()
    install()
    for id = 1, 6 do plane(id) end
    seat = { vehicleId = 6 }
    local yaw = 0
    for _ = 1, 60 do yaw = yaw + 0.66 frame(yaw, 30) end
    local drawn = {}
    for id = 1, 6 do if vehicles[id].drawn then drawn[#drawn + 1] = id end end
    put("drawn", table.concat(drawn, ","))
    vehicles[1].record = "Vehicle.none"   -- no longer among the nearest: put level
    for _ = 1, 60 do yaw = yaw + 0.66 frame(yaw, 30) end
    put("left_r", vehicles[1].drawn.q.r)
end

function SCENARIOS.rules()
    install()
    local pitch, roll = AvTilt.target(90, 80, 0, 0, 0)
    put("most_roll", roll)
    put("braking", AvTilt.target(0, 10, 0, 0, -5) > 0)
    put("speeding_up", AvTilt.target(0, 10, 0, 0, 5) < 0)
    put("sliding_right", select(2, AvTilt.target(0, 0, 10, 0, 0)))
    -- The hull's middle does not move: offset + q * middle = middle.
    local q = AvTilt.quaternion(12, -20)
    local at, h = AvTilt.offset(q, 0.6), 0.6
    local mx, my = 2 * h * (q.i * q.k + q.r * q.j), 2 * h * (q.j * q.k - q.r * q.i)
    local mz = h * (1 - 2 * (q.i * q.i + q.j * q.j))
    put("middle_moved", math.abs(at.x + mx) + math.abs(at.y + my) + math.abs(at.z + mz - h) > 1e-9)
    local back = true
    for yaw = -170, 170, 10 do
        local r = math.rad(yaw) / 2
        back = back and math.abs(AvTilt.yawOf({ x = 0, y = 0, z = math.sin(r), w = math.cos(r) }) - yaw) < 1e-6
    end
    put("yaw_read", back)
end

function RUN_SCENARIO(name)
    assert(SCENARIOS[name], "unknown scenario " .. tostring(name))()
    local lines = {}
    for key, value in pairs(out) do lines[#lines + 1] = key .. "=" .. value end
    return table.concat(lines, "\n")
end
