#!/bin/bash
# Cyclic load-unload-reload: mfront vs native, per-frame stress comparison.
declare -A CYC
R=/home/fernando/Build/or_test/run_test.sh
TOOL=/home/fernando/Build/or_test/tests/tools/mfrontrun.py
for side in mfront native; do
  rm -rf wk && mkdir wk && cd wk
  cp ../${side}_0000.rad ${side}_0000.rad; cp ../${side}_0001.rad ${side}_0001.rad
  $R /home/fernando/Build/or_test/behaviours/JCRK.mfront ${side}_0000.rad ${side}_0001.rad . > run.log 2>&1
  [ $? -ne 0 ] && { echo "$side FAILED:"; tail -3 run.log; cd ..; exit 1; }
  mkdir -p ../${side}_anim && cp ${side}A[0-9][0-9][0-9] ../${side}_anim/ 2>/dev/null
  cd ..
done
timeout 600 $TOOL frames mfront_anim mfront native_anim native
rm -rf mfront_anim native_anim
