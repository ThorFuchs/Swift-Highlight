import Foundation
import Testing
import SwiftHighlight
import SwiftHighlightHTML

@Suite("Class schemes")
struct ClassSchemeTests {
    /// Short names of the token classes that Rouge 4.7 emits (`Rouge::Token::Tokens`).
    static let rougeClasses: Set<String> = [
        "err", "w", "x", "k", "kc", "kd", "kn", "kp", "kr", "kt", "kv", "n", "na", "nb", "bp", "nc", "no",
        "nd", "ni", "ne", "nf", "fm", "py", "nl", "nn", "nx", "nt", "nv", "vc", "vg", "vi", "vm", "l",
        "ld", "s", "sa", "sb", "sc", "dl", "sd", "s2", "se", "sh", "si", "sx", "sr", "s1", "ss", "m",
        "mb", "mf", "mh", "mi", "il", "mo", "mx", "o", "ow", "p", "pi", "c", "ch", "cm", "cp", "cpf",
        "c1", "cs", "cd", "g", "gd", "ge", "ges", "gr", "gh", "gi", "go", "gp", "gs", "gu", "gt", "gl",
    ]

    @Test func rougeUsesOnlyRougeClasses() {
        for (scope, className) in HighlightClassScheme.rouge.scopeClasses where !className.isEmpty {
            #expect(Self.rougeClasses.contains(className), "\(scope) maps to unknown class \(className)")
        }
    }

    @Test func rougeCoversEveryScopeWithARole() {
        for scope in CodeRole.scopeTable.keys {
            #expect(HighlightClassScheme.rouge.className(forScope: scope) != nil, "\(scope) has no class")
        }
    }

    @Test func plainContainersHaveNoClass() {
        let rouge = HighlightClassScheme.rouge
        #expect(rouge.className(forScopes: ["params"]) == nil)
        #expect(rouge.className(forScopes: ["function"]) == nil)
        #expect(rouge.className(forScopes: ["class", "keyword"]) == "k")
        #expect(rouge.className(forScopes: ["unknown"]) == nil)
    }

    @Test func dotAncestorsAndOuterScopesResolve() {
        let rouge = HighlightClassScheme.rouge
        #expect(rouge.className(forScope: "title.function.invoke") == "nf")
        #expect(rouge.className(forScope: "meta.string") == "cp")
        #expect(rouge.className(forScopes: ["string", "subst"]) == "si")
        #expect(rouge.className(forScopes: ["string", "custom"]) == "s")
        #expect(rouge.className(forScopes: ["comment", "doctag"]) == "cd")
    }

    @Test func customSchemeStopsAtEmptyClass() {
        let scheme = HighlightClassScheme(name: "test", scopeClasses: ["string": "str", "subst": ""])
        #expect(scheme.className(forScopes: ["string", "subst"]) == nil)
        #expect(scheme.className(forScopes: ["string"]) == "str")
    }

    @Test func runsMergeAdjacentEqualClasses() throws {
        let tokens = [
            HighlightToken(range: NSRange(location: 0, length: 2), scopes: ["string"]),
            HighlightToken(range: NSRange(location: 2, length: 3), scopes: ["string", "char.escape"]),
            HighlightToken(range: NSRange(location: 5, length: 1), scopes: ["string"]),
            HighlightToken(range: NSRange(location: 6, length: 1), scopes: ["string"]),
            HighlightToken(range: NSRange(location: 8, length: 1), scopes: ["string"]),
            HighlightToken(range: NSRange(location: 9, length: 1), scopes: ["params"]),
        ]
        let runs = HighlightClassScheme.rouge.runs(for: tokens)
        #expect(runs.map(\.className) == ["s", "se", "s", "s"])
        #expect(runs.map(\.range) == [
            NSRange(location: 0, length: 2), NSRange(location: 2, length: 3),
            NSRange(location: 5, length: 2), NSRange(location: 8, length: 1),
        ])
    }

    @Test func rubyMatchesRougeForCommonTokens() throws {
        let code = "def greet(name) = \"hi\" # say hi"
        let result = try Highlighter().highlightStrict(code, as: "ruby")
        let classes = result.classRuns(.rouge).map { ((code as NSString).substring(with: $0.range), $0.className) }
        #expect(classes.contains { $0 == ("def", "k") })
        #expect(classes.contains { $0 == ("greet", "nf") })
        #expect(classes.contains { $0 == ("\"hi\"", "s") })
        #expect(classes.contains { $0 == ("# say hi", "c") })
    }

    @Test func htmlRendererWritesFlatSpans() throws {
        let code = "let s = \"<a>\""
        let result = try Highlighter().highlightStrict(code, as: "swift")
        let html = try HTMLHighlightRenderer(classScheme: .rouge).render(code, result: result)
        #expect(html == #"<span class="k">let</span> s <span class="o">=</span> <span class="s">&quot;&lt;a&gt;&quot;</span>"#)
    }

    @Test func htmlRendererRejectsUnsafeClass() {
        let scheme = HighlightClassScheme(name: "bad", scopeClasses: ["keyword": "a b"])
        let tokens = [HighlightToken(range: NSRange(location: 0, length: 3), scopes: ["keyword"])]
        #expect(throws: HTMLHighlightRenderer.RenderError.invalidClass("a b")) {
            try HTMLHighlightRenderer(classScheme: scheme).render("let", tokens: tokens)
        }
    }
}
