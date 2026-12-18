public import Foundation

/// How a document indents its lines: with tabs or with a number of spaces.
///
/// Editors use it for Tab, Shift Right and Shift Left and for the
/// indentation of new lines. ``automatic`` follows the document's own lines,
/// as ``detect(in:)`` reads them.
public enum CodeIndentation: Hashable, Sendable {
    /// The indentation of the lines around the insertion point: tabs when
    /// they're indented with tabs, otherwise their smallest indentation, and
    /// four spaces when nothing is indented.
    case automatic
    /// One tab per level.
    case tabs
    /// The given number of spaces per level, from 1 to 8.
    case spaces(Int)

    /// The indentation of a whole text: ``tabs`` when more of its indented
    /// lines start with a tab than with spaces, otherwise ``spaces(_:)``
    /// with the smallest indentation (at most 8), and `nil` when no line is
    /// indented.
    ///
    /// Only lines with content count, and a single space is taken for a
    /// typo or alignment, as in the editor's automatic indentation.
    public static func detect(in text: String) -> CodeIndentation? {
        var tabLines = 0
        var spaceLines = 0
        var smallest = Int.max
        for line in text.split(separator: "\n", omittingEmptySubsequences: true) {
            if line.first == "\t" {
                if line.contains(where: { $0 != "\t" && $0 != " " && $0 != "\r" }) { tabLines += 1 }
                continue
            }
            let spaces = line.prefix { $0 == " " }.count
            guard spaces >= 2, spaces < line.count,
                  line.dropFirst(spaces).first.map({ $0 != "\t" && $0 != "\r" }) == true else { continue }
            spaceLines += 1
            smallest = min(smallest, spaces)
        }
        if tabLines == 0 && spaceLines == 0 { return nil }
        return tabLines > spaceLines ? .tabs : .spaces(min(smallest, 8))
    }

    /// One level of this indentation as text, with ``automatic`` resolved
    /// from the lines of `text` around `location`.
    public func unit(in text: String, near location: Int) -> String {
        resolvedUnit(in: text as NSString, near: location)
    }

    package func resolvedUnit(in text: NSString, near location: Int) -> String {
        switch self {
        case .automatic:
            return CodeLineEditing.indentationUnit(in: text, near: location)
        case .tabs:
            return "\t"
        case .spaces(let count):
            return String(repeating: " ", count: min(max(count, 1), 8))
        }
    }
}
