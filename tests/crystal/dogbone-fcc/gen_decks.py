#!/usr/bin/env python3
"""Generate the GMSH-meshed single-crystal dogbone decks (tet10).

Geometry: the filleted dog-bone from ../../dogbone/tet10 (Gmsh, see
dogbone.geo there), tension along global X with the right grip pulled
2 mm in 1 ms (~3.3% strain). The crystal frame is tied to the element
frame, so the loading axis relative to the crystal is set either

  ax001: no /PROP — crystal [001] along the pull (crystal == global)
  ax111: /PROP/TYPE6 + /SKEW/FIX rotating the crystal so that
         crystal [111] points along global X (the pull axis)

Schmid expectation for FCC {111}<110>: m(001) = m(011) = 0.408,
m(111) = 0.272 -> the [111] orientation is ~1.5x harder in yield.
With the isotropic elastic constants used here, the elastic response is
identical, so the ratio isolates the slip-system physics.

The skew frame for ax111 (crystal axes expressed in global coords):
  g1 = (1/sqrt3, 1/sqrt2, 1/sqrt6)   crystal [100]
  g2 = (1/sqrt3,-1/sqrt2, 1/sqrt6)   crystal [010]
  g3 = (1/sqrt3, 0     ,-2/sqrt6)    crystal [001]
(g1+g2+g3) = (sqrt3,0,0): crystal [111] -> global X. The /SKEW/FIX card
defines Y' = g2, Z' = g3 (X' = Y' x Z' = g1).

Usage: ./gen_decks.py
"""
import math
import os

HERE = os.path.dirname(os.path.abspath(__file__))
MESH = os.path.abspath(os.path.join(
    HERE, "..", "..", "dogbone", "tet10", "dogbone.rad"))
GROUPS = os.path.abspath(os.path.join(
    HERE, "..", "..", "dogbone", "tet10", "groups.rad"))

TEND = 1.0e-3
PULL = 2.0  # mm


def w10(v):
    return f"{v:>10}"


def w20(v):
    return f"{v:>20}"


SEP = ("#---1----|----2----|----3----|----4----|----5----|"
       "----6----|----7----|----8----|----9----|---10----|")


def grip_nodes():
    """Extract the left (7) and right (8) grip node groups from the
    existing dogbone groups.rad."""
    groups = {}
    cur = None
    with open(GROUPS) as f:
        for line in f:
            s = line.strip()
            if s.startswith("/GRNOD/NODE/"):
                cur = int(s.rsplit("/", 1)[1])
                groups[cur] = []
            elif cur is not None:
                if s.startswith("/"):
                    cur = None
                elif s and not s.startswith("#"):
                    try:
                        groups[cur].extend(int(t) for t in s.split())
                    except ValueError:
                        pass
    return groups[7], groups[8]


def grnod(gid, name, nodelist):
    rows = [nodelist[i:i + 10] for i in range(0, len(nodelist), 10)]
    return (f"/GRNOD/NODE/{gid}\n{name}\n" +
            "\n".join("".join(w10(n) for n in r) for r in rows) + "\n" + SEP)


def skew_card():
    s3, s2, s6 = math.sqrt(3.0), math.sqrt(2.0), math.sqrt(6.0)
    g2 = (1 / s3, -1 / s2, 1 / s6)   # skew Y' = crystal [010]
    g3 = (1 / s3, 0.0, -2 / s6)      # skew Z' = crystal [001]
    return ("/SKEW/FIX/1\ncrystal_111\n"
            "#                 X1                  Y1                  Z1\n"
            + "".join(w20(c) for c in g2) + "\n"
            "#                 X2                  Y2                  Z2\n"
            + "".join(w20(c) for c in g3) + "\n" + SEP)


def prop_card(variant):
    if variant == "ax001":
        return ("/PROP/SOLID/1\nsteel_prop\n"
                "#   Isolid    Ismstr               Icpre               Inpts"
                "      Irot    Iframe                  dn\n"
                + w10(0) + w10(10) + w10(0) + w10(0) + w10(0) + w10(0) + w10(0)
                + "\n#                q_a                 q_b                   h\n"
                + w10(0) + w10(0) + w10(0) + "\n" + SEP)
    # ax111: orthotropic element, frame from /SKEW/FIX/1
    # card layout per prop_p6_sol_orth.cfg (radioss51): 10-char fields
    # with 10-char gaps, Iframe in cols 71-80, dn in 81-100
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
    left, right = grip_nodes()
    out = [f"#RADIOSS STARTER", SEP, "/BEGIN", name, w10(110) + w10(0),
           w20("Mg") + w20("mm") + w20("s"),
           w20("Mg") + w20("mm") + w20("s"),
           "/MAT/USER01/1", "MFront_crystal", "#              RHO_I",
           "7.8E-9", "", prop_card(variant),
           "/PART/3000001", name, w10(1) + w10(1) + w10(0),
           f"#include {MESH}",
           SEP,
           "/BCS/1", "fixed_grip", "#  Tra rot   skew_ID  grnod_ID",
           "   111 111" + w10(0) + w10(7), grnod(7, "left_grip", left),
           grnod(8, "right_grip", right),
           f"/FUNCT/1\ntension_ramp\n"
           f"{w20(0)}{w20(0)}\n{w20(TEND)}{w20(PULL)}",
           "/IMPDISP/1\npull_x\n"
           "#   Ifunct       DIR     Iskew   Isensor   Gnod_id     Frame\n"
           + w10(1) + w10("X") + w10(0) + w10(0) + w10(8) + w10(0) + "\n"
           "#            Scale_x             Scale_y              Tstart"
           "               Tstop\n"
           + w20(1) + w20(0) + w20(0) + w20(0) + "\n" + SEP,
           "/END"]
    if variant == "ax111":
        # /SKEW must come before the property that references it
        out.insert(out.index(prop_card(variant)) - 1 if False else 12, "")
    txt = "\n".join(out) + "\n"
    if variant == "ax111":
        # place the skew card right after the unit system lines
        txt = txt.replace("/MAT/USER01/1", skew_card() + "\n/MAT/USER01/1", 1)
    return txt


def engine(name):
    return f"""#RADIOSS ENGINE
/TITLE
{name} crystal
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
    name = f"dogbone_{variant}"
    with open(os.path.join(HERE, f"{name}_0000.rad"), "w") as f:
        f.write(starter(name, variant))
    with open(os.path.join(HERE, f"{name}_0001.rad"), "w") as f:
        f.write(engine(name))
    print(f"wrote {name}_000{{0,1}}.rad")
