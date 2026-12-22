import runpy
import unittest
from pathlib import Path
from unittest.mock import patch


rules = runpy.run_path(str(Path(__file__).with_name('changed-areas.py')))


class ChangedAreas(unittest.TestCase):
    def test_examples(self):
        for catalog in rules['PORTABLE']:
            article = catalog + 'Guide.md'
            for marker in ('core', 'html', 'card', 'themes', 'apple', 'editor', 'swiftui', 'unknown'):
                with self.subTest(catalog=catalog, marker=marker):
                    with patch.object(Path, 'read_text', return_value=f'<!-- docc-verify: {marker} -->'):
                        self.assertEqual(bool(rules['decide']([article])['apple']),
                                         marker in ('apple', 'editor', 'swiftui', 'unknown'))

    def test_native_fallbacks(self):
        path = rules['PORTABLE'][0] + 'Guide.md'
        with patch.object(Path, 'read_text', side_effect=FileNotFoundError):
            self.assertTrue(rules['decide']([path])['apple'])
        with patch.object(Path, 'read_text', return_value='Plain text'):
            self.assertIsNone(rules['decide']([path, 'README.md'])['apple'])
            for files in (None, [path, 'Sources/HighlightKit/A.swift'],
                          ['Sources/SwiftHighlightEditor/SwiftHighlightEditor.docc/Editor.md']):
                self.assertTrue(rules['decide'](files)['apple'])
