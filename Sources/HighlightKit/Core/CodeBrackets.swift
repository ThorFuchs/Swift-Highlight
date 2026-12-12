package import Foundation

/// Bracket matching and the typing rules of code editors: closing brackets
/// and quotes, wrapping a selection, typing over a closing character,
/// deleting an empty pair, and indenting between braces.
///
/// The rules work on UTF-16 offsets, like text views, and are platform
/// neutral so they can be tested anywhere. ``Exclusions`` keeps brackets and
/// quotes in strings and comments out of matching and auto-closing.
package enum CodeBrackets {
    /// An edit for a text view: replace ``range`` with ``replacement``, then
    /// select ``selection``.
    package struct Edit: Equatable, Sendable {
        package var range: NSRange
        package var replacement: String
        package var selection: NSRange

        package init(range: NSRange, replacement: String, selection: NSRange) {
            self.range = range
            self.replacement = replacement
            self.selection = selection
        }
    }

    /// A bracket and its partner.
    package struct Match: Equatable, Sendable {
        /// The opening bracket.
        package var opening: NSRange
        /// The closing bracket.
        package var closing: NSRange

        package init(opening: NSRange, closing: NSRange) {
            self.opening = opening
            self.closing = closing
        }
    }

    /// Text ranges whose brackets and quotes are literal: strings, comments
    /// and regular expressions, but not interpolations inside strings.
    package struct Exclusions: Sendable {
        private var ranges: [NSRange]

        /// No exclusions, as for plain text.
        package static let none = Exclusions(ranges: [])

        /// Exclusions from sorted, non-overlapping ranges.
        package init(ranges: [NSRange]) {
            self.ranges = ranges
        }

        /// The strings and comments that a highlighted document reports in
        /// `range`.
        package init(document: IncrementalHighlighter, in range: NSRange) {
            var ranges: [NSRange] = []
            var cache: [Int32: Bool] = [:]
            document.forEachRun(in: range) { run, scope in
                let excluded: Bool
                if let known = cache[scope] {
                    excluded = known
                } else {
                    excluded = Self.isLiteral(document.scopes(forID: scope))
                    cache[scope] = excluded
                }
                guard excluded else { return }
                if let last = ranges.last, NSMaxRange(last) == run.location {
                    ranges[ranges.count - 1].length += run.length
                } else {
                    ranges.append(run)
                }
            }
            self.ranges = ranges
        }

        /// Whether the character at `offset` is inside a string or comment.
        package func contains(_ offset: Int) -> Bool {
            var low = 0, high = ranges.count
            while low < high {
                let middle = (low + high) / 2
                let range = ranges[middle]
                if offset < range.location {
                    high = middle
                } else if offset >= NSMaxRange(range) {
                    low = middle + 1
                } else {
                    return true
                }
            }
            return false
        }

        /// Whether a position between two characters is inside a string or
        /// comment: both neighbors are. At a string's closing quote it isn't.
        package func isInside(at position: Int) -> Bool {
            position > 0 && contains(position - 1) && contains(position)
        }

        /// Whether a scope stack, outermost first, marks literal text. The
        /// innermost string, comment or regular expression decides, unless an
        /// interpolation (`subst`) is nested inside it.
        static func isLiteral(_ scopes: [String]) -> Bool {
            for scope in scopes.reversed() {
                if scope == "subst" { return false }
                if scope.hasPrefix("string") || scope.hasPrefix("comment")
                    || scope.hasPrefix("regexp") || scope == "doctag" {
                    return true
                }
            }
            return false
        }
    }

    // MARK: Characters

    private static let openers: [unichar: unichar] = [0x28: 0x29, 0x5B: 0x5D, 0x7B: 0x7D] // ( [ {
    private static let closers: [unichar: unichar] = [0x29: 0x28, 0x5D: 0x5B, 0x7D: 0x7B]
    private static let quotes: Set<unichar> = [0x22, 0x27, 0x60] // " ' `
    /// Characters before which an opening bracket or quote gets its
    /// partner, as in VS Code: whitespace and closing punctuation.
    private static let closeBefore: Set<unichar> = [
        0x20, 0x09, 0x0A, 0x0D, 0x29, 0x5D, 0x7D, 0x3B, 0x3A, 0x2C, 0x2E, 0x3D, 0x3E,
    ] // space tab LF CR ) ] } ; : , . = >

    private static func character(_ text: NSString, _ offset: Int) -> unichar? {
        offset >= 0 && offset < text.length ? text.character(at: offset) : nil
    }

    private static func isWordCharacter(_ unit: unichar) -> Bool {
        guard let scalar = Unicode.Scalar(unit) else { return true } // surrogate: part of a letter or emoji
        return scalar == "_" || scalar.properties.isAlphabetic || scalar.properties.numericType != nil
    }

    // MARK: Matching

    /// The bracket next to an insertion point and its partner.
    ///
    /// A closing bracket before `caret` wins, then an opening bracket after
    /// it, then the other two. Brackets in strings and comments are skipped,
    /// and the search stops after `limit` UTF-16 units.
    ///
    /// - Returns: The pair, or `nil` when no bracket touches `caret` or its
    ///   partner isn't found.
    package static func match(
        in text: NSString,
        at caret: Int,
        exclusions: Exclusions = .none,
        limit: Int = 50_000
    ) -> Match? {
        let candidates = [caret - 1, caret, caret - 1, caret]
        for (attempt, offset) in candidates.enumerated() {
            guard let unit = character(text, offset), !exclusions.contains(offset) else { continue }
            // Attempts 0 and 3 look for closers, 1 and 2 for openers.
            let wantsCloser = attempt == 0 || attempt == 3
            if wantsCloser, let opener = closers[unit] {
                if let partner = scan(text, from: offset, step: -1, own: unit, partner: opener, exclusions: exclusions, limit: limit) {
                    return Match(opening: NSRange(location: partner, length: 1), closing: NSRange(location: offset, length: 1))
                }
            } else if !wantsCloser, let closer = openers[unit] {
                if let partner = scan(text, from: offset, step: 1, own: unit, partner: closer, exclusions: exclusions, limit: limit) {
                    return Match(opening: NSRange(location: offset, length: 1), closing: NSRange(location: partner, length: 1))
                }
            }
        }
        return nil
    }

    private static func scan(
        _ text: NSString,
        from start: Int,
        step: Int,
        own: unichar,
        partner: unichar,
        exclusions: Exclusions,
        limit: Int
    ) -> Int? {
        var depth = 0
        var offset = start + step
        let end = step > 0 ? min(text.length, start + 1 + limit) : max(-1, start - 1 - limit)
        while offset != end {
            let unit = text.character(at: offset)
            if unit == own || unit == partner, !exclusions.contains(offset) {
                if unit == own {
                    depth += 1
                } else if depth == 0 {
                    return offset
                } else {
                    depth -= 1
                }
            }
            offset += step
        }
        return nil
    }

    // MARK: Typing

    /// The edit for typing `typed` over `selection`, or `nil` to insert it
    /// as typed.
    ///
    /// - An opening bracket or quote wraps a selection.
    /// - Without a selection, it gets its partner when whitespace, closing
    ///   punctuation or the end follows. Quotes also need a non-word
    ///   character before them, so apostrophes stay single.
    /// - A closing bracket or quote types over the same character after the
    ///   insertion point.
    /// - Nothing happens inside strings and comments, except typing over a
    ///   string's closing quote.
    package static func typing(
        _ typed: String,
        in text: NSString,
        selection: NSRange,
        exclusions: Exclusions = .none
    ) -> Edit? {
        let units = Array(typed.utf16)
        guard units.count == 1, let unit = units.first else { return nil }
        let isQuote = quotes.contains(unit)
        guard openers[unit] != nil || closers[unit] != nil || isQuote else { return nil }
        let caret = selection.location

        if selection.length > 0 {
            guard let close = openers[unit] ?? (isQuote ? unit : nil),
                  !exclusions.isInside(at: caret) else { return nil }
            let selected = text.substring(with: selection)
            let replacement = String(utf16CodeUnits: [unit], count: 1) + selected
                + String(utf16CodeUnits: [close], count: 1)
            return Edit(
                range: selection,
                replacement: replacement,
                selection: NSRange(location: caret + 1, length: selection.length)
            )
        }

        let next = character(text, caret)
        // Type over a closing character.
        if next == unit, closers[unit] != nil || isQuote {
            let overtypes = isQuote ? exclusions.contains(caret) || !exclusions.isInside(at: caret) : !exclusions.isInside(at: caret)
            if overtypes {
                return Edit(range: NSRange(location: caret, length: 0), replacement: "", selection: NSRange(location: caret + 1, length: 0))
            }
        }

        guard !exclusions.isInside(at: caret), let close = openers[unit] ?? (isQuote ? unit : nil) else { return nil }
        if let next, !closeBefore.contains(next) { return nil }
        if isQuote, let previous = character(text, caret - 1),
           isWordCharacter(previous) || previous == unit || previous == 0x5C { // backslash
            return nil
        }
        return Edit(
            range: NSRange(location: caret, length: 0),
            replacement: String(utf16CodeUnits: [unit, close], count: 2),
            selection: NSRange(location: caret + 1, length: 0)
        )
    }

    /// The edit for deleting backward, or `nil` for the normal deletion:
    /// between an empty pair such as `(|)` or `"|"`, both characters go.
    package static func deletingBackward(
        in text: NSString,
        selection: NSRange,
        exclusions: Exclusions = .none
    ) -> Edit? {
        let caret = selection.location
        guard selection.length == 0,
              let previous = character(text, caret - 1),
              let next = character(text, caret) else { return nil }
        if let close = openers[previous], close == next, !exclusions.contains(caret - 1) {
            return Edit(range: NSRange(location: caret - 1, length: 2), replacement: "", selection: NSRange(location: caret - 1, length: 0))
        }
        if quotes.contains(previous), previous == next, !exclusions.isInside(at: caret - 1) {
            return Edit(range: NSRange(location: caret - 1, length: 2), replacement: "", selection: NSRange(location: caret - 1, length: 0))
        }
        return nil
    }

    /// The edit for a line break with automatic indentation.
    ///
    /// The new line keeps the current line's indentation, one level deeper
    /// after an opening bracket. Between a pair such as `{|}`, the closing
    /// bracket moves to its own line and the insertion point goes on an
    /// indented line between.
    ///
    /// - Parameter unit: One level of indentation; ``indentationUnit(for:)``
    ///   picks one from the current line.
    package static func newline(
        in text: NSString,
        selection: NSRange,
        indentation: String,
        unit: String,
        exclusions: Exclusions = .none
    ) -> Edit {
        let caret = selection.location
        let end = NSMaxRange(selection)
        var before = caret - 1
        while let previous = character(text, before), previous == 0x20 || previous == 0x09 {
            before -= 1
        }
        let opener = character(text, before).flatMap { openers[$0] != nil && !exclusions.contains(before) ? $0 : nil }
        guard let opener else {
            let replacement = "\n" + indentation
            return Edit(range: selection, replacement: replacement, selection: NSRange(location: caret + replacement.utf16.count, length: 0))
        }
        let inner = "\n" + indentation + unit
        if character(text, end) == openers[opener] {
            return Edit(
                range: selection,
                replacement: inner + "\n" + indentation,
                selection: NSRange(location: caret + inner.utf16.count, length: 0)
            )
        }
        return Edit(range: selection, replacement: inner, selection: NSRange(location: caret + inner.utf16.count, length: 0))
    }

    /// One level of indentation, matching a line's: a tab when it's indented
    /// with tabs, four spaces otherwise.
    package static func indentationUnit(for indentation: String) -> String {
        indentation.hasPrefix("\t") ? "\t" : "    "
    }

    /// The leading whitespace of the line containing `location`, up to
    /// `location`.
    package static func indentation(in text: NSString, at location: Int) -> String {
        let clamped = min(max(location, 0), text.length)
        let lineStart = text.lineRange(for: NSRange(location: clamped, length: 0)).location
        var end = lineStart
        while end < clamped, end < text.length {
            let unit = text.character(at: end)
            guard unit == 0x20 || unit == 0x09 else { break }
            end += 1
        }
        return text.substring(with: NSRange(location: lineStart, length: end - lineStart))
    }
}
