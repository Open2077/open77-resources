-- rp_avtilt settings. Angles in degrees, speeds in metres a second.
AvTiltConfig = {
    maxRoll = 25,
    maxPitch = 15,
    rollGain = 1.0,        -- 1: the bank of a coordinated turn at that speed and turn rate
    pitchGain = 1.0,

    slideDeg = 8,          -- sliding sideways at 10 m/s leans this much toward the slide
    forwardDeg = 6,        -- flying forward at forwardMs or faster noses down this much
    forwardMs = 40,
    climbDeg = 5,          -- climbing at 10 m/s noses up this much, descending down
    hoverMs = 1.0,         -- slower than this every way: level

    easeS = 0.35,          -- the drawn tilt follows its target with this time constant
    accelerationEaseS = 0.3,

    radiusM = 300,         -- AVs this near are drawn tilted,
    maxAircraft = 4,       -- the one you sit in first, then this many in all
    stepMs = 33,
    listS = 1,             -- how often the AVs near are looked up
    writeDeg = 0.1,        -- a change smaller than this is not written

    refusedTries = 5,      -- after this many refusals in a row an aircraft is left alone
    refusedPauseS = 30,

    -- The component of the drawn aircraft that is turned: the hull, doors, engines, cabin and
    -- seats hang on it, so the riders tilt too. The physics is a root of its own and stays level.
    component = "deformation_rig",
}
