# Swift-Highlight 1.10.0

This release lets apps change the editor's text as one undoable step, for
find and replace across a project, quick fixes and refactorings in editors
such as TypstDocs.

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

See the [changelog](../CHANGELOG.md) for details.
