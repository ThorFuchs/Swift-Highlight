import Foundation

extension LanguageCatalog {
    /// Vega-Lite specifications. An original grammar for this package: the
    /// `json` grammar plus Vega expressions in strings, where field accesses
    /// on `datum`, `event`, `item` and `parent` (`datum.year`,
    /// `datum["a b"]`) are coloured as variables
    /// (`"filter": "datum.year > 2000"`), and `"$schema"` as metadata.
    /// Automatic detection is disabled, so name the language (`vega-lite` or
    /// `vl`) explicitly.
    public static let vegaLite = LanguageDescriptor(name: "vega-lite", aliases: ["vl"]) {
        JSONSpecGrammar.definition(
            name: "vega-lite",
            aliases: ["vl"],
            inString: [
                Mode(
                    scope: "variable",
                    match: #"\b(?:datum|event|item|parent)\b(?:\.[A-Za-z_$][A-Za-z0-9_$]*|\[(?:'[^'\n]*'|\\"[^"\\\n]*\\"|\d+)\])+"#,
                    relevance: 0
                ),
            ]
        )
    }

    /// Apache ECharts option objects in JSON. An original grammar for this
    /// package: the `json` grammar plus formatter templates in strings —
    /// `{a}`, `{b}`, `{c}`, `{d}`, `{@field}`, `{@[1]}`, date parts such as
    /// `{yyyy}` and rich-text styles (`{title|…}`) are coloured as template
    /// variables. Automatic detection is disabled, so name the language
    /// (`echarts`) explicitly.
    public static let echarts = LanguageDescriptor(name: "echarts") {
        JSONSpecGrammar.definition(
            name: "echarts",
            aliases: [],
            inString: [
                Mode(scope: "template-variable", match: #"\{@?(?:\[\d+\]|[A-Za-z0-9_.]+)\}|\{[A-Za-z_][A-Za-z0-9_]*\|"#, relevance: 0),
            ]
        )
    }

    /// AntV G2 specifications in JSON. An original grammar for this package:
    /// the `json` grammar under the name the `g2` code fence uses. Automatic
    /// detection is disabled, so name the language (`g2`) explicitly.
    public static let g2 = LanguageDescriptor(name: "g2") {
        JSONSpecGrammar.definition(name: "g2", aliases: [], inString: [])
    }
}

/// JSON with extra modes inside strings, for diagram specifications.
enum JSONSpecGrammar {
    static func definition(name: String, aliases: [String], inString: [Mode]) -> LanguageDefinition {
        let escape = Mode(scope: "char.escape", match: #"\\(?:u[0-9A-Fa-f]{4}|.)"#, relevance: 0)
        let attribute = Mode(
            scope: "attr",
            begin: #""(?=(?:\\.|[^\\"\r\n])*"\s*:)"#,
            end: "\"",
            contains: [escape],
            relevance: 0
        )
        let schema = Mode(scope: "meta", match: #""\$schema"(?=\s*:)"#, relevance: 0)
        let string = Mode(scope: "string", begin: "\"", end: "\"", illegal: [#"\n"#],
                          contains: [Mode(scope: "char.escape", match: #"\\(?:u[0-9A-Fa-f]{4}|.)"#, relevance: 0)] + inString,
                          relevance: 0)
        return LanguageDefinition(
            name: name,
            aliases: aliases,
            disableAutodetect: true,
            root: Mode(
                illegal: [#"\S"#],
                contains: [
                    schema,
                    attribute,
                    Mode(scope: "punctuation", match: #"[{}\[\],:]"#, relevance: 0),
                    string,
                    Mode(scope: "literal", match: #"\b(?:true|false|null)\b"#, relevance: 0),
                    CommonModes.cNumberMode,
                    CommonModes.cLineCommentMode,
                    CommonModes.cBlockCommentMode,
                ]
            )
        )
    }
}
