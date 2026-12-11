import Foundation
import Testing
import SwiftHighlight
import SwiftHighlightHTML
import SwiftHighlightThemes

@Suite("Palettes")
struct PaletteTests {
    @Test func colorsParseAndPrintHex() throws {
        #expect(CodeColor(hex: "#d73a49") == CodeColor(rgb: 0xD73A49))
        #expect(CodeColor(hex: "abc")?.hex == "#aabbcc")
        #expect(CodeColor(hex: "#11223344") == CodeColor(red: 0x11, green: 0x22, blue: 0x33, alpha: 0x44))
        #expect(CodeColor(hex: "#11223344")?.hex == "#11223344")
        for invalid in ["", "#12", "#12345", "red", "#ggg", "#1234567"] {
            #expect(CodeColor(hex: invalid) == nil, "\(invalid)")
        }
    }

    @Test func builtInPalettesAreCompleteAndDistinct() {
        let names = CodePalette.builtIn.map(\.name)
        #expect(names.count == 13)
        #expect(Set(names).count == names.count)
        for palette in CodePalette.builtIn {
            #expect(palette.foreground != palette.background, "\(palette.name)")
            for role in [CodeRole.keyword, .string, .comment, .function] {
                #expect(palette.roles[role]?.color != nil, "\(palette.name) lacks \(role)")
            }
            #expect(palette.roles[.plain] == nil)
        }
        #expect(CodePalette.githubLight.color(for: .keyword) == CodeColor(rgb: 0xD73A49))
        #expect(CodePalette.githubLight.style(for: .deletion).background == CodeColor(rgb: 0xFFEEF0))
        #expect(CodePalette.githubLight.color(for: .plain) == CodePalette.githubLight.foreground)
    }

    @Test func paletteJSONRoundTripsWithStableBytes() throws {
        for palette in CodePalette.builtIn {
            let data = try palette.jsonData()
            #expect(try CodePalette(jsonData: data) == palette)
            #expect(try palette.jsonData() == data)
        }
        let text = String(decoding: try CodePalette.githubLight.jsonData(), as: UTF8.self)
        #expect(text.contains(#""keyword""#) && text.contains(##""#d73a49""##))
        let pair = AdaptiveCodePalette(light: .githubLight, dark: .githubDark)
        #expect(try AdaptiveCodePalette(jsonData: pair.jsonData(indentation: nil)) == pair)
    }

    @Test func paletteJSONRejectsInvalidColors() {
        let json = ##"{"name":"x","isDark":false,"foreground":"nope","background":"#ffffff","roles":{}}"##
        #expect(throws: (any Error).self) { try CodePalette(jsonData: Data(json.utf8)) }
    }

    @Test func stylesheetMatchesRoleClasses() throws {
        let css = try CodePalette.githubLight.stylesheet(roleClassPrefix: "vm-code-", containerSelector: ".code")
        #expect(css.hasPrefix(".code { color: #24292e; background-color: #ffffff; }\n"))
        #expect(css.contains(".code .vm-code-keyword { color: #d73a49; }"))
        #expect(css.contains(".code .vm-code-section { color: #005cc5; font-weight: bold; }"))
        #expect(css.contains(".code .vm-code-deletion { color: #b31d28; background-color: #ffeef0; }"))
        #expect(css.contains(".code .vm-code-plain { color: inherit; }"))
        // Every role class the renderer can emit for this source has a rule
        // or inherits.
        let source = "func f() { return \"x\" } // c"
        let html = try HTMLHighlightRenderer(roleClassPrefix: "vm-code-")
            .render(source, result: Highlighter().highlightStrict(source, as: "swift"))
        for role in CodeRole.allCases where html.contains("vm-code-\(role.rawValue)\"") {
            #expect(css.contains(".vm-code-\(role.rawValue) {"), "\(role)")
        }
    }

