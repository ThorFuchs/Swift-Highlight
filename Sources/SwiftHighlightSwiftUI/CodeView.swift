#if canImport(SwiftUI) && (canImport(AppKit) || canImport(UIKit))
import CoreText
import SwiftUI
#if os(macOS)
import AppKit
#elseif canImport(UIKit)
import UIKit
#endif
import SwiftHighlight
import SwiftHighlightApple

extension EnvironmentValues {
    /// The theme `CodeView` uses to style highlighted code.
    @Entry public var codeTheme: HighlightTheme = .github
    @Entry var codeLineNumberSetting: CodeLineNumberSetting? = nil
    @Entry var codeLineDecorations: CodeLineDecorations = CodeLineDecorations()
    @Entry var codeWrapsLines: Bool = true
    @Entry var codeShowsCopyButton: Bool = false
    @Entry var codeShowsLanguageLabel: Bool = false
}

extension View {
    /// Sets the theme for `CodeView`s in this view hierarchy.
    ///
    /// Adaptive themes such as `.github` follow the system appearance.
    public func codeTheme(_ theme: HighlightTheme) -> some View {
        environment(\.codeTheme, theme)
    }

    /// Sets a light and dark palette as the theme for `CodeView`s in this
    /// view hierarchy, so code matches HTML styled with the same palette.
    public func codePalette(_ palette: AdaptiveCodePalette) -> some View {
        environment(\.codeTheme, HighlightTheme(palette: palette))
    }

    /// Shows or hides line numbers in `CodeView`s and editors in this view
    /// hierarchy.
    ///
    /// `CodeView` hides line numbers by default; an editor shows them. Line
    /// numbers sit in a gutter that VoiceOver skips and that text
    /// selection doesn't include.
    ///
    /// - Parameters:
    ///   - visible: Whether line numbers are shown.
    ///   - firstLineNumber: The number shown for the first line, for code
    ///     taken from the middle of a file. Decorations still use 1-based
    ///     line numbers.
    public func codeLineNumbers(_ visible: Bool = true, startingAt firstLineNumber: Int = 1) -> some View {
        environment(\.codeLineNumberSetting, CodeLineNumberSetting(visible: visible, firstLineNumber: firstLineNumber))
    }

    /// Highlights lines and marks diff lines in `CodeView`s in this view
    /// hierarchy.
    public func codeLineDecorations(_ decorations: CodeLineDecorations) -> some View {
        environment(\.codeLineDecorations, decorations)
    }

    /// Highlights the given 1-based lines in `CodeView`s in this view
    /// hierarchy, keeping any diff markers.
    public func codeHighlightedLines(_ lines: Set<Int>) -> some View {
        transformEnvironment(\.codeLineDecorations) { $0.highlightedLines = lines }
    }

    /// Sets whether long lines wrap in `CodeView`s in this view hierarchy.
    ///
    /// Without wrapping, code scrolls horizontally. Wrapping is on by default.
    public func codeLineWrapping(_ wraps: Bool) -> some View {
        environment(\.codeWrapsLines, wraps)
    }

    /// Shows a button that copies the whole source in `CodeView`s in this
    /// view hierarchy.
    public func codeCopyButton(_ visible: Bool = true) -> some View {
        environment(\.codeShowsCopyButton, visible)
    }

    /// Shows the language name above the code in `CodeView`s in this view
    /// hierarchy. With automatic detection, it shows the detected language.
    public func codeLanguageLabel(_ visible: Bool = true) -> some View {
        environment(\.codeShowsLanguageLabel, visible)
    }
}

/// Selectable, syntax-highlighted source code.
///
/// `CodeView` is cheap to create: it highlights asynchronously away from the
/// main actor and re-highlights only when the source, language, theme or text
/// size changes. Until the highlighted text is ready, or if highlighting
/// fails, it shows the source in the theme's base font and color. The theme
/// comes from the environment; set it with `codeTheme(_:)` or
/// `codePalette(_:)`. The font scales with Dynamic
/// Type.
///
/// ```swift
/// CodeView("let answer = 42", language: "swift")
///     .codePalette(AdaptiveCodePalette(light: .githubLight, dark: .githubDark))
/// ```
///
/// Line numbers, highlighted lines and diff markers are drawn in a gutter
/// beside the code. On macOS 27 and iOS 27, the code stays one selectable text
/// and selection can span lines. On earlier systems, and for blocks longer
/// than 2,000 lines, the code is laid out as one row per line and selection
/// works within a line, so pair line features with `codeCopyButton(_:)` when
/// people copy whole blocks:
///
/// ```swift
/// CodeView(diff, language: "swift")
///     .codeLineNumbers()
///     .codeLineDecorations(CodeLineDecorations(diffMarkers: [3: .added, 4: .removed]))
///     .codeLineWrapping(false)
///     .codeCopyButton()
/// ```
public struct CodeView: View {
    private let source: String
    private let language: String?
    private let budget: HighlightBudget?
    @Environment(\.codeTheme) private var theme
    @Environment(\.codeLineNumberSetting) private var lineNumberSetting
    @Environment(\.codeLineDecorations) private var decorations
    @Environment(\.codeWrapsLines) private var wrapsLines
    @Environment(\.codeShowsCopyButton) private var showsCopyButton
    @Environment(\.codeShowsLanguageLabel) private var showsLanguageLabel
    @ScaledMetric(relativeTo: .body) private var fontScale: CGFloat = 1
    @State private var styled: (key: CodeRenderKey, output: CodeRenderOutput?)?
    @State private var copied = false

