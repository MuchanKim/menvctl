---
name: blast-radius
description: Analyze what a proposed or existing code change could break elsewhere before it ships, going beyond surface-level grep to uncover hidden downstream dependencies and proving safety with real code or tests. Use before modifying shared modules, public interfaces, persistence/schemas, concurrency primitives, or build/config files, or whenever the user asks "what could this break" or requests a blast-radius check.
---

# Blast Radius

Find what a change can actually break elsewhere before it ships — and prove safety with real execution rather than prose.

Listing direct callers via `grep` is only the starting line. Your job is to uncover hidden breakages that simple text searches miss, separate real risks from false alarms, and verify critical assumptions by running code or tests.

## When to Use

- Before or right after changing shared code, public APIs, protocols/types, persistence schemas, concurrency/actor boundaries, or build/app configuration.
- When reviewing a small-looking diff that touches high-leverage plumbing.

## Procedure

### 1. Read the Real Contract Change
- Inspect the full diff (or proposed edit) and list what actually changes: inputs, preconditions, postconditions, error types, side effects, timing/ordering, thread/actor isolation, and serialized formats.
- Do not stop at lines touched; note what callers implicitly relied on before this change.

### 2. Find the "One Fact"
- Most changes that look scary are either safe or broken because of one underlying invariant (e.g., *"this cache key is only read within a single actor turn"*, *"the migration only runs on fresh installs"*).
- Hunt for that decisive fact first — confirming it eliminates whole classes of false positives, and disproving it exposes the real bug immediately.

### 3. Look Where Grep Stops
For broad codebases, delegate the read-only sweep to the `research` subagent so the main conversation stays clean. Check every non-obvious channel:
- **Dynamic & indirect paths**: reflection, notifications, KVO, SwiftUI `Environment` / `PreferenceKey`, protocol conformances, default arguments, string-keyed lookups (`UserDefaults`, `Info.plist`, SQLite columns, JSON keys).
- **Lifecycle & concurrency**: background tasks, timers, `NWPathMonitor`/delegates, actor reentrancy across `await`, task cancellation, app termination/relaunch.
- **Persistent state & upgrades**: data written by older versions of the app still on disk; downgrade/upgrade compatibility.
- **Configuration & external boundaries**: entitlements, CI/release scripts, pinned dependency source code when the change relies on library behavior.

### 4. Prove It With Real Code
- Never write "this looks safe" when you can verify it.
- Run targeted existing tests, a focused build (e.g., strict concurrency checks), or a minimal reproducible command/test case that exercises the risky downstream path.
- If a downstream path cannot be executed locally (real device, OS background scheduler, external service), mark it explicitly as `미확인` with the exact condition needed to verify it.

### 5. Report Honestly
Keep the report crisp and actionable, grouped into three parts:

1. **Confirmed Risks** (realistic probability + concrete failure cost):
   - Exact `path:line`, triggering condition, what breaks, and how to mitigate or guard it.
2. **Cleared Concerns** (looked risky, proved safe):
   - The decisive fact with `path:line` citation or executed test/command proof.
3. **Unverified Gaps**:
   - Paths that could not be proven by execution and what remains for real-device or runtime verification.

Do not pad the report with hypothetical future requirements or speculative risks without a reachable execution path.
