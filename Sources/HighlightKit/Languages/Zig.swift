import Foundation

extension LanguageCatalog {
    /// Zig. Port of `src/languages/zig.js` from highlightjs-zig 1.0.2
    /// (MIT License, copyright 2021 Ash Ametrine and Amy Rose).
    ///
    /// The upstream grammar emits the non-standard scope `numbers` for
    /// numeric literals; `CodeRole` maps it to `number`. Function names after
    /// `fn` carry the container scope `function` and are therefore plain, as
    /// upstream. As upstream, the literal rule has no word boundaries, so
    /// `null` inside `nullable` is coloured as a literal. Automatic detection
    /// is disabled so this plugin grammar never changes what core grammars
    /// detect; name the language explicitly.
    public static let zig = LanguageDescriptor(name: "zig") {
        let commentTags = Mode(scope: "title", match: #"\b(TODO|FIXME|XXX|NOTE)\b:?"#, relevance: 0)
        let comments = Mode(
            scope: "comment",
            contains: [commentTags],
            variants: [
                Mode(begin: "//[!/](?=[^/])", end: "$"), // documentation
                Mode(begin: "//", end: "$"),
            ],
            relevance: 0
        )
        let stringContent = Mode(
            scope: "string",
            variants: [
                Mode(match: #"\\([nrt'"\\]|(x[0-9a-fA-F]{2})|(u\{[0-9a-fA-F]+\}))"#), // escape
                Mode(match: #"\\."#), // invalid escape
            ],
            relevance: 0
        )
        let strings = Mode(
            scope: "string",
            contains: [stringContent],
            variants: [
                Mode(begin: "\"", end: "\""),
                Mode(begin: #"\'"#, end: #"\'"#),
                Mode(begin: #"\\\\"#, end: "$"), // multi-line
            ],
            relevance: 0
        )
        let types = Mode(
            scope: "type",
            variants: [
                Mode(match: #"\b(f16|f32|f64|f128|u\d+|i\d+|isize|usize|comptime_int|comptime_float)\b"#, relevance: 2),
                Mode(
                    match: #"\b(c_short|c_ushort|c_int|c_uint|c_long|c_ulong|c_longlong|c_ulonglong|c_longdouble|c_void)\b"#,
                    relevance: 1
                ),
                Mode(match: #"\b(bool|void|noreturn|type|anyerror|anyframe|anytype)\b"#, relevance: 0),
            ]
        )
        let operators = Mode(
            scope: "operator",
            variants: [
                Mode(match: #"\[*c\]"#), // C pointer
                Mode(match: "(==|!=)"),
                Mode(match: #"(-%?|\+%?|\*%?|/|%)=?"#),
                Mode(match: #"(<<%?|>>|!|&|\^|\|)=?"#),
                Mode(match: #"(==|\+\+|\*\*|->)"#),
            ],
            relevance: 0
        )
        let function = Mode(
            scope: "function",
            variants: [
                Mode(beginKeywords: "fn", end: "([_a-zA-Z][_a-zA-Z0-9]*)", excludeBegin: true),
            ],
            relevance: 0
        )
        let numbers = Mode(
            scope: "numbers",
            variants: [
                Mode(match: #"\b[0-9][0-9_]*(\.[0-9][0-9_]*)?([eE][+-]?[0-9_]+)?\b"#), // float
                Mode(match: #"\b[0-9][0-9_]*\b"#),
                Mode(match: #"\b0x[a-fA-F0-9_]+\b"#),
                Mode(match: #"\b0o[0-7_]+\b"#),
                Mode(match: #"\b0b[01_]+\b"#),
            ],
            relevance: 0
        )
        return LanguageDefinition(
            name: "zig",
            disableAutodetect: true,
            root: Mode(
                keywords: Keywords(stringLiteral:
                    "pub align allowzero and asm async await break catch comptime|10 const continue defer "
                    + "else enum errdefer export extern false fn for if inline noalias null or orelse packed promise "
                    + "resume return linksection struct suspend nosuspend noinline callconv switch test threadlocal true try undefined union unreachable|10 "
                    + "usingnamespace var volatile while error"
                ),
                contains: [
                    Mode(scope: "literal", match: "(true|false|null|undefined)"),
                    strings,
                    comments,
                    types,
                    function,
                    Mode(scope: "built_in", match: "@[_a-zA-Z][_a-zA-Z0-9]*"),
                    Mode(begin: #"@import\("#, relevance: 10),
                    operators,
                    numbers,
                ]
            )
        )
    }
}
