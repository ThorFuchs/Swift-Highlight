# Swift-Highlight 1.11.0

This release adds highlighting for the description languages of diagram
engines, so code fences for Mermaid, PlantUML, Graphviz DOT, Vega-Lite,
Apache ECharts and AntV G2 show their syntax in code views and the editor.

```swift
.package(url: "https://github.com/ThorFuchs/Swift-Highlight.git", from: "1.11.0")
```

Requirements are unchanged: Swift tools 6.4, macOS 15, iOS 18 and Linux; the
editor requires macOS 27, iOS 27 or iPadOS 27. No public API is removed or
changed; the new grammars are additions to `LanguageCatalog`.

All diagram grammars are excluded from automatic detection, so name them
explicitly, for example with the code fence's info string.

## Mermaid

`mermaid` is rebuilt around the diagram declaration: each diagram type gets
its own keywords and syntax, covering all 32 diagram types of the current
Mermaid releases, including the beta diagrams (`venn-beta`, `wardley-beta`,
`usecase-beta`, `cynefin-beta`, `eventmodeling`, `ishikawa-beta`,
`treeView-beta`, `railroad-ebnf-beta`, `radar-beta`, `treemap-beta`,
`kanban`, `block-beta`, `packet-beta`, `sankey-beta`, `agentflow-beta`,
`swimlane-beta`). New are YAML front matter, accessibility statements, titles
and sections, link text, edge IDs, node metadata (`@{ shape: … }`), labels of
messages, notes and relations, class members, ER attribute types and keys,
Gantt settings and dates, Git graph attributes, C4 macros, architecture icons
and ports, requirement fields and packet ranges.

## PlantUML

`plantuml` adds the aliases `iuml` and `wsd` and highlights each `@start…`
diagram in its own way: `@startjson`, `@startyaml`, `@startmindmap`,
`@startwbs`, `@startgantt`, `@startsalt`, `@startebnf`, `@startregex`,
`@startcreole`, `@startchart`, `@startchen`, `@startnwdiag`,
`@startpacketdiag`, `@startdot` (as DOT) and `@startmath`/`@startlatex` (as
LaTeX). UML diagrams gain preprocessor variables and builtins, `<style>`
blocks, Creole markup, labels after arrows, crow's-foot arrows, member
visibility, methods and types, conditions, C4 macros and timing markers.

## DOT

`dot` colours ports and compass points (`a:p1:ne`).

## Vega-Lite, ECharts and G2

New `vega-lite` (alias `vl`), `echarts` and `g2` grammars for the JSON
specifications of Vega-Lite, Apache ECharts and AntV G2: JSON plus
`"$schema"`, field accesses in Vega expressions (`datum.year`) and ECharts
formatter templates (`{b}`, `{@score}`, `{title|…}`) inside strings.

## Verification

All examples of the galleries of Swift-Mermaid, Swift-PlantUML,
Swift-GraphViz, Swift-Vega-Lite, Swift-ECharts and Swift-AntV highlight
without illegal tokens, and highlighting line by line gives the same result
as highlighting the whole document. The full test suite (431 tests) passes on
Linux with Swift 6.4.1. The PlantUML grammar is about 2.5 times slower than
the 1.10.0 grammar on the PlantUML gallery because it covers much more
syntax.

See the [changelog](../CHANGELOG.md) for details.
