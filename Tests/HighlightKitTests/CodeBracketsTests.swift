import Foundation
import Testing
@testable import SwiftHighlight

@Suite("Code brackets")
struct CodeBracketsTests {
    /// Text with `|` marking the insertion point, or `«` and `»` around a
    /// selection.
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

    /// Applies an edit and marks the resulting selection.
    private func apply(_ edit: CodeBrackets.Edit?, to text: NSString, typed: String? = nil, selection: NSRange) -> String {
        let result: NSMutableString
        let newSelection: NSRange
        if let edit {
            result = text.mutableCopy() as! NSMutableString
            result.replaceCharacters(in: edit.range, with: edit.replacement)
            newSelection = edit.selection
        } else {
            result = text.mutableCopy() as! NSMutableString
            let insertion = typed ?? ""
            result.replaceCharacters(in: selection, with: insertion)
            newSelection = NSRange(location: selection.location + insertion.utf16.count, length: 0)
        }
        if newSelection.length > 0 {
            result.insert("»", at: NSMaxRange(newSelection))
            result.insert("«", at: newSelection.location)
        } else {
            result.insert("|", at: newSelection.location)
        }
        return result as String
    }

    private func type(_ typed: String, _ marked: String, exclusions: CodeBrackets.Exclusions = .none) -> String {
        let (text, selection) = parse(marked)
        let edit = CodeBrackets.typing(typed, in: text, selection: selection, exclusions: exclusions)
        return apply(edit, to: text, typed: typed, selection: selection)
    }

    // MARK: Typing

    @Test(arguments: [
        ("(", "foo|", "foo(|)"),
        ("[", "|", "[|]"),
        ("{", "if x |\n", "if x {|}\n"),
        ("(", "call(|)", "call((|))"),
        ("(", "|value", "(|value"),         // a word follows: no partner
        ("\"", "let s = |", "let s = \"|\""),
        ("\"", "word|", "word\"|"),          // after a word: no partner
        ("'", "don|", "don'|"),              // apostrophe
        ("'", "x = |", "x = '|'"),
        ("`", "|", "`|`"),
    ])
    func closesBracketsAndQuotes(_ typed: String, _ before: String, _ after: String) {
        #expect(type(typed, before) == after)
    }

    @Test(arguments: [
        (")", "foo(|)", "foo()|"),
        ("]", "[1|]", "[1]|"),
        ("\"", "\"abc|\"", "\"abc\"|"),
        (")", "foo|", "foo)|"),             // nothing to type over
    ])
    func typesOverClosingCharacters(_ typed: String, _ before: String, _ after: String) {
        #expect(type(typed, before) == after)
    }

    @Test(arguments: [
        ("(", "«value»", "(«value»)"),
        ("\"", "x = «name»;", "x = \"«name»\";"),
        ("{", "«a\nb»", "{«a\nb»}"),
    ])
    func wrapsSelections(_ typed: String, _ before: String, _ after: String) {
        #expect(type(typed, before) == after)
    }

    @Test func charactersThatArentBracketsAreLeftAlone() {
        let (text, selection) = parse("a|")
        #expect(CodeBrackets.typing("b", in: text, selection: selection) == nil)
        #expect(CodeBrackets.typing("((", in: text, selection: selection) == nil)
    }

    @Test func stringsAndCommentsStayLiteral() {
        // "a (|b" is a string from offset 0 to 6.
        let exclusions = CodeBrackets.Exclusions(ranges: [NSRange(location: 0, length: 6)])
        #expect(type("(", "\"a |b\"", exclusions: exclusions) == "\"a (|b\"")
        #expect(type("'", "\"don|\"", exclusions: exclusions) == "\"don'|\"")
        // Typing over the closing quote still works inside the string.
        #expect(type("\"", "\"abcd|\"", exclusions: exclusions) == "\"abcd\"|")
    }

    // MARK: Deleting

    @Test(arguments: [
        ("(|)", "|"), ("foo[|]", "foo|"), ("\"|\"", "|"), ("{ |}", nil), ("(|x)", nil), ("|", nil),
    ] as [(String, String?)])
    func deletesEmptyPairs(_ before: String, _ after: String?) {
        let (text, selection) = parse(before)
        let edit = CodeBrackets.deletingBackward(in: text, selection: selection)
        if let after {
            #expect(apply(edit, to: text, selection: selection) == after)
        } else {
            #expect(edit == nil)
        }
    }

    // MARK: Line breaks

