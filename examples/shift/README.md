# The first available ticket

[Read the chapter](../../GUIDE.md#when-does-the-guard-run).
From an environment with `vox` on the path and AnTT configured,
open this directory and run the example.

```sh
vox model shift.ml --goal select
vox prove shift.ml --out checked
vox verify --module shift.ml checked
ocamlopt -I checked checked/shift.cmx main.ml -o next
./next
```

The answer is Ari. Both the fast scan and the complete
collection have to return the first eligible ticket. The
[interface](shift.mli) also requires a ticket to exist
before the program can ask about its release status.

Try deleting the first branch of `select`. A vacancy would
still return `None`. The new code would also call `released`
on a vacancy. `vox check shift.ml` rejects that call.

[Shift](shift.ml) and [its two laws](shift.antt) cover job
selection on a single immutable list. The [native test](tests/native.ml)
compares the two programs with an independent filter. The
[parallel timing driver](../../benchmarks/programs/shifts.ml)
assigns whole lists to workers and checks every selected ticket.
Those clients are ordinary OxCaml.

Run `make vox-shift JOBS=4` at the repository root to try an
installed copy, including the negative cases and native tests.

[Compare the two searches](../../benchmarks/programs/GUARDS.md).
Both clients choose the same job. Only the client that
collects all eligible jobs has to visit the entire queue.
