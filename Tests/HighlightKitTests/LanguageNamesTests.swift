import Testing
import SwiftHighlight

@Suite("Language names")
struct LanguageNamesTests {
    @Test(arguments: [("swift", "swift"), ("JS", "javascript"), ("jsx", "javascript"), ("Py", "python"), ("yml", "yaml")])
    func resolvesNamesAndAliases(_ name: String, _ canonical: String) {
        #expect(Highlighter.shared.canonicalLanguageName(for: name) == canonical)
    }

    @Test func unknownNamesResolveToNil() {
        #expect(Highlighter.shared.canonicalLanguageName(for: "no-such-language") == nil)
        #expect(Highlighter.shared.canonicalLanguageName(for: "") == nil)
    }

    @Test func registeredLanguagesResolve() {
        let highlighter = Highlighter(languages: [LanguageCatalog.swift])
        #expect(highlighter.canonicalLanguageName(for: "SWIFT") == "swift")
        #expect(highlighter.canonicalLanguageName(for: "js") == nil)
    }

    @Test func commonLanguagesAreBundledAndCanonical() {
        for name in LanguageCatalog.commonLanguageNames {
            #expect(Highlighter.shared.canonicalLanguageName(for: name) == name, "\(name)")
        }
        #expect(Set(LanguageCatalog.commonLanguageNames).count == LanguageCatalog.commonLanguageNames.count)
    }

    /// Without a subset, rare grammars win on these files; with the common
    /// languages, detection finds what they are.
    @Test(arguments: [
        ("{\n  \"name\": \"Textmarker\",\n  \"version\": 1,\n  \"tags\": [\"a\", \"b\"]\n}\n", "json"),
        ("import Foundation\n\nstruct Point {\n    let x: Double\n    var y: Double\n}\n\nfunc length(_ p: Point) -> Double {\n    guard p.x > 0 else { return 0 }\n    return (p.x * p.x + p.y * p.y).squareRoot()\n}\n", "swift"),
    ])
    func commonSubsetDetectsEverydayFiles(_ source: String, _ expected: String) {
        let result = Highlighter.shared.highlightAuto(source, subset: LanguageCatalog.commonLanguageNames)
        #expect(result.language == expected)
    }
}
