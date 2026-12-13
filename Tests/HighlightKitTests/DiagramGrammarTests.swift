import Foundation
import Testing
@testable import SwiftHighlight

/// The original grammars for diagram and document languages: DOT and
/// PlantUML. Expectations are hand-checked; no highlight.js reference exists.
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

    @Test func registrationRolesAndCommentStyles() throws {
        let highlighter = Highlighter()
        for (name, aliases) in [("dot", ["gv", "graphviz"]), ("plantuml", ["puml", "pu"])] {
            #expect(highlighter.hasLanguage(named: name))
            for alias in aliases {
                #expect(highlighter.canonicalLanguageName(for: alias) == name)
            }
        }
        #expect(try highlighter.highlightStrict("digraph { a -> b }", as: "dot").roleRuns().map(\.role)
            == [.keyword, .operator])
        #expect(try highlighter.highlightStrict("A -> B : hi", as: "plantuml").roleRuns().map(\.role) == [.operator])
        #expect(CodeLineEditing.commentStyle(for: "dot") == .line("//"))
        #expect(CodeLineEditing.commentStyle(for: "plantuml") == .line("'"))
    }
}
