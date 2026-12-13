# Swift-Highlight 1.5.0

> **Use [1.5.1](RELEASE-NOTES-1.5.1.md).** The `1.5.0` tag points by mistake
> to the 1.4.0 commit and doesn't contain the changes below.

This release turns `SwiftHighlightEditor` into a fuller code editor:
bracket closing and matching, line commands, code folding, invisible
characters and a page guide. It also adds an overlay API for semantic
highlights and diagnostics, so a language server can draw into the editor.

Requirements are unchanged: Swift tools 6.4, macOS 15, iOS 18 and Linux; the
editor requires macOS 27, iOS 27 or iPadOS 27. No public API is removed or
changed incompatibly. The new editing features are on by default where noted
below and can be turned off per view or through SwiftUI modifiers.

## Highlights

- **Brackets.** `CodeTextView` closes brackets and quotes and outlines the
  bracket next to the insertion point and its partner (`closesBrackets`,
  `highlightsMatchingBrackets`, both on by default). A selection is
  wrapped, a closing character types over its partner, and Return between
  a pair such as `{}` puts the closing bracket on its own line. Brackets in
  strings and comments are left alone, using the highlighter's tokens.
- **Line commands.** `toggleComment(_:)` (⌘/) comments lines with the
  language's syntax; `indentLines(_:)` (⌘]) and `outdentLines(_:)` (⌘[)
  shift them by the document's detected indentation unit. On macOS they're
  responder actions for app menus; on iOS, key commands for hardware
  keyboards.
- **Code folding.** Indented blocks fold from disclosure marks in the line
  number gutter (`allowsFolding`, on by default), for every language
  without a parser. Folded text stays in the document for copying, undo,
  search and bindings; TextKit 2 just doesn't lay it out. `fold(_:)`,
  `unfold(_:)` and `unfoldAll(_:)` are actions for app menus.
- **Invisible characters and page guide.** `showsInvisibleCharacters` and
  `pageGuideColumn`, both off by default.
- **Semantic highlights and diagnostics.** New `SemanticHighlight` and
  `CodeDiagnostic`, independent of any language server.
  `CodeTextView.semanticHighlights` draws scopes over the syntax colors;
  `CodeTextView.diagnostics` draws wavy underlines, gutter marks and,
  optionally, inline messages. Both follow edits. `addEditObserver(_:)`
  reports each edit's exact range, for forwarding edits to a server
  incrementally. [Swift-LSP](https://github.com/ThorFuchs/Swift-LSP)'s
  `SwiftLSPEditor` module uses this API to connect the editor to
  `sourcekit-lsp`.
- **SwiftUI.** `codeBracketClosing(_:)`, `codeBracketMatching(_:)`,
  `codeFolding(_:)`, `codeInvisibleCharacters(_:)`,
  `codePageGuide(column:)`, `codeSemanticHighlights(_:)`,
  `codeDiagnostics(_:)` and `onCodeEdit(perform:)` configure `CodeEditor`.

```swift
.package(url: "https://github.com/ThorFuchs/Swift-Highlight.git", from: "1.5.0")
```

## Verification

The bracket, line command, folding and overlay logic lives in the core
module and is tested on Linux, including under Thread Sanitizer. CI runs the
editor tests on macOS 27 and on the iOS 27.2 Simulator. The editor isn't
verified on devices.

See the [changelog](../CHANGELOG.md) and
[SwiftHighlightEditor](../Sources/SwiftHighlightEditor/SwiftHighlightEditor.docc/SwiftHighlightEditor.md)
for details.
