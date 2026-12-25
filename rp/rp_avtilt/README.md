# rp_avtilt

Makes AVs lean as they fly: they bank into their turns, nose down as they speed up and nose up as they brake. Every player sees it on every AV near them, whoever flies it, the platform's autopilot included.

- **Docs:** [Vehicles](https://open2077.net/docs/vehicles)
- **Starts:** only when you ask for it (`auto_start false`)
- **Needs:** nothing
- **Runs on:** client

## What it does, and what it does not

The platform flies an AV level: a flight moves its position and its yaw. This
resource does not change that. Each client turns the *drawn* aircraft inside
its level frame, so:

- the hull, doors, cabin and seats tilt, and the riders with them;
- the flight path, the collision and the camera stay level;
- it adds no controls: nobody steers or strafes an AV with it.

Nothing goes over the network. Every client works out the same tilt from the
yaw and the velocity it already receives.

## State

Tested offline only (`rp/tests/test_avtilt.py`): the maths, the calls it makes,
that every handle is released, and the size of each resume. **The look has not
been confirmed in game yet**, which is why it does not start on its own.

The client log says `the game took its first tilt` once the engine accepts a
write. If it refuses five in a row, the log gives the reason and that aircraft
is left alone for 30 seconds.

## Settings

`shared/config.lua`: the most degrees of bank and pitch (25 and 15), their
strengths, how fast the tilt follows, the radius (300 m) and how many aircraft
are drawn tilted at once (4, yours first).
