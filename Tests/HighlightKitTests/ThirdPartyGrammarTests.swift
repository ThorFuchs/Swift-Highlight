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

    /// Converts upstream highlight.js markup expectations (nested `span`
    /// elements with single `hljs-` classes) into a token stream.
    static func tokens(fromExpectedHTML html: String) throws -> (text: String, tokens: [String]) {
        var text = ""
        var stack: [String] = []
        var runs: [(start: Int, length: Int, scopes: [String])] = []
        var rest = Substring(html)
        func append(_ fragment: String) {
            let decoded = fragment.replacingOccurrences(of: "&lt;", with: "<").replacingOccurrences(of: "&gt;", with: ">")
                .replacingOccurrences(of: "&quot;", with: "\"").replacingOccurrences(of: "&#x27;", with: "'")
                .replacingOccurrences(of: "&amp;", with: "&")
            let start = (text as NSString).length
            text += decoded
            let length = (decoded as NSString).length
            guard length > 0, !stack.isEmpty else { return }
            if let last = runs.last, last.start + last.length == start, last.scopes == stack {
                runs[runs.count - 1].length += length
            } else {
                runs.append((start, length, stack))
            }
        }
        while !rest.isEmpty {
            if rest.hasPrefix("<span class=\"hljs-") {
                let close = try #require(rest.firstIndex(of: ">"))
                let classAttribute = rest[rest.index(rest.startIndex, offsetBy: 18)..<close].dropLast()
                stack.append(String(classAttribute))
                rest = rest[rest.index(after: close)...]
            } else if rest.hasPrefix("</span>") {
                stack.removeLast()
                rest = rest.dropFirst(7)
            } else {
                let next = rest.firstIndex(of: "<") ?? rest.endIndex
                let chunk = next == rest.startIndex ? rest.prefix(1) : rest[..<next]
                append(String(chunk))
                rest = rest[chunk.endIndex...]
            }
        }
        let nsText = text as NSString
        return (text, runs.map { "\($0.scopes.joined(separator: ">")):\(nsText.substring(with: NSRange(location: $0.start, length: $0.length)))" })
    }

    @Test func zigMatchesUpstreamMarkupExpectation() throws {
        let root = try #require(Bundle.module.url(forResource: "PluginFixtures", withExtension: nil))
        let code = try String(contentsOf: root.appendingPathComponent("zig/default.code.txt"), encoding: .utf8)
        let html = try String(contentsOf: root.appendingPathComponent("zig/default.expect.html"), encoding: .utf8)
        let expected = try Self.tokens(fromExpectedHTML: html)
        // highlight.js markup tests compare against trimmed input.
        let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
        #expect(expected.text.trimmingCharacters(in: .whitespacesAndNewlines) == trimmed)
        #expect(try Self.describe(trimmed, "zig") == expected.tokens)
    }

    @Test func zig() throws {
        let code = #"""
        const std = @import("std"); // TODO: tidy
        /// Docs
        const x: u32 = 0x1F + 1_000 * 2.5e3;
        const s = "a\n\x41\q";
        const m =
            \\multi line
        ;
        var p: [*c]u8 = undefined;
        """#
        let actual = try Self.describe(code, "zig")
        // Upstream has no rule for a lone `=`, and its C-pointer pattern
        // `\[*c\]` matches only `c]`, so `[*c]` is split as shown.
        #expect(actual == [
            "keyword:const", "built_in:@import", "string:\"std\"", "comment:// ", "comment>title:TODO:",
            "comment: tidy", "comment:/// Docs", "keyword:const", "type:u32", "numbers:0x1F", "operator:+",
            "numbers:1_000", "operator:*", "numbers:2.5e3", "keyword:const", "string:\"a",
            "string>string:\\n\\x41\\q", "string:\"", "keyword:const", "string:\\\\multi line", "keyword:var",
            "operator:*c]", "type:u8", "literal:undefined",
        ])
        let highlighter = Highlighter()
        #expect(highlighter.hasLanguage(named: "zig"))
        #expect(highlighter.highlightAuto("const x: u32 = 1;\npub fn main() void {}").language != "zig")
        let roles = try highlighter.highlightStrict("const n = 42;", as: "zig").roleRuns().map(\.role)
        #expect(roles == [.keyword, .number])
    }

    /// The original grammars and the plugin grammars are registered but never chosen by
    /// automatic detection.
    @Test func optInGrammarsAreRegisteredAndExcludedFromDetection() throws {
        let highlighter = Highlighter()
        for name in ["mermaid", "typst", "dot", "plantuml", "liquid", "vega-lite", "echarts", "g2", "terraform", "vue", "svelte", "zig"] {
            #expect(highlighter.hasLanguage(named: name), "\(name) is not registered")
            let descriptor = try #require(LanguageCatalog.all.first { $0.name == name })
            #expect(descriptor.build().disableAutodetect, "\(name) takes part in detection")
        }
    }
}
