#!/usr/bin/env python3
"""Convert gmsh msh2 (order-2 tets) to a Radioss starter deck."""
import sys, math
from collections import defaultdict

msh, outdeck, matcard = sys.argv[1], sys.argv[2], sys.argv[3]  # matcard: full /MAT block
LG = 60.0

# ---------- parse msh2 ----------
nodes = {}          # id -> (x,y,z)
tets = []           # list of 10 node ids (gmsh order)
sec = None
nnodes = 0; nelem = 0; pend = []
for line in open(msh):
    s = line.strip()
    if s.startswith('$'):
        sec = s[1:]; continue
    if sec == 'Nodes':
        p = s.split()
        if len(p) == 4 and p[0].isdigit():
            i = int(p[0]); nodes[i] = (float(p[1]), float(p[2]), float(p[3]))
    elif sec == 'Elements':
        p = s.split()
        if len(p) < 2 or not p[0].isdigit():
            continue
        if int(p[1]) == 11:   # tet10: id type ntags tags... n0..n9
            ntags = int(p[2]); nid_start = 3 + ntags
            conn = [int(x) for x in p[nid_start:nid_start+10]]
            if len(conn) == 10: tets.append(conn)

assert len(nodes) > 0 and len(tets) > 0, "mesh parse failed"

# ---------- auto-detect gmsh mid-edge ordering (from first element) ----------
def key(a, b): return (min(a, b), max(a, b))
conn = tets[0]
corners, mids = conn[:4], conn[4:]
cpos = [nodes[c] for c in corners]
mmap = {}   # mid node id -> (i, j) corner index pair, i<j
for m in mids:
    mp = nodes[m]
    # find the two corners equidistant (approx half-way)
    best = None
    for i in range(4):
        for j in range(i+1, 4):
            d = math.dist(cpos[i], mp) + math.dist(mp, cpos[j])
            if d < 1.0001 * math.dist(cpos[i], cpos[j]):
                if best is None or d < best[0]: best = (d, i, j)
    assert best, "mid node not matched"
    mmap[m] = (best[1], best[2])
# sanity: 6 distinct edges
assert len(set(mmap.values())) == 6

# Radioss /TETRA/10 order: 1-4 corners, 5=(1,2) 6=(2,3) 7=(3,1) 8=(1,4) 9=(2,4) 10=(3,4)
rad_pairs = [(0,1), (1,2), (2,0), (0,3), (1,3), (2,3)]
mid_of = {}
for m, pr in mmap.items(): mid_of[key(*pr)] = m

def rad_conn(conn):
    out = list(conn[:4])
    for (i, j) in rad_pairs:
        out.append(mid_of[key(i, j)])
    return out

# ---------- groups by coordinate ----------
left  = sorted([i for i, p in nodes.items() if abs(p[0]) < 1e-6])
right = sorted([i for i, p in nodes.items() if abs(p[0] - LG) < 1e-6])
assert left and right, "grip faces not found"

# TH node: left face node closest to (0, 0, 0)
thnode = min(left, key=lambda i: math.dist(nodes[i], (0, 0, 0)))

# ---------- write deck ----------
def i10(v): return str(v).rjust(10)
def f20(*vals): return "".join(f"{float(v):.10f}".rjust(20) for v in vals)

with open(outdeck, 'w') as f:
    f.write("""#RADIOSS STARTER
/BEGIN
dogbone_mfront
       110         0
                  Mg                  mm                   s
                  Mg                  mm                   s
""")
    f.write(matcard)
    f.write("""#---1----|----2----|----3----|----4----|----5----|----6----|----7----|----8----|----9----|---10----|
/PROP/SOLID/1
steel_prop
#   Isolid    Ismstr               Icpre               Inpts      Irot    Iframe                  dn
         0         1                   0                   0         0         0                   0
#                q_a                 q_b                   h
                   0                   0                   0
#             dt_min   istrain
                    0         1
#---1----|----2----|----3----|----4----|----5----|----6----|----7----|----8----|----9----|---10----|
/PART/1
dogbone
         1         1         0
#---1----|----2----|----3----|----4----|----5----|----6----|----7----|----8----|----9----|---10----|
/NODE
""")
    for i in sorted(nodes):
        x, y, z = nodes[i]
        f.write(i10(i) + f20(x) + f20(y) + f20(z) + "\n")
    f.write("#---1----|----2----|----3----|----4----|----5----|----6----|----7----|----8----|----9----|---10----|\n")
    eid = 1
    for conn in tets:
        c = rad_conn(conn)
        f.write(f"/TETRA10/{eid}\n")
        f.write("".join(i10(v) for v in c) + "\n")
        eid += 1
    f.write("#---1----|----2----|----3----|----4----|----5----|----6----|----7----|----8----|----9----|---10----|\n")
    # BCS: left face fully fixed
    f.write("/BCS/1\nfixed_grip\n   111 111         0         7\n")
    f.write("/GRNOD/NODE/7\nleft_face\n")
    for k, i in enumerate(left):
        f.write(i10(i) + ("\n" if (k+1) % 10 == 0 or k == len(left)-1 else ""))
    # IMPDISP: right face in X
    f.write("/FUNCT/1\ntension_ramp\n" + f20("0","0") + f20("0.001","2") + "\n")
    f.write("/IMPDISP/1\npull_x\n          1         X         0         0         8         0\n")
    f.write("                    1                   0                   0                   0\n")
    f.write("/GRNOD/NODE/8\nright_face\n")
    for k, i in enumerate(right):
        f.write(i10(i) + ("\n" if (k+1) % 10 == 0 or k == len(right)-1 else ""))
    # TH: reaction on a fixed node
    f.write("#---1----|----2----|----3----|----4----|----5----|----6----|----7----|----8----|----9----|---10----|\n")
    f.write("/TH/NODE/1\nreaction_left\n#     var1      var2\nDEF\n" + i10(thnode) + "\n")
    f.write("/END\n")

print(f"nodes={len(nodes)} tet10={len(tets)} left={len(left)} right={len(right)} thnode={thnode}")
