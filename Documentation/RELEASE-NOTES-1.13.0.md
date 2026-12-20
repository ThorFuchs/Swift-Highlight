# Swift-Highlight 1.13.0

This release lets a `CodeEditor` be one block of a longer document, for
block editors that edit one block at a time (such as the MarkDocs Native
editor).

```swift
.package(url: "https://github.com/ThorFuchs/Swift-Highlight.git", from: "1.13.0")
```

Requirements are unchanged: Swift tools 6.4, macOS 15, iOS 18 and Linux; the
editor requires macOS 27, iOS 27 or iPadOS 27. No public API is removed or
changed, and nothing changes for editors that don't opt in.

## Editor embedding (`SwiftHighlightEditor`, opt-in)

| Modifier | Effect |
| --- | --- |
| `codeEditorSizing(.fitsContent)` | The editor is as tall as its text and doesn't scroll vertically; scroll wheel events and caret scrolling go to the enclosing scroll view. |
| `codeEditorBoundary(_:)` | Reports Up on the first visual line and Down on the last (with the caret's UTF-16 column), Escape and Command-Return. Return true when the host handled it; the editor then doesn't move its caret. Completion lists and marked text keep their keys. macOS only; iOS reports nothing yet. |
| `codeEditorFocus(_:)` | Focuses the editor and selects a UTF-16 range (or places the insertion point) once per request, and scrolls it into view. |

The AppKit view exposes the same as `CodeEditorView.sizesToFitContent` and
`CodeTextView.boundaryHandler`.

## Verification

CI on the release commit's parent `1cade4c`: macOS, Linux x86_64 and arm64,
Thread Sanitizer and documentation passed. The MarkDocs block editor
(MarkDocs PR 199) builds and passes its tests against `1cade4c`. WebAssembly
and static Linux were not re-run for this release.
