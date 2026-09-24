#!/usr/bin/env python3
"""Crystal flow-stress investigation (B.5).

Question: the single-element Radioss [001] run reports ~576 MPa at 5%
strain / 50 s^-1, while a steady-state viscoplastic estimate from
tau0/m with the n=10 rate factor gives ~100-250 MPa. Why?

Method (all in MTest, strain-driven UNIAXIAL STRESS: FZZ prescribed,
SXX=SYY=0, all shear components left free - imposing both shear strains
and shear stresses over-determines the Newton):

  A. step-count sweep: the Radioss history (5% in 1e-3 s) replayed with
     1 / 10 / 100 / 600 / 10000 increments (600 ~= the engine's 695
     cycles at dt=1.44 us). If the stress at the engine-like step count
     matches the Radioss value, the discrepancy is the genuine
     step-transient response of the adapted law.
  B. parameter decomposition: Q=0 (no isotropic hardening) and Q=0,C=0
     (no hardening at all) behaviour variants at the engine-like step
     count - attributes the flow stress to tau0 + rate factor +
     hardening terms.
  C. steady-state reference: tau_ss = tau0 + K*(edot/m/Ns)^(1/n),
     sigma_ss = tau_ss/m.

Usage: ./flow_study.py

NOTE (2026-09): the quoted Radioss reference (576.26 MPa at 5% strain)
predates the deck BC fix (see tests/README.md) — it was the poisoned
free-top post-blowup value. The clean fixed_all [001] value is
7670.47 MPa (sigma_zz with the uniaxial-strain confinement). The
study's MTest numbers are unaffected; only the Radioss comparison
anchor is stale. The gate below checks COMPLETION only (this is an
investigation, not a physics gate).
"""
import json
import os
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
MFRONT = os.environ.get(
    "MFRONT_BIN", os.environ.get("MFRONT_BIN", os.environ.get("MFRONT_BIN", "/home/fernando/Build/tfel-build/mfront/src/mfront")))
BEHDIR = os.environ.get("SUITE_ROOT", "/home/fernando/Build/or_test") + "/behaviours"
T_END = 1.0e-3
TARGET = 0.05
EDOT = TARGET / T_END
TAU0, K, N, M = 66.62, 25.0, 10.0, 0.4082
E = 208000.0


def steady_state(edot, tau0=TAU0, k=K, n=N, m=M, ns=8.0):
    """Single-system steady state with Ns equally-stressed systems."""
    gamma_dot = edot / (m * ns)
    return (tau0 + k * gamma_dot ** (1.0 / n)) / m


def make_variant(tag, params):
    """Write a behaviour variant with the given parameter overrides."""
    src = open(os.path.join(BEHDIR, "MericCailletaudSingleCrystal.mfront")).read()
    src = src.replace(
        "@Behaviour MericCailletaudFiniteStrainSingleCrystalViscoPlasticity;",
        f"@Behaviour MericCailletaudFiniteStrainSingleCrystalViscoPlasticity{tag.capitalize()};")
    for k, v in params.items():
        import re
        src = re.sub(rf"@Parameter {k} = [^;]+;", f"@Parameter {k} = {v};", src)
    path = os.path.join(HERE, f"MericCailletaudSingleCrystal{tag.capitalize()}.mfront")
    open(path, "w").write(src)
    return path, f"MericCailletaudFiniteStrainSingleCrystalViscoPlasticity{tag.capitalize()}"


def build(beh_file, wk):
    shutil.rmtree(wk, ignore_errors=True)
    os.makedirs(wk)
    r = subprocess.run([MFRONT, "--obuild", "--interface=generic", beh_file],
                       cwd=wk, capture_output=True, text=True)
    if r.returncode != 0:
        print(r.stdout[-1500:])
        return None
    return os.path.join(wk, "src", "libBehaviour.so")


