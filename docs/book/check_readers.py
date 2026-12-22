"""Check every displayed example and local link in reading order."""
from base64 import b64decode
from html.parser import HTMLParser
from itertools import zip_longest
from pathlib import Path
import posixpath
import re
from urllib.parse import unquote, urlsplit


def resolve(page, link):
    return posixpath.normpath(posixpath.join(posixpath.dirname(page), unquote(link)))


class Page(HTMLParser):
    def __init__(self, text):
        super().__init__()
        self.blocks = []
        self.images = []
        self.captions = []
        self.caption = None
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
        if tag == "figcaption":
            self.caption = []
        if tag == "img":
            self.images.append((fields.get("alt", ""), fields["src"]))
        if tag == "pre":
            self.code = []

    def handle_data(self, data):
        if self.caption is not None:
            self.caption.append(data)
        if self.code is not None:
            self.code.append(data)

    def handle_endtag(self, tag):
        if tag == "figcaption":
            self.captions.append(" ".join("".join(self.caption).split()))
            self.caption = None
        if tag == "pre":
            self.blocks.append("".join(self.code).strip("\n"))
            self.code = None


def check(label, documents, expected, screenshots, *, epub=None, chapters=None):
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
    images = []
    for name, page in pages.items():
        if page.captions != [alt for alt, _ in page.images if alt in screenshots]:
            raise ValueError(f"{label} changed a screenshot caption in {name}")
        for alt, src in page.images:
            if alt not in screenshots:
                continue  # the publisher also supplies the cover
            if epub is not None:
                payload = epub.read(resolve(name, src))
            elif src.startswith("data:image/png;base64,"):
                payload = b64decode(src.split(",", 1)[1], validate=True)
            elif chapters is not None and src == screenshots[alt].as_posix():
                # Pandoc keeps the source path in chapter files and copies the PNG.
                payload = (chapters / src).read_bytes()
            else:
                raise ValueError(f"{label} needs an offline screenshot in {name}")
            if payload != screenshots[alt].read_bytes():
                raise ValueError(f"{label} changed {screenshots[alt]}")
            images.append(alt)
    if images != list(screenshots):
        raise ValueError(f"{label} changed the screenshot order, count or alt text")
    print(f"{label} preserved {len(expected)} examples and {len(images)} screenshots and resolved the local links")


def check_readers(dist, markdown, spine, epub):
    # Pandoc expands tabs in sample output at four-column stops.
    blocks = re.findall(r"^```[^\n]*\n(.*?)^```$", markdown, re.M | re.S)
    if not blocks or 2 * len(blocks) != len(re.findall(r"^```", markdown, re.M)):
        raise ValueError("expected fenced examples in the Vox manuscript")
    examples = [block.strip("\n").expandtabs(4) for block in blocks]
    shots = re.findall(r"^ *!\[([^]\n]+)\]\((docs/book/screens/[^)]+)\)$", markdown, re.M)
    screenshots = {alt: Path(path) for alt, path in shots}
    if (not shots or len(screenshots) != len(shots)
            or sorted(screenshots.values()) != sorted(Path("docs/book/screens").glob("*.png"))):
        raise ValueError("Give each screenshot a unique caption and use it once")
    check("EPUB", spine, examples, screenshots, epub=epub)
    check("HTML", [("vox.html", (dist / "vox.html").read_text())], examples, screenshots)
    chapters = dist / "vox-chapters"
    files = sorted(chapters.glob("chapter-*.html"))
    check("Chapters", ((p.name, p.read_text()) for p in files), examples, screenshots,
          chapters=chapters)
