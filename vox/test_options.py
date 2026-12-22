"""The presence bit and payload are one observed value on each path."""
import unittest

import derive
from diagnostics import Issue
import machine
import module_api
from module_diagnostic import printer
from machine_types import BOOL, INT, MAYBE_INT, instance
from test_programs import Capture

GET = """let lookup xs i =
  if i >= 0 && i < Iarray.length xs then Some (Iarray.get xs i) else None
let present = function None -> false | Some _ -> true
let exact xs i = present (lookup xs i) = (i >= 0 && i < Iarray.length xs)
[@@vox.check]
"""
REPEATED = """let agrees (a : int option iarray) i j =
  if i < 0 || i >= Iarray.length a || j < 0 || j >= Iarray.length a then true
  else
    let x = Iarray.get a i in
    let y = Iarray.get a j in
    i <> j ||
    (match x with
     | None -> (match y with None -> true | Some _ -> false)
     | Some m -> (match y with Some n -> m = n | None -> false))
[@@vox.check]
"""


class Options(Capture):
    def program(self, source):
        report = dict(intBits=31, arrayLimit=4000, declarations=self.inspect(source))
        return machine.Module(self.file.name, report, module_api.declarations(self.file.name, report))

    def code(self, text, cases=4096):
        return self.program(text).prove(None, derive.Budget(cases))["Code.antt"].decode()

    def witness(self, text, kind):
        with self.assertRaises(Issue) as failure:
            self.code(text)
        problem = failure.exception
        self.assertEqual((problem.code, problem.detail["fault"]["kind"]), ("V110", kind))
        return problem.detail

    def test_generated_cases(self):
        code = self.code(GET)
        self.assertIn("Machine.Calc (Option A₀)", code)
        self.assertIn("Choice.absent A₀", code)
        self.assertIn("Choice.branch", code)
        self.assertIn("safe_present {A₀ = A₀}", code)
        self.assertIn("pub check_exact", code)
        result = self.program("let ok (_ : int) : 'a option = None").model()
        self.assertIn("ok {A₀ = A₀}", result["goals"]["ok"]["goal"])
        self.assertEqual(set(result["support"]), {"Code/Machine.antt", "Code/Choice.antt"})

    def test_bound_payload(self):
        program = self.program("let step = function None -> None | Some x -> Some x\n"
                               "let next x = step (Some (if x < max_int then x + 1 else x))")
        self.assertIn("Choice.valid lo₀ hi₀", program.goal("next")["goal"])
        proof = self.code("let keep (x : int option) (_ : bool option) = x", 4)
        self.assertIn("Choice.valid lo₀ hi₀ p₀", proof)
        self.assertIn("(some₀ p₀)", proof)
        with self.assertRaises(Issue) as limit:
            self.code("let keep (x : int option) (_ : bool option) = x", 3)
        self.assertEqual(limit.exception.code, "V402")

    def test_repeated_reads(self):
        for ty in ("int", "bool"):
            with self.subTest(ty=ty):
                code = self.code(REPEATED.replace("int option", ty + " option"))
                for lemma in ("Choice.observe", "Choice.agree", "Choice.different"):
                    self.assertIn(lemma, code)
                read = self.code(f"""let load (a : {ty} option iarray) i =
  if i >= 0 && i < Iarray.length a then Iarray.get a i else None""")
                self.assertEqual("Choice.bounded" in read, ty == "int")

    def test_presence_without_reading(self):
        code = self.code("""let present (xs : 'a option iarray) i =
  if 0 <= i && i < Iarray.length xs then
    match Iarray.get xs i with Some _ -> true | None -> false
  else false""")
        self.assertIn("Choice.observe", code)
        self.assertNotIn("Choice.valid", code)

    def test_polymorphic_replay(self):
        generic, concrete = ["param", 0], BOOL
        for _ in range(3):
            self.assertEqual(printer(generic), printer(concrete))
            generic = ["data", "option", generic]
            concrete = ["data", "option", concrete]
        with self.assertRaisesRegex(ValueError, "unsupported native result"):
            printer(["data", "list", INT])

    def test_concrete_faults(self):
        bad = self.witness("let step = function None -> None | Some i -> Some (i + 1)", "overflow")
        self.assertEqual(bad["inputs"], [{"tag": "Some", "value": 2**30 - 1}])
        self.assertEqual(bad["observed"]["value"], {"tag": "Some", "value": -(2**30)})
        bad = self.witness("let f i = let _ = Some (i + 1) in None", "overflow")
        self.assertEqual(bad["observed"]["value"], {"tag": "None"})
        bad = self.witness("""let f a =
  Iarray.length a = 0 ||
  (match Iarray.get a 0 with None -> false | Some x -> x >= min_int) [@@vox.check]""", "property")
        self.assertEqual(bad["inputs"], [dict(length=1, default={"tag": "None"}, cells=[])])
        bad = self.witness("""let f a =
  if Iarray.length a = 0 then None else
    match Iarray.get a 0 with None -> None | Some x -> Some (x + 1)""", "overflow")
        self.assertEqual(bad["inputs"][0]["cells"], [
            dict(index=0, value={"tag": "Some", "value": 2**30 - 1})])
        self.witness(GET.replace("i < Iarray", "i <= Iarray"), "bounds")

    def test_option_guard_is_an_ordered_test(self):
        cases = """let step v = match v with
  | Some x when x < max_int -> x + 1
  | None -> 0
  | Some y -> y"""
        explicit = "let step v = match v with None -> 0 | Some x -> if x < max_int then x + 1 else x"
        self.assertEqual(self.code(cases), self.code(explicit))
        bad = self.witness(cases.replace("x <", "x <="), "overflow")
        self.assertEqual(bad["inputs"], [{"tag": "Some", "value": 2**30 - 1}])
        self.assertEqual(bad["observed"]["value"], -(2**30))

    def test_payload_scope(self):
        self.code("""let f n = function
  | Some _ when n = max_int -> n
  | None when n < max_int -> n + 1
  | Some n when n < max_int -> n + 1
  | Some m -> m
  | _ -> n""")
        case = """let f = function
  | Some a when a = max_int -> 0
  | Some b when b + 1 > 0 -> b + 1
  | _ -> 0"""
        self.code(case)
        bad = self.witness(case.replace("a = max_int", "a = min_int"), "overflow")
        self.assertEqual(bad["inputs"], [{"tag": "Some", "value": 2**30 - 1}])

    def test_reached_guard(self):
        case = """let room x = x < max_int
let take x = x < 0 [@@vox.requires room]
let f = function
  | Some a when a = max_int -> false
  | Some b when take b -> true
  | _ -> false"""
        self.code(case)
        bad = self.witness(case.replace("a = max_int", "a = 0"), "precondition")
        self.assertEqual(bad["fault"]["function"], "take")
        self.assertEqual(bad["inputs"], [{"tag": "Some", "value": 2**30 - 1}])
        self.assertFalse(bad["observed"]["value"])

    def test_shared_default(self):
        src = """let fetch a = function
  | Some i when i >= 0 && i < Iarray.length a -> Iarray.get a i
  | _ -> 0"""
        code = self.code(src)
        self.assertEqual(code.count("Choice.share"), 1)
        self.assertEqual(code.count("Choice.branch"), 1)
        self.assertIn("otherwise₀", code)
        self.witness(src.replace("i < Iarray", "i <= Iarray"), "bounds")
        self.witness(src.replace("_ -> 0", "_ -> Iarray.get a 0"), "bounds")

    def test_shared_default_is_lazy(self):
        self.code("""let lucky n = function
  | Some _ when n = max_int -> 0
  | None when n = max_int -> 1
  | _ -> n + 1""")
        bad = self.witness("""let lucky n = function
  | Some _ when n = max_int -> 0
  | _ -> n + 1""", "overflow")
        self.assertEqual(bad["inputs"], [2**30 - 1, {"tag": "None"}])

    def test_captured_arm(self):
        source = "let f fallback x = match x with Some n when n > 0 -> n | _ -> fallback"
        for fault in ("scope", "guard", "subject", "payload", "arity"):
            report = dict(intBits=31, arrayLimit=4000, declarations=self.inspect(source))
            declarations = module_api.declarations(self.file.name, report)
            fn, = declarations
            case, _ = fn["body"]["cases"]
            p = case["pattern"]
            if fault == "scope":
                p["args"][0]["slot"] = fn["params"][0]["slot"]
            if fault == "guard":
                case["guard"]["type"] = INT
            if fault == "subject":
                p["type"] = BOOL
            if fault == "payload":
                p["args"][0]["type"] = BOOL
            if fault == "arity":
                p["args"].clear()
            with self.subTest(fault=fault), self.assertRaises(Issue) as failure:
                machine.Module(self.file.name, report, declarations)
            self.assertEqual(failure.exception.code, "V201")

    def test_nested_defaults(self):
        # No product of the different ways of reaching a wildcard.
        expr = "0"
        for _ in range(16):
            expr = f"(match x with Some n when n > 0 -> n | _ -> {expr})"
        mod = self.program("let get x = " + expr)
        code = mod.model()["code"]
        self.assertEqual(code.count("Choice.share"), 16)
        self.assertLess(len(code), 25000)
        with self.assertRaises(Issue) as failure:
            mod.prove(None, derive.Budget(2))
        self.assertEqual(failure.exception.code, "V402")

    def test_one_fallback(self):
        self.assertNotIn("Choice.share", self.code("let f (x : int) = function Some y -> y | _ -> x"))
        self.assertNotIn("Choice.share", self.code("let f = function None -> 1 | _ -> 0"))
        self.code("let f (x : int option) = match x with _ -> 0")

    def test_standard_option_predicates(self):
        self.code("""let tags (v : int option) =
  match v with
  | None -> Option.is_none v && not (Option.is_some v)
  | Some _ -> Stdlib.Option.is_some v && not (Option.is_none v)
[@@vox.check]""")
        for gate in ("is_none", "is_some"):
            self.code(f"let test (v : int option) = Option.{gate} v")
        with self.assertRaisesRegex(Issue, "int option"):
            self.inspect("let tagged (x : bool option) = Option.is_some x")

    def test_full_option_value(self):
        call = "let read (x : int option) fallback = Option.value x ~default:fallback"
        explicit = """let read (x : int option) fallback =
  let z = fallback in match x with None -> z | Some n -> n"""
        reversed_call = call.replace("x ~default:fallback", "~default:fallback x")
        self.assertEqual(self.code(call), self.code(explicit))
        self.assertEqual(self.code(call), self.code(reversed_call))
        self.code("let read (x : int option) default = Stdlib.Option.value x ~default")
        self.code("""let read default present (x : int option) =
  let selected = Option.value ~default:(max default present) x in
  if Option.is_none x then selected = max default present
  else selected = Option.get x
[@@vox.check]""")
        with self.assertRaises(Issue):
            self.inspect("let read (x : int option) = Option.value x")

    def test_only_a_match_skips_the_fallback(self):
        good = """let first (xs : int iarray) =
  match Some 7 with Some v -> v | None -> Iarray.get xs 0"""
        self.code(good)
        for body in ("(Some 7) ~default:(Iarray.get xs 0)", "~default:(Iarray.get xs 0) (Some 7)"):
            bad = self.witness("let read (xs : int iarray) = Option.value " + body, "bounds")
            self.assertEqual(bad["observed"]["exception"], "Invalid_argument")
        for body in ("(Some 7) ~default:(n + 1)", "~default:(n + 1) (Some 7)"):
            bad = self.witness("let read n = Option.value " + body, "overflow")
            self.assertEqual(bad["inputs"], [2**30 - 1])
            self.assertEqual(bad["observed"], {"value": 7})
        self.witness("let read n = Option.value (Some (n + 1)) ~default:0", "overflow")

    def test_both_standard_arguments_run_once(self):
        code = self.code("""let value (a : int option iarray) b =
  if Iarray.length a = 0 || Iarray.length b = 0 then 0
  else Option.value ~default:(Iarray.get b 0) (Iarray.get a 0)""")
        self.assertEqual(code.split("pub safe_value")[0].count("Machine.read "), 2)

    def test_checked_get(self):
        self.code("""let known (v : int option) = Option.is_some v
let extract (v : int option) = Option.get v [@@vox.requires known]
let read v = if Option.is_none v then 0 else extract v""")
        self.code("""let read (a : int option iarray) i =
  if i >= 0 && i < Iarray.length a && Option.is_some (Iarray.get a i)
  then Option.get (Iarray.get a i) else 0""")
        self.code("let f x = Option.get (Some (x : int))")
        for body in ("Option.get v",
                     "if Option.is_none v then Option.get v else 0",
                     "let _ = Option.get v in 0"):
            bad = self.witness("let read (v : int option) = " + body, "option_get")
            self.assertEqual(bad["inputs"], [{"tag": "None"}])
            self.assertEqual(bad["observed"], {"exception": "Invalid_argument"})
        bad = self.witness("""let swapped (x : int option) (y : int option) =
  if Option.is_some x then Option.get y else 0""", "option_get")
        self.assertEqual([v["tag"] for v in bad["inputs"]], ["Some", "None"])

    def test_source_names_are_not_builtins(self):
        self.code("""let get (n : int) = n
let value (x : int option) default =
  if Option.is_some x then get (Option.get x) else default""")
        with self.assertRaises(Issue):
            self.inspect("""module Option = struct let get _ = 12 end
let value (v : int option) = Option.get v""")

    def test_uniform_types(self):
        a = ["param", 0]
        opt = ["data", "option", a]
        signature = dict(inputs=[a, opt], output=opt, arity=1)
        self.assertEqual(instance(signature, [INT, MAYBE_INT], MAYBE_INT), (INT,))
        for args in ([INT], [BOOL, MAYBE_INT], [INT, ["data", "option", BOOL]]):
            with self.subTest(types=args):
                self.assertIsNone(instance(signature, args, MAYBE_INT))
        self.assertIsNone(instance(signature, [INT, MAYBE_INT], BOOL))

    def test_unsupported(self):
        for text in [
            "let f (x : int option option) = x",
            "let f (x : int iarray option) = x",
            "let f = function Some (x, y) -> x + y | None -> 0",
            "let f = function Some y -> y | Some n when n = 0 -> -1 | None -> 0",
            "let f = function None -> 0 | Some n -> n | _ -> 0",
            "let f = function Some i when i > 0 -> i | x -> 0",
            "let f x = Some x [@@vox.check]\nlet g x = x + 1",
            "let f a = if Iarray.length a = 0 then None else Some a",
            "let f (a : int option option iarray) i = Iarray.get a i",
        ]:
            with self.subTest(text=text), self.assertRaises(Issue) as failure:
                self.code(text)
            self.assertEqual(failure.exception.code, "V201")


if __name__ == "__main__":
    unittest.main()
