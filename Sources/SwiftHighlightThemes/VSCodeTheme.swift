public import Foundation
public import SwiftHighlight
internal import JSON

/// A theme file couldn't be converted to a palette.
public enum ThemeImportError: Error, Sendable, Equatable {
    /// The file isn't a JSON object with theme content.
    case notATheme
    /// A color value isn't a `#RGB`, `#RGBA`, `#RRGGBB` or `#RRGGBBAA` string.
    case invalidColor(String)
}

extension CodePalette {
    /// Creates a palette from a Visual Studio Code color theme.
    ///
    /// Reads `colors["editor.foreground"]`, `colors["editor.background"]`,
    /// `type` and the `tokenColors` rules. Each `CodeRole` is matched to the
    /// most specific TextMate scope rule for a representative scope (for
    /// example `entity.name.function` for ``CodeRole/function``), with later
    /// rules winning ties, as in the editor. Comments and trailing commas
    /// (JSONC), which theme files often contain, are accepted.
    ///
    /// - Parameters:
    ///   - vsCodeTheme: The theme file's UTF-8 contents.
    ///   - name: The palette name; defaults to the theme's `name`.
    /// - Throws: ``ThemeImportError`` or a Swift-JSON parsing error.
    public init(vsCodeTheme: Data, name: String? = nil) throws {
        let root = try JSONParser().parse(JSONCText.strippingCommentsAndTrailingCommas(vsCodeTheme))
        guard let theme = root.objectValue else { throw ThemeImportError.notATheme }
        let rules = try VSCodeRules(theme["tokenColors"])
        let colors = theme["colors"]?.objectValue
        let declaredType = theme["type"]?.stringValue?.lowercased()

        func color(_ value: JSON?) throws -> CodeColor? {
            guard let text = value?.stringValue else { return nil }
            guard let color = CodeColor(hex: text) else { throw ThemeImportError.invalidColor(text) }
            return color
        }
        let globalStyle = rules.globalStyle
        let isDark = declaredType.map { $0.contains("dark") || $0 == "hc" } ?? false
        let foreground = try color(colors?["editor.foreground"]) ?? globalStyle?.color
            ?? (isDark ? CodeColor(rgb: 0xD4D4D4) : CodeColor(rgb: 0x000000))
        let background = try color(colors?["editor.background"]) ?? globalStyle?.background
            ?? (isDark ? CodeColor(rgb: 0x1E1E1E) : CodeColor(rgb: 0xFFFFFF))
        guard !rules.rules.isEmpty || colors != nil else { throw ThemeImportError.notATheme }

        var roles: [CodeRole: CodeStyle] = [:]
        for (role, probe) in VSCodeRules.probes {
            if let style = rules.style(for: probe) { roles[role] = style }
        }
        self.init(
            name: name ?? theme["name"]?.stringValue ?? "imported",
            isDark: isDark,
            foreground: foreground,
            background: background,
            roles: roles
        )
    }
}

/// The token-color rules of a VS Code theme.
struct VSCodeRules {
    struct Rule {
        let selectors: [String]
        let style: CodeStyle
    }

    /// A representative TextMate scope for each role.
    static let probes: [(CodeRole, String)] = [
        (.keyword, "keyword.control"),
        (.string, "string.quoted.double"),
        (.comment, "comment.line.double-slash"),
        (.number, "constant.numeric"),
        (.literal, "constant.language"),
        (.type, "entity.name.type"),
        (.function, "entity.name.function"),
        (.title, "entity.name"),
        (.variable, "variable"),
        (.constant, "variable.other.constant"),
        (.attribute, "entity.other.attribute-name"),
        (.tag, "entity.name.tag"),
        (.meta, "meta.preprocessor"),
        (.operator, "keyword.operator"),
        (.punctuation, "punctuation"),
        (.regexp, "string.regexp"),
        (.symbol, "constant.other.symbol"),
        (.addition, "markup.inserted"),
        (.deletion, "markup.deleted"),
        (.section, "markup.heading"),
        (.emphasis, "markup.italic"),
        (.strong, "markup.bold"),
        (.link, "markup.underline.link"),
        (.quote, "markup.quote"),
    ]

