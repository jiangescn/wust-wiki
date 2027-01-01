"""Regression tests for the source graph, without third-party dependencies."""

from pathlib import Path
import runpy
import unittest

check = runpy.run_path(str(Path(__file__).with_name("check_coupling.py")))


class CouplingTest(unittest.TestCase):
    def test_dart_cycle_and_part(self):
        edges = check["graph"]({
            "mobile/lib/a.dart": "export './b.dart';\npart 'extra.dart';",
            "mobile/lib/b.dart": "import 'package:wust_wiki/a.dart' show A;",
            "mobile/lib/extra.dart": "part of 'a.dart';",
        })
        paths = check["closure"](edges)
        self.assertEqual(check["cycles"](paths), [("mobile/lib/a.dart", "mobile/lib/b.dart")])
        self.assertEqual(check["count_pairs"](paths, set(edges)), 4)

    def test_vue_and_server(self):
        edges = check["graph"]({
            "app/item.vue": """<script setup lang="ts">
              import type {
                Options
              } from '~/data'
              const load = () => import('~~/server/helper.mjs')
            </script><template>import('./unused')</template>""",
            "app/data/index.ts": "export { label } from '../unused.js'",
            "app/unused.ts": "",
            "server/helper.mjs": "import 'node:path'",
        })
        self.assertEqual(edges["app/item.vue"], {"app/data/index.ts", "server/helper.mjs"})
        self.assertEqual(edges["app/data/index.ts"], {"app/unused.ts"})
        self.assertFalse(check["cycles"](check["closure"](edges)))

    def test_shared_contract(self):
        edges = check["graph"]({
            "app/page.ts": """import type { Login } from '#shared/login'
                /* no longer used
                import { store } from '~~/server/old'
                */
                // import('~~/server/old')""",
            "shared/login.ts": "export type Login = string",
            "server/old.ts": "",
        })
        self.assertEqual(edges["app/page.ts"], {"shared/login.ts"})
        self.assertEqual(list(check["violations"](edges)), [])
        edges["app/page.ts"].add("server/old.ts")
        self.assertEqual(list(check["violations"](edges)), ["app/page.ts -> server/old.ts"])

    def test_feature_entry_and_indirect_paths(self):
        a, b, c = "mobile/lib/tools/example.dart", "mobile/lib/week.dart", "mobile/lib/ui.dart"
        edges = {a: {b}, b: {c}, c: set()}
        self.assertEqual(list(check["violations"](edges)), [f"{a} -> {b}"])
        self.assertEqual(check["count_pairs"](check["closure"](edges), {a, c}), 1)

    def test_reused_feature_views_do_not_pull_in_screens_or_controllers(self):
        prefix = "mobile/lib/"
        bad = check["crosses_boundary"]
        for owner, component in (
            ("home", "exams/presentation"), ("home", "timetable/course_details"),
            ("laundry", "services/laundry"), ("profile", "campus_card/style_sample"),
        ):
            self.assertFalse(bad(prefix + owner + "/item.dart", prefix + component + ".dart"))
        for target in ("profile/tab", "timetable/week_view", "campus_card/page",
                       "campus_card/report_controller", "laundry/overview", "grades/new_store"):
            self.assertTrue(bad(prefix + "home/widget.dart", prefix + target + ".dart"))
        self.assertTrue(bad(prefix + "navigation/tool.dart", prefix + "home/exam_agenda.dart"))
        self.assertFalse(bad(prefix + "campus_card/page.dart", prefix + "campus_card/meter_controller.dart"))

        source = prefix + "home/card.dart"
        view = prefix + "timetable/course_details.dart"
        page = prefix + "timetable/week_view.dart"
        graph = {source: {view}, view: {page}, page: set()}
        self.assertEqual(list(check["violations"](graph)), [f"{source} -> {view} -> {page}"])

    def test_hidden_reverse_dependency_and_part(self):
        prefix = "mobile/lib/"
        files = {
            prefix+"home/today.dart": "import '../bridge.dart';",
            prefix+"bridge.dart": "export 'data.dart' if (dart.library.io) 'academic/store.dart';",
            prefix+"data.dart": "// part 'discarded.dart';\npart 'details.dart';",
            prefix+"details.dart": "part of 'data.dart';",
            prefix+"academic/store.dart": "",
        }
        invalid = list(check["violations"](check["graph"](files)))
        bridge = prefix+"bridge.dart -> "+prefix+"academic/store.dart"
        self.assertCountEqual(invalid, [prefix+"home/today.dart -> "+bridge, bridge])
        self.assertEqual(list(check["private_parts"](files)), [prefix+"data.dart -> details.dart"])

    def test_school_queries_share_transport_but_not_other_business_modules(self):
        prefix = "mobile/lib/foundation/"
        bad = check["crosses_boundary"]
        for folder, name, handler in (("academic", "grades", "query"), ("campus", "laundry", "service")):
            feature = prefix + folder + "/" + name
            src = feature+"_"+handler+".dart"
            parser = feature+"_parser.dart"
            self.assertFalse(bad(src, parser))
            self.assertFalse(bad(src, prefix+"transport.dart"))
            self.assertTrue(bad(parser, prefix+"transport.dart"))
            self.assertTrue(bad(src, prefix+folder+"/other_parser.dart"))
            self.assertTrue(bad(src, prefix+folder+"/other_"+handler+".dart"))
            self.assertTrue(bad(src, "mobile/lib/academic/controller.dart"))
        self.assertTrue(bad(prefix+"academic/grades_query.dart", prefix+"campus/data.dart"))

    def test_wallet_queries_are_independent_of_ui_and_each_other(self):
        src = "mobile/lib/campus_card/report_controller.dart"
        bad = check["crosses_boundary"]
        for dep in ("academic/session", "campus_card/page", "campus_card/meter_controller", "wiki_style"):
            self.assertTrue(bad(src, "mobile/lib/"+dep+".dart"))
        self.assertFalse(bad(src, "mobile/lib/campus_card/operation.dart"))

    def test_school_and_card_data_do_not_import_widgets(self):
        paths = ("foundation/academic/student_parser", "campus_card/new_controller")
        files = {"mobile/lib/"+p+".dart": "import 'package:flutter/material.dart';" for p in paths}
        files["mobile/lib/foundation/system_probe.dart"] = "import 'package:flutter/material.dart';"
        files["mobile/lib/academic/session.dart"] = "export 'package:material_ui/material_ui.dart';"
        self.assertEqual(len(list(check["ui_dependencies"](files))), 3)

    def test_only_composition_receives_concrete_clients(self):
        prefix = "mobile/lib/"
        bad = check["crosses_boundary"]
        for area in ("home", "profile", "campus_card", "timetable", "services", "academic"):
            src = prefix + area + "/item.dart"
            self.assertTrue(bad(src, prefix + "foundation/client.dart"))
            self.assertTrue(bad(src, prefix + "academic/controller.dart"))
        self.assertFalse(bad(prefix+"academic/store.dart", prefix+"foundation/client.dart"))
        self.assertFalse(bad(prefix+"academic/controller.dart", prefix+"navigation/keys.dart"))
        self.assertTrue(bad("server/api.ts", "app/only-client.ts"))


if __name__ == "__main__":
    unittest.main()
