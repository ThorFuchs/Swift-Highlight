#if canImport(UIKit) || canImport(AppKit)
import SwiftHighlight
public import Foundation
#if canImport(UIKit)
public import UIKit
/// The platform color type (`UIColor` / `NSColor`).
public typealias HighlightColor = UIColor
/// The platform font type (`UIFont` / `NSFont`).
public typealias HighlightFont = UIFont
#elseif canImport(AppKit)
public import AppKit
/// The platform color type (`NSColor`).
public typealias HighlightColor = NSColor
/// The platform font type (`NSFont`).
public typealias HighlightFont = NSFont
#endif

/// Text styling for one scope.
public struct ScopeStyle: Sendable {
    /// An optional foreground color override.
    public var color: HighlightColor?
    /// An optional background color, for example for diff lines.
    public var background: HighlightColor?
    /// Whether to request a bold font variant.
    public var bold: Bool
    /// Whether to request an italic font variant.
    public var italic: Bool
    /// Whether to underline the text.
    public var underline: Bool

    /// Creates a scope style with optional colors and font traits.
    public init(color: HighlightColor? = nil, background: HighlightColor? = nil,
                bold: Bool = false, italic: Bool = false, underline: Bool = false) {
        self.color = color
        self.background = background
        self.bold = bold
        self.italic = italic
        self.underline = underline
    }
}

/// Maps token scopes and semantic roles to text attributes.
///
/// Each scope resolves through its dot path from most to least specific
/// (`title.function.invoke` → `title.function` → `title`). A token's
/// style then cascades like CSS through its scopes from innermost to
/// outermost: the color and background come from the innermost scope that
/// sets them, and bold, italic or underline applies when any scope requests it. A nested
/// `strong` inside `emphasis` is therefore bold and italic.
///
/// Attributes that no scope sets come from the token's `CodeRole` in
/// ``roleStyles``. A theme built with only role styles, using
/// ``init(foregroundColor:backgroundColor:font:roleStyles:)``, therefore
/// colours text by the canonical `CodeRole.scopeTable` alone — the same
/// table that `HighlightResult.roleRuns()` and the HTML role classes use.
public struct HighlightTheme: Sendable {
    /// Describes the code font without holding a (non-`Sendable`)
    /// platform font object; resolved when rendering.
    public struct FontSpec: Sendable {
        /// PostScript font name; `nil` uses the system monospaced font.
        public var name: String?
        /// The font size in points.
        public var size: CGFloat

        /// Creates a font specification from an optional PostScript name and point size.
        public init(name: String? = nil, size: CGFloat = 13) {
            self.name = name
            self.size = size
        }

        /// The platform font this spec describes.
        public func resolved() -> HighlightFont {
            if let name, let font = HighlightFont(name: name, size: size) {
                return font
            }
            return .monospacedSystemFont(ofSize: size, weight: .regular)
        }
    }

    /// Base color for plain text.
    public var foregroundColor: HighlightColor
    /// Suggested background color for the rendered code.
    public var backgroundColor: HighlightColor
    /// Font applied to the whole string.
    public var font: FontSpec
    /// Scope → style. Dot-path scopes (`.titleFunction`) fall back
    /// structurally; string literals work for custom scopes.
    public var styles: [HighlightScope: ScopeStyle]
    /// Role → style, used when no entry in ``styles`` matches a token.
    public var roleStyles: [CodeRole: ScopeStyle] = [:]

    /// Creates a theme from base colors, a font, and scope-specific styles.
    public init(
        foregroundColor: HighlightColor,
        backgroundColor: HighlightColor,
        font: FontSpec = FontSpec(),
        styles: [HighlightScope: ScopeStyle]
    ) {
        self.foregroundColor = foregroundColor
        self.backgroundColor = backgroundColor
        self.font = font
        self.styles = styles
    }

    /// Creates a theme that styles tokens by their semantic role only.
    ///
    /// Use this initializer to drive attributed text from the same role
    /// palette as HTML role classes or `HighlightResult.roleRuns()`.
    /// Text whose role has no entry, including `CodeRole.plain`, uses the
    /// base foreground color and font.
    public init(
        foregroundColor: HighlightColor,
        backgroundColor: HighlightColor,
        font: FontSpec = FontSpec(),
        roleStyles: [CodeRole: ScopeStyle]
    ) {
        self.foregroundColor = foregroundColor
        self.backgroundColor = backgroundColor
        self.font = font
        self.styles = [:]
        self.roleStyles = roleStyles
    }

