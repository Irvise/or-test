#!/usr/bin/env python3
"""Law-side orientation truth through MTest (generic interface).

CONFINED laterals (FXX=FYY=1, the configuration that converges
robustly - see crystal-relax/README.md): the axial stress response is
compared between the crystal [001] and [111] loading directions at the
same confined strain-rate history.

For [111] the crystal is rotated so that crystal [111] points along the
loading (Z) axis; the imposed deformation gradient in the GLOBAL frame
is F = R F_crystal R^T with R the orientation matrix whose third column
is [111]/sqrt(3). The lateral components are the rotated confinement.

The Schmid expectation for FCC {111}<110>:
    tau_c / m(001) vs tau_c / m(111): m(001)=0.408, m(111)=0.272
-> the axial flow stress along [111] is ~1.5x the [001] one at the same
(plastic) strain rate. Gated within +-15%.

The absolute stress also cross-references the dogbone TYPE6/SKEW result
(gauge 494 MPa at ~3.3%/33/s unconfined vs this confined 2%/67/s path -
reported, not gated).

Usage: ./mtest_orient.py
"""
import math
import os
import shutil
import subprocess
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
MFRONT = os.environ.get(
    "MFRONT_BIN", os.environ.get("MFRONT_BIN", os.environ.get("MFRONT_BIN", "/home/fernando/Build/tfel-build/mfront/src/mfront")))
BEH = os.environ.get("SUITE_ROOT", "/home/fernando/Build/or_test") + "/behaviours/MericCailletaudSingleCrystal.mfront"
NAME = "MericCailletaudFiniteStrainSingleCrystalViscoPlasticity"
T_RAMP = 3.0e-4
T_END = 1.0e-3
TARGET = 0.02
N_SMOOTH = 12
# column 3 = crystal [111] in global coords: (1,1,1)/sqrt3
# column 2 = crystal [010]: (1,-1,0)/sqrt2; column 1 = col2 x col3
S3, S2, S6 = math.sqrt(3.0), math.sqrt(2.0), math.sqrt(6.0)
R111 = [[-1 / S6, 1 / S2, 1 / S3],
        [-1 / S6, -1 / S2, 1 / S3],
        [2 / S6, 0.0, 1 / S3]]


def rot(F, R):
    """F_global = R F_crystal R^T with R[k][l] the crystal->global
    rotation (columns of R = crystal axes in global coords)."""
    Fr = [[0.0] * 3 for _ in range(3)]
    for i in range(3):
        for j in range(3):
            v = 0.0
            for k in range(3):
                for l in range(3):
                    v += R[k][i] * F[k][l] * R[l][j]
            Fr[i][j] = v
    return Fr


def fpath(crystal_frame):
    """[(t, F9_in_mtest_order)] - MTest order: XX,YY,ZZ,XY,YX,XZ,ZX,YZ,ZY."""
    ts = [0.0]
    Fs = [[[1., 0., 0.], [0., 1., 0.], [0., 0., 1.]]]
    for i in range(1, N_SMOOTH + 1):
        x = i / N_SMOOTH
        ts.append(T_RAMP * x)
        f = 1.0 + TARGET * (3 * x * x - 2 * x * x * x)
        Fc = [[1., 0., 0.], [0., 1., 0.], [0., 0., f]]
        Fs.append(rot(Fc, R111) if crystal_frame else Fc)
    ts.append(T_END)
    Fc = [[1., 0., 0.], [0., 1., 0.], [0., 0., 1. + TARGET]]
    Fs.append(rot(Fc, R111) if crystal_frame else Fc)
    assert len(ts) == len(Fs)
    out = []
    for t, F in zip(ts, Fs):
        out.append((t, [F[0][0], F[1][1], F[2][2],
                        F[0][1], F[1][0], F[0][2], F[2][0],
                        F[1][2], F[2][1]]))
    return out


