public import Foundation

/// Keeps an editable document highlighted in blocks of lines.
///
/// An editor reports each text change with ``applyEdit(editedRange:changeInLength:in:)``,
/// using the same values as `NSTextStorage` (the edited range in the new
/// text and the change in length). The block containing the change becomes
/// pending. ``highlightPendingLines(in:maximumLines:until:)`` then highlights
/// pending blocks in document order, each one in a single engine call that
/// resumes from the previous block's ``Continuation``. Highlighting stops
/// cascading as soon as a block ends in the same parser state as before, so
/// typing inside a function re-highlights one block, while opening a block
/// comment re-highlights until it closes.
///
/// Blocks hold up to ``linesPerBlock`` lines and about 4,096 UTF-16 code
/// units. Within a block, the result is exactly what highlighting the whole
/// text produces, including regexes that look across line breaks; only at
/// block boundaries does the parser see one block at a time. A block of one
/// line is pure line-by-line highlighting.
///
/// The value doesn't store the text. Pass the current text to every call;
/// it must be the text the edits describe. The value is `Sendable`, so an
/// editor can highlight a copy away from the main actor and adopt it if the
/// text didn't change in the meantime.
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
///     print("Restyle", changed)
/// }
/// ```
///
/// - Important: At block boundaries, a regex that needs text from the next
///   block can't see it. See ``Continuation`` for which constructs this
///   affects. Highlight a whole block of code in one call when exact
///   whole-text behavior matters everywhere.
public struct IncrementalHighlighter: Sendable {
    /// A token stored compactly: a line-relative range and an interned
    /// scope stack.
    struct CompactToken: Sendable, Hashable {
        var start: Int32
        var length: Int32
        var scope: Int32
    }

    struct LineState: Sendable {
        /// UTF-16 length including the terminator.
        var length: Int
        var terminatorLength: Int
        /// Tokens relative to the line start.
        var tokens: [CompactToken] = []
        /// Parser state at the end of the line; kept for block ends.
        var endState: Continuation?
        /// Whether `endState` describes the text before the latest edit.
        var hasEndState = false
        /// Whether this line starts a block.
        var startsBlock = false
        /// For a block start: whether the block needs highlighting.
        var isPending = false
    }

    /// The registered language name or alias.
    public let language: String
    /// Lines longer than this, in UTF-16 code units, stay plain and pass the
    /// parser state through unchanged, so one huge line can't stall an editor.
    public let maximumLineLength: Int
    /// The most lines highlighted together in one engine call.
    public let linesPerBlock: Int
    /// The most UTF-16 code units in a block of several lines.
    static let maximumBlockLength = 4_096

    private let highlighter: Highlighter
    private var lines: [LineState] = []
    /// Interned scope stacks, append-only, so IDs stay valid in every copy
    /// derived from this value.
    private var scopeStacks: [[String]] = []
    private var scopeIDs: [[String]: Int32] = [:]
    /// Identifies this value's scope table; copies share it.
    package let scopeTableIdentity: UInt64 = UInt64.random(in: 1...UInt64.max)
    private var starts: [Int] = []
    private var firstPendingHint = 0

