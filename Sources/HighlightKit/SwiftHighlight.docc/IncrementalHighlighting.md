# Highlighting an incremental document

Carry parser state between consecutive chunks and understand when to rescan.

A ``Continuation`` preserves parser state such as an open comment between
calls. Use the same ``Highlighter`` and language for consecutive chunks. Each
result is bound to its own chunk: its UTF-16 ranges start at zero for that
chunk, not at the start of the document.

<!-- docc-verify: core -->
```swift
import SwiftHighlight

let highlighter = Highlighter()
let firstLine = "/* An open comment\n"
let secondLine = "still a comment */\n"

let first = highlighter.highlight(firstLine, as: "swift")
let second = highlighter.highlight(
    secondLine, as: "swift", continuation: first.continuation
)
try second.validateSource(secondLine)
precondition(second.tokens.contains { $0.scopes.contains("comment") })
```

This incremental API is tolerant: it returns a plain result when analysis
fails. Use ``Highlighter/highlightStrict(_:as:ignoreIllegals:)`` on the whole
input when explicit diagnostics are more important than continuation.

## Keeping a document highlighted

``IncrementalHighlighter`` does the bookkeeping for an editor. Report each
edit the way `NSTextStorage` describes it (the edited range in the new text
and the change in length), then highlight pending lines, as many at a time as
your frame budget allows:

<!-- docc-verify: core -->
```swift
import Foundation
import SwiftHighlight

var text = "/* note */\nlet a = 1\nlet b = 2\n"
var document = IncrementalHighlighter(language: "swift", source: text)
_ = document.highlightPendingLines(in: text)

// Delete the comment's closing "*/": every following line becomes comment.
text = "/* note \nlet a = 1\nlet b = 2\n"
document.applyEdit(editedRange: NSRange(location: 8, length: 0), changeInLength: -2, in: text)
while document.hasPendingLines {
    _ = document.highlightPendingLines(in: text, maximumLines: 1)
}
let comments = document.tokens(in: NSRange(location: 0, length: (text as NSString).length))
    .filter { $0.scope == "comment" }
precondition(comments.count == 3)
```

The document is highlighted in blocks of up to
``IncrementalHighlighter/linesPerBlock`` lines, 16 by default, each in a
single engine call. Highlighting stops as soon as a block ends in the same
parser state as before the edit, so typing inside a function costs one block,
about half a millisecond. Within a block, the result is exactly what
highlighting the whole text produces, including regexes that look across
line breaks; pass `linesPerBlock: 1` for strict line-by-line highlighting.

The value is `Sendable`. An editor can highlight a copy away from the main
actor, together with a copy of the text, and adopt the result only if the
text didn't change in the meantime. Pass a `deadline` to
``IncrementalHighlighter/highlightPendingLines(in:maximumLines:until:)`` to
bound each slice of work.

## Splitting results into lines

``HighlightResult/lines(of:)`` clips a whole-block result to lines for line
numbers, highlighted lines and per-line rendering. ``SourceLines`` finds line
ranges with the same terminators as `NSString`, and ``CodeLineDecorations``
describes highlighted lines and diff markers for every renderer.

## Updating an editor by hand

Store each chunk's incoming and outgoing continuation alongside its text and
result. When a chunk changes, highlight it again using the preceding chunk's
outgoing continuation. Continue through subsequent unchanged chunks until the
new outgoing continuation equals the previously stored outgoing continuation;
then their previously computed state remains applicable. Apply the new token
ranges to the corresponding chunk, or translate them to document offsets in
UTF-16 units.

Invalidate the cache when the language, highlighter, or registered grammar
generation changes. A continuation belongs to its original generation and does
not transfer its state to a replacement grammar. Keep retained results and
continuations only as long as needed: they retain source or grammar state.

## Whole-document accuracy

A chunk can't inspect surrounding source for regex anchors or lookaround.
Line-by-line output can therefore differ from a single whole-block pass even
when continuations are used. Include the actual line endings in each chunk, and
choose whole-block highlighting when that distinction matters.
