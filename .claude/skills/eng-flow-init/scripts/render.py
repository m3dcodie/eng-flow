#!/usr/bin/env python3
"""
Render one eng-flow-init template layer into a target directory.

Usage: render.py <layer-dir> <target-dir> <vars.json> [--overwrite REL_PATH ...]

Path mapping, per path component:
  dot-foo   -> .foo        (keeps .gitignore/.claude/.github from acting on the plugin repo)
  __PKG__   -> vars["PKG"]
  *.tmpl    -> suffix stripped (keeps a template CLAUDE.md from loading as live instructions)

Contents: every __KEY__ for KEY in vars is replaced. Files that already exist in
the target are left alone (that's what makes re-runs safe), unless their mapped
relative path is passed with --overwrite. Prints one line per file: "create",
"overwrite" or "skip".
"""
import json
import os
import sys


def map_component(part, pkg):
    if part.startswith("dot-"):
        part = "." + part[len("dot-"):]
    part = part.replace("__PKG__", pkg)
    if part.endswith(".tmpl"):
        part = part[: -len(".tmpl")]
    return part


def main():
    args = sys.argv[1:]
    if len(args) < 3:
        print(__doc__, file=sys.stderr)
        return 2
    layer, target, vars_path = args[:3]
    overwrite = set()
    rest = args[3:]
    while rest:
        flag = rest.pop(0)
        if flag != "--overwrite" or not rest:
            print(f"render.py: bad argument {flag!r}", file=sys.stderr)
            return 2
        overwrite.add(rest.pop(0))

    with open(vars_path, encoding="utf-8") as f:
        values = json.load(f)
    pkg = values["PKG"]

    for dirpath, _dirnames, filenames in sorted(os.walk(layer)):
        for name in sorted(filenames):
            src = os.path.join(dirpath, name)
            rel_src = os.path.relpath(src, layer)
            rel = os.path.join(*(map_component(p, pkg) for p in rel_src.split(os.sep)))
            dest = os.path.join(target, rel)
            if os.path.exists(dest) and rel not in overwrite:
                print(f"  skip      {rel} (exists)")
                continue
            action = "overwrite" if os.path.exists(dest) else "create"
            with open(src, encoding="utf-8") as f:
                text = f.read()
            for key, value in values.items():
                text = text.replace(f"__{key}__", str(value))
            os.makedirs(os.path.dirname(dest) or ".", exist_ok=True)
            with open(dest, "w", encoding="utf-8") as f:
                f.write(text)
            print(f"  {action:<9} {rel}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
