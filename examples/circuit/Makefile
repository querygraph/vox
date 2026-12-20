.PHONY: run
JOBS ?= 4

run:
	@set -eu; \
	checked=$$(vox build circuit.ml --using polarity.ml -j "$(JOBS)"); \
	work=$$(mktemp -d "$${TMPDIR:-/tmp}/vox-driver.XXXXXXXX"); \
	trap 'rm -f "$$work"/main.ml "$$work"/main.cmi "$$work"/main.cmx "$$work"/main.o "$$work"/run; rmdir "$$work"' EXIT; \
	cp main.ml "$$work/"; \
	cd "$$work"; \
	ocamlfind ocamlopt -O3 -package aurox -linkpkg -I "$$checked" \
	  "$$checked/polarity.cmx" "$$checked/circuit.cmx" main.ml -o run; \
	./run
