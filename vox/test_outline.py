"""Test the editor protocol independently of VS Code."""
from pathlib import Path
import shlex
import tempfile
import unittest

from diagnostics import Issue
from module_project import Project
import doctor
import module_cache
import outline
import ssh_runner


class Functions(unittest.TestCase):
    def test_locations_and_nested_definitions(self):
        with tempfile.TemporaryDirectory() as root:
            file = Path(root) / "sound.ml"
            source = """(* 🙂 let ghost _ = 4 *)
let message = {q|let fake x = x|q}
let clip n =
  let inner x = x in inner n
let rec first = function [] -> None | x::_ -> Some x
let () = print_endline message
"""
            file.write_text(source)
            manifest = Path(root) / "vox.project.json"
            manifest.write_text('{"modules":[{"file":"sound.ml","using":"base.ml"}]}')
            result = outline.read(file)
            self.assertFalse(result["proof"])
            self.assertEqual(result["using"], ["base.ml"])
            rows = result["functions"]
            self.assertEqual([r["name"] for r in rows], ["clip", "first"])
            for row in rows:
                start, end = row["nameBytes"]
                self.assertEqual(source.encode()[start:end].decode(), row["name"])
            file.write_text("let a b = (")
            with self.assertRaises(Issue):
                outline.read(file)

    def test_cache_names_the_selection(self):
        def key(name):
            return module_cache.key_for(Project(Path("radio.ml"), only=name), 8, {}, {})
        self.assertNotIn("only", key(None))
        self.assertNotEqual(key("limit"), key("helper"))
        self.assertNotEqual(key("limit"), key(None))

    def test_local_settings_do_not_mix_transports(self):
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            tools = home / ".config/vox/tools.json"
            tools.parent.mkdir(parents=True)
            tools.write_text('{"ANTT_CONTAINER":"local","ANTT":"front","ANTT_CORE":"core"}')
            output = home / "output"
            env = dict(RATTLE="/checkout")
            doctor.local_settings(output, home, env)
            self.assertEqual(env, dict(RATTLE="/checkout", ANTT_CONTAINER="local",
                                       ANTT="front", ANTT_CORE="core"))
            env = dict(ANTT_SSH="elsewhere")
            doctor.local_settings(output, home, env)
            self.assertEqual(env, dict(ANTT_SSH="elsewhere"))
            output.mkdir()
            settings = output / "tools.json"
            settings.write_text('{"ANTT_SSH":"unknown","ANTT_DOCKER":"/not/a/tool"}')
            env = {}
            doctor.local_settings(output, home, env)
            self.assertEqual(env, {})
            settings.write_text('{"ANTT_CONTAINER":"chosen","ANTT_DOCKER":"ignored"}')
            doctor.local_settings(output, home, env)
            self.assertEqual(env, dict(ANTT_CONTAINER="chosen"))

    def test_compiler_and_dune_use_the_same_switch(self):
        with tempfile.TemporaryDirectory() as temp:
            prefix = Path(temp) / "5.4.0+ox"
            (prefix / ".opam-switch").mkdir(parents=True)
            compiler = prefix / "bin/ocamlopt.opt"
            env = dict(OPAM_SWITCH_PREFIX="/old", OPAMSWITCH="5.5.1",
                       OCAMLPATH="/old/lib:/other/aurox", OCAMLLIB="/old/lib/ocaml")
            doctor.align_switch(env, compiler)
            self.assertEqual(env, dict(OPAM_SWITCH_PREFIX=str(prefix), OCAMLPATH="/other/aurox"))
            doctor.align_switch(env, compiler)
            self.assertEqual(env["OCAMLPATH"], "/other/aurox")

    def test_remote_argument_boundaries(self):
        args = ["docker", "exec", "-i", "tools", "sh", "-c", "echo 'a b'\ncat", "vox", "a $b"]
        request = ssh_runner.command("build.host", args)
        self.assertEqual(request[-2], "build.host")
        self.assertEqual(shlex.split(request[-1]), args)
        with self.assertRaises(ValueError):
            ssh_runner.command("-oProxyCommand=example", args)


if __name__ == "__main__":
    unittest.main()