    @Test func adaptiveStylesheetHasDarkBlock() throws {
        var dark = CodePalette.githubDark
        dark.roles[.quote] = nil
        let css = try AdaptiveCodePalette(light: .githubLight, dark: dark).stylesheet(roleClassPrefix: "r-")
        let parts = css.components(separatedBy: "@media (prefers-color-scheme: dark) {")
        #expect(parts.count == 2)
        #expect(parts[1].contains("  .hljs { color: #c9d1d9; background-color: #0d1117; }"))
        #expect(parts[1].contains(".hljs .r-quote { color: inherit;"))
        #expect(css.hasSuffix("}\n"))
    }

    @Test func stylesheetRejectsUnsafeInput() {
        for prefix in ["", "a b", "x\"", "a.b"] {
            #expect(throws: HTMLHighlightRenderer.RenderError.invalidClass(prefix)) {
                try CodePalette.githubLight.stylesheet(roleClassPrefix: prefix)
            }
        }
        for selector in ["", ".a{}", "</style>", ".a;b", "@media", ".a\n.b"] {
            #expect(throws: HTMLHighlightRenderer.RenderError.invalidClass(selector)) {
                try CodePalette.githubLight.stylesheet(roleClassPrefix: "r-", containerSelector: selector)
            }
        }
    }

    @Test func vsCodeThemeImportMatchesMostSpecificRule() throws {
        let theme = ##"""
        {
          // A JSONC theme with comments and trailing commas.
          "name": "Sample",
          "type": "dark",
          "colors": { "editor.foreground": "#cccccc", "editor.background": "#1e1e1e", },
          "tokenColors": [
            { "settings": { "foreground": "#eeeeee" } },
            { "scope": "keyword", "settings": { "foreground": "#569cd6" } },
            { "scope": ["keyword.control", "storage"], "settings": { "foreground": "#c586c0", "fontStyle": "bold" } },
            { "scope": "keyword.operator", "settings": { "foreground": "#d4d4d4" } },
            { "scope": "string", "settings": { "foreground": "#ce9178" } },
            /* block comment */
            { "scope": "comment", "settings": { "foreground": "#6a9955", "fontStyle": "italic" } },
            { "scope": "source.js entity.name.function", "settings": { "foreground": "#dcdcaa" } },
            { "scope": "markup.inserted", "settings": { "foreground": "#b5cea8", "background": "#00ff0022" } },
            { "scope": "string", "settings": { "foreground": "#ce9179" } },
          ],
        }
        """##
        let palette = try CodePalette(vsCodeTheme: Data(theme.utf8))
        #expect(palette.name == "Sample")
        #expect(palette.isDark)
        #expect(palette.foreground == CodeColor(rgb: 0xCCCCCC))
        #expect(palette.background == CodeColor(rgb: 0x1E1E1E))
        #expect(palette.roles[.keyword] == CodeStyle(color: CodeColor(rgb: 0xC586C0), bold: true))
        #expect(palette.color(for: .operator) == CodeColor(rgb: 0xD4D4D4))
        #expect(palette.color(for: .string) == CodeColor(rgb: 0xCE9179)) // later rule wins a tie
        #expect(palette.roles[.comment]?.italic == true)
        #expect(palette.color(for: .function) == CodeColor(rgb: 0xDCDCAA))
        #expect(palette.roles[.addition]?.background == CodeColor(red: 0, green: 255, blue: 0, alpha: 0x22))
        #expect(palette.roles[.number] == nil)
        // A string containing comment-like text survives JSONC stripping.
        let tricky = ##"{"name": "a // b /* c */", "tokenColors": [{"scope": "string", "settings": {"foreground": "#010203"}}]}"##
        #expect(try CodePalette(vsCodeTheme: Data(tricky.utf8)).name == "a // b /* c */")
    }

    @Test func vsCodeThemeImportRejectsNonThemes() {
        #expect(throws: ThemeImportError.notATheme) { try CodePalette(vsCodeTheme: Data("[1, 2]".utf8)) }
        #expect(throws: ThemeImportError.notATheme) { try CodePalette(vsCodeTheme: Data("{}".utf8)) }
        let badColor = #"{"tokenColors": [{"scope": "string", "settings": {"foreground": "blue"}}]}"#
        #expect(throws: ThemeImportError.invalidColor("blue")) { try CodePalette(vsCodeTheme: Data(badColor.utf8)) }
    }
}
