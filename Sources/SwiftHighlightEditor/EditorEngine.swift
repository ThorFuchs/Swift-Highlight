#if os(macOS) || os(iOS)
#if os(macOS)
import AppKit
#else
import UIKit
#endif
import SwiftHighlight
import SwiftHighlightApple

/// The platform-neutral part of the code editor: incremental highlighting,
/// time slicing, rendering attributes, fonts and viewport bookkeeping.
///
/// `CodeTextView` on macOS (an `NSTextView`) and on iOS (a `UITextView`) own
/// one engine each and forward text changes and viewport layout to it. The
/// engine talks to TextKit 2 only through `NSTextContentStorage` and
/// `NSTextLayoutManager`, which both platforms share.
@available(macOS 27, iOS 27, *)
@MainActor
final class EditorEngine {
    /// One laid-out fragment of the viewport.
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

    let contentStorage: NSTextContentStorage
    let layoutManager: NSTextLayoutManager
    private let storageObserver = StorageObserver()
    private let foldingDelegate = FoldingDelegate()
    /// Semantic highlights, sorted by location.
    private(set) var semanticHighlights: [SemanticHighlight] = []
    private var semanticMaximumLength = 0
    private var semanticStyleCache: [String: [NSAttributedString.Key: Any]] = [:]
    /// Diagnostics, sorted by location.
    private(set) var diagnostics: [CodeDiagnostic] = []
    private var diagnosticMaximumLength = 0
    private var diagnosticLineCache: [Int: CodeDiagnostic]?
    private var editObservers: [UUID: @MainActor (NSRange, Int) -> Void] = [:]
    /// Bumped by every text edit, for caches derived from the text.
    private(set) var textVersion = 0
    /// Folded ranges: whole hidden lines, sorted and not overlapping.
    private(set) var foldedRanges: [NSRange] = []
    private var foldCache: (version: Int, regions: [CodeFolding.Region], lines: SourceLines)?

    /// The current text, or `nil` once the text view is gone.
    var currentText: @MainActor () -> String? = { nil }
    /// The current text, empty once the text view is gone.
    func text() -> String { currentText() ?? "" }
    /// Whether an input method is composing text.
    var isComposing: @MainActor () -> Bool = { false }
    /// Called when line backgrounds, the gutter or the viewport change.
    var onRedraw: @MainActor () -> Void = {}

    var highlighter: Highlighter = .shared
    var language: String?
    var maximumLineLength = 20_000
    private(set) var theme: HighlightTheme = .github
    private(set) var fonts = ThemeFonts(theme: .github)
    private var hasAppliedTheme = false
    /// Resolved styles by interned scope stack, for the current theme and
    /// document.
    private var styleCache: [Int32: CachedStyle] = [:]
    private var styleCacheTable: UInt64 = 0
    /// Very large documents are highlighted only this many lines past the
    /// viewport until the user scrolls further.
    static let lazyThresholdLines = 20_000
    static let lazyMarginLines = 2_000

    struct CachedStyle {
        let attributes: [NSAttributedString.Key: Any]
        let key: StyleKey?
        let bold: Bool
        let italic: Bool
    }

    private(set) var document: IncrementalHighlighter?
    /// Bumped by every change to `document` on the main actor, so results
    /// computed in the background from an older snapshot are discarded.
    private var version = 0
    private var job: Task<Void, Never>?
    /// Ranges whose bold and italic fonts still need applying.
    private var fontPending = IndexSetRanges()
    /// The UTF-16 range of the current viewport.
    private(set) var viewportRange = NSRange(location: 0, length: 0)

    private(set) var viewportFragments: [ViewportFragment] = []
    private var collecting: [ViewportFragment] = []
    var viewportEndOffset: Int { NSMaxRange(viewportRange) }

    init(contentStorage: NSTextContentStorage, layoutManager: NSTextLayoutManager) {
        self.contentStorage = contentStorage
        self.layoutManager = layoutManager
        storageObserver.onEdit = { [weak self] range, delta in
            self?.didEdit(range: range, changeInLength: delta)
        }
        contentStorage.textStorage?.delegate = storageObserver
        // Folded lines are paragraphs the content storage doesn't enumerate,
        // so TextKit 2 never lays them out; the text itself is unchanged.
        contentStorage.delegate = foldingDelegate
        // Colors are applied lazily, to the fragments TextKit lays out.
        layoutManager.renderingAttributesValidator = { [weak self] _, fragment in
            MainActor.assumeIsolated {
                self?.validate(fragment)
            }
        }
    }

    // MARK: Configuration

    /// Applies a theme: base attributes in the text storage, then restyling.
    /// Returns the base typing attributes.
    @discardableResult
    func apply(theme: HighlightTheme) -> [NSAttributedString.Key: Any] {
        let previousFont = fonts.regular
        let isFirst = !hasAppliedTheme
        hasAppliedTheme = true
        self.theme = theme
        fonts = ThemeFonts(theme: theme)
        styleCache.removeAll()
        semanticStyleCache.removeAll()
        let base: [NSAttributedString.Key: Any] = [.font: fonts.regular, .foregroundColor: theme.foregroundColor]
        // Colors are rendering attributes, so a theme with the same font
        // changes nothing in the text storage and triggers no layout. Only a
        // new font is written to the storage.
        if isFirst || fonts.regular != previousFont,
           let storage = contentStorage.textStorage, storage.length > 0, !isComposing() {
            storage.beginEditing()
            storage.setAttributes(base, range: NSRange(location: 0, length: storage.length))
            storage.endEditing()
        }
        fontPending = IndexSetRanges()
        if let document {
            restyle(NSRange(location: 0, length: document.utf16Length))
        } else if !semanticHighlights.isEmpty {
            recolor(NSRange(location: 0, length: contentStorage.textStorage?.length ?? 0))
        }
        applyPendingFonts()
        onRedraw()
        return base
    }

