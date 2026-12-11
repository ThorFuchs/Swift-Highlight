# Swift-Highlight 1.2.1

This patch release fixes the findings of a full codebase review. No public API
is removed or changed incompatibly.

- **Incremental highlighting converges.** Continuation equality now ignores
  keyword relevance counters, which never affect tokens, so an editor can stop
  re-highlighting once the parser state matches again after an edit.
- **No quadratic re-scan.** When the parser skips a cached rule match, the rule's
  match sequence restarts at the query position instead of searching to the end
  of the input for every later query.
- **Safer custom grammars.** A group scope map on a single-regex `begin` or
  `end`, which shifted every later token range, is rejected at compile time.
  A zero-width begin that re-enters itself stops with `engineAborted` instead
  of growing memory without bound.
- **Themes cascade like CSS.** The innermost scope color wins, bold and italic
  combine across scopes, and role styles fill unset attributes. Adaptive
  themes no longer show a color that only one theme defines in the other
  appearance. Themes are `Equatable`.
- **Rendering.** `forEachStyledRun(for:theme:offset:_:)` rejects a stale result.
  `CodeCardView` highlights asynchronously instead of in `init`, and HTML code
  cards style headings, bullets and diff lines like the Apple themes.

```swift
.package(url: "https://github.com/ThorFuchs/Swift-Highlight.git", from: "1.2.1")
```

Custom themes whose inner styles had no color now inherit the outer color
instead of the base foreground. See the [changelog](../CHANGELOG.md).

The `1.2.1` tag also contains a stray `Package.resolved` that pins
Swift-JSON. Version 1.2.1 doesn't depend on Swift-JSON, and SwiftPM ignores a
dependency's resolved file, so this has no effect on consumers. The file is
removed after the tag.
