public import Foundation

/// Keeps an editable document highlighted line by line.
///
/// An editor reports each text change with ``applyEdit(editedRange:changeInLength:in:)``,
/// using the same values as `NSTextStorage` (the edited range in the new
/// text and the change in length). The changed lines become pending.
/// ``highlightPendingLines(in:maximumLines:until:)`` then highlights pending
/// lines in document order, each one resuming from the previous line's
/// ``Continuation``. Highlighting stops cascading as soon as a line ends in
/// the same parser state as before, so typing inside a function re-highlights
/// one line, while opening a block comment re-highlights until it closes.
///
/// The value doesn't store the text. Pass the current text to every call;
/// it must be the text the edits describe.
///
/// ```swift
/// import Foundation
///
/// let text = "let a = 1\nlet b = 2\n"
/// var document = IncrementalHighlighter(language: "swift", source: text)
/// _ = document.highlightPendingLines(in: text)
///
/// // The user types "x" at offset 4.
/// let newText = "let xa = 1\nlet b = 2\n"
/// document.applyEdit(
///     editedRange: NSRange(location: 4, length: 1),
///     changeInLength: 1,
///     in: newText
/// )
/// if let changed = document.highlightPendingLines(in: newText) {
///     print("Restyle", changed) // Only the first line.
/// }
/// ```
///
/// - Important: Lines are highlighted one at a time, so a regex that needs
///   text from the next line can't see it. See ``Continuation`` for which
///   constructs this affects. Highlight a whole block in one call when exact
///   whole-text behavior matters.
public struct IncrementalHighlighter: Sendable {
    struct LineState: Sendable {
        /// UTF-16 length including the terminator.
        var length: Int
        var terminatorLength: Int
        /// Tokens relative to the line start.
        var tokens: [HighlightToken] = []
        /// Parser state at the end of the line.
        var endState: Continuation?
        /// Whether `endState` describes the text before the latest edit.
        var hasEndState = false
        var isPending = true
    }

    /// The registered language name or alias.
    public let language: String
    /// Lines longer than this, in UTF-16 code units, stay plain and pass the
    /// parser state through unchanged, so one huge line can't stall an editor.
    public let maximumLineLength: Int

    private let highlighter: Highlighter
    private var lines: [LineState] = []
    private var starts: [Int] = []
    private var firstPendingHint = 0

    /// Creates a document whose lines are all pending.
    ///
    /// - Parameters:
    ///   - highlighter: The highlighter whose grammars are used.
    ///   - language: A registered language name or alias. An unknown
    ///     language leaves every line plain.
    ///   - source: The current text.
    ///   - maximumLineLength: The longest line, in UTF-16 code units, that is
    ///     highlighted. Defaults to 20,000.
    public init(
        highlighter: Highlighter = .shared,
        language: String,
        source: String,
        maximumLineLength: Int = 20_000
    ) {
        self.highlighter = highlighter
        self.language = language
        self.maximumLineLength = maximumLineLength
        reset(source: source)
    }

    // MARK: Structure

    /// The number of lines.
    public var lineCount: Int { lines.count }

    /// The UTF-16 length of the text the document describes.
    public var utf16Length: Int {
        guard let last = lines.last, let start = starts.last else { return 0 }
        return start + last.length
    }

    /// The UTF-16 range of a line's content, without its terminator.
    public func lineRange(at index: Int) -> NSRange {
        NSRange(location: starts[index], length: lines[index].length - lines[index].terminatorLength)
    }

    /// The index of the line containing a UTF-16 offset, clamped to the
    /// document.
    ///
    /// - Complexity: O(log *n*), where *n* is the number of lines.
    public func lineIndex(containing utf16Offset: Int) -> Int {
        var low = 0
        var high = starts.count - 1
        while low < high {
            let middle = (low + high + 1) / 2
            if starts[middle] <= utf16Offset {
                low = middle
            } else {
                high = middle - 1
            }
        }
        return low
    }

    /// Whether any line still needs highlighting.
    public var hasPendingLines: Bool { firstPendingLine != nil }

    /// The first line that still needs highlighting, or `nil`.
    public var firstPendingLine: Int? {
        var index = firstPendingHint
        while index < lines.count {
            if lines[index].isPending { return index }
            index += 1
        }
        return nil
    }

    // MARK: Editing

    /// Replaces the whole text and marks every line pending.
    public mutating func reset(source: String) {
        let split = SourceLines(source)
        lines = split.map {
            LineState(length: $0.range.length + $0.terminatorLength, terminatorLength: $0.terminatorLength)
        }
        firstPendingHint = 0
        rebuildStarts(from: 0)
    }

