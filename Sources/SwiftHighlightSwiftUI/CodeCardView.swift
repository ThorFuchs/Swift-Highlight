#if canImport(SwiftUI) && (canImport(AppKit) || canImport(UIKit))
import SwiftUI
import SwiftHighlight
import SwiftHighlightApple
import SwiftHighlightCodeCard

/// A selectable, syntax-highlighted code card for SwiftUI applications.
///
/// Initialization only checks that the language is registered, so the view is
/// cheap to create in a frequently evaluated body. The view highlights its
/// source asynchronously, away from the main actor, and keeps the styled text
/// until the source, language, theme or font size changes. Until then, and if
/// highlighting fails, it shows the source as plain text in the theme's base
/// colors. Long lines wrap by default; set `CodeCardOptions.wrapLines` to
/// `false` for horizontal scrolling.
public struct CodeCardView: View {
    private let source: String
    private let language: String
    private let theme: HighlightTheme
    private let options: CodeCardOptions
    /// Styled text rendered synchronously for image export, where SwiftUI
    /// does not run `.task` modifiers.
    private let prerendered: AttributedString?
    @ScaledMetric(relativeTo: .body) private var fontScale: CGFloat = 1
    @State private var styled: StyledCode?

    /// Creates a card for highlighted source.
    ///
    /// - Parameters:
    ///   - source: Source code to display.
    ///   - language: A registered language name or alias.
    ///   - theme: An existing built-in or custom Apple highlight theme.
    ///   - options: Header, wrapping and layout settings.
    /// - Throws: `HighlightError.unknownLanguage` when the language isn't
    ///   registered. Highlighting itself happens later and falls back to
    ///   plain text instead of throwing.
    public init(source: String, language: String, theme: HighlightTheme = .githubDark,
                options: CodeCardOptions = .default) throws {
        guard Highlighter.shared.hasLanguage(named: language) else {
            throw HighlightError.unknownLanguage(language)
        }
        self.source = source
        self.language = language
        self.theme = theme
        self.options = options
        self.prerendered = nil
    }

    /// Creates a card whose text is highlighted immediately, for image export.
    init(prerenderedSource source: String, language: String, theme: HighlightTheme,
         options: CodeCardOptions) throws {
        self.source = source
        self.language = language
        self.theme = theme
        self.options = options
        let result = try Highlighter.shared.highlightStrict(source, as: language)
        self.prerendered = try result.attributedText(for: source, theme: Self.sized(theme, options, scale: 1))
    }

    /// The card's SwiftUI content.
    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if options.showHeader {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(verbatim: options.title ?? language)
                        .lineLimit(2)
                    Spacer(minLength: 8)
                    Text(verbatim: language.uppercased())
                        .tracking(0.8)
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color(theme.foregroundColor).opacity(0.8))
                .padding(CGFloat(options.padding))
                Rectangle()
                    .fill(Color(theme.foregroundColor).opacity(0.2))
                    .frame(height: 1)
                    .accessibilityHidden(true)
            }
            if options.wrapLines {
                codeText
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(CGFloat(options.padding))
            } else {
                ScrollView(.horizontal) {
                    codeText.fixedSize(horizontal: true, vertical: true)
                        .padding(CGFloat(options.padding))
                }
            }
        }
        .background(Color(theme.backgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: CGFloat(options.cornerRadius)))
        .overlay {
            RoundedRectangle(cornerRadius: CGFloat(options.cornerRadius))
                .stroke(Color(theme.foregroundColor).opacity(0.2), lineWidth: 1)
                .accessibilityHidden(true)
        }
        .task(id: renderKey) {
            guard prerendered == nil else { return }
            let key = renderKey
            let text = await Self.highlight(key)
            if !Task.isCancelled {
                styled = StyledCode(key: key, text: text)
            }
        }
    }

    private var renderKey: RenderKey {
        RenderKey(source: source, language: language, theme: Self.sized(theme, options, scale: fontScale))
    }

    private var displayedText: AttributedString {
        if let prerendered { return prerendered }
        if let styled, styled.key == renderKey, let text = styled.text { return text }
        return plainText
    }

    /// The source in the theme's base font and color, shown before the
    /// highlighted text is ready and when highlighting fails.
    private var plainText: AttributedString {
        let sized = Self.sized(theme, options, scale: fontScale)
        var text = AttributedString(source)
        text.swiftUI.font = .system(size: sized.font.size, design: .monospaced)
        text.swiftUI.foregroundColor = Color(sized.foregroundColor)
        return text
    }

    private var codeText: some View {
        #if os(macOS) || os(iOS) || os(visionOS)
        return Text(displayedText).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
        #else
        return Text(displayedText).fixedSize(horizontal: false, vertical: true)
        #endif
    }

    private static func sized(_ theme: HighlightTheme, _ options: CodeCardOptions, scale: CGFloat) -> HighlightTheme {
        var sized = theme
        sized.font.size = CGFloat(options.fontSize) * scale
        return sized
    }

    /// Highlights and styles source away from the main actor.
    private nonisolated static func highlight(_ key: RenderKey) async -> AttributedString? {
        guard let result = try? Highlighter.shared.highlightStrict(key.source, as: key.language) else {
            return nil
        }
        return try? result.attributedText(for: key.source, theme: key.theme)
    }
}

/// Everything the styled text depends on.
private struct RenderKey: Equatable, Sendable {
    let source: String
    let language: String
    let theme: HighlightTheme
}

private struct StyledCode {
    let key: RenderKey
    let text: AttributedString?
}
#endif
