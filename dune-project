(lang dune 3.20)
(name leanox)
(using directory-targets 0.1)
(package
 (name leanox)
 (synopsis "Parallel Lean 4 checker in OxCaml")
 (depends oxcaml dune zarith yojson))
(package
 (name vox)
 (synopsis "Verify parallel OxCaml programs")
 (depends oxcaml dune cmdliner spawn yojson zarith))
