#if os(macOS) || os(iOS)
import Foundation
import SwiftUI

/// Converts between SwiftUI's `TextSelection` and the UTF-16 ranges of text
/// views.
enum CodeEditorSelection {
    /// The UTF-16 ranges of a selection in `text`, or an empty array when its
    /// indices don't fit the text (for example, after the text changed).
    static func ranges(of selection: TextSelection, in text: String) -> [NSRange] {
        let ranges: [Range<String.Index>]
        switch selection.indices {
        case .selection(let range):
            ranges = [range]
        case .multiSelection(let set):
            ranges = Array(set.ranges)
        @unknown default:
            return []
        }
        var result: [NSRange] = []
        for range in ranges {
            guard range.lowerBound >= text.startIndex, range.upperBound <= text.endIndex else { return [] }
            result.append(NSRange(range, in: text))
        }
        return result
    }

    /// The selection for text view ranges, or `nil` if a range falls outside
    /// `text` or inside a Unicode scalar.
    static func selection(for ranges: [NSRange], in text: String) -> TextSelection? {
        let scalars = text.unicodeScalars
        let converted = ranges.compactMap { range -> Range<String.Index>? in
            // Foundation can return indices between the halves of a
            // surrogate pair; only whole scalars make a valid selection.
            guard let converted = Range(range, in: text),
                  converted.lowerBound.samePosition(in: scalars) != nil,
                  converted.upperBound.samePosition(in: scalars) != nil
            else { return nil }
            return converted
        }
        guard converted.count == ranges.count, let first = converted.first else { return nil }
        if converted.count == 1 {
            return first.isEmpty ? TextSelection(insertionPoint: first.lowerBound) : TextSelection(range: first)
        }
        return TextSelection(ranges: RangeSet(converted))
    }
}
#endif
