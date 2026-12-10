import Foundation

extension LanguageCatalog {
    /// LaTeX. Port of highlight.js `languages/latex.js`.
    public static let latex = LanguageDescriptor(name: "latex", aliases: ["tex"]) {
        let knownControlWords = RegexSource.either([
            "(?:NeedsTeXFormat|RequirePackage|GetIdInfo)",
            "Provides(?:Expl)?(?:Package|Class|File)",
            "(?:DeclareOption|ProcessOptions)",
            "(?:documentclass|usepackage|input|include)",
            "makeat(?:letter|other)",
            "ExplSyntax(?:On|Off)",
            "(?:new|renew|provide)?command",
            "(?:re)newenvironment",
            "(?:New|Renew|Provide|Declare)(?:Expandable)?DocumentCommand",
            "(?:New|Renew|Provide|Declare)DocumentEnvironment",
            "(?:(?:e|g|x)?def|let)",
            "(?:begin|end)",
            "(?:part|chapter|(?:sub){0,2}section|(?:sub)?paragraph)",
            "caption",
            "(?:label|(?:eq|page|name)?ref|(?:paren|foot|super)?cite)",
            "(?:alpha|beta|[Gg]amma|[Dd]elta|(?:var)?epsilon|zeta|eta|[Tt]heta|vartheta)",
            "(?:iota|(?:var)?kappa|[Ll]ambda|mu|nu|[Xx]i|[Pp]i|varpi|(?:var)rho)",
            "(?:[Ss]igma|varsigma|tau|[Uu]psilon|[Pp]hi|varphi|chi|[Pp]si|[Oo]mega)",
            "(?:frac|sum|prod|lim|infty|times|sqrt|leq|geq|left|right|middle|[bB]igg?)",
            "(?:[lr]angle|q?quad|[lcvdi]?dots|d?dot|hat|tilde|bar)",
        ].map { $0 + "(?![a-zA-Z@:_])" })
        let l3Regex = [
            // \module_function_name:signature or \__module_function_name:signature
            "(?:__)?[a-zA-Z]{2,}_[a-zA-Z](?:_?[a-zA-Z])+:[a-zA-Z]*",
            // \scope_module_and_name_type or \scope__module_ane_name_type
            "[lgc]__?[a-zA-Z](?:_?[a-zA-Z])*_[a-zA-Z]{2,}",
            // quarks \q_the_name and scan marks \s_the_name
            "[qs]__?[a-zA-Z](?:_?[a-zA-Z])+",
            // Other LaTeX3 macro names.
            "use(?:_i)?:[a-zA-Z]*",
            "(?:else|fi|or):",
            "(?:if|cs|exp):w",
            "(?:hbox|vbox):n",
            "::[a-zA-Z]_unbraced",
            "::[a-zA-Z:]",
        ].map { $0 + "(?![a-zA-Z:_])" }.joined(separator: "|")

        func l2Variants() -> [Mode] {
            [
                Mode(begin: "[a-zA-Z@]+"), // control word
                Mode(begin: "[^a-zA-Z@]?"), // control symbol
            ]
        }
        func doubleCaretVariants() -> [Mode] {
            [
                Mode(begin: #"\^{6}[0-9a-f]{6}"#),
                Mode(begin: #"\^{5}[0-9a-f]{5}"#),
                Mode(begin: #"\^{4}[0-9a-f]{4}"#),
                Mode(begin: #"\^{3}[0-9a-f]{3}"#),
                Mode(begin: #"\^{2}[0-9a-f]{2}"#),
                Mode(begin: #"\^{2}[\u0000-\u007f]"#),
            ]
        }
        func controlSequence() -> Mode {
            Mode(
                scope: "keyword",
                begin: #"\\"#,
                contains: [
                    Mode(begin: .re(knownControlWords), endsParent: true),
                    Mode(begin: .re(l3Regex), endsParent: true),
                    Mode(variants: doubleCaretVariants(), endsParent: true),
                    Mode(variants: l2Variants(), relevance: 0, endsParent: true),
                ],
                relevance: 0
            )
        }
        func everythingButVerbatim() -> [Mode] {
            [
                controlSequence(),
                // MACRO_PARAM
                Mode(scope: "params", begin: #"#+\d?"#, relevance: 0),
                // DOUBLE_CARET_CHAR
                Mode(variants: doubleCaretVariants()),
                // SPECIAL_CATCODE
                Mode(scope: "built_in", begin: "[$&^_]", relevance: 0),
                // MAGIC_COMMENT
                Mode(scope: "meta", begin: "% ?!(T[eE]X|tex|BIB|bib)", end: "$", relevance: 10),
                CommonModes.comment("%", "$") { $0.relevance = 0 },
            ]
        }
        func braceGroupNoVerbatim() -> Mode {
            Mode(
                begin: #"\{"#,
                end: #"\}"#,
                contains: [Mode.selfReference] + everythingButVerbatim(),
                relevance: 0
            )
        }
        func argumentBraces() -> Mode {
            Mode(
                begin: #"\{"#,
                end: #"\}"#,
                contains: [braceGroupNoVerbatim()] + everythingButVerbatim(),
                relevance: 0,
                endsParent: true
            )
        }
        func argumentBrackets() -> Mode {
            Mode(
                begin: #"\["#,
                end: #"\]"#,
                contains: [braceGroupNoVerbatim()] + everythingButVerbatim(),
                relevance: 0,
                endsParent: true
            )
        }
        func spaceGobbler() -> Mode {
            Mode(begin: #"\s+"#, relevance: 0)
        }
        func argumentM() -> [Mode] { [argumentBraces()] }
        func argumentO() -> [Mode] { [argumentBrackets()] }
        func argumentAndThen(_ argument: [Mode], _ startsMode: Mode) -> Mode {
            Mode(
                contains: [spaceGobbler()],
                starts: Mode(contains: argument, starts: startsMode, relevance: 0)
            )
        }
        func csname(_ name: String, _ startsMode: Mode) -> Mode {
            Mode(
                begin: .re(#"\\"# + name + "(?![a-zA-Z@:_])"),
                keywords: Keywords(pattern: #"\\[a-zA-Z]+"#, keyword: Keywords.Group(words: [#"\"# + name])),
                contains: [spaceGobbler()],
                starts: startsMode,
                relevance: 0
            )
        }
        func beginEnv(_ envName: String, _ startsMode: Mode) -> Mode {
            // hljs.inherit({ begin, keywords, relevance }, ARGUMENT_AND_THEN(ARGUMENT_M, starts_mode))
            let mode = argumentAndThen(argumentM(), startsMode)
            mode.begin = .re(#"\\begin(?=[ \t]*(\r?\n[ \t]*)?\{"# + envName + #"\})"#)
            mode.keywords = Keywords(pattern: #"\\[a-zA-Z]+"#, keyword: Keywords.Group(words: [#"\begin"#]))
            mode.relevance = 0
            return mode
        }
        func verbatimDelimitedEqual(_ innerName: String = "string") -> Mode {
            Mode(
                scope: .name(innerName),
                begin: #"(.|\r?\n)"#,
                end: #"(.|\r?\n)"#,
                endSameAsBegin: true,
                excludeBegin: true,
                excludeEnd: true,
                endsParent: true
            )
        }
        func verbatimDelimitedEnv(_ envName: String) -> Mode {
            Mode(scope: "string", end: .re(#"(?=\\end\{"# + envName + #"\})"#))
        }
        func verbatimDelimitedBraces(_ innerName: String = "string") -> Mode {
            Mode(
                begin: #"\{"#,
                starts: Mode(
                    contains: [
                        Mode(
                            scope: .name(innerName),
                            end: "(?=\\})",
                            contains: [
                                Mode(begin: #"\{"#, end: #"\}"#, contains: [Mode.selfReference], relevance: 0),
                            ],
                            endsParent: true
                        ),
                    ],
                    endsParent: true
                ),
                relevance: 0
            )
        }

        var verbatim: [Mode] = ["verb", "lstinline"].map {
            csname($0, Mode(contains: [verbatimDelimitedEqual()]))
        }
        verbatim.append(csname("mint", argumentAndThen(argumentM(), Mode(contains: [verbatimDelimitedEqual()]))))
        verbatim.append(csname("mintinline", argumentAndThen(argumentM(), Mode(contains: [
            verbatimDelimitedBraces(),
            verbatimDelimitedEqual(),
        ]))))
        verbatim.append(csname("url", Mode(contains: [
            verbatimDelimitedBraces("link"),
            verbatimDelimitedBraces("link"),
        ])))
        verbatim.append(csname("hyperref", Mode(contains: [verbatimDelimitedBraces("link")])))
        verbatim.append(csname("href", argumentAndThen(argumentO(), Mode(contains: [verbatimDelimitedBraces("link")]))))
        for suffix in ["", #"\*"#] {
            verbatim.append(beginEnv("verbatim" + suffix, verbatimDelimitedEnv("verbatim" + suffix)))
            verbatim.append(beginEnv(
                "filecontents" + suffix,
                argumentAndThen(argumentM(), verbatimDelimitedEnv("filecontents" + suffix))
            ))
            for prefix in ["", "B", "L"] {
                verbatim.append(beginEnv(
                    prefix + "Verbatim" + suffix,
                    argumentAndThen(argumentO(), verbatimDelimitedEnv(prefix + "Verbatim" + suffix))
                ))
            }
        }
        verbatim.append(beginEnv(
            "minted",
            argumentAndThen(argumentO(), argumentAndThen(argumentM(), verbatimDelimitedEnv("minted")))
        ))

        return LanguageDefinition(
            name: "latex",
            aliases: ["tex"],
            root: Mode(contains: verbatim + everythingButVerbatim())
        )
    }
}
