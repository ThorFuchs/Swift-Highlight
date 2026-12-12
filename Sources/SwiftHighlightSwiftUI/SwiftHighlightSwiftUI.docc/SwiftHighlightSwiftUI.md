# ``SwiftHighlightSwiftUI``

Display and export styled, syntax-highlighted code cards on Apple platforms.

## Overview

`CodeView` shows selectable, highlighted code. It highlights asynchronously
away from the main actor, re-highlights only when its input or theme changes,
scales with Dynamic Type, and takes its theme from the environment:

<!-- docc-verify: swiftui -->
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
print(type(of: Snippet().body))
```

Pass `nil` as the language to detect it, and a `HighlightBudget` for
untrusted or very large input. Use `codeTheme(_:)` for any `HighlightTheme`.

Modifiers add line numbers, highlighted lines, diff markers, horizontal
scrolling, a copy button and a language label:

<!-- docc-verify: swiftui -->
```swift
import SwiftUI
import SwiftHighlight
import SwiftHighlightSwiftUI

struct Change: View {
    var body: some View {
        CodeView("let a = 1\nlet b = 2\n", language: "swift")
            .codeLineNumbers(startingAt: 41)
            .codeLineDecorations(CodeLineDecorations(diffMarkers: [1: .removed, 2: .added]))
            .codeLineWrapping(false)
            .codeCopyButton()
            .codeLanguageLabel()
    }
}
print(type(of: Change().body))
```

Line numbers, diff signs and line backgrounds are drawn in a gutter that
isn't part of the text, so selecting and copying the code never includes
them. On macOS 27 and iOS 27, a text renderer draws the gutter around a single
selectable text, so selection can span lines. On earlier systems, and for
blocks longer than 2,000 lines, `CodeView` lays out one row per line instead:
selection then works within a line, VoiceOver announces whether a diff row was
added, removed or changed, and the copy button copies the whole source.
Without these modifiers, `CodeView` renders a single selectable text as
before.

`CodeCardView` is an optional SwiftUI view. It accepts source, an explicit
language, an existing `HighlightTheme`, and the shared card options.
Initialization only checks the language and throws for an unregistered one, so
the view is cheap to create in a body. Highlighting runs asynchronously away
from the main actor and is redone only when the source, language, theme or font
size changes; until it finishes, or if it fails, the card shows plain text in
the theme's base colors.

<!-- docc-verify: swiftui -->
```swift
import SwiftHighlightApple
import SwiftHighlightCodeCard
import SwiftHighlightSwiftUI

let options = try CodeCardOptions(title: "Example.swift")
let card = try CodeCardView(source: "let answer = 42", language: "swift",
                            theme: .githubDark, options: options)
print(type(of: card))
```

Long lines wrap by default. With wrapping disabled, the view scrolls horizontally.
On macOS, `CodeCardPNGRenderer` exports the same view to PNG; wrapping is required
for image export so text cannot be hidden outside a scroll viewport. The PNG
exporter is unavailable on other platforms. The core and HTML products remain
independent of SwiftUI. When sharing an exported image, provide alternative text
or the original source alongside it so the code remains accessible.

## Topics

### Views and export

- ``CodeView``
- ``CodeCardView``
- ``CodeCardPNGRenderer``