    /// Creates a code view.
    ///
    /// - Parameters:
    ///   - source: The source code to show.
    ///   - language: A registered language name or alias, or `nil` to detect
    ///     the language automatically.
    ///   - budget: Optional limits for highlighting untrusted or very large
    ///     input; when they are exceeded the view shows plain text.
    public init(_ source: String, language: String?, budget: HighlightBudget? = nil) {
        self.source = source
        self.language = language
        self.budget = budget
    }

    /// The view's content.
    public var body: some View {
        content
            .task(id: key) {
                let key = key
                let output = await CodeRenderer.render(key)
                if !Task.isCancelled { styled = (key, output) }
            }
    }

    private var firstLineNumber: Int? {
        guard let lineNumberSetting, lineNumberSetting.visible else { return nil }
        return lineNumberSetting.firstLineNumber
    }

    private var usesRows: Bool { firstLineNumber != nil || !decorations.isEmpty }

    private var key: CodeRenderKey {
        var sized = theme
        sized.font.size *= fontScale
        return CodeRenderKey(source: source, language: language, theme: sized, budget: budget, splitsLines: usesRows)
    }

    private var output: CodeRenderOutput? {
        guard let styled, styled.key == key else { return nil }
        return styled.output
    }

    @ViewBuilder private var content: some View {
        if showsCopyButton || showsLanguageLabel {
            VStack(alignment: .leading, spacing: 6) {
                header
                code
            }
        } else {
            code
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            if showsLanguageLabel, let name = output?.language ?? language {
                Text(verbatim: name)
                    .textCase(.uppercase)
                    .font(.caption)
                    .foregroundStyle(Color(theme.foregroundColor).opacity(0.6))
            }
            Spacer(minLength: 0)
            if showsCopyButton {
                Button {
                    CodeClipboard.copy(source)
                    copied = true
                    Task {
                        try? await Task.sleep(for: .seconds(1.5))
                        copied = false
                    }
                } label: {
                    Label(copied ? "Copied" : "Copy Code", systemImage: copied ? "checkmark" : "doc.on.doc")
                        .labelStyle(.iconOnly)
                }
                .buttonStyle(.borderless)
                .foregroundStyle(Color(theme.foregroundColor).opacity(0.7))
                .accessibilityLabel(copied ? "Copied" : "Copy Code")
            }
        }
    }

    @ViewBuilder private var code: some View {
        if wrapsLines {
            codeBody(wrapping: true)
        } else {
            ScrollView(.horizontal) {
                codeBody(wrapping: false)
            }
        }
    }

