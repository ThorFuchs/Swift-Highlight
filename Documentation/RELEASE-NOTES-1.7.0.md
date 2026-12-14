# Swift-Highlight 1.7.0

This release lets the editor visit the tab stops of a snippet with Tab, so
a completion such as `\frac{${1:a}}{${2:b}}` fills in argument by argument.

```swift
.package(url: "https://github.com/ThorFuchs/Swift-Highlight.git", from: "1.7.0")
```

Requirements are unchanged: Swift tools 6.4, macOS 15, iOS 18 and Linux; the
editor requires macOS 27, iOS 27 or iPadOS 27. No public API is removed or
changed incompatibly; everything below is an addition.

## Snippet tab stops

- After a snippet is inserted, from an accepted completion or by the app,
  Tab selects its next tab stop and, after the last one, `$0` or the end of
  the snippet; Shift-Tab selects the previous stop. On iPad and iPhone this
  works with a hardware keyboard.
- Typing in a stop grows or shrinks it and moves the stops after it. Typing
  outside the current stop, moving the selection out of the snippet or
  Escape ends the tab stops, and Tab inserts a tab again.
- Apps insert their own snippets, for example from a command palette, with
  `CodeTextView.insertSnippet(_:)` and `insertSnippet(_:replacing:)`, or with
  `.codeSnippetInsertion(_:)` and a `CodeSnippetInsertion` on a SwiftUI
  `CodeEditor`. The edit reaches the text binding like typing and can be
  undone.
- The platform-neutral model is in `SwiftHighlight`: `CodeSnippetSession`
  follows edits as `NSTextStorage` reports them,
  `CodeSnippet.expansion(of:)` separates a snippet's final position `$0`
  from its tab stops, and `CodeCompletionList.acceptedSnippet()` returns the
  tab stops of an accepted completion.

See the [changelog](../CHANGELOG.md) for details.
