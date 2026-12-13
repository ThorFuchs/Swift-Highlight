import Foundation
import Testing
@testable import SwiftHighlight

@Suite("Code folding")
struct CodeFoldingTests {
    private func regions(_ text: String) -> [CodeFolding.Region] {
        CodeFolding.regions(in: text as NSString)
    }

    private func region(_ header: Int, _ last: Int) -> CodeFolding.Region {
        CodeFolding.Region(header: header, lastLine: last)
    }

    @Test func bracesFoldTheirBodyAndKeepTheClosingLine() {
        let source = """
        struct A {
            func f() {
                g()

                h()
            }
        }
        """
        #expect(regions(source) == [region(0, 5), region(1, 4)])
    }

    @Test func indentationLanguagesFoldToTheLastDeeperLine() {
        let source = "def f():\n    a = 1\n\n    return a\n\nprint(f())\n"
        // Trailing blank lines stay outside the region.
        #expect(regions(source) == [region(0, 3)])
    }

    @Test func flatTextHasNoRegions() {
        #expect(regions("a\nb\nc").isEmpty)
        #expect(regions("").isEmpty)
        #expect(regions("only\n    child").first == region(0, 1))
    }

    @Test func tabsAndSpacesCompareByWidth() {
        #expect(regions("a\n\tb\n    c\nd") == [region(0, 2)])
    }

    @Test func hiddenRangesCoverWholeLines() {
        let source = "if x {\n    y\n    z\n}\n"
        let lines = SourceLines(source)
        let hidden = CodeFolding.hiddenRange(of: region(0, 2), in: lines)
        #expect((source as NSString).substring(with: hidden) == "    y\n    z\n")
    }

    @Test func findsTheInnermostRegion() {
        let all = [region(0, 5), region(1, 4)]
        #expect(CodeFolding.region(containing: 1, in: all) == region(1, 4))
        #expect(CodeFolding.region(containing: 3, in: all) == region(1, 4))
        #expect(CodeFolding.region(containing: 5, in: all) == region(0, 5))
        #expect(CodeFolding.region(containing: 6, in: all) == nil)
    }

    @Test func foldedRangesMoveWithEdits() {
        let folded = [NSRange(location: 10, length: 5), NSRange(location: 30, length: 5)]
        // Typing before both shifts them.
        #expect(CodeFolding.adjust(folded, editedRange: NSRange(location: 2, length: 3), changeInLength: 3)
            == [NSRange(location: 13, length: 5), NSRange(location: 33, length: 5)])
        // Inserting right at a fold's start shifts it too.
        #expect(CodeFolding.adjust(folded, editedRange: NSRange(location: 10, length: 1), changeInLength: 1)
            == [NSRange(location: 11, length: 5), NSRange(location: 31, length: 5)])
        // Editing inside a fold unfolds it; later folds move.
        #expect(CodeFolding.adjust(folded, editedRange: NSRange(location: 12, length: 0), changeInLength: -2)
            == [NSRange(location: 28, length: 5)])
        // Edits after a fold leave it alone.
        #expect(CodeFolding.adjust(folded, editedRange: NSRange(location: 20, length: 4), changeInLength: 4)
            == [NSRange(location: 10, length: 5), NSRange(location: 34, length: 5)])
    }

    @Test func largeFilesFoldInLinearTime() {
        let block = "func f() {\n    if x {\n        y()\n    }\n}\n"
        let source = String(repeating: block, count: 20_000) as NSString
        let clock = ContinuousClock()
        let start = clock.now
        let found = CodeFolding.regions(in: source)
        #expect(found.count == 40_000)
        #expect(clock.now - start < .seconds(2))
    }
}
