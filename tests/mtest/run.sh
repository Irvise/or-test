#!/bin/bash
SUITE="$(cd "$HERE/../.." && pwd)"   # repo root
export MFRONT_BIN="${MFRONT_BIN:-/home/fernando/Build/tfel-build/mfront/src/mfront}"
export OPENRADIOSS_PATH="${OPENRADIOSS_PATH:-/home/fernando/Build/OpenRadioss}"
export ANIM_TO_VTK="${ANIM_TO_VTK:-$OPENRADIOSS_PATH/Tools/exec/anim_to_vtk_linux64_gf}"
# MTest cross-validation of the CowperSymonds law through the generic
# interface (independent of the OpenRadioss path). Requires mtest on PATH
# and the generic behaviour built here (CowperGeneric.mfront -> src/).
cd "$(dirname "$0")"
export FC=gfortran
if [ ! -f src/libBehaviour.so ]; then
  mfront --obuild --interface=generic CowperGeneric.mfront > build.log 2>&1 || {
    echo "generic build FAILED"; tail -3 build.log; exit 1; }
fi
mtest shear.mtest > mtest_shear.log 2>&1 && echo "shear.mtest: SUCCESS" || { echo "shear FAILED"; tail -3 mtest_shear.log; exit 1; }
mtest uniaxial.mtest > mtest_uniaxial.log 2>&1 && echo "uniaxial.mtest: SUCCESS" || { echo "uniaxial FAILED"; tail -3 mtest_uniaxial.log; exit 1; }
# Hill-in-law analytic gate (OrthotropicLinearHardening, 3 uniaxial axes)
if [ ! -f src_olaw/src/libBehaviour.so ]; then
  mkdir -p src_olaw && cd src_olaw
  mfront --obuild --interface=generic \
    ../../behaviours/OrthotropicLinearHardeningOpenRadioss.mfront \
    > build.log 2>&1 || { echo "generic build FAILED"; tail -3 build.log; exit 1; }
  cd ..
fi
for ax in x y z; do
  mtest ortho_law_uni${ax}.mtest > mtest_olaw_${ax}.log 2>&1 \
    && echo "ortho_law_uni${ax}.mtest: SUCCESS" \
    || { echo "ortho_law_uni${ax} FAILED"; tail -3 mtest_olaw_${ax}.log; exit 1; }
done
python3 ortho_law_check.py
