package import Foundation

/// Commands on whole lines (moving, duplicating, deleting, joining and
/// sorting them), the indentation Tab inserts, and selecting further
/// occurrences of the selected text and typing into all of them.
extension CodeLineEditing {
    /// A direction to move lines in.
    package enum Direction: Sendable {
        case up, down
    }

    // MARK: Moving, duplicating and deleting lines

    /// The edit that swaps the selected lines with the line above or below
    /// them, keeping them selected, or `nil` at the start or end of the text.
    package static func moveLines(_ direction: Direction, in text: NSString, selection: NSRange) -> CodeBrackets.Edit? {
        let block = lineBlock(in: text, selection: selection)
        let blockText = text.substring(with: block)
        switch direction {
        case .up:
            guard block.location > 0 else { return nil }
            let above = text.lineRange(for: NSRange(location: block.location - 1, length: 0))
            let aboveText = text.substring(with: NSRange(location: above.location, length: above.length - 1))
            let shift = above.length
            return CodeBrackets.Edit(
                range: NSRange(location: above.location, length: NSMaxRange(block) - above.location),
                replacement: blockText + "\n" + aboveText,
                selection: NSRange(location: selection.location - shift, length: selection.length)
            )
        case .down:
            let end = NSMaxRange(block)
            guard end < text.length else { return nil }
            let below = text.lineRange(for: NSRange(location: end + 1, length: 0))
            var belowEnd = NSMaxRange(below)
            if belowEnd > end + 1, text.character(at: belowEnd - 1) == 0x0A { belowEnd -= 1 }
            let belowText = text.substring(with: NSRange(location: end + 1, length: belowEnd - end - 1))
            let shift = belowText.utf16.count + 1
            return CodeBrackets.Edit(
                range: NSRange(location: block.location, length: belowEnd - block.location),
                replacement: belowText + "\n" + blockText,
                selection: NSRange(location: selection.location + shift, length: selection.length)
            )
        }
    }

    /// The edit that inserts a copy of the selected lines below them and
    /// moves the selection onto the copy.
    package static func duplicateLines(in text: NSString, selection: NSRange) -> CodeBrackets.Edit {
        let block = lineBlock(in: text, selection: selection)
        let blockText = text.substring(with: block)
        let shift = blockText.utf16.count + 1
        return CodeBrackets.Edit(
            range: NSRange(location: NSMaxRange(block), length: 0),
            replacement: "\n" + blockText,
            selection: NSRange(location: selection.location + shift, length: selection.length)
        )
    }

    /// The edit that deletes the selected lines with their line break and
    /// puts the insertion point at the start of the line that takes their
    /// place.
    package static func deleteLines(in text: NSString, selection: NSRange) -> CodeBrackets.Edit {
        let block = lineBlock(in: text, selection: selection)
        var range = block
        if NSMaxRange(block) < text.length {
            range.length += 1
        } else if block.location > 0 {
            range.location -= 1
            range.length += 1
        }
        let remaining = text.replacingCharacters(in: range, with: "") as NSString
        let caret = min(range.location, remaining.length)
        let line = remaining.lineRange(for: NSRange(location: caret, length: 0))
        return CodeBrackets.Edit(range: range, replacement: "", selection: NSRange(location: line.location, length: 0))
    }

    // MARK: Joining and sorting lines

    /// The edit that joins the selected lines, or the current line and the
    /// next one, into one line, or `nil` on the last line.
    ///
    /// Each joined line loses its indentation and the line before it its
    /// trailing spaces; a single space separates them unless either side is
    /// empty. The insertion point goes to the last join, or the joined text
    /// is selected when there was a selection.
    package static func joinLines(in text: NSString, selection: NSRange) -> CodeBrackets.Edit? {
        var block = lineBlock(in: text, selection: selection)
        if !text.substring(with: block).contains("\n") {
            guard NSMaxRange(block) < text.length else { return nil }
            let next = text.lineRange(for: NSRange(location: NSMaxRange(block) + 1, length: 0))
            var nextEnd = NSMaxRange(next)
            if nextEnd > next.location, text.character(at: nextEnd - 1) == 0x0A { nextEnd -= 1 }
            block = NSRange(location: block.location, length: max(nextEnd, NSMaxRange(block) + 1) - block.location)
        }
        let lines = lines(of: text.substring(with: block))
        var joined = String(lines[0])
        var lastJoin = 0
        for line in lines.dropFirst() {
            while joined.last == " " || joined.last == "\t" { joined.removeLast() }
            let rest = line.dropFirst(leadingWhitespace(line).count)
            lastJoin = joined.utf16.count
            if !joined.isEmpty && !rest.isEmpty {
                joined += " "
            }
            joined += rest
        }
        let selected = selection.length > 0
            ? NSRange(location: block.location, length: joined.utf16.count)
            : NSRange(location: block.location + lastJoin, length: 0)
        return CodeBrackets.Edit(range: block, replacement: joined, selection: selected)
    }

