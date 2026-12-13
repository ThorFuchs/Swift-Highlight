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
