-- rp_avtilt: AVs bank into their turns and pitch with their speed, on every player's screen.
--
-- The flight itself stays as the platform flies it: level. Each client turns the DRAWN aircraft
-- inside its level frame, from how it moves. No server half, nothing on the network.
--
-- Opt-in: the maths is tested offline, the look has not been confirmed in game (README).
resource "rp_avtilt"
version "0.1.0"
open77_version "*"
auto_start false

-- vehicles.read : Open77.vehicles.nearby / get / getPlayerSeat, where the AVs are and how they move
-- world.query   : Open77.world.entityGeometry, the hull's height, so it turns about its middle
-- rtti.native   : FindEntityByID, FindComponentByName and SetLocalTransform on the drawn aircraft
permissions { "vehicles.read", "world.query", "rtti.native" }

shared_script "shared/config.lua"
client_scripts {
    "client/tilt.lua",
    "client/main.lua",
}
