import SwiftHighlight
import SwiftHighlightHTML

let source = #"let tag = "<script>" // escaped"#
let result = try Highlighter().highlightStrict(source, as: "swift")

// What the analysis found.
for run in result.roleRuns() {
    print(run.range, run.role)
}

// The same result as safe HTML.
let renderer = HTMLHighlightRenderer(roleClassPrefix: "code-")
print(try renderer.render(source, result: result))
