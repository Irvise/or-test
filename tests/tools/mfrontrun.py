#!/usr/bin/env python3
"""mfrontrun.py — shared analysis tool for the OpenRadioss/MFront test suite.

One stable place for every metric extraction and comparison used across
the test cases. All shell scripts call this instead of carrying their own
inline parsers.

Usage:
  mfrontrun.py metrics <root>_0001.out [<root>A010 [...]]     one-line metrics
  mfrontrun.py pair <mfront_out> <native_out> [<mfAnim> <natAnim>]
                                                              mfront vs native
  mfrontrun.py runs <dir>                                     all runs in a dir
  mfrontrun.py boundary <full.out> <cycle>                    trajectory continuity

Metrics definition (stable contract, used by the golden baseline):
  cycles  TOTAL NUMBER OF CYCLES of the run
  energy  I-ENERGY of the last cycle-table row
  stress  9-component element stress tensor of the last animation frame
          (requires anim_to_vtk; omitted if no animation file is given)

Conventions:
  - the cycle-table row is identified by NODE|SOLID in the row and >= 12
    fields (energy is field 7 of that row)
  - stress differences are normalised by the max |stress| component so
    zero-vs-noise components do not produce spurious percentages
  - exit code 0 = metrics extracted / comparison passed; 1 = failure

Environment:
  ANIM_TO_VTK   path to anim_to_vtk (default: OpenRadioss Tools/exec)
"""
import glob
import os
import re
import subprocess
import sys

try:
    from suite_env import anim_to_vtk as _resolve_anim_to_vtk

    ANIM_TO_VTK = os.environ.get("ANIM_TO_VTK") or str(_resolve_anim_to_vtk())
except (ImportError, RuntimeError):
    # The shell runners export ANIM_TO_VTK; keep a clear failure when the
    # tool is invoked directly without the environment.
    ANIM_TO_VTK = os.environ["ANIM_TO_VTK"]

# tolerances used by 'pair'
TOL_ENERGY = 5.0     # percent, energy diff treated as agreement
TOL_STRESS = 5.0     # percent, worst stress component


# --------------------------------------------------------------------------
# extraction
# --------------------------------------------------------------------------
def read_text(path):
    with open(path, errors="ignore") as f:
        return f.read()


def cycles(out_path):
    m = re.search(r"TOTAL NUMBER OF CYCLES\s+:\s+(\d+)", read_text(out_path))
    return int(m.group(1)) if m else None


def energy(out_path):
    """I-ENERGY of the last cycle-table row (field 7)."""
    row = None
    for line in read_text(out_path).splitlines():
        if re.match(r"^\s+\d+\s", line) and ("NODE" in line or "SOLID" in line):
            if len(line.split()) >= 12:
                row = line
    if row is None:
        return None
    return float(row.split()[6])


def trajectory(out_path):
    """[(cycle, I-ENERGY), ...] of the cycle-table rows."""
    out = []
    for line in read_text(out_path).splitlines():
        if re.match(r"^\s+\d+\s", line) and ("NODE" in line or "SOLID" in line):
            f = line.split()
            if len(f) >= 12:
                try:
                    out.append((int(f[0]), float(f[6])))
                except ValueError:
                    continue
    return out


def anim_to_vtk(anim_path):
    """Convert a Radioss animation file to vtk text via anim_to_vtk."""
    r = subprocess.run([ANIM_TO_VTK, anim_path], capture_output=True,
                       timeout=120)
    return r.stdout.decode("utf-8", errors="replace")


def stress_from_vtk(vtk_text):
    """9-component element stress of the first cell, or None."""
    i = vtk_text.find("TENSORS 3DELEM_Stress")
    if i < 0:
        return None
    rows = vtk_text[i:].split("\n")[1:4]
    vals = []
    for r in rows:
        vals += [float(x) for x in r.split()]
    return vals if len(vals) == 9 else None


def stress_from_anim(anim_path):
    return stress_from_vtk(anim_to_vtk(anim_path))


