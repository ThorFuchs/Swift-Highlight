#if os(iOS)
import UIKit
import SwiftUI
import Synchronization
import Testing
import UniformTypeIdentifiers
@testable import SwiftHighlight
import SwiftHighlightApple
import SwiftHighlightSwiftUI
@testable import SwiftHighlightEditor

@Suite("Code editor on iOS")
@MainActor
struct CodeEditorUIKitTests {
    @Test func usesTextKit2AndCodeFriendlyInput() {
        guard #available(iOS 27, *) else { return }
        CodeEditorUIKitScenarios().usesTextKit2AndCodeFriendlyInput()
    }

    @Test func goesToDefinitionsAndChecksSpelling() {
        guard #available(iOS 27, *) else { return }
        CodeEditorUIKitScenarios().goesToDefinitionsAndChecksSpelling()
    }

    @Test func dropsFiles() {
        guard #available(iOS 27, *) else { return }
        CodeEditorUIKitScenarios().dropsFiles()
    }

    @Test(.timeLimit(.minutes(1))) func pastesFiles() async throws {
        guard #available(iOS 27, *) else { return }
        try await CodeEditorUIKitScenarios().pastesFiles()
    }

    @Test func fixesApplyAsOneUndoableChange() {
        guard #available(iOS 27, *) else { return }
        CodeEditorUIKitScenarios().fixesApplyAsOneUndoableChange()
    }

    @Test func appliesColorsAsRenderingAttributes() throws {
        guard #available(iOS 27, *) else { return }
        try CodeEditorUIKitScenarios().appliesColorsAsRenderingAttributes()
    }

    @Test func typingCascadesAndAutoIndents() throws {
        guard #available(iOS 27, *) else { return }
        try CodeEditorUIKitScenarios().typingCascadesAndAutoIndents()
    }

    @Test func bracketsCloseAndMatch() throws {
        guard #available(iOS 27, *) else { return }
        try CodeEditorUIKitScenarios().bracketsCloseAndMatch()
    }

    @Test func invisibleCharactersAreLaidOut() {
        guard #available(iOS 27, *) else { return }
        CodeEditorUIKitScenarios().invisibleCharactersAreLaidOut()
    }

    @Test func lineCommandsCommentAndIndent() {
        guard #available(iOS 27, *) else { return }
        CodeEditorUIKitScenarios().lineCommandsCommentAndIndent()
    }

    @Test func lineCommandsMoveAndSelectOccurrences() {
        guard #available(iOS 27, *) else { return }
        CodeEditorUIKitScenarios().lineCommandsMoveAndSelectOccurrences()
    }

    @Test func foldingHidesLines() {
        guard #available(iOS 27, *) else { return }
        CodeEditorUIKitScenarios().foldingHidesLines()
    }

    @Test func replaceTextSelectsTheNewText() {
        guard #available(iOS 27, *) else { return }
        CodeEditorUIKitScenarios().replaceTextSelectsTheNewText()
    }

    @Test func snippetTabStops() {
        guard #available(iOS 27, *) else { return }
        CodeEditorUIKitScenarios().snippetTabStops()
    }

    @Test func completionsApplyOnceAndNeverWhenStale() {
        guard #available(iOS 27, *) else { return }
        CodeEditorUIKitScenarios().completionsApplyOnceAndNeverWhenStale()
    }

    @Test func overlaysFollowEdits() throws {
        guard #available(iOS 27, *) else { return }
        try CodeEditorUIKitScenarios().overlaysFollowEdits()
    }

    @Test func gutterDrawsVisibleLineNumbers() {
        guard #available(iOS 27, *) else { return }
        CodeEditorUIKitScenarios().gutterDrawsVisibleLineNumbers()
    }

    @Test func gutterShowsCustomLabelsAndDeletions() {
        guard #available(iOS 27, *) else { return }
        CodeEditorUIKitScenarios().gutterShowsCustomLabelsAndDeletions()
    }

    @Test func swiftUIEditorSyncsTheBinding() throws {
        guard #available(iOS 27, *) else { return }
        try CodeEditorUIKitScenarios().swiftUIEditorSyncsTheBinding()
    }