    /// Resolves the cascaded style for a token.
    ///
    /// Walks the token's scopes from innermost to outermost. The color is the
    /// first one set; bold and italic are combined from every matching scope.
    /// Attributes still unset come from the token's role in ``roleStyles``.
    ///
    /// - Returns: The combined style, or `nil` when neither a scope nor the
    ///   role has a style.
    public func style(for token: HighlightToken) -> ScopeStyle? {
        var result = ScopeStyle()
        var found = false
        func merge(_ style: ScopeStyle) {
            found = true
            if result.color == nil { result.color = style.color }
            if result.background == nil { result.background = style.background }
            result.bold = result.bold || style.bold
            result.italic = result.italic || style.italic
            result.underline = result.underline || style.underline
        }
        for scope in token.scopes.reversed() {
            if let style = style(forScope: scope) { merge(style) }
        }
        if !roleStyles.isEmpty, let roleStyle = roleStyles[token.role] {
            merge(roleStyle)
        }
        return found ? result : nil
    }

    /// Resolves the style for a semantic role.
    public func style(for role: CodeRole) -> ScopeStyle? {
        roleStyles[role]
    }

    /// Resolves a single scope through its dot-path fallbacks.
    public func style(forScope scope: HighlightScope) -> ScopeStyle? {
        var name = Substring(scope.rawValue)
        while true {
            if let style = styles[HighlightScope(String(name))] {
                return style
            }
            guard let dot = name.lastIndex(of: ".") else { return nil }
            name = name[..<dot]
        }
    }

    /// Resolves a raw scope name (as carried by `HighlightToken`).
    public func style(forScope scope: String) -> ScopeStyle? {
        style(forScope: HighlightScope(scope))
    }
}

extension ScopeStyle: Equatable {}
extension HighlightTheme.FontSpec: Hashable {}
extension HighlightTheme: Equatable {}

extension HighlightResult {
    /// Applies a theme to a previously analyzed result.
    ///
    /// Reuse the same result with another theme to change its appearance without
    /// repeating analysis. The theme's background color is a suggestion for
    /// the enclosing view; this method applies foreground and font attributes.
    ///
    /// - Parameters:
    ///   - code: The exact source string passed to the highlighter.
    ///   - theme: The colors, font, and scope styles to apply.
    /// - Returns: An attributed string containing the original source.
    /// - Throws: `TokenValidationError` if the source doesn't match or a token
    ///   range is invalid. No partially rendered string is returned.
    public func attributedString(for code: String, theme: HighlightTheme) throws -> NSAttributedString {
        try validateSource(code)
        let styler = RunStyler(theme: theme)
        let text = NSMutableAttributedString(string: code, attributes: styler.baseAttributes)
        for token in tokens {
            if let attributes = styler.overrides(for: token) {
                text.addAttributes(attributes, range: token.range)
            }
        }
        return text
    }

    /// Applies a theme to a previously analyzed result as a Foundation
    /// `AttributedString`, for example for SwiftUI `Text`.
    ///
    /// The value contains the same attributes as
    /// `attributedString(for:theme:)`, converted with the platform's
    /// AppKit or UIKit attribute scope.
    ///
    /// - Parameters:
    ///   - code: The exact source string passed to the highlighter.
    ///   - theme: The colors, font, and styles to apply.
    /// - Returns: An attributed string containing the original source.
    /// - Throws: `TokenValidationError` if the source doesn't match or a token
    ///   range is invalid, or an error from attribute conversion.
    public func attributedText(for code: String, theme: HighlightTheme) throws -> AttributedString {
        let styled = try attributedString(for: code, theme: theme)
        #if canImport(UIKit)
        return try AttributedString(styled, including: \.uiKit)
        #else
        return try AttributedString(styled, including: \.appKit)
        #endif
    }

    /// Reports themed attribute runs without building an attributed string.
    ///
    /// Use this to restyle a sub-range of an existing text storage after
    /// highlighting only that part of the text. It doesn't validate the
    /// result against the text: apply it only to the exact text it was
    /// produced from, or use `forEachStyledRun(for:theme:offset:_:)`, which
    /// checks first. Applying a stale result to edited storage can produce
    /// ranges outside the storage. The runs are ordered, don't overlap, and together cover the
    /// whole highlighted source, including plain text. Every run carries a
    /// `.font` and a `.foregroundColor` attribute, so applying all runs fully
    /// replaces earlier highlighting in that range. Applying them to plain text
    /// yields the same attributes as `attributedString(for:theme:)`.
    ///
    /// ```swift
    /// let block = storage.mutableString.substring(with: blockRange)
    /// let result = try Highlighter.shared.highlightStrict(block, as: "swift")
    /// storage.beginEditing()
    /// try result.forEachStyledRun(for: block, theme: .github, offset: blockRange.location) { range, attributes in
    ///     storage.setAttributes(attributes, range: range)
    /// }
    /// storage.endEditing()
    /// ```
    ///
    /// - Parameters:
    ///   - theme: The colors, font, and styles to apply.
    ///   - offset: A UTF-16 offset added to every reported range, typically
    ///     the location of the highlighted text inside the text storage.
    ///   - body: A closure that receives each run's range and attributes.
    public func forEachStyledRun(
        theme: HighlightTheme,
        offset: Int = 0,
        _ body: (NSRange, [NSAttributedString.Key: Any]) -> Void
    ) {
        forEachStyledRunUnchecked(theme: theme, offset: offset, body)
    }

