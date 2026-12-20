"""Machine types need a proof about every executed operation, even a
local value discarded before returning a Boolean result.
"""
INT = ["data", "int"]
BOOL = ["data", "bool"]
MAYBE_INT = ["data", "option", INT]


def array(ty):
    return len(ty) == 3 and ty[:2] == ["data", "iarray"]


def option(ty):
    return len(ty) == 3 and ty[:2] == ["data", "option"]


def uses(node):
    if isinstance(node, dict):
        return ("requires" in node or "ensures" in node or any(map(uses, node.values())))
    if isinstance(node, list):
        return node == INT or array(node) or any(map(uses, node))
    return False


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
    if option(ty):
        return f'("std.Option.Option" {{0}} {core(ty[2])})'
    if ty[0] == "param":
        return render(ty)
    raise ValueError("unexpected checked worker type")


def instance(fn, inputs, output):
    """Check one uniform scalar substitution across the entire application."""
    seen = {}

    def same(pattern, actual):
        if pattern[0] == "param":
            return scalar(actual) and seen.setdefault(pattern[1], actual) == actual
        if array(pattern) or option(pattern):
            return pattern[:2] == actual[:2] and same(pattern[2], actual[2])
        return pattern == actual

    if (len(inputs) == len(fn["inputs"])
            and all(same(a, b) for a, b in zip(fn["inputs"], inputs))
            and same(fn["output"], output)):
        return tuple(seen[i] for i in range(fn["arity"]))
    return None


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
    raise ValueError("unsupported machine type")


LO, HI, CAP = "lo₀", "hi₀", "cap₀"
ZERO = "(pos₀ zero₀)"


def claim(d):
    if "requires" in d or "ensures" in d:
        return "Code.contract_" + d["name"]
    prefix = "check_" if d["check"] else "safe_"
    return "Code." + prefix + d["name"]
