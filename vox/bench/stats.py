"""Compare repeated trials in matching rounds. B/A below one favours B."""
from statistics import median


def paired(a, b):
    if not a or len(a) != len(b):
        raise ValueError("expected a nonempty paired series")
    return {
        "a": {"min": min(a), "median": median(a)},
        "b": {"min": min(b), "median": median(b)},
        "ratio": median(y / x for x, y in zip(a, b)) if all(a) else None,
    }
