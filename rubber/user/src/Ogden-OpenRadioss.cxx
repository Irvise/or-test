/*!
* \file   Ogden-OpenRadioss.cxx
* \brief  This file implements the umat interface for the Ogden behaviour law
* \author Thomas Helfer
* \date   20 / 12 / 2016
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
#include"TFEL/Material/Ogden.hxx"
#include"MFront/GenericBehaviour/GenericBehaviourTraits.hxx"
#include"MFront/GenericBehaviour/StandardFiniteStrainBehaviourIntegrate.hxx"
#include"MFront/GenericBehaviour/Ogden-OpenRadioss.hxx"

static tfel::material::OutOfBoundsPolicy&
Ogden_getOutOfBoundsPolicy(){
static auto policy = tfel::material::None;
return policy;
}

namespace mfront::gb{

template<>
struct GenericBehaviourTraits<tfel::material::Ogden<tfel::material::ModellingHypothesis::TRIDIMENSIONAL, real, false>>{
static constexpr auto hypothesis = tfel::material::ModellingHypothesis::TRIDIMENSIONAL;
static constexpr auto N = tfel::material::ModellingHypothesisToSpaceDimension<hypothesis>::value;
static constexpr auto StensorSize = tfel::material::ModellingHypothesisToStensorSize<hypothesis>::value;
static constexpr auto TensorSize = tfel::material::ModellingHypothesisToTensorSize<hypothesis>::value;
};

} // end of namespace mfront::gb

#ifdef __cplusplus
extern "C"{
#endif /* __cplusplus */

MFRONT_EXPORT_SYMBOL(const char*, Ogden_author, "Thomas Helfer");

MFRONT_EXPORT_SYMBOL(const char*, Ogden_date, "20 / 12 / 2016");

MFRONT_EXPORT_SYMBOL(const char*, Ogden_description, "");

MFRONT_EXPORT_SYMBOL(const char*, Ogden_validator, "");

MFRONT_EXPORT_SYMBOL(const char*, Ogden_build_id, "");

MFRONT_EXPORT_SYMBOL(const char*, Ogden_mfront_ept, "Ogden");

MFRONT_EXPORT_SYMBOL(const char*, Ogden_tfel_version, "5.2.0-dev");

MFRONT_EXPORT_SYMBOL(const char*, Ogden_unit_system, "");

MFRONT_EXPORT_SYMBOL(unsigned short, Ogden_mfront_mkt, 1u);

MFRONT_EXPORT_SYMBOL(const char*, Ogden_mfront_interface, "OpenRadioss");

MFRONT_EXPORT_SYMBOL(const char*, Ogden_src, "Ogden.mfront");

MFRONT_EXPORT_SYMBOL(unsigned short, Ogden_nModellingHypotheses, 1u);

MFRONT_EXPORT_ARRAY_OF_SYMBOLS(const char *, Ogden_ModellingHypotheses, 1, MFRONT_EXPORT_ARRAY_ARGUMENTS("Tridimensional"));

MFRONT_EXPORT_SYMBOL(unsigned short, Ogden_nMainVariables, 1u);

MFRONT_EXPORT_SYMBOL(unsigned short, Ogden_nGradients, 1u);

MFRONT_EXPORT_ARRAY_OF_SYMBOLS(int, Ogden_GradientsTypes, 1, MFRONT_EXPORT_ARRAY_ARGUMENTS(3));

MFRONT_EXPORT_ARRAY_OF_SYMBOLS(const char *, Ogden_Gradients, 1, MFRONT_EXPORT_ARRAY_ARGUMENTS("DeformationGradient"));

MFRONT_EXPORT_SYMBOL(unsigned short, Ogden_nThermodynamicForces, 1u);

MFRONT_EXPORT_ARRAY_OF_SYMBOLS(int, Ogden_ThermodynamicForcesTypes, 1, MFRONT_EXPORT_ARRAY_ARGUMENTS(1));

MFRONT_EXPORT_ARRAY_OF_SYMBOLS(const char *, Ogden_ThermodynamicForces, 1, MFRONT_EXPORT_ARRAY_ARGUMENTS("Stress"));

MFRONT_EXPORT_SYMBOL(unsigned short, Ogden_nTangentOperatorBlocks, 2u);

MFRONT_EXPORT_ARRAY_OF_SYMBOLS(const char *, Ogden_TangentOperatorBlocks, 2, MFRONT_EXPORT_ARRAY_ARGUMENTS("Stress",
"DeformationGradient"));

MFRONT_EXPORT_SYMBOL(unsigned short, Ogden_BehaviourType, 2u);

MFRONT_EXPORT_SYMBOL(unsigned short, Ogden_BehaviourKinematic, 3u);

MFRONT_EXPORT_SYMBOL(unsigned short, Ogden_SymmetryType, 0u);

MFRONT_EXPORT_SYMBOL(unsigned short, Ogden_ElasticSymmetryType, 0u);

