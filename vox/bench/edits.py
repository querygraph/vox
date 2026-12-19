"""Small, equivalent proof edits solely for the controlled comparison."""

from units import replace_once


def variants(backend, source):
    """Add one internal helper. The three public Lean claims and the two
    AnTT claims keep their reviewed types across all edits."""
    text = source.decode()
    lean = backend == "lean"
    start = text.index("theorem count_ok " if lean else "count_ok :")
    end = text.index("\n\n", start)
    proof = text[start:end]
    if lean:
        signature = proof.split(":= by", 1)[0]
        wrapper = signature + ":=\n  count_impl M A n g ha hn hg gm"
        edit = "Nat.le_trans hn ha", "Nat.le_trans (Nat.le_trans hn (Nat.le_refl A)) ha"
        reorder = "(ha : A ≤ M) (hn : n ≤ A)", "(hn : n ≤ A) (ha : A ≤ M)"
        args = "ha hn hg gm", "hn ha hg gm"
    else:
        signature = proof.split("\ncount_ok ", 1)[0]
        wrapper = signature + "\ncount_ok m a n g am na pos gm = count_impl m a n g am na pos gm"
        edit = "le_trans na am", "le_trans (le_trans na (le_refl a)) am"
        reorder = "a ≤ m → n ≤ a", "n ≤ a → a ≤ m"
        args = "am na pos gm", "na am pos gm"

    def build(helper, client):
        return (text[:start] + helper + "\n\n" + client + text[end:]).encode()

    helper = proof.replace("count_ok", "count_impl")
    body = replace_once(backend, helper, *edit)
    changed = replace_once(backend, body, *reorder)
    if not lean:
        # AnTT repeats the binders in each clause of the definition.
        if changed.count(args[0]) != 2:
            raise ValueError("check count_impl clauses")
        changed = changed.replace(*args)
    prefix, call = wrapper.rsplit("count_impl", 1)
    client = prefix + "count_impl" + replace_once(backend, call, *args)
    return {
        "original": source,
        "clean": build(helper, wrapper),
        "body": build(body, wrapper),
        "interface": build(changed, client),
    }
