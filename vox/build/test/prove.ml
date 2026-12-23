(* Check modules with the kernels, to try the whole path: prove.exe FILE.ml... *)
open Vox_build

let () =
  let compiler = Compiler.find () in
  let one file =
    let start = Unix.gettimeofday () in
    let verdict =
      match Checked.run ~cases:4096 ~kernels:(fun ~files ~claims -> Vox_kernels.Check.run ~jobs:4 ~files ~claims ()) compiler (Manifest.select file) with
      | c -> Printf.sprintf "proved %d" (List.length c.statements)
      | exception Vox_translate.Issue.Found i -> i.code ^ " " ^ i.message
      | exception Checked.Failed { output; _ } -> "refused " ^ output
      | exception Failure m -> "failed " ^ m in
    Printf.printf "%s %s (%.1f s)\n%!" file verdict (Unix.gettimeofday () -. start) in
  List.iter one (List.tl (Array.to_list Sys.argv))
