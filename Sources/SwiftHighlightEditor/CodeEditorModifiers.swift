#if os(macOS) || os(iOS)
public import SwiftUI
public import SwiftHighlight
public import UniformTypeIdentifiers

/// An action called after each edit of a ``CodeEditor``'s text.
public struct CodeEditAction: Sendable {
    let action: @MainActor @Sendable (_ editedRange: NSRange, _ changeInLength: Int, _ text: String) -> Void
}

/// Completion settings of a ``CodeEditor``.
public struct CodeCompletionSettings: Sendable {
    let triggerCharacters: Set<Character>
    let provider: CodeCompletionProvider
}

/// A snippet for a ``CodeEditor`` to insert, with
/// `codeSnippetInsertion(_:)`.
///
/// Each value is inserted once: create a new one for each insertion.
public struct CodeSnippetInsertion: Hashable, Sendable, Identifiable {
    /// Identifies this insertion.
    public let id: UUID
    /// The snippet, in `CodeSnippet` syntax.
    public var snippet: String
    /// The UTF-16 range of the editor's text to replace, or `nil` for the
    /// selection.
    public var range: NSRange?

    /// Creates an insertion of `snippet` in place of `range`, or of the
    /// selection when `range` is `nil`.
    public init(_ snippet: String, replacing range: NSRange? = nil) {
        id = UUID()
        self.snippet = snippet
        self.range = range
    }
}

/// A change for a ``CodeEditor`` to make to its text, with
/// `codeTextReplacement(_:)`, such as replacing matches of a search.
///
/// Each value is applied once: create a new one for each change.
public struct CodeTextReplacement: Hashable, Sendable, Identifiable {
    /// Identifies this change.
    public let id: UUID
    /// The UTF-16 range of the editor's text to replace.
    public var range: NSRange
    /// The new text.
    public var replacement: String
    /// The text the range must hold, or `nil` to replace whatever it holds.
    /// When the editor's text differs, as after an edit the caller hasn't
    /// seen yet, nothing is replaced.
    public var expectedText: String?
    /// The name of the change in the Undo menu, such as "Replace All".
    public var actionName: String?

    /// Creates a change of `range` to `replacement`.
    public init(range: NSRange, with replacement: String, expecting expectedText: String? = nil, actionName: String? = nil) {
        id = UUID()
        self.range = range
        self.replacement = replacement
        self.expectedText = expectedText
        self.actionName = actionName
    }
}

/// Hover settings of a ``CodeEditor``.
public struct CodeHoverSettings: Sendable {
    let provider: CodeHoverProvider
}

/// The go-to-definition action of a ``CodeEditor``.
public struct CodeDefinitionSettings: Sendable {
    let action: CodeDefinitionAction
}

/// The fix provider of a ``CodeEditor``.
public struct CodeFixSettings: Sendable {
    let provider: CodeFixProvider
}

extension EnvironmentValues {
    @Entry var codeFixes: CodeFixSettings? = nil
    @Entry var codeCompletions: CodeCompletionSettings? = nil
    @Entry var codeHover: CodeHoverSettings? = nil
    @Entry var codeDefinition: CodeDefinitionSettings? = nil
    @Entry var codeFileDrop: CodeFileDropSettings? = nil
    @Entry var codeFilePaste: CodeFilePasteSettings? = nil
    @Entry var codeChecksSpelling = false
    @Entry var codeClosesBrackets = true
    @Entry var codeHighlightsMatchingBrackets = true
    @Entry var codeShowsInvisibleCharacters = false
    @Entry var codePageGuideColumn: Int? = nil
    @Entry var codeAllowsFolding = true
    @Entry var codeIndentation: CodeIndentation = .automatic
    @Entry var codeSemanticHighlights: [SemanticHighlight] = []
    @Entry var codeDiagnostics: [CodeDiagnostic] = []
    @Entry var codeEditAction: CodeEditAction? = nil
    @Entry var codeTextReplacement: CodeTextReplacement? = nil
    @Entry var codeSnippetInsertion: CodeSnippetInsertion? = nil
    @Entry var codeEditorDocument: CodeEditorDocument? = nil
}

/// Which document, and which loaded version of it, a ``CodeEditor`` shows;
/// see `codeEditorDocument(_:)`.
public struct CodeEditorDocument: Hashable, @unchecked Sendable {
    // Only made from `Sendable` values.
    let value: AnyHashable

    init(_ value: some Hashable & Sendable) {
        self.value = AnyHashable(value)
    }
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

