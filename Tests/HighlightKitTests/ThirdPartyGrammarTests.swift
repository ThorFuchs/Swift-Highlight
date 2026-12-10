import Foundation
import Testing
@testable import SwiftHighlight

/// Grammars ported from permissively licensed highlight.js plugins outside
/// the pinned core checkout. They have no reference fixtures, so these tests
/// pin hand-checked token streams.
@Suite("Plugin grammars")
struct ThirdPartyGrammarTests {
    static func describe(_ code: String, _ language: String) throws -> [String] {
        let result = try Highlighter().highlightStrict(code, as: language)
        #expect(!result.illegal)
        let text = code as NSString
        return result.tokens.map { "\($0.scopes.joined(separator: ">")):\(text.substring(with: $0.range))" }
    }

    @Test func terraform() throws {
        let code = "# Configure\nresource \"aws_instance\" \"web\" {\n  count = 2\n  name = \"web-${count.index}\"\n  path = \"${lookup(var.paths, \"web\", 3)}\"\n}\n"
        #expect(try Self.describe(code, "terraform") == [
            "comment:# Configure", "keyword:resource", "string:\"aws_instance\"", "string:\"web\"", "number:2",
            "string:\"web-", "string>variable:${count.index}", "string:\"",
            "string:\"", "string>variable:${", "string>variable>meta:lookup(var.paths, ",
            "string>variable>meta>string:\"web\"", "string>variable>meta:, ", "string>variable>meta>number:3",
            "string>variable>meta:)", "string>variable:}", "string:\"",
        ])
        let highlighter = Highlighter()
        #expect(highlighter.hasLanguage(named: "tf") && highlighter.hasLanguage(named: "hcl"))
        #expect(try highlighter.highlightStrict("module \"x\" {}", as: "hcl").roleRuns().map(\.role) == [.keyword, .string])
    }

    @Test func vue() throws {
        let code = "<template>\n  <!-- hi -->\n  <div id=\"app\">{{ msg }}</div>\n</template>\n<script>\nexport default { data() { return 1 } }\n</script>\n<style scoped>\n#app { color: red; }\n</style>\n"
        #expect(try Self.describe(code, "vue") == [
            "tag:<", "tag>name:template", "tag:>", "comment:<!-- hi -->", "tag:<", "tag>name:div", "tag: ",
            "tag>attr:id", "tag:=", "tag>string:\"app\"", "tag:>", "tag:</", "tag>name:div", "tag:>", "tag:</",
            "tag>name:template", "tag:>", "tag:<", "tag>name:script", "tag:>", "keyword:export", "keyword:default",
            "title.function:data", "keyword:return", "number:1", "tag:</", "tag>name:script", "tag:>", "tag:<",
            "tag>name:style", "tag: ", "tag>attr:scoped", "tag:>", "selector-id:#app", "attribute:color", "tag:</",
            "tag>name:style", "tag:>",
        ])
        let ts = try Self.describe("<script lang=\"ts\">\nconst n: number = 1\n</script>\n", "vue")
        #expect(ts.contains("built_in:number") || ts.contains("type:number"))
    }

    @Test func svelte() throws {
        let code = "<script>\n  let count = 0;\n  $: doubled = count * 2;\n</script>\n<button on:click={increment}>{count}</button>\n{#if count > 1}\n  <p>{ {a: 1}.a }</p>\n{/if}\n<style>\n  p { color: red; }\n</style>\n"
        #expect(try Self.describe(code, "svelte") == [
            "tag:<", "tag>name:script", "tag:>", "keyword:let", "number:0", "keyword:  $: ", "number:2", "tag:</",
            "tag>name:script", "tag:>", "tag:<", "tag>name:button", "tag: ", "tag>attr:on:click", "tag:=", "tag:>",
            "tag:</", "tag>name:button", "tag:>", "keyword:#if", "number:1", "tag:<", "tag>name:p", "tag:>", "attr:a",
            "number:1", "property:a", "tag:</", "tag>name:p", "tag:>", "keyword:/if", "tag:<", "tag>name:style",
            "tag:>", "selector-tag:p", "attribute:color", "tag:</", "tag>name:style", "tag:>",
        ])
    }
}
