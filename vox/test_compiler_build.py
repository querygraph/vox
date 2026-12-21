"""Compare the compiler-only path with the full Dune build."""
import json
from pathlib import Path
import subprocess
import tempfile
import unittest

import capture
import compiler_build
import module_build
import parallel_runtime
from units import API, APP_PARALLEL, SCHEDULER, SIGNATURE


class Compiler(unittest.TestCase):
    def test_reader_and_parallel_objects(self):
        sources = capture.inputs()
        with tempfile.TemporaryDirectory(prefix="vox compiler = % ") as tmp:
            direct, dune = Path(tmp) / "direct", Path(tmp) / "dune"
            for root in (direct, dune):
                capture.write_snapshot(root, sources)
            reader = module_build.reader(direct)
            compiler_build.parallel(direct, parallel_runtime.FLAGS)
            capture.build_targets(dune, ["vox/inspect.bc", "aurox/aurox.cmxa"],
                                  flags=parallel_runtime.FLAGS, quiet=True)
            for name in parallel_runtime.FILES + parallel_runtime.EXTRA:
                folder = "byte" if name.endswith((".cmi", ".cmti")) else "native"
                path = Path("_build/default/aurox/.aurox.objs") / folder / name
                self.assertEqual(capture.file_digest(direct / path), capture.file_digest(dune / path), name)
            reference = dune / "_build/default/vox/inspect.bc"
            for unit, kind in ((APP_PARALLEL, "aurox"), (API, "parallel-op"),
                               (SCHEDULER, "scheduler"), (SIGNATURE, "range-op")):
                self.assertEqual(unit.inspect(direct, kind, reader=reader),
                                 unit.inspect(dune, kind, reader=reference))

    def test_utf8_control_bytes_and_quotes(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            (root / "reader_json.ml").write_bytes(Path("vox/reader_json.ml").read_bytes())
            (root / "check.ml").write_text("""
let s = String.init 128 Char.chr ^ "Vérifier → 🦬" in
Reader_json.to_channel stdout
  (`Assoc [s, `List [`String s; `Null; `Bool true; `Bool false; `Int (-12)]])
""")
            subprocess.run(["ocamlc.opt", "reader_json.ml", "check.ml", "-o", "check"], cwd=root, check=True)
            s = "".join(map(chr, range(128))) + "Vérifier → 🦬"
            self.assertEqual(json.loads(subprocess.check_output([root / "check"])),
                             {s: [s, None, True, False, -12]})


if __name__ == "__main__":
    unittest.main()
