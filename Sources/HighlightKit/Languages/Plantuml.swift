import Foundation

extension LanguageCatalog {
    /// PlantUML diagram source. An original grammar for this package; it has
    /// no highlight.js counterpart.
    ///
    /// It covers what all diagrams share and gives the non-UML diagram types
    /// their own syntax:
    ///
    /// - **Everywhere**: `@startuml`/`@enduml` and the other block markers,
    ///   `'` and `/' … '/` comments, preprocessor directives (`!include`,
    ///   `!theme`, `!function`, `!if`, …) with `$variables` and `%builtins()`,
    ///   `<style>` blocks (selectors, properties, colours, `@media`) and
    ///   Creole markup in labels (`<b>`, `<color:red>`, `<&icon>`,
    ///   `<:emoji:>`, `\n`).
    /// - **UML diagrams** (also without `@startuml`): statement keywords of
    ///   the sequence, class, activity, component, deployment, state, object,
    ///   use case, timing and archimate diagrams, arrows (with heads,
    ///   colours, directions and crow's feet such as `||--o{`), message and
    ///   relation labels after an arrow, stereotypes (`<<Entity>>`),
    ///   member visibility, methods and types, `{static}` modifiers,
    ///   activity actions (`:text;`), conditions, swimlanes, separators,
    ///   `[component]` names, timing markers (`@100`), `skinparam` and C4
    ///   macros (`Person(…)`, `Rel(…)`).
    /// - **Mind maps and WBS**: node bullets (`**`, `+++`, `--_`).
    /// - **Gantt charts**: task names (`[Build]`), separators and the
    ///   constraint vocabulary (`lasts`, `starts at`, `is colored in`, …).
    /// - **JSON and YAML** data, **Salt** wireframes, **EBNF** grammars,
    ///   **regular expressions**, **Creole** documents, **charts**, **Chen**
    ///   ER diagrams, **nwdiag** and **packetdiag** networks, and `@startdot`
    ///   (highlighted as DOT) and `@startmath`/`@startlatex` (as LaTeX).
    ///
    /// It doesn't parse diagram structure. Automatic detection is disabled,
    /// so name the language (`plantuml`, `puml`, `pu`, `iuml` or `wsd`)
    /// explicitly.
    public static let plantuml = LanguageDescriptor(name: "plantuml", aliases: ["puml", "pu", "iuml", "wsd"]) {
        PlantUMLGrammar.definition()
    }
}

/// Builds the PlantUML grammar. Every helper returns a fresh mode, so no mode
/// object is shared between two places of the tree.
private enum PlantUMLGrammar {
    static let aliases = ["puml", "pu", "iuml", "wsd"]

    static func definition() -> LanguageDefinition {
        LanguageDefinition(
            name: "plantuml",
            aliases: aliases,
            disableAutodetect: true,
            root: Mode(
                keywords: umlKeywords(),
                contains: blocks() + [blockMarker()] + uml()
            )
        )
    }

    // MARK: Shared pieces

