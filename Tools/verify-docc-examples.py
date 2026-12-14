#!/usr/bin/env python3
"""Compile and run marked DocC examples as independent SwiftPM consumers.

An HTML comment immediately before a Swift fence selects dependencies:
    <!-- docc-verify: core -->  (or html / apple / card / swiftui / themes / editor)
Apple, SwiftUI and editor examples are skipped on non-Apple hosts. macOS CI passes
--apple-only to run just those, because Linux CI already runs the rest.
Swift fences in inline core API comments are checked as well.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import re
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parent.parent
PATTERN = re.compile(
    r"<!-- docc-verify: (core|html|apple|card|swiftui|themes|editor) -->\s*\n```swift\s*\n(.*?)\n```",
    re.DOTALL,
)
PRODUCTS = {
    "core": ["SwiftHighlight"],
    "html": ["SwiftHighlight", "SwiftHighlightHTML"],
    "apple": ["SwiftHighlight", "SwiftHighlightApple"],
    "card": ["SwiftHighlight", "SwiftHighlightCodeCard"],
    "swiftui": ["SwiftHighlight", "SwiftHighlightApple", "SwiftHighlightCodeCard", "SwiftHighlightSwiftUI"],
    "themes": ["SwiftHighlight", "SwiftHighlightHTML", "SwiftHighlightThemes"],
    "editor": ["SwiftHighlight", "SwiftHighlightApple", "SwiftHighlightSwiftUI", "SwiftHighlightEditor"],
}


APPLE_PLATFORMS = ("apple", "swiftui", "editor")


def collect_examples(root: Path, host: str, apple_only: bool = False):
    """Return (examples, skipped) for the DocC catalogs and inline comments under root.

    With apple_only, only the Apple, SwiftUI and editor examples are returned, so a
    macOS job can check what Linux cannot while Linux checks everything else.
    """
    examples = []
    skipped = []
    for catalog in sorted((root / "Sources").rglob("*.docc")):
        for path in sorted(catalog.rglob("*.md")):
            content = path.read_text(encoding="utf-8")
            matches = list(PATTERN.finditer(content))
            if content.count("<!-- docc-verify:") != len(matches):
                raise SystemExit(f"Malformed DocC example marker or Swift fence: {path}")
            if content.count("```swift") != len(matches):
                raise SystemExit(f"Unverified Swift code block in {path}")
            for match in matches:
                platform, source = match.groups()
                if platform in APPLE_PLATFORMS and host != "darwin":
                    skipped.append(path.relative_to(root))
                    continue
                if apple_only and platform not in APPLE_PLATFORMS:
                    skipped.append(path.relative_to(root))
                    continue
                examples.append((path.relative_to(root), platform, source))
    # Inline API examples are core-only and omit the enclosing module import,
    # as is customary in a symbol's documentation page.
    inline_pattern = re.compile(
        r"(?m)^\s*/// ```swift\s*\n((?:\s*///[^\n]*\n)*?)\s*/// ```\s*$"
    )
    for path in sorted((root / "Sources" / "HighlightKit").rglob("*.swift")):
        if "Rendering" in path.relative_to(root).parts:
            continue
        content = path.read_text(encoding="utf-8")
        matches = list(inline_pattern.finditer(content))
        if content.count("/// ```swift") != len(matches):
            raise SystemExit(f"Malformed inline Swift code block in {path}")
        for match in matches:
            if apple_only:
                skipped.append(path.relative_to(root))
                continue
            lines = [re.sub(r"^\s*/// ?", "", line) for line in match.group(1).splitlines()]
            examples.append((path.relative_to(root), "core", "import SwiftHighlight\n" + "\n".join(lines)))
    if not examples:
        raise SystemExit("No runnable DocC examples found")
    return examples, skipped


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument(
        "--apple-only",
        action="store_true",
        help="run only the Apple, SwiftUI and editor examples (Linux CI runs the rest)",
    )
    arguments = parser.parse_args()
    examples, skipped = collect_examples(ROOT, sys.platform, apple_only=arguments.apple_only)

    with tempfile.TemporaryDirectory(prefix="swift-highlight-docc-examples-") as temp:
        package = Path(temp)
        targets = []
        for index, (path, platform, source) in enumerate(examples, 1):
            name = f"Example{index}"
            directory = package / "Sources" / name
            directory.mkdir(parents=True)
            (directory / "main.swift").write_text(source + "\n", encoding="utf-8")
            dependencies = ", ".join(
                f'.product(name: "{product}", package: {json.dumps(ROOT.name)})'
                for product in PRODUCTS[platform]
            )
            targets.append(f'.executableTarget(name: "{name}", dependencies: [{dependencies}])')
            print(f"Example {index}: {path}", flush=True)
        manifest = f'''// swift-tools-version: 6.4
import PackageDescription
let package = Package(
    name: "DocCExamples",
    platforms: [.macOS(.v15)],
    dependencies: [.package(path: {json.dumps(str(ROOT))})],
    targets: [{", ".join(targets)}]
)
'''
        (package / "Package.swift").write_text(manifest, encoding="utf-8")
        subprocess.run(["swift", "build", "--package-path", str(package)], check=True)
        for index in range(1, len(examples) + 1):
            subprocess.run(
                ["swift", "run", "--skip-build", "--package-path", str(package), f"Example{index}"],
                check=True,
            )
    print(f"Verified {len(examples)} DocC examples; skipped {len(skipped)} examples on this host or mode")


if __name__ == "__main__":
    main()
