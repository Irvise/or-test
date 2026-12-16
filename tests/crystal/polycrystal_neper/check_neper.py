#!/usr/bin/python3
"""Physics check for the Neper polycrystal RVE (same gates as polycrystal/check.py)."""
import math
import os

import numpy as np
from vtkmodules.vtkIOLegacy import vtkUnstructuredGridReader
from vtk.util.numpy_support import vtk_to_numpy

HERE = os.path.dirname(os.path.abspath(__file__))
WK = os.path.join(os.path.dirname(HERE), 'polycrystal', 'wk')
VTK = os.path.join(WK, 'npolyA011.vtk')
TAYLOR = 3.06 * 66.62
NG, NGF = 8, 4

# grain -> element ids from the Neper INP elsets
elsets = {}
cur = None
for line in open(os.path.join(HERE, 'poly8.inp')):
    s = line.strip()
    if s.startswith('*Elset, elset='):
        cur = s.split('elset=')[1].split(',')[0]
        elsets[cur] = []
    elif s.startswith('*'):
        cur = None
    elif cur and s:
        elsets[cur].extend(int(x) for x in s.split(',') if x.strip())

r = vtkUnstructuredGridReader()
r.SetFileName(VTK)
r.Update()
d = r.GetOutput()
eid = vtk_to_numpy(d.GetCellData().GetArray('ELEMENT_ID')).astype(int)
stress = vtk_to_numpy(d.GetCellData().GetArray('3DELEM_Stress'))
sxx = dict(zip(eid, stress[:, 0]))
per = {}
for g in range(1, NG + 1):
    vals = np.array([sxx[e] for e in elsets[f'poly{g}']])
    per[g] = vals.mean()
    print(f'grain {g} ({"FCC" if g <= NGF else "BCC"}): {len(vals):4d} cells, '
          f'sigma_xx mean {per[g]:8.2f} MPa')
vals = np.array(list(per.values()))
spread = vals.max() / vals.min()
mean = vals.mean()
fcc = np.array([per[g] for g in range(1, NGF + 1)])
bcc = np.array([per[g] for g in range(NGF + 1, NG + 1)])
family = abs(fcc.mean() - bcc.mean()) / max(abs(fcc.mean()), abs(bcc.mean())) * 100
print(f'orientation spread max/min = {spread:.3f}')
print(f'mean flow stress = {mean:.2f} MPa (Taylor estimate {TAYLOR:.2f}, '
      f'dev {abs(mean - TAYLOR) / TAYLOR * 100:.1f}%)')
print(f'FCC vs BCC family means: {fcc.mean():.2f} vs {bcc.mean():.2f} '
      f'({family:.1f}% apart)')
ok = spread > 1.2 and family < 25.0 and 0.5 * TAYLOR < mean < 2.0 * TAYLOR
print('POLYCRYSTAL CHECK ' + ('PASSED' if ok else 'FAILED'))
raise SystemExit(0 if ok else 1)
