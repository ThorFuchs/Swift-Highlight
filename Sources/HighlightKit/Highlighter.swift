internal import Foundation

/// Analyzes source code and returns syntax scopes in UTF-16 ranges.
///
/// Create a highlighter with the bundled languages, then use
/// ``highlightStrict(_:as:ignoreIllegals:)`` when your application needs to
/// distinguish a failure from a successful result with no scoped tokens:
///
/// ```swift
/// let source = "let answer = 42"
/// let result = try Highlighter.shared.highlightStrict(source, as: "swift")
/// for token in result.tokens {
///     print(token.range, token.scopes)
/// }
/// ```
///
/// The core does not render HTML or attributed text. Use the separate
/// `SwiftHighlightHTML` or `SwiftHighlightApple` product for those outputs.
/// Grammar compilation is lazy and cached per instance. A highlighter can be
/// shared between tasks; ``register(_:)`` synchronizes changes to its registry.
///
/// - Important: The engine imposes no hard input-size or execution-time limit.
///   Set appropriate resource limits when processing untrusted input.
public final class Highlighter: Sendable {
    /// A process-wide instance with every bundled language registered.
    /// Grammars compile lazily on first use, so the cost of the shared
    /// instance scales with the languages actually highlighted.
    public static let shared = Highlighter()

    let registry: LanguageRegistry

    /// Creates a highlighter with the given grammars registered.
    /// - Parameter languages: grammars to register; defaults to all
    ///   bundled languages.
    public init(languages: [LanguageDescriptor] = LanguageCatalog.all) {
        self.registry = LanguageRegistry(languages: languages)
    }

    /// Registers a grammar or replaces the current generation for its name.
    ///
    /// Names and aliases are case-insensitive. In-flight operations retain the
    /// generation they started with; a continuation from an earlier generation
    /// cannot resume the replacement grammar.
    ///
    /// - Parameter language: A descriptor whose factory creates a fresh mode tree.
    public func register(_ language: LanguageDescriptor) {
        registry.register([language])
    }

    /// Canonical names of all registered languages, sorted.
    public var languageNames: [String] {
        registry.languageNames
    }

    /// Returns whether a canonical name or alias is registered.
    ///
    /// - Parameter name: A case-insensitive language name or alias.
    /// - Returns: `true` when the registry resolves the name.
    public func hasLanguage(named name: String) -> Bool {
        registry.hasLanguage(named: name)
    }

    /// Returns the canonical name of a language name or alias.
    ///
    /// Use it to show the language a file extension or Markdown fence tag
    /// resolves to, or to compare languages:
    ///
    /// ```swift
    /// let javascript = Highlighter.shared.canonicalLanguageName(for: "JS")   // "javascript"
    /// let unknown = Highlighter.shared.canonicalLanguageName(for: "nope")    // nil
    /// print(javascript ?? "-", unknown ?? "-")
    /// ```
    ///
    /// - Parameter name: A case-insensitive language name or alias.
    /// - Returns: The canonical name, as listed in ``languageNames``, or
    ///   `nil` when nothing is registered under `name`.
    public func canonicalLanguageName(for name: String) -> String? {
        registry.canonicalName(for: name)
    }

    /// Highlights `code` as the given language.
    ///
    /// - Parameters:
    ///   - code: source text to highlight.
    ///   - languageName: language name or alias (case-insensitive).
    ///   - ignoreIllegals: when `false`, input that is illegal for the
    ///     grammar aborts highlighting and the result has
    ///     ``HighlightResult/illegal`` set. Defaults to `true`.
    ///   - continuation: parser state from a previous result to continue
    ///     from (for incremental, line-by-line highlighting).
    /// - Returns: A source-bound result. On an unknown language, grammar error,
    ///   or engine failure, returns an unhighlighted result instead of throwing.
    ///   An empty token array can also be a successful scan with no scoped text.
    public func highlight(
        _ code: String,
        as languageName: String,
        ignoreIllegals: Bool = true,
        continuation: Continuation? = nil
    ) -> HighlightResult {
        do {
            return try registry.highlight(
                code,
                languageName: languageName,
                ignoreIllegals: ignoreIllegals,
                continuation: continuation
            ).bindingSource(code)
        } catch {
            return HighlightResult.plain().bindingSource(code)
        }
    }

