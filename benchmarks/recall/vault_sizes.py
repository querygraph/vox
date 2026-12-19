"""Vary the number of candidates, keeping the released conversion unchanged."""
import os
from pathlib import Path
import tempfile

import vault
from bench import trials

SIZES = (512, 1024, 2048, 4096, 8192, 16384, 32768)


def main():
    vault.installed()
    sources = vault.inputs()
    driver = vault.HERE / "vault.ml"
    fixed = b"let n = 8192\n"
    if sources[driver].count(fixed) != 1:
        raise ValueError("check fixture size in vault.ml")
    sources[driver] = sources[driver].replace(
        fixed, b'let n = int_of_string (Sys.getenv "VAULT_SIZE")\n')
    with tempfile.TemporaryDirectory(prefix="vox-freeze-") as tmp:
        binary = vault.build(Path(tmp), sources)
        print("Candidates  Sparse bytes  All public bytes")
        for n in SIZES:
            os.environ["VAULT_SIZE"] = str(n)
            samples = [trials.allocation_sample([binary, "stage"], 1, "freeze-" + density,
                                                {}, [8]) for density in vault.DENSITIES]
            print(n, *samples, flush=True)


if __name__ == "__main__":
    main()
