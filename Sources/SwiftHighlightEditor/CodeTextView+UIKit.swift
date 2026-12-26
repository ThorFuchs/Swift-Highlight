#if os(iOS)
public import UIKit
public import UniformTypeIdentifiers
public import SwiftHighlight
public import SwiftHighlightApple

/// A TextKit 2 text view that highlights code while it is edited.
///
/// On iOS and iPadOS, `CodeTextView` is a `UITextView` with the same
/// highlighting API as the macOS `NSTextView` version: incremental
/// highlighting in short main-actor time slices, colors as layout-manager
/// rendering attributes, and bold or italic fonts only when the theme uses
/// them and no input method is composing text. It also draws its own line
/// number gutter and line backgrounds, which stay in place while the text
/// scrolls.
///
/// Autocorrection, smart punctuation and automatic capitalization are off,
/// and find and replace uses `UIFindInteraction`.
@available(iOS 27, *)
@MainActor
public final class CodeTextView: UITextView {
    // MARK: Configuration

    /// The highlighter whose grammars are used. Set it before ``language``.
    public var highlighter: Highlighter {
        get { engine.highlighter }
        set {
            engine.highlighter = newValue
            engine.reset()
        }
    }

    /// A registered language name or alias, or `nil` for plain text.
    public var language: String? {
        get { engine.language }
        set {
            guard newValue != engine.language else { return }
            engine.language = newValue
            engine.reset()
        }
    }

    /// The theme for text, background, insertion point and current line.
    public var theme: HighlightTheme = .github {
        didSet { applyTheme() }
    }

    /// Highlighted lines and diff markers, by 1-based line number.
    public var lineDecorations = CodeLineDecorations() {
        didSet {
            guard lineDecorations != oldValue else { return }
            redraw()
        }
    }

    /// Whether the line with the insertion point gets a subtle background.
    public var highlightsCurrentLine = true {
        didSet { redraw() }
    }

    /// Whether a new line copies the current line's leading whitespace,
    /// indents one level more after an opening bracket, and puts the closing
    /// bracket of an empty pair such as `{}` on its own line.
    public var autoIndents = true

    /// Whether typing an opening bracket or quote adds its partner, wraps a
    /// selection, types over a closing character and deletes an empty pair
    /// together. Brackets in strings and comments are left alone. Defaults
    /// to `true`.
    public var closesBrackets = true

    /// Whether the bracket next to the insertion point and its partner are
    /// outlined. Defaults to `true`.
    public var highlightsMatchingBrackets = true {
        didSet { updateBracketMatch() }
    }

    /// Whether spaces, tabs and line breaks are shown as faint `·`, `→` and
    /// `¬` symbols. They're drawn behind the text, so copying, undo and
    /// search see the text unchanged. Defaults to `false`.
    public var showsInvisibleCharacters = false {
        didSet { if showsInvisibleCharacters != oldValue { backgroundView.setNeedsDisplay() } }
    }

    /// The column of a vertical page guide, such as 80, or `nil` for none.
    /// Positioned by the width of `0`, so it lines up with monospaced fonts.
    /// Defaults to `nil`.
    public var pageGuideColumn: Int? {
        didSet { if pageGuideColumn != oldValue { backgroundView.setNeedsDisplay() } }
    }

    /// Whether lines can fold: disclosure marks in the line number gutter
    /// fold and unfold indented blocks, and a `⋯` after a folded header
    /// unfolds it. Folded lines are only hidden; the text is unchanged, and
    /// editing or selecting into a fold opens it. Defaults to `true`.
    public var allowsFolding = true {
        didSet {
            guard allowsFolding != oldValue else { return }
            if !allowsFolding { engine.unfoldAll() }
            redraw()
        }
    }

    /// The outlined bracket pair, if any.
    private(set) var bracketMatch: CodeBrackets.Match?

    /// Lines longer than this, in UTF-16 code units, stay plain. Defaults to
    /// 20,000.
    public var maximumHighlightedLineLength: Int {
        get { engine.maximumLineLength }
        set {
            engine.maximumLineLength = newValue
            engine.reset()
        }
    }

    /// Whether the line number gutter is shown. Defaults to `true`.
    public var showsLineNumbers = true {
        didSet { setNeedsLayout() }
    }

    /// The number shown for the first line. Decorations still use 1-based
    /// line numbers.
    public var firstLineNumber = 1 {
        didSet { redraw() }
    }

    /// Labels to show in the gutter instead of line numbers, or `nil` for
    /// numbers.
    ///
    /// Element `i` labels the 0-based line `i`; lines past the end of the
    /// array show their number. An empty label leaves a line unnumbered, for
    /// example a filler line in a side-by-side diff. Decorations still use
    /// 1-based line numbers.
    public var lineNumberLabels: [String]? {
        didSet {
            guard lineNumberLabels != oldValue else { return }
            setNeedsLayout()
            redraw()
        }
    }

    /// The text shown in the gutter for a 0-based line.
    func lineNumberLabel(forLine line: Int) -> String {
        if let lineNumberLabels, line < lineNumberLabels.count {
            return lineNumberLabels[line]
        }
        return String(line + firstLineNumber)
    }

    /// Whether long lines wrap at the view's width. Without wrapping, the
    /// text scrolls horizontally. Defaults to `true`.
    public var wrapsLines = true {
        didSet {
            guard wrapsLines != oldValue else { return }
            applyWrapping()
        }
    }

    /// The text, named as on macOS.
    public var string: String {
        get { text ?? "" }
        set { text = newValue }
    }

    // MARK: Completion

