#if os(macOS) || os(iOS)
#if os(macOS)
import AppKit
#else
import UIKit
#endif
import SwiftUI
public import SwiftHighlight
import SwiftHighlightApple

/// Supplies completion candidates for a text and an insertion point (a
/// UTF-16 offset). Return an empty array for none.
public typealias CodeCompletionProvider = @MainActor @Sendable (
    _ text: String, _ insertionPoint: Int, _ trigger: CodeCompletionTrigger
) async -> [CodeCompletion]

/// Supplies hover information for a UTF-16 offset in a text, or `nil`.
public typealias CodeHoverProvider = @MainActor @Sendable (_ text: String, _ offset: Int) async -> CodeHover?

/// Goes to the definition of the item at a UTF-16 offset in a text, for
/// example by asking a language server and selecting the result.
public typealias CodeDefinitionAction = @MainActor @Sendable (_ text: String, _ offset: Int) -> Void

/// Runs the completion list of a ``CodeTextView``: requests candidates,
/// filters them while typing, and inserts the chosen one.
@available(macOS 27, iOS 27, *)
@MainActor
final class CodeCompletionController {
    enum Key { case up, down, accept, cancel }

    weak var textView: CodeTextView?
    var provider: CodeCompletionProvider? {
        didSet { if provider == nil { close() } }
    }
    var triggerCharacters: Set<Character> = []

    private(set) var list: CodeCompletionList?
    private var request: Task<Void, Never>?
    private var generation = 0
    private var isApplying = false
    private var presenter: CodeCompletionPresenter?
    /// The tab stops of the last inserted snippet, while Tab visits them.
    private(set) var snippet: CodeSnippetSession?
    /// Counts the text edits the view committed, to tell whether an
    /// insertion happened or was refused.
    private var edits = 0
    /// Speaks a message through VoiceOver: the keyboard focus stays in the
    /// text, so VoiceOver doesn't notice the list by itself. `interrupts`
    /// replaces what is being spoken instead of waiting for it.
    var announce: (_ message: String, _ interrupts: Bool) -> Void

    init(textView: CodeTextView) {
        self.textView = textView
        announce = { [weak textView] message, interrupts in
            guard let textView else { return }
            Self.post(message, interrupts: interrupts, for: textView)
        }
        // The text view owns both the engine and this controller.
        _ = textView.engine.addEditObserver { [weak self] range, delta in
            guard let self else { return }
            self.edits += 1
            self.snippetDidEdit(range: range, changeInLength: delta)
            self.listDidEdit(range: range)
        }
    }

    var isOpen: Bool { list != nil }

    /// Called after text was typed at the insertion point.
    func didType(_ typed: String) {
        guard !isApplying, provider != nil, let textView else { return }
        if let last = typed.last, typed.count == 1, triggerCharacters.contains(last) {
            requestCompletions(.character(last))
        } else if list != nil {
            refilter()
        } else if typed.count == 1, typed.first.map(Self.isWordCharacter) == true,
                  Self.wordLength(before: textView.insertionPoint, in: textView.currentText) >= 2 {
            requestCompletions(.typing)
        }
    }

    /// Called after any text change, including deletions.
    ///
    /// The view may report the change before it moves the insertion point,
    /// so the list is checked once the edit is complete. Until then an
    /// accept still checks the list against the current text.
    func textDidChange() {
        guard !isApplying, list != nil else { return }
        RunLoop.main.perform(inModes: [.common]) { [weak self] in
            MainActor.assumeIsolated {
                guard let self, !self.isApplying, self.list != nil else { return }
                self.refilter()
            }
        }
    }

    /// Called when the selection moved without typing.
    func selectionDidChange() {
        guard !isApplying, let textView else { return }
        if let snippet, !snippet.contains(textView.currentSelection) { self.snippet = nil }
        guard list != nil else { return }
        // A move without typing makes the list stale; typing moves the
        // insertion point too, so check once the edit is complete.
        RunLoop.main.perform(inModes: [.common]) { [weak self] in
            MainActor.assumeIsolated {
                guard let self, !self.isApplying, self.list != nil else { return }
                self.refilter()
            }
        }
    }

    /// Requests completions explicitly, as for Control-Space or Escape.
    func invoke() {
        guard provider != nil else { return }
        requestCompletions(.invoked)
    }

