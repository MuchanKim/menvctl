---
name: swift-conventions
description: Apply personal Swift naming, ownership boundary, comment, API, concurrency, SwiftUI, and testing conventions when implementing or reviewing Swift code and tests. Use only for Swift changes; defer to more specific project instructions and existing local style.
---

# Swift Conventions

Follow the project's configured Swift language version, concurrency settings, architecture, and local style. This skill defines naming, file/extension boundaries, comments, and design conventions; it does not select architecture or add compatibility code.

Apply these conventions to declarations being added or modified. Do not reorder or rewrite otherwise untouched code solely for conformance.

## Design References

- When creating or materially changing a reusable Swift API, service boundary, or public call site, read [Swift API Design](references/swift-api-design.md).
- When implementing or reviewing SwiftUI views, components, state flow, identity, or performance-sensitive structure, read [SwiftUI Design](references/swiftui-design.md).
- When implementing or reviewing async APIs, task lifetimes, cancellation, actor isolation, or cross-isolation data transfer, read [Swift Concurrency Design](references/swift-concurrency-design.md).
- When deciding test coverage or writing or reviewing Swift tests, fixtures, or test doubles, read [Swift Testing Guide](references/swift-testing-guide.md).
- When concrete examples would clarify component customization, View decomposition, or service boundaries, read the matching section of [Swift Golden Examples](references/swift-golden-examples.md).
- Read only the references relevant to the current change. Do not redesign unrelated existing code for conformance.

## Organization Principles

- Keep declarations with the same role together, and place a new declaration with its related group instead of appending it mechanically.
- Prefer clear naming, cohesive types, and small scopes over section-banner comments.

## Role Naming

- Name a type for its responsibility, not its containing folder. Apply a project's architectural suffix only to types performing that role; a port, value, or error inside a `UseCase` folder is not itself a use case.
- Name identity protocols as nouns and capability protocols with `able`, `ible`, or `ing`, such as `Geocoding`. Name concrete implementations for their role and meaningful specialization, such as `NaverGeocoder`; name the injected dependency for its role, such as `geocoder`.
- Keep `Service`, `Manager`, and similar suffixes only when they clarify the actual abstraction. Do not stack technical suffixes or introduce pass-through types merely to make filenames uniform.
- Keep the primary type and filename aligned. Rename references and test doubles consistently within the authorized scope; do not migrate unrelated APIs.

## Extensions

- Decide responsibility boundaries before file boundaries. Extensions organize or adapt the same type; they do not create independent ownership or isolate state.
- Prefer the same file for tightly coupled implementation and helpers. Use an extension when it clarifies a conformance, constrained API, conversion, or other cohesive capability; do not wrap every method in an extension.
- Use a separate extension file when a cohesive capability or dependency boundary benefits from separate placement, such as UI presentation of a domain value or conversion from an external DTO. Do not split solely by line count.
- Name a conformance file `Type+Protocol.swift`; name another extension file `Type+SpecificRole.swift`, such as `PinCategory+Icon.swift`. Avoid vague suffixes such as `Helpers`, `Extensions`, or `Part2`.
- Do not widen `private` or `fileprivate` solely to move code across files. Same-file extensions can access the type's private members; a separate file is a different access-control boundary.
- If behavior needs its own state, dependencies, or task lifetime, evaluate a separate type rather than distributing a large type across extensions. Introduce it only when the current responsibility requires it.
- Preserve initializer availability, access control, actor isolation, and protocol conformance semantics when moving declarations.

## Comments

Write comments for **Why, Invariants, and Boundaries** — never to restate what the code already says.

- **Language**: Follow project-level instructions or the repository's established comment language first. When unspecified, default to concise, neutral English technical prose (keep Korean-specific domain or UI terms only when translation would obscure meaning).
- **Type summary (`///`)**: Add a 1–2 line doc comment only when the type's name and signature do not make its responsibility or ownership boundary clear. Do not add boilerplate summaries that merely restate the type name.
- **Inline context (`//`)**: Document only non-obvious constraints that cannot be inferred from the code:
  - Ordering or state invariants: `// Record in-flight state before await to prevent duplicate requests.`
  - Concurrency, SwiftUI identity, or lifecycle assumptions
  - External API/SDK workarounds and deliberate trade-offs
- **Avoid noise and drift**: Do not add `// MARK:` banners, mechanical per-function summaries, or change-log comments. Whenever an edit makes a nearby comment inaccurate, update or remove that comment in the same change.
