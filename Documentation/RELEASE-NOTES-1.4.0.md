# Swift-Highlight 1.4.0

This release adds a code editor for macOS 27 and iOS 27, incremental
highlighting for edited documents, and per-line output with line numbers and
decorations in HTML and SwiftUI.

Requirements are unchanged: Swift tools 6.4, macOS 15, iOS 18 and Linux. The
new `SwiftHighlightEditor` product requires macOS 27, iOS 27 or iPadOS 27.
No public API is removed or changed incompatibly.

## Highlights

- **New product `SwiftHighlightEditor`.** `CodeTextView` is an `NSTextView`
  on macOS and a `UITextView` on iOS on a TextKit 2 stack, with one shared
  engine. It highlights while you type.
  - Colors are rendering attributes, applied lazily as TextKit lays text
    out; they never touch the text, undo or the clipboard.
  - Highlighting runs in the background on a snapshot, so large documents
    don't block the main thread. Documents over 20,000 lines are
    highlighted around the viewport as it moves.
  - `CodeEditorView` adds a line number gutter. The SwiftUI `CodeEditor`
    reads the `CodeView` environment, and
    `CodeEditor(text:selection:language:)` binds the selection like
    `TextEditor`.
- **Incremental highlighting.** `IncrementalHighlighter` keeps an edited
  document highlighted from `NSTextStorage`-style edit reports. It
  re-highlights blocks of up to 16 lines and stops once the parser state
  converges; a keystroke costs about 0.5 ms on Linux.
- **Lines.** `SourceLines`, `HighlightResult.lines(of:)` and
  `CodeLineDecorations` describe highlighted lines and diff markers,
  including fence lists such as `{1,3-5}`.
  - HTML: `renderLines(_:result:options:)` and
    `lineCodeBlock(_:result:language:options:)` render one element per line
    with CSS-drawn line numbers and anchors.
  - SwiftUI: `CodeView` gains line numbers, line decorations, highlighted
    lines, wrapping, a copy button and a language label. On the 27 releases,
    selection spans lines.
- **Language names.** `Highlighter.canonicalLanguageName(for:)` resolves a
  name or alias. `LanguageCatalog.commonLanguageNames` is a subset for
  automatic detection, like highlight.js's common build.

```swift
.package(url: "https://github.com/ThorFuchs/Swift-Highlight.git", from: "1.4.0")
```

## Verification

CI runs the core tests on Linux x86_64 and arm64 and under Thread Sanitizer,
builds the documentation, and runs the editor tests on macOS 27 and on the
iOS 27.2 Simulator. The editor isn't verified on devices.

See the [changelog](../CHANGELOG.md) and
[SwiftHighlightEditor](../Sources/SwiftHighlightEditor/SwiftHighlightEditor.docc/SwiftHighlightEditor.md)
for details.
