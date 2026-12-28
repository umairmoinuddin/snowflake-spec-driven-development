# How I would apply the Relay change to another project

Start a review with a pair of outcomes that look identical to the end user. Ask someone who owns the decision what evidence would make one of them wrong.

## Walk through one change in five minutes

1. **Agree on the examples.** At 15 points per demo, Blair should lead. At eight, Avery should lead with exactly one reply. Write both expectations before editing the transformation. Keep the original example.
2. **Make the defect visible.** Run `python3 lab.py --policy v2 --naive`. The expected first row contains Avery, 10, OPEN and one reply. The unexpected row contains Avery, 20, HOT and two replies. A nonzero exit is intentional.
3. **Fix only the cause.** In [the query](../sql/queue.sql), collapse identical event deliveries and reject inconsistent payloads for one tenant and event ID. Keep tenant and lead keys in the join. Run `python3 lab.py --policy v2` and compare the five rows. A new business rule gets its own expected answers.
4. **Test the test.** Run `python3 evaluation.py`. For each policy it checks the correct result and introduces six faults separately. Replay, reversed ties, ignored consent, a missing tenant condition, a shifted date boundary and a bad badge must each trigger a discrepancy. If a fault slips through, add a counterexample before approving the change.
5. **Rehearse the handoff.** Run [the four-case worksheet](../examples/integration.sql). Ask a reviewer to explain why the replay checks say PASS. They pass only when the observed errors match the predicted errors. If the policy owner rejects the new queue, leave v1 in place and retain v2 as an experiment.

## Use the same review in a different system

| Project | The output looks plausible | What I would check before accepting it |
|---|---|---|
| [Voice support](https://github.com/umairmoinuddin/livekit-customer-360) | “Don't cancel my order, just track it” contains the word cancel. | Ask for tracking, then request a real cancellation. Only the second should suggest human support. Test expired delivery information separately. |
| [Policy retrieval](https://github.com/umairmoinuddin/scoped-rag-eval) | The assistant cites the correct policy title. | Change the active revision to finance-only. A staff member must lose access even after a cache hit on the older version. |
| [Incident agent](https://github.com/umairmoinuddin/snowflake-incident-investigator) | The agent recommends review. | Distinguish a verified ambiguous case from a timeout. A timeout must never earn task success for guessing REVIEW. |
| [Imaging benchmark](https://github.com/umairmoinuddin/imaging-model-tradeoffs) | A batch processes more images per second. | Compare p95 response time, score changes and external evidence before selecting a model. A throughput gain alone cannot establish fitness for use. |

## Watch the change after review

The optional [sandbox runner](snowflake.md) tags its session relay_integration. Use [query history](../examples/query-history.sql) to compare elapsed time, bytes scanned, queueing and execution failures over comparable loads. A successful SQL execution can still return a wrong answer. Keep the semantic comparison alongside runtime metrics. Snowflake limits the history before tag filtering, so missing rows are not evidence of zero failures. The interactive worksheet does not set this tag.

For your own project, copy [the change request](change-request.md). Record a business owner, one approved example, one change, one counterexample, the evidence to monitor and a rollback decision. Do not automate outreach or promotion from this exercise.
