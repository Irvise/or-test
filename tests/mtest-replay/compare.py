"""Compare an MTest output table against a Radioss debug-dump timeline."""
import json
import sys

TL = json.load(open(sys.argv[1]))
TOL = float(sys.argv[3])
rows = []
for line in open(sys.argv[2]):
    if line.startswith('#') or not line.strip():
        continue
    rows.append([float(x) for x in line.split()])
# the MTest output table starts with the initial state row
n = min(len(rows) - 1, len(TL))
if n < len(TL):
    print(f'FAIL (rows {n} < timeline {len(TL)})')
    sys.exit(1)
# detect the stress column offset from the MTest output header:
# finite-strain tables are t, F(9), S(6) (off=10); small-strain tables
# are t, strain(6), S(6) (off=7). Header text is the only source of
# truth (the former 'F1' in TL[0] shortcut was dead code: parse_debug
# always writes F1).
off = 10
for line in open(sys.argv[2]):
    if 'deformation gradient' in line or 'strain (' in line:
        off = 7 if 'strain (' in line else 10
        break
errs = []
nfull = 0
for r in TL:
    if not r.get('sub'):
        nfull += 1
if nfull == 0:
    print('FAIL (timeline has no full_step records to compare)')
    sys.exit(1)
nskip = 0
for i in range(n):
    # engine sub-step segments are replay pieces, not cycle-end states:
    # MTest integrates the whole segment in one Newton, so only the
    # cycle-end (full_step) records are compared
    if TL[i].get('sub'):
        nskip += 1
        continue
    s_me = rows[i + 1][off:off + 6]
    s_rad = TL[i]['S1']
    e = max(abs(a - b) / max(1.0, abs(b)) for a, b in zip(s_me, s_rad))
    errs.append(e)
mx = max(errs)
med = sorted(errs)[len(errs) // 2]
print(f'PASS (max={mx:.2e} med={med:.2e} skipped={nskip})' if mx < TOL
      else f'FAIL (max={mx:.2e} >= {TOL})')
sys.exit(0 if mx < TOL else 1)
