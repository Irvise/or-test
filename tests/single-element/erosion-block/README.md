# erosion-block

2x2x2 hexa block (10mm cube, gmsh-generated mesh via `block.geo` and
`gmsh -3 block.geo -o block_0000.rad -format rad`, then wrapped with
/MAT/USER01 + /PROP/SOLID + /BCS + /GRNOD + /IMPDISP + /FAIL/JOHNSON).

Demonstrates partial element erosion driven by the user law:
- JCRK exposes the equivalent plastic strain `p` -> USERBUF%DPLA
- native /FAIL/JOHNSON (D=0.1) consumes DPLA and deletes elements
- at -3mm confined compression, 3 of 8 elements erode mid-run
  (EROSION_STATUS 0 in the animation files), the run continues at 1001
  cycles with the surviving elements carrying load.

gmsh deck-assembly notes (per the official OpenRadioss gmsh tutorial):
- export with `gmsh -3 block.geo -o <deck> -format rad`
- the exporter wraps elements in /SHELL//BRICK sets named by the
  Physical tags (e.g. /BRICK/3000001, #SET_ELEMENT=block1) — the set
  id doubles as the PART id: define /PART/<setid> and strip the /SHELL
  sets if unused
- each /BRICK line carries the element id as its first field