def parse_vtk(vtk_text):
    """Parse POINTS / CELLS / TENSORS 3DELEM_Stress from anim_to_vtk
    text. Returns (points, cells, stress_values) with 0-based node
    indices; handles 4-node (tet) and 8-node (brick) cells."""
    lines = vtk_text.splitlines()
    i = next(k for k, l in enumerate(lines) if l.startswith("POINTS"))
    npts = int(lines[i].split()[1])
    vals = []
    k = i + 1
    while len(vals) < 3 * npts:
        vals += [float(x) for x in lines[k].split()]
        k += 1
    pts = [(vals[j], vals[j + 1], vals[j + 2])
           for j in range(0, 3 * npts, 3)]
    i = next(k for k, l in enumerate(lines) if l.startswith("CELLS"))
    ncells = int(lines[i].split()[1])
    cells = []
    k = i + 1
    while len(cells) < ncells:
        t = lines[k].split()
        nv = int(t[0])
        if nv in (4, 8):
            cells.append([int(x) for x in t[1:1 + nv]])
        k += 1
    i = next(k for k, l in enumerate(lines) if "3DELEM_Stress" in l)
    sv = []
    k = i + 1
    while len(sv) < 9 * ncells:
        sv += [float(x) for x in lines[k].split()]
        k += 1
    return pts, cells, sv


def gauge_sigma_xx(anim_path, gauge):
    """Gauge-section averaged sigma_xx: mean over cells whose centroid
    x lies inside the (xlo, xhi) window. Returns (mean, n_cells)."""
    pts, cells, sv = parse_vtk(anim_to_vtk(anim_path))
    sel = []
    for c, cell in enumerate(cells):
        cx = sum(pts[n][0] for n in cell) / len(cell)
        if gauge[0] < cx < gauge[1]:
            sel.append(sv[9 * c])
    if not sel:
        raise RuntimeError(f"gauge window {gauge} matched no cells")
    return sum(sel) / len(sel), len(sel)


def last_anim(directory, root):
    files = sorted(glob.glob(os.path.join(directory, root + "A[0-9][0-9][0-9]")))
    return files[-1] if files else None


def metrics(out_path, anim_dir=None, root=None):
    """Full metric dict for one run."""
    m = {"cycles": cycles(out_path), "energy": energy(out_path)}
    stress = None
    if anim_dir and root:
        a = last_anim(anim_dir, root)
        if a:
            stress = stress_from_anim(a)
    m["stress"] = stress
    return m


def fmt_metrics(m):
    s = f"cycles={m['cycles']} energy={m['energy']}"
    if m["stress"] is not None:
        s += " stress=" + ",".join(f"{v:g}" for v in m["stress"])
    return s


# --------------------------------------------------------------------------
# comparison
# --------------------------------------------------------------------------
def stress_diff(s1, s2):
    """Worst component difference normalised by max |stress| (percent)."""
    if not s1 or not s2 or len(s1) != len(s2):
        return None
    mxab = max(max(abs(a), abs(b)) for a, b in zip(s1, s2))
    if mxab == 0:
        return 0.0
    return max(abs(a - b) for a, b in zip(s1, s2)) / mxab * 100.0


def energy_diff(e1, e2):
    if e1 is None or e2 is None or abs(e2) == 0:
        return None
    return abs(e1 - e2) / abs(e2) * 100.0


def pair(mout, nout, manim=None, nanim=None, nroot="native"):
    """mfront-vs-native comparison dict."""
    mm, nm = metrics(mout), metrics(nout)
    if manim and nanim:
        mm["stress"] = stress_from_anim(manim)
        nm["stress"] = stress_from_anim(nanim)
    d = {
        "cycles_m": mm["cycles"], "cycles_n": nm["cycles"],
        "energy_m": mm["energy"], "energy_n": nm["energy"],
        "energy_diff": energy_diff(mm["energy"], nm["energy"]),
        "stress_diff": stress_diff(mm["stress"], nm["stress"]),
    }
    return d


def fmt_pair(case, d):
    ed = f"{d['energy_diff']:.3f}%" if d["energy_diff"] is not None else "n/a"
    sd = f"{d['stress_diff']:.3f}%" if d["stress_diff"] is not None else "n/a"
    flag = ""
    if (d["energy_diff"] or 0) > TOL_ENERGY or (d["stress_diff"] or 0) > TOL_STRESS:
        flag = "  <-- CHECK"
    return (f"{case}: cycles {d['cycles_m']} vs {d['cycles_n']} | "
            f"E {d['energy_m']:.5g} vs {d['energy_n']:.5g} ({ed}) | "
            f"stress max {sd}{flag}")


