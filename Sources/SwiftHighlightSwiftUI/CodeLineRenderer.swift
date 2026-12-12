#if canImport(SwiftUI) && (canImport(AppKit) || canImport(UIKit))
import CoreText
import SwiftUI
import SwiftHighlight
import SwiftHighlightApple

/// Marks the text of one source line so the renderer can find where each
/// source line starts after wrapping.
@available(macOS 27, iOS 27, *)
struct CodeLineMark: TextAttribute {
    /// The 0-based source line.
    let line: Int
}

/// Which source line each laid-out line belongs to.
enum CodeLineLayout {
    /// Assigns source lines to laid-out lines.
    ///
    /// `marks` holds, for each laid-out line, the source line of its first
    /// marked run, or `nil` when it has none. Only empty source lines have no
    /// marked run, because separators between lines aren't marked; such a line
    /// is the one after the previous source line. A repeated mark is a wrapped
    /// continuation of the same source line.
    static func assign(_ marks: [Int?]) -> [(line: Int, isStart: Bool)] {
        var result: [(line: Int, isStart: Bool)] = []
        result.reserveCapacity(marks.count)
        var last = -1
        for mark in marks {
            if let mark {
                result.append((mark, mark != last))
                last = mark
            } else {
                last += 1
                result.append((last, true))
            }
        }
        return result
    }

    /// Joins line texts with line breaks, marking each line, as a balanced
    /// concatenation so very long blocks don't build a deep tree.
    @available(macOS 27, iOS 27, *)
    static func text(_ lines: [AttributedString], separator: AttributedString) -> Text {
        func build(_ range: Range<Int>) -> Text {
            if range.count == 1 {
                return Text(lines[range.lowerBound]).customAttribute(CodeLineMark(line: range.lowerBound))
            }
            let middle = range.lowerBound + range.count / 2
            return build(range.lowerBound..<middle) + Text(separator) + build(middle..<range.upperBound)
        }
        guard !lines.isEmpty else { return Text(verbatim: "") }
        return build(0..<lines.count)
    }
}

/// Draws line numbers, diff signs and line backgrounds around a single
/// selectable `Text`, so selection can span lines.
@available(macOS 27, iOS 27, *)
struct CodeGutterRenderer: TextRenderer {
    /// The width reserved left of the text.
    let gutterWidth: CGFloat
    /// The number of the first line, or `nil` to hide numbers.
    let firstLineNumber: Int?
    let decorations: CodeLineDecorations
    let foreground: Color
    let numberFont: Font

    var displayPadding: EdgeInsets {
        EdgeInsets(top: 0, leading: gutterWidth, bottom: 0, trailing: 0)
    }

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        let marks: [Int?] = layout.map { line in
            for run in line {
                if let mark = run[CodeLineMark.self] { return mark.line }
            }
            return nil
        }
        let owners = CodeLineLayout.assign(marks)
        let right = layout.reduce(CGFloat(0)) { max($0, $1.typographicBounds.rect.maxX) }

        // Backgrounds behind the text and the gutter.
        for (index, line) in layout.enumerated() {
            let number = owners[index].line + 1
            let marker = decorations.diffMarkers[number]
            let color = CodeLineStyle.background(
                highlighted: decorations.highlightedLines.contains(number),
                marker: marker,
                foreground: foreground
            )
            guard marker != nil || decorations.highlightedLines.contains(number) else { continue }
            let bounds = line.typographicBounds.rect
            context.fill(
                Path(CGRect(x: -gutterWidth, y: bounds.minY, width: right + gutterWidth, height: bounds.height)),
                with: .color(color)
            )
        }

        for line in layout {
            context.draw(line)
        }

        // Numbers and diff signs on the first laid-out line of each source line.
        let showsMarkers = !decorations.diffMarkers.isEmpty
        for (index, line) in layout.enumerated() where owners[index].isStart {
            let bounds = line.typographicBounds.rect
            let number = owners[index].line + 1
            if let firstLineNumber {
                let label = context.resolve(
                    Text(verbatim: String(owners[index].line + firstLineNumber))
                        .font(numberFont)
                        .foregroundStyle(foreground.opacity(0.45))
                )
                let size = label.measure(in: CGSize(width: gutterWidth, height: bounds.height))
                let trailing = showsMarkers ? CodeGutterMetrics.markerWidth : 0
                context.draw(label, in: CGRect(
                    x: -size.width - 12 - trailing,
                    y: bounds.minY,
                    width: size.width,
                    height: bounds.height
                ))
            }
            if let marker = decorations.diffMarkers[number] {
                let sign = context.resolve(
                    Text(verbatim: CodeLineStyle.sign(marker))
                        .font(numberFont)
                        .foregroundStyle(CodeLineStyle.color(marker))
                )
                let size = sign.measure(in: CGSize(width: gutterWidth, height: bounds.height))
                context.draw(sign, in: CGRect(
                    x: -size.width - 4,
                    y: bounds.minY,
                    width: size.width,
                    height: bounds.height
                ))
            }
        }
    }
}

/// Gutter sizing shared by both line layouts.
enum CodeGutterMetrics {
    /// Room for a diff sign.
    static let markerWidth: CGFloat = 14

    /// The gutter width for the widest number and optional diff signs.
    static func width(font: HighlightFont, widestNumber: Int?, showsMarkers: Bool) -> CGFloat {
        var width: CGFloat = showsMarkers ? markerWidth + 4 : 0
        if let widestNumber {
            let digits = String(repeating: "8", count: String(widestNumber).count) as NSString
            width += ceil(digits.size(withAttributes: [.font: font]).width) + 12
        }
        return width
    }
}
#endif
