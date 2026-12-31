The plain formula for the number of chunks overflows. With the subtraction first it is safe.

  $ . ../test.sh
  $ check chunks.ml
  Both AnTT kernels checked 2 claims without axioms.
  chunks.ml
       1  positive  safety by Vox
       3  chunks  contract by Vox
  chunks requires positive
  $ vox diagnose chunks.ml --run
  No problem found in chunks.ml. Run vox check for a proof.
  $ edit chunks.ml 'if n = 0 then 0 else 1 + (n - 1) / grain' '(n + grain - 1) / grain'
  $ vox diagnose chunks.ml --run
  chunks.ml:3:23: V110 chunks with n = 1, grain = max_int fails because 1 + max_int wraps to min_int. Native call produced 1.
  [1]
  $ restore chunks.ml

Without the empty case the subtraction is still safe, because positive keeps n at 0 or above.
Vox can't tell that an empty input should get no chunk. Nobody has said so.

  $ edit chunks.ml 'if n = 0 then 0 else 1' '1'
  $ vox diagnose chunks.ml --run
  No problem found in chunks.ml. Run vox check for a proof.
  $ check chunks.ml
  Both AnTT kernels checked 2 claims without axioms.
  chunks.ml
       1  positive  safety by Vox
       3  chunks  contract by Vox
  chunks requires positive
  $ restore chunks.ml

The compiled formula returns the right count for one element by luck, and -1 for two.

  $ cat > main.ml <<'END'
  > let chunks n grain = (n + grain - 1) / grain
  > let () = Printf.printf "%d %d\n" (chunks 1 max_int) (chunks 2 max_int)
  > END
  $ ocamlopt.opt -w -a main.ml -o main.exe && ./main.exe
  1 -1