    /// Supplies completion candidates. The list opens when a character of
    /// ``completionTriggerCharacters`` is typed or after two word
    /// characters; typing filters it, tapping or Return and Tab inserts, ↑
    /// and ↓ select and Escape closes on a hardware keyboard. `nil` turns
    /// completion off.
    public var completionProvider: CodeCompletionProvider? {
        get { completion.provider }
        set { completion.provider = newValue }
    }

    /// Inserts a snippet in place of the selection and selects its first tab
    /// stop. The snippet uses `CodeSnippet` syntax, such as
    /// `\frac{${1:a}}{${2:b}}`: Tab selects the next stop and, after the
    /// last one, `$0` or the end of the snippet; Shift-Tab selects the
    /// previous stop. Typing outside the current stop, moving the selection
    /// out of the snippet or Escape ends this.
    public func insertSnippet(_ snippet: String) {
        completion.insertSnippet(snippet, replacing: selectedRange)
    }

    /// Inserts a snippet in place of `range`, a UTF-16 range of the text,
    /// and selects its first tab stop (see ``insertSnippet(_:)``).
    public func insertSnippet(_ snippet: String, replacing range: NSRange) {
        completion.insertSnippet(snippet, replacing: range)
    }

    /// Replaces a UTF-16 range of the text as one undoable change, as typing
    /// would: the delegate, a ``CodeEditor``'s text binding and
    /// `onCodeEdit(perform:)` see it. The new text is selected and scrolled
    /// to. For find and replace, a refactoring or a quick fix.
    /// - Parameters:
    ///   - range: The UTF-16 range to replace.
    ///   - replacement: The new text.
    ///   - actionName: The name of the change in the Undo menu, such as
    ///     "Replace All".
    /// - Returns: Whether the text changed; `false` when the range isn't in
    ///   the text.
    @discardableResult
    public func replaceText(in range: NSRange, with replacement: String, actionName: String? = nil) -> Bool {
        let length = (string as NSString).length
        guard isEditable, range.location != NSNotFound, NSMaxRange(range) <= length else { return false }
        let selection = NSRange(location: range.location, length: (replacement as NSString).length)
        guard range.length > 0 || !replacement.isEmpty else { return false }
        let previous = selectedRange
        let version = engine.textVersion
        apply(CodeBrackets.Edit(range: range, replacement: replacement, selection: selection))
        guard engine.textVersion != version else {
            selectedRange = previous
            return false
        }
        if let actionName { undoManager?.setActionName(actionName) }
        scrollRangeToVisible(selection)
        return true
    }

    /// Characters that open the completion list when typed, such as `.`.
    public var completionTriggerCharacters: Set<Character> {
        get { completion.triggerCharacters }
        set { completion.triggerCharacters = newValue }
    }

    /// Supplies hover information. iOS has no hover popover yet; the
    /// property exists for API parity with macOS.
    public var hoverProvider: CodeHoverProvider?

    /// Goes to the definition of the item at an offset; ``goToDefinition(_:)``
    /// calls it with the insertion point. iOS has no Command-click yet.
    public var definitionAction: CodeDefinitionAction?

    /// Goes to the definition of the item at the insertion point with
    /// ``definitionAction``.
    @objc public func goToDefinition(_ sender: Any?) {
        guard let definitionAction else { return }
        definitionAction(text ?? "", selectedRange.location)
    }

    /// Whether misspelled words are underlined as you type. Unlike macOS,
    /// iOS checks all text, code included. Off by default.
    public var checksSpelling = false {
        didSet { spellCheckingType = checksSpelling ? .yes : .no }
    }

    /// Supplies fixes for diagnostics: ⌘. (``showFixes(_:)``) shows them
    /// in a menu, and choosing one applies it (``applyFix(_:)``). `nil`
    /// turns fixes off.
    public var fixProvider: CodeFixProvider?

    /// Takes files dropped on the view whose type conforms to one of
    /// ``fileDropTypes``: the files are copied to a temporary folder, the
    /// insertion point moves to where they were dropped and the action gets
    /// the copies and that UTF-16 offset. Other drops, such as text, work as
    /// before. `nil` leaves every drop to the text view.
    public var fileDropAction: CodeFileDropAction?

    /// The types of files ``fileDropAction`` takes, such as `.image`.
    public var fileDropTypes: [UTType] = [.image]

    /// Takes files and image data pasted into the view whose type conforms
    /// to one of ``filePasteTypes``, such as a screenshot or files copied in
    /// the Files app: the action gets them as files, with the selected range. A
    /// pasteboard that also has plain text pastes that text, except for
    /// copied files. `nil` leaves every paste to the text view.
    public var filePasteAction: CodeFilePasteAction?

    /// The types of contents ``filePasteAction`` takes, such as `.image`.
    /// When the same content was copied in several types, the first of these
    /// types is pasted.
    public var filePasteTypes: [UTType] = [.image]

    private let fileDropDelegate = CodeFileDropDelegate()

    private lazy var completion = CodeCompletionController(textView: self)
    /// The completion list, for tests.
    var completionController: CodeCompletionController { completion }
    lazy var fixMenu = CodeFixMenu()

    // MARK: State

    let engine: EditorEngine
    private let gutterView = GutterView()
    private let backgroundView = LineBackgroundView()
    private var gutterWidth: CGFloat = 0
    private let foldTapDelegate = FoldTapDelegate()
    nonisolated(unsafe) private var observers: [any NSObjectProtocol] = []

    var document: IncrementalHighlighter? { engine.document }
    var viewportFragments: [EditorEngine.ViewportFragment] { engine.viewportFragments }
    var viewportEndOffset: Int { engine.viewportEndOffset }
    var lineCount: Int { engine.lineCount }
    func lineIndex(containing offset: Int) -> Int { engine.lineIndex(containing: offset) }
    func highlightNow() { engine.highlightNow() }
    /// The labels drawn in the last gutter pass, for tests.
    var drawnLabels: [(number: Int, baseline: CGFloat)] { gutterView.drawnLabels }
    var currentGutterWidth: CGFloat { gutterWidth }

