<!-- swift-banner:start -->
<h1 align="center" id="swift-highlight">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="Docs/Identity/compact/dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="Docs/Identity/compact/light.svg">
    <img alt="Swift Highlight" src="Docs/Identity/compact/light.png" width="100%">
  </picture>
</h1>
<!-- swift-banner:end -->

[![Release](https://img.shields.io/github/v/release/ThorFuchs/Swift-Highlight)](https://github.com/ThorFuchs/Swift-Highlight/releases/latest)
[![Documentation](https://img.shields.io/badge/documentation-website-465468)](https://thorfuchs.github.io/Swift-Highlight/)
[![CI](https://github.com/ThorFuchs/Swift-Highlight/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/ThorFuchs/Swift-Highlight/actions/workflows/ci.yml)
[![Swift versions](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2FThorFuchs%2FSwift-Highlight%2Fbadge%3Ftype%3Dswift-versions)](https://swiftpackageindex.com/ThorFuchs/Swift-Highlight)
[![Platforms](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2FThorFuchs%2FSwift-Highlight%2Fbadge%3Ftype%3Dplatforms)](https://swiftpackageindex.com/ThorFuchs/Swift-Highlight)
[![License: Apache-2.0](https://img.shields.io/badge/license-Apache--2.0-blue.svg)](LICENSE)

Swift-Highlight highlights source code in Swift. It separates language analysis
from rendering, so the same tokens can produce an escaped HTML fragment or an
Apple `NSAttributedString`. The engine runs in-process without a JavaScript
engine, web view, external process, or network service.

```swift
import SwiftHighlight
import SwiftHighlightHTML

let source = "let greeting = \"<hello>\""
let result = try Highlighter().highlightStrict(source, as: "swift")
let html = try HTMLHighlightRenderer().render(source, result: result)
```

Swift-Highlight is an independent project based on
[HighlightKit](https://github.com/PhraseHQ/HighlightKit), a Swift port of
[highlight.js](https://highlightjs.org/). It is not an official product of
either project. The retained HighlightKit history and bundled language and
test material come with their original licenses; see
[third-party notices](THIRD_PARTY_NOTICES.md).

## Why Swift-Highlight

- **Tokens first.** The core returns scopes and UTF-16 ranges without tying
  analysis to a UI or HTML representation.
- **Explicit rendering.** HTML escapes source text; Apple themes apply to
  existing results without another highlighting pass.
- **Pinned reference.** The bundled catalog has 82 registered languages. The
  test suite compares 398 fixture pairs across 70 of them with expectations
  generated from highlight.js 11.11.1. This is evidence for those inputs, not
  universal parity. The `mermaid`, `typst`, `dot`, `plantuml`, `liquid`,
  `vega-lite`, `echarts` and `g2` grammars are original, and the `terraform`, `vue`,
  `svelte` and `zig` grammars are ports of highlight.js plugins; hand-checked
  token tests (and, for `zig`, the plugin's own markup test) cover these
  eleven.
- **One palette everywhere.** A platform-neutral `CodePalette` drives CSS,
  attributed text, SwiftUI and custom renderers with identical colors.
- **Small dependency footprint.** The core, HTML, Apple, code-card and SwiftUI
  products use only Foundation's regular expressions and the Swift
  `Synchronization` module. The optional `SwiftHighlightThemes` product uses
  our [Swift-JSON](https://github.com/ThorFuchs/Swift-JSON) for palette JSON.

## Language gallery

These original examples were highlighted by Swift-Highlight and rendered with
its `githubDark` Apple theme. Select a language name to see the source; the
[showcase guide](Examples/Showcase/README.md) explains how to regenerate the images.

| [Swift](Examples/Showcase/Samples/Greeting.swift) | [Python](Examples/Showcase/Samples/greetings.py) |
| :---: | :---: |
| ![Swift code highlighted in the GitHub dark theme](Examples/Showcase/Images/swift.png) | ![Python code highlighted in the GitHub dark theme](Examples/Showcase/Images/python.png) |
| [TypeScript](Examples/Showcase/Samples/greetings.ts) | [JavaScript](Examples/Showcase/Samples/greetings.js) |
| ![TypeScript code highlighted in the GitHub dark theme](Examples/Showcase/Images/typescript.png) | ![JavaScript code highlighted in the GitHub dark theme](Examples/Showcase/Images/javascript.png) |
| [Rust](Examples/Showcase/Samples/greetings.rs) | [Go](Examples/Showcase/Samples/greetings.go) |
| ![Rust code highlighted in the GitHub dark theme](Examples/Showcase/Images/rust.png) | ![Go code highlighted in the GitHub dark theme](Examples/Showcase/Images/go.png) |
| [Ruby](Examples/Showcase/Samples/greetings.rb) | [SQL](Examples/Showcase/Samples/greetings.sql) |
| ![Ruby code highlighted in the GitHub dark theme](Examples/Showcase/Images/ruby.png) | ![SQL code highlighted in the GitHub dark theme](Examples/Showcase/Images/sql.png) |
| [HTML](Examples/Showcase/Samples/greetings.html) | [Bash](Examples/Showcase/Samples/greetings.sh) |
| ![HTML code highlighted in the GitHub dark theme](Examples/Showcase/Images/html.png) | ![Bash code highlighted in the GitHub dark theme](Examples/Showcase/Images/bash.png) |

## SwiftUI

`CodeView` shows selectable, highlighted code. It highlights off the main
actor, re-highlights only when its input or theme changes, scales with
Dynamic Type, and takes its theme from the environment:

```swift
import SwiftUI
import SwiftHighlight
import SwiftHighlightSwiftUI

struct Snippet: View {
    var body: some View {
        CodeView("let answer = 42", language: "swift")
            .codePalette(AdaptiveCodePalette(light: .githubLight, dark: .githubDark))
    }
}
```

Pass `nil` as the language to detect it, and a `HighlightBudget` for
untrusted or very large input. `codeTheme(_:)` accepts any `HighlightTheme`.

Modifiers add line numbers, highlighted lines, diff markers, horizontal
scrolling, a copy button and a language label:

```swift
CodeView(diff, language: "swift")
    .codeLineNumbers(startingAt: 41)
    .codeLineDecorations(CodeLineDecorations(highlightedLines: [3], diffMarkers: [4: .added]))
    .codeLineWrapping(false)
    .codeCopyButton()
    .codeLanguageLabel()
```

## Code editor (macOS 27, iOS 27, iPadOS 27)

The `SwiftHighlightEditor` product is an editable code view built on the
TextKit 2 additions in the 27 releases: an `NSTextView` on macOS and a
`UITextView` on iOS and iPadOS, sharing one engine and one API. It
highlights in blocks of lines in the background and styles only what's
visible: 5,000 lines finish in about 0.6 s in a debug build without blocking
the main thread, and a keystroke re-highlights one block. Typing re-highlights only the lines whose
parser state changed, in short main-actor time slices with the visible lines
first. Colors are layout-manager rendering attributes, so they never touch the
text, the undo stack or the clipboard. A line number gutter, current-line and
decorated-line backgrounds and auto-indent are included.

```swift
import SwiftUI
import SwiftHighlightEditor

struct ScriptEditor: View {
    @State private var script = "print(\"Hello\")\n"

    var body: some View {
        CodeEditor(text: $script, language: "swift")
            .codePalette(AdaptiveCodePalette(light: .xcode, dark: .vs2015))
    }
}
```

The editors close brackets and quotes, outline matching brackets, toggle
comments (⌘/), shift lines (⌘], ⌘[), move (⌥⌘[, ⌥⌘]), duplicate, delete,
join and sort lines, select further occurrences of a word and type into
all of them, indent with tabs or spaces as `codeIndentation(_:)` sets or
the document does, and fold indented blocks from the gutter; semantic highlights and diagnostics from a language server or
linter draw over the syntax colors with `codeSemanticHighlights(_:)` and
`codeDiagnostics(_:)`; completion lists and hover popovers come from
`codeCompletions(triggerCharacters:provider:)` and `codeHover(provider:)`;
invisible characters and a page guide can be turned on with
`codeInvisibleCharacters()` and `codePageGuide(column:)`.

`CodeEditor(text:selection:language:)` also binds the selection, like
`TextEditor`: the binding follows the cursor, and setting it selects and
scrolls, for a status bar or Go to Line.

For diffs and change bars, `lineNumberLabels` on `CodeEditorView` (and
`CodeTextView` on iOS) shows custom gutter labels, such as old and new line
numbers, and `CodeLineDecorations.deletions` marks where lines were deleted
with a wedge in the gutter.

AppKit and UIKit apps use `CodeEditorView` or `CodeTextView` directly. The engine behind it, `IncrementalHighlighter`, is platform-neutral
and also works on Linux.

## HTML with line numbers

`HTMLHighlightRenderer.lineCodeBlock(_:result:language:options:)` renders one
element per line with CSS-drawn line numbers (not copied with the code),
anchors, highlighted lines and diff markers; `lineStylesheet()` provides the
rules. `CodeLineDecorations.lineNumbers(from: "{1,3-5}")` parses Markdown fence
attributes.

## Palettes and themes

`CodePalette` describes code colors once, per `CodeRole`, in sRGB. Thirteen
built-in palettes come from the pinned highlight.js styles (`CodePalette.builtIn`:
GitHub light, dark and dark dimmed, Atom One, a11y high contrast, Nord, Stack
Overflow, VS, VS2015 and Xcode). The same palette styles every output:

```swift
let palette = AdaptiveCodePalette(light: .githubLight, dark: .githubDark)
let css = try palette.stylesheet(roleClassPrefix: "vm-code-", containerSelector: ".code") // HTML
let theme = HighlightTheme(palette: palette)                                               // AppKit, UIKit
// CodeView(...).codePalette(palette)                                                      // SwiftUI
```

The optional `SwiftHighlightThemes` product reads and writes palettes as JSON
and imports Visual Studio Code color themes (`CodePalette(vsCodeTheme:)`),
using [Swift-JSON](https://github.com/ThorFuchs/Swift-JSON).

## Code cards

Optional `SwiftHighlightCodeCard` and `SwiftHighlightSwiftUI` products and the
`highlight-card` command are available starting with version 1.1.0. HTML cards work
without Apple UI frameworks; the SwiftUI view accepts existing built-in and
custom `HighlightTheme` values. PNG export uses SwiftUI on macOS.

For a SwiftUI app, add the three products you import to your target:

```swift
.target(name: "YourTarget", dependencies: [
    .product(name: "SwiftHighlightApple", package: "Swift-Highlight"),
    .product(name: "SwiftHighlightCodeCard", package: "Swift-Highlight"),
    .product(name: "SwiftHighlightSwiftUI", package: "Swift-Highlight"),
])
```

```swift
import SwiftHighlightApple
import SwiftHighlightCodeCard
import SwiftHighlightSwiftUI

let options = try CodeCardOptions(title: "Example.swift")
let card = try CodeCardView(source: "let answer = 42", language: "swift",
                            theme: .githubDark, options: options)
// Use card in a SwiftUI view hierarchy.
```

From a checkout, render HTML or a PNG (the latter requires macOS):

```sh
swift run highlight-card --language swift --input Example.swift \
  --title Example.swift --format html --output card.html
swift run highlight-card --language swift --input Example.swift \
  --title Example.swift --format png --output card.png
```

Use `swift run highlight-card --help` for themes, wrapping and layout options.
See the [card guide](Sources/SwiftHighlightCodeCard/SwiftHighlightCodeCard.docc/SwiftHighlightCodeCard.md)
and [SwiftUI guide](Sources/SwiftHighlightSwiftUI/SwiftHighlightSwiftUI.docc/SwiftHighlightSwiftUI.md)
for API examples and platform limits.

## Requirements and installation

Since 1.3.0 the manifest requires Swift tools 6.4 and Swift 6 language mode,
like the other packages of this ecosystem. Supported platforms are macOS 15
and iOS 18 or later, and Linux; earlier releases also declared tvOS, watchOS
and visionOS. The table summarizes observed checks, not an
unsupported-platform guarantee:

| Platform | Evidence |
| --- | --- |
| Linux x86_64 and arm64 | CI runs tests, the HTML card CLI smoke and release builds with Swift 6.4 on every pull request and on `main` |
| macOS | CI on Xcode 27.2 runs tests, PNG export and all DocC archives on every pull request and commit to `main` that touches the package |
| iOS | CI builds the Apple, SwiftUI and themes products for the generic iOS Simulator; device runtime not verified |
| macOS 27, iOS 27 | CI runs the editor tests (TextKit 2 viewport hooks, rendering attributes, undo, selection, SwiftUI binding) on macOS 27 and on the iOS 27.2 Simulator; the editor requires the 27 releases |
| WebAssembly (WASI Preview 1) | Core, HTML and HTML-card consumer smoke executed with Node.js 26 for 1.1.0 using Swift 6.4.2; not re-run since |
| Static Linux (musl) | Not verified |

To use a tagged release, specify a version requirement:

```swift
dependencies: [
    .package(url: "https://github.com/ThorFuchs/Swift-Highlight.git",
             from: "1.17.0")
],
targets: [
    .target(name: "YourTarget", dependencies: [
        .product(name: "SwiftHighlight", package: "Swift-Highlight"),
        .product(name: "SwiftHighlightHTML", package: "Swift-Highlight"),
        // Add SwiftHighlightApple on supported Apple platforms if needed.
        // Add SwiftHighlightSwiftUI for CodeView and code cards,
        // SwiftHighlightCodeCard for HTML cards,
        // SwiftHighlightThemes for palette JSON and VS Code theme import, and
        // SwiftHighlightEditor for the code editor (macOS 27, iOS 27).
    ])
]
```

See [releases](https://github.com/ThorFuchs/Swift-Highlight/releases) and the
[release process](RELEASING.md) for published versions.

## Analyze source

```swift
import SwiftHighlight

let highlighter = Highlighter()
let result = try highlighter.highlightStrict("let value = 42", as: "swift")
for token in result.tokens {
    print(token.range, token.scopes)
}
```

Version 1.2.0 adds `latex`/`tex`, `elixir`/`ex`, `julia`, `graphql`/`gql`,
`protobuf`/`proto`, `mermaid`/`mmd`, `terraform`/`tf`/`hcl`, `vue`, `svelte`
and `zig`. The `mermaid`, `terraform`, `vue`, `svelte` and `zig` grammars are excluded
from automatic detection, so name them explicitly. Version 1.6.0 adds an
original `typst`/`typ` grammar for Typst markup, code and math, and original
`dot`/`gv`/`graphviz` and `plantuml`/`puml`/`pu` grammars for Graphviz and
PlantUML sources; all three are opt-in too.

The next release extends the diagram grammars for the code fences of diagram
engines. `mermaid` gives each diagram type its own syntax, from flowcharts,
sequence, class and state diagrams to Gantt, Git graphs, C4, architecture,
requirement and the newer `-beta` diagrams, and reads YAML front matter.
`plantuml` (now also `iuml` and `wsd`) adds preprocessor variables, style
blocks, Creole markup, member types and the non-UML diagrams (`@startjson`,
`@startyaml`, mind maps, WBS, Gantt, Salt, EBNF, Creole, charts, Chen,
nwdiag, and `@startdot` as DOT). `dot` adds ports and compass points. The new
`vega-lite`/`vl`, `echarts` and `g2` grammars read JSON specifications and
colour Vega expressions (`datum.year`) and ECharts formatter templates
(`{b}: {c}`) inside strings. All of them are opt-in. An original `liquid`
grammar, also opt-in, highlights Liquid templates over HTML. The `markdown` grammar is a
lexical approximation, not a CommonMark parser, and isn't chunk-safe; see
[fidelity notes](Docs/FIDELITY.md).

Names and aliases are case-insensitive. The catalog includes `javascript`/`js`,
`xml`/`html`, and `yaml`/`yml`; `languageNames` lists canonical registrations
and `hasLanguage(named:)` checks an alias; `canonicalLanguageName(for:)`
resolves one, so `"JS"` gives `"javascript"`. For automatic detection on files
of unknown type, pass `LanguageCatalog.commonLanguageNames` as the subset; over
every bundled grammar, rare ones can win (JSON scoring as Prolog). `plaintext` is an explicit registered
language. `highlightStrict` throws for an unknown language, an invalid grammar,
or an engine failure. An illegal match is reported by `result.illegal` when
`ignoreIllegals` is `false` and produces no tokens. Empty tokens by themselves
are a valid result. The inherited `highlight(_:as:)` is tolerant and may return
plain text on errors; choose the strict API when diagnostics matter.

Tokens describe ranges in **UTF-16 code units** of the exact source that produced
them. Scope arrays go from outermost to innermost. Plain text is represented by
gaps, not extra tokens. A result retains the input for source validation, so
keep its lifetime in mind for large inputs. See [token and error contracts](Documentation/API-CONTRACTS.md).

## Code roles

Scopes are an open set. To give code the same look in every output, reduce
them to the 25 fixed `CodeRole` values (`keyword`, `string`, `comment`,
`function`, `type`, …, `plain`) with one canonical table:

```swift
let result = try Highlighter().highlightStrict("func f() {}", as: "swift")
for run in result.roleRuns() {           // ordered, merged, plain text omitted
    print(run.range, run.role)           // {0, 4} keyword, {5, 1} function
}
```

A token's role comes from its innermost scope, then that scope's dot ancestors
(`title.function.invoke` → `title.function` → `title`), then the outer scopes;
the same rule Apple themes use for scope styles. HTML role classes
(`HTMLHighlightRenderer(roleClassPrefix:)`) and role-based Apple themes
(`HighlightTheme(…, roleStyles:)`) use the same table, so one role palette
drives CSS, attributed text and any other renderer. The table is documented in
the [Code roles](Sources/HighlightKit/SwiftHighlight.docc/CodeRoles.md) article.

## Render HTML

```swift
import SwiftHighlight
import SwiftHighlightHTML

let source = "let x = \"</code><script>\""
let result = try Highlighter().highlightStrict(source, as: "swift")
let renderer = HTMLHighlightRenderer()
let fragment = try renderer.render(source, result: result)
// Or validate the result before using the token-only wrapper API:
try result.validateSource(source)
let block = try renderer.codeBlock(source, tokens: result.tokens, language: "swift")
```

The fragment belongs inside an existing code element. Source text is escaped,
including quotes; CR is represented by a character reference. NUL is rejected
because HTML parsing cannot preserve it. Scope and language class components
accept ASCII letters, digits, hyphens and underscores, with dots mapped to
hyphens; invalid values and invalid token ranges throw. Each span lists the
scope and its dot ancestors, so `title.function` renders as
`class="hljs-title hljs-title-function"` and a rule for `.hljs-title` also
matches function names. The result-based API
checks source identity. The token-only API validates ranges but cannot know
which source generated them. No CSS is bundled; a minimal starting point is:

```css
.hljs-keyword { color: #8250df; }
.hljs-string  { color: #0a3069; }
.hljs-comment { color: #57606a; }
```

For a stylesheet keyed by `CodeRole`, create the renderer with a prefix:
`HTMLHighlightRenderer(roleClassPrefix: "vm-code-")` adds `vm-code-keyword`,
`vm-code-function`, … to each token's innermost span (`vm-code-plain` for
text such as string interpolations).

This renders code fragments, not general HTML documents, and is not a
cmark-gfm adapter or a promise of another highlighter's HTML layout.

## Render attributed text on Apple platforms

```swift
import SwiftHighlight
import SwiftHighlightApple

let source = "let answer = 42"
let result = try Highlighter().highlightStrict(source, as: "swift")
let styled = try result.attributedString(for: source, theme: .githubLight)
// Reuse result with .githubDark, .xcodeLight, or another theme.
```

Themes resolve scope styles and fonts independently of tokenization. Adaptive
`.github` and `.xcode` themes and light/dark variants are retained from
HighlightKit. `HighlightTheme(foregroundColor:backgroundColor:font:roleStyles:)`
creates a theme keyed by `CodeRole` instead of scopes. To restyle part of an
existing text storage without building a new string, call
`result.forEachStyledRun(for:theme:offset:)`; it checks the text, then reports ranges shifted by `offset`
with complete font and color attributes, including plain text.
`result.attributedText(for:theme:)` returns a Foundation `AttributedString`
for SwiftUI. Apple SDKs are required to build and verify this layer.

## Detection, security and limits

Whole-block highlighting is the reference path. Incremental continuation
retains parser state, but regex context crossing a line boundary can make it
differ from a whole-block pass. Automatic detection is explicit and can be
restricted to a subset; its async form uses a processor-bounded task window.
Cancellation is cooperative and cannot forcibly interrupt a synchronous ICU
regex call. By default the package enforces no time or input-size limit. For
untrusted or very large sources, pass a `HighlightBudget` to
`highlight(_:as:…budget:)` or `highlightStrict(_:as:…budget:)`: a maximum
UTF-16 length and a cooperative, deterministic parser-step limit that also
counts embedded languages. An exceeded budget returns plain text with
`result.budgetExceeded` set. Linux Thread
Sanitizer checks and their limits are recorded in the
[verification report](Documentation/IMPLEMENTATION-REPORT.md).

The compatibility target is the pinned highlight.js port, subject to the
[documented Unicode and incremental differences](Docs/FIDELITY.md). We do not
claim full parity with highlight.js, GitHub.com, Rouge, Prism, or a site pipeline.

## Testing and documentation

```sh
swift build
swift test
swift build -c release
```

The [implementation report](Documentation/IMPLEMENTATION-REPORT.md) separates
completed checks from open platform and sanitizer work. The
[WASI example](Examples/WASISmoke/README.md) exercises one actual Swift/HTML-card
case. See [contributing](CONTRIBUTING.md) for fixture and reference checks and
[the Core DocC catalog](Sources/HighlightKit/SwiftHighlight.docc/SwiftHighlight.md),
[HTML DocC catalog](Sources/SwiftHighlightHTML/SwiftHighlightHTML.docc/SwiftHighlightHTML.md),
[Apple DocC catalog](Sources/HighlightKit/Rendering/SwiftHighlightApple.docc/SwiftHighlightApple.md),
[code-card catalog](Sources/SwiftHighlightCodeCard/SwiftHighlightCodeCard.docc/SwiftHighlightCodeCard.md),
and [SwiftUI catalog](Sources/SwiftHighlightSwiftUI/SwiftHighlightSwiftUI.docc/SwiftHighlightSwiftUI.md)
for API guidance. To build all available DocC archives locally, run
`sh Tools/build-docc.sh`; the archives are written to `.build/docc`. Building
the Apple and SwiftUI archives requires an Apple SDK. The package's Swift Package Index
manifest lists all five documentation targets for use when the package is
indexed.

## Versioning and support

Starting with version 1.0.0, Semantic Versioning applies to the public APIs of
the Core, HTML, Apple, code-card, and SwiftUI library products. Incompatible
public API changes require a major
version; compatible additions use a minor version and fixes use a patch. Use [GitHub Issues](https://github.com/ThorFuchs/Swift-Highlight/issues)
for questions and bugs; report security issues as described in [SECURITY.md](SECURITY.md).

New contributions are offered under [Apache-2.0](LICENSE). Imported MIT- and
BSD-licensed material retains its original terms; preserve the notices for
both source and binary distributions. See [NOTICE](NOTICE) and
[third-party notices](THIRD_PARTY_NOTICES.md).

## Related projects

Independent public libraries in the Swift document and publishing ecosystem. The links describe related capabilities, not mandatory package dependencies.

| Project | Focus |
| --- | --- |
| [Swift-GFM](https://github.com/ThorFuchs/Swift-GFM) | GFM parsing, typed Markdown ASTs, source positions and rendering. |
| [Swift-MD](https://github.com/ThorFuchs/Swift-MD) | Markdown-to-HTML compilation and document export adapters. |
| [Swift-MD-Adapters](https://github.com/ThorFuchs/Swift-MD-Adapters) | Generated SwiftPM distribution of SwiftMD adapters. |
| [Swift-HTML](https://github.com/ThorFuchs/Swift-HTML) | HTML parsing, querying and DOM transformation. |
| [Swift-KaTeX](https://github.com/ThorFuchs/Swift-KaTeX) | TeX formula rendering and SwiftUI vector PDF artwork. |
| [Swift-Mermaid](https://github.com/ThorFuchs/Swift-Mermaid) | Mermaid diagram rendering and SwiftUI vector PDF/SVG artwork. |
| [Swift-Math-Engine](https://github.com/ThorFuchs/Swift-Math-Engine) | Native mathematical notation, layout and export engine (in development). |
| [Swift-Typst](https://github.com/ThorFuchs/Swift-Typst) | Embedded Typst compilation and PDF generation. |
| [SwiftUI-SpeechWaveform](https://github.com/ThorFuchs/SwiftUI-SpeechWaveform) | Native SwiftUI waveform for read-aloud and audio playback. |
