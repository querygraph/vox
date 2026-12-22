"""Exercise private project preparation without any installed compiler or prover."""
from concurrent.futures import ThreadPoolExecutor
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import author
import capture
import module_build
import module_project
import module_tools
import parallel_runtime
import project_reader
import replay


class Reader(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory(prefix="vox-test-")
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        self.inputs = {Path("vox/reader.ml"): b"original"}
        self.driver = capture.identity(capture.fingerprint(self.inputs))

        def create(root, jobs):
            self.assertEqual((root / "vox/reader.ml").read_bytes(), b"original")
            self.assertEqual(jobs, 4)
            tool = root / "inspect.bc"
            tool.write_bytes(b"reader")
            return tool

        for target, name, kwargs in ((capture, "inputs", dict(return_value=self.inputs.copy())),
                                     (module_build, "reader", dict(side_effect=create))):
            active = patch.object(target, name, **kwargs)
            self.addCleanup(active.stop)
            active.start()

    def test_toolchain_groups(self):
        paths = [self.root / str(i) for i in range(11)]
        for i, f in enumerate(paths):
            f.write_bytes(bytes((i,)) * (i * 110_003))
        with ThreadPoolExecutor(max_workers=4) as pool:
            for group in (paths, paths[:2], []):
                expected = {str(p): capture.digest(p.read_bytes()) for p in group}
                for jobs in (1, 2, 4):
                    self.assertEqual(module_tools.digests(group, pool, jobs), expected)
            last = paths[-1]
            stamp = last.stat()
            last.write_bytes(b"X" * stamp.st_size)
            os.utime(last, ns=(stamp.st_atime_ns, stamp.st_mtime_ns))
            after = module_tools.digests(paths, pool, 4)
            self.assertEqual(after[str(last)], capture.digest(last.read_bytes()))
            last.unlink()
            with self.assertRaises(FileNotFoundError):
                module_tools.digests(paths, pool, 4)

    def test_shared_buffer(self):
        path = self.root / "part"
        block = memoryview(bytearray(7))
        for data in (b"", b"x", bytes(range(7)), bytes(range(23)), b"same", b"size"):
            path.write_bytes(data)
            self.assertEqual(capture.digest(data), capture.file_digest(path, block))
            self.assertEqual(capture.digest(data), capture.file_digest(path))
        with self.assertRaisesRegex(ValueError, "nonempty"):
            capture.file_digest(path, block[:0])
        path.unlink()
        with self.assertRaises(FileNotFoundError):
            capture.file_digest(path, block)

    def test_streamed_identity(self):
        files = {Path("vox/config"): self.root / "a", Path("aurox/a.ml"): self.root / "b"}
        for index, path in enumerate(files.values()):
            path.write_bytes(bytes((index,)) * (512 * 1024 + 3))

        def read_all(read=Path.read_bytes):
            return {name: read(path) for name, path in files.items()}

        capture.inputs.side_effect = read_all
        expected = capture.identity(capture.fingerprint(read_all()))
        self.assertEqual(capture.input_identity(), expected)
        path = files[Path("aurox/a.ml")]
        stamp = path.stat()
        path.write_bytes(b"x" * stamp.st_size)
        os.utime(path, ns=(stamp.st_atime_ns, stamp.st_mtime_ns))
        self.assertNotEqual(capture.input_identity(), expected)
        self.assertEqual(capture.input_identity(), capture.identity(capture.fingerprint(read_all())))

    def test_scope(self):
        for n in (0, 1):
            with project_reader.prepare(n, self.driver, 4) as shared:
                self.assertIsNone(shared)
        module_build.reader.assert_not_called()
        with self.assertRaisesRegex(ValueError, "driver inputs"):
            with project_reader.prepare(3, "old", 4):
                self.fail()
        with project_reader.prepare(5, self.driver, 4) as shared:
            shared.validate(self.inputs)
            with self.assertRaisesRegex(ValueError, "driver inputs"):
                shared.validate({})
        self.assertFalse(shared.tool.exists())
        module_build.reader.assert_called_once()

    def test_editor_refreshes_on_a_toolchain_change(self):
        session = project_reader.Session()
        self.addCleanup(session.close)
        key = dict(driver=self.driver, toolchain={"compiler": "first"})
        first = session.get(key, 4)
        self.assertIs(session.get(dict(key, sources={"x": "edit"}), 4), first)
        changed = session.get(dict(key, toolchain={"compiler": "second"}), 4)
        self.assertIsNot(changed, first)
        self.assertFalse(first.tool.exists())
        self.assertEqual(module_build.reader.call_count, 2)
        session.close()
        self.assertFalse(changed.tool.exists())

    def test_editor_rejects_a_changed_reader_and_recovers(self):
        session = project_reader.Session()
        self.addCleanup(session.close)
        key = dict(driver=self.driver, toolchain={})
        first = session.get(key, 4)
        stamp = first.tool.stat()
        first.tool.write_bytes(b"broken")
        os.utime(first.tool, ns=(stamp.st_atime_ns, stamp.st_mtime_ns))
        with self.assertRaisesRegex(ValueError, "changed project reader"):
            session.get(key, 4)
        self.assertFalse(first.tool.exists())
        self.assertEqual(session.get(key, 4).tool.read_bytes(), b"reader")
        with self.assertRaisesRegex(ValueError, "driver inputs"):
            session.get(dict(key, driver="unknown"), 4)

    def test_change_during_compilation(self):
        file = self.root / "hello.ml"
        file.write_text("let hello a = a")
        with project_reader.prepare(2, self.driver, 4) as shared:
            def replace(*args, **kwargs):
                # A stamp alone would miss this edit.
                before = shared.tool.stat()
                shared.tool.write_bytes(b"broken")
                os.utime(shared.tool, ns=(before.st_atime_ns, before.st_mtime_ns))
                return {}, {}

            with patch.object(module_project.Project, "compile", side_effect=replace), \
                    patch.object(replay, "kernel_run") as kernel:
                with self.assertRaisesRegex(ValueError, "changed project reader"):
                    author.prove(module_project.Project(file), self.root / "proof", 2, shared=shared)
                kernel.assert_not_called()
        self.assertFalse(shared.tool.exists())

    def test_runtime(self):
        original = {"code": {"unit": "Example"}}, {"object": b"immutable"}
        with project_reader.prepare(9, self.driver, 4) as shared, \
                patch.object(parallel_runtime, "build", return_value=original) as runtime:
            runtime.assert_not_called()
            with ThreadPoolExecutor(max_workers=4) as pool:
                copies = list(pool.map(lambda _: shared.parallel(self.root, 1), range(9)))
            runtime.assert_called_once_with(self.root, self.inputs, shared.tool, 1)
            report, objects = copies.pop()
            report["code"].clear()
            objects.clear()
            self.assertEqual(copies, [original] * 8)
            self.assertEqual(shared.parallel(self.root, 1), original)
            self.assertEqual(original[0]["code"]["unit"], "Example")


if __name__ == "__main__":
    unittest.main()
