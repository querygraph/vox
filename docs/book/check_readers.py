"""Check every displayed example and local link in reading order."""
from html.parser import HTMLParser
from itertools import zip_longest
import posixpath
import re
from urllib.parse import unquote, urlsplit


def resolve(page, link):
    return posixpath.normpath(posixpath.join(posixpath.dirname(page), unquote(link)))


class Page(HTMLParser):
    def __init__(self, text):
        super().__init__()
        self.blocks = []
        self.targets = set()
        self.links = []
        self.code = None
        self.feed(text)
        self.close()

    def handle_starttag(self, tag, attrs):
        fields = dict(attrs)
        if "id" in fields:
            self.targets.add(fields["id"])
        if tag == "a" and "href" in fields:
            link = urlsplit(fields["href"])
            if not link.scheme and not link.netloc and link.fragment:
                self.links.append(link)
        if tag == "pre":
            self.code = []

    def handle_data(self, data):
        if self.code is not None:
            self.code.append(data)

    def handle_endtag(self, tag):
        if tag == "pre":
            self.blocks.append("".join(self.code).strip("\n"))
            self.code = None


def check(label, documents, expected):
    pages = {name: Page(text) for name, text in documents}
    blocks = (b for page in pages.values() for b in page.blocks)
    for number, (source, displayed) in enumerate(zip_longest(expected, blocks), 1):
        if source != displayed:
            raise ValueError(f"{label} changed example {number}: {str(source)[:70]!r}")
    for name, page in pages.items():
        for link in page.links:
            target = resolve(name, link.path) if link.path else name
            if target not in pages or unquote(link.fragment) not in pages[target].targets:
                raise ValueError(f"{label} has a broken link in {name}: {link.geturl()}")
    print(f"{label} preserved all {len(expected)} examples and resolved the local links")


def check_readers(dist, markdown, spine):
    # Pandoc expands tabs in sample output at four-column stops.
    blocks = re.findall(r"^```[^\n]*\n(.*?)^```$", markdown, re.M | re.S)
    if not blocks or 2 * len(blocks) != len(re.findall(r"^```", markdown, re.M)):
        raise ValueError("expected fenced examples in the Vox manuscript")
    examples = [block.strip("\n").expandtabs(4) for block in blocks]
    check("EPUB", spine, examples)
    check("HTML", [("vox.html", (dist / "vox.html").read_text())], examples)
    chapters = sorted((dist / "vox-chapters").glob("chapter-*.html"))
    check("Chapters", ((p.name, p.read_text()) for p in chapters), examples)
