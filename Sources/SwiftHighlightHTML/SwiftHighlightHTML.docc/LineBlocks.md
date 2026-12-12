# Line numbers, highlighted lines and diffs

Render code with one element per line for gutters, emphasis and diff views.

``HTMLHighlightRenderer/renderLines(_:result:options:)`` wraps each line in a
`span`. Token spans are closed at the end of a line and reopened on the next,
so a block comment that spans lines produces well-formed markup on every line.
``HTMLHighlightRenderer/lineCodeBlock(_:result:language:options:)`` adds the
`pre` and `code` wrapper:

<!-- docc-verify: html -->
```swift
import SwiftHighlight
import SwiftHighlightHTML

let source = "let a = 1\nlet b = 2\nlet c = 3\n"
let result = try Highlighter().highlightStrict(source, as: "swift")
let options = HTMLLineOptions(
    firstLineNumber: 10,
    decorations: CodeLineDecorations(highlightedLines: [2], diffMarkers: [3: .added]),
    anchorPrefix: "L"
)
let block = try HTMLHighlightRenderer().lineCodeBlock(
    source, result: result, language: "swift", options: options
)
precondition(block.contains("data-line-number=\"11\" id=\"L11\""))
precondition(block.contains("hl-line-added"))
let css = try HTMLHighlightRenderer.lineStylesheet()
precondition(css.contains("attr(data-line-number)"))
```

Line numbers come from a `data-line-number` attribute that the stylesheet
draws with `::before`, so they aren't part of the text and copying the code
doesn't copy them. Decorations use 1-based source line numbers; the first line
number only changes what's displayed. The empty line after a final line break
is left out unless ``HTMLLineOptions/omitsTrailingEmptyLine`` is `false`.

``HTMLHighlightRenderer/lineStylesheet(classPrefix:containerSelector:)``
styles the gutter, highlighted lines (a tint of the text color, so it works
with every palette) and diff markers. Combine it with a palette stylesheet for
token colors.

For Markdown fence attributes such as `{1,3-5}`, parse the list with
`CodeLineDecorations.lineNumbers(from:)`.
