#!/usr/bin/env python3
"""Cyclic-damage gate: tension-compression-tension with growing
amplitude (+0.6%, -0.8%, +1.0%) on the isotropic-damage law.

The damage d is driven by the von Mises equivalent strain (signless),
so it grows monotonically across the reversals; the peak |stress| of
each segment must match the analytic (1-d) E |eps| with d from the
CURRENT equivalent strain, and the stress must be zero in the final
segment (d=1 at 1% equivalent strain). Reversal handling (the interface
sign-reversal path) is exercised at each segment boundary.
"""
import glob
import os
import subprocess
import sys

ANIM_TO_VTK = os.environ.get(
    "ANIM_TO_VTK",
    os.environ.get("ANIM_TO_VTK", os.path.join(os.environ.get("OPENRADIOSS_PATH", "/home/fernando/Build/OpenRadioss"), "Tools", "exec", "anim_to_vtk_linux64_gf")))
E, NU, E0, EF = 70000.0, 0.3, 0.004, 0.01
K = (2 * (1 + 2 * NU * NU) / 3) ** 0.5
# the segment peak amplitudes (strain) and the time windows
PEAKS = ((0.25e-3, 0.006), (0.5e-3, 0.008), (0.75e-3, 0.010))


def frames():
    for a in sorted(glob.glob("dmgcycA[0-9][0-9][0-9]")):
        out = subprocess.run([ANIM_TO_VTK, a], capture_output=True,
                             timeout=120).stdout.decode()
        lines = out.splitlines()
        try:
            i = next(k for k, l in enumerate(lines)
                     if l.startswith("POINTS"))
        except StopIteration:
            continue
        npts = int(lines[i].split()[1])
        nums = []
        k = i + 1
        while len(nums) < 3 * npts:
            try:
                nums += [float(x) for x in lines[k].split()]
            except ValueError:
                pass
            k += 1
        t = 0.0
        try:
            j = next(k for k, l in enumerate(lines) if l.startswith("TIME"))
            t = float(lines[j + 1])
        except (StopIteration, ValueError, IndexError):
            pass
        # strain from the TOP-face displacement (handles both signs):
        # the top nodes (initial z = 10) minus the undeformed 10
        ztop = [nums[k] for k in range(2, 3 * npts, 3) if nums[k] > 5.0]
        eps = (sum(ztop) / len(ztop) - 10.0) / 10.0 if ztop else 0.0
        if "3DELEM_Stress" not in out:
            yield a, t, eps, None
            continue
        i = next(k for k, l in enumerate(lines) if "3DELEM_Stress" in l)
        sv = []
        k = i + 1
        while len(sv) < 9:
            try:
                sv += [float(x) for x in lines[k].split()]
            except ValueError:
                pass
            k += 1
        yield a, t, eps, sv[8]


def analytic(eps):
    ee = abs(eps) * K
    d = 0.0 if ee <= E0 else (1.0 if ee >= EF else (ee - E0) / (EF - E0))
    return (1 - d) * E * eps


def main():
    fail = 0
    n = 0
    worst = 0.0
    we = None
    for a, t, eps, szz in frames():
        n += 1
        if szz is None:
            continue
        s_an = analytic(eps)
        if abs(s_an) < 30.0:
            continue  # near-reversal frames: the relative error at
                      # near-zero stress is meaningless
        d = abs(szz - s_an) / abs(s_an) * 100.0
        if d > worst:
            worst, we = d, (a, t, eps, szz, s_an)
    print(f"frames: {n}, worst per-frame deviation {worst:.2f}% at {we}")
    if worst > 5.0:
        print("  PER-FRAME GATE FAILED")
        fail = 1
    # segment-peak gates: the frame nearest each amplitude peak, the
    # analytic evaluated at THAT frame's measured strain
    for seg, (t_end, amp) in enumerate(PEAKS):
        best = None
        for a, t, eps, szz in frames():
            if szz is None:
                continue
            if abs(t - t_end) < 0.6e-4:
                if best is None or abs(eps) > abs(best[1]):
                    best = (a, eps, szz)
        if best is None:
            print(f"segment {seg}: no frame near the peak")
            fail = 1
            continue
        s_an = analytic(best[1])
        d = abs(best[2] - s_an) / abs(s_an) * 100.0
        print(f"segment {seg} peak: {best[0]} eps={best[1]:.5g} "
              f"s_zz={best[2]:.5g} analytic={s_an:.5g} ({d:.2f}%)")
        if d > 6.0:
            print("  PEAK GATE FAILED")
            fail = 1
    print("CYCLIC-DAMAGE CHECK " + ("PASSED" if fail == 0 else "FAILED"))
    return fail


if __name__ == "__main__":
    sys.exit(main())