    /// Handles a navigation key while the list is open; returns whether it
    /// was consumed.
    func handle(_ key: Key) -> Bool {
        guard var list else { return false }
        switch key {
        case .up: list.move(by: -1)
        case .down: list.move(by: 1)
        case .cancel:
            close()
            return true
        case .accept:
            // A stale list closes and leaves Return or Tab to the editor.
            guard let textView, !textView.hasComposition,
                  list.isCurrent(text: textView.currentText, insertionPoint: textView.insertionPoint) else {
                close()
                return false
            }
            accept()
            return true
        }
        self.list = list
        presenter?.show(list)
        announceSelection(of: list, interrupts: true)
        return true
    }

    func close() {
        request?.cancel()
        request = nil
        list = nil
        presenter?.dismiss()
    }

    /// Inserts the selected candidate, or the visible row `index` when it
    /// still shows `candidate`, as a click on a row does. Checks the list
    /// against the current text first: a stale list closes without an edit.
    func accept(index: Int? = nil, candidate: CodeCompletion? = nil) {
        guard var list, let textView else { return }
        guard !textView.hasComposition else { return }
        if let index {
            guard list.visible.indices.contains(index),
                  candidate.map({ list.visible[index] == $0 }) ?? true else {
                close()
                return
            }
            list.select(index)
        }
        guard let edit = list.accept(text: textView.currentText, insertionPoint: textView.insertionPoint) else {
            close()
            return
        }
        close()
        guard insert(edit.replacement, replacing: edit.range) else { return }
        snippet = list.acceptedSnippet()
        if let first = edit.stops.first { select(first) }
    }

    /// Replaces `range` through the view's one native edit path and reports
    /// whether the text changed. A read-only view, a vetoing delegate or a
    /// live composition leaves text, selection and undo history alone.
    private func insert(_ replacement: String, replacing range: NSRange) -> Bool {
        guard let textView, textView.isEditable, !textView.hasComposition else { return false }
        isApplying = true
        defer { isApplying = false }
        snippet = nil
        let before = edits
        textView.replaceText(in: range, with: replacement)
        return edits != before
    }

    private func select(_ range: NSRange) {
        isApplying = true
        textView?.select(range)
        isApplying = false
    }

    // MARK: Snippet tab stops

    /// Inserts a snippet in place of `range` and selects its first tab stop.
    func insertSnippet(_ text: String, replacing range: NSRange) {
        close()
        let expansion = CodeSnippet.expansion(of: text)
        guard insert(expansion.text, replacing: range) else { return }
        snippet = expansion.session(insertedAt: range.location)
        select(snippet?.current ?? NSRange(location: expansion.exit.location + range.location, length: expansion.exit.length))
    }

    /// Selects the next tab stop of the snippet, or the previous one when
    /// `backward`; returns whether a snippet took the key.
    func moveToTabStop(backward: Bool) -> Bool {
        guard var snippet, let textView, !isOpen else { return false }
        let target: NSRange?
        if backward {
            target = snippet.previous()
        } else {
            target = snippet.next()
        }
        self.snippet = snippet.isFinished ? nil : snippet
        if let target {
            isApplying = true
            textView.select(target)
            isApplying = false
        }
        return true
    }

    /// Ends the snippet's tab stops, as Escape does.
    func endSnippet() -> Bool {
        guard snippet != nil else { return false }
        snippet = nil
        return true
    }

    private func snippetDidEdit(range: NSRange, changeInLength delta: Int) {
        guard var snippet else { return }
        self.snippet = snippet.edit(range: range, changeInLength: delta) ? snippet : nil
    }

    /// Closes the list on an edit before the completed word. Edits in the
    /// word and after the insertion point are checked by the list itself.
    private func listDidEdit(range: NSRange) {
        guard !isApplying, let list, let start = list.candidates.map(\.range.location).min(),
              range.location < start else { return }
        close()
    }

    private func requestCompletions(_ trigger: CodeCompletionTrigger) {
        guard let provider, let textView else { return }
        generation += 1
        let generation = generation
        let text = textView.currentText
        let point = textView.insertionPoint
        // A newer request supersedes the visible list at once, even if it
        // answers with nothing.
        close()
        request = Task { [weak self] in
            let candidates = await provider(text, point, trigger)
            guard let self, !Task.isCancelled, generation == self.generation, let textView = self.textView else { return }
            // The candidates' ranges refer to the requested text. Keep them
            // only if the current text continues it.
            var list = CodeCompletionList(candidates, text: text, insertionPoint: point)
            guard !textView.hasComposition,
                  list.update(text: textView.currentText, insertionPoint: textView.insertionPoint) else {
                self.close()
                return
            }
            self.show(list)
        }
    }

