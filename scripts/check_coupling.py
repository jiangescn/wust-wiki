"""Measure first-party source dependencies and reject cycles in the working tree."""

import argparse
from collections import deque
from pathlib import Path
import posixpath
import re
import subprocess

ROOT = Path(__file__).resolve().parents[1]
SCOPES = ("mobile/lib", "app", "server", "shared")
EXCLUDED = ("mobile/lib/third_party/", "app/clarity/", "app/xupt/")
WEB = (".ts", ".tsx", ".mts", ".js", ".mjs", ".vue")
DART_IMPORT = re.compile(
    r'''(?:^\s*(?:import|export|part)\s+|\bif\s*\(dart\.library\.\w+\)\s*)['"]([^'"]+)['"]''', re.M,
)
DART_PART = re.compile(r'''^\s*part\s+['"]([^'"]+)['"]''', re.M)
WEB_IMPORT = re.compile(
    r"""(?:^\s*(?:import|export)\s+(?:(?:type\s+)?(?:[\w$]+\s*,?\s*)?"""
    r"""(?:\{[^}]*\}|\*\s+as\s+[\w$]+)?\s*from\s*)?|\bimport\s*\(\s*)"""
    r"""['"]([^'"]+)['"]""", re.M,
)


def git(*args, data=None):
    return subprocess.run(
        ["git", *args], input=data, cwd=ROOT, stdout=subprocess.PIPE, check=True
    ).stdout


def included(path):
    return not path.startswith(EXCLUDED) and path.endswith(
        ".dart" if path.startswith("mobile/lib/") else WEB
    )


def sources(ref):
    if ref is None:
        listing = git("ls-files", "-co", "--exclude-standard", "-z", "--", *SCOPES)
        return {
            p: (ROOT / p).read_text(encoding="utf-8-sig")
            for p in listing.decode().split("\0") if included(p) and (ROOT / p).is_file()
        }
    commit = git("rev-parse", "--verify", "--end-of-options", ref + "^{commit}").decode().strip()
    listing = git("ls-tree", "-rz", "--name-only", commit, "--", *SCOPES)
    names = [p for p in listing.decode().split("\0") if included(p)]
    requests = "".join(f"{commit}:{p}\n" for p in names)
    blobs = git("cat-file", "--batch", data=requests.encode())
    result = {}
    offset = 0
    for path in names:
        end = blobs.index(b"\n", offset)
        size = int(blobs[offset:end].split()[-1])
        result[path] = blobs[end + 1:end + 1 + size].decode("utf-8-sig")
        offset = end + size + 2
    return result


def resolve(path, target, files):
    if target.startswith(("./", "../")) or (path.endswith(".dart") and ":" not in target):
        base = posixpath.join(posixpath.dirname(path), target)
    elif target.startswith("package:wust_wiki/"):
        base = "mobile/lib/" + target.split("/", 1)[1]
    elif target.startswith(("~/", "@/")):
        base = "app/" + target[2:]
    elif target.startswith("#shared/"):
        base = "shared/" + target[8:]
    elif target.startswith(("~~/", "@@/")):
        base = target[3:]
    else:
        return None
    base = posixpath.normpath(base)
    if base in files:
        return base
    if not path.endswith(".dart"):
        stem = base.removesuffix(".js")
        for root in (stem, stem + "/index"):
            for ext in WEB:
                if root + ext in files:
                    return root + ext
    return None


def source_text(text):
    # Disabled multiline imports and full-line comments are not dependencies.
    return re.sub(r"^[ \t]*//[^\n]*|^[ \t]*/\*[\s\S]*?\*/", "", text, flags=re.M)


def private_parts(files):
    for path, text in files.items():
        if path.endswith(".dart"):
            for target in DART_PART.findall(source_text(text)):
                yield f"{path} -> {target}"


def graph(files):
    edges = {}
    for path, text in files.items():
        if path.endswith(".vue"):
            text = "\n".join(re.findall(r"<script\b[^>]*>(.*?)</script>", text, re.S))
        text = source_text(text)
        pattern = DART_IMPORT if path.endswith(".dart") else WEB_IMPORT
        edges[path] = {
            dep for target in pattern.findall(text)
            if (dep := resolve(path, target, files)) is not None
        }
    return edges