    @ViewBuilder private func codeBody(wrapping: Bool) -> some View {
        if usesRows {
            if #available(macOS 27, iOS 27, *), displayedLines.count <= CodeView.maximumSelectableLines {
                selectableLines(wrapping: wrapping)
            } else {
                rows(wrapping: wrapping)
            }
        } else {
            selectable(Text(output?.text ?? CodeRenderer.plainText(source, theme: key.theme)))
                .fixedSize(horizontal: !wrapping, vertical: false)
        }
    }

    /// Blocks up to this many lines render as one selectable text on
    /// macOS 27 and iOS 27; longer ones use lazily created rows.
    static let maximumSelectableLines = 2_000

    /// The styled lines, without the empty line after a final line break.
    private var displayedLines: [AttributedString] {
        var lines = output?.lines ?? CodeRenderer.plainLines(source, theme: key.theme)
        if lines.count > 1, lines.last?.characters.isEmpty == true { lines.removeLast() }
        return lines
    }

    /// One selectable text with a renderer that draws the gutter, so
    /// selection can span lines.
    @available(macOS 27, iOS 27, *)
    private func selectableLines(wrapping: Bool) -> some View {
        let lines = displayedLines
        let font = key.theme.font.resolved()
        let first = firstLineNumber
        let gutter = CodeGutterMetrics.width(
            font: font,
            widestNumber: first.map { $0 + lines.count - 1 },
            showsMarkers: !decorations.diffMarkers.isEmpty
        )
        let separator = CodeRenderer.plainText("\n", theme: key.theme)
        return selectable(CodeLineLayout.text(lines, separator: separator))
            .textRenderer(CodeGutterRenderer(
                gutterWidth: gutter,
                firstLineNumber: first,
                decorations: decorations,
                foreground: Color(key.theme.foregroundColor),
                numberFont: Font(font as CTFont).monospacedDigit()
            ))
            .padding(.leading, gutter)
            .fixedSize(horizontal: !wrapping, vertical: false)
            .frame(maxWidth: wrapping ? .infinity : nil, alignment: .leading)
    }

    private func rows(wrapping: Bool) -> some View {
        let lines = displayedLines
        let first = firstLineNumber ?? 1
        let widest = String(repeating: "8", count: String(max(first, first + lines.count - 1)).count)
        let numberFont = Font(key.theme.font.resolved() as CTFont).monospacedDigit()
        let showsMarkers = !decorations.diffMarkers.isEmpty
        return LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(lines.indices, id: \.self) { index in
                let number = index + 1
                let marker = decorations.diffMarkers[number]
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    if firstLineNumber != nil {
                        ZStack(alignment: .trailing) {
                            Text(widest).hidden()
                            Text(String(first + index))
                        }
                        .font(numberFont)
                        .foregroundStyle(Color(key.theme.foregroundColor).opacity(0.45))
                        .padding(.trailing, 12)
                        .accessibilityHidden(true)
                    }
                    if showsMarkers {
                        Text(marker.map(CodeLineStyle.sign) ?? " ")
                            .font(numberFont)
                            .foregroundStyle(marker.map(CodeLineStyle.color) ?? .clear)
                            .padding(.trailing, 6)
                            .accessibilityLabel(marker.map(CodeLineStyle.accessibilityLabel) ?? "")
                    }
                    selectable(Text(lines[index].characters.isEmpty
                                    ? CodeRenderer.plainText(" ", theme: key.theme)
                                    : lines[index]))
                        .fixedSize(horizontal: !wrapping, vertical: false)
                }
                .frame(maxWidth: wrapping ? .infinity : nil, alignment: .leading)
                .background(CodeLineStyle.background(
                    highlighted: decorations.highlightedLines.contains(number),
                    marker: marker,
                    foreground: Color(key.theme.foregroundColor)
                ))
            }
        }
    }

    private func selectable(_ text: Text) -> some View {
        #if os(macOS) || os(iOS) || os(visionOS)
        text.textSelection(.enabled)
        #else
        text
        #endif
    }
}

/// Colors and signs for decorated lines.
enum CodeLineStyle {
    static func sign(_ marker: CodeLineDecorations.DiffMarker) -> String {
        switch marker {
        case .added: "+"
        case .removed: "\u{2212}"
        case .changed: "~"
        }
    }

    static func color(_ marker: CodeLineDecorations.DiffMarker) -> Color {
        switch marker {
        case .added: Color(red: 0.18, green: 0.63, blue: 0.26)
        case .removed: Color(red: 0.97, green: 0.32, blue: 0.29)
        case .changed: Color(red: 0.82, green: 0.6, blue: 0.13)
        }
    }

    static func accessibilityLabel(_ marker: CodeLineDecorations.DiffMarker) -> String {
        switch marker {
        case .added: "Added"
        case .removed: "Removed"
        case .changed: "Changed"
        }
    }

    static func background(
        highlighted: Bool,
        marker: CodeLineDecorations.DiffMarker?,
        foreground: Color
    ) -> Color {
        if let marker { return color(marker).opacity(0.15) }
        return highlighted ? foreground.opacity(0.1) : .clear
    }
}

/// Copies text to the system pasteboard.
enum CodeClipboard {
    @MainActor static func copy(_ text: String) {
        #if os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        #elseif canImport(UIKit)
        UIPasteboard.general.string = text
        #endif
    }
}

/// An explicit line number choice; `nil` in the environment means the view's
/// default.
struct CodeLineNumberSetting: Equatable, Sendable {
    let visible: Bool
    let firstLineNumber: Int
}

/// The line presentation settings an editor in this package reads from the
/// SwiftUI environment.
package struct CodeEditorEnvironment {
    /// The first line number, or `nil` when line numbers are hidden. Editors
    /// show line numbers unless they were turned off.
    package let firstLineNumber: Int?
    /// Highlighted lines and diff markers.
    package let decorations: CodeLineDecorations
    /// Whether long lines wrap.
    package let wrapsLines: Bool

    /// Reads the settings from an environment.
    package init(_ environment: EnvironmentValues) {
        if let setting = environment.codeLineNumberSetting {
            firstLineNumber = setting.visible ? setting.firstLineNumber : nil
        } else {
            firstLineNumber = 1
        }
        decorations = environment.codeLineDecorations
        wrapsLines = environment.codeWrapsLines
    }
}

