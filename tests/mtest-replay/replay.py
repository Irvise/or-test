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

m = mtest.MTest()
m.setModellingHypothesis("Tridimensional")
m.setBehaviour("generic", os.path.abspath(lib), name)
finite = "F0" in TL[0]
if finite:
    m.setExternalStateVariable("Temperature", 293.15)
    m.setInternalStateVariableInitialValue(
        "ElasticPartOfTheDeformationGradient",
        [1., 1., 1., 0., 0., 0., 0., 0., 0.])
    names = ["FXX", "FYY", "FZZ", "FXY", "FYX",
             "FXZ", "FZX", "FYZ", "FZY"]
    k0, k1, impose = "F0", "F1", m.setImposedDeformationGradient
else:
    # small-strain timeline (e.g. olh): the historical replay used
    # T = 0 — keep it, the behaviour's yield stress is T-scaled
    m.setExternalStateVariable("Temperature", 0.0)
    names = ["EXX", "EYY", "EZZ", "EXY", "EXZ", "EYZ"]
    k0, k1, impose = "E0", "E1", m.setImposedStrain
n = len(TL)
times = [TL[0]['t']] + [TL[i]['t'] + TL[i]['dt'] for i in range(n)]
for k, cname in enumerate(names):
    ev = {times[0]: TL[0][k0][k]}
    for i in range(n):
        ev[times[i + 1]] = TL[i][k1][k]
    if len(set(ev.values())) == 1:
        impose(cname, ev[times[0]])
    else:
        impose(cname, ev)
m.setTimes(times)
m.setStiffnessMatrixType(
    mtest._mtest.StiffnessMatrixType.CONSISTENTTANGENTOPERATOR)
m.setOutputFileName(out)
m.setOutputFilePrecision(17)
m.execute()
