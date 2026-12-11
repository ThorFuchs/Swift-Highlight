/// Optional per-call limits that make highlighting return plain text instead
/// of doing unbounded work.
///
/// Pass a budget to ``Highlighter/highlight(_:as:ignoreIllegals:continuation:budget:)``
/// or ``Highlighter/highlightStrict(_:as:ignoreIllegals:budget:)``. When a
/// limit is exceeded, the call returns a result with no tokens and
/// ``HighlightResult/budgetExceeded`` set, so the caller can show the text
/// unhighlighted.
///
/// - ``maximumUTF16Length`` is checked before any scanning.
/// - ``maximumSteps`` is a cooperative limit on parser steps. Each parser
///   pass costs one step when it starts, plus one step per matched lexeme.
///   Embedded sub-language passes and every candidate of nested
///   auto-detection are passes that count against the same budget. The limit
///   is checked between steps, so it can't interrupt a single slow regular
///   expression match. The number of steps for a given input and grammar is
///   deterministic, unlike a time limit.
///
/// A result whose budget was exceeded has no ``HighlightResult/continuation``.
/// An incremental caller that threads continuations line by line must not
/// treat that as a fresh start for the following lines: re-highlight from an
/// earlier checkpoint, or show the rest of the block as plain text.
///
/// ```swift
/// let budget = HighlightBudget(maximumUTF16Length: 200_000, maximumSteps: 50_000)
/// let result = Highlighter.shared.highlight("let x = 1", as: "swift", budget: budget)
/// if result.budgetExceeded {
///     // Show plain text.
/// }
/// ```
public struct HighlightBudget: Sendable, Hashable {
    /// The largest input, in UTF-16 code units, that is highlighted; `nil`
    /// means no length limit.
    public var maximumUTF16Length: Int?
    /// The largest number of parser steps per call; `nil` means no step limit.
    public var maximumSteps: Int?

    /// Creates a budget. Omitted limits are unbounded.
    ///
    /// - Parameters:
    ///   - maximumUTF16Length: The largest input length in UTF-16 code units.
    ///   - maximumSteps: The largest number of parser steps, including nested
    ///     languages.
    public init(maximumUTF16Length: Int? = nil, maximumSteps: Int? = nil) {
        self.maximumUTF16Length = maximumUTF16Length
        self.maximumSteps = maximumSteps
    }
}
