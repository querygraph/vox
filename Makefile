SWITCH ?= 5.4.0+ox
DUNE = opam exec --switch=$(SWITCH) -- dune
JOBS ?= 8
MODULE ?= Init

.PHONY: build test oracle bench
build:
	$(DUNE) build --profile release

test:
	$(DUNE) runtest --profile release

oracle:
	LEANOX_DEMO=1 $(DUNE) build --profile release @oracle

CHECKED_RUNNER = tools/aot/checked/runner/aot_run.exe
.PHONY: ir-frontend
ir-frontend:
	LEANOX_AOT=1 $(DUNE) build --profile release -j $(JOBS) $(CHECKED_RUNNER)
	@set -eu; tmp=$$(mktemp _build/ir_frontend.XXXXXX); \
	trap 'rm -f "$$tmp"' EXIT; \
	cp -p _build/default/$(CHECKED_RUNNER) "$$tmp"; mv -f "$$tmp" _build/ir_frontend.exe

AOT ?= 0
SOURCE_RUNNER = $(if $(filter 1,$(AOT)),$(CHECKED_RUNNER),tools/ir_run.exe)
IR_LIB ?= $(shell lean --print-libdir)
.PHONY: ir-shell
ir-shell:
	LEANOX_AOT=$(AOT) $(DUNE) build --profile release $(sort tools/ir_run.exe $(SOURCE_RUNNER))
	mkdir -p _build/shell
	lib="$(abspath $(IR_LIB))"; cd tools && LEAN_PATH="$$lib" ../_build/default/$(SOURCE_RUNNER) \
	  -j $(JOBS) -I "$$lib" --fuel 4611686018427387903 \
	  --compile Run.lean ../_build/shell/Run.olean

bench: build
	mkdir -p _build/bench
	"$$(lean --print-prefix)/bin/leanexport" $(MODULE) > _build/bench/$(MODULE).ndjson
	_build/default/bin/main.exe check -j 1 _build/bench/$(MODULE).ndjson
	_build/default/bin/main.exe check -j $(JOBS) _build/bench/$(MODULE).ndjson

.PHONY: library-prelude
library-prelude: build
	sh tools/prelude.sh String.length String.append instAppendString List.mergeSort > _build/library.ndjson.tmp
	_build/default/bin/main.exe check -j $(JOBS) _build/library.ndjson.tmp
	mv _build/library.ndjson.tmp _build/library.ndjson

.PHONY: compare-olean
compare-olean: build
	mkdir -p _build/bench
	"$$(lean --print-prefix)/bin/leanexport" $(MODULE) > _build/bench/$(MODULE).ndjson
	lean --run bridge/Binders.lean $(MODULE) > _build/bench/$(MODULE).binders
	_build/default/test/compare_olean.exe "$$(lean --print-prefix)/lib/lean/$(subst .,/,$(MODULE)).olean" _build/bench/$(MODULE).ndjson _build/bench/$(MODULE).binders

.PHONY: compare-extensions mixed
compare-extensions: build
	mkdir -p _build/bench
	lean --run bridge/Extensions.lean $(MODULE) > _build/bench/$(MODULE).extensions
	_build/default/test/compare_extensions.exe "$$(lean --print-prefix)/lib/lean/$(subst .,/,$(MODULE)).olean" _build/bench/$(MODULE).extensions

mixed: build
	mkdir -p _build/mixed-lib
	lean -R examples/Mixed/Library -o _build/mixed-lib/Shapes.olean examples/Mixed/Library/Shapes.lean
	LEAN_PATH=_build/mixed-lib lean -R examples/Mixed/Library -o _build/mixed-lib/Alternate.olean examples/Mixed/Library/Alternate.lean
	_build/default/bin/main.exe compile --native --oracle -j $(JOBS) -I _build/mixed-lib -I "$$(lean --print-prefix)/lib/lean" -o _build/mixed-example examples/Mixed/App/Main.lean result
	_build/mixed-example 5

.PHONY: bench-scheduler prove-scheduler
bench-scheduler: build
	_build/default/tools/bench_scheduler.exe $(JOBS)

prove-scheduler: build
	sh tools/scheduler.sh > _build/scheduler.ndjson.tmp
	mv _build/scheduler.ndjson.tmp _build/scheduler.ndjson
	_build/default/bin/main.exe native --oracle -j $(JOBS) --prelude _build/scheduler.ndjson proofs/Scheduler.lean

