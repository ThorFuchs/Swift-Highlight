#if os(macOS) || os(iOS)
#if os(macOS)
public import AppKit
#else
public import UIKit
#endif
public import Foundation
public import UniformTypeIdentifiers

/// Called when files are dropped on a ``CodeTextView`` or ``CodeEditor``,
/// with the dropped files and the UTF-16 offset where they were dropped.
///
/// The insertion point is already at `offset` when it's called, so the
/// action can insert text there, such as a reference to a copy of the files.
/// On iOS and iPadOS the URLs point to copies in a temporary folder that the
/// system may remove later; copy what you keep.
public typealias CodeFileDropAction = @MainActor @Sendable (_ files: [URL], _ offset: Int) -> Void

/// The file drop of a ``CodeEditor``: which files it takes and what it does
/// with them.
public struct CodeFileDropSettings: Sendable {
    let types: [UTType]
    let action: CodeFileDropAction

    /// Whether a file of this type is taken: it conforms to one of the
    /// types.
    func accepts(_ type: UTType) -> Bool {
        types.contains { type.conforms(to: $0) }
    }
}

@available(macOS 27, iOS 27, *)
extension CodeTextView {
    /// The files among `urls` that the drop takes: file URLs whose type
    /// conforms to one of `types`. Types come from the file name extension,
    /// so this works for files that no longer exist, such as promised ones.
    nonisolated static func droppableFiles(_ urls: [URL], types: [UTType]) -> [URL] {
        urls.filter { url in
            guard url.isFileURL, !url.hasDirectoryPath,
                  let type = UTType(filenameExtension: url.pathExtension) else { return false }
            return types.contains { type.conforms(to: $0) }
        }
    }

    /// Drops files at a UTF-16 offset: moves the insertion point there and
    /// calls ``fileDropAction``.
    /// - Returns: Whether there was an action to call.
    @discardableResult
    func dropFiles(_ files: [URL], at offset: Int) -> Bool {
        guard let fileDropAction, !files.isEmpty else { return false }
        #if os(macOS)
        let length = (string as NSString).length
        #else
        let length = ((text ?? "") as NSString).length
        #endif
        let location = min(max(0, offset), length)
        #if os(macOS)
        setSelectedRange(NSRange(location: location, length: 0))
        #else
        selectedRange = NSRange(location: location, length: 0)
        #endif
        fileDropAction(files, location)
        return true
    }
}

#if os(macOS)
@available(macOS 27, *)
extension CodeTextView {
    /// The dragged files the drop takes, from the dragging pasteboard.
    func droppableFiles(in pasteboard: NSPasteboard) -> [URL] {
        guard fileDropAction != nil, isEditable else { return [] }
        let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true])
            as? [URL] ?? []
        return Self.droppableFiles(urls, types: fileDropTypes)
    }

    /// Offers to copy dragged files that ``fileDropAction`` takes; other
    /// drags work as in any text view.
    public override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        let operation = super.draggingEntered(sender)
        return droppableFiles(in: sender.draggingPasteboard).isEmpty ? operation : .copy
    }

    /// Offers to copy dragged files that ``fileDropAction`` takes, with the
    /// insertion point following the pointer.
    public override func draggingUpdated(_ sender: any NSDraggingInfo) -> NSDragOperation {
        let operation = super.draggingUpdated(sender)
        return droppableFiles(in: sender.draggingPasteboard).isEmpty ? operation : .copy
    }

    /// Drops files that ``fileDropAction`` takes where the pointer is (see
    /// ``CodeFileDropAction``); other drops work as in any text view.
    public override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        let files = droppableFiles(in: sender.draggingPasteboard)
        guard !files.isEmpty else { return super.performDragOperation(sender) }
        let point = convert(sender.draggingLocation, from: nil)
        let offset = characterIndexForInsertion(at: point)
        cleanUpAfterDragOperation()
        window?.makeFirstResponder(self)
        return dropFiles(files, at: offset)
    }
}
#else
/// Takes file drops for a ``CodeTextView`` on iOS and iPadOS: it loads the
/// files and calls the view's ``CodeTextView/fileDropAction``.
@available(iOS 27, *)
@MainActor
final class CodeFileDropDelegate: NSObject, UITextDropDelegate {
    weak var owner: CodeTextView?

    /// The item providers of a session that the drop takes.
    private func droppableProviders(_ session: any UIDropSession) -> [NSItemProvider] {
        guard let owner, owner.fileDropAction != nil, owner.isEditable else { return [] }
        let types = owner.fileDropTypes
        return session.items.map(\.itemProvider).filter { provider in
            provider.registeredContentTypes.contains { type in types.contains { type.conforms(to: $0) } }
        }
    }

    func textDroppableView(
        _ textDroppableView: UIView & UITextDroppable, proposalForDrop drop: any UITextDropRequest
    ) -> UITextDropProposal {
        guard !droppableProviders(drop.dropSession).isEmpty else { return drop.suggestedProposal }
        let proposal = UITextDropProposal(operation: .copy)
        // The text view inserts nothing itself; the action does.
        proposal.dropPerformer = .delegate
        return proposal
    }

    func textDroppableView(_ textDroppableView: UIView & UITextDroppable, willPerformDrop drop: any UITextDropRequest) {
        guard let owner else { return }
        let providers = droppableProviders(drop.dropSession)
        guard !providers.isEmpty else { return }
        let offset = owner.offset(from: owner.beginningOfDocument, to: drop.dropPosition)
        let types = owner.fileDropTypes
        Task { @MainActor [weak owner] in
            var files: [URL] = []
            for provider in providers {
                if let url = await Self.copy(of: provider, types: types) { files.append(url) }
            }
            owner?.dropFiles(files, at: offset)
        }
    }

    /// Loads a provider's file and copies it to a temporary folder of its
    /// own, keeping its name.
    private static func copy(of provider: NSItemProvider, types: [UTType]) async -> URL? {
        guard let type = provider.registeredContentTypes.first(where: { type in
            types.contains { type.conforms(to: $0) }
        }) else { return nil }
        let name = provider.suggestedName
        return await withCheckedContinuation { continuation in
            _ = provider.loadFileRepresentation(for: type, openInPlace: false) { url, _, _ in
                guard let url else {
                    continuation.resume(returning: nil)
                    return
                }
                let folder = FileManager.default.temporaryDirectory
                    .appendingPathComponent("CodeFileDrop-\(UUID().uuidString)", isDirectory: true)
                var fileName = name ?? url.deletingPathExtension().lastPathComponent
                if let ext = type.preferredFilenameExtension, (fileName as NSString).pathExtension.isEmpty {
                    fileName += ".\(ext)"
                }
                let copy = folder.appendingPathComponent(fileName)
                do {
                    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                    try FileManager.default.copyItem(at: url, to: copy)
                    continuation.resume(returning: copy)
                } catch {
                    continuation.resume(returning: nil)
                }
            }
        }
    }
}
#endif
#endif
