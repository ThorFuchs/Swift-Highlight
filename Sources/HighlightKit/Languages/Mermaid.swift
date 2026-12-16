import Foundation

extension LanguageCatalog {
    /// Mermaid diagram source. An original grammar for this package; it has
    /// no highlight.js counterpart.
    ///
    /// The diagram declaration (`flowchart`, `sequenceDiagram`, `gantt`,
    /// `architecture-beta`, …) selects a mode for the rest of the source, so
    /// each diagram type gets its own statement keywords and syntax:
    ///
    /// - **All diagrams**: YAML front matter between `---` lines (highlighted
    ///   as YAML), `%%{…}%%` directives, `%%` comments, `title`,
    ///   `accTitle` and `accDescr`, quoted strings with `#quot;` entities,
    ///   colours, numbers and dates.
    /// - **Flowcharts** (also `swimlane-beta` and `agentflow-beta`): links
    ///   with inline text (`-- yes -->`), edge IDs (`e1@-->`), node shapes,
    ///   `@{ shape: … }` metadata, `:::class` and `style`/`classDef`
    ///   properties.
    /// - **Sequence diagrams**: messages with activation (`->>+`), message
    ///   and note text, `rect rgb(…)` and participant metadata.
    /// - **Class and state diagrams**: annotations (`<<interface>>`),
    ///   member visibility, field and return types, generics (`~T~`),
    ///   methods, `[*]` and relation labels.
    /// - **Entity relationships**: cardinality links, attribute types, `PK`,
    ///   `FK` and `UK` keys.
    /// - **Gantt, journey and timeline**: sections, settings, task tags
    ///   (`done`, `crit`, `after`, …), dates and durations.
    /// - **Git graphs, pie, quadrant, XY, radar, sankey, packet, block,
    ///   architecture, C4, requirement, mindmap, kanban, treemap** and the
    ///   newer `venn-beta`, `wardley-beta`, `usecase-beta`, `cynefin-beta`,
    ///   `eventmodeling`, `ishikawa-beta`, `treeView-beta` and
    ///   `railroad-ebnf-beta` diagrams, each with its own keywords.
    ///
    /// It doesn't parse diagram structure, so arrow-like text inside
    /// unquoted labels can be coloured as an operator. Automatic detection is
    /// disabled, so name the language (`mermaid` or `mmd`) explicitly.
    public static let mermaid = LanguageDescriptor(name: "mermaid", aliases: ["mmd"]) {
        MermaidGrammar.definition()
    }
}

/// Builds the Mermaid grammar. Every helper returns a fresh mode, so no mode
/// object is shared between two places of the tree.
private enum MermaidGrammar {
    static let wordPattern = #"[A-Za-z][A-Za-z0-9_-]*"#

    static func definition() -> LanguageDefinition {
        LanguageDefinition(
            name: "mermaid",
            aliases: ["mmd"],
            disableAutodetect: true,
            root: Mode(
                contains: [frontMatter(), directive(), comment()] + diagrams() + generic()
            )
        )
    }

    // MARK: Shared pieces

    /// YAML front matter: `---` lines at the very start of the source.
    static func frontMatter() -> Mode {
        Mode(
            scope: "meta",
            match: #"(?<![\s\S])---[ \t]*$"#,
            starts: Mode(
                end: #"^---[ \t]*$"#,
                starts: Mode(scope: "meta", end: "---", relevance: 0),
                subLanguage: ["yaml"],
                relevance: 0,
                returnEnd: true
            ),
            relevance: 0
        )
    }