def closure(edges):
    paths = {}
    for start, targets in edges.items():
        pending = list(targets)
        seen = set()
        while pending:
            current = pending.pop()
            if current not in seen:
                seen.add(current)
                pending.extend(edges[current] - seen)
        paths[start] = seen
    return paths


def cycles(paths):
    return sorted({
        tuple(sorted(x for x in reached if start in paths[x]))
        for start, reached in paths.items() if start in reached
    })


def count_pairs(paths, names):
    return sum(len((paths[p] & names) - {p}) for p in names)


def report(label, edges, paths):
    print(label)
    for scope in SCOPES:
        names = {p for p in edges if p.startswith(scope + "/")}
        n = len(names)
        direct = count_pairs(edges, names)
        pairs = count_pairs(paths, names)
        print(f"  {scope}: {n} files, {direct} edges, {pairs} reachable pairs "
              f"({pairs / max(n * (n - 1), 1):.2%})")
    for source, target in (("app", "server"), ("app", "shared"), ("server", "shared")):
        count = sum(d.startswith(target + "/") for a, deps in edges.items()
                    if a.startswith(source + "/") for d in deps)
        print(f"  {source} -> {target}: {count}")
    groups = cycles(paths)
    print(f"  {len(groups)} cyclic groups")
    for group in groups:
        print("   ", ", ".join(group))


# Composition is deliberately one-way, even through a barrel export or a helper.
MOBILE = "mobile/lib/"
FEATURES = (
    "home/", "profile/", "tools/", "exams/", "timetable/", "services/",
    "grades/", "campus_card/", "navigation/", "laundry/",
)
# Share presentation (for example the course sheet), not another feature's
# lifecycle or state. Check full paths so a re-export cannot hide an import.
FEATURE_SCREENS = ("/tab.dart", "/page.dart", "/entry.dart", "/overview.dart", "_page.dart")
FEATURE_STATE = ("_controller.dart", "_store.dart", "/controller.dart", "/store.dart")
ENTRY_POINTS = {
    "main.dart", "dashboard/dashboard.dart", "native_pages.dart", "week.dart",
    "academic.dart", "local_academic.dart", "foundation_service_page.dart",
    "foundation_resource_page.dart", "countdown.dart", "home_agenda.dart",
    "campus_service_views.dart", "academic/store.dart", "academic/controller.dart",
    "foundation/client.dart",
}
PROBES = {
    "foundation/system_probe.dart", "foundation/debug_probe.dart",
    "foundation/slider_acceptance_main.dart", "foundation/slider_isolation_main.dart",
}
COMPOSITION = PROBES | {
    "main.dart", "dashboard/dashboard.dart", "academic/store.dart", "academic.dart",
}
ROUTERS = COMPOSITION | {"foundation_resource_page.dart", "native_pages.dart", "local_academic.dart"}
SCHOOL_MODULE = re.compile(r"foundation/(academic|campus)/(\w+)_(query|service|parser)\.dart")
CARD_CORE = {
    "campus_card/operation.dart", "campus_card/connection.dart",
    "campus_card/access.dart", "campus_card/client.dart", "campus_card/remote.dart",
    "campus_card/models.dart", "campus_card/report.dart", "campus_card/meter.dart",
}


def card_data(path):
    return path in CARD_CORE or (path.startswith("campus_card/") and path.endswith("_controller.dart"))


WIDGET_LIBRARIES = {
    "package:flutter/widgets.dart", "package:flutter/material.dart",
    "package:flutter/cupertino.dart", "package:material_ui/material_ui.dart",
    "package:cupertino_ui/cupertino_ui.dart",
}


def ui_dependencies(files):
    # Widgets in a parser or data controller are a hidden dependency even
    # when the UI import resolves to the SDK instead of a project file.
    for path, text in files.items():
        if not path.startswith(MOBILE):
            continue
        src = path[len(MOBILE):]
        if src not in PROBES and (src.startswith("foundation/") or card_data(src)
                                 or src in {"academic/controller.dart", "academic/session.dart"}):
            for package in DART_IMPORT.findall(source_text(text)):
                if package in WIDGET_LIBRARIES:
                    yield f"{path} -> {package}"


