# Swift-Highlight 1.8.0

This release lets the editor show diffs and change bars: the gutter can show
labels of the app's choosing instead of line numbers, and marks where lines
were deleted.

```swift
.package(url: "https://github.com/ThorFuchs/Swift-Highlight.git", from: "1.8.0")
```

Requirements are unchanged: Swift tools 6.4, macOS 15, iOS 18 and Linux; the
editor requires macOS 27, iOS 27 or iPadOS 27. No public API is removed or
changed incompatibly; everything below is an addition.

## Gutter labels

- `CodeEditorView.lineNumberLabels` on macOS, and `CodeTextView.lineNumberLabels`
  and `CodeEditorView.lineNumberLabels` on iOS and iPadOS, show one label per
  line instead of its number, such as the old and new numbers of a unified
  diff, or none on the filler lines of a side-by-side diff. The gutter widens
  for the longest label; `nil` shows line numbers again.

## Deleted lines

- `CodeLineDecorations.deletions` holds the places where lines were deleted,
  by the 1-based line after them; one past the last line means the end of the
  text. The editor's gutter draws a red wedge there, so change bars against a
  base text show deletions as well as added and changed lines.
- `CodeLineDecorations(highlightedLines:diffMarkers:deletions:)` creates
  decorations with deletions; the existing initializer stays as it was.
  Only the editor shows deletions; `CodeView` and HTML output ignore them.

## Semantic highlights with palette themes

- A semantic highlight whose scope has no style of its own in the theme now
  takes the style of the scope's `CodeRole`. Themes made from a `CodePalette`
  style only roles, so semantic highlights from a language server are now
  colored in them too.

See the [changelog](../CHANGELOG.md) for details.
