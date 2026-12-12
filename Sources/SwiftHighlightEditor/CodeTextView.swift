#if os(macOS)
public import AppKit
public import SwiftHighlight
public import SwiftHighlightApple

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
/// Most apps use ``CodeEditorView``, which adds a scroll view and a line
/// number gutter, or the SwiftUI ``CodeEditor``.
///
/// ```swift
/// let textView = CodeTextView(frame: .zero)
/// textView.language = "swift"
/// textView.theme = .github
/// textView.string = source
/// ```
@available(macOS 27, *)
@MainActor
public final class CodeTextView: NSTextView {
    // MARK: Configuration

    /// The highlighter whose grammars are used. Set it before ``language``.
    public var highlighter: Highlighter = .shared {
        didSet { resetHighlighting() }
    }

    /// A registered language name or alias, or `nil` for plain text.
    public var language: String? {
        didSet {
            guard language != oldValue else { return }
            resetHighlighting()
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
            setNeedsDisplay(visibleRect)
            onViewportLayout?()
        }
    }

    /// Whether the line with the insertion point gets a subtle background.
    public var highlightsCurrentLine = true {
        didSet { setNeedsDisplay(visibleRect) }
    }

    /// Whether pressing Return copies the current line's leading whitespace.
    public var autoIndents = true

    /// Lines longer than this, in UTF-16 code units, stay plain. Defaults to
    /// 20,000.
    public var maximumHighlightedLineLength = 20_000 {
        didSet { resetHighlighting() }
    }

    // MARK: State

    private let contentStorage: NSTextContentStorage
    private let layoutManager: NSTextLayoutManager
    private let storageObserver = StorageObserver()
    private(set) var document: IncrementalHighlighter?
    private var highlightTask: Task<Void, Never>?
    private var highlightGeneration = 0
    private var fontPending = IndexSetRanges()
    private var fonts = ThemeFonts(theme: .github)

    /// Layout fragments of the current viewport, in text container
    /// coordinates, recorded by the viewport layout hooks.
    private(set) var viewportFragments: [ViewportFragment] = []
    private var collectingFragments: [ViewportFragment] = []
    /// The UTF-16 offset where the viewport ends.
    private(set) var viewportEndOffset = 0
    /// Called after each viewport layout, for the line number gutter.
    var onViewportLayout: (() -> Void)?

    struct ViewportFragment {
        /// The fragment's frame in text container coordinates.
        let frame: CGRect
        /// The first line's baseline, relative to `frame.minY`.
        let baseline: CGFloat
        /// The UTF-16 offset where the fragment starts.
        let offset: Int
        /// The 0-based line containing `offset`.
        let line: Int
    }

    // MARK: Initialization

    /// Creates a code view.
    ///
    /// When `container` belongs to a TextKit 2 stack with an
    /// `NSTextContentStorage`, the view uses it; otherwise it creates its own
    /// TextKit 2 stack. Most code calls `init(frame:)`, which ends here too.
    public override init(frame frameRect: NSRect, textContainer container: NSTextContainer?) {
        if let container,
           let manager = container.textLayoutManager,
           let storage = manager.textContentManager as? NSTextContentStorage {
            contentStorage = storage
            layoutManager = manager
            super.init(frame: frameRect, textContainer: container)
        } else {
            let storage = NSTextContentStorage()
            let manager = NSTextLayoutManager()
            storage.addTextLayoutManager(manager)
            let ownContainer = NSTextContainer(size: NSSize(width: frameRect.width, height: .greatestFiniteMagnitude))
            ownContainer.widthTracksTextView = true
            manager.textContainer = ownContainer
            contentStorage = storage
            layoutManager = manager
            super.init(frame: frameRect, textContainer: ownContainer)
        }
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
        storageObserver.onEdit = { [weak self] range, delta in
            self?.storageDidEdit(range: range, changeInLength: delta)
        }
        contentStorage.textStorage?.delegate = storageObserver
        applyTheme()
    }

    // MARK: Theme

