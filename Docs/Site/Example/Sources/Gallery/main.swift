// Writes the highlighted parts of the website: Gallery hero|languages|palettes|lines
import Foundation
import SwiftHighlight
import SwiftHighlightHTML

let highlighter = Highlighter()
let renderer = HTMLHighlightRenderer(roleClassPrefix: "c-")
let samples = URL(filePath: "Examples/Showcase/Samples")

func figure(_ title: String, _ block: String, container: String) -> String {
    #"<figure class="panel"><header><span>\#(title)</span></header><div class="\#(container)">\#(block)</div></figure>"#
}

func block(
    _ source: String, _ language: String, options: HTMLLineOptions = HTMLLineOptions(showsLineNumbers: false)
) throws -> String {
    let result = try highlighter.highlightStrict(source, as: language)
    return try renderer.lineCodeBlock(source, result: result, language: language, options: options)
}

let greeting = """
    /// Says hello.
    func greet(_ name: String) -> String {
        let count = 3
        return "Hello, \\(name)! \\(count)"
    }
    """

switch CommandLine.arguments.last {
case "hero":
    let palette = AdaptiveCodePalette(light: .githubLight, dark: .githubDark)
    print("<style>")
    print(try palette.stylesheet(roleClassPrefix: "c-", containerSelector: ".code"))
    print(try HTMLHighlightRenderer.lineStylesheet())
    print("</style>")
    print(figure("Greeting.swift", try block(greeting, "swift", options: HTMLLineOptions()), container: "code"))

case "languages":
    for (title, file, language) in [
        ("Swift", "Greeting.swift", "swift"), ("Python", "greetings.py", "python"),
        ("TypeScript", "greetings.ts", "typescript"), ("Rust", "greetings.rs", "rust"),
        ("Go", "greetings.go", "go"), ("SQL", "greetings.sql", "sql"),
        ("HTML", "greetings.html", "html"), ("Bash", "greetings.sh", "bash"),
    ] {
        let source = try String(contentsOf: samples.appending(path: file), encoding: .utf8)
        print(figure(title, try block(source, language), container: "code"))
    }

case "palettes":
    let palettes: [(String, String, CodePalette)] = [
        ("Xcode", "xcode", .xcode), ("Atom One Light", "atom-light", .atomOneLight), ("A11y Light", "a11y-light", .a11yLight),
        ("Nord", "nord", .nord), ("Atom One Dark", "atom-dark", .atomOneDark), ("VS 2015", "vs2015", .vs2015),
    ]
    print("<style>")
    for (_, name, palette) in palettes {
        print(try palette.stylesheet(roleClassPrefix: "c-", containerSelector: ".\(name)"))
    }
    print("</style>")
    for (title, name, _) in palettes { print(figure(title, try block(greeting, "swift"), container: name)) }

case "lines":
    let source = """
        func total(_ items: [Item]) -> Decimal {
            var sum: Decimal = 0
            for item in items { sum += item.price }
            return sum
            items.reduce(0) { $0 + $1.price }
        }
        """
    let options = HTMLLineOptions(firstLineNumber: 41, decorations: CodeLineDecorations(
        highlightedLines: [1], diffMarkers: [2: .removed, 3: .removed, 4: .removed, 5: .added]))
    print(figure("Total.swift", try block(source, "swift", options: options), container: "code"))

default:
    fatalError("Gallery hero|languages|palettes|lines")
}
