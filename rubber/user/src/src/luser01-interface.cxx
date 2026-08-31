#include "MFront/GenericBehaviour/BehaviourData.hxx"
#include "MFront/GenericBehaviour/Ogden-OpenRadioss.hxx"

#ifdef __cplusplus
extern "C" {
#endif /* __cplusplus */

void openradioss_luser01_interface(double* const sig_ets,
double *const speed_of_sound,
double *const statev_ets,
double *const eps_bts,
double *const eps_ets,
const double *const sig_bts,
const double *const statev_bts,
const double *const mps,
const double rho,
const double T,
const double dt)
{
static char error_msg[512];
double K[3] = {100.0, 0.0, 0.0};
double rdt;
mfront_gb_BehaviourData d;
d.error_message = error_msg;
d.K = K;
d.dt = dt;
d.rdt = &rdt;
d.speed_of_sound = speed_of_sound;

d.s0.gradients = eps_bts;
d.s0.thermodynamic_forces = sig_bts;
d.s0.mass_density = &rho;
d.s0.material_properties = mps;
d.s0.internal_state_variables = statev_bts;
d.s0.stored_energy = nullptr;
d.s0.dissipated_energy = nullptr;
d.s0.external_state_variables = &T;

d.s1.gradients = eps_ets;
d.s1.thermodynamic_forces = sig_ets;
d.s1.mass_density = &rho;
d.s1.material_properties = mps;
d.s1.internal_state_variables = statev_ets;
d.s1.stored_energy = nullptr;
d.s1.dissipated_energy = nullptr;
d.s1.external_state_variables = &T;
const auto r = Ogden_Tridimensional(&d);
} // end of openradioss_luser01_interface

#ifdef __cplusplus
} // end of extern "C"
#endif /* __cplusplus */
