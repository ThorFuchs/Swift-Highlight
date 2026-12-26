#if os(macOS) || os(iOS)
#if os(macOS)
public import AppKit
#else
public import UIKit
#endif
public import Foundation
public import UniformTypeIdentifiers

/// Called when files or image data are pasted into a ``CodeTextView`` or
/// ``CodeEditor``, with the files and the selected UTF-16 range that the
/// paste replaces.
///
/// The view changes no text itself, so the action can replace the range,
/// such as with a reference to a copy of the files. Data without a file of
/// its own, such as a screenshot, is written to a temporary folder first,
/// and so is everything pasted on iOS and iPadOS; the system may remove that
/// folder later, so copy what you keep.
public typealias CodeFilePasteAction = @MainActor @Sendable (_ files: [URL], _ range: NSRange) -> Void

/// The file paste of a ``CodeEditor``: which contents it takes and what it
/// does with them.
public struct CodeFilePasteSettings: Sendable {
    let types: [UTType]
    let action: CodeFilePasteAction
}

@available(macOS 27, iOS 27, *)
extension CodeTextView {
    /// The representation of copied data to paste as a file: the first of
    /// `types` that one of the available types conforms to, so the order of
    /// `types` is the order of preference.
    nonisolated static func pasteType(among available: [UTType], types: [UTType]) -> UTType? {
        for type in types {
            if let match = available.first(where: { $0.conforms(to: type) }) { return match }
        }
        return nil
    }

    /// The types to paste as files, one for each copied item that has one.
    /// Empty when there is plain text to paste: spreadsheets and word
    /// processors copy a picture of the text along with it.
    nonisolated static func pasteTypes(ofItems items: [[UTType]], types: [UTType]) -> [UTType] {
        guard !items.joined().contains(where: { $0.conforms(to: .plainText) }) else { return [] }
        return items.compactMap { pasteType(among: $0, types: types) }
    }

    /// The name of the file for pasted data of a type, without its
    /// extension.
    nonisolated static func pastedFileName(for type: UTType) -> String {
        type.conforms(to: .image) ? "pasted-image" : "pasted-file"
    }

    /// Writes pasted data to a file in a temporary folder of its own.
    nonisolated static func writePastedData(_ data: Data, type: UTType) throws -> URL {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("CodeFilePaste-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appendingPathComponent(pastedFileName(for: type))
            .appendingPathExtension(type.preferredFilenameExtension ?? "data")
        try data.write(to: file)
        return file
    }

    /// Calls ``filePasteAction`` with files and the selection.
    /// - Returns: Whether there was an action to call.
    @discardableResult
    func pasteFiles(_ files: [URL]) -> Bool {
        guard let filePasteAction, !files.isEmpty else { return false }
        #if os(macOS)
        filePasteAction(files, selectedRange())
        #else
        filePasteAction(files, selectedRange)
        #endif
        return true
    }
}

#if os(macOS)
/// What a paste takes from the pasteboard instead of text.
enum CodeFilePasteContent: Equatable {
    /// Files copied in the Finder, for example.
    case files([URL])
    /// Data without a file, such as a screenshot.
    case data(NSPasteboard.PasteboardType, UTType)
}

@available(macOS 27, *)
extension CodeTextView {
    /// The files or data that ``filePasteAction`` takes from a pasteboard,
    /// or `nil` to paste text as usual. Reads no data, so menu validation
    /// can ask.
    func filePasteContent(in pasteboard: NSPasteboard) -> CodeFilePasteContent? {
        guard filePasteAction != nil, isEditable else { return nil }
        // Copied files also put their names on the pasteboard as text, so
        // they come first.
        let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true])
            as? [URL] ?? []
        if !urls.isEmpty {
            let files = Self.droppableFiles(urls, types: filePasteTypes)
            return files.isEmpty ? nil : .files(files)
        }
        let available = (pasteboard.types ?? []).compactMap { type in UTType(type.rawValue).map { (type, $0) } }
        guard let type = Self.pasteTypes(ofItems: [available.map(\.1)], types: filePasteTypes).first,
              let match = available.first(where: { $0.1 == type }) else { return nil }
        return .data(match.0, type)
    }

    /// Pastes the files or data that ``filePasteAction`` takes.
    /// - Returns: Whether it took anything; otherwise text can be pasted.
    func pasteFiles(from pasteboard: NSPasteboard) -> Bool {
        switch filePasteContent(in: pasteboard) {
        case .files(let files):
            return pasteFiles(files)
        case .data(let pasteboardType, let type):
            guard let data = pasteboard.data(forType: pasteboardType),
                  let file = try? Self.writePastedData(data, type: type) else { return false }
            return pasteFiles([file])
        case nil:
            return false
        }
    }
}
#else
@available(iOS 27, *)
extension CodeTextView {
    /// Whether ``filePasteAction`` takes the contents of a pasteboard. Looks
    /// at the types only, so the system shows no paste notice.
    func canPasteFiles(from pasteboard: UIPasteboard) -> Bool {
        guard filePasteAction != nil, isEditable else { return false }
        let items = (pasteboard.types(forItemSet: nil) ?? []).map { $0.compactMap { UTType($0) } }
        return !Self.pasteTypes(ofItems: items, types: filePasteTypes).isEmpty
    }

    /// Pastes the files or data that ``filePasteAction`` takes, once they
    /// are copied to a temporary folder.
    /// - Returns: Whether it takes anything; otherwise text can be pasted.
    func pasteFiles(from pasteboard: UIPasteboard) -> Bool {
        guard canPasteFiles(from: pasteboard) else { return false }
        let types = filePasteTypes
        let changeCount = pasteboard.changeCount
        let items = pasteboard.itemProviders.enumerated().compactMap { index, provider in
            Self.pasteType(among: provider.registeredContentTypes, types: types).map { (index, provider, $0) }
        }
        Task { @MainActor [weak self] in
            var files: [URL] = []
            for (index, provider, type) in items {
                let name = provider.suggestedName ?? Self.pastedFileName(for: type)
                if let file = await CodeFileDropDelegate.copy(of: provider, types: [type], name: name) {
                    files.append(file)
                } else if pasteboard.changeCount == changeCount,
                          // Data an app put on the pasteboard itself may have no file representation.
                          let data = pasteboard.data(
                            forPasteboardType: type.identifier, inItemSet: IndexSet(integer: index))?.first,
                          let file = try? Self.writePastedData(data, type: type) {
                    files.append(file)
                }
            }
            self?.pasteFiles(files)
        }
        return true
    }
}
#endif
#endif
