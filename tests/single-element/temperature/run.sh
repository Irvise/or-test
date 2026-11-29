#!/bin/bash
OR_TEST_ROOT="${OR_TEST_ROOT:-$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel 2>/dev/null)}"
if [ -z "$OR_TEST_ROOT" ]; then
    echo "or_test: cannot locate the repository root; run from a git checkout" >&2
    return 1 2>/dev/null || exit 1
fi
. "$OR_TEST_ROOT/tests/lib/env.sh"
SUITE="$OR_TEST_ROOT"
# Temperature wire validation: TemperatureCheck zeroes the stress only
# when the temperature is NaN (wire failure). T = 0.0 (unset, non-thermal
# deck) is passed through legitimately with a one-time engine warning.
declare -A E CYC
R=$SUITE/run_test.sh
TOOL=$SUITE/tests/tools/mfrontrun.py
cd "$(dirname "$0")"
rm -rf wk && mkdir wk && cd wk
cp ../temperature_0000.rad temperature_0000.rad
cp ../temperature_0001.rad temperature_0001.rad
timeout 280 $R $SUITE/behaviours/TemperatureCheck.mfront \
  temperature_0000.rad temperature_0001.rad . > run.log 2>&1
if [ $? -ne 0 ]; then echo "temperature FAILED:"; tail -3 run.log; cd ..; exit 1; fi
E=$(grep -aE "^ +[0-9]+ " temperature_0001.out | grep -aE 'NODE|SOLID' | awk 'NF>=12' | tail -1 | awk '{print $7}')
if "$PYTHON" -c "import sys; sys.exit(0 if abs(float('$E')) > 1e6 else 1)"; then
  echo "temperature PASS (energy $E — T wired through)"
else
  echo "temperature FAILED (energy $E — stress zeroed, NaN temperature)"
  exit 1
fi
