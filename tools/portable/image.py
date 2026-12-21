"""Write a Docker load archive with one layer and a content-addressed tag."""
import argparse
from pathlib import Path

from artifacts import SOURCES, archive, compress, digest, encode
from checker import checker
from linux import debian


def build(inputs, binaries, rattle, rust, cargo, output):
    tools, programs = checker(inputs, binaries, rattle, rust, cargo)
    system, commands, links, sources = debian(inputs)
    layer = archive({**tools, **system}, programs | commands, links)
    diff = digest(layer)
    tag = "vox-antt:" + diff[:20]
    config = encode(dict(
        architecture="amd64", os="linux", rootfs=dict(type="layers", diff_ids=["sha256:" + diff]),
        history=[dict(created_by="Vox portable AnTT")],
        config=dict(User="10001:10001", WorkingDir="/tmp", Cmd=["antt", "--help"],
                    Env=["PATH=/antt/bin:/bin", "HOME=/tmp"],
                    Labels={"org.opencontainers.image.source": "https://github.com/querygraph/vox",
                            "org.opencontainers.image.title": "AnTT for Vox",
                            "org.vox.rattle": SOURCES["rattle"]})))
    name = digest(config) + ".json"
    manifest = encode([dict(Config=name, RepoTags=[tag], Layers=[diff + "/layer.tar"])])
    image = compress(archive({name: config, "manifest.json": manifest, diff + "/layer.tar": layer}))
    output.mkdir(parents=True, exist_ok=True)
    files = {"vox-antt-linux-amd64.tar.gz": image, "vox-antt-debian-sources.tar": sources}
    for leaf, data in files.items():
        (output / leaf).write_bytes(data)
    print("tag", tag, "layer", diff, "config", digest(config))
    for leaf, data in files.items():
        print(leaf, len(data), digest(data))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("inputs", "binaries", "rattle", "rust", "output"):
        parser.add_argument("--" + name, type=Path, required=True)
    parser.add_argument("--cargo", type=Path, default=Path.home() / ".cargo/registry/cache")
    build(**vars(parser.parse_args()))
