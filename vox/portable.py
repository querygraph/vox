"""Run the reviewed AnTT pair in a fresh, local, offline Docker container."""
import io
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tarfile

from capture import digest, file_digest
import policy

PIN = json.loads(Path(__file__).with_name("portable.json").read_bytes())
ARCHIVE = "vox-antt-linux-amd64.tar.gz"
TAG = "vox-antt:" + PIN["layer"][:20]
BINARIES = ("/antt/bin/antt", "/antt/bin/antt-core")
IMAGE = "VOX_ANTT_IMAGE"


def active():
    return bool(os.environ.get(IMAGE))


def checked_image(*, data=False):
    path = Path(os.environ[IMAGE])
    if not path.is_absolute():
        raise ValueError(f"{IMAGE} must name an absolute path to {ARCHIVE}")
    expected = PIN["files"][ARCHIVE]
    if PIN["rattle"] != policy.RATTLE or path.stat().st_size != expected["size"]:
        raise ValueError("wrong AnTT bundle version or size")
    raw = path.read_bytes() if data else None
    if (digest(raw) if data else file_digest(path)) != expected["sha256"]:
        raise ValueError("wrong SHA-256 for the AnTT image")
    return raw


def identity():
    # Reuse depends on the actual image bytes. Never start Docker for a
    # cache hit. A new proof must also report these hashes from inside it.
    checked_image()
    names = [f"{PIN['executables'][Path(p).name]}  {p}" for p in BINARIES]
    return names, PIN["library"]


def library():
    """Read only the original Git archive. Never extract an image on the host."""
    raw = checked_image(data=True)
    with tarfile.open(fileobj=io.BytesIO(raw), mode="r|gz") as image:
        for item in image:
            if item.name != PIN["layer"] + "/layer.tar":
                continue
            with tarfile.open(fileobj=image.extractfile(item), mode="r|") as layer:
                for entry in layer:
                    if entry.name == "antt/library.tar":
                        content = layer.extractfile(entry).read()
                        if digest(content) != PIN["library"]:
                            raise ValueError("wrong AnTT library digest")
                        return content
    raise ValueError("missing AnTT standard library in " + ARCHIVE)


def setup_request(args, *, timeout=20, **options):
    # A dead socket can accept a connection and then never answer.
    # Bound only daemon setup. Proof time depends on the actual claim.
    try:
        return subprocess.run(args, timeout=timeout, **options)
    except subprocess.TimeoutExpired:
        raise RuntimeError(f"Docker did not respond within {timeout} seconds. "
                           "Check 'docker version' and wait for the local engine to be ready.") from None


def docker_command():
    """Resolve once to a local socket, even if the current context changes."""
    docker = shutil.which("docker")
    if not docker:
        raise RuntimeError("Install Docker Desktop or Docker Engine and start it to verify with Vox.")
    host = os.environ.get("DOCKER_HOST")
    if not host or os.environ.get("DOCKER_CONTEXT"):
        result = setup_request([docker, "context", "inspect", "--format", "{{.Endpoints.docker.Host}}"],
                               stdin=subprocess.DEVNULL, capture_output=True, text=True)
        if result.returncode:
            raise RuntimeError("Choose a local Docker context. " + result.stderr.strip())
        host = result.stdout.strip()
    if not host.startswith("unix:///"):
        raise RuntimeError("Vox needs a local Docker socket. Choose a local context or configure a proof host explicitly.")
    return [docker, "--host", host]


def inspect(command):
    result = setup_request([*command, "image", "inspect", TAG], stdin=subprocess.DEVNULL,
                           capture_output=True, text=True)
    if result.returncode:
        reason = result.stderr.strip()
        if "No such image" in reason or "No such object" in reason:
            return None
        raise RuntimeError("Start Docker and check the current local context. " + reason)
    image, = json.loads(result.stdout)
    config = image["Config"]
    if (image["Os"] != "linux" or image["Architecture"] != "amd64"
            or image["RootFS"]["Layers"] != ["sha256:" + PIN["layer"]]
            or not re.fullmatch(r"sha256:[0-9a-f]{64}", image["Id"])
            or config.get("Entrypoint") or config.get("Volumes")
            or config.get("Env") != ["PATH=/antt/bin:/bin", "HOME=/tmp"]
            or config.get("WorkingDir") != "/tmp"):
        raise ValueError("unexpected existing Docker image " + TAG + ". Check its identity before retrying.")
    return image["Id"]


def command():
    command = docker_command()
    image = inspect(command)
    if image is None:
        # Load the bytes that were checked. Do not ask Docker to reopen a
        # mutable file, resolve a registry tag or pull an image from a network.
        load = setup_request([*command, "image", "load", "--quiet"], timeout=120,
                             input=checked_image(data=True), capture_output=True)
        if load.returncode:
            raise RuntimeError("Could not load the Vox checker. " + load.stderr.decode(errors="replace"))
        image = inspect(command)
        if not image:
            raise RuntimeError("Docker did not load " + TAG)
    return [*command, "run", "--rm", "-i", "--platform", "linux/amd64", "--pull=never",
            "--user", "10001:10001", "--init", "--network", "none", "--read-only",
            "--security-opt", "no-new-privileges", "--cap-drop", "ALL",
            "--tmpfs", "/tmp:rw,nosuid,nodev,mode=1777", image]
