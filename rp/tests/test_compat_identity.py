"""rp_identity's real server script, run offline (see tests/compat/luahost.py for the engine)."""
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent / "compat"))
import luahost  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]


def scenario(name):
    return luahost.run_scenario("identity_scenarios.lua", name, {"ROOT_DIR": ROOT.as_posix()})


@unittest.skipIf(luahost.unavailable(), luahost.unavailable())
class IdentityCompat(unittest.TestCase):
    def test_a_ready_table_does_not_hold_the_load(self):
        r = scenario("schema_ready")
        self.assertGreaterEqual(float(r["loaded_after"]), 0)
        self.assertLess(float(r["loaded_after"]), 1.0)

    def test_a_player_already_in_the_world_waits_for_the_table(self):
        r = scenario("schema_late")
        self.assertEqual(r["early"], "0")
        self.assertGreaterEqual(float(r["loaded_after"]), 2.0)
        self.assertLess(float(r["loaded_after"]), 3.5)


if __name__ == "__main__":
    unittest.main()
