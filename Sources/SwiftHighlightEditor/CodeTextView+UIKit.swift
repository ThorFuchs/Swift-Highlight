#if os(iOS)
public import UIKit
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

    /// Whether a new line copies the current line's leading whitespace.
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

    /// Whether the line number gutter is shown. Defaults to `true`.
    public var showsLineNumbers = true {
        didSet { setNeedsLayout() }
    }

    /// The number shown for the first line. Decorations still use 1-based
    /// line numbers.
    public var firstLineNumber = 1 {
        didSet { redraw() }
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

    // MARK: State

    let engine: EditorEngine
    private let gutterView = GutterView()
    private let backgroundView = LineBackgroundView()
    private var gutterWidth: CGFloat = 0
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
        // Weak: background work can outlive the view.
        engine.currentText = { [weak self] in self.map { $0.text ?? "" } }
        engine.isComposing = { [weak self] in self?.markedTextRange != nil }
        engine.onRedraw = { [weak self] in self?.redraw() }
        observers.append(NotificationCenter.default.addObserver(
            forName: UITextView.textDidChangeNotification, object: self, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.engine.textDidChange() }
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

    /// Inserts text, copying the current line's indentation after a line
    /// break when ``autoIndents`` is on.
    public override func insertText(_ text: String) {
        guard autoIndents, text == "\n", markedTextRange == nil else {
            super.insertText(text)
            return
        }
        let indentation = AutoIndent.indentation(in: string as NSString, at: selectedRange.location)
        super.insertText("\n" + indentation)
    }

    /// Redraws the current line background when the selection moves.
    public override var selectedTextRange: UITextRange? {
        didSet { if highlightsCurrentLine { backgroundView.setNeedsDisplay() } }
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
        let widest = firstLineNumber + max(lineCount, 1) - 1
        let digits = max(2, String(widest).count)
        let sample = String(repeating: "8", count: digits) as NSString
        return ceil(sample.size(withAttributes: [.font: gutterFont]).width + 20)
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

/// Draws full-width backgrounds for the current and decorated lines behind
/// the text.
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
            let label = String(fragment.line + owner.firstLineNumber) as NSString
            let attributes: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: owner.theme.foregroundColor.withAlphaComponent(fragment.line == current ? 0.85 : 0.45),
            ]
            let size = label.size(withAttributes: attributes)
            let point = CGPoint(x: bounds.width - size.width - 8, y: baseline - font.ascender)
            if CGRect(origin: point, size: size).intersects(rect) {
                label.draw(at: point, withAttributes: attributes)
            }
            labels.append((number, baseline))
        }
        drawnLabels = labels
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

    /// Whether long lines wrap. Without wrapping, the editor scrolls
    /// horizontally. Defaults to `true`.
    public var wrapsLines: Bool {
        get { textView.wrapsLines }
        set { textView.wrapsLines = newValue }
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
