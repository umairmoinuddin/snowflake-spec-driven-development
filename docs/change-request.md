# Reusable change request

Copy this page into your issue tracker and answer the first four prompts before editing SQL.

- Who acts on the output and what mistake would change their decision?
- What is one output row? Define the tenant key, business key, duplicate rule, time zone, cutoff and late-update policy.
- Which inputs must be withheld? Specify the role, consent rule and behavior on missing or conflicting evidence.
- Name a counterexample with the expected rows written independently of the SQL. Identify the person who accepts the trade-off.

## Claude Code prompts

**Align** — Read the business request and current spec. Ask the single question most likely to change the first row. Wait for my answer.

**Specify** — Write one concrete example, its expected rank, its score explanation and one situation where we should stop. Show how you will test the disagreement. Wait for approval.

**Build** — Add a failing public-output test. Show the failure. Make the minimum change and run the tests again. Leave my approved answers unchanged. Produce a read-only worksheet for me to review.

**Review in a fresh session** — Compare the diff with the approved example. Check time boundaries, replay, tenant isolation, consent, conflicting events and deterministic ties. Report evidence and unresolved assumptions. Do not edit or connect to a warehouse.

## Hand-off

Record the policy version, commit, failing case, passing output, reviewer, outstanding risk and next decision. Keep account identifiers, query IDs and cost evidence in a private run log. A passing fixture does not authorize production rollout. Revert the change in Git and re-run the previous approved checks if the ranking changes unexpectedly.
