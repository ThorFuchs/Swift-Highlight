#if os(macOS)
import AppKit
import SwiftUI
import Observation
import Synchronization
import Testing
import UniformTypeIdentifiers
@testable import SwiftHighlight
import SwiftHighlightApple
import SwiftHighlightSwiftUI
@testable import SwiftHighlightEditor

@Suite("Code editor")
@MainActor
struct CodeEditorTests {
    @Test func usesTextKit2() {
        guard #available(macOS 27, *) else { return }
        CodeEditorScenarios().usesTextKit2()
    }

    @Test func appliesColorsAsRenderingAttributes() throws {
        guard #available(macOS 27, *) else { return }
        try CodeEditorScenarios().appliesColorsAsRenderingAttributes()
    }

    @Test func typingRehighlightsAndCascades() throws {
        guard #available(macOS 27, *) else { return }
        try CodeEditorScenarios().typingRehighlightsAndCascades()
    }

    @Test func selectionAndCopySpanLines() {
        guard #available(macOS 27, *) else { return }
        CodeEditorScenarios().selectionAndCopySpanLines()
    }

    @Test func autoIndentCopiesLeadingWhitespace() {
        guard #available(macOS 27, *) else { return }
        CodeEditorScenarios().autoIndentCopiesLeadingWhitespace()
    }

    @Test func bracketsCloseWrapAndDelete() {
        guard #available(macOS 27, *) else { return }
        CodeEditorScenarios().bracketsCloseWrapAndDelete()
    }

    @Test func bracketsStayLiteralInStrings() {
        guard #available(macOS 27, *) else { return }
        CodeEditorScenarios().bracketsStayLiteralInStrings()
    }

    @Test func matchingBracketsAreOutlined() throws {
        guard #available(macOS 27, *) else { return }
        try CodeEditorScenarios().matchingBracketsAreOutlined()
    }

    @Test func invisibleCharactersAndPageGuide() throws {
        guard #available(macOS 27, *) else { return }
        try CodeEditorScenarios().invisibleCharactersAndPageGuide()
    }

    @Test func swiftUIModifiersConfigureTheEditor() throws {
        guard #available(macOS 27, *) else { return }
        try CodeEditorScenarios().swiftUIModifiersConfigureTheEditor()
    }

    @Test func goesToDefinitions() {
        guard #available(macOS 27, *) else { return }
        CodeEditorScenarios().goesToDefinitions()
    }

    @Test func dropsFiles() {
        guard #available(macOS 27, *) else { return }
        CodeEditorScenarios().dropsFiles()
    }

    @Test func pastesFiles() throws {
        guard #available(macOS 27, *) else { return }
        try CodeEditorScenarios().pastesFiles()
    }

    @Test func fixesApplyAsOneUndoableChange() {
        guard #available(macOS 27, *) else { return }
        CodeEditorScenarios().fixesApplyAsOneUndoableChange()
    }

    @Test func spellCheckingKeepsToProse() {
        guard #available(macOS 27, *) else { return }
        CodeEditorScenarios().spellCheckingKeepsToProse()
    }

    @Test func lineCommandsCommentAndIndent() {
        guard #available(macOS 27, *) else { return }
        CodeEditorScenarios().lineCommandsCommentAndIndent()
    }

    @Test func lineCommandsMoveDuplicateJoinAndSort() {
        guard #available(macOS 27, *) else { return }
        CodeEditorScenarios().lineCommandsMoveDuplicateJoinAndSort()
    }

    @Test func occurrencesAreSelectedAndTypedIntoTogether() {
        guard #available(macOS 27, *) else { return }
        CodeEditorScenarios().occurrencesAreSelectedAndTypedIntoTogether()
    }

    @Test func tabFollowsTheIndentation() {
        guard #available(macOS 27, *) else { return }
        CodeEditorScenarios().tabFollowsTheIndentation()
    }

    @Test func foldingHidesAndRestoresLines() throws {
        guard #available(macOS 27, *) else { return }
        try CodeEditorScenarios().foldingHidesAndRestoresLines()
    }

    @Test func onlyTheDisclosureMarkFolds() throws {
        guard #available(macOS 27, *) else { return }
        try CodeEditorScenarios().onlyTheDisclosureMarkFolds()
    }

    @Test func semanticHighlightsColorAndFollowEdits() throws {
        guard #available(macOS 27, *) else { return }
        try CodeEditorScenarios().semanticHighlightsColorAndFollowEdits()
    }

    @Test func diagnosticsAndEditObservers() throws {
        guard #available(macOS 27, *) else { return }
        try CodeEditorScenarios().diagnosticsAndEditObservers()
    }

    @Test func swiftUIOverlayModifiers() throws {
        guard #available(macOS 27, *) else { return }
        try CodeEditorScenarios().swiftUIOverlayModifiers()
    }

    @Test func viewportHooksFeedTheGutter() {
        guard #available(macOS 27, *) else { return }
        CodeEditorScenarios().viewportHooksFeedTheGutter()
    }

    @Test func gutterWidthFollowsTheFont() {
        guard #available(macOS 27, *) else { return }
        CodeEditorScenarios().gutterWidthFollowsTheFont()
    }

    @Test func gutterGrowsWithTheLineCount() {
        guard #available(macOS 27, *) else { return }
        CodeEditorScenarios().gutterGrowsWithTheLineCount()
    }

    @Test func themeAndLanguageChangesRestyle() throws {
        guard #available(macOS 27, *) else { return }
        try CodeEditorScenarios().themeAndLanguageChangesRestyle()
    }

    @Test func boldAndItalicGoToTheTextStorage() throws {
        guard #available(macOS 27, *) else { return }
        try CodeEditorScenarios().boldAndItalicGoToTheTextStorage()
    }

    @Test func wrappingCanBeTurnedOff() {
        guard #available(macOS 27, *) else { return }
        CodeEditorScenarios().wrappingCanBeTurnedOff()
    }

    @Test func decorationsAreAccepted() {
        guard #available(macOS 27, *) else { return }
        CodeEditorScenarios().decorationsAreAccepted()
    }

    @Test func largeDocumentsHighlightInTheBackground() async throws {
        guard #available(macOS 27, *) else { return }
        try await CodeEditorScenarios().largeDocumentsHighlightInTheBackground()
    }

    @Test func performanceBreakdown() {
        guard #available(macOS 27, *) else { return }
        CodeEditorScenarios().performanceBreakdown()
    }

    @Test func swiftUIEditorSyncsTheBinding() throws {
        guard #available(macOS 27, *) else { return }
        try CodeEditorScenarios().swiftUIEditorSyncsTheBinding()
    }

    /// A bridged string makes each comparison of a large text slow.
    @Test func bindingGetsContiguousText() throws {
        guard #available(macOS 27, *) else { return }
        try CodeEditorScenarios().bindingGetsContiguousText()
    }

    @Test func swiftUIEditorSyncsTheSelection() throws {
        guard #available(macOS 27, *) else { return }
        try CodeEditorScenarios().swiftUIEditorSyncsTheSelection()
    }

    @Test func replaceTextIsOneUndoStep() {
        guard #available(macOS 27, *) else { return }
        CodeEditorScenarios().replaceTextIsOneUndoStep()
    }

    @Test func snippetTabStops() {
        guard #available(macOS 27, *) else { return }
        CodeEditorScenarios().snippetTabStops()
    }

    @Test func completionAndSnippetInsertionsUndoInOneStep() {
        guard #available(macOS 27, *) else { return }
        CodeEditorScenarios().completionAndSnippetInsertionsUndoInOneStep()
    }

    @Test func refusedInsertionsChangeNothing() {
        guard #available(macOS 27, *) else { return }
        CodeEditorScenarios().refusedInsertionsChangeNothing()
    }

    @Test func staleCompletionListsKeepTheSuffix() async throws {
        guard #available(macOS 27, *) else { return }
        try await CodeEditorScenarios().staleCompletionListsKeepTheSuffix()
    }

    @Test func lateCompletionRepliesAreRejected() async throws {
        guard #available(macOS 27, *) else { return }
        try await CodeEditorScenarios().lateCompletionRepliesAreRejected()
    }

