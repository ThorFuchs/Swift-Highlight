import Foundation

extension LanguageCatalog {
    /// Terraform (HCL). Port of `terraform.js` from highlightjs-terraform
    /// 1.0.6 (MIT License, copyright 2020 highlightjs-terraform).
    ///
    /// The upstream grammar is small: it highlights block keywords such as
    /// `resource` and `variable`, numbers, `#` comments, strings and `${…}`
    /// interpolations. It doesn't recognize `//` or `/* */` comments,
    /// heredocs, or attribute names.
    ///
    /// Automatic detection is disabled so this plugin grammar never changes
    /// what core grammars detect; name the language (`terraform`, `tf` or
    /// `hcl`) explicitly.
    public static let terraform = LanguageDescriptor(name: "terraform", aliases: ["tf", "hcl"]) {
        func numbers() -> Mode {
            Mode(scope: "number", begin: #"\b\d+(\.\d+)?"#, relevance: 0)
        }
        let strings = Mode(
            scope: "string",
            begin: "\"",
            end: "\"",
            contains: [
                Mode(
                    scope: "variable",
                    begin: #"\$\{"#,
                    end: #"\}"#,
                    contains: [
                        Mode(scope: "string", begin: "\"", end: "\""),
                        Mode(
                            scope: "meta",
                            begin: #"[A-Za-z_0-9]*\("#,
                            end: #"\)"#,
                            contains: [
                                numbers(),
                                Mode(
                                    scope: "string",
                                    begin: "\"",
                                    end: "\"",
                                    contains: [
                                        Mode(
                                            scope: "variable",
                                            begin: #"\$\{"#,
                                            end: #"\}"#,
                                            contains: [
                                                Mode(
                                                    scope: "string",
                                                    begin: "\"",
                                                    end: "\"",
                                                    contains: [Mode(scope: "variable", begin: #"\$\{"#, end: #"\}"#)]
                                                ),
                                                Mode(scope: "meta", begin: #"[A-Za-z_0-9]*\("#, end: #"\)"#),
                                            ]
                                        ),
                                    ]
                                ),
                                Mode.selfReference,
                            ]
                        ),
                    ],
                    relevance: 9
                ),
            ]
        )
        return LanguageDefinition(
            name: "terraform",
            aliases: ["tf", "hcl"],
            disableAutodetect: true,
            root: Mode(
                keywords: "resource variable provider output locals module data terraform|10",
                contains: [
                    CommonModes.comment("\\#", "$"),
                    numbers(),
                    strings,
                ]
            )
        )
    }
}
