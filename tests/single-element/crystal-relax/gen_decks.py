#!/usr/bin/env python3
"""Generate the crystal-relaxation deck pairs.

Single 10 mm FCC brick, tension in Z: ramp to eps_target over T_ramp,
then HOLD the displacement (flat function segment) for T_hold. During
the hold the strain rate drops to zero and the viscoplastic overstress
relaxes: the stress must decay monotonically towards the quasi-static
flow level. Two law variants: n=10 (default) and n=30 (stiffer rate
sensitivity -> slower relaxation).

Function layout (one /FUNCT, 3 points):
    (0, 0) (T_ramp, d) (T_ramp+T_hold, d)

Usage: ./gen_decks.py
"""
import os

HERE = os.path.dirname(os.path.abspath(__file__))
L = 10.0
STRAIN = 0.02          # 2% tension
T_RAMP = 3.0e-4        # ramp duration (s)  -> rate ~ 67/s
T_HOLD = 7.0e-4        # hold duration (s)
TEND = T_RAMP + T_HOLD


def w10(v):
    return f"{v:>10}"


def w20(v):
    return f"{v:>20}"


SEP = ("#---1----|----2----|----3----|----4----|----5----|"
       "----6----|----7----|----8----|----9----|---10----|")


def funct_points():
    """S-curve (smoothstep) ramp + flat hold: the displacement reaches
    d_max with ZERO velocity and acceleration at t=T_ramp, so the hold
    does not impulsively excite the single free element (a linear ramp
    stop rings it at ~25 kHz for the rest of the run)."""
    n = 12  # sampled points across the ramp
    pts = [(0.0, 0.0)]
    for i in range(1, n + 1):
        x = i / n
        pts.append((T_RAMP * x, STRAIN * L * (3 * x * x - 2 * x * x * x)))
    pts.append((TEND, STRAIN * L))
    return pts


def starter(name):
    out = ["#RADIOSS STARTER", SEP, "/BEGIN", name, w10(110) + w10(0),
           w20("Mg") + w20("mm") + w20("s"),
           w20("Mg") + w20("mm") + w20("s"),
           "/MAT/USER01/1", "MFront_crystal", "#              RHO_I",
           "7.8E-9", "",
           "/PROP/SOLID/1", "steel_prop",
           "#   Isolid    Ismstr               Icpre               Inpts"
           "      Irot    Iframe                  dn",
           w10(0) + w10(10) + w10(0) + w10(0) + w10(0) + w10(0) + w10(0),
           "#                q_a                 q_b                   h",
           w10(0) + w10(0) + w10(0), "",
           "/NODE",
           w10(1) + w20(0) + w20(0) + w20(0),
           w10(2) + w20(L) + w20(0) + w20(0),
           w10(3) + w20(L) + w20(L) + w20(0),
           w10(4) + w20(0) + w20(L) + w20(0),
           w10(5) + w20(0) + w20(0) + w20(L),
           w10(6) + w20(L) + w20(0) + w20(L),
           w10(7) + w20(L) + w20(L) + w20(L),
           w10(8) + w20(0) + w20(L) + w20(L), "",
           "/BCS/1", "fixed_bottom", "#  Tra rot   skew_ID  grnod_ID",
           "   111 111" + w10(0) + w10(11),
           "/GRNOD/NODE/11\nbottom\n"
           + "".join(w10(n) for n in (1, 2, 3, 4)) + "\n" + SEP,
           # lateral confinement of the top face: with every DOF either
           # fixed or kinematically driven there are no free DOFs, so the
           # element cannot ring (a free-standing single element under
           # ramp+hold rings laterally, pumped by the plastic-contraction
           # demand - the stress then alternates with the FPS oscillation).
           # The state is uniaxial STRAIN; the relaxation gates (monotone
           # decay, n-ordering) are unaffected.
           "/BCS/2", "lateral_top", "#  Tra rot   skew_ID  grnod_ID",
           "   011 000" + w10(0) + w10(5),
           "/PART/1", name, w10(1) + w10(1) + w10(0),
           "/BRICK/1", w10(1) + "".join(w10(n) for n in range(1, 9)), "",
           "/GRNOD/NODE/5\ntop\n" + "".join(w10(n) for n in (5, 6, 7, 8)),
           # NOTE: the funct block must NOT end with a newline - the
           # reader consumes a blank line as an extra (0,0) data point
           ("/FUNCT/1\nramp_hold_z\n"
            "#                  X                   Y\n"
            + "".join(f"{t:>20.8E}{d:>20.9E}\n"
                      for t, d in funct_points()).rstrip("\n")),
           "/IMPDISP/1\npull_z\n"
           "#   Ifunct       DIR     Iskew   Isensor   Gnod_id     Frame\n"
           + w10(1) + w10("Z") + w10(0) + w10(0) + w10(5) + w10(0) + "\n"
           "#            Scale_x             Scale_y              Tstart"
           "               Tstop\n"
           + w20(1) + w20(0) + w20(0) + w20(0) + "\n" + SEP,
           "/END"]
    return "\n".join(out) + "\n"


def engine(name):
    # dense animation sampling during the hold to resolve the decay
    return f"""#RADIOSS ENGINE
/TITLE
{name} relaxation
/VERS/110
/TFILE
1.0E-5
/PRINT/100
/RUN/{name}/1
{TEND:.3E}
/ANIM/DT
{T_RAMP:.3E} 1.0E-5
/ANIM/BRICK/TENS/STRESS
/DT/NODA/CST
0.90 1E-6
/END
"""


for tag in ("n10", "n30"):
    name = f"crystal_relax_{tag}"
    with open(os.path.join(HERE, f"{name}_0000.rad"), "w") as f:
        f.write(starter(name))
    with open(os.path.join(HERE, f"{name}_0001.rad"), "w") as f:
        f.write(engine(name))
    print(f"wrote {name}_000{{0,1}}.rad")