    @Test func gutterShowsCustomLabelsAndDeletions() {
        guard #available(macOS 27, *) else { return }
        CodeEditorScenarios().gutterShowsCustomLabelsAndDeletions()
    }

    @Test func semanticHighlightsUseRoleStyles() throws {
        guard #available(macOS 27, *) else { return }
        try CodeEditorScenarios().semanticHighlightsUseRoleStyles()
    }
}

/// The editor scenarios, available on macOS 27 and later.
@MainActor
@available(macOS 27, *)
struct CodeEditorScenarios {
    func snippetTabStops() {
        let (window, editor) = makeEditor("x = ", language: "latex")
        defer { window.close() }
        let textView = editor.textView
        window.makeFirstResponder(textView)
        func text() -> String { textView.string }
        textView.setSelectedRange(NSRange(location: 4, length: 0))
        textView.insertSnippet("\\frac{${1:a}}{${2:b}}")
        #expect(text() == "x = \\frac{a}{b}")
        #expect(textView.selectedRange() == NSRange(location: 10, length: 1))

        // Typing replaces the placeholder; Tab goes to the next stop.
        textView.insertText("n+1", replacementRange: NSRange(location: NSNotFound, length: 0))
        #expect(text() == "x = \\frac{n+1}{b}")
        textView.insertTab(nil)
        #expect(textView.selectedRange() == NSRange(location: 15, length: 1))
        // Shift-Tab goes back and selects what was typed.
        textView.insertBacktab(nil)
        #expect(textView.selectedRange() == NSRange(location: 10, length: 3))
        textView.insertTab(nil)
        textView.insertText("2", replacementRange: NSRange(location: NSNotFound, length: 0))
        // After the last stop, Tab goes to the end of the snippet and ends it.
        textView.insertTab(nil)
        #expect(text() == "x = \\frac{n+1}{2}")
        #expect(textView.selectedRange() == NSRange(location: 17, length: 0))
        // Then Tab indents again, to the next stop of four spaces as
        // nothing is indented here.
        textView.insertTab(nil)
        #expect(text() == "x = \\frac{n+1}{2}   ")

        // Moving the selection out of the snippet ends it, too.
        textView.string = ""
        textView.insertSnippet("\\sqrt[$2]{$1}")
        #expect(textView.selectedRange() == NSRange(location: 8, length: 0))
        textView.setSelectedRange(NSRange(location: 0, length: 0))
        textView.insertTab(nil)
        #expect(text() == "    \\sqrt[]{}")
    }

    /// #42: accepting a completion or inserting a snippet is one undo step
    /// that AppKit can undo and redo without an exception.
    func completionAndSnippetInsertionsUndoInOneStep() {
        for lead in ["", "😀e\u{301} "] {
            let start = (lead as NSString).length
            let typed = NSRange(location: start, length: 2)
            let word = CodeCompletion(label: "print", range: typed)
            let snippet = CodeCompletion(label: "print", range: typed, insertText: "print(${1:x})$0", isSnippet: true)
            let rows: [(String, String, @MainActor (CodeTextView) -> Void)] = [
                ("word completion", "print!", { textView in
                    textView.completionController.show(CodeCompletionList([word], text: textView.string, insertionPoint: start + 2))
                    textView.completionController.accept()
                }),
                ("direct snippet", "print(x)!", { textView in
                    textView.insertSnippet("print(${1:x})$0", replacing: typed)
                }),
                ("snippet from the list, Tab to exit", "print(x)!", { textView in
                    textView.completionController.show(CodeCompletionList([snippet], text: textView.string, insertionPoint: start + 2))
                    textView.completionController.accept()
                    #expect(textView.selectedRange() == NSRange(location: start + 6, length: 1))
                    textView.insertTab(nil)
                    #expect(textView.selectedRange() == NSRange(location: start + 8, length: 0))
                }),
                ("control: insertText alone", "print!", { textView in
                    textView.insertText("print", replacementRange: typed)
                }),
            ]
            for (name, inserted, insert) in rows {
                let (window, editor) = makeEditor(lead + "pr!")
                defer { window.close() }
                let textView = editor.textView
                window.makeFirstResponder(textView)
                textView.setSelectedRange(NSRange(location: start + 2, length: 0))
                let undo = textView.undoManager!
                undo.removeAllActions()
                // Count committed text storage edits: AppKit's undo and redo
                // change the storage without calling didChangeText.
                final class Count { var value = 0 }
                let count = Count()
                let observer = textView.engine.addEditObserver { _, _ in count.value += 1 }
                defer { textView.engine.removeEditObserver(observer) }
                var edits: Int { count.value }
                insert(textView)
                #expect(textView.string == lead + inserted, "\(name)")
                #expect(edits == 1, "\(name): one edit for the insertion")
                textView.breakUndoCoalescing()
                undo.undo()
                #expect(textView.string == lead + "pr!", "\(name)")
                #expect(!undo.canUndo, "\(name): no second undo step")
                undo.redo()
                #expect(textView.string == lead + inserted, "\(name)")
                #expect(edits == 3, "\(name): one edit each for undo and redo")
            }
        }
    }

    /// #42: a read-only view, a vetoing delegate or a live composition
    /// leaves text, selection and undo history alone and starts no tab stops.
    func refusedInsertionsChangeNothing() {
        final class Veto: NSObject, NSTextViewDelegate {
            func textView(_ textView: NSTextView, shouldChangeTextIn range: NSRange, replacementString: String?) -> Bool { false }
        }
        let (window, editor) = makeEditor("pr!")
        defer { window.close() }
        let textView = editor.textView
        window.makeFirstResponder(textView)
        let undo = textView.undoManager!
        func reset() {
            textView.setSelectedRange(NSRange(location: 2, length: 0))
            undo.removeAllActions()
        }
        func unchanged(_ name: String) {
            #expect(textView.string == "pr!", "\(name)")
            #expect(textView.selectedRange() == NSRange(location: 2, length: 0), "\(name)")
            #expect(!undo.canUndo, "\(name)")
            #expect(textView.completionController.snippet == nil, "\(name)")
        }
        let snippet = CodeCompletion(label: "print", range: NSRange(location: 0, length: 2), insertText: "print(${1:x})$0", isSnippet: true)

        reset()
        textView.isEditable = false
        textView.insertSnippet("print(${1:x})$0", replacing: NSRange(location: 0, length: 2))
        textView.completionController.show(CodeCompletionList([snippet], text: textView.string, insertionPoint: 2))
        textView.completionController.accept()
        unchanged("read-only")
        textView.isEditable = true

        reset()
        let veto = Veto()
        let delegate = textView.delegate
        textView.delegate = veto
        textView.insertSnippet("print(${1:x})$0", replacing: NSRange(location: 0, length: 2))
        textView.completionController.show(CodeCompletionList([snippet], text: textView.string, insertionPoint: 2))
        textView.completionController.accept()
        unchanged("vetoing delegate")
        textView.delegate = delegate

        // A live composition is not overwritten by a completion.
        reset()
        textView.completionController.show(CodeCompletionList([snippet], text: textView.string, insertionPoint: 2))
        textView.setMarkedText("か", selectedRange: NSRange(location: 1, length: 0), replacementRange: NSRange(location: 2, length: 0))
        let composing = textView.string
        textView.completionController.accept()
        textView.insertSnippet("print(${1:x})$0", replacing: NSRange(location: 0, length: 2))
        #expect(textView.string == composing && textView.hasMarkedText())
        #expect(textView.completionController.snippet == nil)
        textView.unmarkText()
    }

