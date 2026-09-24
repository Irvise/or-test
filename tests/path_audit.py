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
# hardcoded home-directory paths (portability bug class): any /home/<u>/
# occurrence OUTSIDE an accepted env-fallback default is flagged.
PAT_HOME = re.compile(r"/home/\w+/")
# unanchored animation-frame globs (frame-truncation bug class): the
# two-digit-question-mark pattern matches frames A001..A099 only — a
# run producing >=100 frames has its last frame(s) silently excluded
# from the gate (the crystal-rates anim-cleanup bug class). Use the
# explicit A[0-9][0-9][0-9] form.
PAT_FRAMERANGE = re.compile(r"A0\?\?")


def home_hits(src):
    """Hardcoded /home/ occurrences not part of an env-fallback default.

    Accepted (portable) forms: shell '${VAR:-/home/...}' defaults,
    python os.environ.get("VAR", "/home/...") defaults (the get( call
    may sit on a previous line), and comment lines. Everything else is
    a portability break.
    """
    hits = []
    lines = src.splitlines()
    for i, line in enumerate(lines):
        stripped = line.strip()
        if stripped.startswith("#"):
            continue
        for m in PAT_HOME.finditer(line):
            pre = line[:m.start()]
            # shell ${VAR:-/home/...} default
            if re.search(r"\$\{[A-Za-z_]+:-[^}]*$", pre):
                continue
            # python os.environ.get("VAR", "/home/...") default — the
            # get( may be on this line or the previous one(s)
            if re.search(r"os\.environ\.get\(\s*[\"'][\w]+[\"']\s*,"
                         r"\s*[\"']?$", pre):
                continue
            prev = "\n".join(lines[max(0, i - 2):i])
            if re.search(r"os\.environ\.get\(\s*[\"'][\w]+[\"']\s*,\s*$",
                         prev):
                continue
            hits.append((i + 1, m.group(0)))
    return hits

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
    for lineno, hit in home_hits(src):
        hits.append((path, f"hardcoded /home/ path (line {lineno}): {hit}"))
    for i, line in enumerate(src.splitlines(), 1):
        s = line.strip()
        if s.startswith("#"):
            continue
        if PAT_FRAMERANGE.search(line):
            hits.append((path, f"unanchored 2-digit frame glob "
                               f"(line {i}) — matches frames A001..A099 "
                               "only; use the explicit A[0-9][0-9][0-9] "
                               "form"))
    # SUITE-depth check: a script at tests/<a>[/<b>]/f.sh sits
    # (1 + depth) levels above the repo root; flag SUITE definitions
    # whose '..' count does not match
    rel = os.path.relpath(path, os.path.commonpath(
        [path, os.path.join(path, *[os.pardir] * 6)])) if False else None
    m = re.search(r'SUITE="\$\(cd [^"]*?((?:/\.\.)+) && pwd"\)', src)
    if m and "/tests/" in path:
        depth = path.split("/tests/")[1].count("/")
        want = depth + 1
        got = m.group(1).count("..")
        if got != want:
            hits.append((path, f"SUITE depth {got} != expected {want} "
                               "for this directory level"))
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


def audit_root(root):
    """Scan the tree under root; return the list of (path, ref) stale hits."""
    bad = []
    scanned = 0
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = [d for d in dirnames if d not in SKIP]
        for fn in filenames:
            if not fn.endswith(EXTS):
                continue
            p = os.path.join(dirpath, fn)
            scanned += 1
            bad += audit_file(p)
    return bad, scanned


def selftest():
    """Build a synthetic tree with known verdicts and check them."""
    import shutil
    import tempfile
    tmp = tempfile.mkdtemp(prefix="path_audit_selftest_")
    try:
        # resource layout: behaviours/ at two depths, tools/ missing
        os.makedirs(os.path.join(tmp, "behaviours"))
        open(os.path.join(tmp, "behaviours", "SoundSpBase.mfront"), "w").close()
        open(os.path.join(tmp, "behaviours", "Real.mfront"), "w").close()
        open(os.path.join(tmp, "run_test.sh"), "w").close()

        # fixtures assembled via %-formatting so this file's own source
        # never matches the audit patterns it tests for
        cases = [
            # good: resolves
            ('R="$HERE/%srun_test.sh"\n' % "../", 0),
            # good: parameterised tail, prefix match exists
            ('R="$HERE/%sbehaviours/SoundSp${v^}.mfront"\n' % "../", 0),
            # stale: no such behaviour, no prefix match either
            ('R="$HERE/%sbehaviours/MissingThing.mfront"\n' % "../", 1),
            # stale: tools/ subtree does not exist at all
            ('R="$HERE/%stools/nope/helper.sh"\n' % "../", 1),
            # stale: python-side join chain pointing at nothing
            (
                'B = os.path.join(HERE, ' + '"..", "..", "behaviours", '
                + '"gone.mfront")\n',
                1,
            ),
        ]
        n_bad_expect = 0
        for i, (body, want) in enumerate(cases):
            n_bad_expect += want
            sub = os.path.join(tmp, f"case{i}")
            os.makedirs(sub)
            with open(os.path.join(sub, "run.sh"), "w") as fh:
                fh.write(body)
        bad, scanned = audit_root(tmp)
        # only the six run.sh scripts count
        if len(bad) != n_bad_expect:
            print(f"SELFTEST FAILED: expected {n_bad_expect} stale hits, "
                  f"got {len(bad)}: {bad}")
            return 1
        print("PATH AUDIT SELFTEST PASSED "
              f"({len(cases)} synthetic scripts, {n_bad_expect} stale)")
        return 0
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def main():
    if "--selftest" in sys.argv:
        return selftest()
    root = os.path.dirname(os.path.abspath(__file__))
    bad, scanned = audit_root(root)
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