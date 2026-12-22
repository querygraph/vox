# Can I verify one function in an existing file?

[The radio program](radio.ml) contains a pure volume
control, command-line parsing and printing. The declaration
`[@@@vox.only limit]` requests a check of the control
and its dependencies. The printer and startup code are
outside the proof.

[Walk through the example](../../GUIDE.md#can-i-check-one-function-in-an-existing-file)
or run `make vox-radio JOBS=4` in the repository
environment. The [installed checks](check.py) compare
the native objects with a normal build, test the source
selection, run the original program and compare [10,003
volumes](tests/native.ml) with an independent rule.

[Measure the volume control](../../benchmarks/programs/RADIO.md)
on ordinary requests and on values outside its range.