    /// Records a text change and marks the affected lines pending.
    ///
    /// - Parameters:
    ///   - editedRange: The changed range in the new text, as
    ///     `NSTextStorage.editedRange` reports it.
    ///   - changeInLength: The new length minus the old length, as
    ///     `NSTextStorage.changeInLength` reports it.
    ///   - source: The text after the change.
    public mutating func applyEdit(editedRange: NSRange, changeInLength: Int, in source: String) {
        let units = source.utf16
        let oldLength = utf16Length
        let oldEditedLength = editedRange.length - changeInLength
        guard editedRange.location >= 0, oldEditedLength >= 0,
              editedRange.location + oldEditedLength <= oldLength,
              oldLength + changeInLength == units.count
        else {
            // The edit doesn't describe this document; start over.
            reset(source: source)
            return
        }

        var first = lineIndex(containing: editedRange.location)
        // An edit at a line start can join with the previous terminator
        // (for example "\r" followed by an inserted "\n").
        if first > 0, starts[first] == editedRange.location { first -= 1 }
        let last = lineIndex(containing: editedRange.location + oldEditedLength)

        let spanStart = starts[first]
        let oldSpanEnd = starts[last] + lines[last].length
        let newSpanEnd = oldSpanEnd + changeInLength
        // Only the final line has no terminator. A span that ends before the
        // empty final line still ends right after a terminator.
        let reachesEnd = last == lines.count - 1

        let startIndex = units.index(units.startIndex, offsetBy: spanStart)
        let endIndex = units.index(startIndex, offsetBy: newSpanEnd - spanStart)
        var replacement = SourceLines(utf16: units[startIndex..<endIndex]).map {
            LineState(length: $0.range.length + $0.terminatorLength, terminatorLength: $0.terminatorLength)
        }
        if !reachesEnd {
            // The span ends right after a terminator, so the split ends with
            // an empty piece that belongs to the next, unchanged line.
            guard let tail = replacement.last, tail.length == 0 else {
                reset(source: source)
                return
            }
            replacement.removeLast()
        }
        guard !replacement.isEmpty else {
            reset(source: source)
            return
        }
        // The next unchanged line started from the replaced span's end state.
        // Keep it on the new last line so convergence can stop the cascade.
        replacement[replacement.count - 1].endState = lines[last].endState
        replacement[replacement.count - 1].hasEndState = lines[last].hasEndState

        lines.replaceSubrange(first...last, with: replacement)
        firstPendingHint = min(firstPendingHint, first)
        rebuildStarts(from: first)
    }

    private mutating func rebuildStarts(from index: Int) {
        // Offsets before `index` are still valid; only resize the tail.
        if starts.count > lines.count {
            starts.removeLast(starts.count - lines.count)
        } else if starts.count < lines.count {
            starts.append(contentsOf: repeatElement(0, count: lines.count - starts.count))
        }
        var offset = index > 0 ? starts[index - 1] + lines[index - 1].length : 0
        var position = index
        while position < lines.count {
            starts[position] = offset
            offset += lines[position].length
            position += 1
        }
    }

    // MARK: Highlighting

    /// Highlights pending lines in document order.
    ///
    /// Each highlighted line resumes from the previous line's state. When a
    /// line ends in a different state than before, the next line becomes
    /// pending too.
    ///
    /// - Parameters:
    ///   - source: The current text, matching every edit applied so far.
    ///   - maximumLines: The most lines to highlight in this call.
    ///   - deadline: An optional time after which the call returns, checked
    ///     after each line. Use it to keep each slice of work on the main
    ///     thread short.
    /// - Returns: The UTF-16 range whose styling may have changed, or `nil`
    ///   when nothing was highlighted.
    public mutating func highlightPendingLines(
        in source: String,
        maximumLines: Int = .max,
        until deadline: ContinuousClock.Instant? = nil
    ) -> NSRange? {
        guard source.utf16.count == utf16Length else {
            reset(source: source)
            return highlightPendingLines(in: source, maximumLines: maximumLines, until: deadline)
        }
        let text = source as NSString
        var changedStart = Int.max
        var changedEnd = Int.min
        var processed = 0
        while processed < maximumLines, let index = firstPendingLine {
            firstPendingHint = index
            let previousState = index > 0 ? lines[index - 1].endState : nil
            let start = starts[index]
            let length = lines[index].length
            let newTokens: [HighlightToken]
            let newState: Continuation?
            if length > maximumLineLength {
                newTokens = []
                newState = previousState
            } else {
                let lineText = text.substring(with: NSRange(location: start, length: length))
                let result = highlighter.highlight(lineText, as: language, continuation: previousState)
                newTokens = result.tokens
                newState = result.continuation
            }
            let converged = lines[index].hasEndState && lines[index].endState == newState
            lines[index].tokens = newTokens
            lines[index].endState = newState
            lines[index].hasEndState = true
            lines[index].isPending = false
            if index + 1 < lines.count, !converged {
                lines[index + 1].isPending = true
            }
            changedStart = min(changedStart, start)
            changedEnd = max(changedEnd, start + length)
            processed += 1
            if let deadline, ContinuousClock.now >= deadline { break }
        }
        guard processed > 0 else { return nil }
        return NSRange(location: changedStart, length: changedEnd - changedStart)
    }

    // MARK: Reading

    /// The tokens of highlighted lines that intersect `range`, clipped to it.
    ///
    /// Ranges are absolute UTF-16 ranges. Pending lines contribute their
    /// tokens from before the latest edit only when they weren't replaced;
    /// lines that an edit replaced have none until they are highlighted.
    public func tokens(in range: NSRange) -> [HighlightToken] {
        guard !lines.isEmpty, range.length > 0 else { return [] }
        let end = range.location + range.length
        var output: [HighlightToken] = []
        var index = lineIndex(containing: range.location)
        while index < lines.count, starts[index] < end {
            let start = starts[index]
            for token in lines[index].tokens {
                let tokenStart = max(start + token.range.location, range.location)
                let tokenEnd = min(start + token.range.location + token.range.length, end)
                if tokenEnd > tokenStart {
                    output.append(HighlightToken(
                        range: NSRange(location: tokenStart, length: tokenEnd - tokenStart),
                        scopes: token.scopes
                    ))
                }
            }
            index += 1
        }
        return output
    }

    /// The semantic role runs of highlighted lines that intersect `range`.
    public func roleRuns(in range: NSRange) -> [(range: NSRange, role: CodeRole)] {
        CodeRole.runs(for: tokens(in: range))
    }
}
