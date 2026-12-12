#if os(macOS) || os(iOS)
import Foundation
import SwiftUI
import Testing
@testable import SwiftHighlightEditor

@Suite("Editor selection conversion")
struct CodeEditorSelectionTests {
    // "a👋b": the emoji is two UTF-16 units, so b starts at offset 3.
    let text = "a👋b\nc"

    @Test func insertionPointsRoundTrip() throws {
        let selection = try #require(CodeEditorSelection.selection(for: [NSRange(location: 3, length: 0)], in: text))
        #expect(selection.isInsertion)
        guard case .selection(let range) = selection.indices else {
            Issue.record("expected a single range")
            return
        }
        #expect(text[range.lowerBound] == "b")
        #expect(CodeEditorSelection.ranges(of: selection, in: text) == [NSRange(location: 3, length: 0)])
    }

    @Test func rangesRoundTrip() throws {
        let selection = try #require(CodeEditorSelection.selection(for: [NSRange(location: 1, length: 3)], in: text))
        #expect(!selection.isInsertion)
        guard case .selection(let range) = selection.indices else {
            Issue.record("expected a single range")
            return
        }
        #expect(text[range] == "👋b")
        #expect(CodeEditorSelection.ranges(of: selection, in: text) == [NSRange(location: 1, length: 3)])
    }

    @Test func multipleRangesRoundTrip() throws {
        let ranges = [NSRange(location: 0, length: 1), NSRange(location: 5, length: 1)]
        let selection = try #require(CodeEditorSelection.selection(for: ranges, in: text))
        guard case .multiSelection(let set) = selection.indices else {
            Issue.record("expected several ranges")
            return
        }
        #expect(set.ranges.map { String(text[$0]) } == ["a", "c"])
        #expect(CodeEditorSelection.ranges(of: selection, in: text) == ranges)
    }

    @Test func rangesInsideACharacterOrPastTheEndAreRejected() {
        // Offset 2 is between the two halves of the emoji.
        #expect(CodeEditorSelection.selection(for: [NSRange(location: 2, length: 0)], in: text) == nil)
        #expect(CodeEditorSelection.selection(for: [NSRange(location: 40, length: 0)], in: text) == nil)
        #expect(CodeEditorSelection.selection(for: [], in: text) == nil)
    }

    @Test func selectionsOfALongerTextAreIgnored() {
        let longer = "let value = 1\nlet other = 2\n"
        let selection = TextSelection(insertionPoint: longer.index(longer.startIndex, offsetBy: 20))
        #expect(CodeEditorSelection.ranges(of: selection, in: "short").isEmpty)
    }
}
#endif
