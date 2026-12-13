import Foundation
import Testing
@testable import SwiftHighlight

@Suite("Source lines")
struct SourceLinesTests {
    private func describe(_ source: String) -> [String] {
        SourceLines(source).map { "\($0.range.location),\($0.range.length),\($0.terminatorLength)" }
    }

    @Test func emptySourceHasOneEmptyLine() {
        #expect(describe("") == ["0,0,0"])
    }

    @Test func trailingTerminatorAddsAnEmptyLine() {
        #expect(describe("a\n") == ["0,1,1", "2,0,0"])
        #expect(describe("a") == ["0,1,0"])
    }

    @Test func everyTerminatorMatchesNSString() {
        let source = "a\nb\r\nc\rd\u{85}e\u{2028}f\u{2029}g\r"
        #expect(describe(source) == [
            "0,1,1", "2,1,2", "5,1,1", "7,1,1", "9,1,1", "11,1,1", "13,1,1", "15,0,0",
        ])
        // Cross-check with Foundation's own line ranges.
        let text = source as NSString
        var location = 0
        var foundation: [NSRange] = []
        while location < text.length {
            let range = text.lineRange(for: NSRange(location: location, length: 0))
            foundation.append(range)
            location = NSMaxRange(range)
        }
        let ours = SourceLines(source).dropLast().map(\.rangeIncludingTerminator)
        #expect(Array(ours) == foundation)
    }

    @Test func lineLookupClampsAndHandlesTerminators() {
        let lines = SourceLines("ab\r\ncd\n")
        #expect(lines.index(containing: -5) == 0)
        #expect(lines.index(containing: 2) == 0)
        #expect(lines.index(containing: 3) == 0)
        #expect(lines.index(containing: 4) == 1)
        #expect(lines.index(containing: 7) == 2)
        #expect(lines.index(containing: 99) == 2)
    }
}

@Suite("Highlight lines")
struct HighlightLineTests {
    @Test func multiLineTokensAreSplitPerLine() throws {
        let source = "let a = 1 /* one\ntwo */\nlet b = 2"
        let result = Highlighter.shared.highlight(source, as: "swift")
        let lines = try result.lines(of: source)
        #expect(lines.map(\.number) == [1, 2, 3])
        let text = source as NSString
        let comments = lines.flatMap(\.tokens).filter { $0.scope == "comment" }
        #expect(comments.map { text.substring(with: $0.range) } == ["/* one", "two */"])
        for line in lines {
            for token in line.tokens {
                #expect(token.range.location >= line.range.location)
                #expect(NSMaxRange(token.range) <= NSMaxRange(line.range))
            }
        }
        #expect(lines[0].roleRuns().contains { $0.role == .keyword })
        #expect(lines[1].roleRuns().map(\.role) == [.comment])
    }

    @Test func linesCoverEveryTokenUnit() throws {
        let source = "func f() {\r\n    return \"a\\nb\"\r\n}\n"
        let result = Highlighter.shared.highlight(source, as: "swift")
        let lines = try result.lines(of: source)
        let total = result.tokens.reduce(0) { $0 + $1.range.length }
        let split = lines.flatMap(\.tokens).reduce(0) { $0 + $1.range.length }
        // Only terminators inside tokens are dropped.
        let terminatorsInTokens = SourceLines(source).reduce(0) { sum, line in
            let terminator = NSRange(location: NSMaxRange(line.range), length: line.terminatorLength)
            return sum + result.tokens.reduce(0) { $0 + (NSIntersectionRange($1.range, terminator).length) }
        }
        #expect(split == total - terminatorsInTokens)
    }

    @Test func linesRejectAnotherSource() {
        let result = Highlighter.shared.highlight("let a = 1", as: "swift")
        #expect(throws: TokenValidationError.self) {
            try result.lines(of: "let b = 2")
        }
    }
}

@Suite("Incremental highlighter")
struct IncrementalHighlighterTests {
    /// Tokens of a fresh, fully highlighted document.
    private func reference(_ source: String, language: String, linesPerBlock: Int = 16) -> [HighlightToken] {
        var document = IncrementalHighlighter(language: language, source: source, linesPerBlock: linesPerBlock)
        _ = document.highlightPendingLines(in: source)
        return document.tokens(in: NSRange(location: 0, length: (source as NSString).length))
    }

    private func replace(
        _ document: inout IncrementalHighlighter,
        _ source: inout String,
        range: NSRange,
        with replacement: String
    ) {
        let text = NSMutableString(string: source)
        text.replaceCharacters(in: range, with: replacement)
        source = text as String
        let inserted = (replacement as NSString).length
        document.applyEdit(
            editedRange: NSRange(location: range.location, length: inserted),
            changeInLength: inserted - range.length,
            in: source
        )
    }

