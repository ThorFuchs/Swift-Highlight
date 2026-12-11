public import SwiftHighlight

extension CodePalette {
    /// Builds CSS that applies this palette to HTML rendered with role classes.
    ///
    /// Use the same prefix as `HTMLHighlightRenderer(roleClassPrefix:)`. The
    /// container rule sets the base foreground and background; each role with
    /// a style gets one rule scoped to the container, and the `plain` role
    /// inherits the container color.
    ///
    /// ```swift
    /// let css = try CodePalette.githubLight.stylesheet(roleClassPrefix: "vm-code-", containerSelector: ".code")
    /// ```
    ///
    /// - Parameters:
    ///   - roleClassPrefix: The role class prefix used when rendering.
    ///   - containerSelector: The selector of the element around the code.
    /// - Returns: CSS rules, one per line, in a stable order.
    /// - Throws: ``HTMLHighlightRenderer/RenderError/invalidClass(_:)`` for an
    ///   invalid prefix, or for a container selector containing `{`, `}`, `<`,
    ///   `;`, `@`, `/`, `\`, a line break or NUL, which could escape a rule or
    ///   a style element.
    public func stylesheet(roleClassPrefix: String, containerSelector: String = ".hljs") throws -> String {
        try PaletteCSS.validate(prefix: roleClassPrefix, container: containerSelector)
        return PaletteCSS.rules(for: self, prefix: roleClassPrefix, container: containerSelector)
            .joined(separator: "\n") + "\n"
    }
}

extension AdaptiveCodePalette {
    /// Builds CSS for the light palette, with the dark palette inside a
    /// `@media (prefers-color-scheme: dark)` block.
    ///
    /// - Parameters:
    ///   - roleClassPrefix: The role class prefix used when rendering.
    ///   - containerSelector: The selector of the element around the code.
    /// - Returns: CSS rules for both appearances.
    /// - Throws: The same errors as `CodePalette.stylesheet(roleClassPrefix:containerSelector:)`.
    public func stylesheet(roleClassPrefix: String, containerSelector: String = ".hljs") throws -> String {
        try PaletteCSS.validate(prefix: roleClassPrefix, container: containerSelector)
        let lightRules = PaletteCSS.rules(for: light, prefix: roleClassPrefix, container: containerSelector)
        let darkRules = PaletteCSS.rules(for: dark, prefix: roleClassPrefix, container: containerSelector)
        // Reset light-only role rules so the dark appearance inherits instead.
        let darkRoles = Set(dark.roles.keys)
        let resets = CodeRole.allCases.filter { $0 != .plain && light.roles[$0] != nil && !darkRoles.contains($0) }
            .map { "\(containerSelector) .\(roleClassPrefix)\($0.rawValue) { color: inherit; background-color: transparent; font-weight: inherit; font-style: inherit; text-decoration: inherit; }" }
        let block = (darkRules + resets).map { "  " + $0 }
        return (lightRules + ["@media (prefers-color-scheme: dark) {"] + block + ["}"]).joined(separator: "\n") + "\n"
    }
}

enum PaletteCSS {
    static func validate(prefix: String, container: String) throws {
        guard !prefix.isEmpty, prefix.utf8.allSatisfy({
            (65...90).contains($0) || (97...122).contains($0) || (48...57).contains($0) || $0 == 45 || $0 == 95
        }) else { throw HTMLHighlightRenderer.RenderError.invalidClass(prefix) }
        let forbidden: Set<Character> = ["{", "}", "<", ";", "@", "\\", "/", "\n", "\r", "\0"]
        guard !container.isEmpty, !container.contains(where: forbidden.contains) else {
            throw HTMLHighlightRenderer.RenderError.invalidClass(container)
        }
    }

    static func rules(for palette: CodePalette, prefix: String, container: String) -> [String] {
        var rules = ["\(container) { color: \(palette.foreground.hex); background-color: \(palette.background.hex); }"]
        for role in CodeRole.allCases where role != .plain {
            guard let style = palette.roles[role] else { continue }
            var declarations: [String] = []
            if let color = style.color { declarations.append("color: \(color.hex);") }
            if let background = style.background { declarations.append("background-color: \(background.hex);") }
            if style.bold { declarations.append("font-weight: bold;") }
            if style.italic { declarations.append("font-style: italic;") }
            if style.underline { declarations.append("text-decoration: underline;") }
            guard !declarations.isEmpty else { continue }
            rules.append("\(container) .\(prefix)\(role.rawValue) { \(declarations.joined(separator: " ")) }")
        }
        rules.append("\(container) .\(prefix)plain { color: inherit; }")
        return rules
    }
}
