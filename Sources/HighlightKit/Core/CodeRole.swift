public import Foundation

/// A small, closed set of semantic roles that every highlight scope reduces to.
///
/// Grammars emit an open set of highlight.js scope names (`title.function`,
/// `selector-tag`, `meta.prompt`, …). Renderers that must look the same in
/// several output formats — CSS, attributed strings, SwiftUI, a typesetting
/// system — are easier to keep consistent when they style a fixed list of
/// roles instead of every raw scope. ``CodeRole`` is that list, and
/// ``CodeRole/scopeTable`` is the one canonical scope → role table that the
/// library's own outputs use.
///
/// ## Reduction rule
///
/// A token's role is found the same way `HighlightTheme.style(forScope:)`
/// resolves a style in `SwiftHighlightApple`:
///
/// 1. Start with the token's innermost scope.
/// 2. Look the scope up in ``scopeTable``. If it is missing, drop the last
///    dot component and try again (`title.function.invoke` →
///    `title.function` → `title`).
/// 3. If no dot ancestor matches, repeat with the next outer scope.
/// 4. If no scope matches at all, the role is ``plain``.
///
/// A scope that the table maps to ``plain`` (for example `subst` or `params`)
/// stops the search, so interpolated code inside a string isn't coloured as
/// a string.
///
/// ```swift
/// let code = "let n = 1"
/// let result = try Highlighter().highlightStrict(code, as: "swift")
/// for run in result.roleRuns() {
///     print(run.range, run.role) // keyword, operator, number
/// }
/// ```
public enum CodeRole: String, CaseIterable, Sendable, Hashable {
    /// Reserved words and language-defined names such as `self`.
    case keyword
    /// String, character, and verbatim-text literals.
    case string
    /// Comments.
    case comment
    /// Numeric literals.
    case number
    /// Language literals such as `true`, `false`, and `nil`.
    case literal
    /// Type names, class titles, and built-in library names.
    case type
    /// Function and method names at declarations and calls.
    case function
    /// Other declared names (`title` without a more specific kind).
    case title
    /// Variables and properties.
    case variable
    /// Named constants.
    case constant
    /// Attributes, properties, and CSS selector attributes.
    case attribute
    /// Markup tags and tag names.
    case tag
    /// Preprocessor directives, annotations, and prompts.
    case meta
    /// Operators.
    case `operator`
    /// Punctuation and list bullets.
    case punctuation
    /// Regular-expression literals.
    case regexp
    /// Symbols and atoms.
    case symbol
    /// Inserted lines in a diff.
    case addition
    /// Removed lines in a diff.
    case deletion
    /// Markup headings.
    case section
    /// Emphasized (italic) markup text.
    case emphasis
    /// Strong (bold) markup text.
    case strong
    /// Links and URLs.
    case link
    /// Quotations and block quotes.
    case quote
    /// Text without a role. Renderers use their base text style.
    case plain

