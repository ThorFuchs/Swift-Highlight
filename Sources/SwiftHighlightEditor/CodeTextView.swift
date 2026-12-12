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

    /// Whether pressing Return copies the current line's leading whitespace.
    public var autoIndents = true

    /// Lines longer than this, in UTF-16 code units, stay plain. Defaults to
    /// 20,000.
    public var maximumHighlightedLineLength: Int {
        get { engine.maximumLineLength }
        set {
            engine.maximumLineLength = newValue
            engine.reset()
        }
    }

    // MARK: State

    let engine: EditorEngine
    /// Called after each viewport layout, for the line number gutter.
    var onViewportLayout: (() -> Void)?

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
        engine.textDidChange()
    }

    /// Inserts a line break, copying the current line's indentation when
    /// ``autoIndents`` is on.
    public override func insertNewline(_ sender: Any?) {
        guard autoIndents else {
            super.insertNewline(sender)
            return
        }
        let indentation = AutoIndent.indentation(in: string as NSString, at: selectedRange().location)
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

    /// Draws the background, current line and decorated lines behind the
    /// text.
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
    }
}
#endif

