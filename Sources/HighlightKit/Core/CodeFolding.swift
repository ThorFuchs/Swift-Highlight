package import Foundation

/// Indentation-based code folding: which lines can fold, and keeping folded
/// ranges in place as the text changes.
///
/// A line opens a fold region when the next non-blank line is indented
/// deeper. The region covers the following lines up to the last one indented
/// deeper than the header, so a closing `}` at the header's indentation
/// stays visible. This works for every language without a parser, like the
/// indentation folding of VS Code and Sublime Text.
package enum CodeFolding {
    /// Lines that can fold under a header line. Line indexes are 0-based.
    package struct Region: Equatable, Sendable {
        /// The line that stays visible.
        package var header: Int
        /// The last line hidden when folded; hidden lines start at
        /// `header + 1`.
        package var lastLine: Int

        package init(header: Int, lastLine: Int) {
            self.header = header
            self.lastLine = lastLine
        }
    }

    /// The fold regions of a text, ordered by header line. Regions nest.
    ///
    /// - Parameter tabWidth: The indentation width of a tab, for comparing
    ///   tab and space indentation.
    package static func regions(in text: NSString, tabWidth: Int = 4) -> [Region] {
        let lines = SourceLines(text as String)
        var indents: [Int?] = []
        indents.reserveCapacity(lines.count)
        for index in 0..<lines.count {
            indents.append(indentation(of: lines[index].range, in: text, tabWidth: tabWidth))
        }
        var regions: [Region] = []
        var open: [(header: Int, indent: Int, slot: Int)] = []
        var lastContent = -1
        for (line, indent) in indents.enumerated() {
            guard let indent else { continue }
            while let top = open.last, top.indent >= indent {
                open.removeLast()
                regions[top.slot].lastLine = lastContent
            }
            if let nextIndent = nextIndentation(after: line, in: indents), nextIndent > indent {
                open.append((line, indent, regions.count))
                regions.append(Region(header: line, lastLine: line))
            }
            lastContent = line
        }
        for top in open {
            regions[top.slot].lastLine = lastContent
        }
        return regions.filter { $0.lastLine > $0.header }
    }

    /// The indentation width of a line, or `nil` when it's blank.
    private static func indentation(of range: NSRange, in text: NSString, tabWidth: Int) -> Int? {
        var width = 0
        var offset = range.location
        let end = NSMaxRange(range)
        while offset < end {
            switch text.character(at: offset) {
            case 0x20: width += 1
            case 0x09: width += tabWidth - width % tabWidth
            default: return width
            }
            offset += 1
        }
        return nil
    }

    private static func nextIndentation(after line: Int, in indents: [Int?]) -> Int? {
        var next = line + 1
        while next < indents.count {
            if let indent = indents[next] { return indent }
            next += 1
        }
        return nil
    }

    /// The UTF-16 range of the lines a region hides: from the start of the
    /// line after the header to the end of its last line, including that
    /// line's break.
    package static func hiddenRange(of region: Region, in lines: SourceLines) -> NSRange {
        let first = lines[region.header + 1].range
        let last = lines[region.lastLine].rangeIncludingTerminator
        return NSRange(location: first.location, length: NSMaxRange(last) - first.location)
    }

    /// The innermost region whose header is `line` or that hides `line`.
    package static func region(containing line: Int, in regions: [Region]) -> Region? {
        regions.last { $0.header == line } ?? regions.last { $0.header < line && line <= $0.lastLine }
    }

    // MARK: Folded ranges

    /// Moves folded ranges with an edit, as text storages report it:
    /// `editedRange` in the new text and the change in length. A fold that
    /// the edit touches unfolds, so edited text is never hidden.
    package static func adjust(_ folded: [NSRange], editedRange: NSRange, changeInLength delta: Int) -> [NSRange] {
        let oldEnd = NSMaxRange(editedRange) - delta
        return folded.compactMap { range in
            if NSMaxRange(range) <= editedRange.location { return range }
            if range.location >= oldEnd {
                return NSRange(location: range.location + delta, length: range.length)
            }
            return nil
        }
    }
}