    /// Rebuilds the line model for the current language and text.
    func reset() {
        cancelJob()
        let source = text()
        if let language {
            document = IncrementalHighlighter(
                highlighter: highlighter,
                language: language,
                source: source,
                maximumLineLength: maximumLineLength
            )
        } else {
            document = nil
        }
        version += 1
        fontPending = IndexSetRanges()
        restyle(NSRange(location: 0, length: (source as NSString).length))
        schedule()
    }

    // MARK: Editing

    private func didEdit(range: NSRange, changeInLength: Int) {
        textVersion += 1
        if !semanticHighlights.isEmpty {
            semanticHighlights = CodeOverlays.adjust(semanticHighlights, range: \.range, editedRange: range, changeInLength: changeInLength)
        }
        if !diagnostics.isEmpty {
            diagnostics = CodeOverlays.adjust(diagnostics, range: \.range, editedRange: range, changeInLength: changeInLength)
            diagnosticLineCache = nil
        }
        for observer in editObservers.values {
            observer(range, changeInLength)
        }
        if !foldedRanges.isEmpty {
            let adjusted = CodeFolding.adjust(foldedRanges, editedRange: range, changeInLength: changeInLength)
            let unfolded = adjusted.count != foldedRanges.count
            foldedRanges = adjusted
            foldingDelegate.hidden = adjusted
            // Layout is mid-edit here; relayout unfolded lines afterwards.
            if unfolded { Task { [weak self] in self?.relayoutFolds() } }
        }
        guard document != nil else {
            onRedraw()
            return
        }
        document?.applyEdit(editedRange: range, changeInLength: changeInLength, in: text())
        version += 1
        fontPending.shift(after: range.location, by: changeInLength)
        schedule()
    }

    /// Highlights the edited line before the next display, then continues in
    /// the background. Call after each user edit completes.
    func textDidChange() {
        highlightSlice(budget: .milliseconds(2))
        schedule()
        onRedraw()
    }

    // MARK: Highlighting

    /// Highlights every pending line now, on the main actor.
    func highlightNow() {
        cancelJob()
        while highlightSlice(budget: .seconds(60)) {}
    }

    /// Highlights pending lines on the main actor until `budget` elapses;
    /// returns whether more work remains.
    @discardableResult
    func highlightSlice(budget: Duration) -> Bool {
        guard document != nil else { return false }
        let deadline = ContinuousClock.now + budget
        let changed = document?.highlightPendingLines(in: text(), until: deadline)
        if let changed {
            version += 1
            restyle(changed)
        }
        applyPendingFonts()
        return document?.hasPendingLines ?? false
    }

    /// Starts background highlighting when lines are pending.
    ///
    /// The line model is a value: the job highlights a snapshot together
    /// with a snapshot of the text away from the main actor, and the main
    /// actor adopts the result only if nothing changed in the meantime.
    /// Otherwise the job starts over from the current state.
    func schedule() {
        guard job == nil, document?.hasPendingLines == true, !waitsForScroll else { return }
        job = Task { [weak self] in
            while !Task.isCancelled {
                guard let self, let snapshot = self.document, snapshot.hasPendingLines,
                      !self.waitsForScroll,
                      let text = self.currentText()
                else { break }
                let startVersion = self.version
                let (updated, changed) = await Task.detached(priority: .userInitiated) {
                    var document = snapshot
                    let changed = document.highlightPendingLines(
                        in: text,
                        until: ContinuousClock.now + .milliseconds(25)
                    )
                    return (document, changed)
                }.value
                guard !Task.isCancelled else { break }
                guard self.version == startVersion else {
                    // Edits arrived meanwhile; start again from the current
                    // model, which already contains them.
                    await Task.yield()
                    continue
                }
                self.document = updated
                self.version += 1
                if let changed { self.restyle(changed) }
                self.applyPendingFonts()
            }
            self?.job = nil
        }
    }

    /// Whether a very large document is highlighted far enough past the
    /// viewport; work resumes when the viewport moves.
    private var waitsForScroll: Bool {
        guard let document, document.lineCount > Self.lazyThresholdLines,
              let first = document.firstPendingLine
        else { return false }
        let viewportEndLine = document.lineIndex(containing: NSMaxRange(viewportRange))
        return first > viewportEndLine + Self.lazyMarginLines
    }

    private func cancelJob() {
        job?.cancel()
        job = nil
    }

    // MARK: Styling

    /// Marks `range` for restyling: the visible part is styled now, the rest
    /// when TextKit lays it out and asks the validator.
    private func restyle(_ range: NSRange) {
        guard range.length > 0 else { return }
        if let textRange = textRange(for: range) {
            layoutManager.invalidateRenderingAttributes(for: textRange)
        }
        let visible = NSIntersectionRange(range, viewportRange)
        if visible.length > 0 { applyColors(visible) }
        if fonts.usesTraits { fontPending.insert(range) }
    }

    /// Applies colors to a fragment that TextKit is laying out.
    private func validate(_ fragment: NSTextLayoutFragment) {
        let start = offset(of: fragment.rangeInElement.location)
        let end = offset(of: fragment.rangeInElement.endLocation)
        guard end > start else { return }
        applyColors(NSRange(location: start, length: end - start))
    }

