#if os(macOS) || os(iOS)
public import SwiftUI
public import SwiftHighlight

/// An action called after each edit of a ``CodeEditor``'s text.
public struct CodeEditAction: Sendable {
    let action: @MainActor @Sendable (_ editedRange: NSRange, _ changeInLength: Int, _ text: String) -> Void
}

/// Completion settings of a ``CodeEditor``.
public struct CodeCompletionSettings: Sendable {
    let triggerCharacters: Set<Character>
    let provider: CodeCompletionProvider
}

/// Hover settings of a ``CodeEditor``.
public struct CodeHoverSettings: Sendable {
    let provider: CodeHoverProvider
}

extension EnvironmentValues {
    @Entry var codeCompletions: CodeCompletionSettings? = nil
    @Entry var codeHover: CodeHoverSettings? = nil
    @Entry var codeClosesBrackets = true
    @Entry var codeHighlightsMatchingBrackets = true
    @Entry var codeShowsInvisibleCharacters = false
    @Entry var codePageGuideColumn: Int? = nil
    @Entry var codeAllowsFolding = true
    @Entry var codeSemanticHighlights: [SemanticHighlight] = []
    @Entry var codeDiagnostics: [CodeDiagnostic] = []
    @Entry var codeEditAction: CodeEditAction? = nil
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

    /// Draws semantic highlights, such as a language server's semantic
    /// tokens, over the syntax colors of ``CodeEditor``s.
    ///
    /// The editor moves them with edits until a different array arrives, so
    /// pass highlights computed for the editor's current text.
    public func codeSemanticHighlights(_ highlights: [SemanticHighlight]) -> some View {
        environment(\.codeSemanticHighlights, highlights)
    }

    /// Shows diagnostics in ``CodeEditor``s: underlines, gutter marks and
    /// inline messages. The editor moves them with edits until a different
    /// array arrives.
    public func codeDiagnostics(_ diagnostics: [CodeDiagnostic]) -> some View {
        environment(\.codeDiagnostics, diagnostics)
    }

    /// Offers completions in ``CodeEditor``s: the list opens when one of
    /// `triggerCharacters` is typed, after two word characters, or on
    /// Escape (macOS). Typing filters it, ↑ and ↓ select, Return or Tab
    /// insert the selected candidate (snippets select their first
    /// placeholder), and Escape closes it.
    ///
    /// - Parameters:
    ///   - triggerCharacters: Characters that open the list, such as `.`.
    ///   - provider: Returns the candidates for a text and insertion point,
    ///     for example from a language server.
    public func codeCompletions(
        triggerCharacters: Set<Character> = [],
        provider: @escaping CodeCompletionProvider
    ) -> some View {
        environment(\.codeCompletions, CodeCompletionSettings(triggerCharacters: triggerCharacters, provider: provider))
    }

    /// Shows hover information in ``CodeEditor``s when the pointer rests
    /// over text (macOS).
    public func codeHover(provider: @escaping CodeHoverProvider) -> some View {
        environment(\.codeHover, CodeHoverSettings(provider: provider))
    }

    /// Calls `action` after each edit of a ``CodeEditor``'s text, with the
    /// edited range in the new text, the change in length and the new text,
    /// for forwarding edits to a language server incrementally.
    public func onCodeEdit(
        perform action: @escaping @MainActor @Sendable (_ editedRange: NSRange, _ changeInLength: Int, _ text: String) -> Void
    ) -> some View {
        environment(\.codeEditAction, CodeEditAction(action: action))
    }
}
#endif
