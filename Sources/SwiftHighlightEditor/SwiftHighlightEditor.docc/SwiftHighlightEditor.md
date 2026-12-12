# ``SwiftHighlightEditor``

Edit code with live syntax highlighting in a TextKit 2 text view on macOS 27,
iOS 27 and iPadOS 27.

## Overview

The editor is built on the TextKit 2 additions in the 27 releases, where
`NSTextView` and `UITextView` take part in viewport layout directly. On macOS,
``CodeTextView`` is an `NSTextView`; on iOS and iPadOS it's a `UITextView`
with the same highlighting API, its own gutter and line backgrounds, and
`UIFindInteraction` for find and replace. Both share one engine. ``CodeTextView`` keeps an
`IncrementalHighlighter` in sync with every edit. When you type inside a line,
only that line is highlighted again. When you open a block comment, the
following lines are highlighted until the parser state matches what it was
before.

- **Short time slices.** Highlighting runs on the main actor in slices of a
  few milliseconds, lines up to the end of the viewport first. The edited line
  is styled before the next display.
- **Colors as rendering attributes.** Colors, backgrounds and underlines are
  set as rendering attributes of the text layout manager. They don't change
  the text storage, so they don't trigger layout, don't enter the undo stack,
  and aren't copied with the text.
- **Fonts only when needed.** Bold and italic change the text storage's font,
  only for themes that use them and never while an input method is composing
  text.
- **Viewport hooks for line numbers.** Line numbers and line backgrounds come
  from the viewport layout hooks, so the gutter only deals with what's on
  screen.

<!-- docc-verify: editor -->
```swift
import AppKit
import SwiftHighlight
import SwiftHighlightEditor

if #available(macOS 27, *) {
    let editor = CodeEditorView(frame: NSRect(x: 0, y: 0, width: 600, height: 400))
    editor.textView.language = "swift"
    editor.textView.string = "let answer = 42\n"
    editor.textView.lineDecorations = CodeLineDecorations(highlightedLines: [1])
    print(editor.showsLineNumbers)
}
```

In SwiftUI, use ``CodeEditor``. It reads the same environment as `CodeView`,
so the same modifiers configure both:

<!-- docc-verify: editor -->
```swift
import SwiftUI
import SwiftHighlight
import SwiftHighlightEditor
import SwiftHighlightSwiftUI

@available(macOS 27, *)
struct ScriptEditor: View {
    @State private var script = "print(\"Hello\")\n"

    var body: some View {
        CodeEditor(text: $script, language: "swift")
            .codePalette(AdaptiveCodePalette(light: .xcode, dark: .vs2015))
            .codeLineNumbers(startingAt: 1)
            .codeLineWrapping(false)
    }
}
print("ScriptEditor compiles")
```

## Platform differences

| | macOS | iOS and iPadOS |
| --- | --- | --- |
| Text view | `NSTextView` | `UITextView` |
| Line number gutter | Vertical ruler of ``CodeEditorView`` | Drawn inside ``CodeTextView`` |
| Find and replace | Find bar | `UIFindInteraction` |
| Auto-indent | On Return | On a typed line break |
| Code-friendly input | Substitutions and spelling off | Autocorrection, smart punctuation and capitalization off |

## Behavior

Line numbers are shown unless `codeLineNumbers(false)` turns them off. A
disabled editor (`.disabled(true)`) is read-only. Return keeps the current
line's indentation; set ``CodeTextView/autoIndents`` to `false` to turn that
off. Lines longer than ``CodeTextView/maximumHighlightedLineLength`` stay
plain, so a minified file can't stall typing.

Highlighting works line by line, so a regex that needs text from the next line
can't see it. See `Continuation` for the constructs this affects.

## Topics

### Editing

- ``CodeEditor``
- ``CodeEditorView``
- ``CodeTextView``
