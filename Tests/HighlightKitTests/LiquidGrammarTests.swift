import Foundation
import Testing
@testable import SwiftHighlight

/// The original Liquid grammar. Expectations are hand-checked; no highlight.js reference exists.
@Suite("Liquid grammar")
struct LiquidGrammarTests {
    /// Returns "scope:text" for every token, for compact expectations.
    static func describe(_ code: String) throws -> [String] {
        let result = try Highlighter().highlightStrict(code, as: "liquid")
        #expect(!result.illegal)
        let text = code as NSString
        return result.tokens.map { "\($0.scopes.joined(separator: ">")):\(text.substring(with: $0.range))" }
    }

    /// Outputs with filters, tags with whitespace control, keywords, literals and operators, between HTML.
    @Test func outputsTagsAndHTML() throws {
        let code = """
        <h1 class="title">{{ entry.title | upcase }}</h1>
        {%- for post in collections.posts limit: 3 -%}
          {% if post.tags contains 'swift' and post.draft != true %}{{ post.date | date: "%Y" }}{% endif %}
        {% endfor %}
        """
        #expect(try Self.describe(code) == [
            "tag:<", "tag>name:h1", "tag: ", "tag>attr:class", "tag:=", "tag>string:\"title\"", "tag:>",
            "template-variable:{{", "variable:entry", "variable:title", "punctuation:|", "title.function:upcase",
            "template-variable:}}", "tag:</", "tag>name:h1", "tag:>",
            "template-tag:{%-", "keyword:for", "variable:post", "keyword:in", "variable:collections", "variable:posts",
            "attr:limit", "number:3", "template-tag:-%}",
            "template-tag:{%", "keyword:if", "variable:post", "variable:tags", "keyword:contains", "string:'swift'",
            "keyword:and", "variable:post", "variable:draft", "operator:!=", "literal:true", "template-tag:%}",
            "template-variable:{{", "variable:post", "variable:date", "punctuation:|", "title.function:date",
            "string:\"%Y\"", "template-variable:}}", "template-tag:{%", "keyword:endif", "template-tag:%}",
            "template-tag:{%", "keyword:endfor", "template-tag:%}",
        ])
    }

    /// Comments, raw text, partial calls with arguments and ranges.
    @Test func commentsRawAndPartials() throws {
        let code = """
        {% comment %}{{ hidden }}{% endcomment %}
        {% # note %}
        {% raw %}{{ shown }}{% endraw %}
        {% render 'card', item: post %} {% assign n = (1..5) | size %}
        """
        #expect(try Self.describe(code) == [
            "comment:{% comment %}{{ hidden }}{% endcomment %}", "comment:{% # note %}",
            "template-tag:{% raw %}", "template-tag:{% endraw %}",
            "template-tag:{%", "keyword:render", "string:'card'", "attr:item", "variable:post", "template-tag:%}",
            "template-tag:{%", "keyword:assign", "variable:n", "number:1", "operator:..", "punctuation:|",
            "title.function:size", "template-tag:%}",
        ])
    }

    /// Markup inside an attribute value and whitespace control on comments and outputs.
    @Test func markupInAttributesAndWhitespaceControl() throws {
        let code = #"<a href="{{ page.url }}">x</a>{%- comment -%}a{%- endcomment -%}{{- y -}}"#
        #expect(try Self.describe(code) == [
            "tag:<", "tag>name:a", "tag: ", "tag>attr:href", "tag:=", "tag>string:\"",
            "template-variable:{{", "variable:page", "variable:url", "template-variable:}}",
            "tag>string:\"", "tag:>", "tag:</", "tag>name:a", "tag:>",
            "comment:{%- comment -%}a{%- endcomment -%}", "template-variable:{{-", "variable:y", "template-variable:-}}",
        ])
    }

    @Test func rolesAndComments() throws {
        let roles = try Highlighter().highlightStrict("{% if a %}{{ 'x' | upcase }}{% endif %}", as: "liquid").roleRuns().map(\.role)
        #expect(roles == [.keyword, .keyword, .variable, .keyword, .variable, .string, .punctuation, .function, .variable,
                          .keyword, .keyword, .keyword])
        #expect(CodeLineEditing.commentStyle(for: "liquid") == .block(open: "{% comment %}", close: "{% endcomment %}"))
    }
}
