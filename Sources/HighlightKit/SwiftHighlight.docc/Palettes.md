# One palette for every output

Describe code colors once with a platform-neutral palette and apply it to HTML,
attributed text, SwiftUI and any other renderer.

## Overview

A ``CodePalette`` stores a foreground, a background and one ``CodeStyle`` per
``CodeRole``. Colors are ``CodeColor`` values in sRGB, written as `#rrggbb`.
Because every output reduces highlight scopes to roles through the same
``CodeRole/scopeTable``, the same palette gives the same colors everywhere:

- `SwiftHighlightHTML`: `palette.stylesheet(roleClassPrefix:containerSelector:)`
  produces CSS for HTML rendered with `HTMLHighlightRenderer(roleClassPrefix:)`.
- `SwiftHighlightApple`: `HighlightTheme(palette:)` styles attributed text.
- `SwiftHighlightSwiftUI`: `codePalette(_:)` themes `CodeView`.
- `SwiftHighlightThemes`: reads and writes palettes as JSON and imports
  Visual Studio Code themes.
- Other renderers, such as a typesetting system, read
  ``CodePalette/style(for:)`` for each run of ``HighlightResult/roleRuns()``.

<!-- docc-verify: core -->
```swift
import SwiftHighlight

let palette = CodePalette.githubLight
let source = "let n = 1"
let result = try Highlighter().highlightStrict(source, as: "swift")
for run in result.roleRuns() {
    print(run.range, palette.color(for: run.role))
}
```

An ``AdaptiveCodePalette`` pairs a light and a dark palette, for example to
follow the system appearance.

## Built-in palettes

``CodePalette/builtIn`` lists 13 palettes generated from the pinned
highlight.js styles: GitHub light, dark and dark dimmed, Atom One light and
dark, a11y light and dark (high contrast), Nord, Stack Overflow light and
dark, VS, VS2015 and Xcode. `Scripts/generate-palettes.py` produces them by
taking, for each role, the style of the most representative highlight.js
class the stylesheet colors. Roles a stylesheet doesn't color use the
foreground.

## Topics

### Palettes

- ``CodePalette``
- ``AdaptiveCodePalette``
- ``CodeStyle``
- ``CodeColor``
