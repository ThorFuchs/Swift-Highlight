import Foundation
import Testing
@testable import SwiftHighlight

@Suite("Per-call budget")
struct BudgetTests {
    let highlighter = Highlighter()

    @Test func lengthLimitReturnsPlainResult() throws {
        let code = "let x = 1"
        let over = highlighter.highlight(code, as: "swift", budget: HighlightBudget(maximumUTF16Length: 8))
        #expect(over.budgetExceeded && over.tokens.isEmpty && over.language == "swift")
        try over.validateSource(code)
        let atLimit = highlighter.highlight(code, as: "swift", budget: HighlightBudget(maximumUTF16Length: 9))
        #expect(!atLimit.budgetExceeded && atLimit.tokens == highlighter.highlight(code, as: "swift").tokens)
        #expect(throws: HighlightError.self) {
            try highlighter.highlightStrict(code, as: "no-such-language", budget: HighlightBudget(maximumUTF16Length: 1))
        }
    }

    /// Finds the smallest step budget that completes and checks that one
    /// step less yields the plain fallback, for single and nested grammars.
    @Test(arguments: [
        ("swift", "func f() { print(\"a\\(b)\") } // c"),
        ("xml", "<p>x</p><script>let a = `${b}`;</script><style>p { color: red; }</style>"),
        ("markdown", "# T\n\n```swift\nlet x = 1\n```\n\nSome *text*.\n"),
    ])
    func stepLimitIsDeterministicAndShared(language: String, code: String) throws {
        let full = highlighter.highlight(code, as: language)
        var minimum = 0
        while highlighter.highlight(code, as: language, budget: HighlightBudget(maximumSteps: minimum)).budgetExceeded {
            minimum += 1
            try #require(minimum < 10_000)
        }
        #expect(minimum > 0)
        for _ in 0..<3 {
            let enough = highlighter.highlight(code, as: language, budget: HighlightBudget(maximumSteps: minimum))
            #expect(!enough.budgetExceeded && enough.tokens == full.tokens)
            let short = highlighter.highlight(code, as: language, budget: HighlightBudget(maximumSteps: minimum - 1))
            #expect(short.budgetExceeded && short.tokens.isEmpty)
        }
    }

    @Test func nestedStepsCountAgainstTheSameBudget() throws {
        let host = "<p>x</p>"
        let nested = "<p>x</p><script>let a = 1; let b = 2; let c = 3;</script>"
        func minimum(_ code: String) -> Int {
            var steps = 0
            while highlighter.highlight(code, as: "xml", budget: HighlightBudget(maximumSteps: steps)).budgetExceeded { steps += 1 }
            return steps
        }
        // The embedded JavaScript adds more steps than the extra host tags alone.
        #expect(minimum(nested) > minimum(host) + 4)
    }

    @Test func strictCallReportsTheBudgetInsteadOfThrowing() throws {
        let code = "func f() { print(\"a\\(b)\") }"
        let short = try highlighter.highlightStrict(code, as: "swift", budget: HighlightBudget(maximumSteps: 2))
        #expect(short.budgetExceeded && short.tokens.isEmpty)
        let enough = try highlighter.highlightStrict(code, as: "swift", budget: HighlightBudget(maximumSteps: 10_000))
        let full = try highlighter.highlightStrict(code, as: "swift")
        #expect(!enough.budgetExceeded && enough.tokens == full.tokens)
    }

    @Test func unboundedBudgetMatchesPlainCall() {
        let code = "SELECT * FROM t WHERE a = 'x';"
        let budgeted = highlighter.highlight(code, as: "sql", budget: HighlightBudget())
        #expect(!budgeted.budgetExceeded)
        #expect(budgeted.tokens == highlighter.highlight(code, as: "sql").tokens)
        #expect(!highlighter.highlight(code, as: "sql").budgetExceeded)
    }
}
