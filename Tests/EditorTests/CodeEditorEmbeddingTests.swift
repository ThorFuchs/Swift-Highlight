#if os(macOS)
import AppKit
import Testing
@testable import SwiftHighlightEditor

// An editor embedded in a longer document: boundary reports, sizing to the
// text and focus requests.

@Suite("Code editor embedding")
@MainActor
struct CodeEditorEmbeddingTests {
    @Test func upAndDownReportTheFirstAndLastLine() {
        guard #available(macOS 27, *) else { return }
        CodeEditorEmbeddingScenarios().upAndDownReportTheFirstAndLastLine()
    }

    @Test func escapeIsReported() {
        guard #available(macOS 27, *) else { return }
        CodeEditorEmbeddingScenarios().escapeIsReported()
    }

    @Test func fittingEditorIsAsTallAsItsText() {
        guard #available(macOS 27, *) else { return }
        CodeEditorEmbeddingScenarios().fittingEditorIsAsTallAsItsText()
    }
}

@MainActor
@available(macOS 27, *)
struct CodeEditorEmbeddingScenarios {
    func upAndDownReportTheFirstAndLastLine() {
        let (window, editor) = makeEditor("# Title\nsecond line\nlast")
        defer { window.close() }
        let textView = editor.textView
        var reports: [CodeEditorBoundary] = []
        textView.boundaryHandler = { reports.append($0); return true }

        // Caret on the middle line: Up and Down move inside the text.
        textView.setSelectedRange(NSRange(location: 10, length: 0))
        textView.moveUp(nil)
        #expect(reports.isEmpty)
        #expect(textView.selectedRange().location < 8)

        // First line: Up is reported with the column, the caret stays.
        textView.setSelectedRange(NSRange(location: 3, length: 0))
        textView.moveUp(nil)
        #expect(reports == [.top(column: 3)])
        #expect(textView.selectedRange() == NSRange(location: 3, length: 0))
        textView.moveDown(nil)
        #expect(reports.count == 1)

        // Last line: Down is reported.
        let end = (textView.string as NSString).length
        textView.setSelectedRange(NSRange(location: end - 1, length: 0))
        textView.moveDown(nil)
        #expect(reports.last == .bottom(column: 3))

        // A selection is never a boundary.
        textView.setSelectedRange(NSRange(location: 0, length: 2))
        textView.moveUp(nil)
        #expect(reports.count == 2)

        // A handler that declines lets the caret move.
        textView.boundaryHandler = { _ in false }
        textView.setSelectedRange(NSRange(location: 3, length: 0))
        textView.moveUp(nil)
        #expect(textView.selectedRange().location == 0)
    }

    func escapeIsReported() {
        let (window, editor) = makeEditor("text")
        defer { window.close() }
        var reports: [CodeEditorBoundary] = []
        editor.textView.boundaryHandler = { reports.append($0); return true }
        editor.textView.cancelOperation(nil)
        #expect(reports == [.escape])
    }

    func fittingEditorIsAsTallAsItsText() {
        let (window, editor) = makeEditor("one")
        defer { window.close() }
        editor.sizesToFitContent = true
        #expect(!editor.hasVerticalScroller)
        let one = editor.intrinsicContentSize.height
        #expect(one > 0 && one < 60)
        editor.textView.string = (1...20).map { "line \($0)" }.joined(separator: "\n")
        let twenty = editor.intrinsicContentSize.height
        #expect(twenty > one * 8)
        editor.sizesToFitContent = false
        #expect(editor.hasVerticalScroller)
    }

    private func makeEditor(_ source: String) -> (NSWindow, CodeEditorView) {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 500, height: 300),
                              styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let editor = CodeEditorView(frame: window.contentLayoutRect)
        window.contentView = editor
        editor.textView.language = "markdown"
        editor.textView.string = source
        editor.layoutSubtreeIfNeeded()
        editor.textView.textLayoutManager?.textViewportLayoutController.layoutViewport()
        return (window, editor)
    }
}
#endif