    /// Highlights `code` as the given language within a per-call budget.
    ///
    /// Behaves like ``highlight(_:as:ignoreIllegals:continuation:)``. When a
    /// limit of `budget` is exceeded, it returns a result with no tokens and
    /// ``HighlightResult/budgetExceeded`` set.
    ///
    /// - Parameters:
    ///   - code: source text to highlight.
    ///   - languageName: language name or alias (case-insensitive).
    ///   - ignoreIllegals: whether illegal input is ignored. Defaults to `true`.
    ///   - continuation: parser state from a previous result, or `nil`.
    ///   - budget: the length and step limits for this call.
    /// - Returns: A source-bound result; plain on any failure or exceeded limit.
    public func highlight(
        _ code: String,
        as languageName: String,
        ignoreIllegals: Bool = true,
        continuation: Continuation? = nil,
        budget: HighlightBudget
    ) -> HighlightResult {
        do {
            return try registry.highlight(
                code,
                languageName: languageName,
                ignoreIllegals: ignoreIllegals,
                continuation: continuation,
                budget: budget
            ).bindingSource(code)
        } catch {
            return HighlightResult.plain().bindingSource(code)
        }
    }

    /// Highlights source in an explicit language and reports failures.
    ///
    /// Language names and aliases are case-insensitive. Nested language errors
    /// are reported too. This method analyzes the whole input and doesn't accept
    /// a continuation; use ``highlight(_:as:ignoreIllegals:continuation:)`` for
    /// incremental highlighting with tolerant fallback.
    ///
    /// - Parameters:
    ///   - code: The exact source to analyze.
    ///   - language: A registered canonical name or alias.
    ///   - ignoreIllegals: When `false`, an illegal match produces a result
    ///     with ``HighlightResult/illegal`` set and no tokens. Defaults to `true`.
    /// - Returns: A result bound to the input's exact UTF-16 sequence.
    /// - Throws: ``HighlightError`` for an unknown language or invalid grammar,
    ///   or ``HighlightFailure`` when the engine or nested highlighting fails.
    public func highlightStrict(_ code: String, as language: String, ignoreIllegals: Bool = true) throws -> HighlightResult {
        try registry.highlight(code, languageName: language, ignoreIllegals: ignoreIllegals, strictErrors: true).bindingSource(code)
    }

    /// Highlights source in an explicit language within a per-call budget and
    /// reports failures.
    ///
    /// Behaves like ``highlightStrict(_:as:ignoreIllegals:)``, except that an
    /// exceeded limit isn't an error: the result has no tokens and
    /// ``HighlightResult/budgetExceeded`` set. An unknown language still
    /// throws, even when the input exceeds the length limit.
    ///
    /// - Parameters:
    ///   - code: The exact source to analyze.
    ///   - language: A registered canonical name or alias.
    ///   - ignoreIllegals: Whether illegal input is ignored. Defaults to `true`.
    ///   - budget: The length and step limits for this call.
    /// - Returns: A result bound to the input's exact UTF-16 sequence.
    /// - Throws: ``HighlightError`` for an unknown language or invalid grammar,
    ///   or ``HighlightFailure`` when the engine or nested highlighting fails.
    public func highlightStrict(
        _ code: String,
        as language: String,
        ignoreIllegals: Bool = true,
        budget: HighlightBudget
    ) throws -> HighlightResult {
        try registry.highlight(
            code, languageName: language, ignoreIllegals: ignoreIllegals, strictErrors: true, budget: budget
        ).bindingSource(code)
    }

