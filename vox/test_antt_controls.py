"""Exercise all worker partitions against controlled process exits."""
from pathlib import Path
import io
import os
import subprocess
import tarfile
import tempfile
import unittest


# Only the process exit statuses and exact diagnostic matches are under
# test. The release checks also run every case with the real AnTT tools.
STUB = r'''#!/bin/sh
set -eu
step() {
  echo "ran $1"
  if test "${FAIL:-}" = "$1"; then exit 27; fi
  if test "${ACCEPT:-}" = "$1"; then exit 0; fi
}
case "$1" in
  check)
    case "$*" in
      *smoke/src)
        if grep -q 'ok = on' smoke/src/Lib.antt; then step valid; exit 0; fi
        step mismatch
        echo 'TypeMismatch: expected type Bit'
        exit 1 ;;
      *invalid/src)
        if grep -q 'ok = ?' invalid/src/Lib.antt; then
          step hole
          echo '1 with holes (1 hole)'
        else
          step axiom
          echo 'AxiomNotAccepted: this check does not accept the axiom `negative.forge`'
        fi
        exit 1 ;;
      *) step elaborate ;;
    esac ;;
  --kernel)
    test "$2" = both || exit 3
    case "$ANTT_CACHE_DIR" in
      */hole/*) step core-hole; echo 'says that its module has holes'; exit 1 ;;
      */axiom/*) step core-axiom; echo 'does not name them: "negative.forge"'; exit 1 ;;
      *) step replay; echo passed ;;
    esac ;;
  *) exit 8 ;;
esac
'''


class Controls(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.dir = Path(tmp.name)
        self.script = Path(__file__).with_name("antt.sh").read_text()
        for name, source in (("tool", STUB), ("uname", "#!/bin/sh\necho Linux x86_64\n"),
                             ("sha256sum", "#!/bin/sh\ncksum \"$@\"\n")):
            path = self.dir / name
            path.write_text(source)
            path.chmod(0o755)
        data = io.BytesIO()
        with tarfile.open(fileobj=data, mode="w") as tar:
            tar.addfile(tarfile.TarInfo("fixture"))
        self.payload = data.getvalue()

    def invoke(self, jobs, **controls):
        env = dict(os.environ, PATH=str(self.dir) + os.pathsep + os.environ["PATH"], **controls)
        tool = self.dir / "tool"
        return subprocess.run(["sh", "-c", self.script, "vox", tool, tool, str(jobs)],
                              env=env, input=self.payload, capture_output=True, timeout=15)

    def test_diagnostics_in_order(self):
        expected = self.invoke(1)
        self.assertEqual(expected.returncode, 0, expected)
        self.assertEqual(expected.stdout.count(b"rejected hole\n"), 1)
        self.assertEqual(expected.stdout.count(b"rejected axiom\n"), 1)
        self.assertTrue(expected.stdout.endswith(b"ran replay\npassed\n"))
        for jobs in (2, 3, 4, 8):
            with self.subTest(jobs=jobs):
                observed = self.invoke(jobs)
                self.assertEqual(observed.returncode, 0, observed)
                self.assertEqual(observed.stdout, expected.stdout)

    def test_no_failed_child_can_publish(self):
        negatives = ("mismatch", "hole", "core-hole", "axiom", "core-axiom")
        for jobs in (1, 2, 3, 4):
            for step in ("valid", *negatives, "elaborate", "replay"):
                with self.subTest(jobs=jobs, step=step):
                    case = {"ACCEPT": step} if step in negatives else {"FAIL": step}
                    result = self.invoke(jobs, **case)
                    self.assertNotEqual(result.returncode, 0, result)
                    self.assertNotIn(b"----- Vox kernel replay -----", result.stdout)


if __name__ == "__main__":
    unittest.main()
