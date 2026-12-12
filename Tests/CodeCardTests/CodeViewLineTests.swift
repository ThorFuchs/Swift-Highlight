#if os(macOS) && canImport(SwiftUI)
import AppKit
import SwiftUI
import Testing
import SwiftHighlight
import SwiftHighlightApple
@testable import SwiftHighlightSwiftUI

@Suite("CodeView lines")
@MainActor
struct CodeViewLineTests {
    @Test func splitsStyledTextIntoLinesWithoutTerminators() throws {
        let source = "let a = 1 /* x\r\ny */\n\nlet b = 2\n"
        let result = try Highlighter.shared.highlightStrict(source, as: "swift")
        let lines = try CodeRenderer.swiftUILines(result, source: source, theme: .github)
        #expect(lines.map { String($0.characters) } == ["let a = 1 /* x", "y */", "", "let b = 2", ""])
        // Styling survives the split: the comment's second half keeps its color.
        let whole = try CodeRenderer.swiftUIText(result, source: source, theme: .github)
        let commentColor = whole.runs.first { String(whole[$0.range].characters) == "/* x\r\ny */" }?.swiftUI.foregroundColor
        #expect(commentColor != nil)
        #expect(lines[1].runs.first?.swiftUI.foregroundColor == commentColor)
    }

    @Test func plainLinesMatchTheSource() {
        let lines = CodeRenderer.plainLines("a\nb\u{2028}c", theme: .github)
        #expect(lines.map { String($0.characters) } == ["a", "b", "c"])
    }

    @Test func renderReturnsLinesOnlyWhenAsked() async throws {
        let base = CodeRenderKey(source: "a\nb", language: "plaintext", theme: .github, budget: nil)
        let whole = try #require(await CodeRenderer.render(base))
        #expect(whole.lines.isEmpty)
        #expect(whole.language == "plaintext")
        var split = base
        split.splitsLines = true
        let lines = try #require(await CodeRenderer.render(split))
        #expect(lines.lines.count == 2)
        // Auto-detection reports the detected language.
        let detected = try #require(await CodeRenderer.render(CodeRenderKey(
            source: "#include <stdio.h>\nint main(void) { return 0; }", language: nil, theme: .github, budget: nil
        )))
        #expect(detected.language != nil)
        // An unknown language fails instead of guessing.
        #expect(await CodeRenderer.render(CodeRenderKey(source: "x", language: "no-such", theme: .github, budget: nil)) == nil)
    }

    @Test func decoratedRowsRender() throws {
        let view = CodeView("let a = 1\nlet b = 2\nlet c = 3", language: "swift")
            .codeLineNumbers(startingAt: 98)
            .codeLineDecorations(CodeLineDecorations(highlightedLines: [1], diffMarkers: [2: .added, 3: .removed]))
            .codeHighlightedLines([2])
            .codeLineWrapping(false)
            .codeCopyButton()
            .codeLanguageLabel()
            .frame(width: 400)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 1
        let image = try #require(renderer.nsImage)
        #expect(image.size.width == 400)
        #expect(image.size.height > 40)

        let plain = ImageRenderer(content: CodeView("let a = 1\nlet b = 2\nlet c = 3", language: "swift").frame(width: 400))
        plain.scale = 1
        #expect(try #require(plain.nsImage).size.height > 30)
    }

    @Test func lineStylesCoverEveryMarker() {
        let signs = CodeLineDecorations.DiffMarker.allCases.map(CodeLineStyle.sign)
        #expect(signs == ["+", "\u{2212}", "~"])
        #expect(CodeLineDecorations.DiffMarker.allCases.map(CodeLineStyle.accessibilityLabel) == ["Added", "Removed", "Changed"])
        #expect(CodeLineStyle.background(highlighted: false, marker: nil, foreground: .black) == .clear)
        #expect(CodeLineStyle.background(highlighted: true, marker: nil, foreground: .black) != .clear)
        #expect(CodeLineStyle.background(highlighted: true, marker: .added, foreground: .black)
            == CodeLineStyle.color(.added).opacity(0.15))
    }

    @Test func copiesToThePasteboard() {
        CodeClipboard.copy("copied code")
        #expect(NSPasteboard.general.string(forType: .string) == "copied code")
    }
}
#endif
