#!/usr/bin/env python3
"""Path resolution shared by the Python gates.

The shell runners export ANIM_TO_VTK/OPENRADIOSS_PATH/etc.  This module
keeps standalone Python gates on the same probing rules as
tests/lib/env.sh, so no gate needs a hardcoded home-directory default.

Usage:
    from suite_env import anim_to_vtk, suite_root, openradioss_path
"""
from pathlib import Path
from typing import Optional
import os


def suite_root() -> Path:
    """Return the repository root (the directory containing tests/)."""
    override = os.environ.get("OR_TEST_ROOT") or os.environ.get("SUITE_ROOT")
    if override:
        return Path(override).resolve()
    here = Path(__file__).resolve()
    for parent in here.parents:
        if (parent / "tests" / "lib" / "env.sh").exists():
            return parent
    return here.parents[2]


def openradioss_path() -> Optional[Path]:
    """Return the OpenRadioss/OpenCourant solver tree, if one is found."""
    override = os.environ.get("OPENRADIOSS_PATH")
    if override:
        return Path(override).resolve()
    root = suite_root()
    for name in ("OpenCourant/OpenCourant", "OpenRadioss", "OpenCourant", "opencourant"):
        candidate = root.parent / name
        if (candidate / "exec" / "starter_linux64_gf").exists():
            return candidate
    return None


def tools_path() -> Optional[Path]:
    """Return the Tools checkout holding userlib_sdk/ and exec/."""
    override = os.environ.get("RAD_TOOLS_PATH")
    if override:
        return Path(override).resolve()
    root = suite_root()
    solver = openradioss_path()
    candidates = []
    if solver is not None:
        candidates += [solver / "Tools", solver.parent / "Tools"]
    candidates.append(root.parent / "Tools")
    for candidate in candidates:
        if (candidate / "userlib_sdk").exists():
            return candidate
    return None


def anim_to_vtk() -> Path:
    """Return the anim_to_vtk executable, or raise with a clear message."""
    override = os.environ.get("ANIM_TO_VTK")
    if override:
        return Path(override)
    tools = tools_path()
    if tools is not None:
        candidate = tools / "exec" / "anim_to_vtk_linux64_gf"
        if candidate.exists():
            return candidate
    solver = openradioss_path()
    if solver is not None:
        for candidate in (
            solver / "Tools" / "exec" / "anim_to_vtk_linux64_gf",
            solver / "exec" / "anim_to_vtk_linux64_gf",
        ):
            if candidate.exists():
                return candidate
    raise RuntimeError(
        "anim_to_vtk not found; set ANIM_TO_VTK or point OPENRADIOSS_PATH "
        "at an OpenRadioss/OpenCourant build"
    )


def python_module_available(name: str) -> bool:
    """Return True if a Python module can be imported."""
    import importlib.util

    return importlib.util.find_spec(name) is not None
