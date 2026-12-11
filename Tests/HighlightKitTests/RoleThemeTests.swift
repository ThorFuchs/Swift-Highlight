#if canImport(UIKit) || canImport(AppKit)
import Foundation
import Testing
@testable import SwiftHighlight
@testable import SwiftHighlightApple

@Suite("Role themes and styled runs")
struct RoleThemeTests {
    private static func color(_ index: Int) -> HighlightColor {
        HighlightColor(red: CGFloat(index) / 32, green: 0.5, blue: 0.25, alpha: 1)
    }

    @Test func roleThemeStylesByRole() throws {
        let theme = HighlightTheme(
            foregroundColor: .black,
            backgroundColor: .white,
            roleStyles: [.function: ScopeStyle(color: .red), .keyword: ScopeStyle(bold: true)]
        )
        #expect(theme.styles.isEmpty)
        let token = HighlightToken(range: NSRange(location: 0, length: 1), scopes: ["title.function.invoke"])
        #expect(theme.style(for: token)?.color == .red)
        #expect(theme.style(for: .keyword)?.bold == true)
        #expect(theme.style(for: HighlightToken(range: NSRange(location: 0, length: 1), scopes: ["subst"])) == nil)
    }

    @Test func scopeStylesTakePrecedenceOverRoleStyles() {
        var theme = HighlightTheme(foregroundColor: .black, backgroundColor: .white, styles: ["title.function": ScopeStyle(color: .blue)])
        theme.roleStyles = [.function: ScopeStyle(color: .red), .type: ScopeStyle(color: .green)]
        #expect(theme.style(for: HighlightToken(range: NSRange(location: 0, length: 1), scopes: ["title.function"]))?.color == .blue)
        #expect(theme.style(for: HighlightToken(range: NSRange(location: 0, length: 1), scopes: ["built_in"]))?.color == .green)
    }

    /// A scope-keyed theme that assigns each table scope its role's color
    /// resolves every fixture token exactly like the role table.
    @Test func scopeLookupAndRoleTableAgree() throws {
        var roleColors: [CodeRole: HighlightColor] = [:]
        for (index, role) in CodeRole.allCases.enumerated() { roleColors[role] = Self.color(index) }
        var styles: [HighlightScope: ScopeStyle] = [:]
        for (scope, role) in CodeRole.scopeTable { styles[HighlightScope(scope)] = ScopeStyle(color: roleColors[role]) }
        let scopeTheme = HighlightTheme(foregroundColor: .black, backgroundColor: .white, styles: styles)
        let highlighter = Highlighter()
        for fixture in FidelityTests.fixtures {
            let code = try String(contentsOf: fixture.codeURL, encoding: .utf8)
            for token in highlighter.highlight(code, as: fixture.language).tokens {
                let resolves = token.scopes.contains { CodeRole.role(forScope: $0) != nil }
                let expected = resolves ? roleColors[token.role] : nil
                #expect(scopeTheme.style(for: token)?.color == expected, "\(fixture.testDescription) \(token.scopes)")
            }
        }
    }

    @Test func styledRunsReproduceAttributedString() throws {
        let code = "let s = \"a\\(b + 1)c\" // done\nfunc f() {}\n"
        let result = try Highlighter.shared.highlightStrict(code, as: "swift")
        for theme in [HighlightTheme.githubLight, .xcodeDark, HighlightTheme(foregroundColor: .black, backgroundColor: .white, roleStyles: [.keyword: ScopeStyle(color: .red, bold: true), .comment: ScopeStyle(italic: true)])] {
            let expected = try result.attributedString(for: code, theme: theme)
            let applied = NSMutableAttributedString(string: code)
            var covered = 0
            result.forEachStyledRun(theme: theme) { range, attributes in
                #expect(range.location == covered)
                #expect(attributes[.font] != nil && attributes[.foregroundColor] != nil)
                covered = range.location + range.length
                applied.setAttributes(attributes, range: range)
            }
            #expect(covered == (code as NSString).length)
            #expect(applied.isEqual(to: expected))
        }
    }

    @Test func styledRunsHonorOffset() throws {
        let prefix = "## Heading\n"
        let block = "x = 1"
        let result = try Highlighter.shared.highlightStrict(block, as: "python")
        var ranges: [NSRange] = []
        result.forEachStyledRun(theme: .github, offset: (prefix as NSString).length) { range, _ in ranges.append(range) }
        #expect(ranges.first?.location == (prefix as NSString).length)
        #expect(ranges.last.map { $0.location + $0.length } == (prefix + block as NSString).length)
        var empty = 0
        try Highlighter.shared.highlightStrict("", as: "python").forEachStyledRun(theme: .github) { _, _ in empty += 1 }
        #expect(empty == 0)
    }

    @Test func attributedTextMatchesSource() throws {
        let code = "print(\"hé😀\")"
        let result = try Highlighter.shared.highlightStrict(code, as: "python")
        let text = try result.attributedText(for: code, theme: .github)
        #expect(String(text.characters) == code)
        #expect(throws: TokenValidationError.self) { try result.attributedText(for: "other", theme: .github) }
    }

    @Test func adaptiveThemeCombinesRoleStyles() {
        let light = HighlightTheme(foregroundColor: .black, backgroundColor: .white, roleStyles: [.keyword: ScopeStyle(color: .red, bold: true)])
        let dark = HighlightTheme(foregroundColor: .white, backgroundColor: .black, roleStyles: [.string: ScopeStyle(color: .green)])
        let theme = HighlightTheme.adaptive(light: light, dark: dark)
        #expect(Set(theme.roleStyles.keys) == [.keyword, .string])
        #expect(theme.roleStyles[.keyword]?.bold == true)
        // A one-sided color adapts: dark-only green, light foreground otherwise.
        #expect(theme.roleStyles[.string]?.color != nil)
        #expect(theme.roleStyles[.string]?.color != .green)
    }
}
#endif
