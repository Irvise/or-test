# ortho

Orthotropic law validation. OrthoHooke.mfront is MTest-validated:
uniaxial z: sigma_zz = -9044 ≈ E3*eps_zz = -9000, and (since the
G12/G23 stiffness fix) all three shear planes match the analytic
moduli: EXY -> G12, EXZ -> G13, EYZ -> G23 (see ../mtest/ortho_shear*.mtest).

## /PROP/TYPE6 card format (RESOLVED)

The hm_reader "unsupported field exists" error was a deck-authoring
issue. Per `hm_cfg_files/config/CFG/radioss110/PROP/prop_p6_sol_orth.cfg`
(radioss51 format), the first data line is

    CARD("%10d%10d          %10d          %10d          %10d%20lg",
         ISOLID,Ismstr,Icpre,NBP,Iframe,dn)

i.e. fields at 10-char columns with 10-char gaps, Iframe in a 20-char
field (cols 61-80) and dn in the next 20-char field. The MAT_BETA
("Phi") and deltaT_min cards are single %20lg fields (strict 20-char
columns), and plain `1.E-6` must be `1.0E-6`. See validation/starter_0000.rad
for a working card.

## ISORTH=1 frame-rotation limitation (OPEN)

With a working /PROP/TYPE6, the Radioss-path comparison against native
LAW12 (same deck, same 9 constants, stays elastic) FAILS for the mfront
law: sig_xy = 5824 vs native 16999 (analytic G12*gamma = 18000, native
reaches 0.94x of it).

Root cause (established by instrumentation, see the git history):
- the engine rotates the strain increments into the element's
  orthotropic local frame (MREPLOC/MROTENS in usermat_solid.F) and
  rotates the returned stress back;
- that local frame ROTATES with the element (USERBUF%R11..R33 was
  observed spinning by ~14 degrees under a gamma=0.6 simple shear);
- the interface self-accumulates the strain increments in a UVAR slot
  (needed to fix the shear+spin artifact for isotropic laws), which is
  only valid in a FIXED frame. Accumulating local-frame increments
  across a rotating frame corrupts the total strain;
- isotropic laws are unaffected (frame rotation is a no-op for an
  isotropic response), which is why all isotropic tests pass.

Fixing this requires frame-objective strain accumulation (rotate the
stored accumulated strain by dR = R_new^T R_old each step) or using the
engine's own frame-consistent accumulated strain for ISORTH elements.
Until then: do not use /PROP/TYPE6 with orthotropic MFront laws under
finite rotation; put the orthotropy inside the law (Hill tensor, see
ortho-law/) or keep the element frame fixed.

The comparison script is still `./run_cmp.sh <behaviour>` (requires
fixing the /MAT/USER01 card to provide the 9 properties, one per line).
`validation/` contains a self-contained analytic-check deck pair.

NOTE (2026-09): the committed `native_ortho_*.rad` decks are /MAT/LAW44
(steel JC), NOT the LAW12 twin this comparison describes. The true
elastic LAW12 twin lives in `frame-study/nat12_*.rad` and reproduces
the documented native sig 16999. The frame-objective machinery was
dissected there (see frame-study/README.md): the DEPS measure under
the ISORTH path carries lifecycle artifacts and the native response is
not reproducible from the exposed channels — `objective` stays
opt-in-experimental, `legacy` default.