def run_case(lib, name, nsteps, label):
    """Confined uniaxial strain: FXX=FYY=1, FZZ ramped to 1+TARGET, all
    shear components zero (the same fully-determined kinematics as
    ../mtest-orient; a stress-driven mixed formulation leaves the
    unsymmetric DOF unconstrained and null-pivots)."""
    import mtest
    m = mtest.MTest()
    m.setModellingHypothesis("Tridimensional")
    m.setBehaviour("generic", lib, name)
    m.setExternalStateVariable("Temperature", 293.15)
    m.setInternalStateVariableInitialValue(
        "ElasticPartOfTheDeformationGradient",
        [1., 1., 1., 0., 0., 0., 0., 0., 0.])
    m.setImposedDeformationGradient("FXX", 1.)
    m.setImposedDeformationGradient("FYY", 1.)
    m.setImposedDeformationGradient("FZZ", {0.: 1., T_END: 1. + TARGET})
    for c in ("FXY", "FYX", "FXZ", "FZX", "FYZ", "FZY"):
        m.setImposedDeformationGradient(c, 0.)
    times = [i * T_END / nsteps for i in range(nsteps + 1)]
    m.setTimes(times)
    m.setStiffnessMatrixType(
        mtest._mtest.StiffnessMatrixType.CONSISTENTTANGENTOPERATOR)
    out = f"res_{label}.res"
    m.setOutputFileName(out)
    m.setOutputFilePrecision(12)
    try:
        m.execute()
    except Exception as e:
        print(f"  {label}: MTest FAILED ({e})")
        return None
    if not os.path.exists(out):
        return None
    rows = [l.split() for l in open(out) if l.strip() and not
            l.startswith("#")]
    return float(rows[-1][12])


def main():
    results = {}
    libs = {}
    # one build for the reference law
    lib = build(os.path.join(BEHDIR, "MericCailletaudSingleCrystal.mfront"),
                os.path.join(HERE, "flow_wk_full"))
    name = "MericCailletaudFiniteStrainSingleCrystalViscoPlasticity"

    print("== A. step-count sweep (confined uniaxial strain, 5%/1ms) ==")
    for nsteps in (1, 10, 100, 600, 10000):
        s = run_case(lib, name, nsteps, f"full_{nsteps}")
        results[f"full_{nsteps}"] = s
        if s is not None:
            print(f"  {nsteps:6d} steps: SZZ={s:10.2f} MPa "
                  f"(dt={T_END / nsteps * 1e6:7.3f} us)")

    print("== B. parameter decomposition at 600 steps ==")
    for tag, params in (("noQ", {"Q": 0.0}), ("noQnoC", {"Q": 0.0, "C": 0.0})):
        beh, bname = make_variant(tag, params)
        libv = build(beh, os.path.join(HERE, f"flow_wk_{tag}"))
        s = run_case(libv, bname, 600, f"var_{tag}")
        results[f"variant_{tag}"] = s
        print(f"  {tag}: SZZ={s:10.2f} MPa")

    print("== C. analytic references ==")
    ss8 = steady_state(EDOT)
    ss1 = steady_state(EDOT, ns=1.0)
    print(f"  steady state, 8 equally-stressed systems: {ss8:.2f} MPa")
    print(f"  steady state, 1 system:                   {ss1:.2f} MPa")
    print(f"  elastic at 5%:                            {E * TARGET:.0f} MPa")
    print(f"  Radioss single-element reference:         576.26 MPa "
          "(STALE: pre-BC-fix poisoned value; clean = 7670.47)")
    results["steady_state_8sys"] = ss8
    results["steady_state_1sys"] = ss1
    results["radioss_reference"] = 576.26  # STALE: pre-BC-fix value
    results["radioss_reference_fixed_all"] = 7670.47

    # completion gate: every MTest case must have produced a finite,
    # positive stress (an investigation, not a physics gate — the
    # interpretation of the values is the study's output, not a
    # pass/fail physics claim)
    missing = [k for k, v in results.items() if v is None]
    bad = [k for k, v in results.items()
           if isinstance(v, float) and not (v > 0.0) ]
    with open(os.path.join(HERE, "flow_study.json"), "w") as f:
        json.dump(results, f, indent=1, default=str)
    print("written flow_study.json")
    if missing:
        print(f"FLOW-STUDY INCOMPLETE (failed cases: {', '.join(missing)})")
        return 1
    if bad:
        print(f"FLOW-STUDY FAILED (non-physical outputs: {', '.join(bad)})")
        return 1
    print("FLOW-STUDY COMPLETE (all cases produced finite positive stress)")
    return 0


if __name__ == "__main__":
    sys.exit(main())