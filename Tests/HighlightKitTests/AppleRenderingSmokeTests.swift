#if canImport(UIKit) || canImport(AppKit)
import Foundation
import Testing
@testable import SwiftHighlight
@testable import SwiftHighlightApple

/// Attributed-string checks for edge cases whose tokens the platform-neutral
/// suites already cover. They run on macOS CI with the other Apple-only suites.
@Suite("Apple rendering smoke tests")
struct AppleRenderingSmokeTests {
    @Test func emptyStringRendersToAnEmptyAttributedString() throws {
        for lang in ["json", "javascript", "swift", "xml", "plaintext"] {
            let result = Highlighter.shared.highlight("", as: lang)
            #expect(try result.attributedString(for: "", theme: .githubLight).length == 0)
        }
    }

    @Test func emojiAndCJKRenderOverTheWholeString() throws {
        // Emoji are 2 UTF-16 units; the attributed string must cover all of them.
        let code = #"{"名前😀": "值🎉"}"#
        let result = Highlighter.shared.highlight(code, as: "json")
        let attributed = try result.attributedString(for: code, theme: .githubLight)
        #expect(attributed.length == (code as NSString).length)
    }
}
#endif
