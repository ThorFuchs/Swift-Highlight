internal import Foundation
public import SwiftHighlight

/// Options for rendering code as one element per line.
///
/// Line numbers are drawn by CSS from a `data-line-number` attribute, so
/// copying the code doesn't copy them. Use
/// ``HTMLHighlightRenderer/lineStylesheet(classPrefix:containerSelector:)``
/// for the matching rules.
public struct HTMLLineOptions: Sendable, Hashable {
    /// The prefix of line classes, such as `hl-` for `hl-line`. It may
    /// contain ASCII letters, digits, hyphens and underscores.
    public var classPrefix: String
    /// Whether each line carries a `data-line-number` attribute and the block
    /// gets the numbered class.
    public var showsLineNumbers: Bool
    /// The number shown for the first line. Decorations still use 1-based
    /// source line numbers.
    public var firstLineNumber: Int
    /// Highlighted lines and diff markers.
    public var decorations: CodeLineDecorations
    /// A prefix for line `id` attributes, such as `L` for `id="L12"`, or
    /// `nil` for no ids. It follows the same character rules as
    /// ``classPrefix``.
    public var anchorPrefix: String?
    /// Whether the empty line after a final line break is left out.
    public var omitsTrailingEmptyLine: Bool

    /// Creates line options.
    public init(
        classPrefix: String = "hl-",
        showsLineNumbers: Bool = true,
        firstLineNumber: Int = 1,
        decorations: CodeLineDecorations = CodeLineDecorations(),
        anchorPrefix: String? = nil,
        omitsTrailingEmptyLine: Bool = true
    ) {
        self.classPrefix = classPrefix
        self.showsLineNumbers = showsLineNumbers
        self.firstLineNumber = firstLineNumber
        self.decorations = decorations
        self.anchorPrefix = anchorPrefix
        self.omitsTrailingEmptyLine = omitsTrailingEmptyLine
    }
}

extension HTMLHighlightRenderer {
    /// Renders a source-bound result with one `span` per line.
    ///
    /// Each line is `<span class="hl-line">…</span>` followed by its escaped
    /// line break (except the last kept line when the trailing empty line is
    /// omitted), with token spans closed and reopened at line boundaries so
    /// every line is well-formed on its own. Decorated lines get
    /// `hl-line-highlighted` and `hl-line-added`, `hl-line-removed` or
    /// `hl-line-changed`.
    ///
    /// - Parameters:
    ///   - source: The exact input passed to the highlighter.
    ///   - result: The result produced for that input.
    ///   - options: Line numbering, decorations and class names.
    /// - Returns: An HTML fragment without a wrapper.
    /// - Throws: `TokenValidationError` for a source mismatch, or ``RenderError``
    ///   for NUL or an invalid class or anchor prefix.
    public func renderLines(
        _ source: String,
        result: HighlightResult,
        options: HTMLLineOptions = HTMLLineOptions()
    ) throws -> String {
        let prefix = try Self.validatedPrefix(options.classPrefix)
        let anchor = try options.anchorPrefix.map(Self.validatedPrefix)
        var lines = try result.lines(of: source)
        // Without the empty final line, the line break before it goes too,
        // so the block doesn't end in a blank row.
        var dropsFinalTerminator = false
        if options.omitsTrailingEmptyLine, lines.count > 1,
           let last = lines.last, last.range.length == 0 {
            lines.removeLast()
            dropsFinalTerminator = true
        }
        let text = source as NSString
        var output = ""
        for (index, line) in lines.enumerated() {
            let lineText = text.substring(with: line.range)
            let tokens = line.tokens.map {
                HighlightToken(
                    range: NSRange(location: $0.range.location - line.range.location, length: $0.range.length),
                    scopes: $0.scopes
                )
            }
            var classes = ["\(prefix)line"]
            if options.decorations.highlightedLines.contains(line.number) {
                classes.append("\(prefix)line-highlighted")
            }
            if let marker = options.decorations.diffMarkers[line.number] {
                classes.append("\(prefix)line-\(marker.rawValue)")
            }
            output += "<span class=\"\(classes.joined(separator: " "))\""
            if options.showsLineNumbers {
                output += " data-line-number=\"\(line.number - 1 + options.firstLineNumber)\""
            }
            if let anchor {
                output += " id=\"\(anchor)\(line.number - 1 + options.firstLineNumber)\""
            }
            output += ">" + (try render(lineText, tokens: tokens)) + "</span>"
            if dropsFinalTerminator, index == lines.count - 1 { continue }
            let terminator = text.substring(with: NSRange(location: NSMaxRange(line.range), length: line.terminatorLength))
            output += terminator.replacingOccurrences(of: "\r", with: "&#13;")
        }
        return output
    }