    /// Highlights source asynchronously, honoring task cancellation.
    ///
    /// The work runs off the caller's actor. The parser checks for task
    /// cancellation between steps and throws `CancellationError` when the
    /// task is cancelled, so an editor can cancel a stale request when the
    /// text changes. Cancellation can't interrupt a single regular expression
    /// match that is already running.
    ///
    /// Pass `nil` as the language to detect it; ``HighlightResult/language``
    /// then names the detected language, and a step limit applies to each
    /// candidate separately.
    ///
    /// ```swift
    /// let task = Task {
    ///     try await Highlighter.shared.analyze("let x = 1", as: "swift")
    /// }
    /// task.cancel() // a cancelled task throws CancellationError
    /// ```
    ///
    /// - Parameters:
    ///   - code: The source to analyze.
    ///   - language: A registered name or alias, or `nil` to detect it.
    ///   - ignoreIllegals: Whether illegal input is ignored. Defaults to `true`.
    ///   - continuation: Parser state from a previous result, for
    ///     incremental highlighting; ignored when detecting the language.
    ///   - budget: Optional length and step limits. When exceeded, the result
    ///     has no tokens and ``HighlightResult/budgetExceeded`` set.
    /// - Returns: A result bound to the input's exact UTF-16 sequence.
    /// - Throws: `CancellationError` when the task is cancelled,
    ///   ``HighlightError`` for an unknown language or invalid grammar, or
    ///   ``HighlightFailure`` when the engine or nested highlighting fails.
    @concurrent
    public func analyze(
        _ code: String,
        as language: String?,
        ignoreIllegals: Bool = true,
        continuation: Continuation? = nil,
        budget: HighlightBudget? = nil
    ) async throws -> HighlightResult {
        try Task.checkCancellation()
        if let language {
            let result = try registry.highlightCancellable(
                code,
                languageName: language,
                ignoreIllegals: ignoreIllegals,
                continuation: continuation,
                budget: budget
            )
            try Task.checkCancellation()
            return result.bindingSource(code)
        }
        if let limit = budget?.maximumUTF16Length, code.utf16.count > limit {
            return HighlightResult(language: nil, relevance: 0, illegal: false, tokens: [], budgetExceeded: true)
                .bindingSource(code)
        }
        let result = await registry.highlightAuto(code, subset: nil, stepsPerCandidate: budget?.maximumSteps)
        try Task.checkCancellation()
        return result.bindingSource(code)
    }

    /// Detects a language within a budget.
    ///
    /// Behaves like `highlightAuto(_:subset:)`, except that input
    /// longer than the budget's length limit returns a plain result with
    /// ``HighlightResult/budgetExceeded`` set, and the step limit applies to
    /// each candidate grammar separately: a candidate that exceeds it is
    /// skipped.
    ///
    /// - Parameters:
    ///   - code: The source to analyze.
    ///   - subset: Candidate names or aliases, or `nil` for all languages.
    ///   - budget: The length and per-candidate step limits.
    /// - Returns: A source-bound result.
    public func highlightAuto(_ code: String, subset: [String]? = nil, budget: HighlightBudget) -> HighlightResult {
        if let limit = budget.maximumUTF16Length, code.utf16.count > limit {
            return HighlightResult(language: nil, relevance: 0, illegal: false, tokens: [], budgetExceeded: true)
                .bindingSource(code)
        }
        return registry.highlightAuto(code, subset: subset, stepsPerCandidate: budget.maximumSteps).bindingSource(code)
    }

    /// Detects a language by ranking registered candidates by relevance.
    ///
    /// This is a best-effort, tolerant operation: invalid or unsuitable
    /// candidates are skipped. Use explicit strict highlighting when a known
    /// language or a diagnostic is required.
    ///
    /// - Parameters:
    ///   - code: The source to analyze.
    ///   - subset: Candidate names or aliases; `nil` considers all registered
    ///     languages. A subset limits the work and avoids unrelated guesses;
    ///     ``LanguageCatalog/commonLanguageNames`` is a good default for
    ///     source files of unknown type.
    /// - Returns: A source-bound result with the winning language and, when
    ///   available, ``HighlightResult/secondBest``.
    public func highlightAuto(_ code: String, subset: [String]? = nil) -> HighlightResult {
        registry.highlightAuto(code, subset: subset).bindingSource(code)
    }

    /// Detects a language with a bounded window of concurrent candidates.
    ///
    /// Without cancellation, ranking follows the synchronous overload. On
    /// cancellation, scheduling stops, active parser work is interrupted
    /// cooperatively, and the method ranks the candidates that completed.
    /// Cancellation cannot forcibly interrupt a synchronous ICU regex call.
    ///
    /// - Parameters:
    ///   - code: The source to analyze.
    ///   - subset: Candidate names or aliases, or `nil` for all languages.
    /// - Returns: A source-bound result; on cancellation it can reflect only a
    ///   subset of the candidates.
    public func highlightAuto(_ code: String, subset: [String]? = nil) async -> HighlightResult {
        await registry.highlightAuto(code, subset: subset).bindingSource(code)
    }

}

/// An engine stopped before completing its scan.
public enum HighlightFailure: Error, Sendable, Equatable {
    /// The engine stopped before completing the scan.
    case engineAborted
    /// A nested language or automatic-detection candidate failed to compile or run.
    case nestedLanguage(String)
    /// Nested detection had missing candidates or could not progress.
    case nestedAutoDetection
}
