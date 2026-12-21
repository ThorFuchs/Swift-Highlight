# Swift-Highlight 1.15.0

This release fixes three data-integrity problems in the editor: a visible
Undo that left a `CodeEditor`'s text binding behind, an Undo from before a
reload that could edit the reloaded text, and a stale completion list that
could delete text. It also fixes a crash on Undo after a completion.

```swift
.package(url: "https://github.com/ThorFuchs/Swift-Highlight.git", from: "1.15.0")
```

Requirements are unchanged: Swift tools 6.4, macOS 15, iOS 18 and Linux; the
editor requires macOS 27, iOS 27 or iPadOS 27. No public API is removed.
`CodeTextView.replaceText(in:with:actionName:)` returns `false` when no edit
took place. Additions are listed below.

## Undo, Redo and reload (`SwiftHighlightEditor`, #45)

- A `CodeEditor` writes each committed edit to its binding once, including
  Undo and Redo. Texts are compared by UTF-8 bytes, so NFC and NFD are told
  apart, and marked text stays in the view until it is committed.
- Text that the binding gets from outside removes the view's own Undo and
  Redo steps, which referred to the old text. Steps that other views or the
  app registered with the window's undo manager stay.
- A reload during a composition waits until it is committed or cancelled.

| API | Effect |
| --- | --- |
| `codeEditorDocument(_:)` | Names the document and its loaded version. A change (reload, document switch) starts a new undo history even when the text reads the same; saves and the editor's own edits keep it. |
| `CodeTextView.loadText(_:)` | Shows new text as a newly loaded document and removes the view's Undo and Redo. |
| `CodeTextView.resetUndoHistory()` | Removes the view's Undo and Redo steps only. |

## Completion and Undo (`SwiftHighlight`, `SwiftHighlightEditor`, #42, #43)

A `CodeCompletionList` belongs to the text and insertion point it was
requested for and accepts nothing once stale (`isStale`,
`isCurrent(text:insertionPoint:)`, `accept(text:insertionPoint:)`).
Accepting a completion, inserting a snippet and `replaceText` are one native
edit and one undo step, so Undo no longer raises `NSRangeException` on
macOS. See the [changelog](../CHANGELOG.md) for details.

## Verification

CI on `50d849f`, the head of PR 46 that merged as `e90624f`: macOS 27.0.1
(Xcode 27.2, arm64) including the iOS 27 Simulator editor tests, Linux
x86_64 and arm64, Thread Sanitizer, documentation and API breakage passed.
The new hosted macOS `CodeEditorHistoryTests` cover Undo and Redo through
the binding, reloads with and without pending Redo, a second document in one
window, mirrored views, NFD bytes and compositions. WebAssembly and static
Linux were not re-run for this release.
