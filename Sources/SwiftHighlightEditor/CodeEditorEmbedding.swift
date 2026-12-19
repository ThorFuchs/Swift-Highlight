#if os(macOS) || os(iOS)
public import Foundation
public import SwiftUI

/// Where the caret of a ``CodeEditor`` reached the edge of its text, or a
/// key that asks to leave the editor. Reported to the handler of
/// ``SwiftUICore/View/codeEditorBoundary(_:)``.
///
/// A host that shows several editors in one document, such as a block
/// editor that edits one block at a time, moves on to the next block.
public enum CodeEditorBoundary: Sendable, Hashable {
    /// Up on the first visual line. `column` is the caret's UTF-16 offset
    /// from the start of its line.
    case top(column: Int)
    /// Down on the last visual line. `column` is the caret's UTF-16 offset
    /// from the start of its line.
    case bottom(column: Int)
    /// Escape, with no completion list open and no marked text.
    case escape
    /// Command-Return.
    case commandReturn
}

/// A request to focus a ``CodeEditor`` and select a range of its text; see
/// ``SwiftUICore/View/codeEditorFocus(_:)``. Each new `id` is a new request.
public struct CodeEditorFocusRequest: Hashable, Sendable, Identifiable {
    /// The request's identity: the editor acts once per `id`.
    public let id: UUID
    /// The UTF-16 range to select, clamped to the text. An empty range is an
    /// insertion point.
    public var selection: NSRange

    /// A request to select a UTF-16 range.
    public init(selecting selection: NSRange) {
        id = UUID()
        self.selection = selection
    }

    /// A request for an insertion point at a UTF-16 offset.
    public init(insertionPoint offset: Int) {
        self.init(selecting: NSRange(location: max(offset, 0), length: 0))
    }
}

/// How a ``CodeEditor`` sizes itself.
public enum CodeEditorSizing: Sendable, Hashable {
    /// The editor fills the space it is offered and scrolls its text.
    case scrolls
    /// The editor is as tall as its text and doesn't scroll vertically, for
    /// an editor inside a scroll view (for example one block of a longer
    /// document). Scroll wheel events and caret scrolling go to the
    /// enclosing scroll view.
    case fitsContent
}

struct CodeEditorBoundaryHandler {
    let handle: @MainActor (CodeEditorBoundary) -> Bool
}

extension EnvironmentValues {
    @Entry var codeEditorBoundary: CodeEditorBoundaryHandler? = nil
    @Entry var codeEditorFocusRequest: CodeEditorFocusRequest? = nil
    @Entry var codeEditorSizing: CodeEditorSizing = .scrolls
}

extension View {
    /// Reports when the caret of ``CodeEditor``s reaches the first or last
    /// line and the user presses Up or Down, and Escape and Command-Return
    /// (macOS; iOS reports nothing yet). Return true from `handler` when the
    /// host handled it; the editor then doesn't move its caret. Completion
    /// lists and marked text keep their keys.
    public func codeEditorBoundary(_ handler: @escaping @MainActor (CodeEditorBoundary) -> Bool) -> some View {
        environment(\.codeEditorBoundary, CodeEditorBoundaryHandler(handle: handler))
    }

    /// Focuses ``CodeEditor``s and selects a range when `request` changes to
    /// a new value, and scrolls the selection into view.
    public func codeEditorFocus(_ request: CodeEditorFocusRequest?) -> some View {
        environment(\.codeEditorFocusRequest, request)
    }

    /// Sets how ``CodeEditor``s size themselves; ``CodeEditorSizing/scrolls``
    /// by default.
    public func codeEditorSizing(_ sizing: CodeEditorSizing) -> some View {
        environment(\.codeEditorSizing, sizing)
    }
}
#endif
