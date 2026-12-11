# Swift-Highlight 1.2.0 (draft)

This minor release makes code look the same in every output format and adds
languages common in Markdown documents. Existing APIs remain source-compatible.

- **Code roles.** `CodeRole` reduces the open set of highlight scopes to 25
  fixed roles through one canonical table. `HighlightResult.roleRuns()`, HTML
  role classes (`HTMLHighlightRenderer(roleClassPrefix:)`) and role-based Apple
  themes (`HighlightTheme(…, roleStyles:)`) all use that table, so one palette
  can drive CSS, attributed text, SwiftUI and other renderers.
- **HTML class fallback.** Each span lists the scope and its dot ancestors:
  `title.function` renders as `class="hljs-title hljs-title-function"`.
  Existing classes are kept; exact HTML strings change.
- **Text views.** `forEachStyledRun(theme:offset:_:)` restyles a range of an
  existing text storage without a new attributed string.
  `attributedText(for:theme:)` returns a Foundation `AttributedString`.
- **Budgets.** An optional `HighlightBudget` caps input length and parser
  steps per call and returns plain text when exceeded.
- **Languages.** LaTeX, Elixir, Julia, GraphQL and Protocol Buffers are ported
  from highlight.js 11.11.1 and checked against reference fixtures. Mermaid is
  an original grammar; Terraform (HCL), Vue, Svelte and Zig are ports of
  permissively licensed highlight.js plugins. These five are excluded from
  automatic detection.

```swift
.package(url: "https://github.com/ThorFuchs/Swift-Highlight.git", from: "1.2.0")
```

The `markdown` grammar is lexical, not cmark-accurate, and not chunk-safe.
Step budgets are cooperative and can't interrupt a single regex match. See the
[changelog](../CHANGELOG.md), [third-party notices](../THIRD_PARTY_NOTICES.md)
and [fixture provenance](FIXTURE-PROVENANCE.md).
