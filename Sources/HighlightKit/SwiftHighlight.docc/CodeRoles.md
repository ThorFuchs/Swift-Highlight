# Code roles

Reduce open-ended highlight scopes to a fixed set of roles that every output
format can style the same way.

## Overview

Grammars emit highlight.js scope names such as `keyword`, `title.function`,
`selector-tag` or `meta.prompt`. The set is open: grammars, including ones you
register, can add scopes. An application that shows code in several formats —
CSS in a web view, attributed text in a text view, SwiftUI, a typesetting
system — needs one palette that looks the same everywhere. Styling raw scopes
separately in each format drifts quickly.

``CodeRole`` is a closed list of 25 roles, and ``CodeRole/scopeTable`` is the
one canonical scope → role table. The library's outputs use this table:

- ``HighlightResult/roleRuns()`` returns role runs for any renderer.
- ``HighlightToken/role`` gives the role of one token.
- `HTMLHighlightRenderer(roleClassPrefix:)` in `SwiftHighlightHTML` adds a role
  class such as `vm-code-function` to each token.
- `HighlightTheme(foregroundColor:backgroundColor:font:roleStyles:)` in
  `SwiftHighlightApple` styles attributed text by role.

<!-- docc-verify: core -->
```swift
import Foundation
import SwiftHighlight

let source = "func greet() { print(\"hi\") }"
let result = try Highlighter().highlightStrict(source, as: "swift")
let text = source as NSString
for run in result.roleRuns() {
    print(run.role, text.substring(with: run.range))
}
```

## Reduction rule

A token's role is resolved like a theme style in `SwiftHighlightApple`:

1. Take the innermost scope of the token.
2. Look it up in ``CodeRole/scopeTable``. If it is missing, drop the last dot
   component and try again: `title.function.invoke` → `title.function` →
   `title`.
3. If no dot ancestor matches, repeat with the next outer scope.
4. If nothing matches, the role is ``CodeRole/plain``.

A scope mapped to ``CodeRole/plain`` stops the search. For example, the
`subst` scope of a string interpolation is plain, so the interpolated code
isn't coloured as part of the string.

``HighlightResult/roleRuns()`` omits plain runs and merges adjacent runs with
the same role. Its output is deterministic for a given result: ordered,
non-overlapping UTF-16 ranges.

## The table

| Scope | Role |
|---|---|
| `keyword`, `doctag`, `variable.language`, `template-tag` | `keyword` |
| `string`, `char.escape`, `character`, `meta.string`, `code`, `formula` | `string` |
| `comment` | `comment` |
| `number`, `numbers` | `number` |
| `literal` | `literal` |
| `type`, `built_in`, `title.class`, `title.class.inherited` | `type` |
| `title.function`, `title.function.invoke` | `function` |
| `title` | `title` |
| `variable`, `template-variable` | `variable` |
| `variable.constant` | `constant` |
| `attr`, `attribute`, `property`, `selector-attr`, `selector-class`, `selector-id` | `attribute` |
| `tag`, `name`, `selector-tag`, `selector-pseudo` | `tag` |
| `meta`, `meta.prompt` | `meta` |
| `operator` | `operator` |
| `punctuation`, `bullet` | `punctuation` |
| `regexp`, `regex` | `regexp` |
| `symbol` | `symbol` |
| `addition` | `addition` |
| `deletion` | `deletion` |
| `section` | `section` |
| `emphasis` | `emphasis` |
| `strong` | `strong` |
| `link` | `link` |
| `quote` | `quote` |
| `subst`, `params`, `function`, `class` | `plain` |

`function` and `class` are highlight.js container scopes around a whole
declaration. Text inside them that has no more specific scope is plain; the
declared names carry `title.function` or `title.class`.

The roles `constant`, `title` and `function` are distinct so a palette can
tell them apart, but a palette may give several roles the same colour.

Every scope emitted by the bundled grammars for the test fixtures is in the
table, and the test suite checks this. A scope from a custom grammar that
isn't in the table, and has no ancestor in it, falls through to the token's
outer scopes and finally to `plain`.

## Topics

### Roles

- ``CodeRole``
- ``HighlightResult/roleRuns()``
- ``HighlightToken/role``
