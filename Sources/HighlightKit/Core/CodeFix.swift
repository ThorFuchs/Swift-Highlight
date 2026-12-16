public import Foundation

/// A change that resolves a diagnostic, such as replacing a misspelled name
/// with the one that was meant: a language server's quick fix.
public struct CodeFix: Hashable, Sendable {
    /// One replacement of a UTF-16 range of the text.
    public struct Edit: Hashable, Sendable {
        /// The UTF-16 range to replace; an empty range inserts.
        public var range: NSRange
        /// The replacement text.
        public var text: String

        /// Creates an edit.
        public init(range: NSRange, text: String) {
            self.range = range
            self.text = text
        }
    }

    /// What the fix does, for a menu, such as "Change to `box`".
    public var title: String
    /// Whether this is the fix most likely meant. Editors apply it directly
    /// where a single fix is wanted.
    public var isPreferred: Bool
    /// The replacements, which must not overlap, in any order.
    public var edits: [Edit]

    /// Creates a fix.
    public init(title: String, isPreferred: Bool = false, edits: [Edit]) {
        self.title = title
        self.isPreferred = isPreferred
        self.edits = edits
    }

    /// The edits from the last to the first, the order that keeps the
    /// ranges of the remaining edits valid while they're applied.
    public var orderedEdits: [Edit] {
        edits.sorted { $0.range.location > $1.range.location }
    }

    /// Whether every edit lies within a text of `length` UTF-16 units and no
    /// two edits overlap.
    public func isValid(forLength length: Int) -> Bool {
        let sorted = edits.sorted { $0.range.location < $1.range.location }
        var end = 0
        for edit in sorted {
            guard edit.range.location >= end, NSMaxRange(edit.range) <= length else { return false }
            end = NSMaxRange(edit.range)
        }
        return true
    }

    /// The fix as a single replacement of `text`, from the start of its first
    /// edit to the end of its last, for editors that apply one replacement
    /// per undoable change. `nil` when the edits don't fit the text or there
    /// are none.
    public func combinedEdit(in text: String) -> Edit? {
        let string = text as NSString
        guard !edits.isEmpty, isValid(forLength: string.length) else { return nil }
        let sorted = edits.sorted { $0.range.location < $1.range.location }
        let start = sorted[0].range.location
        var end = start
        var replacement = ""
        for edit in sorted {
            replacement += string.substring(with: NSRange(location: end, length: edit.range.location - end))
            replacement += edit.text
            end = NSMaxRange(edit.range)
        }
        return Edit(range: NSRange(location: start, length: end - start), text: replacement)
    }

    /// `text` with the fix applied, or `nil` when the edits don't fit it.
    public func applied(to text: String) -> String? {
        let string = NSMutableString(string: text)
        guard isValid(forLength: string.length) else { return nil }
        for edit in orderedEdits {
            string.replaceCharacters(in: edit.range, with: edit.text)
        }
        return string as String
    }
}
