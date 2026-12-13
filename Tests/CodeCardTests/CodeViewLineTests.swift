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

    @Test func assignsSourceLinesToLaidOutLines() {
        // "a" wraps onto two laid-out lines, then an empty line, then "b".
        let owners = CodeLineLayout.assign([0, 0, nil, 2, nil])
        #expect(owners.map(\.line) == [0, 0, 1, 2, 3])
        #expect(owners.map(\.isStart) == [true, false, true, true, true])
        #expect(CodeLineLayout.assign([]).isEmpty)
        #expect(CodeLineLayout.assign([nil, nil]).map(\.line) == [0, 1])
    }

    @Test func gutterWidthGrowsWithDigitsAndMarkers() {
        let font = HighlightTheme.github.font.resolved()
        let none = CodeGutterMetrics.width(font: font, widestNumber: nil, showsMarkers: false)
        let two = CodeGutterMetrics.width(font: font, widestNumber: 42, showsMarkers: false)
        let four = CodeGutterMetrics.width(font: font, widestNumber: 1_042, showsMarkers: false)
        let marked = CodeGutterMetrics.width(font: font, widestNumber: 42, showsMarkers: true)
        #expect(none == 0)
        #expect(two > 0)
        #expect(four > two)
        #expect(marked > two)
    }

    @Test func selectableLinesDrawTheGutter() throws {
        guard #available(macOS 27, *) else { return }
        let source = (1...6).map { "let value\($0) = \($0)" }.joined(separator: "\n")
        let view = CodeView(source, language: "swift")
            .codeLineNumbers()
            .codeHighlightedLines([2])
            .frame(width: 400, alignment: .leading)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 1
        let image = try #require(renderer.cgImage)
        let font = HighlightTheme.github.font.resolved()
        let gutter = Int(CodeGutterMetrics.width(font: font, widestNumber: 6, showsMarkers: false))
        // Line numbers draw opaque pixels inside the gutter.
        let bitmap = NSBitmapImageRep(cgImage: image)
        var inked = 0
        for y in 0..<bitmap.pixelsHigh {
            for x in 0..<min(gutter, bitmap.pixelsWide) {
                if let color = bitmap.colorAt(x: x, y: y), color.alphaComponent > 0 { inked += 1 }
            }
        }
        #expect(inked > 20)
        #expect(image.height > 50)
    }

    @Test func joinsLinesIntoOneText() throws {
        guard #available(macOS 27, *) else { return }
        let lines = ["a", "", "b"].map { AttributedString($0) }
        let text = CodeLineLayout.text(lines, separator: AttributedString("\n"))
        let renderer = ImageRenderer(content: text.frame(width: 100, alignment: .leading))
        renderer.scale = 1
        let single = ImageRenderer(content: Text("a").frame(width: 100, alignment: .leading))
        single.scale = 1
        let joined = try #require(renderer.cgImage)
        let one = try #require(single.cgImage)
        // Three lines, including the empty one, are laid out.
        #expect(joined.height >= one.height * 3 - 2)
    }

    @Test func copiesToThePasteboard() {
        CodeClipboard.copy("copied code")
        #expect(NSPasteboard.general.string(forType: .string) == "copied code")
    }
}
#endif
