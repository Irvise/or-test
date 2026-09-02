#!/bin/bash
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
python3 analytic_check.py