    /// Creates a document whose blocks are all pending.
    ///
    /// - Parameters:
    ///   - highlighter: The highlighter whose grammars are used.
    ///   - language: A registered language name or alias. An unknown
    ///     language leaves every line plain.
    ///   - source: The current text.
    ///   - maximumLineLength: The longest line, in UTF-16 code units, that is
    ///     highlighted. Defaults to 20,000.
    ///   - linesPerBlock: The most lines highlighted in one call. Larger
    ///     blocks are faster to highlight in full and closer to whole-text
    ///     results; smaller blocks make each edit cheaper. Defaults to 16.
    public init(
        highlighter: Highlighter = .shared,
        language: String,
        source: String,
        maximumLineLength: Int = 20_000,
        linesPerBlock: Int = 16
    ) {
        self.highlighter = highlighter
        self.language = language
        self.maximumLineLength = maximumLineLength
        self.linesPerBlock = max(1, linesPerBlock)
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

    /// The first line of the first block that still needs highlighting, or
    /// `nil`.
    public var firstPendingLine: Int? {
        var index = firstPendingHint
        while index < lines.count {
            if lines[index].startsBlock, lines[index].isPending { return index }
            index += 1
        }
        return nil
    }

    // MARK: Editing

    /// Replaces the whole text and marks every block pending.
    public mutating func reset(source: String) {
        let split = SourceLines(source)
        lines = split.map {
            LineState(length: $0.range.length + $0.terminatorLength, terminatorLength: $0.terminatorLength)
        }
        firstPendingHint = 0
        rebuildStarts(from: 0)
        formBlocks(in: 0..<lines.count)
    }

    /// Records a text change and marks the affected block pending.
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
        // A removed block start merges its block into the edited one.
        replacement[0].startsBlock = lines[first].startsBlock

        lines.replaceSubrange(first...last, with: replacement)
        rebuildStarts(from: first)

        // The block containing the edit, through the replaced lines and up
        // to the next block start, is reformed and pending.
        let blockStart = self.blockStart(containing: first)
        var blockEnd = first + replacement.count
        while blockEnd < lines.count, !lines[blockEnd].startsBlock { blockEnd += 1 }
        formBlocks(in: blockStart..<blockEnd)
        firstPendingHint = min(firstPendingHint, blockStart)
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

    /// The first line of the block containing `index`.
    private func blockStart(containing index: Int) -> Int {
        var start = index
        while start > 0, !lines[start].startsBlock { start -= 1 }
        return start
    }

    /// Splits `range` into pending blocks of at most ``linesPerBlock`` lines
    /// and ``maximumBlockLength`` code units; an over-long line is a block of
    /// its own.
    private mutating func formBlocks(in range: Range<Int>) {
        guard !range.isEmpty else { return }
        var count = 0
        var length = 0
        for index in range {
            let line = lines[index]
            let isLong = line.length > maximumLineLength
            let previousWasLong = index > range.lowerBound && lines[index - 1].length > maximumLineLength
            let starts = index == range.lowerBound
                || count >= linesPerBlock
                || (count > 0 && length + line.length > Self.maximumBlockLength)
                || isLong || previousWasLong
            if starts {
                count = 0
                length = 0
            }
            lines[index].startsBlock = starts
            lines[index].isPending = starts
            count += 1
            length += line.length
        }
    }

    // MARK: Highlighting

    /// Highlights pending blocks in document order.
    ///
    /// Each block resumes from the previous block's end state. When a block
    /// ends in a different state than before, the next block becomes pending
    /// too.
    ///
    /// - Parameters:
    ///   - source: The current text, matching every edit applied so far.
    ///   - maximumLines: Stops after highlighting this many lines; a started
    ///     block is always finished.
    ///   - deadline: An optional time after which the call returns, checked
    ///     after each block. Use it to keep each slice of work short.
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
        while processed < maximumLines, let first = firstPendingLine {
            firstPendingHint = first
            var end = first + 1
            while end < lines.count, !lines[end].startsBlock { end += 1 }
            let last = end - 1
            let previousState = first > 0 ? lines[first - 1].endState : nil
            let start = starts[first]
            let length = starts[last] + lines[last].length - start

            let newState: Continuation?
            if end - first == 1, lines[first].length > maximumLineLength {
                lines[first].tokens = []
                newState = previousState
            } else {
                let blockText = text.substring(with: NSRange(location: start, length: length))
                let result = highlighter.highlight(blockText, as: language, continuation: previousState)
                distribute(result.tokens, toLines: first..<end)
                newState = result.continuation
            }
            let converged = lines[last].hasEndState && lines[last].endState == newState
            lines[last].endState = newState
            lines[last].hasEndState = true
            lines[first].isPending = false
            if end < lines.count, !converged {
                lines[end].isPending = true
            }
            changedStart = min(changedStart, start)
            changedEnd = max(changedEnd, start + length)
            processed += end - first
            if let deadline, ContinuousClock.now >= deadline { break }
        }
        guard processed > 0 else { return nil }
        return NSRange(location: changedStart, length: changedEnd - changedStart)
    }

