/*!
* \file   CowperSymondsPlasticity-Generic.cxx
* \brief  This file implements the umat interface for the CowperSymondsPlasticity behaviour law
* \author irvise
* \date   2026
*/

#ifdef _WIN32
#ifndef NOMINMAX
#define NOMINMAX
#endif /* NOMINMAX */
#include <windows.h>
#ifdef small
#undef small
#endif /* small */
#endif /* _WIN32 */

#ifndef MFRONT_SHAREDOBJ
#define MFRONT_SHAREDOBJ TFEL_VISIBILITY_EXPORT
#endif /* MFRONT_SHAREDOBJ */

#ifndef MFRONT_EXPORT_SYMBOL
#define MFRONT_EXPORT_SYMBOL(TYPE, NAME, VALUE) \
  MFRONT_SHAREDOBJ extern TYPE NAME;            \
  MFRONT_SHAREDOBJ TYPE NAME = VALUE
#endif /* MFRONT_EXPORT_SYMBOL*/

#ifndef MFRONT_EXPORT_ARRAY_ARGUMENTS
#define MFRONT_EXPORT_ARRAY_ARGUMENTS(...) __VA_ARGS__
#endif /* MFRONT_EXPORT_ARRAY_ARGUMENTS */

#ifndef MFRONT_EXPORT_ARRAY_OF_SYMBOLS
#define MFRONT_EXPORT_ARRAY_OF_SYMBOLS(TYPE, NAME, SIZE, VALUE) \
  MFRONT_SHAREDOBJ extern TYPE NAME[SIZE];                      \
  MFRONT_SHAREDOBJ TYPE NAME[SIZE] = {VALUE}
#endif /* MFRONT_EXPORT_ARRAY_OF_SYMBOLS*/

#include<iostream>
#include<cstdlib>
#include"TFEL/Material/OutOfBoundsPolicy.hxx"
#include"TFEL/Math/t2tot2.hxx"
#include"TFEL/Math/t2tost2.hxx"
#include"TFEL/Material/CowperSymondsPlasticity.hxx"
#include"MFront/GenericBehaviour/GenericBehaviourTraits.hxx"
#include"MFront/GenericBehaviour/Integrate.hxx"
#include"MFront/GenericBehaviour/CowperSymondsPlasticity-Generic.hxx"

static tfel::material::OutOfBoundsPolicy&
CowperSymondsPlasticity_getOutOfBoundsPolicy(){
static auto policy = tfel::material::None;
return policy;
}

namespace mfront::gb{

template<>
struct GenericBehaviourTraits<tfel::material::CowperSymondsPlasticity<tfel::material::ModellingHypothesis::AXISYMMETRICALGENERALISEDPLANESTRAIN, real, false>>{
static constexpr auto hypothesis = tfel::material::ModellingHypothesis::AXISYMMETRICALGENERALISEDPLANESTRAIN;
static constexpr auto N = tfel::material::ModellingHypothesisToSpaceDimension<hypothesis>::value;
static constexpr auto StensorSize = tfel::material::ModellingHypothesisToStensorSize<hypothesis>::value;
static constexpr auto TensorSize = tfel::material::ModellingHypothesisToTensorSize<hypothesis>::value;
};

template<>
struct GenericBehaviourTraits<tfel::material::CowperSymondsPlasticity<tfel::material::ModellingHypothesis::AXISYMMETRICAL, real, false>>{
static constexpr auto hypothesis = tfel::material::ModellingHypothesis::AXISYMMETRICAL;
static constexpr auto N = tfel::material::ModellingHypothesisToSpaceDimension<hypothesis>::value;
static constexpr auto StensorSize = tfel::material::ModellingHypothesisToStensorSize<hypothesis>::value;
static constexpr auto TensorSize = tfel::material::ModellingHypothesisToTensorSize<hypothesis>::value;
};

template<>
struct GenericBehaviourTraits<tfel::material::CowperSymondsPlasticity<tfel::material::ModellingHypothesis::PLANESTRAIN, real, false>>{
static constexpr auto hypothesis = tfel::material::ModellingHypothesis::PLANESTRAIN;
static constexpr auto N = tfel::material::ModellingHypothesisToSpaceDimension<hypothesis>::value;
static constexpr auto StensorSize = tfel::material::ModellingHypothesisToStensorSize<hypothesis>::value;
static constexpr auto TensorSize = tfel::material::ModellingHypothesisToTensorSize<hypothesis>::value;
};

template<>
struct GenericBehaviourTraits<tfel::material::CowperSymondsPlasticity<tfel::material::ModellingHypothesis::GENERALISEDPLANESTRAIN, real, false>>{
static constexpr auto hypothesis = tfel::material::ModellingHypothesis::GENERALISEDPLANESTRAIN;
static constexpr auto N = tfel::material::ModellingHypothesisToSpaceDimension<hypothesis>::value;
static constexpr auto StensorSize = tfel::material::ModellingHypothesisToStensorSize<hypothesis>::value;
static constexpr auto TensorSize = tfel::material::ModellingHypothesisToTensorSize<hypothesis>::value;
};

template<>
struct GenericBehaviourTraits<tfel::material::CowperSymondsPlasticity<tfel::material::ModellingHypothesis::TRIDIMENSIONAL, real, false>>{
static constexpr auto hypothesis = tfel::material::ModellingHypothesis::TRIDIMENSIONAL;
static constexpr auto N = tfel::material::ModellingHypothesisToSpaceDimension<hypothesis>::value;
static constexpr auto StensorSize = tfel::material::ModellingHypothesisToStensorSize<hypothesis>::value;
static constexpr auto TensorSize = tfel::material::ModellingHypothesisToTensorSize<hypothesis>::value;
};

} // end of namespace mfront::gb

