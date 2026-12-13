public import Foundation

/// A completion candidate offered at the insertion point, such as a language
/// server's completion item.
public struct CodeCompletion: Hashable, Sendable {
    /// What a candidate stands for; editors show it as a small symbol.
    public enum Kind: String, Hashable, Sendable, CaseIterable {
        /// A keyword of the language.
        case keyword
        /// A template with placeholders.
        case snippet
        /// A function.
        case function
        /// A method of a type.
        case method
        /// A variable.
        case variable
        /// A parameter or argument name.
        case parameter
        /// A property or field.
        case property
        /// A constant or enumeration case.
        case constant
        /// A type.
        case type
        /// A module or package.
        case module
        /// A file path.
        case file
        /// A reference, such as a label.
        case reference
        /// A symbol or character.
        case symbol
        /// A color value.
        case color
        /// Plain text.
        case text
    }

    /// The text shown in the list.
    public var label: String
    /// A short description shown next to the label, or `nil`.
    public var detail: String?
    /// What the candidate stands for, or `nil`.
    public var kind: Kind?
    /// The UTF-16 range the candidate replaces, ending at the insertion
    /// point when it was requested. Typing more extends it to the new
    /// insertion point.
    public var range: NSRange
    /// The text to insert. With ``isSnippet``, it uses snippet syntax:
    /// `$1`, `${1:placeholder}` and `$0` (see ``CodeSnippet``).
    public var insertText: String
    /// Whether ``insertText`` is a snippet.
    public var isSnippet: Bool
    /// The text matched against what was typed; defaults to ``label``.
    public var filterText: String

    /// Creates a candidate.
    public init(
        label: String,
        detail: String? = nil,
        kind: Kind? = nil,
        range: NSRange,
        insertText: String? = nil,
        isSnippet: Bool = false,
        filterText: String? = nil
    ) {
        self.label = label
        self.detail = detail
        self.kind = kind
        self.range = range
        self.insertText = insertText ?? label
        self.isSnippet = isSnippet
        self.filterText = filterText ?? label
    }
}

/// Why completions are requested.
public enum CodeCompletionTrigger: Hashable, Sendable {
    /// The person asked for them, for example with Control-Space or Escape.
    case invoked
    /// A trigger character was typed.
    case character(Character)
    /// Typing continued while the list was open.
    case typing
}

/// Hover information for a range of code, such as a language server's hover.
public struct CodeHover: Hashable, Sendable {
    /// The text to show, in Markdown.
    public var markdown: String
    /// The UTF-16 range the information is about, or `nil`.
    public var range: NSRange?

    /// Creates hover information.
    public init(markdown: String, range: NSRange? = nil) {
        self.markdown = markdown
        self.range = range
    }
}

/// Expands completion snippets.
///
/// Supports the common subset of the Language Server Protocol's snippet
/// syntax: tab stops `$1` and `${1}`, placeholders `${1:text}`, the final
/// position `$0`, and `\$`, `\}` and `\\` escapes. Choices and variables are
/// inserted as plain text.
public enum CodeSnippet {
    /// The text a snippet inserts and the UTF-16 ranges of its tab stops,
    /// relative to the start of the text, in tab-stop order with `$0` last.
    /// Without tab stops, the insertion point goes to the end.
    public static func expand(_ snippet: String) -> (text: String, stops: [NSRange]) {
        var text = ""
        var stops: [(number: Int, range: NSRange)] = []
        var index = snippet.startIndex
        func length() -> Int { (text as NSString).length }
        while index < snippet.endIndex {
            let character = snippet[index]
            if character == "\\", let next = snippet.index(index, offsetBy: 1, limitedBy: snippet.endIndex),
               next < snippet.endIndex, "$}\\".contains(snippet[next]) {
                text.append(snippet[next])
                index = snippet.index(after: next)
                continue
            }
            guard character == "$" else {
                text.append(character)
                index = snippet.index(after: index)
                continue
            }
            var cursor = snippet.index(after: index)
            if cursor < snippet.endIndex, snippet[cursor].isNumber {
                var digits = ""
                while cursor < snippet.endIndex, snippet[cursor].isNumber {
                    digits.append(snippet[cursor])
                    cursor = snippet.index(after: cursor)
                }
                stops.append((Int(digits) ?? 0, NSRange(location: length(), length: 0)))
                index = cursor
            } else if cursor < snippet.endIndex, snippet[cursor] == "{",
                      let close = closingBrace(in: snippet, after: cursor) {
                let body = snippet[snippet.index(after: cursor)..<close]
                let digits = body.prefix { $0.isNumber }
                if let number = Int(digits) {
                    let rest = body.dropFirst(digits.count)
                    let placeholder = rest.first == ":" ? expand(String(rest.dropFirst())).text : ""
                    let start = length()
                    text += placeholder
                    stops.append((number, NSRange(location: start, length: length() - start)))
                } else {
                    // A variable such as ${TM_SELECTED_TEXT:default}: keep its default.
                    if let colon = body.firstIndex(of: ":") { text += expand(String(body[body.index(after: colon)...])).text }
                }
                index = snippet.index(after: close)
            } else {
                text.append(character)
                index = cursor
            }
        }
        let ordered = stops.enumerated().sorted { a, b in
            let (x, y) = (a.element.number == 0 ? Int.max : a.element.number, b.element.number == 0 ? Int.max : b.element.number)
            return x == y ? a.offset < b.offset : x < y
        }
        // A number used twice is one stop; keep its first occurrence.
        var seen = Set<Int>()
        var ranges = ordered.compactMap { seen.insert($0.element.number).inserted ? $0.element.range : nil }
        if ranges.isEmpty { ranges = [NSRange(location: length(), length: 0)] }
        return (text, ranges)
    }

