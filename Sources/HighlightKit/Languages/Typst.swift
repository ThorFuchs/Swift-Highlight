import Foundation

extension LanguageCatalog {
    /// Typst markup. An original grammar for this package; highlight.js has
    /// no Typst grammar.
    ///
    /// It covers Typst's three syntactic modes:
    ///
    /// - **Markup**: headings, list and term markers, `*strong*`,
    ///   `_emphasis_`, raw text in backticks, labels (`<intro>`),
    ///   references (`@intro`), URLs, escapes and comments.
    /// - **Code** after `#`: keywords (`#let`, `#set`, `#show`, `#import`,
    ///   …), function calls with their arguments and trailing content blocks,
    ///   `#{ … }` code blocks and `#( … )` expressions, with strings,
    ///   numbers with units, `none`/`auto`/`true`/`false` and nested
    ///   `[ … ]` content that is highlighted as markup again.
    /// - **Math** between `$` signs, coloured as a formula, with embedded
    ///   `#` expressions and strings.
    ///
    /// The grammar is lexical: it doesn't evaluate show rules or resolve
    /// names, so a language server's semantic tokens can refine it. A `#`
    /// statement such as `#let` ends at the end of its line or at `;`, and
    /// `*strong*` and `_emphasis_` end at the end of their line. Automatic
    /// detection is disabled, so name the language (`typst` or `typ`)
    /// explicitly.
    public static let typst = LanguageDescriptor(name: "typst", aliases: ["typ"]) {
        let identifier = #"[A-Za-z_][A-Za-z0-9_-]*"#
        let statementKeywords = [
            "let", "set", "show", "import", "include", "if", "for", "while",
            "context", "return", "break", "continue",
        ]
        let codeKeywords = Keywords(
            pattern: identifier,
            [
                "keyword": "let set show import include if else for in while context return break continue as and or not",
                "literal": "none auto true false",
            ]
        )

        let escape = Mode(scope: "char.escape", match: #"\\(?:u\{[0-9A-Fa-f]+\}|[^\s])"#, relevance: 0)
        let lineComment = Mode(scope: "comment", begin: "//", end: "$", relevance: 0)
        let blockComment = Mode(scope: "comment", begin: #"/\*"#, end: #"\*/"#, relevance: 0)
        blockComment.contains = [Mode.selfReference]
        let string = Mode(
            scope: "string",
            begin: "\"",
            end: "\"",
            contains: [Mode(scope: "char.escape", match: #"\\(?:u\{[0-9A-Fa-f]+\}|.)"#, relevance: 0)],
            relevance: 0
        )
        let number = Mode(
            scope: "number",
            match: #"(?<![A-Za-z0-9_.-])\d+(?:\.\d+)?(?:e[+-]?\d+)?(?:pt|mm|cm|in|em|fr|deg|rad|%)?(?![A-Za-z0-9_])"#,
            relevance: 0
        )
        let label = Mode(scope: "symbol", match: #"<[A-Za-z0-9_:.-]+>"#, relevance: 0)
        let reference = Mode(scope: "link", match: #"@[A-Za-z0-9_:.-]*[A-Za-z0-9_]"#, relevance: 0)
        let url = Mode(scope: "link", match: #"https?://[^\s<>()\[\]]+[^\s<>()\[\].,;:!?]"#, relevance: 0)
        let rawFence = Mode(scope: "code", begin: "`{3,}", end: "`{3,}", endSameAsBegin: true, relevance: 0)
        let rawInline = Mode(scope: "code", match: "`[^`\n]*`", relevance: 0)

        // Code: inside #{…}, #(…), argument lists and statements.
        let call = Mode(scope: "title.function.invoke", match: .re(identifier + #"(?=[(\[])"#), relevance: 0)
        let field = Mode(scope: "property", match: .re(#"(?<=\.)"# + identifier), relevance: 0)
        let named = Mode(scope: "attr", match: .re(identifier + #"(?=\s*:(?!:))"#), relevance: 0)
        let operators = Mode(scope: "operator", match: #"=>|==|!=|<=|>=|\+=|-=|\*=|/=|\.\.|[+\-*/=<>]"#, relevance: 0)
        let codeGroup = Mode(begin: #"\("#, end: #"\)"#, keywords: codeKeywords, relevance: 0)
        let codeBlock = Mode(begin: #"\{"#, end: #"\}"#, keywords: codeKeywords, relevance: 0)
        let content = Mode(begin: #"\["#, end: #"\]"#, relevance: 0)
        let math = Mode(scope: "formula", begin: #"\$"#, end: #"\$"#, relevance: 0)

        let codeContains: [Mode] = [
            lineComment, blockComment, string, rawFence, rawInline, label,
            number, named, call, field, codeGroup, codeBlock, content, math, operators,
        ]
        codeGroup.contains = codeContains
        codeBlock.contains = codeContains

        // A `#` expression embedded in markup or math.
        let hashStatement = Mode(
            begin: .re("#(?:" + statementKeywords.joined(separator: "|") + ")(?![A-Za-z0-9_-])"),
            beginScope: "keyword",
            end: #"$|;"#,
            keywords: codeKeywords,
            contains: codeContains,
            relevance: 0
        )
        let hashCall = Mode(
            begin: .re("#" + identifier + #"(?:\.[A-Za-z_][A-Za-z0-9_]*)*(?=[(\[])"#),
            beginScope: "title.function.invoke",
            end: #"(?![(\[])"#,
            contains: [codeGroup, content],
            relevance: 0
        )
        let hashLiteral = Mode(
            scope: "literal",
            match: #"#(?:none|auto|true|false)(?![A-Za-z0-9_-])"#,
            relevance: 0
        )
        let hashVariable = Mode(
            scope: "variable",
            match: .re("#" + identifier + #"(?:\.[A-Za-z_][A-Za-z0-9_]*)*"#),
            relevance: 0
        )
        let hashBlock = Mode(begin: #"#\{"#, end: #"\}"#, keywords: codeKeywords, contains: codeContains, relevance: 0)
        let hashGroup = Mode(begin: #"#\("#, end: #"\)"#, keywords: codeKeywords, contains: codeContains, relevance: 0)
        let hashExpressions = [hashStatement, hashBlock, hashGroup, hashCall, hashLiteral, hashVariable]

        math.contains = [escape, lineComment, blockComment, string] + hashExpressions

        let strong = Mode(scope: "strong", begin: #"\*(?=\S)"#, end: #"\*|$"#, relevance: 0)
        let emphasis = Mode(scope: "emphasis", begin: #"(?<![A-Za-z0-9])_(?=\S)"#, end: #"_|$"#, relevance: 0)
        let inline: [Mode] = [
            escape, lineComment, blockComment, rawFence, rawInline, math,
        ] + hashExpressions + [label, reference, url, strong, emphasis]
        strong.contains = inline.filter { $0 !== strong }
        emphasis.contains = inline.filter { $0 !== emphasis }

        let heading = Mode(scope: "section", begin: #"^[ \t]*=+(?=[ \t])"#, end: "$", contains: inline, relevance: 0)
        let listMarker = Mode(scope: "bullet", match: #"^[ \t]*(?:[-+]|\d+\.|/)(?=[ \t])"#, relevance: 0)
        let markup: [Mode] = [heading, listMarker] + inline
        content.contains = markup

        return LanguageDefinition(
            name: "typst",
            aliases: ["typ"],
            disableAutodetect: true,
            root: Mode(contains: markup)
        )
    }
}
