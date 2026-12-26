import Foundation

extension LanguageCatalog {
    /// Liquid templates. An original grammar for this package; highlight.js
    /// has no Liquid grammar.
    ///
    /// Text outside Liquid markup is highlighted as `xml`. Inside the markup:
    ///
    /// - `{{ … }}` outputs and `{% … %}` tags, also with `-` whitespace
    ///   control, take the `template-variable` and `template-tag` scopes on
    ///   their delimiters. A tag's name, such as `if`, `for` or `endfor`, is a
    ///   `keyword`.
    /// - Expressions have strings, numbers, ranges, comparison operators, the
    ///   words `and`, `or`, `contains`, `in`, `with`, `as` and `for`, the
    ///   literals `true`, `false`, `nil`, `null`, `empty` and `blank`, and
    ///   variables. After a `|` the filter name is a `title.function`, and a
    ///   `name:` argument of a filter or tag is an `attr`.
    /// - `{% comment %} … {% endcomment %}` and `{% # … %}` are comments;
    ///   the text between `{% raw %}` and `{% endraw %}` stays plain.
    ///
    /// The grammar is lexical. It doesn't check that blocks are closed, and
    /// the statements of a `{% liquid %}` tag are highlighted as one
    /// expression after its name. Automatic detection is disabled, so name
    /// the language (`liquid`) explicitly.
    public static let liquid = LanguageDescriptor(name: "liquid") {
        let identifier = #"[A-Za-z_][A-Za-z0-9_-]*\??"#
        let open = #"\{%-?\s*"#
        let close = #"\s*-?%\}"#

        let string = Mode(
            scope: "string",
            variants: [
                Mode(begin: "\"", end: "\""),
                Mode(begin: "'", end: "'"),
            ],
            relevance: 0
        )
        let number = Mode(scope: "number", match: #"(?<![A-Za-z0-9_.])-?\d+(?:\.\d+)?(?![A-Za-z0-9_])"#, relevance: 0)
        let filter = Mode(
            scope: [1: "punctuation", 3: "title.function"],
            match: .parts([#"\|"#, #"\s*"#, #"[A-Za-z_][A-Za-z0-9_]*"#]),
            relevance: 0
        )
        let argument = Mode(scope: "attr", match: #"[A-Za-z_][A-Za-z0-9_-]*(?=\s*:)"#, relevance: 0)
        let operators = Mode(scope: "operator", match: #"==|!=|<>|<=|>=|<|>|\.\."#, relevance: 0)
        let word = #"(?![A-Za-z0-9_?-])"#
        let keyword = Mode(scope: "keyword", match: .re(#"\b(?:and|or|contains|in|with|as|for)"# + word), relevance: 0)
        let literal = Mode(scope: "literal", match: .re(#"\b(?:true|false|nil|null|empty|blank)"# + word), relevance: 0)
        let variable = Mode(scope: "variable", match: .re(identifier), relevance: 0)
        let expression = [string, number, filter, argument, operators, keyword, literal, variable]

        let blockComment = Mode(
            scope: "comment",
            begin: .re(open + "comment" + close),
            end: .re(open + "endcomment" + close),
            relevance: 10
        )
        let inlineComment = Mode(scope: "comment", begin: #"\{%-?\s*#"#, end: #"-?%\}"#, relevance: 0)
        let raw = Mode(
            begin: .re(open + "raw" + close),
            beginScope: "template-tag",
            end: .re(open + "endraw" + close),
            endScope: "template-tag",
            relevance: 10
        )
        let tag = Mode(
            begin: .parts([#"\{%-?"#, #"\s*"#, #"[A-Za-z_][A-Za-z0-9_]*"#]),
            beginScope: [1: "template-tag", 3: "keyword"],
            end: #"-?%\}"#,
            endScope: "template-tag",
            contains: expression,
            relevance: 2
        )
        let output = Mode(
            begin: #"\{\{-?"#,
            beginScope: "template-variable",
            end: #"-?\}\}"#,
            endScope: "template-variable",
            contains: expression,
            relevance: 1
        )
        return LanguageDefinition(
            name: "liquid",
            disableAutodetect: true,
            root: Mode(
                contains: [blockComment, inlineComment, raw, tag, output],
                subLanguage: ["xml"]
            )
        )
    }
}
