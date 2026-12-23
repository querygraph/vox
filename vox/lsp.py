"""Minimal LSP server. Typecheck full buffers without executing their callbacks."""
import json
from pathlib import Path
import sys
import tempfile
from urllib.parse import unquote, urlsplit

import diagnostics
import editor
import module_diagnostic
import project_manifest
import workspace


def read(stream):
    headers = {}
    while True:
        line = stream.readline()
        if not line:
            return None
        if not line.strip():
            break
        name, _, value = line.partition(b":")
        headers[name.strip().lower()] = value.strip()
    length = int(headers[b"content-length"])
    if length < 0:
        raise ValueError("negative message length")
    return json.loads(stream.read(length))


def write(stream, **message):
    data = json.dumps(dict(jsonrpc="2.0", **message), ensure_ascii=False).encode()
    stream.write(f"Content-Length: {len(data)}\r\n\r\n".encode() + data)
    stream.flush()


def document(uri, origin):
    path = urlsplit(uri)
    if path.scheme != "file" or path.netloc not in ("", "localhost"):
        return None
    file = Path(unquote(path.path))
    if not file.is_absolute() or file.suffix not in (".ml", ".mli", ".antt"):
        return None
    try:
        reviewed = editor.logical(file)
        if reviewed in editor.RULES:
            return reviewed
    except ValueError:
        pass
    # The editor supplies the buffer. Only look up companions within
    # the user's workspace, and never run the module.
    try:
        folder = file.parent.resolve()
    except (OSError, RuntimeError, ValueError):
        return None
    if folder.is_relative_to(origin):
        return folder / file.name


class Documents:
    def __init__(self, folder, origin, writer):
        self.open = {}
        self.buffers = workspace.Buffers()
        self.readers = module_diagnostic.Readers(folder, self.buffers)
        self.origin, self.writer = origin, writer

    def publish(self, source, issue):
        uri, version, text = self.open[source]
        items = [issue.lsp(text)] if issue else []
        write(self.writer, method="textDocument/publishDiagnostics",
              params=dict(uri=uri, version=version, diagnostics=items))

    def update(self, method, params):
        doc = params["textDocument"]
        uri = doc["uri"]
        source = document(uri, self.origin)
        if not source:
            return
        if method == "textDocument/didClose":
            if source not in self.open:
                return
            self.publish(source, None)
            del self.open[source]
        elif method == "textDocument/didOpen":
            self.open[source] = uri, doc["version"], doc["text"]
        elif source not in self.open:
            return
        elif method == "textDocument/didChange":
            if doc["version"] <= self.open[source][1]:
                return
            self.open[source] = uri, doc["version"], params["contentChanges"][-1]["text"]
        if source.is_absolute():
            self.check_clients(source.with_suffix(".ml"))
        elif source in self.open:
            self.check_reviewed(source)

    def check_clients(self, unit):
        try:
            plan = project_manifest.read(unit.parent, optional=True)
        except (ValueError, OSError) as exc:
            for file in self.open:
                if file.parent == unit.parent and file.suffix == ".ml":
                    self.publish(file, diagnostics.Issue(file.name, diagnostics.START,
                                 "V301", "contract", f"{project_manifest.FILE} {exc}"))
            return
        self.check_module(unit, plan)
        if plan:
            for file, target in plan.targets.items():
                if file in self.open and any(p.file == unit for p in target.closure):
                    self.check_module(file, plan)

    def check_module(self, file, plan):
        interface = file.with_suffix(".mli")
        signature = self.open.get(interface)
        proof = self.open.get(file.with_suffix(".antt"))
        if file not in self.open:
            if signature:
                self.publish(interface, None)
            return
        dependency = None
        try:
            overlays = {}
            target = plan.targets.get(file) if plan else None
            for library in target.closure if target else ():
                for suffix in (".ml", ".mli", ".antt"):
                    p = library.file.with_suffix(suffix)
                    if p in self.open:
                        overlays[p] = self.open[p][2].encode()
            _, issue = module_diagnostic.diagnose(file, text=self.open[file][2],
                                                  plan=plan, overlays=overlays,
                                                  signature=signature[2] if signature else None,
                                                  companion=proof[2] if proof else None,
                                                  readers=self.readers)
            if issue and "dependency" in issue.detail:
                record = issue.detail["dependency"]
                source = file.parent / record["path"]
                if source == interface:
                    dependency = diagnostics.Issue(**record)
                elif source in self.open and source.with_suffix(".ml") not in self.open:
                    self.publish(source, diagnostics.Issue(**record))
        except (RuntimeError, ValueError, OSError, KeyError, TypeError) as e:
            issue = diagnostics.Issue(file, diagnostics.START, "V501", "tool", str(e))
        if signature:
            self.publish(interface, dependency)
        self.publish(file, issue)

    def check_reviewed(self, source):
        buffers = {path: content for path, (_, _, content) in self.open.items()
                   if not path.is_absolute()}
        try:
            _, issue = editor.diagnose(source, text=buffers[source], overlays=buffers,
                                       buffers=self.buffers)
        except (RuntimeError, ValueError, OSError, KeyError) as e:
            issue = diagnostics.Issue(source, diagnostics.START, "V501", "tool", str(e))
        self.publish(source, issue)


def serve(reader=None, writer=None, *, origin=None):
    reader = reader or sys.stdin.buffer
    writer = writer or sys.stdout.buffer
    with tempfile.TemporaryDirectory(prefix="vox-editor-") as folder:
        docs = Documents(Path(folder), (origin or editor.project()).resolve(), writer)
        return dispatch(reader, writer, docs)


def dispatch(reader, writer, docs):
    shutdown = False

    while (msg := read(reader)) is not None:
        method = msg.get("method")
        params = msg.get("params") or {}
        if method == "exit":
            return 0 if shutdown else 1
        if method == "initialize":
            capabilities = dict(positionEncoding="utf-16",
                                textDocumentSync=dict(openClose=True, change=1, save=True))
            write(writer, id=msg["id"], result=dict(capabilities=capabilities,
                                                    serverInfo=dict(name="vox")))
        elif method == "shutdown":
            shutdown = True
            write(writer, id=msg["id"], result=None)
        elif "id" in msg and method:
            write(writer, id=msg["id"], error=dict(code=-32601, message="Unsupported request"))
        elif not shutdown and method in ("textDocument/didOpen", "textDocument/didChange",
                                         "textDocument/didSave", "textDocument/didClose"):
            docs.update(method, params)
    return 0 if shutdown else 1
