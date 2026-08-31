/*!
* \file   TestElasticElasticTest-OpenRadioss.cxx
* \brief  This file implements the umat interface for the ElasticTest behaviour law
* \author Helfer Thomas
* \date   23 / 11 / 06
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
#include"TFEL/Material/ElasticTest.hxx"
#include"MFront/GenericBehaviour/GenericBehaviourTraits.hxx"
#include"MFront/GenericBehaviour/Integrate.hxx"
#include"MFront/GenericBehaviour/TestElasticElasticTest-OpenRadioss.hxx"

static tfel::material::OutOfBoundsPolicy&
TestElasticElasticTest_getOutOfBoundsPolicy(){
static auto policy = tfel::material::None;
return policy;
}

namespace mfront::gb{

template<>
struct GenericBehaviourTraits<tfel::material::ElasticTest<tfel::material::ModellingHypothesis::TRIDIMENSIONAL, real, true>>{
static constexpr auto hypothesis = tfel::material::ModellingHypothesis::TRIDIMENSIONAL;
static constexpr auto N = tfel::material::ModellingHypothesisToSpaceDimension<hypothesis>::value;
static constexpr auto StensorSize = tfel::material::ModellingHypothesisToStensorSize<hypothesis>::value;
static constexpr auto TensorSize = tfel::material::ModellingHypothesisToTensorSize<hypothesis>::value;
};

} // end of namespace mfront::gb

#ifdef __cplusplus
extern "C"{
#endif /* __cplusplus */

MFRONT_EXPORT_SYMBOL(const char*, TestElasticElasticTest_author, "Helfer Thomas");

MFRONT_EXPORT_SYMBOL(const char*, TestElasticElasticTest_date, "23 / 11 / 06");

MFRONT_EXPORT_SYMBOL(const char*, TestElasticElasticTest_description, "A very first test ( the most simple one in fact ) .");

MFRONT_EXPORT_SYMBOL(const char*, TestElasticElasticTest_validator, "");

MFRONT_EXPORT_SYMBOL(const char*, TestElasticElasticTest_build_id, "");

MFRONT_EXPORT_SYMBOL(const char*, TestElasticElasticTest_mfront_ept, "TestElasticElasticTest");

MFRONT_EXPORT_SYMBOL(const char*, TestElasticElasticTest_tfel_version, "5.2.0-dev");

MFRONT_EXPORT_SYMBOL(const char*, TestElasticElasticTest_unit_system, "");

MFRONT_EXPORT_SYMBOL(unsigned short, TestElasticElasticTest_mfront_mkt, 1u);

MFRONT_EXPORT_SYMBOL(const char*, TestElasticElasticTest_mfront_interface, "OpenRadioss");

MFRONT_EXPORT_SYMBOL(const char*, TestElasticElasticTest_src, "ElasticTest.mfront");

MFRONT_EXPORT_SYMBOL(unsigned short, TestElasticElasticTest_nModellingHypotheses, 1u);

MFRONT_EXPORT_ARRAY_OF_SYMBOLS(const char *, TestElasticElasticTest_ModellingHypotheses, 1, MFRONT_EXPORT_ARRAY_ARGUMENTS("Tridimensional"));

MFRONT_EXPORT_SYMBOL(unsigned short, TestElasticElasticTest_nMainVariables, 1u);

MFRONT_EXPORT_SYMBOL(unsigned short, TestElasticElasticTest_nGradients, 1u);

MFRONT_EXPORT_ARRAY_OF_SYMBOLS(int, TestElasticElasticTest_GradientsTypes, 1, MFRONT_EXPORT_ARRAY_ARGUMENTS(1));

MFRONT_EXPORT_ARRAY_OF_SYMBOLS(const char *, TestElasticElasticTest_Gradients, 1, MFRONT_EXPORT_ARRAY_ARGUMENTS("Strain"));

MFRONT_EXPORT_SYMBOL(unsigned short, TestElasticElasticTest_nThermodynamicForces, 1u);

MFRONT_EXPORT_ARRAY_OF_SYMBOLS(int, TestElasticElasticTest_ThermodynamicForcesTypes, 1, MFRONT_EXPORT_ARRAY_ARGUMENTS(1));

MFRONT_EXPORT_ARRAY_OF_SYMBOLS(const char *, TestElasticElasticTest_ThermodynamicForces, 1, MFRONT_EXPORT_ARRAY_ARGUMENTS("Stress"));

MFRONT_EXPORT_SYMBOL(unsigned short, TestElasticElasticTest_nTangentOperatorBlocks, 2u);

MFRONT_EXPORT_ARRAY_OF_SYMBOLS(const char *, TestElasticElasticTest_TangentOperatorBlocks, 2, MFRONT_EXPORT_ARRAY_ARGUMENTS("Stress",
"Strain"));

MFRONT_EXPORT_SYMBOL(unsigned short, TestElasticElasticTest_BehaviourType, 1u);

MFRONT_EXPORT_SYMBOL(unsigned short, TestElasticElasticTest_BehaviourKinematic, 1u);

MFRONT_EXPORT_SYMBOL(unsigned short, TestElasticElasticTest_SymmetryType, 0u);

MFRONT_EXPORT_SYMBOL(unsigned short, TestElasticElasticTest_ElasticSymmetryType, 0u);

MFRONT_EXPORT_SYMBOL(unsigned short, TestElasticElasticTest_api_version, 1u);

