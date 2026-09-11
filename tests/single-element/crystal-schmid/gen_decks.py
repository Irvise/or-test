#!/usr/bin/env python3
"""Generate the crystal-schmid deck pairs.

Six single-brick uniaxial-tension decks: {fcc,bcc} x {[001],[011],[111]},
pulling a 10 mm cube along the given crystal axis (crystal frame == global
frame, no /PROP/TYPE6 needed). Bottom face fully fixed, top face displaced
along the loading axis, lateral faces free -> uniaxial stress in the element.

Target: 5% engineering strain along the loading axis in T=1e-3 s.

Multi-direction cases use ONE /IMPDISP per direction with DISTINCT node
groups (the known same-group fragility, AGENTS.md).

Usage: ./gen_decks.py
"""
import math
import os

HERE = os.path.dirname(os.path.abspath(__file__))

L = 10.0          # cube edge (mm)
STRAIN = 0.05     # engineering strain along the loading axis
TEND = 1.0e-3     # ramp duration (s)
RHO_I = "7.8E-9"  # Mg/mm3 (steel)


def w10(v):
    """Right-justify in 10 columns (RADIoss starter fixed format)."""
    return f"{v:>10}"


def w20(v):
    return f"{v:>20}"


def nodes():
    lines = [w10(i + 1) + "".join(w20(c) for c in xyz)
             for i, xyz in enumerate([
                 (0, 0, 0), (L, 0, 0), (L, L, 0), (0, L, 0),
                 (0, 0, L), (L, 0, L), (L, L, L), (0, L, L)])]
    return "\n".join(lines)


def grnod(gid, name, nodelist):
    rows = [nodelist[i:i + 10] for i in range(0, len(nodelist), 10)]
    return f"/GRNOD/NODE/{gid}\n{name}\n" + \
        "\n".join("".join(w10(n) for n in r) for r in rows)


def funct(fid, name, yend):
    return (f"/FUNCT/{fid}\n{name}\n"
            f"#                  X                   Y\n"
            f"{w20(0)}{w20(0)}\n"
            f"{w20(TEND)}{w20(yend)}")


def impdisp(gid, name, ifunct, direction):
    return (f"/IMPDISP/{gid}\n{name}\n"
            f"#   Ifunct       DIR     Iskew   Isensor   Gnod_id     Frame\n"
            f"{w10(ifunct)}{w10(direction)}{w10(0)}{w10(0)}{w10(gid)}{w10(0)}\n"
            f"#            Scale_x             Scale_y              Tstart"
            f"               Tstop\n"
            f"{w20(1)}{w20(0)}{w20(0)}{w20(0)}\n")


def starter(name, directions):
    """directions: list of (axis_letter, extension_mm, group_id, funct_id)."""
    top = [5, 6, 7, 8]
    bottom = [1, 2, 3, 4]
    out = ["#RADIOSS STARTER", "/BEGIN", name, w10(110) + w10(0),
           w20("Mg") + w20("mm") + w20("s"),
           w20("Mg") + w20("mm") + w20("s"),
           "/MAT/USER01/1", "MFront_crystal", "#              RHO_I",
           RHO_I, "",
           "/PROP/SOLID/1", "steel_prop",
           "#   Isolid    Ismstr               Icpre               Inpts"
           "      Irot    Iframe                  dn",
           w10(0) + w10(10) + w10(0) + w10(0) + w10(0) + w10(0) + w10(0),
           "#                q_a                 q_b                   h",
           w10(0) + w10(0) + w10(0), "",
           "/NODE", nodes(), "",
           "/BCS/1", "fixed_bottom", "#  Tra rot   skew_ID  grnod_ID",
           "   111 111" + w10(0) + w10(11), grnod(11, "bottom", bottom), "",
           "/PART/1", name, w10(1) + w10(1) + w10(0),
           "/BRICK/1", w10(1) + "".join(w10(n) for n in range(1, 9)), ""]
    # loading ramps first: /FUNCT data must be terminated by the next
    # keyword card (no blank lines or comments in between)
    out += [funct(fid, f"ramp_{axis.lower()}", ext)
            for axis, ext, gid, fid in directions]
    # then one IMPDISP per (distinct group, direction)
    for axis, ext, gid, fid in directions:
        out += [grnod(gid, f"top_{axis.lower()}", top),
                impdisp(gid, f"pull_{axis.lower()}", fid, axis), ""]
    out.append("/END")
    return "\n".join(out) + "\n"


def engine(name):
    return f"""#RADIOSS ENGINE
/TITLE
{name} mfront
/VERS/110
/TFILE
1.0E-5
/PRINT/100
/RUN/{name}/1
{TEND:.3E}
/ANIM/DT
0.0 1.0E-4
/ANIM/BRICK/TENS/STRESS
/DT/NODA/CST
0.90 1E-6
/END
"""


# axis -> per-direction displacement components (equal split of the axial
# extension along the direction components) and group ids
CASES = {
    "001": [("Z", STRAIN * L, 5, 1)],
    "011": [("Y", STRAIN * L / math.sqrt(2), 4, 2),
            ("Z", STRAIN * L / math.sqrt(2), 5, 3)],
    "111": [("X", STRAIN * L / math.sqrt(3), 3, 4),
            ("Y", STRAIN * L / math.sqrt(3), 4, 5),
            ("Z", STRAIN * L / math.sqrt(3), 5, 6)],
}

for lattice in ("fcc", "bcc", "hcp", "huang"):
    for axis in ("001", "111") if lattice in ("hcp", "huang") else ("001", "011", "111"):
        name = f"{lattice}_{axis}"
        with open(os.path.join(HERE, f"{name}_0000.rad"), "w") as f:
            f.write(starter(name, CASES[axis]))
        with open(os.path.join(HERE, f"{name}_0001.rad"), "w") as f:
            f.write(engine(name))
        print(f"wrote {name}_000{{0,1}}.rad")
