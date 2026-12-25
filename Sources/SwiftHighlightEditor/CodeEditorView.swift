#if os(macOS)
public import AppKit
public import SwiftHighlight
public import SwiftHighlightApple

/// A scrollable code editor: a ``CodeTextView`` with an optional line number
/// gutter.
///
/// The gutter draws numbers for the lines in the viewport only, using the
/// fragments the text view records during viewport layout, and marks diff
/// lines with a colored bar.
///
/// ```swift
/// let editor = CodeEditorView(frame: window.contentLayoutRect)
/// editor.textView.language = "swift"
/// editor.textView.string = source
/// editor.showsLineNumbers = true
/// window.contentView = editor
/// ```
@available(macOS 27, *)
@MainActor
public final class CodeEditorView: NSScrollView {
    /// The text view inside the scroll view.
    public let textView: CodeTextView
    private let gutter: LineNumberGutter

    /// Whether the line number gutter is shown. Defaults to `true`.
    public var showsLineNumbers = true {
        didSet { rulersVisible = showsLineNumbers }
    }

    /// The number shown for the first line. Decorations still use 1-based
    /// line numbers.
    public var firstLineNumber = 1 {
        didSet { gutter.refresh() }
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
            gutter.refresh()
        }
    }

    /// Whether long lines wrap at the view's width. Without wrapping, the
    /// editor scrolls horizontally. Defaults to `true`.
    public var wrapsLines = true {
        didSet {
            guard wrapsLines != oldValue else { return }
            applyWrapping()
        }
    }

    /// Whether the editor is as tall as its text and doesn't scroll
    /// vertically, for an editor inside another scroll view. Scroll wheel
    /// events then go to the enclosing scroll view. Defaults to `false`.
    public var sizesToFitContent = false {
        didSet {
            guard sizesToFitContent != oldValue else { return }
            hasVerticalScroller = !sizesToFitContent
            invalidateIntrinsicContentSize()
        }
    }

    /// The height of the laid-out text plus insets when
    /// ``sizesToFitContent`` is on.
    public override var intrinsicContentSize: NSSize {
        guard sizesToFitContent else { return super.intrinsicContentSize }
        return NSSize(width: NSView.noIntrinsicMetric, height: contentHeight)
    }

    /// The height of the whole laid-out text plus the text view's insets.
    public var contentHeight: CGFloat {
        guard let layout = textView.textLayoutManager else { return frame.height }
        layout.ensureLayout(for: layout.documentRange)
        let used = layout.usageBoundsForTextContainer.height
        let line = textView.font.map { NSLayoutManager().defaultLineHeight(for: $0) } ?? 16
        return ceil(max(used, line) + textView.textContainerInset.height * 2)
    }

    /// Resizes the view; when it fits its content, a new width also
    /// recomputes the height it needs.
    public override func setFrameSize(_ newSize: NSSize) {
        let widthChanged = newSize.width != frame.width
        super.setFrameSize(newSize)
        if sizesToFitContent, widthChanged { invalidateIntrinsicContentSize() }
    }

    /// Passes scroll wheel events to the enclosing scroll view when the
    /// editor sizes itself to its text and has nothing to scroll vertically.
    public override func scrollWheel(with event: NSEvent) {
        if sizesToFitContent, abs(event.scrollingDeltaY) >= abs(event.scrollingDeltaX) {
            nextResponder?.scrollWheel(with: event)
        } else {
            super.scrollWheel(with: event)
        }
    }

    /// Creates an editor with an empty text view.
    public override init(frame frameRect: NSRect) {
        textView = CodeTextView(frame: NSRect(origin: .zero, size: frameRect.size), textContainer: nil)
        gutter = LineNumberGutter(textView: textView)
        super.init(frame: frameRect)
        hasVerticalScroller = true
        autohidesScrollers = true
        borderType = .noBorder
        drawsBackground = false
        documentView = textView
        gutter.scrollView = self
        verticalRulerView = gutter
        hasVerticalRuler = true
        hasHorizontalRuler = false
        rulersVisible = true
        gutter.clientView = textView
        textView.onViewportLayout = { [weak gutter] in gutter?.refresh() }
        textView.onTextChange = { [weak self] in
            guard let self, self.sizesToFitContent else { return }
            self.invalidateIntrinsicContentSize()
        }
        applyWrapping()
    }

    /// Not supported; create editors in code.
    @available(*, unavailable)
    public required init?(coder: NSCoder) {
        fatalError("CodeEditorView doesn't support decoding")
    }

    private func applyWrapping() {
        guard let container = textView.textContainer else { return }
        if wrapsLines {
            hasHorizontalScroller = false
            textView.isHorizontallyResizable = false
            textView.autoresizingMask = [.width]
            container.widthTracksTextView = true
            container.size = NSSize(width: contentSize.width, height: .greatestFiniteMagnitude)
            textView.frame.size.width = contentSize.width
        } else {
            hasHorizontalScroller = true
            textView.isHorizontallyResizable = true
            textView.autoresizingMask = []
            container.widthTracksTextView = false
            container.size = NSSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        }
        textView.textLayoutManager?.textViewportLayoutController.layoutViewport()
    }

    /// The gutter, for tests.
    var lineNumberGutter: LineNumberGutter { gutter }
}

