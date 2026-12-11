import Foundation

/// An sRGB color with 8-bit channels, written as `#RRGGBB` or `#RRGGBBAA`.
///
/// `CodeColor` is platform-neutral, so one palette can drive CSS, Apple
/// attributed text, SwiftUI and other renderers. It encodes as its hex string.
public struct CodeColor: Hashable, Sendable, Codable, CustomStringConvertible {
    /// The red channel.
    public var red: UInt8
    /// The green channel.
    public var green: UInt8
    /// The blue channel.
    public var blue: UInt8
    /// The alpha channel; 255 is opaque.
    public var alpha: UInt8

    /// Creates a color from 8-bit channels.
    public init(red: UInt8, green: UInt8, blue: UInt8, alpha: UInt8 = 255) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }

    /// Creates a color from a `0xRRGGBB` value.
    public init(rgb: UInt32) {
        self.init(red: UInt8((rgb >> 16) & 0xFF), green: UInt8((rgb >> 8) & 0xFF), blue: UInt8(rgb & 0xFF))
    }

    /// Parses `#RGB`, `#RGBA`, `#RRGGBB` or `#RRGGBBAA`; the `#` is optional.
    ///
    /// - Returns: `nil` for any other text.
    public init?(hex: String) {
        var digits = Substring(hex)
        if digits.hasPrefix("#") { digits = digits.dropFirst() }
        guard [3, 4, 6, 8].contains(digits.count), digits.allSatisfy(\.isHexDigit) else { return nil }
        if digits.count <= 4 {
            digits = Substring(String(digits.flatMap { [$0, $0] }))
        }
        guard let value = UInt32(digits, radix: 16) else { return nil }
        if digits.count == 8 {
            self.init(
                red: UInt8((value >> 24) & 0xFF), green: UInt8((value >> 16) & 0xFF),
                blue: UInt8((value >> 8) & 0xFF), alpha: UInt8(value & 0xFF)
            )
        } else {
            self.init(rgb: value)
        }
    }

    /// The color as lowercase `#rrggbb`, or `#rrggbbaa` when not opaque.
    public var hex: String {
        let channels = alpha == 255 ? [red, green, blue] : [red, green, blue, alpha]
        return "#" + channels.map { $0 < 16 ? "0" + String($0, radix: 16) : String($0, radix: 16) }.joined()
    }

    /// The same as ``hex``.
    public var description: String { hex }

    /// Decodes a color from its hex string.
    public init(from decoder: any Decoder) throws {
        let text = try decoder.singleValueContainer().decode(String.self)
        guard let color = CodeColor(hex: text) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "invalid color \(text)"))
        }
        self = color
    }

    /// Encodes the color as its hex string.
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(hex)
    }
}

/// The style of one code role in a ``CodePalette``.
public struct CodeStyle: Hashable, Sendable, Codable {
    /// The text color, or `nil` for the palette's foreground.
    public var color: CodeColor?
    /// A background color, for example for diff lines.
    public var background: CodeColor?
    /// Whether the text is bold.
    public var bold: Bool
    /// Whether the text is italic.
    public var italic: Bool
    /// Whether the text is underlined.
    public var underline: Bool

    /// Creates a style.
    public init(color: CodeColor? = nil, background: CodeColor? = nil,
                bold: Bool = false, italic: Bool = false, underline: Bool = false) {
        self.color = color
        self.background = background
        self.bold = bold
        self.italic = italic
        self.underline = underline
    }

    private enum CodingKeys: String, CodingKey {
        case color, background, bold, italic, underline
    }

    /// Decodes a style; absent traits default to `false`.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        color = try container.decodeIfPresent(CodeColor.self, forKey: .color)
        background = try container.decodeIfPresent(CodeColor.self, forKey: .background)
        bold = try container.decodeIfPresent(Bool.self, forKey: .bold) ?? false
        italic = try container.decodeIfPresent(Bool.self, forKey: .italic) ?? false
        underline = try container.decodeIfPresent(Bool.self, forKey: .underline) ?? false
    }

    /// Encodes only the attributes that are set.
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(color, forKey: .color)
        try container.encodeIfPresent(background, forKey: .background)
        if bold { try container.encode(true, forKey: .bold) }
        if italic { try container.encode(true, forKey: .italic) }
        if underline { try container.encode(true, forKey: .underline) }
    }
}

/// A platform-neutral color palette keyed by ``CodeRole``.
///
/// A palette is the single source of truth for code colors across outputs:
/// `SwiftHighlightHTML` turns it into a stylesheet for role classes,
/// `SwiftHighlightApple` into a `HighlightTheme`, and any other renderer can
/// read it directly together with ``HighlightResult/roleRuns()``. Because all
/// outputs reduce scopes to roles through ``CodeRole/scopeTable``, they show
/// the same colors.
///
/// ```swift
/// let palette = CodePalette.githubLight
/// let source = "let n = 1"
/// let result = try Highlighter().highlightStrict(source, as: "swift")
/// for run in result.roleRuns() {
///     let style = palette.style(for: run.role)
///     print(run.range, style.color ?? palette.foreground)
/// }
/// ```
public struct CodePalette: Hashable, Sendable, Codable {
    /// A short identifier, such as `github-light`.
    public var name: String
    /// Whether the palette is meant for a dark background.
    public var isDark: Bool
    /// The base text color.
    public var foreground: CodeColor
    /// The suggested background color.
    public var background: CodeColor
    /// Styles by role. A role without an entry uses the foreground.
    public var roles: [CodeRole: CodeStyle]

    /// Creates a palette.
    public init(name: String, isDark: Bool, foreground: CodeColor, background: CodeColor,
                roles: [CodeRole: CodeStyle]) {
        self.name = name
        self.isDark = isDark
        self.foreground = foreground
        self.background = background
        self.roles = roles
    }

    /// The style for a role; ``CodeRole/plain`` and roles without an entry
    /// return an empty style.
    public func style(for role: CodeRole) -> CodeStyle {
        roles[role] ?? CodeStyle()
    }

    /// The effective text color for a role: its own color or the foreground.
    public func color(for role: CodeRole) -> CodeColor {
        roles[role]?.color ?? foreground
    }
}

extension CodeRole: Codable, CodingKeyRepresentable {}

/// A light and a dark palette used together, for example to follow the
/// system appearance.
public struct AdaptiveCodePalette: Hashable, Sendable, Codable {
    /// The palette for light appearance.
    public var light: CodePalette
    /// The palette for dark appearance.
    public var dark: CodePalette

    /// Creates an adaptive pair.
    public init(light: CodePalette, dark: CodePalette) {
        self.light = light
        self.dark = dark
    }

    /// The palette for an appearance.
    public func palette(isDark: Bool) -> CodePalette {
        isDark ? dark : light
    }
}
