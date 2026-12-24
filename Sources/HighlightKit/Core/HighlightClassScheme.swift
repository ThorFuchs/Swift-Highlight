public import Foundation

/// Maps highlight.js scopes to the CSS class names of another highlighter's
/// stylesheets.
///
/// Tokens carry highlight.js scope names, and ``CodeRole`` reduces them to a
/// small set of roles for this library's own renderers. A class scheme serves
/// a different purpose: it lets output produced by Swift-Highlight reuse
/// stylesheets that were written for another highlighter. ``rouge`` maps to the
/// short token classes of Rouge and Pygments (`k`, `s`, `nf`, …), which the
/// syntax stylesheets of Jekyll themes target.
///
/// A scheme promises stylesheet compatibility, not token identity: the
/// grammars differ, so the same source can be split into different runs, and a
/// run can receive a sibling class (for example `s` where Rouge would write
/// `s2`). Each class the scheme uses is one that Rouge itself emits.
///
/// ## Resolution
///
/// A token's class is resolved with the rule of ``CodeRole``:
///
/// 1. Start with the token's innermost scope.
/// 2. Look the scope up in ``scopeClasses``. If it is missing, drop the last
///    dot component and try again (`title.function.invoke` →
///    `title.function` → `title`).
/// 3. If no dot ancestor matches, repeat with the next outer scope.
/// 4. If no scope matches at all, the token has no class.
///
/// A scope that maps to the empty string stops the search and leaves the text
/// without a class, the same way ``CodeRole/plain`` does.
///
/// ```swift
/// let code = "let n = 1"
/// let result = try Highlighter().highlightStrict(code, as: "swift")
/// for run in result.classRuns(.rouge) {
///     print(run.range, run.className) // k, o, mi
/// }
/// ```
public struct HighlightClassScheme: Sendable, Hashable {
    /// A short name that identifies the scheme, such as `rouge`.
    public let name: String
    /// The scope → class table. An empty class marks a scope as plain.
    public let scopeClasses: [String: String]

    /// Creates a scheme from a scope → class table.
    ///
    /// Keys are full highlight.js scope names. A class name is used as given;
    /// renderers that write HTML validate it. Map a scope to the empty string
    /// to leave its text without a class and stop the search.
    ///
    /// - Parameters:
    ///   - name: A short name that identifies the scheme.
    ///   - scopeClasses: The scope → class table.
    public init(name: String, scopeClasses: [String: String]) {
        self.name = name
        self.scopeClasses = scopeClasses
    }

    /// Resolves one scope through its dot ancestors.
    ///
    /// - Parameter scope: A scope name such as `title.function.invoke`.
    /// - Returns: The class of the most specific matching table entry (empty
    ///   for a plain scope), or `nil` when neither the scope nor any dot
    ///   ancestor is in ``scopeClasses``.
    public func className(forScope scope: String) -> String? {
        var name = Substring(scope)
        while true {
            if let className = scopeClasses[String(name)] { return className }
            guard let dot = name.lastIndex(of: ".") else { return nil }
            name = name[..<dot]
        }
    }

    /// Resolves a token's scope stack, innermost scope first.
    ///
    /// - Parameter scopes: Scope names from outermost to innermost, as
    ///   carried by ``HighlightToken/scopes``.
    /// - Returns: The first class found, or `nil` when the text has no class.
    public func className(forScopes scopes: [String]) -> String? {
        for scope in scopes.reversed() {
            if let className = className(forScope: scope) {
                return className.isEmpty ? nil : className
            }
        }
        return nil
    }

    /// Reduces tokens to class runs under this scheme.
    ///
    /// Tokens without a class are omitted, and adjacent runs with the same
    /// class are merged. Text not covered by a run has no class.
    ///
    /// - Parameter tokens: Ordered, non-overlapping tokens.
    /// - Returns: Class runs ordered by location, with UTF-16 ranges.
    public func runs(for tokens: [HighlightToken]) -> [(range: NSRange, className: String)] {
        var runs: [(range: NSRange, className: String)] = []
        runs.reserveCapacity(tokens.count)
        for token in tokens {
            guard let className = className(forScopes: token.scopes) else { continue }
            if let last = runs.last, last.className == className,
               last.range.location + last.range.length == token.range.location {
                runs[runs.count - 1].range.length += token.range.length
            } else {
                runs.append((token.range, className))
            }
        }
        return runs
    }
}

