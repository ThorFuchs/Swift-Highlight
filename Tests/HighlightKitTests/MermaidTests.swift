import Foundation
import Testing
@testable import SwiftHighlight

@Suite("Mermaid grammar")
struct MermaidTests {
    /// Returns "scope:text" for every token, for compact expectations.
    static func describe(_ code: String) throws -> [String] {
        let result = try Highlighter().highlightStrict(code, as: "mermaid")
        #expect(!result.illegal)
        let text = code as NSString
        return result.tokens.map { "\($0.scopes.joined(separator: ">")):\(text.substring(with: $0.range))" }
    }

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
            "meta:%%{init: {'theme': 'dark'}}%%", "keyword:flowchart", "literal:LR",
            "string:[Start]", "operator:-->", "string:|yes|", "string:(Do it)", "comment:%% note",
            "operator:-.->", "string:{Ok?}", "operator:==>", "string:((End))", "operator:---",
            "string:>Flag]", "keyword:click", "keyword:href", "string:\"https://example.com\"",
            "keyword:style", "number:#f9f", "number:#333", "selector-class::::warm", "operator:-->",
            "keyword:subgraph", "keyword:end",
        ])
    }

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
            "keyword:sequenceDiagram", "keyword:participant", "operator:->>", "operator:-->>",
            "operator:-)", "operator:-x", "keyword:loop", "number:5", "keyword:end",
            "keyword:Note", "keyword:right", "keyword:of",
        ])
    }

    @Test func classStateAndEntityLinks() throws {
        #expect(try Self.describe("classDiagram\n  Animal <|-- Duck\n  Duck *-- Egg\n  Duck o-- Pond\n  A ..> B\n  C ..|> D") == [
            "keyword:classDiagram", "operator:<|--", "operator:*--", "operator:o--", "operator:..>", "operator:..|>",
        ])
        #expect(try Self.describe("erDiagram\n  CUSTOMER ||--o{ ORDER : places\n  ORDER }|..|{ ITEM : has") == [
            "keyword:erDiagram", "operator:||--o{", "operator:}|..|{",
        ])
        #expect(try Self.describe("stateDiagram-v2\n  [*] --> Still\n  Still --> [*]") == [
            "keyword:stateDiagram-v2", "operator:-->", "operator:-->",
        ])
    }

    @Test func unterminatedStringAndUnknownTextStayLocal() throws {
        #expect(try Self.describe("xychart-beta\n  title \"Sales\nfoo-bar --> x") == [
            "keyword:xychart-beta", "keyword:title", "string:\"Sales", "operator:-->",
        ])
        #expect(try Self.describe("graph TD\nauto --> other") == [
            "keyword:graph", "literal:TD", "operator:-->",
        ])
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
