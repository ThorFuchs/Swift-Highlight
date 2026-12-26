import Foundation

/// Namespace listing every bundled language grammar.
///
/// Each language lives in its own file as a `LanguageDescriptor`
/// extension; `all` is the registration list used by
/// ``Highlighter/init(languages:)`` by default.
public enum LanguageCatalog {
    /// Canonical names of widely used languages, for automatic detection.
    ///
    /// Ranking all bundled languages lets rare grammars win on ordinary
    /// files: JSON can score highest as Prolog and Swift as Julia. Passing
    /// this list as the candidate subset, like highlight.js's common build,
    /// keeps detection on languages people usually mean:
    ///
    /// ```swift
    /// let source = "{ \"name\": \"Textmarker\", \"version\": 1 }"
    /// let result = Highlighter.shared.highlightAuto(
    ///     source,
    ///     subset: LanguageCatalog.commonLanguageNames
    /// )
    /// print(result.language ?? "plain text")
    /// ```
    public static let commonLanguageNames: [String] = [
        "bash", "c", "cpp", "csharp", "css", "diff", "go", "graphql", "ini", "java",
        "javascript", "json", "kotlin", "less", "lua", "makefile", "markdown",
        "objectivec", "perl", "php", "plaintext", "python", "r", "ruby", "rust", "scss",
        "shell", "sql", "swift", "typescript", "xml", "yaml",
    ]

    /// Every bundled language.
    public static let all: [LanguageDescriptor] = [
        ada,
        apache,
        applescript,
        armasm,
        bash,
        basic,
        c,
        clojure,
        cmake,
        coffeescript,
        cpp,
        csharp,
        css,
        dart,
        delphi,
        diff,
        dockerfile,
        dot,
        dos,
        echarts,
        elixir,
        elm,
        erlang,
        fortran,
        fsharp,
        g2,
        go,
        graphql,
        groovy,
        haskell,
        http,
        ini,
        java,
        javascript,
        json,
        julia,
        kotlin,
        latex,
        leaf,
        less,
        liquid,
        lisp,
        llvm,
        lua,
        makefile,
        markdown,
        matlab,
        mermaid,
        nginx,
        nim,
        nix,
        objectivec,
        ocaml,
        perl,
        php,
        plaintext,
        plantuml,
        powershell,
        prolog,
        properties,
        protobuf,
        python,
        r,
        ruby,
        rust,
        scala,
        scheme,
        scss,
        shell,
        sql,
        stylus,
        svelte,
        swift,
        terraform,
        typescript,
        typst,
        vegaLite,
        vim,
        vue,
        xml,
        yaml,
        zig,
    ]
}
