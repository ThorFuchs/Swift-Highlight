import Foundation
import Testing
@testable import SwiftHighlight

@Suite("Code overlays")
struct CodeOverlaysTests {
    private func adjust(_ ranges: [NSRange], _ edited: NSRange, _ delta: Int) -> [NSRange] {
        CodeOverlays.adjust(ranges.map { SemanticHighlight(range: $0, scope: "x") }, range: \.range, editedRange: edited, changeInLength: delta)
            .map(\.range)
    }

    @Test func itemsMoveWithEditsAndOverlappedOnesDrop() {
        let ranges = [NSRange(location: 0, length: 3), NSRange(location: 10, length: 4), NSRange(location: 20, length: 2)]
        // Typing right after "foo" at 3 keeps it; later items move.
        #expect(adjust(ranges, NSRange(location: 3, length: 1), 1)
            == [NSRange(location: 0, length: 3), NSRange(location: 11, length: 4), NSRange(location: 21, length: 2)])
        // Typing right before an item moves it.
        #expect(adjust(ranges, NSRange(location: 10, length: 2), 2)[1] == NSRange(location: 12, length: 4))
        // Editing inside an item drops it.
        #expect(adjust(ranges, NSRange(location: 11, length: 0), -2)
            == [NSRange(location: 0, length: 3), NSRange(location: 18, length: 2)])
        // Replacing text across two items drops both.
        #expect(adjust(ranges, NSRange(location: 2, length: 1), -10)
            == [NSRange(location: 10, length: 2)])
    }

    @Test func emptyItemsMoveWithInsertionsAtTheirPosition() {
        #expect(adjust([NSRange(location: 5, length: 0)], NSRange(location: 5, length: 2), 2) == [NSRange(location: 7, length: 0)])
        #expect(adjust([NSRange(location: 5, length: 0)], NSRange(location: 6, length: 2), 2) == [NSRange(location: 5, length: 0)])
        #expect(adjust([NSRange(location: 5, length: 0)], NSRange(location: 4, length: 0), -2).isEmpty)
    }

    @Test func findsItemsInAWindow() {
        let items = [
            NSRange(location: 0, length: 50),   // starts before, reaches in
            NSRange(location: 10, length: 2),
            NSRange(location: 40, length: 5),
            NSRange(location: 60, length: 0),
            NSRange(location: 70, length: 3),
        ].map { CodeDiagnostic(range: $0, severity: .error, message: "") }
        func find(_ window: NSRange) -> [Int] {
            CodeOverlays.items(items, range: \.range, intersecting: window, maximumLength: 50).map(\.range.location)
        }
        // A long item that starts before the window and a short one between
        // don't hide each other.
        #expect(find(NSRange(location: 30, length: 31)) == [0, 40, 60])
        #expect(find(NSRange(location: 80, length: 5)).isEmpty)
        // An empty item counts at the window's edges.
        #expect(find(NSRange(location: 55, length: 5)) == [60])
        #expect(find(NSRange(location: 72, length: 0)) == [70])
    }

    @Test func severitiesAreOrdered() {
        #expect(CodeDiagnostic.Severity.allCases.sorted() == [.hint, .information, .warning, .error])
        #expect(CodeDiagnostic.Severity.allCases.max() == .error)
    }
}
