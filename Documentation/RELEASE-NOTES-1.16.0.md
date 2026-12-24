# Swift-Highlight 1.16.0

This minor release adds class schemes, so highlighted code can reuse
stylesheets written for another highlighter. Existing APIs and their output are
unchanged.

- **`HighlightClassScheme`** maps highlight.js scopes to class names, with the
  same resolution rule as `CodeRole`: innermost scope, its dot ancestors, then
  the outer scopes. A scope mapped to an empty class stays plain.
- **`HighlightClassScheme.rouge`** uses the short Rouge and Pygments token
  classes (`k`, `s`, `nf`, …) that the syntax stylesheets of Jekyll themes
  target. The table was chosen by aligning the bundled highlight.js fixtures
  with Rouge 4.7.0 output for the same sources;
  `Tools/rouge-class-alignment.rb` reproduces it. It promises stylesheet
  compatibility, not token identity: token boundaries can differ, and a run can
  get a parent class (`m` where Rouge writes `mi`).
- **`HighlightResult.classRuns(_:)`** returns merged class runs, and
  **`HTMLHighlightRenderer(classScheme:)`** writes one flat `span` per run,
  with text outside runs left unwrapped, like Rouge.

```swift
.package(url: "https://github.com/ThorFuchs/Swift-Highlight.git", from: "1.16.0")
```

See the [class schemes guide](../Sources/HighlightKit/SwiftHighlight.docc/ClassSchemes.md)
and the [changelog](../CHANGELOG.md).
