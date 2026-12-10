import Foundation

extension LanguageCatalog {
    /// Protocol Buffers. Port of highlight.js `languages/protobuf.js`.
    public static let protobuf = LanguageDescriptor(name: "protobuf", aliases: ["proto"]) {
        LanguageDefinition(
            name: "protobuf",
            aliases: ["proto"],
            root: Mode(
                keywords: [
                    "keyword": ["package", "import", "option", "optional", "required", "repeated", "group", "oneof"],
                    "type": [
                        "double", "float", "int32", "int64", "uint32", "uint64", "sint32", "sint64",
                        "fixed32", "fixed64", "sfixed32", "sfixed64", "bool", "string", "bytes",
                    ],
                    "literal": ["true", "false"],
                ],
                contains: [
                    CommonModes.quoteStringMode,
                    CommonModes.numberMode,
                    CommonModes.cLineCommentMode,
                    CommonModes.cBlockCommentMode,
                    // CLASS_DEFINITION
                    Mode(
                        scope: [1: "keyword", 2: "title.class"],
                        match: [#"(message|enum|service)\s+"#, CommonModes.identRe]
                    ),
                    Mode(
                        scope: "function",
                        beginKeywords: "rpc",
                        end: "[{;]",
                        keywords: "rpc returns",
                        excludeEnd: true
                    ),
                    // match enum items (relevance): BLAH = ...;
                    Mode(begin: #"^\s*[A-Z_]+(?=\s*=[^\n]+;$)"#),
                ]
            )
        )
    }
}
