#!/usr/bin/env python3
"""Generate the structured-hexa single-crystal tension decks.

Geometry: straight square bar, 8x8 mm section, 40 mm long (gauge section
8 < x < 32), meshed with 2 mm structured hexa8 bricks (320 elements,
525 nodes) — pure Python, no Gmsh needed. Tension along global X, the
right end pulled 2 mm in 1 ms (~5% gauge strain). The crystal frame is
tied to the element frame:

  ax001: /PROP/SOLID (Ismstr=10), no skew — crystal [001] along the pull
  ax111: /PROP/TYPE6 + /SKEW/FIX rotating the crystal so that crystal
         [111] points along global X

Schmid expectation for FCC {111}<110>: m(001)=m(011)=0.408,
m(111)=0.272 -> the [111] orientation is ~1.5x harder in yield.

The skew frame (crystal axes in global coords):
  g1 = (1/sqrt3, 1/sqrt2, 1/sqrt6)   crystal [100]
  g2 = (1/sqrt3,-1/sqrt2, 1/sqrt6)   crystal [010]
  g3 = (1/sqrt3, 0     ,-2/sqrt6)    crystal [001]
(g1+g2+g3) = (sqrt3,0,0): crystal [111] -> global X. /SKEW/FIX defines
Y' = g2, Z' = g3 (X' = Y' x Z' = g1).

Usage: ./gen_decks.py
"""
import os

HERE = os.path.dirname(os.path.abspath(__file__))

# geometry (mm)
W = 8.0          # square section side
L = 40.0         # length
NEL_W = 6        # elements across the section
NEL_L = 30       # elements along the axis
TEND = 1.0e-3
PULL = 2.0

SEP = ("#---1----|----2----|----3----|----4----|----5----|"
       "----6----|----7----|----8----|----9----|---10----|")


def w10(v):
    return f"{v:>10}"


def w20(v):
    return f"{v:>20}"


def mesh():
    """Structured hexa grid, length along X. Returns nodes dict, elements
    list, left/right grip node sets."""
    dx = L / NEL_L            # along the pull (x)
    dy = dz = W / NEL_W       # across the section (y, z)
    nx = NEL_L + 1            # nodes along x
    ny = nz = NEL_W + 1
    nodes = {}
    nid = 0
    for i in range(nx):
        for k in range(nz):
            for j in range(ny):
                nid += 1
                nodes[nid] = (i * dx, j * dy, k * dz)

    def n(i, j, k):
        return 1 + (i * nz + k) * ny + j

    elems = []
    eid = 0
    for i in range(NEL_L):
        for k in range(NEL_W):
            for j in range(NEL_W):
                eid += 1
                # face at x=i (n1..n4), face at x=i+1 (n5..n8)
                elems.append((eid, n(i, j, k), n(i, j + 1, k),
                              n(i, j + 1, k + 1), n(i, j, k + 1),
                              n(i + 1, j, k), n(i + 1, j + 1, k),
                              n(i + 1, j + 1, k + 1), n(i + 1, j, k + 1)))
    left = [i for i, p in nodes.items() if p[0] == 0.0]
    right = [i for i, p in nodes.items() if p[0] == L]
    return nodes, elems, left, right


def grnod(gid, name, nodelist):
    rows = [nodelist[i:i + 10] for i in range(0, len(nodelist), 10)]
    return (f"/GRNOD/NODE/{gid}\n{name}\n" +
            "\n".join("".join(w10(x) for x in r) for r in rows) + "\n" + SEP)


def skew_card():
    s3, s2, s6 = 3.0 ** 0.5, 2.0 ** 0.5, 6.0 ** 0.5
    g2 = (1 / s3, -1 / s2, 1 / s6)
    g3 = (1 / s3, 0.0, -2 / s6)

    def e20(v):
        return f"{v:.8E}".rjust(20)

    return ("/SKEW/FIX/1\ncrystal_111\n"
            "#                 X1                  Y1                  Z1\n"
            + "".join(e20(c) for c in g2) + "\n"
            "#                 X2                  Y2                  Z2\n"
            + "".join(e20(c) for c in g3) + "\n" + SEP)


def prop_card(variant):
    if variant == "ax001":
        return ("/PROP/SOLID/1\nbar_prop\n"
                "#   Isolid    Ismstr               Icpre               Inpts"
                "      Irot    Iframe                  dn\n"
                + w10(0) + w10(10) + w10(0) + w10(0) + w10(0) + w10(0) + w10(0)
                + "\n#                q_a                 q_b                   h\n"
                + w10(0) + w10(0) + w10(0) + "\n" + SEP)
    return ("/PROP/TYPE6/1\ncrystal_frame\n"
            "#   Isolid    Ismstr               Icpre               Inpts"
            "              Iframe                  dn\n"
            + w10(0) + w10(10) + w20(0) + w20(0) + w20(0) + w20(0) + "\n"
            "#                q_a                 q_b                   h\n"
            + w20(0) + w20(0) + w20(0) + "\n"
            "#                 Vx                  Vy                  Vz"
            "   skew_ID        Ip     Iorth\n"
            + w20(0) + w20(0) + w20(0) + w10(1) + w10(0) + w10(0) + "\n"
            "#                Phi\n" + w20(0) + "\n"
            "#            deltaT_min\n" + w20("1.0E-6") + "\n" + SEP)


def starter(name, variant):
    nodes, elems, left, right = mesh()
    out = ["#RADIOSS STARTER", SEP, "/BEGIN", name, w10(110) + w10(0),
           w20("Mg") + w20("mm") + w20("s"),
           w20("Mg") + w20("mm") + w20("s")]
    if variant == "ax111":
        out.append(skew_card())
    out += ["/MAT/USER01/1", "MFront_crystal", "#              RHO_I",
            "7.8E-9", "", prop_card(variant),
            "/NODE"]
    for nid in sorted(nodes):
        x, y, z = nodes[nid]
        out.append("".join(w10(nid)) + "".join(w20(v) for v in (x, y, z)))
    out.append(SEP)
    out += ["/PART/1", name, w10(1) + w10(1) + w10(0),
            f"/BRICK/1"]
    for e in elems:
        out.append("".join(w10(v) for v in e))
    out.append(SEP)
    out += ["/BCS/1", "fixed_grip", "#  Tra rot   skew_ID  grnod_ID",
            "   111 111" + w10(0) + w10(7),
            grnod(7, "left_grip", left), grnod(8, "right_grip", right),
            "/FUNCT/1\ntension_ramp\n"
            f"{w20(0)}{w20(0)}\n{w20(TEND)}{w20(PULL)}",
            "/IMPDISP/1\npull_x\n"
            "#   Ifunct       DIR     Iskew   Isensor   Gnod_id     Frame\n"
            + w10(1) + w10("X") + w10(0) + w10(0) + w10(8) + w10(0) + "\n"
            "#            Scale_x             Scale_y              Tstart"
            "               Tstop\n"
            + w20(1) + w20(0) + w20(0) + w20(0) + "\n" + SEP,
            "/END"]
    return "\n".join(out) + "\n"


def engine(name):
    return f"""#RADIOSS ENGINE
/TITLE
{name} crystal (hexa)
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
"""


for variant in ("ax001", "ax111"):
    name = f"hexbar_{variant}"
    with open(os.path.join(HERE, f"{name}_0000.rad"), "w") as f:
        f.write(starter(name, variant))
    with open(os.path.join(HERE, f"{name}_0001.rad"), "w") as f:
        f.write(engine(name))
    print(f"wrote {name}_000{{0,1}}.rad")