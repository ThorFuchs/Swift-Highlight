# Swift-Highlight 1.9.0

This release adds go-to-definition and spell checking to the editor, for
editors with a language server such as TypstDocs.

```swift
.package(url: "https://github.com/ThorFuchs/Swift-Highlight.git", from: "1.9.0")
```

Requirements are unchanged: Swift tools 6.4, macOS 15, iOS 18 and Linux; the
editor requires macOS 27, iOS 27 or iPadOS 27. No public API is removed or
changed incompatibly; everything below is an addition.

## Go to definition

- `CodeTextView.definitionAction` (`CodeDefinitionAction`) receives the text
  and a UTF-16 offset. On macOS, Command-click on a character moves the
  insertion point there and calls it; without an action, Command-click keeps
  its usual meaning.
- `CodeTextView.goToDefinition(_:)` calls the action with the insertion point,
  for a menu item or key equivalent. On macOS, menu items sending it are
  enabled only while there is an action.
- SwiftUI: `.codeDefinition(perform:)` sets the action of `CodeEditor`s.

## Spell checking

- `CodeTextView.checksSpelling` turns continuous spell checking on; on macOS
  it is the same switch as Edit > Spelling and Grammar > Check Spelling While
  Typing, and the menu's choice is kept until the SwiftUI setting changes. On macOS
  only prose is marked: text outside highlight tokens and text whose scopes
  are all in `CodeTextView.spellCheckedScopes` (by default `section`,
  `strong`, `emphasis`, `quote`, `bullet` and `comment`). Keywords, names,
  strings, math and other code stay unmarked. The language follows the
  system's spelling settings. On iOS and iPadOS all text is checked.
- SwiftUI: `.codeSpellChecking(_:)` turns it on for `CodeEditor`s.

See the [changelog](../CHANGELOG.md) for details.
