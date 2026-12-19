"""Read native annotations from one isolated Dune build.

Only negative extraction tests may retype a source in isolation. They
must reach the specified inspector error. No typing-only artifact may
produce evidence or be linked into an executable.
"""
from dataclasses import dataclass
from pathlib import Path
import json
import shutil
import subprocess
import tempfile


@dataclass(frozen=True)
class Unit:
    source: Path
    obj: Path

    def file(self, suffix):
        return self.obj.with_suffix(suffix)

    def inspect(self, root, kind, *, source=None, annotation=None, error=None):
        tree = root / "_build/default"
        cmd = [tree / "vox/inspect.exe", kind, source or root / self.source,
               annotation or tree / self.file(".cmt")]
        p = subprocess.run(cmd, capture_output=True, text=True)
        if error:
            if p.returncode != 1 or error not in p.stderr:
                raise RuntimeError(f"expected {error!r}, got {p.returncode}: {p.stderr}")
            return p.stderr.strip()
        if p.returncode:
            raise RuntimeError(p.stderr)
        return json.loads(p.stdout)

    def capture(self, root, kind):
        info = self.inspect(root, kind)
        args = info["argv"]
        compiler = Path(shutil.which("ocamlopt.opt"))
        if (not compiler.samefile(args[0])
                or args[args.index("-o") + 1] != str(self.file(".cmx"))
                or args[args.index("-impl") + 1] != str(self.source)
                or "-stop-after" in args
                or self.source.parent == Path("lib") and "-O3" not in args):
            raise ValueError(f"expected release native invocation for {self.source}")
        tree = root / "_build/default"
        if (tree / self.source).read_bytes() != (root / self.source).read_bytes():
            raise ValueError(f"unexpected preprocessing of {self.source}")
        cmi = Path(args[args.index("-cmi-file") + 1])
        if cmi.is_absolute() or ".." in cmi.parts or cmi.name != self.file(".cmi").name:
            raise ValueError(f"unexpected interface for {self.source}")
        return info, [self.source, cmi, *(self.file(ext) for ext in (".cmt", ".cmx", ".o"))]

    def reject(self, root, kind, info, edits, error):
        tree = root / "_build/default"
        text = (root / self.source).read_text()
        for before, after in edits:
            text = replace_once(self.source, text, before, after)
        with tempfile.TemporaryDirectory(dir=root) as tmp:
            work = Path(tmp)
            src = work / self.source
            src.parent.mkdir(parents=True, exist_ok=True)
            src.write_text(text)
            # Keep the exact dependency path and module opens. Never execute
            # a command line supplied by a serialized annotation.
            args = info["argv"]
            cmd = ["ocamlopt.opt", "-bin-annot", "-stop-after", "typing"]
            # A mutation can legitimately change inferred modes. As
            # in Dune, infer a fresh interface when no .mli exists.
            explicit = (root / self.source.with_suffix(".mli")).is_file()
            for flag, value in zip(args, args[1:]):
                if flag == "-I" or (flag == "-cmi-file" and explicit):
                    cmd.extend([flag, (tree / value).resolve()])
                elif flag == "-open":
                    cmd.extend([flag, value])
                elif flag == "-no-alias-deps":
                    cmd.append(flag)
            cmd.extend(["-o", self.file(".cmx").name, "-c", "-impl", self.source])
            subprocess.run(cmd, cwd=work, check=True)
            return self.inspect(root, kind, source=src, annotation=work / self.file(".cmt").name,
                                error=error)


def replace_once(source, text, before, after):
    if text.count(before) != 1:
        raise ValueError(f"{source} changed, review mutation: {before}")
    return text.replace(before, after)


def core(name):
    return Unit(Path("lib") / (name.lower() + ".ml"),
                Path("lib/.leanox_core.objs/native") / ("leanox_core__" + name))


PARALLEL = core("Parallel")
STREAM = core("Record_stream")
CLIENT = Unit(Path("vox/probe.ml"), Path("vox/.probe.eobjs/native/dune__exe__Probe"))
