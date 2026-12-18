# Architecture

Use before a costly interface, state ownership or deployment decision. Follow established local patterns for reversible edits.

State the user outcome and the invariant at risk. Check whether an existing interface, configuration change or deletion solves it. Trace one normal path and one failure path through each credible design. Identify the owner of mutable state, resource lifetime, caller obligations and where errors become visible.

For a refactor, preserve observable contracts and prove equivalence at the boundary. For a breaking change, identify affected callers, migration order and recovery. Stop when an implementer can work against a concrete example and an independent check can distinguish correct behavior. Record only unsettled tradeoffs and the decision they affect.
