# Swift-Highlight 1.15.1

This patch release widens the range of the package's one dependency. The
library's sources and API are the same as in 1.15.0.

- **Swift-JSON 2 is accepted.** The package allows Swift-JSON 1.11 up to, but
  not including, 3.0. It can now share a package graph with products that need
  Swift-JSON 2. Packages that stay on Swift-JSON 1.x keep working. Only
  `SwiftHighlightThemes` uses Swift-JSON.

```swift
.package(url: "https://github.com/ThorFuchs/Swift-Highlight.git", from: "1.15.1")
```

SwiftPM picks the newest Swift-JSON that the whole graph allows. A package that
uses Swift-JSON 1.x itself should require it directly, so that an update does
not move it to 2.x.

See the [changelog](../CHANGELOG.md).
