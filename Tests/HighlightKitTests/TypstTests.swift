import Foundation
import Testing
@testable import SwiftHighlight

@Suite("Typst grammar")
struct TypstTests {
    /// Returns "scope:text" for every token, for compact expectations.
    static func describe(_ code: String) throws -> [String] {
        let result = try Highlighter().highlightStrict(code, as: "typst")
        #expect(!result.illegal)
        let text = code as NSString
        return result.tokens.map { "\($0.scopes.joined(separator: ">")):\(text.substring(with: $0.range))" }
    }

    @Test func markup() throws {
        let code = """
        = Introduction <intro>
        Some *strong* and _emphasised_ text, see @intro and https://typst.app.
        - first item
        + numbered
        / Term: description
        Inline `raw` and \\# escaped. // comment
        """
        #expect(try Self.describe(code) == [
            "section:= Introduction ", "section>symbol:<intro>",
            "strong:*strong*", "emphasis:_emphasised_", "link:@intro", "link:https://typst.app",
            "bullet:-", "bullet:+", "bullet:/",
            "code:`raw`", "char.escape:\\#", "comment:// comment",
        ])
    }

    @Test func codeStatementsAndCalls() throws {
        let code = """
        #set text(font: "STIX Two Text", size: 11pt)
        #let total = 2 * 3.5em
        #show heading: it => [*#it.body*]
        #figure(image("logo.svg", width: 50%))[A caption]
        #x and #none
        """
        #expect(try Self.describe(code) == [
            "keyword:#set", "title.function.invoke:text", "attr:font", "string:\"STIX Two Text\"",
            "attr:size", "number:11pt",
            "keyword:#let", "operator:=", "number:2", "operator:*", "number:3.5em",
            "keyword:#show", "attr:heading", "operator:=>",
            "strong:*", "strong>variable:#it.body", "strong:*",
            "title.function.invoke:#figure", "title.function.invoke:image", "string:\"logo.svg\"",
            "attr:width", "number:50%",
            "variable:#x", "literal:#none",
        ])
    }

    @Test func keywordsInsideCodeBlocks() throws {
        let code = "#{\n  let n = 1 // one\n  if n > 0 { \"yes\" } else { none }\n}"
        #expect(try Self.describe(code) == [
            "keyword:let", "operator:=", "number:1", "comment:// one",
            "keyword:if", "operator:>", "number:0", "string:\"yes\"", "keyword:else", "literal:none",
        ])
    }

    @Test func nestedContentAndMath() throws {
        let code = "#box[_inner_ $x^2 + #y$] /* outer /* nested */ end */ $ sum_(i=1)^n i $"
        #expect(try Self.describe(code) == [
            "title.function.invoke:#box", "emphasis:_inner_",
            "formula:$x^2 + ", "formula>variable:#y", "formula:$",
            "comment:/* outer ", "comment>comment:/* nested */", "comment: end */",
            "formula:$ sum_(i=1)^n i $",
        ])
    }

    @Test func rawBlocksAreNotHighlightedInside() throws {
        let code = "```rust\nlet x = \"*not strong*\";\n```\nafter *bold*"
        #expect(try Self.describe(code) == [
            "code:```rust\nlet x = \"*not strong*\";\n```", "strong:*bold*",
        ])
    }

    @Test func unterminatedMarkupStaysOnItsLine() throws {
        #expect(try Self.describe("a *b\nc _d\n#let x = (1,\n2)\nplain") == [
            "strong:*b", "emphasis:_d", "keyword:#let", "operator:=", "number:1", "number:2",
        ])
        #expect(try Self.describe("snake_case_name and a_b") == [])
    }

    @Test func rolesAndRegistration() throws {
        let highlighter = Highlighter()
        #expect(highlighter.hasLanguage(named: "typst"))
        #expect(highlighter.hasLanguage(named: "typ"))
        let code = "= Title\n#let n = 1 // done"
        let result = try highlighter.highlightStrict(code, as: "typst")
        #expect(result.roleRuns().map(\.role) == [.section, .keyword, .operator, .number, .comment])
        // Typst is opt-in only: automatic detection never selects it.
        #expect(highlighter.highlightAuto(code).language != "typst")
    }
}
