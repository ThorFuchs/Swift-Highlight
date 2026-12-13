import Foundation

extension LanguageCatalog {
    /// Typst markup. An original grammar for this package; it has no
    /// highlight.js counterpart.
    ///
    /// Markup gets headings, strong and emphasis, raw text and blocks, labels
    /// and references, list markers, links, escapes, and `//` and nested
    /// `/* */` comments. Math (`$…$`) is one formula span with its strings,
    /// numbers and embedded code. Code after `#` gets keywords, function
    /// calls, named arguments, strings, numbers with units, and nested
    /// argument, code and content blocks. A statement such as `#let` or
    /// `#set` runs to the end of its line unless a bracket keeps it open.
    /// The grammar doesn't track every switch between markup and code, so
    /// bare words inside code blocks stay plain. Automatic detection is
    /// disabled, so name the language (`typst` or `typ`) explicitly.
    public static let typst = LanguageDescriptor(name: "typst", aliases: ["typ"]) {
        let keywords = Keywords(
            pattern: #"[A-Za-z_][A-Za-z0-9_-]*"#,
            [
                "keyword": Keywords.Group(words: [
                    "let", "set", "show", "import", "include", "as", "if", "else", "for", "in", "while",
                    "break", "continue", "return", "context", "and", "or", "not",
                ].map { $0 + "|0" }),
                "literal": "none auto true false",
            ]
        )
        let identifier = #"[A-Za-z_][A-Za-z0-9_-]*"#
        let path = identifier + #"(?:\."# + identifier + ")*"

        func comments() -> [Mode] {
            // Block comments nest: /* outer /* inner */ still */.
            let nested = Mode(begin: #"/\*"#, end: #"\*/"#, relevance: 0)
            nested.contains = [Mode.selfReference]
            let block = Mode(scope: "comment", begin: #"/\*"#, end: #"\*/"#, contains: [nested], relevance: 0)
            return [Mode(scope: "comment", begin: "//", end: "$", relevance: 0), block]
        }
        func string() -> Mode {
            Mode(scope: "string", begin: "\"", end: "\"", illegal: ["\\n"], contains: [CommonModes.backslashEscape], relevance: 0)
        }
        func number() -> Mode {
            Mode(scope: "number",
                 match: #"(?<![A-Za-z0-9_.])(?:0x[0-9a-fA-F]+|0b[01]+|0o[0-7]+|\d+(?:\.\d+)?(?:e[+-]?\d+)?(?:pt|mm|cm|in|em|fr|deg|rad|%)?)(?![A-Za-z0-9_])"#,
                 relevance: 0)
        }
        func escape() -> Mode {
            Mode(scope: "char.escape", match: #"\\(?:u\{[0-9a-fA-F]+\}|[^\s\w]|$)"#, relevance: 0)
        }
        func raw() -> [Mode] {
            [
                Mode(scope: "code", begin: "```", end: "```", relevance: 0),
                Mode(scope: "code", match: "`[^`\\n]*`", relevance: 0),
            ]
        }

        // Code: the inside of `#(…)`, `#{…}`, argument lists and statements.
        // Nested brackets reuse these modes; content blocks switch to markup.
        let parens = Mode(begin: #"\("#, end: #"\)"#, keywords: keywords, relevance: 0)
        let braces = Mode(begin: #"\{"#, end: #"\}"#, keywords: keywords, relevance: 0)
        let content = Mode(begin: #"\["#, end: #"\]"#, relevance: 0)
        let codeModes: [Mode] = comments() + [
            string(), number(),
            Mode(scope: "title.function.invoke", match: .re(path + #"(?=[(\[])"#), relevance: 0),
            Mode(scope: "attr", match: .re(identifier + #"(?=[ \t]*:(?!:))"#), relevance: 0),
            parens, braces, content,
        ]
        parens.contains = codeModes
        braces.contains = codeModes

        // Code embedded in markup with `#`.
        let statementKeyword = "#(?:let|set|show|import|include|if|for|while|context|return|break|continue)(?![A-Za-z0-9_-])"
        let statement = Mode(begin: .re("(?=" + statementKeyword + ")"), end: "$", keywords: keywords, relevance: 0)
        statement.contains = [Mode(scope: "keyword", match: .re(statementKeyword), relevance: 0)] + codeModes
        let call = Mode(
            scope: "title.function.invoke", match: .re("#" + path + #"(?=[(\[])"#),
            starts: Mode(end: #"(?=[^(\[])|$"#, contains: [parens, content], relevance: 0), relevance: 0
        )
        let codeExpression = Mode(begin: #"#\("#, end: #"\)"#, keywords: keywords, contains: codeModes, relevance: 0)
        let codeBlock = Mode(begin: #"#\{"#, end: #"\}"#, keywords: keywords, contains: codeModes, relevance: 0)
        let variable = Mode(scope: "variable", match: .re("#" + path), relevance: 0)
        let embedded = [statement, call, codeExpression, codeBlock, variable]

        let math = Mode(scope: "formula", begin: #"\$"#, end: #"\$"#, relevance: 0)
        math.contains = [escape(), string(), Mode(scope: "number", match: #"\b\d+(?:\.\d+)?\b"#, relevance: 0)]
            + embedded + comments()

        let markup: [Mode] = comments() + raw() + [
            escape(),
            Mode(scope: "section", match: #"^[ \t]*=+[ \t][^\n]*"#, relevance: 0),
            Mode(scope: "bullet", match: #"^[ \t]*(?:[-+]|\d+\.|/[ \t][^:\n]*:)(?=[ \t])"#, relevance: 0),
            Mode(scope: "strong", match: #"(?<![\w*])\*[^*\s](?:[^*\n]*[^*\s])?\*(?![\w*])"#, relevance: 0),
            Mode(scope: "emphasis", match: #"(?<![\w_])_[^_\s](?:[^_\n]*[^_\s])?_(?![\w_])"#, relevance: 0),
            Mode(scope: "symbol", match: #"<[A-Za-z0-9_][A-Za-z0-9_\-.:]*>"#, relevance: 0),
            Mode(scope: "symbol", match: #"@[A-Za-z0-9_](?:[A-Za-z0-9_\-.:]*[A-Za-z0-9_])?"#, relevance: 0),
            Mode(scope: "link", match: #"https?://[^\s<>\[\]()]+"#, relevance: 0),
            math,
        ] + embedded
        content.contains = markup

        return LanguageDefinition(
            name: "typst",
            aliases: ["typ"],
            disableAutodetect: true,
            root: Mode(contains: markup)
        )
    }
}
