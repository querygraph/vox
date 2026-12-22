"""The bundled verifier must fail closed before executing unchecked inputs."""
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import portable
import replay


class Portable(unittest.TestCase):
    def test_missing_docker(self):
        with patch("shutil.which", return_value=None):
            with self.assertRaisesRegex(RuntimeError, "Docker"):
                portable.docker_command()

    def test_unresponsive_docker_cannot_claim_success(self):
        with patch("subprocess.run", side_effect=subprocess.TimeoutExpired("docker", 20)) as launch:
            with self.assertRaisesRegex(RuntimeError, "20 seconds.*docker version"):
                portable.inspect(["docker"])
            self.assertEqual(launch.call_args.kwargs["timeout"], 20)
            with patch.object(portable, "docker_command", return_value=["docker"]), \
                    patch.object(portable, "inspect", return_value=None), \
                    patch.object(portable, "checked_image", return_value=b"checked"):
                with self.assertRaisesRegex(RuntimeError, "120 seconds.*docker version"):
                    portable.command()
                self.assertEqual(launch.call_args.kwargs["timeout"], 120)

    def test_no_implicit_remote(self):
        with patch.dict(os.environ, {"DOCKER_HOST": "ssh://other-host"}, clear=True), \
                patch("shutil.which", return_value="/bin/docker"), patch("subprocess.run") as launch:
            with self.assertRaisesRegex(RuntimeError, "local Docker"):
                portable.docker_command()
            launch.assert_not_called()

    def test_context_is_pinned_to_a_local_socket(self):
        with patch.dict(os.environ, {"DOCKER_CONTEXT": "work"}, clear=True), \
                patch("shutil.which", return_value="/bin/docker"), patch("subprocess.run") as launch:
            def context(value):
                launch.return_value = subprocess.CompletedProcess([], 0, value, "")
            context("tcp://other-machine:2375")
            with self.assertRaisesRegex(RuntimeError, "local Docker"):
                portable.docker_command()
            context("unix:///run/docker.sock\n")
            self.assertEqual(portable.docker_command(), ["/bin/docker", "--host", "unix:///run/docker.sock"])

    def test_archive_mismatch(self):
        with tempfile.TemporaryDirectory() as temp, patch("subprocess.run") as launch:
            path = Path(temp) / portable.ARCHIVE
            with patch.dict(os.environ, {portable.IMAGE: str(path)}):
                path.write_bytes(b"changed")
                with self.assertRaisesRegex(ValueError, "size"):
                    portable.identity()
                with patch.dict(portable.PIN["files"][portable.ARCHIVE], size=7):
                    for f in (portable.identity, portable.library):
                        with self.assertRaisesRegex(ValueError, "SHA-256"):
                            f()
            launch.assert_not_called()

    def test_wrong_image_or_configuration(self):
        config = dict(Env=["PATH=/antt/bin:/bin", "HOME=/tmp"], WorkingDir="/tmp")
        image = dict(Id="sha256:" + "f" * 64, Architecture="amd64", Os="linux",
                     RootFS=dict(Layers=["sha256:" + portable.PIN["layer"]]), Config=config)
        with patch("subprocess.run") as launch:
            def inspect(**changes):
                data = json.dumps([{**image, **changes}])
                launch.return_value = subprocess.CompletedProcess([], 0, data, "")
                return portable.inspect(["docker"])
            self.assertEqual(inspect(), image["Id"])
            for changes in (dict(Architecture="arm64"), dict(RootFS=dict(Layers=["sha256:bad"])),
                            dict(Id="some:tag"), dict(Os="other"),
                            *(dict(Config=dict(config, **c)) for c in (
                                dict(Entrypoint=["false"]), dict(Env=["PATH=/other"]),
                                dict(Volumes={"/data": {}}), dict(WorkingDir="/")))):
                with self.subTest(changes=changes), self.assertRaises(ValueError):
                    inspect(**changes)

    def test_verified_load_only_on_miss(self):
        with patch.dict(os.environ, {portable.IMAGE: "/bundle"}), \
                patch.object(portable, "docker_command", return_value=["docker"]), \
                patch.object(portable, "inspect", side_effect=[None, "image", "image"]), \
                patch.object(portable, "checked_image", return_value=b"checked"), \
                patch("subprocess.run", return_value=subprocess.CompletedProcess([], 0)) as load:
            repo, cmd, front, core = replay.antt_tools()
            self.assertIsNone(repo)
            self.assertEqual((front, core), portable.BINARIES)
            self.assertEqual(cmd, portable.command())
            self.assertIn("--pull=never", cmd)
            self.assertEqual(cmd[cmd.index("--network") + 1], "none")
            self.assertEqual(cmd[-1], "image")
            self.assertIn("--rm", cmd)
            self.assertIn("--read-only", cmd)
            self.assertEqual(load.call_count, 1)
            self.assertEqual(load.call_args.kwargs["input"], b"checked")


if __name__ == "__main__":
    unittest.main()
