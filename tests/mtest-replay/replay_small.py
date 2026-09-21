#!/usr/bin/env python3
"""Small-strain replay of a captured Radioss law-call timeline.

For SMALL-STRAIN behaviours the captured gradients are the strains the
engine fed the law (not deformation gradients): impose them as MTest
strains. The behaviour's internal variables start at zero (the engine
zero-initialises them), so no initial-value wiring is needed.

Usage:
  GENERIC_LIB=<lib> BEHAVIOUR_NAME=<name> replay_small.py <timeline.json> <out.dat>
"""
import json
import os
import sys

import mtest

lib = os.environ["GENERIC_LIB"]
name = os.environ["BEHAVIOUR_NAME"]
TL = json.load(open(sys.argv[1]))
out = sys.argv[2]

m = mtest.MTest()
m.setModellingHypothesis("Tridimensional")
m.setBehaviour("generic", os.path.abspath(lib), name)
m.setExternalStateVariable("Temperature", 293.15)
names = ["EXX", "EYY", "EZZ", "EXY", "EXZ", "EYZ"]
n = len(TL)
times = [TL[0]['t']] + [TL[i]['t'] + TL[i]['dt'] for i in range(n)]
for k, cname in enumerate(names):
    ev = {times[0]: TL[0]['F0'][k]}
    for i in range(n):
        ev[times[i + 1]] = TL[i]['F1'][k]
    if len(set(ev.values())) == 1:
        m.setImposedStrain(cname, ev[times[0]])
    else:
        m.setImposedStrain(cname, ev)
m.setTimes(times)
m.setStiffnessMatrixType(
    mtest._mtest.StiffnessMatrixType.CONSISTENTTANGENTOPERATOR)
m.setOutputFileName(out)
m.setOutputFilePrecision(17)
m.execute()