    @Test func swiftUIEditorSyncsTheSelection() throws {
        guard #available(iOS 27, *) else { return }
        try CodeEditorUIKitScenarios().swiftUIEditorSyncsTheSelection()
    }

    @Test func loadTextStartsANewHistory() {
        guard #available(iOS 27, *) else { return }
        CodeEditorUIKitScenarios().loadTextStartsANewHistory()
    }
}

/// The editor scenarios, available on iOS 27 and later.
@MainActor
@available(iOS 27, *)
struct CodeEditorUIKitScenarios {
    private func makeEditor(_ source: String, language: String? = "swift") -> (UIWindow, CodeTextView) {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 600))
        let textView = CodeTextView(frame: window.bounds, textContainer: nil)
        window.addSubview(textView)
        window.isHidden = false
        textView.language = language
        textView.string = source
        textView.highlightNow()
        layout(textView)
        return (window, textView)
    }

    private func layout(_ textView: CodeTextView) {
        textView.layoutIfNeeded()
        textView.textLayoutManager?.textViewportLayoutController.layoutViewport()
        textView.setNeedsLayout()
        textView.layoutIfNeeded()
    }

    private func color(at offset: Int, in textView: CodeTextView) -> UIColor? {
        guard let manager = textView.textLayoutManager,
              let storage = manager.textContentManager as? NSTextContentStorage,
              let location = storage.location(storage.documentRange.location, offsetBy: offset)
        else { return nil }
        var found: UIColor?
        manager.enumerateRenderingAttributes(from: location, reverse: false) { _, attributes, range in
            let start = storage.offset(from: storage.documentRange.location, to: range.location)
            if start <= offset { found = attributes[.foregroundColor] as? UIColor }
            return false
        }
        return found
    }

    func usesTextKit2AndCodeFriendlyInput() {
        let (_, textView) = makeEditor("let a = 1")
        #expect(textView.textLayoutManager != nil)
        #expect(textView.autocorrectionType == .no)
        #expect(textView.smartQuotesType == .no)
        #expect(textView.isFindInteractionEnabled)
    }

    func dropsFiles() {
        let (_, textView) = makeEditor("#let x = 1\n")
        #expect(textView.textDropDelegate != nil)
        let image = URL(filePath: "/tmp/Photo.png")
        #expect(!textView.dropFiles([image], at: 3))
        var drops: [([URL], Int)] = []
        textView.fileDropAction = { files, offset in drops.append((files, offset)) }
        #expect(textView.dropFiles([image], at: 99))
        #expect(drops.first?.0 == [image])
        #expect(drops.first?.1 == 11)
        #expect(textView.selectedRange == NSRange(location: 11, length: 0))
        #expect(CodeTextView.droppableFiles([image, URL(filePath: "/tmp/a.txt")], types: [.image]) == [image])
    }

    func pastesFiles() async throws {
        let (_, textView) = makeEditor("#let x = 1\n")
        // Types decide: the preferred one, and text wins over a picture.
        #expect(CodeTextView.pasteTypes(ofItems: [[.tiff, .png], [.pdf]], types: [.png, .tiff]) == [.png])
        #expect(CodeTextView.pasteTypes(ofItems: [[.heic], [.jpeg]], types: [.image]) == [.heic, .jpeg])
        #expect(CodeTextView.pasteTypes(ofItems: [[.utf8PlainText, .png]], types: [.image]).isEmpty)

        let pasteboard = UIPasteboard.withUniqueName()
        defer { UIPasteboard.remove(withName: pasteboard.name) }
        let bytes = Data([1, 2, 3])
        pasteboard.setData(bytes, forPasteboardType: UTType.png.identifier)
        #expect(!textView.canPasteFiles(from: pasteboard))
        textView.selectedRange = NSRange(location: 5, length: 1)
        let (files, range) = await withCheckedContinuation { continuation in
            textView.filePasteAction = { files, range in continuation.resume(returning: (files, range)) }
            #expect(textView.canPasteFiles(from: pasteboard))
            #expect(textView.pasteFiles(from: pasteboard))
        }
        #expect(range == NSRange(location: 5, length: 1))
        let file = try #require(files.first)
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        #expect(file.pathExtension == "png")
        #expect(try Data(contentsOf: file) == bytes)
        #expect(textView.text == "#let x = 1\n")
    }

    func goesToDefinitionsAndChecksSpelling() {
        let (_, textView) = makeEditor("#let x = 1\n#x")
        var requests: [Int] = []
        textView.goToDefinition(nil)
        textView.definitionAction = { _, offset in requests.append(offset) }
        textView.selectedRange = NSRange(location: 12, length: 0)
        textView.goToDefinition(nil)
        #expect(requests == [12])
        #expect(textView.spellCheckingType == .no)
        textView.checksSpelling = true
        #expect(textView.spellCheckingType == .yes)
    }

    func fixesApplyAsOneUndoableChange() {
        let (_, textView) = makeEditor("#bxo[a] #bxo[b]")
        #expect(!(textView.keyCommands ?? []).contains { $0.action == #selector(CodeTextView.showFixes(_:)) })
        textView.fixProvider = { _, _ in [] }
        #expect((textView.keyCommands ?? []).contains { $0.action == #selector(CodeTextView.showFixes(_:)) })
        let fix = CodeFix(title: "Change to `box`", edits: [
            .init(range: NSRange(location: 1, length: 3), text: "box"),
            .init(range: NSRange(location: 9, length: 3), text: "box"),
        ])
        #expect(textView.applyFix(fix))
        #expect(textView.text == "#box[a] #box[b]")
        #expect(!textView.applyFix(CodeFix(title: "Too far", edits: [.init(range: NSRange(location: 40, length: 1), text: "")])))
    }

    func appliesColorsAsRenderingAttributes() throws {
        let (_, textView) = makeEditor("let a = 1 // note")
        let keyword = try #require(textView.theme.style(forScope: "keyword")?.color)
        let comment = try #require(textView.theme.style(forScope: "comment")?.color)
        #expect(color(at: 0, in: textView) == keyword)
        #expect(color(at: 12, in: textView) == comment)
    }

    func typingCascadesAndAutoIndents() throws {
        let (_, textView) = makeEditor("func f() {\n    let a = 1\n}")
        let comment = try #require(textView.theme.style(forScope: "comment")?.color)
        textView.selectedRange = NSRange(location: 0, length: 0)
        textView.insertText("/*")
        textView.highlightNow()
        #expect(color(at: 20, in: textView) == comment)

        let afterLet = (textView.string as NSString).range(of: "= 1").upperBound
        textView.selectedRange = NSRange(location: afterLet, length: 0)
        textView.insertText("\n")
        #expect(textView.string.contains("= 1\n    \n}"))
    }

    func replaceTextSelectsTheNewText() {
        let (_, textView) = makeEditor("old a old b", language: "typst")
        #expect(textView.replaceText(in: NSRange(location: 0, length: 9), with: "new a new"))
        #expect(textView.string == "new a new b")
        #expect(textView.selectedRange == NSRange(location: 0, length: 9))
        #expect(textView.replaceText(in: NSRange(location: 0, length: 3), with: ""))
        #expect(textView.string == " a new b")
        #expect(!textView.replaceText(in: NSRange(location: 7, length: 5), with: "x"))
    }

    /// #42 and #43 on the shared controller: a completion and a snippet
    /// apply once through one native edit; a list stale after Backspace
    /// leaves the suffix alone, by keyboard or by a tap on its row.
    func completionsApplyOnceAndNeverWhenStale() {
        let lead = "😀 "
        let start = (lead as NSString).length
        let item = CodeCompletion(label: "print", range: NSRange(location: start, length: 2),
                                  insertText: "print(${1:x})$0", isSnippet: true)
        let (_, textView) = makeEditor(lead + "pr!")
        textView.selectedRange = NSRange(location: start + 2, length: 0)
        textView.completionController.show(CodeCompletionList([item], text: textView.string, insertionPoint: start + 2))
        textView.completionController.accept()
        #expect(textView.string == lead + "print(x)!")
        #expect(textView.selectedRange == NSRange(location: start + 6, length: 1))
        textView.completionController.accept()
        #expect(textView.string == lead + "print(x)!")

        textView.string = lead + "pr!"
        textView.selectedRange = NSRange(location: start + 2, length: 0)
        textView.completionController.show(CodeCompletionList([item], text: textView.string, insertionPoint: start + 2))
        textView.deleteBackward()
        #expect(textView.string == lead + "p!")
        textView.completionController.accept()
        textView.completionController.accept(index: 0, candidate: item)
        #expect(textView.string == lead + "p!")
        #expect(textView.completionController.snippet == nil)

        // Not editable: nothing changes and no tab stops start.
        textView.string = lead + "pr!"
        textView.selectedRange = NSRange(location: start + 2, length: 0)
        textView.isEditable = false
        textView.insertSnippet("print(${1:x})$0", replacing: NSRange(location: start, length: 2))
        #expect(textView.string == lead + "pr!")
        #expect(textView.selectedRange == NSRange(location: start + 2, length: 0))
        #expect(textView.completionController.snippet == nil)
        textView.isEditable = true
    }

    func snippetTabStops() {
        let (_, textView) = makeEditor("x = ", language: "latex")
        textView.selectedRange = NSRange(location: 4, length: 0)
        textView.insertSnippet("\\frac{${1:a}}{${2:b}}")
        #expect(textView.string == "x = \\frac{a}{b}")
        #expect(textView.selectedRange == NSRange(location: 10, length: 1))
        textView.insertText("n")
        #expect(textView.string == "x = \\frac{n}{b}")
        // A hardware keyboard's Tab goes to the next stop, then to the end.
        textView.insertText("\t")
        #expect(textView.selectedRange == NSRange(location: 13, length: 1))
        textView.insertText("\t")
        #expect(textView.selectedRange == NSRange(location: 15, length: 0))
        textView.insertText("\t")
        // Then it indents to the next stop: four spaces, nothing indented here.
        #expect(textView.string == "x = \\frac{n}{b} ")
    }

    func bracketsCloseAndMatch() throws {
        let (_, textView) = makeEditor("let a = ")
        textView.selectedRange = NSRange(location: 8, length: 0)
        textView.insertText("(")
        #expect(textView.string == "let a = ()")
        #expect(textView.selectedRange == NSRange(location: 9, length: 0))
        textView.insertText(")")
        #expect(textView.string == "let a = ()")
        textView.selectedRange = NSRange(location: 9, length: 0)
        textView.deleteBackward()
        #expect(textView.string == "let a = ")

        textView.insertText("{")
        textView.insertText("\n")
        #expect(textView.string == "let a = {\n    \n}")
        #expect(textView.selectedRange == NSRange(location: 14, length: 0))

        textView.selectedRange = NSRange(location: 8, length: 0)
        let match = try #require(textView.bracketMatch)
        #expect(match.opening == NSRange(location: 8, length: 1))
        #expect(match.closing == NSRange(location: 15, length: 1))
    }

    func invisibleCharactersAreLaidOut() {
        let (_, textView) = makeEditor("a b\tc\nd", language: nil)
        layout(textView)
        let marks = textView.engine.invisibleMarks(in: CGRect(x: 0, y: 0, width: 10_000, height: 10_000))
        #expect(marks.map(\.offset) == [1, 3, 5])
        textView.showsInvisibleCharacters = true
        textView.pageGuideColumn = 80
        #expect(textView.engine.pageGuideX(column: 80) > textView.engine.pageGuideX(column: 40))
        // Drawing with both turned on doesn't trap.
        let renderer = UIGraphicsImageRenderer(bounds: textView.bounds)
        _ = renderer.image { _ in textView.drawHierarchy(in: textView.bounds, afterScreenUpdates: true) }
    }

    func lineCommandsCommentAndIndent() {
        let (_, textView) = makeEditor("x = 1\ny = 2", language: "python")
        textView.selectedRange = NSRange(location: 0, length: 11)
        textView.toggleComment(nil)
        #expect(textView.string == "# x = 1\n# y = 2")
        textView.indentLines(nil)
        #expect(textView.string == "    # x = 1\n    # y = 2")
        textView.outdentLines(nil)
        textView.toggleComment(nil)
        #expect(textView.string == "x = 1\ny = 2")
        #expect(textView.keyCommands?.contains { $0.input == "/" && $0.modifierFlags == .command } == true)
    }

    func lineCommandsMoveAndSelectOccurrences() {
        let (_, textView) = makeEditor("b = 2\na = 1\nb", language: "python")
        textView.selectedRange = NSRange(location: 0, length: 0)
        textView.moveLinesDown(nil)
        #expect(textView.string == "a = 1\nb = 2\nb")
        textView.duplicateLines(nil)
        #expect(textView.string == "a = 1\nb = 2\nb = 2\nb")
        textView.deleteLines(nil)
        textView.selectedRange = NSRange(location: 0, length: 11)
        textView.sortLinesDescending(nil)
        #expect(textView.string == "b = 2\na = 1\nb")
        textView.selectedRange = NSRange(location: 0, length: 0)
        textView.selectNextOccurrence(nil)
        #expect(textView.selectedRange == NSRange(location: 0, length: 1))
        textView.selectNextOccurrence(nil)
        #expect(textView.selectedRange == NSRange(location: 12, length: 1))
        #expect(textView.keyCommands?.contains { $0.input == "]" && $0.modifierFlags == [.command, .alternate] } == true)

        textView.string = "if x:\n    y"
        textView.selectedRange = NSRange(location: 5, length: 0)
        textView.insertText("\t")
        #expect(textView.string == "if x:   \n    y")
    }

    func foldingHidesLines() {
        let source = "if x {\n    a()\n    b()\n}\nend()"
        let (_, textView) = makeEditor(source)
        layout(textView)
        #expect(textView.viewportFragments.map(\.line) == [0, 1, 2, 3, 4])
        textView.toggleFold(header: 0)
        layout(textView)
        #expect(textView.viewportFragments.map(\.line) == [0, 3, 4])
        #expect(textView.string == source)
        // A tap on the placeholder unfolds.
        let placeholder = textView.engine.foldPlaceholders()[0].rect
        let point = CGPoint(x: placeholder.midX + textView.textContainerInset.left, y: placeholder.midY + textView.textContainerInset.top)
        #expect(textView.foldTapTarget(at: point, perform: true))
        layout(textView)
        #expect(textView.foldedRanges.isEmpty)
        #expect(textView.viewportFragments.map(\.line) == [0, 1, 2, 3, 4])
    }

    func overlaysFollowEdits() throws {
        let (_, textView) = makeEditor("let value = 1")
        layout(textView)
        textView.theme = .githubLight
        let functionColor = try #require(textView.theme.style(forScope: "title.function")?.color)
        textView.semanticHighlights = [SemanticHighlight(range: NSRange(location: 4, length: 5), scope: "title.function")]
        textView.diagnostics = [CodeDiagnostic(range: NSRange(location: 4, length: 5), severity: .error, message: "Oops")]
        layout(textView)
        #expect(color(at: 4, in: textView) == functionColor)
        #expect(textView.engine.inlineDiagnostics().count == 1)
        var deltas: [Int] = []
        let observation = textView.addEditObserver { _, delta in deltas.append(delta) }
        textView.selectedRange = NSRange(location: 0, length: 0)
        textView.insertText("x")
        #expect(deltas == [1])
        #expect(textView.semanticHighlights.first?.range.location == 5)
        #expect(textView.diagnostics.first?.range.location == 5)
        observation.cancel()
        let renderer = UIGraphicsImageRenderer(bounds: textView.bounds)
        _ = renderer.image { _ in textView.drawHierarchy(in: textView.bounds, afterScreenUpdates: true) }
    }

    func gutterDrawsVisibleLineNumbers() {
        let source = (1...40).map { "let value\($0) = \($0)" }.joined(separator: "\n")
        let (_, textView) = makeEditor(source)
        textView.firstLineNumber = 7
        layout(textView)
        textView.layoutIfNeeded()
        #expect(!textView.viewportFragments.isEmpty)
        #expect(textView.currentGutterWidth > 20)
        #expect(textView.textContainerInset.left > textView.currentGutterWidth)
        textView.showsLineNumbers = false
        layout(textView)
        #expect(textView.currentGutterWidth == 0)
    }

    func gutterShowsCustomLabelsAndDeletions() {
        let (_, textView) = makeEditor("a\nb\nc", language: nil)
        let narrow = textView.currentGutterWidth
        #expect(textView.lineNumberLabel(forLine: 1) == "2")
        textView.lineNumberLabels = ["1 1", "", "12345 12346"]
        textView.lineDecorations = CodeLineDecorations(diffMarkers: [1: .removed], deletions: [2, 4])
        layout(textView)
        #expect(textView.lineNumberLabel(forLine: 1) == "")
        #expect(textView.lineNumberLabel(forLine: 2) == "12345 12346")
        #expect(textView.lineNumberLabel(forLine: 3) == "4")
        #expect(textView.currentGutterWidth > narrow)
        let renderer = UIGraphicsImageRenderer(bounds: textView.bounds)
        _ = renderer.image { _ in textView.drawHierarchy(in: textView.bounds, afterScreenUpdates: true) }
        textView.lineNumberLabels = nil
        layout(textView)
        #expect(textView.currentGutterWidth == narrow)
    }

    func swiftUIEditorSyncsTheBinding() throws {
        let box = UIKitTextBox("let a = 1")
        let binding = Binding(get: { box.text }, set: { box.text = $0 })
        let host = UIHostingController(rootView: CodeEditor(text: binding, language: "swift").codeLineNumbers(startingAt: 3))
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 600))
        window.rootViewController = host
        window.isHidden = false
        host.view.layoutIfNeeded()
        let editor = try #require(Self.find(CodeEditorView.self, in: host.view))
        #expect(editor.textView.string == "let a = 1")
        #expect(editor.firstLineNumber == 3)
        editor.textView.selectedRange = NSRange(location: 9, length: 0)
        editor.textView.insertText("x")
        #expect(box.text == "let a = 1x")
    }

    func swiftUIEditorSyncsTheSelection() throws {
        let text = "let a = 1\nlet b = 2"
        let selectionBox = UIKitSelectionBox()
        let textBinding = Binding(get: { text }, set: { _ in })
        let selectionBinding = Binding(get: { selectionBox.selection }, set: { selectionBox.selection = $0 })
        let host = UIHostingController(rootView: CodeEditor(text: textBinding, selection: selectionBinding, language: "swift"))
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 600))
        window.rootViewController = host
        window.isHidden = false
        host.view.layoutIfNeeded()
        let editor = try #require(Self.find(CodeEditorView.self, in: host.view))
        editor.textView.selectedRange = NSRange(location: 14, length: 1)
        for _ in 0..<40 where selectionBox.selection == nil {
            RunLoop.current.run(until: Date().addingTimeInterval(0.05))
        }
        guard case .selection(let range)? = selectionBox.selection?.indices else {
            Issue.record("expected a single range")
            return
        }
        #expect(text[range] == "b")
    }

    /// #45: text loaded after a reload can't be edited by an Undo from the
    /// previous text.
    func loadTextStartsANewHistory() {
        let (window, textView) = makeEditor("abc", language: nil)
        defer { window.isHidden = true }
        textView.becomeFirstResponder()
        textView.selectedRange = NSRange(location: 1, length: 1)
        textView.insertText("X")
        #expect(textView.string == "aXc")
        let undo = textView.undoManager
        print("loadTextStartsANewHistory: undo manager \(undo.map { String(describing: type(of: $0)) } ?? "none"), canUndo \(undo?.canUndo ?? false)")
        textView.loadText("dog")
        #expect(textView.string == "dog")
        #expect(undo?.canUndo != true)
        #expect(undo?.canRedo != true)
        undo?.undo()
        #expect(textView.string == "dog")
        textView.selectedRange = NSRange(location: 3, length: 0)
        textView.insertText("!")
        #expect(textView.string == "dog!")
    }

    private static func find<T: UIView>(_ type: T.Type, in view: UIView) -> T? {
        if let match = view as? T { return match }
        for subview in view.subviews {
            if let match = find(type, in: subview) { return match }
        }
        return nil
    }
}

/// A selection holder for bindings in tests. `TextSelection` isn't
/// `Sendable`, so it can't go in a `Mutex`; the test only touches it on the
/// main thread.
final class UIKitSelectionBox: @unchecked Sendable {
    var selection: TextSelection?
}

/// A thread-safe text holder for bindings in tests.
final class UIKitTextBox: Sendable {
    private let storage: Mutex<String>
    init(_ text: String) { storage = Mutex(text) }
    var text: String {
        get { storage.withLock { $0 } }
        set { storage.withLock { $0 = newValue } }
    }
}
#endif
