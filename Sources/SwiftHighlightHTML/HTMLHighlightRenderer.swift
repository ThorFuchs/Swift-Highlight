internal import Foundation
public import SwiftHighlight

/// Renders syntax tokens as escaped HTML fragments or code blocks.
///
/// Prefer ``render(_:result:)`` when you have a `HighlightResult`: it checks
/// that the result was produced from the exact supplied source. The lower-level
/// token APIs validate ranges but can't verify their association with a source.
/// Scope and language class components accept ASCII letters, digits, hyphens,
/// and underscores; dots separate components and become hyphens in class names.
///
/// ## Classes
///
/// Each scope becomes one `span` whose `class` lists the scope and every dot
/// ancestor, from the least to the most specific. `title.function` produces
/// `class="hljs-title hljs-title-function"`, so a stylesheet written for
/// `hljs-title` also styles function names, and a rule for
/// `hljs-title-function` still applies.
///
/// A renderer created with ``init(roleClassPrefix:)`` also adds the token's
/// `CodeRole` to its innermost span, for example `vm-code-function`. Role
/// classes use the same canonical scope → role table as
/// `HighlightResult.roleRuns()`, so one role palette can style HTML and
/// every other output identically. The innermost span of a token whose role
/// is `plain` gets the `plain` role class (for example `vm-code-plain`), which
/// lets a stylesheet reset text such as string interpolations.
///
/// A renderer created with ``init(classScheme:)`` writes one flat `span` per
/// class run instead, with the single class the scheme assigns, such as
/// `<span class="k">let</span>` for `HighlightClassScheme.rouge`. Text without
/// a class is written without a `span`, as Rouge does, so stylesheets written
/// for that highlighter apply.
///
/// This renderer escapes the code it receives. It doesn't sanitize surrounding
/// HTML, locate code blocks in an existing document, or include a stylesheet.
public struct HTMLHighlightRenderer: Sendable {
    /// An error specific to HTML text or class rendering.
    public enum RenderError: Error, Sendable, Equatable {
        /// A scope or language name cannot be mapped to a safe class.
        case invalidClass(String)
        /// The source contains NUL, which HTML parsing cannot round-trip.
        case nullCharacter
    }
    /// The prefix for role classes, or `nil` when role classes are off.
    public let roleClassPrefix: String?
    /// The class scheme for flat output, or `nil` for nested `hljs-` spans.
    public let classScheme: HighlightClassScheme?

    /// Creates a stateless HTML renderer that emits `hljs-` scope classes only.
    public init() {
        roleClassPrefix = nil
        classScheme = nil
    }

    /// Creates a renderer that writes one flat `span` per class run of a scheme.
    ///
    /// Adjacent tokens with the same class share one `span`, and text without
    /// a class has none. Class names may contain ASCII letters, digits,
    /// hyphens, and underscores; rendering throws ``RenderError/invalidClass(_:)``
    /// for any other class.
    ///
    /// - Parameter classScheme: The scheme, such as `HighlightClassScheme.rouge`.
    public init(classScheme: HighlightClassScheme) {
        roleClassPrefix = nil
        self.classScheme = classScheme
    }

    /// Creates a renderer that also emits a role class on each token.
    ///
    /// The class is the prefix followed by the `CodeRole` raw value, such as
    /// `vm-code-keyword` for the prefix `vm-code-`. The prefix may contain
    /// ASCII letters, digits, hyphens, and underscores; rendering throws
    /// ``RenderError/invalidClass(_:)`` for any other prefix.
    ///
    /// - Parameter roleClassPrefix: The prefix for role class names.
    public init(roleClassPrefix: String) {
        self.roleClassPrefix = roleClassPrefix
        classScheme = nil
    }

    /// Renders a source-bound result as an HTML fragment.
    ///
    /// - Parameters:
    ///   - source: The exact input passed to the highlighter.
    ///   - result: The result produced for that input.
    /// - Returns: Escaped text and nested `span` elements, without a wrapper.
    /// - Throws: `TokenValidationError` for a source mismatch or invalid range,
    ///   or ``RenderError`` for a NUL character or invalid scope class.
    public func render(_ source: String, result: HighlightResult) throws -> String {
        try result.validateSource(source)
        return try render(source, tokens: result.tokens)
    }