    static func comments() -> [Mode] {
        [
            Mode(scope: "comment", begin: #"/'"#, end: #"'/"#, relevance: 0),
            Mode(scope: "comment", begin: #"^[ \t]*'"#, end: "$", relevance: 0),
        ]
    }

    static func blockMarker() -> Mode {
        Mode(scope: "meta", match: #"^[ \t]*@(?:start|end)[a-z]+\b(?:\([^)\n]*\))?"#, relevance: 0)
    }

    static func variable() -> Mode {
        Mode(scope: "variable", match: #"\$[A-Za-z_][A-Za-z0-9_]*"#, relevance: 0)
    }

    static func builtin() -> Mode {
        Mode(scope: "built_in", match: #"%[A-Za-z_][A-Za-z0-9_]*(?=\()"#, relevance: 0)
    }

    static func string() -> Mode {
        Mode(scope: "string", begin: "\"", end: "\"|$", contains: [creoleEscape()], relevance: 0)
    }

    static func number() -> Mode {
        Mode(scope: "number", match: #"(?<![A-Za-z0-9_.#$%-])\d+(?:\.\d+)?%?(?![A-Za-z0-9_.])"#, relevance: 0)
    }

    static func color() -> Mode {
        Mode(scope: "number", match: #"#(?:[0-9a-fA-F]{8}|[0-9a-fA-F]{6}|[0-9a-fA-F]{3}|[A-Za-z]+)\b"#, relevance: 0)
    }

    static func stereotype() -> Mode {
        Mode(scope: "meta", match: #"<<[^<>\n]+>>"#, relevance: 0)
    }

    static func creoleEscape() -> Mode {
        Mode(scope: "char.escape", match: #"\\[nNtlr\\]"#, relevance: 0)
    }

    /// Creole markup inside labels: `<b>`, `</color>`, `<size:14>`,
    /// `<&icon>`, `<:emoji:>` and `\n`.
    static func creole() -> [Mode] {
        [
            Mode(scope: "symbol", match: #"<&[A-Za-z0-9_-]+(?:\{[^}\n]*\})?>|<:[A-Za-z0-9_+-]+:>"#, relevance: 0),
            Mode(
                scope: "tag",
                match: #"</?(?:b|i|u|s|w|strike|sub|sup|size|color|back|font|img|code|plain|del|ins|U\+[0-9A-Fa-f]+)(?::[^>\n]*)?>"#,
                relevance: 0
            ),
            creoleEscape(),
        ]
    }

    /// Preprocessor directives: `!include`, `!theme`, `!function`, `!$x = 1`.
    static func preprocessor() -> Mode {
        Mode(
            scope: "meta",
            begin: #"^[ \t]*!(?:[A-Za-z_]+|\$)"#,
            end: "$",
            contains: [variable(), builtin(), string(), Mode(scope: "operator", match: #"==|!=|&&|\|\||[=<>+-]"#, relevance: 0), number()],
            relevance: 0
        )
    }

    /// `<style> … </style>`: selectors, properties, colours and `@media`.
    static func styleBlock() -> Mode {
        Mode(
            begin: #"<style>"#,
            beginScope: "tag",
            end: #"</style>"#,
            endScope: "tag",
            contains: comments() + [
                Mode(scope: "keyword", match: #"@media\b"#, relevance: 0),
                Mode(scope: "selector-class", match: #"\.[A-Za-z_][A-Za-z0-9_-]*|:depth\(\d+\)"#, relevance: 0),
                // `Property value` at the start of a line inside a rule
                Mode(scope: [2: "attr"], match: .parts([#"^[ \t]*"#, #"[A-Za-z][A-Za-z0-9]*(?=[ \t]+[^{\s])"#]), relevance: 0),
                Mode(scope: [2: "selector-tag"], match: .parts([#"^[ \t]*"#, #"[A-Za-z][A-Za-z0-9_-]*(?=[ \t]*\{)"#]), relevance: 0),
                color(), number(),
            ],
            relevance: 0
        )
    }

    /// Pieces every block starts with.
    static func common() -> [Mode] {
        comments() + [preprocessor(), styleBlock(), variable(), builtin()]
    }

    /// `title`, `header`, `footer`, `caption` and `legend` text on one line.
    static func headline() -> Mode {
        Mode(
            scope: [2: "keyword"],
            match: .parts([#"^[ \t]*"#, #"(?:title|caption|header|footer|(?:center|left|right) (?:header|footer))\b(?=[ \t]+[^\s])"#]),
            starts: Mode(begin: #"[ \t]+"#, end: "$", contains: [Mode(scope: "string", begin: #"(?=\S)"#, end: "$", contains: creole(), relevance: 0)], relevance: 0),
            relevance: 0
        )
    }

    // MARK: UML

    static let keywordList = [
        // participants and elements
        "participant", "actor", "boundary", "control", "entity", "database", "collections", "queue",
        "class", "interface", "abstract", "enum", "annotation", "struct", "protocol", "exception", "record",
        "package", "namespace", "node", "folder", "frame", "cloud", "component", "usecase", "rectangle",
        "artifact", "card", "file", "hexagon", "label", "stack", "storage", "agent", "person",
        "state", "object", "map", "json", "yaml", "diamond", "circle", "archimate", "relationship", "port",
        "portin", "portout",
        // sequence
        "as", "autonumber", "activate", "deactivate", "destroy", "create", "return", "alt", "else",
        "opt", "loop", "par", "break", "critical", "group", "ref", "box", "end", "newpage", "hnote",
        "rnote", "note", "of", "over", "left", "right", "top", "bottom", "on", "link", "across",
        // activity
        "start", "stop", "kill", "detach", "if", "then", "elseif", "endif", "while", "endwhile",
        "repeat", "backward", "fork", "again", "split", "merge", "partition", "switch", "case",
        "endswitch", "is", "not", "equals", "endfork", "endmerge", "endsplit",
        // class and component relations, layout
        "extends", "implements", "together", "remove", "hide", "show", "restore", "skinparam", "skin",
        "title", "header", "footer", "legend", "caption", "center", "scale", "direction", "to",
        "allowmixing", "mainframe", "sprite", "style", "endlegend", "endtitle", "endheader",
        "endfooter", "endnote", "endrnote", "endhnote", "endsprite", "endstyle", "endbox",
        // timing
        "clock", "binary", "concise", "robust", "analog", "has", "with", "period", "pulse", "offset",
        "highlight",
    ]

    static func umlKeywords() -> Keywords {
        Keywords(
            pattern: #"[A-Za-z][A-Za-z0-9_]*"#,
            [
                "keyword": Keywords.Group(words: keywordList.map { $0 + "|0" }),
                "literal": "true false",
            ]
        )
    }

    /// Arrow heads on the left and right, a body of dashes or dots that may
    /// carry `[#colour,style]` and a direction, as in `-[#red]->` or `-up->`,
    /// and crow's feet such as `||--o{`.
    static let arrowPattern: String = {
        let left = #"(?:[|}][|o]|<\|?|<<|\\\\|//|[*o#x}+])?"#
        let modifier = #"(?:\[[^\]\n]*\]|up|down|left|right|le|ri|do|u|d|l|r)"#
        let body = RegexSource.either(
            #"-+(?:"# + modifier + #"-*)?"#,
            #"\.+(?:"# + modifier + #"\.*)?"#,
            "=+"
        )
        let right = #"(?:[|o][|{]|\|?>>?|\\\\|//|[*#}{+]|>?[ox](?![A-Za-z0-9_]))?"#
        return #"(?<![A-Za-z0-9_<>|*#\}])(?=\S{2})"# + left + body + right + #"(?![A-Za-z0-9_\-.>])"#
    }()

    /// Text after an arrow up to the end of the line; a `:` label there is
    /// coloured as a string.
    static func afterArrow() -> Mode {
        Mode(
            end: "$",
            contains: [
                Mode(scope: [1: "punctuation", 3: "string"], match: .parts([":", #"[ \t]*"#, #"[^\n]*"#]), relevance: 0),
                string(), stereotype(), color(),
                Mode(scope: "string", match: #"\[[^\]\n]+\]"#, relevance: 0),
            ],
            relevance: 0
        )
    }

    static func uml() -> [Mode] {
        let typeName = #"[A-Za-z_][A-Za-z0-9_.]*(?:<[^>\n]*>)?(?:\[\])?\??"#
        return common() + creole() + [
            headline(),
            // == Separator == lines in sequence diagrams.
            Mode(scope: "section", match: #"^[ \t]*==[^=\n].*?==[ \t]*$"#, relevance: 0),
            // ... delays, ||| and ||45|| spacing
            Mode(scope: "punctuation", match: #"^[ \t]*(?:\.{3}(?:[^\n]*\.{3})?|\|\|\|?|\|\|\d+\|\|)[ \t]*$"#, relevance: 0),
            // |Swimlane| at the start of a line.
            Mode(scope: "title", match: #"^[ \t]*\|[^|\n]+\|"#, relevance: 0),
            // :action; in activity diagrams.
            Mode(scope: "string", match: #"^[ \t]*:[^\n]*?[;|<>/\]}][ \t]*$"#, relevance: 0),
            Mode(scope: [1: "keyword", 3: "string"],
                 match: .parts([#"\b(?:backward|detach)"#, #"[ \t]*"#, #":[^\n]*?[;|<>/\]}][ \t]*$"#]), relevance: 0),
            // conditions and branch labels: if (…) then (…)
            Mode(scope: [1: "keyword", 3: "string"],
                 match: .parts([#"\b(?:if|then|else|elseif|while|endwhile|is|not|case|switch|equals)"#, #"[ \t]*"#, #"\([^)\n]*\)"#]),
                 relevance: 0),
            stereotype(),
            string(),
            // skinparam name value
            Mode(scope: [1: "keyword", 2: "attr"], match: .parts([#"\bskinparam\b"#, #"[ \t]+[A-Za-z][A-Za-z0-9<>]*"#]), relevance: 0),
            // C4-PlantUML macros
            Mode(
                scope: "built_in",
                match: #"\b(?:Person|System|Container|Component|Rel|BiRel|Boundary|Enterprise_Boundary|System_Boundary|Container_Boundary|Deployment_Node|Node|Lay|AddElementTag|AddRelTag|UpdateElementStyle|UpdateRelStyle|UpdateBoundaryStyle|SetPropertyHeader|AddProperty|SHOW_LEGEND|LAYOUT_[A-Z_]+)[A-Za-z0-9_]*(?=\()"#,
                relevance: 0
            ),
            // {static}, {abstract}, {field}, {method}
            Mode(scope: "meta", match: #"\{(?:static|abstract|classifier|field|method|external)\}"#, relevance: 0),
            // member lines: visibility, `{static}`, a method or a field and its type
            Mode(
                scope: [2: "keyword", 4: "meta", 6: "title.function"],
                match: .parts([#"^[ \t]*"#, #"[+\-#~*]"#, #"[ \t]*"#, #"(?:\{[a-z]+\})?"#, #"[ \t]*"#, #"[A-Za-z_][A-Za-z0-9_]*(?=\()"#]),
                relevance: 0
            ),
            Mode(
                scope: [4: "meta", 6: "title.function"],
                match: .parts([#"^[ \t]*"#, "", "", #"(?:\{[a-z]+\}[ \t]*)?"#, "", #"[a-z_][A-Za-z0-9_]*(?=\()"#]),
                relevance: 0
            ),
            Mode(
                scope: [2: "keyword", 4: "meta", 8: "type"],
                match: .parts([
                    #"^[ \t]*"#, #"[+\-#~*]?"#, #"[ \t]*"#, #"(?:\{[a-z]+\})?"#, #"[ \t]*"#,
                    #"[A-Za-z_][A-Za-z0-9_]*"#, #"[ \t]*:[ \t]*"#, typeName + #"(?=[ \t]*(?:<<[^\n]*)?$)"#,
                ]),
                relevance: 0
            ),
            // a method's return type: `) : Decimal`
            Mode(scope: [3: "type"], match: .parts([#"\)"#, #"[ \t]*:[ \t]*"#, typeName + #"(?=[ \t]*(?:<<[^\n]*)?$)"#]), relevance: 0),
            // timing markers: @100, @+50, @clock
            Mode(scope: "symbol", match: #"@\+?\d+(?:\.\d+)?(?![A-Za-z0-9_])"#, relevance: 0),
            Mode(scope: [2: "symbol"], match: .parts([#"^[ \t]*"#, #"@[A-Za-z_][A-Za-z0-9_:.]*"#]), relevance: 0),
            Mode(scope: "operator", match: .re(arrowPattern), starts: afterArrow(), relevance: 0),
            Mode(scope: "literal", match: #"\[\*\]|\[H\*?\]"#, relevance: 0),
            // [Component] names
            Mode(scope: "string", match: #"\[[^\]\n]+\]"#, relevance: 0),
            color(),
            number(),
        ]
    }

    // MARK: Other diagram types

    /// A block such as `@startjson … @endjson` with its own contents.
    static func block(_ kinds: [String], keywords: Keywords? = nil, contains: [Mode]) -> Mode {
        Mode(
            begin: .re(#"^[ \t]*@start"# + RegexSource.either(kinds) + #"\b(?:\([^)\n]*\))?"#),
            beginScope: "meta",
            end: .re(#"^[ \t]*@end"# + RegexSource.either(kinds) + #"\b"#),
            endScope: "meta",
            keywords: keywords,
            contains: contains,
            relevance: 0
        )
    }

    /// A block whose body is another language: `@startdot`, `@startmath`.
    static func embedded(_ kinds: [String], language: String) -> Mode {
        Mode(
            scope: "meta",
            match: .re(#"^[ \t]*@start"# + RegexSource.either(kinds) + #"\b"#),
            starts: Mode(
                end: .re(#"^[ \t]*@end"# + RegexSource.either(kinds) + #"\b"#),
                subLanguage: [language],
                relevance: 0,
                returnEnd: true
            ),
            relevance: 0
        )
    }

    static func simpleKeywords(_ words: String, literal: String = "") -> Keywords {
        var groups: [String: Keywords.Group] = [
            "keyword": Keywords.Group(words: words.split(separator: " ").map { $0 + "|0" }),
        ]
        if !literal.isEmpty {
            groups["literal"] = Keywords.Group(words: literal.split(separator: " ").map { $0 + "|0" })
        }
        return Keywords(pattern: #"[A-Za-z][A-Za-z0-9_-]*"#, groups)
    }

    static func blocks() -> [Mode] {
        [
            embedded(["dot"], language: "dot"),
            embedded(["math", "latex"], language: "latex"),
            block(["json"], keywords: simpleKeywords("title", literal: "true false null"), contains: common() + creole() + jsonData()),
            block(["yaml"], keywords: simpleKeywords("title", literal: "true false null"), contains: common() + creole() + yamlData()),
            block(["mindmap", "wbs"], keywords: simpleKeywords("title caption header footer legend endlegend left right side top bottom to direction"),
                  contains: common() + creole() + mindmap()),
            block(["gantt"], keywords: ganttKeywords(), contains: common() + creole() + gantt()),
            block(["salt"], keywords: simpleKeywords("title"), contains: common() + creole() + salt()),
            block(["ebnf"], keywords: simpleKeywords("title"), contains: common() + creole() + ebnf()),
            block(["regex"], keywords: simpleKeywords("title"), contains: common() + creole() + [headline(), Mode(scope: "regexp", match: #"[^\s][^\n]*"#, relevance: 0)]),
            block(["creole"], contains: common() + creoleDocument()),
            block(["chart"], keywords: simpleKeywords(
                "title legend h-axis v-axis v2-axis bar line area scatter spacing grid stackMode annotation at label ticks",
                literal: "stacked grouped left right top bottom"
            ), contains: common() + creole() + [headline(), string(), Mode(scope: "operator", match: "-->", relevance: 0), color(), number()]),
            block(["chen"], keywords: simpleKeywords("title entity relationship"),
                  contains: common() + creole() + [headline(), stereotype(), string(),
                                                   Mode(scope: "operator", match: #"[-=](?:[0-9NM]|\([^)\n]*\))?[-=]"#, relevance: 0), number()]),
            block(["nwdiag", "packetdiag"], keywords: simpleKeywords("nwdiag packetdiag network group inet internet title"),
                  contains: common() + creole() + [
                      headline(), string(),
                      Mode(scope: "attr", match: #"[A-Za-z_][A-Za-z0-9_]*(?=[ \t]*=)"#, relevance: 0),
                      Mode(scope: [2: "number"], match: .parts([#"^[ \t]*"#, #"\d+(?:-\d+)?(?=[ \t]*:)"#]), relevance: 0),
                      Mode(scope: "operator", match: "--", relevance: 0),
                      color(), number(),
                  ]),
        ]
    }

    static func jsonData() -> [Mode] {
        [
            headline(),
            highlightLine(),
            Mode(scope: "attr", begin: #""(?=(?:\\.|[^\\"\n])*"\s*:)"#, end: "\"", relevance: 0),
            string(),
            Mode(scope: "number", match: #"-?\b\d+(?:\.\d+)?(?:[eE][+-]?\d+)?\b"#, relevance: 0),
            Mode(scope: "punctuation", match: #"[{}\[\],:]"#, relevance: 0),
        ]
    }

    /// `#highlight "path" / "to" / "key"` in JSON and YAML diagrams.
    static func highlightLine() -> Mode {
        Mode(scope: [1: "keyword", 3: "string"], match: .parts([#"#highlight\b"#, #"[ \t]*"#, #"[^\n]*"#]), relevance: 0)
    }

    static func yamlData() -> [Mode] {
        [
            headline(),
            highlightLine(),
            Mode(scope: "comment", begin: #"(?<=^|\s)#(?!highlight)"#, end: "$", relevance: 0),
            Mode(scope: [2: "bullet", 4: "attr"],
                 match: .parts([#"^[ \t]*"#, #"-?"#, #"[ \t]*"#, #"[^\s:#"'-][^\n:]*?(?=[ \t]*:(?:[ \t]|$))"#]), relevance: 0),
            Mode(scope: [2: "bullet"], match: .parts([#"^[ \t]*"#, #"-(?=[ \t])"#]), relevance: 0),
            string(),
            Mode(scope: "string", begin: "'", end: "'|$", relevance: 0),
            number(),
        ]
    }

    static func mindmap() -> [Mode] {
        [
            headline(),
            // node bullets: *, **, +++, ---, ###, with an optional `_` (no box)
            Mode(scope: [2: "bullet", 3: "number"],
                 match: .parts([#"^[ \t]*"#, #"(?:\*+|\++|-+|#+)[<>]?_?(?=[ \t:\[(])"#, #"(?:\[#[^\]\n]+\])?"#]), relevance: 0),
            Mode(scope: "string", begin: #"(?<=[*+\-#_\]][ \t]{0,4}):"#, end: ";", contains: creole(), relevance: 0),
            stereotype(), string(), number(),
        ]
    }

    static func ganttKeywords() -> Keywords {
        simpleKeywords(
            "project Project starts start ends end lasts last happens requires is are as at after before and then "
                + "in on to from for with colored completed closed open displays print between language "
                + "day days week weeks today title header footer legend caption note endnote endlegend "
                + "separator pause pauses saturday sunday monday tuesday wednesday thursday friday "
                + "scale printscale ganttscale daily weekly monthly quarterly yearly zoom hide show "
                + "footbox resources names deleted link links left right top bottom of over",
            literal: "true false"
        )
    }

    static func gantt() -> [Mode] {
        [
            headline(),
            // -- Section --
            Mode(scope: "section", match: #"^[ \t]*--[^-\n][^\n]*?--[ \t]*$"#, relevance: 0),
            // [Task] and [Task]'s
            Mode(scope: "string", match: #"\[[^\]\n]+\](?:'s)?"#, relevance: 0),
            // {Resource}
            Mode(scope: "variable", match: #"\{[^}\n]+\}"#, relevance: 0),
            Mode(scope: "number", match: #"(?<![A-Za-z0-9_.-])\d{4}[-/]\d{2}[-/]\d{2}\b"#, relevance: 0),
            color(), string(), number(),
        ]
    }

    static func salt() -> [Mode] {
        [
            headline(),
            // container openers: {+ {* {/ {# {! {- {^ {T {S {SI {S- {
            Mode(scope: "keyword", match: #"\{(?:SI|S-|[+*/#!\-^TS])?"#, relevance: 0),
            Mode(scope: "keyword", match: #"\}"#, relevance: 0),
            // [Button], [X] check boxes, (X) radio buttons, ^Droplist^
            Mode(scope: "literal", match: #"\[[ Xx]\]|\([ Xx]\)"#, relevance: 0),
            Mode(scope: "title", match: #"\[[^\]\n]+\]"#, contains: creole(), relevance: 0),
            Mode(scope: "string", match: #"\^[^^\n]*\^"#, relevance: 0),
            string(),
            // separators ..  ==  --  ~~
            Mode(scope: [2: "punctuation"], match: .parts([#"^[ \t]*"#, #"(?:\.\.|==|--|~~)(?=[ \t]*$)"#]), relevance: 0),
            Mode(scope: "punctuation", match: #"\|"#, relevance: 0),
            Mode(scope: [2: "bullet"], match: .parts([#"^[ \t]*"#, #"\++(?=[ \t])"#]), relevance: 0),
            number(),
        ]
    }

    static func ebnf() -> [Mode] {
        [
            headline(),
            Mode(scope: "comment", begin: #"\(\*"#, end: #"\*\)"#, relevance: 0),
            string(),
            Mode(scope: "string", begin: "'", end: "'|$", relevance: 0),
            Mode(scope: "meta", match: #"\?[^?\n]*\?"#, relevance: 0),
            Mode(scope: [2: "title"], match: .parts([#"^[ \t]*"#, #"[A-Za-z_][A-Za-z0-9_ -]*?(?=[ \t]*=)"#]), relevance: 0),
            Mode(scope: "operator", match: #"[=|;,\-]"#, relevance: 0),
            Mode(scope: "punctuation", match: #"[\[\]{}()]"#, relevance: 0),
        ]
    }

    static func creoleDocument() -> [Mode] {
        creole() + [
            Mode(scope: "section", match: #"^[ \t]*=+[ \t]+[^\n]*"#, contains: creole(), relevance: 0),
            Mode(scope: [2: "bullet"], match: .parts([#"^[ \t]*"#, #"(?:\*+|#+)(?=[ \t])"#]), relevance: 0),
            Mode(scope: "punctuation", match: #"\|=?"#, relevance: 0),
            Mode(scope: "strong", match: #"\*\*[^*\n]+\*\*"#, relevance: 0),
            Mode(scope: "emphasis", match: #"(?<!:)//[^/\n]+//"#, relevance: 0),
            Mode(scope: "code", match: #"\"\".+?\"\""#, relevance: 0),
            Mode(scope: "link", match: #"\[\[[^\]\n]+\]\]"#, relevance: 0),
            Mode(scope: "punctuation", match: #"^[ \t]*(?:----|====|____|\.\.\.\.)[ \t]*$"#, relevance: 0),
        ]
    }
}
