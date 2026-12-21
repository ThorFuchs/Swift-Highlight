#if os(macOS) || os(iOS)
#if os(macOS)
import AppKit
#else
import UIKit
#endif

@available(macOS 27, iOS 27, *)
extension CodeTextView {
    /// Shows `text` as a newly loaded document: after a reload from disk or
    /// a switch to another document. Unlike setting ``string``, it also
    /// removes the view's Undo and Redo steps (see ``resetUndoHistory()``),
    /// so an Undo from the previous text can't edit the new one.
    ///
    /// Edit observers and a ``CodeEditor``'s `onCodeEdit(perform:)` see the
    /// change, as with ``string``. The selection moves to the start.
    public func loadText(_ text: String) {
        if !string.utf8.elementsEqual(text.utf8) {
            string = text
        }
        #if os(macOS)
        setSelectedRange(NSRange(location: 0, length: 0))
        #else
        selectedRange = NSRange(location: 0, length: 0)
        #endif
        resetUndoHistory()
    }

    /// Removes the view's Undo and Redo steps, for text that replaced the
    /// edited one without being an edit, such as a reload. Steps that other
    /// views or the app registered with a shared undo manager, such as the
    /// window's, stay.
    public func resetUndoHistory() {
        guard let undoManager else { return }
        #if os(macOS)
        breakUndoCoalescing()
        #endif
        // AppKit registers its steps with the text view; the storages are
        // included for text systems that register with them.
        undoManager.removeAllActions(withTarget: self)
        if let storage = textStorage as NSTextStorage? {
            undoManager.removeAllActions(withTarget: storage)
        }
        if let content = textLayoutManager?.textContentManager {
            undoManager.removeAllActions(withTarget: content)
        }
        #if os(iOS)
        // UIKit text views keep their own undo manager, whose steps target
        // private objects. Nothing else registers with it, so all of its
        // steps go; a shared manager from the responder chain stays.
        if undoManager !== next?.undoManager {
            undoManager.removeAllActions()
        }
        #endif
    }

    /// Whether an input method is composing text that isn't committed yet.
    var isComposingText: Bool {
        #if os(macOS)
        hasMarkedText()
        #else
        markedTextRange != nil
        #endif
    }
}
#endif
