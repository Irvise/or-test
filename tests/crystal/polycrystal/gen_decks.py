#!/usr/bin/python3
"""Generate the polycrystal RVE decks (Python-geometry, hexa voxel grains).

Geometry: a 10 mm cube discretised on an N x N x N structured HEXA8 grid
(1000 cells for N=10). numpy Voronoi (fixed seed) assigns every cell to
one of NG grains; each grain becomes its own /PART with

  - /PROP/TYPE6 + /SKEW/FIX: the grain's crystal orientation (the same
    orientation mechanism validated by the dogbone ax111 pair)
  - /MAT/USER01 (FCC law, grains 1..NGF) or /MAT/USER02 (numbered BCC
    variant, grains NGF+1..NG): both laws in ONE user library built with
    @OpenRadiossMaterialNumber.

Loading: -X face fully fixed, +X face pulled 1% in 1 ms (10/s engineering
rate, small enough that the viscoplastic overstress stays small and the
TYPE6 orientation frame is safe).

Grain orientations: fixed Euler angles (phi1, Phi, phi2) in degrees,
converted to the orientation matrix g = Rz(phi1) Rx(Phi) Rz(phi2); the
crystal axes in global coords are the COLUMNS of g. The /SKEW/FIX card
takes Y' = column 2, Z' = column 3.

Usage: ./gen_decks.py [N] [NG]
"""
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))

N = int(sys.argv[1]) if len(sys.argv) > 1 else 10       # cells per edge
NG = int(sys.argv[2]) if len(sys.argv) > 2 else 8       # grains
NGF = NG // 2                                           # FCC grains
L = 10.0                                                # cube edge (mm)
TEND = 1.0e-3
PULL = 0.01 * L                                         # 1% engineering
EULERS = [  # (phi1, Phi, phi2) degrees — deterministic orientation set
    (0.0, 0.0, 0.0),
    (45.0, 0.0, 0.0),
    (0.0, 54.7356, 45.0),   # [111] || X
    (32.0, 48.0, 17.0),
    (75.0, 32.0, 61.0),
    (12.0, 77.0, 33.0),
    (53.0, 19.0, 7.0),
    (66.0, 43.0, 84.0),
][:NG]


def w10(v):
    return f"{v:>10}"


def w20(v):
    return f"{v:>20}"


SEP = ("#---1----|----2----|----3----|----4----|----5----|"
       "----6----|----7----|----8----|----9----|---10----|")


def euler_matrix(phi1, phi, phi2):
    """Bunge convention: g = Rz(phi1) Rx(phi) Rz(phi2) (degrees)."""
    def rz(a):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        return np.array([[c, -s, 0.0], [s, c, 0.0], [0.0, 0.0, 1.0]])

    def rx(a):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        return np.array([[1.0, 0.0, 0.0], [0.0, c, -s], [0.0, s, c]])

    return rz(phi1) @ rx(phi) @ rz(phi2)


def grains():
    """Assign each cell to the nearest Voronoi seed; returns (labels,
    seeds)."""
    rng = np.random.default_rng(20260909)
    seeds = rng.random((NG, 3)) * L
    # cell centers
    c = (np.arange(N) + 0.5) * (L / N)
    cc = np.stack(np.meshgrid(c, c, c, indexing="ij"), axis=-1).reshape(-1, 3)
    d = ((cc[:, None, :] - seeds[None, :, :]) ** 2).sum(axis=2)
    return d.argmin(axis=1), seeds


def euler_grids(labels):
    """Grain label -> 3D array of grain ids (k-major x fastest)."""
    return labels.reshape(N, N, N)


def nodes_and_elements(grain_grid):
    """Structured hexa grid: node ids (1-based), per-cell grain id.

    Radioss HEXA connectivity: bottom face CCW seen from +Z, then top
    face CCW (the ordering used by the single-brick decks).
    Returns (node lines, [(cell_grain, connectivity)]).
    """
    h = L / N
    coords = [(i * h, j * h, k * h)
              for k in range(N + 1) for j in range(N + 1) for i in range(N + 1)]
    node_lines = [w10(idx + 1) + "".join(w20(c) for c in xyz)
                  for idx, xyz in enumerate(coords)]
    nid = lambda i, j, k: 1 + (k * (N + 1) + j) * (N + 1) + i
    elems = []
    eid = 0
    for k in range(N):
        for j in range(N):
            for i in range(N):
                g = int(grain_grid[i, j, k]) + 1  # grain ids are 1-based
                conn = [nid(i, j, k), nid(i + 1, j, k), nid(i + 1, j + 1, k),
                        nid(i, j + 1, k), nid(i, j, k + 1), nid(i + 1, j, k + 1),
                        nid(i + 1, j + 1, k + 1), nid(i, j + 1, k + 1)]
                elems.append((g, conn))
    return node_lines, elems, nid


def skew_card(sid, g):
    """/SKEW/FIX from the orientation matrix columns (Y' = col 2,
    Z' = col 3; X' = Y' x Z' = col 1 for a right-handed g)."""
    y, z = g[:, 1], g[:, 2]
    return (f"/SKEW/FIX/{sid}\ngrain_{sid}\n"
            "#                 X1                  Y1                  Z1\n"
            + "".join(w20(c) for c in y) + "\n"
            "#                 X2                  Y2                  Z2\n"
            + "".join(w20(c) for c in z) + "\n" + SEP)


