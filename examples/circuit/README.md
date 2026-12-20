# Check a client against a replaceable operation

Use the [development command](../../README.md#verify-a-module-of-your-own)
and [AnTT tools](../../GUIDE.md#configure-antt-once).
The [walkthrough](../../GUIDE.md#a-proof-that-survives-a-change-of-library)
starts with an empty directory. To use the files here, begin
at the repository root.

```sh
set -eu
export PATH="$PWD/aurox:$PATH"
work=$(mktemp -d "${TMPDIR:-/tmp}/vox-wire.XXXXXXXX")
cp examples/circuit/*.ml examples/circuit/*.mli examples/circuit/*.antt "$work/"
cp examples/circuit/automatic/*.ml examples/circuit/automatic/*.mli "$work/"
cd "$work"
vox prove wave.ml --using bits.ml --out wave
vox prove polarity.ml --out provider
vox model circuit.ml --using polarity.ml
vox prove circuit.ml --using polarity.ml --out checked -j 4
vox verify --module circuit.ml --using polarity.ml checked
ocamlfind ocamlopt -O3 -package aurox -linkpkg -I checked \
  checked/polarity.cmx checked/circuit.cmx main.ml -o run
./run
cd -
```

- [Wave](automatic/wave.ml) proves a four-case property using two
  of three operations in [Bits](automatic/bits.mli). No AnTT file
  is required.
- [Polarity](polarity.ml) and its [law](polarity.antt) supply an
  operation that cancels itself. An adapter may invert or retain
  a bit. Replacing it with a constant fails the proof.
- [Circuit](circuit.ml) calls that operation on the outward
  and return legs. Its [proof](circuit.antt) assumes a conversion
  function and cancellation. Each recursive step descends to a
  shorter route. The proof holds for every finite route.
- [The native driver](main.ml) tests 8,190 examples with the
  exact provider and caller objects. The mathematical proof
  assumes the compiler, translation, terminating immutable inputs
  and sufficient resources. It does not verify the driver.

For the short build path use `make -C examples/circuit run` from the
repository root. The rule uses `vox build` to check or reuse both
modules, then links them and runs the test. Local entries under
`_build/vox` bind the source code, signature, proof, driver, compiler
and prover. Treat the store as trusted local build output. Use
`vox prove` for fresh evidence.

Run `make vox-circuit JOBS=4` from the repository root. This
installs the package in a new prefix and exercises the working
and [faulty programs](check.py). See [the architecture](../../ARCHITECTURE.md#checked-calls-between-units)
for the precise boundary.