MFRONT_EXPORT_SYMBOL(unsigned short, Ogden_api_version, 1u);

MFRONT_EXPORT_SYMBOL(unsigned short, Ogden_TemperatureRemovedFromExternalStateVariables, 1u);

MFRONT_EXPORT_SYMBOL(unsigned short, Ogden_UsableInPurelyImplicitResolution, 1u);

MFRONT_EXPORT_SYMBOL(unsigned short, Ogden_nMaterialProperties, 0u);

MFRONT_EXPORT_SYMBOL(const char * const *, Ogden_MaterialProperties, nullptr);

MFRONT_EXPORT_SYMBOL(unsigned short, Ogden_nInternalStateVariables, 0u);
MFRONT_EXPORT_SYMBOL(const char * const *, Ogden_InternalStateVariables, nullptr);

MFRONT_EXPORT_SYMBOL(const int *, Ogden_InternalStateVariablesTypes, nullptr);

MFRONT_EXPORT_SYMBOL(unsigned short, Ogden_nExternalStateVariables, 0u);
MFRONT_EXPORT_SYMBOL(const char * const *, Ogden_ExternalStateVariables, nullptr);

MFRONT_EXPORT_SYMBOL(const int *, Ogden_ExternalStateVariablesTypes, nullptr);

MFRONT_EXPORT_SYMBOL(unsigned short, Ogden_nParameters, 5u);

MFRONT_EXPORT_ARRAY_OF_SYMBOLS(const char *, Ogden_Parameters, 5, MFRONT_EXPORT_ARRAY_ARGUMENTS("alpha",
"ShearModulus","BulkModulus","minimal_time_step_scaling_factor","maximal_time_step_scaling_factor"));

MFRONT_EXPORT_ARRAY_OF_SYMBOLS(int, Ogden_ParametersTypes, 5, MFRONT_EXPORT_ARRAY_ARGUMENTS(0,0,0,0,0));

MFRONT_EXPORT_SYMBOL(double, Ogden_alpha_ParameterDefaultValue, 28.8);

MFRONT_EXPORT_SYMBOL(double, Ogden_ShearModulus_ParameterDefaultValue, 0.027778);

MFRONT_EXPORT_SYMBOL(double, Ogden_BulkModulus_ParameterDefaultValue, 69.444444);

MFRONT_EXPORT_SYMBOL(double, Ogden_minimal_time_step_scaling_factor_ParameterDefaultValue, 0.1);

MFRONT_EXPORT_SYMBOL(double, Ogden_maximal_time_step_scaling_factor_ParameterDefaultValue, 1.7976931348623e+308);

MFRONT_EXPORT_SYMBOL(unsigned short, Ogden_requiresStiffnessTensor, 0u);

MFRONT_EXPORT_SYMBOL(unsigned short, Ogden_requiresThermalExpansionCoefficientTensor, 0u);

MFRONT_EXPORT_SYMBOL(unsigned short, Ogden_nInitializeFunctions, 0u);

MFRONT_EXPORT_SYMBOL(const char * const *, Ogden_InitializeFunctions, nullptr);


MFRONT_EXPORT_SYMBOL(unsigned short, Ogden_nPostProcessings, 0u);

MFRONT_EXPORT_SYMBOL(const char * const *, Ogden_PostProcessings, nullptr);


MFRONT_EXPORT_SYMBOL(unsigned short, Ogden_ComputesInternalEnergy, 0u);

MFRONT_EXPORT_SYMBOL(unsigned short, Ogden_ComputesDissipatedEnergy, 0u);

MFRONT_SHAREDOBJ void
Ogden_setOutOfBoundsPolicy(const int p){
if(p==0){
Ogden_getOutOfBoundsPolicy() = tfel::material::None;
} else if(p==1){
Ogden_getOutOfBoundsPolicy() = tfel::material::Warning;
} else if(p==2){
Ogden_getOutOfBoundsPolicy() = tfel::material::Strict;
} else {
std::cerr << "Ogden_setOutOfBoundsPolicy: invalid argument\n";
}
}

MFRONT_SHAREDOBJ int
Ogden_setParameter(const char *const key,const double value){
using tfel::material::OgdenParametersInitializer;
auto& i = OgdenParametersInitializer::get();
try{
i.set(key,value);
} catch(std::runtime_error& e){
std::cerr << e.what() << std::endl;
return 0;
}
return 1;
}

MFRONT_SHAREDOBJ int Ogden_Tridimensional(mfront_gb_BehaviourData* const d){
using namespace tfel::material;
using real = mfront::gb::real;
constexpr auto h = ModellingHypothesis::TRIDIMENSIONAL;
using Behaviour = Ogden<h,real,false>;
const auto r = mfront::gb::finite_strain::integrate<Behaviour>(*d, Ogden_getOutOfBoundsPolicy());
return r;
} // end of Ogden_Tridimensional

#ifdef __cplusplus
}
#endif /* __cplusplus */