    /// Replaces the rendering attributes of `range` with the highlighted
    /// colors; text without a token gets the theme's foreground color.
    private func applyColors(_ range: NSRange) {
        guard range.length > 0, let textRange = textRange(for: range) else { return }
        layoutManager.setRenderingAttributes([.foregroundColor: theme.foregroundColor], for: textRange)
        defer { applySemanticHighlights(range) }
        guard let document else { return }
        if styleCacheTable != document.scopeTableIdentity {
            styleCache.removeAll()
            styleCacheTable = document.scopeTableIdentity
        }
        var pending: (range: NSRange, style: CachedStyle)?
        func flush() {
            if let run = pending, let runRange = self.textRange(for: run.range) {
                layoutManager.setRenderingAttributes(run.style.attributes, for: runRange)
            }
            pending = nil
        }
        document.forEachRun(in: range) { runRange, scope in
            let style = cachedStyle(scope, in: document)
            guard let key = style.key else {
                flush()
                return
            }
            if var run = pending, run.style.key == key, NSMaxRange(run.range) == runRange.location {
                run.range.length += runRange.length
                pending = run
                return
            }
            flush()
            pending = (runRange, style)
        }
        flush()
    }

    /// Whether `range` is prose: every token run in it has only scopes in
    /// `scopes`. Text outside tokens is prose.
    func isProse(_ range: NSRange, scopes: Set<String>) -> Bool {
        guard let document, range.length > 0 else { return true }
        var prose = true
        var checked: [Int32: Bool] = [:]
        document.forEachRun(in: range) { _, scope in
            guard prose else { return }
            if let known = checked[scope] {
                prose = known
                return
            }
            let allowed = document.scopes(forID: scope).allSatisfy { stackEntry in
                stackEntry.split(separator: " ").allSatisfy { scopes.contains(String($0)) }
            }
            checked[scope] = allowed
            prose = allowed
        }
        return prose
    }

    /// The resolved style of an interned scope stack.
    private func cachedStyle(_ scope: Int32, in document: IncrementalHighlighter) -> CachedStyle {
        if let cached = styleCache[scope] { return cached }
        let token = HighlightToken(range: NSRange(location: 0, length: 1), scopes: document.scopes(forID: scope))
        let resolved: CachedStyle
        if let style = theme.style(for: token) {
            let key = StyleKey(style)
            var attributes: [NSAttributedString.Key: Any] = [.foregroundColor: style.color ?? theme.foregroundColor]
            if let background = style.background { attributes[.backgroundColor] = background }
            if style.underline { attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue }
            resolved = CachedStyle(
                attributes: attributes,
                key: key.hasRenderingAttributes ? key : nil,
                bold: style.bold,
                italic: style.italic
            )
        } else {
            resolved = CachedStyle(attributes: [:], key: nil, bold: false, italic: false)
        }
        styleCache[scope] = resolved
        return resolved
    }

    /// Applies bold and italic fonts in the text storage, for the pending
    /// ranges in and around the viewport only; the rest waits until it
    /// scrolls into view.
    private func applyPendingFonts() {
        guard fonts.usesTraits, !fontPending.isEmpty, !isComposing(),
              let storage = contentStorage.textStorage, let document
        else { return }
        let length = storage.length
        // The viewport plus one viewport above and below.
        let margin = max(viewportRange.length, 2_000)
        let window = NSIntersectionRange(
            NSRange(location: max(0, viewportRange.location - margin), length: viewportRange.length + 2 * margin),
            NSRange(location: 0, length: length)
        )
        let due = fontPending.removing(window)
        guard !due.isEmpty else { return }
        storage.beginEditing()
        for range in due {
            storage.addAttribute(.font, value: fonts.regular, range: range)
            document.forEachRun(in: range) { runRange, scope in
                let style = cachedStyle(scope, in: document)
                guard style.bold || style.italic else { return }
                storage.addAttribute(.font, value: fonts.font(bold: style.bold, italic: style.italic), range: runRange)
            }
        }
        storage.endEditing()
    }

    // MARK: Geometry

    func textRange(for range: NSRange) -> NSTextRange? {
        let documentStart = contentStorage.documentRange.location
        guard let start = contentStorage.location(documentStart, offsetBy: range.location),
              let end = contentStorage.location(start, offsetBy: range.length)
        else { return nil }
        return NSTextRange(location: start, end: end)
    }

    func offset(of location: any NSTextLocation) -> Int {
        contentStorage.offset(from: contentStorage.documentRange.location, to: location)
    }

    /// The 0-based line containing a UTF-16 offset.
    func lineIndex(containing offset: Int) -> Int {
        if let document { return document.lineIndex(containing: offset) }
        return SourceLines(text()).index(containing: offset)
    }

    /// The number of lines, counting an empty last line.
    var lineCount: Int {
        document?.lineCount ?? SourceLines(text()).count
    }

    // MARK: Viewport

    func viewportWillLayout() {
        collecting.removeAll(keepingCapacity: true)
    }

    func viewportConfigured(_ fragment: NSTextLayoutFragment) {
        let offset = offset(of: fragment.rangeInElement.location)
        let baseline: CGFloat
        if let line = fragment.textLineFragments.first {
            baseline = line.typographicBounds.minY + line.glyphOrigin.y
        } else {
            baseline = fonts.regular.ascender
        }
        collecting.append(ViewportFragment(
            frame: fragment.layoutFragmentFrame,
            baseline: baseline,
            offset: offset,
            line: lineIndex(containing: offset)
        ))
    }

    func viewportDidLayout(_ controller: NSTextViewportLayoutController) {
        viewportFragments = collecting.sorted { $0.offset < $1.offset }
        if let range = controller.viewportRange {
            let start = offset(of: range.location)
            viewportRange = NSRange(location: start, length: max(0, offset(of: range.endLocation) - start))
        }
        onRedraw()
        schedule()
        // Fonts change the text storage, which can't happen during layout.
        if fonts.usesTraits, !fontPending.isEmpty {
            Task { [weak self] in self?.applyPendingFonts() }
        }
    }

