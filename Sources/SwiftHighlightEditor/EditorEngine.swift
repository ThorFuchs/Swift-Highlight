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

    /// The current text.
    var text: @MainActor () -> String = { "" }
    /// Whether an input method is composing text.
    var isComposing: @MainActor () -> Bool = { false }
    /// Called when line backgrounds, the gutter or the viewport change.
    var onRedraw: @MainActor () -> Void = {}

    var highlighter: Highlighter = .shared
    var language: String?
    var maximumLineLength = 20_000
    private(set) var theme: HighlightTheme = .github
    private(set) var fonts = ThemeFonts(theme: .github)

    private(set) var document: IncrementalHighlighter?
    private var task: Task<Void, Never>?
    private var generation = 0
    private var fontPending = IndexSetRanges()

    private(set) var viewportFragments: [ViewportFragment] = []
    private var collecting: [ViewportFragment] = []
    private(set) var viewportEndOffset = 0

    init(contentStorage: NSTextContentStorage, layoutManager: NSTextLayoutManager) {
        self.contentStorage = contentStorage
        self.layoutManager = layoutManager
        storageObserver.onEdit = { [weak self] range, delta in
            self?.didEdit(range: range, changeInLength: delta)
        }
        contentStorage.textStorage?.delegate = storageObserver
    }

    // MARK: Configuration

    /// Applies a theme: base attributes in the text storage, then restyling.
    /// Returns the base typing attributes.
    @discardableResult
    func apply(theme: HighlightTheme) -> [NSAttributedString.Key: Any] {
        self.theme = theme
        fonts = ThemeFonts(theme: theme)
        let base: [NSAttributedString.Key: Any] = [.font: fonts.regular, .foregroundColor: theme.foregroundColor]
        if let storage = contentStorage.textStorage, storage.length > 0, !isComposing() {
            storage.beginEditing()
            storage.setAttributes(base, range: NSRange(location: 0, length: storage.length))
            storage.endEditing()
        }
        fontPending = IndexSetRanges()
        if let document {
            restyle(NSRange(location: 0, length: document.utf16Length))
        }
        onRedraw()
        return base
    }

    /// Rebuilds the line model for the current language and text.
    func reset() {
        task?.cancel()
        task = nil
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
        restyle(NSRange(location: 0, length: (source as NSString).length))
        schedule()
    }

    // MARK: Editing

    private func didEdit(range: NSRange, changeInLength: Int) {
        guard document != nil else {
            onRedraw()
            return
        }
        document?.applyEdit(editedRange: range, changeInLength: changeInLength, in: text())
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

    /// Highlights every pending line now.
    func highlightNow() {
        while highlightSlice(budget: .seconds(60)) {}
    }

    /// Highlights pending lines until `budget` elapses; returns whether more
    /// work remains.
    @discardableResult
    func highlightSlice(budget: Duration) -> Bool {
        guard document != nil else { return false }
        let deadline = ContinuousClock.now + budget
        let changed = document?.highlightPendingLines(in: text(), until: deadline)
        if let changed { restyle(changed) }
        applyPendingFonts()
        return document?.hasPendingLines ?? false
    }

    func schedule() {
        guard task == nil, document?.hasPendingLines == true else { return }
        generation += 1
        let current = generation
        task = Task { [weak self] in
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
            if self?.generation == current { self?.task = nil }
        }
    }

    /// Replaces the rendering attributes of `range` with the highlighted
    /// colors and queues font changes.
    private func restyle(_ range: NSRange) {
        guard range.length > 0, let textRange = textRange(for: range) else { return }
        layoutManager.setRenderingAttributes([:], for: textRange)
        guard let document else { return }
        var pending: (range: NSRange, attributes: [NSAttributedString.Key: Any], key: StyleKey)?
        func flush() {
            if let run = pending, let runRange = self.textRange(for: run.range) {
                layoutManager.setRenderingAttributes(run.attributes, for: runRange)
            }
            pending = nil
        }
        for token in document.tokens(in: range) {
            guard let style = theme.style(for: token) else { continue }
            let key = StyleKey(style)
            guard key.hasRenderingAttributes else { continue }
            if var run = pending, run.key == key, NSMaxRange(run.range) == token.range.location {
                run.range.length += token.range.length
                pending = run
                continue
            }
            flush()
            var attributes: [NSAttributedString.Key: Any] = [:]
            if let color = style.color { attributes[.foregroundColor] = color }
            if let background = style.background { attributes[.backgroundColor] = background }
            if style.underline { attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue }
            pending = (token.range, attributes, key)
        }
        flush()
        if fonts.usesTraits { fontPending.insert(range) }
    }

    /// Applies bold and italic fonts to restyled ranges in the text storage.
    private func applyPendingFonts() {
        guard fonts.usesTraits, !fontPending.isEmpty, !isComposing(),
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
        if let end = controller.viewportRange?.endLocation {
            viewportEndOffset = offset(of: end)
        }
        onRedraw()
        schedule()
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
@MainActor
final class StorageObserver: NSObject, NSTextStorageDelegate {
    #if os(macOS)
    typealias EditActions = NSTextStorageEditActions
    #else
    typealias EditActions = NSTextStorage.EditActions
    #endif

    var onEdit: (@MainActor (NSRange, Int) -> Void)?

    nonisolated func textStorage(
        _ textStorage: NSTextStorage,
        didProcessEditing editedMask: EditActions,
        range editedRange: NSRange,
        changeInLength delta: Int
    ) {
        guard editedMask.contains(.editedCharacters) else { return }
        // Text views edit their storage on the main thread.
        MainActor.assumeIsolated {
            self.onEdit?(editedRange, delta)
        }
    }
}

/// Copies the current line's leading whitespace for a new line.
enum AutoIndent {
    /// The indentation of the line containing `location`.
    static func indentation(in text: NSString, at location: Int) -> String {
        let lineStart = text.lineRange(for: NSRange(location: min(location, text.length), length: 0)).location
        var end = lineStart
        while end < location, end < text.length {
            let unit = text.character(at: end)
            guard unit == 0x20 || unit == 0x09 else { break }
            end += 1
        }
        return text.substring(with: NSRange(location: lineStart, length: end - lineStart))
    }
}
#endif
