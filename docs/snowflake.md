# Validate in Snowflake

## Test the ranking without installing anything

Run [integration.sql](../examples/integration.sql) in Snowsight with an approved warehouse. One read-only statement compares every output field against independent answers for both policies and both intentionally incorrect implementations. Expect four PASS rows. A PASS for a replay bug means the test observed the **exact expected error**, including the inflated score. Warehouse compute can incur charges.

## Verify actual role visibility

Use an empty, private sandbox schema with no inherited access to customer tables. Have the sandbox owner review and create [the secure view](../examples/secure-view.sql) there. It contains only synthetic v1 data. It does not replace existing objects or grant access. The predicate uses the [primary account role](https://docs.snowflake.com/en/sql-reference/functions/current_role). This exercise tests a secure view, not an account-wide row access policy.

Provision three dedicated account roles in the sandbox. Grant each USAGE on the sandbox warehouse, database and schema and SELECT on this view only. Assign all three to an isolated **test identity**. Never give a tenant user all three roles. Keep the view owner separate. If the role names already serve another purpose, use a different sandbox. Do not use privileged roles as readers.

| Primary role | Expected ordered rows |
| --- | --- |
| RELAY_EAST | Blair, Avery, Emery, Casey in east |
| RELAY_WEST | Avery in west |
| RELAY_UNMAPPED | Empty result despite SELECT on the view |

Configure a named Snowflake connection outside Git with the test identity, warehouse, database, schema and initial RELAY_EAST role. In a Python 3.11+ virtual environment run

    python -m pip install snowflake-connector-python==5.4.0
    python integration.py --connection relay_sandbox

The runner checks the two policies and both failure controls, disables secondary roles, verifies the active primary role and compares every returned column for each role. Missing grants, a failed query or unexpected visibility fail the run. No exception is interpreted as zero rows. Connection settings stay local. Drop the lab view and retire lab-only grants and roles after the exercise.

## Optional GitHub Actions

Use a protected GitHub environment named relay-sandbox, restricted to main with a reviewer. Follow [Snowflake's OIDC setup](https://docs.snowflake.com/en/developer-guide/cicd/github-action) for a dedicated sandbox service user with the three test roles above. Restrict trust to the exact environment subject for your repository, typically `repo:OWNER/REPO:environment:relay-sandbox`, and audience `snowflakecomputing.com`. Verify the issued subject for your GitHub organization. Never trust forks or arbitrary branches.

Set environment secrets RELAY_ACCOUNT, RELAY_WAREHOUSE, RELAY_DATABASE and RELAY_SCHEMA. Run **Actions → Snowflake sandbox → Run workflow** on reviewed main. This obtains a short-lived token and runs the same assertions. No passwords, private keys or user tokens belong in the repo. The job is intentionally manual and requires configuration. Default CI uses SQLite only. No AI services are required.

## What the offline role test establishes

[ViewPredicate](../test_regressions.py) runs the exact view SELECT in SQLite with a simulated CURRENT_ROLE function. East sees four rows, west sees one, and unmapped, unknown and null roles see none. A separate test rejects a failed SELECT. This proves the example filter behaves as intended on the fixture. Only the live connection check can establish Snowflake grant behavior.
