#if os(macOS)
import AppKit
import SwiftUI
import Observation
import Testing
@testable import SwiftHighlightEditor

/// #45: the text binding follows Undo and Redo, and a reload or another
/// document starts a new undo history.
@Suite("Code editor history", .serialized)
@MainActor
struct CodeEditorHistoryTests {
    @Test func bindingFollowsUndoAndRedo() throws {
        guard #available(macOS 27, *) else { return }
        try CodeEditorHistoryScenarios().bindingFollowsUndoAndRedo()
    }

    @Test(arguments: [("dog", false), ("dog", true), ("d", false)])
    func reloadStartsANewHistory(replacement: String, redoPending: Bool) throws {
        guard #available(macOS 27, *) else { return }
        try CodeEditorHistoryScenarios().reloadStartsANewHistory(replacement: replacement, redoPending: redoPending)
    }

    @Test func reloadOfTheSameTextStartsANewHistory() throws {
        guard #available(macOS 27, *) else { return }
        try CodeEditorHistoryScenarios().reloadOfTheSameTextStartsANewHistory()
    }

    @Test func textFromOutsideStartsANewHistory() throws {
        guard #available(macOS 27, *) else { return }
        try CodeEditorHistoryScenarios().textFromOutsideStartsANewHistory()
    }

    @Test func anotherDocumentKeepsItsHistory() throws {
        guard #available(macOS 27, *) else { return }
        try CodeEditorHistoryScenarios().anotherDocumentKeepsItsHistory()
    }

    @Test func mirroredViewsPublishEachEditOnce() throws {
        guard #available(macOS 27, *) else { return }
        try CodeEditorHistoryScenarios().mirroredViewsPublishEachEditOnce()
    }

    @Test func decomposedTextKeepsItsBytes() throws {
        guard #available(macOS 27, *) else { return }
        try CodeEditorHistoryScenarios().decomposedTextKeepsItsBytes()
    }

    @Test(arguments: [true, false])
    func reloadWaitsForAComposition(commits: Bool) throws {
        guard #available(macOS 27, *) else { return }
        try CodeEditorHistoryScenarios().reloadWaitsForAComposition(commits: commits)
    }

    @Test func loadTextResetsTheViewsHistoryOnly() {
        guard #available(macOS 27, *) else { return }
        CodeEditorHistoryScenarios().loadTextResetsTheViewsHistoryOnly()
    }
}

/// A host's document: the text, which reload of it is shown, and every
/// text the editor wrote to the binding.
@MainActor
@Observable
final class HistoryDocument {
    var stored: String
    var generation = 0
    /// Bumped to make SwiftUI update the view without changing the text,
    /// as after a save.
    var refreshes = 0
    @ObservationIgnored var writes: [String] = []

    init(_ text: String) { stored = text }

    /// The text binding's value; the editor's writes are recorded.
    var text: String {
        get { stored }
        set {
            stored = newValue
            writes.append(newValue)
        }
    }

    /// Replaces the text as a reload from disk would.
    func reload(_ text: String) {
        generation += 1
        stored = text
    }
}

@available(macOS 27, *)
struct HistoryHost: View {
    @Bindable var document: HistoryDocument
    let other: HistoryDocument?
    let views: Int
    let namesDocuments: Bool

    var body: some View {
        VStack(spacing: 0) {
            Text("Saved \(document.refreshes)")
            ForEach(0..<views, id: \.self) { _ in
                editor(document)
            }
            if let other {
                HistoryEditor(document: other, namesDocument: namesDocuments)
            }
        }
    }

    private func editor(_ document: HistoryDocument) -> some View {
        HistoryEditor(document: document, namesDocument: namesDocuments)
    }
}

@available(macOS 27, *)
struct HistoryEditor: View {
    @Bindable var document: HistoryDocument
    let namesDocument: Bool

    var body: some View {
        if namesDocument {
            CodeEditor(text: $document.text, language: nil)
                .codeEditorDocument(document.generation)
                .codeBracketClosing(false)
                .frame(width: 400, height: 80)
        } else {
            CodeEditor(text: $document.text, language: nil)
                .codeBracketClosing(false)
                .frame(width: 400, height: 80)
        }
    }
}

