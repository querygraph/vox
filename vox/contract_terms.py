"""A stable description of the typed predicates behind a public promise."""
import capture
from diagnostics import Issue
import expectations
import module_api


class Contract:
    """Match compiler identities first. Only the stable references go on disk."""

    def __init__(self, native, file, name, span):
        self.file, self.name, self.span = file, name, span
        self.pending = []
        self.definitions = {}
        self.types = {}
        self.functions = {}
        self.values = {}
        self.families = {}
        self.imports = {}
        self.host = {key: native[key] for key in ("intBits", "arrayLimit")}
        below = {}
        for report in (*native.get("libraries", ()), native):
            source = file if report is native else report["unit"] + ".ml"
            for unit in sorted({call["unit"] for call in module_api.imports(report["declarations"])}):
                for spec, call in module_api.bindings(source, report, below[unit]):
                    self.imports[spec["uid"]] = call["unit"] + "." + spec["name"]
            self.add(report, source)
            below[report["unit"]] = report

    def fail(self, message):
        raise Issue(self.file, self.span, "V306", "contract",
                    f"cannot review {self.name}. {message}", function=self.name)

    def add(self, report, file):
        unit = report["unit"]
        raw = {d["name"]: d for d in report["declarations"] if d["kind"] == "function"}
        for item in module_api.declarations(file, report):
            key = unit + "." + item["name"]
            if item["kind"] == "function":
                self.functions[key] = item
                self.values[key] = raw[item["name"]]
            else:
                self.families[key] = item

    def require(self, table, key, describe):
        # A recursive reference names the same entry. Follow long chains
        # of helpers and type declarations without nesting Python calls.
        if key not in table:
            table[key] = None
            self.pending.append((table, key, describe))

    def link(self, unit, call):
        """Follow an annotation, local call, function value or imported application."""
        key = call.get("unit", unit) + "." + call["name"]
        d = self.functions.get(key)
        if call.get("op") == "import":
            matches = self.imports.get(call["uid"]) == key
        else:
            matches = d and d["uid"] == call.get("uid")
        if not matches or not d:
            self.fail("Missing checked definition for " + key)
        self.require(self.definitions, key, self.definition)
        return key

    def family(self, unit, name):
        key = name if "." in name else unit + "." + name
        if key not in self.families:
            if name in ("int", "bool", "iarray", "option", "list"):
                return
            self.fail("Missing type declaration for " + key)
        self.require(self.types, key, self.type_definition)

    def type_definition(self, key):
        d = self.families[key]
        # The compiler fixes constructor and field order, including their types.
        arity, fields, cases = module_api.shape(d)
        constructors = [[tag, self.term(key.split(".")[0], args)] for tag, args in cases]
        return dict(arity=arity, labels=fields, constructors=constructors)

    def term(self, unit, node):
        if isinstance(node, list):
            if len(node) >= 2 and node[0] == "data" and isinstance(node[1], str):
                self.family(unit, node[1])
            return [self.term(unit, child) for child in node]
        if not isinstance(node, dict):
            return node
        op = node.get("op")
        ignore = {"span"}
        if op in ("call", "reference", "import"):
            self.link(unit, node)
            ignore.add("uid")
        elif op == "field":
            # The captured record shape and the checked index identify a projection.
            ignore.add("uid")
        elif op in ("assert", "unreachable"):
            # The test is part of the rule. "check" only locates a diagnostic.
            ignore.add("check")
        elif (op == "tabulate" and "storage" in node) or (op == "fold" and "cell" in node):
            # A private loop carries the local allocation UID and the spans
            # of its writes. Its operation, seed, bounds and body stay below.
            ignore.add("uid")
        elif op == "apply":
            self.fail("An application of a callback has no captured definition")
        elif op == "bind":
            # Each occurrence refers to a slot, independent of local variable spelling.
            ignore.add("name")
        # Keep the presence of each marker without its source locations.
        return {k: True if k in ("wrap", "storage", "cell") else self.term(unit, v)
                for k, v in node.items() if k not in ignore}

    def shape(self, key):
        d = self.values[key]
        return self.term(key.split(".")[0],
                         {k: d[k] for k in ("arity", "inputs", "output", "scheduleLabels") if k in d})

    def condition(self, unit, rule):
        return dict(target=self.link(unit, rule), types=self.term(unit, rule.get("types", [])))

    def definition(self, key):
        unit, _ = key.split(".")
        d = self.values[key]
        result = self.shape(key)
        for field in ("recursive", "params", "body", "cases"):
            if field in d:
                result[field] = self.term(unit, d[field])
        if pre := self.functions[key].get("requires"):
            result["requires"] = self.condition(unit, pre)
        return result

    def describe(self):
        unit, _ = self.name.split(".")
        d = self.functions[self.name]
        promise = expectations.promise(d)
        clauses = {k: self.condition(unit, d[k]) for k in ("requires", *expectations.RESULTS) if k in d}
        if d.get("check"):
            # A [@@vox.check] definition is itself the predicate being checked.
            clauses["check"] = self.link(unit, d)
        signature = self.shape(self.name)
        while self.pending:
            table, key, describe = self.pending.pop()
            table[key] = describe(key)
        record = dict(format="vox-contract-1", function=self.name, machine=self.host,
                      signature=signature, promise=promise, clauses=clauses,
                      definitions=self.definitions, types=self.types)
        return dict(digest=capture.identity(record), contract=record)
