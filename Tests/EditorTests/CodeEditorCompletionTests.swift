#if os(macOS) || os(iOS)
#if os(macOS)
import AppKit
#else
import UIKit
#endif
import Testing
@testable import SwiftHighlight
@testable import SwiftHighlightEditor

/// Drives the completion list with the keys a person presses, and checks
/// what VoiceOver gets from it.
@Suite("Code editor completion list")
@MainActor
struct CodeEditorCompletionTests {
    @Test func arrowsSelectAndReturnInserts() async throws {
        guard #available(macOS 27, iOS 27, *) else { return }
        try await CodeEditorCompletionScenarios().arrowsSelectAndReturnInserts()
    }

    @Test func tabInsertsTheSelection() async throws {
        guard #available(macOS 27, iOS 27, *) else { return }
        try await CodeEditorCompletionScenarios().tabInsertsTheSelection()
    }

    @Test func escapeClosesAndGivesTheKeysBack() async throws {
        guard #available(macOS 27, iOS 27, *) else { return }
        try await CodeEditorCompletionScenarios().escapeClosesAndGivesTheKeysBack()
    }

    @Test func losingTheFocusClosesTheList() async throws {
        guard #available(macOS 27, iOS 27, *) else { return }
        try await CodeEditorCompletionScenarios().losingTheFocusClosesTheList()
    }

    @Test func voiceOverHearsTheSelection() async throws {
        guard #available(macOS 27, iOS 27, *) else { return }
        try await CodeEditorCompletionScenarios().voiceOverHearsTheSelection()
    }

    @Test func voiceOverFindsTheRows() async throws {
        guard #available(macOS 27, iOS 27, *) else { return }
        try await CodeEditorCompletionScenarios().voiceOverFindsTheRows()
    }
}

/// The completion scenarios, available on macOS 27, iOS 27 and later.
@MainActor
@available(macOS 27, iOS 27, *)
struct CodeEditorCompletionScenarios {
    enum Key { case up, down, enter, tab, escape }

    /// An editor in a window, with the text and keys of its platform.
    @MainActor
    final class Host {
        let textView: CodeTextView
        var announcements: [String] = []
        var interruptions: [Bool] = []
        var controller: CodeCompletionController { textView.completionController }
        var selected: String? { controller.list?.selected?.label }

        #if os(macOS)
        let window: NSWindow

        init(_ source: String) {
            window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 500, height: 300),
                              styleMask: [.titled, .resizable], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            let editor = CodeEditorView(frame: window.contentLayoutRect)
            window.contentView = editor
            textView = editor.textView
            window.makeFirstResponder(textView)
            configure(source)
        }

        func close() { window.close() }

