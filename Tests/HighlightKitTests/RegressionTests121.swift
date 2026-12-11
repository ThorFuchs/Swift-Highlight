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
}
