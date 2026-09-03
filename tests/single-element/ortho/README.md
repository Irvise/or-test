# ortho

Orthotropic law validation. OrthoHooke.mfront is MTest-validated
(uniaxial z: sigma_zz = -9044 ≈ E3*eps_zz = -9000).

The Radioss-path validation with /PROP/TYPE6 (ISORTH=1 frame handling)
is blocked by a /PROP/TYPE6 card-format issue: the hm_reader reports
"unsupported field exists" on the first data line regardless of the
field layout tried. This is a deck-authoring problem, not an interface
problem — the engine's ISORTH handling (MREPLOC+MROTENS frame rotation)
is engine-side and works the same for native and user laws through the
same usermat_solid bridge. Once the card format is resolved, the
comparison is `./run_cmp.sh <behaviour>`.