    var rules: [Rule] = []
    var globalStyle: CodeStyle?

    init(_ value: JSON?) throws {
        guard let value else { return }
        guard case .array(let entries) = value else { throw ThemeImportError.notATheme }
        for entry in entries {
            guard let object = entry.objectValue, let settings = object["settings"]?.objectValue else { continue }
            var style = CodeStyle()
            if let text = settings["foreground"]?.stringValue {
                guard let color = CodeColor(hex: text) else { throw ThemeImportError.invalidColor(text) }
                style.color = color
            }
            if let text = settings["background"]?.stringValue {
                guard let color = CodeColor(hex: text) else { throw ThemeImportError.invalidColor(text) }
                style.background = color
            }
            let fontStyle = settings["fontStyle"]?.stringValue?.split(separator: " ") ?? []
            style.bold = fontStyle.contains("bold")
            style.italic = fontStyle.contains("italic")
            style.underline = fontStyle.contains("underline")

            var selectors: [String] = []
            switch object["scope"] {
            case .string(let text)?:
                selectors = text.split(separator: ",").map { String($0) }
            case .array(let items)?:
                selectors = items.compactMap(\.stringValue)
            default:
                globalStyle = style
                continue
            }
            // Only the last part of a descendant selector names the token.
            let names = selectors.compactMap { $0.split(separator: " ").last.map(String.init) }
                .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            rules.append(Rule(selectors: names, style: style))
        }
    }

    /// The style of the most specific rule matching a scope; later rules win
    /// ties.
    func style(for scope: String) -> CodeStyle? {
        var best: (length: Int, style: CodeStyle)?
        for rule in rules {
            for selector in rule.selectors where scope == selector || scope.hasPrefix(selector + ".") {
                if best == nil || selector.count >= best!.length {
                    best = (selector.count, rule.style)
                }
            }
        }
        return best?.style
    }
}

/// Converts JSON with comments and trailing commas (JSONC) to strict JSON.
enum JSONCText {
    static func strippingCommentsAndTrailingCommas(_ data: Data) -> Data {
        let input = Array(data)
        var output: [UInt8] = []
        output.reserveCapacity(input.count)
        var index = 0
        var inString = false
        while index < input.count {
            let byte = input[index]
            if inString {
                output.append(byte)
                if byte == UInt8(ascii: "\\"), index + 1 < input.count {
                    output.append(input[index + 1])
                    index += 2
                    continue
                }
                if byte == UInt8(ascii: "\"") { inString = false }
                index += 1
                continue
            }
            if byte == UInt8(ascii: "\"") {
                inString = true
                output.append(byte)
                index += 1
            } else if byte == UInt8(ascii: "/"), index + 1 < input.count, input[index + 1] == UInt8(ascii: "/") {
                while index < input.count, input[index] != 10 { index += 1 }
            } else if byte == UInt8(ascii: "/"), index + 1 < input.count, input[index + 1] == UInt8(ascii: "*") {
                index += 2
                while index + 1 < input.count, !(input[index] == UInt8(ascii: "*") && input[index + 1] == UInt8(ascii: "/")) {
                    index += 1
                }
                index = min(index + 2, input.count)
            } else if byte == UInt8(ascii: "]") || byte == UInt8(ascii: "}") {
                // Drop a trailing comma before a closing bracket.
                var last = output.count - 1
                while last >= 0, [9, 10, 13, 32].contains(output[last]) { last -= 1 }
                if last >= 0, output[last] == UInt8(ascii: ",") { output.remove(at: last) }
                output.append(byte)
                index += 1
            } else {
                output.append(byte)
                index += 1
            }
        }
        return Data(output)
    }
}
