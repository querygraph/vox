# Check one operation of a larger library

[Timeline](timeline.mli) still exports a printer and a logger.
Its [implementation](timeline.ml) asks to verify `advance`.
Vox includes its private helper and both predicates named in
the interface. [Player](player.ml) uses the verified operation.
The [application](main.ml) also calls the printer.

[Build the program](../../GUIDE.md#can-i-check-part-of-a-library)
or run `make vox-cinema JOBS=4` in the repository environment.
The [installed checks](check.py) test the proof boundary,
replay both modules and [compare 66,355 moves](tests/native.ml)
including a wrap at the largest machine integer.

[Time the player](../../benchmarks/programs/CINEMA.md)
on valid and mixed requests.
