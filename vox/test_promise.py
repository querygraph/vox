"""A caller may assume the rules of the functions it calls and nothing else."""
import unittest

import machine_promise
from machine_promise import Promise

TICKET = Promise("Fare", "ticket")
TOTAL = Promise("Family", "total", (TICKET,))
END = '(x : "std.Int.ℤ") → "vox.Code.f" x'


class Premises(unittest.TestCase):
    def refuse(self, statement, promises, message="must assume exactly"):
        with self.assertRaisesRegex(ValueError, message):
            machine_promise.audit("contract_f", statement, promises)

    def test_exact(self):
        for promises in ((), (TICKET,), (TICKET, TOTAL)):
            machine_promise.audit("contract_f", machine_promise.opening(promises) + END, promises)

    def test_type_parameters_come_first(self):
        types = "(A₀ : Type 0) → (Item : Type 0) → "
        statement = types + machine_promise.opening((TICKET,)) + END
        machine_promise.audit("contract_f", statement, (TICKET,))
        self.refuse(types + END, (TICKET,))
        self.refuse("(p : \"Prim.⊥\") → " + statement, (TICKET,))

    def test_missing(self):
        self.refuse(END, (TICKET,))
        self.refuse(machine_promise.opening((TICKET,)) + END, (TICKET, TOTAL))

    def test_missing_rule(self):
        shape, _, _ = machine_promise.opening((TICKET,)).partition(' → "vox')
        self.refuse(shape + " → " + END, (TICKET,))

    def test_different(self):
        self.refuse(machine_promise.opening((Promise("Fare", "refund"),)) + END, (TICKET,))
        self.refuse(machine_promise.opening((Promise("Toll", "ticket"),)) + END, (TICKET,))

    def test_order(self):
        self.refuse(machine_promise.opening((TOTAL, TICKET)) + END, (TICKET, TOTAL))

    def test_rule_about_another_function(self):
        start = machine_promise.opening((TICKET, TOTAL))
        other = start.replace("Rule₀total\" given₀Fare₀ticket given₀Family₀total",
                              "Rule₀total\" given₀Family₀total given₀Family₀total")
        self.assertNotEqual(start, other)
        self.refuse(other + END, (TICKET, TOTAL))

    def test_visible_predicate(self):
        premise = '"vox.Interface.Of_Fare.valid" lo₀ hi₀ x → '
        machine_promise.audit("contract_f", machine_promise.opening((TICKET,)) + premise + END, (TICKET,))

    def test_extra(self):
        extra = machine_promise.opening((TICKET,))
        self.refuse(extra + END, (), "additional promise")
        self.refuse(extra + extra + END, (TICKET,), "additional promise")
        late = '(x : "std.Int.ℤ") → "vox.Interface.Of_Fare.Rule₀ticket" x → "vox.Code.f" x'
        self.refuse(extra + late, (TICKET,), "additional promise")
        self.refuse(late, (), "additional promise")


if __name__ == "__main__":
    unittest.main()
