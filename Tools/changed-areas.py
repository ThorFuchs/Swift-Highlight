#!/usr/bin/env python3
"""Decides which macOS jobs a change needs.

The macOS runners are scarce, so CI starts the macOS job only when a change
touches something it checks. Documentation, release notes, benchmarks results
and the Linux-only tools are checked on Linux on every change anyway.

Each area below is a list of (pattern, needed) rules; the first pattern that
matches a changed path decides, and a path no rule matches needs the job. So a
new directory runs everything until a rule says otherwise. Patterns use
fnmatch, where `*` also matches `/`.

In CI (GITHUB_EVENT_NAME, GITHUB_EVENT_PATH, GITHUB_OUTPUT set):
  pull_request  the files between the base and the head of the pull request
  push          the files between the previous and the pushed commit
  anything else (workflow_dispatch) every area is needed
When the changed files cannot be determined, every area is needed.

Locally:  python3 Tools/changed-areas.py --files PATH...
          python3 Tools/changed-areas.py --diff BASE HEAD
"""
import fnmatch
import json
import os
from pathlib import Path
import re
import subprocess
import sys

HOUSEKEEPING = ['*.md', 'LICENSE', 'NOTICE', '.gitignore', '.spi.yml', 'Licenses/*', 'Tools/changed-areas.py']

AREAS = {
    # "macOS": tests on Apple Foundation and its regular expressions, the Apple
    # and SwiftUI renderers, the editor on the iOS Simulator, the showcase and
    # the DocC archives and examples with Apple rendering.
    'apple': [(p, True) for p in [
        '.github/workflows/ci.yml', 'Sources/*', 'Tests/*', 'Package.swift', 'Package.resolved',
        'Examples/Showcase/*', 'Benchmarks/highlight-bench/*', 'Scripts/test-code-card-cli.sh',
        'Tools/build-docc.sh', 'Tools/verify-docc-examples.py',
    ]] + [(p, False) for p in [
        '.github/*', 'Examples/WASISmoke/*', 'Benchmarks/*', 'Docs/*', 'Documentation/*', 'Tools/*',
    ] + HOUSEKEEPING],
}


# Ubuntu builds these archives and executes the portable examples. An
# article in any of them can still introduce an Apple-only code fence.
PORTABLE = (
    'Sources/HighlightKit/SwiftHighlight.docc/',
    'Sources/SwiftHighlightHTML/SwiftHighlightHTML.docc/',
    'Sources/SwiftHighlightCodeCard/SwiftHighlightCodeCard.docc/',
    'Sources/SwiftHighlightThemes/SwiftHighlightThemes.docc/',
)


def needs(area, path):
    if area == 'apple' and path.startswith(PORTABLE) and path.endswith('.md'):
        try:
            article = Path(path).read_text(encoding='utf-8')
        except (OSError, UnicodeError):
            return True
        return any(marker.strip() not in {'core', 'html', 'card', 'themes'}
                   for marker in re.findall(r'<!-- docc-verify:([^>]*?)-->', article))

    for pattern, needed in AREAS[area]:
        if fnmatch.fnmatchcase(path, pattern):
            return needed
    return True


def decide(files):
    """Maps each area to the first file that needs it, or None."""
    if files is None:
        return {area: '(changed files unknown)' for area in AREAS}
    return {area: next((f for f in files if needs(area, f)), None) for area in AREAS}


def git_diff(base, head):
    try:
        out = subprocess.run(['git', 'diff', '--no-renames', '--name-only', '-z', f'{base}...{head}'],
                             check=True, capture_output=True, text=True).stdout
    except subprocess.CalledProcessError as error:
        print(f'::warning::git diff {base}...{head} failed, running the macOS jobs: {error.stderr.strip()}')
        return None
    return [line for line in out.split("\0") if line]


def changed_files_from_event():
    event_name = os.environ.get('GITHUB_EVENT_NAME', '')
    try:
        event = json.load(open(os.environ['GITHUB_EVENT_PATH']))
    except (KeyError, OSError, ValueError):
        return None
    if event_name == 'pull_request':
        return git_diff(event['pull_request']['base']['sha'], event['pull_request']['head']['sha'])
    if event_name == 'push':
        before = event.get('before', '')
        if not before or set(before) == {'0'} or event.get('forced'):
            return None
        return git_diff(before, event['after'])
    return None


def main(argv):
    if argv[:1] == ['--files']:
        files = argv[1:]
    elif argv[:1] == ['--diff'] and len(argv) == 3:
        files = git_diff(argv[1], argv[2])
    else:
        files = changed_files_from_event()
    decision = decide(files)
    lines = []
    for area, reason in decision.items():
        lines.append(f'{area}={"true" if reason else "false"}')
        print(f'{area:14} {"needed, first file: " + reason if reason else "not needed"}')
    if files is not None:
        print(f'{len(files)} changed files')
    if os.environ.get('GITHUB_OUTPUT'):
        with open(os.environ['GITHUB_OUTPUT'], 'a') as f:
            f.write('\n'.join(lines) + '\n')
    if os.environ.get('GITHUB_STEP_SUMMARY'):
        with open(os.environ['GITHUB_STEP_SUMMARY'], 'a') as f:
            f.write('| macOS job area | Runs | Because of |\n| --- | --- | --- |\n')
            for area, reason in decision.items():
                f.write(f'| {area} | {"yes" if reason else "no"} | {reason or ""} |\n')


if __name__ == '__main__':
    main(sys.argv[1:])
