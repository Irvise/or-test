# multi-material

Two different MFront behaviours in ONE dynamic user library, selected
independently through two /MAT/USER cards in a single model.

- `lib/ElasticN7.mfront`  — linear elasticity,  `@OpenRadiossMaterialNumber 7;`
  → generates `lecmuser07.f`, `luser07.f`, `luser07-interface.cxx` and the
  C symbol `openradioss_luser07_interface`; driven by `/MAT/USER07/1`.
- `lib/CowperN12.mfront`  — von Mises + Cowper-Symonds rate plasticity,
  `@OpenRadiossMaterialNumber 12;` → `lecmuser12.f`, `luser12.f`,
  `luser12-interface.cxx`, `openradioss_luser12_interface`; driven by
  `/MAT/USER12/2`.

Model: two 10 mm bricks in a column; brick 1 (material 1) is elastic,
brick 2 (material 2) is elastoplastic. The top face is pulled in X
(1 mm at 1 ms), the bottom face is fixed.

## Validation

Build (see lib/README build steps or the git history):

```
cd lib/src
gfortran ... -c lecmuser07.f luser07.f lecmuser12.f luser12.f
g++ ... -c ElasticN7.cxx TestElasticElasticN7-OpenRadioss.cxx \
     CowperN12.cxx CowperN12-OpenRadioss.cxx \
     luser07-interface.cxx luser12-interface.cxx
ar -rs mfront.a *.o
build_userlib.bash starter="lecmuser07.f lecmuser12.f" \
  engine="luser07.f luser12.f" library=mfront.a link_flags="$TFEL_LINK"
```

Expected (verified): the engine resolves LECMUSER07/LUSER07 for
material 1 and LECMUSER12/LUSER12 for material 2 from the same
libraduser. In the last animation frame the two bricks show clearly
distinct stress states — elastic (element 1) vs plastic (element 2,
with non-zero transverse stress from the von Mises flow and rate
hardening):

```
element 1: sigma_xx = -172.6  sigma_yy = -1.4   sigma_zz = 0.0
element 2: sigma_xx = 173.9   sigma_yy = 0.6    sigma_zz = -0.04
```

(default metrics: `./check_baseline.sh` case `multi-material`)

Without the numbering keyword only one behaviour could exist per
library (both files were `luser01.f`, overwriting each other), so this
test is the regression gate for `@OpenRadiossMaterialNumber`.

# dispatch/

The sharp dispatch check: the same single-brick deck run twice, only
differing in the /MAT/USER card law number (USER07 vs USER12).
Different final stress (845.8 MPa elastic vs 269 MPa plastic) proves
the engine resolves each card to its own generated routine.

