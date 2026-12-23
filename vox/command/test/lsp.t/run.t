Dune gives a test links to its files, and Vox only reads regular ones.

  $ for f in *.*; do cp -L $f copy && mv -f copy $f && chmod +w $f; done

A session of the language server. It checks a module and the open ones that use it, with the text
that is on the screen.

  $ say() { m="{\"jsonrpc\":\"2.0\",$1}"; printf 'Content-Length: %d\r\n\r\n%s' "$(printf %s "$m" | wc -c)" "$m"; }
  $ about() { say "\"method\":\"textDocument/$1\",\"params\":{\"textDocument\":{\"uri\":\"file://$PWD/$2\",\"version\":$3$4}$5}"; }
  $ open_() { about didOpen $1 1 ",\"text\":\"$2\""; }
  $ change() { about didChange $1 $2 '' ",\"contentChanges\":[{\"text\":\"$3\"}]"; }
  $ short() { tr -d '\r' | sed 's/Content-Length: [0-9]*$//' | grep . | sed 's/{"jsonrpc":"2.0",/\n/g' | sed "s|file://$PWD/||; s/,\"data\".*//; s/\"method\":\"textDocument.publishDiagnostics\",\"params\"://" | grep .; }

  $ { say '"id":1,"method":"initialize","params":{}'
  >   open_ wave.ml 'let ok x = Bits.flip (Bits.flip x) = x [@@vox.check]'
  >   open_ bits.mli 'val flip : int -> int'
  >   change bits.mli 2 'val flip : bool -> bool'
  >   open_ bits.ml 'let flip x = x + 1'
  >   about didClose bits.ml 1
  >   open_ limit.ml 'let ok x = x + 1'
  >   change limit.ml 2 'let ok x = = 3'
  >   change limit.ml 1 'an old version that comes late'
  >   change limit.ml 3 'let ok x = x'
  >   say '"id":2,"method":"unknown"'
  >   say '"id":3,"method":"shutdown"'
  >   say '"method":"exit"'; } | vox lsp | short
  "id":1,"result":{"capabilities":{"positionEncoding":"utf-16","textDocumentSync":{"openClose":true,"change":1,"save":true}},"serverInfo":{"name":"vox"}}}
  {"uri":"wave.ml","version":1,"diagnostics":[]}}
  {"uri":"bits.mli","version":1,"diagnostics":[]}}
  {"uri":"bits.mli","version":1,"diagnostics":[{"source":"vox","severity":1,"code":"V202","range":{"start":{"line":0,"character":0},"end":{"line":0,"character":21}},"message":"Error: The implementation bits.ml does not match the interface bits.cmi: \n       Values do not match:\n         val flip : bool -> bool\n       is not included in\n         val flip : int -> int\n       The type bool -> bool is not compatible with the type int -> int\n       Type bool is not compatible with type int\n       File \"bits.mli\", line 1, characters 0-21: Expected declaration\n       File \"bits.ml\", line 1, characters 4-8: Actual declaration"
  {"uri":"wave.ml","version":1,"diagnostics":[{"source":"vox","severity":1,"code":"V202","range":{"start":{"line":0,"character":0},"end":{"line":0,"character":0}},"message":"Cannot check this file while bits.mli fails. bits.mli:1:1: V202 Error: The implementation bits.ml does not match the interface bits.cmi: \n       Values do not match:\n         val flip : bool -> bool\n       is not included in\n         val flip : int -> int\n       The type bool -> bool is not compatible with the type int -> int\n       Type bool is not compatible with type int\n       File \"bits.mli\", line 1, characters 0-21: Expected declaration\n       File \"bits.ml\", line 1, characters 4-8: Actual declaration"
  {"uri":"bits.mli","version":2,"diagnostics":[]}}
  {"uri":"wave.ml","version":1,"diagnostics":[]}}
  {"uri":"bits.mli","version":2,"diagnostics":[{"source":"vox","severity":1,"code":"V202","range":{"start":{"line":0,"character":0},"end":{"line":0,"character":23}},"message":"Error: The implementation bits.ml does not match the interface bits.cmi: \n       Values do not match:\n         val flip : int -> int\n       is not included in\n         val flip : bool -> bool\n       The type int -> int is not compatible with the type bool -> bool\n       Type int is not compatible with type bool\n       File \"bits.mli\", line 1, characters 0-23: Expected declaration\n       File \"bits.ml\", line 1, characters 4-8: Actual declaration"
  {"uri":"bits.ml","version":1,"diagnostics":[{"source":"vox","severity":1,"code":"V202","range":{"start":{"line":0,"character":0},"end":{"line":0,"character":0}},"message":"Cannot check this file while bits.mli fails. bits.mli:1:1: V202 Error: The implementation bits.ml does not match the interface bits.cmi: \n       Values do not match:\n         val flip : int -> int\n       is not included in\n         val flip : bool -> bool\n       The type int -> int is not compatible with the type bool -> bool\n       Type int is not compatible with type bool\n       File \"bits.mli\", line 1, characters 0-23: Expected declaration\n       File \"bits.ml\", line 1, characters 4-8: Actual declaration"
  {"uri":"wave.ml","version":1,"diagnostics":[{"source":"vox","severity":1,"code":"V202","range":{"start":{"line":0,"character":0},"end":{"line":0,"character":0}},"message":"Cannot check this file while bits.mli fails. bits.mli:1:1: V202 Error: The implementation bits.ml does not match the interface bits.cmi: \n       Values do not match:\n         val flip : int -> int\n       is not included in\n         val flip : bool -> bool\n       The type int -> int is not compatible with the type bool -> bool\n       Type int is not compatible with type bool\n       File \"bits.mli\", line 1, characters 0-23: Expected declaration\n       File \"bits.ml\", line 1, characters 4-8: Actual declaration"
  {"uri":"bits.ml","version":1,"diagnostics":[]}}
  {"uri":"bits.mli","version":2,"diagnostics":[]}}
  {"uri":"wave.ml","version":1,"diagnostics":[]}}
  {"uri":"limit.ml","version":1,"diagnostics":[{"source":"vox","severity":1,"code":"V110","range":{"start":{"line":0,"character":11},"end":{"line":0,"character":16}},"message":"ok with x = max_int fails because max_int + 1 wraps to min_int."
  {"uri":"limit.ml","version":2,"diagnostics":[{"source":"vox","severity":1,"code":"V202","range":{"start":{"line":0,"character":11},"end":{"line":0,"character":12}},"message":"Error: Syntax error"
  {"uri":"limit.ml","version":3,"diagnostics":[]}}
  "id":2,"error":{"code":-32601,"message":"Unsupported request"}}
  "id":3,"result":null}
  $ say '"method":"exit"' | vox lsp
  [1]
