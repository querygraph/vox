# Defaults for a configuration file

[The Guide](../../GUIDE.md#can-a-default-fail-when-the-value-is-present)
starts with an empty table and a present override. Configure
[the tools](../../GUIDE.md#configure-antt-once) and put
[config.mli](config.mli), [config.ml](config.ml) and
[main.ml](main.ml) in a fresh directory.

```sh
vox check config.ml
dir=$(vox build config.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/aurox.cmx" "$dir/aurox__Parallel.cmx" \
  "$dir/config.cmx" main.ml -o config_demo &&
./config_demo
```

The two lines agree. The workers use `Option.value` and a
match with the same precomputed fallback. Both must satisfy
`expected` at each position. The missing entries take the
fallback. A present zero stays zero.

From the checkout root run `make vox-defaults JOBS=4`.
The [installed test](check.py) reproduces six mistakes,
checks the repair and runs a [native client](tests/native.ml)
at four domain limits.

[Compare the workers](../../benchmarks/programs/DEFAULTS.md).
The time in this experiment includes reading the fallback.
Its value is already available when the batch begins.
