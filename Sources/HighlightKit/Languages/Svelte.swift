import Foundation

extension LanguageCatalog {
    /// Svelte components. Port of highlightjs-svelte 1.0.6
    /// (MIT License, copyright 2019 Alexey Schebelev).
    ///
    /// Markup is highlighted as `xml`, `<script>` blocks and `{…}` template
    /// expressions as `javascript`, and `<style>` blocks as `css`.
    ///
    /// Automatic detection is disabled because this plugin grammar would
    /// otherwise outrank core grammars such as `xml`; name the language
    /// explicitly.
    public static let svelte = LanguageDescriptor(name: "svelte") {
        LanguageDefinition(
            name: "svelte",
            disableAutodetect: true,
            root: Mode(
                contains: [
                    CommonModes.comment("<!--", "-->") { $0.relevance = 10 },
                    Mode(
                        begin: #"^(\s*)(<script(\s*context="module")?>)"#,
                        end: #"^(\s*)(<\/script>)"#,
                        contains: [
                            Mode(scope: "keyword", begin: #"^(\s*)(\$:)"#, end: #"(\s*)"#),
                        ],
                        subLanguage: ["javascript"],
                        excludeBegin: true,
                        excludeEnd: true
                    ),
                    Mode(
                        begin: #"^(\s*)(<style.*>)"#,
                        end: #"^(\s*)(<\/style>)"#,
                        subLanguage: ["css"],
                        excludeBegin: true,
                        excludeEnd: true
                    ),
                    Mode(
                        begin: #"\{"#,
                        end: #"\}"#,
                        contains: [
                            Mode(begin: #"[\{]"#, end: #"[\}]"#, skip: true),
                            Mode(
                                scope: "keyword",
                                begin: #"([#:\/@])(if|else|each|await|then|catch|debug|html)"#,
                                relevance: 10
                            ),
                        ],
                        subLanguage: ["javascript"]
                    ),
                ],
                subLanguage: ["xml"]
            )
        )
    }
}
