#!/usr/bin/env python3
"""Parse MFRONTDBG blocks from an engine log into a per-cycle timeline.

The engine must have run a user library whose wrapper was compiled with
-DMFRONT_OR_DEBUG (see capture.sh): every law call then dumps
gradients/stresses/internal state at %.17g precision to stderr.

Calls are grouped into ENGINE CYCLES:
- a full_step call whose isv0 equals the current state starts a cycle;
  if it succeeded (r>0) it IS the cycle;
- otherwise the cycle was completed through the wrapper's sub-stepping:
  the accepted sub_step calls chain from the cycle-start state (a failed
  sub-step resets the attempt, so the scan restarts from the cycle
  start); the cycle record carries the parent's full F0->F1 segment and
  the LAST accepted sub-step's stress (the cycle-end state).

Output JSON: one record per cycle,
  {t, dt, F0, F1, S1, sub}
with F in the dump order [FXX FYY FZZ FXY FYX FXZ FZX FYZ FZY] (already
the replay convention) and sub=1 when the cycle was completed through
sub-stepping (its MTest replay integrates the whole segment in one
Newton — a different sub-path through stiff transitions, so compare.py
skips those rows).

Usage: parse_debug.py <engine.log> <out.json>
"""
import json
import sys


def parse(path):
    calls = []
    cur = None
    for line in open(path, errors="ignore"):
        if "MFRONTDBG" in line:
            cur = {"tag": line.split()[1],
                   "r": int(line.split()[2].split("=")[1]),
                   "dt": float(line.split()[4].split("=")[1]),
                   "e0": [], "e1": [], "s0": [], "s1": [], "isv0": [],
                   "isv1": []}
            calls.append(cur)
            continue
        if cur is None:
            continue
        t = line.split()
        if len(t) == 2 and t[0].startswith("e0["):
            cur["e0"].append(float(t[0].split("=")[1]))
            cur["e1"].append(float(t[1].split("=")[1]))
        elif len(t) == 2 and t[0].startswith("s0["):
            cur["s0"].append(float(t[0].split("=")[1]))
            cur["s1"].append(float(t[1].split("=")[1]))
        elif len(t) == 2 and t[0].startswith("isv0["):
            cur["isv0"].append(float(t[0].split("=")[1]))
            cur["isv1"].append(float(t[1].split("=")[1]))
    return calls


def main():
    calls = parse(sys.argv[1])
    tl = []
    t = 0.0
    cur_isv = None
    nsub = 0
    for c in calls:
        if c["r"] <= 0:
            continue  # failed attempt: its end state is discarded
        if cur_isv is not None and c["isv0"] != cur_isv:
            continue  # a retry from a stale state
        # accepted full steps AND sub-step segments advance the state;
        # each dump's e0 is the true segment start (the wrapper chains
        # e0/sig0/isv0 between sub-steps), so the recorded segments
        # reproduce the engine trajectory exactly
        tl.append({"t": t, "dt": c["dt"],
                   "F0": c["e0"], "F1": c["e1"], "S1": c["s1"],
                   "sub": 1 if c["tag"] == "sub_step" else 0})
        cur_isv = c["isv1"]
        t += c["dt"]
        nsub += 1 if c["tag"] == "sub_step" else 0
    json.dump(tl, open(sys.argv[2], "w"))
    print(f"parsed {len(tl)} accepted segments ({nsub} sub-step, "
          f"t_end={t:.6g}) -> {sys.argv[2]}")


if __name__ == "__main__":
    main()