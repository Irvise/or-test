#!/usr/bin/env python3
"""Deck audit: enforce the crystal single-element BC rule (see tests/README).

Bug class (2026-09): crystal single-element decks that drive /IMPDISP
on nodes carrying NO boundary condition blow up shortly after yield
onset; the /DT/NODA/CST mass scaling tames the blow-up and the run
"recovers" into a plausible-looking but bogus state (stresses scatter
+-16% with the recovery path, baselines silently poisoned).

Rule (for crystal single-element decks: 1 BRICK + MFront_crystal law):
every node driven by /IMPDISP must carry at least one /BCS translation
constraint. The fully-fixed style (111, uniaxial-strain kinematics) is
the suite convention for the fast-rate tied-slip decks; the
laterally-fixed style is proven clean for the slow relax decks. What
poisons runs is the FREE driven face (zero constraints) — exactly what
this audit catches.

Scope note: the free-driven-face style is fine for multi-element decks
(dogbones run stably), so the check is deliberately scoped; widening it
to all decks would false-flag ~35 legitimate decks.

If a future deck legitimately needs a free driven group, add its path
to EXEMPT below with a comment explaining why.

Exit code: 0 = clean, 1 = violation found (wired into run_all.sh).
"""
import glob
import os
import re
import sys

EXEMPT = set()  # deck paths exempt from the driven-group BC rule


def parse_groups(src):
    """Map /GRNOD/NODE id -> set(int node ids)."""
    groups = {}
    for m in re.finditer(
        r"/GRNOD/NODE/(\d+)\n[^\n]*\n((?:\s+[\d ]+\n)+)", src
    ):
        groups[int(m.group(1))] = set(int(x) for x in m.group(2).split())
    return groups


def parse_impdisp_groups(lines):
    """Node-group ids referenced by /IMPDISP cards."""
    imp_ids = []
    for i, line in enumerate(lines):
        if not line.startswith("/IMPDISP"):
            continue
        for j in range(i + 1, min(i + 9, len(lines))):
            t = lines[j].strip()
            if not t or t.startswith("#"):
                continue
            if t.startswith("/"):
                break
            parts = t.split()
            if len(parts) >= 6 and parts[1].isalpha() and parts[0].isdigit():
                imp_ids.append(int(parts[4]))
                break
    return imp_ids


def parse_fixed(src, groups):
    """Per-direction fixed-node sets from /BCS translation flags."""
    fixed = {0: set(), 1: set(), 2: set()}
    for m in re.finditer(r"^ +([01]{3}) +[01]{3} +\d+ +(\d+)\s*$", src, re.M):
        tra, gid = m.group(1), int(m.group(2))
        for d in range(3):
            if tra[d] == "1":
                fixed[d] |= groups.get(gid, set())
    return fixed


def brick_count(src):
    """Number of /BRICK solid elements in the deck."""
    n, in_brick = 0, False
    for line in src.splitlines():
        if line.startswith("/BRICK"):
            in_brick = True
            continue
        if in_brick:
            s = line.strip()
            if not s or s.startswith("#"):
                continue
            if s.startswith("/"):
                in_brick = False
                continue
            parts = s.split()
            if len(parts) >= 8 and all(
                p.lstrip("-").isdigit() for p in parts[:8]
            ):
                n += 1
    return n


def audit_deck(path):
    """Return a list of (group_id, unconstrained_count) violations."""
    with open(path, errors="ignore") as fh:
        lines = fh.read().splitlines()
    src = "\n".join(lines)
    imp_ids = parse_impdisp_groups(lines)
    if not imp_ids:
        return []
    # scope: single-element decks with a crystal user law only
    mat_titles = re.findall(r"^/MAT/USER\d+/\d+\n(.+)", src, re.M)
    if not any("crystal" in t.lower() for t in mat_titles):
        return []
    if brick_count(src) != 1:
        return []
    groups = parse_groups(src)
    fixed = parse_fixed(src, groups)
    any_fixed = fixed[0] | fixed[1] | fixed[2]
    bad = []
    for gid in sorted(set(imp_ids)):
        members = groups.get(gid, set())
        if not members:
            continue
        free = members - any_fixed
        if free:
            bad.append((gid, len(free)))
    return bad


def main():
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    os.chdir(root)
    decks = sorted(
        set(glob.glob("tests/**/*_0000.rad", recursive=True))
        | set(glob.glob("*_0000.rad"))
    )
    decks = [
        f
        for f in decks
        if "/wk" not in f and "/leg/" not in f and f not in EXEMPT
    ]
    n_bad = 0
    for deck in decks:
        bad = audit_deck(deck)
        if bad:
            n_bad += 1
            print(f"{deck}: driven group(s) not fully BC-fixed: {bad}")
    print(f"--- deck audit: {len(decks)} deck(s) checked, {n_bad} violation(s)")
    return 1 if n_bad else 0


if __name__ == "__main__":
    sys.exit(main())
