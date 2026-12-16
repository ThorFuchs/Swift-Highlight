import Foundation
import Testing
@testable import SwiftHighlight

/// The JSON grammars for diagram specifications: `vega-lite`, `echarts` and
/// `g2`. Expectations are hand-checked; no highlight.js reference exists.
@Suite("Diagram specification grammars")
struct JSONSpecGrammarTests {
    /// Returns "scope:text" for every token, for compact expectations.
    static func describe(_ code: String, as language: String) throws -> [String] {
        let result = try Highlighter().highlightStrict(code, as: language)
        #expect(!result.illegal)
        let text = code as NSString
        return result.tokens.map { "\($0.scopes.joined(separator: ">")):\(text.substring(with: $0.range))" }
    }

    /// `$schema` and field accesses in Vega expressions; plain words stay plain.
    @Test func vegaLite() throws {
        let code = """
        {
          "$schema": "https://vega.github.io/schema/vega-lite/v6.json",
          "mark": "bar",
          "transform": [{"filter": "datum.year > 2000 && datum[\\"a b\\"] < 3"}],
          "title": "One item"
        }
        """
        #expect(try Self.describe(code, as: "vega-lite") == [
            "punctuation:{", "meta:\"$schema\"", "punctuation::",
            "string:\"https://vega.github.io/schema/vega-lite/v6.json\"", "punctuation:,", "attr:\"mark\"",
            "punctuation::", "string:\"bar\"", "punctuation:,", "attr:\"transform\"", "punctuation::",
            "punctuation:[{", "attr:\"filter\"", "punctuation::", "string:\"", "string>variable:datum.year",
            "string: > 2000 && ", "string>variable:datum[\\\"a b\\\"]", "string: < 3\"", "punctuation:}],",
            "attr:\"title\"", "punctuation::", "string:\"One item\"", "punctuation:}",
        ])
    }

    /// Formatter templates and rich-text styles.
    @Test func echarts() throws {
        let code = """
        {"tooltip": {"formatter": "{b}: {c} ({d}%)"}, "label": {"formatter": "{title|{b}}\\n{@score}"}, "n": 1.5}
        """
        #expect(try Self.describe(code, as: "echarts") == [
            "punctuation:{", "attr:\"tooltip\"", "punctuation::", "punctuation:{", "attr:\"formatter\"",
            "punctuation::", "string:\"", "string>template-variable:{b}", "string:: ",
            "string>template-variable:{c}", "string: (", "string>template-variable:{d}", "string:%)\"",
            "punctuation:},", "attr:\"label\"", "punctuation::", "punctuation:{", "attr:\"formatter\"",
            "punctuation::", "string:\"", "string>template-variable:{title|{b}", "string:}",
            "string>char.escape:\\n", "string>template-variable:{@score}", "string:\"", "punctuation:},",
            "attr:\"n\"", "punctuation::", "number:1.5", "punctuation:}",
        ])
    }

    /// Plain JSON under the `g2` name.
    @Test func g2() throws {
        let code = """
        {"type": "interval", "encode": {"x": "genre", "y": "sold"}, "data": [1, 2]}
        """
        #expect(try Self.describe(code, as: "g2") == [
            "punctuation:{", "attr:\"type\"", "punctuation::", "string:\"interval\"", "punctuation:,",
            "attr:\"encode\"", "punctuation::", "punctuation:{", "attr:\"x\"", "punctuation::", "string:\"genre\"",
            "punctuation:,", "attr:\"y\"", "punctuation::", "string:\"sold\"", "punctuation:},", "attr:\"data\"",
            "punctuation::", "punctuation:[", "number:1", "punctuation:,", "number:2", "punctuation:]}",
        ])
    }


    /// Text that isn't JSON is flagged as illegal, like in `json`.
    @Test func nonJSONIsIllegal() throws {
        for name in ["vega-lite", "echarts", "g2"] {
            #expect(try Highlighter().highlightStrict("mark: bar", as: name, ignoreIllegals: false).illegal)
        }
    }

    @Test func registrationAndRoles() throws {
        let highlighter = Highlighter()
        for name in ["vega-lite", "echarts", "g2"] {
            #expect(highlighter.hasLanguage(named: name))
        }
        #expect(highlighter.canonicalLanguageName(for: "vl") == "vega-lite")
        #expect(try highlighter.highlightStrict(#"{"a": "{b}"}"#, as: "echarts").roleRuns().map(\.role)
            == [.punctuation, .attribute, .punctuation, .string, .variable, .string, .punctuation])
    }
}
