public import Foundation

/// The lines of a source string, with UTF-16 ranges.
///
/// Lines end at the same terminators as `NSString.lineRange(for:)`: line feed,
/// carriage return, CR LF, next line (U+0085), line separator (U+2028) and
/// paragraph separator (U+2029). A string that ends with a terminator has a
/// final empty line, as editors show it, and an empty string has one empty
/// line.
///
/// ```swift
/// let lines = SourceLines("let a = 1\nlet b = 2\n")
/// print(lines.count)                  // 3
/// print(lines[1].range)               // {10, 9}
/// print(lines.index(containing: 12))  // 1
/// ```
public struct SourceLines: Sendable, Hashable, RandomAccessCollection {
    /// One line of a source string.
    public struct Line: Sendable, Hashable {
        /// UTF-16 range of the line's content, without its terminator.
        public let range: NSRange
        /// UTF-16 length of the terminator: 0 for the last line, 2 for CR LF,
        /// and 1 otherwise.
        public let terminatorLength: Int

        /// UTF-16 range of the line's content and its terminator.
        public var rangeIncludingTerminator: NSRange {
            NSRange(location: range.location, length: range.length + terminatorLength)
        }

        /// Creates a line from its content range and terminator length.
        public init(range: NSRange, terminatorLength: Int) {
            self.range = range
            self.terminatorLength = terminatorLength
        }
    }

    private let lines: [Line]

    /// The UTF-16 length of the source.
    public let utf16Length: Int

    /// Splits `source` into lines.
    public init(_ source: String) {
        self.init(utf16: source.utf16)
    }

    init<S: Sequence>(utf16 units: S) where S.Element == UInt16 {
        var lines: [Line] = []
        var lineStart = 0
        var offset = 0
        var pendingCarriageReturn = false
        for unit in units {
            if pendingCarriageReturn {
                pendingCarriageReturn = false
                if unit == 0x0A {
                    lines.append(Line(
                        range: NSRange(location: lineStart, length: offset - 1 - lineStart),
                        terminatorLength: 2
                    ))
                    offset += 1
                    lineStart = offset
                    continue
                }
                lines.append(Line(
                    range: NSRange(location: lineStart, length: offset - 1 - lineStart),
                    terminatorLength: 1
                ))
                lineStart = offset
            }
            switch unit {
            case 0x0D:
                pendingCarriageReturn = true
            case 0x0A, 0x0085, 0x2028, 0x2029:
                lines.append(Line(
                    range: NSRange(location: lineStart, length: offset - lineStart),
                    terminatorLength: 1
                ))
                lineStart = offset + 1
            default:
                break
            }
            offset += 1
        }
        if pendingCarriageReturn {
            lines.append(Line(
                range: NSRange(location: lineStart, length: offset - 1 - lineStart),
                terminatorLength: 1
            ))
            lineStart = offset
        }
        lines.append(Line(
            range: NSRange(location: lineStart, length: offset - lineStart),
            terminatorLength: 0
        ))
        self.lines = lines
        self.utf16Length = offset
    }

    /// The index of the first line, always 0.
    public var startIndex: Int { 0 }
    /// One past the index of the last line.
    public var endIndex: Int { lines.count }
    /// The line at a 0-based index.
    public subscript(position: Int) -> Line { lines[position] }

    /// The index of the line that contains a UTF-16 offset.
    ///
    /// An offset inside a terminator belongs to the line it ends. Offsets
    /// before the start clamp to the first line, and offsets at or past the
    /// end clamp to the last line.
    ///
    /// - Complexity: O(log *n*), where *n* is the number of lines.
    public func index(containing utf16Offset: Int) -> Int {
        var low = 0
        var high = lines.count - 1
        while low < high {
            let middle = (low + high + 1) / 2
            if lines[middle].range.location <= utf16Offset {
                low = middle
            } else {
                high = middle - 1
            }
        }
        return low
    }
}

/// One line of a highlighted source, with the tokens that fall on it.
public struct HighlightLine: Sendable, Hashable {
    /// The 1-based line number.
    public let number: Int
    /// UTF-16 range of the line's content in the source, without its
    /// terminator.
    public let range: NSRange
    /// UTF-16 length of the line's terminator; 0 for the last line.
    public let terminatorLength: Int
    /// The tokens on this line, clipped to ``range``.
    ///
    /// A token that spans several lines, such as a block comment, appears on
    /// each line it covers with the same scopes. Ranges stay absolute UTF-16
    /// ranges into the source.
    public let tokens: [HighlightToken]

    /// Creates a line.
    public init(number: Int, range: NSRange, terminatorLength: Int, tokens: [HighlightToken]) {
        self.number = number
        self.range = range
        self.terminatorLength = terminatorLength
        self.tokens = tokens
    }

    /// The line's tokens reduced to semantic role runs, like
    /// ``HighlightResult/roleRuns()``.
    public func roleRuns() -> [(range: NSRange, role: CodeRole)] {
        CodeRole.runs(for: tokens)
    }
}

extension HighlightResult {
    /// Splits the result into lines, with each token clipped to the lines it
    /// covers.
    ///
    /// Use this for line numbers, highlighted lines, diff gutters and
    /// per-line HTML. Line terminators follow ``SourceLines``.
    ///
    /// - Parameter source: The exact string that was highlighted.
    /// - Returns: One entry per line, in order.
    /// - Throws: ``TokenValidationError`` when `source` isn't the highlighted
    ///   string or a token range is invalid.
    public func lines(of source: String) throws -> [HighlightLine] {
        try validateSource(source)
        return Self.split(tokens: tokens, into: SourceLines(source))
    }

    static func split(tokens: [HighlightToken], into lines: SourceLines) -> [HighlightLine] {
        var output: [HighlightLine] = []
        output.reserveCapacity(lines.count)
        var tokenIndex = 0
        for (index, line) in lines.enumerated() {
            let lineStart = line.range.location
            let lineEnd = lineStart + line.range.length
            var lineTokens: [HighlightToken] = []
            // Skip tokens that end before this line.
            while tokenIndex < tokens.count,
                  NSMaxRange(tokens[tokenIndex].range) <= lineStart {
                tokenIndex += 1
            }
            var scan = tokenIndex
            while scan < tokens.count, tokens[scan].range.location < lineEnd {
                let token = tokens[scan]
                let start = max(token.range.location, lineStart)
                let end = min(NSMaxRange(token.range), lineEnd)
                if end > start {
                    lineTokens.append(HighlightToken(
                        range: NSRange(location: start, length: end - start),
                        scopes: token.scopes
                    ))
                }
                scan += 1
            }
            output.append(HighlightLine(
                number: index + 1,
                range: line.range,
                terminatorLength: line.terminatorLength,
                tokens: lineTokens
            ))
        }
        return output
    }
}