    /// Renders a `<pre><code>` block with one `span` per line.
    ///
    /// The `pre` element gets the `hl-lines` class, and `hl-numbered` when
    /// line numbers are shown.
    ///
    /// - Parameters:
    ///   - source: The exact input passed to the highlighter.
    ///   - result: The result produced for that input.
    ///   - language: An optional language class component, such as `swift`.
    ///   - options: Line numbering, decorations and class names.
    /// - Returns: A complete `<pre><code>` element.
    /// - Throws: The errors of ``renderLines(_:result:options:)``, or
    ///   ``RenderError/invalidClass(_:)`` for an invalid language.
    public func lineCodeBlock(
        _ source: String,
        result: HighlightResult,
        language: String? = nil,
        options: HTMLLineOptions = HTMLLineOptions()
    ) throws -> String {
        let prefix = try Self.validatedPrefix(options.classPrefix)
        let languageClass = try language.map { name -> String in
            let parts = name.split(separator: ".", omittingEmptySubsequences: false)
            guard parts.allSatisfy({ !$0.isEmpty && Self.isSafeClassText(String($0)) }) else {
                throw RenderError.invalidClass(name)
            }
            return " class=\"language-\(parts.joined(separator: "-"))\""
        } ?? ""
        let preClasses = options.showsLineNumbers ? "\(prefix)lines \(prefix)numbered" : "\(prefix)lines"
        let body = try renderLines(source, result: result, options: options)
        return "<pre class=\"\(preClasses)\"><code\(languageClass)>\(body)</code></pre>"
    }

    /// CSS for line blocks: numbers in a gutter, highlighted lines and diff
    /// markers.
    ///
    /// Line backgrounds mix the text color with transparency, so the rules
    /// work with every palette. Diff markers use green, red and amber tints.
    ///
    /// - Parameters:
    ///   - classPrefix: The prefix used in ``HTMLLineOptions/classPrefix``.
    ///   - containerSelector: The selector of the element around the code.
    /// - Returns: CSS rules, one per line.
    /// - Throws: ``RenderError/invalidClass(_:)`` for an invalid prefix or a
    ///   container selector that could escape a rule.
    public static func lineStylesheet(classPrefix: String = "hl-", containerSelector: String = "pre") throws -> String {
        try PaletteCSS.validate(prefix: classPrefix, container: containerSelector)
        let p = classPrefix
        let c = containerSelector
        return [
            "\(c).\(p)lines code { display: block; }",
            "\(c).\(p)lines .\(p)line { display: inline-block; min-width: 100%; box-sizing: border-box; }",
            "\(c).\(p)numbered .\(p)line::before { content: attr(data-line-number); display: inline-block; min-width: 3ch; margin-right: 1.5ch; padding-right: 0.5ch; text-align: right; opacity: 0.5; user-select: none; -webkit-user-select: none; }",
            "\(c).\(p)lines .\(p)line-highlighted { background-color: color-mix(in srgb, currentColor 10%, transparent); }",
            "\(c).\(p)lines .\(p)line-added { background-color: rgba(46, 160, 67, 0.15); box-shadow: inset 3px 0 rgba(46, 160, 67, 0.8); }",
            "\(c).\(p)lines .\(p)line-removed { background-color: rgba(248, 81, 73, 0.15); box-shadow: inset 3px 0 rgba(248, 81, 73, 0.8); }",
            "\(c).\(p)lines .\(p)line-changed { background-color: rgba(210, 153, 34, 0.15); box-shadow: inset 3px 0 rgba(210, 153, 34, 0.8); }",
        ].joined(separator: "\n") + "\n"
    }

    private static func validatedPrefix(_ prefix: String) throws -> String {
        guard !prefix.isEmpty, isSafeClassText(prefix) else { throw RenderError.invalidClass(prefix) }
        return prefix
    }

    private static func isSafeClassText(_ value: String) -> Bool {
        value.utf8.allSatisfy {
            (65...90).contains($0) || (97...122).contains($0) || (48...57).contains($0) || $0 == 45 || $0 == 95
        }
    }
}
