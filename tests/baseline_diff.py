#!/usr/bin/env python3
"""Compare one run_metric.sh output line against the golden baseline.

usage: baseline_diff.py [--old "<baseline line>"] "<new metric line>"

The default source is tests/baseline/results.txt.  `--old` lets
check_baseline.sh compare against the line it just read without
duplicating the tolerance logic here.

Used inline by run_all.sh (no re-run needed) and available standalone.
Tolerances:
  cycles: exact
  energy / stress components: 1e-4 relative
  mdiff (extreme cases): absolute 10.0 percentage points
Exit codes: 0 ok/drift-free, 1 DRIFT or absent baseline line.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
BASE = os.path.join(HERE, "baseline", "results.txt")
TOL_E = 1e-4
TOL_MDIFF = 10.0   # absolute percentage points


def parse(line):
    d = {}
    for tok in line.split()[1:]:
        if "=" in tok:
            k, v = tok.split("=", 1)
            d[k] = v
    return d


def main():
    args = sys.argv[1:]
    old_line = None
    if args and args[0] == "--old":
        if len(args) != 3:
            print(__doc__)
            return 2
        old_line = args[1]
        new_line = args[2]
    else:
        if len(args) != 1:
            print(__doc__)
            return 2
        new_line = args[0]
    new = parse(new_line)
    case = new_line.split()[0]
    if "cycles" not in new:
        # not a metric line (e.g. dispatch's verdict line — gated
        # in-branch, deliberately not baselined)
        print(f"{case}: not a metric line, drift check skipped")
        return 0
    old = None
    if old_line is not None:
        old = parse(old_line)
    elif os.path.exists(BASE):
        for line in open(BASE):
            if line.split() and line.split()[0] == case:
                old = parse(line)
    if old is None:
        print(f"{case}: no baseline line (add one via check_baseline.sh "
              "--update --cases)")
        return 1
    if old == new:
        return 0
    # per-key comparison with tolerances
    drifts = []
    if old.get("cycles") != new.get("cycles"):
        drifts.append(f"cycles {old.get('cycles')} -> {new.get('cycles')}")
    for key, tol in (("energy", TOL_E), ("mdiff", TOL_MDIFF)):
        o, n = old.get(key), new.get(key)
        if o is None or n is None or o == n:
            continue
        o, n = float(o), float(n)
        limit = tol * max(abs(o), 1e-30) if key == "energy" else tol
        if abs(n - o) > limit and abs(n - o) > 1e-9:
            drifts.append(f"{key} {o:g} -> {n:g}")
    s1 = [t for t in (old.get("stress") or "").split(",") if t.strip()]
    s2 = [t for t in (new.get("stress") or "").split(",") if t.strip()]
    if s1 and s2 and len(s1) == len(s2):
        for i, (a, b) in enumerate(zip(s1, s2)):
            a, b = float(a), float(b)
            if (abs(a - b) > TOL_E * max(abs(a), 1e-30)
                    and abs(a - b) > 1e-9):
                drifts.append(f"stress[{i}] {a:g} -> {b:g}")
    if drifts:
        print(f"{case}: " + "; ".join(drifts))
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
