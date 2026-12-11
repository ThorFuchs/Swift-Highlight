# Themes and attributed text

Apply a theme after analysis and reuse the result for appearance changes.

The built-in GitHub and Xcode themes provide light and dark variants. Adaptive
variants follow supported platform appearance changes. A custom
``HighlightTheme`` maps ``HighlightScope`` values to ``ScopeStyle`` values and
specifies the base foreground, background suggestion and font.

`HighlightResult.attributedString(for:theme:)` validates that its input is the
exact source analyzed by the result, then validates every token range. Invalid
or mismatched input throws rather than partially styling an unrelated string.
The convenience method on `Highlighter` is tolerant and falls back to plain
text if analysis or rendering fails.

## Reuse analysis across themes

<!-- docc-verify: apple -->
```swift
import SwiftHighlight
import SwiftHighlightApple

let source = "let answer = 42"
let result = try Highlighter().highlightStrict(source, as: "swift")
let lightText = try result.attributedString(for: source, theme: .githubLight)
let darkText = try result.attributedString(for: source, theme: .githubDark)
precondition(lightText.string == source && darkText.string == source)
```

Apply the theme's suggested `backgroundColor` to the enclosing view; the
attributed string applies foreground and font attributes. Adaptive themes such
as `.github` use appearance-aware colors on supported platforms. The font and
non-color traits of a combined adaptive theme come from the light theme, with
scope traits falling back to the dark theme when the light theme lacks a scope.

## Style by role

`CodeRole` reduces every scope to one of 25 roles through the canonical table
in `SwiftHighlight`. A theme created with
``HighlightTheme/init(foregroundColor:backgroundColor:font:roleStyles:)`` styles
text by role only, so it matches HTML rendered with role classes and any
renderer that consumes `HighlightResult.roleRuns()`.

<!-- docc-verify: apple -->
```swift
import SwiftHighlight
import SwiftHighlightApple

let theme = HighlightTheme(
    foregroundColor: .black,
    backgroundColor: .clear,
    roleStyles: [
        .keyword: ScopeStyle(color: .systemPink, bold: true),
        .function: ScopeStyle(color: .systemPurple),
        .string: ScopeStyle(color: .systemBlue),
        .comment: ScopeStyle(color: .systemGray, italic: true),
    ]
)
let source = "func greet() { print(\"hi\") }"
let result = try Highlighter().highlightStrict(source, as: "swift")
let styled = try result.attributedString(for: source, theme: theme)
precondition(styled.string == source)
```

A theme can combine both kinds of styles: a matching scope style wins, and
``HighlightTheme/roleStyles`` applies to tokens without one. Adaptive themes
combine role styles in the same way as scope styles.

## Restyle part of a text storage

`HighlightResult.forEachStyledRun(for:theme:offset:_:)` reports
attribute runs without building a new attributed string. The runs cover the
whole highlighted text, including plain text, and each carries a font and a
foreground color. Pass the location of the highlighted text as `offset` to
restyle one code block inside a larger text storage. Passing the block's text
lets the method reject a stale result before it touches the storage; the
`forEachStyledRun(theme:offset:_:)` variant skips that check.

<!-- docc-verify: apple -->
```swift
import Foundation
import SwiftHighlight
import SwiftHighlightApple

let storage = NSMutableAttributedString(string: "Intro\nlet x = 1\n")
let blockRange = NSRange(location: 6, length: 9)
let block = storage.attributedSubstring(from: blockRange).string
let result = try Highlighter().highlightStrict(block, as: "swift")
storage.beginEditing()
try result.forEachStyledRun(for: block, theme: .github, offset: blockRange.location) { range, attributes in
    storage.setAttributes(attributes, range: range)
}
storage.endEditing()
```

For SwiftUI, `HighlightResult.attributedText(for:theme:)`
returns a Foundation `AttributedString` with the same attributes.

## Themes from palettes

`HighlightTheme(palette:font:)` turns a platform-neutral `CodePalette` into a
role-based theme, including backgrounds and underlines. With an
`AdaptiveCodePalette`, the theme follows the system appearance. CSS generated
from the same palette in `SwiftHighlightHTML` shows the same colors.

<!-- docc-verify: apple -->
```swift
import SwiftHighlight
import SwiftHighlightApple

let theme = HighlightTheme(palette: AdaptiveCodePalette(light: .githubLight, dark: .githubDark))
let source = "let answer = 42"
let result = try Highlighter().highlightStrict(source, as: "swift")
let styled = try result.attributedString(for: source, theme: theme)
precondition(styled.string == source)
```
