#include <cstdlib>
#include <cstdio>
#include <cmath>
#include "MFront/GenericBehaviour/BehaviourData.hxx"
#include "MFront/GenericBehaviour/CowperSymondsPlasticity-OpenRadioss.hxx"

#ifdef __cplusplus
extern "C" {
#endif

void openradioss_luser01_interface(
    double* const sig_ets, double* const speed_of_sound,
    double* const statev_ets, double* const eps_bts,
    double* const eps_ets, const double* const sig_bts,
    const double* const statev_bts, const double* const mps,
    const double rho, const double T, const double dt) {
  static char error_msg[512];
  constexpr unsigned GSIZE = 6u;
  constexpr unsigned ESTATEV = 7u;
  double K[3] = {100.0, 0.0, 0.0};
  double rdt;
  mfront_gb_BehaviourData d;
  d.error_message = error_msg;
  d.K = K;
  d.rdt = &rdt;
  d.speed_of_sound = speed_of_sound;
  double e0[GSIZE], e1[GSIZE], sig0[6];
  double isv0[ESTATEV];
  for (unsigned i = 0; i != GSIZE; ++i) {
    e0[i] = eps_bts[i];
    e1[i] = eps_ets[i];
  }
  for (unsigned i = 0; i != 6; ++i) {
    sig0[i] = sig_bts[i];
  }
  for (unsigned i = 0; i != ESTATEV; ++i) {
    isv0[i] = statev_bts[i];
  }
  d.s0.gradients = e0;
  d.s0.thermodynamic_forces = sig0;
  d.s0.mass_density = &rho;
  d.s0.material_properties = mps;
  d.s0.internal_state_variables = isv0;
  d.s0.stored_energy = nullptr;
  d.s0.dissipated_energy = nullptr;
  d.s0.external_state_variables = &T;
  d.s1.gradients = e1;
  d.s1.thermodynamic_forces = sig_ets;
  d.s1.mass_density = &rho;
  d.s1.material_properties = mps;
  d.s1.internal_state_variables = statev_ets;
  d.s1.stored_energy = nullptr;
  d.s1.dissipated_energy = nullptr;
  d.s1.external_state_variables = &T;
  d.dt = dt;
#ifdef MFRONT_OR_DEBUG
  auto dump = [&](const char* tag, int rc) {
    fprintf(stderr, "MFRONTDBG %s r=%i rdt=%g dt=%g\n", tag,
           rc, rdt, d.dt);
    for (unsigned i = 0; i != GSIZE; ++i)
      fprintf(stderr, "  e0[%u]=%g e1[%u]=%g\n", i,
             d.s0.gradients[i], i, d.s1.gradients[i]);
    for (unsigned i = 0; i != 6; ++i)
      fprintf(stderr, "  s0[%u]=%g s1[%u]=%g\n", i,
             d.s0.thermodynamic_forces[i], i,
             d.s1.thermodynamic_forces[i]);
    for (unsigned i = 0; i != ESTATEV; ++i)
      fprintf(stderr, "  isv0[%u]=%g isv1[%u]=%g\n", i,
             d.s0.internal_state_variables[i], i,
             d.s1.internal_state_variables[i]);
  };
#else
  auto dump = [](const char*, int) {};
#endif
  rdt = 1.0;
  auto r = CowperSymondsPlasticity_Tridimensional(&d);
  dump("full_step", int(r));
  unsigned nsub = 1u;
  for (unsigned attempt = 0; (r <= 0) && (attempt != 7u);
       ++attempt) {
    nsub = (attempt == 0u)
        ? ((r == 0) ? unsigned(std::ceil(1.0 / rdt)) : 2u)
        : 2u * nsub;
    if (nsub < 2u) nsub = 2u;
    if (nsub > 100u) nsub = 100u;
    for (unsigned i = 0; i != GSIZE; ++i) {
      e0[i] = eps_bts[i];
    }
    for (unsigned i = 0; i != 6; ++i) {
      sig0[i] = sig_bts[i];
    }
    for (unsigned i = 0; i != ESTATEV; ++i) {
      isv0[i] = statev_bts[i];
    }
    for (unsigned i = 1; i <= nsub; ++i) {
      const double a = double(i) / double(nsub);
      for (unsigned k = 0; k != GSIZE; ++k) {
        e1[k] = eps_bts[k] + a * (eps_ets[k] - eps_bts[k]);
      }
      d.dt = dt / double(nsub);
      rdt = 1.0;
      r = CowperSymondsPlasticity_Tridimensional(&d);
      dump("sub_step", int(r));
      if (r <= 0) break;
      for (unsigned k = 0; k != GSIZE; ++k) e0[k] = e1[k];
      for (unsigned k = 0; k != 6; ++k) sig0[k] = sig_ets[k];
      for (unsigned k = 0; k != ESTATEV; ++k)
        isv0[k] = statev_ets[k];
    }
  }
  if (r < 0) {
    fprintf(stderr, "MFront/OpenRadioss: integration failed\n");
    if (error_msg[0] != '\0') {
      fprintf(stderr, "MFront/OpenRadioss: %s\n", error_msg);
    }
    fprintf(stderr, "MFront/OpenRadioss: dt=%g rdt=%g\n", dt,
           *(d.rdt));
    for (unsigned i = 0; i != GSIZE; ++i) {
      fprintf(stderr, "  e0[%u]=%g e1[%u]=%g s0[%u]=%g\n", i,
             d.s0.gradients[i], i, d.s1.gradients[i], i,
             d.s0.thermodynamic_forces[i]);
    }
    std::abort();
  }
  for (unsigned i = 0; i != GSIZE; ++i) {
    eps_ets[i] = e1[i];
  }
} /* end of openradioss_luser01_interface */

#ifdef __cplusplus
} /* end of extern "C" */
#endif
