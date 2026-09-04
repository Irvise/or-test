import json
import mtest
GENERIC_LIB = __import__("os").environ["GENERIC_LIB"]

TL = json.load(open(__import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)), 'olh_timeline.json')))
m = mtest.MTest()
m.setModellingHypothesis("Tridimensional")
m.setBehaviour("generic", GENERIC_LIB,
               "OrthotropicLinearHardeningPlasticity")
m.setExternalStateVariable("Temperature", 0.0)
names = ["EXX", "EYY", "EZZ", "EXY", "EXZ", "EYZ"]
n = len(TL)
times = [TL[0]['t']] + [TL[i]['t'] + TL[i]['dt'] for i in range(n)]
for k, name in enumerate(names):
    ev = {times[0]: TL[0]['E0'][k]}
    for i in range(n):
        ev[times[i + 1]] = TL[i]['E1'][k]
    if len(set(ev.values())) == 1:
        m.setImposedStrain(name, ev[times[0]])
    else:
        m.setImposedStrain(name, ev)
m.setTimes(times)
m.setStiffnessMatrixType(mtest._mtest.StiffnessMatrixType.CONSISTENTTANGENTOPERATOR)
m.setOutputFileName("olh_mtest.dat")
m.setOutputFilePrecision(10)
m.execute()
print("replay OK")
