"""Generate and run Snowflake checks. No authentication or DDL on import."""

import argparse
from lab import compile_sql, scenario, ROOT

ROLES = {"RELAY_EAST": "east", "RELAY_WEST": "west", "RELAY_UNMAPPED": None}


def checks():
    for name in ("v1", "v2"):
        spec, case = scenario(name)
        for naive in (False, True):
            query = compile_sql(spec, case, naive).strip().rstrip(";")
            want = [("PASS", *r) for r in case["expected"]]
            if naive:
                want = (
                    [
                        ("MISSING", "east", 1, "Blair", 15, "HOT", 0, 1),
                        ("UNEXPECTED", "east", 1, "Avery", 20, "HOT", 2, 0),
                        ("MISSING", "east", 2, "Avery", 10, "OPEN", 1, 0),
                        ("UNEXPECTED", "east", 2, "Blair", 15, "HOT", 0, 1),
                    ]
                    if name == "v1"
                    else [
                        ("MISSING", "east", 1, "Avery", 10, "OPEN", 1, 0),
                        ("UNEXPECTED", "east", 1, "Avery", 20, "HOT", 2, 0),
                    ]
                )
            yield name + ("_replay_bug" if naive else "_correct"), query, want


def worksheet():
    # Compare the observed diagnostic rows with independent answers, including counts.
    from lab import literal

    blocks = []
    for name, query, want in checks():
        targets = " UNION ALL ".join(
            "SELECT " + ", ".join(map(literal, r)) for r in want
        )
        blocks.append(
            f"""SELECT '{name}' AS check_name, CASE WHEN
        (SELECT COUNT(*) FROM observed) = {len(want)}
        AND NOT EXISTS (SELECT * FROM wanted EXCEPT SELECT * FROM observed)
        AND NOT EXISTS (SELECT * FROM observed EXCEPT SELECT * FROM wanted)
        THEN 'PASS' ELSE 'FAIL' END AS outcome
    """.strip()
        )
        blocks[-1] = f"""SELECT * FROM (
    WITH observed AS (
{query}
    ), wanted AS (
{targets}
    )
    {blocks[-1]}
)"""
    return "\nUNION ALL\n".join(blocks) + ";\n"


def view_sql():
    # Keep the access boundary outside the scoring query.
    query = next(checks())[1]
    return f"""CREATE SECURE VIEW RELAY_QUEUE_V1 AS
SELECT tenant, position_no, lead_id, score, badge, replies, demos
FROM (
{query}
) scored
WHERE result = 'PASS' AND (
    (CURRENT_ROLE() = 'RELAY_EAST' AND tenant = 'east')
 OR (CURRENT_ROLE() = 'RELAY_WEST' AND tenant = 'west')
);
"""


def verify_roles(cursor):
    expected = scenario("v1")[1]["expected"]
    cursor.execute("USE SECONDARY ROLES NONE")
    for role, tenant in ROLES.items():
        cursor.execute("USE ROLE " + role)
        if cursor.execute("SELECT CURRENT_ROLE()").fetchone() != (role,):
            raise RuntimeError("Role switch failed")
        rows = cursor.execute(
            "SELECT * FROM RELAY_QUEUE_V1 ORDER BY tenant, position_no"
        ).fetchall()
        if rows != [tuple(row) for row in expected if row[0] == tenant]:
            raise RuntimeError(f"Unexpected visibility for {role}")
        print(role, "PASS", len(rows))


def github_options():
    import os
    import json
    from urllib.request import Request, urlopen

    settings = {}
    for field in ("account", "warehouse", "database", "schema"):
        value = os.getenv("RELAY_" + field.upper())
        if not value:
            raise ValueError("Configure the protected relay-sandbox environment first")
        settings[field] = value
    url = os.environ["ACTIONS_ID_TOKEN_REQUEST_URL"]
    url += ("&" if "?" in url else "?") + "audience=snowflakecomputing.com"
    request = Request(
        url,
        headers={
            "Authorization": "Bearer " + os.environ["ACTIONS_ID_TOKEN_REQUEST_TOKEN"]
        },
    )
    with urlopen(request, timeout=10) as response:
        token = json.load(response)["value"]
    print("::add-mask::" + token, flush=True)
    return dict(
        settings,
        role="RELAY_EAST",
        authenticator="WORKLOAD_IDENTITY",
        workload_identity_provider="OIDC",
        token=token,
    )


def main():
    p = argparse.ArgumentParser()
    group = p.add_mutually_exclusive_group(required=True)
    group.add_argument("--generate", action="store_true")
    group.add_argument("--connection", help="Named sandbox connection")
    group.add_argument("--github", action="store_true")
    args = p.parse_args()
    if args.generate:
        (ROOT / "examples/integration.sql").write_text(worksheet())
        (ROOT / "examples/secure-view.sql").write_text(view_sql())
        return
    import snowflake.connector

    opts = github_options() if args.github else {"connection_name": args.connection}
    with (
        snowflake.connector.connect(
            **opts,
            session_parameters={
                "STATEMENT_TIMEOUT_IN_SECONDS": 60,
                "QUERY_TAG": "relay_integration",
            },
        ) as db,
        db.cursor() as cur,
    ):
        for name, query, want in checks():
            if cur.execute(query).fetchall() != want:
                raise RuntimeError(f"Snowflake mismatch in {name}")
            print(name, "PASS")
        verify_roles(cur)


if __name__ == "__main__":
    main()