    // MARK: Initialization

    /// Creates a code view.
    ///
    /// When `textContainer` belongs to a TextKit 2 stack with an
    /// `NSTextContentStorage`, the view uses it; otherwise it creates its own
    /// TextKit 2 stack. Pass `nil` for a new stack.
    public override init(frame: CGRect, textContainer: NSTextContainer?) {
        let stack = TextKitStack(container: textContainer, width: frame.width)
        engine = EditorEngine(contentStorage: stack.storage, layoutManager: stack.layoutManager)
        super.init(frame: frame, textContainer: stack.container)
        configure()
    }

    /// Not supported; create code views in code.
    @available(*, unavailable)
    public required init?(coder: NSCoder) {
        fatalError("CodeTextView doesn't support decoding")
    }

    deinit {
        for observer in observers { NotificationCenter.default.removeObserver(observer) }
    }

    private func configure() {
        autocorrectionType = .no
        autocapitalizationType = .none
        smartQuotesType = .no
        smartDashesType = .no
        smartInsertDeleteType = .no
        spellCheckingType = .no
        dataDetectorTypes = []
        allowsEditingTextAttributes = false
        isFindInteractionEnabled = true
        alwaysBounceVertical = true
        gutterView.isUserInteractionEnabled = false
        backgroundView.isUserInteractionEnabled = false
        gutterView.owner = self
        backgroundView.owner = self
        addSubview(backgroundView)
        addSubview(gutterView)
        let foldTap = UITapGestureRecognizer(target: self, action: #selector(handleFoldTap(_:)))
        foldTap.delegate = foldTapDelegate
        foldTapDelegate.owner = self
        fileDropDelegate.owner = self
        textDropDelegate = fileDropDelegate
        addGestureRecognizer(foldTap)
        // Weak: background work can outlive the view.
        engine.currentText = { [weak self] in self.map { $0.text ?? "" } }
        engine.isComposing = { [weak self] in self?.markedTextRange != nil }
        engine.onRedraw = { [weak self] in self?.redraw() }
        observers.append(NotificationCenter.default.addObserver(
            forName: UITextView.textDidChangeNotification, object: self, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.engine.textDidChange()
                self?.updateBracketMatch()
            }
        })
        applyTheme()
        applyWrapping()
    }

    private func applyTheme() {
        backgroundColor = theme.backgroundColor
        tintColor = theme.foregroundColor
        // The engine writes the base font to the storage only when it
        // changes; setting `font` or `textColor` would rewrite the document.
        typingAttributes = engine.apply(theme: theme)
        gutterWidth = 0
        setNeedsLayout()
    }

    private func applyWrapping() {
        textContainer.widthTracksTextView = wrapsLines
        if !wrapsLines {
            textContainer.size = CGSize(width: CGFloat(1_000_000), height: .greatestFiniteMagnitude)
        }
        showsHorizontalScrollIndicator = !wrapsLines
        alwaysBounceHorizontal = false
        setNeedsLayout()
    }

    private func redraw() {
        gutterView.setNeedsDisplay()
        backgroundView.setNeedsDisplay()
    }

    // MARK: Editing

    /// Called when an input method's composition ends, committed or
    /// cancelled, even when the text didn't change.
    var onCompositionEnd: (() -> Void)?

    /// Ends the composition, then tells ``CodeEditor`` about it.
    public override func unmarkText() {
        super.unmarkText()
        onCompositionEnd?()
    }

    /// Updates the composition; an empty one has ended.
    public override func setMarkedText(_ markedText: String?, selectedRange: NSRange) {
        super.setMarkedText(markedText, selectedRange: selectedRange)
        if markedTextRange == nil { onCompositionEnd?() }
    }

    /// Inserts typed text: indents line breaks when ``autoIndents`` is on,
    /// and closes brackets and quotes when ``closesBrackets`` is on.
    public override func insertText(_ text: String) {
        if (text == "\n" || text == "\t"), completion.handle(.accept) { return }
        if text == "\t", completion.moveToTabStop(backward: false) { return }
        defer { if markedTextRange == nil { completion.didType(text) } }
        guard markedTextRange == nil else {
            super.insertText(text)
            return
        }
        let current = string as NSString
        let selection = selectedRange
        if text == "\n" {
            guard autoIndents else {
                super.insertText(text)
                return
            }
            let indentation = CodeBrackets.indentation(in: current, at: selection.location)
            apply(CodeBrackets.newline(
                in: current,
                selection: selection,
                indentation: indentation,
                unit: engine.indentationUnit(in: current, near: selection.location),
                exclusions: engine.bracketExclusions(around: selection.location, radius: 2_000)
            ))
            return
        }
        if text == "\t", selection.length > 0, current.substring(with: selection).contains("\n") {
            indentLines(nil)
            return
        }
        if text == "\t" {
            let unit = engine.indentationUnit(in: current, near: selection.location)
            super.insertText(CodeLineEditing.tabInsertion(in: current, at: selection.location, unit: unit))
            return
        }
        guard closesBrackets, let edit = CodeBrackets.typing(
            text,
            in: current,
            selection: selection,
            exclusions: engine.bracketExclusions(around: selection.location, radius: 2_000)
        ) else {
            super.insertText(text)
            return
        }
        apply(edit)
    }

    /// Deletes backward, removing both characters of an empty pair when
    /// ``closesBrackets`` is on.
    public override func deleteBackward() {
        defer { completion.textDidChange() }
        let selection = selectedRange
        guard closesBrackets, markedTextRange == nil,
              let edit = CodeBrackets.deletingBackward(
                  in: string as NSString,
                  selection: selection,
                  exclusions: engine.bracketExclusions(around: selection.location, radius: 2_000)
              ) else {
            super.deleteBackward()
            return
        }
        apply(edit)
    }