    private func newline(_ marked: String) -> String {
        let (text, selection) = parse(marked)
        let indentation = CodeBrackets.indentation(in: text, at: selection.location)
        let edit = CodeBrackets.newline(
            in: text, selection: selection, indentation: indentation,
            unit: CodeBrackets.indentationUnit(for: indentation)
        )
        return apply(edit, to: text, selection: selection)
    }

    @Test func newlinesKeepIndentation() {
        #expect(newline("    let a = 1|") == "    let a = 1\n    |")
        #expect(newline("\tx|") == "\tx\n\t|")
    }

    @Test func newlinesIndentAfterOpeningBrackets() {
        #expect(newline("func f() {|") == "func f() {\n    |")
        #expect(newline("    call( |") == "    call( \n        |")
        #expect(newline("\tif x {|") == "\tif x {\n\t\t|")
    }

    @Test func newlinesBetweenPairsOpenABlock() {
        #expect(newline("    func f() {|}") == "    func f() {\n        |\n    }")
        #expect(newline("[|]") == "[\n    |\n]")
    }

    // MARK: Matching

    private func match(_ marked: String, exclusions: CodeBrackets.Exclusions = .none) -> (Int, Int)? {
        let (text, selection) = parse(marked)
        return CodeBrackets.match(in: text, at: selection.location, exclusions: exclusions)
            .map { ($0.opening.location, $0.closing.location) }
    }

    @Test func matchesAroundTheInsertionPoint() throws {
        // f ( a [ 0 ] )
        // 0 1 2 3 4 5 6
        #expect(try #require(match("f(a[0])|")) == (1, 6))   // closer before the caret
        #expect(try #require(match("f|(a[0])")) == (1, 6))   // opener after it
        #expect(try #require(match("f(|a[0])")) == (1, 6))   // opener before it
        #expect(try #require(match("f(a[0]|)")) == (3, 5))   // closer before wins over the one after
        #expect(match("f(a|b)") == nil)
    }

    @Test func nestingAndOtherKindsAreHandled() throws {
        #expect(try #require(match("{ ( { } ) }|")) == (0, 10))
        #expect(try #require(match("|(a[b]c)")) == (0, 6))    // other kinds inside don't count
        #expect(match("(((|") == nil)
    }

    @Test func bracketsInStringsAndCommentsAreSkipped() throws {
        // f("(") — the string is offsets 2 to 4.
        let exclusions = CodeBrackets.Exclusions(ranges: [NSRange(location: 2, length: 3)])
        #expect(try #require(match("f(\"(\")|", exclusions: exclusions)) == (1, 5))
        // A bracket inside the string itself doesn't match.
        #expect(match("f(\"(|\")", exclusions: exclusions) == nil)
    }

    @Test func searchesStopAtTheLimit() {
        let text = ("(" + String(repeating: "x", count: 100) + ")") as NSString
        #expect(CodeBrackets.match(in: text, at: 0, limit: 50) == nil)
        #expect(CodeBrackets.match(in: text, at: 0, limit: 200) != nil)
    }

    // MARK: Exclusions from highlighting

    @Test func exclusionsComeFromStringAndCommentTokens() throws {
        let source = "let s = \"a(\\(x))b\" // (\nf()"
        var document = IncrementalHighlighter(language: "swift", source: source)
        _ = document.highlightPendingLines(in: source)
        let text = source as NSString
        let exclusions = CodeBrackets.Exclusions(document: document, in: NSRange(location: 0, length: text.length))
        let quote = text.range(of: "\"").location
        #expect(exclusions.contains(quote))                                   // the string
        #expect(exclusions.contains(text.range(of: "a(").location + 1))       // "(" inside it
        #expect(!exclusions.contains(text.range(of: "x").location))           // interpolation is code
        #expect(exclusions.contains(text.range(of: "// (").location + 3))     // comment
        #expect(!exclusions.contains(text.range(of: "f()").location + 1))     // code
    }

    @Test func literalScopes() {
        #expect(CodeBrackets.Exclusions.isLiteral(["string"]))
        #expect(CodeBrackets.Exclusions.isLiteral(["comment", "doctag"]))
        #expect(!CodeBrackets.Exclusions.isLiteral(["string", "subst"]))
        #expect(CodeBrackets.Exclusions.isLiteral(["string", "subst", "string"]))
        #expect(!CodeBrackets.Exclusions.isLiteral(["keyword"]))
    }
}
