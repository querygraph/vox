"""A closed vocabulary for variable operands inside fixed typed shapes."""
from dataclasses import dataclass
from pathlib import Path


@dataclass(frozen=True)
class Choices:
    fragment: str
    binding: str
    shape: tuple[str, ...]
    terms: dict[str, dict[str, str]]
    expected: dict[str, str]

    def sites(self, events):
        fields = {}
        for role, event in zip(self.shape, events, strict=True):
            op = event["op"]
            if role in self.terms:
                if not isinstance(op, str) or op not in self.terms[role] or role in fields:
                    raise ValueError(f"invalid {self.binding} operand {role}")
                fields[role] = event
            elif op != role:
                raise ValueError(f"expected {self.binding} operation {role}")
        if fields.keys() != self.terms.keys():
            raise ValueError(f"missing {self.binding} site")
        return fields

    def decode(self, events):
        return {role: event["op"] for role, event in self.sites(events).items()}

    def slot(self, role):
        return f"@{self.fragment.upper()}_{role.upper()}@"

    def equations(self, fields):
        if fields.keys() != self.terms.keys():
            raise ValueError(f"wrong {self.binding} operands")
        for role, options in self.terms.items():
            if not isinstance(fields[role], str) or fields[role] not in options:
                raise ValueError(f"unknown {self.binding} operand {role}")
            yield self.slot(role), options[fields[role]]

    def alternate(self, role):
        other, = self.terms[role].keys() - {self.expected[role]}
        return {**self.expected, role: other}

    def negative_edits(self, fields):
        # Generate precisely the same equations as for retyped controls.
        if fields != self.expected:
            raise ValueError(f"unexpected {self.binding} baseline")
        template = (Path("vox/proofs") / (self.fragment + ".antt")).read_text()

        def line(role, values):
            row, = (s for s in template.splitlines() if self.slot(role) in s)
            for key, term in self.equations(values):
                row = row.replace(key, term)
            return row

        for role in self.terms:
            yield self.fragment.lower() + "_" + role, line(role, fields), line(role, self.alternate(role))

    def changes(self, root, unit, kind, report, edits, decode, diagnose, *, prefix=""):
        """Retype one accepted alternative at a time against the native imports."""
        from units import replace_once

        if edits.keys() != self.expected.keys():
            raise ValueError("incomplete controls for " + self.binding)
        text = (root / unit.source).read_text()
        for role, edit in edits.items():
            source = replace_once(unit.source, text, *edit)
            changed, = unit.retype(root, [kind], report, source)
            issue = diagnose(changed)
            if not issue or decode(changed) != self.alternate(role):
                raise ValueError(f"unexpected {self.binding} change {role}")
            yield prefix + role, issue.record()

    def check_changes(self, source, tests, code, *, prefix=""):
        for role, want in self.expected.items():
            item = tests.get(prefix + role)
            got = self.alternate(role)[role]
            if (not isinstance(item, dict) or item.get("role") != role or item.get("code") != code
                    or item.get("path") != str(source) or not item.get("span")
                    or item.get("actual") != got or item.get("expected") != want):
                raise ValueError(f"missing {self.binding} control for {role}")
