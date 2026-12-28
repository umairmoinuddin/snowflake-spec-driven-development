# Working agreement

This is a synthetic teaching example. The user owns the business rules.

1. Read spec.json and examples/relay.json before editing. Explain who should be first and why. Ask about ambiguous rules. Stop for the owner's decision on changed weights, eligibility, window or scope.
2. Propose one observable change and an independent expected result. Never regenerate expected rows from the implementation. Keep the intentional negative control.
3. Add a failing test first. Record the mismatch. Implement the smallest change in sql/queue.sql or lab.py. Change the policy and expected result only when explicitly requested.
4. Regenerate both SQL files using the README commands. Run python3 -B -m unittest -v and python3 -B lab.py. Review the diff and summarize outstanding risks.

Use local tools only. Never retrieve credentials, run a live query, publish, change grants or contact leads. A person runs the reviewed worksheet in a sandbox. Real customer inputs are out of scope.

For additional scoring policies, preserve the v1 regression scenario. Review both versions and their independent expected answers. Run python3 integration.py --generate with the worksheet commands. Never run the optional live job from an agent session.