    /// Sets how ``CodeEditor``s indent with Tab, Shift Right, Shift Left
    /// and new lines: tabs, a number of spaces, or `CodeIndentation.automatic`
    /// (the default), which follows the document.
    public func codeIndentation(_ indentation: CodeIndentation) -> some View {
        environment(\.codeIndentation, indentation)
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

    /// Goes to definitions in ``CodeEditor``s: Command-click (macOS) calls
    /// `action` with the clicked character's UTF-16 offset, and a menu item
    /// or key equivalent sending `CodeTextView.goToDefinition(_:)` calls it
    /// with the insertion point.
    public func codeDefinition(perform action: @escaping CodeDefinitionAction) -> some View {
        environment(\.codeDefinition, CodeDefinitionSettings(action: action))
    }

    /// Takes files dropped on ``CodeEditor``s, such as images dragged from
    /// the Finder or the Files app: the insertion point moves to where they
    /// were dropped and `action` gets the files and that UTF-16 offset, so
    /// it can insert a reference to them. Drops of other files and of text
    /// work as before.
    ///
    /// ```swift
    /// CodeEditor(text: $source, language: "typst")
    ///     .codeFileDrop(of: [.image]) { files, offset in
    ///         // Copy the files next to the document, then insert
    ///         // `#image("…")` at `offset`.
    ///     }
    /// ```
    ///
    /// - Parameters:
    ///   - types: The types of files to take; a file is taken when its type
    ///     conforms to one of them.
    ///   - action: Gets the dropped files and the offset. On iOS and iPadOS
    ///     the files are temporary copies.
    public func codeFileDrop(of types: [UTType] = [.image], perform action: @escaping CodeFileDropAction) -> some View {
        environment(\.codeFileDrop, CodeFileDropSettings(types: types, action: action))
    }

    /// Takes files and image data pasted into ``CodeEditor``s, such as a
    /// screenshot, a copied photo or files copied in the Finder or the Files
    /// app: `action` gets them as files, with the selected UTF-16 range, so
    /// it can insert a reference to them. When the pasteboard also has plain
    /// text, as after copying table cells, the text is pasted; copied files
    /// are taken even so. Everything else pastes as before.
    ///
    /// ```swift
    /// CodeEditor(text: $source, language: "typst")
    ///     .codeFilePaste(of: [.png, .jpeg]) { files, range in
    ///         // Copy the files next to the document, then replace `range`
    ///         // with `#image("…")`.
    ///     }
    /// ```
    ///
    /// - Parameters:
    ///   - types: The types to take, preferred ones first: when the same
    ///     content was copied in several types, the first of these is used.
    ///   - action: Gets the files and the range. Pasted data, and everything
    ///     on iOS and iPadOS, is a temporary copy.
    public func codeFilePaste(of types: [UTType] = [.image], perform action: @escaping CodeFilePasteAction) -> some View {
        environment(\.codeFilePaste, CodeFilePasteSettings(types: types, action: action))
    }

    /// Offers fixes for diagnostics in ``CodeEditor``s: ⌘. and, on macOS,
    /// the context menu over a diagnostic show `provider`'s fixes for the
    /// diagnostics there in a menu, and choosing one applies it as one
    /// undoable change.
    public func codeFixes(provider: @escaping CodeFixProvider) -> some View {
        environment(\.codeFixes, CodeFixSettings(provider: provider))
    }

    /// Turns spell checking in ``CodeEditor``s on or off. On macOS only
    /// prose is checked (see ``CodeTextView/checksSpelling``); iOS checks
    /// all text. Off by default.
    public func codeSpellChecking(_ enabled: Bool = true) -> some View {
        environment(\.codeChecksSpelling, enabled)
    }

    /// Inserts a snippet into ``CodeEditor``s when `insertion` changes to a
    /// new value, and selects its first tab stop. Tab then selects the next
    /// stop and Shift-Tab the previous one, as after accepting a snippet
    /// completion (see ``CodeTextView/insertSnippet(_:)``). The edit reaches
    /// the text binding like typing, and can be undone.
    public func codeSnippetInsertion(_ insertion: CodeSnippetInsertion?) -> some View {
        environment(\.codeSnippetInsertion, insertion)
    }

    /// Replaces text in ``CodeEditor``s when `replacement` changes to a new
    /// value, and selects the new text. The edit reaches the text binding
    /// like typing, and is one step in the Undo menu (see
    /// ``CodeTextView/replaceText(in:with:actionName:)``).
    public func codeTextReplacement(_ replacement: CodeTextReplacement?) -> some View {
        environment(\.codeTextReplacement, replacement)
    }

    /// Calls `action` after each edit of a ``CodeEditor``'s text, with the
    /// edited range in the new text, the change in length and the new text,
    /// for forwarding edits to a language server incrementally.
    public func onCodeEdit(
        perform action: @escaping @MainActor @Sendable (_ editedRange: NSRange, _ changeInLength: Int, _ text: String) -> Void
    ) -> some View {
        environment(\.codeEditAction, CodeEditAction(action: action))
    }

    /// Names the document and the loaded version of it that ``CodeEditor``s
    /// show, such as a file's identifier and a count of reloads from disk.
    ///
    /// Change the value when the text binding gets another document or a
    /// newly read version of the same one. The editor then takes the bound
    /// text as a new start: it removes its Undo and Redo steps, so an Undo
    /// from the previous version can't edit the new one, even when both
    /// read the same. Keep the value for everything else, such as a save,
    /// the editor's own edits coming back through the binding, or another
    /// view's edits of the same document.
    ///
    /// Without this modifier, and while the value stays the same, text that
    /// the binding gets from outside also removes the editor's Undo and Redo
    /// steps, since they refer to the replaced text. Steps that other views
    /// or the app registered with the window's undo manager stay. While an
    /// input method composes text, new text from the binding waits until
    /// the composition is committed or cancelled; a committed composition
    /// is published as an edit first.
    ///
    /// ```swift
    /// CodeEditor(text: $file.draft, language: "swift")
    ///     .codeEditorDocument(DocumentVersion(id: file.id, generation: file.loadCount))
    /// ```
    public func codeEditorDocument(_ document: some Hashable & Sendable) -> some View {
        environment(\.codeEditorDocument, CodeEditorDocument(document))
    }
}
#endif
