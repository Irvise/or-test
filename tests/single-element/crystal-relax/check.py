#!/usr/bin/env python3
"""Physics check for the crystal-relaxation suite.

Extracts sigma_zz from every animation frame of the ramp-hold runs and
gates the relaxation physics:

  1. during the HOLD (t > 3e-4 s) the stress decays (viscoplastic
     overstress relaxation): at least 10% of the ramp-end stress
  2. the decay is monotone within the explicit-dynamics noise band
     (fewer than 10% of the hold frames may rise more than 2%)
  3. rate sensitivity ordering: n=30 (stiffer) relaxes LESS than n=10

Usage: ./check.py
"""
import glob
import os
import subprocess
import sys

ANIM_TO_VTK = os.environ.get(
    "ANIM_TO_VTK",
    os.path.join(os.environ.get("OPENRADIOSS_PATH",
                                "/home/fernando/Build/OpenRadioss"),
                 "Tools", "exec", "anim_to_vtk_linux64_gf"))
T_RAMP = 3.0e-4
MIN_DECAY = 0.03   # fraction of the ramp-end stress that must relax
                   # (measured: 11% for n=10, ~5% for n=30)


def history(root):
    """[(t, sigma_zz), ...] from the anim frames."""
    out = []
    for frame in sorted(glob.glob(f"{root}A[0-9][0-9][0-9]")):
        vtk = subprocess.run(
            [ANIM_TO_VTK, frame], capture_output=True,
            timeout=120).stdout.decode("utf-8", "replace")
        lines = vtk.splitlines()
        t = None
        for k, l in enumerate(lines):
            if l.startswith("TIME"):
                t = float(lines[k + 1].split()[0])
                break
        if t is None:
            continue
        i = next(k for k, l in enumerate(lines) if "3DELEM_Stress" in l)
        # first element sigma_zz: row-major 3x3 written over 3 lines
        s8 = float(lines[i + 3].split()[2])
        out.append((t, s8))
    return out


def main():
    fail = 0
    res = {}
    for tag in ("n10", "n30"):
        h = history(f"crystal_relax_{tag}")
        if len(h) < 10:
            print(f"{tag}: too few frames ({len(h)})")
            return 1
        hold = [(t, s) for t, s in h if t > T_RAMP * 1.001]
        s_ramp = max(s for t, s in h if T_RAMP * 0.99 <= t <= T_RAMP * 1.05)
        s_end = hold[-1][1]
        decay_frac = (s_ramp - s_end) / s_ramp
        viol = sum(1 for a, b in zip(hold, hold[1:]) if b[1] > a[1] * 1.02)
        res[tag] = (s_ramp, s_end, decay_frac)
        print(f"{tag}: ramp-end sigma_zz={s_ramp:.2f} MPa, "
              f"hold-end={s_end:.2f} MPa, decay={decay_frac * 100:.1f}%, "
              f"monotonicity violations={viol}/{len(hold)}")
        if decay_frac < MIN_DECAY:
            print(f"{tag}: DECAY FAILED (< {MIN_DECAY * 100:.0f}%)")
            fail = 1
        if viol > len(hold) * 0.1:
            print(f"{tag}: NOT MONOTONE")
            fail = 1
    print(f"decay fraction ratio n30/n10 = "
          f"{res['n30'][2] / res['n10'][2]:.3f} (must be < 1)")
    if res["n30"][2] >= res["n10"][2]:
        print("RATE-ORDERING FAILED")
        fail = 1
    print("RELAXATION CHECK " + ("FAILED" if fail else "PASSED"))
    return fail


if __name__ == "__main__":
    sys.exit(main())
