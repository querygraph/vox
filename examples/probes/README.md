# Two arrays and one test

[The probe](probe.ml) uses the same index predicate on
integer levels and Boolean switches. The arrays need
not have the same length. A caller of `sample` can use
any index. The guard belongs on the two helpers that
actually read a value, as shown in [probe.mli](probe.mli).

From the repository root with the development `vox` on
your path, run these commands.

```sh
vox check examples/probes/probe.ml
vox model examples/probes/probe.ml --goal enabled
make vox-probes JOBS=4
```

[Try the lesson](../../GUIDE.md#can-i-write-one-guard-for-different-arrays).
Checking the first array twice lets a call reach the
second with no valid index. [The tests](check.py)
reproduce the failure with one level and no switch.
They also check both instantiations of the guard against
the same compiler declaration and [compare 39,858
answers](tests/native.ml).

[Measure 262,144 probes](../../benchmarks/programs/PROBES.md).
Compare complete coverage with missing and disabled switches.