/// Draws line numbers and diff bars next to a ``CodeTextView``.
@available(macOS 27, *)
@MainActor
final class LineNumberGutter: NSRulerView {
    private unowned let textView: CodeTextView
    private var digitCount = 0
    /// The font size ``ruleThickness`` was measured with.
    private var measuredFontSize: CGFloat = 0

    init(textView: CodeTextView) {
        self.textView = textView
        super.init(scrollView: nil, orientation: .verticalRuler)
        ruleThickness = 32
        reservedThicknessForMarkers = 0
        reservedThicknessForAccessoryView = 0
    }

    @available(*, unavailable)
    required init(coder: NSCoder) {
        fatalError("LineNumberGutter doesn't support decoding")
    }

    override var isFlipped: Bool { true }

    /// The first line number shown, from the enclosing editor.
    private var firstLineNumber: Int {
        (scrollView as? CodeEditorView)?.firstLineNumber ?? 1
    }

    /// The custom labels, from the enclosing editor.
    private var customLabels: [String]? {
        (scrollView as? CodeEditorView)?.lineNumberLabels
    }

    /// The text shown for a 0-based line.
    func labelText(forLine line: Int) -> String {
        if let customLabels, line < customLabels.count {
            return customLabels[line]
        }
        return String(line + firstLineNumber)
    }

    /// Updates the thickness for the widest label and redraws.
    func refresh() {
        let lineCount = max(textView.lineCount, 1)
        let widest = firstLineNumber + lineCount - 1
        var digits = max(2, String(widest).count)
        if let customLabels {
            let longest = customLabels.prefix(lineCount).map(\.count).max() ?? 0
            digits = customLabels.count >= lineCount ? max(2, longest) : max(digits, longest)
        }
        let font = labelFont
        if digits != digitCount || font.pointSize != measuredFontSize {
            digitCount = digits
            measuredFontSize = font.pointSize
            let digitWidth = ("8" as NSString).size(withAttributes: [.font: font]).width
            ruleThickness = ceil(digitWidth * CGFloat(digits) + 20 + Self.foldColumnWidth)
        }
        needsDisplay = true
    }

    private var labelFont: NSFont {
        let base = textView.theme.font.resolved()
        return NSFont.monospacedDigitSystemFont(ofSize: base.pointSize, weight: .regular)
    }

    override func draw(_ dirtyRect: NSRect) {
        textView.theme.backgroundColor.setFill()
        bounds.fill()
        drawHashMarksAndLabels(in: dirtyRect)
    }

    /// One line number in the gutter.
    struct Label {
        /// The 1-based source line.
        let number: Int
        /// The text shown, offset by the first line number.
        let text: String
        /// The top of the line's fragment, in gutter coordinates.
        let top: CGFloat
        /// The first baseline, in gutter coordinates.
        let baseline: CGFloat
        /// The fragment's height.
        let height: CGFloat
        let isCurrent: Bool
    }

    /// The labels for the lines in the viewport, top to bottom.
    func labels() -> [Label] {
        let current = textView.selectedRange().length == 0
            ? textView.lineIndex(containing: textView.selectedRange().location) : nil
        let origin = textView.textContainerOrigin
        var labels: [Label] = []
        var previousLine: Int?
        for fragment in textView.viewportFragments {
            // A paragraph that spans several model lines (U+2028) still gets
            // one label; skip continuation fragments of the same line.
            guard fragment.line != previousLine else { continue }
            previousLine = fragment.line
            let top = convert(NSPoint(x: 0, y: origin.y + fragment.frame.minY), from: textView).y
            labels.append(Label(
                number: fragment.line + 1,
                text: labelText(forLine: fragment.line),
                top: top,
                baseline: top + fragment.baseline,
                height: fragment.frame.height,
                isCurrent: fragment.line == current
            ))
        }
        return labels
    }