/// Undo steps registered by something other than the editor.
final class UndoMarker: @unchecked Sendable {
    var undone = 0
}

@MainActor
@available(macOS 27, *)
struct CodeEditorHistoryScenarios {
    struct Harness {
        let window: NSWindow
        let hosting: NSView
        let editors: [CodeTextView]
        var undo: UndoManager { editors[0].undoManager! }

        func settle(until done: () -> Bool = { false }) {
            for _ in 0..<20 {
                RunLoop.current.run(until: Date().addingTimeInterval(0.02))
                hosting.layoutSubtreeIfNeeded()
                if done() { return }
            }
        }

        func close() { window.close() }
    }

    private func makeHarness(
        _ document: HistoryDocument,
        other: HistoryDocument? = nil,
        views: Int = 1,
        namesDocuments: Bool = true
    ) throws -> Harness {
        let hosting = NSHostingView(rootView: HistoryHost(
            document: document, other: other, views: views, namesDocuments: namesDocuments
        ))
        hosting.frame = NSRect(x: 0, y: 0, width: 400, height: 400)
        let window = NSWindow(contentRect: hosting.frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = hosting
        hosting.layoutSubtreeIfNeeded()
        var editors: [CodeTextView] = []
        Self.collect(in: hosting, into: &editors)
        try #require(editors.count == views + (other == nil ? 0 : 1))
        // Views of `document` first, then `other`.
        editors.sort { a, b in
            a.string.utf8.elementsEqual(document.stored.utf8) && !b.string.utf8.elementsEqual(document.stored.utf8)
        }
        let harness = Harness(window: window, hosting: hosting, editors: editors)
        window.makeFirstResponder(editors[0])
        try #require(editors[0].undoManager != nil)
        harness.undo.removeAllActions()
        return harness
    }

    /// Types `text` in place of `range`, as one undo step.
    private func type(_ text: String, replacing range: NSRange, in textView: CodeTextView) {
        textView.window?.makeFirstResponder(textView)
        textView.setSelectedRange(range)
        textView.insertText(text, replacementRange: NSRange(location: NSNotFound, length: 0))
        textView.breakUndoCoalescing()
    }

    private func bytes(_ text: String) -> [UInt8] { Array(text.utf8) }

    /// Registers a step of `marker` as its own undo group. With grouping by
    /// event, `beginUndoGrouping()` would open the run loop's automatic
    /// group around it, which the next typing joins, and ending that group
    /// by hand makes the run loop end it a second time, an exception.
    private func registerOwnStep(of marker: UndoMarker, in undo: UndoManager) {
        #expect(undo.groupingLevel == 0)
        undo.groupsByEvent = false
        undo.beginUndoGrouping()
        undo.registerUndo(withTarget: marker) { $0.undone += 1 }
        undo.endUndoGrouping()
        undo.groupsByEvent = true
    }

    func bindingFollowsUndoAndRedo() throws {
        let document = HistoryDocument("abc")
        let harness = try makeHarness(document)
        defer { harness.close() }
        let textView = harness.editors[0]
        let undo = harness.undo

        type("X", replacing: NSRange(location: 1, length: 1), in: textView)
        #expect(bytes(document.text) == bytes("aXc"))
        #expect(document.writes == ["aXc"])
        // A save and a SwiftUI update before Undo change nothing.
        let saved = document.text
        document.refreshes += 1
        harness.settle()
        #expect(document.writes == ["aXc"])
        #expect(undo.canUndo)

        var expected = ["aXc"]
        for (step, text) in ["abc", "aXc", "abc", "aXc"].enumerated() {
            if step.isMultiple(of: 2) { undo.undo() } else { undo.redo() }
            harness.settle { document.text == text }
            expected.append(text)
            #expect(bytes(textView.string) == bytes(text), "step \(step)")
            #expect(bytes(document.text) == bytes(text), "step \(step)")
            #expect(document.writes == expected, "step \(step): one write per Undo and Redo")
            // AppKit puts the insertion point after the restored character.
            #expect(textView.selectedRange() == NSRange(location: 2, length: 0), "step \(step)")
        }
        #expect(saved == "aXc")
        print("bindingFollowsUndoAndRedo: macOS \(ProcessInfo.processInfo.operatingSystemVersionString)")
    }

    func reloadStartsANewHistory(replacement: String, redoPending: Bool) throws {
        let document = HistoryDocument("abc")
        let harness = try makeHarness(document)
        defer { harness.close() }
        let textView = harness.editors[0]
        let undo = harness.undo
        // An unrelated step of the window, before the edits.
        let marker = UndoMarker()
        registerOwnStep(of: marker, in: undo)

        type("X", replacing: NSRange(location: 1, length: 1), in: textView)
        #expect(document.text == "aXc")
        if redoPending {
            undo.undo()
            harness.settle { document.text == "abc" }
            #expect(document.text == "abc" && undo.canRedo)
        }

        document.reload(replacement)
        harness.settle { textView.string == replacement }
        #expect(textView.string == replacement)
        #expect(!undo.canRedo, "no Redo from the previous version")
        let writes = document.writes

        // The previous Undo can't edit the new text; the window's own step
        // is still there.
        #expect(undo.canUndo)
        undo.undo()
        harness.settle()
        #expect(marker.undone == 1)
        #expect(textView.string == replacement && document.text == replacement)
        #expect(!undo.canUndo)

        let end = (replacement as NSString).length
        type("!", replacing: NSRange(location: end, length: 0), in: textView)
        #expect(bytes(textView.string) == bytes(replacement + "!"))
        #expect(bytes(document.text) == bytes(replacement + "!"))
        undo.undo()
        harness.settle { document.text == replacement }
        #expect(textView.string == replacement && document.text == replacement)
        #expect(document.writes == writes + [replacement + "!", replacement])
    }

    func reloadOfTheSameTextStartsANewHistory() throws {
        let document = HistoryDocument("abc")
        let harness = try makeHarness(document)
        defer { harness.close() }
        let undo = harness.undo
        type("X", replacing: NSRange(location: 1, length: 1), in: harness.editors[0])
        #expect(undo.canUndo)
        document.reload("aXc")
        harness.settle { !undo.canUndo }
        #expect(!undo.canUndo)
        #expect(document.writes == ["aXc"])
    }

    func textFromOutsideStartsANewHistory() throws {
        let document = HistoryDocument("abc")
        let harness = try makeHarness(document, namesDocuments: false)
        defer { harness.close() }
        let textView = harness.editors[0]
        let undo = harness.undo
        type("X", replacing: NSRange(location: 1, length: 1), in: textView)
        document.stored = "dog"
        harness.settle { textView.string == "dog" }
        #expect(!undo.canUndo)
        if undo.canUndo { undo.undo() }
        #expect(textView.string == "dog" && document.text == "dog")
    }

    func anotherDocumentKeepsItsHistory() throws {
        let document = HistoryDocument("abc")
        let other = HistoryDocument("123")
        let harness = try makeHarness(document, other: other)
        defer { harness.close() }
        let (textView, otherView) = (harness.editors[0], harness.editors[1])
        let undo = harness.undo
        #expect(otherView.string == "123")
        #expect(otherView.undoManager === undo, "one window, one undo manager")

        type("Y", replacing: NSRange(location: 1, length: 1), in: otherView)
        harness.settle()
        type("X", replacing: NSRange(location: 1, length: 1), in: textView)
        #expect(document.text == "aXc" && other.text == "1Y3")

        document.reload("dog")
        harness.settle { textView.string == "dog" }
        // Only the other document's step is left.
        #expect(undo.canUndo)
        undo.undo()
        harness.settle { other.text == "123" }
        #expect(otherView.string == "123" && other.text == "123")
        #expect(textView.string == "dog" && document.text == "dog")
        #expect(!undo.canUndo)
    }

    func mirroredViewsPublishEachEditOnce() throws {
        let document = HistoryDocument("abc")
        let harness = try makeHarness(document, views: 2)
        defer { harness.close() }
        let (first, second) = (harness.editors[0], harness.editors[1])
        let undo = harness.undo

        type("👍", replacing: NSRange(location: 1, length: 1), in: first)
        harness.settle { second.string == "a👍c" }
        #expect(second.string == "a👍c")
        #expect(document.writes == ["a👍c"], "mirroring isn't another edit")

        // Typing in the other view; the first one mirrors it.
        type("!", replacing: NSRange(location: ("a👍c" as NSString).length, length: 0), in: second)
        harness.settle { first.string == "a👍c!" }
        #expect(first.string == "a👍c!")
        #expect(document.writes == ["a👍c", "a👍c!"])

        // Undo takes back the last view's edit, once; the views' earlier
        // steps referred to text that was replaced, so they're gone.
        undo.undo()
        harness.settle { first.string == "a👍c" }
        #expect(first.string == "a👍c" && second.string == "a👍c")
        #expect(document.writes == ["a👍c", "a👍c!", "a👍c"])
        #expect(!undo.canUndo)
    }

    func decomposedTextKeepsItsBytes() throws {
        let document = HistoryDocument("\u{E9}")
        let harness = try makeHarness(document)
        defer { harness.close() }
        let textView = harness.editors[0]
        // Canonically equal, so `==` can't tell them apart.
        #expect("\u{E9}" == "e\u{301}")
        document.reload("e\u{301}")
        harness.settle { bytes(textView.string) == bytes("e\u{301}") }
        #expect(bytes(textView.string) == [0x65, 0xCC, 0x81])
        type("!", replacing: NSRange(location: 2, length: 0), in: textView)
        #expect(bytes(document.text) == [0x65, 0xCC, 0x81, 0x21])
        #expect(document.writes.count == 1)
    }

    func reloadWaitsForAComposition(commits: Bool) throws {
        let document = HistoryDocument("abc")
        let harness = try makeHarness(document)
        defer { harness.close() }
        let textView = harness.editors[0]
        textView.setSelectedRange(NSRange(location: 3, length: 0))
        textView.setMarkedText("k", selectedRange: NSRange(location: 1, length: 0),
                               replacementRange: NSRange(location: NSNotFound, length: 0))
        try #require(textView.hasMarkedText())
        harness.settle()
        #expect(document.writes.isEmpty, "marked text isn't an edit")

        document.reload("dog")
        harness.settle()
        #expect(textView.string == "abck", "the reload waits")
        #expect(textView.hasMarkedText())

        if commits {
            textView.insertText("K", replacementRange: NSRange(location: NSNotFound, length: 0))
            harness.settle()
            // The committed text is published once; deciding between it and
            // the reloaded text is the host's.
            #expect(document.writes == ["abcK"])
            #expect(textView.string == "abcK" && document.text == "abcK")
            #expect(!harness.undo.canUndo, "the new document starts a new history")
        } else {
            textView.setMarkedText("", selectedRange: NSRange(location: 0, length: 0),
                                   replacementRange: NSRange(location: NSNotFound, length: 0))
            textView.unmarkText()
            harness.settle { textView.string == "dog" }
            #expect(document.writes.isEmpty)
            #expect(textView.string == "dog" && document.text == "dog")
        }
    }

    func loadTextResetsTheViewsHistoryOnly() {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 200),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let textView = CodeTextView(frame: window.contentLayoutRect, textContainer: nil)
        window.contentView = textView
        window.makeFirstResponder(textView)
        textView.string = "abc"
        let undo = textView.undoManager!
        undo.removeAllActions()
        let marker = UndoMarker()
        registerOwnStep(of: marker, in: undo)
        type("X", replacing: NSRange(location: 1, length: 1), in: textView)
        undo.undo()
        #expect(textView.string == "abc" && undo.canRedo)
        textView.loadText("dog")
        #expect(textView.string == "dog")
        #expect(!undo.canRedo)
        #expect(undo.canUndo)
        undo.undo()
        #expect(marker.undone == 1 && textView.string == "dog")
    }

    private static func collect(in view: NSView, into editors: inout [CodeTextView]) {
        if let textView = view as? CodeTextView {
            editors.append(textView)
            return
        }
        for subview in view.subviews { collect(in: subview, into: &editors) }
    }
}
#endif
