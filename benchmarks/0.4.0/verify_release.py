"""Verify the archived release from its tagged checkout."""
from pathlib import Path
import sys

if __name__ == "__main__":
    root = Path(__file__).resolve().parent
    sys.path.insert(0, str(root.parent))
    from verify_release import main
    main(root)