    /// The width of the fold disclosure column at the gutter's trailing edge.
    static let foldColumnWidth: CGFloat = 12

    /// Folds or unfolds the block whose disclosure mark is clicked. Clicks
    /// on the line number, the diff bar or a diagnostic don't fold.
    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        guard textView.allowsFolding,
              point.x >= ruleThickness - Self.foldColumnWidth, point.x < ruleThickness,
              let label = labels().first(where: { $0.top <= point.y && point.y < $0.top + $0.height }),
              textView.engine.isFoldHeader(label.number - 1) else {
            super.mouseDown(with: event)
            return
        }
        textView.toggleFold(header: label.number - 1)
    }

    override func drawHashMarksAndLabels(in rect: NSRect) {
        let font = labelFont
        let decorations = textView.lineDecorations
        let folding = textView.allowsFolding
        let diagnosticLines = textView.engine.diagnosticsByLine()
        for label in labels() {
            if let diagnostic = diagnosticLines[label.number - 1] {
                EditorEngine.color(for: diagnostic.severity).setFill()
                let center = NSPoint(x: 9, y: label.baseline - labelFont.xHeight / 2)
                NSBezierPath(ovalIn: NSRect(x: center.x - 3, y: center.y - 3, width: 6, height: 6)).fill()
            }
            if folding, textView.engine.isFoldHeader(label.number - 1) {
                drawDisclosure(folded: textView.engine.foldedRange(underHeader: label.number - 1) != nil, label: label)
            }
            if let marker = decorations.diffMarkers[label.number] {
                CodeLineColors.marker(marker).setFill()
                NSRect(x: 0, y: label.top, width: 3, height: label.height).fill()
            }
            if decorations.deletions.contains(label.number) {
                drawDeletion(at: label.top)
            }
            if label.number == textView.lineCount, decorations.deletions.contains(label.number + 1) {
                drawDeletion(at: label.top + label.height)
            }
            let attributes: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: textView.theme.foregroundColor.withAlphaComponent(label.isCurrent ? 0.85 : 0.45),
            ]
            let text = label.text as NSString
            let size = text.size(withAttributes: attributes)
            let point = NSPoint(x: ruleThickness - size.width - 4 - Self.foldColumnWidth, y: label.baseline - font.ascender)
            if NSRect(origin: point, size: size).intersects(rect) {
                text.draw(at: point, withAttributes: attributes)
            }
        }
    }

    /// Draws a wedge at the gutter's leading edge where lines were deleted.
    private func drawDeletion(at y: CGFloat) {
        let path = NSBezierPath()
        path.move(to: NSPoint(x: 0, y: y - 4))
        path.line(to: NSPoint(x: 6, y: y))
        path.line(to: NSPoint(x: 0, y: y + 4))
        path.close()
        CodeLineColors.marker(.removed).setFill()
        path.fill()
    }

    /// Draws a disclosure triangle: pointing down when open, right when
    /// folded.
    private func drawDisclosure(folded: Bool, label: Label) {
        let size: CGFloat = 7
        let center = NSPoint(x: ruleThickness - Self.foldColumnWidth / 2 - 1, y: label.baseline - labelFont.xHeight / 2)
        let path = NSBezierPath()
        if folded {
            path.move(to: NSPoint(x: center.x - size / 3, y: center.y - size / 2))
            path.line(to: NSPoint(x: center.x + size / 2, y: center.y))
            path.line(to: NSPoint(x: center.x - size / 3, y: center.y + size / 2))
        } else {
            path.move(to: NSPoint(x: center.x - size / 2, y: center.y - size / 3))
            path.line(to: NSPoint(x: center.x + size / 2, y: center.y - size / 3))
            path.line(to: NSPoint(x: center.x, y: center.y + size / 2))
        }
        path.close()
        textView.engine.foldColors.text.withAlphaComponent(folded ? 0.8 : 0.4).setFill()
        path.fill()
    }
}
#endif
