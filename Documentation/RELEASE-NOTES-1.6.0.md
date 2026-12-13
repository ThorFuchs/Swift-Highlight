# Swift-Highlight 1.6.0

This release adds three original grammars for the languages of the Swift
diagram and document engines: Typst, Graphviz DOT and PlantUML. The catalog
now has 78 registered languages.

```swift
.package(url: "https://github.com/ThorFuchs/Swift-Highlight.git", from: "1.6.0")
```

Requirements are unchanged: Swift tools 6.4, macOS 15, iOS 18 and Linux; the
editor requires macOS 27, iOS 27 or iPadOS 27. No public API is removed or
changed incompatibly; the new grammars are additions to `LanguageCatalog`.

## Highlights

- **Typst** (`typst`, `typ`): markup (headings, list and term markers,
  strong and emphasis, raw text, labels, references, URLs, escapes and
  comments), code after `#` (statement keywords, function calls with
  arguments and trailing content blocks, code blocks, strings, numbers with
  units) and math between `$` signs.
- **Graphviz DOT** (`dot`, `gv`, `graphviz`): case-insensitive graph
  keywords, `->` and `--` edges, attribute names, quoted strings, nested
  HTML labels, numerals and `//`, `/* */` and `#` comments.
- **PlantUML** (`plantuml`, `puml`, `pu`): `@start…`/`@end…` markers,
  preprocessor directives, statement keywords, arrows with heads, colours
  and directions, stereotypes, colours, activity actions, swimlanes,
  separators and `'` and `/' '/` comments.
- The editor's Toggle Comment uses `//` for Typst and DOT and `'` for
  PlantUML.

All three are original grammars without a highlight.js counterpart. Like
`mermaid`, they are excluded from automatic detection, so name the language
explicitly. Hand-checked token tests cover them; they use standard scopes, so
every theme, palette and `CodeRole` renderer supports them.

See the [changelog](../CHANGELOG.md) for details.