# --------------------------------------------------------------------------
# commands
# --------------------------------------------------------------------------
def parse_tol(args):
    """Extract an optional '--tol E[,S]' / ['--tol', 'E', 'S'] argument.

    Returns (tol, remaining_args). `tol` is None when absent, a float
    for single-value commands (frames) and a (energy, stress) tuple for
    pair. Without --tol the commands stay informational (exit 0).
    """
    tol, rest, pending = None, [], 0
    for a in args:
        if pending:
            pending -= 1
            try:
                for x in a.split(","):
                    tol = tol + (float(x),) if tol is not None else (float(x),)
                continue
            except ValueError:
                rest.append(a)
                continue
        if a == "--tol":
            tol = ()
            pending = 2
            continue
        if a.startswith("--tol="):
            vals = tuple(float(x) for x in a[6:].split(",") if x.strip())
            tol = vals if vals else None
            continue
        rest.append(a)
    if isinstance(tol, tuple):
        tol = tol[0] if len(tol) == 1 else tol
    return tol, rest


def cmd_metrics(args):
    if len(args) < 1:
        print("usage: metrics <root>_0001.out [<animA###> ...]"); return 1
    m = metrics(args[0])
    m["stress"] = stress_from_anim(args[1]) if len(args) > 1 else None
    print(fmt_metrics(m))
    return 0 if m["cycles"] is not None else 1


def cmd_pair(args):
    """usage: pair <mfront_out> <native_out> [<mfAnimDir> <mfRoot> <natAnimDir> <natRoot>] [--tol E,S]

    With --tol E,S the comparison is a gate: exit 1 when either diff
    exceeds its tolerance (percent) or the cycle counts differ.
    --tol E,S,C allows a relative cycle-count tolerance of C percent
    (explicit dynamics accumulate a few-cycle drift at high rates).
    Without --tol the output is informational (exit 0).
    """
    tol, args = parse_tol(args)
    if len(args) < 2:
        print("usage: pair <mfront_out> <native_out> [<mfAnimDir> <mfRoot> <natAnimDir> <natRoot>] [--tol E,S]")
        return 1
    manim = last_anim(args[2], args[3]) if len(args) > 3 else None
    nanim = last_anim(args[4], args[5]) if len(args) > 5 else None
    case = os.path.basename(os.path.dirname(os.path.abspath(args[0])))
    d = pair(args[0], args[1], manim, nanim)
    print(fmt_pair(case, d))
    if tol is None:
        return 0
    tol_e, tol_s = tol[0], tol[1]
    tol_c = tol[2] if len(tol) > 2 else 0.0
    if tol_c > 0:
        cn = d["cycles_n"] or 0
        cyc_ok = (abs((d["cycles_m"] or 0) - cn)
                  <= max(1, cn * tol_c / 100.0))
    else:
        cyc_ok = d["cycles_m"] == d["cycles_n"]
    bad = (not cyc_ok
           or (d["energy_diff"] or 0) > tol_e
           or (d["stress_diff"] or 0) > tol_s)
    if bad:
        print(f"PAIR CHECK FAILED (tol energy {tol_e}% stress {tol_s}% "
              f"cycles {tol_c}%)")
        return 1
    print(f"PAIR CHECK PASSED (tol energy {tol_e}% stress {tol_s}% "
          f"cycles {tol_c}%)")
    return 0


def cmd_runs(args):
    """Print a metrics table for every *_0001.out under a directory tree."""
    root_dir = args[0] if args else "."
    print(f"{'run':<46} {'cycles':>7} {'I-ENERGY':>13}")
    for out in sorted(glob.glob(os.path.join(root_dir, "**", "*_0001.out"),
                                recursive=True)):
        run = os.path.relpath(out, root_dir)
        c, e = cycles(out), energy(out)
        cs = f"{c}" if c is not None else "?"
        es = f"{e:.5g}" if e is not None else "?"
        print(f"{run:<46} {cs:>7} {es:>13}")
    return 0


