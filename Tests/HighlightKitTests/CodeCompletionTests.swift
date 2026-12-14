import Foundation
import Testing
@testable import SwiftHighlight

@Test func snippetsExpandTabStopsInOrder() {
    let (text, stops) = CodeSnippet.expand("image(${1:path}, width: ${2:100%})$0")
    #expect(text == "image(path, width: 100%)")
    #expect(stops == [NSRange(location: 6, length: 4), NSRange(location: 19, length: 4), NSRange(location: 24, length: 0)])
}

@Test func snippetsHandleEscapesNestingAndPlainText() {
    #expect(CodeSnippet.expand("plain").stops == [NSRange(location: 5, length: 0)])
    #expect(CodeSnippet.expand("\\$1 costs $1").text == "$1 costs ")
    let nested = CodeSnippet.expand("f(${1:a ${2:b}})")
    #expect(nested.text == "f(a b)")
    #expect(nested.stops.first == NSRange(location: 2, length: 3))
    #expect(CodeSnippet.expand("${TM_SELECTED_TEXT:x}y").text == "xy")
    #expect(CodeSnippet.expand("[$1]$1").stops == [NSRange(location: 1, length: 0)])
}

@Test func listsFilterAndRankWhatWasTyped() {
    let text = "#li"
    let range = NSRange(location: 1, length: 2)
    let candidates = ["align", "line", "link", "list", "Line"].map { CodeCompletion(label: $0, range: range) }
    var list = CodeCompletionList(candidates, text: text, insertionPoint: 3)
    #expect(list.prefix == "li")
    #expect(list.visible.map(\.label) == ["line", "link", "list", "Line", "align"])
    let ok1 = list.update(text: "#lin", insertionPoint: 4)
    #expect(ok1)
    #expect(list.visible.map(\.label) == ["line", "link", "Line", "align"])
    list.move(by: 1)
    #expect(list.selected?.label == "link")
    let ok2 = list.update(text: "#link", insertionPoint: 5)
    #expect(ok2)
    #expect(list.selected?.label == "link")
    let ok3 = list.update(text: "#linkx", insertionPoint: 6)
    #expect(!ok3)
    let ok4 = list.update(text: "#", insertionPoint: 0)
    #expect(!ok4)
}

@Test func listsWrapAroundAndAcceptSnippets() throws {
    let candidate = CodeCompletion(label: "image", range: NSRange(location: 1, length: 2), insertText: "image(${1:path})", isSnippet: true)
    var list = CodeCompletionList([candidate, CodeCompletion(label: "import", range: NSRange(location: 1, length: 2))], text: "#im", insertionPoint: 3)
    list.move(by: -1)
    #expect(list.selected?.label == "import")
    list.move(by: 1)
    let edit = try #require(list.accept(insertionPoint: 3))
    #expect(edit.range == NSRange(location: 1, length: 2))
    #expect(edit.replacement == "image(path)")
    #expect(edit.stops == [NSRange(location: 7, length: 4)])
}

// MARK: Snippet tab stops

@Test func snippetExpansionSeparatesTheFinalPosition() {
    let withExit = CodeSnippet.expansion(of: "\\frac{${1:a}}{${2:b}}$0 ")
    #expect(withExit.text == "\\frac{a}{b} ")
    #expect(withExit.stops == [NSRange(location: 6, length: 1), NSRange(location: 9, length: 1)])
    #expect(withExit.exit == NSRange(location: 11, length: 0))
    let withoutExit = CodeSnippet.expansion(of: "\\sqrt{$1}")
    #expect(withoutExit.stops == [NSRange(location: 6, length: 0)])
    #expect(withoutExit.exit == NSRange(location: 7, length: 0))
    #expect(CodeSnippet.expansion(of: "plain").session(insertedAt: 0) == nil)
    #expect(CodeSnippet.expansion(of: "x$0y").session(insertedAt: 0) == nil)
}

