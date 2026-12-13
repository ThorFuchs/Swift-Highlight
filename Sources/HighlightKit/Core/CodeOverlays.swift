public import Foundation

/// A range styled by what it means rather than by syntax, such as a
/// language server's semantic token.
///
/// Editors draw semantic highlights over the syntax colors, styled by the
/// theme's style for ``scope``, so they follow the theme like every other
/// token. Use highlight.js scope names such as `title.function`, `type`,
/// `variable.constant`, `property` or `params`.
public struct SemanticHighlight: Hashable, Sendable {
    /// The UTF-16 range in the text.
    public var range: NSRange
    /// The scope whose theme style applies.
    public var scope: String

    /// Creates a semantic highlight.
    public init(range: NSRange, scope: String) {
        self.range = range
        self.scope = scope
    }
}

/// A problem reported for a range of code, such as a compiler error or a
/// linter warning.
public struct CodeDiagnostic: Hashable, Sendable {
    /// How serious a diagnostic is, from least to most.
    public enum Severity: Int, Comparable, Hashable, Sendable, CaseIterable {
        /// A suggestion, such as an unused value that could be removed.
        case hint
        /// Information about the code.
        case information
        /// A likely problem that doesn't stop the code from building.
        case warning
        /// A problem that stops the code from building or running.
        case error

        /// Whether `lhs` is less serious than `rhs`.
        public static func < (lhs: Severity, rhs: Severity) -> Bool {
            lhs.rawValue < rhs.rawValue
        }
    }

    /// The UTF-16 range in the text. An empty range marks a position.
    public var range: NSRange
    /// How serious the problem is.
    public var severity: Severity
    /// The message shown to people.
    public var message: String
    /// What reported it, such as `"swiftc"`, or `nil`.
    public var source: String?

    /// Creates a diagnostic.
    public init(range: NSRange, severity: Severity, message: String, source: String? = nil) {
        self.range = range
        self.severity = severity
        self.message = message
        self.source = source
    }
}

/// Keeps ranges that describe a text in place while it's edited.
package enum CodeOverlays {
    /// Moves items with an edit, as text storages report it: `editedRange`
    /// in the new text and the change in length.
    ///
    /// Items before the edit stay, items after it move, and items the edit
    /// overlaps are dropped because they no longer describe the text. An
    /// edit right at an item's end (typing after a word) or start (typing
    /// before it) keeps the item.
    package static func adjust<Item>(
        _ items: [Item],
        range: WritableKeyPath<Item, NSRange>,
        editedRange: NSRange,
        changeInLength delta: Int
    ) -> [Item] {
        let oldEnd = NSMaxRange(editedRange) - delta
        return items.compactMap { item in
            let itemRange = item[keyPath: range]
            let end = NSMaxRange(itemRange)
            // Before the edit, or ending where typing starts.
            if end < editedRange.location || (end == editedRange.location && itemRange.length > 0) {
                return item
            }
            // After the edit; an empty item at an insertion point moves with it.
            if itemRange.location >= oldEnd {
                var moved = item
                moved[keyPath: range].location += delta
                return moved
            }
            return nil
        }
    }

    /// The items that intersect `window`, from items sorted by location.
    /// Empty items count when they sit inside the window or at its start.
    ///
    /// - Parameter maximumLength: The length of the longest item, which
    ///   bounds how far before the window an intersecting item can start.
    package static func items<Item>(
        _ items: [Item],
        range: KeyPath<Item, NSRange>,
        intersecting window: NSRange,
        maximumLength: Int
    ) -> [Item] {
        let earliest = window.location - maximumLength
        var low = 0, high = items.count
        while low < high {
            let middle = (low + high) / 2
            if items[middle][keyPath: range].location < earliest { low = middle + 1 } else { high = middle }
        }
        var found: [Item] = []
        var index = low
        while index < items.count {
            let itemRange = items[index][keyPath: range]
            if itemRange.location > NSMaxRange(window) { break }
            let intersects = itemRange.length == 0
                ? itemRange.location >= window.location && itemRange.location <= NSMaxRange(window)
                : NSMaxRange(itemRange) > window.location && itemRange.location < NSMaxRange(window)
            if intersects { found.append(items[index]) }
            index += 1
        }
        return found
    }
}
