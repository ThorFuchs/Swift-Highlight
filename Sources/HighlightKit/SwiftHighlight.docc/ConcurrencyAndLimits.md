# Concurrency and resource limits

Understand caching, continuation lifetime, and the limits of cancellation.

``Highlighter`` uses a synchronized registry and compiles grammars lazily.
Compiled graphs are kept alive by active runs and continuations; internal
`@unchecked Sendable` graph types rely on those ownership and synchronization
invariants. Linux CI checks selected contended compilation paths with Thread Sanitizer;
the independent standard-library `Mutex` control can still report warnings.
These targeted checks do not prove the entire package race-free; consult the
repository's implementation report for the measured scope and limitations.

Automatic detection may evaluate many grammars. Its async overload bounds
parallelism and returns the best completed candidate on cancellation. Ordinary
explicit highlighting is synchronous. Cancellation cannot guarantee a hard
interrupt of an ICU regex already executing, and the package enforces no
input-size or execution-time limit by default. Apply limits at the application
boundary when handling untrusted or very large inputs.

## Per-call budgets

An explicit call can take a ``HighlightBudget``. Its
``HighlightBudget/maximumUTF16Length`` rejects long input before scanning, and
its ``HighlightBudget/maximumSteps`` caps parser steps, counting embedded
languages against the same budget. An exceeded budget returns plain text with
``HighlightResult/budgetExceeded`` set instead of an error. The step count for
an input and grammar is deterministic. A step budget is cooperative: it is
checked between parser steps and can't interrupt one slow regular expression.

<!-- docc-verify: core -->
```swift
import SwiftHighlight

let budget = HighlightBudget(maximumUTF16Length: 100_000, maximumSteps: 20_000)
let result = Highlighter().highlight("let x = 1", as: "swift", budget: budget)
precondition(!result.budgetExceeded)
```