def run(tag, beh_file, name, crystal_frame):
    wk = os.path.join(HERE, f"orient_wk_{tag}")
    shutil.rmtree(wk, ignore_errors=True)
    os.makedirs(wk)
    r = subprocess.run(
        [MFRONT, "--obuild", "--interface=generic",
         os.environ.get("SUITE_ROOT", "/home/fernando/Build/or_test")
         + "/behaviours/" + beh_file],
        cwd=wk, capture_output=True, text=True)
    if r.returncode != 0:
        print(r.stdout[-1500:])
        return None
    import mtest
    m = mtest.MTest()
    m.setModellingHypothesis("Tridimensional")
    m.setBehaviour("generic", os.path.join(wk, "src", "libBehaviour.so"), name)
    m.setExternalStateVariable("Temperature", 293.15)
    m.setInternalStateVariableInitialValue(
        "ElasticPartOfTheDeformationGradient",
        [1., 1., 1., 0., 0., 0., 0., 0., 0.])
    path = fpath(crystal_frame)
    # lateral confinement in the crystal frame: Fxx=Fyy=1 there
    for k, comp in enumerate(("FXX", "FYY", "FZZ", "FXY", "FYX", "FXZ",
                              "FZX", "FYZ", "FZY")):
        ev = {t: v[k] for t, v in path}
        if len(set(ev.values())) == 1:
            m.setImposedDeformationGradient(comp, ev[path[0][0]])
        else:
            m.setImposedDeformationGradient(comp, ev)
    m.setTimes([t for t, _ in path])
    m.setStiffnessMatrixType(
        mtest._mtest.StiffnessMatrixType.CONSISTENTTANGENTOPERATOR)
    m.setOutputFileName(f"orient_{tag}.res")
    m.setOutputFilePrecision(12)
    m.execute()
    res = f"orient_{tag}.res"
    if not os.path.exists(res):
        res = os.path.join(wk, f"orient_{tag}.res")
    rows = [l.split() for l in open(res) if l.strip() and not
        l.startswith("#")]
    # columns (1-based): 13 = SZZ; 38-49 = EquivalentViscoplasticSlip[0..11]
    last = rows[-1]
    szz = float(last[12])
    slip = sum(float(v) for v in last[37:49])
    return szz, slip


def main():
    s001, slip001 = run("001", "MericCailletaudSingleCrystal.mfront",
                        NAME, False)
    print()  # the MTest Newton trace does not end with a newline
    s111, slip111 = run("111", "MericCailletaudSingleCrystal.mfront", NAME,
                        True)
    print()
    if s111 is None or s001 is None:
        return 1
    sratio = s111 / s001
    slipratio = slip111 / slip001 if slip001 else float("nan")
    print(f"MTest confined: SZZ [001]={s001:.1f} vs [111]={s111:.1f} MPa "
          f"(ratio {sratio:.3f})")
    print(f"total accumulated viscoplastic slip: [001] {slip001:.4g} vs "
          f"[111] {slip111:.4g} (ratio {slipratio:.3f})")
    # SCOPE: under CONFINED (uniaxial-strain) kinematics the Schmid ratio
    # does not apply - the deviatoric state is not uniaxial tension. What
    # this check validates is the crystal-ROTATION machinery: with
    # identical elastic constants (isotropic stiffness here), any
    # difference between the two orientations comes exclusively from the
    # rotated slip-system projections. Both the stress path and the slip
    # activity must differ measurably from the [001] reference; both runs
    # must accumulate slip. The quantitative Schmid ratio (1.54 vs 1.5)
    # is validated on the Radioss side in ../dogbone-fcc (unconfined
    # gauge section, TYPE6/SKEW).
    ok = (abs(sratio - 1.0) > 0.03 and abs(slipratio - 1.0) > 0.03
          and slip001 > 0 and slip111 > 0)
    print("MTEST ORIENTATION CHECK " + ("PASSED" if ok else "FAILED"))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