    /// Shows `list`, created for the current text.
    func show(_ list: CodeCompletionList) {
        self.list = list
        present(list)
        announceSelection(of: list, opened: true)
    }

    private func refilter() {
        guard var list, let textView else { return }
        let previous = list.selected
        guard list.update(text: textView.currentText, insertionPoint: textView.insertionPoint) else {
            close()
            return
        }
        self.list = list
        presenter?.show(list)
        // Typing usually keeps the selection; speak only a new one.
        if list.selected != previous { announceSelection(of: list) }
    }

    // MARK: VoiceOver

    private func announceSelection(of list: CodeCompletionList, opened: Bool = false, interrupts: Bool = false) {
        guard let message = Self.announcement(for: list, opened: opened) else { return }
        announce(message, interrupts)
    }

    /// What VoiceOver says about the selected candidate, such as
    /// "print, function, 1 of 3", after the number of candidates when the
    /// list just `opened`. `nil` when nothing is selected.
    static func announcement(for list: CodeCompletionList, opened: Bool) -> String? {
        guard let selected = list.selected else { return nil }
        let count = list.visible.count
        let row = CodeCompletionListView.accessibilityLabel(selected) + ", \(list.selection + 1) of \(count)"
        return opened ? "\(count) \(count == 1 ? "completion" : "completions"). \(row)" : row
    }

    private static func post(_ message: String, interrupts: Bool, for textView: CodeTextView) {
        #if os(macOS)
        guard let window = textView.window else { return }
        let priority: NSAccessibilityPriorityLevel = interrupts ? .high : .medium
        NSAccessibility.post(element: window, notification: .announcementRequested, userInfo: [
            .announcement: message,
            .priority: priority.rawValue,
        ])
        #else
        UIAccessibility.post(notification: .announcement, argument: NSAttributedString(
            string: message,
            attributes: [.accessibilitySpeechQueueAnnouncement: !interrupts]
        ))
        #endif
    }

    private func present(_ list: CodeCompletionList) {
        guard let textView else { return }
        if presenter == nil {
            presenter = CodeCompletionPresenter(textView: textView) { [weak self] index, candidate in
                self?.accept(index: index, candidate: candidate)
            }
        }
        presenter?.show(list)
    }

    static func isWordCharacter(_ character: Character) -> Bool {
        character.isLetter || character.isNumber || character == "_"
    }

    static func wordLength(before offset: Int, in text: String) -> Int {
        let string = text as NSString
        var index = min(offset, string.length)
        var count = 0
        while index > 0, let scalar = Unicode.Scalar(string.character(at: index - 1)),
              isWordCharacter(Character(scalar)) {
            index -= 1
            count += 1
        }
        return count
    }
}

