import Foundation
import Testing
@testable import SwiftHighlight

@Suite("Code line commands")
struct CodeLineCommandsTests {
    /// Text with `|` for the insertion point or `«»` around a selection.
    private func parse(_ marked: String) -> (NSString, NSRange) {
        var text = marked
        if let start = text.range(of: "«"), let end = text.range(of: "»") {
            let location = text.utf16.distance(from: text.startIndex, to: start.lowerBound)
            let length = text.utf16.distance(from: start.upperBound, to: end.lowerBound)
            text.removeSubrange(end)
            text.removeSubrange(start)
            return (text as NSString, NSRange(location: location, length: length))
        }
        let caret = text.range(of: "|")!
        let location = text.utf16.distance(from: text.startIndex, to: caret.lowerBound)
        text.removeSubrange(caret)
        return (text as NSString, NSRange(location: location, length: 0))
    }

    private func apply(_ edit: CodeBrackets.Edit?, to text: NSString) -> String? {
        guard let edit else { return nil }
        let result = text.mutableCopy() as! NSMutableString
        result.replaceCharacters(in: edit.range, with: edit.replacement)
        if edit.selection.length > 0 {
            result.insert("»", at: NSMaxRange(edit.selection))
            result.insert("«", at: edit.selection.location)
        } else {
            result.insert("|", at: edit.selection.location)
        }
        return result as String
    }

    private func run(_ marked: String, _ command: (NSString, NSRange) -> CodeBrackets.Edit?) -> String? {
        let (text, selection) = parse(marked)
        return apply(command(text, selection), to: text)
    }

    /// Text with `|` marking each of several insertion points or `«»` around
    /// each of several selections.
    private func parseMany(_ marked: String) -> (NSString, [NSRange]) {
        var plain = ""
        var ranges: [NSRange] = []
        var start: Int?
        for character in marked {
            let offset = plain.utf16.count
            switch character {
            case "|": ranges.append(NSRange(location: offset, length: 0))
            case "«": start = offset
            case "»": ranges.append(NSRange(location: start!, length: offset - start!))
            default: plain.append(character)
            }
        }
        return (plain as NSString, ranges)
    }

    private func applyMany(_ edit: CodeLineEditing.MultiEdit?, to text: NSString) -> String? {
        guard let edit else { return nil }
        let result = text.mutableCopy() as! NSMutableString
        result.replaceCharacters(in: edit.range, with: edit.replacement)
        for selection in edit.selections.reversed() {
            if selection.length > 0 {
                result.insert("»", at: NSMaxRange(selection))
                result.insert("«", at: selection.location)
            } else {
                result.insert("|", at: selection.location)
            }
        }
        return result as String
    }

    // MARK: Moving lines

    @Test func movesTheCurrentLineUpAndDown() {
        let up = { CodeLineEditing.moveLines(.up, in: $0, selection: $1) }
        let down = { CodeLineEditing.moveLines(.down, in: $0, selection: $1) }
        #expect(run("a\nb|b\nc", up) == "b|b\na\nc")
        #expect(run("a\nb|b\nc", down) == "a\nc\nb|b")
        #expect(run("a|\nb", up) == nil)
        #expect(run("a\nb|", down) == nil)
    }

    @Test func movesSelectedLinesTogether() {
        let up = { CodeLineEditing.moveLines(.up, in: $0, selection: $1) }
        let down = { CodeLineEditing.moveLines(.down, in: $0, selection: $1) }
        #expect(run("x\n«a\nb»\ny", up) == "«a\nb»\nx\ny")
        #expect(run("x\n«a\nb»\ny", down) == "x\ny\n«a\nb»")
        // A selection ending at a line start leaves that line where it is.
        #expect(run("«a\n»b\nc", down) == "b\n«a\n»c")
    }

    @Test func movingOntoAFinalEmptyLine() {
        #expect(run("a|\n", { CodeLineEditing.moveLines(.down, in: $0, selection: $1) }) == "\na|")
        #expect(run("\na|", { CodeLineEditing.moveLines(.up, in: $0, selection: $1) }) == "a|\n")
    }

    // MARK: Duplicating and deleting lines

    @Test func duplicatesLinesBelowAndSelectsTheCopy() {
        let duplicate = { CodeLineEditing.duplicateLines(in: $0, selection: $1) }
        #expect(run("a\nb|c\nd", duplicate) == "a\nbc\nb|c\nd")
        #expect(run("«a\nb»", duplicate) == "a\nb\n«a\nb»")
        #expect(run("|", duplicate) == "\n|")
    }

    @Test func deletesLines() {
        let delete = { CodeLineEditing.deleteLines(in: $0, selection: $1) }
        #expect(run("a\nb|b\nc", delete) == "a\n|c")
        #expect(run("a\nb|b", delete) == "|a")
        #expect(run("«a\nb»\nc", delete) == "|c")
        #expect(run("o|nly", delete) == "|")
    }

    // MARK: Joining and sorting lines

    @Test func joinsTheNextLine() {
        let join = { CodeLineEditing.joinLines(in: $0, selection: $1) }
        #expect(run("let a = [|  \n    1,\n]", join) == "let a = [| 1,\n]")
        #expect(run("a|\n\nb", join) == "a|\nb")
        #expect(run("last|", join) == nil)
    }

