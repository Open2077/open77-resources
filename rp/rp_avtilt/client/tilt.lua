-- rp_avtilt: how much an aircraft leans, from how it moves. Pure: no game call here.
--
-- Pitch is positive nose up, roll positive right side down. A game yaw of 0 faces +y and rises
-- counter-clockwise; an aircraft's own frame is x right, y forward, z up.

local C = AvTiltConfig
AvTilt = {}

local sin, cos, atan, deg, rad = math.sin, math.cos, math.atan, math.deg, math.rad
local GRAVITY = 9.81
local LEVEL_DEG = 0.05

local function clamp(value, low, high) return math.max(low, math.min(high, value)) end

function AvTilt.isAircraft(record)
    return type(record) == "string" and (record:sub(1, 11) == "Vehicle.av_" or record == "Vehicle.max_tac_av")
end

-- The flat heading of an orientation { x, y, z, w }, in game degrees; nil when it is not one.
function AvTilt.yawOf(q)
    if type(q) ~= "table" then return nil end
    local x, y, z, w = tonumber(q.x), tonumber(q.y), tonumber(q.z), tonumber(q.w)
    if not (x and y and z and w) then return nil end
    return deg(atan(2 * (z * w - x * y), 1 - 2 * (x * x + z * z)))
end

function AvTilt.new() return { pitch = 0, roll = 0, acceleration = 0 } end

-- The tilt to lean toward: turn rate (degrees a second), speed forward, to the right and up, and
-- the forward acceleration.
function AvTilt.target(yawRate, forward, right, up, acceleration)
    local flat = math.sqrt(forward * forward + right * right)
    if flat < C.hoverMs and math.abs(up) < C.hoverMs then return 0, 0 end
    -- Turning left (the yaw rises) puts the left side down, so the roll goes below zero.
    local roll = C.slideDeg * clamp(right / 10, -1.5, 1.5) - deg(atan(flat * rad(yawRate) / GRAVITY))
    local pitch = C.climbDeg * clamp(up / 10, -1, 1) - deg(atan(acceleration / GRAVITY))
        - C.forwardDeg * clamp(forward / C.forwardMs, -1, 1)
    return clamp(pitch * C.pitchGain, -C.maxPitch, C.maxPitch), clamp(roll * C.rollGain, -C.maxRoll, C.maxRoll)
end

-- One step of one aircraft (`state` from AvTilt.new): its yaw, its velocity and the time in seconds.
function AvTilt.step(state, yaw, velocity, now)
    local r = rad(yaw)
    local vx, vy, vz = tonumber(velocity.x) or 0, tonumber(velocity.y) or 0, tonumber(velocity.z) or 0
    local forward, right = vy * cos(r) - vx * sin(r), vx * cos(r) + vy * sin(r)
    local elapsed = state.at and now - state.at or 0
    if elapsed > 0 and elapsed <= 0.5 then
        local turned = (yaw - state.yaw + 180) % 360 - 180
        local change = (forward - state.forward) / elapsed
        state.acceleration = state.acceleration
            + (change - state.acceleration) * (1 - math.exp(-elapsed / C.accelerationEaseS))
        local pitch, roll = AvTilt.target(turned / elapsed, forward, right, vz, state.acceleration)
        local ease = 1 - math.exp(-elapsed / C.easeS)
        state.pitch = state.pitch + (pitch - state.pitch) * ease
        state.roll = state.roll + (roll - state.roll) * ease
    end
    state.yaw, state.forward, state.at = yaw, forward, now
    return state.pitch, state.roll
end

function AvTilt.isLevel(pitch, roll) return math.abs(pitch) < LEVEL_DEG and math.abs(roll) < LEVEL_DEG end

-- The game's Quaternion { i, j, k, r } for a tilt.
function AvTilt.quaternion(pitch, roll)
    local a, b = rad(pitch) / 2, rad(roll) / 2
    return { i = sin(a) * cos(b), j = cos(a) * sin(b), k = sin(a) * sin(b), r = cos(a) * cos(b) }
end

-- Where the turned component goes so that the aircraft turns about its middle, `height` over its
-- origin, instead of about the origin: the game's Vector4.
function AvTilt.offset(q, height)
    return {
        x = -2 * height * (q.i * q.k + q.r * q.j),
        y = -2 * height * (q.j * q.k - q.r * q.i),
        z = 2 * height * (q.i * q.i + q.j * q.j),
        w = 1,
    }
end