    @Test func matchesTheWholeTextInLineMode() {
        let source = "func f() {\n    let x = 1 // note\n    return x\n}\n"
        var document = IncrementalHighlighter(language: "swift", source: source)
        #expect(document.lineCount == 5)
        #expect(document.hasPendingLines)
        let changed = document.highlightPendingLines(in: source)
        #expect(changed == NSRange(location: 0, length: (source as NSString).length))
        #expect(!document.hasPendingLines)
        let whole = Highlighter.shared.highlight(source, as: "swift")
        #expect(document.tokens(in: NSRange(location: 0, length: 49)).map(\.scope)
            == whole.tokens.map(\.scope))
    }

    @Test func typingInsideALineHighlightsOnlyThatLine() {
        var source = "let a = 1\nlet b = 2\nlet c = 3\n"
        var document = IncrementalHighlighter(language: "swift", source: source, linesPerBlock: 1)
        _ = document.highlightPendingLines(in: source)
        replace(&document, &source, range: NSRange(location: 14, length: 0), with: "bb")
        #expect(document.firstPendingLine == 1)
        let changed = document.highlightPendingLines(in: source)
        #expect(changed == NSRange(location: 10, length: 12))
        #expect(!document.hasPendingLines)
    }

    @Test func openingABlockCommentCascadesUntilItConverges() {
        var source = "let a = 1\nlet b = 2\nlet c = 3\n"
        var document = IncrementalHighlighter(language: "swift", source: source, linesPerBlock: 1)
        _ = document.highlightPendingLines(in: source)
        replace(&document, &source, range: NSRange(location: 0, length: 0), with: "/* ")
        _ = document.highlightPendingLines(in: source, maximumLines: 1)
        #expect(document.firstPendingLine == 1)
        _ = document.highlightPendingLines(in: source)
        let comments = document.tokens(in: NSRange(location: 0, length: (source as NSString).length))
            .filter { $0.scope == "comment" }
        // Lines 1 to 3 are comment; the final line is empty.
        #expect(comments.count == 3)

        // Closing it again converges after the following line.
        replace(&document, &source, range: NSRange(location: 22, length: 0), with: " */")
        var lines = 0
        while document.hasPendingLines {
            _ = document.highlightPendingLines(in: source, maximumLines: 1)
            lines += 1
        }
        #expect(lines == 3)
        #expect(document.tokens(in: NSRange(location: 0, length: (source as NSString).length))
            == reference(source, language: "swift"))
    }

    @Test func randomEditsMatchAFreshDocument() {
        var generator = SystemRandomNumberGenerator()
        let pieces = ["\n", "\r\n", "\r", "/*", "*/", "\"", "let ", "x", " = 1", "// c", "\u{2028}", "{", "}", "é", "👍🏽"]
        for (language, linesPerBlock) in [("swift", 1), ("python", 3), ("javascript", 16), ("swift", 4)] {
            var source = "func f() {\n    let x = \"a\" /* b\n c */ + 1\n}\n"
            var document = IncrementalHighlighter(language: language, source: source, linesPerBlock: linesPerBlock)
            _ = document.highlightPendingLines(in: source)
            for step in 0..<150 {
                let length = (source as NSString).length
                let location = Int.random(in: 0...length, using: &generator)
                let removeLength = Int.random(in: 0...min(4, length - location), using: &generator)
                var range = NSRange(location: location, length: removeLength)
                // Keep surrogate pairs intact.
                range = (source as NSString).rangeOfComposedCharacterSequences(for: range)
                let insertion = Bool.random(using: &generator) ? pieces.randomElement(using: &generator)! : ""
                replace(&document, &source, range: range, with: insertion)
                if step.isMultiple(of: 3) {
                    _ = document.highlightPendingLines(in: source, maximumLines: 2)
                }
            }
            _ = document.highlightPendingLines(in: source)
            let length = (source as NSString).length
            #expect(document.utf16Length == length)
            #expect(document.lineCount == SourceLines(source).count)
            #expect(document.tokens(in: NSRange(location: 0, length: length))
                == reference(source, language: language, linesPerBlock: linesPerBlock),
                "language \(language), \(linesPerBlock) lines per block")
        }
    }

    @Test func terminatorEditsKeepTheLineStructure() {
        // Small alphabet of terminators, so CR LF joins and splits are common.
        let pieces = ["\n", "\r\n", "\r", "x", "\u{2028}", ""]
        var generator = SystemRandomNumberGenerator()
        for _ in 0..<2_000 {
            var source = "a\nb\r\nc"
            var document = IncrementalHighlighter(language: "swift", source: source)
            for _ in 0..<6 {
                let length = (source as NSString).length
                let location = Int.random(in: 0...length, using: &generator)
                let range = NSRange(
                    location: location,
                    length: Int.random(in: 0...min(2, length - location), using: &generator)
                )
                let before = source
                replace(&document, &source, range: range, with: pieces.randomElement(using: &generator)!)
                let expected = SourceLines(source)
                let actual = (0..<document.lineCount).map { document.lineRange(at: $0) }
                guard actual == expected.map(\.range) else {
                    Issue.record("\(before.debugDescription) replacing \(range) gave \(source.debugDescription)")
                    return
                }
            }
        }
    }

    @Test func aBlockMatchesTheWholeText() throws {
        // An arrow function whose `=>` follows on a later line needs
        // lookahead across line breaks, which a single block provides.
        let source = "const f = (a,\n  b) => a + b;\nclass A extends B {}\n/* x\n y */ let s = `t ${f(1, 2)}`;\n"
        let length = (source as NSString).length
        var block = IncrementalHighlighter(language: "javascript", source: source, linesPerBlock: 64)
        _ = block.highlightPendingLines(in: source)
        let whole = try Highlighter.shared.highlightStrict(source, as: "javascript")
        // The model splits tokens at line ends; merging them back must give
        // exactly the whole-text tokens.
        func merged(_ tokens: [HighlightToken]) -> [HighlightToken] {
            var output: [HighlightToken] = []
            for token in tokens {
                if let last = output.last, last.scopes == token.scopes, NSMaxRange(last.range) == token.range.location {
                    output[output.count - 1] = HighlightToken(
                        range: NSRange(location: last.range.location, length: last.range.length + token.range.length),
                        scopes: token.scopes
                    )
                } else {
                    output.append(token)
                }
            }
            return output
        }
        #expect(merged(block.tokens(in: NSRange(location: 0, length: length))) == merged(whole.tokens))
        #expect(whole.tokens.contains { $0.scopes.contains("params") })
    }

    @Test func editsRehighlightOnlyTheirBlock() {
        var source = (1...40).map { "let value\($0) = \($0)" }.joined(separator: "\n")
        var document = IncrementalHighlighter(language: "swift", source: source, linesPerBlock: 16)
        _ = document.highlightPendingLines(in: source)
        // Type in line 20, inside the second block (lines 16 to 31).
        let offset = document.lineRange(at: 19).location + 4
        replace(&document, &source, range: NSRange(location: offset, length: 0), with: "x")
        #expect(document.firstPendingLine == 16)
        let changed = document.highlightPendingLines(in: source)
        let blockStart = document.lineRange(at: 16).location
        let blockEnd = document.lineRange(at: 32).location
        #expect(changed == NSRange(location: blockStart, length: blockEnd - blockStart))
        #expect(!document.hasPendingLines)
    }

    @Test func blocksStayBoundedByLength() {
        let long = String(repeating: "a", count: 3_000)
        let source = ["let a = 1", long, long, "let b = 2"].joined(separator: "\n")
        var document = IncrementalHighlighter(language: "swift", source: source, linesPerBlock: 64)
        var calls = 0
        while document.hasPendingLines {
            _ = document.highlightPendingLines(in: source, maximumLines: 1)
            calls += 1
        }
        // 4,096 code units per block: the two long lines can't share one.
        #expect(calls >= 2)
        #expect(document.tokens(in: NSRange(location: 0, length: (source as NSString).length)).contains { $0.scope == "keyword" })
    }

    @Test func aMismatchedEditResets() {
        var document = IncrementalHighlighter(language: "swift", source: "let a = 1")
        _ = document.highlightPendingLines(in: "let a = 1")
        document.applyEdit(editedRange: NSRange(location: 50, length: 1), changeInLength: 1, in: "let ab = 1")
        #expect(document.firstPendingLine == 0)
        #expect(document.utf16Length == 10)
        // Highlighting with text of another length also resets.
        _ = document.highlightPendingLines(in: "let a = 12345")
        #expect(document.utf16Length == 13)
        #expect(!document.hasPendingLines)
    }

    @Test func longLinesStayPlainAndPassStateThrough() {
        let long = String(repeating: "x", count: 50)
        let source = "/* open\n\(long)\nclose */ let a = 1"
        var document = IncrementalHighlighter(language: "swift", source: source, maximumLineLength: 20)
        _ = document.highlightPendingLines(in: source)
        let tokens = document.tokens(in: NSRange(location: 0, length: (source as NSString).length))
        #expect(!tokens.contains { $0.range.location >= 8 && $0.range.location < 59 })
        // The comment state passes through the skipped line.
        #expect(tokens.first { $0.range.location == 59 }?.scope == "comment")
        #expect(document.roleRuns(in: NSRange(location: 59, length: 18)).contains { $0.role == .keyword })
    }

    @Test func deadlineStopsAfterOneLine() {
        let source = Array(repeating: "let a = 1", count: 20).joined(separator: "\n")
        var document = IncrementalHighlighter(language: "swift", source: source, linesPerBlock: 1)
        _ = document.highlightPendingLines(in: source, until: .now)
        #expect(document.firstPendingLine == 1)
        #expect(document.lineRange(at: 1) == NSRange(location: 10, length: 9))
        #expect(document.lineIndex(containing: 15) == 1)
    }

    @Test func unknownLanguageStaysPlain() {
        var document = IncrementalHighlighter(language: "no-such-language", source: "a\nb")
        #expect(document.highlightPendingLines(in: "a\nb") == NSRange(location: 0, length: 3))
        #expect(document.tokens(in: NSRange(location: 0, length: 3)).isEmpty)
    }
}
