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
        let (text, stops) = parse(snippet)
        var ranges = stops.map(\.range)
        if ranges.isEmpty { ranges = [NSRange(location: (text as NSString).length, length: 0)] }
        return (text, ranges)
    }

    /// A snippet's text, the ranges of its tab stops in tab-stop order
    /// without the final position, and the final position: `$0`, or the end
    /// of the text when the snippet has no `$0`.
    public struct Expansion: Hashable, Sendable {
        /// The text the snippet inserts.
        public var text: String
        /// The UTF-16 ranges of the tab stops `$1`, `$2`, … in order,
        /// relative to the start of ``text``.
        public var stops: [NSRange]
        /// Where the insertion point goes after the last tab stop.
        public var exit: NSRange

        /// The tab stops of this expansion after inserting ``text`` at the
        /// UTF-16 offset `location`, or `nil` when it has none to visit.
        public func session(insertedAt location: Int) -> CodeSnippetSession? {
            CodeSnippetSession(
                stops: stops.map { NSRange(location: $0.location + location, length: $0.length) },
                exit: NSRange(location: exit.location + location, length: exit.length)
            )
        }
    }

    /// Expands a snippet, separating its final position from its tab stops.
    public static func expansion(of snippet: String) -> Expansion {
        let (text, stops) = parse(snippet)
        if let last = stops.last, last.number == 0 {
            return Expansion(text: text, stops: stops.dropLast().map(\.range), exit: last.range)
        }
        return Expansion(text: text, stops: stops.map(\.range), exit: NSRange(location: (text as NSString).length, length: 0))
    }

    /// The text and the tab stops with their numbers, in tab-stop order with
    /// `$0` last.
    private static func parse(_ snippet: String) -> (text: String, stops: [(number: Int, range: NSRange)]) {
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
                    let placeholder = rest.first == ":" ? parse(String(rest.dropFirst())).text : ""
                    let start = length()
                    text += placeholder
                    stops.append((number, NSRange(location: start, length: length() - start)))
                } else {
                    // A variable such as ${TM_SELECTED_TEXT:default}: keep its default.
                    if let colon = body.firstIndex(of: ":") { text += parse(String(body[body.index(after: colon)...])).text }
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
        return (text, ordered.compactMap { seen.insert($0.element.number).inserted ? $0.element : nil })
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

/// The tab stops of an inserted snippet, which an editor visits with Tab
/// and Shift-Tab.
///
/// Editors start one after inserting a snippet, select ``current``, and
/// report every edit with ``edit(range:changeInLength:)``, which moves the
/// stops after it and grows or shrinks the stop being typed in. ``next()``
/// returns the next stop, and finally the snippet's exit, which ends the
/// session. An edit outside the current stop ends it too.
public struct CodeSnippetSession: Hashable, Sendable {
    /// The UTF-16 ranges of the tab stops in the text, in tab-stop order.
    public private(set) var stops: [NSRange]
    /// Where the insertion point goes after the last tab stop.
    public private(set) var exit: NSRange
    /// The index of the current stop in ``stops``.
    public private(set) var index = 0

    /// Creates a session at the first of `stops`, or returns `nil` when
    /// there are none.
    public init?(stops: [NSRange], exit: NSRange) {
        guard !stops.isEmpty else { return nil }
        self.stops = stops
        self.exit = exit
    }

    /// The range of the current stop, to select.
    public var current: NSRange { stops[index] }

    /// Whether `range` lies within the snippet, between its first and last
    /// position; editors end the session when the selection leaves it.
    public func contains(_ range: NSRange) -> Bool {
        let all = stops + [exit]
        let start = all.map(\.location).min() ?? 0
        let end = all.map(NSMaxRange).max() ?? 0
        return range.location >= start && NSMaxRange(range) <= end
    }

    /// Moves to the next stop and returns its range, or returns the exit
    /// after the last stop; `isFinished` is then true.
    public mutating func next() -> NSRange {
        guard index + 1 < stops.count else {
            isFinished = true
            return exit
        }
        index += 1
        return stops[index]
    }

    /// Moves to the previous stop and returns its range, or `nil` at the
    /// first stop.
    public mutating func previous() -> NSRange? {
        guard index > 0 else { return nil }
        index -= 1
        return stops[index]
    }

    /// Whether ``next()`` went past the last stop.
    public private(set) var isFinished = false

    /// Updates the stops after an edit, given as the edited range in the new
    /// text and the change in length, as `NSTextStorage` reports it. Returns
    /// `false`, and finishes the session, when the edit isn't inside the
    /// current stop.
    @discardableResult
    public mutating func edit(range: NSRange, changeInLength delta: Int) -> Bool {
        let replaced = NSRange(location: range.location, length: range.length - delta)
        let stop = stops[index]
        guard !isFinished, replaced.length >= 0, replaced.location >= stop.location,
              NSMaxRange(replaced) <= NSMaxRange(stop) else {
            isFinished = true
            return false
        }
        let end = NSMaxRange(stop)
        func shifted(_ other: NSRange) -> NSRange {
            other.location >= end ? NSRange(location: other.location + delta, length: other.length) : other
        }
        for i in stops.indices where i != index { stops[i] = shifted(stops[i]) }
        exit = shifted(exit)
        stops[index].length += delta
        return true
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

    /// The tab stops that Tab visits after ``accept(insertionPoint:)``
    /// inserted the selected candidate, or `nil` when it isn't a snippet
    /// with tab stops.
    public func acceptedSnippet() -> CodeSnippetSession? {
        guard let candidate = selected, candidate.isSnippet else { return nil }
        return CodeSnippet.expansion(of: candidate.insertText).session(insertedAt: candidate.range.location)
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
