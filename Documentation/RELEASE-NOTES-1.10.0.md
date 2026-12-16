# Swift-Highlight 1.10.0

This release lets apps change the editor's text as one undoable step, for
find and replace across a project, quick fixes and refactorings in editors
such as TypstDocs, and adds a quick-fix menu for diagnostics.

```swift
.package(url: "https://github.com/ThorFuchs/Swift-Highlight.git", from: "1.10.0")
```

Requirements are unchanged: Swift tools 6.4, macOS 15, iOS 18 and Linux; the
editor requires macOS 27, iOS 27 or iPadOS 27. No public API is removed or
changed incompatibly; everything below is an addition.

## Replacing text

- `CodeTextView.replaceText(in:with:actionName:)` replaces a UTF-16 range
  through the same path as typing: the delegate, a `CodeEditor`'s text binding
  and `onCodeEdit(perform:)` see the edit, and it is one step in the Undo
  menu, named by `actionName` (such as "Replace All"). On macOS it doesn't
  join the typing before or after it. The new text is selected and scrolled
  to. A range outside the text changes nothing and returns `false`.
- SwiftUI: `.codeTextReplacement(_:)` applies a `CodeTextReplacement` once,
  like `.codeSnippetInsertion(_:)`. With `expecting:` it only replaces when
  the range still holds that text, so a replacement computed from an older
  text is dropped instead of changing the wrong characters.

## Quick fixes

- `CodeFix` (in `SwiftHighlight`) is a change that resolves a diagnostic: a
  title for a menu, `isPreferred` for the fix most likely meant, and edits
  that must not overlap. `applied(to:)` returns the changed text and
  `combinedEdit(in:)` the fix as one replacement.
- `CodeTextView.fixProvider` (SwiftUI: `.codeFixes(provider:)`) is a
  `CodeFixProvider`: given the text and the diagnostics at a place, it returns
  their fixes, for example from a language server's `textDocument/codeAction`.
  ⌘. sends the new `showFixes(_:)` action, which asks for the fixes at the
  insertion point and shows them in a menu at the caret; choosing one applies
  it. On macOS the context menu over a diagnostic starts with "Show Fixes".
- `CodeTextView.applyFix(_:)` applies a fix through
  `replaceText(in:with:actionName:)`, as one undo step named after the fix,
  and puts the insertion point after it. Apps call it from their own UI too,
  such as a problems list.

See the [changelog](../CHANGELOG.md) for details.
