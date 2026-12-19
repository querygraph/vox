# Ordered recall with TypeSec

Which note comes first when some matches are secret? Ask for one result
from A (secret), B (internal) and C (public), in that order, at an internal
clearance. Both B and C qualify. Taking one candidate first produces an
empty answer and reveals the presence of A. This example returns B, even
if a worker decides C first or A disappears.

## Run it

Use the [Vox development switch](../../GUIDE.md#build-and-run-vox). From
the Vox root, clone TypeSec if you don't already have it.

```sh
git clone https://github.com/querygraph/typesec.git ../typesec
make vox-typesec TYPESEC=../typesec
```

The target installs Aurox in a temporary prefix. It reads
[the generated module from TypeSec](https://github.com/querygraph/typesec/blob/6ba64579cceea250aad82f185971285736a59887/oxcaml/memory/verified.ml)
from Git at that exact revision, checks its SHA-256 and compiles it with
[recall.ml](recall.ml). Local edits in TypeSec stay out of the build.
No vault, index or live user records are needed.

```text
512 policy cases, 2048 controls, 18432 ordered prefixes. Limit one returns B with or without A.
```

[The test](test_recall.ml) checks the generated decision functions against
an independent predicate for every combination of four labels, four
clearances and five Boolean facts. A row can be outside the space,
quarantined, invalid, expired, denied by purpose or above clearance.
Search suppresses above-clearance matches even when a direct lookup
would permit a redacted stub.

The test then takes every visibility mask for zero to seven rows. For
each limit from zero through one more than the row count it compares
three answers. A sequential list operation gives the specification.
A single-domain search on just the visible rows gives the control.
Searches on all rows use one, two or eight requested domains and three
grains. The test also runs the broken order of operations on A, B and C.

## Replay the library claim

With the [proof tools](../../GUIDE.md#replay-a-proof-from-source) available,
run these commands in the Vox tree.

```sh
make vox-ordered JOBS=8
vox explain Aurox.Ordered.filter_map
vox explain search_hidden
```

[The proof](../../vox/proofs/Selection.antt) concerns [the ordered
collector](../../aurox/ordered.ml). Given total, deterministic decisions
and the initializer contract, it returns the requested prefix of the
visible results in their original order. Inserting any number of
suppressed decisions leaves every such answer unchanged. A limit of
zero still evaluates every decision. The proof excludes failing
decisions. The initializer's separate failure rule still applies.

The caller must keep the snapshot, ordering and decisions of existing
rows fixed. This example tests the generated policy and the adapter.
Vox does not establish the correctness of the policy, the ranking of
matches, completeness of the index, timing or log confidentiality.