    // MARK: Brackets

    /// The strings and comments within `radius` UTF-16 units of `offset`,
    /// whose brackets and quotes don't count.
    func bracketExclusions(around offset: Int, radius: Int) -> CodeBrackets.Exclusions {
        guard let document else { return .none }
        let start = max(0, offset - radius)
        let end = min(document.utf16Length, offset + radius)
        guard end > start else { return .none }
        return CodeBrackets.Exclusions(document: document, in: NSRange(location: start, length: end - start))
    }

    /// The bracket pair at an insertion point, searching up to
    /// `Self.bracketSearchLimit` units away.
    func matchingBrackets(at caret: Int, in text: NSString) -> CodeBrackets.Match? {
        let limit = Self.bracketSearchLimit
        return CodeBrackets.match(
            in: text,
            at: caret,
            exclusions: bracketExclusions(around: caret, radius: limit + 1),
            limit: limit
        )
    }

    /// How far matching looks for a partner, in UTF-16 units.
    static let bracketSearchLimit = 20_000

    /// The frames of a text range's segments, in text container coordinates.
    func segmentFrames(for range: NSRange) -> [CGRect] {
        guard let textRange = textRange(for: range) else { return [] }
        var frames: [CGRect] = []
        layoutManager.enumerateTextSegments(in: textRange, type: .standard, options: [.rangeNotRequired]) { _, frame, _, _ in
            frames.append(frame)
            return true
        }
        return frames
    }

    /// Fill and outline colors for matching brackets.
    var bracketColors: (fill: HighlightColor, stroke: HighlightColor) {
        (theme.foregroundColor.withAlphaComponent(0.12), theme.foregroundColor.withAlphaComponent(0.45))
    }

    // MARK: Semantic highlights

    /// Replaces the semantic highlights and recolors the visible text.
    func setSemanticHighlights(_ highlights: [SemanticHighlight]) {
        let previous = semanticHighlights
        semanticHighlights = highlights.filter { $0.range.length > 0 }.sorted { $0.range.location < $1.range.location }
        semanticMaximumLength = semanticHighlights.map(\.range.length).max() ?? 0
        // Recolor what changed: the union of the old and new extents.
        let ranges = (previous + semanticHighlights).map(\.range)
        guard let start = ranges.map(\.location).min(), let end = ranges.map(NSMaxRange).max() else { return }
        recolor(NSRange(location: start, length: end - start))
    }

    /// Invalidates colors in `range` and applies them to its visible part.
    private func recolor(_ range: NSRange) {
        let length = contentStorage.textStorage?.length ?? 0
        let clamped = NSIntersectionRange(range, NSRange(location: 0, length: length))
        guard clamped.length > 0 else { return }
        if let textRange = textRange(for: clamped) {
            layoutManager.invalidateRenderingAttributes(for: textRange)
        }
        let visible = NSIntersectionRange(clamped, viewportRange)
        if visible.length > 0 { applyColors(visible) }
    }

    /// Draws the semantic highlights of `range` over the syntax colors.
    private func applySemanticHighlights(_ range: NSRange) {
        guard !semanticHighlights.isEmpty else { return }
        for highlight in CodeOverlays.items(
            semanticHighlights, range: \.range, intersecting: range, maximumLength: semanticMaximumLength
        ) {
            let clipped = NSIntersectionRange(highlight.range, range)
            guard clipped.length > 0, let textRange = textRange(for: clipped) else { continue }
            for (key, value) in semanticAttributes(highlight.scope) {
                layoutManager.addRenderingAttribute(key, value: value, for: textRange)
            }
        }
    }

    private func semanticAttributes(_ scope: String) -> [NSAttributedString.Key: Any] {
        if let cached = semanticStyleCache[scope] { return cached }
        var attributes: [NSAttributedString.Key: Any] = [:]
        // Resolve like a token, so themes that style by role, such as
        // palette themes, color semantic highlights too.
        if let style = theme.style(for: HighlightToken(range: NSRange(location: 0, length: 0), scopes: [scope])) {
            if let color = style.color { attributes[.foregroundColor] = color }
            if let background = style.background { attributes[.backgroundColor] = background }
            if style.underline { attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue }
        }
        semanticStyleCache[scope] = attributes
        return attributes
    }

    // MARK: Diagnostics

    /// Replaces the diagnostics.
    func setDiagnostics(_ diagnostics: [CodeDiagnostic]) {
        self.diagnostics = diagnostics.sorted { $0.range.location < $1.range.location }
        diagnosticMaximumLength = self.diagnostics.map(\.range.length).max() ?? 0
        diagnosticLineCache = nil
        onRedraw()
    }

    /// The diagnostics whose range contains or touches `offset`.
    func diagnostics(at offset: Int) -> [CodeDiagnostic] {
        CodeOverlays.items(
            diagnostics, range: \.range,
            intersecting: NSRange(location: offset, length: 0),
            maximumLength: diagnosticMaximumLength
        )
    }

    /// The most severe diagnostic of each line, by 0-based line, with the
    /// first of equally severe ones.
    func diagnosticsByLine() -> [Int: CodeDiagnostic] {
        if let cache = diagnosticLineCache { return cache }
        var lines: [Int: CodeDiagnostic] = [:]
        for diagnostic in diagnostics {
            let line = lineIndex(containing: diagnostic.range.location)
            if let current = lines[line], current.severity >= diagnostic.severity { continue }
            lines[line] = diagnostic
        }
        diagnosticLineCache = lines
        return lines
    }

