"""Copy the Guide's independent library modules into an ordinary project."""
import argparse
import json
from pathlib import Path
import shutil

HERE = Path(__file__).resolve().parent
SOURCES = (
    "programs/shapes", "programs/signals",
    "circuit/circuit", "circuit/polarity",
    "bounds/arrays", "bounds/choice", "bounds/counter", "bounds/cursor",
    "parallel/pair", "parallel/samples",
    "arithmetic/adjust", "arithmetic/share", "arithmetic/window",
    "station/fan", "station/lamp", "station/sensor", "station/wire",
    "data/channel", "data/pack",
    "optional/cell", "optional/lookup", "optional/readings",
    "contracts/counts", "contracts/index", "contracts/rate",
    "dispatch/catalog", "dispatch/dispatch", "dispatch/shelf",
    "records/badge", "album/album", "pipeline/pipeline",
    "columns/columns", "inbox/inbox", "timers/timers",
    "pools/batches", "duals/duals", "teams/roster", "settings/decoder",
    "sensors/gauge", "sensors/survey", "bands/band", "quotas/quota",
    "inventory/bins", "pixels/rgb",
)
USING = dict(circuit="polarity", fan="wire", lamp="wire", catalog="shelf",
             dispatch="shelf", roster="badge", survey="gauge")


def assemble(folder):
    # Make a new directory. In particular, never replace edited proofs.
    folder.mkdir()
    targets = []
    for name in SOURCES:
        source = (HERE.parent / name).with_suffix(".ml")
        provider = USING.get(source.stem)
        targets.append(dict(file=source.name, using=provider + ".ml") if provider else source.name)
        for ext in (".ml", ".mli", ".antt"):
            file = source.with_suffix(ext)
            if ext != ".ml" and not file.exists():
                continue
            dest = folder / file.name
            if dest.exists():
                raise ValueError("duplicate source " + file.name)
            shutil.copyfile(file, dest)
    (folder / "vox.project.json").write_text(json.dumps(dict(modules=targets), indent=2) + "\n")
    shutil.copyfile(HERE / "main.ml", folder / "main.ml")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path, help="directory to create")
    try:
        assemble(parser.parse_args().folder)
    except (ValueError, OSError) as error:
        parser.error(str(error))
