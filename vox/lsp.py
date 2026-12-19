"""Minimal LSP server. Typecheck full buffers without executing their callbacks."""
import json
from pathlib import Path
import sys
from urllib.parse import unquote, urlsplit

import diagnostics
import editor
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


def document(uri):
    path = urlsplit(uri)
    if path.scheme != "file" or path.netloc not in ("", "localhost"):
        return None
    try:
        source = editor.logical(Path(unquote(path.path)))
    except ValueError:
        return None
    return source if source in editor.RULES else None


def serve(reader=None, writer=None):
    reader = reader or sys.stdin.buffer
    writer = writer or sys.stdout.buffer
    docs = {}
    sources = workspace.Buffers()
    shutdown = False

    def publish(uri, version, diagnostics):
        write(writer, method="textDocument/publishDiagnostics",
              params=dict(uri=uri, version=version, diagnostics=diagnostics))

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
            doc = params["textDocument"]
            uri = doc["uri"]
            source = document(uri)
            if not source:
                continue
            if method == "textDocument/didClose":
                if source in docs:
                    version, _ = docs.pop(source)
                    publish(uri, version, [])
                continue
            if method == "textDocument/didOpen":
                version, text = doc["version"], doc["text"]
            elif source not in docs:
                continue
            elif method == "textDocument/didChange":
                version = doc["version"]
                if version <= docs[source][0]:
                    continue
                text = params["contentChanges"][-1]["text"]
            else:
                version, text = docs[source]
            docs[source] = version, text
            buffers = {path: content for path, (_, content) in docs.items()}
            try:
                _, issue = editor.diagnose(source, text=text, overlays=buffers, buffers=sources)
            except (RuntimeError, ValueError, OSError, KeyError) as e:
                issue = diagnostics.Issue(source, diagnostics.START, "V501", "tool", str(e))
            publish(uri, version, [issue.lsp(text)] if issue else [])
    return 0 if shutdown else 1
