# Keep a black pixel black

[Film.develop](film.ml) fills a private array. [Film.direct](film.ml)
uses `Iarray.map`. Both guarantee a result for each pixel
at the same index. The [interface](film.mli) hides the
helper and the mutable storage. The [caller](main.ml)
checks the calibration.

From the repository root with the development `vox` on the
path, run these commands.

```sh
vox check examples/exposure/film.ml
vox model examples/exposure/film.ml --goal develop
make vox-exposure JOBS=4
```

[Follow the exercise](../../GUIDE.md#can-i-fill-a-private-array-safely).
Subtracting the black level before comparing can turn
`min_int` into a white pixel. Clipping one level too
early keeps the answer in range and loses the brightest
value. [The installed checks](check.py) reproduce both,
refuse an alias, a skipped store and a wrong destination,
and exercise a short hand proof on Boolean flags.
[The reference calculation](tests/native.ml) compares
526,336 pixels with subtraction in a wider integer.

[Compare the copy and the map](../../benchmarks/programs/EXPOSURE.md).
Process 256 rows at every legal black level.
