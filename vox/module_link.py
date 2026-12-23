"""Discharge a parametric client's hypotheses with an actual provider.

Proof can import Client. Only Link can see Provider, which is private to
it. All application sites are emitted here, outside either author's text.
"""
from dataclasses import dataclass, field
from pathlib import Path
import re

import derive
import diagnostics
import lower
import module_api
import user_program


@dataclass
class Link:
    client: str
    provider: str
    operations: list
    targets: dict = field(default_factory=dict)
    sites: dict = field(default_factory=dict)

    def arguments(self):
        return [f"Provider.Code.{d['name']}" for d in self.operations]

    def hypotheses(self):
        return [f"Provider.law_{d['name']}" for d in self.operations if d["law"]]

    def name(self, item):
        return "Client." + item["name"] + " " + " ".join(self.arguments())

    def obligation(self, item, rows=None):
        name = item["name"]
        if item["arity"] or item["output"] != ["data", "bool"]:
            raise diagnostics.Issue(self.client, item["span"], "V201", "unsupported",
                                    "an instantiated law needs a monomorphic Boolean property")
        claim = ("check_" if rows is not None else "linked_") + name
        self.targets["Link." + claim] = "Client." + name
        self.sites[claim] = item
        args = [lower.indexed("p", i) for i in range(len(item["inputs"]))]
        params = " ".join(f"({x} : {lower.render_type(t, 'Client.')})"
                          for x, t in zip(args, item["inputs"], strict=True))
        yield f"{claim} : {params} → {self.name(item)} {' '.join(args)} ≡ true"
        if rows is not None:
            for row in rows:
                qualified = [tag if tag in ("true", "false") else "Client." + tag for tag in row]
                yield f"{claim} {' '.join(qualified)} = refl"
        else:
            actual = " ".join(self.arguments() + self.hypotheses())
            yield f"{claim} = Proof.law_{name} {actual}"

    def render(self, caller, provider, files, budget):
        def names(file, report, *, allow_empty=False):
            law = Path(file).with_suffix(".antt").name
            text = files.get("source/" + law)
            return text, user_program.targets(law, text, report, allow_empty=allow_empty)

        # An unmarked operation still has a body checked by both kernels.
        # No law for it is available to the generic client.
        laws, supplied = names(self.provider, provider, allow_empty=True)
        proof, requested = names(self.client, caller)
        for claim, fn in supplied.items():
            self.targets["Link.Provider." + claim] = "Link.Provider.Code." + fn
        impl = b"pub mod Code\n" + (laws or b"")
        result = {"Link/Provider.antt": impl}
        body = []
        definitions = module_api.declarations(self.client, caller)
        functions = {d["name"]: d for d in definitions if d["kind"] == "function"}
        for d, rows in derive.proofs(self.client, definitions, budget):
            body.append("\n".join(self.obligation(d, rows)))
        header = ["mod Provider", "use vox.Client"]
        root = ["mod Client"]
        if proof is not None:
            result["Proof.antt"] = proof
            root.append("mod Proof")
            header.append("use vox.Proof")
            for claim, fn in requested.items():
                if not claim.startswith("Code."):
                    self.targets["Proof." + claim] = "Client." + fn
                    body.append("\n".join(self.obligation(functions[fn])))
        root.append("mod Link")
        result["Lib.antt"] = ("\n".join(root) + "\n").encode()
        text = "\n\n".join(body)
        header.append(lower.prelude(text))
        result["Link.antt"] = ("\n".join(header) + "\n\n" + text + "\n").encode()
        return result

    def audit(self, statements):
        user_program.audit(self.targets, statements)
        for claim, item in self.sites.items():
            body = user_program.conclusion(statements["Link." + claim])
            # The closed theorem must apply the translated predicate to
            # exactly the exported operations, in signature order.
            args = " ".join(f'"vox.Link.{name}"' for name in self.arguments())
            head = f'("vox.Client.{item["name"]}" {args} '
            if head not in body or not body.endswith(' "std.Bool.true"'):
                raise ValueError(f"{claim} does not specialize the captured operation")

    def location(self, row, reason):
        claim = row.split(" ", 1)[0]
        item = self.sites[claim]
        if claim.startswith("check_"):
            goal = row.removeprefix("check_").removesuffix(" = refl")
            return diagnostics.Issue(item.get("check_file", self.client), item["check"], "V302", "proof",
                                     f"AnTT could not prove {goal} ≡ true. {reason}", prover="AnTT", goal=goal)
        return diagnostics.Issue(self.client, item["span"], "V302", "proof",
                                 f"could not apply the client proof to the provider. {reason}", prover="AnTT")

    def locate(self, failure, folder, report):
        log = folder / "log"
        if not log.is_file():
            return failure
        _, entered, text = log.read_text(errors="replace").partition("----- Vox elaboration -----\n")
        if not entered or "----- Vox elaborated -----" in text:
            return failure
        issues = []
        for m in re.finditer(r"^src/(.+\.antt):(\d+):(\d+): (.+)$", text, re.M):
            path, line, col, msg = m.groups()
            if "module" in msg and "was not checked" in msg:
                continue
            line, col = int(line), int(col) - 1
            if path not in ("Proof.antt", "Link/Provider.antt", "Link.antt", "Link/Provider/Code.antt"):
                continue
            lines = (folder / path).read_text().splitlines()
            if not 1 <= line <= len(lines):
                continue
            row = lines[line - 1]
            if path == "Link.antt":
                if row.split(" ", 1)[0] in self.sites:
                    issues.append(self.location(row, msg))
            elif path == "Link/Provider/Code.antt":
                marked = module_api.declarations(self.provider, module_api.library(report))
                issues.extend(user_program.case_issues(self.provider, row, msg, derive.marked(marked)))
            else:
                user = self.client if path == "Proof.antt" else self.provider
                if path != "Proof.antt":
                    line -= 1
                span = [[line, len(row[:i].encode())] for i in (col, col + 1)]
                issues.append(diagnostics.Issue(Path(user).with_suffix(".antt"), span, "V302", "proof",
                                                msg, prover="AnTT"))
        if not issues:
            return failure
        first, *others = issues
        first.related = others
        return first
