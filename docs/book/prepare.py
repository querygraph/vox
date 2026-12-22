"""Prepare one reading edition from the tutorial and the current design."""
from pathlib import Path
import re
import subprocess


SOURCES = (Path("GUIDE.md"), Path("VERIFIED_OXCAML.md"))


def anchor(heading):
    return re.sub(r"[^\w -]", "", heading.lower()).replace(" ", "-")


def check_listing(guide, path, *, append=None):
    language = {".antt": "antt", ".json": "json"}.get(path.suffix, "ocaml")
    source = path.read_text()
    parts = [source]
    if append:
        # The reader checks a direct module, then appends a pooled entry point.
        before, marker, after = source.partition("\n" + append)
        if not marker or not before.endswith("\n"):
            raise ValueError(f"Missing extension {append} in {path}")
        parts = [before, append + after]
    position = 0
    for part in parts:
        block = f"```{language}\n{part}```"
        if guide.count(block) != 1 or guide.find(block, position) < 0:
            raise ValueError(f"Use each part of {path} once, in order in GUIDE.md")
        position = guide.index(block, position) + len(block)


def check_programs(guide):
    for name in ("volume.ml", "privacy.ml"):
        check_listing(guide, Path("editors/vscode/example") / name)
    for name in ("decision.ml", "Spec.antt", "Law.antt", "main.ml"):
        check_listing(guide, Path("examples/first") / name)
    projects = ("lookup", "programs", "circuit",
                "circuit/automatic", "bounds", "parallel",
                "arithmetic", "station", "data", "optional",
                "contracts", "dispatch", "records", "album",
                "pipeline", "columns", "inbox", "timers", "pools",
                "duals", "teams", "settings", "sensors", "bands",
                "quotas", "inventory", "pixels", "workbook",
                "parcel", "shift", "meter", "panel", "rows",
                "levels", "signal", "defaults", "window", "limiter", "ledger",
                "turnstile", "exposure", "probes", "negative", "words", "heat", "edges", "latency", "offers", "frames", "counters", "intake", "telemetry", "photos", "tickets", "radio", "cinema", "postage", "fares", "checkout")
    for project in projects:
        for path in (Path("examples") / project).iterdir():
            if path.suffix in (".ml", ".mli", ".antt") or path.name == "vox.project.json":
                append = "let together " if path == Path("examples/window/window.ml") else None
                check_listing(guide, path, append=append)
    for name in ("squares", "errors", "bins", "prefix"):
        check_listing(guide, Path("examples/vox") / f"{name}.ml")
    recall = Path("examples/typesec/recall.ml").read_text()
    proof = Path("vox/proofs/SourceRecall.antt").read_text()
    hidden = proof[proof.index("  source_hidden :"):]
    if guide.count("```antt\n" + hidden.rstrip() + "\n```") != 1:
        raise ValueError("Use the complete source_hidden proof in the TypeSec chapter")
    search = recall[recall.index("let search "):]
    if guide.count("```ocaml\n" + search + "```") != 1:
        raise ValueError("Use the TypeSec search once in GUIDE.md")


def check_commands():
    for file in ("README.md", "GUIDE.md", "VERIFIED_OXCAML.md", "vox/README.md",
                 "aurox/README.md", "examples/typesec/README.md"):
        text = Path(file).read_text()
        if re.search(r"(?:^|[\s`])(?:aurox/|\./)vox(?=\s|`|$)", text, re.M):
            raise ValueError(f"{file} should put the command on PATH and invoke vox directly")


def source_link(revision, source, target):
    if target.startswith("https://"):
        return target
    name, _, fragment = target.partition("#")
    path = Path(name) if name else source
    if not path.exists() or not path.resolve().is_relative_to(Path.cwd()):
        raise ValueError(f"{source} refers to a missing source path {target}")
    # Both manuscripts are part of one book. Let Pandoc resolve
    # these links in the EPUB spine, PDF and split HTML chapters.
    if path in SOURCES and not fragment:
        prefix = "## " if path.name == "GUIDE.md" else "# "
        first = next(line for line in path.read_text().splitlines() if line.startswith(prefix))
        fragment = anchor(first.removeprefix(prefix))
    if fragment:
        text = path.read_text()
        if fragment.startswith("L") and fragment[1:].isdecimal():
            if not 1 <= int(fragment[1:]) <= len(text.splitlines()):
                raise ValueError(f"Missing line {target}")
        else:
            headings = re.findall(r"^#+ (.+)$", text, re.M)
            if fragment not in {anchor(h) for h in headings}:
                raise ValueError(f"Missing heading {path}#{fragment}")
            if path in SOURCES:
                return f"#{fragment}"
    kind = "tree" if path.is_dir() else "blob"
    suffix = f"#{fragment}" if fragment else ""
    return f"https://github.com/querygraph/vox/{kind}/{revision}/{path}{suffix}"


def chapters(revision, source):
    body = source.read_text()
    if source.name == "GUIDE.md":
        check_programs(body)
        # The publisher supplies the title and imprint.
        title, body = body.split("\n", 1)
        if title != "# The Vox Guide":
            raise ValueError("Check the book title and metadata")
    code = False
    for line in body.splitlines():
        if line.startswith("```"):
            code = not code
        elif not code:
            line = re.sub(r"^#(?=#+ )", "", line)
            # Keep the PNG as a local resource for Pandoc and the offline editions.
            if line.lstrip().startswith("!["):
                shot = re.fullmatch(r" *!\[([^]\n]+)\]\((docs/book/screens/[a-z0-9-]+\.png)\)", line)
                if not shot or not Path(shot[2]).is_file():
                    raise ValueError(f"Expected a caption and a local screenshot in {line}")
                yield line
                continue
            line = re.sub(r"\]\(([^)]+)\)", lambda match:
                          "](" + source_link(revision, source, match[1]) + ")", line)
        yield line
    if code:
        raise ValueError(f"Unclosed code block in {source}")


def main():
    check_commands()
    revision = subprocess.check_output(["git", "rev-parse", "HEAD"], text=True).strip()
    sections = ["\n".join(chapters(revision, path)).strip() for path in SOURCES]
    out = Path("docs/book/build/vox.md")
    out.parent.mkdir(exist_ok=True, parents=True)
    out.write_text("\n\n".join(sections) + "\n")
    print(f"Checked the counter, lookup, authored modules, array proofs, parallel workers, signed arithmetic, project builds, data properties, optional readings, named contracts, stock imports, immutable records, structural induction, pure callbacks, data contracts, mixed modules, pooled workers, parallel maps, library workers, scheduler arguments, signed readings, shared bands, quotas, inventory, pixels, workbook, ordered alternatives, match guards, guarded options, indexed results, image rows, assertions, adjacent readings, optional values, direct loops, a reference, running totals, a turnstile, an exposure, shared predicates, replacement loops, word boundaries, temperature limits, rising signals, first matches, offers, Boolean searches, whole-input checks, validated calls, parallel admission, guarded pools, labelled callers, selected functions, selected exports, public expectations, predicate reviews, layered projects, four clients, TypeSec search and source links in {out}")


if __name__ == "__main__":
    main()
