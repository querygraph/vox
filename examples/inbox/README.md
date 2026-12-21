# When can we read the first message?

Follow [the Guide](../../GUIDE.md#when-is-a-call-allowed) or
run this example from the repository root with the
[proof tools](../../GUIDE.md#configure-antt-once) configured.

```sh
export PATH="$PWD/aurox:$PATH"
cd examples/inbox
vox model inbox.ml --goal peek
vox prove inbox.ml --cases 8 --out checked
vox verify --module inbox.ml checked
ocamlopt.opt -O3 -I checked checked/inbox.cmx main.ml -o messages
./messages
```

The [client](main.ml) prints two lines.

```text
-, oak, elm
oak, pine, oak
```

The [signature](inbox.mli) requires a nonempty queue before
calling `first`. Vox generates a proof that each
[caller](inbox.ml) checks this condition or constructs an
argument satisfying it. The [companion](inbox.antt) shows
that collecting the first value of every nonempty suffix
retains all messages in order. The attributes add no native
assertions. Clients calling `first` directly still owe
the precondition.

`make vox-inbox JOBS=4` in the checkout root runs the
[installed tests](check.py). They check a nested recursive
case by hand, discard a result, invert a lazy check, drop a
message and test the proof record before linking two clients.

[Compare the two implementations](../../benchmarks/programs/DOMAINS.md).
A law identifies the result of `suffixes` with `map wrap`.
The benchmark checks the values of both results in order.