    /// The underline frames of the diagnostics in a rectangle of the text
    /// container. An empty range underlines the character at its position.
    func diagnosticUnderlines(in rect: CGRect) -> [(frame: CGRect, severity: CodeDiagnostic.Severity)] {
        guard !diagnostics.isEmpty else { return [] }
        let length = contentStorage.textStorage?.length ?? 0
        var result: [(CGRect, CodeDiagnostic.Severity)] = []
        // Least severe first, so errors draw on top.
        let visible = CodeOverlays.items(diagnostics, range: \.range, intersecting: viewportRange, maximumLength: diagnosticMaximumLength)
            .sorted { $0.severity < $1.severity }
        for diagnostic in visible {
            var range = diagnostic.range
            if range.length == 0 {
                guard length > 0 else { continue }
                range = NSRange(location: min(range.location, length - 1), length: 1)
            }
            for frame in segmentFrames(for: range) where frame.intersects(rect) {
                result.append((frame, diagnostic.severity))
            }
        }
        return result
    }

    /// Where each visible line's inline message goes, in text container
    /// coordinates: after the line's text.
    func inlineDiagnostics() -> [(diagnostic: CodeDiagnostic, origin: CGPoint, height: CGFloat)] {
        guard !diagnostics.isEmpty else { return [] }
        let byLine = diagnosticsByLine()
        let text = self.text() as NSString
        var result: [(CodeDiagnostic, CGPoint, CGFloat)] = []
        var seen = Set<Int>()
        for fragment in viewportFragments {
            guard seen.insert(fragment.line).inserted, let diagnostic = byLine[fragment.line] else { continue }
            let lineRange = text.lineRange(for: NSRange(location: min(fragment.offset, text.length), length: 0))
            var last = NSMaxRange(lineRange) - 1
            while last >= lineRange.location, last < text.length, [0x0A, 0x0D].contains(text.character(at: last)) {
                last -= 1
            }
            let anchor = last >= lineRange.location
                ? segmentFrames(for: NSRange(location: last, length: 1)).last
                : CGRect(x: fragment.frame.minX, y: fragment.frame.minY, width: 0, height: fragment.frame.height)
            guard var anchor else { continue }
            // Leave room for a fold placeholder after the header.
            if foldedRange(underHeader: fragment.line) != nil { anchor.size.width += 40 }
            result.append((diagnostic, CGPoint(x: anchor.maxX + 16, y: anchor.minY), anchor.height))
        }
        return result
    }

    /// The color of a severity.
    static func color(for severity: CodeDiagnostic.Severity) -> HighlightColor {
        switch severity {
        case .error: HighlightColor(red: 0.92, green: 0.26, blue: 0.24, alpha: 1)
        case .warning: HighlightColor(red: 0.94, green: 0.62, blue: 0.12, alpha: 1)
        case .information: HighlightColor(red: 0.2, green: 0.52, blue: 0.95, alpha: 1)
        case .hint: HighlightColor(red: 0.5, green: 0.5, blue: 0.5, alpha: 1)
        }
    }

    /// The font of inline diagnostic messages.
    var inlineDiagnosticFont: HighlightFont {
        #if os(macOS)
        NSFont.systemFont(ofSize: max(9, fonts.regular.pointSize - 1))
        #else
        UIFont.systemFont(ofSize: max(9, fonts.regular.pointSize - 1))
        #endif
    }

    /// The points of a wavy underline along the bottom of `frame`.
    static func squiggle(under frame: CGRect) -> [CGPoint] {
        let amplitude: CGFloat = 1.5
        let step: CGFloat = 2
        let y = frame.maxY - amplitude - 0.5
        var points: [CGPoint] = []
        var x = frame.minX
        var up = true
        while x <= frame.maxX {
            points.append(CGPoint(x: x, y: y + (up ? -amplitude : amplitude)))
            x += step
            up.toggle()
        }
        if points.count < 2 { points.append(CGPoint(x: frame.maxX, y: y)) }
        return points
    }

    // MARK: Edit observers

    /// Calls `observer` after each text edit with the edited range in the new
    /// text and the change in length, until the returned token is released.
    func addEditObserver(_ observer: @escaping @MainActor (NSRange, Int) -> Void) -> UUID {
        let id = UUID()
        editObservers[id] = observer
        return id
    }

    func removeEditObserver(_ id: UUID) {
        editObservers.removeValue(forKey: id)
    }

    // MARK: Folding

    /// The fold regions and lines of the current text, cached until it
    /// changes.
    func foldRegions() -> (regions: [CodeFolding.Region], lines: SourceLines) {
        if let cache = foldCache, cache.version == textVersion { return (cache.regions, cache.lines) }
        let text = self.text()
        let regions = CodeFolding.regions(in: text as NSString)
        let lines = SourceLines(text)
        foldCache = (textVersion, regions, lines)
        return (regions, lines)
    }

    /// The folded range hidden under a header line, if it's folded.
    func foldedRange(underHeader line: Int) -> NSRange? {
        let lines = foldRegions().lines
        guard line + 1 < lines.count else { return nil }
        let start = lines[line + 1].range.location
        return foldedRanges.first { $0.location == start }
    }

    /// Whether a line heads a region that can fold.
    func isFoldHeader(_ line: Int) -> Bool {
        foldRegions().regions.contains { $0.header == line }
    }

