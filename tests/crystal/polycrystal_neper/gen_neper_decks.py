#!/usr/bin/python3
"""Convert the Neper 8-grain Abaqus mesh into Radioss starter/engine decks.

Uses the same crystal orientations, MFront crystal laws (USER01 FCC,
USER02 BCC) and loading as or_test/tests/crystal/polycrystal, but with a
conformal Neper mesh instead of the 10x10x10 voxel grid.
"""
import math
import os

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
INP = os.path.join(HERE, 'poly8.inp')
NAME = 'npoly'
NG = 8
NGF = 4
L = 10.0
TEND = 1.0e-3
PULL = 0.01 * L
EULERS = [
    (0.0, 0.0, 0.0),
    (45.0, 0.0, 0.0),
    (0.0, 54.7356, 45.0),
    (32.0, 48.0, 17.0),
    (75.0, 32.0, 61.0),
    (12.0, 77.0, 33.0),
    (53.0, 19.0, 7.0),
    (66.0, 43.0, 84.0),
]

SEP = ("#---1----|----2----|----3----|----4----|----5----|"
       "----6----|----7----|----8----|----9----|---10----|")


def w10(v):
    return f"{v:>10}"


def w20(v):
    return f"{v:>20}"


def euler_matrix(phi1, phi, phi2):
    def rz(a):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        return np.array([[c, -s, 0.0], [s, c, 0.0], [0.0, 0.0, 1.0]])

    def rx(a):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        return np.array([[1.0, 0.0, 0.0], [0.0, c, -s], [0.0, s, c]])

    return rz(phi1) @ rx(phi) @ rz(phi2)


def parse_inp(path):
    nodes, elems, elsets, nsets = {}, {}, {}, {}
    section = None
    for raw in open(path):
        line = raw.strip()
        if not line:
            continue
        if line.startswith('*'):
            low = line.lower()
            if low.startswith('*node'):
                section = 'node'
            elif low.startswith('*element'):
                section = 'element'
            elif low.startswith('*elset'):
                section = 'elset'
                name = low.split('elset=')[1].split(',')[0].strip()
                elsets[name] = []
            elif low.startswith('*nset'):
                section = 'nset'
                name = low.split('nset=')[1].split(',')[0].strip()
                nsets[name] = []
            else:
                section = None
            continue
        vals = [v.strip() for v in line.split(',') if v.strip()]
        if not vals:
            continue
        if section == 'node':
            nodes[int(vals[0])] = tuple(float(v) for v in vals[1:4])
        elif section == 'element':
            # C3D20: first 8 entries are the corner nodes (C3D8 ordering)
            n = [int(v) for v in vals[1:21]]
            # Abaqus C3D20 -> Radioss BRIC20: corners, bottom mid-edges,
            # vertical mid-edges, top mid-edges
            elems[int(vals[0])] = n[:8]
        elif section == 'elset':
            elsets[list(elsets)[-1]].extend(int(v) for v in vals)
        elif section == 'nset':
            nsets[list(nsets)[-1]].extend(int(v) for v in vals)
    return nodes, elems, elsets, nsets


def skew_card(sid, g):
    y, z = g[:, 1], g[:, 2]
    return (f"/SKEW/FIX/{sid}\ngrain_{sid}\n"
            "#                 X1                  Y1                  Z1\n"
            + "".join(w20(c) for c in y) + "\n"
            "#                 X2                  Y2                  Z2\n"
            + "".join(w20(c) for c in z) + "\n" + SEP)


def prop_card(sid):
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


def grnod(gid, nm, ids):
    rows = [ids[i:i + 10] for i in range(0, len(ids), 10)]
    return (f"/GRNOD/NODE/{gid}\n{nm}\n" +
            "\n".join("".join(w10(n) for n in r) for r in rows) + "\n" + SEP)


def main():
    nodes, elems, elsets, nsets = parse_inp(INP)
    grain_elems = {s: [] for s in range(1, NG + 1)}
    for s in range(1, NG + 1):
        for eid in elsets[f'poly{s}']:
            grain_elems[s].append((eid, elems[eid]))
    fix = sorted(nsets['x0'])
    top = sorted(nsets['x1'])

    out = ["#RADIOSS STARTER", SEP, "/BEGIN", NAME, w10(110) + w10(0),
           w20("Mg") + w20("mm") + w20("s"),
           w20("Mg") + w20("mm") + w20("s")]
    for sid in range(1, NG + 1):
        out.append(skew_card(sid, euler_matrix(*EULERS[sid - 1])))
    out += ["/MAT/USER01/1", "MFront_crystal_FCC", "#              RHO_I",
            "7.8E-9", "",
            "/MAT/USER02/2", "MFront_crystal_BCC", "#              RHO_I",
            "7.8E-9", ""]
    for sid in range(1, NG + 1):
        out.append(prop_card(sid))
    for sid in range(1, NG + 1):
        mat = 1 if sid <= NGF else 2
        out += [f"/PART/{sid}", f"{NAME}_grain{sid}",
                w10(sid) + w10(mat) + w10(0)]
    out += ["/NODE"] + [w10(n) + "".join(w20(c) for c in xyz)
                        for n, xyz in sorted(nodes.items())]
    for sid in range(1, NG + 1):
        out.append(f"/BRICK/{sid}")
        for eid, conn in grain_elems[sid]:
            out.append(w10(eid) + "".join(w10(n) for n in conn))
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
    with open(os.path.join(HERE, f"{NAME}_0000.rad"), 'w') as f:
        f.write("\n".join(out) + "\n")
    with open(os.path.join(HERE, f"{NAME}_0001.rad"), 'w') as f:
        f.write(f"""#RADIOSS ENGINE
/TITLE
{NAME} Neper polycrystal
/VERS/110
/TFILE
1.0E-5
/PRINT/100
/RUN/{NAME}/1
      1.0E-3
/ANIM/DT
0.0 1.0E-4
/ANIM/BRICK/TENS/STRESS
/DT/NODA/CST
0.90 1E-6
/END
""")
    for sid in range(1, NG + 1):
        print(f"grain {sid}: {len(grain_elems[sid]):4d} cells, "
              f"law {'FCC' if sid <= NGF else 'BCC'}")
    print(f"{len(elems)} cells, {len(nodes)} nodes, {len(fix)}/{len(top)} BC nodes")


if __name__ == '__main__':
    main()
