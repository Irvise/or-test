#!/usr/bin/env python3
"""Law-side ground truth for the crystal-schmid suite: quasi-static
uniaxial tension along the cube axes through MTest (generic interface),
lateral PK1 components zero, controlled axial engineering strain rate.

The rate-dependent flow stress along direction d is

  sigma(d) = [tau0 + K*(edot/(m(d)*Nact))**(1/n)] / m(d)   (+ hardening)

so the suite's physics gate is the Schmid RATIO sigma(d1)/sigma(d2)
(1 : 1 : 1.5 for [001] : [011] : [111], both FCC and BCC) and the
absolute sigma close to this formula (reported, loose gate).

Usage: ./mtest_truth.py   (builds the generic FCC/BCC libs, runs both,
writes truth.json)
"""
import json
import math
import os
import shutil
import subprocess
import sys

import mtest

HERE = os.path.dirname(os.path.abspath(__file__))
BEH = os.path.abspath(os.path.join(HERE, "..", "..", "..", "behaviours"))
MFRONT = os.environ.get(
    "MFRONT_BIN", os.environ.get("MFRONT_BIN", os.environ.get("MFRONT_BIN", "/home/fernando/Build/tfel-build/mfront/src/mfront")))
AXIAL = "FZZ"
LATERALS = ["FXX", "FYY", "FXY", "FYX", "FXZ", "FZX", "FYZ", "FZY"]
STRESS0 = ["SXX", "SYY", "SXY", "SYX", "SXZ", "SZX", "SYZ", "SZY"]

# engineering strain rate and target (mirror the Radioss decks)
EDOT = 50.0
TARGET = 0.05
T_END = TARGET / EDOT
N_STEP = 100


def build_generic(mfront_file, workdir):
    shutil.rmtree(workdir, ignore_errors=True)
    os.makedirs(workdir)
    subprocess.run([MFRONT, "--obuild", "--interface=generic", mfront_file],
                   cwd=workdir, check=True, capture_output=True)
    return os.path.join(workdir, "src", "libBehaviour.so")


def run_uniaxial(lib, name, tag):
    m = mtest.MTest()
    m.setModellingHypothesis("Tridimensional")
    m.setBehaviour("generic", lib, name)
    m.setExternalStateVariable("Temperature", 293.15)
    m.setInternalStateVariableInitialValue(
        "ElasticPartOfTheDeformationGradient",
        [1., 1., 1., 0., 0., 0., 0., 0., 0.])
    m.setImposedDeformationGradient(AXIAL, {0.: 1., T_END: 1. + TARGET})
    for c in LATERALS:
        m.setImposedDeformationGradient(c, 1. if c in ("FXX", "FYY") else 0.)
    for c in STRESS0:
        m.setImposedStress(c, 0.)
    times = [i * T_END / N_STEP for i in range(N_STEP + 1)]
    m.setTimes(times)
    m.setStiffnessMatrixType(
        mtest._mtest.StiffnessMatrixType.CONSISTENTTANGENTOPERATOR)
    m.setOutputFileName(f"truth_{tag}.res")
    m.setOutputFilePrecision(14)
    m.execute()
    # final stresses (PK1 ~= Cauchy at 5% strain): column layout from res
    rows = [l.split() for l in open(f"truth_{tag}.res") if l.strip()]
    last = rows[-1]
    # the res file: first col time, then SXX.. (9 PK1), then ETT and vars
    sxx = float(last[1])
    syy = float(last[2])
    szz = float(last[4])
    return {"axial": szz, "lateral_xx": sxx, "lateral_yy": syy}


def main():
    truth = {}
    for lattice, beh in (
            ("fcc", "MericCailletaudFiniteStrainSingleCrystalViscoPlasticity"),
            ("bcc", "MericCailletaudBCCFiniteStrainSingleCrystalViscoPlasticity")):
        src = os.path.join(BEH, f"MericCailletaud{'' if lattice == 'fcc' else 'BCC'}"
                                "SingleCrystal.mfront")
        lib = build_generic(src, os.path.join(HERE, f"truth_wk_{lattice}"))
        truth[lattice] = run_uniaxial(lib, beh, lattice)
        print(lattice, truth[lattice])
    with open(os.path.join(HERE, "truth.json"), "w") as f:
        json.dump(truth, f, indent=1)
    return 0


if __name__ == "__main__":
    sys.exit(main())