    /// Folds the innermost region headed by or containing `line`.
    @discardableResult
    func fold(line: Int) -> Bool {
        let (regions, lines) = foldRegions()
        guard let region = CodeFolding.region(containing: line, in: regions) else { return false }
        let hidden = CodeFolding.hiddenRange(of: region, in: lines)
        guard !foldedRanges.contains(where: { NSIntersectionRange($0, hidden).length == hidden.length }) else {
            return false
        }
        // An outer fold replaces the folds inside it.
        foldedRanges.removeAll { NSIntersectionRange($0, hidden).length == $0.length }
        foldedRanges.append(hidden)
        foldedRanges.sort { $0.location < $1.location }
        relayoutFolds()
        return true
    }

    /// Unfolds every fold that intersects or touches `range`.
    @discardableResult
    func unfold(intersecting range: NSRange) -> Bool {
        let before = foldedRanges.count
        foldedRanges.removeAll { fold in
            NSIntersectionRange(fold, range).length > 0
                || NSLocationInRange(range.location, fold)
                || (range.length > 0 && NSLocationInRange(fold.location, range))
        }
        guard foldedRanges.count != before else { return false }
        relayoutFolds()
        return true
    }

    /// Unfolds everything.
    func unfoldAll() {
        guard !foldedRanges.isEmpty else { return }
        foldedRanges = []
        relayoutFolds()
    }

    /// Folds or unfolds the region headed by `line`.
    func toggleFold(header line: Int) {
        if let folded = foldedRange(underHeader: line) {
            unfold(intersecting: NSRange(location: folded.location, length: 0))
        } else {
            fold(line: line)
        }
    }

    /// Hands the folded ranges to TextKit and lays the document out again.
    func relayoutFolds() {
        foldingDelegate.hidden = foldedRanges
        layoutManager.invalidateLayout(for: contentStorage.documentRange)
        layoutManager.textViewportLayoutController.layoutViewport()
        onRedraw()
    }

    /// Where the `⋯` placeholder of each fold goes, in text container
    /// coordinates: after the header line's text.
    func foldPlaceholders() -> [(fold: NSRange, rect: CGRect)] {
        guard !foldedRanges.isEmpty else { return [] }
        let text = self.text() as NSString
        let size = (Self.foldPlaceholder as NSString).size(withAttributes: [.font: fonts.regular])
        return foldedRanges.compactMap { fold in
            // The header's last character sits before its line break.
            var last = fold.location - 1
            while last > 0, last <= text.length, [0x0A, 0x0D].contains(text.character(at: last)) {
                last -= 1
            }
            guard last >= 0, let frame = segmentFrames(for: NSRange(location: last, length: 1)).last else { return nil }
            let rect = CGRect(x: frame.maxX + 6, y: frame.minY + 1, width: size.width + 12, height: max(frame.height - 2, size.height))
            return (fold, rect)
        }
    }

    static let foldPlaceholder = "\u{22EF}" // ⋯

    /// Colors of the fold placeholder and the gutter's disclosure marks.
    var foldColors: (fill: HighlightColor, text: HighlightColor) {
        (theme.foregroundColor.withAlphaComponent(0.1), theme.foregroundColor.withAlphaComponent(0.6))
    }

    // MARK: Line commands

    /// The comment style of the current language, or `nil` when it has no
    /// comments or there's no language.
    var commentStyle: CodeLineEditing.CommentStyle? {
        guard let language, let name = highlighter.canonicalLanguageName(for: language) else { return nil }
        return CodeLineEditing.commentStyle(for: name)
    }

    /// How lines are indented; `CodeIndentation.automatic` follows the
    /// document.
    var indentation: CodeIndentation = .automatic

    /// One level of indentation near `location`.
    ///
    /// Automatic indentation follows the document; in a document without
    /// indented lines, Makefiles and Go files indent with tabs and others
    /// with four spaces.
    func indentationUnit(in text: NSString, near location: Int) -> String {
        if indentation == .automatic, let language,
           let name = highlighter.canonicalLanguageName(for: language), Self.tabLanguages.contains(name),
           CodeIndentation.detect(in: text as String) == nil {
            return "\t"
        }
        return indentation.resolvedUnit(in: text, near: location)
    }

    /// Languages whose files indent with tabs by convention.
    static let tabLanguages: Set<String> = ["makefile", "go"]

    /// The edit for a line command, or `nil` when it doesn't apply.
    func lineEdit(_ command: LineCommand, in text: NSString, selection: NSRange) -> CodeBrackets.Edit? {
        let unit = indentationUnit(in: text, near: selection.location)
        switch command {
        case .moveUp:
            return CodeLineEditing.moveLines(.up, in: text, selection: selection)
        case .moveDown:
            return CodeLineEditing.moveLines(.down, in: text, selection: selection)
        case .duplicate:
            return CodeLineEditing.duplicateLines(in: text, selection: selection)
        case .delete:
            return text.length == 0 ? nil : CodeLineEditing.deleteLines(in: text, selection: selection)
        case .join:
            return CodeLineEditing.joinLines(in: text, selection: selection)
        case .sortAscending:
            return CodeLineEditing.sortLines(in: text, selection: selection)
        case .sortDescending:
            return CodeLineEditing.sortLines(in: text, selection: selection, descending: true)
        case .toggleComment:
            guard let style = commentStyle else { return nil }
            return CodeLineEditing.toggleComment(in: text, selection: selection, style: style)
        case .indent:
            return CodeLineEditing.indent(in: text, selection: selection, unit: unit)
        case .outdent:
            let edit = CodeLineEditing.outdent(in: text, selection: selection, unit: unit)
            return edit.replacement == text.substring(with: edit.range) ? nil : edit
        }
    }

    enum LineCommand {
        case toggleComment, indent, outdent
        case moveUp, moveDown, duplicate, delete, join, sortAscending, sortDescending

