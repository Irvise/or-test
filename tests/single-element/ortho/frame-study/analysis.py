#!/usr/bin/env python3
"""Decisive analysis: what does the engine hand the law, and what does the
law's accumulated strain imply vs the native LAW12 ground truth?"""
import glob
import os
import subprocess

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
d = np.loadtxt(os.path.join(HERE, "wk", "frame_dump.dat"))
n = d.shape[0]
R = np.array([d[i, 2:11].reshape(3, 3) for i in range(n)])
deps = d[:, 11:17]   # XX YY ZZ XY YZ ZX (engineering per the engine)
es = d[:, 17:23]
accK = d[-1, 35:41]
sigK = d[-1, 41:47]
gam = 600.0 * np.cumsum(d[:, 1])
gtot = gam[-1]
print("records:", n, "gamma_end:", round(gtot, 5))
print("last frame R (row-major):\n", np.round(R[-1], 4))


def T6(v):
    M = np.zeros((3, 3))
    M[0, 0] = v[0]
    M[1, 1] = v[1]
    M[2, 2] = v[2]
    M[0, 1] = M[1, 0] = v[3] / 2.0
    M[1, 2] = M[2, 1] = v[4] / 2.0
    M[0, 2] = M[2, 0] = v[5] / 2.0
    return M


def V6(M):
    return np.array([M[0, 0], M[1, 1], M[2, 2],
                     2 * M[0, 1], 2 * M[1, 2], 2 * M[0, 2]])


# 1. is deps the current-local projection of the constant global rate?
#    test: R deps R^T == dg (const)
un = []
for i in range(n):
    un.append(V6(R[i] @ T6(deps[i]) @ R[i].T))
un = np.array(un)
dg = np.diff(np.concatenate([[0.0], gam]))
print("H1 R deps R^T == dg const: zx dev %.3e (dg %.3e)" %
      (np.abs(un[1:, 5] - dg[1:]).max(), dg[1]))

# 2. accumulated candidates (tensor form)
AL = np.zeros((3, 3))
EA = np.zeros((3, 3))
EB = np.zeros((3, 3))
for i in range(1, n):
    Q = R[i].T @ R[i - 1]
    AL = AL + T6(deps[i])
    EA = Q @ EA @ Q.T + T6(deps[i])
    EB = Q.T @ EB @ Q + T6(deps[i])
print("legacy (eng):", np.round(V6(AL), 5))
print("A      (eng):", np.round(V6(EA), 5))
print("B      (eng):", np.round(V6(EB), 5))

# 3. the true current-local projection of the total global strain
epsg = np.zeros((3, 3))
epsg[0, 2] = epsg[2, 0] = gtot / 2.0
TR = R[-1].T @ epsg @ R[-1]
print("TRUE proj (eng):", np.round(V6(TR), 5))
print("engine ES  :", np.round(es[-1], 5))

# 4. stresses (Kelvin law convention)
E1, E2, E3 = 70000.0, 40000.0, 15000.0
NU12, NU13, NU23 = 0.25, 0.30, 0.35
G12, G13, G23 = 30000.0, 10000.0, 5000.0
S = np.zeros((3, 3))
S[0, 0] = 1 / E1
S[1, 1] = 1 / E2
S[2, 2] = 1 / E3
S[0, 1] = S[1, 0] = -NU12 / E1
S[0, 2] = S[2, 0] = -NU13 / E1
S[1, 2] = S[2, 1] = -NU23 / E2
K = np.zeros((6, 6))
K[:3, :3] = np.linalg.inv(S[:3, :3])
K[3, 3] = 2 * G12
K[4, 4] = 2 * G13
K[5, 5] = 2 * G23
print("\npredicted sigma_l (Kelvin):")
print("  legacy:", np.round(K @ V6(AL), 1))
print("  A:     ", np.round(K @ V6(EA), 1))
print("  B:     ", np.round(K @ V6(EB), 1))
print("  TRUE:  ", np.round(K @ V6(TR), 1))
print("law out :", np.round(sigK, 1))

# 5. native ground truth
anim = sorted(glob.glob(os.path.join(HERE, "nat12A[0-9][0-9][0-9]")))[-1]
out = subprocess.run(
    [os.environ.get("ANIM_TO_VTK",
                    os.environ.get("ANIM_TO_VTK", os.path.join(os.environ.get("OPENRADIOSS_PATH", "/home/fernando/Build/OpenRadioss"), "Tools", "exec", "anim_to_vtk_linux64_gf"))),
     anim], capture_output=True, timeout=120).stdout.decode()
i = out.find("TENSORS 3DELEM_Stress")
rows = out[i:].split("\n")[1:4]
nat = np.array([[float(x) for x in r.split()] for r in rows])
print("\nnative global:\n", nat)
natl = R[-1].T @ nat @ R[-1]
print("native local:\n", np.round(natl, 1))
print("native local Kelvin:", np.round(kel(natl), 1))
Sk = np.zeros((6, 6))
Sk[:3, :3] = S
Sk[3, 3] = 1 / (2 * G12)
Sk[4, 4] = 1 / (2 * G13)
Sk[5, 5] = 1 / (2 * G23)
print("strain implied by native (eng):",
      np.round(V6(Sk @ kel(natl)), 5))
EOF