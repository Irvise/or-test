# damage — MFront's native damage mechanism through the interface

Exercises the **native MFront damage machinery** (the
StandardElastoViscoPlasticity brick's `IsotropicDamage` stress
potential) end to end: law -> interface -> engine element deletion.

## The law (`../../behaviours/IsotropicDamageHookeOR.mfront`)

- Isotropic Hooke with the scalar damage variable `d`: the stress is
  the degraded `(1-d) C:(eto+deto)`; the brick's `d` state variable
  **carries the `Damage` glossary natively** — the OpenRadioss
  interface's failure wiring finds it by name and deletes the element
  when d reaches 1 (no extra keyword).
- The damage is driven internally by the von Mises equivalent strain:
  0 below `e0=0.004`, linear to 1 at `ef=0.01`.
- `@OpenRadiossVolumetricCorrection behaviour`: REQUIRED here — the
  default native-style density-pressure replacement would override the
  damaged compressibility with an undamaged bulk modulus (measured:
  the lateral Poisson response drifted to nu_eff ~ 0.5 and the softening
  deviated 60% at high damage before this keyword). **Any damage law
  needs this policy** - documented in the TFEL interface docs
  (docs/web/OpenRadioss.md, the volumetric correction section).
- The engine build and the MTest build are separate files (the
  `@Interface OpenRadioss` declaration + `--interface=generic` collide
  on the generated BehaviourData constructor — the CowperGeneric
  pattern).

## Gates

1. **MTest** (`damage_check.py`): the generic-interface run
   (EXX 0 -> 1.2% in 1 ms) vs the analytic softened response
   `sigma = (1-d) E eps` over the whole history — **worst 3.9e-6**.
2. **Engine** (`engine_check.py`): the single-brick deck pulled in Z
   (12% → wait, 1.2% strain at Tstop 1e-3):
   - the softening matches the same analytic curve frame by frame
     (**1.7e-3** worst; the frame adjacent to the deletion is excluded —
     the element deletes DURING that cycle, so the nodal position and
     the stress come from different phases of the step);
   - the element **deletes mid-run** (the engine prints the deletion
     message, the run terminates early at 962 cycles, and the last
     frames carry the zeroed tensor).

## Engine-side mechanics (documented here)

- the anim frames of the deleted element carry a ZEROED tensor (the
  element stays in the anim — same as erosion);
- `parse` skips frames without a TENSORS section;
- the anim node positions give the strain for the analytic curve.

Usage: `./run.sh`
