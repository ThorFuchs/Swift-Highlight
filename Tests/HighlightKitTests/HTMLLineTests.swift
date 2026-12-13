import Foundation
import Testing
import SwiftHighlight
import SwiftHighlightHTML

@Suite("HTML lines")
struct HTMLLineTests {
    private let renderer = HTMLHighlightRenderer()

    @Test func everyLineIsWellFormedAndNumbered() throws {
        let source = "a = 1 /* x\ny */\nb\n"
        let result = Highlighter.shared.highlight(source, as: "javascript")
        let html = try renderer.renderLines(source, result: result)
        let lines = html.components(separatedBy: "\n")
        // The trailing empty line is left out.
        #expect(lines.count == 3)
        #expect(lines[0].hasPrefix("<span class=\"hl-line\" data-line-number=\"1\">"))
        #expect(lines[0].hasSuffix("<span class=\"hljs-comment\">/* x</span></span>"))
        #expect(lines[1] == "<span class=\"hl-line\" data-line-number=\"2\"><span class=\"hljs-comment\">y */</span></span>")
        #expect(lines[2] == "<span class=\"hl-line\" data-line-number=\"3\">b</span>")
        for line in lines {
            #expect(line.components(separatedBy: "<span").count == line.components(separatedBy: "</span>").count)
        }
    }

    @Test func decorationsAnchorsAndOffsets() throws {
        let source = "one\ntwo\nthree"
        let result = Highlighter.shared.highlight(source, as: "plaintext")
        let options = HTMLLineOptions(
            classPrefix: "c-",
            firstLineNumber: 40,
            decorations: CodeLineDecorations(highlightedLines: [2], diffMarkers: [2: .added, 3: .removed]),
            anchorPrefix: "L"
        )
        let html = try renderer.renderLines(source, result: result, options: options)
        #expect(html == """
        <span class="c-line" data-line-number="40" id="L40">one</span>
        <span class="c-line c-line-highlighted c-line-added" data-line-number="41" id="L41">two</span>
        <span class="c-line c-line-removed" data-line-number="42" id="L42">three</span>
        """)
    }

    @Test func blockWrapperAndUnnumberedLines() throws {
        let source = "x\r\ny"
        let result = Highlighter.shared.highlight(source, as: "plaintext")
        let block = try renderer.lineCodeBlock(
            source, result: result, language: "objective.c",
            options: HTMLLineOptions(showsLineNumbers: false)
        )
        #expect(block == "<pre class=\"hl-lines\"><code class=\"language-objective-c\"><span class=\"hl-line\">x</span>&#13;\n<span class=\"hl-line\">y</span></code></pre>")
        let numbered = try renderer.lineCodeBlock(source, result: result)
        #expect(numbered.hasPrefix("<pre class=\"hl-lines hl-numbered\"><code>"))
    }

    @Test func keepsTheTrailingLineWhenAsked() throws {
        let source = "a\n"
        let result = Highlighter.shared.highlight(source, as: "plaintext")
        let html = try renderer.renderLines(source, result: result, options: HTMLLineOptions(omitsTrailingEmptyLine: false))
        #expect(html == "<span class=\"hl-line\" data-line-number=\"1\">a</span>\n<span class=\"hl-line\" data-line-number=\"2\"></span>")
        // A source that is only empty keeps its one line.
        let empty = try renderer.renderLines("", result: Highlighter.shared.highlight("", as: "plaintext"))
        #expect(empty == "<span class=\"hl-line\" data-line-number=\"1\"></span>")
    }

    @Test func roleClassesAndEscapingCarryOver() throws {
        let source = "let s = \"<&>\""
        let result = Highlighter.shared.highlight(source, as: "swift")
        let html = try HTMLHighlightRenderer(roleClassPrefix: "r-").renderLines(source, result: result)
        #expect(html.contains("r-keyword"))
        #expect(html.contains("&lt;&amp;&gt;"))
    }

    @Test func rejectsUnsafeNames() {
        let result = Highlighter.shared.highlight("a", as: "plaintext")
        #expect(throws: HTMLHighlightRenderer.RenderError.invalidClass("a b")) {
            try renderer.renderLines("a", result: result, options: HTMLLineOptions(classPrefix: "a b"))
        }
        #expect(throws: HTMLHighlightRenderer.RenderError.invalidClass("\"x")) {
            try renderer.renderLines("a", result: result, options: HTMLLineOptions(anchorPrefix: "\"x"))
        }
        #expect(throws: HTMLHighlightRenderer.RenderError.invalidClass("c++")) {
            try renderer.lineCodeBlock("a", result: result, language: "c++")
        }
        #expect(throws: TokenValidationError.self) {
            try renderer.renderLines("b", result: result)
        }
        #expect(throws: HTMLHighlightRenderer.RenderError.invalidClass("pre{")) {
            try HTMLHighlightRenderer.lineStylesheet(containerSelector: "pre{")
        }
    }

    @Test func stylesheetUsesThePrefix() throws {
        let css = try HTMLHighlightRenderer.lineStylesheet(classPrefix: "c-", containerSelector: ".doc pre")
        #expect(css.contains(".doc pre.c-numbered .c-line::before { content: attr(data-line-number);"))
        #expect(css.contains(".doc pre.c-lines .c-line-added"))
        #expect(css.contains("user-select: none"))
    }

    @Test func parsesLineLists() {
        #expect(CodeLineDecorations.lineNumbers(from: "{1, 3-5}") == [1, 3, 4, 5])
        #expect(CodeLineDecorations.lineNumbers(from: "") == [])
        #expect(CodeLineDecorations.lineNumbers(from: "2") == [2])
        #expect(CodeLineDecorations.lineNumbers(from: "0") == nil)
        #expect(CodeLineDecorations.lineNumbers(from: "5-3") == nil)
        #expect(CodeLineDecorations.lineNumbers(from: "1,,2") == nil)
        #expect(CodeLineDecorations.lineNumbers(from: "a") == nil)
        #expect(CodeLineDecorations.lineNumbers(from: "1-2-3") == nil)
        #expect(CodeLineDecorations.lineNumbers(from: "1-999999") == nil)
        #expect(CodeLineDecorations().isEmpty)
        #expect(!CodeLineDecorations(diffMarkers: [1: .changed]).isEmpty)
    }
}
