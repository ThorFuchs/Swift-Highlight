import Foundation
import Testing
import SwiftHighlight

@Test func codeFixAppliesEditsFromTheEnd() {
    let fix = CodeFix(title: "Fix", edits: [
        .init(range: NSRange(location: 0, length: 1), text: "#"),
        .init(range: NSRange(location: 4, length: 3), text: "box"),
        .init(range: NSRange(location: 2, length: 0), text: "é"),
    ])
    #expect(fix.orderedEdits.map(\.range.location) == [4, 2, 0])
    #expect(fix.applied(to: "x 😀bxo") == "# é😀box")
    let combined = fix.combinedEdit(in: "x 😀bxo")
    #expect(combined == .init(range: NSRange(location: 0, length: 7), text: "# é😀box"))
    #expect(CodeFix(title: "None", edits: []).combinedEdit(in: "x") == nil)
}

@Test func codeFixRejectsEditsThatDontFit() {
    let overlapping = CodeFix(title: "Fix", edits: [
        .init(range: NSRange(location: 0, length: 3), text: "a"),
        .init(range: NSRange(location: 2, length: 1), text: "b"),
    ])
    #expect(!overlapping.isValid(forLength: 10))
    #expect(overlapping.applied(to: "0123456789") == nil)
    let outside = CodeFix(title: "Fix", edits: [.init(range: NSRange(location: 3, length: 2), text: "")])
    #expect(outside.applied(to: "abcd") == nil)
    let adjacent = CodeFix(title: "Fix", isPreferred: true, edits: [
        .init(range: NSRange(location: 0, length: 2), text: "x"),
        .init(range: NSRange(location: 2, length: 0), text: "y"),
    ])
    #expect(adjacent.applied(to: "abcd") == "xycd")
}