def prop_card(sid):
    """/PROP/TYPE6 referencing the grain's skew (Ismstr=10, Iorth=0)."""
    return (f"/PROP/TYPE6/{sid}\ngrain_frame_{sid}\n"
            "#   Isolid    Ismstr               Icpre               Inpts"
            "              Iframe                  dn\n"
            + w10(0) + w10(10) + w20(0) + w20(0) + w20(0) + w20(0) + "\n"
            "#                q_a                 q_b                   h\n"
            + w20(0) + w20(0) + w20(0) + "\n"
            "#                 Vx                  Vy                  Vz"
            "   skew_ID        Ip     Iorth\n"
            + w20(0) + w20(0) + w20(0) + w10(sid) + w10(0) + w10(0) + "\n"
            "#                Phi\n" + w20(0) + "\n"
            "#            deltaT_min\n" + w20("1.0E-6") + "\n" + SEP)


def starter(name):
    labels, seeds = grains()
    gg = euler_grids(labels)
    node_lines, elems, nid = nodes_and_elements(gg)

    out = ["#RADIOSS STARTER", SEP, "/BEGIN", name, w10(110) + w10(0),
           w20("Mg") + w20("mm") + w20("s"),
           w20("Mg") + w20("mm") + w20("s")]
    # skews first (referenced by the props)
    for sid in range(1, NG + 1):
        out.append(skew_card(sid, euler_matrix(*EULERS[sid - 1])))
    # one /MAT/USER1i per law family; the law's parameters use defaults
    out += ["/MAT/USER01/1", "MFront_crystal_FCC", "#              RHO_I",
            "7.8E-9", "",
            "/MAT/USER02/2", "MFront_crystal_BCC", "#              RHO_I",
            "7.8E-9", ""]
    # one prop per grain
    for sid in range(1, NG + 1):
        out.append(prop_card(sid))
    # /PART per grain: prop sid, mat = 1 (FCC) for sid<=NGF else 2 (BCC)
    grain_elems = {sid: [] for sid in range(1, NG + 1)}
    for eid, (g, conn) in enumerate(elems):
        grain_elems[g].append((eid + 1, conn))
    for sid in range(1, NG + 1):
        mat = 1 if sid <= NGF else 2
        out += [f"/PART/{sid}", f"{name}_grain{sid}",
                w10(sid) + w10(mat) + w10(0)]
    # nodes
    out += ["/NODE"] + node_lines
    # elements per grain, in /BRICK/<setid> sets named by the part id
    for sid in range(1, NG + 1):
        out.append(f"/BRICK/{sid}")
        for eid, conn in grain_elems[sid]:
            out.append(w10(eid) + "".join(w10(n) for n in conn))
    # BCS: -X face fixed; loading group: +X face
    fix = [nid(0, j, k) for k in range(N + 1) for j in range(N + 1)]
    top = [nid(N, j, k) for k in range(N + 1) for j in range(N + 1)]

    def grnod(gid, nm, ids):
        rows = [ids[i:i + 10] for i in range(0, len(ids), 10)]
        return (f"/GRNOD/NODE/{gid}\n{nm}\n" +
                "\n".join("".join(w10(n) for n in r) for r in rows) + "\n"
                + SEP)

    out += ["/BCS/1", "fixed_x0", "#  Tra rot   skew_ID  grnod_ID",
            "   111 111" + w10(0) + w10(101), grnod(101, "x0_face", fix),
            grnod(102, "x1_face", top),
            f"/FUNCT/1\ntension_ramp\n"
            f"{w20(0)}{w20(0)}\n{w20(TEND)}{w20(PULL)}",
            "/IMPDISP/1\npull_x\n"
            "#   Ifunct       DIR     Iskew   Isensor   Gnod_id     Frame\n"
            + w10(1) + w10("X") + w10(0) + w10(0) + w10(102) + w10(0) + "\n"
            "#            Scale_x             Scale_y              Tstart"
            "               Tstop\n"
            + w20(1) + w20(0) + w20(0) + w20(0) + "\n" + SEP,
            "/END"]
    txt = "\n".join(out) + "\n"
    with open(os.path.join(HERE, f"{name}_0000.rad"), "w") as f:
        f.write(txt)
    # report
    for sid in range(1, NG + 1):
        print(f"grain {sid}: {len(grain_elems[sid]):4d} cells, "
              f"law {'FCC' if sid <= NGF else 'BCC'}, "
              f"euler {EULERS[sid - 1]}")
    print(f"{len(elems)} cells, {len(node_lines)} nodes")


def engine(name):
    with open(os.path.join(HERE, f"{name}_0001.rad"), "w") as f:
        f.write(f"""#RADIOSS ENGINE
/TITLE
{name} polycrystal
/VERS/110
/TFILE
1.0E-5
/PRINT/100
/RUN/{name}/1
      1.0E-3
/ANIM/DT
0.0 1.0E-4
/ANIM/BRICK/TENS/STRESS
/DT/NODA/CST
0.90 1E-6
/END
""")


if __name__ == "__main__":
    name = "polycrystal"
    starter(name)
    engine(name)
    print(f"wrote {name}_000{{0,1}}.rad")
