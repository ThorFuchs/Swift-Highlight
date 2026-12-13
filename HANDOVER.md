# Handover: Typst grammar (Swift-Highlight)

State as of 13 December 2026. Branch `handover/swift-typst` equals `claude/typst-grammar` (PR #22, CI green, mergeable). Not merged to `main`.

Full context (Swift-Typst session API, TypstDocs IDE): see `HANDOVER.md` on branch `handover/swift-typst` in `ThorFuchs/Swift-Typst`.

## Done
- `Sources/HighlightKit/Languages/Typst.swift`: `LanguageCatalog.typst` (alias `typ`, no autodetect). Markup (headings, strong/emph, lists, labels, refs, links, raw), code mode after `#` (keywords, calls, fields, named args, operators, nested content/code blocks), math, nested block comments.
- Registered in `LanguageCatalog.swift`; opt-in list in `ThirdPartyGrammarTests.swift`; 7 tests in `Tests/HighlightKitTests/TypstTests.swift`; README (76 languages) and CHANGELOG (Unreleased, planned 1.6.0).

## Notes
- Concatenated regexes must be wrapped in `.re(...)`.
- The engine splits a parent scope around nested tokens (e.g. `"section:= Introduction "`, `"section>symbol:<intro>"`); tests expect this.
- For exact highlighting TypstDocs can instead use `TypstSession.semanticTokens()` from Swift-Typst (parser-based) via `.codeSemanticHighlights`.

## Next
- Merge PR #22 (owner), release 1.6.0 (owner).
- Planned for TypstDocs: completion popup and hover UI in `CodeEditor`.

## Build and test
`swift test` (Swift 6.4.2). At handover: 382 tests green on Linux.