    private func applyTheme() {
        fonts = ThemeFonts(theme: theme)
        backgroundColor = theme.backgroundColor
        drawsBackground = true
        insertionPointColor = theme.foregroundColor
        let base: [NSAttributedString.Key: Any] = [.font: fonts.regular, .foregroundColor: theme.foregroundColor]
        typingAttributes = base
        font = fonts.regular
        textColor = theme.foregroundColor
        if let storage = contentStorage.textStorage, storage.length > 0, !hasMarkedText() {
            storage.beginEditing()
            storage.setAttributes(base, range: NSRange(location: 0, length: storage.length))
            storage.endEditing()
        }
        fontPending = IndexSetRanges()
        if let document {
            restyle(NSRange(location: 0, length: document.utf16Length))
        }
        setNeedsDisplay(visibleRect)
        onViewportLayout?()
    }

    // MARK: Editing

    private func resetHighlighting() {
        highlightTask?.cancel()
        highlightTask = nil
        if let language {
            document = IncrementalHighlighter(
                highlighter: highlighter,
                language: language,
                source: string,
                maximumLineLength: maximumHighlightedLineLength
            )
        } else {
            document = nil
        }
        restyle(NSRange(location: 0, length: (string as NSString).length))
        scheduleHighlighting()
    }

    private func storageDidEdit(range: NSRange, changeInLength: Int) {
        guard document != nil else {
            onViewportLayout?()
            return
        }
        document?.applyEdit(editedRange: range, changeInLength: changeInLength, in: string)
        scheduleHighlighting()
    }

    /// Highlights the edited line before the next display, then continues in
    /// the background.
    public override func didChangeText() {
        super.didChangeText()
        _ = highlightSlice(budget: .milliseconds(2))
        scheduleHighlighting()
        onViewportLayout?()
    }

    /// Inserts a line break, copying the current line's indentation when
    /// ``autoIndents`` is on.
    public override func insertNewline(_ sender: Any?) {
        guard autoIndents else {
            super.insertNewline(sender)
            return
        }
        let text = string as NSString
        let location = selectedRange().location
        let lineStart = text.lineRange(for: NSRange(location: location, length: 0)).location
        var end = lineStart
        while end < location, let scalar = UnicodeScalar(text.character(at: end)),
              scalar == " " || scalar == "\t" {
            end += 1
        }
        let indentation = text.substring(with: NSRange(location: lineStart, length: end - lineStart))
        insertText("\n" + indentation, replacementRange: selectedRange())
    }

    /// Redraws the current line background when the selection moves.
    public override func setSelectedRanges(
        _ ranges: [NSValue],
        affinity: NSSelectionAffinity,
        stillSelecting: Bool
    ) {
        super.setSelectedRanges(ranges, affinity: affinity, stillSelecting: stillSelecting)
        if highlightsCurrentLine { setNeedsDisplay(visibleRect) }
    }

    // MARK: Highlighting

    /// Highlights every pending line now. Intended for tests and for
    /// exporting; editing highlights in the background on its own.
    func highlightNow() {
        while highlightSlice(budget: .seconds(60)) {}
    }

    /// Highlights pending lines until `budget` elapses; returns whether more
    /// work remains.
    @discardableResult
    func highlightSlice(budget: Duration) -> Bool {
        guard document != nil else { return false }
        let deadline = ContinuousClock.now + budget
        let source = string
        let changed = document?.highlightPendingLines(in: source, until: deadline)
        if let changed { restyle(changed) }
        applyPendingFonts()
        return document?.hasPendingLines ?? false
    }

