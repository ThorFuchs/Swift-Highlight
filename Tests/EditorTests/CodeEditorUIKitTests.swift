#if os(iOS)
import UIKit
import SwiftUI
import Synchronization
import Testing
import SwiftHighlight
import SwiftHighlightApple
import SwiftHighlightSwiftUI
@testable import SwiftHighlightEditor

@Suite("Code editor on iOS")
@MainActor
@available(iOS 27, *)
struct CodeEditorUIKitTests {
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

    @Test func usesTextKit2AndCodeFriendlyInput() {
        let (_, textView) = makeEditor("let a = 1")
        #expect(textView.textLayoutManager != nil)
        #expect(textView.autocorrectionType == .no)
        #expect(textView.smartQuotesType == .no)
        #expect(textView.isFindInteractionEnabled)
    }

    @Test func appliesColorsAsRenderingAttributes() throws {
        let (_, textView) = makeEditor("let a = 1 // note")
        let keyword = try #require(textView.theme.style(forScope: "keyword")?.color)
        let comment = try #require(textView.theme.style(forScope: "comment")?.color)
        #expect(color(at: 0, in: textView) == keyword)
        #expect(color(at: 12, in: textView) == comment)
    }

    @Test func typingCascadesAndAutoIndents() throws {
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

    @Test func gutterDrawsVisibleLineNumbers() {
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

    @Test func swiftUIEditorSyncsTheBinding() throws {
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

    private static func find<T: UIView>(_ type: T.Type, in view: UIView) -> T? {
        if let match = view as? T { return match }
        for subview in view.subviews {
            if let match = find(type, in: subview) { return match }
        }
        return nil
    }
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
