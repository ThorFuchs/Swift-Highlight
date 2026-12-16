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

    init(textView: CodeTextView) {
        self.textView = textView
        // The text view owns both the engine and this controller.
        _ = textView.engine.addEditObserver { [weak self] range, delta in
            self?.snippetDidEdit(range: range, changeInLength: delta)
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
    func textDidChange() {
        guard !isApplying, list != nil else { return }
        refilter()
    }

    /// Called when the selection moved without typing.
    func selectionDidChange() {
        guard !isApplying, let textView else { return }
        if let snippet, !snippet.contains(textView.currentSelection) { self.snippet = nil }
        guard let list else { return }
        var copy = list
        if !copy.update(text: textView.currentText, insertionPoint: textView.insertionPoint) { close() }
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
            accept()
            return true
        }
        self.list = list
        presenter?.show(list)
        return true
    }

    func close() {
        request?.cancel()
        request = nil
        list = nil
        presenter?.dismiss()
    }

    func accept(index: Int? = nil) {
        guard var list, let textView else { return }
        if let index { list.select(index) }
        guard let edit = list.accept(insertionPoint: textView.insertionPoint) else {
            close()
            return
        }
        close()
        isApplying = true
        snippet = nil
        textView.replace(edit.range, with: edit.replacement)
        snippet = list.acceptedSnippet()
        if let first = edit.stops.first { textView.select(first) }
        isApplying = false
    }

    // MARK: Snippet tab stops

    /// Inserts a snippet in place of `range` and selects its first tab stop.
    func insertSnippet(_ text: String, replacing range: NSRange) {
        guard let textView else { return }
        close()
        let expansion = CodeSnippet.expansion(of: text)
        isApplying = true
        snippet = nil
        textView.replace(range, with: expansion.text)
        snippet = expansion.session(insertedAt: range.location)
        textView.select(snippet?.current ?? NSRange(location: expansion.exit.location + range.location, length: expansion.exit.length))
        isApplying = false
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

    private func requestCompletions(_ trigger: CodeCompletionTrigger) {
        guard let provider, let textView else { return }
        generation += 1
        let generation = generation
        let text = textView.currentText
        let point = textView.insertionPoint
        request?.cancel()
        request = Task { [weak self] in
            let candidates = await provider(text, point, trigger)
            guard let self, !Task.isCancelled, generation == self.generation, let textView = self.textView else { return }
            let list = CodeCompletionList(candidates, text: textView.currentText, insertionPoint: textView.insertionPoint)
            guard !list.visible.isEmpty else {
                self.close()
                return
            }
            self.list = list
            self.present(list)
        }
    }

    private func refilter() {
        guard var list, let textView else { return }
        guard list.update(text: textView.currentText, insertionPoint: textView.insertionPoint) else {
            close()
            return
        }
        self.list = list
        presenter?.show(list)
    }

    private func present(_ list: CodeCompletionList) {
        guard let textView else { return }
        if presenter == nil {
            presenter = CodeCompletionPresenter(textView: textView) { [weak self] index in self?.accept(index: index) }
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
    let accept: (Int) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(list.visible.enumerated()), id: \.offset) { index, item in
                        row(item, selected: index == list.selection)
                            .id(index)
                            .contentShape(Rectangle())
                            .onTapGesture { accept(index) }
                    }
                }
            }
            .onChange(of: list.selection) { _, selection in proxy.scrollTo(selection) }
        }
        .frame(width: 360, height: min(CGFloat(list.visible.count), 8) * 22)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 6))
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
    private let accept: (Int) -> Void
    private var panel: NSPanel?
    private var hosting: NSHostingView<CodeCompletionListView>?

    init(textView: CodeTextView, accept: @escaping (Int) -> Void) {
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

    func replace(_ range: NSRange, with replacement: String) {
        guard shouldChangeText(in: range, replacementString: replacement) else { return }
        insertText(replacement, replacementRange: range)
    }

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
    private let accept: (Int) -> Void
    private var hosting: UIHostingController<CodeCompletionListView>?

    init(textView: CodeTextView, accept: @escaping (Int) -> Void) {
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

    func replace(_ range: NSRange, with replacement: String) {
        guard let start = position(from: beginningOfDocument, offset: range.location),
              let end = position(from: start, offset: range.length),
              let target = textRange(from: start, to: end) else { return }
        replace(target, withText: replacement)
    }

    func select(_ range: NSRange) {
        selectedRange = range
    }
}
#endif
#endif
