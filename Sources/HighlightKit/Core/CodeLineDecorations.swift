/// Per-line decorations shared by every renderer: highlighted lines and diff
/// markers.
///
/// The editor's gutter also shows ``deletions``, the places between lines
/// where lines were deleted; the other renderers have no room between lines
/// and leave them out.
///
/// Keys are 1-based line numbers in the source, like
/// ``HighlightLine/number``. A display offset such as a first line number of
/// 40 doesn't change them.
///
/// ```swift
/// var decorations = CodeLineDecorations(highlightedLines: [3, 4])
/// decorations.diffMarkers[7] = .added
/// ```
public struct CodeLineDecorations: Sendable, Hashable {
    /// How a line changed in a diff.
    public enum DiffMarker: String, Sendable, Hashable, CaseIterable {
        /// The line was added.
        case added
        /// The line was removed.
        case removed
        /// The line was changed.
        case changed
    }

    /// Lines to emphasize, by 1-based line number.
    public var highlightedLines: Set<Int>
    /// Diff markers, by 1-based line number.
    public var diffMarkers: [Int: DiffMarker]
    /// Places where lines were deleted, by the 1-based number of the line
    /// after them. One more than the line count marks lines deleted after
    /// the last line.
    ///
    /// Change bars use them: deleted lines are no longer in the text, so the
    /// gutter marks the gap where they were.
    public var deletions: Set<Int>

    /// Creates decorations.
    public init(highlightedLines: Set<Int> = [], diffMarkers: [Int: DiffMarker] = [:]) {
        self.init(highlightedLines: highlightedLines, diffMarkers: diffMarkers, deletions: [])
    }

    /// Creates decorations with deletion marks.
    ///
    /// - Parameters:
    ///   - highlightedLines: Lines to emphasize.
    ///   - diffMarkers: Diff markers, by line.
    ///   - deletions: Places where lines were deleted, by the line after them.
    public init(highlightedLines: Set<Int> = [], diffMarkers: [Int: DiffMarker] = [:], deletions: Set<Int>) {
        self.highlightedLines = highlightedLines
        self.diffMarkers = diffMarkers
        self.deletions = deletions
    }

    /// Whether there are no decorations.
    public var isEmpty: Bool { highlightedLines.isEmpty && diffMarkers.isEmpty && deletions.isEmpty }

    /// Parses a line list such as `"1,3-5"` into line numbers.
    ///
    /// Use it for fence attributes like `{1,3-5}` in Markdown code blocks.
    /// Whitespace is ignored, ranges are inclusive, and the list may be
    /// wrapped in braces.
    ///
    /// - Parameter list: Comma-separated line numbers and ranges.
    /// - Returns: The line numbers, or `nil` when the list is malformed,
    ///   contains a number below 1, a reversed range, or more than 100,000
    ///   lines in total.
    public static func lineNumbers(from list: String) -> Set<Int>? {
        var body = list.filter { !$0.isWhitespace }
        if body.hasPrefix("{") && body.hasSuffix("}") {
            body = String(body.dropFirst().dropLast())
        }
        guard !body.isEmpty else { return [] }
        var lines = Set<Int>()
        for part in body.split(separator: ",", omittingEmptySubsequences: false) {
            let bounds = part.split(separator: "-", omittingEmptySubsequences: false)
            guard (1...2).contains(bounds.count),
                  let lower = Int(bounds[0]), lower >= 1,
                  let upper = bounds.count == 2 ? Int(bounds[1]) : lower,
                  upper >= lower,
                  lines.count + (upper - lower) < 100_000
            else { return nil }
            lines.formUnion(lower...upper)
        }
        return lines
    }
}
