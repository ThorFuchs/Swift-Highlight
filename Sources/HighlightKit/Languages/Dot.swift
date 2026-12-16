import Foundation

extension LanguageCatalog {
    /// Graphviz DOT source. An original grammar for this package; it has no
    /// highlight.js counterpart.
    ///
    /// It recognizes the graph keywords (case-insensitive, as in DOT),
    /// `->` and `--` edges, attribute names before `=`, quoted strings with
    /// escapes, HTML labels (`<…>`, nested), ports and compass points
    /// (`a:p1:ne`), numerals, and `//`, `/* */` and
    /// line-leading `#` comments. It doesn't check graph structure. Automatic
    /// detection is disabled, so name the language (`dot`, `gv` or
    /// `graphviz`) explicitly.
    public static let dot = LanguageDescriptor(name: "dot", aliases: ["gv", "graphviz"]) {
        // HTML-like labels nest angle brackets: <<b>bold</b>>.
        let nested = Mode(begin: "<", end: ">", relevance: 0)
        nested.contains = [Mode.selfReference]
        let htmlLabel = Mode(scope: "string", begin: "<", end: ">", contains: [nested], relevance: 0)
        return LanguageDefinition(
            name: "dot",
            aliases: ["gv", "graphviz"],
            caseInsensitive: true,
            disableAutodetect: true,
            root: Mode(
                keywords: Keywords(
                    pattern: #"[A-Za-z_][A-Za-z0-9_]*"#,
                    ["keyword": "strict graph digraph subgraph node edge"]
                ),
                contains: [
                    CommonModes.comment("//", "$") { $0.relevance = 0 },
                    CommonModes.comment(#"/\*"#, #"\*/"#) { $0.relevance = 0 },
                    // C preprocessor output lines, which DOT ignores.
                    Mode(scope: "comment", begin: #"^[ \t]*#"#, end: "$", relevance: 0),
                    Mode(scope: "string", begin: "\"", end: "\"", contains: [CommonModes.backslashEscape], relevance: 0),
                    htmlLabel,
                    Mode(scope: "operator", match: "->|--", relevance: 0),
                    // Ports and compass points after a node: `a:p1:ne`, `b:s`.
                    Mode(scope: "symbol", match: #"(?<=[A-Za-z0-9_"]):[A-Za-z_][A-Za-z0-9_]*(?::(?:n|ne|e|se|s|sw|w|nw|c|_)\b)?"#, relevance: 0),
                    // An attribute name: `color=red`, `[shape = box]`.
                    Mode(scope: "attr", match: #"[A-Za-z_][A-Za-z0-9_]*(?=[ \t]*=)"#, relevance: 0),
                    Mode(scope: "number", match: #"(?<![A-Za-z0-9_.])-?(?:\.[0-9]+|[0-9]+(?:\.[0-9]*)?)(?![A-Za-z0-9_])"#, relevance: 0),
                ]
            )
        )
    }
}
