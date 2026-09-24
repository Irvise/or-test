#!/usr/bin/env python3
"""Generic MTest replay of a captured Radioss law-call timeline.

Handles BOTH timeline shapes: finite-strain (F0/F1 deformation-gradient
history, the F_e isv initialised to identity) and small-strain (E0/E1
strain history). The shape is detected from the timeline itself, so one
script serves every law in laws_table.sh.

Usage: replay.py <libBehaviour.so> <behaviour-name> <timeline.json> <out.dat>
"""
import json
import os
import sys

import mtest

lib = os.environ["GENERIC_LIB"]
name = os.environ["BEHAVIOUR_NAME"]
HERE = os.path.dirname(os.path.abspath(__file__))
TL = json.load(open(sys.argv[1]))
out = sys.argv[2]

def build_mtest():
    """Fresh MTest instance with the imposed history."""
    mm = mtest.MTest()
    mm.setModellingHypothesis("Tridimensional")
    mm.setBehaviour("generic", os.path.abspath(lib), name)
    if finite:
        mm.setExternalStateVariable("Temperature", 293.15)
        # the persistent deformation-gradient isv only exists for the laws
        # that store F (the crystal family); other finite-strain laws
        # (e.g. GeneralizedMaxwell) manage their own state
        try:
            mm.setInternalStateVariableInitialValue(
                "ElasticPartOfTheDeformationGradient",
                [1., 1., 1., 0., 0., 0., 0., 0., 0.])
        except RuntimeError:
            pass
    else:
        # small-strain timeline (e.g. olh): the historical replay used
        # T = 0 — keep it, the behaviour's yield stress is T-scaled
        mm.setExternalStateVariable("Temperature", 0.0)
    return mm


# timeline shape: 9-component gradients -> finite-strain imposition;
# 6-component stensors (or the legacy E0/E1 keys) -> strain imposition.
# The key name alone is not decisive: parse_debug writes F0/F1 for
# both shapes.
finite = "F0" in TL[0] and len(TL[0]["F0"]) == 9
names_k = ("FXX", "FYY", "FZZ", "FXY", "FYX", "FXZ", "FZX", "FYZ", "FZY") \
    if finite else ("EXX", "EYY", "EZZ", "EXY", "EXZ", "EYZ")
# the gradient key follows the parse_debug version: E0/E1 for the
# historical fixtures, F0/F1 (with 6 components) for the current
k0 = "E0" if "E0" in TL[0] else "F0"
k1 = "E1" if "E1" in TL[0] else "F1"
impose = mtest.MTest.setImposedDeformationGradient if finite \
    else mtest.MTest.setImposedStrain
n = len(TL)
times = [TL[0]['t']] + [TL[i]['t'] + TL[i]['dt'] for i in range(n)]


def set_history(mm):
    for k, cname in enumerate(names_k):
        ev = {times[0]: TL[0][k0][k]}
        for i in range(n):
            ev[times[i + 1]] = TL[i][k1][k]
        if len(set(ev.values())) == 1:
            impose(mm, cname, ev[times[0]])
        else:
            impose(mm, cname, ev)
    mm.setTimes(times)
    mm.setStiffnessMatrixType(
        mtest._mtest.StiffnessMatrixType.CONSISTENTTANGENTOPERATOR)
    mm.setOutputFileName(out)
    mm.setOutputFilePrecision(17)


m = build_mtest()
set_history(m)
try:
    m.execute()
except RuntimeError as e:
    # some generic-interface behaviours declare BulkModulus/ShearModulus
    # as required material properties (used for the Newton prediction
    # only — the consistent tangent operator comes from the behaviour
    # itself, so the converged solution is unaffected). Set neutral
    # values on a FRESH instance and retry (an executed MTest object
    # cannot be re-executed).
    if "BulkModulus" not in str(e):
        raise
    m = build_mtest()
    m.setMaterialProperty("BulkModulus", 1.0e5)
    m.setMaterialProperty("ShearModulus", 8.0e4)
    set_history(m)
    m.execute()