    /// #43: an open list goes stale on Backspace before it can delete the
    /// character after the caret, by keyboard or by a click on its row.
    func staleCompletionListsKeepTheSuffix() async throws {
        let (window, editor) = makeEditor("pr!")
        defer { window.close() }
        let textView = editor.textView
        window.makeFirstResponder(textView)
        let item = CodeCompletion(label: "print", range: NSRange(location: 0, length: 2))
        textView.completionProvider = { _, _, _ in [item] }
        textView.setSelectedRange(NSRange(location: 2, length: 0))

        // Keyboard: Return after Backspace.
        textView.completionController.show(CodeCompletionList([item], text: textView.string, insertionPoint: 2))
        textView.deleteBackward(nil)
        #expect(textView.string == "p!")
        textView.completionController.accept()
        #expect(textView.string == "p!")
        #expect(textView.completionController.snippet == nil)

        // A click on a row that was visible before the deletion.
        textView.string = "pr!"
        textView.setSelectedRange(NSRange(location: 2, length: 0))
        textView.completionController.show(CodeCompletionList([item], text: textView.string, insertionPoint: 2))
        textView.deleteBackward(nil)
        textView.completionController.accept(index: 0, candidate: item)
        #expect(textView.string == "p!")

        // A move to the start, focus loss and an edit before the word.
        let disturbances: [@MainActor (CodeTextView) -> Void] = [
            { view in view.setSelectedRange(NSRange(location: 0, length: 0)) },
            { view in
                _ = view.window?.makeFirstResponder(nil)
                _ = view.window?.makeFirstResponder(view)
            },
            { view in
                view.insertText("x", replacementRange: NSRange(location: 0, length: 0))
                view.setSelectedRange(NSRange(location: 3, length: 0))
            },
        ]
        for disturb in disturbances {
            textView.string = "pr!"
            textView.setSelectedRange(NSRange(location: 2, length: 0))
            textView.completionController.show(CodeCompletionList([item], text: textView.string, insertionPoint: 2))
            disturb(textView)
            let before = textView.string
            textView.completionController.accept(index: 0, candidate: item)
            #expect(textView.string == before)
        }

        // Accepting a valid list, and after typing a valid continuation.
        textView.string = "pr!"
        textView.setSelectedRange(NSRange(location: 2, length: 0))
        textView.completionController.show(CodeCompletionList([item], text: textView.string, insertionPoint: 2))
        textView.insertText("i", replacementRange: NSRange(location: NSNotFound, length: 0))
        try await idle()
        #expect(textView.completionController.isOpen)
        textView.completionController.accept()
        #expect(textView.string == "print!")
    }

    /// #43: a reply for text that changed while the provider worked, and a
    /// list superseded by a newer empty request, cannot apply.
    func lateCompletionRepliesAreRejected() async throws {
        @MainActor final class Gate {
            var waiting: CheckedContinuation<Void, Never>?
            var items: [CodeCompletion] = []
        }
        let gate = Gate()
        let (window, editor) = makeEditor("pr!")
        defer { window.close() }
        let textView = editor.textView
        window.makeFirstResponder(textView)
        gate.items = [CodeCompletion(label: "print", range: NSRange(location: 0, length: 2))]
        textView.completionProvider = { _, _, _ in
            await withCheckedContinuation { gate.waiting = $0 }
            return gate.items
        }
        textView.setSelectedRange(NSRange(location: 2, length: 0))
        let undo = textView.undoManager!
        undo.removeAllActions()
        textView.complete(nil)
        try await idle { gate.waiting != nil }
        textView.deleteBackward(nil)
        #expect(textView.string == "p!")
        gate.waiting?.resume()
        gate.waiting = nil
        try await idle()
        #expect(!textView.completionController.isOpen)
        textView.completionController.accept()
        #expect(textView.string == "p!")
        undo.undo()
        #expect(textView.string == "pr!" && !undo.canUndo)

        // A newer request that answers nothing closes the old list at once.
        textView.setSelectedRange(NSRange(location: 2, length: 0))
        textView.completionController.show(CodeCompletionList(gate.items, text: textView.string, insertionPoint: 2))
        gate.items = []
        textView.completionController.invoke()
        #expect(!textView.completionController.isOpen)
        textView.completionController.accept(index: 0, candidate: CodeCompletion(label: "print", range: NSRange(location: 0, length: 2)))
        #expect(textView.string == "pr!")
        try await idle { gate.waiting != nil }
        gate.waiting?.resume()
        try await idle()
        #expect(!textView.completionController.isOpen && textView.string == "pr!")
    }

    private func idle(until condition: @MainActor () -> Bool = { false }) async throws {
        for _ in 0..<40 {
            try await Task.sleep(for: .milliseconds(15))
            if condition() { return }
        }
    }

