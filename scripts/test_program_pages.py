#!/usr/bin/env python3
"""Guard the four program cards and their dedicated detail pages."""
from html.parser import HTMLParser
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parent.parent
PROGRAMS = {
    "Curiosity Camps": "curiosity-camps.html",
    "Curiosity Coaches": "curiosity-coaches.html",
    "Curiosity Cottages": "curiosity-cottages.html",
    "DreamTrack": "dreamtrack.html",
}


class ContentParser(HTMLParser):
    def __init__(self):
        super().__init__()
        self.links = []
        self.headings = []
        self.capture = None

    def handle_starttag(self, tag, attrs):
        if tag == "a":
            self.capture = ("link", dict(attrs).get("href"), [])
        elif tag == "h1":
            self.capture = ("heading", None, [])

    def handle_data(self, data):
        if self.capture:
            self.capture[2].append(data)

    def handle_endtag(self, tag):
        if self.capture and ((tag == "a" and self.capture[0] == "link") or
                             (tag == "h1" and self.capture[0] == "heading")):
            kind, href, parts = self.capture
            label = " ".join("".join(parts).split())
            if kind == "link":
                self.links.append((label, href))
            else:
                self.headings.append(label)
            self.capture = None


def parse(path):
    parser = ContentParser()
    parser.feed(path.read_text(encoding="utf-8"))
    return parser


class ProgramPagesTest(unittest.TestCase):
    def test_program_cards_link_to_named_detail_pages(self):
        for listing in ("causes.html", "causes-grid.html"):
            links = parse(ROOT / listing).links
            for name, filename in PROGRAMS.items():
                with self.subTest(listing=listing, program=name):
                    self.assertIn((name, "cause/" + filename), links)

    def test_detail_pages_have_matching_headings(self):
        for name, filename in PROGRAMS.items():
            with self.subTest(program=name):
                path = ROOT / "cause" / filename
                self.assertTrue(path.is_file(), f"Missing detail page: {path}")
                if path.is_file():
                    self.assertEqual(parse(path).headings, [name])


if __name__ == "__main__":
    unittest.main()