#ifdef __cplusplus
extern "C"{
#endif /* __cplusplus */

MFRONT_EXPORT_SYMBOL(const char*, CowperSymondsPlasticity_author, "irvise");

MFRONT_EXPORT_SYMBOL(const char*, CowperSymondsPlasticity_date, "2026");

MFRONT_EXPORT_SYMBOL(const char*, CowperSymondsPlasticity_description, "Equivalent of Radioss / MAT / LAW44 ( COWPER ) : von Mises plasticity\nwith a + b * ep ^ n isotropic hardening and Cowper - Symonds rate\ndependence based on the equivalent plastic strain rate\n( Radioss card field VP = 1 ) .");

MFRONT_EXPORT_SYMBOL(const char*, CowperSymondsPlasticity_validator, "");

MFRONT_EXPORT_SYMBOL(const char*, CowperSymondsPlasticity_build_id, "");

MFRONT_EXPORT_SYMBOL(const char*, CowperSymondsPlasticity_mfront_ept, "CowperSymondsPlasticity");

MFRONT_EXPORT_SYMBOL(const char*, CowperSymondsPlasticity_tfel_version, "5.2.0-dev");

MFRONT_EXPORT_SYMBOL(const char*, CowperSymondsPlasticity_unit_system, "");

MFRONT_EXPORT_SYMBOL(unsigned short, CowperSymondsPlasticity_mfront_mkt, 1u);

MFRONT_EXPORT_SYMBOL(const char*, CowperSymondsPlasticity_mfront_interface, "Generic");

MFRONT_EXPORT_SYMBOL(const char*, CowperSymondsPlasticity_src, "CowperGeneric.mfront");

MFRONT_EXPORT_SYMBOL(unsigned short, CowperSymondsPlasticity_nModellingHypotheses, 5u);

MFRONT_EXPORT_ARRAY_OF_SYMBOLS(const char *, CowperSymondsPlasticity_ModellingHypotheses, 5, MFRONT_EXPORT_ARRAY_ARGUMENTS("AxisymmetricalGeneralisedPlaneStrain",
"Axisymmetrical","PlaneStrain","GeneralisedPlaneStrain","Tridimensional"));

MFRONT_EXPORT_SYMBOL(unsigned short, CowperSymondsPlasticity_nMainVariables, 1u);

MFRONT_EXPORT_SYMBOL(unsigned short, CowperSymondsPlasticity_nGradients, 1u);

MFRONT_EXPORT_ARRAY_OF_SYMBOLS(int, CowperSymondsPlasticity_GradientsTypes, 1, MFRONT_EXPORT_ARRAY_ARGUMENTS(1));

MFRONT_EXPORT_ARRAY_OF_SYMBOLS(const char *, CowperSymondsPlasticity_Gradients, 1, MFRONT_EXPORT_ARRAY_ARGUMENTS("Strain"));

MFRONT_EXPORT_SYMBOL(unsigned short, CowperSymondsPlasticity_nThermodynamicForces, 1u);

MFRONT_EXPORT_ARRAY_OF_SYMBOLS(int, CowperSymondsPlasticity_ThermodynamicForcesTypes, 1, MFRONT_EXPORT_ARRAY_ARGUMENTS(1));

MFRONT_EXPORT_ARRAY_OF_SYMBOLS(const char *, CowperSymondsPlasticity_ThermodynamicForces, 1, MFRONT_EXPORT_ARRAY_ARGUMENTS("Stress"));

MFRONT_EXPORT_SYMBOL(unsigned short, CowperSymondsPlasticity_nTangentOperatorBlocks, 2u);

MFRONT_EXPORT_ARRAY_OF_SYMBOLS(const char *, CowperSymondsPlasticity_TangentOperatorBlocks, 2, MFRONT_EXPORT_ARRAY_ARGUMENTS("Stress",
"Strain"));

MFRONT_EXPORT_SYMBOL(unsigned short, CowperSymondsPlasticity_BehaviourType, 1u);

MFRONT_EXPORT_SYMBOL(unsigned short, CowperSymondsPlasticity_BehaviourKinematic, 1u);

MFRONT_EXPORT_SYMBOL(unsigned short, CowperSymondsPlasticity_SymmetryType, 0u);

MFRONT_EXPORT_SYMBOL(unsigned short, CowperSymondsPlasticity_ElasticSymmetryType, 0u);

MFRONT_EXPORT_SYMBOL(unsigned short, CowperSymondsPlasticity_api_version, 1u);

MFRONT_EXPORT_SYMBOL(unsigned short, CowperSymondsPlasticity_TemperatureRemovedFromExternalStateVariables, 1u);

MFRONT_EXPORT_SYMBOL(unsigned short, CowperSymondsPlasticity_UsableInPurelyImplicitResolution, 1u);

MFRONT_EXPORT_SYMBOL(unsigned short, CowperSymondsPlasticity_nMaterialProperties, 0u);

MFRONT_EXPORT_SYMBOL(const char * const *, CowperSymondsPlasticity_MaterialProperties, nullptr);

MFRONT_EXPORT_SYMBOL(unsigned short, CowperSymondsPlasticity_nInternalStateVariables, 2u);
MFRONT_EXPORT_ARRAY_OF_SYMBOLS(const char *, CowperSymondsPlasticity_InternalStateVariables, 2, MFRONT_EXPORT_ARRAY_ARGUMENTS("ElasticStrain",
"EquivalentPlasticStrain"));

MFRONT_EXPORT_ARRAY_OF_SYMBOLS(int, CowperSymondsPlasticity_InternalStateVariablesTypes, 2, MFRONT_EXPORT_ARRAY_ARGUMENTS(1,0));

MFRONT_EXPORT_SYMBOL(unsigned short, CowperSymondsPlasticity_nExternalStateVariables, 0u);
MFRONT_EXPORT_SYMBOL(const char * const *, CowperSymondsPlasticity_ExternalStateVariables, nullptr);

MFRONT_EXPORT_SYMBOL(const int *, CowperSymondsPlasticity_ExternalStateVariablesTypes, nullptr);

MFRONT_EXPORT_SYMBOL(unsigned short, CowperSymondsPlasticity_nParameters, 15u);

MFRONT_EXPORT_ARRAY_OF_SYMBOLS(const char *, CowperSymondsPlasticity_Parameters, 15, MFRONT_EXPORT_ARRAY_ARGUMENTS("epsilon",
"theta","YieldStrength","yb","yn","cs_c",
"cs_p","YoungModulus","PoissonRatio","RelativeValueForTheEquivalentStressLowerBoundDefinition","mfront_srsf_Rs_eps_",
"numerical_jacobian_epsilon","iterMax","minimal_time_step_scaling_factor","maximal_time_step_scaling_factor"));

MFRONT_EXPORT_ARRAY_OF_SYMBOLS(int, CowperSymondsPlasticity_ParametersTypes, 15, MFRONT_EXPORT_ARRAY_ARGUMENTS(0,0,0,0,0,0,0,0,0,0,0,0,2,0,0));

MFRONT_EXPORT_SYMBOL(double, CowperSymondsPlasticity_epsilon_ParameterDefaultValue, 1e-12);

MFRONT_EXPORT_SYMBOL(double, CowperSymondsPlasticity_theta_ParameterDefaultValue, 1);

MFRONT_EXPORT_SYMBOL(double, CowperSymondsPlasticity_YieldStrength_ParameterDefaultValue, 180);

MFRONT_EXPORT_SYMBOL(double, CowperSymondsPlasticity_yb_ParameterDefaultValue, 450);

MFRONT_EXPORT_SYMBOL(double, CowperSymondsPlasticity_yn_ParameterDefaultValue, 0.5);

MFRONT_EXPORT_SYMBOL(double, CowperSymondsPlasticity_cs_c_ParameterDefaultValue, 400);

MFRONT_EXPORT_SYMBOL(double, CowperSymondsPlasticity_cs_p_ParameterDefaultValue, 5);

MFRONT_EXPORT_SYMBOL(double, CowperSymondsPlasticity_YoungModulus_ParameterDefaultValue, 205000);

MFRONT_EXPORT_SYMBOL(double, CowperSymondsPlasticity_PoissonRatio_ParameterDefaultValue, 0.3);

MFRONT_EXPORT_SYMBOL(double, CowperSymondsPlasticity_RelativeValueForTheEquivalentStressLowerBoundDefinition_ParameterDefaultValue, 1e-12);

MFRONT_EXPORT_SYMBOL(double, CowperSymondsPlasticity_mfront_srsf_Rs_eps__ParameterDefaultValue, 1e-08);

MFRONT_EXPORT_SYMBOL(double, CowperSymondsPlasticity_numerical_jacobian_epsilon_ParameterDefaultValue, 1e-13);

MFRONT_EXPORT_SYMBOL(unsigned short, CowperSymondsPlasticity_iterMax_ParameterDefaultValue, 100);

MFRONT_EXPORT_SYMBOL(double, CowperSymondsPlasticity_minimal_time_step_scaling_factor_ParameterDefaultValue, 0.1);

MFRONT_EXPORT_SYMBOL(double, CowperSymondsPlasticity_maximal_time_step_scaling_factor_ParameterDefaultValue, 1.7976931348623e+308);

MFRONT_EXPORT_SYMBOL(unsigned short, CowperSymondsPlasticity_requiresStiffnessTensor, 0u);

MFRONT_EXPORT_SYMBOL(unsigned short, CowperSymondsPlasticity_requiresThermalExpansionCoefficientTensor, 0u);

MFRONT_EXPORT_SYMBOL(unsigned short, CowperSymondsPlasticity_nInitializeFunctions, 0u);

MFRONT_EXPORT_SYMBOL(const char * const *, CowperSymondsPlasticity_InitializeFunctions, nullptr);


MFRONT_EXPORT_SYMBOL(unsigned short, CowperSymondsPlasticity_nPostProcessings, 0u);

MFRONT_EXPORT_SYMBOL(const char * const *, CowperSymondsPlasticity_PostProcessings, nullptr);


MFRONT_EXPORT_SYMBOL(unsigned short, CowperSymondsPlasticity_ComputesInternalEnergy, 0u);

MFRONT_EXPORT_SYMBOL(unsigned short, CowperSymondsPlasticity_ComputesDissipatedEnergy, 0u);

MFRONT_SHAREDOBJ void
CowperSymondsPlasticity_setOutOfBoundsPolicy(const int p){
if(p==0){
CowperSymondsPlasticity_getOutOfBoundsPolicy() = tfel::material::None;
} else if(p==1){
CowperSymondsPlasticity_getOutOfBoundsPolicy() = tfel::material::Warning;
} else if(p==2){
CowperSymondsPlasticity_getOutOfBoundsPolicy() = tfel::material::Strict;
} else {
std::cerr << "CowperSymondsPlasticity_setOutOfBoundsPolicy: invalid argument\n";
}
}

MFRONT_SHAREDOBJ int
CowperSymondsPlasticity_setParameter(const char *const key,const double value){
using tfel::material::CowperSymondsPlasticityParametersInitializer;
auto& i = CowperSymondsPlasticityParametersInitializer::get();
try{
i.set(key,value);
} catch(std::runtime_error& e){
std::cerr << e.what() << std::endl;
return 0;
}
return 1;
}

MFRONT_SHAREDOBJ int
CowperSymondsPlasticity_setUnsignedShortParameter(const char *const key,const unsigned short value){
using tfel::material::CowperSymondsPlasticityParametersInitializer;
auto& i = CowperSymondsPlasticityParametersInitializer::get();
try{
i.set(key,value);
} catch(std::runtime_error& e){
std::cerr << e.what() << std::endl;
return 0;
}
return 1;
}

MFRONT_SHAREDOBJ int CowperSymondsPlasticity_AxisymmetricalGeneralisedPlaneStrain(mfront_gb_BehaviourData* const d){
using namespace tfel::material;
using real = mfront::gb::real;
constexpr auto h = ModellingHypothesis::AXISYMMETRICALGENERALISEDPLANESTRAIN;
using Behaviour = CowperSymondsPlasticity<h,real,false>;
const auto r = mfront::gb::integrate<Behaviour>(*d, Behaviour::STANDARDTANGENTOPERATOR, CowperSymondsPlasticity_getOutOfBoundsPolicy());
return r;
} // end of CowperSymondsPlasticity_AxisymmetricalGeneralisedPlaneStrain

MFRONT_SHAREDOBJ int CowperSymondsPlasticity_Axisymmetrical(mfront_gb_BehaviourData* const d){
using namespace tfel::material;
using real = mfront::gb::real;
constexpr auto h = ModellingHypothesis::AXISYMMETRICAL;
using Behaviour = CowperSymondsPlasticity<h,real,false>;
const auto r = mfront::gb::integrate<Behaviour>(*d, Behaviour::STANDARDTANGENTOPERATOR, CowperSymondsPlasticity_getOutOfBoundsPolicy());
return r;
} // end of CowperSymondsPlasticity_Axisymmetrical

MFRONT_SHAREDOBJ int CowperSymondsPlasticity_PlaneStrain(mfront_gb_BehaviourData* const d){
using namespace tfel::material;
using real = mfront::gb::real;
constexpr auto h = ModellingHypothesis::PLANESTRAIN;
using Behaviour = CowperSymondsPlasticity<h,real,false>;
const auto r = mfront::gb::integrate<Behaviour>(*d, Behaviour::STANDARDTANGENTOPERATOR, CowperSymondsPlasticity_getOutOfBoundsPolicy());
return r;
} // end of CowperSymondsPlasticity_PlaneStrain

MFRONT_SHAREDOBJ int CowperSymondsPlasticity_GeneralisedPlaneStrain(mfront_gb_BehaviourData* const d){
using namespace tfel::material;
using real = mfront::gb::real;
constexpr auto h = ModellingHypothesis::GENERALISEDPLANESTRAIN;
using Behaviour = CowperSymondsPlasticity<h,real,false>;
const auto r = mfront::gb::integrate<Behaviour>(*d, Behaviour::STANDARDTANGENTOPERATOR, CowperSymondsPlasticity_getOutOfBoundsPolicy());
return r;
} // end of CowperSymondsPlasticity_GeneralisedPlaneStrain

MFRONT_SHAREDOBJ int CowperSymondsPlasticity_Tridimensional(mfront_gb_BehaviourData* const d){
using namespace tfel::material;
using real = mfront::gb::real;
constexpr auto h = ModellingHypothesis::TRIDIMENSIONAL;
using Behaviour = CowperSymondsPlasticity<h,real,false>;
const auto r = mfront::gb::integrate<Behaviour>(*d, Behaviour::STANDARDTANGENTOPERATOR, CowperSymondsPlasticity_getOutOfBoundsPolicy());
return r;
} // end of CowperSymondsPlasticity_Tridimensional

#ifdef __cplusplus
}
#endif /* __cplusplus */

