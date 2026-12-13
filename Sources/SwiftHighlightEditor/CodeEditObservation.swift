#if os(macOS) || os(iOS)
import Foundation

/// Keeps an edit observer of a ``CodeTextView`` registered until it's
/// cancelled or released.
@available(macOS 27, iOS 27, *)
@MainActor
public final class CodeEditObservation {
    private weak var engine: EditorEngine?
    private var id: UUID?

    init(engine: EditorEngine, id: UUID) {
        self.engine = engine
        self.id = id
    }

    /// Stops calling the observer.
    public func cancel() {
        if let id { engine?.removeEditObserver(id) }
        id = nil
    }

    isolated deinit {
        cancel()
    }
}
#endif