extension HighlightClassScheme {
    /// Rouge and Pygments short token classes.
    ///
    /// The table was chosen by aligning the bundled highlight.js fixtures with
    /// Rouge 4.7.0 output for the same sources and taking, per scope, the
    /// class that Rouge emits most often, or its parent class where Rouge
    /// splits one highlight.js scope into several kinds (`m` instead of `mi`,
    /// `mf` or `mh`). Rouge theme stylesheets give child classes the style of
    /// their parent, so a parent class receives the same colour.
    ///
    /// | Scope | Class |
    /// |---|---|
    /// | `keyword`, `computation-expression` | `k` |
    /// | `literal` | `kc` |
    /// | `type` | `kt` |
    /// | `built_in` | `nb` |
    /// | `variable.language` | `bp` |
    /// | `title`, `title.function`, `title.function.invoke`, `function.dispatch` | `nf` |
    /// | `title.class`, `title.class.inherited`, `selector-class` | `nc` |
    /// | `variable`, `template-variable` | `nv` |
    /// | `variable.constant` | `no` |
    /// | `property` | `py` |
    /// | `attr`, `attribute`, `selector-attr` | `na` |
    /// | `tag`, `name`, `selector-tag` | `nt` |
    /// | `selector-id` | `nn` |
    /// | `selector-pseudo` | `nd` |
    /// | `string` | `s` |
    /// | `char.escape` | `se` |
    /// | `subst` | `si` |
    /// | `character` | `sc` |
    /// | `regexp`, `regex` | `sr` |
    /// | `symbol` | `ss` |
    /// | `code` | `sb` |
    /// | `link`, `formula` | `sx` |
    /// | `number`, `numbers` | `m` |
    /// | `operator` | `o` |
    /// | `punctuation`, `bullet` | `p` |
    /// | `comment` | `c` |
    /// | `doctag` | `cd` |
    /// | `meta`, `template-tag` | `cp` |
    /// | `meta.prompt` | `gp` |
    /// | `section` | `gh` |
    /// | `emphasis` | `ge` |
    /// | `strong` | `gs` |
    /// | `quote` | `gt` |
    /// | `addition` | `gi` |
    /// | `deletion` | `gd` |
    /// | `params`, `function`, `class` | no class |
    ///
    /// `function` and `class` are highlight.js container scopes around a
    /// whole declaration and `params` wraps a parameter list; the names inside
    /// carry their own scopes. `quote` maps to `gt` because Rouge's Markdown
    /// lexer marks block quotes as `Generic.Traceback`.
    public static let rouge = HighlightClassScheme(name: "rouge", scopeClasses: [
        "keyword": "k",
        "computation-expression": "k",
        "literal": "kc",
        "type": "kt",

        "built_in": "nb",
        "variable.language": "bp",
        "title": "nf",
        "title.function": "nf",
        "title.function.invoke": "nf",
        "function.dispatch": "nf",
        "title.class": "nc",
        "title.class.inherited": "nc",
        "selector-class": "nc",
        "variable": "nv",
        "template-variable": "nv",
        "variable.constant": "no",
        "property": "py",
        "attr": "na",
        "attribute": "na",
        "selector-attr": "na",
        "tag": "nt",
        "name": "nt",
        "selector-tag": "nt",
        "selector-id": "nn",
        "selector-pseudo": "nd",

        "string": "s",
        "char.escape": "se",
        "subst": "si",
        "character": "sc",
        "regexp": "sr",
        "regex": "sr",
        "symbol": "ss",
        "code": "sb",
        "link": "sx",
        "formula": "sx",

        "number": "m",
        "numbers": "m",
        "operator": "o",
        "punctuation": "p",
        "bullet": "p",

        "comment": "c",
        "doctag": "cd",
        "meta": "cp",
        "template-tag": "cp",

        "meta.prompt": "gp",
        "section": "gh",
        "emphasis": "ge",
        "strong": "gs",
        "quote": "gt",
        "addition": "gi",
        "deletion": "gd",

        "params": "",
        "function": "",
        "class": "",
    ])
}

extension HighlightResult {
    /// Reduces the result's tokens to class runs under a scheme.
    ///
    /// - Parameter scheme: The class scheme, such as ``HighlightClassScheme/rouge``.
    /// - Returns: Class runs ordered by location; see
    ///   ``HighlightClassScheme/runs(for:)``.
    public func classRuns(_ scheme: HighlightClassScheme) -> [(range: NSRange, className: String)] {
        scheme.runs(for: tokens)
    }
}
