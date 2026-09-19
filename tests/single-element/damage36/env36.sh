export OPENRADIOSS_PATH=/home/fernando/Build/OpenRadioss
export RAD_CFG_PATH="$OPENRADIOSS_PATH/hm_cfg_files"
export RAD_H3D_PATH="$OPENRADIOSS_PATH/extlib/h3d/lib/linux64"
export RAD_USERLIB_SDK_PATH="$OPENRADIOSS_PATH/Tools/userlib_sdk/userlib_sdk"
export RAD_USERLIB_ARCH=linux64_gfortran
export LD_LIBRARY_PATH="$OPENRADIOSS_PATH/extlib/h3d/lib/linux64:$OPENRADIOSS_PATH/extlib/hm_reader/linux64/:${LD_LIBRARY_PATH:-}"
export OPENRADIOSS_PATH="${OPENRADIOSS_PATH:-/home/fernando/Build/OpenRadioss}"
