#!/bin/bash
export OPENRADIOSS_PATH=/home/fernando/Build/OpenRadioss
export RAD_CFG_PATH=$OPENRADIOSS_PATH/hm_cfg_files
export RAD_H3D_PATH=$OPENRADIOSS_PATH/extlib/h3d/lib/linux64
export OMP_STACKSIZE=400m
export LD_LIBRARY_PATH=$OPENRADIOSS_PATH/extlib/hm_reader/linux64/:$LD_LIBRARY_PATH
cd "$1"
shift
$OPENRADIOSS_PATH/exec/starter_linux64_gf -i "$1" -np 1 > starter.log 2>&1
$OPENRADIOSS_PATH/exec/engine_linux64_gf -nt 1 -i "$2" > "$3" 2>&1
echo "engine exit: $?"
