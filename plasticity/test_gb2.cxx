#include <iostream>
#include <cmath>
#include <cstring>
#include "MFront/GenericBehaviour/BehaviourData.hxx"
#include "MFront/GenericBehaviour/CowperSymondsPlasticity-OpenRadioss.hxx"

extern "C" int CowperSymondsPlasticity_Tridimensional(mfront_gb_BehaviourData* const);

int main(){
  static char error_msg[512];
  double K[3] = {100.0, 0.0, 0.0};
  double rdt = 1.0;
  mfront_gb_BehaviourData d;
  d.error_message = error_msg;
  d.K = K;
  d.rdt = &rdt;
  double speed = 0.0;
  d.speed_of_sound = &speed;
  // exact failing state
  constexpr unsigned GSIZE = 6u;
  constexpr unsigned ESTATEV = 7u;
  double e0[GSIZE] = {0,0,0,0,0,0};
  double e1[GSIZE] = {1.46442e-3, 0, 0, 9.27595e-5, 1.51131e-17, 0};
  double sig0[6] = {0,0,0,0,0,0};
  double sig1[6];
  double isv0[ESTATEV] = {0,0,0,0,0,0,0};
  double isv1[ESTATEV];
  double T = 293.15;
  double dt = 1e-6;
  double mps[1] = {0.0};  // no material properties
  d.dt = dt;
  d.s0.gradients = e0;
  d.s0.thermodynamic_forces = sig0;
  double rho_val = 7.8e-9; d.s0.mass_density = &rho_val;
  d.s0.material_properties = mps;
  d.s0.internal_state_variables = isv0;
  d.s0.stored_energy = nullptr;
  d.s0.dissipated_energy = nullptr;
  d.s0.external_state_variables = &T;
  d.s1.gradients = e1;
  d.s1.thermodynamic_forces = sig1;
  d.s1.mass_density = &rho_val;
  d.s1.material_properties = mps;
  d.s1.internal_state_variables = isv1;
  d.s1.stored_energy = nullptr;
  d.s1.dissipated_energy = nullptr;
  d.s1.external_state_variables = &T;
  auto r = CowperSymondsPlasticity_Tridimensional(&d);
  std::cout << "r = " << r << " rdt = " << rdt << std::endl;
  std::cout << "sig1: ";
  for (unsigned i = 0; i != 6; ++i) std::cout << sig1[i] << " ";
  std::cout << std::endl;
  std::cout << "isv1: ";
  for (unsigned i = 0; i != ESTATEV; ++i) std::cout << isv1[i] << " ";
  std::cout << std::endl;
  if (error_msg[0]) std::cout << "error: " << error_msg << std::endl;
  return r;
}
