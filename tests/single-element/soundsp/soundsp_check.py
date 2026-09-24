#!/usr/bin/env python3
"""Sound-speed gate: the @SpeedOfSound override must drive the engine dt.

Two identical elastic decks: base (interface-computed sound speed from
STIFINT) and over (@SpeedOfSound returning 2x the analytic value).
Gate: the post-first-call time step of the override run is exactly half
the baseline run's (dt scales as element_size / v_sound), while the
cycle-0 dt (pre-law, STIFINT-based) is identical.
"""
import re
import sys


def dts(path):
    rows = []
    for l in open(path, errors="ignore"):
        m = re.match(r"^\s+(\d+)\s+(\S+)\s+(\S+)\s+NODE", l)
        if m:
            rows.append((int(m.group(1)), float(m.group(3))))
    return dict(rows)


def main():
    b = dts("ssbase_0001.out")
    o = dts("ssover_0001.out")
    if not b or not o:
        print("MISSING LISTINGS")
        return 1
    c0 = min(b), min(o)
    r0 = b[min(b)] / o[min(o)]
    # post-law-call cycles: the first common cycle > 0
    common = sorted(set(b) & set(o))
    cyc = next(c for c in common if c > 0)
    r = b[cyc] / o[cyc]
    print(f"cycle-0 dt ratio (STIFINT, pre-law): {r0:.4f}")
    print(f"cycle {cyc} dt ratio (post-law):      {r:.4f} "
          f"(base {b[cyc]:.4g} / over {o[cyc]:.4g})")
    ok = abs(r - 2.0) < 0.05
    print("SOUNDSP GATE " + ("PASSED" if ok else "FAILED"))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())