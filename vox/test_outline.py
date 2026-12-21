"""Test the editor protocol independently of VS Code."""
from pathlib import Path
import shlex
import tempfile
import unittest

from diagnostics import Issue
from module_project import Project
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
            self.assertEqual(result["using"], "base.ml")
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

    def test_remote_argument_boundaries(self):
        args = ["docker", "exec", "-i", "tools", "sh", "-c", "echo 'a b'\ncat", "vox", "a $b"]
        request = ssh_runner.command("build.host", args)
        self.assertEqual(request[-2], "build.host")
        self.assertEqual(shlex.split(request[-1]), args)
        with self.assertRaises(ValueError):
            ssh_runner.command("-oProxyCommand=example", args)


if __name__ == "__main__":
    unittest.main()
