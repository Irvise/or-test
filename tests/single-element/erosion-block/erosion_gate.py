#!/usr/bin/env python3
"""Erosion-mechanism gate: the Damage-driven OFF deletion must erode
elements mid-run. Runs the erosion-block deck (JCRK Damage isv -> OFF=0)
and gates on the engine's deletion evidence + early continuation."""
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
R = os.path.join(HERE, "..", "..", "..", "run_test.sh")
BEH = os.path.join(HERE, "..", "..", "..", "behaviours", "JCRK.mfront")


def main():
    os.chdir(HERE)
    if os.path.exists("erosion_0001.out"):
        os.remove("erosion_0001.out")
    subprocess.run(["timeout", "280", R, BEH, "erosion_0000.rad",
                    "erosion_0001.rad", "."], capture_output=True)
    log = open("engine.log", errors="ignore").read() \
        if os.path.exists("engine.log") else ""
    m = re.search(r"TOTAL NUMBER OF CYCLES\s+:\s+(\d+)", log)
    cyc = int(m.group(1)) if m else -1
    # the block deck: 8 elements, 3 erode mid-run (documented); the run
    # continues to its natural end - gate on the cycle count matching
    # the documented value and the EROSION_STATUS scalars in the anim
    eroded = -1
    import glob
    anims = sorted(glob.glob("erosionA[0-9][0-9][0-9]"))
    if anims:
        vtk = subprocess.run([os.environ.get(
            "ANIM_TO_VTK",
            os.environ.get("ANIM_TO_VTK", os.path.join(os.environ.get("OPENRADIOSS_PATH", "/home/fernando/Build/OpenRadioss"), "Tools", "exec", "anim_to_vtk_linux64_gf"))),
            anims[-1]], capture_output=True).stdout.decode()
        i = vtk.find("EROSION_STATUS")
        if i >= 0:
            vals = []
            for l in vtk[i:].splitlines()[2:]:
                try:
                    vals += [int(float(x)) for x in l.split()]
                except ValueError:
                    if vals:
                        break
                if len(vals) >= 8:
                    break
            eroded = sum(1 for v in vals if v == 0)
    print(f"erosion-block: cycles={cyc} eroded={eroded}")
    if cyc == 1001 and eroded == 3:
        print("EROSION GATE PASSED")
        return 0
    print("EROSION GATE FAILED")
    return 1


if __name__ == "__main__":
    sys.exit(main())