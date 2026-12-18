# Swift-Highlight 1.12.0

This release adds the line and selection commands people expect from a
code editor to `CodeTextView` and `CodeEditor`, and an indentation setting.

```swift
.package(url: "https://github.com/ThorFuchs/Swift-Highlight.git", from: "1.12.0")
```

Requirements are unchanged: Swift tools 6.4, macOS 15, iOS 18 and Linux; the
editor requires macOS 27, iOS 27 or iPadOS 27. No public API is removed or
changed. One behavior changes: Tab in a space-indented document inserts
spaces (see below).

## Line commands

New actions for menus and key commands, on macOS and iOS:

| Action | Shortcut in the editor | Effect |
| --- | --- | --- |
| `moveLinesUp(_:)` | ⌥⌘[ | Swaps the selected lines with the line above |
| `moveLinesDown(_:)` | ⌥⌘] | Swaps them with the line below |
| `duplicateLines(_:)` | | Inserts a copy below and selects it |
| `deleteLines(_:)` | | Deletes the lines with their line break |
| `joinLines(_:)` | | Joins the lines, or the current and next line, with single spaces |
| `sortLinesAscending(_:)`, `sortLinesDescending(_:)` | | Sorts the lines, numbers by value, ignoring case |

Each is one named step in the Undo menu. Apps choose their own menu
shortcuts for the commands without one.

## Selecting occurrences

`selectNextOccurrence(_:)` selects the word at the insertion point, then
adds its next occurrence to the selection on each call, wrapping around. On
macOS, `selectAllOccurrences(_:)` selects every occurrence at once, and
typing, pasting or Delete then changes all selections in one undoable step.
Matching is case sensitive; a selected word matches whole words only, so
`item` skips `items`. A text view on iOS and iPadOS has one selection, so
there the selection moves to the next occurrence instead.

## Indentation

`CodeIndentation` is `.automatic` (the default), `.tabs` or `.spaces(n)`.
Set it with `CodeTextView.indentation` or the SwiftUI modifier
`.codeIndentation(_:)`. It applies to Tab, Shift Right, Shift Left and the
indentation of new lines. `CodeIndentation.detect(in:)` reads a document's
indentation, for example for a status bar.

**Behavior change:** with automatic indentation, Tab used to insert a tab
character everywhere. It now inserts spaces up to the next indentation stop
when the lines around the insertion point are indented with spaces (four
spaces when no line is indented), and a tab when they use tabs. Makefiles
and Go files without indented lines get tabs. Set `indentation = .tabs` to
keep the old behavior.
