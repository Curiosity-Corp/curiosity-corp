#!/usr/bin/env python3
"""Guard against the retired Donorbox donation slug (Curiosity-Corp/curiosity-corp#6).

GitHub Pages serves every file on gh-pages, merge leftovers (*.orig) included, so the
legacy Donorbox link must not exist in any text file of the branch. The slug is built
from parts so this file does not match its own search.
"""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parent.parent
LEGACY = "/".join(("donorbox.org", "taolearning"))
TEXT_SUFFIXES = {
    ".html", ".orig", ".js", ".css", ".md", ".txt", ".xml", ".json",
    ".webmanifest", ".csv", ".yml", ".yaml", ".php",
}
SKIP_DIRS = {".git", "node_modules"}


def text_files():
    for path in sorted(ROOT.rglob("*")):
        if any(part in SKIP_DIRS for part in path.relative_to(ROOT).parts):
            continue
        if path.is_file() and path.suffix.lower() in TEXT_SUFFIXES:
            yield path


class LegacyDonationLinkTest(unittest.TestCase):
    def test_no_file_links_the_legacy_donorbox_slug(self):
        hits = []
        for path in text_files():
            try:
                text = path.read_text(encoding="utf-8", errors="replace")
            except OSError as err:
                self.fail(f"cannot read {path.relative_to(ROOT)}: {err}")
            for number, line in enumerate(text.splitlines(), 1):
                if LEGACY in line.lower():
                    hits.append(f"{path.relative_to(ROOT)}:{number}")
        self.assertEqual(hits, [], f"legacy donation slug {LEGACY} still present")


if __name__ == "__main__":
    unittest.main()