    // MARK: Semantic highlights and diagnostics

    /// Ranges styled by meaning, such as a language server's semantic
    /// tokens, drawn over the syntax colors with the theme's style for each
    /// scope, or for the scope's `CodeRole` when the theme styles roles. Their
    /// color and background apply; bold and italic don't. They move with
    /// edits; ranges an edit overlaps are dropped until new ones arrive.
    public var semanticHighlights: [SemanticHighlight] {
        get { engine.semanticHighlights }
        set { engine.setSemanticHighlights(newValue) }
    }

    /// Problems to show: a wavy underline in the severity's color, a mark in
    /// the line number gutter and, with ``showsInlineDiagnostics``, the most
    /// severe message after the line. They move with edits like
    /// ``semanticHighlights``.
    public var diagnostics: [CodeDiagnostic] {
        get { engine.diagnostics }
        set {
            engine.setDiagnostics(newValue)
            redraw()
        }
    }

    /// Whether the most severe diagnostic of each line shows its message
    /// after the line's text. Defaults to `true`.
    public var showsInlineDiagnostics = true {
        didSet { if showsInlineDiagnostics != oldValue { backgroundView.setNeedsDisplay() } }
    }

    /// The diagnostics whose range contains or touches a UTF-16 offset, for
    /// tooltips or a status bar.
    public func diagnostics(at offset: Int) -> [CodeDiagnostic] {
        engine.diagnostics(at: offset)
    }

    /// Calls `observer` after each change to the text, with the edited range
    /// in the new text and the change in length, as `NSTextStorage` reports
    /// them. Use it to forward edits to a language server incrementally.
    /// The observer runs while the text storage processes the edit, so it
    /// must not change the text.
    ///
    /// - Returns: A token; the observer is removed when it's cancelled or
    ///   released.
    public func addEditObserver(
        _ observer: @escaping @MainActor (_ editedRange: NSRange, _ changeInLength: Int) -> Void
    ) -> CodeEditObservation {
        CodeEditObservation(engine: engine, id: engine.addEditObserver(observer))
    }

    // MARK: Folding

    /// The folded ranges, for tests.
    var foldedRanges: [NSRange] { engine.foldedRanges }

    /// Folds the innermost indented block at the insertion point.
    @objc public func fold(_ sender: Any?) {
        guard allowsFolding else { return }
        let location = selectedRange.location
        guard engine.fold(line: lineIndex(containing: location)) else { return }
        if let folded = engine.foldedRanges.first(where: { NSLocationInRange(location, $0) }), folded.location > 0 {
            let lines = engine.foldRegions().lines
            selectedRange = NSRange(location: NSMaxRange(lines[lines.index(containing: folded.location - 1)].range), length: 0)
        }
    }

    /// Unfolds the fold at the insertion point's line.
    @objc public func unfold(_ sender: Any?) {
        let line = lineIndex(containing: selectedRange.location)
        if let folded = engine.foldedRange(underHeader: line) {
            engine.unfold(intersecting: NSRange(location: folded.location, length: 0))
        } else {
            engine.unfold(intersecting: selectedRange)
        }
    }

    /// Unfolds every fold.
    @objc public func unfoldAll(_ sender: Any?) {
        engine.unfoldAll()
    }

    /// Folds or unfolds the block headed by a 0-based line, as the gutter's
    /// disclosure marks do.
    func toggleFold(header line: Int) {
        guard allowsFolding else { return }
        engine.toggleFold(header: line)
    }

    /// Handles taps on the gutter's disclosure marks and on `⋯`
    /// placeholders; other taps go to the text view.
    @objc private func handleFoldTap(_ recognizer: UITapGestureRecognizer) {
        _ = foldTapTarget(at: recognizer.location(in: self), perform: true)
    }

    /// Whether a point hits a fold control, performing it when asked.
    func foldTapTarget(at point: CGPoint, perform: Bool) -> Bool {
        guard allowsFolding else { return false }
        let inset = textContainerInset
        for placeholder in engine.foldPlaceholders() {
            if placeholder.rect.offsetBy(dx: inset.left, dy: inset.top).contains(point) {
                if perform { engine.unfold(intersecting: NSRange(location: placeholder.fold.location, length: 0)) }
                return true
            }
        }
        guard showsLineNumbers, point.x - bounds.minX < gutterWidth else { return false }
        for fragment in viewportFragments {
            let top = contentTop(of: fragment)
            guard top <= point.y, point.y < top + fragment.frame.height else { continue }
            guard engine.isFoldHeader(fragment.line) else { return false }
            if perform { toggleFold(header: fragment.line) }
            return true
        }
        return false
    }

    // MARK: Line commands

    /// Comments out the selected lines, or uncomments them when they all
    /// are, using the language's comment syntax. Bound to ⌘/ on hardware
    /// keyboards.
    @objc public func toggleComment(_ sender: Any?) {
        run(.toggleComment)
    }

    /// Indents the selected lines by one level of the document's
    /// indentation. Bound to ⌘], and to Tab when the selection spans lines.
    @objc public func indentLines(_ sender: Any?) {
        run(.indent)
    }

    /// Outdents the selected lines by one level. Bound to ⌘[ and Shift-Tab.
    @objc public func outdentLines(_ sender: Any?) {
        run(.outdent)
    }

    /// Swaps the selected lines with the line above. Bound to ⌥⌘[ on
    /// hardware keyboards.
    @objc public func moveLinesUp(_ sender: Any?) {
        run(.moveUp)
    }

    /// Swaps the selected lines with the line below. Bound to ⌥⌘] on
    /// hardware keyboards.
    @objc public func moveLinesDown(_ sender: Any?) {
        run(.moveDown)
    }

