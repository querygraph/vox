"""Turn a positive combination of bounds into a checked AnTT path.

A string is an atom, (e,) its negation and (a,b) their sum. Preserve
association, subtraction and every shift until a checked cancellation
or distribution transports the original expression.
"""
from data_shapes import indexed
from machine_linear import search
from machine_order import Fact, Term, compose
from machine_types import ZERO

ONE = f"(suc_ℤ {ZERO})"


def tree(term):
    result = term.base
    if term.tree:
        op, a, b = term.tree
        right = tree(b)
        result = (tree(a), right if op == "plus" else (right,))
    for step in term.steps:
        result = (result, ONE if step == "+" else (ONE,))
    return result


def show(e):
    if isinstance(e, str):
        return e
    if len(e) == 1:
        return f"(Machine.negative {show(e[0])})"
    return f"(Machine.plus {show(e[0])} {show(e[1])})"


def signed(x, weight):
    return x if weight == 1 else (x,)


def expression(terms):
    result = ZERO
    for atom in reversed(terms):
        result = f"(Machine.plus {show(signed(*atom))} {result})"
    return result


def collect(x, sign, tail):
    if x == ZERO:
        return tail, f"(Linear.skip {expression(tail)})"
    opposite = (x, -sign)
    if opposite not in tail:
        term = show(signed(x, sign))
        return [(x, sign), *tail], f"(Linear.keep {term} {expression(tail)})"
    i = tail.index(opposite)
    rule = "cancel" if sign == 1 else "cancelNeg"
    proof = f"(Linear.{rule} {x} {expression(tail[i+1:])})"
    for other in reversed(tail[:i]):
        proof = f"(Linear.pass {show(signed(*other))} {proof})"
    return tail[:i] + tail[i+1:], proof


def fold(e, tail):
    if isinstance(e, str):
        return collect(e, 1, tail)
    if len(e) == 2:
        a, b = e
        mid, right = fold(b, tail)
        result, left = fold(a, mid)
        return result, f"(Linear.push {right} {left})"
    x = e[0]
    if isinstance(x, str):
        return collect(x, -1, tail)
    if len(x) == 1:
        result, proof = fold(x[0], tail)
        return result, f"(Linear.twiceNeg {proof})"
    a, b = x
    result, proof = fold(((a,), (b,)), tail)
    return result, f"(Linear.distribute {show(a)} {show(b)} {proof})"


def combine(facts):
    if len(facts) == 1:
        f = facts[0]
        return (tree(f.left), (tree(f.right),)), f"\n      (Linear.difference {f.proof})"
    mid = len(facts) // 2
    a, p = combine(facts[:mid])
    b, q = combine(facts[mid:])
    return (a, b), f"(Linear.sum {p} {q})"


class Large(Exception):
    """An inequality would be copied too many times into a proof."""


def weighted(weights):
    """Use the leading two bits directly, then add one column at a time.

    Cancel opposite terms before doubling the remaining sum. Name
    the proof of that sum once. A coefficient of 2**k can then
    reuse one difference through k checked sums. Small coefficients
    need no extra names or intermediate normalization.
    """
    high = max(0, max(weights.values()).bit_length() - 2)
    facts = [f for f, n in weights.items() for _ in range(n >> high)]
    total, bound = combine(facts)
    prefix = []
    for bit in reversed(range(high)):
        terms, proof = fold(total, [])
        name = indexed("carry", bit)
        prefix.append(f"(let {name} = Linear.reduce {bound} {proof} in ")
        carry = ZERO
        for term in reversed(terms):
            carry = (signed(*term), carry)
        total, bound = (carry, carry), f"(Linear.sum {name} {name})"
        facts = [f for f, n in weights.items() if (n >> bit) & 1]
        if facts:
            extra, part = combine(facts)
            total, bound = (total, extra), f"(Linear.sum {bound} {part})"
    terms, proof = fold(total, [])
    return prefix, bound, proof, terms


def certificate(weights, justify, limit):
    if max(weights.values()) > limit:
        raise Large(max(weights.values()))
    prefix, bound, proof, terms = weighted(weights)
    if terms and all(term == (ONE, 1) for term in terms):
        k = Term(ZERO)
        positive = compose(f"(Machine.step {k.shift(i)})" for i in range(1, len(terms)))
        positive = positive or f"(Machine.same {ONE})"
    else:
        positive = justify(terms)
    finish = f"(Linear.finish {bound} {proof} {positive})"
    return "".join(prefix) + finish + ")" * len(prefix)


def derive(order, anchors, justify, limit, missing=None):
    facts = order.facts
    if missing:
        a, b = missing
        facts = (*facts, Fact(b.shift(1), a, "contra₀"))
    # Try a generic result before specializing to target limits.
    for fixed in ({}, anchors):
        weights, _ = search(facts, fixed)
        if weights:
            proof = certificate(weights, justify, limit)
            if missing:
                return f"(Machine.total {a} {b} (λ h. h) (λ contra₀. {proof}))"
            return proof