        /// The name of the command's step in the Undo menu.
        var actionName: String {
            switch self {
            case .toggleComment: "Toggle Comment"
            case .indent: "Shift Right"
            case .outdent: "Shift Left"
            case .moveUp: "Move Line Up"
            case .moveDown: "Move Line Down"
            case .duplicate: "Duplicate Line"
            case .delete: "Delete Line"
            case .join: "Join Lines"
            case .sortAscending, .sortDescending: "Sort Lines"
            }
        }
    }

    // MARK: Invisible characters and page guide

    /// A symbol standing in for an invisible character.
    struct InvisibleMark: Equatable {
        /// The symbol to draw.
        let symbol: String
        /// The top-left point of the character, in text container
        /// coordinates.
        let origin: CGPoint
        /// The character's UTF-16 offset.
        let offset: Int
    }

    /// Symbols for spaces, tabs and line breaks.
    static let invisibleSymbols: [unichar: String] = [
        0x20: "\u{00B7}", // · middle dot
        0x09: "\u{2192}", // → rightwards arrow
        0x0A: "\u{00AC}", // ¬ not sign
        0x0D: "\u{00AC}",
        0xA0: "\u{00B0}", // ° no-break space
    ]

    /// The invisible characters laid out in a rectangle of the text
    /// container, from the layout fragments TextKit already has.
    func invisibleMarks(in rect: CGRect) -> [InvisibleMark] {
        let documentStart = contentStorage.documentRange.location
        let start = layoutManager.textLayoutFragment(for: CGPoint(x: 0, y: max(0, rect.minY)))?.rangeInElement.location
            ?? documentStart
        var marks: [InvisibleMark] = []
        layoutManager.enumerateTextLayoutFragments(from: start, options: []) { fragment in
            let frame = fragment.layoutFragmentFrame
            if frame.minY > rect.maxY { return false }
            guard frame.maxY >= rect.minY else { return true }
            let paragraphStart = offset(of: fragment.rangeInElement.location)
            for line in fragment.textLineFragments {
                let string = line.attributedString.string as NSString
                let range = line.characterRange
                let lineOrigin = CGPoint(x: frame.minX + line.typographicBounds.minX, y: frame.minY + line.typographicBounds.minY)
                for index in range.location..<NSMaxRange(range) where index < string.length {
                    guard let symbol = Self.invisibleSymbols[string.character(at: index)] else { continue }
                    let point = line.locationForCharacter(at: index)
                    marks.append(InvisibleMark(
                        symbol: symbol,
                        origin: CGPoint(x: lineOrigin.x + point.x, y: lineOrigin.y),
                        offset: paragraphStart + index - (fragment.textLineFragments.first?.characterRange.location ?? 0)
                    ))
                }
            }
            return true
        }
        return marks
    }

    /// Text attributes for invisible-character symbols.
    var invisibleAttributes: [NSAttributedString.Key: Any] {
        [.font: fonts.regular, .foregroundColor: theme.foregroundColor.withAlphaComponent(0.3)]
    }

    /// The horizontal position of a page guide at a column, in text
    /// container coordinates. Exact for monospaced fonts.
    func pageGuideX(column: Int) -> CGFloat {
        let padding = layoutManager.textContainer?.lineFragmentPadding ?? 0
        let width = ("0" as NSString).size(withAttributes: [.font: fonts.regular]).width
        return padding + CGFloat(column) * width
    }

    /// The page guide color.
    var pageGuideColor: HighlightColor {
        theme.foregroundColor.withAlphaComponent(0.15)
    }

    // MARK: Decorations

    /// The background color of a line, or `nil` for none.
    func background(
        forLine line: Int,
        decorations: CodeLineDecorations,
        currentLine: Int?
    ) -> HighlightColor? {
        let number = line + 1
        if let marker = decorations.diffMarkers[number] {
            return CodeLineColors.marker(marker).withAlphaComponent(0.15)
        }
        if decorations.highlightedLines.contains(number) {
            return theme.foregroundColor.withAlphaComponent(0.1)
        }
        if line == currentLine {
            return theme.foregroundColor.withAlphaComponent(0.05)
        }
        return nil
    }
}

/// A TextKit 2 stack: content storage, layout manager and container.
@MainActor
struct TextKitStack {
    let storage: NSTextContentStorage
    let layoutManager: NSTextLayoutManager
    let container: NSTextContainer

    /// Reuses `container`'s stack when it is TextKit 2 with a content
    /// storage, or builds a new one.
    init(container: NSTextContainer?, width: CGFloat) {
        if let container,
           let manager = container.textLayoutManager,
           let storage = manager.textContentManager as? NSTextContentStorage {
            self.storage = storage
            layoutManager = manager
            self.container = container
        } else {
            let storage = NSTextContentStorage()
            let manager = NSTextLayoutManager()
            storage.addTextLayoutManager(manager)
            let container = NSTextContainer(size: CGSize(width: width, height: .greatestFiniteMagnitude))
            container.widthTracksTextView = true
            manager.textContainer = container
            self.storage = storage
            layoutManager = manager
            self.container = container
        }
    }
}
/// Diff marker colors shared by the text view and the gutter.
enum CodeLineColors {
    static func marker(_ marker: CodeLineDecorations.DiffMarker) -> HighlightColor {
        switch marker {
        case .added: HighlightColor(red: 0.18, green: 0.63, blue: 0.26, alpha: 1)
        case .removed: HighlightColor(red: 0.97, green: 0.32, blue: 0.29, alpha: 1)
        case .changed: HighlightColor(red: 0.82, green: 0.6, blue: 0.13, alpha: 1)
        }
    }
}