def crosses_boundary(src, dep):
    if src.startswith(("app/", "server/", "shared/")):
        # Either runtime may consume shared contracts. The reverse is forbidden.
        return dep.startswith(("app/", "server/")) and src.split("/")[0] != dep.split("/")[0]
    if not src.startswith(MOBILE) or not dep.startswith(MOBILE):
        return False
    src, dep = src[len(MOBILE):], dep[len(MOBILE):]
    if src.startswith(FEATURES):
        if dep in ENTRY_POINTS:
            return True
        if dep.startswith(FEATURES) and src.partition("/")[0] != dep.partition("/")[0]:
            if src.startswith("navigation/") or card_data(dep):
                return True
            if dep == "timetable/week_view.dart" or dep.endswith(FEATURE_SCREENS + FEATURE_STATE):
                return True
    if dep in {"foundation/client.dart", "academic/store.dart"} and src not in COMPOSITION:
        return True
    if dep == "academic/controller.dart" and src not in ROUTERS:
        return True
    schools = ("foundation/academic/", "foundation/campus/")
    if src.startswith(schools) and dep.startswith(schools) and src.split("/")[1] != dep.split("/")[1]:
        return True
    if src.startswith("foundation/") and src not in PROBES:
        if dep in PROBES or (not dep.startswith("foundation/") and dep not in {
            "json_types.dart", "laundry_sort.dart", "service_endpoints.dart",
        }):
            return True
    if src in {"academic/session.dart", "academic/controller.dart"} and (
        (dep.startswith(FEATURES) and dep != "navigation/keys.dart")
        or dep in {"wiki_page.dart", "wiki_style.dart", "academic/login.dart"}
    ):
        return True
    owner = SCHOOL_MODULE.fullmatch(src)
    if owner:
        other = SCHOOL_MODULE.fullmatch(dep)
        if other and (owner.group(1, 2) != other.group(1, 2) or other[3] != "parser"):
            return True
        if owner[3] == "parser" and dep in {
            "foundation/transport.dart", "foundation/platform.dart", "foundation/auth.dart",
        }:
            return True
    if card_data(src):
        if dep in {"wiki_page.dart", "wiki_style.dart", "campus_card/page.dart"} or dep.startswith("academic/"):
            return True
        if src.endswith("_controller.dart") and dep.endswith("_controller.dart"):
            return True
    return False


def shortest_route(edges, src, dep):
    """Show the import that needs to change, including intermediate exports."""
    queue = deque([(src,)])
    seen = {src}
    while queue:
        route = queue.popleft()
        for node in sorted(edges[route[-1]] - seen):
            if node == dep:
                return " -> ".join((*route, node))
            seen.add(node)
            queue.append((*route, node))
    raise ValueError("No import path between reachable files")


def violations(edges, paths=None):
    for src, deps in (paths if paths is not None else closure(edges)).items():
        for dep in sorted(deps):
            if src != dep and crosses_boundary(src, dep):
                yield shortest_route(edges, src, dep)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--compare", metavar="REV", help="also measure a Git revision")
    args = parser.parse_args()
    files = sources(None)
    edges = graph(files)
    paths = closure(edges)
    if args.compare:
        base = sources(args.compare)
        old = graph(base)
        before = closure(old)
        report(args.compare, old, before)
        print(f"  {len(list(private_parts(base)))} Dart part directives")
        common = {p for p in edges.keys() & old.keys() if p.startswith("mobile/lib/")}
        print(f"  Same {len(common)} Dart files, including paths via new files: "
              f"{count_pairs(before, common)} -> {count_pairs(paths, common)}")
    report("Working tree", edges, paths)
    parts = sorted(private_parts(files))
    print(f"  {len(parts)} Dart part directives")
    for pair in parts:
        print("Shared private library:", pair)
    invalid = sorted([*violations(edges, paths), *ui_dependencies(files)])
    for pair in invalid:
        print("Invalid dependency:", pair)
    return int(bool(cycles(paths) or invalid or parts))


if __name__ == "__main__":
    raise SystemExit(main())
