#if os(macOS)
public import AppKit
public import UniformTypeIdentifiers
public import SwiftHighlight
public import SwiftHighlightApple
import SwiftUI

/// A TextKit 2 text view that highlights code while it is edited.
///
/// `CodeTextView` keeps an `IncrementalHighlighter` in sync with every
/// text change and re-highlights only the lines whose parser state changed.
/// Work runs on the main actor in short time slices, so typing stays
/// responsive; lines up to the end of the visible area are highlighted first.
///
/// Colors, backgrounds and underlines are applied as rendering attributes of
/// the text layout manager. They don't change the text storage, so they don't
/// trigger layout, don't enter the undo stack, and aren't copied with the
/// text. Bold and italic need a font change in the text storage; the view
/// applies them only when the theme uses them, and never while text is being
/// composed with an input method.
///
/// - Important: Don't read `layoutManager`: on a TextKit 2 text view it
///   switches the view to TextKit 1 for compatibility, which turns off the
///   rendering attributes and viewport hooks the editor relies on. Use
///   `textLayoutManager` instead.
///
/// On macOS, `CodeTextView` is an `NSTextView`; on iOS and iPadOS it's a
/// `UITextView` with the same highlighting API. Most apps use
/// ``CodeEditorView``, which adds scrolling and a line number gutter, or the
/// SwiftUI ``CodeEditor``.
///
/// ```swift
/// let textView = CodeTextView(frame: .zero, textContainer: nil)
/// textView.language = "swift"
/// textView.theme = .github
/// textView.string = source
/// ```
@available(macOS 27, *)
@MainActor
public final class CodeTextView: NSTextView {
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
        didSet { setNeedsDisplay(visibleRect) }
    }

    /// Whether pressing Return copies the current line's leading whitespace,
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
        didSet { if showsInvisibleCharacters != oldValue { setNeedsDisplay(visibleRect) } }
    }

    /// The column of a vertical page guide, such as 80, or `nil` for none.
    /// Positioned by the width of `0`, so it lines up with monospaced fonts.
    /// Defaults to `nil`.
    public var pageGuideColumn: Int? {
        didSet { if pageGuideColumn != oldValue { setNeedsDisplay(visibleRect) } }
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
    /// Insertion points typed into together, besides the selection's.
    /// NSTextView keeps only one empty selection, so after typing into
    /// several selections the other carets live here until the selection
    /// changes.
    private var extraCarets: [NSRange] = []
    /// Set while ``applyToSelections(_:)`` moves the selection, so the
    /// extra carets survive it.
    private var isPlacingCarets = false

    /// Lines longer than this, in UTF-16 code units, stay plain. Defaults to
    /// 20,000.
    public var maximumHighlightedLineLength: Int {
        get { engine.maximumLineLength }
        set {
            engine.maximumLineLength = newValue
            engine.reset()
        }
    }

    // MARK: Completion and hover

    /// Supplies completion candidates. The list opens when a character of
    /// ``completionTriggerCharacters`` is typed, after two word characters,
    /// or on Escape (`complete:`); typing filters it, ↑ and ↓ select, Return
    /// or Tab insert, Escape closes. `nil` turns completion off.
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
        completion.insertSnippet(snippet, replacing: selectedRange())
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
    ///   the text, the view isn't editable or the delegate refused the
    ///   change. Then text, selection and undo history stay as they were.
    @discardableResult
    public func replaceText(in range: NSRange, with replacement: String, actionName: String? = nil) -> Bool {
        let length = (string as NSString).length
        guard isEditable, range.location != NSNotFound, NSMaxRange(range) <= length else { return false }
        let selection = NSRange(location: range.location, length: (replacement as NSString).length)
        guard range.length > 0 || !replacement.isEmpty else { return false }
        // A change of its own, not part of the typing before or after it.
        // NSTextView asks shouldChangeText and registers the undo action
        // itself; asking first would register a second, broken one.
        breakUndoCoalescing()
        let version = engine.textVersion
        super.insertText(replacement, replacementRange: range)
        guard engine.textVersion != version else { return false }
        setSelectedRange(selection)
        breakUndoCoalescing()
        if let actionName { undoManager?.setActionName(actionName) }
        scrollRangeToVisible(selection)
        return true
    }

    /// Characters that open the completion list when typed, such as `.`.
    public var completionTriggerCharacters: Set<Character> {
        get { completion.triggerCharacters }
        set { completion.triggerCharacters = newValue }
    }

    /// Supplies hover information, shown in a popover when the pointer
    /// rests over text. `nil` turns hover off.
    public var hoverProvider: CodeHoverProvider? {
        didSet { if hoverProvider == nil { closeHover() } }
    }

    /// Goes to the definition of the item at an offset: Command-click calls
    /// it with the clicked character, and ``goToDefinition(_:)`` with the
    /// insertion point. `nil` leaves Command-click to the text view.
    public var definitionAction: CodeDefinitionAction?

    /// Supplies fixes for diagnostics: ⌘. (``showFixes(_:)``) and the
    /// context menu over a diagnostic show them in a menu, and choosing one
    /// applies it (``applyFix(_:)``). `nil` turns fixes off.
    public var fixProvider: CodeFixProvider?

    /// Takes files dragged onto the view whose type conforms to one of
    /// ``fileDropTypes``: the insertion point moves to where they were
    /// dropped and the action gets the files and that UTF-16 offset. Other
    /// drags, such as text, work as before. `nil` leaves every drop to the
    /// text view.
    public var fileDropAction: CodeFileDropAction? {
        didSet { if (fileDropAction == nil) != (oldValue == nil) { updateDragTypeRegistration() } }
    }

    /// The types of files ``fileDropAction`` takes, such as `.image`.
    public var fileDropTypes: [UTType] = [.image]

    /// Takes files and image data pasted into the view whose type conforms
    /// to one of ``filePasteTypes``, such as a screenshot or files copied in
    /// the Finder: the action gets them as files, with the selected range. A
    /// pasteboard that also has plain text pastes that text, except for
    /// copied files. `nil` leaves every paste to the text view.
    public var filePasteAction: CodeFilePasteAction?

    /// The types of contents ``filePasteAction`` takes, such as `.image`.
    /// When the same content was copied in several types, the first of these
    /// types is pasted.
    public var filePasteTypes: [UTType] = [.image]

    /// Whether misspelled words are underlined as you type, the same as
    /// Edit > Spelling and Grammar > Check Spelling While Typing. Only prose
    /// is marked: text outside tokens and text whose scopes are all in
    /// ``spellCheckedScopes``, so keywords, names, strings and math stay
    /// unmarked. The language follows the system's spelling settings. Off by
    /// default.
    public var checksSpelling: Bool {
        get { isContinuousSpellCheckingEnabled }
        set { isContinuousSpellCheckingEnabled = newValue }
    }

    /// Scopes whose text ``checksSpelling`` checks, besides text outside any
    /// token: headings, strong and emphasized text, quotes, list markers and
    /// comments by default.
    public var spellCheckedScopes: Set<String> = CodeTextView.defaultSpellCheckedScopes

    /// The default of ``spellCheckedScopes``.
    public static let defaultSpellCheckedScopes: Set<String> = ["section", "strong", "emphasis", "quote", "bullet", "comment"]

    private lazy var completion = CodeCompletionController(textView: self)
    /// The completion list, for tests.
    var completionController: CodeCompletionController { completion }
    private var hoverTask: Task<Void, Never>?
    private var hoverPopover: NSPopover?
    private var hoverTrackingArea: NSTrackingArea?

    // MARK: State

    let engine: EditorEngine
    /// Called after each viewport layout, for the line number gutter.
    var onViewportLayout: (() -> Void)?

    /// Called when the caret would leave the text: Up on the first visual
    /// line, Down on the last, Escape and Command-Return. Returning true
    /// consumes the key. Completion lists and marked text keep their keys.
    public var boundaryHandler: (@MainActor (CodeEditorBoundary) -> Bool)?

    /// Called after each change of the laid-out text, for an editor that
    /// sizes itself to its text.
    var onTextChange: (() -> Void)?

    /// Called when an input method's composition ends, committed or
    /// cancelled, even when the text didn't change.
    var onCompositionEnd: (() -> Void)?

    var document: IncrementalHighlighter? { engine.document }
    var viewportFragments: [EditorEngine.ViewportFragment] { engine.viewportFragments }
    var viewportEndOffset: Int { engine.viewportEndOffset }
    var lineCount: Int { engine.lineCount }
    func lineIndex(containing offset: Int) -> Int { engine.lineIndex(containing: offset) }
    func highlightNow() { engine.highlightNow() }

    // MARK: Initialization

    /// Creates a code view.
    ///
    /// When `container` belongs to a TextKit 2 stack with an
    /// `NSTextContentStorage`, the view uses it; otherwise it creates its own
    /// TextKit 2 stack. Pass `nil` for a new stack.
    public override init(frame frameRect: NSRect, textContainer container: NSTextContainer?) {
        let stack = TextKitStack(container: container, width: frameRect.width)
        engine = EditorEngine(contentStorage: stack.storage, layoutManager: stack.layoutManager)
        super.init(frame: frameRect, textContainer: stack.container)
        configure()
    }

    /// Not supported; create code views in code.
    @available(*, unavailable)
    public required init?(coder: NSCoder) {
        fatalError("CodeTextView doesn't support decoding")
    }

    private func configure() {
        isRichText = false
        importsGraphics = false
        allowsUndo = true
        usesFindBar = true
        isIncrementalSearchingEnabled = true
        usesRuler = false
        isAutomaticQuoteSubstitutionEnabled = false
        isAutomaticDashSubstitutionEnabled = false
        isAutomaticTextReplacementEnabled = false
        isAutomaticSpellingCorrectionEnabled = false
        isContinuousSpellCheckingEnabled = false
        isGrammarCheckingEnabled = false
        smartInsertDeleteEnabled = false
        textContainerInset = NSSize(width: 4, height: 4)
        isVerticallyResizable = true
        isHorizontallyResizable = false
        autoresizingMask = [.width]
        maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        // Weak: background work can outlive the view.
        engine.currentText = { [weak self] in self?.string }
        engine.isComposing = { [weak self] in self?.hasMarkedText() ?? false }
        engine.onRedraw = { [weak self] in self?.redraw() }
        applyTheme()
    }

    private func applyTheme() {
        backgroundColor = theme.backgroundColor
        drawsBackground = true
        insertionPointColor = theme.foregroundColor
        // The engine writes the base font to the storage only when it
        // changes; setting `font` or `textColor` here would rewrite the whole
        // document and undo bold and italic runs.
        typingAttributes = engine.apply(theme: theme)
        // The gutter's width follows the font, also without new layout.
        onViewportLayout?()
    }

    private func redraw() {
        setNeedsDisplay(visibleRect)
        onViewportLayout?()
    }

    // MARK: Editing

    /// Highlights the edited line before the next display, then continues in
    /// the background.
    public override func didChangeText() {
        super.didChangeText()
        onTextChange?()
        engine.textDidChange()
        updateBracketMatch()
        completion.textDidChange()
        closeHover()
    }

    /// Ends the composition, then tells ``CodeEditor`` about it.
    public override func unmarkText() {
        super.unmarkText()
        onCompositionEnd?()
    }

    /// Updates the composition; an empty one has ended.
    public override func setMarkedText(_ string: Any, selectedRange: NSRange, replacementRange: NSRange) {
        super.setMarkedText(string, selectedRange: selectedRange, replacementRange: replacementRange)
        if !hasMarkedText() { onCompositionEnd?() }
    }

    /// Inserts a line break, indenting it when ``autoIndents`` is on.
    public override func insertNewline(_ sender: Any?) {
        if completion.handle(.accept) { return }
        guard autoIndents, selectedRanges.count == 1, !hasMarkedText() else {
            super.insertNewline(sender)
            return
        }
        let text = string as NSString
        let selection = selectedRange()
        let indentation = CodeBrackets.indentation(in: text, at: selection.location)
        apply(CodeBrackets.newline(
            in: text,
            selection: selection,
            indentation: indentation,
            unit: engine.indentationUnit(in: text, near: selection.location),
            exclusions: engine.bracketExclusions(around: selection.location, radius: 2_000)
        ))
    }

    /// Inserts typed text, closing brackets and quotes when
    /// ``closesBrackets`` is on.
    public override func insertText(_ insertString: Any, replacementRange: NSRange) {
        let typed = (insertString as? String) ?? (insertString as? NSAttributedString)?.string
        if let typed, replacementRange.location == NSNotFound, !hasMarkedText(), editingRanges.count > 1 {
            applyToSelections(CodeLineEditing.replace(editingRanges, in: string as NSString, with: typed))
            return
        }
        defer { if let typed, replacementRange.location == NSNotFound { completion.didType(typed) } }
        guard closesBrackets, let typed, replacementRange.location == NSNotFound,
              !hasMarkedText(), selectedRanges.count == 1 else {
            super.insertText(insertString, replacementRange: replacementRange)
            return
        }
        let selection = selectedRange()
        guard let edit = CodeBrackets.typing(
            typed,
            in: string as NSString,
            selection: selection,
            exclusions: engine.bracketExclusions(around: selection.location, radius: 2_000)
        ) else {
            super.insertText(insertString, replacementRange: replacementRange)
            return
        }
        apply(edit)
    }

    /// Deletes backward, removing both characters of an empty pair when
    /// ``closesBrackets`` is on.
    public override func deleteBackward(_ sender: Any?) {
        if editingRanges.count > 1, !hasMarkedText() {
            if let edit = CodeLineEditing.deleteBackward(editingRanges, in: string as NSString) {
                applyToSelections(edit)
            }
            return
        }
        let selection = selectedRange()
        guard closesBrackets, selectedRanges.count == 1, !hasMarkedText(),
              let edit = CodeBrackets.deletingBackward(
                  in: string as NSString,
                  selection: selection,
                  exclusions: engine.bracketExclusions(around: selection.location, radius: 2_000)
              ) else {
            super.deleteBackward(sender)
            return
        }
        apply(edit)
    }

    // MARK: Line commands

    /// Comments out the selected lines, or uncomments them when they all
    /// are, using the language's comment syntax. Bound to ⌘/; beeps for
    /// languages without comments.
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

    /// Swaps the selected lines with the line above. Bound to ⌥⌘[.
    @objc public func moveLinesUp(_ sender: Any?) {
        run(.moveUp)
    }

    /// Swaps the selected lines with the line below. Bound to ⌥⌘].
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
        guard isEditable, selectedRanges.count == 1, !hasMarkedText(),
              let edit = engine.lineEdit(command, in: string as NSString, selection: selectedRange()) else {
            NSSound.beep()
            return
        }
        apply(edit)
        undoManager?.setActionName(command.actionName)
        scrollRangeToVisible(selectedRange())
    }

    // MARK: Occurrences

    /// Adds the next occurrence of the selected text to the selection, or
    /// selects the word at the insertion point. Typing then changes every
    /// selection at once. Matching is case sensitive, and a selected word
    /// matches whole words only.
    @objc public func selectNextOccurrence(_ sender: Any?) {
        let ranges = editingRanges
        guard let next = CodeLineEditing.nextOccurrence(in: string as NSString, selections: ranges) else {
            NSSound.beep()
            return
        }
        let selections = ranges.count == 1 && ranges[0].length == 0 ? [next] : ranges + [next]
        setSelectedRanges(selections.map { NSValue(range: $0) }, affinity: .downstream, stillSelecting: false)
        scrollRangeToVisible(next)
    }

    /// Selects every occurrence of the selected text, or of the word at the
    /// insertion point, so typing changes them all.
    @objc public func selectAllOccurrences(_ sender: Any?) {
        let text = string as NSString
        var selection = selectedRange()
        if selection.length == 0, let word = CodeLineEditing.wordRange(at: selection.location, in: text) {
            selection = word
        }
        let all = CodeLineEditing.allOccurrences(in: text, of: selection)
        guard !all.isEmpty else {
            NSSound.beep()
            return
        }
        setSelectedRanges(all.map { NSValue(range: $0) }, affinity: .downstream, stillSelecting: false)
    }

    /// Applies an edit to several selections as one undoable change.
    private func applyToSelections(_ edit: CodeLineEditing.MultiEdit?) {
        guard let edit else { return }
        if edit.range.length > 0 || !edit.replacement.isEmpty {
            super.insertText(edit.replacement, replacementRange: edit.range)
        }
        let selections = edit.selections.sorted { $0.location < $1.location }
        isPlacingCarets = true
        defer { isPlacingCarets = false }
        if selections.count > 1, selections.allSatisfy({ $0.length == 0 }), let last = selections.last {
            // NSTextView merges several empty selections into one.
            setSelectedRanges([NSValue(range: last)], affinity: .downstream, stillSelecting: false)
            extraCarets = Array(selections.dropLast())
        } else {
            setSelectedRanges(selections.map { NSValue(range: $0) }, affinity: .downstream, stillSelecting: false)
            extraCarets = []
        }
        setNeedsDisplay(visibleRect)
    }

    /// The ranges typing and deleting change: the selections and any extra
    /// carets, in text order.
    private var editingRanges: [NSRange] {
        (extraCarets + selectedRanges.map(\.rangeValue)).sorted { $0.location < $1.location }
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

    /// Enables the line commands in menus when they apply.
    public override func validateUserInterfaceItem(_ item: any NSValidatedUserInterfaceItem) -> Bool {
        switch item.action {
        case #selector(toggleComment(_:)):
            return isEditable && engine.commentStyle != nil
        case #selector(indentLines(_:)), #selector(outdentLines(_:)), #selector(moveLinesUp(_:)),
             #selector(moveLinesDown(_:)), #selector(duplicateLines(_:)), #selector(deleteLines(_:)),
             #selector(joinLines(_:)), #selector(sortLinesAscending(_:)), #selector(sortLinesDescending(_:)):
            return isEditable
        case #selector(fold(_:)):
            return allowsFolding
        case #selector(unfoldAll(_:)):
            return !engine.foldedRanges.isEmpty
        case #selector(goToDefinition(_:)):
            return definitionAction != nil
        case #selector(showFixes(_:)):
            return fixProvider != nil && isEditable
        case #selector(paste(_:)):
            return filePasteContent(in: .general) != nil || super.validateUserInterfaceItem(item)
        default:
            return super.validateUserInterfaceItem(item)
        }
    }

    /// Handles ⌘/, ⌘], ⌘[, ⌥⌘[, ⌥⌘] and, with a ``fixProvider``, ⌘. when no
    /// menu item does.
    public override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if window?.firstResponder === self, modifiers == [.command, .option] {
            switch event.charactersIgnoringModifiers {
            case "[": moveLinesUp(nil)
            case "]": moveLinesDown(nil)
            default: return super.performKeyEquivalent(with: event)
            }
            return true
        }
        guard window?.firstResponder === self, modifiers == .command else {
            return super.performKeyEquivalent(with: event)
        }
        switch event.charactersIgnoringModifiers {
        case "\r" where boundaryHandler != nil && !hasMarkedText():
            if boundaryHandler?(.commandReturn) == true { return true }
            return super.performKeyEquivalent(with: event)
        case "/": toggleComment(nil)
        case "]": indentLines(nil)
        case "[": outdentLines(nil)
        case "." where fixProvider != nil: showFixes(nil)
        default: return super.performKeyEquivalent(with: event)
        }
        return true
    }

    /// Inserts the selected completion, selects the next tab stop of an
    /// inserted snippet, indents the lines of a selection that spans lines,
    /// or inserts a tab, or spaces up to the next stop when the
    /// ``indentation`` uses spaces.
    public override func insertTab(_ sender: Any?) {
        if completion.handle(.accept) { return }
        if completion.moveToTabStop(backward: false) { return }
        let selection = selectedRange()
        if selection.length > 0, (string as NSString).substring(with: selection).contains("\n") {
            indentLines(sender)
        } else if selectedRanges.count == 1, !hasMarkedText() {
            let text = string as NSString
            let unit = engine.indentationUnit(in: text, near: selection.location)
            insertText(CodeLineEditing.tabInsertion(in: text, at: selection.location, unit: unit), replacementRange: NSRange(location: NSNotFound, length: 0))
        } else {
            super.insertTab(sender)
        }
    }

    /// Selects the previous tab stop of an inserted snippet, or outdents the
    /// selected lines.
    public override func insertBacktab(_ sender: Any?) {
        if completion.moveToTabStop(backward: true) { return }
        outdentLines(sender)
    }

    /// Selects the previous completion while the list is open.
    /// On the first visual line, offers the ``boundaryHandler`` the
    /// ``CodeEditorBoundary/top(column:)`` boundary first.
    public override func moveUp(_ sender: Any?) {
        if completion.handle(.up) { return }
        if let boundary = caretBoundary(.top), boundaryHandler?(boundary) == true { return }
        super.moveUp(sender)
    }

    /// Selects the next completion while the list is open. On the last
    /// visual line, offers the ``boundaryHandler`` the
    /// ``CodeEditorBoundary/bottom(column:)`` boundary first.
    public override func moveDown(_ sender: Any?) {
        if completion.handle(.down) { return }
        if let boundary = caretBoundary(.bottom), boundaryHandler?(boundary) == true { return }
        super.moveDown(sender)
    }

    /// Escape: closes the completion list, or offers the ``boundaryHandler``
    /// ``CodeEditorBoundary/escape``; otherwise the system's behavior
    /// (word completion).
    public override func cancelOperation(_ sender: Any?) {
        if completion.isOpen {
            completion.close()
            return
        }
        if boundaryHandler != nil, !hasMarkedText(), boundaryHandler?(.escape) == true { return }
        super.cancelOperation(sender)
    }

    /// In an editor that sizes itself to its text, also scrolls the
    /// enclosing scroll view to the range.
    public override func scrollRangeToVisible(_ range: NSRange) {
        super.scrollRangeToVisible(range)
        guard let editor = enclosingScrollView as? CodeEditorView, editor.sizesToFitContent,
              let outer = editor.superview, let layout = textLayoutManager,
              let content = layout.textContentManager,
              let start = content.location(content.documentRange.location, offsetBy: range.location),
              let end = content.location(start, offsetBy: range.length),
              let textRange = NSTextRange(location: start, end: end) else { return }
        var rect = NSRect.null
        layout.enumerateTextSegments(in: textRange, type: .selection, options: []) { _, frame, _, _ in
            rect = rect.union(frame)
            return true
        }
        guard !rect.isNull else { return }
        rect.origin.x += textContainerOrigin.x
        rect.origin.y += textContainerOrigin.y
        rect = rect.insetBy(dx: 0, dy: -textContainerInset.height * 2)
        outer.scrollToVisible(outer.convert(rect, from: self))
    }

    private enum Edge { case top, bottom }

    /// The boundary for a caret on the first (top) or last (bottom) visual
    /// line, or nil for a selection, marked text, or a caret elsewhere.
    private func caretBoundary(_ edge: Edge) -> CodeEditorBoundary? {
        guard boundaryHandler != nil, !hasMarkedText(), selectedRanges.count == 1 else { return nil }
        let selection = selectedRange()
        guard selection.length == 0 else { return nil }
        let text = string as NSString
        let caret = selection.location
        let column = caret - text.lineRange(for: NSRange(location: caret, length: 0)).location
        let boundary: CodeEditorBoundary = edge == .top ? .top(column: column) : .bottom(column: column)
        // An empty text, or the empty line after a final line break.
        if text.length == 0 { return boundary }
        if caret == text.length, text.character(at: text.length - 1) == 0x0A {
            return edge == .bottom ? boundary : nil
        }
        guard let layout = textLayoutManager, let content = layout.textContentManager,
              let location = content.location(content.documentRange.location, offsetBy: caret) else { return nil }
        layout.ensureLayout(for: NSTextRange(location: location))
        guard let fragment = layout.textLayoutFragment(for: location) else { return nil }
        let start = content.offset(from: content.documentRange.location, to: fragment.rangeInElement.location)
        let end = content.offset(from: content.documentRange.location, to: fragment.rangeInElement.endLocation)
        let lines = fragment.textLineFragments
        guard !lines.isEmpty else { return boundary }
        let offset = caret - start
        let index = lines.lastIndex { $0.characterRange.location <= offset } ?? 0
        switch edge {
        case .top:
            return start == 0 && index == 0 ? boundary : nil
        case .bottom:
            // The last paragraph ends at the end of the text, or before a
            // final line break that has no line of its own yet.
            let lastParagraph = end >= text.length && text.character(at: text.length - 1) != 0x0A
            return lastParagraph && index == lines.count - 1 ? boundary : nil
        }
    }

    /// Opens the completion list when a ``completionProvider`` is set
    /// (Escape or Option-Escape); otherwise shows the system's word
    /// completions.
    public override func complete(_ sender: Any?) {
        guard completionProvider != nil else {
            super.complete(sender)
            return
        }
        if completion.isOpen {
            completion.close()
        } else if !completion.endSnippet() {
            completion.invoke()
        }
    }

    /// Closes the completion list and the hover popover.
    public override func resignFirstResponder() -> Bool {
        completion.close()
        closeHover()
        return super.resignFirstResponder()
    }

    // MARK: Hover

    /// Tracks the pointer for ``hoverProvider``.
    public override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverTrackingArea { removeTrackingArea(hoverTrackingArea) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect], owner: self)
        addTrackingArea(area)
        hoverTrackingArea = area
    }

    /// Asks the ``hoverProvider`` once the pointer rests over text.
    public override func mouseMoved(with event: NSEvent) {
        super.mouseMoved(with: event)
        guard let hoverProvider else { return }
        let point = convert(event.locationInWindow, from: nil)
        hoverTask?.cancel()
        hoverTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(600))
            guard let self, !Task.isCancelled else { return }
            let index = self.characterIndexForInsertion(at: point)
            let length = (self.string as NSString).length
            guard index < length else { return }
            let glyph = self.characterRect(at: index)
            guard glyph.insetBy(dx: -2, dy: -2).contains(point) else { return }
            guard let hover = await hoverProvider(self.string, index), !Task.isCancelled else { return }
            self.showHover(hover, at: glyph)
        }
    }

    /// Closes the hover popover when the pointer leaves the view.
    public override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        closeHover()
    }

    func characterRect(at index: Int) -> NSRect {
        var actual = NSRange()
        let screen = firstRect(forCharacterRange: NSRange(location: index, length: 1), actualRange: &actual)
        guard let window else { return .zero }
        return convert(window.convertFromScreen(screen), from: nil)
    }

    private func showHover(_ hover: CodeHover, at rect: NSRect) {
        closeHover()
        let text = (try? AttributedString(markdown: hover.markdown, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(hover.markdown)
        let content = NSHostingController(rootView: ScrollView {
            Text(text).textSelection(.enabled).padding(10).frame(maxWidth: 480, alignment: .leading)
        }.frame(maxWidth: 480, maxHeight: 320).fixedSize(horizontal: false, vertical: true))
        let popover = NSPopover()
        popover.contentViewController = content
        popover.behavior = .transient
        popover.animates = false
        popover.show(relativeTo: rect, of: self, preferredEdge: .maxY)
        hoverPopover = popover
    }

    private func closeHover() {
        hoverTask?.cancel()
        hoverTask = nil
        hoverPopover?.close()
        hoverPopover = nil
    }

    /// Applies an edit as one undoable change and selects its result.
    private func apply(_ edit: CodeBrackets.Edit) {
        if edit.range.length > 0 || !edit.replacement.isEmpty {
            super.insertText(edit.replacement, replacementRange: edit.range)
        }
        setSelectedRange(edit.selection)
    }

    /// Finds the bracket pair at the insertion point and redraws when it
    /// changes.
    private func updateBracketMatch() {
        var match: CodeBrackets.Match?
        if highlightsMatchingBrackets, selectedRanges.count == 1, selectedRange().length == 0 {
            match = engine.matchingBrackets(at: selectedRange().location, in: string as NSString)
        }
        guard match != bracketMatch else { return }
        bracketMatch = match
        setNeedsDisplay(visibleRect)
    }

    /// Redraws the current line background when the selection moves.
    public override func setSelectedRanges(
        _ ranges: [NSValue],
        affinity: NSSelectionAffinity,
        stillSelecting: Bool
    ) {
        super.setSelectedRanges(ranges, affinity: affinity, stillSelecting: stillSelecting)
        if !isPlacingCarets, !extraCarets.isEmpty {
            extraCarets = []
            setNeedsDisplay(visibleRect)
        }
        if !stillSelecting { completion.selectionDidChange() }
        if highlightsCurrentLine { setNeedsDisplay(visibleRect) }
        // Selecting into a fold, as find or Go to Line do, opens it.
        if !stillSelecting, !engine.foldedRanges.isEmpty {
            for value in ranges {
                let range = value.rangeValue
                if engine.foldedRanges.contains(where: { NSIntersectionRange($0, range).length > 0 || ($0.location < range.location && range.location < NSMaxRange($0)) }) {
                    engine.unfold(intersecting: range)
                }
            }
        }
        updateBracketMatch()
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

    // MARK: Drawing

    /// Draws the carets typed into together besides the selection's.
    private func drawExtraCarets(in rect: NSRect) {
        guard !extraCarets.isEmpty, let window else { return }
        insertionPointColor.setFill()
        for caret in extraCarets {
            let onScreen = firstRect(forCharacterRange: NSRange(location: caret.location, length: 0), actualRange: nil)
            guard onScreen.height > 0 else { continue }
            let local = convert(window.convertFromScreen(onScreen), from: nil)
            let caretRect = NSRect(x: local.minX, y: local.minY, width: 1, height: local.height)
            if caretRect.intersects(rect) { caretRect.fill() }
        }
    }

    /// Draws the background, current line, decorated lines, matching
    /// brackets, page guide and invisible characters behind the text.
    public override func drawBackground(in rect: NSRect) {
        super.drawBackground(in: rect)
        let origin = textContainerOrigin
        let current = highlightsCurrentLine && selectedRange().length == 0
            ? lineIndex(containing: selectedRange().location) : nil
        for fragment in viewportFragments {
            guard let color = engine.background(
                forLine: fragment.line, decorations: lineDecorations, currentLine: current
            ) else { continue }
            let lineRect = NSRect(
                x: bounds.minX,
                y: origin.y + fragment.frame.minY,
                width: bounds.width,
                height: fragment.frame.height
            )
            guard lineRect.intersects(rect) else { continue }
            color.setFill()
            lineRect.fill()
        }
        drawBracketMatch(in: rect)
        drawExtraCarets(in: rect)
        drawPageGuide(in: rect)
        drawInvisibleCharacters(in: rect)
        drawFoldPlaceholders(in: rect)
        drawDiagnostics(in: rect)
    }

    private func drawDiagnostics(in rect: NSRect) {
        let origin = textContainerOrigin
        for (frame, severity) in engine.diagnosticUnderlines(in: rect.offsetBy(dx: -origin.x, dy: -origin.y)) {
            let points = EditorEngine.squiggle(under: frame.offsetBy(dx: origin.x, dy: origin.y))
            let path = NSBezierPath()
            path.move(to: points[0])
            for point in points.dropFirst() { path.line(to: point) }
            path.lineWidth = 1
            EditorEngine.color(for: severity).setStroke()
            path.stroke()
        }
        guard showsInlineDiagnostics else { return }
        let font = engine.inlineDiagnosticFont
        for item in engine.inlineDiagnostics() {
            let color = EditorEngine.color(for: item.diagnostic.severity)
            let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color.withAlphaComponent(0.9)]
            let message = (item.diagnostic.message.split(separator: "\n").first.map(String.init) ?? "") as NSString
            let size = message.size(withAttributes: attributes)
            let box = NSRect(
                x: item.origin.x + origin.x, y: item.origin.y + origin.y + 1,
                width: size.width + 12, height: max(item.height - 2, size.height)
            )
            guard box.intersects(rect) else { continue }
            color.withAlphaComponent(0.1).setFill()
            NSBezierPath(roundedRect: box, xRadius: 4, yRadius: 4).fill()
            message.draw(at: NSPoint(x: box.minX + 6, y: box.midY - size.height / 2), withAttributes: attributes)
        }
    }

    private func drawFoldPlaceholders(in rect: NSRect) {
        let origin = textContainerOrigin
        let colors = engine.foldColors
        let attributes: [NSAttributedString.Key: Any] = [.font: engine.fonts.regular, .foregroundColor: colors.text]
        for placeholder in engine.foldPlaceholders() {
            let box = placeholder.rect.offsetBy(dx: origin.x, dy: origin.y)
            guard box.intersects(rect) else { continue }
            colors.fill.setFill()
            NSBezierPath(roundedRect: box, xRadius: 4, yRadius: 4).fill()
            let symbol = EditorEngine.foldPlaceholder as NSString
            let size = symbol.size(withAttributes: attributes)
            symbol.draw(at: NSPoint(x: box.midX - size.width / 2, y: box.midY - size.height / 2), withAttributes: attributes)
        }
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
        didSet { if showsInlineDiagnostics != oldValue { setNeedsDisplay(visibleRect) } }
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

    /// Folds the innermost indented block at the insertion point. Bound to
    /// ⌥⌘← like in Xcode when the app's menu offers it.
    @objc public func fold(_ sender: Any?) {
        guard allowsFolding else { return }
        let line = lineIndex(containing: selectedRange().location)
        if engine.fold(line: line) {
            // Keep the insertion point visible, on the header line.
            let lines = engine.foldRegions().lines
            if let folded = engine.foldedRanges.first(where: { NSLocationInRange(selectedRange().location, $0) }),
               folded.location > 0 {
                setSelectedRange(NSRange(location: NSMaxRange(lines[lines.index(containing: folded.location - 1)].range), length: 0))
            }
        } else {
            NSSound.beep()
        }
    }

    /// Unfolds the fold at the insertion point's line. Bound to ⌥⌘→ like in
    /// Xcode when the app's menu offers it.
    @objc public func unfold(_ sender: Any?) {
        let line = lineIndex(containing: selectedRange().location)
        if let folded = engine.foldedRange(underHeader: line) {
            engine.unfold(intersecting: NSRange(location: folded.location, length: 0))
        } else if !engine.unfold(intersecting: selectedRange()) {
            NSSound.beep()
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

    /// Unfolds a fold when its `⋯` placeholder is clicked, and goes to a
    /// definition on Command-click (see ``definitionAction``).
    public override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        let origin = textContainerOrigin
        if let hit = engine.foldPlaceholders().first(where: { $0.rect.offsetBy(dx: origin.x, dy: origin.y).contains(point) }) {
            engine.unfold(intersecting: NSRange(location: hit.fold.location, length: 0))
            return
        }
        if let definitionAction, Self.isDefinitionClick(event.modifierFlags), let index = characterIndex(under: point) {
            closeHover()
            setSelectedRange(NSRange(location: index, length: 0))
            definitionAction(string, index)
            return
        }
        super.mouseDown(with: event)
    }

    /// Adds "Show Fixes" to the context menu over a diagnostic when there is
    /// a ``fixProvider``.
    public override func menu(for event: NSEvent) -> NSMenu? {
        let menu = super.menu(for: event)
        guard let menu, let index = characterIndex(under: convert(event.locationInWindow, from: nil)),
              let item = fixesMenuItem(at: index) else { return menu }
        menu.insertItem(item, at: 0)
        menu.insertItem(.separator(), at: 1)
        return menu
    }

    /// Whether a click with these modifiers goes to a definition: Command
    /// alone, as in Xcode.
    static func isDefinitionClick(_ flags: NSEvent.ModifierFlags) -> Bool {
        flags.intersection(.deviceIndependentFlagsMask).subtracting([.capsLock, .numericPad, .function]) == .command
    }

    /// The character whose glyph contains `point`, or `nil` between lines
    /// and past their ends.
    func characterIndex(under point: NSPoint) -> Int? {
        let index = characterIndexForInsertion(at: point)
        guard index < (string as NSString).length else { return nil }
        if characterRect(at: index).insetBy(dx: -2, dy: -2).contains(point) { return index }
        // The insertion index is the nearer edge; the glyph may be the one before.
        if index > 0, characterRect(at: index - 1).insetBy(dx: -2, dy: -2).contains(point) { return index - 1 }
        return nil
    }

    /// Goes to the definition of the item at the insertion point with
    /// ``definitionAction``. Menu items with this action are enabled while
    /// there is a ``definitionAction``.
    @objc public func goToDefinition(_ sender: Any?) {
        guard let definitionAction else { return }
        definitionAction(string, selectedRange().location)
    }

    /// Keeps spelling marks to prose (see ``checksSpelling``).
    public override func setSpellingState(_ value: Int, range charRange: NSRange) {
        if value != 0, !engine.isProse(charRange, scopes: spellCheckedScopes) { return }
        super.setSpellingState(value, range: charRange)
    }

    private func drawPageGuide(in rect: NSRect) {
        guard let column = pageGuideColumn, column > 0 else { return }
        let x = (textContainerOrigin.x + engine.pageGuideX(column: column)).rounded() + 0.5
        guard x >= rect.minX, x <= rect.maxX else { return }
        engine.pageGuideColor.setFill()
        NSRect(x: x - 0.5, y: rect.minY, width: 1, height: rect.height).fill()
    }

    private func drawInvisibleCharacters(in rect: NSRect) {
        guard showsInvisibleCharacters else { return }
        let origin = textContainerOrigin
        let attributes = engine.invisibleAttributes
        for mark in engine.invisibleMarks(in: rect.offsetBy(dx: -origin.x, dy: -origin.y)) {
            (mark.symbol as NSString).draw(
                at: NSPoint(x: mark.origin.x + origin.x, y: mark.origin.y + origin.y),
                withAttributes: attributes
            )
        }
    }

    private func drawBracketMatch(in rect: NSRect) {
        guard let match = bracketMatch else { return }
        let origin = textContainerOrigin
        let colors = engine.bracketColors
        for range in [match.opening, match.closing] {
            for frame in engine.segmentFrames(for: range) {
                let box = frame.offsetBy(dx: origin.x, dy: origin.y).insetBy(dx: -0.5, dy: 0.5)
                guard box.intersects(rect) else { continue }
                let path = NSBezierPath(roundedRect: box, xRadius: 2, yRadius: 2)
                colors.fill.setFill()
                path.fill()
                colors.stroke.setStroke()
                path.lineWidth = 1
                path.stroke()
            }
        }
    }

    // MARK: File paste

    /// Pastes files and image data that ``filePasteAction`` takes; other
    /// contents paste as in any text view.
    public override func paste(_ sender: Any?) {
        if !pasteFiles(from: .general) { super.paste(sender) }
    }

    // MARK: File drops

    /// The text view's drag types, with file URLs while there is a
    /// ``fileDropAction``.
    public override var acceptableDragTypes: [NSPasteboard.PasteboardType] {
        var types = super.acceptableDragTypes
        if fileDropAction != nil, !types.contains(.fileURL) { types.append(.fileURL) }
        return types
    }

    /// Offers to copy dragged files that ``fileDropAction`` takes; other
    /// drags work as in any text view.
    public override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        let operation = super.draggingEntered(sender)
        return droppableFiles(in: sender.draggingPasteboard).isEmpty ? operation : .copy
    }

    /// Offers to copy dragged files that ``fileDropAction`` takes, with the
    /// insertion point following the pointer.
    public override func draggingUpdated(_ sender: any NSDraggingInfo) -> NSDragOperation {
        let operation = super.draggingUpdated(sender)
        return droppableFiles(in: sender.draggingPasteboard).isEmpty ? operation : .copy
    }

    /// Drops files that ``fileDropAction`` takes where the pointer is (see
    /// ``CodeFileDropAction``); other drops work as in any text view.
    public override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        let files = droppableFiles(in: sender.draggingPasteboard)
        guard !files.isEmpty else { return super.performDragOperation(sender) }
        let point = convert(sender.draggingLocation, from: nil)
        let offset = characterIndexForInsertion(at: point)
        cleanUpAfterDragOperation()
        window?.makeFirstResponder(self)
        return dropFiles(files, at: offset)
    }
}
#endif

