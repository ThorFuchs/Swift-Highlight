#if os(macOS) || os(iOS)
public import SwiftUI
#if os(macOS)
public import AppKit
#else
public import UIKit
#endif
public import SwiftHighlight
import Foundation
import UniformTypeIdentifiers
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
/// `codeBracketClosing(_:)`, `codeBracketMatching(_:)`,
/// `codeInvisibleCharacters(_:)` and `codePageGuide(column:)` configure the
/// editor-only features.
///
/// Pass a selection binding, as with `TextEditor`, to follow the cursor (for
/// a status bar showing line and column) or to move it (Go to Line); the
/// editor scrolls to a selection set from outside:
///
/// ```swift
/// struct ScriptEditor: View {
///     @State private var script = "print(\"Hello\")"
///     @State private var selection: TextSelection?
///
///     var body: some View {
///         CodeEditor(text: $script, selection: $selection, language: "swift")
///         Button("Go to Start") {
///             selection = TextSelection(insertionPoint: script.startIndex)
///         }
///     }
/// }
/// ```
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
    let selection: Binding<TextSelection?>?
    let language: String?

    /// Creates an editor.
    ///
    /// - Parameters:
    ///   - text: The edited source.
    ///   - language: A registered language name or alias, or `nil` for plain
    ///     text.
    public init(text: Binding<String>, language: String?) {
        _text = text
        selection = nil
        self.language = language
    }

    /// Creates an editor that reads and writes the selection.
    ///
    /// - Parameters:
    ///   - text: The edited source.
    ///   - selection: The selection, with indices into `text`. The editor
    ///     updates it as the cursor moves; setting it selects that text and
    ///     scrolls to it. Several ranges are supported on macOS; iOS selects
    ///     the first.
    ///   - language: A registered language name or alias, or `nil` for plain
    ///     text.
    public init(text: Binding<String>, selection: Binding<TextSelection?>, language: String?) {
        _text = text
        self.selection = selection
        self.language = language
    }

    @MainActor
    fileprivate func makeEditor(coordinator: Coordinator, environment: EnvironmentValues) -> CodeEditorView {
        let editor = CodeEditorView(frame: CGRect(x: 0, y: 0, width: 400, height: 300))
        editor.textView.delegate = coordinator
        editor.textView.string = text
        coordinator.lastText = Coordinator.contiguous(text)
        coordinator.lastDocument = environment.codeEditorDocument
        coordinator.document = environment.codeEditorDocument
        coordinator.editor = editor
        coordinator.editObservation = editor.textView.addEditObserver { [weak coordinator, weak editor] range, delta in
            guard let coordinator, let editor else { return }
            coordinator.textStorageDidEdit()
            coordinator.editAction?.action(range, delta, editor.textView.string)
        }
        coordinator.observeUndo()
        editor.textView.onCompositionEnd = { [weak coordinator] in
            // A cancelled composition may change no text, so nothing else
            // lets deferred text from the binding in.
            guard let coordinator, coordinator.hasDeferredBinding else { return }
            coordinator.publishText()
        }
        update(editor, environment: environment)
        applyOverlays(to: editor, coordinator: coordinator, environment: environment)
        applySelection(to: editor, coordinator: coordinator)
        return editor
    }

    @MainActor
    fileprivate func updateEditor(_ editor: CodeEditorView, coordinator: Coordinator, environment: EnvironmentValues) {
        coordinator.parent = self
        coordinator.document = environment.codeEditorDocument
        coordinator.applyBinding()
        update(editor, environment: environment)
        applyOverlays(to: editor, coordinator: coordinator, environment: environment)
        applySelection(to: editor, coordinator: coordinator)
    }

    /// Applies semantic highlights and diagnostics when the environment's
    /// arrays changed; between changes the editor moves its copies with
    /// edits, so an unchanged, older array must not reset them.
    @MainActor
    private func applyOverlays(to editor: CodeEditorView, coordinator: Coordinator, environment: EnvironmentValues) {
        coordinator.editAction = environment.codeEditAction
        let completions = environment.codeCompletions
        editor.textView.completionProvider = completions?.provider
        editor.textView.completionTriggerCharacters = completions?.triggerCharacters ?? []
        editor.textView.hoverProvider = environment.codeHover?.provider
        editor.textView.definitionAction = environment.codeDefinition?.action
        editor.textView.fixProvider = environment.codeFixes?.provider
        editor.textView.fileDropAction = environment.codeFileDrop?.action
        editor.textView.fileDropTypes = environment.codeFileDrop?.types ?? [.image]
        editor.textView.filePasteAction = environment.codeFilePaste?.action
        editor.textView.filePasteTypes = environment.codeFilePaste?.types ?? [.image]
        // Only on changes, so the Edit menu's spelling toggle sticks.
        if environment.codeChecksSpelling != coordinator.lastChecksSpelling {
            coordinator.lastChecksSpelling = environment.codeChecksSpelling
            editor.textView.checksSpelling = environment.codeChecksSpelling
        }
        let highlights = environment.codeSemanticHighlights
        if highlights != coordinator.lastSemanticHighlights {
            coordinator.lastSemanticHighlights = highlights
            editor.textView.semanticHighlights = highlights
        }
        let diagnostics = environment.codeDiagnostics
        if diagnostics != coordinator.lastDiagnostics {
            coordinator.lastDiagnostics = diagnostics
            editor.textView.diagnostics = diagnostics
        }
        if let insertion = environment.codeSnippetInsertion, insertion.id != coordinator.lastSnippetInsertion {
            coordinator.lastSnippetInsertion = insertion.id
            coordinator.insertSnippet(insertion)
        }
        if let replacement = environment.codeTextReplacement, replacement.id != coordinator.lastTextReplacement {
            coordinator.lastTextReplacement = replacement.id
            coordinator.replaceText(replacement)
        }
        #if os(macOS)
        editor.textView.boundaryHandler = environment.codeEditorBoundary?.handle
        #endif
        if let request = environment.codeEditorFocusRequest, request.id != coordinator.lastFocusRequest {
            coordinator.lastFocusRequest = request.id
            coordinator.focus(request)
        }
    }

    /// Selects the binding's selection when it changed from outside.
    @MainActor
    private func applySelection(to editor: CodeEditorView, coordinator: Coordinator) {
        guard let selection = selection?.wrappedValue, selection != coordinator.lastSelection else { return }
        coordinator.lastSelection = selection
        let ranges = CodeEditorSelection.ranges(of: selection, in: text)
        guard let first = ranges.first else { return }
        coordinator.isApplyingSelection = true
        defer { coordinator.isApplyingSelection = false }
        #if os(macOS)
        editor.textView.selectedRanges = ranges.map { NSValue(range: $0) }
        #else
        editor.textView.selectedRange = first
        #endif
        editor.textView.scrollRangeToVisible(first)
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
        let fits = environment.codeEditorSizing == .fitsContent
        if editor.sizesToFitContent != fits { editor.sizesToFitContent = fits }
        let showsNumbers = settings.firstLineNumber != nil
        if editor.showsLineNumbers != showsNumbers { editor.showsLineNumbers = showsNumbers }
        let first = settings.firstLineNumber ?? 1
        if editor.firstLineNumber != first { editor.firstLineNumber = first }
        if editor.wrapsLines != settings.wrapsLines { editor.wrapsLines = settings.wrapsLines }
        if textView.isEditable != environment.isEnabled { textView.isEditable = environment.isEnabled }
        if textView.closesBrackets != environment.codeClosesBrackets {
            textView.closesBrackets = environment.codeClosesBrackets
        }
        if textView.highlightsMatchingBrackets != environment.codeHighlightsMatchingBrackets {
            textView.highlightsMatchingBrackets = environment.codeHighlightsMatchingBrackets
        }
        if textView.showsInvisibleCharacters != environment.codeShowsInvisibleCharacters {
            textView.showsInvisibleCharacters = environment.codeShowsInvisibleCharacters
        }
        if textView.pageGuideColumn != environment.codePageGuideColumn {
            textView.pageGuideColumn = environment.codePageGuideColumn
        }
        if textView.indentation != environment.codeIndentation {
            textView.indentation = environment.codeIndentation
        }
        if textView.allowsFolding != environment.codeAllowsFolding {
            textView.allowsFolding = environment.codeAllowsFolding
        }
    }

    /// Writes the text view's edits back to the binding.
    @MainActor
    public final class Coordinator: NSObject {
        var parent: CodeEditor
        /// The text that the view and the binding last agreed on: the last
        /// published edit or the last text taken from the binding.
        var lastText = ""
        /// The document the view's text and undo history belong to.
        var lastDocument: CodeEditorDocument?
        /// The document the host names now.
        var document: CodeEditorDocument?
        /// Set while the view takes text from the binding, which isn't an
        /// edit to publish.
        private var isApplyingBinding = false
        /// Set while new text from the binding waits for a composition to
        /// end.
        private(set) var hasDeferredBinding = false
        private var publishPending = false
        // Written on the main actor only; read again in `deinit`.
        nonisolated(unsafe) private var undoObservers: [NSObjectProtocol] = []
        weak var editor: CodeEditorView?
        var lastSelection: TextSelection?
        var isApplyingSelection = false
        var lastChecksSpelling: Bool?
        var lastSemanticHighlights: [SemanticHighlight] = []
        var lastDiagnostics: [CodeDiagnostic] = []
        var editAction: CodeEditAction?
        var editObservation: CodeEditObservation?
        var lastSnippetInsertion: UUID?
        var lastTextReplacement: UUID?
        var lastFocusRequest: UUID?
        private var selectionUpdatePending = false

        init(parent: CodeEditor) {
            self.parent = parent
        }

        /// Inserts a snippet after SwiftUI's update, since the edit writes
        /// to the text binding.
        func insertSnippet(_ insertion: CodeSnippetInsertion) {
            RunLoop.main.perform(inModes: [.common]) { [weak self] in
                MainActor.assumeIsolated {
                    guard let textView = self?.editor?.textView else { return }
                    let length = (textView.string as NSString).length
                    if let range = insertion.range {
                        guard NSMaxRange(range) <= length else { return }
                        textView.insertSnippet(insertion.snippet, replacing: range)
                    } else {
                        textView.insertSnippet(insertion.snippet)
                    }
                }
            }
            CFRunLoopWakeUp(RunLoop.main.getCFRunLoop())
        }

        /// Replaces text after SwiftUI's update, since the edit writes to
        /// the text binding.
        func replaceText(_ change: CodeTextReplacement) {
            RunLoop.main.perform(inModes: [.common]) { [weak self] in
                MainActor.assumeIsolated {
                    guard let textView = self?.editor?.textView else { return }
                    let text = textView.string as NSString
                    guard change.range.location != NSNotFound, NSMaxRange(change.range) <= text.length else { return }
                    if let expected = change.expectedText, text.substring(with: change.range) != expected { return }
                    textView.replaceText(in: change.range, with: change.replacement, actionName: change.actionName)
                }
            }
            CFRunLoopWakeUp(RunLoop.main.getCFRunLoop())
        }

        /// Focuses the editor and selects the requested range after
        /// SwiftUI's update, once the editor is in a window.
        func focus(_ request: CodeEditorFocusRequest, attempts: Int = 4) {
            RunLoop.main.perform(inModes: [.common]) { [weak self] in
                MainActor.assumeIsolated {
                    guard let self, let textView = self.editor?.textView else { return }
                    guard textView.window != nil else {
                        if attempts > 1 { self.focus(request, attempts: attempts - 1) }
                        return
                    }
                    let length = (textView.string as NSString).length
                    let location = min(max(request.selection.location, 0), length)
                    let range = NSRange(location: location,
                                        length: min(max(request.selection.length, 0), length - location))
                    #if os(macOS)
                    textView.window?.makeFirstResponder(textView)
                    textView.setSelectedRange(range)
                    #else
                    textView.becomeFirstResponder()
                    textView.selectedRange = range
                    #endif
                    textView.scrollRangeToVisible(range)
                }
            }
            CFRunLoopWakeUp(RunLoop.main.getCFRunLoop())
        }

        // MARK: Text

        /// Publishes the view's text to the binding if it's a committed edit
        /// the binding doesn't have yet: once per edit, whichever of the
        /// delegate, the text storage or the undo manager reports it first.
        /// Text an input method is still composing stays in the view.
        func publishText() {
            publishPending = false
            guard !isApplyingBinding, let textView = editor?.textView else { return }
            guard !textView.isComposingText else { return }
            let text = Self.contiguous(textView.string)
            if !Self.sameBytes(text, lastText) {
                lastText = text
                parent.text = text
            }
            if hasDeferredBinding {
                hasDeferredBinding = false
                // After the text system has finished the edit that ended the
                // composition.
                RunLoop.main.perform(inModes: [.common]) { [weak self] in
                    MainActor.assumeIsolated { self?.applyBinding() }
                }
                CFRunLoopWakeUp(RunLoop.main.getCFRunLoop())
            }
        }

        /// Called for every change of the text storage, including Undo and
        /// Redo, which don't always reach the delegate. Publishes on the
        /// next turn of the run loop, after the text system has finished
        /// the edit, unless the delegate or the undo manager does first.
        func textStorageDidEdit() {
            guard !isApplyingBinding, !publishPending else { return }
            publishPending = true
            RunLoop.main.perform(inModes: [.common]) { [weak self] in
                MainActor.assumeIsolated {
                    guard let self, self.publishPending else { return }
                    self.publishText()
                }
            }
            CFRunLoopWakeUp(RunLoop.main.getCFRunLoop())
        }

        /// Publishes right after Undo and Redo of the view's undo manager.
        func observeUndo() {
            let center = NotificationCenter.default
            for name in [Notification.Name.NSUndoManagerDidUndoChange, .NSUndoManagerDidRedoChange] {
                undoObservers.append(center.addObserver(forName: name, object: nil, queue: nil) { [weak self] note in
                    let manager = (note.object as AnyObject?).map(ObjectIdentifier.init)
                    MainActor.assumeIsolated {
                        guard let self, let undoManager = self.editor?.textView.undoManager,
                              manager == ObjectIdentifier(undoManager) else { return }
                        self.publishText()
                    }
                })
            }
        }

        /// Takes new text or a new document from the binding and the
        /// environment. The editor's own edits coming back change nothing.
        /// Other text replaces the view's text without an undo step and
        /// removes the view's Undo and Redo, which refer to the old text; a
        /// new document does so even when the text is the same. During a
        /// composition this waits until it ends.
        func applyBinding() {
            guard let editor else { return }
            let textView = editor.textView
            let text = Self.contiguous(parent.text)
            let isNewDocument = document != lastDocument
            let isNewText = !Self.sameBytes(text, lastText)
            guard isNewDocument || isNewText else { return }
            guard !textView.isComposingText else {
                hasDeferredBinding = true
                return
            }
            lastDocument = document
            lastText = text
            isApplyingBinding = true
            defer { isApplyingBinding = false }
            if !Self.sameBytes(textView.string, text) {
                textView.string = text
                #if os(macOS)
                if editor.sizesToFitContent { editor.invalidateIntrinsicContentSize() }
                #endif
            }
            textView.resetUndoHistory()
        }

        /// Whether two texts have the same UTF-8 bytes. `==` compares
        /// strings by canonical equivalence, so it can't tell NFC from NFD.
        static func sameBytes(_ a: String, _ b: String) -> Bool {
            let same = a.utf8.withContiguousStorageIfAvailable { a in
                b.utf8.withContiguousStorageIfAvailable { b in
                    guard a.count == b.count else { return false }
                    guard let first = a.baseAddress, let second = b.baseAddress else { return true }
                    return memcmp(first, second, a.count) == 0
                }
            }
            return (same ?? nil) ?? a.utf8.elementsEqual(b.utf8)
        }

        /// The same text in Swift's own storage. A text view's string is a
        /// bridged `NSString`, which Swift reads one character at a time:
        /// each comparison, here or in the binding's owner, then takes many
        /// milliseconds in a large file.
        static func contiguous(_ text: String) -> String {
            guard !text.isContiguousUTF8 else { return text }
            let source = text as NSString
            // Foundation converts in bulk, which is faster than
            // `makeContiguousUTF8()`. It gives up on an unpaired surrogate.
            let count = source.lengthOfBytes(using: String.Encoding.utf8.rawValue)
            var isComplete = false
            if count > 0 {
                let copy = String(unsafeUninitializedCapacity: count) { buffer in
                    var used = 0
                    let all = NSRange(location: 0, length: source.length)
                    var rest = all
                    _ = source.getBytes(
                        buffer.baseAddress, maxLength: count, usedLength: &used,
                        encoding: String.Encoding.utf8.rawValue, options: [],
                        range: all, remaining: &rest
                    )
                    isComplete = rest.length == 0
                    return isComplete ? used : 0
                }
                if isComplete { return copy }
            }
            var copy = text
            copy.makeContiguousUTF8()
            return copy
        }

        deinit {
            for observer in undoObservers { NotificationCenter.default.removeObserver(observer) }
        }

        /// Publishes the text view's selection on the next turn of the main
        /// loop. By then an edit has also published its text, so the indices
        /// refer to the binding's text, and SwiftUI isn't updating views.
        fileprivate func selectionChanged() {
            guard parent.selection != nil, !isApplyingSelection, !selectionUpdatePending else { return }
            selectionUpdatePending = true
            // A run loop block, not the main queue or a main-actor task: the
            // main queue is serial, so it doesn't run blocks while one is
            // running, even from a nested run loop (a modal panel, tracking,
            // a test). The run loop performs blocks in nested runs too.
            RunLoop.main.perform(inModes: [.common]) { [weak self] in
                MainActor.assumeIsolated {
                    self?.publishSelection()
                }
            }
            // Performing a block doesn't wake an idle run loop.
            CFRunLoopWakeUp(RunLoop.main.getCFRunLoop())
        }

        private func publishSelection() {
            selectionUpdatePending = false
            guard let binding = parent.selection, let textView = editor?.textView else { return }
            #if os(macOS)
            let ranges = textView.selectedRanges.map(\.rangeValue)
            #else
            let ranges = [textView.selectedRange]
            #endif
            guard let selection = CodeEditorSelection.selection(for: ranges, in: lastText),
                  selection != lastSelection else { return }
            lastSelection = selection
            binding.wrappedValue = selection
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
    /// The text's height for ``CodeEditorSizing/fitsContent``; otherwise the
    /// offered size.
    public func sizeThatFits(_ proposal: ProposedViewSize, nsView editor: CodeEditorView,
                             context: Context) -> CGSize? {
        guard editor.sizesToFitContent, let width = proposal.width, width.isFinite, width > 0 else { return nil }
        if abs(editor.frame.width - width) > 0.5 {
            editor.setFrameSize(NSSize(width: width, height: max(editor.frame.height, 1)))
            editor.tile()
        }
        return CGSize(width: width, height: editor.contentHeight)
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
        publishText()
    }

    /// Publishes the selection to the binding, if there is one. A
    /// composition that ended without an edit lets deferred text from the
    /// binding in.
    public func textViewDidChangeSelection(_ notification: Notification) {
        if hasDeferredBinding { publishText() }
        selectionChanged()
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
    /// The text's height for ``CodeEditorSizing/fitsContent``; otherwise the
    /// offered size.
    public func sizeThatFits(_ proposal: ProposedViewSize, uiView editor: CodeEditorView,
                             context: Context) -> CGSize? {
        guard editor.sizesToFitContent, let width = proposal.width, width.isFinite, width > 0 else { return nil }
        return CGSize(width: width, height: editor.contentHeight(forWidth: width))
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
        publishText()
    }

    /// Publishes the selection to the binding, if there is one. A
    /// composition that ended without an edit lets deferred text from the
    /// binding in.
    public func textViewDidChangeSelection(_ textView: UITextView) {
        if hasDeferredBinding { publishText() }
        selectionChanged()
    }
}
#endif
#endif
