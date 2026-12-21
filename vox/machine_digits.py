"""Check a positive sum of signed constants with binary addition.

The kernels verify one carry per column in Digits. Only the
definitions of the machine limits need facts about this target.
"""
from pathlib import Path

import replay
from machine_order import Term
from machine_types import CAP, HI, LO, ZERO

NAMES = {LO: "minimum", HI: "maximum", CAP: "arrayLimit"}


def numeral(n):
    bits = replay.numeral(n).replace("zero", "zero₀").replace("suc", "suc₀")
    return bits.replace("twiceNat", "Digits.twice")


def constant(n):
    if abs(n) <= 1:
        return literal(n)
    pos = f"(pos₀ {numeral(abs(n))})"
    return Term(pos if n > 0 else f"(Machine.negative {pos})")


def literal(value):
    if value in (-1, 0, 1):
        return Term(ZERO).shift(value)
    name = "neg" if value < 0 else "n"
    return Term(f"Digits.{name}{abs(value)}")


def product(x, factor, swapped):
    """Prove the final multiplier independently of the bound certificates."""
    if factor == 0:
        proof = "refl"
    else:
        unit = f"(Machine.minus {ZERO} {x})" if factor < 0 else x
        proof = f"(Product.start {unit})"
        for bit in bin(abs(factor))[3:]:
            proof = f"(Product.double {proof})"
            if bit == "1":
                proof = f"(Product.add {proof})"
        end = f"negative {x}" if factor < 0 else "finish"
        proof = f"(Product.{end} {proof})"
    if swapped:
        return f"(Product.flip {x} {literal(factor)} {proof})"
    return proof


def definitions(target, literals):
    values = set(literals) | {target[key] for key in NAMES.values()}
    for n in sorted(set(map(abs, values))):
        bits = replay.numeral(n).replace("twiceNat", "twice")
        yield f"abbrev pub magnitude{n} : ℕ\nmagnitude{n} = {bits}"
    for n in sorted(values):
        if abs(n) > 1:
            name = literal(n).base.split(".")[1]
            atom = f"pos magnitude{abs(n)}"
            value = atom if n > 0 else f"neg_ℤ ({atom})"
            yield f"abbrev pub {name} : ℤ\n{name} = {value}"
    for name in NAMES.values():
        n = target[name]
        value = literal(n).base.split(".")[1] if n != 1 else "pos (suc zero)"
        yield f"abbrev pub {name} : ℤ\n{name} = {value}"


# A closed block is an opaque constant. A proof about a provider
# must use the same block when it reasons about that provider's
# literals. Share just the radix and keep each unit's own digits.
SHARED = """from vox.Provider.Code.Digits use twice as shared, double as shared-double

abbrev pub twice : ℕ → ℕ
twice = shared

pub double : (n : ℕ) → twice n ≡ n + n
double = shared-double"""


def library(target, literals, *, shared=False):
    radix = SHARED if shared else Path(__file__).with_name("radix.in").read_text().rstrip()
    base = Path(__file__).with_name("digits.in").read_text().replace("@radix@", radix)
    return (base + "\n" + "\n\n".join(definitions(target, literals)) + "\n").encode()


def add(a, b, carry=0):
    """Prove Sum a (b+carry) (a+b+carry)."""
    if a == b == 0:
        return "(Digits.right (suc₀ zero₀))" if carry else "(Digits.left zero₀)"
    bit = b % 2 + carry
    rule = (("even", "oddRight", "two"), ("oddLeft", "both", "three"))[a % 2][bit]
    higher = add(a // 2, b // 2, (a % 2 + bit) // 2)
    return f"(Digits.{rule} {higher})"


def parts(atom, anchors, assume):
    x, sign = atom
    n = anchors[x]
    a, b = abs(n), 0
    magnitude = f"Digits.magnitude{a}" if x in NAMES or x.startswith("Digits.") else numeral(a)
    proof = f"(Digits.natural {magnitude})"
    if n < 0:
        proof = f"(Digits.swap {proof})"
        a, b = b, a
    if x in NAMES:
        proof = f"(Digits.replace {assume(x)} {proof})"
    if sign == -1:
        proof = f"(Digits.swap {proof})"
        a, b = b, a
    return a, b, proof


def positive(terms, anchors, assume):
    a = b = 0
    proof = "(Digits.natural zero₀)"
    for atom in reversed(terms):
        c, d, p = parts(atom, anchors, assume)
        proof = f"(Digits.join {p} {proof} {add(c, a)} {add(d, b)})"
        a, b = c + a, d + b
    if a <= b:
        raise ValueError("expected a strictly positive sum of constants")
    gap = a - b - 1
    return f"(Digits.positive {proof} {add(b, gap, 1)})"
