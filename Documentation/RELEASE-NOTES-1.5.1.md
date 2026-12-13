# Swift-Highlight 1.5.1

This release publishes the changes announced for 1.5.0. The `1.5.0` tag
points by mistake to the 1.4.0 commit, so a package resolved to exactly 1.5.0
gets the 1.4.0 code. Published tags are never moved; require 1.5.1 or later.

```swift
.package(url: "https://github.com/ThorFuchs/Swift-Highlight.git", from: "1.5.1")
```

## Contents

Everything in the [1.5.0 release notes](RELEASE-NOTES-1.5.0.md):

- Editor: bracket closing and matching, line commands (toggle comment,
  indent, outdent), indentation-based code folding, invisible characters and
  a page guide.
- An overlay API for semantic highlights and diagnostics, with edit
  observation, as used by Swift-LSP's `SwiftLSPEditor`.
- SwiftUI modifiers for each feature.

Requirements are unchanged from 1.4.0: Swift tools 6.4, macOS 15, iOS 18
and Linux; the editor requires macOS 27, iOS 27 or iPadOS 27. No public API
is removed or changed incompatibly.

See the [changelog](../CHANGELOG.md) for details.