/// The list of candidates, shown below the insertion point.
@available(macOS 27, iOS 27, *)
struct CodeCompletionListView: View {
    let list: CodeCompletionList
    let theme: HighlightTheme
    let accept: (Int, CodeCompletion) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(list.visible.enumerated()), id: \.offset) { index, item in
                        row(item, selected: index == list.selection)
                            .id(index)
                            .contentShape(Rectangle())
                            .onTapGesture { accept(index, item) }
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(Self.accessibilityLabel(item))
                            .accessibilityAddTraits(index == list.selection ? [.isButton, .isSelected] : .isButton)
                            .accessibilityAction { accept(index, item) }
                    }
                }
            }
            .onChange(of: list.selection) { _, selection in proxy.scrollTo(selection) }
        }
        .frame(width: 360, height: min(CGFloat(list.visible.count), 8) * 22)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Completions")
    }

    /// A row for VoiceOver: the kind as a word instead of its symbol, such
    /// as "print, function, Writes to the console".
    static func accessibilityLabel(_ item: CodeCompletion) -> String {
        [item.label, item.kind?.rawValue, item.detail].compactMap(\.self).joined(separator: ", ")
    }

    private func row(_ item: CodeCompletion, selected: Bool) -> some View {
        HStack(spacing: 6) {
            Text(Self.symbol(item.kind))
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .frame(width: 16, height: 16)
                .background(RoundedRectangle(cornerRadius: 3).fill(.secondary.opacity(0.2)))
            Text(item.label).font(.system(.body, design: .monospaced)).lineLimit(1)
            Spacer(minLength: 8)
            if let detail = item.detail {
                Text(detail).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        .padding(.horizontal, 6)
        .frame(height: 22)
        .background(selected ? Color.accentColor.opacity(0.25) : .clear)
    }

    static func symbol(_ kind: CodeCompletion.Kind?) -> String {
        switch kind {
        case .keyword?: "k"
        case .snippet?: "{}"
        case .function?, .method?: "ƒ"
        case .variable?, .parameter?: "x"
        case .property?: "p"
        case .constant?: "c"
        case .type?: "T"
        case .module?: "M"
        case .file?: "F"
        case .reference?: "@"
        case .symbol?: "Ω"
        case .color?: "●"
        case .text?, nil: "·"
        }
    }
}

#if os(macOS)
/// Shows the list in a borderless child window below the insertion point.
@available(macOS 27, *)
@MainActor
final class CodeCompletionPresenter {
    private weak var textView: CodeTextView?
    private let accept: (Int, CodeCompletion) -> Void
    private var panel: NSPanel?
    private var hosting: NSHostingView<CodeCompletionListView>?

    init(textView: CodeTextView, accept: @escaping (Int, CodeCompletion) -> Void) {
        self.textView = textView
        self.accept = accept
    }

    func show(_ list: CodeCompletionList) {
        guard let textView, let window = textView.window else { return }
        let view = CodeCompletionListView(list: list, theme: textView.theme, accept: accept)
        if let hosting {
            hosting.rootView = view
        } else {
            let hosting = NSHostingView(rootView: view)
            let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = true
            panel.contentView = hosting
            self.hosting = hosting
            self.panel = panel
        }
        guard let panel, let hosting else { return }
        let size = hosting.fittingSize
        var actual = NSRange()
        let caret = textView.firstRect(forCharacterRange: NSRange(location: textView.insertionPoint, length: 0), actualRange: &actual)
        panel.setFrame(NSRect(x: caret.minX, y: caret.minY - size.height - 2, width: size.width, height: size.height), display: true)
        if panel.parent == nil { window.addChildWindow(panel, ordered: .above) }
        panel.orderFront(nil)
    }

    func dismiss() {
        guard let panel else { return }
        panel.parent?.removeChildWindow(panel)
        panel.orderOut(nil)
    }
}

@available(macOS 27, *)
extension CodeTextView {
    var currentText: String { string }
    var insertionPoint: Int { NSMaxRange(selectedRange()) }
    var currentSelection: NSRange { selectedRange() }
    var hasComposition: Bool { hasMarkedText() }

    func select(_ range: NSRange) {
        setSelectedRange(range)
    }
}
#else
/// Shows the list as a subview below the insertion point.
@available(iOS 27, *)
@MainActor
final class CodeCompletionPresenter {
    private weak var textView: CodeTextView?
    private let accept: (Int, CodeCompletion) -> Void
    private var hosting: UIHostingController<CodeCompletionListView>?

    init(textView: CodeTextView, accept: @escaping (Int, CodeCompletion) -> Void) {
        self.textView = textView
        self.accept = accept
    }

    func show(_ list: CodeCompletionList) {
        guard let textView, let container = textView.superview else { return }
        let view = CodeCompletionListView(list: list, theme: textView.theme, accept: accept)
        let hosting = self.hosting ?? UIHostingController(rootView: view)
        hosting.rootView = view
        hosting.view.backgroundColor = .clear
        if hosting.view.superview == nil { container.addSubview(hosting.view) }
        self.hosting = hosting
        guard let position = textView.position(from: textView.beginningOfDocument, offset: textView.insertionPoint) else { return }
        let caret = textView.convert(textView.caretRect(for: position), to: container)
        let size = hosting.sizeThatFits(in: CGSize(width: 360, height: 200))
        hosting.view.frame = CGRect(x: min(caret.minX, container.bounds.width - size.width), y: caret.maxY + 2, width: size.width, height: size.height)
    }

    func dismiss() {
        hosting?.view.removeFromSuperview()
    }
}

@available(iOS 27, *)
extension CodeTextView {
    var currentText: String { string }
    var insertionPoint: Int { NSMaxRange(selectedRange) }
    var currentSelection: NSRange { selectedRange }
    var hasComposition: Bool { markedTextRange != nil }

    func select(_ range: NSRange) {
        selectedRange = range
    }
}
#endif
#endif
