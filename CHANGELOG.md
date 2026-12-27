# Changelog

## Unreleased

- A [documentation website](https://thorfuchs.github.io/Swift-Highlight/) with highlighted
  examples, guides and the API reference.
- **Liquid** (`liquid`): an original grammar for Liquid templates. Text
  outside the markup is highlighted as `xml`. `{{ … }}` and `{% … %}`
  delimiters, also with `-` whitespace control, take the `template-variable`
  and `template-tag` scopes, a tag's name is a `keyword`, and expressions have
  strings, numbers, ranges, operators, `and`/`or`/`contains`, literals such as
  `nil` and `blank`, variables, filter names (`title.function`) and `name:`
  arguments (`attr`). `{% comment %}` blocks and `{% # … %}` are comments, and
  `{% raw %}` text stays plain. Like the other original grammars it is
  excluded from automatic detection. The editor's Toggle Comment wraps lines
  in `{% comment %}` and `{% endcomment %}`.

## 1.17.0

See the [1.17.0 release notes](Documentation/RELEASE-NOTES-1.17.0.md).

- **Files and images pasted into the editor** (`SwiftHighlightEditor`,
  opt-in). `codeFilePaste(of:perform:)` and `CodeTextView.filePasteAction` /
  `filePasteTypes` take copied files and image data, such as a screenshot or a
  photo, as files with the selected range, so an app can copy them next to the
  document and insert a reference. Plain text on the same pasteboard wins,
  except for copied files, and nothing changes for editors that don't opt in.
- **VoiceOver reads the completion list** (`SwiftHighlightEditor`). Opening
  the list speaks the number of candidates and the selected one, and ↑, ↓ or
  typing that changes the selection speaks the new one, such as "print,
  function, 1 of 3". Each row is one selectable button that names the
  candidate's kind instead of its symbol. No API changes.
- **The completion list closes on iOS when the editor loses the focus**, as
  it does on macOS.
- **Only the disclosure mark folds on macOS.** A click on a line number, a
  diff bar or a diagnostic dot in the gutter no longer hides the block below
  it. On iOS the whole gutter stays a touch target for the mark.
- **The macOS line number gutter follows the font size.** A theme with
  another font size now resizes the gutter at once; before, large numbers
  could be cut off until the line count gained a digit.
- **Typing in very large files is faster** (`CodeEditor`). The text that a
  keystroke publishes to the binding is now native Swift text rather than a
  bridged `NSString`, which was read character by character for each
  comparison. The cost grew with the size of the file and the position of
  the insertion point.

## 1.16.0

See the [1.16.0 release notes](Documentation/RELEASE-NOTES-1.16.0.md).

- **Class schemes.** `HighlightClassScheme` maps highlight.js scopes to the
  class names of another highlighter's stylesheets. `HighlightClassScheme.rouge`
  uses the short Rouge and Pygments token classes (`k`, `s`, `nf`, …), so the
  syntax stylesheets of Jekyll themes apply. The table was chosen by aligning
  the bundled fixtures with Rouge 4.7.0 output; it promises stylesheet
  compatibility, not token identity. `HighlightResult.classRuns(_:)` returns
  merged class runs, and `HTMLHighlightRenderer(classScheme:)` writes one flat
  `span` per run. Existing output is unchanged.

## 1.15.1

See the [1.15.1 release notes](Documentation/RELEASE-NOTES-1.15.1.md).

- **Swift-JSON 2 is accepted.** The package now allows Swift-JSON 1.11 up to,
  but not including, 3.0, so it can share a package graph with products that
  need Swift-JSON 2. No API changes. `SwiftHighlightThemes` is the only
  product that uses it.

## 1.15.0

See the [1.15.0 release notes](Documentation/RELEASE-NOTES-1.15.0.md).

- **The text binding follows Undo and Redo, and a reload starts a new undo
  history** (`SwiftHighlightEditor`, #45). A `CodeEditor` publishes each
  committed edit to its binding once, whether the delegate, the text
  storage or the undo manager reports it first, so a visible Undo or Redo
  no longer leaves the bound value behind. Texts are compared by their
  UTF-8 bytes, so NFC and NFD forms of the same text are told apart, and
  marked text stays in the view until it's committed. Text that the
  binding gets from outside removes the view's Undo and Redo steps, which
  referred to the old text: an Undo from before a reload can no longer turn
  `dog` into `dbg`. New `codeEditorDocument(_:)` names the document and its
  loaded version, so a reload or a document switch starts a new history
  even when the text is the same; saves, the editor's own edits and other
  views' edits keep it. A reload during a composition waits until it is
  committed or cancelled. Steps that other views or the app registered with
  a shared undo manager stay. New `CodeTextView.loadText(_:)` and
  `resetUndoHistory()` for text views used directly.
- **Stale completions no longer delete text** (`SwiftHighlight`,
  `SwiftHighlightEditor`, #43). A `CodeCompletionList` belongs to the text
  and insertion point its candidates were requested for. It stays valid
  while the word is continued at that point, or deleted back to where the
  list started, and becomes stale for good after a shorter prefix, a move
  of the insertion point, or an edit before the word or in the text after
  the caret that a candidate replaces. A stale list matches and accepts
  nothing: accepting `print` after Backspace in `pr!` leaves `p!` intact.
  Candidates with ranges outside the text, starting after the insertion
  point or splitting a surrogate pair are left out. New `isStale`,
  `isCurrent(text:insertionPoint:)` and `accept(text:insertionPoint:)`.
  The editor builds a late reply's list from the requested text, closes the
  visible list when a newer request starts, checks a clicked row against
  the list it came from, and leaves Return and Tab to the editor when the
  list is stale. A replacement range that extends beyond the caret moves
  with what was typed and is applied once.
- **Undo after a completion or snippet no longer crashes** (macOS, #42).
  Accepting a completion, inserting a snippet and `replaceText(in:with:actionName:)`
  share one native edit that asks the delegate once and registers one undo
  step; before, a second `shouldChangeText` broke AppKit's undo with
  `NSRangeException`. A read-only view, a vetoing delegate or a live
  composition leaves text, selection and undo history unchanged, and tab
  stops start only after an insertion took place. `replaceText` now
  returns `false` in those cases.

## 1.14.0

See the [1.14.0 release notes](Documentation/RELEASE-NOTES-1.14.0.md).

- **Files dropped on the editor** (`SwiftHighlightEditor`, opt-in):
  `codeFileDrop(of:perform:)` and `CodeTextView.fileDropAction` /
  `fileDropTypes` take files dragged onto a `CodeEditor`, images by default.
  The insertion point moves to the drop point and the action gets the files
  and that UTF-16 offset, so an app can copy an image into its project and
  insert a reference to it. On macOS the dragged file URLs are used; on iOS
  and iPadOS the dropped items are copied to a temporary folder first. Text
  drags and other files behave as before.

## 1.13.0

See the [1.13.0 release notes](Documentation/RELEASE-NOTES-1.13.0.md).

- **Editors embedded in a longer document**, for block editors that edit one
  block of a document at a time (`SwiftHighlightEditor`, all opt-in):
  - `codeEditorSizing(.fitsContent)`: the editor is as tall as its text and
    doesn't scroll vertically; scroll wheel events and caret scrolling go to
    the enclosing scroll view (`CodeEditorView.sizesToFitContent`).
  - `codeEditorBoundary(_:)`: reports Up on the first visual line and Down on
    the last (with the caret's column), Escape and Command-Return, so the
    host can move to the neighbouring block (macOS;
    `CodeTextView.boundaryHandler`). Completion lists and marked text keep
    their keys.
  - `codeEditorFocus(_:)`: focuses the editor and selects a range once per
    request.

## 1.12.0

See the [1.12.0 release notes](Documentation/RELEASE-NOTES-1.12.0.md).

- **More line commands.** `CodeTextView.moveLinesUp(_:)` and
  `moveLinesDown(_:)` (⌥⌘[ and ⌥⌘], also on iPad hardware keyboards),
  `duplicateLines(_:)`, `deleteLines(_:)`, `joinLines(_:)`,
  `sortLinesAscending(_:)` and `sortLinesDescending(_:)` work on the lines
  the selection touches, each as one named step in the Undo menu.
- **Selecting occurrences.** `selectNextOccurrence(_:)` selects the word at
  the insertion point, then adds its next occurrence on each call; on macOS
  `selectAllOccurrences(_:)` selects every one, and typing or Delete changes
  all selections at once. A selected word matches whole words only. On iOS
  and iPadOS the selection moves to the next occurrence.
- **Indentation setting.** `CodeIndentation` (`.automatic`, `.tabs`,
  `.spaces(_:)`) sets how Tab, Shift Right, Shift Left and new lines indent:
  `CodeTextView.indentation`, SwiftUI `.codeIndentation(_:)`.
  `CodeIndentation.detect(in:)` reads a document's indentation.
- **Tab inserts spaces in space-indented documents.** With automatic
  indentation, Tab now inserts spaces up to the next stop when the lines
  around it are indented with spaces (four when nothing is indented), and a
  tab when they use tabs. Makefiles and Go files without indented lines get
  tabs. Set `indentation = .tabs` for the old behavior.

## 1.11.0

- **Diagram grammars for the code fences of diagram engines.** All are
  excluded from automatic detection, so name them explicitly.
  - `mermaid` is rebuilt around the diagram declaration: each diagram type
    gets its own keywords and syntax. New: YAML front matter (highlighted as
    YAML), `accTitle`/`accDescr`, titles and sections, link text
    (`-- yes -->`), edge IDs (`e1@-->`), node metadata (`@{ shape: … }`),
    subgraph labels, message, note and relation labels, class members
    (visibility, field and return types, generics, methods), `[*]`, ER
    attribute types and keys, Gantt settings, task tags, dates and
    durations, Git graph attributes, C4 macros, architecture icons and
    ports, requirement fields, packet ranges, and the `venn-beta`,
    `wardley-beta`, `usecase-beta`, `cynefin-beta`, `eventmodeling`,
    `ishikawa-beta`, `treeView-beta`, `railroad-ebnf-beta`, `radar-beta`,
    `treemap-beta`, `kanban`, `block-beta`, `packet-beta`, `sankey-beta`,
    `agentflow-beta` and `swimlane-beta` diagrams.
  - `plantuml` adds the aliases `iuml` and `wsd`, preprocessor `$variables`
    and `%builtins()`, `<style>` blocks, Creole markup in labels, message and
    relation labels after arrows, crow's-foot arrows (`||--o{`), member
    visibility, methods and types, `{static}` modifiers, conditions, C4
    macros, `[component]` names, timing markers, and the non-UML diagrams:
    `@startjson`, `@startyaml`, `@startmindmap`/`@startwbs`, `@startgantt`,
    `@startsalt`, `@startebnf`, `@startregex`, `@startcreole`,
    `@startchart`, `@startchen`, `@startnwdiag`/`@startpacketdiag`,
    `@startdot` (highlighted as DOT) and `@startmath`/`@startlatex` (as
    LaTeX).
  - `dot` colours ports and compass points (`a:p1:ne`).
  - New `vega-lite` (`vl`), `echarts` and `g2` grammars for the JSON
    specifications of Vega-Lite, Apache ECharts and AntV G2. They are JSON
    plus `"$schema"`, field accesses in Vega expressions (`datum.year`) and
    ECharts formatter templates (`{b}`, `{@score}`, `{title|…}`) inside
    strings.

## 1.10.0

See the [1.10.0 release notes](Documentation/RELEASE-NOTES-1.10.0.md).

- **Replacing text as one undo step.** `CodeTextView.replaceText(in:with:actionName:)`
  (SwiftUI: `.codeTextReplacement(_:)` with a `CodeTextReplacement`) replaces
  a range like typing does, so the binding and `onCodeEdit` see it, as one
  named step in the Undo menu, and selects the new text. For find and replace
  across files, quick fixes and refactorings.
- **Quick fixes.** `CodeTextView.fixProvider` (SwiftUI: `.codeFixes(provider:)`)
  supplies `CodeFix`es for the diagnostics at a place, for example from a
  language server's code actions. ⌘. (`showFixes(_:)`) and, on macOS, the
  context menu over a diagnostic show them in a menu; `applyFix(_:)` applies
  one as one named undo step. `CodeFix` (HighlightKit) holds a title, a
  preferred flag and non-overlapping edits, with `applied(to:)` and
  `combinedEdit(in:)`.

## 1.9.0

See the [1.9.0 release notes](Documentation/RELEASE-NOTES-1.9.0.md).

- **Go to definition.** `CodeTextView.definitionAction` (SwiftUI:
  `.codeDefinition(perform:)`) is called with the clicked character on
  Command-click (macOS) and with the insertion point by the new
  `goToDefinition(_:)` action, which menu items can send; they are enabled
  while there is an action.
- **Spell checking for prose.** `CodeTextView.checksSpelling` (SwiftUI:
  `.codeSpellChecking()`) underlines misspelled words. On macOS only text
  outside tokens and in `spellCheckedScopes` (headings, strong and
  emphasized text, quotes, list markers, comments) is marked, so keywords,
  names, strings and math stay clean; iOS checks all text.

## 1.8.0

See the [1.8.0 release notes](Documentation/RELEASE-NOTES-1.8.0.md).

- **Gutter labels.** `CodeEditorView.lineNumberLabels` (and
  `CodeTextView.lineNumberLabels` on iOS) shows custom labels instead of
  line numbers, such as old and new numbers in a diff or none on filler
  lines; the gutter widens for the longest label.
- **Deleted lines.** `CodeLineDecorations.deletions` marks the gaps where
  lines were deleted, by the line after them; the editor's gutter draws a
  red wedge there, for change bars against a base text.
- **Semantic highlights with palette themes.** Semantic highlights now take
  the style of their scope's `CodeRole` when the theme has no style for the
  scope itself, so themes made from a `CodePalette` color them too.

## 1.7.0

See the [1.7.0 release notes](Documentation/RELEASE-NOTES-1.7.0.md).

- **Snippet tab stops.** After a snippet is inserted, Tab selects its next
  tab stop and, after the last one, `$0` or the end of the snippet;
  Shift-Tab selects the previous stop. Typing outside the current stop,
  moving the selection out of the snippet or Escape ends this.
  `CodeTextView.insertSnippet(_:)` and `insertSnippet(_:replacing:)`, and
  `.codeSnippetInsertion(_:)` with `CodeSnippetInsertion` on a `CodeEditor`,
  insert an app's own snippets. `CodeSnippetSession` and
  `CodeSnippet.expansion(of:)` are the platform-neutral model;
  `CodeCompletionList.acceptedSnippet()` returns the session of an
  accepted snippet.

## 1.6.0

See the [1.6.0 release notes](Documentation/RELEASE-NOTES-1.6.0.md).

- **Completion and hover.** `CodeEditor` gains `.codeCompletions(triggerCharacters:provider:)`
  and `.codeHover(provider:)`, `CodeTextView` gains `completionProvider`,
  `completionTriggerCharacters` and `hoverProvider`. The completion list opens
  on trigger characters, after two word characters or on Escape (macOS), filters
  while typing (exact and case-insensitive prefixes, substrings, characters in
  order), and inserts with Return or Tab; snippets select their first
  placeholder. Hover shows Markdown in a popover on macOS. The platform-neutral
  model is in `SwiftHighlight`: `CodeCompletion`, `CodeCompletionList`,
  `CodeCompletionTrigger`, `CodeSnippet` (LSP snippet subset) and `CodeHover`.
- **Typst grammar.** Add an original `typst` (`typ`) grammar. It covers
  markup (headings, list and term markers, `*strong*`, `_emphasis_`, raw
  text, labels, references, URLs, escapes, comments), code after `#`
  (statement keywords such as `#let`, `#set` and `#show`, function calls with
  arguments and trailing content blocks, `#{…}` and `#(…)`, strings, numbers
  with units, literals and nested `[…]` content) and math between `$` signs.
  Like `mermaid`, it is excluded from automatic detection; name it
  explicitly. Tokens use standard scopes (`section`, `strong`, `emphasis`,
  `code`, `formula`, `symbol`, `link`, …), so every theme and `CodeRole`
  renderer supports it, and a language server's semantic tokens can refine it.
  The editor's Toggle Comment uses `//` for Typst.
- Add original grammars for two diagram languages. Both are excluded from
  automatic detection, so name them explicitly.
  - `dot` (`gv`, `graphviz`): Graphviz DOT keywords (case-insensitive),
    `->`/`--` edges, attribute names, quoted strings, nested HTML labels,
    numerals and `//`, `/* */` and `#` comments.
  - `plantuml` (`puml`, `pu`): `@startuml` markers, preprocessor directives,
    statement keywords, arrows with heads, colours and directions,
    stereotypes, colours, activity actions, swimlanes, separators and `'`
    and `/' '/` comments.
- The editor's comment toggle uses `//` for `dot` and `'` for `plantuml`.

## 1.5.1

- Contains the changes listed under 1.5.0. The `1.5.0` tag points by mistake
  to the 1.4.0 commit (`7ba8c96`), so a package resolved to exactly 1.5.0
  gets the 1.4.0 code. Published tags are never moved; require 1.5.1 or
  later.

## 1.5.0

The `1.5.0` tag doesn't contain these changes; see 1.5.1.

- **Editor: brackets.** `CodeTextView` closes brackets and quotes
  (`closesBrackets`) and outlines the bracket next to the insertion point
  and its partner (`highlightsMatchingBrackets`), both on by default.
  - An opening bracket or quote gets its partner when whitespace, closing
    punctuation or the line end follows; quotes also need a non-word
    character before them, so apostrophes stay single.
  - A selection is wrapped, a closing character types over its partner,
    and deleting backward between an empty pair removes both.
  - Return indents one level after an opening bracket, and between a pair
    such as `{}` it puts the closing bracket on its own line.
  - Brackets and quotes in strings and comments are left alone, using the
    highlighter's tokens; interpolations count as code.
- **Editor: invisible characters and page guide.** `showsInvisibleCharacters`
  draws spaces, tabs and line breaks as faint `·`, `→` and `¬` behind the
  text, only in the viewport. `pageGuideColumn` draws a vertical guide at a
  column. Both are off by default.
- **Editor: line commands.** `toggleComment(_:)` (⌘/) comments out the
  selected lines with the language's comment syntax, or uncomments them;
  CSS, markup and OCaml get block comments. `indentLines(_:)` (⌘], or Tab
  with a selection across lines) and `outdentLines(_:)` (⌘[, Shift-Tab)
  shift lines by the document's detected indentation unit: a tab, or the
  smallest indentation in use. On macOS they're responder actions for app
  menus; on iOS they're key commands for hardware keyboards. Return also
  indents by the detected unit.
- **Editor: code folding.** Indented blocks fold from disclosure marks in
  the line number gutter (`allowsFolding`, on by default). A line folds the
  following deeper-indented lines, so a closing brace at its indentation
  stays visible; this works for every language without a parser. Folded
  lines are paragraphs the content storage doesn't enumerate, so TextKit 2
  doesn't lay them out while the text stays unchanged for copying, undo,
  search and the binding. A `⋯` after the header unfolds on click or tap;
  folds move with edits, and editing or selecting into a fold opens it.
  `fold(_:)`, `unfold(_:)` and `unfoldAll(_:)` are actions for app menus.
- **Editor: semantic highlights and diagnostics.** New public
  `SemanticHighlight` (a range and a scope) and `CodeDiagnostic` (a range,
  severity, message and source), independent of any language server.
  - `CodeTextView.semanticHighlights` draws scopes over the syntax colors
    with the theme's styles, as rendering attributes applied with the
    syntax colors, also for plain text.
  - `CodeTextView.diagnostics` draws wavy underlines in the severity's
    color, a dot in the line number gutter and, with
    `showsInlineDiagnostics`, the most severe message after each line;
    `diagnostics(at:)` reads them for tooltips or status bars.
  - Both move with edits; ranges an edit overlaps are dropped until new
    ones arrive.
  - `addEditObserver(_:)` reports each edit's range and change in length,
    for forwarding edits to a language server incrementally.
- **SwiftUI.** `codeSemanticHighlights(_:)`, `codeDiagnostics(_:)`,
  `onCodeEdit(perform:)`, `codeFolding(_:)`, `codeBracketClosing(_:)`, `codeBracketMatching(_:)`,
  `codeInvisibleCharacters(_:)` and `codePageGuide(column:)` configure
  `CodeEditor`.

## 1.4.0

- **New product `SwiftHighlightEditor` (macOS 27, iOS 27, iPadOS 27).**
  - `CodeTextView` is an `NSTextView` on macOS and a `UITextView` on iOS, on
    a TextKit 2 stack, with one shared engine on both platforms. It
    highlights while you type.
  - Colors are rendering attributes of the layout manager, applied lazily
    as TextKit lays fragments out. They never touch the text, undo or the
    clipboard. Bold and italic go into the text storage, but only around the
    viewport.
  - Highlighting runs in the background on a snapshot of the model and the
    text, and the result is adopted only if the text didn't change in the
    meantime. 5,000 lines finish in about 0.6 s in a debug build, without
    blocking the main thread. Documents over 20,000 lines are highlighted up
    to 2,000 lines past the viewport and continue as it moves.
  - Line numbers and line backgrounds come from the 27 viewport layout hooks.
  - `CodeEditorView` adds a line number gutter. The SwiftUI `CodeEditor`
    reads the `CodeView` environment.
  - `CodeEditor(text:selection:language:)` binds the selection as a
    `TextSelection`, like `TextEditor`: it follows the cursor, and setting
    it selects and scrolls.
  - Also included: current-line and decorated-line backgrounds, auto-indent
    and a per-line length limit. On iOS: `UIFindInteraction`, and
    autocorrection and smart punctuation turned off.
- **Core.**
  - New `Highlighter.canonicalLanguageName(for:)` resolves a name or alias
    to its canonical name.
  - New `LanguageCatalog.commonLanguageNames`, a subset for automatic
    detection like highlight.js's common build. Over every bundled grammar,
    rare ones can win on ordinary files (JSON as Prolog, Swift as Julia).
  - New `IncrementalHighlighter`. It keeps an edited document highlighted
    from `NSTextStorage`-style edit reports, in blocks of up to 16 lines
    (`linesPerBlock`). Each block is one engine call, and highlighting
    stops once the parser state at a block end converges. Within a block,
    the result equals whole-text highlighting. A keystroke re-highlights
    one block, about 0.5 ms on Linux. Tokens are stored compactly with
    interned scope stacks.
  - New `SourceLines`, `HighlightResult.lines(of:)` with `HighlightLine`,
    and `CodeLineDecorations` for highlighted lines and diff markers,
    including a parser for fence lists such as `{1,3-5}`.
- **HTML.** New `renderLines(_:result:options:)`,
  `lineCodeBlock(_:result:language:options:)`, `HTMLLineOptions` and
  `lineStylesheet(classPrefix:containerSelector:)`. They render one element
  per line with CSS-drawn line numbers, anchors and decoration classes.
- **SwiftUI.** `CodeView` gains `codeLineNumbers(_:startingAt:)`,
  `codeLineDecorations(_:)`, `codeHighlightedLines(_:)`,
  `codeLineWrapping(_:)`, `codeCopyButton(_:)` and `codeLanguageLabel(_:)`.
  - On macOS 27 and iOS 27, a text renderer draws the gutter around one
    selectable text, so selection spans lines.
  - Earlier systems, and blocks over 2,000 lines, lay out one row per line.
  - Without these modifiers, `CodeView` renders as before.
  - With line numbers or decorations, the empty line after a final line
    break isn't shown.
- **CI.** The editor tests run on macOS 27 and on the iOS 27 Simulator.

## 1.3.0

- **Requirements:** Swift tools 6.4, macOS 15, iOS 18 and Linux, matching
  the rest of the ecosystem. tvOS, watchOS and visionOS are no longer
  declared. CI runs on Linux x86_64 and arm64 with Swift 6.4 and on macOS
  with Xcode 27.2, and checks every pull request for API breaks against the
  latest release tag.
- **Palettes:** add platform-neutral `CodeColor`, `CodeStyle`, `CodePalette`
  and `AdaptiveCodePalette`, with 13 built-in palettes generated from the
  pinned highlight.js styles (`Scripts/generate-palettes.py`).
  `CodePalette.stylesheet(roleClassPrefix:containerSelector:)` and its
  adaptive form generate CSS for role classes; `HighlightTheme(palette:)`
  styles attributed text from the same palette.
- **Apple:** `ScopeStyle` gains `background` and `underline`, applied as
  attributes and combined by adaptive themes.
- **SwiftUI:** add `CodeView`, which highlights asynchronously, follows the
  `codeTheme(_:)` / `codePalette(_:)` environment, scales with Dynamic Type
  and emits SwiftUI text attributes. `CodeCardView` uses the same renderer.
- **Core:** add `Highlighter.analyze(_:as:ignoreIllegals:continuation:budget:)`,
  an asynchronous API that honors task cancellation and detects the language
  when none is given; `highlightAuto(_:subset:budget:)`; and
  `HighlightResult.resumedFromContinuation`, which reports a rejected
  continuation.
- **New product `SwiftHighlightThemes`:** reads and writes palettes as JSON
  and imports Visual Studio Code color themes, using Swift-JSON 1.11. It is
  the package's only external dependency, and only this product uses it.

## 1.2.1

- Continuation equality ignores keyword relevance counters, which only affect
  relevance. Editors can stop re-highlighting once the parser state converges
  after an edit; before, a changed keyword count kept every later line
  unequal.
- Fix quadratic matching when the parser skipped a cached rule match: the
  rule's match sequence restarts at the query position instead of running an
  uncached search to the end of the input for every later query.
- Grammar compilation rejects a group scope map on a single-regex `begin` or
  `end`, which used to drop text between groups and shift every later token
  range. Use the multi-part form.
- Stop a custom grammar whose zero-width begin re-enters itself after 1,000
  consecutive zero-width begins at one position (`engineAborted`), instead of
  growing memory without bound.
- Apple themes cascade like CSS: a token's color comes from the innermost
  scope that sets one, bold and italic combine across scopes, and role styles
  fill attributes no scope sets. Custom themes whose inner styles had no color
  now inherit the outer color instead of the base foreground.
- `HighlightTheme.adaptive(light:dark:)` gives a color that only one theme
  defines the other theme's foreground in the other appearance.
- `HighlightTheme`, `ScopeStyle` and `HighlightTheme.FontSpec` are
  `Equatable` (`FontSpec` is `Hashable`).
- Add `forEachStyledRun(for:theme:offset:_:)`, which validates the text before
  reporting runs.
- `CodeCardView` no longer highlights in `init`: it checks the language there
  and highlights asynchronously off the main actor, caching the result until
  the source, language, theme or font size changes. PNG export still renders
  synchronously.
- HTML code cards style `section`, `bullet`, `addition` and `deletion` like
  the GitHub Apple themes.
- Update stale fixture and language counts in the testing and fidelity docs.

## 1.2.0

- Add `CodeRole`, a closed set of 25 semantic roles, and the canonical
  `CodeRole.scopeTable`. Roles resolve with the same innermost-scope,
  dot-ancestor, outer-scope rule as Apple theme lookup. Add
  `HighlightResult.roleRuns()` and `HighlightToken.role`.
- HTML: every scope span now lists its dot ancestors, so `title.function`
  renders as `class="hljs-title hljs-title-function"` and rules for
  `hljs-title` also match function names. Existing classes are kept.
  `HTMLHighlightRenderer(roleClassPrefix:)` adds a role class such as
  `vm-code-function` to each token. Output strings change; code that compares
  exact HTML must be updated. Code-card CSS keeps `variable.language` (`this`,
  `self`) in the keyword colour now that it also carries `hljs-variable`.
- Apple: `HighlightTheme` gains `roleStyles` and
  `init(foregroundColor:backgroundColor:font:roleStyles:)`; adaptive themes
  combine role styles. Add `HighlightResult.forEachStyledRun(theme:offset:_:)`
  to restyle part of an existing text storage, and
  `HighlightResult.attributedText(for:theme:)` for a Foundation
  `AttributedString`.
- Add an optional per-call `HighlightBudget` (maximum UTF-16 length and a
  cooperative parser-step limit shared with embedded languages) through new
  `highlight(_:as:ignoreIllegals:continuation:budget:)` and
  `highlightStrict(_:as:ignoreIllegals:budget:)` overloads. An exceeded budget
  returns plain text with `HighlightResult.budgetExceeded` set.
- Add grammars ported from highlight.js 11.11.1: `latex` (`tex`), `elixir`
  (`ex`, `exs`), `julia`, `graphql` (`gql`) and `protobuf` (`proto`), with
  23 reference fixtures. Registering `graphql` enables the existing embedded
  GraphQL template highlighting in JavaScript and TypeScript. These five
  grammars take part in automatic detection, so `highlightAuto` considers
  more candidates and can return a different language than before.
- Add an original `mermaid` (`mmd`) grammar and ports of the highlight.js
  plugins `terraform` (`tf`, `hcl`, MIT), `vue` (CC0-1.0), `svelte` (MIT) and
  `zig` (MIT). These five are excluded from automatic detection; license texts
  are in `Licenses/`. `CodeRole` maps Zig's non-standard `numbers` scope to
  `number`.
- Document that the `markdown` grammar is lexical, not cmark-accurate, and not
  chunk-safe. `highlight-bench` gains built-in `markdown`, `latex` and
  `mermaid` samples.

## 1.1.0

- Add optional SwiftUI code cards, portable HTML cards, and a command-line
  exporter for HTML and macOS PNG output.
- Add ten original language examples and a reproducible image gallery.
- Document all five library products and extend the WASI consumer smoke test
  to cover HTML code cards.

## 1.0.2

- Expand DocC API guidance and add verified examples for language detection,
  incremental highlighting, custom grammars, HTML, and Apple themes.
- Add a Swift Package Index documentation configuration for all three library
  products and check documentation examples in continuous integration.

## 1.0.1

- Replace identified literary quotations and a named example in three test
  fixtures with neutral text, preserving reference-checked syntax coverage.
- Use NSLock-protected registry state on Linux so targeted concurrency paths can
  be checked by Thread Sanitizer; record the measured contention trade-off.
- Add repeated Linux Thread Sanitizer checks and document fixture provenance,
  historical limitations, and the 1.0.0 release status.

## 1.0.0

- Import the HighlightKit history and the pinned highlight.js-derived catalog.
- Separate the Swift core, safe HTML output, and Apple attributed-text output.
- Add strict diagnostics, source-bound tokens, and UTF-16 range validation.
- Add WASI Preview 1 consumer smoke coverage and reproducible fixture checks.
- Provide DocC documentation, contribution guidance, and release checks.

Historical HighlightKit release notes are preserved in
[the upstream changelog](Documentation/UPSTREAM-CHANGELOG.md).