    private static func closingBrace(in snippet: String, after open: String.Index) -> String.Index? {
        var depth = 0
        var index = open
        while index < snippet.endIndex {
            switch snippet[index] {
            case "\\":
                index = snippet.index(after: index)
                if index == snippet.endIndex { return nil }
            case "{": depth += 1
            case "}":
                depth -= 1
                if depth == 0 { return index }
            default: break
            }
            index = snippet.index(after: index)
        }
        return nil
    }
}

/// The state of an open completion list: the candidates that match what
/// was typed, best first, and the selected one.
///
/// Editors keep one while the list is shown, call ``update(text:insertionPoint:)``
/// after each edit and ``accept(insertionPoint:)`` to insert the selected candidate.
public struct CodeCompletionList: Sendable {
    /// All candidates of the last request.
    public private(set) var candidates: [CodeCompletion]
    /// The candidates that match the typed prefix, best first.
    public private(set) var visible: [CodeCompletion]
    /// The index of the selected candidate in ``visible``.
    public private(set) var selection = 0
    /// The typed text the candidates are filtered by.
    public private(set) var prefix = ""

    /// Creates a list and filters it by the text before `insertionPoint`.
    public init(_ candidates: [CodeCompletion], text: String, insertionPoint: Int) {
        self.candidates = candidates
        visible = []
        update(text: text, insertionPoint: insertionPoint)
        selection = 0
    }

    /// The selected candidate, or `nil` when nothing matches.
    public var selected: CodeCompletion? {
        visible.indices.contains(selection) ? visible[selection] : nil
    }

    /// Refilters after an edit. Returns `false` when the list should close:
    /// the insertion point left the completed word or nothing matches.
    @discardableResult
    public mutating func update(text: String, insertionPoint: Int) -> Bool {
        guard let start = candidates.map(\.range.location).min(), insertionPoint >= start,
              insertionPoint <= (text as NSString).length else {
            visible = []
            return false
        }
        let typed = (text as NSString).substring(with: NSRange(location: start, length: insertionPoint - start))
        guard !typed.contains(where: \.isNewline) else {
            visible = []
            return false
        }
        prefix = typed
        let previous = selected
        visible = candidates
            .compactMap { candidate in Self.score(candidate.filterText, typed).map { (candidate, $0) } }
            .enumerated()
            .sorted { $0.element.1 == $1.element.1 ? $0.offset < $1.offset : $0.element.1 > $1.element.1 }
            .map(\.element.0)
        selection = previous.flatMap { visible.firstIndex(of: $0) } ?? 0
        return !visible.isEmpty
    }

    /// Selects the next or, for a negative `step`, the previous candidate,
    /// wrapping around.
    public mutating func move(by step: Int) {
        guard !visible.isEmpty else { return }
        selection = ((selection + step) % visible.count + visible.count) % visible.count
    }

    /// Selects a candidate by its index in ``visible``.
    public mutating func select(_ index: Int) {
        if visible.indices.contains(index) { selection = index }
    }

    /// The edit that inserts the selected candidate at `insertionPoint`:
    /// the range to replace, its replacement, and the tab stops of a
    /// snippet in the resulting text (the first one is the new selection).
    public func accept(insertionPoint: Int) -> (range: NSRange, replacement: String, stops: [NSRange])? {
        guard let candidate = selected else { return nil }
        let range = NSRange(location: candidate.range.location, length: max(insertionPoint, NSMaxRange(candidate.range)) - candidate.range.location)
        let (text, stops): (String, [NSRange])
        if candidate.isSnippet {
            (text, stops) = CodeSnippet.expand(candidate.insertText)
        } else {
            (text, stops) = (candidate.insertText, [NSRange(location: (candidate.insertText as NSString).length, length: 0)])
        }
        let shifted = stops.map { NSRange(location: $0.location + range.location, length: $0.length) }
        return (range, text, shifted)
    }

    /// How well `candidate` matches `typed`, or `nil` for no match: exact
    /// prefixes first, then case-insensitive prefixes, word-start matches
    /// and finally characters in order.
    static func score(_ candidate: String, _ typed: String) -> Int? {
        if typed.isEmpty { return 0 }
        if candidate.hasPrefix(typed) { return 4_000 - candidate.count }
        let lower = candidate.lowercased()
        let typedLower = typed.lowercased()
        if lower.hasPrefix(typedLower) { return 3_000 - candidate.count }
        if lower.contains(typedLower) { return 2_000 - candidate.count }
        var remaining = typedLower[...]
        for character in lower where character == remaining.first {
            remaining = remaining.dropFirst()
            if remaining.isEmpty { return 1_000 - candidate.count }
        }
        return nil
    }
}
