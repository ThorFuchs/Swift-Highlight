import Foundation

extension LanguageCatalog {
    /// GraphQL. Port of highlight.js `languages/graphql.js`.
    public static let graphql = LanguageDescriptor(name: "graphql", aliases: ["gql"]) {
        let gqlName = "[_A-Za-z][_0-9A-Za-z]*"
        return LanguageDefinition(
            name: "graphql",
            aliases: ["gql"],
            caseInsensitive: true,
            root: Mode(
                keywords: [
                    "keyword": [
                        "query", "mutation", "subscription", "type", "input", "schema", "directive",
                        "interface", "union", "scalar", "fragment", "enum", "on",
                    ],
                    "literal": ["true", "false", "null"],
                ],
                illegal: ["[;<']", "BEGIN"],
                contains: [
                    CommonModes.hashCommentMode,
                    CommonModes.quoteStringMode,
                    CommonModes.numberMode,
                    Mode(scope: "punctuation", match: "[.]{3}", relevance: 0),
                    Mode(scope: "punctuation", begin: #"[\!\(\)\:\=\[\]\{\|\}]{1}"#, relevance: 0),
                    Mode(scope: "variable", begin: #"\$"#, end: #"\W"#, relevance: 0, excludeEnd: true),
                    Mode(scope: "meta", match: #"@\w+"#, excludeEnd: true),
                    Mode(
                        scope: "symbol",
                        begin: .re(RegexSource.concat(gqlName, RegexSource.lookahead(#"\s*:"#))),
                        relevance: 0
                    ),
                ]
            )
        )
    }
}
