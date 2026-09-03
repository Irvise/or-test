"""Replay the exact Radioss law-call history in MTest and compare stresses."""
import json
import sys

import mtest

TL = json.load(open(sys.argv[1] if len(sys.argv) > 1
                    else '/tmp/opencode/csn/sc6/radioss_timeline.json'))

m = mtest.MTest()
m.setModellingHypothesis("Tridimensional")
m.setBehaviour("generic", "/tmp/opencode/csn/mtgen/src/libBehaviour.so",
               "MericCailletaudFiniteStrainSingleCrystalViscoPlasticity")
m.setExternalStateVariable("Temperature", 293.15)
m.setInternalStateVariableInitialValue(
    "ElasticPartOfTheDeformationGradient",
    [1., 1., 1., 0., 0., 0., 0., 0., 0.])
names = ["FXX", "FYY", "FZZ", "FXY", "FYX", "FXZ", "FZX", "FYZ", "FZY"]
n = len(TL)
times = [TL[0]['t']] + [TL[i]['t'] + TL[i]['dt'] for i in range(n)]
for k, name in enumerate(names):
    ev = {times[0]: TL[0]['F0'][k]}
    for i in range(n):
        ev[times[i + 1]] = TL[i]['F1'][k]
    if len(set(ev.values())) == 1:
        m.setImposedDeformationGradient(name, ev[times[0]])
    else:
        m.setImposedDeformationGradient(name, ev)
m.setTimes(times)
m.setStiffnessMatrixType(mtest._mtest.StiffnessMatrixType.CONSISTENTTANGENTOPERATOR)
m.setOutputFileName("mtest_out.dat")
m.setOutputFilePrecision(10)
m.execute()
print("replay OK")