    static func directive() -> Mode {
        Mode(scope: "meta", begin: #"%%\{"#, end: #"\}%%"#, relevance: 0)
    }

    static func comment() -> Mode {
        Mode(scope: "comment", begin: #"%%(?!\{)"#, end: "$", relevance: 0)
    }

    static func entity() -> Mode {
        Mode(scope: "char.escape", match: #"#(?:[A-Za-z]+|\d+);"#, relevance: 0)
    }

    static func string() -> Mode {
        Mode(scope: "string", begin: "\"", end: "\"|$", contains: [entity()], relevance: 0)
    }

    static func singleQuoted() -> Mode {
        Mode(scope: "string", begin: "'", end: "'|$", relevance: 0)
    }

    static func color() -> Mode {
        Mode(scope: "number", match: #"#[0-9a-fA-F]{3,8}(?![0-9A-Za-z_])"#, relevance: 0)
    }

    static func rgb() -> Mode {
        Mode(scope: "number", match: #"\b(?:rgba?|hsla?)\([^)\n]*\)"#, relevance: 0)
    }

    static func number() -> Mode {
        Mode(
            scope: "number",
            match: #"(?<![A-Za-z0-9_.#/-])\d+(?:\.\d+)?(?:%|px|em)?(?![A-Za-z0-9_.])"#,
            relevance: 0
        )
    }

    static func date() -> Mode {
        Mode(
            scope: "number",
            match: #"(?<![A-Za-z0-9_.-])\d{4}-\d{2}-\d{2}(?:[ T]\d{2}:\d{2}(?::\d{2})?)?(?![A-Za-z0-9_.])"#,
            relevance: 0
        )
    }

    /// `title Text` and `title "Text"`.
    static func title() -> Mode {
        Mode(
            scope: [1: "keyword", 3: "string"],
            match: .parts([#"(?<![A-Za-z0-9_-])title\b"#, #"[ \t]*"#, #"[^\n]*"#]),
            relevance: 0
        )
    }

    /// `accTitle: …`, `accDescr: …` and `accDescr { … }`.
    static func accessibility() -> [Mode] {
        [
            Mode(scope: [1: "keyword", 2: "punctuation", 4: "string"],
                 match: .parts([#"\bacc(?:Title|Descr)[ \t]*"#, ":", #"[ \t]*"#, #"[^\n]*"#]), relevance: 0),
            Mode(scope: "string", begin: #"\baccDescr[ \t]*\{"#, beginScope: "keyword",
                 end: #"\}"#, relevance: 0),
        ]
    }

    /// `section Name` lines; the name is coloured as a section heading.
    static func section() -> Mode {
        Mode(scope: [1: "keyword", 3: "section"],
             match: .parts([#"(?<![A-Za-z0-9_-])section\b"#, #"[ \t]*"#, #"[^\n:]*"#]), relevance: 0)
    }

    /// Text after a colon to the end of the line: message, note and
    /// transition labels.
    static func colonLabel() -> Mode {
        Mode(scope: [1: "punctuation", 3: "string"],
             match: .parts([#":(?!::)"#, #"[ \t]*"#, #"[^\n]*"#]), relevance: 0)
    }

    static func classShorthand() -> Mode {
        Mode(scope: "selector-class", match: #":::[A-Za-z0-9_-]+"#, relevance: 0)
    }

    /// `style`, `classDef`, `linkStyle` and `cssClass` lines with
    /// `property:value` pairs.
    static func styleStatement() -> Mode {
        Mode(
            begin: #"(?<![A-Za-z0-9_-])(?:style|classDef|linkStyle|cssClass)\b"#,
            beginScope: "keyword",
            end: "$",
            keywords: Keywords(pattern: wordPattern, ["keyword": "default|0", "literal": "basis linear step cardinal monotoneX monotoneY natural"]),
            contains: [
                Mode(scope: "attr", match: #"[A-Za-z-]+(?=[ \t]*:)"#, relevance: 0),
                color(), rgb(), string(), number(),
            ],
            relevance: 0
        )
    }

    /// `@{ key: value, … }` metadata after a node.
    static func metadata() -> Mode {
        Mode(
            begin: #"@\{"#,
            beginScope: "punctuation",
            end: #"\}"#,
            endScope: "punctuation",
            contains: [
                Mode(scope: "attr", match: #"[A-Za-z_][A-Za-z0-9_-]*(?=[ \t]*:)"#, relevance: 0),
                string(), singleQuoted(), number(),
                Mode(scope: "literal", match: #"\b(?:true|false)\b"#, relevance: 0),
            ],
            relevance: 0
        )
    }

    /// Node shapes after an identifier: `[text]`, `(text)`, `{text}`,
    /// `((text))`, `[[text]]`, `{{text}}`, `>text]`, `[(text)]`, `([text])`.
    static let shapePattern = RegexSource.either(
        #"\[\[[^\]\n]*\]\]"#, #"\[[^\]\n]*\]"#,
        #"\(\(\([^)\n]*\)\)\)"#, #"\(\([^)\n]*\)\)"#, #"\([^)\n]*\)"#,
        #"\{\{[^}\n]*\}\}"#, #"\{[^}\n]*\}"#,
        #"\)\)[^(\n]*\(\("#, #"\)[^(\n]*\("#
    )

    static func shapes() -> Mode {
        Mode(scope: "string", match: .re(#"(?<=[A-Za-z0-9_])(?:"# + shapePattern + #"|>[^\]\n]*\])"#), relevance: 0)
    }

    /// Shapes with or without an ID, as in mind maps: `root((Plan))`, `[Idea]`.
    static func nodeShapes() -> [Mode] {
        [shapes(), Mode(scope: [2: "string"], match: .parts([#"^[ \t]*"#, shapePattern]), relevance: 0)]
    }

    /// Flowchart, class and state links, sequence messages and ER
    /// cardinalities.
    static let arrowPattern = RegexSource.either(
        // ER cardinality links: ||--o{, }|..|{
        #"[|}][|o](?:--|\.\.)[|o][|{]"#,
        // bidirectional sequence messages: <<->>, <<-->>
        "<<-{1,2}>>",
        // lost sequence messages: -x, --x
        "-{1,2}x(?![a-z0-9_])",
        // flowchart, class and state links: -->, ---, -.->, ==>, <-->, o--o, <|--, ..|>, ~~~
        #"(?:(?<![A-Za-z0-9_])[ox]|<\|?|\*)?(?:-+\.+-*|-{2,}|={2,}|\.{2,}|~{3,})(?:>>|\|>|>|\*|[ox)](?![A-Za-z0-9_]))?"#,
        // sequence messages: ->, ->>, -), --)
        #"-{1,2}>>?|-{1,2}\)"#
    )

    static func arrow() -> Mode {
        Mode(scope: "operator", match: .re(arrowPattern), relevance: 0)
    }

    /// Keywords for a diagram mode, matched as words with dashes
    /// (`x-axis`, `cherry-pick`, `quadrant-1`).
    static func keywords(_ keyword: String, literal: String = "", builtIn: String = "") -> Keywords {
        var groups: [String: Keywords.Group] = [
            "keyword": Keywords.Group(words: keyword.split(separator: " ").map { $0 + "|0" }),
        ]
        if !literal.isEmpty { groups["literal"] = Keywords.Group(words: literal.split(separator: " ").map { $0 + "|0" }) }
        if !builtIn.isEmpty { groups["built_in"] = Keywords.Group(words: builtIn.split(separator: " ").map { $0 + "|0" }) }
        return Keywords(pattern: wordPattern, groups)
    }

    /// A diagram: its declaration starts the mode, which runs to the end of
    /// the source.
    static func diagram(_ names: [String], keywords: Keywords? = nil, contains: [Mode]) -> Mode {
        Mode(
            scope: [2: "keyword"],
            begin: .parts([
                #"^[ \t]*"#,
                RegexSource.either(names) + #"(?:-(?:v2|beta|alpha|ebnf))*(?![A-Za-z0-9_-])"#,
            ]),
            keywords: keywords,
            contains: [directive(), comment()] + accessibility() + contains,
            relevance: 0,
            endsWithParent: true
        )
    }

    static let directions = "TB TD BT RL LR"

    // MARK: Diagrams

    static func diagrams() -> [Mode] {
        [
            flowchart(), sequence(), classDiagram(), state(), entityRelationship(),
            gantt(), journeyOrTimeline(), gitGraph(), pie(), quadrant(), xyChart(),
            requirement(), c4(), architecture(), block(), packet(), radar(),
            sankey(), mindmapLike(), treeView(), railroad(), wardley(), venn(),
            useCase(), eventModeling(), cynefin(),
        ]
    }

    static func flowchart() -> Mode {
        // Link text between two link parts: `-- yes -->`, `== ok ==>`, `-. maybe .->`.
        let linkText = Mode(
            scope: [1: "operator", 3: "string", 5: "operator"],
            match: .parts([
                #"(?<![-=.<A-Za-z0-9_])(?:--|==|-\.)(?=[ \t])"#,
                #"[ \t]+"#,
                #"[^-=.\s][^\n]*?"#,
                #"[ \t]*"#,
                #"(?:-{2,}>|={2,}>|\.-+>|-{3,}|={3,}|\.-+|--[ox]|==[ox])(?![-=.>A-Za-z0-9_])"#,
            ]),
            relevance: 0
        )
        let edgeID = Mode(scope: "symbol", match: #"(?<![A-Za-z0-9_\]\)\}"])[A-Za-z_][A-Za-z0-9_]*@(?=[-=.<ox~])"#, relevance: 0)
        return diagram(
            ["flowchart", "graph", "swimlane", "agentflow"],
            keywords: keywords(
                "subgraph end direction click call href style classDef class linkStyle interpolate flow",
                literal: directions + " _self _blank _parent _top"
            ),
            contains: [
                // `subgraph id [Label]`
                Mode(scope: [1: "keyword", 3: "string"],
                     match: .parts([#"\bsubgraph\b"#, #"[ \t]+[^\[\n]*?"#, #"\[[^\]\n]*\]"#]), relevance: 0),
                styleStatement(), string(), metadata(), edgeID, linkText, arrow(),
                Mode(scope: "string", match: #"\|[^|\n]*\|"#, relevance: 0),
                shapes(), classShorthand(), color(), number(),
            ]
        )
    }

    static func sequence() -> Mode {
        diagram(
            ["sequenceDiagram", "zenuml"],
            keywords: keywords(
                "participant actor as note Note over left right of loop alt else opt par and critical break rect "
                    + "activate deactivate autonumber create destroy box end link links properties details off",
                literal: "transparent"
            ),
            contains: [
                string(), metadata(), rgb(), color(),
                Mode(scope: "operator", match: .re("(?:" + arrowPattern + #")[+-]?"#), relevance: 0),
                colonLabel(), number(),
            ]
        )
    }

    static func classDiagram() -> Mode {
        let typeName = #"[A-Za-z_][A-Za-z0-9_.]*(?:~[^~\n]+~)?(?:\[\])?\??"#
        return diagram(
            ["classDiagram"],
            keywords: keywords(
                "class namespace direction note for callback link click style cssClass classDef",
                literal: directions
            ),
            contains: [
                Mode(scope: "meta", match: #"<<[^<>\n]+>>"#, relevance: 0),
                styleStatement(), string(), arrow(),
                // a field: `+String title`, `int servings`
                Mode(
                    scope: [2: "keyword", 3: "type"],
                    match: .parts([
                        #"^[ \t]*"#, #"[+\-#~]?"#,
                        #"(?!(?:direction|class|namespace|note|style|classDef|cssClass|callback|link|click)\b)"# + typeName
                            + #"(?=[ \t]+[A-Za-z_][A-Za-z0-9_]*[ \t]*$)"#,
                    ]),
                    relevance: 0
                ),
                // a method: `+scale(int n)`, and its return type: `) Recipe`, `)* bool`
                Mode(scope: [2: "keyword", 3: "title.function"],
                     match: .parts([#"^[ \t]*"#, #"[+\-#~]?"#, #"[A-Za-z_][A-Za-z0-9_]*(?=\()"#]), relevance: 0),
                Mode(scope: [2: "operator", 4: "type"],
                     match: .parts([#"\)"#, #"[*$]?"#, #"[ \t]*"#, #"(?:"# + typeName + #"(?=[ \t]*$))?"#]), relevance: 0),
                Mode(scope: "type", match: #"~[^~\n]+~"#, relevance: 0),
                colonLabel(), classShorthand(), number(),
            ]
        )
    }

    static func state() -> Mode {
        diagram(
            ["stateDiagram"],
            keywords: keywords(
                "state note as direction end left right of classDef class style",
                literal: directions
            ),
            contains: [
                Mode(scope: "literal", match: #"\[\*\]"#, relevance: 0),
                Mode(scope: "literal", match: #"\[H\*?\]"#, relevance: 0),
                Mode(scope: "meta", match: #"<<[^<>\n]+>>"#, relevance: 0),
                styleStatement(), string(), arrow(),
                Mode(scope: [2: "operator"], match: .parts([#"^[ \t]*"#, #"--(?=[ \t]*$)"#]), relevance: 0),
                colonLabel(), classShorthand(), number(),
            ]
        )
    }

    static func entityRelationship() -> Mode {
        let attributes = Mode(
            begin: #"\{"#,
            end: #"\}"#,
            keywords: keywords("PK FK UK"),
            contains: [
                Mode(scope: [2: "type"], match: .parts([#"^[ \t]*"#, #"[A-Za-z_][A-Za-z0-9_()\[\],-]*(?=[ \t]+[*A-Za-z_])"#]), relevance: 0),
                string(),
            ],
            relevance: 0
        )
        return diagram(
            ["erDiagram"],
            keywords: keywords("direction style classDef class", literal: directions),
            contains: [
                styleStatement(), attributes, string(), arrow(),
                Mode(scope: "string", match: #"(?<=[A-Za-z0-9_])\[[^\]\n]*\]"#, relevance: 0),
                colonLabel(), classShorthand(), number(),
            ]
        )
    }

    static func gantt() -> Mode {
        let setting = Mode(
            scope: [1: "keyword", 3: "string"],
            match: .parts([
                #"(?<![A-Za-z0-9_-])(?:dateFormat|axisFormat|tickInterval|todayMarker|weekday|weekend|excludes|includes|displayMode)\b"#,
                #"[ \t]*"#,
                #"[^\n]*"#,
            ]),
            relevance: 0
        )
        let task = Mode(
            begin: ":",
            beginScope: "punctuation",
            end: "$",
            keywords: keywords("", literal: "done active crit milestone vert after until"),
            contains: [
                date(),
                Mode(scope: "number", match: #"(?<![A-Za-z0-9_.-])\d+(?:\.\d+)?(?:ms|[smhdwMy])?(?![A-Za-z0-9_.])"#, relevance: 0),
                Mode(scope: "punctuation", match: ",", relevance: 0),
            ],
            relevance: 0
        )
        return diagram(
            ["gantt"],
            keywords: keywords("inclusiveEndDates topAxis click call href"),
            contains: [title(), section(), setting, string(), task, number()]
        )
    }

    static func journeyOrTimeline() -> Mode {
        diagram(
            ["journey", "timeline"],
            keywords: keywords("", literal: directions),
            contains: [
                title(), section(), string(),
                Mode(scope: "punctuation", match: ":", relevance: 0),
                number(),
            ]
        )
    }

    static func gitGraph() -> Mode {
        diagram(
            ["gitGraph"],
            keywords: keywords(
                "commit branch checkout switch merge cherry-pick",
                literal: "NORMAL REVERSE HIGHLIGHT LR TB BT"
            ),
            contains: [
                Mode(scope: "attr", match: #"\b(?:id|tag|type|order|parent)(?=[ \t]*:)"#, relevance: 0),
                string(), number(),
            ]
        )
    }

    static func pie() -> Mode {
        diagram(
            ["pie"],
            keywords: keywords("showData"),
            contains: [title(), string(), Mode(scope: "punctuation", match: ":", relevance: 0), number()]
        )
    }

    static func quadrant() -> Mode {
        diagram(
            ["quadrantChart"],
            keywords: keywords("x-axis y-axis quadrant-1 quadrant-2 quadrant-3 quadrant-4 classDef"),
            contains: [
                title(), string(), arrow(),
                Mode(scope: "attr", match: #"\b(?:radius|color|stroke-color|stroke-width)(?=[ \t]*:)"#, relevance: 0),
                classShorthand(), color(), number(),
            ]
        )
    }

    static func xyChart() -> Mode {
        diagram(
            ["xychart"],
            keywords: keywords("x-axis y-axis bar line", literal: "horizontal vertical"),
            contains: [title(), string(), arrow(), number()]
        )
    }

    static func requirement() -> Mode {
        diagram(
            ["requirementDiagram"],
            keywords: keywords(
                "requirement functionalRequirement interfaceRequirement performanceRequirement "
                    + "physicalRequirement designConstraint element direction style classDef class "
                    + "contains copies derives satisfies verifies refines traces",
                literal: "low medium high Low Medium High analysis inspection test demonstration "
                    + "Analysis Inspection Test Demonstration " + directions
            ),
            contains: [
                styleStatement(),
                Mode(scope: "attr", match: #"\b(?:id|text|risk|verifymethod|verifyMethod|type|docref|docRef)(?=[ \t]*:)"#, relevance: 0),
                string(),
                Mode(scope: "operator", match: #"<-|->|(?<=[ \t])-(?=[ \t])"#, relevance: 0),
                classShorthand(), number(),
            ]
        )
    }

    static func c4() -> Mode {
        diagram(
            ["C4Context", "C4Container", "C4Component", "C4Dynamic", "C4Deployment"],
            contains: [
                title(), string(),
                Mode(scope: "built_in", match: #"[A-Z][A-Za-z0-9_]*(?=\()"#, relevance: 0),
                Mode(scope: "variable", match: #"\$[A-Za-z_][A-Za-z0-9_]*"#, relevance: 0),
                number(),
            ]
        )
    }

    static func architecture() -> Mode {
        diagram(
            ["architecture"],
            keywords: keywords("group service junction in"),
            contains: [
                title(), string(),
                Mode(scope: "symbol", match: #"(?<=[A-Za-z0-9_])\([A-Za-z0-9_:.-]+\)"#, relevance: 0),
                Mode(scope: "string", match: #"(?<=[A-Za-z0-9_)])\[[^\]\n]*\]"#, relevance: 0),
                Mode(scope: "keyword", match: #"\{group\}"#, relevance: 0),
                Mode(scope: "literal", match: #"(?<=:)[LRTB]\b|\b[LRTB](?=:)"#, relevance: 0),
                Mode(scope: "operator", match: #"<?-->?|<?--|--"#, relevance: 0),
                number(),
            ]
        )
    }

    static func block() -> Mode {
        diagram(
            ["block"],
            keywords: keywords("block columns space end style classDef class", literal: "auto"),
            contains: [
                styleStatement(), string(), arrow(),
                shapes(), classShorthand(), color(), number(),
            ]
        )
    }

    static func packet() -> Mode {
        diagram(
            ["packet"],
            contains: [
                title(), string(),
                Mode(scope: [2: "number"], match: .parts([#"^[ \t]*"#, #"(?:\d+(?:-\d+)?|\+\d+)(?=[ \t]*:)"#]), relevance: 0),
                number(),
            ]
        )
    }

    static func radar() -> Mode {
        diagram(
            ["radar"],
            keywords: keywords(
                "axis curve max min graticule ticks showLegend",
                literal: "circle polygon true false"
            ),
            contains: [title(), string(), shapes(), number()]
        )
    }

    static func sankey() -> Mode {
        diagram(
            ["sankey"],
            contains: [
                string(),
                Mode(scope: "punctuation", match: ",", relevance: 0),
                number(),
            ]
        )
    }

    static func mindmapLike() -> Mode {
        diagram(
            ["mindmap", "kanban", "treemap", "ishikawa"],
            keywords: keywords("classDef"),
            contains: [
                title(), styleStatement(), string(), metadata(),
                Mode(scope: [1: "keyword", 2: "symbol"], match: .parts(["::icon", #"\([^)\n]*\)"#]), relevance: 0),
                classShorthand(),
                nodeShapes()[0], nodeShapes()[1],
                Mode(scope: "punctuation", match: ":", relevance: 0),
                number(),
            ]
        )
    }

    static func treeView() -> Mode {
        diagram(
            ["treeView"],
            contains: [
                Mode(scope: "comment", begin: "##", end: "$", relevance: 0),
                // a directory: `Sources/`
                Mode(scope: [2: "section"], match: .parts([#"^[ \t]*"#, #"[^\s#/][^\n#]*?/(?=[ \t]*(?:##|$))"#]), relevance: 0),
            ]
        )
    }

    static func railroad() -> Mode {
        diagram(
            ["railroad"],
            contains: [
                title(),
                Mode(scope: "comment", begin: #"\(\*"#, end: #"\*\)"#, relevance: 0),
                string(), singleQuoted(),
                Mode(scope: "meta", match: #"\?[^?\n]*\?"#, relevance: 0),
                Mode(scope: [2: "title"], match: .parts([#"^[ \t]*"#, #"[A-Za-z_][A-Za-z0-9_ -]*?(?=[ \t]*(?:=|::=))"#]), relevance: 0),
                Mode(scope: "operator", match: #"::=|[=|;,]"#, relevance: 0),
                Mode(scope: "punctuation", match: #"[\[\]{}()]"#, relevance: 0),
            ]
        )
    }

    static func wardley() -> Mode {
        diagram(
            ["wardley"],
            keywords: keywords(
                "size evolution anchor component evolve note pipeline annotation annotations label market ecosystem",
                literal: "build buy outsource inertia"
            ),
            contains: [
                title(), string(),
                Mode(scope: "operator", match: #"\+?-+>|\+<>|\+>"#, relevance: 0),
                Mode(scope: "number", match: #"-?\d+(?:\.\d+)?(?![A-Za-z0-9_.])"#, relevance: 0),
            ]
        )
    }

    static func venn() -> Mode {
        diagram(
            ["venn"],
            keywords: keywords("set union"),
            contains: [
                title(), styleStatement(), string(), shapes(),
                Mode(scope: "punctuation", match: ":", relevance: 0),
                number(),
            ]
        )
    }

    static func useCase() -> Mode {
        diagram(
            ["usecase"],
            keywords: keywords(
                "actor systemBoundary end direction include extend",
                literal: directions
            ),
            contains: [title(), styleStatement(), string(), arrow(), shapes(), classShorthand()]
        )
    }

    static func eventModeling() -> Mode {
        diagram(
            ["eventmodeling"],
            keywords: keywords("tf", builtIn: "ui cmd evt rmo pcr pmt"),
            contains: [
                title(), string(), arrow(),
                Mode(scope: "punctuation", match: #"[{}]"#, relevance: 0),
                number(),
            ]
        )
    }

    static func cynefin() -> Mode {
        diagram(
            ["cynefin"],
            keywords: keywords("clear complicated complex chaotic confusion disorder"),
            contains: [title(), string(), arrow(), colonLabel()]
        )
    }

    /// Before any declaration, or after one this grammar doesn't know.
    static func generic() -> [Mode] {
        [string(), arrow(), Mode(scope: "string", match: #"\|[^|\n]*\|"#, relevance: 0), shapes(), classShorthand(), color(), number()]
    }
}
