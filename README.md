# Spec-driven development with Claude Code and Snowflake

**Who should the sales team call first if the CRM sends the same reply twice?**

I attended Harshit Tyagi’s O’Reilly class on spec-driven development with Claude Code. The [Relay CRM exercise](https://github.com/dswh/relay-crm-stdd) made me rethink how I start a data project. Before asking an assistant for a scoring query, I want a sales lead to tell me which name belongs at the top and what evidence would change that decision.

Here’s my Snowflake adaptation. One duplicated delivery changes who gets the first call. A query can run successfully and still give the wrong answer. So I put the expected call list beside the SQL and let the warehouse show the difference.

| East team | Counting every delivery | Counting each event once |
|---|---:|---:|
| Avery, one reply delivered twice | **20 · first** | 10 · second |
| Blair, one demo | 15 · second | **15 · first** |

The numbers and names are fictional. I chose the scoring rules for this demonstration. The class inspired the workflow. The SQL, fixtures and tests are a separate, AI-assisted implementation.

## Run the demonstration

**In Snowsight** — Select an approved sandbox warehouse. Paste [the failing example](examples/before.sql) into a SQL worksheet and run it. Find the unexpected first row for Avery. Replace the statement with [the corrected example](examples/snowsight.sql). Expect five PASS rows, with Blair first in east. Each worksheet is one read-only query over inline rows. No tables, stages, Cortex functions, API keys or elevated roles are needed. Warehouse compute may incur charges.

**Locally** — From this directory, use Python 3.10+ with its standard SQLite module. No sign-in, pip install or warehouse is needed.

    python3 lab.py --naive
    python3 lab.py
    python3 -m unittest -v

The first command intentionally exits 1. It reports two missing and two unexpected rows. The second exits 0. The test suite checks that the failing example still fails for the intended reason.

## Four steps from request to measured result

| Step | What I ask Claude Code to do | Decision I keep with a person |
|---|---|---|
| 1. Align | Describe the smallest example where two reasonable scoring rules disagree. | Sales decides whether two messages represent one reply or two. |
| 2. Specify | Propose the input grain, time window, tie rule and consent checks in [spec.json](spec.json). | The owner writes the expected queue in [relay.json](examples/relay.json) before reviewing the query. |
| 3. Build | Reproduce the wrong first call. Change the join to use unique events. Run the local tests. | The engineer reviews the [ranking query](sql/queue.sql) and [comparison](sql/check.sql) separately. |
| 4. Review | In a fresh session, look for cases the examples missed. | A person runs the reviewed worksheet in Snowflake and checks the actual list before any rollout. |

[CLAUDE.md](CLAUDE.md) gives Claude Code project instructions. The [reusable change request](docs/change-request.md) includes prompts, a hand-off checklist and a rollback step. No custom slash commands are required.

## What changes for a data warehouse?

- **Define the unit of work.** One delivery is a row on arrival. One business event is a tenant and event ID. Collapse identical copies. If the same key describes two different events, return CONFLICT and withhold the whole queue for review.
- **Freeze time.** The example uses June 2–8, 2026 inclusive, with UTC calendar dates. A date filter on the join keeps eligible leads with zero qualifying events.
- **Check the decision.** Compare expected and actual rows in both directions. Rank, score, badge and the counts behind each score must all match. Tenant and rank identify an output position. Sorting ties by lead ID keeps the example repeatable.
- **Separate computation from authorization.** Partitioning by tenant keeps scores separate. This worksheet displays both synthetic tenants. Any real deployment needs authenticated identities and independent warehouse access controls.

## Reproduce or extend the experiment

The [test suite](test_lab.py) exercises the six acceptance criteria, including 50 shuffled replay iterations, duplicate lead keys, a conflicting event, an opted-out lead, time boundaries, overlapping tenant IDs and threshold changes. Local tests use SQLite. I separately ran the corrected worksheet in Snowflake and observed the same five rows. This small check does not establish identical behavior for arbitrary SQL or production scale.

Try changing the demo weight from 15 to 8 in a branch. Predict the new first call before running the query. The old expectations should fail. Update them only after the business owner approves the new rule. Regenerate both examples and test again.

    python3 lab.py --sql > examples/snowsight.sql
    python3 lab.py --naive --sql > examples/before.sql
    python3 -m unittest -v

The generator accepts small, controlled examples of up to 200 rows per input. Keep customer data out of fixtures and prompts. It assumes stable ASCII identifiers, UTC dates and trusted, reviewed SQL templates. Live ingestion, backfill, model training, decay, automatic outreach and production deployment are outside this project.

## References

- Harshit Tyagi, [Spec-Driven Development with Claude Code](https://learning.oreilly.com/live-events/spec-driven-development-with-claude-code/0642572319915/0642572476106/), O’Reilly live training, and the [classroom repository](https://github.com/dswh/relay-crm-stdd). The recording and training materials are excluded.
- [Claude Code project instructions](https://code.claude.com/docs/en/memory), [Snowflake ROW_NUMBER](https://docs.snowflake.com/en/sql-reference/functions/row_number) and [set operators](https://docs.snowflake.com/en/sql-reference/operators-query).

An independent example by [Umair Moinuddin](https://github.com/umairmoinuddin). This project is unaffiliated with the training provider and is not an official Snowflake product.
