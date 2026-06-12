# Core Beliefs — Agent-First Operation

**Summary**: How agents (and humans) work in this repo: specs steer, types
constrain, gates verify, docs route.

1. **Specs before code.** Every behavior change starts in `specs/` (Spec Kit).
   If the spec is wrong, fix the spec first — code follows.
2. **The harness is binding.** `.harness/*.yml` rules are enforced by
   `scripts/validate_harness.py`; a red validator blocks merge exactly like a
   red test.
3. **Types are the contract.** If data crosses a boundary untyped, that is a
   bug even when it works. Add the schema/DTO first, then the feature.
4. **Verification before assertion.** Never claim done without running the
   matching gates (see AGENTS.md → Verification). Evidence over confidence.
5. **Docs are routing tables, not encyclopedias.** AGENTS.md stays ≤ ~100
   lines; depth lives in `docs/` with progressive disclosure (summary → key
   decisions → details → pointers).
6. **Decisions are durable.** Anything a future agent could "helpfully" undo
   (model pins, schema strategy, fallback topology) goes in `DECISIONS.md`
   with rationale.
7. **Entropy is fought continuously.** Stale docs, duplicated helpers, and
   pattern drift are bugs — record them in
   [../exec-plans/tech-debt-tracker.md](../exec-plans/tech-debt-tracker.md)
   and clean opportunistically.
