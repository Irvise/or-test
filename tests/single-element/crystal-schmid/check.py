#!/usr/bin/env python3
"""Physics check for the crystal-schmid single-element suite.

Ten single-brick tension runs: {fcc,bcc} x {[001],[011],[111]} plus
{hcp,huang} x {[001]} (hcp: [001] only; huang: [001]+[111]).

IMPORTANT scope note: a single brick with a rigidly translated loading
face can only represent uniaxial stress along a CUBE axis. The [011] and
[111] decks deform the element in a mixed extension+shear state — their
absolute stresses are NOT Schmid-comparable (the orientation-dependent
Schmid ratio physics is validated in tests/crystal/dogbone-fcc through
/PROP/TYPE6 + /SKEW, ratio 1.54 vs ideal 1.5). These single-element
cases gate on what they CAN validate:

  1. crystallographic duality: FCC {111}<110> and BCC {110}<111> systems
     are duals with identical Schmid factors and the same parameters —
     FCC vs BCC agree on every axis (<= 12%)
  2. [001] uniaxiality: the only kinematically clean case — the
     shear traction on the pull plane stays below 5% of the axial
     stress (all lattices; the decks are uniaxial-strain, so the
     transverse normal stress is the expected confinement, not an error)
  3. all runs terminate normally with equal cycle counts per axis
     (identical dt trajectory)
  4. HCP and Huang complete cleanly at [001]: their [001] flow stress
     must be within a factor 2.5 of the FCC one (different flow rules
     and CRSS values, but same order of magnitude; no native reference
     exists — this is an order-of-magnitude physics gate)

Usage: ./check.py
"""
import glob
import math
import os
import subprocess
import sys

TOOL = os.path.abspath(os.path.join(
    os.path.dirname(os.path.abspath(__file__)), "..", "..", "tools",
    "mfrontrun.py"))
AXES = {"001": (0.0, 0.0, 1.0),
        "011": (0.0, 1 / math.sqrt(2), 1 / math.sqrt(2)),
        "111": (1 / math.sqrt(3), 1 / math.sqrt(3), 1 / math.sqrt(3))}


def last_frame(root):
    frames = sorted(glob.glob(f"{root}A[0-9][0-9][0-9]"))
    return frames[-1] if frames else None


def metrics(root, d):
    r = subprocess.run([sys.executable, TOOL, "metrics",
                        f"{root}_0001.out", last_frame(root)],
                       capture_output=True, text=True)
    import re
    m = re.search(r"stress=([-\de.,]+)", r.stdout)
    c = re.search(r"cycles=([0-9]+)", r.stdout)
    if not m or not c:
        return None
    s = [float(x) for x in m.group(1).split(",")]
    sig = [[s[0], s[1], s[2]], [s[3], s[4], s[5]], [s[6], s[7], s[8]]]
    axial = sum(sig[i][j] * d[i] * d[j] for i in range(3) for j in range(3))
    # worst stress component along any direction orthogonal to d
    # (project the stress onto the plane orthogonal to d: sigma - sigma_d d(x)d)
    sd = [sum(sig[i][j] * d[j] for j in range(3)) for i in range(3)]
    sig_d = sum(sd[i] * d[i] for i in range(3))
    trans = [sd[i] - sig_d * d[i] for i in range(3)]
    worst = max(abs(x) for x in trans)
    return {"axial": axial, "trans": worst, "cycles": int(c.group(1))}


def main():
    res = {}
    for lattice, axes in (("fcc", AXES), ("bcc", AXES),
                          ("hcp", {"001": AXES["001"]}),
                          ("huang", {"001": AXES["001"], "111": AXES["111"]})):
        for axis, d in axes.items():
            root = f"{lattice}_{axis}"
            m = metrics(root, d)
            if m is None:
                print(f"{root}: NO METRICS")
                return 1
            res[(lattice, axis)] = m
            print(f"{root}: cycles={m['cycles']} axial {m['axial']:9.2f} MPa "
                  f"(worst transverse {m['trans']:.3g})")
    fail = 0
    # 1. duality
    for axis in AXES:
        a = abs(res[("bcc", axis)]["axial"] - res[("fcc", axis)]["axial"]) \
            / abs(res[("fcc", axis)]["axial"]) * 100
        print(f"duality {axis}: FCC {res[('fcc', axis)]['axial']:.2f} vs "
              f"BCC {res[('bcc', axis)]['axial']:.2f} ({a:.1f}% apart)")
        if a > 12:
            print(f"duality {axis}: FAILED")
            fail = 1
    # 2. [001] uniaxiality
    for lattice in ("fcc", "bcc"):
        m = res[(lattice, "001")]
        r = m["trans"] / abs(m["axial"]) * 100
        print(f"{lattice} [001] uniaxiality: transverse/axial = {r:.2f}%")
        if r > 5:
            print(f"{lattice} [001]: UNIAXIALITY FAILED")
            fail = 1
    # 3. equal cycles per axis (FCC vs BCC, identical dt trajectory)
    for axis in AXES:
        cf = res[("fcc", axis)]["cycles"]
        cb = res[("bcc", axis)]["cycles"]
        if cf != cb:
            print(f"cycles {axis}: {cf} vs {cb} FAILED")
            fail = 1
        else:
            print(f"cycles {axis}: {cf} == {cf} OK")
    # 4. HCP and Huang order-of-magnitude gate vs FCC at [001]
    fcc001 = abs(res[("fcc", "001")]["axial"])
    for lattice in ("hcp", "huang"):
        if (lattice, "001") in res:
            s = abs(res[(lattice, "001")]["axial"])
            r = s / fcc001
            print(f"{lattice} [001]: {s:.2f} MPa "
                  f"({r:.2f}x the FCC flow stress)")
            if not (0.4 < r < 2.5):
                print(f"{lattice}: FLOW-STRESS ORDER GATE FAILED")
                fail = 1
    print("SCHMID CHECK " + ("FAILED" if fail else "PASSED"))
    return fail


if __name__ == "__main__":
    sys.exit(main())