    private func scheduleHighlighting() {
        guard highlightTask == nil, document?.hasPendingLines == true else { return }
        highlightGeneration += 1
        let generation = highlightGeneration
        highlightTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                let firstPending = self.document?.firstPendingLine ?? .max
                let viewportEndLine = self.document?.lineIndex(containing: self.viewportEndOffset) ?? 0
                let urgent = firstPending <= viewportEndLine
                let more = self.highlightSlice(budget: urgent ? .milliseconds(8) : .milliseconds(3))
                guard more else { break }
                if urgent {
                    await Task.yield()
                } else {
                    try? await Task.sleep(for: .milliseconds(8))
                }
            }
            if self?.highlightGeneration == generation { self?.highlightTask = nil }
        }
    }

    /// Replaces the rendering attributes of `range` with the highlighted
    /// colors and queues font changes.
    private func restyle(_ range: NSRange) {
        guard range.length > 0, let textRange = textRange(for: range) else { return }
        layoutManager.setRenderingAttributes([:], for: textRange)
        guard let document else { return }
        var pendingRun: (range: NSRange, attributes: [NSAttributedString.Key: Any], key: StyleKey)?
        func flush() {
            if let run = pendingRun, let runRange = self.textRange(for: run.range) {
                layoutManager.setRenderingAttributes(run.attributes, for: runRange)
            }
            pendingRun = nil
        }
        for token in document.tokens(in: range) {
            guard let style = theme.style(for: token) else { continue }
            let key = StyleKey(style)
            guard key.hasRenderingAttributes else { continue }
            if var run = pendingRun, run.key == key, NSMaxRange(run.range) == token.range.location {
                run.range.length += token.range.length
                pendingRun = run
                continue
            }
            flush()
            var attributes: [NSAttributedString.Key: Any] = [:]
            if let color = style.color { attributes[.foregroundColor] = color }
            if let background = style.background { attributes[.backgroundColor] = background }
            if style.underline { attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue }
            pendingRun = (token.range, attributes, key)
        }
        flush()
        if fonts.usesTraits { fontPending.insert(range) }
    }

    /// Applies bold and italic fonts to restyled ranges in the text storage.
    private func applyPendingFonts() {
        guard fonts.usesTraits, !fontPending.isEmpty, !hasMarkedText(),
              let storage = contentStorage.textStorage, let document
        else { return }
        let length = storage.length
        storage.beginEditing()
        for pending in fontPending.ranges {
            let range = NSIntersectionRange(pending, NSRange(location: 0, length: length))
            guard range.length > 0 else { continue }
            storage.addAttribute(.font, value: fonts.regular, range: range)
            for token in document.tokens(in: range) {
                guard let style = theme.style(for: token), style.bold || style.italic else { continue }
                storage.addAttribute(.font, value: fonts.font(bold: style.bold, italic: style.italic), range: token.range)
            }
        }
        storage.endEditing()
        fontPending = IndexSetRanges()
    }

    private func textRange(for range: NSRange) -> NSTextRange? {
        let documentStart = contentStorage.documentRange.location
        guard let start = contentStorage.location(documentStart, offsetBy: range.location),
              let end = contentStorage.location(start, offsetBy: range.length)
        else { return nil }
        return NSTextRange(location: start, end: end)
    }

    private func offset(of location: any NSTextLocation) -> Int {
        contentStorage.offset(from: contentStorage.documentRange.location, to: location)
    }

    // MARK: Viewport

    /// Starts collecting the fragments of a new viewport layout pass.
    public override func textViewportLayoutControllerWillLayout(_ textViewportLayoutController: NSTextViewportLayoutController) {
        super.textViewportLayoutControllerWillLayout(textViewportLayoutController)
        collectingFragments.removeAll(keepingCapacity: true)
    }

    /// Records each laid-out fragment for line numbers and line backgrounds.
    public override func textViewportLayoutController(
        _ textViewportLayoutController: NSTextViewportLayoutController,
        configureRenderingSurfaceFor textLayoutFragment: NSTextLayoutFragment
    ) {
        super.textViewportLayoutController(textViewportLayoutController, configureRenderingSurfaceFor: textLayoutFragment)
        let offset = offset(of: textLayoutFragment.rangeInElement.location)
        let baseline: CGFloat
        if let line = textLayoutFragment.textLineFragments.first {
            baseline = line.typographicBounds.minY + line.glyphOrigin.y
        } else {
            baseline = fonts.regular.ascender
        }
        collectingFragments.append(ViewportFragment(
            frame: textLayoutFragment.layoutFragmentFrame,
            baseline: baseline,
            offset: offset,
            line: lineIndex(containing: offset)
        ))
    }

    /// Publishes the viewport's fragments and highlights up to its end.
    public override func textViewportLayoutControllerDidLayout(_ textViewportLayoutController: NSTextViewportLayoutController) {
        super.textViewportLayoutControllerDidLayout(textViewportLayoutController)
        viewportFragments = collectingFragments.sorted { $0.offset < $1.offset }
        if let end = textViewportLayoutController.viewportRange?.endLocation {
            viewportEndOffset = offset(of: end)
        }
        setNeedsDisplay(visibleRect)
        onViewportLayout?()
        scheduleHighlighting()
    }

    /// The 0-based line containing a UTF-16 offset.
    func lineIndex(containing offset: Int) -> Int {
        if let document { return document.lineIndex(containing: offset) }
        return SourceLines(string).index(containing: offset)
    }

    /// The number of lines, counting an empty last line.
    var lineCount: Int {
        document?.lineCount ?? SourceLines(string).count
    }

    // MARK: Drawing

    /// Draws the background, current line and decorated lines behind the
    /// text.
    public override func drawBackground(in rect: NSRect) {
        super.drawBackground(in: rect)
        let origin = textContainerOrigin
        let current = highlightsCurrentLine && selectedRange().length == 0
            ? lineIndex(containing: selectedRange().location) : nil
        for fragment in viewportFragments {
            let number = fragment.line + 1
            let color: NSColor?
            if let marker = lineDecorations.diffMarkers[number] {
                color = CodeLineColors.marker(marker).withAlphaComponent(0.15)
            } else if lineDecorations.highlightedLines.contains(number) {
                color = theme.foregroundColor.withAlphaComponent(0.1)
            } else if fragment.line == current {
                color = theme.foregroundColor.withAlphaComponent(0.05)
            } else {
                color = nil
            }
            guard let color else { continue }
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
    }
}

