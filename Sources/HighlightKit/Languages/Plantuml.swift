import Foundation

extension LanguageCatalog {
    /// PlantUML diagram source. An original grammar for this package; it has
    /// no highlight.js counterpart.
    ///
    /// It recognizes `@startuml`/`@enduml` and the other block markers,
    /// preprocessor directives (`!include`, `!theme`, …), statement keywords of
    /// the common diagram types, arrows (with heads, colours and directions
    /// such as `-[#red]->` and `-up->`), stereotypes (`<<Entity>>`), quoted
    /// strings, colours, activity actions (`:text;`), swimlanes, separators,
    /// and `'` and `/' … '/` comments. It doesn't parse diagram structure,
    /// so message and label text stay plain. Automatic detection is disabled,
    /// so name the language (`plantuml`, `puml` or `pu`) explicitly.
    public static let plantuml = LanguageDescriptor(name: "plantuml", aliases: ["puml", "pu"]) {
        let keywords = [
            // participants and elements
            "participant", "actor", "boundary", "control", "entity", "database", "collections", "queue",
            "class", "interface", "abstract", "enum", "annotation", "struct", "protocol", "exception",
            "package", "namespace", "node", "folder", "frame", "cloud", "component", "usecase", "rectangle",
            "artifact", "card", "file", "hexagon", "label", "stack", "storage", "agent", "person",
            "state", "object", "map", "json", "yaml", "diamond", "circle",
            // sequence
            "as", "autonumber", "activate", "deactivate", "destroy", "create", "return", "alt", "else",
            "opt", "loop", "par", "break", "critical", "group", "ref", "box", "end", "newpage", "hnote",
            "rnote", "note", "of", "over", "left", "right", "top", "bottom", "on", "link", "across",
            // activity
            "start", "stop", "kill", "detach", "if", "then", "elseif", "endif", "while", "endwhile",
            "repeat", "backward", "fork", "again", "split", "merge", "partition", "switch", "case",
            "endswitch", "is", "not", "equals",
            // class and component relations
            "extends", "implements", "together", "remove", "hide", "show", "skinparam", "skin",
            "title", "header", "footer", "legend", "caption", "center", "scale", "direction", "to",
            "allowmixing", "mainframe", "sprite", "style", "endlegend", "endtitle", "endheader",
            "endfooter", "endnote", "endrnote", "endhnote", "endsprite", "endstyle",
        ]
        // Arrow heads on the left and right, a body of dashes or dots that
        // may carry [#colour,style] and a direction, as in -[#red]-> or -up->.
        let left = #"(?:<\|?|<<|\\\\|//|[*o#x}+])?"#
        let modifier = #"(?:\[[^\]\n]*\]|up|down|left|right|le|ri|do|u|d|l|r)"#
        let body = RegexSource.either(
            #"-+(?:"# + modifier + #"-*)?"#,
            #"\.+(?:"# + modifier + #"\.*)?"#,
            "=+"
        )
        let right = #"(?:\|?>>?|\\\\|//|[*#}{+]|>?[ox](?![A-Za-z0-9_]))?"#
        let arrow = #"(?<![A-Za-z0-9_<>|*#\}])(?=\S{2})"# + left + body + right + #"(?![A-Za-z0-9_\-.>])"#
        return LanguageDefinition(
            name: "plantuml",
            aliases: ["puml", "pu"],
            disableAutodetect: true,
            root: Mode(
                keywords: Keywords(
                    pattern: #"[A-Za-z][A-Za-z0-9_]*"#,
                    [
                        "keyword": Keywords.Group(words: keywords.map { $0 + "|0" }),
                        "literal": "true false",
                    ]
                ),
                contains: [
                    Mode(scope: "comment", begin: #"/'"#, end: #"'/"#, relevance: 0),
                    Mode(scope: "comment", begin: #"^[ \t]*'"#, end: "$", relevance: 0),
                    Mode(scope: "meta", match: #"^[ \t]*@(?:start|end)[a-z]+\b"#),
                    Mode(scope: "meta", begin: #"^[ \t]*![A-Za-z_]+"#, end: "$",
                         contains: [Mode(scope: "string", begin: "\"", end: "\"|$", relevance: 0)], relevance: 0),
                    // == Separator == lines in sequence diagrams.
                    Mode(scope: "section", match: #"^[ \t]*==[^=\n].*?==[ \t]*$"#, relevance: 0),
                    // |Swimlane| at the start of a line.
                    Mode(scope: "title", match: #"^[ \t]*\|[^|\n]+\|"#, relevance: 0),
                    // :action; in activity diagrams.
                    Mode(scope: "string", match: #"^[ \t]*:[^\n]*?[;|<>/\]}][ \t]*$"#, relevance: 0),
                    Mode(scope: "meta", match: #"<<[^<>\n]+>>"#, relevance: 0),
                    Mode(scope: "string", begin: "\"", end: "\"|$", relevance: 0),
                    Mode(scope: "operator", match: .re(arrow), relevance: 0),
                    Mode(scope: "number", match: #"#(?:[0-9a-fA-F]{6}|[0-9a-fA-F]{3}|[A-Za-z]+)\b"#, relevance: 0),
                    Mode(scope: "number", match: #"\b\d+(?:\.\d+)?\b"#, relevance: 0),
                ]
            )
        )
    }
}