@Test func tabVisitsStopsThenTheExit() throws {
    // "x = \frac{a}{b}" with the snippet inserted at 4.
    var session = try #require(CodeSnippet.expansion(of: "\\frac{${1:a}}{${2:b}}").session(insertedAt: 4))
    #expect(session.current == NSRange(location: 10, length: 1))
    let r1 = session.previous()
    #expect(r1 == nil)
    let r2 = session.next()
    #expect(r2 == NSRange(location: 13, length: 1))
    let r3 = session.previous()
    #expect(r3 == NSRange(location: 10, length: 1))
    let r4 = session.next()
    #expect(r4 == NSRange(location: 13, length: 1))
    #expect(!session.isFinished)
    let r5 = session.next()
    #expect(r5 == NSRange(location: 15, length: 0))
    #expect(session.isFinished)
}

@Test func typingInAStopMovesTheStopsAfterIt() throws {
    // \frac{}{} at 0: stops at 6 and 8, exit at 9.
    var session = try #require(CodeSnippet.expansion(of: "\\frac{$1}{$2}").session(insertedAt: 0))
    // Type "ab" in the first stop: the edited range in the new text is (6, 2).
    let r6 = session.edit(range: NSRange(location: 6, length: 2), changeInLength: 2)
    #expect(r6)
    #expect(session.current == NSRange(location: 6, length: 2))
    // Replace "ab" by "x".
    let r7 = session.edit(range: NSRange(location: 6, length: 1), changeInLength: -1)
    #expect(r7)
    #expect(session.current == NSRange(location: 6, length: 1))
    let r8 = session.next()
    #expect(r8 == NSRange(location: 9, length: 0))
    // Type in the second stop; the first stays where it is.
    let r9 = session.edit(range: NSRange(location: 9, length: 3), changeInLength: 3)
    #expect(r9)
    #expect(session.stops == [NSRange(location: 6, length: 1), NSRange(location: 9, length: 3)])
    let r10 = session.next()
    #expect(r10 == NSRange(location: 13, length: 0))
}

@Test func adjacentStopsMoveWhenTypingAtTheEndOfTheCurrentOne() throws {
    var session = try #require(CodeSnippet.expansion(of: "$1${2:b}").session(insertedAt: 0))
    let r11 = session.edit(range: NSRange(location: 0, length: 1), changeInLength: 1)
    #expect(r11)
    #expect(session.stops == [NSRange(location: 0, length: 1), NSRange(location: 1, length: 1)])
    #expect(session.exit == NSRange(location: 2, length: 0))
}

@Test func editsOutsideTheCurrentStopEndTheSession() throws {
    var session = try #require(CodeSnippet.expansion(of: "f($1, $2)").session(insertedAt: 10))
    let r12 = session.edit(range: NSRange(location: 0, length: 1), changeInLength: 1)
    #expect(!r12)
    #expect(session.isFinished)
    let r13 = session.edit(range: NSRange(location: 12, length: 0), changeInLength: 0)
    #expect(!r13)
    var other = try #require(CodeSnippet.expansion(of: "f(${1:abc})").session(insertedAt: 0))
    // Deleting across the end of the stop.
    let r14 = other.edit(range: NSRange(location: 4, length: 0), changeInLength: -2)
    #expect(!r14)
}

@Test func snippetSessionContainsItsSpan() throws {
    let session = try #require(CodeSnippet.expansion(of: "f(${1:a}, ${2:b})").session(insertedAt: 3))
    #expect(session.contains(NSRange(location: 5, length: 1)))
    #expect(session.contains(NSRange(location: 10, length: 0)))
    #expect(!session.contains(NSRange(location: 2, length: 0)))
    #expect(!session.contains(NSRange(location: 11, length: 0)))
}

@Test func acceptingASnippetCompletionStartsASession() throws {
    let candidate = CodeCompletion(label: "\\frac", range: NSRange(location: 0, length: 3),
                                   insertText: "\\frac{${1:a}}{${2:b}}", isSnippet: true)
    let list = CodeCompletionList([candidate], text: "\\fr", insertionPoint: 3)
    let edit = try #require(list.accept(insertionPoint: 3))
    let session = try #require(edit.snippet)
    #expect(session.current == edit.stops.first)
    #expect(session.stops.count == 2)
    let plain = CodeCompletion(label: "\\alpha", range: NSRange(location: 0, length: 3))
    #expect(CodeCompletionList([plain], text: "\\al", insertionPoint: 3).accept(insertionPoint: 3)?.snippet == nil)
}
