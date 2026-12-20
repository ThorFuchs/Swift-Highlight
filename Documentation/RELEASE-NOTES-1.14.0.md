# Swift-Highlight 1.14.0

This release lets apps take files dropped on a `CodeEditor` at the drop
point, for example to copy an image into a project and insert a reference to
it (TypstDocs inserts `#image("…")`).

```swift
.package(url: "https://github.com/ThorFuchs/Swift-Highlight.git", from: "1.14.0")
```

Requirements are unchanged: Swift tools 6.4, macOS 15, iOS 18 and Linux; the
editor requires macOS 27, iOS 27 or iPadOS 27. No public API is removed or
changed, and nothing changes for editors that don't opt in.

## File drop (`SwiftHighlightEditor`, opt-in)

| API | Effect |
| --- | --- |
| `codeFileDrop(of:perform:)` | Takes files whose type conforms to one of the types (images by default). The insertion point moves to the drop point and the action gets the files and that UTF-16 offset. |
| `CodeTextView.fileDropAction`, `fileDropTypes` | The same on the text view. |

On macOS the dragged file URLs are used and the caret follows the pointer;
on iOS and iPadOS the dropped items are copied to a temporary folder first
(the text view inserts nothing itself). Text drags and other files behave as
before; a read-only editor takes no files.

## Verification

CI on `87f2966`, the head of PR 39 that merged as `0d2f234`: macOS
(including the iOS 27 Simulator editor tests), Linux x86_64 and arm64,
Thread Sanitizer, documentation and API breakage passed. TypstDocs PR 36
builds and passes its tests for macOS and iOS against `87f2966`.
WebAssembly and static Linux were not re-run for this release.