    /// Reports themed attribute runs after checking the result against the
    /// text it is applied to.
    ///
    /// Behaves like `forEachStyledRun(theme:offset:_:)` but first validates
    /// that `code` is exactly the source this result was produced from, so a
    /// stale result is rejected instead of producing out-of-range runs.
    ///
    /// - Parameters:
    ///   - code: The text being restyled, as passed to the highlighter.
    ///   - theme: The colors, font, and styles to apply.
    ///   - offset: A UTF-16 offset added to every reported range.
    ///   - body: A closure that receives each run's range and attributes.
    /// - Throws: `TokenValidationError` if the source doesn't match. No run is
    ///   reported in that case.
    public func forEachStyledRun(
        for code: String,
        theme: HighlightTheme,
        offset: Int = 0,
        _ body: (NSRange, [NSAttributedString.Key: Any]) -> Void
    ) throws {
        try validateSource(code)
        forEachStyledRunUnchecked(theme: theme, offset: offset, body)
    }

    private func forEachStyledRunUnchecked(
        theme: HighlightTheme,
        offset: Int,
        _ body: (NSRange, [NSAttributedString.Key: Any]) -> Void
    ) {
        let styler = RunStyler(theme: theme)
        let end = analyzedUTF16Length ?? tokens.last.map { $0.range.location + $0.range.length } ?? 0
        var position = 0
        for token in tokens {
            if token.range.location > position {
                body(NSRange(location: offset + position, length: token.range.location - position), styler.baseAttributes)
            }
            var attributes = styler.baseAttributes
            if let overrides = styler.overrides(for: token) {
                attributes.merge(overrides) { _, new in new }
            }
            body(NSRange(location: offset + token.range.location, length: token.range.length), attributes)
            position = token.range.location + token.range.length
        }
        if end > position {
            body(NSRange(location: offset + position, length: end - position), styler.baseAttributes)
        }
    }
}

/// Resolves theme styles to attribute dictionaries, caching derived fonts.
private final class RunStyler {
    let theme: HighlightTheme
    let baseFont: HighlightFont
    let baseAttributes: [NSAttributedString.Key: Any]
    private var fontCache: [Int: HighlightFont] = [:]

    init(theme: HighlightTheme) {
        self.theme = theme
        baseFont = theme.font.resolved()
        baseAttributes = [.font: baseFont, .foregroundColor: theme.foregroundColor]
    }

    /// The attributes that differ from the base for a token, or `nil`.
    func overrides(for token: HighlightToken) -> [NSAttributedString.Key: Any]? {
        guard let style = theme.style(for: token) else { return nil }
        var attributes: [NSAttributedString.Key: Any] = [:]
        if let color = style.color {
            attributes[.foregroundColor] = color
        }
        if let background = style.background {
            attributes[.backgroundColor] = background
        }
        if style.underline {
            attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue
        }
        if style.bold || style.italic {
            let key = (style.bold ? 1 : 0) | (style.italic ? 2 : 0)
            let font = fontCache[key] ?? baseFont.withTraits(bold: style.bold, italic: style.italic)
            fontCache[key] = font
            attributes[.font] = font
        }
        return attributes.isEmpty ? nil : attributes
    }
}

extension HighlightFont {
    /// Returns a variant of this font with the requested traits, falling
    /// back to the original font when the variant does not exist.
    func withTraits(bold: Bool, italic: Bool) -> HighlightFont {
        #if canImport(UIKit)
        var traits = fontDescriptor.symbolicTraits
        if bold { traits.insert(.traitBold) }
        if italic { traits.insert(.traitItalic) }
        guard let descriptor = fontDescriptor.withSymbolicTraits(traits) else { return self }
        return HighlightFont(descriptor: descriptor, size: pointSize)
        #elseif canImport(AppKit)
        var traits = fontDescriptor.symbolicTraits
        if bold { traits.insert(.bold) }
        if italic { traits.insert(.italic) }
        let descriptor = fontDescriptor.withSymbolicTraits(traits)
        return HighlightFont(descriptor: descriptor, size: pointSize) ?? self
        #endif
    }
}

#endif
