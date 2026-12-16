#if os(macOS) || os(iOS)
#if os(macOS)
import AppKit
#else
import UIKit
#endif
public import SwiftHighlight

/// Supplies fixes for diagnostics of a text, for example a language server's
/// quick fixes (`textDocument/codeAction`). The diagnostics are those at the
/// place the fixes are wanted for. Return an empty array for none.
public typealias CodeFixProvider = @MainActor @Sendable (_ text: String, _ diagnostics: [CodeDiagnostic]) async -> [CodeFix]

#if os(macOS)
@available(macOS 27, *)
extension CodeTextView {
    /// Shows a menu with the fixes for the diagnostics at the insertion
    /// point, from ``fixProvider``; choosing one applies it. Bound to ⌘. and
    /// offered in the context menu over a diagnostic.
    @objc public func showFixes(_ sender: Any?) {
        let range = ((sender as? NSMenuItem)?.representedObject as? NSValue)?.rangeValue ?? selectedRange()
        showFixes(for: range)
    }

    /// Applies a fix as one undoable change named after the fix, like
    /// ``replaceText(in:with:actionName:)``, and puts the insertion point
    /// after it.
    ///
    /// - Returns: `false`, changing nothing, when the text isn't editable or
    ///   the fix's edits don't fit the text.
    @discardableResult
    public func applyFix(_ fix: CodeFix) -> Bool {
        guard isEditable, let edit = fix.combinedEdit(in: string) else { return false }
        guard replaceText(in: edit.range, with: edit.text, actionName: fix.title) else { return false }
        setSelectedRange(NSRange(location: edit.range.location + (edit.text as NSString).length, length: 0))
        return true
    }

    /// The diagnostics that fixes are asked for at a range.
    func fixDiagnostics(at range: NSRange) -> [CodeDiagnostic] {
        var found = diagnostics(at: range.location)
        if range.length > 0 {
            for diagnostic in diagnostics where NSIntersectionRange(diagnostic.range, range).length > 0 && !found.contains(diagnostic) {
                found.append(diagnostic)
            }
        }
        return found
    }

    /// The context menu item that shows fixes for a clicked character, or
    /// `nil` when there are none to ask for.
    func fixesMenuItem(at index: Int) -> NSMenuItem? {
        guard fixProvider != nil, isEditable, !diagnostics(at: index).isEmpty else { return nil }
        let item = NSMenuItem(title: String(localized: "Show Fixes"), action: #selector(showFixes(_:)), keyEquivalent: "")
        item.target = self
        item.representedObject = NSValue(range: NSRange(location: index, length: 0))
        return item
    }

    private func showFixes(for range: NSRange) {
        let diagnostics = fixDiagnostics(at: range)
        guard let fixProvider, isEditable, !diagnostics.isEmpty else {
            NSSound.beep()
            return
        }
        let text = string
        Task { @MainActor [weak self] in
            let fixes = await fixProvider(text, diagnostics)
            guard let self, self.string == text else { return }
            guard !fixes.isEmpty else {
                NSSound.beep()
                return
            }
            let menu = NSMenu(title: String(localized: "Fixes"))
            for fix in fixes {
                let item = NSMenuItem(title: fix.title, action: #selector(self.applyFixItem(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = CodeFixBox(fix)
                menu.addItem(item)
            }
            let anchor = self.characterRect(at: min(range.location, max(0, (text as NSString).length - 1)))
            menu.popUp(positioning: nil, at: NSPoint(x: anchor.minX, y: anchor.maxY), in: self)
        }
    }

    @objc private func applyFixItem(_ sender: NSMenuItem) {
        guard let box = sender.representedObject as? CodeFixBox else { return }
        applyFix(box.fix)
    }
}

/// Carries a fix through a menu item's `representedObject`.
private final class CodeFixBox: NSObject {
    let fix: CodeFix
    init(_ fix: CodeFix) { self.fix = fix }
}
#else
@available(iOS 27, *)
extension CodeTextView {
    /// Shows a menu with the fixes for the diagnostics at the insertion
    /// point, from ``fixProvider``; choosing one applies it. Bound to ⌘. on a
    /// hardware keyboard.
    @objc public func showFixes(_ sender: Any?) {
        let range = selectedRange
        var diagnostics = self.diagnostics(at: range.location)
        if range.length > 0 {
            for diagnostic in self.diagnostics where NSIntersectionRange(diagnostic.range, range).length > 0 && !diagnostics.contains(diagnostic) {
                diagnostics.append(diagnostic)
            }
        }
        guard let fixProvider, isEditable, !diagnostics.isEmpty else { return }
        let text = string
        Task { @MainActor [weak self] in
            let fixes = await fixProvider(text, diagnostics)
            guard let self, self.string == text, !fixes.isEmpty,
                  let position = self.position(from: self.beginningOfDocument, offset: range.location) else { return }
            let caret = self.caretRect(for: position)
            self.fixMenu.present(fixes, at: CGPoint(x: caret.midX, y: caret.maxY), in: self)
        }
    }

    /// Applies a fix as one undoable change named after the fix, like
    /// ``replaceText(in:with:actionName:)``, and puts the insertion point
    /// after it.
    ///
    /// - Returns: `false`, changing nothing, when the text isn't editable or
    ///   the fix's edits don't fit the text.
    @discardableResult
    public func applyFix(_ fix: CodeFix) -> Bool {
        guard isEditable, let edit = fix.combinedEdit(in: string) else { return false }
        guard replaceText(in: edit.range, with: edit.text, actionName: fix.title) else { return false }
        selectedRange = NSRange(location: edit.range.location + (edit.text as NSString).length, length: 0)
        return true
    }
}

/// Presents a menu of fixes at a point of a ``CodeTextView``.
@available(iOS 27, *)
@MainActor
final class CodeFixMenu: NSObject, @MainActor UIEditMenuInteractionDelegate {
    private var fixes: [CodeFix] = []
    private weak var textView: CodeTextView?
    private lazy var interaction = UIEditMenuInteraction(delegate: self)

    func present(_ fixes: [CodeFix], at point: CGPoint, in textView: CodeTextView) {
        self.fixes = fixes
        self.textView = textView
        if interaction.view !== textView { textView.addInteraction(interaction) }
        interaction.presentEditMenu(with: UIEditMenuConfiguration(identifier: nil, sourcePoint: point))
    }

    func editMenuInteraction(
        _ interaction: UIEditMenuInteraction,
        menuFor configuration: UIEditMenuConfiguration,
        suggestedActions: [UIMenuElement]
    ) -> UIMenu? {
        UIMenu(children: fixes.map { fix in
            UIAction(title: fix.title) { [weak self] _ in self?.textView?.applyFix(fix) }
        })
    }
}
#endif
#endif
