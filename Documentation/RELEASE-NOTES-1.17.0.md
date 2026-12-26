# Swift-Highlight 1.17.0

This minor release lets apps take files and images pasted into a `CodeEditor`,
for example to copy a screenshot into a project and insert a reference to it,
and collects the editor fixes since 1.16.0. No public API is removed or
changed, and pasting is unchanged for editors that don't opt in.

```swift
.package(url: "https://github.com/ThorFuchs/Swift-Highlight.git", from: "1.17.0")
```

## File paste (`SwiftHighlightEditor`, opt-in)

| API | Effect |
| --- | --- |
| `codeFilePaste(of:perform:)` | Takes pasted files and image data whose type conforms to one of the types (images by default), preferred types first. The action gets them as files, with the selected UTF-16 range, and changes the text itself. |
| `CodeTextView.filePasteAction`, `filePasteTypes` | The same on the text view. |

Image data without a file, such as a screenshot, is written to a temporary
folder first; on iOS and iPadOS everything pasted is a temporary copy. When the
pasteboard also has plain text, as after copying table cells, the text is
pasted; copied files are taken even so. A read-only editor takes nothing.

## Editor fixes

- VoiceOver reads the completion list and its selection.
- The completion list closes on iOS when the editor loses the focus.
- Only the disclosure mark folds on macOS, not the whole gutter.
- The macOS line number gutter follows the font size of the theme.
- Typing in very large files is faster.

See the [changelog](../CHANGELOG.md) for details.