/// Everything styled code depends on.
struct CodeRenderKey: Equatable, Sendable {
    let source: String
    let language: String?
    let theme: HighlightTheme
    let budget: HighlightBudget?
    var splitsLines = false
}

/// Styled code, whole and optionally split into lines.
struct CodeRenderOutput: Sendable {
    let text: AttributedString
    /// One entry per line without terminators; empty unless requested.
    let lines: [AttributedString]
    /// The highlighted or detected language.
    let language: String?
}

/// Converts highlighted code to SwiftUI attributed text.
enum CodeRenderer {
    /// Highlights and styles source off the main actor; `nil` on failure.
    nonisolated static func render(_ key: CodeRenderKey) async -> CodeRenderOutput? {
        guard let result = await highlight(key) else { return nil }
        if Task.isCancelled { return nil }
        guard let text = try? swiftUIText(result, source: key.source, theme: key.theme) else { return nil }
        let lines = key.splitsLines ? ((try? swiftUILines(result, source: key.source, theme: key.theme)) ?? []) : []
        if key.splitsLines && lines.isEmpty { return nil }
        return CodeRenderOutput(text: text, lines: lines, language: result.language ?? key.language)
    }

    private nonisolated static func highlight(_ key: CodeRenderKey) async -> HighlightResult? {
        let result: HighlightResult
        if let language = key.language {
            if let budget = key.budget {
                result = Highlighter.shared.highlight(key.source, as: language, budget: budget)
            } else {
                guard let strict = try? Highlighter.shared.highlightStrict(key.source, as: language) else { return nil }
                result = strict
            }
        } else {
            result = await Highlighter.shared.highlightAuto(key.source)
        }
        return result
    }

    /// Builds text whose runs carry SwiftUI font, color and decoration
    /// attributes, which `Text` honours on every platform.
    nonisolated static func swiftUIText(_ result: HighlightResult, source: String, theme: HighlightTheme) throws -> AttributedString {
        let text = source as NSString
        var output = AttributedString()
        try result.forEachStyledRun(for: source, theme: theme) { range, attributes in
            output.append(styledRun(text.substring(with: range), attributes))
        }
        return output
    }

    /// Builds one attributed string per line, without line terminators.
    nonisolated static func swiftUILines(_ result: HighlightResult, source: String, theme: HighlightTheme) throws -> [AttributedString] {
        let text = source as NSString
        let lines = SourceLines(source)
        var output = [AttributedString](repeating: AttributedString(), count: lines.count)
        var lineIndex = 0
        try result.forEachStyledRun(for: source, theme: theme) { range, attributes in
            var location = range.location
            let end = NSMaxRange(range)
            while location < end {
                while lineIndex < lines.count - 1,
                      location >= NSMaxRange(lines[lineIndex].rangeIncludingTerminator) {
                    lineIndex += 1
                }
                let line = lines[lineIndex]
                let segmentEnd = min(end, NSMaxRange(line.range))
                if location < segmentEnd {
                    output[lineIndex].append(styledRun(
                        text.substring(with: NSRange(location: location, length: segmentEnd - location)),
                        attributes
                    ))
                    location = segmentEnd
                } else {
                    // Inside the terminator, which no line shows.
                    location = min(end, NSMaxRange(line.rangeIncludingTerminator))
                }
            }
        }
        return output
    }

    private nonisolated static func styledRun(_ string: String, _ attributes: [NSAttributedString.Key: Any]) -> AttributedString {
        var run = AttributedString(string)
        if let font = attributes[.font] as? HighlightFont {
            run.swiftUI.font = Font(font as CTFont)
        }
        if let color = attributes[.foregroundColor] as? HighlightColor {
            run.swiftUI.foregroundColor = Color(color)
        }
        if let background = attributes[.backgroundColor] as? HighlightColor {
            run.swiftUI.backgroundColor = Color(background)
        }
        if attributes[.underlineStyle] != nil {
            run.swiftUI.underlineStyle = .single
        }
        return run
    }

    /// The source split into lines in the theme's base font and color.
    nonisolated static func plainLines(_ source: String, theme: HighlightTheme) -> [AttributedString] {
        let text = source as NSString
        return SourceLines(source).map { plainText(text.substring(with: $0.range), theme: theme) }
    }

    /// The source in the theme's base font and color.
    nonisolated static func plainText(_ source: String, theme: HighlightTheme) -> AttributedString {
        var text = AttributedString(source)
        text.swiftUI.font = Font(theme.font.resolved() as CTFont)
        text.swiftUI.foregroundColor = Color(theme.foregroundColor)
        return text
    }
}
#endif
