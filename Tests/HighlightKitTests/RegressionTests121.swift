import Foundation
import Testing
@testable import SwiftHighlight

/// Regression tests for the 1.2.1 fixes.
@Suite("1.2.1 regressions")
struct RegressionTests121 {
    /// A cached match the parser skips (here R's `%…%` operator, opened
    /// inside a comment) must not make every later query re-scan to the
    /// end of the input. Tokens must stay the same as for the control.
    @Test func skippedCachedMatchKeepsTokensAndRestartsTheSequence() throws {
        let body = String(repeating: "x(1)\n", count: 400)
        let skipped = try Highlighter().highlightStrict("f(1) # %\n" + body + "%\n", as: "r")
        let control = try Highlighter().highlightStrict("f(1) # x\n" + body + "%\n", as: "r")
        let numbers = { (result: HighlightResult) in result.tokens.filter { $0.scope == "number" }.count }
        #expect(numbers(skipped) == 401)
        #expect(numbers(skipped) == numbers(control))
        #expect(skipped.tokens.map(\.scopes) == control.tokens.map(\.scopes))
    }

    /// Continuations that differ only in keyword relevance counters
    /// describe the same downstream tokenization and must compare equal, so
    /// incremental re-highlighting can stop after an edit.
    @Test func continuationsConvergeWhenOnlyKeywordCountsDiffer() throws {
        let highlighter = Highlighter()
        let edited = highlighter.highlight("let x = 1\n", as: "swift")
        let original = highlighter.highlight("x = 1\n", as: "swift")
        #expect(edited.continuation == original.continuation)
        var left = edited.continuation
        var right = original.continuation
        for index in 0..<20 {
            let line = "y\(index) = foo(\(index))\n"
            let a = highlighter.highlight(line, as: "swift", continuation: left)
            let b = highlighter.highlight(line, as: "swift", continuation: right)
            #expect(a.tokens == b.tokens)
            #expect(a.continuation == b.continuation)
            left = a.continuation
            right = b.continuation
        }
        // A different parser state is still unequal.
        let inComment = highlighter.highlight("/* open\n", as: "swift")
        #expect(inComment.continuation != original.continuation)
    }

    /// A group scope map on a single regex would drop the text between
    /// groups and shift every later range; compilation rejects it.
    @Test func groupScopeMapOnSingleRegexIsRejected() {
        let begin = LanguageDescriptor(name: "multi-begin") {
            LanguageDefinition(name: "multi-begin", root: Mode(contains: [
                Mode(begin: "(a)b(c)", beginScope: [1: "x", 2: "y"]),
                Mode(scope: "number", match: #"\d+"#),
            ]))
        }
        let end = LanguageDescriptor(name: "multi-end") {
            LanguageDefinition(name: "multi-end", root: Mode(contains: [
                Mode(begin: "<", end: "(a)b(c)", endScope: [1: "x", 2: "y"]),
            ]))
        }
        let highlighter = Highlighter(languages: [begin, end])
        for name in ["multi-begin", "multi-end"] {
            #expect(throws: HighlightError.self) { try highlighter.highlightStrict("abc 12", as: name) }
            // The tolerant API falls back to plain text instead of wrong ranges.
            let result = highlighter.highlight("abc 12", as: name)
            #expect(result.tokens.isEmpty)
        }
        // The supported form still works.
        let parts = LanguageDescriptor(name: "multi-parts") {
            LanguageDefinition(name: "multi-parts", root: Mode(contains: [
                Mode(begin: ["(a)", "b", "(c)"], beginScope: [1: "x", 3: "y"]),
            ]))
        }
        let result = Highlighter(languages: [parts]).highlight("abc", as: "multi-parts")
        #expect(result.tokens.map(\.range) == [NSRange(location: 0, length: 1), NSRange(location: 2, length: 1)])
    }

    /// A zero-width begin that re-enters itself used to push modes forever
    /// (memory grew without bound). It now stops with an engine failure.
    @Test func selfReenteringZeroWidthBeginTerminates() throws {
        let descriptor = LanguageDescriptor(name: "zero-width-loop") {
            let mode = Mode(scope: "x", begin: "(?=a)", end: "b")
            mode.contains = [Mode.selfReference]
            return LanguageDefinition(name: "zero-width-loop", root: Mode(contains: [mode]))
        }
        let highlighter = Highlighter(languages: [descriptor])
        #expect(throws: HighlightFailure.engineAborted) {
            try highlighter.highlightStrict("aaa", as: "zero-width-loop")
        }
        let tolerant = highlighter.highlight("aaa", as: "zero-width-loop")
        #expect(tolerant.tokens.isEmpty)
        try tolerant.validateSource("aaa")
    }
}
