import Foundation
import Testing
@testable import SwiftHighlight

/// The original Mermaid grammar. Expectations are hand-checked; no
/// highlight.js reference exists.
@Suite("Mermaid grammar")
struct MermaidTests {
    /// Returns "scope:text" for every token, for compact expectations.
    static func describe(_ code: String) throws -> [String] {
        let result = try Highlighter().highlightStrict(code, as: "mermaid")
        #expect(!result.illegal)
        let text = code as NSString
        return result.tokens.map { "\($0.scopes.joined(separator: ">")):\(text.substring(with: $0.range))" }
    }

    /// Directives, shapes, link text, style properties and class shorthands.
    @Test func flowchart() throws {
        let code = """
        %%{init: {'theme': 'dark'}}%%
        flowchart LR
          A[Start] -->|yes| B(Do it) %% note
          B -.-> C{Ok?}
          C ==> D((End))
          C --- E>Flag]
          click A href "https://example.com"
          style A fill:#f9f,stroke:#333
          A:::warm --> B
          subgraph one
          end
        """
        #expect(try Self.describe(code) == [
            "meta:%%{init: {'theme': 'dark'}}%%", "keyword:flowchart", "literal:LR", "string:[Start]",
            "operator:-->", "string:|yes|", "string:(Do it)", "comment:%% note", "operator:-.->", "string:{Ok?}",
            "operator:==>", "string:((End))", "operator:---", "string:>Flag]", "keyword:click", "keyword:href",
            "string:\"https://example.com\"", "keyword:style", "attr:fill", "number:#f9f", "attr:stroke",
            "number:#333", "selector-class::::warm", "operator:-->", "keyword:subgraph", "keyword:end",
        ])
    }

    /// Messages, lost messages and message and note text.
    @Test func sequenceDiagram() throws {
        let code = """
        sequenceDiagram
          participant Alice
          Alice->>John: Hello
          John-->>Alice: Hi
          Alice-)John: async
          Alice-xJohn: lost
          loop Every 5 min
          end
          Note right of John: re-export
        """
        #expect(try Self.describe(code) == [
            "keyword:sequenceDiagram", "keyword:participant", "operator:->>", "punctuation::", "string:Hello",
            "operator:-->>", "punctuation::", "string:Hi", "operator:-)", "punctuation::", "string:async",
            "operator:-x", "punctuation::", "string:lost", "keyword:loop", "number:5", "keyword:end", "keyword:Note",
            "keyword:right", "keyword:of", "punctuation::", "string:re-export",
        ])
    }

    /// Class relation links.
    @Test func classLinks() throws {
        let code = """
        classDiagram
          Animal <|-- Duck
          Duck *-- Egg
          Duck o-- Pond
          A ..> B
          C ..|> D
        """
        #expect(try Self.describe(code) == [
            "keyword:classDiagram", "operator:<|--", "operator:*--", "operator:o--", "operator:..>", "operator:..|>",
        ])
    }

    /// ER cardinalities and relationship labels.
    @Test func entityLinks() throws {
        let code = """
        erDiagram
          CUSTOMER ||--o{ ORDER : places
          ORDER }|..|{ ITEM : has
        """
        #expect(try Self.describe(code) == [
            "keyword:erDiagram", "operator:||--o{", "punctuation::", "string:places", "operator:}|..|{",
            "punctuation::", "string:has",
        ])
    }

    /// `[*]` start and end states.
    @Test func stateStartAndEnd() throws {
        let code = """
        stateDiagram-v2
          [*] --> Still
          Still --> [*]
        """
        #expect(try Self.describe(code) == [
            "keyword:stateDiagram-v2", "literal:[*]", "operator:-->", "operator:-->", "literal:[*]",
        ])
    }

    /// An unterminated string ends at the end of its line.
    @Test func unterminatedStringStaysLocal() throws {
        let code = """
        xychart-beta
          title "Sales
        foo-bar --> x
        """
        #expect(try Self.describe(code) == [
            "keyword:xychart-beta", "keyword:title", "string:\"Sales", "operator:-->",
        ])
    }

    /// Words that are keywords elsewhere stay plain.
    @Test func unknownWordsStayPlain() throws {
        let code = """
        graph TD
        auto --> other
        """
        #expect(try Self.describe(code) == [
            "keyword:graph", "literal:TD", "operator:-->",
        ])
    }

    /// YAML front matter, edge IDs, link text, node metadata and subgraph labels.
    @Test func frontMatterAndFlowchartExtras() throws {
        let code = """
        ---
        title: Demo
        config:
          theme: dark
        ---
        flowchart LR
          A e1@-- yes --> B
          B@{ shape: rounded, label: "Go" }
          subgraph s1 [Group]
          end
          linkStyle 0 stroke:#f00
        """
        #expect(try Self.describe(code) == [
            "meta:---", "attr:title:", "string:Demo", "attr:config:", "attr:theme:", "string:dark", "meta:---",
            "keyword:flowchart", "literal:LR", "symbol:e1@", "operator:--", "string:yes", "operator:-->",
            "punctuation:@{", "attr:shape", "attr:label", "string:\"Go\"", "punctuation:}", "keyword:subgraph",
            "string:[Group]", "keyword:end", "keyword:linkStyle", "number:0", "attr:stroke", "number:#f00",
        ])
    }

    /// Annotations, visibility, field and return types, generics and methods.
    @Test func classMembers() throws {
        let code = """
        classDiagram
          direction LR
          class Shape {
            <<interface>>
            +String name
            +List~Point~ points
            +area(int scale)* double
          }
          Shape <|-- Circle : extends
        """
        #expect(try Self.describe(code) == [
            "keyword:classDiagram", "keyword:direction", "literal:LR", "keyword:class", "meta:<<interface>>",
            "keyword:+", "type:String", "keyword:+", "type:List~Point~", "keyword:+", "title.function:area",
            "operator:*", "type:double", "operator:<|--", "punctuation::", "string:extends",
        ])
    }

    /// Attribute types, keys and comments.
    @Test func entityAttributes() throws {
        let code = """
        erDiagram
          CUSTOMER ||--o{ ORDER : places
          ORDER {
            int id PK
            string code UK "e.g. B-12"
          }
        """
        #expect(try Self.describe(code) == [
            "keyword:erDiagram", "operator:||--o{", "punctuation::", "string:places", "type:int", "keyword:PK",
            "type:string", "keyword:UK", "string:\"e.g. B-12\"",
        ])
    }

    /// Settings, sections, task tags, dates and durations.
    @Test func ganttTasks() throws {
        let code = """
        gantt
          title Release 2.0
          dateFormat YYYY-MM-DD
          section Build
          Parser :crit, active, p1, 2026-03-02, 5d
          Docs   :after p1, 2d
        """
        #expect(try Self.describe(code) == [
            "keyword:gantt", "keyword:title", "string:Release 2.0", "keyword:dateFormat", "string:YYYY-MM-DD",
            "keyword:section", "section:Build", "punctuation::", "literal:crit", "punctuation:,", "literal:active",
            "punctuation:,", "punctuation:,", "number:2026-03-02", "punctuation:,", "number:5d", "punctuation::",
            "literal:after", "punctuation:,", "number:2d",
        ])
    }

    /// Commands, attributes and commit types.
    @Test func gitGraph() throws {
        let code = """
        gitGraph
          commit id: "v1" tag: "v1.0" type: HIGHLIGHT
          branch release/1.1
          cherry-pick id: "v1"
        """
        #expect(try Self.describe(code) == [
            "keyword:gitGraph", "keyword:commit", "attr:id", "string:\"v1\"", "attr:tag", "string:\"v1.0\"",
            "attr:type", "literal:HIGHLIGHT", "keyword:branch", "keyword:cherry-pick", "attr:id", "string:\"v1\"",
        ])
    }

    /// C4 macros and layout variables.
    @Test func c4Macros() throws {
        let code = """
        C4Context
          title Bank
          Person(c, "Customer")
          Rel(c, s, "Uses")
          UpdateLayoutConfig($c4ShapeInRow="3")
        """
        #expect(try Self.describe(code) == [
            "keyword:C4Context", "keyword:title", "string:Bank", "built_in:Person", "string:\"Customer\"",
            "built_in:Rel", "string:\"Uses\"", "built_in:UpdateLayoutConfig", "variable:$c4ShapeInRow",
            "string:\"3\"",
        ])
    }

    /// Groups, services, icons, labels and ports.
    @Test func architecture() throws {
        let code = """
        architecture-beta
          group api(cloud)[API]
          service db(database)[Database] in api
          db:L -- R:server
        """
        #expect(try Self.describe(code) == [
            "keyword:architecture-beta", "keyword:group", "symbol:(cloud)", "string:[API]", "keyword:service",
            "symbol:(database)", "string:[Database]", "keyword:in", "literal:L", "operator:--", "literal:R",
        ])
    }

    /// Requirement fields, values and relationships.
    @Test func requirements() throws {
        let code = """
        requirementDiagram
          requirement r1 {
            id: 1
            text: "Fast"
            risk: high
            verifymethod: test
          }
          r1 - satisfies -> e1
        """
        #expect(try Self.describe(code) == [
            "keyword:requirementDiagram", "keyword:requirement", "attr:id", "number:1", "attr:text",
            "string:\"Fast\"", "attr:risk", "literal:high", "attr:verifymethod", "literal:test", "operator:-",
            "keyword:satisfies", "operator:->",
        ])
    }

    /// Bit ranges.
    @Test func packet() throws {
        let code = """
        packet-beta
          0-15: "Source port"
          +16: "Checksum"
        """
        #expect(try Self.describe(code) == [
            "keyword:packet-beta", "number:0-15", "string:\"Source port\"", "number:+16", "string:\"Checksum\"",
        ])
    }

    /// Directories and annotations.
    @Test func treeView() throws {
        let code = """
        treeView-beta
        Sources/
          main.swift ## entry
        """
        #expect(try Self.describe(code) == [
            "keyword:treeView-beta", "section:Sources/", "comment:## entry",
        ])
    }

    /// EBNF rules.
    @Test func railroad() throws {
        let code = """
        railroad-ebnf-beta
          digit = "0" | "1" ;
        """
        #expect(try Self.describe(code) == [
            "keyword:railroad-ebnf-beta", "title:digit", "operator:=", "string:\"0\"", "operator:|", "string:\"1\"",
            "operator:;",
        ])
    }

    /// Node shapes without IDs, icons and classes.
    @Test func mindmap() throws {
        let code = """
        mindmap
          root((Plan))
            [Idea]
              ::icon(fa fa-book)
            Task:::urgent
        """
        #expect(try Self.describe(code) == [
            "keyword:mindmap", "string:((Plan))", "string:[Idea]", "keyword:::icon", "symbol:(fa fa-book)",
            "selector-class::::urgent",
        ])
    }

    /// Axes, quadrants, points and point styles.
    @Test func quadrant() throws {
        let code = """
        quadrantChart
          x-axis Low --> High
          quadrant-1 Do
          A: [0.3, 0.6] radius: 12
        """
        #expect(try Self.describe(code) == [
            "keyword:quadrantChart", "keyword:x-axis", "operator:-->", "keyword:quadrant-1", "number:0.3",
            "number:0.6", "attr:radius", "number:12",
        ])
    }

    /// Components, coordinates and sourcing.
    @Test func wardley() throws {
        let code = """
        wardley-beta
          anchor User [0.95, 0.6]
          component App [0.8, 0.5] (build)
          User -> App
        """
        #expect(try Self.describe(code) == [
            "keyword:wardley-beta", "keyword:anchor", "number:0.95", "number:0.6", "keyword:component", "number:0.8",
            "number:0.5", "literal:build", "operator:->",
        ])
    }


    /// Every diagram declaration selects its diagram, with or without a
    /// `-beta` or `-v2` suffix and after front matter, directives and
    /// comments.
    @Test func everyDiagramDeclarationIsAKeyword() throws {
        let declarations = [
            "flowchart TD", "graph LR", "swimlane-beta", "agentflow-beta TB", "sequenceDiagram", "zenuml",
            "classDiagram", "classDiagram-v2", "stateDiagram", "stateDiagram-v2", "erDiagram", "gantt",
            "journey", "timeline", "gitGraph", "pie showData", "quadrantChart", "xychart-beta", "xychart",
            "requirementDiagram", "C4Context", "C4Container", "C4Component", "C4Dynamic", "C4Deployment",
            "architecture-beta", "block-beta", "block", "packet-beta", "radar-beta", "sankey-beta",
            "mindmap", "kanban", "treemap-beta", "ishikawa-beta", "treeView-beta", "railroad-ebnf-beta",
            "wardley-beta", "venn-beta", "usecase-beta", "eventmodeling", "cynefin-beta",
        ]
        for declaration in declarations {
            let code = "%% comment\n%%{init: {}}%%\n" + declaration + "\n  title A"
            let tokens = try Self.describe(code)
            let name = String(declaration.prefix { $0 != " " })
            #expect(tokens.contains("keyword:\(name)"), "\(declaration) is not a keyword: \(tokens)")
        }
    }

    @Test func rolesAndRegistration() throws {
        let highlighter = Highlighter()
        #expect(highlighter.hasLanguage(named: "mermaid"))
        #expect(highlighter.hasLanguage(named: "mmd"))
        let code = "graph LR\n  A -->|go| B %% done"
        let result = try highlighter.highlightStrict(code, as: "mermaid")
        #expect(result.roleRuns().map(\.role) == [.keyword, .literal, .operator, .string, .comment])
        // Mermaid is opt-in only: automatic detection never selects it.
        #expect(highlighter.highlightAuto(code).language != "mermaid")
    }
}
