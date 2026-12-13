import Foundation
import Testing
@testable import SwiftHighlight

@Suite("Code line editing")
struct CodeLineEditingTests {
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

    private func apply(_ edit: CodeBrackets.Edit, to text: NSString) -> String {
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

    private func toggle(_ marked: String, _ style: CodeLineEditing.CommentStyle = .line("//")) -> String {
        let (text, selection) = parse(marked)
        return apply(CodeLineEditing.toggleComment(in: text, selection: selection, style: style), to: text)
    }

    // MARK: Comments

    @Test func commentsTheCurrentLine() {
        #expect(toggle("a\nlet b| = 1\nc") == "a\n// let b| = 1\nc")
        #expect(toggle("a\n// let b| = 1\nc") == "a\nlet b| = 1\nc")
        #expect(toggle("    x()|") == "    // x()|")
        #expect(toggle("    //x()|") == "    x()|")
    }

    @Test func commentsSelectedLinesAtTheSmallestIndentation() {
        let before = "func f() {\n«    if x {\n        y()\n\n    }»\n}"
        let after = "func f() {\n«    // if x {\n    //     y()\n\n    // }»\n}"
        #expect(toggle(before) == after)
        // Toggling again restores the lines.
        #expect(toggle(after) == before)
    }

    @Test func mixedLinesAreCommentedRatherThanUncommented() {
        #expect(toggle("«// a\nb»") == "«// // a\n// b»")
    }

    @Test func aSelectionEndingAtALineStartLeavesThatLine() {
        #expect(toggle("«a\n»b") == "«// a\n»b")
    }

    @Test func blankBlocksStayUnchanged() {
        #expect(toggle("  |  ") == "  |  ")
        #expect(toggle("|") == "|")
    }

    @Test func otherLinePrefixes() {
        #expect(toggle("print(1)|", .line("#")) == "# print(1)|")
        #expect(toggle("-- select|", .line("--")) == "select|")
    }

    @Test func blockComments() {
        let style = CodeLineEditing.CommentStyle.block(open: "<!--", close: "-->")
        #expect(toggle("  «<p>\n  </p>»", style) == "  «<!-- <p>\n  </p> -->»")
        #expect(toggle("  «<!-- <p>\n  </p> -->»", style) == "  «<p>\n  </p>»")
        // An insertion point at the end of the line ends up after the comment.
        #expect(toggle("a { color: red; }|", .block(open: "/*", close: "*/")) == "/* a { color: red; } */|")
    }

    @Test func commentStylesCoverTheCatalog() {
        #expect(CodeLineEditing.commentStyle(for: "swift") == .line("//"))
        #expect(CodeLineEditing.commentStyle(for: "python") == .line("#"))
        #expect(CodeLineEditing.commentStyle(for: "sql") == .line("--"))
        #expect(CodeLineEditing.commentStyle(for: "typst") == .line("//"))
        #expect(CodeLineEditing.commentStyle(for: "css") == .block(open: "/*", close: "*/"))
        #expect(CodeLineEditing.commentStyle(for: "json") == nil)
        // Every name in the tables is a bundled language's canonical name.
        for language in CodeLineEditing.languagesWithComments {
            #expect(Highlighter.shared.canonicalLanguageName(for: language) == language, "\(language)")
        }
    }

    // MARK: Indentation

    @Test func indentsAndOutdentsSelectedLines() {
        let (text, selection) = parse("«a\n\n  b»\nc")
        let indented = CodeLineEditing.indent(in: text, selection: selection, unit: "    ")
        #expect(apply(indented, to: text) == "«    a\n\n      b»\nc")
        let (again, again2) = parse("«    a\n\n      b»\nc")
        let outdented = CodeLineEditing.outdent(in: again, selection: again2, unit: "    ")
        #expect(apply(outdented, to: again) == "«a\n\n  b»\nc")
    }

    @Test func theCaretKeepsItsPlaceInTheText() {
        let (text, selection) = parse("    let |a")
        #expect(apply(CodeLineEditing.indent(in: text, selection: selection, unit: "\t"), to: text) == "\t    let |a")
        #expect(apply(CodeLineEditing.outdent(in: text, selection: selection, unit: "    "), to: text) == "let |a")
        let (shallow, inside) = parse("  |  x")
        #expect(apply(CodeLineEditing.outdent(in: shallow, selection: inside, unit: "    "), to: shallow) == "|x")
    }

    @Test func repeatedCommandsKeepTheSelectionOnTheSameText() {
        var text = "func f() {\n  if x {\n    y()\n  }\n  let a = 1\n  let b = 2\n}" as NSString
        var selection = text.range(of: "let a = 1\n  let b = 2")
        func run(_ edit: CodeBrackets.Edit) {
            let result = text.mutableCopy() as! NSMutableString
            result.replaceCharacters(in: edit.range, with: edit.replacement)
            text = result
            selection = edit.selection
        }
        let unit = CodeLineEditing.indentationUnit(in: text, near: selection.location)
        #expect(unit == "  ")
        run(CodeLineEditing.toggleComment(in: text, selection: selection, style: .line("//")))
        // The selection keeps starting at the same text, after the new "// ".
        #expect(text.substring(with: selection) == "let a = 1\n  // let b = 2")
        run(CodeLineEditing.toggleComment(in: text, selection: selection, style: .line("//")))
        run(CodeLineEditing.indent(in: text, selection: selection, unit: unit))
        #expect(text.substring(with: selection) == "let a = 1\n    let b = 2")
        run(CodeLineEditing.outdent(in: text, selection: selection, unit: unit))
        #expect(text as String == "func f() {\n  if x {\n    y()\n  }\n  let a = 1\n  let b = 2\n}")
        #expect(text.substring(with: selection) == "let a = 1\n  let b = 2")
    }

    @Test func outdentRemovesATabOrUpToOneUnitOfSpaces() {
        let (text, selection) = parse("«\tx\n  y\n      z»")
        #expect(apply(CodeLineEditing.outdent(in: text, selection: selection, unit: "    "), to: text) == "«x\ny\n  z»")
    }

    @Test func detectsTheIndentationUnit() {
        #expect(CodeLineEditing.indentationUnit(in: "a\n\tb\n|" as NSString, near: 0) == "\t")
        #expect(CodeLineEditing.indentationUnit(in: "a {\n  b {\n    c\n  }\n}" as NSString, near: 0) == "  ")
        #expect(CodeLineEditing.indentationUnit(in: "a {\n    b\n}" as NSString, near: 0) == "    ")
        #expect(CodeLineEditing.indentationUnit(in: "flat\ntext" as NSString, near: 0) == "    ")
    }
}
