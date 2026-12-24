# Class schemes

Reuse stylesheets written for another highlighter, such as the Rouge
stylesheets of Jekyll themes.

## Overview

Tokens carry highlight.js scope names. ``CodeRole`` reduces them to roles for
this library's own palettes. A ``HighlightClassScheme`` maps the same scopes to
the class names of another highlighter instead, so existing stylesheets apply
to output produced by Swift-Highlight.

``HighlightClassScheme/rouge`` maps to the short token classes of Rouge and
Pygments, such as `k` for keywords, `s` for strings and `nf` for function
names. Jekyll themes ship stylesheets for these classes.

<!-- docc-verify: core -->
```swift
import Foundation
import SwiftHighlight

let source = "def greet(name) = \"hi\""
let result = try Highlighter().highlightStrict(source, as: "ruby")
for run in result.classRuns(.rouge) {
    print((source as NSString).substring(with: run.range), run.className)
}
```

A class run covers one or more adjacent tokens with the same class. Text that
no run covers has no class.

### What the Rouge scheme promises

The scheme promises stylesheet compatibility, not token identity:

- Every class it uses is a class that Rouge emits.
- The grammars differ from Rouge's lexers, so the same source can be split
  into different runs, and a run can receive a sibling class: `s` where Rouge
  writes `s2`, or `m` where Rouge writes `mi`. Rouge theme stylesheets give
  child classes the style of their parent, so the colour is the same.

The table was chosen by aligning the bundled highlight.js fixtures with
Rouge 4.7.0 output for the same sources. `Tools/rouge-class-alignment.rb`
reproduces the alignment; the table itself is listed on
``HighlightClassScheme/rouge``.

### Resolution

A token's class is resolved with the same rule as its role: the innermost
scope first, then its dot ancestors, then the outer scopes. A scope mapped to
the empty string, such as `params`, stops the search and leaves the text
without a class.

### Your own scheme

Create a scheme from any scope → class table:

<!-- docc-verify: core -->
```swift
import SwiftHighlight

let prism = HighlightClassScheme(name: "prism", scopeClasses: [
    "keyword": "token keyword",
    "string": "token string",
    "subst": "",
])
print(prism.className(forScopes: ["string"]) ?? "none")
```

`HTMLHighlightRenderer(classScheme:)` in `SwiftHighlightHTML` writes one flat
`span` per class run and validates each class name.
