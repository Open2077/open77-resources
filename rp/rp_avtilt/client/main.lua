-- rp_avtilt: writes the tilt of the AVs near to the game.
--
-- The drawn aircraft is found by its engine id (ScriptGameInstance.FindEntityByID), its
-- AvTiltConfig.component is turned (entIPlacedComponent.SetLocalTransform), and every handle is
-- released. Level is written once and then left alone, and so is an aircraft the game refuses.

local C = AvTiltConfig
local TAG = "[rp_avtilt] "
local aircraft = {}   -- key -> { id, state, written pitch and roll, height, refusals }
local order, listedAt = {}, nil
local stopping = false
local said = {}

local function sayOnce(text)
    if said[text] then return end
    said[text] = true
    print(TAG .. text)
end

local function call(class, name, self, ...)
    local ran, value, reason = pcall(Open77.rtti.call, class, name, self, ...)
    if not ran then return nil, tostring(value) end
    return value, reason
end

-- true, or false and the reason.
local function write(game, craft, vehicle, pitch, roll)
    local engineId = math.tointeger(tonumber(vehicle.engineEntity))
    if not engineId or engineId == 0 then return false, "no engine entity" end
    local body, reason = call("ScriptGameInstance", "FindEntityByID", nil, game, engineId)
    if body == nil then return false, tostring(reason) end
    local part
    part, reason = call("entEntity", "FindComponentByName", body, C.component)
    if part ~= nil then
        local q = AvTilt.quaternion(pitch, roll)
        reason = select(2, call("entIPlacedComponent", "SetLocalTransform", part, AvTilt.offset(q, craft.height), q))
        pcall(Open77.rtti.release, part)
    else
        reason = "no " .. C.component .. ": " .. tostring(reason)
    end
    pcall(Open77.rtti.release, body)
    if reason ~= nil then return false, tostring(reason) end
    sayOnce("the game took its first tilt")
    return true
end

-- The middle of the hull over its origin.
local function middle(id)
    local ran, geometry = pcall(Open77.world.entityGeometry, { kind = "vehicle", id = id })
    local bounds = ran and type(geometry) == "table" and geometry.bounds
    local low, high = bounds and bounds.min and tonumber(bounds.min.z), bounds and bounds.max and tonumber(bounds.max.z)
    if not low or not high or high - low > 30 then return 0 end
    return (low + high) / 2
end

local function list(now)
    listedAt, order = now, {}
    local near = {}
    local function add(id)
        local key = tostring(id)
        if near[key] or #order >= C.maxAircraft then return end
        near[key] = true
        if not aircraft[key] then aircraft[key] = { id = id, state = AvTilt.new(), height = middle(id), refusals = 0 } end
        order[#order + 1] = key
    end
    local seat = Open77.vehicles.getPlayerSeat()
    local mine = type(seat) == "table" and seat.vehicleId and Open77.vehicles.get(seat.vehicleId)
    if mine and AvTilt.isAircraft(mine.record) then add(seat.vehicleId) end
    for _, row in ipairs(Open77.vehicles.nearby(C.radiusM, { streamed = true }) or {}) do
        if AvTilt.isAircraft(row.record) then add(row.id) end
    end
    local left = {}
    for key, craft in pairs(aircraft) do
        if not near[key] then left[#left + 1] = craft; aircraft[key] = nil end
    end
    return left
end

local function draw(craft, pitch, roll, now)
    if craft.pausedUntil and now < craft.pausedUntil then return end
    local level = AvTilt.isLevel(pitch, roll)
    if level then pitch, roll = 0, 0 end
    local wasPitch, wasRoll = craft.pitch or 0, craft.roll or 0
    if level and wasPitch == 0 and wasRoll == 0 then return end
    if not level and math.abs(pitch - wasPitch) < C.writeDeg and math.abs(roll - wasRoll) < C.writeDeg then return end
    local vehicle = Open77.vehicles.get(craft.id)
    if type(vehicle) ~= "table" or vehicle.streamed == false then return end
    local game, reason = Open77.rtti.gameInstance()
    local ok = false
    if game ~= nil then ok, reason = write(game, craft, vehicle, pitch, roll) end
    if ok then
        craft.pitch, craft.roll, craft.refusals = pitch, roll, 0
        return
    end
    craft.refusals = craft.refusals + 1
    if craft.refusals >= C.refusedTries then
        craft.refusals, craft.pausedUntil = 0, now + C.refusedPauseS
        sayOnce(("the game refused a tilt (%s): that aircraft is left alone for %d s"):format(tostring(reason), C.refusedPauseS))
    end
end

local function step()
    local now = Open77.time.monotonic()
    if not listedAt or now - listedAt >= C.listS then
        -- Out of the nearest few but still drawn: put level, or it would stay as it was.
        for _, craft in ipairs(list(now)) do draw(craft, 0, 0, now) end
        Wait(0)
    end
    for _, key in ipairs(order) do
        now = Open77.time.monotonic()
        local craft = aircraft[key]
        local vehicle = craft and Open77.vehicles.get(craft.id)
        if type(vehicle) == "table" and vehicle.streamed ~= false then
            local yaw = AvTilt.yawOf(vehicle.orientation or vehicle.rotation) or tonumber(vehicle.yaw)
            if yaw then
                local pitch, roll = AvTilt.step(craft.state, yaw, vehicle.velocity or {}, now)
                draw(craft, pitch, roll, now)
            end
        elseif craft then
            -- Drawn again from the game's files when it streams back in: level.
            craft.pitch, craft.roll, craft.state = nil, nil, AvTilt.new()
        end
        Wait(0) -- one aircraft a resume: a client's Lua slice is small
    end
end

CreateThread(function()
    if type(Open77.rtti) ~= "table" or type(Open77.rtti.call) ~= "function" then
        return sayOnce("this client has no Open77.rtti: AVs stay level")
    end
    while not stopping do
        Wait(C.stepMs)
        local ok, reason = pcall(step)
        if not ok then sayOnce(tostring(reason)) end
    end
end)

AddEventHandler("onClientResourceStop", function(name)
    if name ~= GetCurrentResourceName() then return end
    stopping = true
    for _, craft in pairs(aircraft) do
        craft.pausedUntil = nil
        pcall(draw, craft, 0, 0, Open77.time.monotonic())
    end
end)
