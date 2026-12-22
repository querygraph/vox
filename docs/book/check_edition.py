"""Check the cover, imprint, examples and links in the reading editions."""
from pathlib import Path
import subprocess
import sys
import xml.etree.ElementTree as ET
from zipfile import ZipFile

from check_readers import check_readers, resolve


epub = Path(sys.argv[1])
links = subprocess.check_output(
    ["pdfinfo", "-f", "2", "-l", "2", "-url", epub.with_suffix(".pdf")], text=True)
targets = {line.split()[-1].rstrip("/") for line in links.splitlines() if line.strip()}
for url in ("https://chiefscientist.org", "https://firstpair.press"):
    if url not in targets:
        raise SystemExit(f"Missing PDF imprint link to {url}")

with ZipFile(epub) as book:
    container = ET.fromstring(book.read("META-INF/container.xml"))
    opf = container.find(".//{*}rootfile").attrib["full-path"]
    package = ET.fromstring(book.read(opf))
    items = {item.attrib["id"]: item.attrib for item in package.find("{*}manifest")}
    [cover] = [item for item in items.values() if "cover-image" in item.get("properties", "").split()]
    image = resolve(opf, cover["href"])
    spine = [resolve(opf, items[item.attrib["idref"]]["href"]) for item in package.find("{*}spine")]
    page = spine[0]
    root = ET.fromstring(book.read(page))
    refs = [resolve(page, value) for element in root.iter() for key, value in element.items()
            if key in ("src", "{http://www.w3.org/1999/xlink}href")]
    if image not in refs or book.read(image) != Path("cover/vox-cover.png").read_bytes():
        raise SystemExit("The first EPUB page and thumbnail must use cover/vox-cover.png")
    print("EPUB first page and cover image match the original PNG")
    manuscript = Path("docs/book/build/vox.md").read_text()
    check_readers(epub.parent, manuscript, ((p, book.read(p).decode()) for p in spine), book)
