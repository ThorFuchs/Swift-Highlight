# Third-party notices

Swift-Highlight contains HighlightKit by Phrase (MIT), revision
`524c185b0553756498c1b6a1765e8d119c4623a6`. The complete original
license is in `Licenses/HighlightKit-MIT.txt`. HighlightKit ports
highlight.js 11.11.1, commit `08cb242e7d4aee787114eb04cc7ab18314d82f92`.
Its engine semantics, language grammars, fixtures and GitHub themes derive
from highlight.js. Its full BSD-3-Clause license is in
`Licenses/highlight.js-BSD-3-Clause.txt`. The Xcode themes originated in
HighlightKit; adaptive variants remain included. Both notices and license
texts must accompany source and binary distributions. The Apache-2.0 root
license applies to new project contributions, not as a replacement for the
licenses of imported material.

The original 1.0.0 fixture corpus was imported from HighlightKit. A byte-level
inventory against the pinned highlight.js checkout found 354 exact matches and
21 files without exact matches. Fifteen of those have high textual similarity
to a reference fixture and two extend a reference fixture. The remaining four
are byte-identical to files from later highlight.js commits, each with the same
BSD-3-Clause root license; exact revisions appear in
`Documentation/FIXTURE-PROVENANCE.md`. Similarity does not prove attribution.
Exact matches do not by themselves prove ownership of all contributed material.

After 1.0.0, `erlang/sigil.code.txt`, `erlang/triple_quote_string.code.txt`,
and `xml/document-type-variations.code.txt` were changed to use neutral example
text in place of the identified quotations and named example. Their syntax
coverage remains checked against the pinned highlight.js reference. The 1.0.0
tag and imported Git history still contain the original material, including
attributed quotations and the named example. Those earlier copies were traced
to the pinned HighlightKit and highlight.js fixtures; this does not establish
additional rights in their contents or constitute a completed legal review.

## Grammars added in 1.2.0

The `latex`, `elixir`, `julia`, `graphql` and `protobuf` grammars are ports of
the corresponding files in the same pinned highlight.js 11.11.1 checkout and
are covered by its BSD-3-Clause license above. Their fixture inputs are copied
from that checkout's `test/markup` and `test/detect` directories, and their
expectations were generated with the pinned reference tokenizer.

Four grammars are ports of highlight.js plugins outside the core repository.
Each license text must accompany distributions where its license requires it:

| Grammar | Source | License | License text |
| --- | --- | --- | --- |
| `terraform` (`tf`, `hcl`) | highlightjs-terraform 1.0.6, `terraform.js`, Copyright (c) 2020 highlightjs-terraform | MIT | `Licenses/highlightjs-terraform-MIT.txt` |
| `svelte` | highlightjs-svelte 1.0.6, Copyright (c) 2019 Alexey Schebelev | MIT | `Licenses/highlightjs-svelte-MIT.txt` |
| `zig` | highlightjs-zig 1.0.2 (npm), `src/languages/zig.js`, Copyright (c) 2021 Ash Ametrine and Amy Rose | MIT | `Licenses/highlightjs-zig-MIT.txt` |
| `vue` | highlightjs-vue 1.0.0 by Sara Lissette Luis Ibáñez | CC0-1.0 (public-domain dedication; no notice required, credited here) | none |

The `terraform`, `svelte` and `vue` grammars have no reference fixtures;
hand-checked token streams in
`Tests/HighlightKitTests/ThirdPartyGrammarTests.swift` pin their behaviour.
For `zig`, the package's own markup test input and expected HTML (MIT, same
copyright) are kept in `Tests/HighlightKitTests/PluginFixtures/zig` and
compared token by token. The npm package carries its MIT license file and
names the same authors as the grammar header. A different `highlightjs-zig`
repository on GitHub was not used: its license names a copyright holder other
than its author.

The `mermaid` grammar is original to this project (Apache-2.0).