/// Diff marker colors shared by the text view and the gutter.
enum CodeLineColors {
    static func marker(_ marker: CodeLineDecorations.DiffMarker) -> NSColor {
        switch marker {
        case .added: NSColor(srgbRed: 0.18, green: 0.63, blue: 0.26, alpha: 1)
        case .removed: NSColor(srgbRed: 0.97, green: 0.32, blue: 0.29, alpha: 1)
        case .changed: NSColor(srgbRed: 0.82, green: 0.6, blue: 0.13, alpha: 1)
        }
    }
}

/// The regular, bold and italic variants of a theme's font.
struct ThemeFonts {
    let regular: NSFont
    let bold: NSFont
    let italic: NSFont
    let boldItalic: NSFont
    /// Whether any style of the theme uses bold or italic.
    let usesTraits: Bool

    init(theme: HighlightTheme) {
        let regular = theme.font.resolved()
        let manager = NSFontManager.shared
        self.regular = regular
        bold = manager.convert(regular, toHaveTrait: .boldFontMask)
        italic = manager.convert(regular, toHaveTrait: .italicFontMask)
        boldItalic = manager.convert(bold, toHaveTrait: .italicFontMask)
        usesTraits = theme.styles.values.contains { $0.bold || $0.italic }
            || theme.roleStyles.values.contains { $0.bold || $0.italic }
    }

    func font(bold isBold: Bool, italic isItalic: Bool) -> NSFont {
        switch (isBold, isItalic) {
        case (true, true): boldItalic
        case (true, false): bold
        case (false, true): italic
        case (false, false): regular
        }
    }
}

/// The parts of a style that rendering attributes carry, for merging runs.
struct StyleKey: Equatable {
    let color: NSColor?
    let background: NSColor?
    let underline: Bool

    init(_ style: ScopeStyle) {
        color = style.color
        background = style.background
        underline = style.underline
    }

    var hasRenderingAttributes: Bool { color != nil || background != nil || underline }
}

/// A small, merged list of ranges waiting for font changes.
struct IndexSetRanges {
    private(set) var ranges: [NSRange] = []

    var isEmpty: Bool { ranges.isEmpty }

    mutating func insert(_ range: NSRange) {
        var merged = range
        ranges.removeAll { existing in
            guard NSMaxRange(existing) >= merged.location, NSMaxRange(merged) >= existing.location else { return false }
            merged = NSUnionRange(existing, merged)
            return true
        }
        ranges.append(merged)
    }
}

/// Forwards character edits from the text storage, ignoring attribute-only
/// changes such as font updates.
final class StorageObserver: NSObject, NSTextStorageDelegate {
    var onEdit: (@MainActor (NSRange, Int) -> Void)?

    func textStorage(
        _ textStorage: NSTextStorage,
        didProcessEditing editedMask: NSTextStorageEditActions,
        range editedRange: NSRange,
        changeInLength delta: Int
    ) {
        guard editedMask.contains(.editedCharacters) else { return }
        MainActor.assumeIsolated {
            onEdit?(editedRange, delta)
        }
    }
}
#endif