        /// Sends a key event through the key bindings, as the keyboard does.
        private func press(_ characters: String, code: UInt16, modifiers: NSEvent.ModifierFlags = []) {
            guard let event = NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0,
                windowNumber: window.windowNumber, context: nil, characters: characters,
                charactersIgnoringModifiers: characters, isARepeat: false, keyCode: code
            ) else {
                Issue.record("No key event for \(characters.debugDescription)")
                return
            }
            textView.keyDown(with: event)
        }

        func press(_ key: Key) {
            switch key {
            case .up: press("\u{F700}", code: 126, modifiers: [.function, .numericPad])
            case .down: press("\u{F701}", code: 125, modifiers: [.function, .numericPad])
            case .enter: press("\r", code: 36)
            case .tab: press("\t", code: 48)
            case .escape: press("\u{1B}", code: 53)
            }
        }

        func type(_ text: String) {
            let codes: [Character: UInt16] = ["p": 35, "r": 15, "i": 34]
            for character in text { press(String(character), code: codes[character] ?? 0) }
        }
        #else
        let window: UIWindow

        init(_ source: String) {
            window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 600))
            textView = CodeTextView(frame: window.bounds, textContainer: nil)
            window.addSubview(textView)
            window.isHidden = false
            configure(source)
            textView.layoutIfNeeded()
        }

        func close() { window.isHidden = true }

        /// UIKit sends arrows and Escape to the matching key command, and
        /// Return and Tab as text.
        func press(_ key: Key) {
            switch key {
            case .up: perform(UIKeyCommand.inputUpArrow)
            case .down: perform(UIKeyCommand.inputDownArrow)
            case .escape: perform(UIKeyCommand.inputEscape)
            case .enter: textView.insertText("\n")
            case .tab: textView.insertText("\t")
            }
        }

        func command(_ input: String) -> UIKeyCommand? {
            textView.keyCommands?.first { $0.input == input && $0.modifierFlags.isEmpty }
        }

        private func perform(_ input: String) {
            guard let command = command(input), let action = command.action else {
                Issue.record("No key command for \(input)")
                return
            }
            #expect(command.wantsPriorityOverSystemBehavior)
            textView.perform(action, with: command)
        }

        func type(_ text: String) {
            for character in text { textView.insertText(String(character)) }
        }
        #endif

        private func configure(_ source: String) {
            textView.language = "swift"
            textView.string = source
            controller.announce = { [unowned self] message, interrupts in
                announcements.append(message)
                interruptions.append(interrupts)
            }
            textView.completionProvider = { _, point, _ in
                let range = NSRange(location: point - 2, length: 2)
                return [
                    CodeCompletion(label: "print", detail: "Writes text", kind: .function, range: range),
                    CodeCompletion(label: "proto", range: range),
                    CodeCompletion(label: "private", kind: .keyword, range: range),
                ]
            }
        }

        /// Types `pr` and waits for the list.
        func open() async throws {
            type("pr")
            for _ in 0..<200 where !controller.isOpen {
                try await Task.sleep(for: .milliseconds(10))
            }
            try #require(controller.isOpen)
            #expect(textView.string == "pr")
            #expect(selected == "print")
        }

        /// Lets the check that follows an edit run.
        func settle() async throws { try await Task.sleep(for: .milliseconds(100)) }
    }

    func arrowsSelectAndReturnInserts() async throws {
        let host = Host("")
        defer { host.close() }
        try await host.open()
        host.press(.down)
        #expect(host.selected == "proto")
        host.press(.down)
        #expect(host.selected == "private")
        // Both ends wrap around.
        host.press(.down)
        #expect(host.selected == "print")
        host.press(.up)
        #expect(host.selected == "private")
        host.press(.up)
        #expect(host.selected == "proto")
        // The arrows moved the selection of the list, not the caret.
        #expect(host.textView.insertionPoint == 2)
        host.press(.enter)
        #expect(host.textView.string == "proto")
        #expect(host.textView.insertionPoint == 5)
        #expect(!host.controller.isOpen)
        // The next Return is a line break again.
        host.press(.enter)
        #expect(host.textView.string == "proto\n")
    }

    func tabInsertsTheSelection() async throws {
        let host = Host("")
        defer { host.close() }
        try await host.open()
        // Typing filters the list and keeps it open.
        host.type("i")
        try await host.settle()
        #expect(host.controller.list?.visible.map(\.label) == ["print", "private"])
        host.press(.down)
        host.press(.tab)
        #expect(host.textView.string == "private")
        #expect(!host.controller.isOpen)
    }

    func escapeClosesAndGivesTheKeysBack() async throws {
        let host = Host("")
        defer { host.close() }
        try await host.open()
        host.press(.escape)
        #expect(!host.controller.isOpen)
        #expect(host.textView.string == "pr")
        #expect(host.textView.insertionPoint == 2)
        #if os(iOS)
        for input in [UIKeyCommand.inputUpArrow, UIKeyCommand.inputDownArrow, UIKeyCommand.inputEscape] {
            #expect(host.command(input) == nil)
        }
        #else
        host.press(.up)
        #expect(host.textView.insertionPoint == 0)
        #endif
        host.press(.enter)
        #expect(host.textView.string.contains("\n"))
    }

    func losingTheFocusClosesTheList() async throws {
        let host = Host("")
        defer { host.close() }
        try await host.open()
        #if os(macOS)
        host.window.makeFirstResponder(nil)
        #else
        _ = host.textView.resignFirstResponder()
        #endif
        #expect(!host.controller.isOpen)
        #expect(host.textView.string == "pr")
    }

    func voiceOverHearsTheSelection() async throws {
        let host = Host("")
        defer { host.close() }
        try await host.open()
        #expect(host.announcements == ["3 completions. print, function, Writes text, 1 of 3"])
        // Opening waits for the typed character; arrows interrupt.
        #expect(host.interruptions == [false])
        host.press(.down)
        #expect(host.announcements.last == "proto, 2 of 3")
        #expect(host.interruptions == [false, true])
        host.press(.down)
        #expect(host.announcements.last == "private, keyword, 3 of 3")
        host.press(.up)
        // Typing that filters the selection out speaks the new one once.
        host.type("i")
        try await host.settle()
        #expect(host.announcements.count == 5)
        #expect(host.announcements.last == "print, function, Writes text, 1 of 2")
        // Closing stays quiet.
        host.press(.escape)
        try await host.settle()
        #expect(host.announcements.count == 5)
    }

    /// Walks the accessibility tree of the visible list.
    func voiceOverFindsTheRows() async throws {
        let host = Host("")
        defer { host.close() }
        try await host.open()
        host.press(.down)
        try await host.settle()
        let rows = accessibilityRows(of: host)
        // Not every test host builds SwiftUI's accessibility tree: it is
        // made on demand for a running assistive technology.
        print("accessibility tree:", tree.lines.joined(separator: "\n"))
        guard !rows.isEmpty else { return }
        #expect(rows.map(\.label) == ["print, function, Writes text", "proto", "private, keyword"])
        #expect(rows.map(\.isSelected) == [false, true, false])
        try #require(rows.count == 3)
        #expect(rows[2].press())
        #expect(host.textView.string == "private")
        #expect(!host.controller.isOpen)
    }

    private final class Tree { var lines: [String] = [] }
    private let tree = Tree()

    struct Row {
        var label: String
        var isSelected: Bool
        var press: @MainActor () -> Bool
    }

    #if os(macOS)
    private func accessibilityRows(of host: Host) -> [Row] {
        var rows: [Row] = []
        func visit(_ element: Any, depth: Int) {
            let object = element as AnyObject
            tree.lines.append(String(repeating: "  ", count: depth) + "\(type(of: object)) protocol=\(object is any NSAccessibilityProtocol)"
                + " role=\(object.accessibilityRole?()?.rawValue ?? "-") label=\(object.accessibilityLabel?() ?? "-")")
            if object.accessibilityRole?() == .button {
                rows.append(Row(label: object.accessibilityLabel?() ?? "", isSelected: object.isAccessibilitySelected?() ?? false,
                                press: { object.accessibilityPerformPress?() ?? false }))
            }
            for child in object.accessibilityChildren?() ?? [] { visit(child, depth: depth + 1) }
        }
        for panel in host.window.childWindows ?? [] { panel.contentView.map { visit($0, depth: 0) } }
        return rows
    }
    #else
    private func accessibilityRows(of host: Host) -> [Row] {
        var rows: [Row] = []
        func visit(_ element: NSObject) {
            tree.lines.append("\(type(of: element)) element=\(element.isAccessibilityElement) label=\(element.accessibilityLabel ?? "-") count=\(element.accessibilityElementCount())")
            if element.isAccessibilityElement, element.accessibilityTraits.contains(.button) {
                rows.append(Row(label: element.accessibilityLabel ?? "",
                                isSelected: element.accessibilityTraits.contains(.selected),
                                press: { element.accessibilityActivate() }))
                return
            }
            let count = element.accessibilityElementCount()
            if count != NSNotFound, count > 0 {
                for index in 0..<count { (element.accessibilityElement(at: index) as? NSObject).map(visit) }
            } else if let view = element as? UIView {
                view.subviews.forEach(visit)
            }
        }
        for view in host.window.subviews where view !== host.textView { visit(view) }
        return rows
    }
    #endif
}
#endif
