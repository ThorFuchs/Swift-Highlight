#if os(macOS) || os(iOS)
public import SwiftUI

extension EnvironmentValues {
    @Entry var codeClosesBrackets = true
    @Entry var codeHighlightsMatchingBrackets = true
    @Entry var codeShowsInvisibleCharacters = false
    @Entry var codePageGuideColumn: Int? = nil
    @Entry var codeAllowsFolding = true
}

extension View {
    /// Turns closing brackets and quotes in ``CodeEditor``s on or off: an
    /// opening bracket or quote adds its partner or wraps the selection, a
    /// closing one types over its partner, and deleting removes an empty
    /// pair. On by default.
    public func codeBracketClosing(_ enabled: Bool = true) -> some View {
        environment(\.codeClosesBrackets, enabled)
    }

    /// Turns outlining the bracket next to the insertion point and its
    /// partner in ``CodeEditor``s on or off. On by default.
    public func codeBracketMatching(_ enabled: Bool = true) -> some View {
        environment(\.codeHighlightsMatchingBrackets, enabled)
    }

    /// Shows spaces, tabs and line breaks in ``CodeEditor``s as faint `·`,
    /// `→` and `¬` symbols. Off by default.
    public func codeInvisibleCharacters(_ visible: Bool = true) -> some View {
        environment(\.codeShowsInvisibleCharacters, visible)
    }

    /// Draws a vertical page guide at a column in ``CodeEditor``s, such as
    /// 80, or none for `nil`. It lines up with monospaced fonts.
    public func codePageGuide(column: Int?) -> some View {
        environment(\.codePageGuideColumn, column)
    }

    /// Turns code folding in ``CodeEditor``s on or off: disclosure marks in
    /// the line number gutter fold indented blocks. On by default.
    public func codeFolding(_ enabled: Bool = true) -> some View {
        environment(\.codeAllowsFolding, enabled)
    }
}
#endif