def cmd_frames(args):
    """Per-frame stress comparison between two animation file series.

    usage: frames <mfAnimDir> <mfRoot> <natAnimDir> <natRoot> [--tol T]
    Pairs files by frame number, converts each with anim_to_vtk and
    reports the worst component difference (max-|stress| normalised)
    per frame and overall. With --tol the comparison is a gate: exit 1
    when the worst diff exceeds T percent (or when NO frame could be
    compared); without it the output is informational (exit 0).
    """
    tol, args = parse_tol(args)
    if len(args) < 4:
        print("usage: frames <mfAnimDir> <mfRoot> <natAnimDir> <natRoot> [--tol T]")
        return 1
    mf = sorted(glob.glob(os.path.join(args[0], args[1] + "A[0-9][0-9][0-9]")))
    worst, nf = 0.0, 0
    for a in mf:
        n = re.search(r"A(\d+)$", a).group(1)
        na = os.path.join(args[2], args[3] + "A" + n)
        if not os.path.exists(na):
            continue
        s1 = stress_from_anim(a)
        s2 = stress_from_anim(na)
        if s1 is None or s2 is None:
            continue
        d = stress_diff(s1, s2)
        if d is not None:
            nf += 1
            worst = max(worst, d)
    print(f"per-frame stress: max rel diff {worst:.3f}% over {nf} frames")
    if tol is None:
        return 0
    if nf == 0:
        print("FRAMES CHECK FAILED (no comparable frames)")
        return 1
    if worst > tol:
        print(f"FRAMES CHECK FAILED (worst {worst:.3f}% > tol {tol}%)")
        return 1
    print(f"FRAMES CHECK PASSED (worst {worst:.3f}% <= tol {tol}%)")
    return 0


def cmd_boundary(args):
    """Trajectory continuity across a restart boundary.

    usage: boundary <full.out> <p1.out> <p2.out>
    The resumed run (p2) reprints its table from cycle 0; its TOTAL cycle
    count is cumulative. This checks: p2 total cycles == full total cycles.
    """
    if len(args) < 3:
        print("usage: boundary <full.out> <p1.out> <p2.out>"); return 1
    cf, c1, c2 = cycles(args[0]), cycles(args[1]), cycles(args[2])
    ok = cf == c2 and c1 <= c2
    print(f"full={cf} p1={c1} p2={c2} -> {'PASS' if ok else 'FAIL'}")
    return 0 if ok else 1


def cmd_gauge(args):
    """Gauge-section averaged sigma_xx of one animation frame.

    usage: gauge <anim> <xlo> <xhi>
    Prints 'gauge_sigma_xx=<mean> (<n> cells)'; exit 1 on empty match.
    """
    if len(args) < 3:
        print("usage: gauge <anim> <xlo> <xhi>"); return 1
    try:
        s, n = gauge_sigma_xx(args[0], (float(args[1]), float(args[2])))
    except (RuntimeError, StopIteration) as e:
        print(f"gauge FAILED: {e}")
        return 1
    print(f"gauge_sigma_xx={s:.4g} ({n} cells)")
    return 0


def cmd_vtk(args):
    """Convert Radioss animation series to VTK files, in place.

    usage: vtk <dir> [<root> ...]

    Every animation file <root>A### under <dir> (all roots found when
    no root list is given) is converted to <root>A###.vtk NEXT TO it,
    ready to open as a file series in ParaView (legacy VTK reader).
    Existing .vtk files are overwritten; .vtk is gitignored suite-wide.
    Exit 1 when no animation file could be converted.
    """
    if len(args) < 1:
        print("usage: vtk <dir> [<root> ...]")
        return 1
    directory = args[0]
    if not os.path.isdir(directory):
        print(f"vtk: no such directory: {directory}")
        return 1
    if len(args) > 1:
        roots = args[1:]
        anims = []
        for root in roots:
            anims += sorted(glob.glob(
                os.path.join(directory, root + "A[0-9][0-9][0-9]")))
    else:
        anims = sorted(glob.glob(
            os.path.join(directory, "*A[0-9][0-9][0-9]")))
    done = 0
    for a in anims:
        out = subprocess.run([ANIM_TO_VTK, a], capture_output=True,
                             timeout=300)
        if out.returncode != 0 or not out.stdout:
            print(f"vtk: FAILED {a}")
            continue
        with open(a + ".vtk", "wb") as fh:
            fh.write(out.stdout)
        done += 1
    print(f"vtk: converted {done} animation file(s) in {directory}")
    return 0 if done else 1


COMMANDS = {
    "metrics": cmd_metrics,
    "pair": cmd_pair,
    "runs": cmd_runs,
    "frames": cmd_frames,
    "boundary": cmd_boundary,
    "gauge": cmd_gauge,
    "vtk": cmd_vtk,
}


def main():
    if len(sys.argv) < 2 or sys.argv[1] not in COMMANDS:
        print(__doc__)
        print("commands: " + ", ".join(COMMANDS))
        return 1
    return COMMANDS[sys.argv[1]](sys.argv[2:])


if __name__ == "__main__":
    sys.exit(main())
