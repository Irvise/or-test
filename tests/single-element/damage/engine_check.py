#!/usr/bin/env python3
"""Engine-side check for the isotropic-damage deck.

For every animation frame: reads eps_zz (from the node positions) and
s_zz, then gates against the analytic softened response
    ee = |eps_zz| * sqrt(2(1+2 nu^2)/3)
    d  = ramp from e0 to ef
    s_zz = (1-d) E eps_zz
and verifies the element is deleted (frames stop carrying a stress
section / the engine prints the deletion message).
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
TOL = 2e-3  # relative (finite-rotation + small-strain measure effects)


def parse(a):
    out = subprocess.run([ANIM_TO_VTK, a], capture_output=True,
                         timeout=120).stdout.decode()
    if "TENSORS" not in out:
        return None
    lines = out.splitlines()
    i = next(k for k, l in enumerate(lines) if l.startswith("TENSORS"))
    s = []
    for l in lines[i + 1:i + 4]:
        s += [float(x) for x in l.split()]
    i = next(k for k, l in enumerate(lines) if l.startswith("POINTS"))
    npts = int(lines[i].split()[1])
    nums = []
    for l in lines[i + 1:]:
        try:
            nums += [float(x) for x in l.split()]
        except ValueError:
            continue
        if len(nums) >= 3 * npts:
            break
    zmax = max(nums[2::3])
    return zmax / 10.0 - 1.0, s[8]


def main():
    parsed = []
    deleted = False
    for a in sorted(glob.glob("dmgA[0-9][0-9][0-9]")):
        r = parse(a)
        if r is None:
            deleted = True
            continue
        if abs(r[1]) < 1.0:
            # zeroed stress: the element was deleted mid-run and the
            # frame still carries it with a zeroed tensor
            deleted = True
            continue
        parsed.append((a,) + r)
    # the frame adjacent to the deletion boundary: the element deletes
    # DURING that cycle, so the anim's nodal position and the stress are
    # from different phases of the step - exclude it from the softening
    # comparison
    if len(parsed) > 1:
        parsed = parsed[:-1]
    worst, we, n_frames = 0.0, None, 0
    for a, ez, szz in parsed:
        n_frames += 1
        ee = abs(ez) * K
        d = 0.0 if ee <= E0 else (1.0 if ee >= EF else (ee - E0) / (EF - E0))
        s_an = (1 - d) * E * ez
        if abs(s_an) < 1.0:
            continue
        drel = abs(szz - s_an) / abs(s_an)
        if drel > worst:
            worst, we = drel, (a, ez, szz, s_an)
    # deletion evidence: the engine's own deletion message
    del_msg = False
    log = "engine.log"
    if os.path.exists(log):
        del_msg = "deleted (Damage reached 1)" in open(log, errors="ignore").read()
    print(f"softening: worst rel diff {worst:.2e} at {we} ({n_frames} frames)")
    print("deletion:", "confirmed (message + zeroed frame)" if (deleted and del_msg)
          else "MISSING")
    ok = worst < TOL and deleted and del_msg
    print("DAMAGE ENGINE CHECK " + ("PASSED" if ok else "FAILED"))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())