    /// The edit that sorts the selected lines, comparing numbers by value and
    /// ignoring case, and selects them; `nil` when fewer than two lines are
    /// selected or they're sorted already.
    package static func sortLines(in text: NSString, selection: NSRange, descending: Bool = false) -> CodeBrackets.Edit? {
        let block = lineBlock(in: text, selection: selection)
        let original = text.substring(with: block)
        let lines = lines(of: original).map(String.init)
        guard lines.count > 1 else { return nil }
        let sorted = lines.enumerated().sorted { a, b in
            let order = a.element.compare(b.element, options: [.numeric, .caseInsensitive])
            if order == .orderedSame { return a.offset < b.offset }
            return descending ? order == .orderedDescending : order == .orderedAscending
        }.map(\.element)
        guard sorted != lines else { return nil }
        let replacement = sorted.joined(separator: "\n")
        return CodeBrackets.Edit(range: block, replacement: replacement, selection: NSRange(location: block.location, length: replacement.utf16.count))
    }

    // MARK: Tab

    /// What Tab inserts at `location` with an indentation `unit`: a tab, or
    /// spaces up to the next multiple of the unit's width, counting a tab
    /// before the location as `tabWidth` columns.
    package static func tabInsertion(in text: NSString, at location: Int, unit: String, tabWidth: Int = 4) -> String {
        guard unit != "\t" else { return "\t" }
        let width = max(unit.count, 1)
        let line = text.lineRange(for: NSRange(location: min(location, text.length), length: 0))
        var column = 0
        var offset = line.location
        while offset < location {
            column = text.character(at: offset) == 0x09 ? (column / tabWidth + 1) * tabWidth : column + 1
            offset += 1
        }
        return String(repeating: " ", count: width - column % width)
    }

    // MARK: Occurrences

    /// The word at `location`: letters, digits and underscores around it, or
    /// `nil` when there are none.
    package static func wordRange(at location: Int, in text: NSString) -> NSRange? {
        func isWord(_ offset: Int) -> Bool {
            guard offset >= 0, offset < text.length else { return false }
            let unit = text.character(at: offset)
            if unit == 0x5F { return true }
            guard let scalar = Unicode.Scalar(unit) else { return true }
            return scalar.properties.isAlphabetic || scalar.properties.numericType != nil
        }
        var start = min(max(location, 0), text.length)
        var end = start
        while isWord(start - 1) { start -= 1 }
        while isWord(end) { end += 1 }
        return start < end ? NSRange(location: start, length: end - start) : nil
    }

    /// The next occurrence of the selected text after the last selection,
    /// wrapping around, that isn't selected yet, or `nil` when there is
    /// none. An empty selection selects the word at the insertion point
    /// instead.
    ///
    /// Matching is case sensitive. When the selected text is a whole word,
    /// only whole words match, so selecting `item` skips `items`.
    package static func nextOccurrence(in text: NSString, selections: [NSRange]) -> NSRange? {
        guard let first = selections.first, let last = selections.last else { return nil }
        if first.length == 0 { return wordRange(at: first.location, in: text) }
        let needle = text.substring(with: first)
        let wholeWord = wordRange(at: first.location, in: text) == first
        func isNew(_ range: NSRange) -> Bool {
            !selections.contains { NSIntersectionRange($0, range).length > 0 || $0 == range }
        }
        func matches(_ range: NSRange) -> Bool {
            guard isNew(range) else { return false }
            guard wholeWord else { return true }
            return wordRange(at: range.location, in: text) == range
        }
        var searchStart = NSMaxRange(last)
        var wrapped = false
        while true {
            let scope = wrapped
                ? NSRange(location: searchStart, length: max(0, NSMaxRange(last) - searchStart))
                : NSRange(location: searchStart, length: text.length - searchStart)
            let found = text.range(of: needle, options: [.literal], range: scope)
            if found.location == NSNotFound {
                if wrapped { return nil }
                wrapped = true
                searchStart = 0
                continue
            }
            if matches(found) { return found }
            searchStart = found.location + 1
        }
    }