/// The regular, bold and italic variants of a theme's font.
struct ThemeFonts {
    let regular: HighlightFont
    let bold: HighlightFont
    let italic: HighlightFont
    let boldItalic: HighlightFont
    /// Whether any style of the theme uses bold or italic.
    let usesTraits: Bool

    init(theme: HighlightTheme) {
        let regular = theme.font.resolved()
        self.regular = regular
        bold = Self.font(regular, bold: true, italic: false)
        italic = Self.font(regular, bold: false, italic: true)
        boldItalic = Self.font(regular, bold: true, italic: true)
        usesTraits = theme.styles.values.contains { $0.bold || $0.italic }
            || theme.roleStyles.values.contains { $0.bold || $0.italic }
    }

    private static func font(_ base: HighlightFont, bold: Bool, italic: Bool) -> HighlightFont {
        #if os(macOS)
        var traits = base.fontDescriptor.symbolicTraits
        if bold { traits.insert(.bold) }
        if italic { traits.insert(.italic) }
        let descriptor = base.fontDescriptor.withSymbolicTraits(traits)
        return NSFont(descriptor: descriptor, size: base.pointSize) ?? base
        #else
        var traits = base.fontDescriptor.symbolicTraits
        if bold { traits.insert(.traitBold) }
        if italic { traits.insert(.traitItalic) }
        guard let descriptor = base.fontDescriptor.withSymbolicTraits(traits) else { return base }
        return UIFont(descriptor: descriptor, size: base.pointSize)
        #endif
    }

    func font(bold isBold: Bool, italic isItalic: Bool) -> HighlightFont {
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
    let color: HighlightColor?
    let background: HighlightColor?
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

    /// Removes and returns the parts of the ranges inside `window`.
    mutating func removing(_ window: NSRange) -> [NSRange] {
        var taken: [NSRange] = []
        var kept: [NSRange] = []
        for range in ranges {
            let inside = NSIntersectionRange(range, window)
            guard inside.length > 0 else {
                kept.append(range)
                continue
            }
            taken.append(inside)
            if inside.location > range.location {
                kept.append(NSRange(location: range.location, length: inside.location - range.location))
            }
            if NSMaxRange(range) > NSMaxRange(inside) {
                kept.append(NSRange(location: NSMaxRange(inside), length: NSMaxRange(range) - NSMaxRange(inside)))
            }
        }
        ranges = kept
        return taken
    }

    /// Moves ranges after an edit at `location` by `delta`, clamping ranges
    /// that the edit touched.
    mutating func shift(after location: Int, by delta: Int) {
        guard delta != 0 else { return }
        ranges = ranges.compactMap { range in
            if range.location >= location {
                let moved = max(location, range.location + delta)
                return NSRange(location: moved, length: range.length)
            }
            if NSMaxRange(range) > location {
                return NSRange(location: range.location, length: max(0, range.length + delta))
            }
            return range
        }.filter { $0.length > 0 }
    }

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

/// Hides folded lines: the content storage skips their paragraphs when
/// TextKit enumerates elements for layout.
@MainActor
final class FoldingDelegate: NSObject, NSTextContentStorageDelegate {
    /// Folded UTF-16 ranges, sorted.
    var hidden: [NSRange] = []

    nonisolated func textContentManager(
        _ textContentManager: NSTextContentManager,
        shouldEnumerate textElement: NSTextElement,
        options: NSTextContentManager.EnumerationOptions
    ) -> Bool {
        guard let start = textElement.elementRange?.location else { return true }
        let offset = textContentManager.offset(from: textContentManager.documentRange.location, to: start)
        // TextKit lays text out on the main thread; only the offset crosses
        // into the main actor's state.
        return MainActor.assumeIsolated {
            guard !hidden.isEmpty else { return true }
            var low = 0, high = hidden.count
            while low < high {
                let middle = (low + high) / 2
                let range = hidden[middle]
                if offset < range.location {
                    high = middle
                } else if offset >= NSMaxRange(range) {
                    low = middle + 1
                } else {
                    return false
                }
            }
            return true
        }
    }
}

/// Forwards character edits from the text storage, ignoring attribute-only
/// changes such as font updates.
@MainActor
final class StorageObserver: NSObject, NSTextStorageDelegate {
    #if os(macOS)
    typealias EditActions = NSTextStorageEditActions
    #else
    typealias EditActions = NSTextStorage.EditActions
    #endif

    var onEdit: (@MainActor (NSRange, Int) -> Void)?
    /// The character edit as it was before processing: fixing attributes
    /// while processing extends the reported range to whole paragraphs.
    private var pendingEdit: (range: NSRange, delta: Int)?

    nonisolated func textStorage(
        _ textStorage: NSTextStorage,
        willProcessEditing editedMask: EditActions,
        range editedRange: NSRange,
        changeInLength delta: Int
    ) {
        guard editedMask.contains(.editedCharacters) else { return }
        MainActor.assumeIsolated {
            self.pendingEdit = (editedRange, delta)
        }
    }

    nonisolated func textStorage(
        _ textStorage: NSTextStorage,
        didProcessEditing editedMask: EditActions,
        range editedRange: NSRange,
        changeInLength delta: Int
    ) {
        guard editedMask.contains(.editedCharacters) else { return }
        // Text views edit their storage on the main thread.
        MainActor.assumeIsolated {
            let edit: (range: NSRange, delta: Int) =
                self.pendingEdit.flatMap { $0.delta == delta ? $0 : nil } ?? (editedRange, delta)
            self.pendingEdit = nil
            self.onEdit?(edit.range, edit.delta)
        }
    }
}

#endif
