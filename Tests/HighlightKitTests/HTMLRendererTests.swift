import Foundation
import Testing
import SwiftHighlight
import SwiftHighlightHTML

@Suite("HTML rendering") struct HTMLRendererTests {
    @Test func fragmentAndEscaping() throws {
        let source = "let x = \"</code><script>&😀\"\r\n"
        let result = try Highlighter().highlightStrict(source, as: "swift")
        let html = try HTMLHighlightRenderer().render(source, tokens: result.tokens)
        #expect(html.contains("&lt;/code&gt;&lt;script&gt;&amp;😀"))
        #expect(!html.contains("<script>"))
        #expect(html.contains("hljs-keyword"))
    }
    @Test func invalidRangesAndClassesFail() throws {
        let renderer = HTMLHighlightRenderer()
        let source = "a😀b"
        #expect(throws: TokenValidationError.self) { try renderer.render(source, tokens: [HighlightToken(range: NSRange(location: 2, length: 1), scopes: ["string"])]) }
        #expect(throws: TokenValidationError.self) { try renderer.render(source, tokens: [HighlightToken(range: NSRange(location: 0, length: 2), scopes: ["string"])]) }
        #expect(throws: HTMLHighlightRenderer.RenderError.self) { try renderer.codeBlock(source, tokens: [], language: "x\" onclick=\"bad") }
        #expect(throws: HTMLHighlightRenderer.RenderError.self) { try renderer.render(source, tokens: [HighlightToken(range: NSRange(location: 0, length: 1), scopes: ["x\" bad"])]) }
    }
    @Test func lineEndingsAndNull() throws {
        let renderer = HTMLHighlightRenderer()
        #expect(try renderer.render("a\r\nb", tokens: []) == "a&#13;\nb")
        #expect(throws: HTMLHighlightRenderer.RenderError.self) { try renderer.render("a\0b", tokens: []) }
    }
    @Test func unicodeScalarBoundariesArePreserved() throws {
        let source = "e\u{301}👩‍💻\r\n"
        let tokens = [
            HighlightToken(range: NSRange(location: 1, length: 1), scopes: ["mark"]),
            HighlightToken(range: NSRange(location: 4, length: 1), scopes: ["joiner"]),
        ]
        let html = try HTMLHighlightRenderer().render(source, tokens: tokens)
        #expect(html == "e<span class=\"hljs-mark\">\u{301}</span>👩<span class=\"hljs-joiner\">‍</span>💻&#13;\n")
        #expect(throws: TokenValidationError.self) {
            try HTMLHighlightRenderer().render(source, tokens: [HighlightToken(range: NSRange(location: 3, length: 1), scopes: ["x"])])
        }
    }
    @Test func unknownLanguageAndPlaintextDiffer() throws {
        let highlighter = Highlighter()
        #expect(throws: HighlightError.self) { try highlighter.highlightStrict("x", as: "not-a-language") }
        let plain = try highlighter.highlightStrict("x", as: "plaintext")
        #expect(plain.tokens.isEmpty)
    }
    @Test func dotAncestorClassesKeepTheFullScopeClass() throws {
        let source = "abc"
        let tokens = [
            HighlightToken(range: NSRange(location: 0, length: 1), scopes: ["title.function"]),
            HighlightToken(range: NSRange(location: 1, length: 1), scopes: ["title.function.invoke"]),
            HighlightToken(range: NSRange(location: 2, length: 1), scopes: ["string", "char.escape"]),
        ]
        let html = try HTMLHighlightRenderer().render(source, tokens: tokens)
        #expect(html == "<span class=\"hljs-title hljs-title-function\">a</span>"
            + "<span class=\"hljs-title hljs-title-function hljs-title-function-invoke\">b</span>"
            + "<span class=\"hljs-string\"><span class=\"hljs-char hljs-char-escape\">c</span></span>")
    }
    @Test func roleClassesAreOptInAndValidated() throws {
        let source = "x"
        let tokens = [HighlightToken(range: NSRange(location: 0, length: 1), scopes: ["meta", "unknown"])]
        #expect(try HTMLHighlightRenderer().render(source, tokens: tokens)
            == "<span class=\"hljs-meta\"><span class=\"hljs-unknown\">x</span></span>")
        #expect(try HTMLHighlightRenderer(roleClassPrefix: "vm-code-").render(source, tokens: tokens)
            == "<span class=\"hljs-meta\"><span class=\"hljs-unknown vm-code-meta\">x</span></span>")
        #expect(HTMLHighlightRenderer(roleClassPrefix: "r_").roleClassPrefix == "r_")
        #expect(HTMLHighlightRenderer().roleClassPrefix == nil)
        for prefix in ["", "bad prefix", "x\"y", "a.b"] {
            #expect(throws: HTMLHighlightRenderer.RenderError.invalidClass(prefix)) {
                try HTMLHighlightRenderer(roleClassPrefix: prefix).render(source, tokens: tokens)
            }
        }
        #expect(try HTMLHighlightRenderer(roleClassPrefix: "r-").codeBlock("", tokens: [], language: "swift")
            == "<pre><code class=\"language-swift\"></code></pre>")
    }
}
