#!/usr/bin/env python3
"""Path-resolution audit: sweep every suite script for $HERE-anchored
references to the SHARED resources (run_test.sh, behaviours/, the tools,
the mtest-replay machinery) and verify each resolves from the script's
own directory.

Targets the stale-relative-depth bug class (../../behaviours vs
../../../behaviours etc.) that produced five failures this month.
cd-dependent deck paths (./run.sh, ../deck.rad after an explicit cd)
are deliberately excluded: they are legitimate.
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.abspath(__file__))
SKIP = {".git", "src", "include", "__pycache__", "metric_wk", "wk",
        "wk0", "gen", "gentwin", "leg", "capwk"}
EXTS = (".sh", ".py")
# shared-resource references (the bug class): run_test.sh, behaviours/,
# the shared tools, the mtest-replay machinery
PAT = re.compile(
    r"""\$HERE/((?:\.\./)*(?:run_test\.sh|behaviours/[\w.\-]+|tools/[\w.\-/]+|mtest-replay/[\w.\-/]+))""")
# python-side: os.path.join(HERE, "..", ...) chains
PAT_PY = re.compile(
    r"""(?:HERE|__file__),\s*((?:["']\.\.["'],\s*)+["']([\w.\-]+(?:/[\w.\-]+)*)["'])""")


def audit_file(path):
    hits = []
    try:
        src = open(path, errors="ignore").read()
    except OSError:
        return hits
    base = os.path.dirname(path)
    for m in PAT.finditer(src):
        ref = m.group(1)
        full = os.path.normpath(os.path.join(base, ref))
        if os.path.exists(full):
            continue
        if src[m.end():m.end() + 1] == "$":
            # parameterised tail (e.g. behaviours/SoundSp${v^}.mfront —
            # the regex stops before the ${...}): resolve by prefix-match
            # against the containing directory
            pdir = os.path.dirname(full)
            pbase = os.path.basename(ref)
            try:
                if any(e.startswith(pbase) for e in os.listdir(pdir)):
                    continue
            except OSError:
                pass
        hits.append((path, "$HERE/" + ref))
    for m in PAT_PY.finditer(src):
        dirs = re.findall(r'["\']\.\.["\']', m.group(1))
        tail = m.group(2)
        full = os.path.normpath(os.path.join(base, *[".."] * len(dirs), tail))
        if not os.path.exists(full):
            hits.append((path, "join(HERE, ....., " + tail + ")"))
    # variable indirection: VAR=$HERE/... then $VAR/<shared-resource>
    var_dirs = {}
    for m in re.finditer(r"(\w+)=(\$HERE(?:/(?:\.\./))+)([\w.]*)", src):
        depth = m.group(2).count("..")
        var_dirs[m.group(1)] = depth
    for var, depth in var_dirs.items():
        for m in re.finditer(r"\$" + var + r"/((?:[\w.\-]+/)*[\w.\-]+)", src):
            tail = m.group(1)
            if not (tail.startswith("behaviours") or tail.startswith("tools")
                    or tail.startswith("mtest-replay") or "run_test" in tail):
                continue
            full = os.path.normpath(
                os.path.join(base, *[".."] * depth, tail))
            if not os.path.exists(full):
                hits.append((path, f"${var}/{tail} ({depth} levels)"))
    return hits


def main():
    bad = []
    scanned = 0
    for dirpath, dirnames, filenames in os.walk(ROOT):
        dirnames[:] = [d for d in dirnames if d not in SKIP]
        for fn in filenames:
            if not fn.endswith(EXTS):
                continue
            p = os.path.join(dirpath, fn)
            scanned += 1
            bad += audit_file(p)
    print(f"scanned {scanned} scripts")
    if not bad:
        print("PATH AUDIT PASSED (all shared-resource references resolve)")
        return 0
    for p, ref in bad:
        print(f"STALE: {p}: {ref}")
    print(f"PATH AUDIT FAILED ({len(bad)} stale references)")
    return 1


if __name__ == "__main__":
    sys.exit(main())