    /// The canonical scope → role table.
    ///
    /// Keys are full scope names. A scope that isn't a key resolves through
    /// its dot ancestors and then the token's outer scopes, as described in
    /// the ``CodeRole`` overview. The table covers every standard
    /// highlight.js scope and the non-standard scopes that bundled grammars
    /// emit.
    ///
    /// | Scope | Role |
    /// |---|---|
    /// | `keyword`, `doctag`, `variable.language`, `template-tag` | ``keyword`` |
    /// | `string`, `char.escape`, `character`, `meta.string`, `code`, `formula` | ``string`` |
    /// | `comment` | ``comment`` |
    /// | `number`, `numbers` | ``number`` |
    /// | `literal` | ``literal`` |
    /// | `type`, `built_in`, `title.class`, `title.class.inherited` | ``type`` |
    /// | `title.function`, `title.function.invoke` | ``function`` |
    /// | `title` | ``title`` |
    /// | `variable`, `template-variable` | ``variable`` |
    /// | `variable.constant` | ``constant`` |
    /// | `attr`, `attribute`, `property`, `selector-attr`, `selector-class`, `selector-id` | ``attribute`` |
    /// | `tag`, `name`, `selector-tag`, `selector-pseudo` | ``tag`` |
    /// | `meta`, `meta.prompt` | ``meta`` |
    /// | `operator` | ``operator`` |
    /// | `punctuation`, `bullet` | ``punctuation`` |
    /// | `regexp`, `regex` | ``regexp`` |
    /// | `symbol` | ``symbol`` |
    /// | `addition` | ``addition`` |
    /// | `deletion` | ``deletion`` |
    /// | `section` | ``section`` |
    /// | `emphasis` | ``emphasis`` |
    /// | `strong` | ``strong`` |
    /// | `link` | ``link`` |
    /// | `quote` | ``quote`` |
    /// | `subst`, `params`, `function`, `class` | ``plain`` |
    ///
    /// `function` and `class` are highlight.js container scopes around a
    /// whole declaration; their uncovered text is plain, while the names
    /// inside them carry `title.function` or `title.class`.
    public static let scopeTable: [String: CodeRole] = [
        "keyword": .keyword,
        "doctag": .keyword,
        "variable.language": .keyword,
        "template-tag": .keyword,

        "string": .string,
        "char.escape": .string,
        "character": .string,
        "meta.string": .string,
        "code": .string,
        "formula": .string,

        "comment": .comment,
        "number": .number,
        "numbers": .number,
        "literal": .literal,

        "type": .type,
        "built_in": .type,
        "title.class": .type,
        "title.class.inherited": .type,

        "title.function": .function,
        "title.function.invoke": .function,
        "title": .title,

        "variable": .variable,
        "template-variable": .variable,
        "variable.constant": .constant,

        "attr": .attribute,
        "attribute": .attribute,
        "property": .attribute,
        "selector-attr": .attribute,
        "selector-class": .attribute,
        "selector-id": .attribute,

        "tag": .tag,
        "name": .tag,
        "selector-tag": .tag,
        "selector-pseudo": .tag,

        "meta": .meta,
        "meta.prompt": .meta,

        "operator": .operator,
        "punctuation": .punctuation,
        "bullet": .punctuation,
        "regexp": .regexp,
        "regex": .regexp,
        "symbol": .symbol,

        "addition": .addition,
        "deletion": .deletion,

        "section": .section,
        "emphasis": .emphasis,
        "strong": .strong,
        "link": .link,
        "quote": .quote,

        "subst": .plain,
        "params": .plain,
        "function": .plain,
        "class": .plain,
    ]

    /// Resolves one scope through its dot ancestors.
    ///
    /// - Parameter scope: A scope name such as `title.function.invoke`.
    /// - Returns: The role of the most specific matching table entry, or
    ///   `nil` when neither the scope nor any dot ancestor is in
    ///   ``scopeTable``.
    public static func role(forScope scope: String) -> CodeRole? {
        var name = Substring(scope)
        while true {
            if let role = scopeTable[String(name)] { return role }
            guard let dot = name.lastIndex(of: ".") else { return nil }
            name = name[..<dot]
        }
    }

    /// Resolves a token's scope stack, innermost scope first.
    ///
    /// - Parameter scopes: Scope names from outermost to innermost, as
    ///   carried by ``HighlightToken/scopes``.
    /// - Returns: The first role found, or ``plain`` when no scope matches.
    public static func role(forScopes scopes: [String]) -> CodeRole {
        for scope in scopes.reversed() {
            if let role = role(forScope: scope) { return role }
        }
        return .plain
    }
}

extension HighlightToken {
    /// The token's semantic role under the canonical ``CodeRole/scopeTable``.
    public var role: CodeRole { CodeRole.role(forScopes: scopes) }
}

extension HighlightResult {
    /// Reduces the result's tokens to semantic role runs.
    ///
    /// Each token's role comes from ``CodeRole/role(forScopes:)``. Runs whose
    /// role is ``CodeRole/plain`` are omitted, and adjacent runs with the
    /// same role are merged, so the output is the smallest ordered,
    /// non-overlapping list that describes the colouring. Text not covered
    /// by a run is plain.
    ///
    /// Ranges are UTF-16 ranges into the highlighted source, like
    /// ``HighlightToken/range``.
    ///
    /// - Returns: Role runs ordered by location.
    public func roleRuns() -> [(range: NSRange, role: CodeRole)] {
        CodeRole.runs(for: tokens)
    }
}

extension CodeRole {
    static func runs(for tokens: [HighlightToken]) -> [(range: NSRange, role: CodeRole)] {
        var runs: [(range: NSRange, role: CodeRole)] = []
        runs.reserveCapacity(tokens.count)
        for token in tokens {
            let role = token.role
            guard role != .plain else { continue }
            if let last = runs.last, last.role == role,
               last.range.location + last.range.length == token.range.location {
                runs[runs.count - 1].range.length += token.range.length
            } else {
                runs.append((token.range, role))
            }
        }
        return runs
    }
}
