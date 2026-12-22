"""Keep excluded effects out and include every reachable definition."""
import unittest

import diagnostics
import module_api
from test_programs import Capture


FOLDER = """[@@@vox.only limit]
let render n = Printf.printf "%d" n
let pos x = if x < 0 then 0 else x
let bound x = if x > 100 then 100 else pos x
let allowed (_ : int) answer = 0 <= answer && answer <= 100
let limit x = bound x [@@vox.ensures allowed]
let () = render (limit 127)
"""


class Focus(Capture):
    def included(self, source):
        return [d["name"] for d in self.inspect(source)]

    def test_contract_and_transitive_call(self):
        self.assertEqual(self.included(FOLDER), ["pos", "bound", "allowed", "limit"])

    def test_multiple_requests_preserve_declaration_order(self):
        src = "[@@@vox.only zero]\n" + FOLDER + "let zero x = if pos x > 0 then 0 else pos x\n"
        self.assertEqual(self.included(src), ["pos", "bound", "allowed", "limit", "zero"])

    def test_local_shadow_does_not_reach_the_printer(self):
        src = FOLDER.replace("let limit x = bound x", "let limit x = let render = 0 in bound render")
        self.assertEqual(self.included(src), ["pos", "bound", "allowed", "limit"])

    def test_selected_helper_must_be_supported(self):
        src = FOLDER.replace("let pos x = if", "let pos x = render x; if")
        with self.assertRaises(diagnostics.Issue):
            self.inspect(src)

    def test_no_silently_skipped_annotation(self):
        for extra in ("let omitted b = b = true [@@vox.check]",
                      "let bad x = (x + 1) [@vox.wrap]",
                      "let mistake x = x [@@vox.chek]"):
            with self.subTest(extra=extra), self.assertRaises(diagnostics.Issue):
                self.inspect(FOLDER + extra + "\n")

    def test_selection_is_explicit_and_unambiguous(self):
        for change in ("", "[@@@vox.only]", "[@@@vox.only unknown]", "[@@@vox.only 1]",
                       "[@@@vox.only limit] [@@@vox.only limit]", "[@@@vox.only render]"):
            with self.subTest(marker=change), self.assertRaises(diagnostics.Issue):
                self.inspect(FOLDER.replace("[@@@vox.only limit]", change))
        with self.assertRaisesRegex(diagnostics.Issue, "ambiguous top-level"):
            self.inspect(FOLDER + "let limit x = x + 1\n")

    def test_reject_stale_selection(self):
        with self.assertRaisesRegex(diagnostics.Issue, "stale"):
            self.inspect(FOLDER, replaced=FOLDER.replace("only limit", "only pos"))

    def test_reports_are_separate_per_unit(self):
        data = dict(unit="Client", selection={"included": ["one"]},
                    libraries=[dict(unit="Library", selection={"included": ["two"]})])
        self.assertEqual(module_api.selections(data)["selections"],
                         {"Client": data["selection"], "Library": data["libraries"][0]["selection"]})
        self.assertEqual(module_api.selections({"unit": "Full"}), {})


if __name__ == "__main__":
    unittest.main()
