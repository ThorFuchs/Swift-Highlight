import Foundation

extension LanguageCatalog {
    /// Vue single-file components. Port of highlightjs-vue 1.0.0
    /// (CC0-1.0, Sara Lissette Luis Ibáñez).
    ///
    /// Markup is highlighted as `xml`; `<script>` blocks as `javascript` or
    /// `typescript`, and `<style>` blocks as `css`, `scss` or `stylus`.
    ///
    /// Automatic detection is disabled because this plugin grammar would
    /// otherwise outrank core grammars such as `xml`; name the language
    /// explicitly.
    public static let vue = LanguageDescriptor(name: "vue") {
        func block(_ begin: String, _ language: String) -> Mode {
            let closingTag = language == "javascript" || language == "typescript" ? "script" : "style"
            return Mode(
                begin: .re(begin),
                end: .re(#"^(\s*)(<\/"# + closingTag + ">)"),
                subLanguage: [language],
                excludeBegin: true,
                excludeEnd: true
            )
        }
        return LanguageDefinition(
            name: "vue",
            disableAutodetect: true,
            root: Mode(
                contains: [
                    CommonModes.comment("<!--", "-->") { $0.relevance = 10 },
                    block(#"^(\s*)(<script>)"#, "javascript"),
                    block(#"^(\s*)(<script lang=["']ts["']>)"#, "typescript"),
                    block(#"^(\s*)(<style(\sscoped)?>)"#, "css"),
                    block(#"^(\s*)(<style lang=["'](scss|sass)["'](\sscoped)?>)"#, "scss"),
                    block(#"^(\s*)(<style lang=["']stylus["'](\sscoped)?>)"#, "stylus"),
                ],
                subLanguage: ["xml"]
            )
        )
    }
}
