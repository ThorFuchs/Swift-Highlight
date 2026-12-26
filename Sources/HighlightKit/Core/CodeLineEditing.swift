package import Foundation

/// Line-based editing commands of code editors: toggling comments and
/// indenting or outdenting the selected lines.
///
/// Like ``CodeBrackets``, the commands work on UTF-16 offsets, return one
/// ``CodeBrackets/Edit`` per command so a text view applies them as a single
/// undoable change, and are platform neutral.
package enum CodeLineEditing {
    /// How a language writes comments.
    package enum CommentStyle: Equatable, Sendable {
        /// A prefix that comments out the rest of the line, such as `//`.
        case line(String)
        /// Delimiters around a block, such as `/*` and `*/`.
        case block(open: String, close: String)
    }

    /// The comment style of a canonical language name, or `nil` when the
    /// language has no comments (JSON, diffs, plain text).
    package static func commentStyle(for language: String) -> CommentStyle? {
        if let prefix = lineCommentPrefixes[language] { return .line(prefix) }
        if let (open, close) = blockComments[language] { return .block(open: open, close: close) }
        return nil
    }

    private static let lineCommentPrefixes: [String: String] = {
        var table: [String: String] = [:]
        let groups: [(String, [String])] = [
            ("//", ["c", "cpp", "csharp", "dart", "delphi", "fsharp", "go", "groovy", "java", "javascript",
                    "kotlin", "less", "objectivec", "php", "protobuf", "rust", "scala", "scss", "stylus",
                    "swift", "typescript", "dot", "typst", "zig"]),
            ("#", ["apache", "bash", "cmake", "coffeescript", "dockerfile", "elixir", "graphql", "julia",
                   "makefile", "nginx", "nim", "nix", "perl", "powershell", "properties", "python", "r",
                   "ruby", "shell", "terraform", "yaml"]),
            ("--", ["ada", "applescript", "elm", "haskell", "lua", "sql"]),
            (";", ["armasm", "clojure", "ini", "lisp", "llvm", "scheme"]),
            ("%", ["erlang", "latex", "matlab", "prolog"]),
            ("%%", ["mermaid"]),
            ("!", ["fortran"]),
            ("'", ["basic", "plantuml"]),
            ("\"", ["vim"]),
            ("REM", ["dos"]),
        ]
        for (prefix, languages) in groups {
            for language in languages { table[language] = prefix }
        }
        return table
    }()

    private static let blockComments: [String: (String, String)] = [
        "css": ("/*", "*/"),
        "xml": ("<!--", "-->"),
        "markdown": ("<!--", "-->"),
        "vue": ("<!--", "-->"),
        "svelte": ("<!--", "-->"),
        "liquid": ("{% comment %}", "{% endcomment %}"),
        "ocaml": ("(*", "*)"),
    ]

    /// Every canonical name in the comment tables, for tests.
    static var languagesWithComments: [String] {
        Array(lineCommentPrefixes.keys) + Array(blockComments.keys)
    }

    // MARK: Lines

    /// The lines a selection touches, as one range from the start of its
    /// first line to the end of its last line, without the final line break.
    /// A selection that ends at the start of a line doesn't include that
    /// line.
    package static func lineBlock(in text: NSString, selection: NSRange) -> NSRange {
        var end = NSMaxRange(selection)
        if selection.length > 0, end > selection.location, end <= text.length,
           end > 0, text.character(at: end - 1) == 0x0A {
            end -= 1
        }
        let first = text.lineRange(for: NSRange(location: min(selection.location, text.length), length: 0))
        let last = text.lineRange(for: NSRange(location: min(max(end, selection.location), text.length), length: 0))
        var blockEnd = NSMaxRange(last)
        if blockEnd > first.location, blockEnd <= text.length, text.character(at: blockEnd - 1) == 0x0A {
            blockEnd -= 1
        }
        return NSRange(location: first.location, length: max(0, blockEnd - first.location))
    }

    static func lines(of block: String) -> [Substring] {
        block.split(separator: "\n", omittingEmptySubsequences: false)
    }

    static func leadingWhitespace(_ line: Substring) -> Substring {
        line.prefix { $0 == " " || $0 == "\t" }
    }

    static func isBlank(_ line: Substring) -> Bool {
        line.allSatisfy { $0 == " " || $0 == "\t" }
    }

    // MARK: Comments

    /// The edit that comments out or uncomments the selected lines.
    ///
    /// With a line comment, the lines are uncommented when every non-blank
    /// line starts with the prefix; otherwise the prefix and a space go in
    /// at the smallest indentation, so the block stays aligned. Blank lines
    /// are left alone. With block comments, the lines are wrapped, or
    /// unwrapped when they already are.
    package static func toggleComment(in text: NSString, selection: NSRange, style: CommentStyle) -> CodeBrackets.Edit {
        let block = lineBlock(in: text, selection: selection)
        let original = text.substring(with: block)
        let replacement: String
        switch style {
        case .line(let prefix):
            replacement = toggleLineComments(original, prefix: prefix)
        case .block(let open, let close):
            replacement = toggleBlockComment(original, open: open, close: close)
        }
        return edit(replacing: block, in: text, original: original, with: replacement, selection: selection)
    }

    private static func toggleLineComments(_ block: String, prefix: String) -> String {
        let lines = lines(of: block)
        let content = lines.filter { !isBlank($0) }
        guard !content.isEmpty else { return block }
        let commented = content.allSatisfy { $0.dropFirst(leadingWhitespace($0).count).hasPrefix(prefix) }
        if commented {
            return lines.map { line -> String in
                guard !isBlank(line) else { return String(line) }
                let indentation = leadingWhitespace(line)
                var rest = line.dropFirst(indentation.count).dropFirst(prefix.count)
                if rest.first == " " { rest = rest.dropFirst() }
                return String(indentation) + rest
            }.joined(separator: "\n")
        }
        let column = content.map { leadingWhitespace($0).count }.min() ?? 0
        return lines.map { line -> String in
            guard !isBlank(line) else { return String(line) }
            return String(line.prefix(column)) + prefix + " " + line.dropFirst(column)
        }.joined(separator: "\n")
    }

    private static func toggleBlockComment(_ block: String, open: String, close: String) -> String {
        let indentation = leadingWhitespace(Substring(block))
        let body = block.dropFirst(indentation.count)
        let trimmed = body.reversed().drop { $0 == " " || $0 == "\t" }.reversed()
        let trailing = body.dropFirst(trimmed.count)
        let content = String(trimmed)
        if content.hasPrefix(open), content.hasSuffix(close), content.count >= open.count + close.count {
            var inner = content.dropFirst(open.count).dropLast(close.count)
            if inner.first == " " { inner = inner.dropFirst() }
            if inner.last == " " { inner = inner.dropLast() }
            return String(indentation) + inner + trailing
        }
        guard !content.isEmpty else { return block }
        return String(indentation) + open + " " + content + " " + close + trailing
    }

    // MARK: Indentation

    /// One level of indentation as the document around `location` uses it:
    /// a tab when nearby lines are indented with tabs, otherwise the
    /// smallest indentation of nearby lines (usually two or four spaces).
    /// Defaults to four spaces.
    package static func indentationUnit(in text: NSString, near location: Int, lines limit: Int = 200) -> String {
        let center = text.lineRange(for: NSRange(location: min(max(location, 0), text.length), length: 0))
        var smallest = Int.max
        var usesTabs = false
        func inspect(_ line: NSRange) {
            var spaces = 0
            var offset = line.location
            while offset < NSMaxRange(line) {
                let unit = text.character(at: offset)
                if unit == 0x09 {
                    if spaces == 0 { usesTabs = true }
                    return
                }
                guard unit == 0x20 else { break }
                spaces += 1
                offset += 1
            }
            // Only lines with content count; a lone space is likely a typo.
            if spaces >= 2, offset < NSMaxRange(line), text.character(at: offset) != 0x0A {
                smallest = min(smallest, spaces)
            }
        }
        var before = center.location
        var after = NSMaxRange(center)
        inspect(center)
        for _ in 0..<limit where before > 0 || after < text.length {
            if before > 0 {
                let line = text.lineRange(for: NSRange(location: before - 1, length: 0))
                inspect(line)
                before = line.location
            }
            if after < text.length {
                let line = text.lineRange(for: NSRange(location: after, length: 0))
                inspect(line)
                after = NSMaxRange(line)
            }
            if usesTabs { return "\t" }
        }
        if usesTabs { return "\t" }
        return smallest == .max ? "    " : String(repeating: " ", count: min(smallest, 8))
    }

    /// The edit that indents the selected lines by `unit`. Blank lines are
    /// left alone.
    package static func indent(in text: NSString, selection: NSRange, unit: String) -> CodeBrackets.Edit {
        let block = lineBlock(in: text, selection: selection)
        let original = text.substring(with: block)
        let replacement = lines(of: original)
            .map { isBlank($0) ? String($0) : unit + $0 }
            .joined(separator: "\n")
        return edit(replacing: block, in: text, original: original, with: replacement, selection: selection)
    }

    /// The edit that outdents the selected lines by up to one `unit`: a
    /// leading tab, or as many leading spaces as `unit` is wide.
    package static func outdent(in text: NSString, selection: NSRange, unit: String) -> CodeBrackets.Edit {
        let block = lineBlock(in: text, selection: selection)
        let original = text.substring(with: block)
        let width = unit == "\t" ? 4 : max(1, unit.count)
        let replacement = lines(of: original).map { line -> String in
            if line.first == "\t" { return String(line.dropFirst()) }
            let spaces = line.prefix { $0 == " " }.count
            return String(line.dropFirst(min(spaces, width)))
        }.joined(separator: "\n")
        return edit(replacing: block, in: text, original: original, with: replacement, selection: selection)
    }

    // MARK: Selection

    /// An edit replacing a line block, with the selection mapped onto the
    /// changed lines: positions keep their place relative to the text after
    /// each line's indentation.
    private static func edit(
        replacing block: NSRange,
        in text: NSString,
        original: String,
        with replacement: String,
        selection: NSRange
    ) -> CodeBrackets.Edit {
        let oldLines = lines(of: original)
        let newLines = lines(of: replacement)
        func map(_ position: Int) -> Int {
            guard position >= block.location else { return position }
            guard position <= NSMaxRange(block) else {
                return position + replacement.utf16.count - original.utf16.count
            }
            guard oldLines.count == newLines.count else {
                return min(position, block.location + replacement.utf16.count)
            }
            var oldStart = block.location
            var newStart = block.location
            for (old, new) in zip(oldLines, newLines) {
                let oldLength = old.utf16.count
                if position <= oldStart + oldLength {
                    // The line changed between a common prefix and a common
                    // suffix: positions before the change stay, positions
                    // after it move by the difference, positions inside it go
                    // to its start.
                    let column = position - oldStart
                    let newLength = new.utf16.count
                    let prefix = commonPrefixLength(old, new)
                    let suffix = min(commonSuffixLength(old, new), min(oldLength, newLength) - prefix)
                    let changeEnd = oldLength - suffix
                    if column < prefix { return newStart + column }
                    // At a pure insertion point: a line start stays, so a
                    // selection of whole lines keeps covering them; any
                    // other position moves past the inserted text.
                    if column == prefix, column == changeEnd, column == 0 { return newStart }
                    if column >= changeEnd { return newStart + column + newLength - oldLength }
                    return newStart + prefix
                }
                oldStart += oldLength + 1
                newStart += new.utf16.count + 1
            }
            return newStart
        }
        let start = map(selection.location)
        // A selection reaching the end of the block keeps reaching it, so a
        // closing comment delimiter ends up inside the selection.
        let end = selection.length > 0 && NSMaxRange(selection) == NSMaxRange(block)
            ? block.location + replacement.utf16.count
            : map(NSMaxRange(selection))
        return CodeBrackets.Edit(
            range: block,
            replacement: replacement,
            selection: NSRange(location: start, length: max(0, end - start))
        )
    }

    private static func commonSuffixLength(_ a: Substring, _ b: Substring) -> Int {
        var length = 0
        for (x, y) in zip(a.utf16.reversed(), b.utf16.reversed()) {
            guard x == y else { break }
            length += 1
        }
        return length
    }

    private static func commonPrefixLength(_ a: Substring, _ b: Substring) -> Int {
        var length = 0
        for (x, y) in zip(a.utf16, b.utf16) {
            guard x == y else { break }
            length += 1
        }
        return length
    }
}
