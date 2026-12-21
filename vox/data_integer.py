"""Signed scalar observations on immutable data, with no machine arithmetic.

A quantified ℤ is a conservative extension of the compiler's int. The
program can only keep, compare and select those values or use a literal.
The data model may never infer that an addition in this fragment fits.
"""
import replay

# The three answers in each row are for less, equal and greater, in order.
TABLE = {
    "<": "true false false", "<=": "true true false",
    "=": "false true false", "<>": "true false true",
    ">": "false false true", ">=": "false true true",
}

COMPARE = """abbrev orderNat₀ : Bool → Bool → Bool → ℕ → ℕ → Bool
orderNat₀ _ eq₀ _ zero₀ zero₀ = eq₀
orderNat₀ lt₀ _ _ zero₀ (suc₀ _) = lt₀
orderNat₀ _ _ gt₀ (suc₀ _) zero₀ = gt₀
orderNat₀ lt₀ eq₀ gt₀ (suc₀ x₀) (suc₀ y₀) = orderNat₀ lt₀ eq₀ gt₀ x₀ y₀

abbrev orderInt₀ : Bool → Bool → Bool → ℤ → ℤ → Bool
orderInt₀ lt₀ eq₀ gt₀ (pos₀ x₀) (pos₀ y₀) = orderNat₀ lt₀ eq₀ gt₀ x₀ y₀
orderInt₀ _ _ gt₀ (pos₀ _) (negsuc₀ _) = gt₀
orderInt₀ lt₀ _ _ (negsuc₀ _) (pos₀ _) = lt₀
orderInt₀ lt₀ eq₀ gt₀ (negsuc₀ x₀) (negsuc₀ y₀) = orderNat₀ gt₀ eq₀ lt₀ x₀ y₀"""

TWICE = """abbrev doubleNat₀ : ℕ → ℕ
doubleNat₀ n₀ = n₀ + n₀"""


def number(n):
    sign, magnitude = ("pos₀", n) if n >= 0 else ("negsuc₀", -n - 1)
    digits = replay.numeral(magnitude).replace("twiceNat", "doubleNat₀")
    return f"({sign} {digits.replace('zero', 'zero₀').replace('suc', 'suc₀')})"


def support(body):
    return [text for name, text in (("orderInt₀", COMPARE), ("doubleNat₀", TWICE)) if name in body]


def cases(name):
    return [f"(negsuc₀ {name})", "(pos₀ zero₀)", f"(pos₀ (suc₀ {name}))"]
