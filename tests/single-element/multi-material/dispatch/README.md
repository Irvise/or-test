# dispatch check

Decisive per-card material-number dispatch test: the SAME single
10 mm brick deck is run twice, differing ONLY in the /MAT/USER card
law number (USER07 = ElasticN7 elastic vs USER12 = CowperN12
plasticity). Both resolve from the same libraduser_linux64.so.

Result (final animation frame, node-averaged element stress):

- /MAT/USER07: sigma_xx = 845.8 MPa  (pure elastic response)
- /MAT/USER12: sigma_xx = 269.0 MPa  (von Mises flow caps the stress)

If dispatch were broken (both cards hitting the same generated
LUSER routine), the two runs would coincide.
