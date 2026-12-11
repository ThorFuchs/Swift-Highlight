# HTML safety and scope classes

Render only validated source and tokens into an HTML code block.

Text is escaped for HTML, including `&`, `<`, `>`, quotes and apostrophes.
Carriage returns become character references so HTML parsing can preserve
CRLF. NUL is rejected because HTML parsing cannot round-trip it. This API does
not locate code blocks inside arbitrary HTML or sanitize other document markup.

Each scope is represented by a nested `span`. Class components must be nonempty
ASCII letters, digits, underscores or hyphens; dots separate components and
map to hyphens. The `class` attribute lists the scope and each of its dot
ancestors, from least to most specific: `title.function` produces
`class="hljs-title hljs-title-function"`. A rule for `.hljs-title` therefore
also styles function names, and existing rules for `.hljs-title-function` keep
working. The optional code-block wrapper validates the language class under
the same rules. Invalid class values and token ranges throw instead of
returning partial markup.

The result-based renderer verifies input identity. The `tokens:` overload and
code-block wrapper only validate ranges; callers must associate them with the
original input themselves.

## Role classes

Create the renderer with ``HTMLHighlightRenderer/init(roleClassPrefix:)`` to
add each token's `CodeRole` to its innermost `span`. The roles come from the
canonical scope → role table in `SwiftHighlight` (see the `CodeRoles` article
there), the same table that `HighlightResult.roleRuns()` and role-based Apple
themes use. One role palette can then style HTML, attributed text and other
outputs identically. A token whose role is `plain`, such as the inside of a
string interpolation, gets the `plain` class so a stylesheet can reset it.

<!-- docc-verify: html -->
```swift
import SwiftHighlight
import SwiftHighlightHTML

let source = "func greet() {}"
let result = try Highlighter().highlightStrict(source, as: "swift")
let html = try HTMLHighlightRenderer(roleClassPrefix: "vm-code-").render(source, result: result)
precondition(html.contains("hljs-title hljs-title-function vm-code-function"))
```

A role stylesheet needs one rule per role:

```css
.vm-code-keyword  { color: #cf222e; }
.vm-code-function { color: #8250df; }
.vm-code-string   { color: #0a3069; }
.vm-code-comment  { color: #6e7781; font-style: italic; }
.vm-code-plain    { color: inherit; }
```

A `CodePalette` from `SwiftHighlight` generates this stylesheet, so HTML
matches attributed text and SwiftUI views styled with the same palette. An
`AdaptiveCodePalette` adds its dark palette in a
`@media (prefers-color-scheme: dark)` block:

<!-- docc-verify: html -->
```swift
import SwiftHighlight
import SwiftHighlightHTML

let palette = AdaptiveCodePalette(light: .githubLight, dark: .githubDark)
let css = try palette.stylesheet(roleClassPrefix: "vm-code-", containerSelector: ".code")
precondition(css.contains(".code .vm-code-keyword { color: #d73a49; }"))
precondition(css.contains("@media (prefers-color-scheme: dark)"))
```

The prefix may contain ASCII letters, digits, hyphens and underscores;
rendering throws ``HTMLHighlightRenderer/RenderError/invalidClass(_:)`` for
any other prefix.

## Render a complete code block

The fragment API checks source identity. The wrapper API accepts tokens, so
validate the source-bound result before passing it to that lower-level method:

<!-- docc-verify: html -->
```swift
import SwiftHighlight
import SwiftHighlightHTML

let source = "let value = \"<hello>\""
let result = try Highlighter().highlightStrict(source, as: "swift")
let renderer = HTMLHighlightRenderer()
let fragment = try renderer.render(source, result: result)
precondition(fragment.contains("&lt;hello&gt;"))

try result.validateSource(source)
let block = try renderer.codeBlock(source, tokens: result.tokens, language: "swift")
precondition(block.hasPrefix("<pre><code class=\"language-swift\">"))
```

Insert the resulting markup into an appropriate HTML context and provide your
own stylesheet. Don't escape the returned markup a second time; escape or
sanitize any separately composed content according to its own context.