    func replaceTextIsOneUndoStep() {
        let (window, editor) = makeEditor("old a old b", language: "typst")
        defer { window.close() }
        let textView = editor.textView
        window.makeFirstResponder(textView)
        #expect(textView.replaceText(in: NSRange(location: 0, length: 9), with: "new a new", actionName: "Replace All"))
        #expect(textView.string == "new a new b")
        #expect(textView.selectedRange() == NSRange(location: 0, length: 9))

        textView.undoManager?.undo()
        #expect(textView.string == "old a old b")
        textView.undoManager?.redo()
        #expect(textView.string == "new a new b")

        // A range past the end changes nothing.
        #expect(!textView.replaceText(in: NSRange(location: 10, length: 5), with: "x"))
        #expect(textView.string == "new a new b")
    }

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
        // Palette themes style roles, so resolve through a token.
        textView.theme.style(for: HighlightToken(range: NSRange(location: 0, length: 1), scopes: [scope]))?.color
    }

    func usesTextKit2() {
        let (_, editor) = makeEditor("let a = 1")
        #expect(editor.textView.textLayoutManager != nil)
        #expect(editor.textView.textContentStorage != nil)
        // Reading `layoutManager` would switch the view to TextKit 1, so check
        // that the view uses the editor's own content storage instead.
        #expect(editor.textView.textLayoutManager?.textContentManager === editor.textView.textContentStorage)
    }

    func appliesColorsAsRenderingAttributes() throws {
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

    func typingRehighlightsAndCascades() throws {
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

    func selectionAndCopySpanLines() {
        let (_, editor) = makeEditor("let a = 1\nlet b = 2\nlet c = 3")
        let textView = editor.textView
        textView.setSelectedRange(NSRange(location: 4, length: 16))
        #expect(textView.selectedRange() == NSRange(location: 4, length: 16))
        #expect(textView.selectedRanges.count == 1)
        // Copy the way Command-C does.
        NSPasteboard.general.clearContents()
        textView.copy(nil)
        // Plain text across lines, without line numbers.
        #expect(NSPasteboard.general.string(forType: .string) == "a = 1\nlet b = 2\n")
    }

    func autoIndentCopiesLeadingWhitespace() {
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

    /// Types like the keyboard does, through the text input client.
    private func type(_ text: String, into textView: CodeTextView) {
        textView.insertText(text, replacementRange: NSRange(location: NSNotFound, length: 0))
    }

    func bracketsCloseWrapAndDelete() {
        let (_, editor) = makeEditor("let a = ")
        let textView = editor.textView
        textView.setSelectedRange(NSRange(location: 8, length: 0))
        type("(", into: textView)
        #expect(textView.string == "let a = ()")
        #expect(textView.selectedRange() == NSRange(location: 9, length: 0))
        type("1", into: textView)
        type(")", into: textView)
        #expect(textView.string == "let a = (1)")
        #expect(textView.selectedRange() == NSRange(location: 11, length: 0))

        // Wrapping a selection.
        textView.setSelectedRange(NSRange(location: 4, length: 1))
        type("[", into: textView)
        #expect(textView.string == "let [a] = (1)")
        #expect(textView.selectedRange() == NSRange(location: 5, length: 1))

        // Deleting an empty pair.
        textView.setSelectedRange(NSRange(location: 13, length: 0))
        type("{", into: textView)
        #expect(textView.string == "let [a] = (1){}")
        textView.deleteBackward(nil)
        #expect(textView.string == "let [a] = (1)")

        // Return between braces opens an indented block.
        textView.setSelectedRange(NSRange(location: 13, length: 0))
        type("{", into: textView)
        textView.insertNewline(nil)
        #expect(textView.string == "let [a] = (1){\n    \n}")
        #expect(textView.selectedRange() == NSRange(location: 19, length: 0))

        // Turned off, characters are inserted as typed.
        textView.closesBrackets = false
        textView.setSelectedRange(NSRange(location: 0, length: 0))
        type("(", into: textView)
        #expect(textView.string.hasPrefix("(let"))
    }

    func bracketsStayLiteralInStrings() {
        let (_, editor) = makeEditor("let s = \"ab\"")
        let textView = editor.textView
        textView.highlightNow()
        textView.setSelectedRange(NSRange(location: 10, length: 0)) // between a and b
        type("(", into: textView)
        #expect(textView.string == "let s = \"a(b\"")
        // Typing over the closing quote still works.
        textView.highlightNow()
        textView.setSelectedRange(NSRange(location: 12, length: 0))
        type("\"", into: textView)
        #expect(textView.string == "let s = \"a(b\"")
        #expect(textView.selectedRange() == NSRange(location: 13, length: 0))
    }

    func matchingBracketsAreOutlined() throws {
        let (_, editor) = makeEditor("f(a[0], \")\")")
        layout(editor)
        let textView = editor.textView
        textView.highlightNow()
        textView.setSelectedRange(NSRange(location: 1, length: 0)) // before "("
        let match = try #require(textView.bracketMatch)
        // The ")" in the string is skipped.
        #expect(match == CodeBrackets.Match(
            opening: NSRange(location: 1, length: 1),
            closing: NSRange(location: 11, length: 1)
        ))
        #expect(!textView.engine.segmentFrames(for: match.closing).isEmpty)
        textView.setSelectedRange(NSRange(location: 2, length: 1))
        #expect(textView.bracketMatch == nil)
        textView.setSelectedRange(NSRange(location: 3, length: 0))
        #expect(textView.bracketMatch?.closing == NSRange(location: 5, length: 1))
        textView.highlightsMatchingBrackets = false
        #expect(textView.bracketMatch == nil)
    }

    func invisibleCharactersAndPageGuide() throws {
        let (_, editor) = makeEditor("a b\tc\nd", language: nil)
        layout(editor)
        let textView = editor.textView
        let marks = textView.engine.invisibleMarks(in: CGRect(x: 0, y: 0, width: 10_000, height: 10_000))
        #expect(marks.map(\.symbol) == ["\u{00B7}", "\u{2192}", "\u{00AC}"])
        #expect(marks.map(\.offset) == [1, 3, 5])
        #expect(marks[0].origin.y == marks[1].origin.y)
        #expect(marks[0].origin.x < marks[1].origin.x)
        // Marks are only collected for the rectangle asked for.
        #expect(textView.engine.invisibleMarks(in: CGRect(x: 0, y: 5_000, width: 100, height: 10)).isEmpty)

        let guide10 = textView.engine.pageGuideX(column: 10)
        let guide80 = textView.engine.pageGuideX(column: 80)
        #expect(guide80 > guide10)
        #expect(abs((guide80 - guide10) / 70 - (guide10 - textView.engine.pageGuideX(column: 0)) / 10) < 0.01)

        // Drawing: the guide darkens its column below the text.
        textView.theme = .githubLight
        textView.pageGuideColumn = 10
        textView.showsInvisibleCharacters = true
        let bounds = textView.visibleRect
        let bitmap = try #require(textView.bitmapImageRepForCachingDisplay(in: bounds))
        textView.cacheDisplay(in: bounds, to: bitmap)
        let scale = CGFloat(bitmap.pixelsWide) / bounds.width
        let x = Int(((textView.textContainerOrigin.x + guide10).rounded() - bounds.minX) * scale)
        let y = Int((bounds.height - 10) * scale)
        let onGuide = try #require(bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB))
        let beside = try #require(bitmap.colorAt(x: x + Int(6 * scale), y: y)?.usingColorSpace(.sRGB))
        #expect(onGuide.brightnessComponent < beside.brightnessComponent)
    }

    func swiftUIModifiersConfigureTheEditor() throws {
        let hosting = NSHostingView(rootView: ModifierHost())
        hosting.frame = NSRect(x: 0, y: 0, width: 400, height: 200)
        let window = NSWindow(
            contentRect: hosting.frame, styleMask: [.titled], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = hosting
        hosting.layoutSubtreeIfNeeded()
        let textView = try #require(Self.find(CodeEditorView.self, in: hosting)).textView
        #expect(!textView.closesBrackets)
        #expect(!textView.highlightsMatchingBrackets)
        #expect(textView.showsInvisibleCharacters)
        #expect(textView.pageGuideColumn == 100)
        #expect(textView.definitionAction != nil)
        #expect(textView.fileDropAction != nil)
        #expect(textView.fileDropTypes == [.pdf])
        #expect(textView.filePasteAction != nil)
        #expect(textView.filePasteTypes == [.png, .tiff])
        #expect(textView.checksSpelling)
        #expect(textView.isContinuousSpellCheckingEnabled)
        window.close()
    }

    func dropsFiles() {
        let (window, editor) = makeEditor("#let x = 1\n", language: "typst")
        defer { window.close() }
        let textView = editor.textView
        let image = URL(filePath: "/tmp/Photo.PNG")
        let pdf = URL(filePath: "/tmp/paper.pdf")
        let text = URL(filePath: "/tmp/notes.txt")
        let folder = URL(filePath: "/tmp/pictures/", directoryHint: .isDirectory)
        let web = URL(string: "https://example.com/a.png")!
        #expect(CodeTextView.droppableFiles([image, pdf, text, folder, web], types: [.image]) == [image])
        #expect(CodeTextView.droppableFiles([image, pdf, text], types: [.image, .pdf]) == [image, pdf])

        // Without an action, files go to the text view as before.
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("CodeFileDrop-\(UUID().uuidString)"))
        defer { pasteboard.releaseGlobally() }
        pasteboard.clearContents()
        pasteboard.writeObjects([image as NSURL, text as NSURL])
        #expect(textView.droppableFiles(in: pasteboard).isEmpty)
        #expect(!textView.dropFiles([image], at: 3))

        var drops: [([URL], Int)] = []
        textView.fileDropAction = { files, offset in drops.append((files, offset)) }
        #expect(textView.acceptableDragTypes.contains(.fileURL))
        #expect(textView.droppableFiles(in: pasteboard) == [image])
        #expect(textView.dropFiles([image], at: 99))
        #expect(drops.count == 1)
        #expect(drops.first?.0 == [image])
        // Offsets past the end land at the end, with the caret there.
        #expect(drops.first?.1 == 11)
        #expect(textView.selectedRange() == NSRange(location: 11, length: 0))
        #expect(textView.dropFiles([image], at: 5))
        #expect(drops.last?.1 == 5)
        #expect(!textView.dropFiles([], at: 5))
        #expect(drops.count == 2)

        // A read-only editor takes no files.
        textView.isEditable = false
        #expect(textView.droppableFiles(in: pasteboard).isEmpty)
    }

    func pastesFiles() throws {
        let (window, editor) = makeEditor("#let x = 1\n", language: "typst")
        defer { window.close() }
        let textView = editor.textView
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("CodeFilePaste-\(UUID().uuidString)"))
        defer { pasteboard.releaseGlobally() }
        let bytes = Data([1, 2, 3])
        func copy(_ data: [(NSPasteboard.PasteboardType, Data)]) {
            pasteboard.clearContents()
            for (type, data) in data { pasteboard.setData(data, forType: type) }
        }

        // Without an action, the text view pastes as before.
        copy([(.tiff, Data([9])), (.png, bytes)])
        #expect(textView.filePasteContent(in: pasteboard) == nil)
        #expect(!textView.pasteFiles(from: pasteboard))

        // Image data becomes a file of the preferred type.
        var pastes: [([URL], NSRange)] = []
        textView.filePasteAction = { files, range in pastes.append((files, range)) }
        textView.filePasteTypes = [.png, .tiff]
        textView.setSelectedRange(NSRange(location: 5, length: 1))
        #expect(textView.pasteFiles(from: pasteboard))
        #expect(pastes.count == 1)
        #expect(pastes.first?.1 == NSRange(location: 5, length: 1))
        let file = try #require(pastes.first?.0.first)
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        #expect(file.lastPathComponent == "pasted-image.png")
        #expect(try Data(contentsOf: file) == bytes)
        // The action changes the text, not the view.
        #expect(textView.string == "#let x = 1\n")

        // Text wins over a picture of it; other types are left alone.
        pasteboard.setString("cell", forType: .string)
        #expect(textView.filePasteContent(in: pasteboard) == nil)
        copy([(.pdf, bytes)])
        #expect(textView.filePasteContent(in: pasteboard) == nil)

        // Copied files are taken although their names are there as text.
        let image = URL(filePath: "/tmp/Photo.PNG")
        pasteboard.clearContents()
        pasteboard.writeObjects([image as NSURL, URL(filePath: "/tmp/notes.txt") as NSURL])
        #expect(textView.filePasteContent(in: pasteboard) == .files([image]))
        #expect(textView.pasteFiles(from: pasteboard))
        #expect(pastes.last?.0 == [image])

        // A read-only editor takes nothing.
        textView.isEditable = false
        #expect(textView.filePasteContent(in: pasteboard) == nil)
    }

    func goesToDefinitions() {
        let (window, editor) = makeEditor("#let x = 1\n#x", language: "typst")
        defer { window.close() }
        let textView = editor.textView
        let item = NSMenuItem(title: "Go to Definition", action: #selector(CodeTextView.goToDefinition(_:)), keyEquivalent: "")
        #expect(!textView.validateUserInterfaceItem(item))
        var requests: [(String, Int)] = []
        textView.definitionAction = { text, offset in requests.append((text, offset)) }
        #expect(textView.validateUserInterfaceItem(item))
        textView.setSelectedRange(NSRange(location: 12, length: 0))
        textView.goToDefinition(nil)
        #expect(requests.count == 1)
        #expect(requests.first?.0 == "#let x = 1\n#x")
        #expect(requests.first?.1 == 12)
        #expect(CodeTextView.isDefinitionClick([.command]))
        #expect(CodeTextView.isDefinitionClick([.command, .capsLock]))
        #expect(!CodeTextView.isDefinitionClick([.command, .shift]))
        #expect(!CodeTextView.isDefinitionClick([.option]))
        #expect(!CodeTextView.isDefinitionClick([]))
    }

    func fixesApplyAsOneUndoableChange() {
        let (window, editor) = makeEditor("#bxo[a] #bxo[b]", language: "typst")
        defer { window.close() }
        let textView = editor.textView
        let item = NSMenuItem(title: "Show Fixes", action: #selector(CodeTextView.showFixes(_:)), keyEquivalent: "")
        #expect(!textView.validateUserInterfaceItem(item))
        textView.diagnostics = [CodeDiagnostic(range: NSRange(location: 1, length: 3), severity: .error, message: "unknown variable: bxo")]
        #expect(textView.fixesMenuItem(at: 2) == nil)
        textView.fixProvider = { _, diagnostics in
            diagnostics.isEmpty ? [] : [CodeFix(title: "Change to `box`", isPreferred: true, edits: [
                .init(range: NSRange(location: 1, length: 3), text: "box"),
                .init(range: NSRange(location: 9, length: 3), text: "box"),
            ])]
        }
        #expect(textView.validateUserInterfaceItem(item))
        #expect(textView.fixesMenuItem(at: 2)?.title == "Show Fixes")
        #expect(textView.fixesMenuItem(at: 7) == nil)
        #expect(textView.fixDiagnostics(at: NSRange(location: 0, length: 5)).count == 1)

        let fix = CodeFix(title: "Change to `box`", edits: [
            .init(range: NSRange(location: 1, length: 3), text: "box"),
            .init(range: NSRange(location: 9, length: 3), text: "box"),
        ])
        #expect(textView.applyFix(fix))
        #expect(textView.string == "#box[a] #box[b]")
        textView.undoManager?.undo()
        #expect(textView.string == "#bxo[a] #bxo[b]")
        #expect(!textView.applyFix(CodeFix(title: "Too far", edits: [.init(range: NSRange(location: 40, length: 1), text: "")])))
        #expect(textView.string == "#bxo[a] #bxo[b]")
    }

    func spellCheckingKeepsToProse() {
        let source = "= Eine Überschrift\n#let wert = \"Zeichenkette\"\nFließtext mit *fett*."
        let (window, editor) = makeEditor(source, language: "typst")
        defer { window.close() }
        let textView = editor.textView
        #expect(!textView.isContinuousSpellCheckingEnabled)
        textView.checksSpelling = true
        #expect(textView.isContinuousSpellCheckingEnabled)
        let text = source as NSString
        let scopes = textView.spellCheckedScopes
        #expect(textView.engine.isProse(text.range(of: "Überschrift"), scopes: scopes))
        #expect(textView.engine.isProse(text.range(of: "Fließtext mit"), scopes: scopes))
        #expect(textView.engine.isProse(text.range(of: "fett"), scopes: scopes))
        #expect(!textView.engine.isProse(text.range(of: "let"), scopes: scopes))
        #expect(!textView.engine.isProse(text.range(of: "Zeichenkette"), scopes: scopes))
        #expect(textView.engine.isProse(text.range(of: "Fließtext"), scopes: []))
    }

    func lineCommandsCommentAndIndent() {
        // Enough context that the document's unit is clearly two spaces.
        let (_, editor) = makeEditor("func f() {\n  if x {\n    y()\n  }\n  let a = 1\n  let b = 2\n}")
        let textView = editor.textView
        let text = { textView.string }
        let prologue = "func f() {\n  if x {\n    y()\n  }\n"
        // Select both let lines.
        textView.setSelectedRange((text() as NSString).range(of: "let a = 1\n  let b = 2"))
        textView.toggleComment(nil)
        #expect(text() == prologue + "  // let a = 1\n  // let b = 2\n}")
        textView.toggleComment(nil)
        #expect(text() == prologue + "  let a = 1\n  let b = 2\n}")

        // ⌘] indents by the document's unit (two spaces here), ⌘[ outdents.
        textView.indentLines(nil)
        #expect(text() == prologue + "    let a = 1\n    let b = 2\n}")
        textView.outdentLines(nil)
        #expect(text() == prologue + "  let a = 1\n  let b = 2\n}")

        // Tab indents a selection that spans lines; Shift-Tab outdents.
        textView.insertTab(nil)
        #expect(text() == prologue + "    let a = 1\n    let b = 2\n}")
        textView.insertBacktab(nil)
        #expect(text() == prologue + "  let a = 1\n  let b = 2\n}")
        // The selection still covers the same lines.
        #expect((text() as NSString).substring(with: textView.selectedRange()).hasPrefix("let a"))

        // Without a selection across lines, Tab inserts the document's
        // indentation.
        textView.setSelectedRange(NSRange(location: 0, length: 0))
        textView.insertTab(nil)
        #expect(text().hasPrefix("  func"))

        // Menus enable the comment command only for languages with comments.
        let item = NSMenuItem(title: "Comment", action: #selector(CodeTextView.toggleComment(_:)), keyEquivalent: "/")
        #expect(textView.validateUserInterfaceItem(item))
        textView.language = nil
        #expect(!textView.validateUserInterfaceItem(item))
        let before = text()
        textView.toggleComment(nil)
        #expect(text() == before)
    }

    func lineCommandsMoveDuplicateJoinAndSort() {
        let (_, editor) = makeEditor("let b = 2\nlet a = 1\nlet c = 3")
        let textView = editor.textView
        let text = { textView.string }
        textView.setSelectedRange(NSRange(location: 4, length: 0))
        textView.moveLinesDown(nil)
        #expect(text() == "let a = 1\nlet b = 2\nlet c = 3")
        // The insertion point moved with its line.
        #expect(textView.selectedRange() == NSRange(location: 14, length: 0))
        textView.moveLinesUp(nil)
        #expect(text() == "let b = 2\nlet a = 1\nlet c = 3")
        // ⌥⌘] reaches the command without a menu item.
        let event = NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [.command, .option], timestamp: 0,
            windowNumber: editor.window?.windowNumber ?? 0, context: nil, characters: "]",
            charactersIgnoringModifiers: "]", isARepeat: false, keyCode: 30
        )!
        editor.window?.makeFirstResponder(textView)
        #expect(textView.performKeyEquivalent(with: event))
        #expect(text() == "let a = 1\nlet b = 2\nlet c = 3")

        textView.selectAll(nil)
        textView.sortLinesDescending(nil)
        #expect(text() == "let c = 3\nlet b = 2\nlet a = 1")
        textView.sortLinesAscending(nil)
        #expect(text() == "let a = 1\nlet b = 2\nlet c = 3")

        textView.setSelectedRange(NSRange(location: 0, length: 0))
        textView.duplicateLines(nil)
        #expect(text() == "let a = 1\nlet a = 1\nlet b = 2\nlet c = 3")
        textView.deleteLines(nil)
        #expect(text() == "let a = 1\nlet b = 2\nlet c = 3")
        textView.setSelectedRange(NSRange(location: 0, length: 0))
        textView.joinLines(nil)
        #expect(text() == "let a = 1 let b = 2\nlet c = 3")

        let item = NSMenuItem(title: "Move Line Up", action: #selector(CodeTextView.moveLinesUp(_:)), keyEquivalent: "")
        #expect(textView.validateUserInterfaceItem(item))
        textView.isEditable = false
        #expect(!textView.validateUserInterfaceItem(item))
    }

    func occurrencesAreSelectedAndTypedIntoTogether() {
        let (_, editor) = makeEditor("let item = items[0]\nprint(item)\nuse(item)", language: nil)
        let textView = editor.textView
        textView.setSelectedRange(NSRange(location: 5, length: 0))
        // The first call selects the word, the next ones add whole-word matches.
        textView.selectNextOccurrence(nil)
        #expect(textView.selectedRanges.map(\.rangeValue) == [NSRange(location: 4, length: 4)])
        textView.selectNextOccurrence(nil)
        textView.selectNextOccurrence(nil)
        #expect(textView.selectedRanges.count == 3)
        textView.insertText("entry", replacementRange: NSRange(location: NSNotFound, length: 0))
        #expect(textView.string == "let entry = items[0]\nprint(entry)\nuse(entry)")
        textView.deleteBackward(nil)
        #expect(textView.string == "let entr = items[0]\nprint(entr)\nuse(entr)")

        textView.setSelectedRange(NSRange(location: 4, length: 0))
        textView.selectAllOccurrences(nil)
        #expect(textView.selectedRanges.count == 3)
    }

    func tabFollowsTheIndentation() {
        let (_, editor) = makeEditor("func f() {\n  a()\n}")
        let textView = editor.textView
        // Column 5 with a two-space unit: one space to the next stop.
        textView.setSelectedRange(NSRange(location: 16, length: 0))
        textView.insertTab(nil)
        #expect(textView.string == "func f() {\n  a() \n}")
        textView.indentation = .tabs
        textView.insertTab(nil)
        #expect(textView.string == "func f() {\n  a() \t\n}")
        textView.indentation = .spaces(4)
        textView.setSelectedRange(NSRange(location: 11, length: 0))
        textView.indentLines(nil)
        #expect(textView.string == "func f() {\n      a() \t\n}")

        // A Makefile without indented lines indents with tabs.
        let (_, make) = makeEditor("all:\n", language: "makefile")
        make.textView.setSelectedRange(NSRange(location: 5, length: 0))
        make.textView.insertTab(nil)
        #expect(make.textView.string == "all:\n\t")
    }

    func foldingHidesAndRestoresLines() throws {
        let source = "struct A {\n    func f() {\n        g()\n        h()\n    }\n}\nlet after = 1"
        let (_, editor) = makeEditor(source)
        layout(editor)
        let textView = editor.textView
        let visibleLines = { textView.viewportFragments.map(\.line) }
        #expect(visibleLines() == [0, 1, 2, 3, 4, 5, 6])
        #expect(textView.engine.isFoldHeader(1))

        // Folding line 1 hides its body; the closing brace stays.
        textView.toggleFold(header: 1)
        layout(editor)
        #expect(visibleLines() == [0, 1, 4, 5, 6])
        #expect(textView.string == source) // the text is unchanged
        let labels = editor.lineNumberGutter.labels().map(\.number)
        #expect(labels == [1, 2, 5, 6, 7])
        let placeholder = try #require(textView.engine.foldPlaceholders().first)
        #expect(placeholder.rect.width > 0)

        // Editing before the fold moves it; it stays folded.
        textView.setSelectedRange(NSRange(location: 0, length: 0))
        textView.insertText("// x\n", replacementRange: NSRange(location: 0, length: 0))
        layout(editor)
        #expect(textView.foldedRanges.count == 1)
        #expect(visibleLines() == [0, 1, 2, 5, 6, 7])

        // Selecting into the fold, as find does, opens it.
        let hidden = (textView.string as NSString).range(of: "h()")
        textView.setSelectedRange(hidden)
        layout(editor)
        #expect(textView.foldedRanges.isEmpty)
        #expect(visibleLines().count == 8)

        // Folding at the insertion point and unfolding all.
        textView.setSelectedRange((textView.string as NSString).range(of: "g()"))
        textView.fold(nil)
        #expect(textView.foldedRanges.count == 1)
        // The insertion point moved to the header line, outside the fold.
        #expect(!NSLocationInRange(textView.selectedRange().location, textView.foldedRanges[0]))
        textView.unfoldAll(nil)
        #expect(textView.foldedRanges.isEmpty)

        // Turning folding off unfolds.
        textView.toggleFold(header: 2)
        textView.allowsFolding = false
        #expect(textView.foldedRanges.isEmpty)
    }

    /// A click on the line number or the diff bar must not hide code.
    func onlyTheDisclosureMarkFolds() throws {
        let (window, editor) = makeEditor("func f() {\n    g()\n    h()\n}")
        defer { window.close() }
        layout(editor)
        let textView = editor.textView
        let gutter = editor.lineNumberGutter
        let header = try #require(gutter.labels().first)
        func click(x: CGFloat) throws {
            let point = gutter.convert(NSPoint(x: x, y: header.top + header.height / 2), to: nil)
            let event = try #require(NSEvent.mouseEvent(
                with: .leftMouseDown, location: point, modifierFlags: [], timestamp: 0,
                windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1
            ))
            gutter.mouseDown(with: event)
        }
        let column = gutter.ruleThickness - LineNumberGutter.foldColumnWidth
        for x in [1, column / 2, column - 1] {
            try click(x: x)
            #expect(textView.foldedRanges.isEmpty, "x = \(x)")
        }
        try click(x: column + LineNumberGutter.foldColumnWidth / 2)
        #expect(textView.foldedRanges.count == 1)
        layout(editor)
        try click(x: column + LineNumberGutter.foldColumnWidth / 2)
        #expect(textView.foldedRanges.isEmpty)
    }

    func semanticHighlightsColorAndFollowEdits() throws {
        let (_, editor) = makeEditor("let value = 1\nprint(value)")
        layout(editor)
        let textView = editor.textView
        textView.theme = .githubLight
        let functionColor = try #require(textView.theme.style(forScope: "title.function")?.color)
        let plain = color(at: 4, in: textView)
        #expect(plain != functionColor)

        textView.semanticHighlights = [SemanticHighlight(range: NSRange(location: 4, length: 5), scope: "title.function")]
        layout(editor)
        #expect(color(at: 4, in: textView) == functionColor)

        // Typing before the highlight moves it with the word.
        textView.insertText("  ", replacementRange: NSRange(location: 0, length: 0))
        #expect(textView.semanticHighlights.map(\.range) == [NSRange(location: 6, length: 5)])
        textView.highlightNow()
        layout(editor)
        #expect(color(at: 6, in: textView) == functionColor)

        // Typing inside it drops it until new highlights arrive.
        textView.insertText("x", replacementRange: NSRange(location: 8, length: 0))
        #expect(textView.semanticHighlights.isEmpty)

        // Highlights also apply to plain text.
        textView.language = nil
        textView.semanticHighlights = [SemanticHighlight(range: NSRange(location: 0, length: 3), scope: "title.function")]
        layout(editor)
        #expect(color(at: 0, in: textView) == functionColor)
    }

    func diagnosticsAndEditObservers() throws {
        let (_, editor) = makeEditor("let value = compute()\nprint(value)")
        layout(editor)
        let textView = editor.textView
        let call = (textView.string as NSString).range(of: "compute")
        textView.diagnostics = [
            CodeDiagnostic(range: call, severity: .warning, message: "Deprecated"),
            CodeDiagnostic(range: call, severity: .error, message: "Cannot find 'compute' in scope"),
            CodeDiagnostic(range: NSRange(location: 22, length: 0), severity: .hint, message: "Hint"),
        ]
        #expect(textView.engine.diagnosticsByLine()[0]?.severity == .error)
        #expect(textView.engine.diagnosticsByLine()[1]?.severity == .hint)
        #expect(textView.diagnostics(at: call.location + 2).count == 2)
        #expect(!textView.engine.diagnosticUnderlines(in: CGRect(x: 0, y: 0, width: 10_000, height: 10_000)).isEmpty)
        let inline = textView.engine.inlineDiagnostics()
        #expect(inline.map(\.diagnostic.message) == ["Cannot find 'compute' in scope", "Hint"])

        // Drawing everything doesn't trap.
        let bounds = textView.visibleRect
        let bitmap = try #require(textView.bitmapImageRepForCachingDisplay(in: bounds))
        textView.cacheDisplay(in: bounds, to: bitmap)
        editor.lineNumberGutter.display()

        // Edit observers see each edit until they're cancelled.
        var edits: [(NSRange, Int)] = []
        let observation = textView.addEditObserver { range, delta in edits.append((range, delta)) }
        textView.insertText("// ", replacementRange: NSRange(location: 0, length: 0))
        #expect(edits.count == 1)
        #expect(edits.first?.0 == NSRange(location: 0, length: 3))
        #expect(edits.first?.1 == 3)
        // The diagnostics moved with the edit.
        #expect(textView.diagnostics.first?.range.location == call.location + 3)
        observation.cancel()
        textView.insertText("x", replacementRange: NSRange(location: 0, length: 0))
        #expect(edits.count == 1)
    }

    func swiftUIOverlayModifiers() throws {
        let recorder = EditRecorder()
        let hosting = NSHostingView(rootView: OverlayHost(recorder: recorder))
        hosting.frame = NSRect(x: 0, y: 0, width: 400, height: 200)
        let window = NSWindow(
            contentRect: hosting.frame, styleMask: [.titled], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = hosting
        hosting.layoutSubtreeIfNeeded()
        let textView = try #require(Self.find(CodeEditorView.self, in: hosting)).textView
        #expect(textView.semanticHighlights.map(\.scope) == ["type"])
        #expect(textView.diagnostics.map(\.message) == ["Unused"])
        textView.insertText("x", replacementRange: NSRange(location: 0, length: 0))
        #expect(recorder.edits.count == 1)
        #expect(recorder.edits.first?.text == "xlet a = 1")
        window.close()
    }

    func viewportHooksFeedTheGutter() {
        let source = (1...30).map { "let value\($0) = \($0)" }.joined(separator: "\n")
        let (_, editor) = makeEditor(source)
        editor.firstLineNumber = 100
        layout(editor)
        let textView = editor.textView
        #expect(!textView.viewportFragments.isEmpty)
        #expect(textView.viewportFragments.first?.line == 0)
        #expect(textView.viewportEndOffset > 0)
        let gutter = editor.lineNumberGutter
        let labels = gutter.labels()
        #expect(labels.first?.number == 1)
        #expect(labels.first?.text == "100")
        #expect(labels.count >= 5)
        let baselines = labels.map(\.baseline)
        #expect(baselines == baselines.sorted())
        #expect(gutter.ruleThickness > 20)
    }

    func gutterWidthFollowsTheFont() {
        for source in ["", "a\nb"] {
            let (window, editor) = makeEditor(source)
            defer { window.close() }
            let gutter = editor.lineNumberGutter
            gutter.refresh()
            let original = editor.textView.theme
            let width = gutter.ruleThickness
            var large = original
            large.font.size = original.font.size * 3
            editor.textView.theme = large
            #expect(gutter.ruleThickness > width)
            editor.textView.theme = original
            #expect(gutter.ruleThickness == width)
        }
    }

    func gutterGrowsWithTheLineCount() {
        let (_, editor) = makeEditor("a")
        editor.lineNumberGutter.refresh()
        let narrow = editor.lineNumberGutter.ruleThickness
        editor.textView.string = String(repeating: "x\n", count: 12_000)
        editor.lineNumberGutter.refresh()
        #expect(editor.lineNumberGutter.ruleThickness > narrow)
        editor.showsLineNumbers = false
        #expect(!editor.rulersVisible)
    }

    func themeAndLanguageChangesRestyle() throws {
        let (_, editor) = makeEditor("let a = 1")
        let textView = editor.textView
        textView.theme = HighlightTheme(palette: .nord)
        textView.highlightNow()
        let keyword = try #require(expectedColor("keyword", in: textView))
        #expect(color(at: 0, in: textView) == keyword)
        #expect(textView.backgroundColor == textView.theme.backgroundColor)
        textView.language = nil
        #expect(textView.document == nil)
        // Without a language, text gets the theme's foreground color.
        #expect(color(at: 0, in: textView) == textView.theme.foregroundColor)
    }

    func boldAndItalicGoToTheTextStorage() throws {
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

    func wrappingCanBeTurnedOff() {
        let (_, editor) = makeEditor(String(repeating: "x", count: 2_000))
        editor.wrapsLines = false
        layout(editor)
        #expect(editor.hasHorizontalScroller)
        #expect(editor.textView.textContainer?.widthTracksTextView == false)
        editor.wrapsLines = true
        #expect(editor.textView.textContainer?.widthTracksTextView == true)
    }

    func gutterShowsCustomLabelsAndDeletions() {
        let (window, editor) = makeEditor("a\nb\nc", language: nil)
        defer { window.close() }
        layout(editor)
        let gutter = editor.lineNumberGutter
        #expect(gutter.labels().map(\.text) == ["1", "2", "3"])
        let narrow = gutter.ruleThickness

        editor.lineNumberLabels = ["1 1", "", "2 3"]
        editor.textView.lineDecorations = CodeLineDecorations(diffMarkers: [1: .removed], deletions: [2, 4])
        layout(editor)
        #expect(gutter.labels().map(\.text) == ["1 1", "", "2 3"])
        #expect(gutter.ruleThickness > narrow)
        editor.textView.display()
        gutter.display()

        // Lines past the labels show their numbers.
        editor.lineNumberLabels = ["x"]
        layout(editor)
        #expect(gutter.labels().map(\.text) == ["x", "2", "3"])
        editor.lineNumberLabels = nil
        layout(editor)
        #expect(gutter.labels().map(\.text) == ["1", "2", "3"])
        #expect(gutter.ruleThickness == narrow)
        #expect(!CodeLineDecorations(deletions: [1]).isEmpty)
    }

    func semanticHighlightsUseRoleStyles() throws {
        let (window, editor) = makeEditor("let value = 1", language: nil)
        defer { window.close() }
        let textView = editor.textView
        textView.theme = HighlightTheme(palette: .githubLight)
        let functionColor = try #require(textView.theme.style(for: .function)?.color)
        layout(editor)
        #expect(color(at: 4, in: textView) != functionColor)
        textView.semanticHighlights = [SemanticHighlight(range: NSRange(location: 4, length: 5), scope: "title.function")]
        layout(editor)
        #expect(color(at: 4, in: textView) == functionColor)
    }

    func decorationsAreAccepted() {
        let (_, editor) = makeEditor("a\nb\nc")
        editor.textView.lineDecorations = CodeLineDecorations(highlightedLines: [1], diffMarkers: [2: .added])
        layout(editor)
        editor.textView.display()
        editor.lineNumberGutter.display()
        #expect(editor.textView.lineDecorations.diffMarkers[2] == .added)
    }

    func largeDocumentsHighlightInTheBackground() async throws {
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

    /// Prints where the time goes for 5,000 lines; asserts nothing.
    func performanceBreakdown() {
        let source = (1...5_000).map { "let value\($0) = \"\($0)\" // \($0)" }.joined(separator: "\n")
        let clock = ContinuousClock()
        _ = Highlighter.shared.highlight("let a = 1", as: "swift")

        var start = clock.now
        _ = Highlighter.shared.highlight(source, as: "swift")
        print("PERF whole document:", clock.now - start)

        start = clock.now
        var document = IncrementalHighlighter(language: "swift", source: source)
        _ = document.highlightPendingLines(in: source)
        print("PERF line model only:", clock.now - start)

        for (name, theme) in [("github (bold)", HighlightTheme.github), ("nord (no traits)", HighlightTheme(palette: .nord))] {
            let (window, editor) = makeEditor("", language: nil)
            editor.textView.theme = theme
            editor.textView.string = source
            start = clock.now
            editor.textView.language = "swift"
            editor.textView.highlightNow()
            print("PERF editor highlightNow, \(name):", clock.now - start)
            window.close()
        }
    }

    func bindingGetsContiguousText() throws {
        typealias Coordinator = CodeEditor.Coordinator
        let samples = ["", "a", String(repeating: "let caf\u{E9} = \"😀\"\n", count: 50),
                       String(repeating: "cafe\u{301} \u{FEFF}\r\n", count: 50)]
        for sample in samples {
            let bridged = NSMutableString(string: sample) as String
            let copy = Coordinator.contiguous(bridged)
            #expect(copy.isContiguousUTF8)
            #expect(copy.utf8.elementsEqual(sample.utf8))
            #expect(Coordinator.sameBytes(copy, bridged) && Coordinator.sameBytes(copy, sample))
            #expect(!Coordinator.sameBytes(copy, bridged + "x"))
        }
        // Canonically equal, but other bytes.
        #expect(!Coordinator.sameBytes("caf\u{E9}", "cafe\u{301}"))
        // An unpaired surrogate is repaired as Swift's bridging does.
        let broken = NSString(characters: [0x61, 0xD83D, 0x62] as [unichar], length: 3) as String
        #expect(Coordinator.contiguous(broken).utf8.elementsEqual("a\u{FFFD}b".utf8))

        let model = EditorModel(text: samples[2])
        let hosting = NSHostingView(rootView: EditorHost(model: model))
        hosting.frame = NSRect(x: 0, y: 0, width: 400, height: 200)
        hosting.layoutSubtreeIfNeeded()
        let textView = try #require(Self.find(CodeEditorView.self, in: hosting)).textView
        textView.insertText("x", replacementRange: NSRange(location: 0, length: 0))
        #expect(model.text.isContiguousUTF8)
        #expect(model.text.utf8.elementsEqual(("x" + samples[2]).utf8))
    }

    func swiftUIEditorSyncsTheBinding() throws {
        // A model like an app's, so SwiftUI sees changes from outside.
        let model = EditorModel(text: "let a = 1")
        let hosting = NSHostingView(rootView: EditorHost(model: model))
        hosting.frame = NSRect(x: 0, y: 0, width: 400, height: 200)
        let window = NSWindow(
            contentRect: hosting.frame, styleMask: [.titled], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = hosting
        hosting.layoutSubtreeIfNeeded()
        let editorView = try #require(Self.find(CodeEditorView.self, in: hosting))
        #expect(editorView.textView.string == "let a = 1")
        #expect(editorView.firstLineNumber == 5)
        #expect(!editorView.wrapsLines)
        editorView.textView.insertText("x", replacementRange: NSRange(location: 9, length: 0))
        #expect(model.text == "let a = 1x")
        // A change from outside replaces the text.
        model.text = "var b = 2"
        for _ in 0..<40 where editorView.textView.string != "var b = 2" {
            RunLoop.current.run(until: Date().addingTimeInterval(0.05))
            hosting.layoutSubtreeIfNeeded()
        }
        #expect(editorView.textView.string == "var b = 2")
        window.close()
    }

    func swiftUIEditorSyncsTheSelection() throws {
        let source = (1...200).map { "let value\($0) = \($0)" }.joined(separator: "\n")
        let model = SelectionModel(text: source)
        let hosting = NSHostingView(rootView: SelectionHost(model: model))
        hosting.frame = NSRect(x: 0, y: 0, width: 400, height: 200)
        let window = NSWindow(
            contentRect: hosting.frame, styleMask: [.titled], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = hosting
        hosting.layoutSubtreeIfNeeded()
        let editorView = try #require(Self.find(CodeEditorView.self, in: hosting))
        func settle(until done: () -> Bool) {
            for _ in 0..<40 where !done() {
                RunLoop.current.run(until: Date().addingTimeInterval(0.05))
                hosting.layoutSubtreeIfNeeded()
            }
        }

        // Moving the cursor in the editor updates the binding.
        editorView.textView.setSelectedRange(NSRange(location: 4, length: 5))
        settle { model.selection != nil }
        let selection = try #require(model.selection)
        guard case .selection(let range) = selection.indices else {
            Issue.record("expected a single range")
            return
        }
        #expect(model.text[range] == "value")

        // Typing moves the insertion point; the binding follows, with
        // indices into the new text.
        editorView.textView.setSelectedRange(NSRange(location: 0, length: 0))
        editorView.textView.insertText("// ", replacementRange: NSRange(location: 0, length: 0))
        settle { model.selection?.isInsertion == true }
        guard case .selection(let insertion)? = model.selection?.indices else {
            Issue.record("expected an insertion point")
            return
        }
        #expect(model.text[..<insertion.lowerBound] == "// ")

        // Setting the binding selects the text and scrolls to it.
        let lastLine = try #require(model.text.range(of: "let value200"))
        model.selection = TextSelection(range: lastLine)
        settle { editorView.textView.selectedRange() != NSRange(location: 3, length: 0) }
        #expect(editorView.textView.selectedRange() == NSRange(lastLine, in: model.text))
        #expect(editorView.contentView.bounds.minY > 0)
        window.close()
    }

    private static func find<T: NSView>(_ type: T.Type, in view: NSView) -> T? {
        if let match = view as? T { return match }
        for subview in view.subviews {
            if let match = find(type, in: subview) { return match }
        }
        return nil
    }
}
/// An app-like model for the SwiftUI editor test.
@MainActor
@Observable
final class EditorModel {
    var text: String
    init(text: String) { self.text = text }
}

@available(macOS 27, *)
struct EditorHost: View {
    @Bindable var model: EditorModel
    var body: some View {
        CodeEditor(text: $model.text, language: "swift")
            .codeLineNumbers(startingAt: 5)
            .codeLineWrapping(false)
            .frame(width: 400, height: 200)
    }
}

/// An app-like model with a selection, for the SwiftUI selection test.
@MainActor
@Observable
final class SelectionModel {
    var text: String
    var selection: TextSelection?
    init(text: String) { self.text = text }
}

@available(macOS 27, *)
struct SelectionHost: View {
    @Bindable var model: SelectionModel
    var body: some View {
        CodeEditor(text: $model.text, selection: $model.selection, language: "swift")
            .frame(width: 400, height: 200)
    }
}

@available(macOS 27, *)
struct ModifierHost: View {
    @State private var text = "let a = 1"
    var body: some View {
        CodeEditor(text: $text, language: "swift")
            .codeBracketClosing(false)
            .codeBracketMatching(false)
            .codeInvisibleCharacters()
            .codePageGuide(column: 100)
            .codeDefinition { _, _ in }
            .codeFileDrop(of: [.pdf]) { _, _ in }
            .codeFilePaste(of: [.png, .tiff]) { _, _ in }
            .codeSpellChecking()
            .frame(width: 400, height: 200)
    }
}

/// Records edits reported to `onCodeEdit`.
@MainActor
final class EditRecorder: Sendable {
    nonisolated(unsafe) var edits: [(range: NSRange, delta: Int, text: String)] = []
}

@available(macOS 27, *)
struct OverlayHost: View {
    let recorder: EditRecorder
    @State private var text = "let a = 1"
    var body: some View {
        CodeEditor(text: $text, language: "swift")
            .codeSemanticHighlights([SemanticHighlight(range: NSRange(location: 4, length: 1), scope: "type")])
            .codeDiagnostics([CodeDiagnostic(range: NSRange(location: 4, length: 1), severity: .warning, message: "Unused")])
            .onCodeEdit { range, delta, text in
                recorder.edits.append((range, delta, text))
            }
            .frame(width: 400, height: 200)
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