    /// Every occurrence of the selected text, as ``nextOccurrence(in:selections:)``
    /// matches it, in text order; empty when nothing is selected.
    package static func allOccurrences(in text: NSString, of selection: NSRange) -> [NSRange] {
        guard selection.length > 0 else { return [] }
        let needle = text.substring(with: selection)
        let wholeWord = wordRange(at: selection.location, in: text) == selection
        var result: [NSRange] = []
        var start = 0
        while start < text.length {
            let found = text.range(of: needle, options: [.literal], range: NSRange(location: start, length: text.length - start))
            guard found.location != NSNotFound else { break }
            if !wholeWord || wordRange(at: found.location, in: text) == found {
                result.append(found)
                start = NSMaxRange(found)
            } else {
                start = found.location + 1
            }
        }
        return result
    }

    // MARK: Typing into several selections

    /// One edit that changes several places at once, and the selections
    /// that follow it: a text view applies ``range`` and ``replacement`` as
    /// a single undoable change, then selects ``selections``.
    package struct MultiEdit: Equatable, Sendable {
        package var range: NSRange
        package var replacement: String
        package var selections: [NSRange]

        package init(range: NSRange, replacement: String, selections: [NSRange]) {
            self.range = range
            self.replacement = replacement
            self.selections = selections
        }
    }

    /// The edit that replaces every selection with `string`, leaving an
    /// insertion point after each, as typing or pasting into several
    /// selections does.
    package static func replace(_ selections: [NSRange], in text: NSString, with string: String) -> MultiEdit? {
        let ranges = normalized(selections, in: text)
        return combine(ranges.map { ($0, string) }, in: text)
    }

    /// The edit that deletes every selection, or the character before each
    /// insertion point, as Delete does with several selections; `nil` when
    /// there's nothing to delete.
    package static func deleteBackward(_ selections: [NSRange], in text: NSString) -> MultiEdit? {
        let ranges = normalized(selections, in: text).compactMap { range -> NSRange? in
            if range.length > 0 { return range }
            guard range.location > 0 else { return nil }
            return text.rangeOfComposedCharacterSequence(at: range.location - 1)
        }
        return combine(normalized(ranges, in: text).map { ($0, "") }, in: text)
    }

    /// Sorted, clamped ranges without overlaps.
    private static func normalized(_ ranges: [NSRange], in text: NSString) -> [NSRange] {
        var result: [NSRange] = []
        for range in ranges.sorted(by: { $0.location < $1.location }) {
            let location = min(max(range.location, 0), text.length)
            let clamped = NSRange(location: location, length: min(range.length, text.length - location))
            if let last = result.last, clamped.location < NSMaxRange(last) {
                result[result.count - 1] = NSUnionRange(last, clamped)
            } else {
                result.append(clamped)
            }
        }
        return result
    }

    private static func combine(_ replacements: [(NSRange, String)], in text: NSString) -> MultiEdit? {
        guard let first = replacements.first?.0, let last = replacements.last?.0 else { return nil }
        let range = NSRange(location: first.location, length: NSMaxRange(last) - first.location)
        var replacement = ""
        var selections: [NSRange] = []
        var cursor = first.location
        var delta = 0
        for (part, string) in replacements {
            let gap = text.substring(with: NSRange(location: cursor, length: part.location - cursor))
            replacement += gap
            replacement += string
            let inserted = string.utf16.count
            selections.append(NSRange(location: part.location + delta + inserted, length: 0))
            delta += inserted - part.length
            cursor = NSMaxRange(part)
        }
        return MultiEdit(range: range, replacement: replacement, selections: selections)
    }
}