    /// Renders externally supplied tokens as an HTML fragment.
    ///
    /// - Important: Range validation can't establish that `tokens` belong to
    ///   `source`. Keep this association in the caller, or use
    ///   ``render(_:result:)`` for a source-bound result.
    /// - Parameters:
    ///   - source: The text against which ranges are validated.
    ///   - tokens: Ordered, non-overlapping UTF-16 token ranges.
    /// - Returns: Escaped text and nested `span` elements, without a wrapper.
    /// - Throws: `TokenValidationError` for an invalid range, or ``RenderError``
    ///   for a NUL character or invalid scope class.
    public func render(_ source: String, tokens: [HighlightToken]) throws -> String {
        guard !source.unicodeScalars.contains(where: { $0.value == 0 }) else { throw RenderError.nullCharacter }
        try validateTokens(tokens, in: source)
        if let classScheme { return try renderFlat(source, runs: classScheme.runs(for: tokens)) }
        let rolePrefix = try roleClassPrefix.map { prefix -> String in
            guard !prefix.isEmpty, isClassComponent(Substring(prefix)) else { throw RenderError.invalidClass(prefix) }
            return prefix
        }
        let text = source as NSString
        var output = ""
        var position = 0
        var classCache: [String: String] = [:]
        for token in tokens {
            output += escape(text.substring(with: NSRange(location: position, length: token.range.location - position)))
            for (index, scope) in token.scopes.enumerated() {
                let classes: String
                if let cached = classCache[scope] {
                    classes = cached
                } else {
                    classes = try classList(scope)
                    classCache[scope] = classes
                }
                if let rolePrefix, index == token.scopes.count - 1 {
                    output += "<span class=\"\(classes) \(rolePrefix)\(token.role.rawValue)\">"
                } else {
                    output += "<span class=\"\(classes)\">"
                }
            }
            output += escape(text.substring(with: token.range))
            for _ in token.scopes { output += "</span>" }
            position = token.range.location + token.range.length
        }
        output += escape(text.substring(from: position))
        return output
    }

    /// Renders escaped code in a `<pre><code>` wrapper.
    ///
    /// - Important: The caller must associate `tokens` with their original
    ///   `source`; this method validates ranges but not source identity.
    /// - Parameters:
    ///   - source: The text against which ranges are validated.
    ///   - tokens: Ordered, non-overlapping UTF-16 token ranges.
    ///   - language: An optional language class component, such as `swift`.
    /// - Returns: A complete `<pre><code>` element containing escaped source.
    /// - Throws: `TokenValidationError` for invalid ranges, or ``RenderError``
    ///   for NUL or an invalid scope or language class.
    public func codeBlock(_ source: String, tokens: [HighlightToken], language: String? = nil) throws -> String {
        let attribute = try language.map { " class=\"language-\(try cssName($0))\"" } ?? ""
        return "<pre><code\(attribute)>\(try render(source, tokens: tokens))</code></pre>"
    }

    /// Writes escaped text with one `span` per class run.
    private func renderFlat(_ source: String, runs: [(range: NSRange, className: String)]) throws -> String {
        let text = source as NSString
        var output = ""
        var position = 0
        for run in runs {
            guard !run.className.isEmpty, isClassComponent(Substring(run.className)) else {
                throw RenderError.invalidClass(run.className)
            }
            output += escape(text.substring(with: NSRange(location: position, length: run.range.location - position)))
            output += "<span class=\"\(run.className)\">\(escape(text.substring(with: run.range)))</span>"
            position = run.range.location + run.range.length
        }
        output += escape(text.substring(from: position))
        return output
    }

    /// The `hljs-` classes for a scope and each of its dot ancestors.
    private func classList(_ scope: String) throws -> String {
        let parts = try components(scope)
        var classes: [String] = []
        classes.reserveCapacity(parts.count)
        for count in 1...parts.count {
            classes.append("hljs-" + parts[0..<count].joined(separator: "-"))
        }
        return classes.joined(separator: " ")
    }
    private func cssName(_ value: String) throws -> String {
        try components(value).joined(separator: "-")
    }
    private func components(_ value: String) throws -> [Substring] {
        let parts = value.split(separator: ".", omittingEmptySubsequences: false)
        guard !parts.isEmpty, parts.allSatisfy({ !$0.isEmpty && isClassComponent($0) }) else {
            throw RenderError.invalidClass(value)
        }
        return parts
    }
    private func isClassComponent(_ value: Substring) -> Bool {
        value.utf8.allSatisfy {
            (65...90).contains($0) || (97...122).contains($0) || (48...57).contains($0) || $0 == 45 || $0 == 95
        }
    }
    private func escape(_ value: String) -> String {
        value.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&#39;")
            .replacingOccurrences(of: "\r", with: "&#13;")
    }
}
