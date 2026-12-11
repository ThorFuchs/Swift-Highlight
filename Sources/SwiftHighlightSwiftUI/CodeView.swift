#if canImport(SwiftUI) && (canImport(AppKit) || canImport(UIKit))
import CoreText
import SwiftUI
import SwiftHighlight
import SwiftHighlightApple

extension EnvironmentValues {
    /// The theme `CodeView` uses to style highlighted code.
    @Entry public var codeTheme: HighlightTheme = .github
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
public struct CodeView: View {
    private let source: String
    private let language: String?
    private let budget: HighlightBudget?
    @Environment(\.codeTheme) private var theme
    @ScaledMetric(relativeTo: .body) private var fontScale: CGFloat = 1
    @State private var styled: (key: CodeRenderKey, text: AttributedString?)?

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
        text
            .task(id: key) {
                let key = key
                let text = await CodeRenderer.styledText(key)
                if !Task.isCancelled { styled = (key, text) }
            }
    }

    private var key: CodeRenderKey {
        var sized = theme
        sized.font.size *= fontScale
        return CodeRenderKey(source: source, language: language, theme: sized, budget: budget)
    }

    private var text: some View {
        let content: AttributedString
        if let styled, styled.key == key, let text = styled.text {
            content = text
        } else {
            content = CodeRenderer.plainText(source, theme: key.theme)
        }
        #if os(macOS) || os(iOS) || os(visionOS)
        return Text(content).textSelection(.enabled)
        #else
        return Text(content)
        #endif
    }
}

/// Everything styled code depends on.
struct CodeRenderKey: Equatable, Sendable {
    let source: String
    let language: String?
    let theme: HighlightTheme
    let budget: HighlightBudget?
}

/// Converts highlighted code to SwiftUI attributed text.
enum CodeRenderer {
    /// Highlights and styles source off the main actor; `nil` on failure.
    nonisolated static func styledText(_ key: CodeRenderKey) async -> AttributedString? {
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
        if Task.isCancelled { return nil }
        return try? swiftUIText(result, source: key.source, theme: key.theme)
    }

    /// Builds text whose runs carry SwiftUI font, color and decoration
    /// attributes, which `Text` honours on every platform.
    nonisolated static func swiftUIText(_ result: HighlightResult, source: String, theme: HighlightTheme) throws -> AttributedString {
        let text = source as NSString
        var output = AttributedString()
        try result.forEachStyledRun(for: source, theme: theme) { range, attributes in
            var run = AttributedString(text.substring(with: range))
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
            output.append(run)
        }
        return output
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
