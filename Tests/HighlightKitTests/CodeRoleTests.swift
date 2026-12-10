import Foundation
import Testing
@testable import SwiftHighlight
import SwiftHighlightHTML

@Suite("Code roles")
struct CodeRoleTests {
    @Test func tableCoversEveryRole() {
        let used = Set(CodeRole.scopeTable.values)
        #expect(used == Set(CodeRole.allCases))
    }

    @Test func standardHighlightJSScopesAreMapped() {
        // https://highlightjs.readthedocs.io/en/latest/css-classes-reference.html
        let standard = [
            "keyword", "built_in", "type", "literal", "number", "operator", "punctuation", "property",
            "regexp", "string", "char.escape", "subst", "symbol", "class", "function", "variable",
            "variable.language", "variable.constant", "title", "title.class", "title.class.inherited",
            "title.function", "title.function.invoke", "params", "comment", "doctag", "meta",
            "meta.prompt", "meta.keyword", "meta.string", "section", "tag", "name", "attr", "attribute",
            "bullet", "code", "emphasis", "strong", "formula", "link", "quote", "selector-tag",
            "selector-id", "selector-class", "selector-attr", "selector-pseudo", "template-tag",
            "template-variable", "addition", "deletion",
        ]
        for scope in standard {
            #expect(CodeRole.role(forScope: scope) != nil, "\(scope) has no role")
        }
    }

    @Test func dotAncestorsAndOuterScopesResolve() {
        #expect(CodeRole.role(forScope: "title.function.invoke") == .function)
        #expect(CodeRole.role(forScope: "title.function.custom") == .function)
        #expect(CodeRole.role(forScope: "title.custom") == .title)
        #expect(CodeRole.role(forScope: "title.class") == .type)
        #expect(CodeRole.role(forScope: "variable.language") == .keyword)
        #expect(CodeRole.role(forScope: "meta.keyword") == .meta)
        #expect(CodeRole.role(forScope: "unknown") == nil)
        #expect(CodeRole.role(forScopes: ["string", "unknown"]) == .string)
        #expect(CodeRole.role(forScopes: ["string", "subst"]) == .plain)
        #expect(CodeRole.role(forScopes: ["string", "subst", "keyword"]) == .keyword)
        #expect(CodeRole.role(forScopes: ["unknown"]) == .plain)
        #expect(CodeRole.role(forScopes: ["function", "title.function"]) == .function)
        #expect(HighlightToken(range: NSRange(location: 0, length: 1), scopes: ["meta", "string"]).role == .string)
    }

    @Test func everyFixtureScopeIsMapped() throws {
        let highlighter = Highlighter()
        var unmapped: Set<String> = []
        for fixture in FidelityTests.fixtures {
            let code = try String(contentsOf: fixture.codeURL, encoding: .utf8)
            let result = highlighter.highlight(code, as: fixture.language)
            for token in result.tokens {
                for scope in token.scopes where CodeRole.role(forScope: scope) == nil {
                    unmapped.insert(scope)
                }
            }
        }
        #expect(unmapped.isEmpty, "unmapped scopes: \(unmapped.sorted())")
    }

    @Test func roleRunsMergeAndOmitPlainText() throws {
        let code = #"let s = "a\(b + 1)c" // done"#
        let result = try Highlighter().highlightStrict(code, as: "swift")
        let runs = result.roleRuns()
        let text = code as NSString
        let described = runs.map { "\($0.role.rawValue):\(text.substring(with: $0.range))" }
        #expect(described == [
            "keyword:let",
            "operator:=",
            #"string:"a"#,
            "operator:+",
            "number:1",
            #"string:c""#,
            "comment:// done",
        ])
        for (previous, next) in zip(runs, runs.dropFirst()) {
            #expect(previous.range.location + previous.range.length <= next.range.location)
            #expect(next.role != .plain)
        }
    }

    @Test func roleRunsCoverTheSameTextAsNonPlainTokens() throws {
        let highlighter = Highlighter()
        for fixture in FidelityTests.fixtures {
            let code = try String(contentsOf: fixture.codeURL, encoding: .utf8)
            let result = highlighter.highlight(code, as: fixture.language)
            let tokenUnits = result.tokens.filter { $0.role != .plain }.reduce(0) { $0 + $1.range.length }
            let runUnits = result.roleRuns().reduce(0) { $0 + $1.range.length }
            #expect(tokenUnits == runUnits, "\(fixture.testDescription)")
            for (previous, next) in zip(result.roleRuns(), result.roleRuns().dropFirst()) {
                let adjacent = previous.range.location + previous.range.length == next.range.location
                #expect(!(adjacent && previous.role == next.role), "\(fixture.testDescription) unmerged runs")
            }
        }
    }

    @Test func htmlRoleClassesMatchRoleRuns() throws {
        let code = "function f(a) { return `x${a}` + g(1); }"
        let result = try Highlighter().highlightStrict(code, as: "javascript")
        let html = try HTMLHighlightRenderer(roleClassPrefix: "vm-code-").render(code, result: result)
        for token in result.tokens {
            #expect(html.contains("vm-code-\(token.role.rawValue)\">"))
        }
        #expect(html.contains("<span class=\"hljs-title hljs-title-function vm-code-function\">f</span>"))
        #expect(html.contains("<span class=\"hljs-string\"><span class=\"hljs-subst vm-code-plain\">${a}</span></span>"))
    }

    @Test func readmeExampleRuns() throws {
        let result = try Highlighter().highlightStrict("func f() {}", as: "swift")
        let runs = result.roleRuns()
        #expect(runs.map(\.role) == [.keyword, .function])
        #expect(runs.map(\.range) == [NSRange(location: 0, length: 4), NSRange(location: 5, length: 1)])
    }
}
