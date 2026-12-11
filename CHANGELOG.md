# Changelog

## Unreleased

## 1.2.0 (proposed)

- Add `CodeRole`, a closed set of 25 semantic roles, and the canonical
  `CodeRole.scopeTable`. Roles resolve with the same innermost-scope,
  dot-ancestor, outer-scope rule as Apple theme lookup. Add
  `HighlightResult.roleRuns()` and `HighlightToken.role`.
- HTML: every scope span now lists its dot ancestors, so `title.function`
  renders as `class="hljs-title hljs-title-function"` and rules for
  `hljs-title` also match function names. Existing classes are kept.
  `HTMLHighlightRenderer(roleClassPrefix:)` adds a role class such as
  `vm-code-function` to each token. Output strings change; code that compares
  exact HTML must be updated. Code-card CSS keeps `variable.language` (`this`,
  `self`) in the keyword colour now that it also carries `hljs-variable`.
- Apple: `HighlightTheme` gains `roleStyles` and
  `init(foregroundColor:backgroundColor:font:roleStyles:)`; adaptive themes
  combine role styles. Add `HighlightResult.forEachStyledRun(theme:offset:_:)`
  to restyle part of an existing text storage, and
  `HighlightResult.attributedText(for:theme:)` for a Foundation
  `AttributedString`.
- Add an optional per-call `HighlightBudget` (maximum UTF-16 length and a
  cooperative parser-step limit shared with embedded languages) through new
  `highlight(_:as:ignoreIllegals:continuation:budget:)` and
  `highlightStrict(_:as:ignoreIllegals:budget:)` overloads. An exceeded budget
  returns plain text with `HighlightResult.budgetExceeded` set.
- Add grammars ported from highlight.js 11.11.1: `latex` (`tex`), `elixir`
  (`ex`, `exs`), `julia`, `graphql` (`gql`) and `protobuf` (`proto`), with
  23 reference fixtures. Registering `graphql` enables the existing embedded
  GraphQL template highlighting in JavaScript and TypeScript. These five
  grammars take part in automatic detection, so `highlightAuto` considers
  more candidates and can return a different language than before.
- Add an original `mermaid` (`mmd`) grammar and ports of the highlight.js
  plugins `terraform` (`tf`, `hcl`, MIT), `vue` (CC0-1.0), `svelte` (MIT) and
  `zig` (MIT). These five are excluded from automatic detection; license texts
  are in `Licenses/`. `CodeRole` maps Zig's non-standard `numbers` scope to
  `number`.
- Document that the `markdown` grammar is lexical, not cmark-accurate, and not
  chunk-safe. `highlight-bench` gains built-in `markdown`, `latex` and
  `mermaid` samples.

## 1.1.0

- Add optional SwiftUI code cards, portable HTML cards, and a command-line
  exporter for HTML and macOS PNG output.
- Add ten original language examples and a reproducible image gallery.
- Document all five library products and extend the WASI consumer smoke test
  to cover HTML code cards.

## 1.0.2

- Expand DocC API guidance and add verified examples for language detection,
  incremental highlighting, custom grammars, HTML, and Apple themes.
- Add a Swift Package Index documentation configuration for all three library
  products and check documentation examples in continuous integration.

## 1.0.1

- Replace identified literary quotations and a named example in three test
  fixtures with neutral text, preserving reference-checked syntax coverage.
- Use NSLock-protected registry state on Linux so targeted concurrency paths can
  be checked by Thread Sanitizer; record the measured contention trade-off.
- Add repeated Linux Thread Sanitizer checks and document fixture provenance,
  historical limitations, and the 1.0.0 release status.

## 1.0.0

- Import the HighlightKit history and the pinned highlight.js-derived catalog.
- Separate the Swift core, safe HTML output, and Apple attributed-text output.
- Add strict diagnostics, source-bound tokens, and UTF-16 range validation.
- Add WASI Preview 1 consumer smoke coverage and reproducible fixture checks.
- Provide DocC documentation, contribution guidance, and release checks.

Historical HighlightKit release notes are preserved in
[the upstream changelog](Documentation/UPSTREAM-CHANGELOG.md).
