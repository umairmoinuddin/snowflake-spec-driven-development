import unittest
from unittest.mock import MagicMock
from lab import ROOT, scenario, compile_sql, run
from integration import checks, worksheet, view_sql, verify_roles


class Regression(unittest.TestCase):
    def test_drift(self):
        for name in ("v1", "v2"):
            for key in ("AC1", "AC2", "AC6"):
                s, c = scenario(name)
                s["acceptance"][key] = "A reply earns 99 points."
                with self.assertRaisesRegex(ValueError, "Acceptance"):
                    compile_sql(s, c)
            s, c = scenario(name)
            s["points"]["reply"] = 99
            with self.assertRaisesRegex(ValueError, "Acceptance"):
                compile_sql(s, c)

    def test_expected_keys(self):
        for rank, lead in ((1, "Blair"), (1, "Avery"), (9, "Blair")):
            s, c = scenario("v1")
            c["expected"].append(["east", rank, lead, 15, "HOT", 0, 1])
            with self.assertRaisesRegex(ValueError, "Duplicate expected"):
                compile_sql(s, c)

    def test_duplicate_in_hand_edited_worksheet(self):
        sql = compile_sql(*scenario("v1"))
        for target in ("actual", "expected"):
            changed = (
                sql.replace(target + " AS (", "original_rows AS (", 1)
                if target == "actual"
                else sql.replace("expected (tenant", "original_rows (tenant", 1)
            )
            changed = changed.replace(
                "all_rows AS (",
                target
                + " AS (SELECT * FROM original_rows UNION ALL SELECT * FROM original_rows), all_rows AS (",
            )
            self.assertEqual(
                {r[0] for r in run(changed)}, {"DUPLICATE_" + target.upper()}
            )

    def test_policies_and_negative_controls(self):
        for name, query, want in checks():
            with self.subTest(name=name):
                self.assertEqual(run(query), want)

    def test_generated_sql(self):
        self.assertEqual((ROOT / "examples/integration.sql").read_text(), worksheet())
        self.assertEqual((ROOT / "examples/secure-view.sql").read_text(), view_sql())
        self.assertEqual(run(worksheet()), [(name, "PASS") for name, _, _ in checks()])
        self.assertIn(
            "FAIL", [r[1] for r in run(worksheet().replace("= 5\n", "= 6\n", 1))]
        )

    def test_role_validation_rejects_cross_tenant_rows(self):
        cur = MagicMock()
        cur.execute.return_value.fetchone.return_value = ("RELAY_EAST",)
        cur.execute.return_value.fetchall.return_value = [
            tuple(r) for r in scenario("v1")[1]["expected"]
        ]
        with self.assertRaisesRegex(RuntimeError, "visibility"):
            verify_roles(cur)


class ViewPredicate(unittest.TestCase):
    """Exercise the exact view SELECT with simulated primary roles, never real grants."""

    def test_view_visibility(self):
        import sqlite3

        db = sqlite3.connect(":memory:")
        try:
            # SQLite lacks SECURE VIEW and account roles. Only substitute the DDL
            # and context function. Keep the complete view body unchanged.
            db.execute(view_sql().replace("CREATE SECURE VIEW", "CREATE VIEW", 1))
            db.execute("PRAGMA query_only = ON")
            expected = scenario("v1")[1]["expected"]
            for role, tenant in [
                ("RELAY_EAST", "east"),
                ("RELAY_WEST", "west"),
                ("RELAY_UNMAPPED", None),
                ("UNKNOWN", None),
                (None, None),
            ]:
                with self.subTest(role=role):
                    db.create_function("CURRENT_ROLE", 0, lambda r=role: r)
                    self.assertEqual(
                        db.execute(
                            "SELECT * FROM RELAY_QUEUE_V1 ORDER BY tenant,position_no"
                        ).fetchall(),
                        [tuple(row) for row in expected if row[0] == tenant],
                    )
        finally:
            db.close()

    def test_failed_view_query_is_not_a_denial(self):
        cur = MagicMock()
        cur.execute.return_value.fetchone.return_value = ("RELAY_EAST",)
        cur.execute.return_value.fetchall.side_effect = RuntimeError("No SELECT grant")
        with self.assertRaisesRegex(RuntimeError, "No SELECT grant"):
            verify_roles(cur)
