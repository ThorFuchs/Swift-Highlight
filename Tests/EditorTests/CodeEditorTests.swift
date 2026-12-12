#if os(macOS)
import AppKit
import SwiftUI
import Synchronization
import Testing
import SwiftHighlight
import SwiftHighlightApple
import SwiftHighlightSwiftUI
@testable import SwiftHighlightEditor

@Suite("Code editor")
@MainActor
@available(macOS 27, *)
struct CodeEditorTests {
    /// An editor in an off-screen window, so undo and layout work.
    private func makeEditor(_ source: String, language: String? = "swift") -> (NSWindow, CodeEditorView) {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 500, height: 300),
            styleMask: [.titled, .resizable],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        let editor = CodeEditorView(frame: window.contentLayoutRect)
        window.contentView = editor
        editor.textView.language = language
        editor.textView.string = source
        editor.textView.highlightNow()
        layout(editor)
        return (window, editor)
    }

    private func layout(_ editor: CodeEditorView) {
        editor.layoutSubtreeIfNeeded()
        editor.textView.textLayoutManager?.textViewportLayoutController.layoutViewport()
    }

    /// The foreground rendering color at a UTF-16 offset.
    private func color(at offset: Int, in textView: CodeTextView) -> NSColor? {
        guard let manager = textView.textLayoutManager,
              let storage = textView.textContentStorage,
              let location = storage.location(storage.documentRange.location, offsetBy: offset)
        else { return nil }
        var found: NSColor?
        manager.enumerateRenderingAttributes(from: location, reverse: false) { _, attributes, range in
            let start = storage.offset(from: storage.documentRange.location, to: range.location)
            if start <= offset {
                found = attributes[.foregroundColor] as? NSColor
            }
            return false
        }
        // A run that starts later means this offset has no rendering color.
        return found
    }

    private func expectedColor(_ scope: String, in textView: CodeTextView) -> NSColor? {
        textView.theme.style(forScope: scope)?.color
    }

    @Test func usesTextKit2() {
        let (_, editor) = makeEditor("let a = 1")
        #expect(editor.textView.textLayoutManager != nil)
        #expect(editor.textView.textContentStorage != nil)
        #expect(editor.textView.layoutManager == nil || editor.textView.textLayoutManager != nil)
    }

    @Test func appliesColorsAsRenderingAttributes() throws {
        let (_, editor) = makeEditor("let a = 1 // note")
        let textView = editor.textView
        let keyword = try #require(expectedColor("keyword", in: textView))
        let comment = try #require(expectedColor("comment", in: textView))
        #expect(color(at: 0, in: textView) == keyword)
        #expect(color(at: 12, in: textView) == comment)
        // The text storage keeps the plain base color.
        let stored = textView.textStorage?.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor
        #expect(stored == textView.theme.foregroundColor)
    }

    @Test func typingRehighlightsAndCascades() throws {
        let (_, editor) = makeEditor("let a = 1\nlet b = 2\nlet c = 3")
        let textView = editor.textView
        let comment = try #require(expectedColor("comment", in: textView))
        textView.setSelectedRange(NSRange(location: 0, length: 0))
        textView.insertText("/* ", replacementRange: NSRange(location: 0, length: 0))
        textView.highlightNow()
        #expect(textView.string.hasPrefix("/* let a"))
        #expect(color(at: 15, in: textView) == comment)
        #expect(color(at: 25, in: textView) == comment)
        #expect(textView.document?.hasPendingLines == false)

        // Undo restores the text and the highlighting follows.
        textView.undoManager?.undo()
        textView.highlightNow()
        #expect(textView.string == "let a = 1\nlet b = 2\nlet c = 3")
        let keyword = try #require(expectedColor("keyword", in: textView))
        #expect(color(at: 10, in: textView) == keyword)
    }

    @Test func selectionAndCopySpanLines() {
        let (_, editor) = makeEditor("let a = 1\nlet b = 2\nlet c = 3")
        let textView = editor.textView
        textView.setSelectedRange(NSRange(location: 4, length: 16))
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("SwiftHighlightEditorTests"))
        pasteboard.clearContents()
        #expect(textView.writeSelection(to: pasteboard, type: .string))
        // Plain text across lines, without line numbers.
        #expect(pasteboard.string(forType: .string) == "a = 1\nlet b = 2\n")
        pasteboard.releaseGlobally()
    }

    @Test func autoIndentCopiesLeadingWhitespace() {
        let (_, editor) = makeEditor("func f() {\n    let a = 1")
        let textView = editor.textView
        let end = (textView.string as NSString).length
        textView.setSelectedRange(NSRange(location: end, length: 0))
        textView.insertNewline(nil)
        #expect(textView.string.hasSuffix("let a = 1\n    "))
        textView.autoIndents = false
        textView.insertNewline(nil)
        #expect(textView.string.hasSuffix("let a = 1\n    \n"))
    }

    @Test func viewportHooksFeedTheGutter() {
        let source = (1...30).map { "let value\($0) = \($0)" }.joined(separator: "\n")
        let (_, editor) = makeEditor(source)
        editor.firstLineNumber = 100
        layout(editor)
        let textView = editor.textView
        #expect(!textView.viewportFragments.isEmpty)
        #expect(textView.viewportFragments.first?.line == 0)
        #expect(textView.viewportEndOffset > 0)
        let gutter = editor.lineNumberGutter
        gutter.display()
        #expect(gutter.drawnLabels.first?.number == 1)
        #expect(gutter.drawnLabels.count >= 5)
        let baselines = gutter.drawnLabels.map(\.baseline)
        #expect(baselines == baselines.sorted())
        #expect(gutter.ruleThickness > 20)
    }

    @Test func gutterGrowsWithTheLineCount() {
        let (_, editor) = makeEditor("a")
        editor.lineNumberGutter.refresh()
        let narrow = editor.lineNumberGutter.ruleThickness
        editor.textView.string = String(repeating: "x\n", count: 12_000)
        editor.lineNumberGutter.refresh()
        #expect(editor.lineNumberGutter.ruleThickness > narrow)
        editor.showsLineNumbers = false
        #expect(!editor.rulersVisible)
    }

    @Test func themeAndLanguageChangesRestyle() throws {
        let (_, editor) = makeEditor("let a = 1")
        let textView = editor.textView
        textView.theme = HighlightTheme(palette: .nord)
        textView.highlightNow()
        let keyword = try #require(expectedColor("keyword", in: textView))
        #expect(color(at: 0, in: textView) == keyword)
        #expect(textView.backgroundColor == textView.theme.backgroundColor)
        textView.language = nil
        #expect(textView.document == nil)
        #expect(color(at: 0, in: textView) == nil)
    }

    @Test func boldAndItalicGoToTheTextStorage() throws {
        var theme = HighlightTheme.github
        theme.styles[HighlightScope("keyword")] = ScopeStyle(color: .systemRed, bold: true)
        let (_, editor) = makeEditor("let a = 1")
        editor.textView.theme = theme
        editor.textView.highlightNow()
        let font = try #require(editor.textView.textStorage?.attribute(.font, at: 0, effectiveRange: nil) as? NSFont)
        #expect(font.fontDescriptor.symbolicTraits.contains(.bold))
        let plain = try #require(editor.textView.textStorage?.attribute(.font, at: 5, effectiveRange: nil) as? NSFont)
        #expect(!plain.fontDescriptor.symbolicTraits.contains(.bold))
    }

    @Test func wrappingCanBeTurnedOff() {
        let (_, editor) = makeEditor(String(repeating: "x", count: 2_000))
        editor.wrapsLines = false
        layout(editor)
        #expect(editor.hasHorizontalScroller)
        #expect(editor.textView.textContainer?.widthTracksTextView == false)
        editor.wrapsLines = true
        #expect(editor.textView.textContainer?.widthTracksTextView == true)
    }

    @Test func decorationsAreAccepted() {
        let (_, editor) = makeEditor("a\nb\nc")
        editor.textView.lineDecorations = CodeLineDecorations(highlightedLines: [1], diffMarkers: [2: .added])
        layout(editor)
        editor.textView.display()
        editor.lineNumberGutter.display()
        #expect(editor.textView.lineDecorations.diffMarkers[2] == .added)
    }

    @Test func largeDocumentsHighlightInTheBackground() async throws {
        let source = (1...5_000).map { "let value\($0) = \"\($0)\" // \($0)" }.joined(separator: "\n")
        let (window, editor) = makeEditor("")
        _ = window
        let textView = editor.textView
        let clock = ContinuousClock()
        let started = clock.now
        textView.string = source
        let assignment = clock.now - started
        // Setting the text doesn't highlight synchronously.
        #expect(assignment < .seconds(1))
        #expect(textView.document?.hasPendingLines == true)
        var waited = Duration.zero
        while textView.document?.hasPendingLines == true, waited < .seconds(60) {
            try await Task.sleep(for: .milliseconds(50))
            waited += .milliseconds(50)
        }
        #expect(textView.document?.hasPendingLines == false)
        print("Highlighted 5,000 lines in the background within \(waited)")
    }

    @Test func swiftUIEditorSyncsTheBinding() throws {
        let box = TextBox("let a = 1")
        let binding = Binding(get: { box.text }, set: { box.text = $0 })
        let editor = CodeEditor(text: binding, language: "swift")
            .codeLineNumbers(startingAt: 5)
            .codeLineWrapping(false)
        let hosting = NSHostingView(rootView: AnyView(editor.frame(width: 400, height: 200)))
        hosting.frame = NSRect(x: 0, y: 0, width: 400, height: 200)
        hosting.layoutSubtreeIfNeeded()
        let editorView = try #require(Self.find(CodeEditorView.self, in: hosting))
        #expect(editorView.textView.string == "let a = 1")
        #expect(editorView.firstLineNumber == 5)
        #expect(!editorView.wrapsLines)
        editorView.textView.insertText("x", replacementRange: NSRange(location: 9, length: 0))
        #expect(box.text == "let a = 1x")
        // A binding change from outside replaces the text.
        box.text = "var b = 2"
        hosting.rootView = AnyView(CodeEditor(text: binding, language: "swift")
            .codeLineNumbers(startingAt: 5)
            .codeLineWrapping(false)
            .frame(width: 400, height: 200))
        hosting.layoutSubtreeIfNeeded()
        #expect(editorView.textView.string == "var b = 2")
    }

    private static func find<T: NSView>(_ type: T.Type, in view: NSView) -> T? {
        if let match = view as? T { return match }
        for subview in view.subviews {
            if let match = find(type, in: subview) { return match }
        }
        return nil
    }
}
/// A thread-safe text holder for bindings in tests.
final class TextBox: Sendable {
    private let storage: Mutex<String>
    init(_ text: String) { storage = Mutex(text) }
    var text: String {
        get { storage.withLock { $0 } }
        set { storage.withLock { $0 = newValue } }
    }
}
#endif