    /// Splits block-relative tokens into line-relative, interned tokens.
    private mutating func distribute(_ tokens: [HighlightToken], toLines range: Range<Int>) {
        let blockStart = starts[range.lowerBound]
        var tokenIndex = 0
        var lastScopes: [String] = []
        var lastID: Int32 = -1
        for index in range {
            let lineStart = starts[index] - blockStart
            let lineEnd = lineStart + lines[index].length
            var lineTokens: [CompactToken] = []
            while tokenIndex < tokens.count, NSMaxRange(tokens[tokenIndex].range) <= lineStart {
                tokenIndex += 1
            }
            var scan = tokenIndex
            while scan < tokens.count, tokens[scan].range.location < lineEnd {
                let token = tokens[scan]
                let start = max(token.range.location, lineStart)
                let end = min(NSMaxRange(token.range), lineEnd)
                if end > start {
                    // Tokens of one stack usually share an array, which
                    // makes this comparison a pointer check.
                    if lastID < 0 || token.scopes != lastScopes {
                        lastScopes = token.scopes
                        lastID = intern(token.scopes)
                    }
                    lineTokens.append(CompactToken(
                        start: Int32(start - lineStart),
                        length: Int32(end - start),
                        scope: lastID
                    ))
                }
                scan += 1
            }
            lines[index].tokens = lineTokens
        }
    }

    private mutating func intern(_ scopes: [String]) -> Int32 {
        if let id = scopeIDs[scopes] { return id }
        let id = Int32(scopeStacks.count)
        scopeStacks.append(scopes)
        scopeIDs[scopes] = id
        return id
    }

    // MARK: Reading

    /// The tokens of highlighted lines that intersect `range`, clipped to it.
    ///
    /// Ranges are absolute UTF-16 ranges. Lines of a pending block keep their
    /// tokens from before the latest edit, except lines that an edit
    /// replaced, which have none until they are highlighted.
    public func tokens(in range: NSRange) -> [HighlightToken] {
        var output: [HighlightToken] = []
        forEachRun(in: range) { runRange, scope in
            output.append(HighlightToken(range: runRange, scopes: scopeStacks[Int(scope)]))
        }
        return output
    }

    /// Reports each token run that intersects `range`, clipped to it, with
    /// its interned scope stack. Faster than ``tokens(in:)`` because it
    /// doesn't allocate tokens.
    package func forEachRun(in range: NSRange, _ body: (NSRange, Int32) -> Void) {
        guard !lines.isEmpty, range.length > 0 else { return }
        let end = range.location + range.length
        var index = lineIndex(containing: range.location)
        while index < lines.count, starts[index] < end {
            let start = starts[index]
            for token in lines[index].tokens {
                let tokenStart = max(start + Int(token.start), range.location)
                let tokenEnd = min(start + Int(token.start) + Int(token.length), end)
                if tokenEnd > tokenStart {
                    body(NSRange(location: tokenStart, length: tokenEnd - tokenStart), token.scope)
                }
            }
            index += 1
        }
    }

    /// The scope stack for an ID that ``forEachRun(in:_:)`` reported.
    package func scopes(forID id: Int32) -> [String] {
        scopeStacks[Int(id)]
    }

    /// The semantic role runs of highlighted lines that intersect `range`.
    public func roleRuns(in range: NSRange) -> [(range: NSRange, role: CodeRole)] {
        CodeRole.runs(for: tokens(in: range))
    }
}
