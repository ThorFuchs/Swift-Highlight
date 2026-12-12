#if os(macOS)
public import SwiftUI
public import AppKit
public import SwiftHighlight
import SwiftHighlightApple
import SwiftHighlightSwiftUI

/// An editable, syntax-highlighted code editor for SwiftUI on macOS.
///
/// `CodeEditor` wraps ``CodeEditorView`` and reads the same environment as
/// `CodeView`: the theme from `codeTheme(_:)` or `codePalette(_:)`, line
/// numbers from `codeLineNumbers(_:startingAt:)`, decorations from
/// `codeLineDecorations(_:)` and wrapping from `codeLineWrapping(_:)`. Line
/// numbers are on unless turned off. A disabled editor is read-only.
///
/// ```swift
/// struct ScriptEditor: View {
///     @State private var script = "print(\"Hello\")"
///
///     var body: some View {
///         CodeEditor(text: $script, language: "swift")
///             .codePalette(AdaptiveCodePalette(light: .xcode, dark: .vs2015))
///             .codeHighlightedLines([1])
///     }
/// }
/// ```
@available(macOS 27, *)
public struct CodeEditor: NSViewRepresentable {
    @Binding private var text: String
    private let language: String?

    /// Creates an editor.
    ///
    /// - Parameters:
    ///   - text: The edited source.
    ///   - language: A registered language name or alias, or `nil` for plain
    ///     text.
    public init(text: Binding<String>, language: String?) {
        _text = text
        self.language = language
    }

    /// Creates the editor view.
    public func makeNSView(context: Context) -> CodeEditorView {
        let editor = CodeEditorView(frame: NSRect(x: 0, y: 0, width: 400, height: 300))
        editor.textView.delegate = context.coordinator
        editor.textView.string = text
        context.coordinator.lastText = text
        update(editor, environment: context.environment)
        return editor
    }

    /// Applies binding and environment changes to the editor view.
    public func updateNSView(_ editor: CodeEditorView, context: Context) {
        context.coordinator.parent = self
        if text != context.coordinator.lastText {
            context.coordinator.lastText = text
            if editor.textView.string != text {
                editor.textView.string = text
            }
        }
        update(editor, environment: context.environment)
    }

    private func update(_ editor: CodeEditorView, environment: EnvironmentValues) {
        let textView = editor.textView
        if textView.language != language { textView.language = language }
        if textView.theme != environment.codeTheme { textView.theme = environment.codeTheme }
        let editorEnvironment = CodeEditorEnvironment(environment)
        if textView.lineDecorations != editorEnvironment.decorations {
            textView.lineDecorations = editorEnvironment.decorations
        }
        let showsNumbers = editorEnvironment.firstLineNumber != nil
        if editor.showsLineNumbers != showsNumbers { editor.showsLineNumbers = showsNumbers }
        let first = editorEnvironment.firstLineNumber ?? 1
        if editor.firstLineNumber != first { editor.firstLineNumber = first }
        if editor.wrapsLines != editorEnvironment.wrapsLines { editor.wrapsLines = editorEnvironment.wrapsLines }
        if textView.isEditable != environment.isEnabled { textView.isEditable = environment.isEnabled }
    }

    /// Creates the coordinator that writes edits back to the binding.
    public func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    /// Writes the text view's edits back to the binding.
    @MainActor
    public final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: CodeEditor
        var lastText = ""

        init(parent: CodeEditor) {
            self.parent = parent
        }

        /// Copies the edited text into the binding.
        public func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            let text = textView.string
            lastText = text
            parent.text = text
        }
    }
}
#endif
