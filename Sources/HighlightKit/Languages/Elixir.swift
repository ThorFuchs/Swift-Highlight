import Foundation

extension LanguageCatalog {
    /// Elixir. Port of highlight.js `languages/elixir.js`.
    public static let elixir = LanguageDescriptor(name: "elixir", aliases: ["ex", "exs"]) {
        let elixirIdentRe = #"[a-zA-Z_][a-zA-Z0-9_.]*(!|\?)?"#
        let elixirMethodRe = #"[a-zA-Z_]\w*[!?=]?|[-+~]@|<<|>>|=~|===?|<=>|[<>]=?|\*\*|[-/+%^&*~`|]|\[\]=?"#
        let keywords = [
            "after",
            "alias",
            "and",
            "case",
            "catch",
            "cond",
            "defstruct",
            "defguard",
            "do",
            "else",
            "end",
            "fn",
            "for",
            "if",
            "import",
            "in",
            "not",
            "or",
            "quote",
            "raise",
            "receive",
            "require",
            "reraise",
            "rescue",
            "try",
            "unless",
            "unquote",
            "unquote_splicing",
            "use",
            "when",
            "with|0",
        ]
        let literals = [
            "false",
            "nil",
            "true",
        ]
        let kws = Keywords(pattern: elixirIdentRe, [
            "keyword": Keywords.Group(words: keywords),
            "literal": Keywords.Group(words: literals),
        ])
        let subst = Mode(
            scope: "subst",
            begin: #"#\{"#,
            end: #"\}"#,
            keywords: kws
            // "contains" defined later
        )
        let number = Mode(
            scope: "number",
            begin: #"(\b0o[0-7_]+)|(\b0b[01_]+)|(\b0x[0-9a-fA-F_]+)|(-?\b[0-9][0-9_]*(\.[0-9_]+([eE][-+]?[0-9]+)?)?)"#,
            relevance: 0
        )
        // TODO (upstream): could be tightened
        let escapesRe = #"\\[\s\S]"#
        let backslashEscape = Mode(
            scope: "char.escape",
            match: .re(escapesRe),
            relevance: 0
        )
        // JS '[/|([{<"\']' — the `[` inside the class is escaped for ICU.
        let sigilDelimiters = #"[/|(\[{<"']"#
        // (begin, end) pairs of SIGIL_DELIMITER_MODES; each use builds
        // fresh modes (the port of `hljs.inherit(x, {...})`).
        let sigilDelimiterPairs: [(begin: String, end: String)] = [
            ("\"", "\""),
            ("'", "'"),
            (#"\/"#, #"\/"#),
            (#"\|"#, #"\|"#),
            (#"\("#, #"\)"#),
            (#"\["#, #"\]"#),
            (#"\{"#, #"\}"#),
            ("<", ">"),
        ]
        func escapeSigilEnd(_ end: String) -> Mode {
            Mode(
                scope: "char.escape",
                begin: .re(RegexSource.concat(#"\\"#, end)),
                relevance: 0
            )
        }
        let lowercaseSigil = Mode(
            scope: "string",
            begin: .re("~[a-z]" + "(?=" + sigilDelimiters + ")"),
            contains: sigilDelimiterPairs.map { x in
                Mode(
                    begin: .re(x.begin),
                    end: .re(x.end),
                    contains: [
                        escapeSigilEnd(x.end),
                        backslashEscape,
                        subst,
                    ]
                )
            }
        )
        let upcaseSigil = Mode(
            scope: "string",
            begin: .re("~[A-Z]" + "(?=" + sigilDelimiters + ")"),
            contains: sigilDelimiterPairs.map { x in
                Mode(
                    begin: .re(x.begin),
                    end: .re(x.end),
                    contains: [escapeSigilEnd(x.end)]
                )
            }
        )
        let regexSigil = Mode(
            scope: "regex",
            variants: [
                Mode(
                    begin: .re("~r" + "(?=" + sigilDelimiters + ")"),
                    contains: sigilDelimiterPairs.map { x in
                        Mode(
                            begin: .re(x.begin),
                            end: .re(RegexSource.concat(x.end, "[uismxfU]{0,7}")),
                            contains: [
                                escapeSigilEnd(x.end),
                                backslashEscape,
                                subst,
                            ]
                        )
                    }
                ),
                Mode(
                    begin: .re("~R" + "(?=" + sigilDelimiters + ")"),
                    contains: sigilDelimiterPairs.map { x in
                        Mode(
                            begin: .re(x.begin),
                            end: .re(RegexSource.concat(x.end, "[uismxfU]{0,7}")),
                            contains: [escapeSigilEnd(x.end)]
                        )
                    }
                ),
            ]
        )

        let string = Mode(
            scope: "string",
            contains: [
                CommonModes.backslashEscape,
                subst,
            ],
            variants: [
                Mode(begin: "\"\"\"", end: "\"\"\""),
                Mode(begin: "'''", end: "'''"),
                Mode(begin: "~S\"\"\"", end: "\"\"\"", contains: []), // override default
                Mode(begin: "~S\"", end: "\"", contains: []), // override default
                Mode(begin: "~S'''", end: "'''", contains: []), // override default
                Mode(begin: "~S'", end: "'", contains: []), // override default
                Mode(begin: "'", end: "'"),
                Mode(begin: "\"", end: "\""),
            ]
        )
        func function() -> Mode {
            Mode(
                scope: "function",
                beginKeywords: "def defp defmacro defmacrop",
                end: #"\B\b"#, // the mode is ended by the title
                contains: [
                    {
                        let m = CommonModes.titleMode
                        m.begin = .re(elixirIdentRe)
                        m.endsParent = true
                        return m
                    }(),
                ]
            )
        }
        let functionMode = function()
        let classMode: Mode = {
            let m = function()
            m.scope = "class"
            m.beginKeywords = "defimpl defmodule defprotocol defrecord"
            m.end = #"\bdo\b|$|;"#
            return m
        }()
        let elixirDefaultContains: [Mode] = [
            string,
            regexSigil,
            upcaseSigil,
            lowercaseSigil,
            CommonModes.hashCommentMode,
            classMode,
            functionMode,
            Mode(begin: "::"),
            Mode(
                scope: "symbol",
                begin: #":(?![\s:])"#,
                contains: [
                    string,
                    Mode(begin: .re(elixirMethodRe)),
                ],
                relevance: 0
            ),
            Mode(
                scope: "symbol",
                begin: .re(elixirIdentRe + ":(?!:)"),
                relevance: 0
            ),
            // Usage of a module, struct, etc.
            Mode(
                scope: "title.class",
                begin: #"(\b[A-Z][a-zA-Z0-9_]+)"#,
                relevance: 0
            ),
            number,
            Mode(
                scope: "variable",
                begin: #"(\$\W)|((\$|@@?)(\w+))"#
            ),
            // -> has been removed, capnproto always uses this grammar construct
        ]
        subst.contains = elixirDefaultContains

        return LanguageDefinition(
            name: "elixir",
            aliases: ["ex", "exs"],
            root: Mode(
                keywords: kws,
                contains: elixirDefaultContains
            )
        )
    }
}
