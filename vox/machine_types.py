"""Machine types need a proof about every executed operation, even a
local value discarded before returning a Boolean result.
"""
from data_patterns import guarded_function
import type_instance

INT = ["data", "int"]
BOOL = ["data", "bool"]
MAYBE_INT = ["data", "option", INT]
CONTRACT_KEYS = ("requires", "ensures", "ensures_each", "same_as", "invariant", "step", "first", "test")


def array(ty):
    return len(ty) == 3 and ty[:2] == ["data", "iarray"]


def option(ty):
    return len(ty) == 3 and ty[:2] == ["data", "option"]


def native(node):
    if isinstance(node, dict):
        return any(map(native, node.values()))
    if isinstance(node, list):
        return node == INT or array(node) or any(map(native, node))
    return False


def optional_array(ty):
    return option(ty) and array(ty[2])


def scalar_function(d):
    if d["kind"] != "function" or d.get("recursive"):
        return False
    result = d["output"]
    # A search wraps the original element, which may itself be
    # optional. Keep other functions at a single level of option.
    if optional_array(result) or (d.get("body", {}).get("operation") == "Iarray.find_opt" and option(result)):
        result = result[2]
    return all(value(t[2] if array(t) else t) for t in [*d["inputs"], result])


def effects(node):
    # A discarded read, addition or exception is still an obligation.
    if isinstance(node, list):
        return array(node) or any(map(effects, node))
    if isinstance(node, dict):
        if node.get("op") in ("min_int", "max_int", "init", "tabulate", "fold", "search", "invalid_arg", "assert", "unreachable", "empty_option"):
            return True
        if node.get("op") == "primitive" and node["name"] in ("+", "-", "*", "/", "~-", "Iarray.get", "Iarray.length"):
            return True
        return any(map(effects, node.values()))
    return False


def needs_machine(d):
    # Preserve the existing machine proof of every scalar function.
    # A compound type may contain an integer without doing arithmetic.
    return effects(d) or (scalar_function(d) and native(d))


def boundary(declarations):
    for d in declarations:
        if needs_machine(d):
            return d
    # Keep the existing scalar contract format for Boolean callers.
    # Guards require ordered data equations. Any machine operation
    # above still selects the machine model, even inside a guard.
    pre = next((d for d in declarations if "requires" in d), None)
    if pre and all(d["kind"] == "function" and not d.get("recursive")
                   and all(value(t) for t in [*d["inputs"], d["output"]])
                   and not guarded_function(d) for d in declarations):
        return pre
    return None


def uses(declarations):
    return boundary(declarations) is not None


def target(report):
    bits, cap = report["intBits"], report["arrayLimit"]
    # This reader runs locally. An unrecognized or cross-compiled
    # target needs its own representation and array layout contract.
    if bits not in (31, 63) or type(bits) is not int:
        raise ValueError("invalid target integer width")
    if type(cap) is not int or not 0 < cap <= (1 << (bits - 1)) - 1:
        raise ValueError("invalid target array bound")
    if "signature" in report and (bits, cap) != (report["signature"]["intBits"],
                                                report["signature"]["arrayLimit"]):
        raise ValueError("different signature and implementation target")
    return dict(intBits=bits, minimum=-(1 << (bits - 1)), maximum=(1 << (bits - 1)) - 1,
                arrayLimit=cap)


def scalar(ty):
    return ty in (INT, BOOL) or ty[0] == "param"


def value(ty):
    return scalar(ty) or (option(ty) and scalar(ty[2]))


def valid(ty):
    if ty == INT:
        return "Machine.Fits"
    if ty == MAYBE_INT:
        return "Choice.valid"
    return None


def core(ty):
    """The independent checker prints names with their full paths and levels."""
    if ty == BOOL:
        return '"std.Bool.Bool"'
    if ty == INT:
        return '"std.Int.ℤ"'
    if array(ty):
        return f'("vox.Code.Machine.Buffer" {core(ty[2])})'
    if option(ty):
        return f'("std.Option.Option" {{0}} {core(ty[2])})'
    if ty[0] == "param":
        return render(ty)
    if ty[0] == "data":
        if ty[1] == "list":
            return f'("std.List.Defs.List" {{0}} {core(ty[2])})'
        head = f'"vox.Code.{ty[1]}"'
        if "." in ty[1]:
            head = f'"vox.Provider.Code.{ty[1].split(".")[1]}"'
        return "(" + " ".join([head, *map(core, ty[2:])]) + ")" if ty[2:] else head
    raise ValueError("unexpected checked worker type")


def instance(fn, inputs, output):
    """Check one uniform scalar substitution across the entire application."""
    return type_instance.arguments(fn, inputs, output, admissible=scalar)


def render(ty):
    from lower import indexed

    if ty == INT:
        return "ℤ"
    if ty == BOOL:
        return "Bool"
    if ty[0] == "param":
        return indexed("A", ty[1])
    if option(ty):
        return f"(Option {render(ty[2])})"
    if array(ty):
        return f"(Machine.Buffer {render(ty[2])})"
    if ty[0] == "data":
        from lower import app, TYPES
        name = ty[1]
        if "." in name:
            name = "Provider.Code." + name.split(".")[1]
        return app(TYPES.get(name, name), [render(t) for t in ty[2:]])
    raise ValueError("unsupported machine type")


LO, HI, CAP = "lo₀", "hi₀", "cap₀"
POSITION = "i₀"
ZERO = "(pos₀ zero₀)"


def claim(d):
    if optional_array(d["output"]):
        return "Code.entry_" + d["name"]
    if any(key in d for key in CONTRACT_KEYS):
        return "Code.contract_" + d["name"]
    prefix = "check_" if d["check"] else "safe_"
    return "Code." + prefix + d["name"]