    /// Inserts a copy of the selected lines below them and selects it.
    @objc public func duplicateLines(_ sender: Any?) {
        run(.duplicate)
    }

    /// Deletes the selected lines.
    @objc public func deleteLines(_ sender: Any?) {
        run(.delete)
    }

    /// Joins the selected lines, or the current line and the next one,
    /// with single spaces.
    @objc public func joinLines(_ sender: Any?) {
        run(.join)
    }

    /// Sorts the selected lines in ascending order, comparing numbers by
    /// value and ignoring case.
    @objc public func sortLinesAscending(_ sender: Any?) {
        run(.sortAscending)
    }

    /// Sorts the selected lines in descending order.
    @objc public func sortLinesDescending(_ sender: Any?) {
        run(.sortDescending)
    }

    private func run(_ command: EditorEngine.LineCommand) {
        guard isEditable, markedTextRange == nil,
              let edit = engine.lineEdit(command, in: string as NSString, selection: selectedRange) else { return }
        apply(edit)
        undoManager?.setActionName(command.actionName)
        scrollRangeToVisible(selectedRange)
    }

    /// Selects the next occurrence of the selected text after the
    /// selection, wrapping around, or the word at the insertion point. A
    /// text view on iOS and iPadOS has one selection, so unlike on macOS the
    /// selection moves rather than grows. Matching is case sensitive, and a
    /// selected word matches whole words only.
    @objc public func selectNextOccurrence(_ sender: Any?) {
        guard let next = CodeLineEditing.nextOccurrence(in: string as NSString, selections: [selectedRange]) else { return }
        selectedRange = next
        scrollRangeToVisible(next)
    }

    // MARK: Indentation

    /// How Tab, Shift Right, Shift Left and new lines indent:
    /// `CodeIndentation.automatic` (the default) follows the lines around
    /// the insertion point. With spaces, Tab inserts spaces up to the next
    /// indentation stop.
    public var indentation: CodeIndentation {
        get { engine.indentation }
        set { engine.indentation = newValue }
    }

    /// Pastes files and image data that ``filePasteAction`` takes; other
    /// contents paste as in any text view.
    public override func paste(_ sender: Any?) {
        if !pasteFiles(from: .general) { super.paste(sender) }
    }

