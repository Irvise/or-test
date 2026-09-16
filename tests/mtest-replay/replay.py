#!/usr/bin/env python3
"""Generic MTest replay of a captured Radioss law-call timeline.

Works for any finite-strain crystal-family behaviour built via the
generic interface: replays the exact per-cycle deformation-gradient
history and writes the MTest stress table for compare.py.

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
m.setExternalStateVariable("Temperature", 293.15)
m.setInternalStateVariableInitialValue(
    "ElasticPartOfTheDeformationGradient",
    [1., 1., 1., 0., 0., 0., 0., 0., 0.])
names = ["FXX", "FYY", "FZZ", "FXY", "FYX", "FXZ", "FZX", "FYZ", "FZY"]
n = len(TL)
times = [TL[0]['t']] + [TL[i]['t'] + TL[i]['dt'] for i in range(n)]
for k, cname in enumerate(names):
    ev = {times[0]: TL[0]['F0'][k]}
    for i in range(n):
        ev[times[i + 1]] = TL[i]['F1'][k]
    if len(set(ev.values())) == 1:
        m.setImposedDeformationGradient(cname, ev[times[0]])
    else:
        m.setImposedDeformationGradient(cname, ev)
m.setTimes(times)
m.setStiffnessMatrixType(
    mtest._mtest.StiffnessMatrixType.CONSISTENTTANGENTOPERATOR)
m.setOutputFileName(out)
m.setOutputFilePrecision(17)
m.execute()
