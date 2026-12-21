"""Send the Linux proof command as one quoted SSH argument, keeping stdin for the archive."""
import os
import re
import shlex
import sys


def command(host, args):
    if not re.fullmatch(r"[A-Za-z0-9_][A-Za-z0-9_.@-]*", host):
        raise ValueError("ANTT_SSH must name a host or SSH alias")
    return ["ssh", "-T", "-o", "BatchMode=yes", "-o", "StrictHostKeyChecking=yes",
            "-o", "ConnectTimeout=10", "-o", "ServerAliveInterval=20", host, shlex.join(args)]


if __name__ == "__main__":
    os.execvp("ssh", command(sys.argv[1], sys.argv[2:]))
