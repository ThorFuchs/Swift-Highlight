#if os(macOS) || os(iOS)
public import SwiftUI
#if os(macOS)
public import AppKit
#else
public import UIKit
#endif
public import SwiftHighlight
import SwiftHighlightApple
import SwiftHighlightSwiftUI

/// An editable, syntax-highlighted code editor for SwiftUI on macOS, iOS and
/// iPadOS.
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
@available(macOS 27, iOS 27, *)
public struct CodeEditor {
    @Binding var text: String
    let language: String?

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

    @MainActor
    fileprivate func makeEditor(coordinator: Coordinator, environment: EnvironmentValues) -> CodeEditorView {
        let editor = CodeEditorView(frame: CGRect(x: 0, y: 0, width: 400, height: 300))
        editor.textView.delegate = coordinator
        editor.textView.string = text
        coordinator.lastText = text
        update(editor, environment: environment)
        return editor
    }

    @MainActor
    fileprivate func updateEditor(_ editor: CodeEditorView, coordinator: Coordinator, environment: EnvironmentValues) {
        coordinator.parent = self
        if text != coordinator.lastText {
            coordinator.lastText = text
            if editor.textView.string != text {
                editor.textView.string = text
            }
        }
        update(editor, environment: environment)
    }

    @MainActor
    private func update(_ editor: CodeEditorView, environment: EnvironmentValues) {
        let textView = editor.textView
        if textView.language != language { textView.language = language }
        if textView.theme != environment.codeTheme { textView.theme = environment.codeTheme }
        let settings = CodeEditorEnvironment(environment)
        if textView.lineDecorations != settings.decorations {
            textView.lineDecorations = settings.decorations
        }
        let showsNumbers = settings.firstLineNumber != nil
        if editor.showsLineNumbers != showsNumbers { editor.showsLineNumbers = showsNumbers }
        let first = settings.firstLineNumber ?? 1
        if editor.firstLineNumber != first { editor.firstLineNumber = first }
        if editor.wrapsLines != settings.wrapsLines { editor.wrapsLines = settings.wrapsLines }
        if textView.isEditable != environment.isEnabled { textView.isEditable = environment.isEnabled }
    }

    /// Writes the text view's edits back to the binding.
    @MainActor
    public final class Coordinator: NSObject {
        var parent: CodeEditor
        var lastText = ""

        init(parent: CodeEditor) {
            self.parent = parent
        }

        fileprivate func textChanged(_ text: String) {
            lastText = text
            parent.text = text
        }
    }
}

#if os(macOS)
@available(macOS 27, *)
extension CodeEditor: NSViewRepresentable {
    /// Creates the editor view.
    public func makeNSView(context: Context) -> CodeEditorView {
        makeEditor(coordinator: context.coordinator, environment: context.environment)
    }

    /// Applies binding and environment changes to the editor view.
    public func updateNSView(_ editor: CodeEditorView, context: Context) {
        updateEditor(editor, coordinator: context.coordinator, environment: context.environment)
    }

    /// Creates the coordinator that writes edits back to the binding.
    public func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }
}

@available(macOS 27, *)
extension CodeEditor.Coordinator: NSTextViewDelegate {
    /// Copies the edited text into the binding.
    public func textDidChange(_ notification: Notification) {
        guard let textView = notification.object as? NSTextView else { return }
        textChanged(textView.string)
    }
}
#else
@available(iOS 27, *)
extension CodeEditor: UIViewRepresentable {
    /// Creates the editor view.
    public func makeUIView(context: Context) -> CodeEditorView {
        makeEditor(coordinator: context.coordinator, environment: context.environment)
    }

    /// Applies binding and environment changes to the editor view.
    public func updateUIView(_ editor: CodeEditorView, context: Context) {
        updateEditor(editor, coordinator: context.coordinator, environment: context.environment)
    }

    /// Creates the coordinator that writes edits back to the binding.
    public func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }
}

@available(iOS 27, *)
extension CodeEditor.Coordinator: UITextViewDelegate {
    /// Copies the edited text into the binding.
    public func textViewDidChange(_ textView: UITextView) {
        textChanged(textView.text ?? "")
    }
}
#endif
#endif
