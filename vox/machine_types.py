"""Machine types need a proof about every executed operation, even a
local value discarded before returning a Boolean result.
"""
INT = ["data", "int"]
BOOL = ["data", "bool"]


def array(ty):
    return len(ty) == 3 and ty[:2] == ["data", "iarray"]


def uses(node):
    if isinstance(node, dict):
        return any(map(uses, node.values()))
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


def render(ty):
    from lower import indexed

    if ty == INT:
        return "ℤ"
    if ty == BOOL:
        return "Bool"
    if ty[0] == "param":
        return indexed("A", ty[1])
    if array(ty):
        return f"(Machine.Buffer {render(ty[2])})"
    raise ValueError("unsupported machine type")


LO, HI, CAP = "lo₀", "hi₀", "cap₀"
ZERO = "(pos₀ zero₀)"


def claim(d):
    prefix = "check_" if d["check"] else "safe_"
    return "Code." + prefix + d["name"]
