# ``SwiftHighlightThemes``

Read, write and import code palettes as JSON with Swift-JSON.

## Overview

A `CodePalette` from `SwiftHighlight` is the one palette that drives every
output: CSS through `SwiftHighlightHTML`, attributed text through
`SwiftHighlightApple`, and SwiftUI through `SwiftHighlightSwiftUI`. This
product stores palettes as JSON and converts Visual Studio Code color themes
into palettes. It uses Swift-JSON for strict, bounded parsing and writing;
the other products have no external dependencies.

<!-- docc-verify: themes -->
```swift
import Foundation
import SwiftHighlight
import SwiftHighlightHTML
import SwiftHighlightThemes

let data = try CodePalette.githubLight.jsonData()
let palette = try CodePalette(jsonData: data)
precondition(palette == .githubLight)

let theme = """
{
  // VS Code themes are often JSON with comments.
  "type": "dark",
  "colors": { "editor.foreground": "#d4d4d4", "editor.background": "#1e1e1e" },
  "tokenColors": [
    { "scope": "keyword", "settings": { "foreground": "#569cd6" } },
    { "scope": "string", "settings": { "foreground": "#ce9178" } },
  ]
}
"""
let imported = try CodePalette(vsCodeTheme: Data(theme.utf8), name: "sample")
let css = try imported.stylesheet(roleClassPrefix: "code-", containerSelector: ".code")
precondition(css.contains(".code .code-keyword { color: #569cd6; }"))
```

The palette JSON format stores colors as `#rrggbb` strings (or `#rrggbbaa`)
and keys role styles by their `CodeRole` raw value. Output uses sorted keys,
so the bytes are stable for a given palette.

Importing a VS Code theme matches each `CodeRole` to the most specific
TextMate scope rule for a representative scope, such as
`entity.name.function` for `function`; later rules win ties, as in the
editor. Comments and trailing commas are accepted. Semantic token colors and
per-language rules are ignored.

## Topics

### JSON

- ``SwiftHighlight/CodePalette/init(jsonData:)``
- ``SwiftHighlight/CodePalette/jsonData(indentation:)``
- ``SwiftHighlight/AdaptiveCodePalette/init(jsonData:)``
- ``SwiftHighlight/AdaptiveCodePalette/jsonData(indentation:)``

### Visual Studio Code themes

- ``SwiftHighlight/CodePalette/init(vsCodeTheme:name:)``
- ``ThemeImportError``
