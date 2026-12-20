"""Match the capture's complete type against one concrete application."""


def arguments(fn, inputs, output, *, admissible=None):
    seen = {}

    def match(template, actual):
        if template[0] == "param":
            if admissible and not admissible(actual):
                return False
            return seen.setdefault(template[1], actual) == actual
        if template[0] != actual[0] or len(template) != len(actual):
            return False
        first = 1 if template[0] in ("tuple", "arrow") else 2
        return (template[:first] == actual[:first] and
                all(match(x, y) for x, y in zip(template[first:], actual[first:], strict=True)))

    if (len(inputs) == len(fn["inputs"])
            and all(match(t, x) for t, x in zip(fn["inputs"], inputs))
            and match(fn["output"], output)
            and len(seen) == fn["arity"]):
        return tuple(seen[i] for i in range(fn["arity"]))
    return None
