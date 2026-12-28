"""Check decision changes using deliberately broken implementations."""

import json
from integration import checks
from lab import run, scenario, compile_sql


def assess():
    outcomes = {}
    for name, query, want in checks():
        outcomes[name] = run(query) == want
    for version in ("v1", "v2"):
        s, c = scenario(version)
        correct = compile_sql(s, c)
        # These faults reveal which evidence the reviewer would otherwise miss.
        mutations = {
            "tie": ("lead_id ASC", "lead_id DESC"),
            "consent": ("WHERE l.contact_ok = 1", "WHERE 1=1"),
            "scope": ("e.tenant = l.tenant AND ", ""),
            "boundary": (
                "'2026-06-02' AND '2026-06-08'",
                "'2026-06-03' AND '2026-06-08'",
            ),
            "badge": ("THEN 'HOT' ELSE 'OPEN'", "THEN 'HOT' ELSE 'HOT'"),
        }
        for key, (before, after) in mutations.items():
            broken = correct.replace(before, after)
            rows = run(broken)
            outcomes[version + "_" + key] = broken != correct and {
                r[0] for r in rows
            } == {"MISSING", "UNEXPECTED"}
    return dict(
        checks=outcomes,
        metrics=dict(
            correct_policies=sum(
                v for k, v in outcomes.items() if k.endswith("correct")
            ),
            detected_faults=sum(
                v for k, v in outcomes.items() if not k.endswith("correct")
            ),
            injected_faults=12,
        ),
    )


if __name__ == "__main__":
    result = assess()
    print(json.dumps(result, indent=2))
    raise SystemExit(not all(result["checks"].values()))