# Check each equation with Lean before replaying its declaration closure.
.PHONY: prove-list-lookup prove-function-square prove-ordering prove-finite prove-reductions
prove-reductions: prove-list-lookup prove-function-square prove-ordering prove-finite
prove-list-lookup: PROOF = ListLookup
prove-list-lookup: THEOREM = Leanox.lookup_prefix Leanox.update_prefix Leanox.last_digit
prove-function-square: PROOF = FunctionSquare
prove-function-square: THEOREM = Leanox.square_translation
prove-ordering: PROOF = Ordering
prove-ordering: THEOREM = Leanox.compare_nat Leanox.ordering_then Leanox.conditional
prove-finite: PROOF = FiniteDecision
prove-finite: THEOREM = Leanox.finite_decision Leanox.finite_equality Leanox.indexed_default Leanox.empty_domain Leanox.last_counterexample Leanox.nested_domain Leanox.wrapped_decision
prove-list-lookup prove-function-square prove-ordering prove-finite: build
	mkdir -p _build/$@
	lean -o _build/$@/$(PROOF).olean proofs/$(PROOF).lean
	LEAN_PATH=_build/$@ "$$(lean --print-prefix)/bin/leanexport" $(PROOF) -- $(THEOREM) > _build/$@/proof.ndjson
	_build/default/bin/main.exe check -j $(JOBS) _build/$@/proof.ndjson

