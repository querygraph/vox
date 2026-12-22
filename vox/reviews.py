"""Compare a reviewed contract in every proof context of a successful check."""
import re

from contract_terms import Contract
from diagnostics import Issue, START
import expectations
import file_check
import module_api


def parse(requests):
    results = {}
    for text in requests:
        name, sep, digest = text.partition("=")
        if not expectations.PUBLIC.fullmatch(name):
            raise ValueError("start --review with a public function name such as Timeline.advance")
        if sep and not re.fullmatch("[0-9a-f]{64}", digest):
            raise ValueError(f"expected --review {name} or {name}= followed by the full SHA-256")
        if name in results:
            raise ValueError("duplicate contract review for " + name)
        results[name] = digest or None
    return results


def compare(requests, reports, source):
    units = expectations.contexts(reports)
    accepted = []
    for target, expected in requests.items():
        unit, name = target.split(".")
        found = units.get(unit, ())
        if not found:
            raise Issue(source, START, "V306", "contract", f"cannot review {target}. Missing checked unit",
                        function=target)
        first = None
        for context, entries, report in found:
            file, fn = context["file"], entries.get(name)
            actual = expectations.observed(fn)
            if not fn or actual != fn.get("promise"):
                raise Issue(file, fn["span"] if fn else START, "V306", "contract",
                            f"cannot review {target}. Found {actual}", function=target, actual=actual)
            native = file_check.captured(report["evidence"])
            if context["role"] == "provider":
                native = module_api.library(native)
            if native["unit"] != unit:
                raise ValueError("unexpected unit during contract review")
            entry = Contract(native, file, target, fn["span"]).describe()
            if first is None:
                first = entry
            if entry != first or expected and entry["digest"] != expected:
                message = (f"changed contract for {target}" if expected else f"inconsistent contracts for {target}")
                raise Issue(file, fn["span"], "V306", "contract",
                            message + f'. Inspect the predicates with --review {target}',
                            function=target, expected=expected or first["digest"], actual=entry["digest"])
        accepted.append(dict(**first, occurrences=len(found), matched=expected is not None,
                             callers=expectations.callers(target, reports)))
    return accepted


def show(reviews):
    for review in reviews:
        contract = review["contract"]
        target = contract["function"]
        print(target, contract["promise"])
        print("  Includes", ", ".join(sorted(contract["definitions"])))
        if contract["types"]:
            print("  Types", ", ".join(sorted(contract["types"])))
        expectations.show_callers(review["callers"])
        label = "Matched" if review["matched"] else "To require this contract, add"
        print(f'  {label} --review {target}={review["digest"]}')
