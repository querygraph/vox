# Can I hide what a type is?

[Follow the exercise](../../GUIDE.md#can-i-hide-what-a-type-is),
or configure [AnTT](../../GUIDE.md#configure-antt-once)
and start at the repository root.

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
cd examples/alarm
vox check morning.ml --using alarm.ml
dir=$(vox build morning.ml --using alarm.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/alarm.cmx" "$dir/morning.cmx" main.ml -o morning &&
./morning
```

```text
It rings after 7
```

[The signature](alarm.mli) only says `type t`. [The
implementation](alarm.ml) keeps minutes, and [the other
file](morning.ml) can't see that. The [test](test.t) also hides
a record, a list and the type of a module.
