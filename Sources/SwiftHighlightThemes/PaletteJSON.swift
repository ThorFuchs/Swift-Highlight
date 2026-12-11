public import Foundation
public import SwiftHighlight
internal import JSON

/// Reading and writing palettes as JSON with Swift-JSON.
///
/// The format is the `Codable` form of `CodePalette`: colors are `#rrggbb`
/// strings and roles are keyed by their `CodeRole` raw value.
///
/// ```json
/// {
///   "background" : "#ffffff",
///   "foreground" : "#24292e",
///   "isDark" : false,
///   "name" : "github-light",
///   "roles" : { "comment" : { "color" : "#6a737d" }, "keyword" : { "color" : "#d73a49" } }
/// }
/// ```
extension CodePalette {
    /// Decodes a palette from JSON.
    ///
    /// - Parameter jsonData: Strict UTF-8 JSON in the palette format.
    /// - Throws: A Swift-JSON parsing or decoding error.
    public init(jsonData: Data) throws {
        self = try JSONParser().decode(CodePalette.self, from: jsonData)
    }

    /// Encodes the palette as JSON with sorted keys.
    ///
    /// - Parameter indentation: Spaces per level, 0 through 8, or `nil` for
    ///   compact output.
    /// - Returns: UTF-8 JSON whose bytes are stable for a given palette.
    /// - Throws: A Swift-JSON encoding error.
    public func jsonData(indentation: Int? = 2) throws -> Data {
        try JSONWriter(options: .init(indentation: indentation, keyOrder: .scalar)).encode(self)
    }
}

extension AdaptiveCodePalette {
    /// Decodes a light and dark palette pair from JSON with `light` and
    /// `dark` members.
    ///
    /// - Parameter jsonData: Strict UTF-8 JSON.
    /// - Throws: A Swift-JSON parsing or decoding error.
    public init(jsonData: Data) throws {
        self = try JSONParser().decode(AdaptiveCodePalette.self, from: jsonData)
    }

    /// Encodes the pair as JSON with sorted keys.
    ///
    /// - Parameter indentation: Spaces per level, 0 through 8, or `nil` for
    ///   compact output.
    /// - Returns: UTF-8 JSON.
    /// - Throws: A Swift-JSON encoding error.
    public func jsonData(indentation: Int? = 2) throws -> Data {
        try JSONWriter(options: .init(indentation: indentation, keyOrder: .scalar)).encode(self)
    }
}
