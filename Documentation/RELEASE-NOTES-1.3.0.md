# Swift-Highlight 1.3.0

This release adds shared color palettes, a SwiftUI `CodeView`, an
asynchronous, cancellable highlighting API and theme import. It raises the
minimum requirements to match the rest of the ecosystem.

## Requirements change

- Swift tools 6.4 (Swift 6 language mode), macOS 15, iOS 18 and Linux.
- tvOS, watchOS and visionOS are no longer declared. Apps that build for
  those platforms, or with an older toolchain, should stay on 1.2.1.

No public API is removed or changed incompatibly. CI checks every pull request
for API breaks against the latest release tag.

## Highlights

- **Palettes.** `CodePalette` and `AdaptiveCodePalette` describe colors once
  per `CodeRole`, independent of the platform. Thirteen built-in palettes are
  generated from the pinned highlight.js styles, including GitHub, Atom One,
  Nord, Xcode and the a11y themes. The same palette drives attributed text
  (`HighlightTheme(palette:)`) and HTML
  (`stylesheet(roleClassPrefix:containerSelector:)`, with a dark-mode media
  query for adaptive palettes).
- **SwiftUI.** `CodeView` highlights asynchronously, follows the
  `codeTheme(_:)` / `codePalette(_:)` environment and scales with Dynamic
  Type. `CodeCardView` uses the same renderer.
- **Async and cancellation.**
  `Highlighter.analyze(_:as:ignoreIllegals:continuation:budget:)` highlights
  off the caller's actor and stops promptly when its task is cancelled; it
  detects the language when none is given. `highlightAuto(_:subset:budget:)`
  skips a candidate that exceeds its budget.
  `HighlightResult.resumedFromContinuation` tells an editor whether the parser
  resumed from a continuation or started over at the grammar's root.
- **Styles.** `ScopeStyle` gains `background` and `underline`.
- **New product `SwiftHighlightThemes`.** Reads and writes palettes as JSON and
  imports Visual Studio Code color themes, including files with comments and
  trailing commas. It uses Swift-JSON 1.11, the package's only external
  dependency; the other products don't depend on it.

```swift
.package(url: "https://github.com/ThorFuchs/Swift-Highlight.git", from: "1.3.0")
```

See the [changelog](../CHANGELOG.md), [Palettes](../Sources/HighlightKit/SwiftHighlight.docc/Palettes.md)
and [Async and cancellation](../Sources/HighlightKit/SwiftHighlight.docc/AsyncAndCancellation.md)
for details.
