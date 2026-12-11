#if canImport(UIKit) || canImport(AppKit)
import Foundation
import Testing
@testable import SwiftHighlight
@testable import SwiftHighlightApple
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Apple-rendering regression tests for the 1.2.1 fixes.
@Suite("1.2.1 Apple regressions")
struct AppleRegressionTests121 {
    private func token(_ scopes: String...) -> HighlightToken {
        HighlightToken(range: NSRange(location: 0, length: 1), scopes: scopes)
    }

    @Test func styleCascadesLikeCSS() {
        let theme = HighlightTheme(
            foregroundColor: .black,
            backgroundColor: .white,
            styles: [
                "section": ScopeStyle(color: .blue, bold: true),
                "emphasis": ScopeStyle(italic: true),
                "string": ScopeStyle(color: .green),
            ]
        )
        // An inner style without a color inherits the outer color, and
        // traits combine.
        let inner = theme.style(for: token("section", "emphasis"))
        #expect(inner?.color == .blue)
        #expect(inner?.bold == true)
        #expect(inner?.italic == true)
        // The innermost color wins.
        #expect(theme.style(for: token("section", "string"))?.color == .green)
        #expect(theme.style(for: token("section", "string"))?.bold == true)
        #expect(theme.style(for: token("unknown")) == nil)
    }

    @Test func roleStylesFillUnsetAttributes() {
        var theme = HighlightTheme(foregroundColor: .black, backgroundColor: .white,
                                   styles: ["keyword": ScopeStyle(bold: true)])
        theme.roleStyles = [.keyword: ScopeStyle(color: .red)]
        let style = theme.style(for: token("keyword"))
        #expect(style?.color == .red)
        #expect(style?.bold == true)
    }

    @Test func themesAreEquatable() {
        #expect(HighlightTheme.githubLight == HighlightTheme.githubLight)
        #expect(HighlightTheme.githubLight != HighlightTheme.githubDark)
        var larger = HighlightTheme.githubLight
        larger.font.size += 1
        #expect(larger != HighlightTheme.githubLight)
    }

    @Test func validatedStyledRunsRejectStaleResults() throws {
        let code = "let x = 1"
        let result = try Highlighter.shared.highlightStrict(code, as: "swift")
        var runs = 0
        try result.forEachStyledRun(for: code, theme: .githubLight) { _, _ in runs += 1 }
        #expect(runs > 0)
        var staleRuns = 0
        #expect(throws: TokenValidationError.self) {
            try result.forEachStyledRun(for: "let", theme: .githubLight) { _, _ in staleRuns += 1 }
        }
        #expect(staleRuns == 0)
    }

    #if canImport(AppKit) && !canImport(UIKit)
    @Test func oneSidedAdaptiveColorUsesTheOtherForeground() throws {
        let lightForeground = HighlightColor(red: 0.1, green: 0.1, blue: 0.1, alpha: 1)
        let darkForeground = HighlightColor(red: 0.9, green: 0.9, blue: 0.9, alpha: 1)
        let darkOnly = HighlightColor(red: 0.2, green: 0.9, blue: 0.2, alpha: 1)
        let light = HighlightTheme(foregroundColor: lightForeground, backgroundColor: .white, styles: [:])
        let dark = HighlightTheme(foregroundColor: darkForeground, backgroundColor: .black,
                                  styles: ["only-dark": ScopeStyle(color: darkOnly)])
        let merged = HighlightTheme.adaptive(light: light, dark: dark)
        let color = try #require(merged.styles["only-dark"]?.color)
        func resolved(_ name: NSAppearance.Name) -> NSColor? {
            var result: NSColor?
            NSAppearance(named: name)?.performAsCurrentDrawingAppearance {
                result = NSColor(cgColor: color.cgColor)?.usingColorSpace(.sRGB)
            }
            return result
        }
        let inLight = try #require(resolved(.aqua))
        let inDark = try #require(resolved(.darkAqua))
        #expect(abs(inLight.greenComponent - 0.1) < 0.02)
        #expect(abs(inDark.greenComponent - 0.9) < 0.02)
        #expect(abs(inDark.redComponent - 0.2) < 0.02)
    }
    #endif
}
#endif