    /// Offers Paste also for files and image data that ``filePasteAction``
    /// takes.
    public override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
        if action == #selector(paste(_:)), canPasteFiles(from: .general) { return true }
        return super.canPerformAction(action, withSender: sender)
    }

    /// The line commands for hardware keyboards.
    public override var keyCommands: [UIKeyCommand]? {
        let commands = [
            UIKeyCommand(title: "Toggle Comment", action: #selector(toggleComment(_:)), input: "/", modifierFlags: .command),
            UIKeyCommand(title: "Shift Right", action: #selector(indentLines(_:)), input: "]", modifierFlags: .command),
            UIKeyCommand(title: "Shift Left", action: #selector(outdentLines(_:)), input: "[", modifierFlags: .command),
            UIKeyCommand(title: "Shift Left", action: #selector(shiftTab(_:)), input: "\t", modifierFlags: .shift),
            UIKeyCommand(title: "Move Line Up", action: #selector(moveLinesUp(_:)), input: "[", modifierFlags: [.command, .alternate]),
            UIKeyCommand(title: "Move Line Down", action: #selector(moveLinesDown(_:)), input: "]", modifierFlags: [.command, .alternate]),
        ]
        var all = commands
        if fixProvider != nil {
            all.append(UIKeyCommand(title: "Show Fixes", action: #selector(showFixes(_:)), input: ".", modifierFlags: .command))
        }
        if completion.snippet != nil, !completion.isOpen {
            all.append(UIKeyCommand(input: UIKeyCommand.inputEscape, modifierFlags: [], action: #selector(endSnippet(_:))))
        }
        if completion.isOpen {
            all += [
                UIKeyCommand(input: UIKeyCommand.inputUpArrow, modifierFlags: [], action: #selector(selectPreviousCompletion(_:))),
                UIKeyCommand(input: UIKeyCommand.inputDownArrow, modifierFlags: [], action: #selector(selectNextCompletion(_:))),
                UIKeyCommand(input: UIKeyCommand.inputEscape, modifierFlags: [], action: #selector(closeCompletions(_:))),
            ]
        }
        for command in all { command.wantsPriorityOverSystemBehavior = true }
        return (super.keyCommands ?? []) + all
    }

    /// Shift-Tab: the previous tab stop of an inserted snippet, or outdent.
    @objc private func shiftTab(_ sender: Any?) {
        if completion.moveToTabStop(backward: true) { return }
        outdentLines(sender)
    }

    @objc private func endSnippet(_ sender: Any?) {
        _ = completion.endSnippet()
    }

    @objc private func selectPreviousCompletion(_ sender: Any?) {
        _ = completion.handle(.up)
    }

    @objc private func selectNextCompletion(_ sender: Any?) {
        _ = completion.handle(.down)
    }

    @objc private func closeCompletions(_ sender: Any?) {
        _ = completion.handle(.cancel)
    }

    /// Closes the completion list.
    public override func resignFirstResponder() -> Bool {
        completion.close()
        return super.resignFirstResponder()
    }

    /// Applies an edit through the keyboard path, so it's undoable and
    /// reaches the delegate, then selects its result.
    private func apply(_ edit: CodeBrackets.Edit) {
        if !edit.replacement.isEmpty {
            selectedRange = edit.range
            super.insertText(edit.replacement)
        } else if edit.range.length > 0 {
            selectedRange = edit.range
            super.deleteBackward()
        }
        selectedRange = edit.selection
    }

    /// Finds the bracket pair at the insertion point and redraws when it
    /// changes.
    func updateBracketMatch() {
        var match: CodeBrackets.Match?
        if highlightsMatchingBrackets, selectedRange.length == 0 {
            match = engine.matchingBrackets(at: selectedRange.location, in: string as NSString)
        }
        guard match != bracketMatch else { return }
        bracketMatch = match
        backgroundView.setNeedsDisplay()
    }

    /// Redraws the current line background and matching brackets when the
    /// selection moves.
    public override var selectedTextRange: UITextRange? {
        didSet {
            if highlightsCurrentLine { backgroundView.setNeedsDisplay() }
            // Selecting into a fold, as find does, opens it.
            let range = selectedRange
            if engine.foldedRanges.contains(where: { NSIntersectionRange($0, range).length > 0 || ($0.location < range.location && range.location < NSMaxRange($0)) }) {
                engine.unfold(intersecting: range)
            }
            updateBracketMatch()
            completion.selectionDidChange()
        }
    }

    // MARK: Layout

    /// Keeps the gutter and line backgrounds pinned to the visible area.
    public override func layoutSubviews() {
        super.layoutSubviews()
        let width = showsLineNumbers ? requiredGutterWidth() : 0
        if width != gutterWidth {
            gutterWidth = width
            textContainerInset = UIEdgeInsets(top: 8, left: width + 4, bottom: 8, right: 4)
        }
        let visible = bounds
        backgroundView.frame = visible
        gutterView.frame = CGRect(x: visible.minX, y: visible.minY, width: width, height: visible.height)
        gutterView.isHidden = !showsLineNumbers
        sendSubviewToBack(backgroundView)
        bringSubviewToFront(gutterView)
        if !wrapsLines, let manager = textLayoutManager {
            let usedWidth = manager.usageBoundsForTextContainer.maxX + textContainerInset.left + textContainerInset.right
            if contentSize.width < usedWidth {
                contentSize.width = usedWidth
            }
        }
        redraw()
    }

    private func requiredGutterWidth() -> CGFloat {
        let lines = max(lineCount, 1)
        let widest = firstLineNumber + lines - 1
        var digits = max(2, String(widest).count)
        if let lineNumberLabels {
            let longest = lineNumberLabels.prefix(lines).map(\.count).max() ?? 0
            digits = lineNumberLabels.count >= lines ? max(2, longest) : max(digits, longest)
        }
        let sample = String(repeating: "8", count: digits) as NSString
        return ceil(sample.size(withAttributes: [.font: gutterFont]).width + 20 + GutterView.foldColumnWidth)
    }

    var gutterFont: UIFont {
        .monospacedDigitSystemFont(ofSize: engine.fonts.regular.pointSize, weight: .regular)
    }

    // MARK: Viewport

    /// Starts collecting the fragments of a new viewport layout pass.
    public override func textViewportLayoutControllerWillLayout(_ textViewportLayoutController: NSTextViewportLayoutController) {
        super.textViewportLayoutControllerWillLayout(textViewportLayoutController)
        engine.viewportWillLayout()
    }

    /// Records each laid-out fragment for line numbers and line backgrounds.
    public override func textViewportLayoutController(
        _ textViewportLayoutController: NSTextViewportLayoutController,
        configureRenderingSurfaceFor textLayoutFragment: NSTextLayoutFragment
    ) {
        super.textViewportLayoutController(textViewportLayoutController, configureRenderingSurfaceFor: textLayoutFragment)
        engine.viewportConfigured(textLayoutFragment)
    }

    /// Publishes the viewport's fragments and highlights up to its end.
    public override func textViewportLayoutControllerDidLayout(_ textViewportLayoutController: NSTextViewportLayoutController) {
        super.textViewportLayoutControllerDidLayout(textViewportLayoutController)
        engine.viewportDidLayout(textViewportLayoutController)
    }

    // MARK: Drawing helpers

    /// The current line, when the selection is an insertion point.
    var currentLine: Int? {
        guard highlightsCurrentLine, selectedRange.length == 0 else { return nil }
        return lineIndex(containing: selectedRange.location)
    }

    /// The top of a fragment in the text view's content coordinates.
    func contentTop(of fragment: EditorEngine.ViewportFragment) -> CGFloat {
        textContainerInset.top + fragment.frame.minY
    }
}

/// Draws full-width backgrounds for the current and decorated lines, and
/// matching brackets, the page guide and invisible characters, behind the
/// text.
@available(iOS 27, *)
@MainActor
final class LineBackgroundView: UIView {
    weak var owner: CodeTextView?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        backgroundColor = .clear
        contentMode = .redraw
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("LineBackgroundView doesn't support decoding")
    }

    override func draw(_ rect: CGRect) {
        guard let owner else { return }
        let current = owner.currentLine
        for fragment in owner.viewportFragments {
            guard let color = owner.engine.background(
                forLine: fragment.line, decorations: owner.lineDecorations, currentLine: current
            ) else { continue }
            let top = owner.contentTop(of: fragment) - frame.minY
            let lineRect = CGRect(x: 0, y: top, width: bounds.width, height: fragment.frame.height)
            guard lineRect.intersects(rect) else { continue }
            color.setFill()
            UIRectFill(lineRect)
        }
        drawBracketMatch(owner: owner, in: rect)
        drawPageGuide(owner: owner, in: rect)
        drawInvisibleCharacters(owner: owner, in: rect)
        drawFoldPlaceholders(owner: owner, in: rect)
        drawDiagnostics(owner: owner, in: rect)
    }

    private func drawDiagnostics(owner: CodeTextView, in rect: CGRect) {
        let containerRect = rect.offsetBy(
            dx: frame.minX - owner.textContainerInset.left,
            dy: frame.minY - owner.textContainerInset.top
        )
        for (frame, severity) in owner.engine.diagnosticUnderlines(in: containerRect) {
            let points = EditorEngine.squiggle(under: frame).map { local($0, owner: owner) }
            let path = UIBezierPath()
            path.move(to: points[0])
            for point in points.dropFirst() { path.addLine(to: point) }
            path.lineWidth = 1
            EditorEngine.color(for: severity).setStroke()
            path.stroke()
        }
        guard owner.showsInlineDiagnostics else { return }
        let font = owner.engine.inlineDiagnosticFont
        for item in owner.engine.inlineDiagnostics() {
            let color = EditorEngine.color(for: item.diagnostic.severity)
            let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color.withAlphaComponent(0.9)]
            let message = (item.diagnostic.message.split(separator: "\n").first.map(String.init) ?? "") as NSString
            let size = message.size(withAttributes: attributes)
            let origin = local(item.origin, owner: owner)
            let box = CGRect(x: origin.x, y: origin.y + 1, width: size.width + 12, height: max(item.height - 2, size.height))
            guard box.intersects(rect) else { continue }
            color.withAlphaComponent(0.1).setFill()
            UIBezierPath(roundedRect: box, cornerRadius: 4).fill()
            message.draw(at: CGPoint(x: box.minX + 6, y: box.midY - size.height / 2), withAttributes: attributes)
        }
    }

    private func drawFoldPlaceholders(owner: CodeTextView, in rect: CGRect) {
        let colors = owner.engine.foldColors
        let attributes: [NSAttributedString.Key: Any] = [.font: owner.engine.fonts.regular, .foregroundColor: colors.text]
        for placeholder in owner.engine.foldPlaceholders() {
            let origin = local(placeholder.rect.origin, owner: owner)
            let box = CGRect(origin: origin, size: placeholder.rect.size)
            guard box.intersects(rect) else { continue }
            colors.fill.setFill()
            UIBezierPath(roundedRect: box, cornerRadius: 4).fill()
            let symbol = EditorEngine.foldPlaceholder as NSString
            let size = symbol.size(withAttributes: attributes)
            symbol.draw(at: CGPoint(x: box.midX - size.width / 2, y: box.midY - size.height / 2), withAttributes: attributes)
        }
    }

    /// Converts text container coordinates to this view's.
    private func local(_ point: CGPoint, owner: CodeTextView) -> CGPoint {
        CGPoint(
            x: point.x + owner.textContainerInset.left - frame.minX,
            y: point.y + owner.textContainerInset.top - frame.minY
        )
    }

    private func drawPageGuide(owner: CodeTextView, in rect: CGRect) {
        guard let column = owner.pageGuideColumn, column > 0 else { return }
        let x = local(CGPoint(x: owner.engine.pageGuideX(column: column), y: 0), owner: owner).x.rounded()
        guard x >= rect.minX, x <= rect.maxX else { return }
        owner.engine.pageGuideColor.setFill()
        UIRectFill(CGRect(x: x, y: rect.minY, width: 1, height: rect.height))
    }

    private func drawInvisibleCharacters(owner: CodeTextView, in rect: CGRect) {
        guard owner.showsInvisibleCharacters else { return }
        let containerRect = rect.offsetBy(
            dx: frame.minX - owner.textContainerInset.left,
            dy: frame.minY - owner.textContainerInset.top
        )
        let attributes = owner.engine.invisibleAttributes
        for mark in owner.engine.invisibleMarks(in: containerRect) {
            (mark.symbol as NSString).draw(at: local(mark.origin, owner: owner), withAttributes: attributes)
        }
    }

    private func drawBracketMatch(owner: CodeTextView, in rect: CGRect) {
        guard let match = owner.bracketMatch else { return }
        let inset = owner.textContainerInset
        let colors = owner.engine.bracketColors
        for range in [match.opening, match.closing] {
            for frame in owner.engine.segmentFrames(for: range) {
                let box = frame
                    .offsetBy(dx: inset.left - self.frame.minX, dy: inset.top - self.frame.minY)
                    .insetBy(dx: -0.5, dy: 0.5)
                guard box.intersects(rect) else { continue }
                let path = UIBezierPath(roundedRect: box, cornerRadius: 2)
                colors.fill.setFill()
                path.fill()
                colors.stroke.setStroke()
                path.lineWidth = 1
                path.stroke()
            }
        }
    }
}

/// Draws line numbers and diff bars at the leading edge of a code view.
@available(iOS 27, *)
@MainActor
final class GutterView: UIView {
    weak var owner: CodeTextView?
    private(set) var drawnLabels: [(number: Int, baseline: CGFloat)] = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = true
        contentMode = .redraw
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("GutterView doesn't support decoding")
    }

    override func draw(_ rect: CGRect) {
        guard let owner else { return }
        owner.theme.backgroundColor.setFill()
        UIRectFill(bounds)
        let font = owner.gutterFont
        let current = owner.currentLine
        var labels: [(number: Int, baseline: CGFloat)] = []
        var previousLine: Int?
        for fragment in owner.viewportFragments {
            guard fragment.line != previousLine else { continue }
            previousLine = fragment.line
            let top = owner.contentTop(of: fragment) - frame.minY
            let baseline = top + fragment.baseline
            let number = fragment.line + 1
            if let marker = owner.lineDecorations.diffMarkers[number] {
                CodeLineColors.marker(marker).setFill()
                UIRectFill(CGRect(x: 0, y: top, width: 3, height: fragment.frame.height))
            }
            if owner.lineDecorations.deletions.contains(number) {
                drawDeletion(at: top)
            }
            if number == owner.lineCount, owner.lineDecorations.deletions.contains(number + 1) {
                drawDeletion(at: top + fragment.frame.height)
            }
            let label = owner.lineNumberLabel(forLine: fragment.line) as NSString
            let attributes: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: owner.theme.foregroundColor.withAlphaComponent(fragment.line == current ? 0.85 : 0.45),
            ]
            let size = label.size(withAttributes: attributes)
            let point = CGPoint(x: bounds.width - size.width - 4 - Self.foldColumnWidth, y: baseline - font.ascender)
            if let diagnostic = owner.engine.diagnosticsByLine()[fragment.line] {
                EditorEngine.color(for: diagnostic.severity).setFill()
                let center = CGPoint(x: 9, y: baseline - font.xHeight / 2)
                UIBezierPath(ovalIn: CGRect(x: center.x - 3, y: center.y - 3, width: 6, height: 6)).fill()
            }
            if owner.allowsFolding, owner.engine.isFoldHeader(fragment.line) {
                drawDisclosure(folded: owner.engine.foldedRange(underHeader: fragment.line) != nil, baseline: baseline, font: font, owner: owner)
            }
            if CGRect(origin: point, size: size).intersects(rect) {
                label.draw(at: point, withAttributes: attributes)
            }
            labels.append((number, baseline))
        }
        drawnLabels = labels
    }

    /// The width of the fold disclosure column at the gutter's trailing edge.
    static let foldColumnWidth: CGFloat = 12

    /// Draws a wedge at the gutter's leading edge where lines were deleted.
    private func drawDeletion(at y: CGFloat) {
        let path = UIBezierPath()
        path.move(to: CGPoint(x: 0, y: y - 4))
        path.addLine(to: CGPoint(x: 6, y: y))
        path.addLine(to: CGPoint(x: 0, y: y + 4))
        path.close()
        CodeLineColors.marker(.removed).setFill()
        path.fill()
    }

    private func drawDisclosure(folded: Bool, baseline: CGFloat, font: UIFont, owner: CodeTextView) {
        let size: CGFloat = 7
        let center = CGPoint(x: bounds.width - Self.foldColumnWidth / 2 - 1, y: baseline - font.xHeight / 2)
        let path = UIBezierPath()
        if folded {
            path.move(to: CGPoint(x: center.x - size / 3, y: center.y - size / 2))
            path.addLine(to: CGPoint(x: center.x + size / 2, y: center.y))
            path.addLine(to: CGPoint(x: center.x - size / 3, y: center.y + size / 2))
        } else {
            path.move(to: CGPoint(x: center.x - size / 2, y: center.y - size / 3))
            path.addLine(to: CGPoint(x: center.x + size / 2, y: center.y - size / 3))
            path.addLine(to: CGPoint(x: center.x, y: center.y + size / 2))
        }
        path.close()
        owner.engine.foldColors.text.withAlphaComponent(folded ? 0.8 : 0.4).setFill()
        path.fill()
    }
}

/// Lets the fold tap recognizer begin only on fold controls, so other taps
/// reach the text view untouched.
@available(iOS 27, *)
@MainActor
final class FoldTapDelegate: NSObject, UIGestureRecognizerDelegate {
    weak var owner: CodeTextView?

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard let owner else { return false }
        return owner.foldTapTarget(at: gestureRecognizer.location(in: owner), perform: false)
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
    ) -> Bool {
        false
    }
}

/// A code editor view for UIKit: a ``CodeTextView`` that fills its bounds.
///
/// It mirrors the macOS `CodeEditorView`, so SwiftUI and shared code use one
/// API on both platforms.
@available(iOS 27, *)
@MainActor
public final class CodeEditorView: UIView {
    /// The text view.
    public let textView: CodeTextView

    /// Whether the line number gutter is shown. Defaults to `true`.
    public var showsLineNumbers: Bool {
        get { textView.showsLineNumbers }
        set { textView.showsLineNumbers = newValue }
    }

    /// The number shown for the first line.
    public var firstLineNumber: Int {
        get { textView.firstLineNumber }
        set { textView.firstLineNumber = newValue }
    }

    /// Labels to show in the gutter instead of line numbers, or `nil` for
    /// numbers; see ``CodeTextView/lineNumberLabels``.
    public var lineNumberLabels: [String]? {
        get { textView.lineNumberLabels }
        set { textView.lineNumberLabels = newValue }
    }

    /// Whether long lines wrap. Without wrapping, the editor scrolls
    /// horizontally. Defaults to `true`.
    public var wrapsLines: Bool {
        get { textView.wrapsLines }
        set { textView.wrapsLines = newValue }
    }

    /// Whether the editor is as tall as its text and doesn't scroll
    /// vertically, for an editor inside another scroll view. Defaults to
    /// `false`.
    public var sizesToFitContent = false {
        didSet {
            guard sizesToFitContent != oldValue else { return }
            textView.isScrollEnabled = !sizesToFitContent
            invalidateIntrinsicContentSize()
        }
    }

    /// The height of the text for ``sizesToFitContent``.
    public override var intrinsicContentSize: CGSize {
        guard sizesToFitContent else { return super.intrinsicContentSize }
        return CGSize(width: UIView.noIntrinsicMetric, height: contentHeight(forWidth: bounds.width))
    }

    /// The height of the whole text at a width, including insets.
    public func contentHeight(forWidth width: CGFloat) -> CGFloat {
        ceil(textView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height)
    }

    /// Creates an editor with an empty text view.
    public override init(frame: CGRect) {
        textView = CodeTextView(frame: CGRect(origin: .zero, size: frame.size), textContainer: nil)
        super.init(frame: frame)
        textView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(textView)
    }

    /// Not supported; create editors in code.
    @available(*, unavailable)
    public required init?(coder: NSCoder) {
        fatalError("CodeEditorView doesn't support decoding")
    }
}
#endif
