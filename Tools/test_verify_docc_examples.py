#!/usr/bin/env python3
"""Check which DocC examples each CI host runs, without a Swift toolchain."""
import importlib.util
from pathlib import Path
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parent / "verify-docc-examples.py"
spec = importlib.util.spec_from_file_location("verify_docc_examples", SCRIPT)
verify = importlib.util.module_from_spec(spec)
spec.loader.exec_module(verify)


class ExampleSelectionTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="swift-highlight-examples-test-")
        self.root = Path(self.temp.name)
        catalog = self.root / "Sources" / "HighlightKit" / "SwiftHighlight.docc"
        catalog.mkdir(parents=True)
        (catalog / "Guide.md").write_text(
            "<!-- docc-verify: core -->\n```swift\nprint(1)\n```\n"
            "<!-- docc-verify: apple -->\n```swift\nprint(2)\n```\n"
            "<!-- docc-verify: editor -->\n```swift\nprint(3)\n```\n",
            encoding="utf-8",
        )
        (self.root / "Sources" / "HighlightKit" / "Engine.swift").write_text(
            "/// ```swift\n/// print(4)\n/// ```\npublic struct Engine {}\n", encoding="utf-8"
        )

    def tearDown(self):
        self.temp.cleanup()

    def platforms(self, examples):
        return sorted(platform for _, platform, _ in examples)

    def test_linux_runs_core_examples_and_skips_apple_ones(self):
        examples, skipped = verify.collect_examples(self.root, "linux")
        self.assertEqual(self.platforms(examples), ["core", "core"])
        self.assertEqual(len(skipped), 2)

    def test_macos_runs_everything_by_default(self):
        examples, _ = verify.collect_examples(self.root, "darwin")
        self.assertEqual(self.platforms(examples), ["apple", "core", "core", "editor"])

    def test_apple_only_leaves_core_examples_to_linux(self):
        examples, skipped = verify.collect_examples(self.root, "darwin", apple_only=True)
        self.assertEqual(self.platforms(examples), ["apple", "editor"])
        self.assertEqual(len(skipped), 2)

    def test_apple_only_on_linux_finds_nothing_to_run(self):
        with self.assertRaises(SystemExit):
            verify.collect_examples(self.root, "linux", apple_only=True)


if __name__ == "__main__":
    unittest.main()