MFRONT_EXPORT_SYMBOL(unsigned short, TestElasticElasticTest_TemperatureRemovedFromExternalStateVariables, 1u);

MFRONT_EXPORT_SYMBOL(unsigned short, TestElasticElasticTest_Tridimensional_UsableInPurelyImplicitResolution, 1u);

MFRONT_EXPORT_SYMBOL(unsigned short, TestElasticElasticTest_Tridimensional_nMaterialProperties, 2u);

MFRONT_EXPORT_ARRAY_OF_SYMBOLS(const char *, TestElasticElasticTest_Tridimensional_MaterialProperties, 2, MFRONT_EXPORT_ARRAY_ARGUMENTS("YoungModulus",
"PoissonRatio"));

MFRONT_EXPORT_SYMBOL(unsigned short, TestElasticElasticTest_Tridimensional_nInternalStateVariables, 0u);
MFRONT_EXPORT_SYMBOL(const char * const *, TestElasticElasticTest_Tridimensional_InternalStateVariables, nullptr);

MFRONT_EXPORT_SYMBOL(const int *, TestElasticElasticTest_Tridimensional_InternalStateVariablesTypes, nullptr);

MFRONT_EXPORT_SYMBOL(unsigned short, TestElasticElasticTest_Tridimensional_nExternalStateVariables, 0u);
MFRONT_EXPORT_SYMBOL(const char * const *, TestElasticElasticTest_Tridimensional_ExternalStateVariables, nullptr);

MFRONT_EXPORT_SYMBOL(const int *, TestElasticElasticTest_Tridimensional_ExternalStateVariablesTypes, nullptr);

MFRONT_EXPORT_SYMBOL(unsigned short, TestElasticElasticTest_Tridimensional_nParameters, 2u);

MFRONT_EXPORT_ARRAY_OF_SYMBOLS(const char *, TestElasticElasticTest_Tridimensional_Parameters, 2, MFRONT_EXPORT_ARRAY_ARGUMENTS("minimal_time_step_scaling_factor",
"maximal_time_step_scaling_factor"));

MFRONT_EXPORT_ARRAY_OF_SYMBOLS(int, TestElasticElasticTest_Tridimensional_ParametersTypes, 2, MFRONT_EXPORT_ARRAY_ARGUMENTS(0,0));

MFRONT_EXPORT_SYMBOL(double, TestElasticElasticTest_Tridimensional_minimal_time_step_scaling_factor_ParameterDefaultValue, 0.1);

MFRONT_EXPORT_SYMBOL(double, TestElasticElasticTest_Tridimensional_maximal_time_step_scaling_factor_ParameterDefaultValue, 1.7976931348623e+308);

MFRONT_EXPORT_SYMBOL(unsigned short, TestElasticElasticTest_Tridimensional_requiresStiffnessTensor, 0u);

MFRONT_EXPORT_SYMBOL(unsigned short, TestElasticElasticTest_Tridimensional_requiresThermalExpansionCoefficientTensor, 0u);

MFRONT_EXPORT_SYMBOL(unsigned short, TestElasticElasticTest_Tridimensional_nInitializeFunctions, 0u);

MFRONT_EXPORT_SYMBOL(const char * const *, TestElasticElasticTest_Tridimensional_InitializeFunctions, nullptr);


MFRONT_EXPORT_SYMBOL(unsigned short, TestElasticElasticTest_Tridimensional_nPostProcessings, 0u);

MFRONT_EXPORT_SYMBOL(const char * const *, TestElasticElasticTest_Tridimensional_PostProcessings, nullptr);


MFRONT_EXPORT_SYMBOL(unsigned short, TestElasticElasticTest_Tridimensional_ComputesInternalEnergy, 0u);

MFRONT_EXPORT_SYMBOL(unsigned short, TestElasticElasticTest_Tridimensional_ComputesDissipatedEnergy, 0u);

MFRONT_SHAREDOBJ void
TestElasticElasticTest_setOutOfBoundsPolicy(const int p){
if(p==0){
TestElasticElasticTest_getOutOfBoundsPolicy() = tfel::material::None;
} else if(p==1){
TestElasticElasticTest_getOutOfBoundsPolicy() = tfel::material::Warning;
} else if(p==2){
TestElasticElasticTest_getOutOfBoundsPolicy() = tfel::material::Strict;
} else {
std::cerr << "TestElasticElasticTest_setOutOfBoundsPolicy: invalid argument\n";
}
}

MFRONT_SHAREDOBJ int
TestElasticElasticTest_Tridimensional_setParameter(const char *const key,const double value){
using tfel::material::ElasticTestTridimensionalParametersInitializer;
auto& i = ElasticTestTridimensionalParametersInitializer::get();
try{
i.set(key,value);
} catch(std::runtime_error& e){
std::cerr << e.what() << std::endl;
return 0;
}
return 1;
}

MFRONT_SHAREDOBJ int TestElasticElasticTest_Tridimensional(mfront_gb_BehaviourData* const d){
using namespace tfel::material;
using real = mfront::gb::real;
constexpr auto h = ModellingHypothesis::TRIDIMENSIONAL;
using Behaviour = ElasticTest<h,real,true>;
const auto r = mfront::gb::integrate<Behaviour>(*d, Behaviour::STANDARDTANGENTOPERATOR, TestElasticElasticTest_getOutOfBoundsPolicy());
return r;
} // end of TestElasticElasticTest_Tridimensional

#ifdef __cplusplus
}
#endif /* __cplusplus */

