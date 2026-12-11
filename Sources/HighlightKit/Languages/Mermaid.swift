import Foundation

extension LanguageCatalog {
    /// Mermaid diagram source. An original grammar for this package; it has
    /// no highlight.js counterpart.
    ///
    /// It recognizes diagram declarations, common statement keywords, link
    /// and message arrows, quoted strings, node-shape labels, `%%` comments,
    /// and `%%{…}%%` directives. It doesn't parse diagram structure, so
    /// arrow-like text inside labels (for example `-x` in `re-x`) and `%%`
    /// inside quoted strings can be coloured as operators or comments.
    /// Automatic detection is disabled, so name the language (`mermaid`)
    /// explicitly.
    public static let mermaid = LanguageDescriptor(name: "mermaid", aliases: ["mmd"]) {
        let diagramTypes = [
            "graph", "flowchart", "sequenceDiagram", "classDiagram", "stateDiagram",
            "erDiagram", "journey", "gantt", "pie", "quadrantChart", "requirementDiagram",
            "gitGraph", "mindmap", "timeline", "zenuml", "sankey", "xychart", "block",
            "packet", "kanban", "architecture", "radar", "treemap",
            "C4Context", "C4Container", "C4Component", "C4Dynamic", "C4Deployment",
        ]
        let keywords = [
            // flowchart
            "subgraph", "end", "direction", "click", "call", "href", "class", "classDef",
            "style", "linkStyle", "interpolate",
            // sequence
            "participant", "actor", "as", "note", "Note", "over", "left", "right", "of", "loop", "alt",
            "else", "opt", "par", "and", "critical", "break", "rect", "activate",
            "deactivate", "autonumber", "create", "destroy", "box", "link", "links",
            // state, class, ER, requirement
            "state", "namespace", "fork", "join", "choice", "requirement", "element",
            // gantt, journey, timeline, pie, git
            "title", "section", "dateFormat", "axisFormat", "tickInterval", "excludes",
            "includes", "todayMarker", "weekday", "showData", "commit", "branch", "checkout",
            "merge", "cherry-pick", "accTitle", "accDescr",
        ]
        let arrow = RegexSource.either(
            // ER cardinality links: ||--o{, }|..|{
            #"[|}][|o](?:--|\.\.)[|o][|{]"#,
            // bidirectional sequence messages: <<->>, <<-->>
            "<<-{1,2}>>",
            // lost sequence messages: -x, --x
            "-{1,2}x(?![a-z0-9_])",
            // flowchart, class and state links: -->, ---, -.->, ==>, <-->, o--o, <|--, ..|>
            #"(?:(?<![A-Za-z0-9_])[ox]|<\|?|\*)?(?:-+\.+-*|-{2,}|={2,}|\.{2,})(?:>>|\|>|>|\*|[ox)](?![A-Za-z0-9_]))?"#,
            // sequence messages: ->, ->>, -)
            #"->>?|-\)"#
        )
        let shapeLabel = Mode(
            scope: "string",
            variants: [
                Mode(match: .re(#"(?<=[A-Za-z0-9_])\[\[[^\]\n]*\]\]"#)),
                Mode(match: .re(#"(?<=[A-Za-z0-9_])\[[^\]\n]*\]"#)),
                Mode(match: .re(#"(?<=[A-Za-z0-9_])\(\([^)\n]*\)\)"#)),
                Mode(match: .re(#"(?<=[A-Za-z0-9_])\([^)\n]*\)"#)),
                Mode(match: .re(#"(?<=[A-Za-z0-9_])\{\{[^}\n]*\}\}"#)),
                Mode(match: .re(#"(?<=[A-Za-z0-9_])\{[^}\n]*\}"#)),
                Mode(match: .re(#"(?<=[A-Za-z0-9_])>[^\]\n]*\]"#)),
            ],
            relevance: 0
        )
        return LanguageDefinition(
            name: "mermaid",
            aliases: ["mmd"],
            disableAutodetect: true,
            root: Mode(
                keywords: Keywords(
                    pattern: #"[A-Za-z][A-Za-z0-9_-]*"#,
                    [
                        "keyword": Keywords.Group(words: keywords.map { $0 + "|0" }),
                        "literal": "TB TD BT RL LR",
                    ]
                ),
                contains: [
                    // %%{init: {...}}%% directives
                    Mode(scope: "meta", begin: #"%%\{"#, end: #"\}%%"#, relevance: 0),
                    Mode(scope: "comment", begin: "%%", end: "$", relevance: 0),
                    Mode(
                        scope: [2: "keyword"],
                        match: .parts([
                            #"^[ \t]*"#,
                            RegexSource.either(diagramTypes) + #"(?:-v2|-beta)?(?![A-Za-z0-9_-])"#,
                        ])
                    ),
                    Mode(scope: "string", begin: "\"", end: "\"|$", relevance: 0),
                    Mode(scope: "operator", match: .re(arrow), relevance: 0),
                    // |link text| after an arrow
                    Mode(scope: "string", match: #"\|[^|\n]*\|"#, relevance: 0),
                    shapeLabel,
                    // :::className shorthand
                    Mode(scope: "selector-class", match: #":::[A-Za-z0-9_-]+"#, relevance: 0),
                    // hex colors in style and classDef statements
                    Mode(scope: "number", match: #"#[0-9a-fA-F]{3,8}\b"#, relevance: 0),
                    Mode(scope: "number", match: #"\b\d+(?:\.\d+)?(?:%|px|d|h|w)?\b"#, relevance: 0),
                ]
            )
        )
    }
}
