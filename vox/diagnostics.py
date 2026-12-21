"""Shared diagnostic records. Compiler columns count UTF-8 bytes.
Editor positions count UTF-16 code units from zero on each line.
"""
from pathlib import Path
import re

START = [[1, 0], [1, 0]]


class Issue(Exception):
    def __init__(self, path, span, code, category, message, **detail):
        self.path = str(path)
        self.span = span
        self.code = code
        self.category = category
        self.message = message
        self.detail = detail
        self.related = []
        super().__init__(message)

    def record(self):
        return dict(path=self.path, span=self.span, code=self.code, category=self.category,
                    message=self.message, **self.detail)

    def lsp(self, text):
        lines = text.split("\n")

        def position(point):
            line, col = point
            line = min(len(lines), max(1, line)) - 1
            prefix = lines[line].encode()[:max(0, col)].decode(errors="ignore")
            return dict(line=line, character=len(prefix.encode("utf-16-le")) // 2)

        a, b = map(position, self.span)
        return dict(source="vox", severity={"manual": 3, "stale": 2}.get(self.category, 1),
                    code=self.code, range=dict(start=a, end=b),
                    message=self.message, data=wire(self.record()))

    def __str__(self):
        line, column = self.span[0]
        return f"{self.path}:{line}:{column+1}: {self.code} {self.message}"


def unsupported(file, message):
    text = message.strip()
    loc = re.fullmatch(r"(.+?):(\d+):(\d+): (.+)", text, re.S)
    if not loc:
        return Issue(file, START, "V201", "unsupported", text)
    _, line, col, reason = loc.groups()
    start = int(col) - 1
    return Issue(file, [[int(line), start], [int(line), start + 1]], "V201", "unsupported", reason)


def typing(file, message):
    text = message.strip()
    loc = re.search(r'File "([^"]+)", lines? (\d+)(?:-(\d+))?, characters (\d+)-(\d+):', text)
    if not loc:
        return Issue(file, START, "V501", "tool", text[-1000:])
    name, start, stop, a, b = loc.groups()
    span = [[int(start), int(a)], [int(stop or start), int(b)]]
    reason = text[text.find("Error:"):] if "Error:" in text else text
    return Issue(Path(name), span, "V202", "typing", reason)


def proof(root, output):
    """Recognize failures of the positive proof, never the negative controls."""
    if (root / "Vox.lean").is_file():
        source, prover = root / "Vox.lean", "Lean"
        pattern = r"^Vox\.lean:(\d+):(\d+): error: "
    else:
        source, prover = root / "Lib.antt", "AnTT"
        _, entered, output = output.partition("----- Vox elaboration -----\n")
        if not entered or "----- Vox elaborated -----" in output:
            return None
        pattern = r"^src/Lib\.antt:(\d+):(\d+): "
    loc = re.search(pattern, output, re.M)
    if not loc or not source.is_file():
        return None
    line, col = map(int, loc.groups())
    text = output[loc.end():]
    # Stop before another theorem or a tool's status summary.
    goal = re.split(r"\n(?:src/(?:Lib|Code)\.antt:|antt-project\.json:|Vox\.lean:|['@]?Vox\.)",
                    text, maxsplit=1)[0].strip()
    if not re.search(r"unsolved goals|[tT]ype ?[mM]ismatch|tactic .*failed|⊢|Unsolved", goal):
        return None
    lines = source.read_text().split("\n")
    if not 1 <= line <= len(lines):
        return None
    row = lines[line - 1]
    # Lean's column is zero-based. AnTT prints a one-based column.
    offset = max(0, col if prover == "Lean" else col - 1)
    a, b = (len(row[:i].encode()) for i in (offset, offset + 1))
    return Issue(source, [[line, a], [line, b]], "V302", "proof",
                 f"{prover} could not discharge this obligation.\n{goal}",
                 prover=prover, goal=goal)


def failure(exc, command):
    """The CLI and editor use the same error codes and counterexamples."""
    if isinstance(exc, Issue):
        issues = [exc, *exc.related]
        data = dict(diagnostics=[wire(issue.record()) for issue in issues], proof=False)
        return (2 if exc.category == "tool" else 1), data
    if isinstance(exc, TimeoutError):
        code, category = "V401", "timeout"
    elif isinstance(exc, ValueError):
        code, category = "V301", "contract"
    else:
        code, category = "V501", "tool"
    data = dict(error=str(exc), command=command, code=code, category=category)
    if command == "check":
        data["proof"] = False
    return (1 if category == "contract" else 2), data


def wire(value):
    # LSP integer fields are 32-bit. Keep large witness values exact
    # even in editors whose JSON runtime uses double-precision numbers.
    if type(value) is int and not -(2**31) <= value < 2**31:
        return str(value)
    if isinstance(value, dict):
        return {k: wire(v) for k, v in value.items()}
    if isinstance(value, (list, tuple)):
        return [wire(v) for v in value]
    return value
