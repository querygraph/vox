"""Use one description of each standard short-circuit search.

A Boolean search stops when its predicate agrees with the returned
bit. The two other operations stop at the first true predicate.
"""
from enum import Enum

from machine_types import BOOL, MAYBE_INT, render


class Search(Enum):
    INDEX = "Iarray.find_index"
    ITEM = "Iarray.find_opt"
    ANY = "Iarray.exists"
    ALL = "Iarray.for_all"

    @property
    def decision(self):
        return self in (Search.ANY, Search.ALL)

    @property
    def stop(self):
        return self is not Search.ALL

    @property
    def marker(self):
        return "test" if self.decision else "first"

    @property
    def library(self):
        if self.decision:
            return "Decision"
        return "Found" if self is Search.ITEM else "Search"

    def output(self, item):
        if self.decision:
            return BOOL
        return ["data", "option", item] if self is Search.ITEM else MAYBE_INT

    def plan_type(self, result):
        if self.decision:
            return "Decision.Plan"
        if self is Search.ITEM:
            return "Found.Plan " + render(result[2])
        return "Direct.Plan Bool"

    def assumption(self):
        visits = self.value + " tests increasing positions up to the first "
        if self.decision:
            return visits + str(self.stop).lower() + " result or the end of the input"
        item = "value" if self is Search.ITEM else "index"
        return visits + f"hit and returns its {item} or None"

    def statement(self, promises):
        criterion = promises.get(self.marker, {}).get("name", "the callback")
        if self.decision:
            scope = "some position satisfies" if self.stop else "every position satisfies"
            return f"Proved that the answer is true exactly when {scope} {criterion}."
        result = "the value at the first position" if self is Search.ITEM else "the first position"
        return f"Proved {result} satisfying {criterion} or None when every test fails."
