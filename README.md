# Spec-driven development with Claude Code and Snowflake

[![The same lead wins with the wrong score. Count every event 20 points, Deduplicate 10 points. A duplicate reply pushes Avery over the HOT threshold.](story.png)](https://umairmoinuddin.github.io/snowflake-spec-driven-development/)

[Compare the two scoring policies](https://umairmoinuddin.github.io/snowflake-spec-driven-development/) · [Project walkthroughs](https://github.com/umairmoinuddin/umairmoinuddin/blob/main/PROJECTS.md)

**Spec-driven development · Deterministic graders · Regression testing**

Replay a duplicated CRM event and change the demo weight. The browser shows when the top lead stays the same even though its score is wrong. Run the SQL tests separately.

**Who should the sales team call first if the CRM sends the same reply twice?**

![A replay inflates Avery from 10 to 20 points above Blair at 15](preview.png)

I attended Harshit Tyagi’s O’Reilly class on spec-driven development with Claude Code. The [Relay CRM exercise](https://github.com/dswh/relay-crm-stdd) made me rethink how I start a data project. Before asking an assistant for a scoring query, I want a sales lead to tell me which name belongs at the top and what evidence would change that decision.

I built a small Snowflake example to see how a rule holds up when the business changes its mind. The names, events and scoring rules are fictional. I used AI assistance to implement the SQL and tests.

## My engineering decisions

- **Design** — I designed a CRM scoring contract that specifies how repeated events affect a lead’s score and qualification.
- **Implementation** — I implemented [regression tests](test_regressions.py) that check the scoring rules behind the ranking.
- **AI assistance** — I used AI to help implement the [SQL](sql/) and tests from the written specification.
- **What failed** — With demo bookings worth eight points, a duplicate reply doubled Avery’s score from 10 to 20 and crossed the HOT threshold. Checking only the winner hid the error.
- **Before production** — I’d require stable event IDs and compare old and new qualification decisions on a replay before changing the sales queue.

## The day the right name hid the wrong answer

Avery replied once. The CRM delivered that reply twice. Blair booked a demo. In my first scoring rule, one reply earns 10 points and one demo earns 15. A rep who trusts the first version of the query calls Avery. A rep who checks the underlying events calls Blair.

I gave the query a simple test. If I replay a message, the call list must stay the same. Counting each event once per tenant fixed the ranking. Then I changed just one business assumption. **What if a demo is worth eight points?**

| Demo value | Counting every delivery | Counting each event once | Would checking the first name catch the error? |
|---|---|---|---|
| 15 points | Avery · 20 · HOT | Blair · 15 · HOT | Yes |
| 8 points | Avery · 20 · HOT | Avery · 10 · OPEN | No |

The second result is the one I would show in a design review. Avery wins the tie with Emery by lead ID. Both queries now tell the rep to call Avery, yet one invents a second reply and incorrectly marks the lead HOT. A dashboard that tracks only the top name would look fine.

That changed how I write an acceptance test. I now ask **what must be true about the evidence behind the answer?** Here I check the tenant, rank, score, badge and event counts for every eligible lead. I keep the original policy as a regression case so the next change cannot rewrite the previous decision.

[Apply this process to another project](docs/apply-the-change.md) · [Run both policies in Snowflake](examples/integration.sql) · [Inspect the deliberate failures](evaluation.py)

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

## Change the rule without losing the original test

The [second policy](examples/spec-v2.json) lowers the demo weight from 15 to 8. The [separate expected queue](examples/expected-v2.json) keeps the original input events. Avery and Emery tie at 10, so Avery goes first by lead ID. The faulty query still puts Avery first, but awards 20 and marks the lead HOT. **Checking only the winner would miss this bug.**

    python3 lab.py --policy v2
    python3 lab.py --policy v2 --naive
    python3 lab.py --policy v2 --sql

The second command intentionally fails. Each policy must agree with the exact review text rendered by [policies.py](policies.py). Validate both the text and the independently written expected rows in review. This checks consistency, not arbitrary natural-language meaning. Duplicate lead IDs or ranks within a tenant fail before SQL generation. Both worksheets also check duplicate keys and row counts before reporting PASS.

[Run all four cases in Snowsight](examples/integration.sql) or [validate a secure view with three real Snowflake roles](docs/snowflake.md). The live GitHub workflow is opt-in and requires a configured sandbox. Push and pull request tests never connect to Snowflake.

Regenerate the SQL after an approved change. Review the secure view separately before installing it in a sandbox.

    python3 lab.py --sql > examples/snowsight.sql
    python3 lab.py --naive --sql > examples/before.sql
    python3 integration.py --generate
    python3 -m unittest -v

The generator accepts small, controlled examples of up to 200 rows per input. Keep customer data out of fixtures and prompts. It assumes stable ASCII identifiers, UTC dates and trusted, reviewed SQL templates. Live ingestion, backfill, model training, decay, automatic outreach and production deployment are outside this project.

## References

- Harshit Tyagi, [Spec-Driven Development with Claude Code](https://learning.oreilly.com/live-events/spec-driven-development-with-claude-code/0642572319915/0642572476106/), O’Reilly live training, and the [classroom repository](https://github.com/dswh/relay-crm-stdd). The recording and training materials are excluded.
- [Claude Code project instructions](https://code.claude.com/docs/en/memory), [Snowflake ROW_NUMBER](https://docs.snowflake.com/en/sql-reference/functions/row_number) and [set operators](https://docs.snowflake.com/en/sql-reference/operators-query).

An independent example by [Umair Moinuddin](https://github.com/umairmoinuddin). This project is unaffiliated with the training provider and is not an official Snowflake product.

[Compare the five project evaluations and remaining gaps](https://github.com/umairmoinuddin/applied-ai-evaluation-platform).