    @Test func joinsSelectedLinesAndSelectsThem() {
        let join = { CodeLineEditing.joinLines(in: $0, selection: $1) }
        #expect(run("x\n«one\n  two\n\tthree»\ny", join) == "x\n«one two three»\ny")
    }

    @Test func sortsSelectedLines() {
        let sort = { CodeLineEditing.sortLines(in: $0, selection: $1) }
        #expect(run("«b\nA\nitem10\nitem9»\n", sort) == "«A\nb\nitem9\nitem10»\n")
        #expect(run("«a\nb»", { CodeLineEditing.sortLines(in: $0, selection: $1, descending: true) }) == "«b\na»")
        #expect(run("«a\nb»", sort) == nil)
        #expect(run("one| line", sort) == nil)
    }

    // MARK: Tab

    @Test func tabInsertsSpacesToTheNextStop() {
        let text = "ab\n\tx" as NSString
        #expect(CodeLineEditing.tabInsertion(in: text, at: 2, unit: "    ") == "  ")
        #expect(CodeLineEditing.tabInsertion(in: text, at: 0, unit: "  ") == "  ")
        #expect(CodeLineEditing.tabInsertion(in: text, at: 4, unit: "    ") == "    ")
        #expect(CodeLineEditing.tabInsertion(in: text, at: 2, unit: "\t") == "\t")
    }

    @Test func indentationDetection() {
        #expect(CodeIndentation.detect(in: "a\n  b\n    c\n") == .spaces(2))
        #expect(CodeIndentation.detect(in: "a\n\tb\n\t\tc\n    d") == .tabs)
        #expect(CodeIndentation.detect(in: "a\n b\nc") == nil)
        #expect(CodeIndentation.detect(in: "") == nil)
        #expect(CodeIndentation.detect(in: "x\n            y") == .spaces(8))
        #expect(CodeIndentation.spaces(2).unit(in: "", near: 0) == "  ")
        #expect(CodeIndentation.tabs.unit(in: "    a", near: 0) == "\t")
        #expect(CodeIndentation.automatic.unit(in: "a\n  b", near: 0) == "  ")
        #expect(CodeIndentation.spaces(20).unit(in: "", near: 0) == String(repeating: " ", count: 8))
    }

    // MARK: Occurrences

    @Test func anEmptySelectionSelectsTheWord() {
        let (text, ranges) = parseMany("let co|unt_2 = 1")
        #expect(CodeLineEditing.nextOccurrence(in: text, selections: ranges) == text.range(of: "count_2"))
        let (space, between) = parseMany("a | b")
        #expect(CodeLineEditing.nextOccurrence(in: space, selections: between) == nil)
    }

    @Test func findsTheNextWholeWordAndWrapsAround() {
        let (text, ranges) = parseMany("item items «item» item")
        #expect(CodeLineEditing.nextOccurrence(in: text, selections: ranges) == NSRange(location: 16, length: 4))
        let all = ranges + [NSRange(location: 16, length: 4)]
        #expect(CodeLineEditing.nextOccurrence(in: text, selections: all) == NSRange(location: 0, length: 4))
        let every = all + [NSRange(location: 0, length: 4)]
        #expect(CodeLineEditing.nextOccurrence(in: text, selections: every) == nil)
    }

    @Test func partialSelectionsMatchInsideWords() {
        let (text, ranges) = parseMany("«it»em items")
        #expect(CodeLineEditing.nextOccurrence(in: text, selections: ranges) == NSRange(location: 5, length: 2))
    }

    @Test func allOccurrencesOfAWord() {
        let text = "a ab a\na" as NSString
        #expect(CodeLineEditing.allOccurrences(in: text, of: NSRange(location: 0, length: 1)) == [
            NSRange(location: 0, length: 1), NSRange(location: 5, length: 1), NSRange(location: 7, length: 1),
        ])
        #expect(CodeLineEditing.allOccurrences(in: text, of: NSRange(location: 0, length: 0)).isEmpty)
    }

    // MARK: Several selections

    @Test func typingReplacesEverySelection() {
        let (text, ranges) = parseMany("«foo»(«foo») + «foo»")
        #expect(applyMany(CodeLineEditing.replace(ranges, in: text, with: "bar"), to: text) == "bar|(bar|) + bar|")
        let (carets, points) = parseMany("a| b| c|")
        #expect(applyMany(CodeLineEditing.replace(points, in: carets, with: "!"), to: carets) == "a!| b!| c!|")
    }

    @Test func deleteRemovesSelectionsOrTheCharacterBefore() {
        let (text, ranges) = parseMany("ab| cd| |e")
        #expect(applyMany(CodeLineEditing.deleteBackward(ranges, in: text), to: text) == "a| c||e")
        let (selected, selections) = parseMany("«x»1«x»2")
        #expect(applyMany(CodeLineEditing.deleteBackward(selections, in: selected), to: selected) == "|1|2")
        let (start, atStart) = parseMany("|ab")
        #expect(CodeLineEditing.deleteBackward(atStart, in: start) == nil)
        let (emoji, afterEmoji) = parseMany("a👍|")
        #expect(applyMany(CodeLineEditing.deleteBackward(afterEmoji, in: emoji), to: emoji) == "a|")
    }
}
