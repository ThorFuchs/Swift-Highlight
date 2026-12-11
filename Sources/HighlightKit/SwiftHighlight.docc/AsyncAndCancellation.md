# Asynchronous highlighting and cancellation

Highlight off the caller's actor and cancel work that is no longer needed.

## Overview

``Highlighter/analyze(_:as:ignoreIllegals:continuation:budget:)`` runs on the
concurrent executor, so calling it from the main actor doesn't block the
interface. The parser checks for task cancellation between steps and throws
`CancellationError`; an editor can cancel the request for a block when the
user types again. Cancellation can't interrupt a single regular-expression
match that is already running.

<!-- docc-verify: core -->
```swift
import SwiftHighlight

let result = try await Highlighter.shared.analyze("let x = 1", as: "swift")
precondition(result.language == "swift")

let detected = try await Highlighter.shared.analyze("SELECT 1;", as: nil)
print(detected.language ?? "plaintext")
```

Pass `nil` as the language to detect it. A ``HighlightBudget`` limits input
length and parser steps; for detection, the step limit applies to each
candidate grammar. ``Highlighter/highlightAuto(_:subset:budget:)`` offers the
same detection budget synchronously.

## Continuations

When you highlight line by line, pass the previous result's
``HighlightResult/continuation``. ``HighlightResult/resumedFromContinuation``
reports whether the parser resumed from it. A continuation from another
language, another `Highlighter` or an earlier registration of the grammar is
rejected, and the parser starts at the root, so re-highlight from an earlier
line when it is `false` after passing one.

## Topics

### Asynchronous APIs

- ``Highlighter/analyze(_:as:ignoreIllegals:continuation:budget:)``
- ``Highlighter/highlightAuto(_:subset:budget:)``
- ``HighlightResult/resumedFromContinuation``
