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

Pass a selection binding, as with `TextEditor`, to follow or move the
cursor. The binding uses indices into the text; setting it from outside
selects that text and scrolls to it:

<!-- docc-verify: editor -->
```swift
import SwiftUI
import SwiftHighlightEditor

@available(macOS 27, *)
struct NotesEditor: View {
    @State private var notes = "first line\nsecond line\n"
    @State private var selection: TextSelection?

    var body: some View {
        VStack {
            CodeEditor(text: $notes, selection: $selection, language: "markdown")
            Button("Go to Second Line") {
                if let line = notes.firstIndex(of: "\n").map(notes.index(after:)) {
                    selection = TextSelection(insertionPoint: line)
                }
            }
        }
    }
}
print("NotesEditor compiles")
```

On macOS the binding carries every range of a multiple selection; on iOS,
where a text view has one selection, it carries that one.

## Editing aids

The editors close brackets and quotes, wrap a selection in them, type over
a closing character and delete an empty pair at once. The bracket next to
the insertion point and its partner are outlined. Brackets in strings and
comments don't count, so `print(")")` still matches its parentheses. Return
indents after an opening bracket and opens a block between braces.

``CodeTextView/toggleComment(_:)`` (⌘/) comments out the selected lines or
uncomments them, ``CodeTextView/indentLines(_:)`` (⌘], Tab across lines) and
``CodeTextView/outdentLines(_:)`` (⌘[, Shift-Tab) shift them by the
document's indentation unit. On macOS they're actions an app's menu can
send to the first responder:

<!-- docc-verify: editor -->
```swift
import SwiftUI
import SwiftHighlightEditor

#if os(macOS)
@available(macOS 27, *)
struct EditorCommands: Commands {
    var body: some Commands {
        CommandMenu("Editor") {
            Button("Toggle Comment") {
                NSApp.sendAction(#selector(CodeTextView.toggleComment(_:)), to: nil, from: nil)
            }
            .keyboardShortcut("/", modifiers: .command)
        }
    }
}
#endif
print("EditorCommands compiles")
```

More line commands work the same way: ``CodeTextView/moveLinesUp(_:)``
(⌥⌘[) and ``CodeTextView/moveLinesDown(_:)`` (⌥⌘]) swap the selected
lines with their neighbor, ``CodeTextView/duplicateLines(_:)``,
``CodeTextView/deleteLines(_:)`` and ``CodeTextView/joinLines(_:)`` copy,
remove or join them, and ``CodeTextView/sortLinesAscending(_:)`` and
``CodeTextView/sortLinesDescending(_:)`` sort them, comparing numbers by
value. Each is one step in the Undo menu.

``CodeTextView/selectNextOccurrence(_:)`` selects the word at the insertion
point, then adds its next occurrence to the selection on each call; on
macOS, ``CodeTextView/selectAllOccurrences(_:)`` selects them all at once,
and typing or Delete then changes every selection in one undoable step. A
selected word matches whole words only.

``CodeTextView/indentation`` (SwiftUI: `.codeIndentation(_:)`) sets how Tab,
Shift Right, Shift Left and new lines indent: `.tabs`, `.spaces(4)`, or
`.automatic`, which follows the lines around the insertion point. With
spaces, Tab inserts spaces up to the next stop. `CodeIndentation.detect(in:)`
reads a whole document's indentation, for a status bar.

Indented blocks fold from disclosure marks in the line number gutter, and a
`⋯` after a folded line unfolds it. Folding hides whole lines without
changing the text; editing or selecting into a fold opens it.
``CodeTextView/fold(_:)``, ``CodeTextView/unfold(_:)`` and
``CodeTextView/unfoldAll(_:)`` are actions for menus, and
`codeFolding(false)` turns folding off.

Invisible characters and a page guide are off by default. In SwiftUI:

<!-- docc-verify: editor -->
```swift
import SwiftUI
import SwiftHighlightEditor

@available(macOS 27, *)
struct SettingsAwareEditor: View {
    @State private var source = "let tab =\t1\n"

    var body: some View {
        CodeEditor(text: $source, language: "swift")
            .codeInvisibleCharacters()
            .codePageGuide(column: 80)
            .codeBracketClosing(true)
            .codeBracketMatching(true)
    }
}
print("SettingsAwareEditor compiles")
```

On ``CodeTextView``, set ``CodeTextView/closesBrackets``,
``CodeTextView/highlightsMatchingBrackets``,
``CodeTextView/showsInvisibleCharacters`` and
``CodeTextView/pageGuideColumn``.

## Semantic highlights and diagnostics

Tools that understand code, such as a language server, a compiler or a
linter, add to the syntax colors. ``CodeTextView/semanticHighlights`` styles
ranges with a scope from the theme, and ``CodeTextView/diagnostics`` shows
problems with underlines, gutter marks and inline messages. Both move with
edits until new results arrive. ``CodeTextView/addEditObserver(_:)`` reports
each edit, so a client can send incremental changes:

<!-- docc-verify: editor -->
```swift
import SwiftUI
import SwiftHighlight
import SwiftHighlightEditor

@available(macOS 27, *)
struct CheckedEditor: View {
    @State private var source = "let total = sum(values)\n"

    var body: some View {
        CodeEditor(text: $source, language: "swift")
            .codeSemanticHighlights([
                SemanticHighlight(range: NSRange(location: 12, length: 3), scope: "title.function"),
            ])
            .codeDiagnostics([
                CodeDiagnostic(
                    range: NSRange(location: 16, length: 6),
                    severity: .error,
                    message: "Cannot find 'values' in scope"
                ),
            ])
            .onCodeEdit { editedRange, changeInLength, text in
                print("Edited", editedRange, changeInLength, text.count)
            }
    }
}
print("CheckedEditor compiles")
```

Pass arrays computed for the editor's current text: the editor keeps moving
its copies with edits and replaces them only when a different array
arrives.

## Completion and hover

``CodeTextView/completionProvider`` supplies completion candidates
(`CodeCompletion`), for example from a language server. The list opens
when one of ``CodeTextView/completionTriggerCharacters`` is typed, after two
word characters, or on Escape on macOS. Typing filters it, ↑ and ↓ select,
Return or Tab insert the selected candidate, and Escape closes it. VoiceOver
speaks the selected candidate when the list opens and when the selection
changes, while the keyboard focus stays in the text. Snippet
candidates (`CodeSnippet` syntax) select their first placeholder; Tab then
selects the next tab stop and, after the last one, `$0` or the end of the
snippet, and Shift-Tab the previous one. Typing outside the current stop,
moving the selection out of the snippet or Escape ends this.
``CodeTextView/insertSnippet(_:)`` and `.codeSnippetInsertion(_:)`
insert an app's own snippets, for example from a command palette, with the
same tab stops. ``CodeTextView/replaceText(in:with:actionName:)`` and
`.codeTextReplacement(_:)` change a range like typing, as one named step in
the Undo menu, for find and replace across files or quick fixes.
``CodeTextView/fixProvider`` (`.codeFixes(provider:)`) supplies `CodeFix` values
for the diagnostics at a place: ⌘. (``CodeTextView/showFixes(_:)``) and, on
macOS, the context menu over a diagnostic show them in a menu, and
``CodeTextView/applyFix(_:)`` applies one as a single undo step.
``CodeTextView/hoverProvider`` shows information (`CodeHover`, Markdown) in
a popover when the pointer rests over text on macOS.
``CodeTextView/definitionAction`` (`.codeDefinition(perform:)`) goes to
definitions: Command-click calls it with the clicked character on macOS, and
a menu item sending ``CodeTextView/goToDefinition(_:)`` calls it with the
insertion point. ``CodeTextView/checksSpelling`` (`.codeSpellChecking()`)
underlines misspelled words; on macOS only prose is checked, so keywords,
names, strings and math stay unmarked. ``CodeTextView/fileDropAction``
(`.codeFileDrop(of:perform:)`) takes files dragged onto the editor, images by
default: the insertion point moves to the drop point and the action gets the
files and that offset, for example to copy an image next to the document and
insert a reference to it. Text and other files drop as before.
``CodeTextView/filePasteAction`` (`.codeFilePaste(of:perform:)`) does the same
for pasted files and image data, such as a screenshot: the action gets them as
files with the selected range. When there is plain text to paste as well, the
text is pasted, except for copied files.

<!-- docc-verify: editor -->
```swift
import SwiftUI
import SwiftHighlight
import SwiftHighlightEditor

@available(macOS 27, *)
struct CompletingEditor: View {
    @State private var source = "#li"

    var body: some View {
        CodeEditor(text: $source, language: "typst")
            .codeCompletions(triggerCharacters: ["#", "."]) { text, insertionPoint, trigger in
                let start = max(0, insertionPoint - 2)
                return [
                    CodeCompletion(label: "line", kind: .function,
                                   range: NSRange(location: start, length: insertionPoint - start),
                                   insertText: "line(length: ${1:100%})", isSnippet: true),
                ]
            }
            .codeHover { text, offset in
                CodeHover(markdown: "`line` draws a line.")
            }
    }
}
print("CompletingEditor compiles")
```

## Performance

The editor follows the architecture of today's fast editors:

- **Blocks with convergence.** `IncrementalHighlighter` highlights blocks of
  up to 16 lines in one engine call and stops once the parser state at a
  block end matches the state before the edit.
- **Background work.** Pending blocks are highlighted on a snapshot of the
  model and the text away from the main actor. The main actor adopts the
  result only if the text didn't change in the meantime. 5,000 lines finish
  in about 0.6 s in a debug build, without blocking typing or scrolling.
- **Lazy styling.** Colors are rendering attributes that the layout
  manager's validator applies as TextKit lays fragments out, so only visible
  text is styled. Styles are resolved once per scope stack and theme. A
  theme change that keeps the font doesn't touch the text storage, so it
  triggers no layout and no scroll jumps.
- **Very large documents.** Above 20,000 lines, highlighting runs up to
  2,000 lines past the viewport and continues as it moves.

> Important: Don't read `layoutManager` on a ``CodeTextView``. On a TextKit 2
> text view it switches to TextKit 1 for compatibility, which turns off the
> rendering attributes and viewport hooks the editor relies on. Use
> `textLayoutManager` instead.

## Platform differences

| | macOS | iOS and iPadOS |
| --- | --- | --- |
| Text view | `NSTextView` | `UITextView` |
| Line number gutter | Vertical ruler of ``CodeEditorView`` | Drawn inside ``CodeTextView`` |
| Find and replace | Find bar | `UIFindInteraction` |
| Auto-indent | On Return | On a typed line break |
| Code-friendly input | Substitutions and spelling off | Autocorrection, smart punctuation and capitalization off |
| Go to definition | Command-click and `goToDefinition(_:)` | `goToDefinition(_:)` |
| Quick fixes (`codeFixes`) | ⌘. and the context menu over a diagnostic | ⌘. on a hardware keyboard |
| Select next occurrence | Adds to the selection; typing changes all | Moves the selection |
| File drop (`codeFileDrop`) | Dragged file URLs, offset under the pointer | Dropped items, copied to a temporary folder first |
| File paste (`codeFilePaste`) | Copied file URLs; image data as a temporary file | Copied items, copied to a temporary folder first |
| Spell checking (`codeSpellChecking`) | Prose only: text outside tokens and in `spellCheckedScopes` | All text |

## Behavior

Line numbers are shown unless `codeLineNumbers(false)` turns them off. A
disabled editor (`.disabled(true)`) is read-only. Return keeps the current
line's indentation; set ``CodeTextView/autoIndents`` to `false` to turn that
off. Lines longer than ``CodeTextView/maximumHighlightedLineLength`` stay
plain, so a minified file can't stall typing.

A ``CodeEditor`` writes each committed edit to its text binding once,
including Undo and Redo; text an input method is still composing stays in
the view. Text the binding gets from outside replaces the view's text and
removes the view's Undo and Redo steps, which referred to the old text.
Name the document and its loaded version with `.codeEditorDocument(_:)` so
that a reload or another document starts a new history even when the text
reads the same, while saves and the editor's own edits keep it. Steps that
other views registered with the window's undo manager stay.
``CodeTextView/loadText(_:)`` and ``CodeTextView/resetUndoHistory()`` do the
same for a text view used directly.

Highlighting works in blocks of lines: within a block it equals whole-text
highlighting, and at block boundaries a regex can't see the next block. See
`Continuation` for the constructs this affects.

## Topics

### Editing

- ``CodeEditor``
- ``CodeEditObservation``
- ``CodeEditAction``
- ``CodeTextReplacement``
- ``CodeEditorDocument``
- ``CodeEditorView``
- ``CodeTextView``

### Embedding in a document

- ``CodeEditorSizing``
- ``CodeEditorBoundary``
- ``CodeEditorFocusRequest``

### Completion and hover

- ``CodeCompletionSettings``
- ``CodeHoverSettings``
- ``CodeSnippetInsertion``
- ``CodeCompletionProvider``
- ``CodeHoverProvider``
- ``CodeDefinitionSettings``
- ``CodeDefinitionAction``
- ``CodeFileDropAction``
- ``CodeFileDropSettings``
