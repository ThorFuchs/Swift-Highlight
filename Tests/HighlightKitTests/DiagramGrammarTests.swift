import Foundation
import Testing
@testable import SwiftHighlight

/// The original grammars for diagram and document languages: DOT and
/// PlantUML (Mermaid has its own suite). Expectations are hand-checked; no highlight.js reference exists.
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

    /// Markers, directives, comments, arrows, stereotypes and message labels.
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
            "operator:->", "punctuation::", "string:hello", "operator:-->", "punctuation::", "string:it's fine",
            "operator:->x", "operator:-[#red]->", "operator:-up->", "operator:..>", "operator:<|--", "operator:*--",
            "operator:--o", "section:== Phase 2 ==", "meta:@enduml",
        ])
    }

    /// Swimlanes, actions and conditions.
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
            "title:|Lane|", "keyword:start", "string::do this;", "keyword:if", "string:(ok?)", "keyword:then",
            "string:(yes)", "string:  :x-y;", "keyword:endif", "keyword:note", "keyword:left", "keyword:of",
            "keyword:stop",
        ])
    }

    /// Creole titles, members, crow's feet, C4 macros and component names.
    @Test func plantumlMembersRelationsAndC4() throws {
        let code = """
        title <b>Shop</b>\\nmodel
        class Order<T> {
          - id : UUID
          + {static} total(items : List) : Decimal
        }
        Customer ||--o{ Order : places
        Person(user, "User")
        Rel(user, shop, "Buys")
        [Web app] --> [API]
        """
        #expect(try Self.describe(code, as: "plantuml") == [
            "keyword:title", "string>tag:<b>", "string:Shop", "string>tag:</b>", "string>char.escape:\\n",
            "string:model", "keyword:class", "keyword:-", "type:UUID", "keyword:+", "meta:{static}",
            "title.function:total", "type:Decimal", "operator:||--o{", "punctuation::", "string:places",
            "built_in:Person", "string:\"User\"", "built_in:Rel", "string:\"Buys\"", "string:[Web app]",
            "operator:-->", "string:[API]",
        ])
    }

    /// Preprocessor variables and functions, and style blocks.
    @Test func plantumlPreprocessorAndStyle() throws {
        let code = """
        !$color = "#336699"
        !function $double($x)
        !return $x * 2
        !endfunction
        A -> B : %date()
        <style>
        node {
          BackgroundColor #EEF2FF
        }
        .done {
          LineColor red
        }
        @media (prefers-color-scheme: dark) {
        }
        </style>
        """
        #expect(try Self.describe(code, as: "plantuml") == [
            "meta:!$color ", "meta>operator:=", "meta: ", "meta>string:\"#336699\"", "meta:!function ",
            "meta>variable:$double", "meta:(", "meta>variable:$x", "meta:)", "meta:!return ", "meta>variable:$x",
            "meta: * ", "meta>number:2", "meta:!endfunction", "operator:->", "punctuation::", "string:%date()",
            "tag:<style>", "selector-tag:node", "attr:BackgroundColor", "number:#EEF2FF", "selector-class:.done",
            "attr:LineColor", "keyword:@media", "tag:</style>",
        ])
    }

    /// Mind map bullets, icons and stereotypes.
    @Test func plantumlMindmap() throws {
        let code = """
        @startmindmap
        * Root\\nline
        ** <&star> Idea <<done>>
        ***_ Note
        **< Left
        @endmindmap
        """
        #expect(try Self.describe(code, as: "plantuml") == [
            "meta:@startmindmap", "bullet:*", "char.escape:\\n", "bullet:**", "symbol:<&star>", "meta:<<done>>",
            "bullet:***_", "bullet:**<", "meta:@endmindmap",
        ])
    }

    /// Gantt tasks, separators, dates and constraints.
    @Test func plantumlGantt() throws {
        let code = """
        @startgantt
        Project starts 2026-03-02
        -- Build --
        [Design] as [D] lasts 5 days
        [Code] starts at [D]'s end and is colored in #FDE68A
        saturday are closed
        @endgantt
        """
        #expect(try Self.describe(code, as: "plantuml") == [
            "meta:@startgantt", "keyword:Project", "keyword:starts", "number:2026-03-02", "section:-- Build --",
            "string:[Design]", "keyword:as", "string:[D]", "keyword:lasts", "number:5", "keyword:days",
            "string:[Code]", "keyword:starts", "keyword:at", "string:[D]'s", "keyword:end", "keyword:and",
            "keyword:is", "keyword:colored", "keyword:in", "number:#FDE68A", "keyword:saturday", "keyword:are",
            "keyword:closed", "meta:@endgantt",
        ])
    }

    /// JSON data with a highlight path.
    @Test func plantumlJSON() throws {
        let code = """
        @startjson
        #highlight "a" / "b"
        {"a": {"b": [1, true, null]}, "c": "x"}
        @endjson
        """
        #expect(try Self.describe(code, as: "plantuml") == [
            "meta:@startjson", "keyword:#highlight", "string:\"a\" / \"b\"", "punctuation:{", "attr:\"a\"",
            "punctuation::", "punctuation:{", "attr:\"b\"", "punctuation::", "punctuation:[", "number:1",
            "punctuation:,", "literal:true", "punctuation:,", "literal:null", "punctuation:]},", "attr:\"c\"",
            "punctuation::", "string:\"x\"", "punctuation:}", "meta:@endjson",
        ])
    }

    /// YAML keys, bullets and comments.
    @Test func plantumlYAML() throws {
        let code = """
        @startyaml
        name: notes
        jobs:
          - run: make # build
        @endyaml
        """
        #expect(try Self.describe(code, as: "plantuml") == [
            "meta:@startyaml", "attr:name", "attr:jobs", "bullet:-", "attr:run", "comment:# build", "meta:@endyaml",
        ])
    }

    /// Salt containers and widgets.
    @Test func plantumlSalt() throws {
        let code = """
        @startsalt
        {+
          Login | "user"
          [X] Remember | (X) Yes
          [ OK ] | ^Pick^
        }
        @endsalt
        """
        #expect(try Self.describe(code, as: "plantuml") == [
            "meta:@startsalt", "keyword:{+", "punctuation:|", "string:\"user\"", "literal:[X]", "punctuation:|",
            "literal:(X)", "title:[ OK ]", "punctuation:|", "string:^Pick^", "keyword:}", "meta:@endsalt",
        ])
    }

    /// EBNF, embedded DOT and a Creole document.
    @Test func plantumlEBNFDotAndCreole() throws {
        let code = """
        @startebnf
        (* digits *)
        number = digit, { digit } ;
        @endebnf
        @startdot
        digraph { a -> b }
        @enddot
        @startcreole
        = Title
        * **bold** and //it// ""code""
        @endcreole
        """
        #expect(try Self.describe(code, as: "plantuml") == [
            "meta:@startebnf", "comment:(* digits *)", "title:number", "operator:=", "operator:,", "punctuation:{",
            "punctuation:}", "operator:;", "meta:@endebnf", "meta:@startdot", "keyword:digraph", "operator:->",
            "meta:@enddot", "meta:@startcreole", "section:= Title", "bullet:*", "strong:**bold**", "emphasis://it//",
            "code:\"\"code\"\"", "meta:@endcreole",
        ])
    }

    /// Ports and compass points.
    @Test func dotPorts() throws {
        let code = """
        digraph { a:p1:ne -> b:s; c:"x" -> d }
        """
        #expect(try Self.describe(code, as: "dot") == [
            "keyword:digraph", "symbol::p1:ne", "operator:->", "symbol::s", "string:\"x\"", "operator:->",
        ])
    }


    @Test func registrationRolesAndCommentStyles() throws {
        let highlighter = Highlighter()
        for (name, aliases) in [("dot", ["gv", "graphviz"]), ("plantuml", ["puml", "pu", "iuml", "wsd"])] {
            #expect(highlighter.hasLanguage(named: name))
            for alias in aliases {
                #expect(highlighter.canonicalLanguageName(for: alias) == name)
            }
        }
        #expect(try highlighter.highlightStrict("digraph { a -> b }", as: "dot").roleRuns().map(\.role)
            == [.keyword, .operator])
        #expect(try highlighter.highlightStrict("A -> B : hi", as: "plantuml").roleRuns().map(\.role)
            == [.operator, .punctuation, .string])
        #expect(CodeLineEditing.commentStyle(for: "dot") == .line("//"))
        #expect(CodeLineEditing.commentStyle(for: "plantuml") == .line("'"))
    }
}
