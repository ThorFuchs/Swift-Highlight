#if canImport(UIKit) || canImport(AppKit)
public import SwiftHighlight
import Foundation
#if canImport(UIKit)
public import UIKit
#elseif canImport(AppKit)
public import AppKit
#endif

extension HighlightColor {
    /// Creates a platform color from a platform-neutral `CodeColor`.
    public convenience init(_ color: CodeColor) {
        self.init(
            red: CGFloat(color.red) / 255,
            green: CGFloat(color.green) / 255,
            blue: CGFloat(color.blue) / 255,
            alpha: CGFloat(color.alpha) / 255
        )
    }
}

extension ScopeStyle {
    /// Creates a scope style from a platform-neutral `CodeStyle`.
    public init(_ style: CodeStyle) {
        self.init(
            color: style.color.map(HighlightColor.init),
            background: style.background.map(HighlightColor.init),
            bold: style.bold,
            italic: style.italic,
            underline: style.underline
        )
    }
}

extension HighlightTheme {
    /// Creates a role-based theme from a platform-neutral palette.
    ///
    /// The theme styles text by `CodeRole`, like CSS generated from the same
    /// palette with `CodePalette.stylesheet(roleClassPrefix:containerSelector:)`
    /// in `SwiftHighlightHTML`, so attributed text and HTML match.
    ///
    /// - Parameters:
    ///   - palette: The colors and traits per role.
    ///   - font: The code font.
    public init(palette: CodePalette, font: FontSpec = FontSpec()) {
        var roleStyles: [CodeRole: ScopeStyle] = [:]
        for (role, style) in palette.roles {
            roleStyles[role] = ScopeStyle(style)
        }
        self.init(
            foregroundColor: HighlightColor(palette.foreground),
            backgroundColor: HighlightColor(palette.background),
            font: font,
            roleStyles: roleStyles
        )
    }

    /// Creates a theme that follows the system appearance from a light and a
    /// dark palette.
    ///
    /// - Parameters:
    ///   - palette: The light and dark palettes.
    ///   - font: The code font.
    public init(palette: AdaptiveCodePalette, font: FontSpec = FontSpec()) {
        self = .adaptive(
            light: HighlightTheme(palette: palette.light, font: font),
            dark: HighlightTheme(palette: palette.dark, font: font)
        )
    }
}
#endif
