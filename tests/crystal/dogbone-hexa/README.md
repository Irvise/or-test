# dogbone-hexa — structured-hexa single-crystal tension pair

Hexa-element counterpart of `../dogbone-fcc`: the same crystal law
(`MericCailletaudSingleCrystal.mfront`) and the same two orientations,
on a pure-Python structured hexa8 mesh (no Gmsh needed):

- geometry: straight square bar 8x8 mm section, 40 mm long, tension
  along global X, right end pulled 2 mm in 1 ms (~5% gauge strain);
  gauge section 8 < x < 32. (The dogbone fillet is dropped — it blocks
  structured hex meshing and adds nothing to the Schmid physics.)
- mesh: 6 x 6 x 30 = 1080 hexa8 bricks (1.33 mm cubes).

Variants:

- `ax001`: `/PROP/SOLID` (Ismstr=10), no skew — crystal [001] along
  the pull;
- `ax111`: `/PROP/TYPE6` + `/SKEW/FIX` rotating the crystal so that
  crystal [111] points along global X (frame: Y' = crystal [010],
  Z' = crystal [001]; X' = Y' x Z' = [100]).

## Physics gate (whole crystal family, 2026-09)

`run.sh` runs the pair for all three laws (per-law deck roots:
`${law}_${orient}_*.rad` — the anim files are named after the deck
root, so the pairs must not share roots):

- **FCC**: Schmid ratio 1.529 (ideal 1.5).
- **Huang** (same {111}<110> geometry, different flow rule):
  352.8 / 566.3 MPa -> **1.605** — within the +-15% band.
- **HCP** (basal+prismatic+pyramidal demonstrator, UNIFORM tau0):
  229.4 / 224.7 MPa -> **0.980**, gated analytically: with uniform
  CRSS the initial yield ratio is the Schmid ratio
  m_max([001])/m_max([111]) = 0.5117/0.6512 = **0.786** ([001] loads
  only the pyramidal <c+a> family; [111] all three; ideal c/a 1.633),
  and the uniform interaction hardening pulls the flow ratio up
  toward 1 with strain. Gate: [0.762, 1.02] — analytic lower bound,
  near-1 upper bound.

## Physics gate (FCC, original)

Schmid ratio sigma_gauge(ax111)/sigma_gauge(ax001) ~ 1.5
(FCC {111}<110>: m(001)=0.408, m(111)=0.272), accepted within +-15%.
Measured: **1.529** (6x6x30 mesh) — consistent with the tet10 dogbone
(1.540). A coarser 4x4x20 mesh (2 mm) gives 1.245 — mesh-converged
only from ~1.3 mm; keep the 6x6x30 setting.

`check.py` handles both 4-node (tet) and 8-node (brick) anim cells.

## Deck-writing notes (new gotchas learned here)

- `/BRICK/<part_id>` blocks: the number after /BRICK is the PART id
  (the block's elements belong to that part) — NOT an element count.
- Structured hexa connectivity: face 1 (n1..n4) counterclockwise seen
  from outside, face 2 (n5..n8) matching; the element must have
  positive volume.
- Keep the loading axis, grip groups and gauge window on the SAME
  axis (the first mesh draft had the length along Z with X loading —
  the runs were silently wrong until the gauge filter came up empty).
- Skew vectors in %.8E (20-char fields).

## Usage

    ./gen_decks.py && ./run.sh
