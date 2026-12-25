"""rp_avtilt's real client scripts, run offline (see tests/compat/luahost.py for the engine)."""
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent / "compat"))
import luahost  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]


def scenario(name):
    return luahost.run_scenario("avtilt_scenarios.lua", name, {"ROOT_DIR": ROOT.as_posix()})


@unittest.skipIf(luahost.unavailable(), luahost.unavailable())
class AvTilt(unittest.TestCase):
    def test_banks_into_turns_and_levels_out(self):
        r = scenario("turn")
        self.assertLess(float(r["left_roll"]), -0.05)
        self.assertGreater(float(r["right_roll"]), 0.05)
        self.assertGreater(float(r["offset_z"]), 0)
        self.assertEqual(r["car_writes"], "0")
        self.assertEqual(float(r["hover_r"]), 1.0)
        self.assertEqual(r["hover_writes"], "0")
        self.assertEqual(r["banked_again"], "true")
        self.assertEqual(float(r["stopped_r"]), 1.0)
        self.assertEqual(r["open_handles"], "0")
        self.assertLess(int(r["worst_resume"]), 5000)

    def test_a_refusal_pauses_that_aircraft(self):
        r = scenario("refused")
        self.assertEqual(r["asked"], "5")
        self.assertEqual(r["written_later"], "true")
        self.assertEqual(r["logs"], "2")
        self.assertEqual(r["open_handles"], "0")

    def test_the_nearest_few_and_your_own(self):
        r = scenario("crowd")
        self.assertEqual(r["drawn"], "1,2,3,6")
        self.assertEqual(float(r["left_r"]), 1.0)

    def test_rules(self):
        r = scenario("rules")
        self.assertEqual(float(r["most_roll"]), -25.0)
        self.assertEqual(r["braking"], "true")
        self.assertEqual(r["speeding_up"], "true")
        self.assertGreater(float(r["sliding_right"]), 0)
        self.assertEqual(r["middle_moved"], "false")
        self.assertEqual(r["yaw_read"], "true")


if __name__ == "__main__":
    unittest.main()
