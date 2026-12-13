import Foundation
import Testing
@testable import SwiftHighlight

/// The original grammars for diagram and document languages: DOT, PlantUML
/// and Typst. Expectations are hand-checked; no highlight.js reference exists.
@Suite("Diagram grammars")
struct DiagramGrammarTests {
    /// Returns "scope:text" for every token, for compact expectations.
    static func describe(_ code: String, as language: String) throws -> [String] {
        let result = try Highlighter().highlightStrict(code, as: language)
        #expect(!result.illegal)
        let text = code as NSString
        return result.tokens.map { "\($0.scopes.joined(separator: ">")):\(text.substring(with: $0.range))" }
    }

    @Test func dotGraph() throws {
        let code = """
        /* header */
        strict digraph G {
          // edges
          rankdir=LR; node [shape=box, color="#336699"]
          a -> b -> c [label="x\\"y", weight=2.5]
          Subgraph cluster_0 { b -- c }
          d [label=<<b>bold</b> text>]
        # preprocessor
          e [width=-.5]
        }
        """
        #expect(try Self.describe(code, as: "dot") == [
            "comment:/* header */", "keyword:strict", "keyword:digraph", "comment:// edges",
            "attr:rankdir", "keyword:node", "attr:shape", "attr:color", "string:\"#336699\"",
            "operator:->", "operator:->", "attr:label", "string:\"x\\\"y\"", "attr:weight", "number:2.5",
            "keyword:Subgraph", "operator:--", "attr:label", "string:<<b>bold</b> text>",
            "comment:# preprocessor", "attr:width", "number:-.5",
        ])
    }

    @Test func plantumlSequenceAndClass() throws {
        let code = """
        @startuml
        !theme plain
        ' a comment
        /' block
        comment '/
        participant Alice as A <<Human>>
        actor Bob #LightBlue
        A -> Bob : hello
        Bob --> A : it's fine
        A ->x Bob
        A -[#red]-> Bob
        A -up-> Bob
        A ..> Bob
        A <|-- Bob
        A *-- Bob
        A --o Bob
        == Phase 2 ==
        @enduml
        """
        #expect(try Self.describe(code, as: "plantuml") == [
            "meta:@startuml", "meta:!theme plain", "comment:' a comment", "comment:/' block\ncomment '/",
            "keyword:participant", "keyword:as", "meta:<<Human>>", "keyword:actor", "number:#LightBlue",
            "operator:->", "operator:-->", "operator:->x", "operator:-[#red]->", "operator:-up->",
            "operator:..>", "operator:<|--", "operator:*--", "operator:--o", "section:== Phase 2 ==",
            "meta:@enduml",
        ])
    }

    @Test func plantumlActivity() throws {
        let code = """
        |Lane|
        start
        :do this;
        if (ok?) then (yes)
          :x-y;
        endif
        note left of A: a - b
        stop
        """
        #expect(try Self.describe(code, as: "plantuml") == [
            "title:|Lane|", "keyword:start", "string::do this;", "keyword:if", "keyword:then",
            "string:  :x-y;", "keyword:endif", "keyword:note", "keyword:left", "keyword:of", "keyword:stop",
        ])
    }

    @Test func typstMarkup() throws {
        let code = """
        = Introduction
        Some *strong* and _emph_ text with $x^2 + 1$ and `raw`.
        - item <intro> see @intro, https://typst.app \\#
        /* outer /* inner */ still */ // line
        ```rust
        fn main() {}
        ```
        """
        #expect(try Self.describe(code, as: "typst") == [
            "section:= Introduction", "strong:*strong*", "emphasis:_emph_", "formula:$x^",
            "formula>number:2", "formula: + ", "formula>number:1", "formula:$", "code:`raw`",
            "bullet:-", "symbol:<intro>", "symbol:@intro", "link:https://typst.app", "char.escape:\\#",
            "comment:/* outer /* inner */ still */", "comment:// line", "code:```rust\nfn main() {}\n```",
        ])
    }

    @Test func typstCode() throws {
        let code = """
        #set page(width: 10cm, margin: 1.5em)
        #show heading: it => [
          #set text(blue)
          *#it.body*
        ]
        #let f(x) = {
          if x > 1 { "big" } else [small #x]
        }
        #text(fill: red)[Hello #name] and #figure(image("a.png"))
        $ sum_(i=0)^n #f(i) $
        """
        #expect(try Self.describe(code, as: "typst") == [
            "keyword:#set", "title.function.invoke:page", "attr:width", "number:10cm", "attr:margin",
            "number:1.5em", "keyword:#show", "attr:heading", "keyword:#set", "title.function.invoke:text",
            "strong:*#it.body*", "keyword:#let", "title.function.invoke:f", "keyword:if", "number:1",
            "string:\"big\"", "keyword:else", "variable:#x", "title.function.invoke:#text", "attr:fill",
            "variable:#name", "title.function.invoke:#figure", "title.function.invoke:image",
            "string:\"a.png\"", "formula:$ sum_(i=", "formula>number:0", "formula:)^n ",
            "formula>title.function.invoke:#f", "formula:(i) $",
        ])
    }

    @Test func registrationRolesAndCommentStyles() throws {
        let highlighter = Highlighter()
        for (name, aliases) in [("dot", ["gv", "graphviz"]), ("plantuml", ["puml", "pu"]), ("typst", ["typ"])] {
            #expect(highlighter.hasLanguage(named: name))
            for alias in aliases {
                #expect(highlighter.canonicalLanguageName(for: alias) == name)
            }
        }
        #expect(try highlighter.highlightStrict("digraph { a -> b }", as: "dot").roleRuns().map(\.role)
            == [.keyword, .operator])
        #expect(try highlighter.highlightStrict("A -> B : hi", as: "plantuml").roleRuns().map(\.role) == [.operator])
        #expect(try highlighter.highlightStrict("#let x = 1", as: "typst").roleRuns().map(\.role) == [.keyword, .number])
        #expect(CodeLineEditing.commentStyle(for: "dot") == .line("//"))
        #expect(CodeLineEditing.commentStyle(for: "typst") == .line("//"))
        #expect(CodeLineEditing.commentStyle(for: "plantuml") == .line("'"))
    }
}