# New proof files default to the axiom-free prelude. Keep all special
# environments explicit and run the standard kernel on every result.
SPECIAL_PROOFS = ArrayChunks FiniteDecision FunctionSquare Interpolation Kernel ListLookup Loops Ordering Scheduler
CORE_PROOFS = $(filter-out $(addprefix proofs/,$(addsuffix .lean,$(SPECIAL_PROOFS))),$(wildcard proofs/*.lean))
.PHONY: native-proofs native-core-proofs native-loop-proof native-interpolation-proof
native-proofs: native-core-proofs native-reductions prove-kernel prove-scheduler prove-arrays native-loop-proof native-interpolation-proof

native-core-proofs: build
	@set -e; for file in $(CORE_PROOFS); do \
	  echo "Checking $$file"; \
	  _build/default/bin/main.exe native --oracle --no-axioms -j $(JOBS) "$$file"; \
	done

native-loop-proof: build
	sh tools/loops.sh List.forIn_cons > _build/native-loop.ndjson
	_build/default/bin/main.exe native --oracle -j $(JOBS) --prelude _build/native-loop.ndjson proofs/Loops.lean

native-interpolation-proof: build
	sh tools/prelude.sh instAppendString instToStringString instToStringBool Std.ToFormat.format \
	  Std.instToFormatString instToFormatOfToString String.append_assoc > _build/native-interpolation.ndjson
	_build/default/bin/main.exe native --oracle -j $(JOBS) --prelude _build/native-interpolation.ndjson proofs/Interpolation.lean

LIST_LOOKUP_ROOTS = 'List.get!Internal' 'List.get?Internal' List.get List.getD List.concat \
  List.length List.set List.instAppend HAppend.hAppend instHAppendOfAppend \
  Nat.le_of_succ_le_succ congrArg And.left And.right List.filterMap String.toList \
  Char.isDigit Char.toNat Nat.sub instSubNat instDecidableEqNat of_decide_eq_true

.PHONY: native-list-lookup native-reductions
native-reductions: native-list-lookup native-function-square native-finite native-ordering
native-list-lookup: build
	_build/default/bin/main.exe native --oracle -j $(JOBS) --prelude "$$(lean --print-prefix)/lib/lean/Init.olean" \
	  $(foreach decl,$(LIST_LOOKUP_ROOTS),--prelude-root $(decl)) proofs/ListLookup.lean

FINITE_ROOTS = Nat.decidableForallFin instDecidableEqFin List.all_eq_true List.getD \
  List.instAppend Bool.eq_iff_iff Iff.mpr instDecidableNot Fin.instOfNat Nat.instNeZeroSucc \
  inferInstance of_decide_eq_true List.mem_finRange HAppend.hAppend instHAppendOfAppend \
  eq_true true_implies forall_congr propext

.PHONY: native-finite
native-finite: build
	_build/default/bin/main.exe native --oracle -j $(JOBS) --prelude "$$(lean --print-prefix)/lib/lean/Init.olean" \
	  $(foreach decl,$(FINITE_ROOTS),--prelude-root $(decl)) proofs/FiniteDecision.lean

.PHONY: native-function-square
native-function-square: build
	_build/default/bin/main.exe native --oracle -j $(JOBS) --prelude "$$(lean --print-prefix)/lib/lean/Init.olean" \
	  --prelude-root Nat.pow_zero --prelude-root Nat.mul_one --prelude-root Nat.pow_succ \
	  --prelude-root Nat.mul_assoc --prelude-root Nat.mul_two --prelude-root Nat.add_assoc proofs/FunctionSquare.lean

.PHONY: native-ordering
native-ordering: build
	sh tools/prelude.sh Ord.compare instOrdNat Ordering.then > _build/ordering-prelude.ndjson
	_build/default/bin/main.exe native --oracle -j $(JOBS) --prelude _build/ordering-prelude.ndjson proofs/Ordering.lean

.PHONY: prove-kernel
prove-kernel: build
	sh tools/kernel.sh > _build/kernel.ndjson.tmp
	mv _build/kernel.ndjson.tmp _build/kernel.ndjson
	_build/default/bin/main.exe native --oracle -j $(JOBS) --prelude _build/kernel.ndjson proofs/Kernel.lean

STOCK_WORKERS ?= 1
STOCK_BATCH ?= 1
STOCK_SHARD ?= 1/1
check-stock: STOCK_SUITE = --full
check-facades: STOCK_SUITE = --facades

.PHONY: check-headers
check-headers: build
	_build/default/tools/check_headers.exe $(JOBS) "$$(lean --print-prefix)"

.PHONY: array-prelude prove-arrays
array-prelude: build
	sh tools/arrays.sh > _build/arrays.ndjson.tmp
	_build/default/bin/main.exe check -j $(JOBS) _build/arrays.ndjson.tmp
	mv _build/arrays.ndjson.tmp _build/arrays.ndjson

prove-arrays: build
	sh tools/arrays.sh --proof > _build/array-proofs.ndjson.tmp
	mv _build/array-proofs.ndjson.tmp _build/array-proofs.ndjson
	_build/default/bin/main.exe native --oracle -j $(JOBS) --prelude _build/array-proofs.ndjson proofs/ArrayChunks.lean

# Vox. See vox/README.md.
VOX = $(DUNE) build --root . -j $(JOBS) --profile release

# The reviewed proofs about Aurox and TypeSec, from the sources up
.PHONY: vox-check
vox-check:
	$(VOX) vox/suite/suite.exe
	opam exec --switch=$(SWITCH) -- _build/default/vox/suite/suite.exe -j $(JOBS)

# Everything about the command that needs no prover, then the rest
.PHONY: vox-test vox-examples
vox-test:
	$(VOX) @vox/system/runtest @vox/solver/runtest @vox/reader/runtest @vox/report/runtest @vox/translate/runtest @vox/kernels/runtest @vox/build/runtest @aurox/runtest
	$(VOX) @vox/command/test/diagnose @vox/command/test/check

vox-examples:
	$(VOX) @examples/examples

# One example, such as make vox-radio
vox-%: examples/%/test.t
	$(VOX) @examples/$*/examples

VOX_PREFIX ?= $(shell opam var --switch=$(SWITCH) prefix)
.PHONY: vox-install
vox-install:
	$(VOX) @aurox/install @vox/install vox.install
	$(DUNE) install --root . --profile release --prefix "$(VOX_PREFIX)" aurox vox

# The policy in examples/typesec is the one that TypeSec published.
.PHONY: vox-typesec
TYPESEC ?= $(HOME)/src/typesec
vox-typesec:
	sh examples/typesec/compare.sh "$(TYPESEC)"

.PHONY: vox-guide
vox-guide:
	$(VOX) vox/dev/dev.exe
	opam exec --switch=$(SWITCH) -- _build/default/vox/dev/dev.exe guide

.PHONY: vox-vsix vox-vscode-test
vox-vsix: editors/node_modules
	node editors/vscode/build.ts

vox-vscode-test: vox-vsix
	node editors/vscode/test/try.ts vox

# TypeScript and the types of VS Code, at the versions in the lock file
editors/node_modules: editors/package-lock.json
	cd editors && npm ci
	touch $@

# What a release must pass on each computer
.PHONY: vox-release
vox-release: vox-test vox-check vox-examples vox-typesec vox-guide vox-vsix
