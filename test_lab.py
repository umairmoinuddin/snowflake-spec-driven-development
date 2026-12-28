import random
import unittest
from policies import criteria
from lab import load, compile_sql, run, ROOT


class Contract(unittest.TestCase):
    def setUp(self):
        self.s = load("spec.json")
        self.c = load("examples/relay.json")

    def rows(self, naive=False):
        return run(compile_sql(self.s, self.c, naive))

    def test_expected(self):
        self.assertEqual(self.rows(), [("PASS", *r) for r in self.c["expected"]])

    def test_red_control(self):
        rows = self.rows(True)
        self.assertIn(("UNEXPECTED", "east", 1, "Avery", 20, "HOT", 2, 0), rows)
        self.assertIn(("MISSING", "east", 1, "Blair", 15, "HOT", 0, 1), rows)

    def test_AC1_replays(self):
        expected = self.rows()
        rng = random.Random(42)
        for _ in range(50):
            self.c["events"].append(rng.choice(self.c["events"]))
            rng.shuffle(self.c["events"])
            self.assertEqual(self.rows(), expected)

    def test_AC2_boundary(self):
        self.assertEqual(self.rows()[2][3:5], ("Emery", 10))
        self.assertEqual(self.rows()[3][3:5], ("Casey", 0))
        self.s["as_of"] = "2026-06-09"
        self.s["acceptance"] = criteria(self.s)
        self.assertIn(("UNEXPECTED", "east", 2, "Casey", 15, "HOT", 0, 1), self.rows())

    def test_AC3_eligibility(self):
        self.assertNotIn("Drew", [r[3] for r in self.rows()])
        self.c["events"] = [r for r in self.c["events"] if r[2] != "Casey"]
        self.assertIn(("PASS", "east", 4, "Casey", 0, "OPEN", 0, 0), self.rows())

    def test_AC4_isolation_and_ties(self):
        self.assertEqual(
            [r[3] for r in self.rows() if r[1] == "east"],
            ["Blair", "Avery", "Emery", "Casey"],
        )
        self.c["events"].append(["west", "e2", "Avery", "demo", "2026-06-03"])
        self.assertEqual({r[1] for r in self.rows()}, {"west"})

    def test_AC5_stop(self):
        self.c["events"].append(["east", "e1", "Avery", "demo", "2026-06-08"])
        self.assertEqual(self.rows(), [("CONFLICT", "east", 0, "e1", 0, "STOP", 0, 0)])

    def test_AC6_policy_drift(self):
        self.s["hot_at"] = 16
        self.s["acceptance"] = criteria(self.s)
        self.assertEqual(len(self.rows()), 4)
        self.assertEqual({r[0] for r in self.rows()}, {"MISSING", "UNEXPECTED"})

    def test_invalid(self):
        for i, value in [
            (0, "unknown"),
            (1, "bad'key"),
            (3, "unapproved"),
            (4, "2026-02-30"),
        ]:
            with self.subTest(i=i), self.assertRaises(ValueError):
                self.c = load("examples/relay.json")
                self.c["events"][0][i] = value
                self.rows()

    def test_duplicate_lead(self):
        self.c["leads"].append(self.c["leads"][0])
        with self.assertRaises(ValueError):
            self.rows()

    def test_worksheet_matches(self):
        for name, naive in [("snowsight", False), ("before", True)]:
            self.assertEqual(
                (ROOT / "examples" / f"{name}.sql").read_text(),
                compile_sql(self.s, self.c, naive),
            )


if __name__ == "__main__":
    unittest.main()
