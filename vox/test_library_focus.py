"""A selected implementation with an explicit, wider signature."""
import json
from pathlib import Path
import subprocess
import tempfile
import unittest

import capture
import diagnostics
import module_api
import module_build

IMPLEMENTATION = """[@@@vox.only step]
let display n = Printf.printf "%d" n
let trace n = display n; n
let can n = n < max_int
let helper (n : int) = n
let good n result = can n && result = n + 1
let step n = helper n + 1
"""
INTERFACE = """val display : int -> unit
val trace : int -> int
val can : int -> bool
val good : int -> int -> bool
val step : int -> int [@@vox.requires can] [@@vox.ensures good]
"""


class Library(unittest.TestCase):
    def module(self, source=IMPLEMENTATION, spec=INTERFACE, *, only=None):
        folder = tempfile.TemporaryDirectory(prefix="vox-library-")
        self.addCleanup(folder.cleanup)
        reader = (capture.OUT / "native/vox/inspect.exe").resolve()
        self.build = module_build.Build(Path(folder.name), inspector=module_build.Inspector(reader))
        report, _ = self.build.unit("lib.ml", source.encode(), signature=spec.encode(), only=only)
        return report

    def test_temporary_selection_omits_only_outside_markers(self):
        source = IMPLEMENTATION.replace("display n; n", "display n; (n + 1 [@vox.wrap])")
        with self.assertRaises(diagnostics.Issue):
            self.module(source)
        report = self.module(source, only="step")
        self.assertEqual(report["selection"]["included"], ["can", "helper", "good", "step"])
        self.assertEqual(report["selection"]["request"], "step")
        with self.assertRaises(diagnostics.Issue):
            self.module(source.replace("helper n + 1", "(helper n [@vox.wrap]) + 1"), only="step")

    def test_nested_marker_points_to_its_source(self):
        for file, source, spec in [
            ("lib.mli", "let f (x : int) = x", "val f : (int [@vox.check]) -> int"),
            ("lib.ml", "let f (x : int) = (x [@vox.check])", "val f : int -> int"),
        ]:
            with self.subTest(file=file), self.assertRaises(diagnostics.Issue) as error:
                self.module(source, spec)
            column = (spec if file == "lib.mli" else source).index("[@vox.check]")
            self.assertEqual((error.exception.code, error.exception.path, error.exception.span),
                             ("V201", file, [[1, column], [1, column + 1]]))

    def test_dependencies_from_the_interface(self):
        report = self.module()
        scope = report["selection"]
        self.assertEqual(scope["included"], ["can", "helper", "good", "step"])
        self.assertEqual([(e["name"], e["span"][0][0], e["included"]) for e in scope["exports"]],
                         [("display", 1, False), ("trace", 2, False), ("can", 3, True),
                          ("good", 4, True), ("step", 5, True)])
        body = {d["name"]: d for d in module_api.declarations("lib.ml", report)}
        self.assertFalse(body["helper"]["public"])
        for key in ("requires", "ensures"):
            self.assertEqual(body["step"][key]["file"], "lib.mli")

    def test_omitted_requests_are_errors(self):
        for attr in ("[@@vox.law]", "[@@vox.check]", "[@@vox.requires can]", "[@@vox.chek]"):
            spec = INTERFACE.replace("int -> int\n", "int -> int " + attr + "\n")
            with self.subTest(attr=attr), self.assertRaises(diagnostics.Issue) as error:
                self.module(spec=spec)
            self.assertEqual((error.exception.path, error.exception.span[0][0]), ("lib.mli", 2))

    def test_selected_signature_still_checks_types(self):
        with self.assertRaisesRegex(diagnostics.Issue, "specialization"):
            report = self.module("[@@@vox.only id]\nlet id x = x", "val id : int -> int")
            module_api.declarations("lib.ml", report)

    def test_unselected_signature_is_still_mandatory(self):
        with self.assertRaises(diagnostics.Issue) as error:
            self.module(spec=INTERFACE.replace("int -> unit", "int -> int"))
        self.assertEqual(error.exception.code, "V202")

    def test_missing_selection_keeps_the_whole_file(self):
        with self.assertRaises(diagnostics.Issue):
            self.module(IMPLEMENTATION.split("\n", 1)[1])
        report = self.module("let f (x : int) = x", "val f : int -> int")
        self.assertNotIn("selection", report)
        for kind, ext, source, expected in (("module", ".cmt", "lib.ml", report),
                                            ("module-interface", ".cmti", "lib.mli", report["signature"])):
            actual = subprocess.check_output([self.build.reader, kind, source, "lib" + ext],
                                            cwd=self.build.work)
            self.assertEqual(json.loads(actual), {k: v for k, v in expected.items()
                                                   if k not in ("interfaces", "signature", "compiler")})

    def test_exported_trace_cannot_supply_a_fact(self):
        provider = self.module()
        client, _ = self.build.unit("client.ml", b"let f n = Lib.trace n")
        with self.assertRaisesRegex(diagnostics.Issue, "Lib.trace is exported but outside"):
            module_api.operations("client.ml", client, provider, machine=True)

    def test_mixed_clients_use_the_actual_interface(self):
        provider = self.module()
        client, _ = self.build.unit("client.ml", b"""[@@@vox.only f]
let print = Lib.display
let f n = if Lib.can n then Lib.step n else n""",
                                    signature=b"val print : int -> unit\nval f : int -> int")
        ops = module_api.operations("client.ml", client, provider, machine=True)
        self.assertEqual([op["name"] for op in ops], ["can", "step"])
        self.assertEqual(client["selection"]["included"], ["f"])
        next(module_api.imports(client["declarations"]))["uid"] = "changed"
        with self.assertRaisesRegex(diagnostics.Issue, "no matching declaration"):
            module_api.operations("client.ml", client, provider, machine=True)


if __name__ == "__main__":
    unittest.main()
