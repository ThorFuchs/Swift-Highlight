# Contributing to Swift-Highlight

Start with a focused issue or a reproducible example. Open a pull request against
the project's default branch once your change is ready for review. The project
is maintained by [Thorsten Fuchs](https://github.com/ThorFuchs).

## Set up

Use Swift 6.1 or later. The package has no external Swift package dependencies;
Foundation's regular expressions and `Synchronization` come from the selected
Swift toolchain and platform. Apple rendering requires an Apple SDK. For WASI,
use a Swift.org toolchain and SDK of the same release. The
[implementation report](Documentation/IMPLEMENTATION-REPORT.md) records what
has actually been tested.

```sh
git clone https://github.com/ThorFuchs/Swift-Highlight.git
cd Swift-Highlight
swift build
swift test
```

## Make a change

- Keep the `SwiftHighlight`, `SwiftHighlightHTML`, `SwiftHighlightApple`,
  `SwiftHighlightCodeCard`, and `SwiftHighlightSwiftUI` boundaries. Core must
  not depend on Apple UI frameworks or a renderer; HTML cards must remain
  independent of SwiftUI.
- Add a focused regression test when behavior changes. Preserve UTF-16 source
  ranges, plain-text gaps, strict diagnostics, and safe HTML escaping.
- Document public APIs and meaningful behavior changes. Add user-visible changes
  to the `Unreleased` section of [CHANGELOG.md](CHANGELOG.md).
- Do not rewrite fixture inputs or expected tokens to hide a failure. Check the
  pinned reference and document intentional differences.
- For performance work, report the workload, command, toolchain, environment,
  baseline, and candidate measurements. The retained upstream benchmark notes
  are historical context, not measurements of your change.

## Verify

```sh
swift build
swift test
swift build -c release
python3 Tools/check-documentation-links.py
python3 -m unittest discover -s Tools -p 'test_*.py'
python3 Tools/verify-docc-examples.py
sh Tools/build-docc.sh
sh Scripts/test-code-card-cli.sh
```

DocC needs Python 3 and a `docc` executable from the selected Swift toolchain.
The documentation script checks public symbol comments for available modules;
on Linux it reports that Apple and SwiftUI DocC are skipped because Apple SDK symbols are
unavailable. Validate the Apple archive on an Apple toolchain separately. On
macOS the script also builds the test targets in its scratch directory before
extracting symbol graphs; it does not run the tests.

The DocC example verifier compiles and runs marked catalog examples and inline
core API examples as independent SwiftPM consumers. Every Swift code block in
a catalog must have a `docc-verify` marker. Linux skips Apple-only examples;
macOS CI checks only those with `--apple-only`. The CLI smoke test checks HTML
on both platforms and PNG export on macOS.

CI runs on pull requests and on `main` and qualifies platform-independent
behaviour on Linux only: the full test suite, the release build, the core DocC
examples and Thread Sanitizer. The hosted macOS runner is scarce, so the macOS
job runs only what Linux cannot check: the Apple- and Darwin-specific test
suites listed in its `swift test --filter`, the CLI PNG export, the showcase,
the iOS build with the simulator editor tests, the Apple DocC modules and the
Apple DocC examples. When you add a test suite that depends on AppKit, UIKit,
SwiftUI or Darwin behaviour, add it to that filter. The macOS job starts only
when a change touches the package, its tests or the tools it uses
(`python3 Tools/changed-areas.py --diff origin/main HEAD` shows the decision).

The fixture inventory asserts 398 code/expectation pairs across 70 languages;
the parameterized fidelity test compares tokens and relevance. For grammar and
engine changes, also follow [Scripts/README.md](Scripts/README.md) to build the
pinned highlight.js reference and run `Scripts/verify-fixtures.py` and relevant
differential checks. The verifier does not overwrite checked-in expectations.

The [WASI smoke example](Examples/WASISmoke/README.md) demonstrates a separate
consumer. Apple-specific changes require the relevant Apple SDK checks. Linux
Thread Sanitizer currently reports warnings even in a minimal `Mutex` control;
that observation does not prove a package warning harmless. Report actual
commands, failures, and unavailable checks in the pull request.

## Licensing and conduct

New contributions are offered under [Apache-2.0](LICENSE). Preserve existing
MIT/BSD notices, file headers and attribution; see [NOTICE](NOTICE) and
[third-party notices](THIRD_PARTY_NOTICES.md). For new third-party material,
record its source, revision, license and any required notices.

Follow [community standards](CODE_OF_CONDUCT.md). Report security issues
privately as described in [SECURITY.md](SECURITY.md).
