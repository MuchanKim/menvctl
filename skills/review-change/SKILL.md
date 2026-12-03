---
name: review-change
description: Review a specified code change for requirement compliance, regressions, scope, test integrity, and verification gaps (plus before/after SVG diagrams when provided). Report findings without modifying the code.
---

# Review a Change

Inspect the actual diff and relevant execution paths so the user can decide whether to accept the change without reading every line of code.

## Boundaries

- Review the specified diff, PR, or files against the original request and any agreed specification.
- If the target or comparison base would materially change the result, resolve it before reaching conclusions. Lack of a formal specification does not block review when contracts and expected behavior can be established from evidence.
- Read adjacent callers, data flow, and tests only as needed to understand the change. Do not expand into an unrelated repository-wide audit.
- Do not modify code, tests, or configuration. A review request does not authorize commits or posting external comments.

## Review Criteria

- **Requirements & scope**: Check requirement compliance, correctness, reachable regressions, and preserved interfaces. Flag unmet or partially met requirements, changes outside the authorized scope, and unnecessary abstraction or unsupported fallbacks when their concrete cost or effect can be explained.
- **Verification & test integrity**: Evaluate whether tests actually cover the risky changed paths. Flag weakened assertions, silently altered test expectations, or unrequested changes to dependencies, build settings, permissions, or entitlements. Request a missing test only when the unprotected behavior can be identified.
- **Evidence**: Base findings on supported inputs, current structure, and reachable execution paths. Do not present style preferences or hypothetical future requirements as defects. Distinguish problems introduced by the change from pre-existing issues, and label uncertain concerns with what evidence would resolve them.
- **Diagrams (when SVG files are provided)**: For each node and edge, verify whether it matches the code at its `data-ref="path:line"` (`OK` or `wrong` with the reason), and note any material behavior or edge the diagram omits.

## Output

Start with a one-line verdict: `Verdict: Approve` / `Approve with notes` / `Needs decision` followed by a one-sentence summary.

List confirmed findings next, ordered by impact. Prefix each finding with its severity:
- `[Blocking]` — correctness bug, broken requirement, regression, security/data risk, or invalid verification that should be resolved before merge.
- `[Non-blocking]` — real improvement or minor edge case worth deciding on, but not a merge blocker.
- `[Question]` — ambiguity, trade-off, or missing context that needs the developer's call.

For each finding, provide a narrow file location, triggering condition and evidence, concrete impact, and the smallest viable correction direction. Do not implement the correction unless the user separately requests it.

If SVG diagrams were provided, include a compact diagram verdict section listing any wrong `data-ref` entries or material omissions (or `OK` per diagram).

If there are no valid findings, say so directly. End with the inspected and executed verification scope and any material gaps. Do not manufacture findings or imply that review proves the absence of all bugs.
