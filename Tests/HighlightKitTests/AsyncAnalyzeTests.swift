import Foundation
import Testing
@testable import SwiftHighlight

@Suite("Async analysis and continuation status")
struct AsyncAnalyzeTests {
    let highlighter = Highlighter()

    @Test func analyzeMatchesSynchronousHighlighting() async throws {
        let code = "func f() { print(\"hi\") } // done"
        let async = try await highlighter.analyze(code, as: "swift")
        let sync = try highlighter.highlightStrict(code, as: "swift")
        #expect(async.tokens == sync.tokens)
        #expect(async.language == "swift")
        try async.validateSource(code)
    }

    @Test func analyzeDetectsTheLanguageWhenNoneIsGiven() async throws {
        let code = "#include <stdio.h>\nint main(void) { printf(\"x\"); return 0; }\n"
        let result = try await highlighter.analyze(code, as: nil)
        let detected = await highlighter.highlightAuto(code)
        #expect(result.language == detected.language)
        #expect(!result.tokens.isEmpty)
    }

    @Test func analyzeReportsUnknownLanguages() async {
        await #expect(throws: HighlightError.self) { try await highlighter.analyze("x", as: "no-such-language") }
    }

    @Test func cancelledTaskThrowsCancellationError() async {
        let task = Task.detached { [highlighter] in
            try await highlighter.analyze("let x = 1", as: "swift")
        }
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }
    }

    @Test func cancellationStopsALongRunningParse() async throws {
        let line = "const value = compute(alpha, beta) + `template ${alpha}` /* note */;\n"
        let code = String(repeating: line, count: 20_000)
        let task = Task.detached { [highlighter] in
            try await highlighter.analyze(code, as: "javascript")
        }
        try await Task.sleep(for: .milliseconds(50))
        let started = ContinuousClock.now
        task.cancel()
        do {
            _ = try await task.value
            Issue.record("parse of \(code.utf16.count) units finished before cancellation")
        } catch is CancellationError {
            // Cooperative cancellation stops within a bounded number of steps.
            #expect(ContinuousClock.now - started < .seconds(5))
        }
    }

    @Test func analyzeHonorsBudgets() async throws {
        let code = String(repeating: "let x = 1\n", count: 50)
        let short = try await highlighter.analyze(code, as: "swift", budget: HighlightBudget(maximumSteps: 5))
        #expect(short.budgetExceeded && short.tokens.isEmpty)
        let long = try await highlighter.analyze(code, as: nil, budget: HighlightBudget(maximumUTF16Length: 10))
        #expect(long.budgetExceeded && long.language == nil)
    }

    @Test func autoDetectionBudgetAppliesPerCandidate() {
        let code = "def f(x):\n    return x + 1\n"
        let unlimited = highlighter.highlightAuto(code)
        let generous = highlighter.highlightAuto(code, budget: HighlightBudget(maximumSteps: 10_000))
        #expect(generous.language == unlimited.language)
        #expect(generous.tokens == unlimited.tokens)
        let starved = highlighter.highlightAuto(code, budget: HighlightBudget(maximumSteps: 0))
        #expect(starved.language == nil && starved.tokens.isEmpty)
        let tooLong = highlighter.highlightAuto(code, budget: HighlightBudget(maximumUTF16Length: 3))
        #expect(tooLong.budgetExceeded)
    }

    @Test func continuationStatusIsReported() throws {
        let first = highlighter.highlight("/* open\n", as: "swift")
        #expect(!first.resumedFromContinuation)
        let resumed = highlighter.highlight("still comment */\n", as: "swift", continuation: first.continuation)
        #expect(resumed.resumedFromContinuation)
        #expect(resumed.tokens.first?.scope == "comment")
        // A continuation from another language is rejected and reported.
        let foreign = highlighter.highlight("x = 1\n", as: "python", continuation: first.continuation)
        #expect(!foreign.resumedFromContinuation)
        // Another Highlighter's continuation is rejected too.
        let other = Highlighter().highlight("still */\n", as: "swift", continuation: first.continuation)
        #expect(!other.resumedFromContinuation)
    }

    @Test func analyzeResumesFromAContinuation() async throws {
        let first = try await highlighter.analyze("/* open\n", as: "swift")
        let next = try await highlighter.analyze("comment */\n", as: "swift", continuation: first.continuation)
        #expect(next.resumedFromContinuation)
        #expect(next.tokens.first?.scope == "comment")
    }
}
