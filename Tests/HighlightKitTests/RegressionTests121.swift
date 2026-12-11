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
}
