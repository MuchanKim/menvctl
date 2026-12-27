---
name: review-change
description: Review a specified code change for requirement compliance, regressions, scope, test integrity, sensitive areas, and verification gaps (plus before/after SVG diagrams when provided). Report findings without modifying the code.
---

# Review a Change

Inspect the actual diff, relevant source files, and verification output so the developer can decide whether to accept the change without reading every line of code.

When a change was just implemented in the current conversation, delegate this review to the isolated read-only `code-reviewer` subagent (`Model: "Gemini Neon (High)"` by default, or `"Gemini Neon (XHigh)"` for concurrency, persistence/migrations, security/permissions/signing, or core architecture/state-machine changes) with an objective input package in `scratch/` (base diff, `git diff --stat`, verification output, SVG files, changed file list, and original requirements — no self-justifying prose).

Use this skill directly when the user asks you to review an existing PR, branch, commit, or diff that you did not implement.

## Boundaries

- Review the specified diff, PR, or files against the original request and any agreed specification.
- If the target or comparison base would materially change the result, resolve it before reaching conclusions. Lack of a formal specification does not block review when contracts and expected behavior can be established from evidence.
- Read adjacent callers, data flow, and tests only as needed to understand the change. Do not expand into an unrelated repository-wide audit.
- Do not modify code, tests, or configuration. A review request does not authorize commits or posting external comments.

## Review Criteria

- **Requirements & scope**: Check requirement compliance, partial wiring, dead code, changes outside the authorized scope, and unnecessary abstractions or unsupported fallbacks when their concrete cost or effect can be explained.
- **Correctness, regressions & edge cases**: Trace reachable execution paths and adjacent callers. Inspect nil/empty inputs, error propagation, state transitions, resource/task lifetimes, cancellation, and concurrency hazards (actor reentrancy, `Sendable` boundaries, data races, main-actor isolation).
- **Verification & test integrity**: Evaluate whether tests actually exercise the risky changed paths. Flag weakened assertions, silently altered test expectations, mocked-away logic, or build-only "verification". Request a missing test only when the unprotected behavior and trigger can be named.
- **Sensitive areas**: Flag edits to dependencies, build/app settings (`Info.plist`, entitlements, permissions, signing), persistence schemas/migrations, or exposed secrets.
- **Evidence**: Base findings on supported inputs, current structure, and reachable execution paths. Do not present style preferences or hypothetical future requirements as defects. Distinguish problems introduced by the change from pre-existing issues, and label uncertain concerns `[Question]` with what evidence would resolve them.
- **Diagrams (when SVG files are provided)**: For each node and edge, verify whether it matches the code at its `data-ref="path:line"` (`OK` or `wrong` with the reason), and note any material behavior, error path, or state transition the diagram omits.

## Output

Start with a one-line verdict: `Verdict: Approve` / `Approve with notes` / `Needs decision` followed by a one-sentence summary.

List confirmed findings next, ordered by impact. Prefix each finding with its severity:
- `[Blocking]` — correctness bug, broken requirement, reachable regression, concurrency/data/security risk, or invalid verification that should be resolved before merge.
- `[Non-blocking]` — real improvement or minor edge case worth deciding on, but not a merge blocker.
- `[Question]` — ambiguity, trade-off, or missing context that needs the developer's call.

For each finding, provide a narrow file location (`path:line`), triggering condition and evidence, concrete impact, and the smallest viable correction direction. Do not implement the correction unless the user separately requests it.

If SVG diagrams were provided, include a compact diagram verdict section listing any wrong `data-ref` entries or material omissions (or `OK` per diagram).

If there are no valid findings, say so directly. End with the inspected and executed verification scope and any material gaps. Do not manufacture findings or imply that review proves the absence of all bugs.
