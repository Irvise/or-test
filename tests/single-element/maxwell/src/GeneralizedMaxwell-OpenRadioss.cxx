/*!
* \file   GeneralizedMaxwell-OpenRadioss.cxx
* \brief  This file implements the umat interface for the GeneralizedMaxwell behaviour law
* \author Benoît Bary
* \date   8 / 10 / 2014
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
#include"TFEL/Material/GeneralizedMaxwell.hxx"
#include"MFront/GenericBehaviour/GenericBehaviourTraits.hxx"
#include"MFront/GenericBehaviour/Integrate.hxx"
#include"MFront/GenericBehaviour/GeneralizedMaxwell-OpenRadioss.hxx"

static tfel::material::OutOfBoundsPolicy&
GeneralizedMaxwell_getOutOfBoundsPolicy(){
static auto policy = tfel::material::None;
return policy;
}

namespace mfront::gb{

template<>
struct GenericBehaviourTraits<tfel::material::GeneralizedMaxwell<tfel::material::ModellingHypothesis::TRIDIMENSIONAL, real, false>>{
static constexpr auto hypothesis = tfel::material::ModellingHypothesis::TRIDIMENSIONAL;
static constexpr auto N = tfel::material::ModellingHypothesisToSpaceDimension<hypothesis>::value;
static constexpr auto StensorSize = tfel::material::ModellingHypothesisToStensorSize<hypothesis>::value;
static constexpr auto TensorSize = tfel::material::ModellingHypothesisToTensorSize<hypothesis>::value;
};

} // end of namespace mfront::gb

#ifdef __cplusplus
extern "C"{
#endif /* __cplusplus */

MFRONT_EXPORT_SYMBOL(const char*, GeneralizedMaxwell_author, "Benoît Bary");

MFRONT_EXPORT_SYMBOL(const char*, GeneralizedMaxwell_date, "8 / 10 / 2014");

MFRONT_EXPORT_SYMBOL(const char*, GeneralizedMaxwell_description, "Generalised Maxwell law");

MFRONT_EXPORT_SYMBOL(const char*, GeneralizedMaxwell_validator, "");

MFRONT_EXPORT_SYMBOL(const char*, GeneralizedMaxwell_build_id, "");

MFRONT_EXPORT_SYMBOL(const char*, GeneralizedMaxwell_mfront_ept, "GeneralizedMaxwell");

MFRONT_EXPORT_SYMBOL(const char*, GeneralizedMaxwell_tfel_version, "5.2.0-dev");

MFRONT_EXPORT_SYMBOL(const char*, GeneralizedMaxwell_unit_system, "");

MFRONT_EXPORT_SYMBOL(unsigned short, GeneralizedMaxwell_mfront_mkt, 1u);

MFRONT_EXPORT_SYMBOL(const char*, GeneralizedMaxwell_mfront_interface, "OpenRadioss");

MFRONT_EXPORT_SYMBOL(const char*, GeneralizedMaxwell_src, "GeneralizedMaxwell.mfront");

MFRONT_EXPORT_SYMBOL(unsigned short, GeneralizedMaxwell_nModellingHypotheses, 1u);

MFRONT_EXPORT_ARRAY_OF_SYMBOLS(const char *, GeneralizedMaxwell_ModellingHypotheses, 1, MFRONT_EXPORT_ARRAY_ARGUMENTS("Tridimensional"));

MFRONT_EXPORT_SYMBOL(unsigned short, GeneralizedMaxwell_nMainVariables, 1u);

MFRONT_EXPORT_SYMBOL(unsigned short, GeneralizedMaxwell_nGradients, 1u);

MFRONT_EXPORT_ARRAY_OF_SYMBOLS(int, GeneralizedMaxwell_GradientsTypes, 1, MFRONT_EXPORT_ARRAY_ARGUMENTS(1));

MFRONT_EXPORT_ARRAY_OF_SYMBOLS(const char *, GeneralizedMaxwell_Gradients, 1, MFRONT_EXPORT_ARRAY_ARGUMENTS("Strain"));

MFRONT_EXPORT_SYMBOL(unsigned short, GeneralizedMaxwell_nThermodynamicForces, 1u);

MFRONT_EXPORT_ARRAY_OF_SYMBOLS(int, GeneralizedMaxwell_ThermodynamicForcesTypes, 1, MFRONT_EXPORT_ARRAY_ARGUMENTS(1));

MFRONT_EXPORT_ARRAY_OF_SYMBOLS(const char *, GeneralizedMaxwell_ThermodynamicForces, 1, MFRONT_EXPORT_ARRAY_ARGUMENTS("Stress"));

MFRONT_EXPORT_SYMBOL(unsigned short, GeneralizedMaxwell_nTangentOperatorBlocks, 2u);

MFRONT_EXPORT_ARRAY_OF_SYMBOLS(const char *, GeneralizedMaxwell_TangentOperatorBlocks, 2, MFRONT_EXPORT_ARRAY_ARGUMENTS("Stress",
"Strain"));

MFRONT_EXPORT_SYMBOL(unsigned short, GeneralizedMaxwell_BehaviourType, 1u);

MFRONT_EXPORT_SYMBOL(unsigned short, GeneralizedMaxwell_BehaviourKinematic, 1u);

MFRONT_EXPORT_SYMBOL(unsigned short, GeneralizedMaxwell_SymmetryType, 0u);

MFRONT_EXPORT_SYMBOL(unsigned short, GeneralizedMaxwell_ElasticSymmetryType, 0u);

MFRONT_EXPORT_SYMBOL(unsigned short, GeneralizedMaxwell_api_version, 1u);

MFRONT_EXPORT_SYMBOL(unsigned short, GeneralizedMaxwell_TemperatureRemovedFromExternalStateVariables, 1u);

MFRONT_EXPORT_SYMBOL(unsigned short, GeneralizedMaxwell_UsableInPurelyImplicitResolution, 1u);

MFRONT_EXPORT_SYMBOL(unsigned short, GeneralizedMaxwell_nMaterialProperties, 11u);

MFRONT_EXPORT_ARRAY_OF_SYMBOLS(const char *, GeneralizedMaxwell_MaterialProperties, 11, MFRONT_EXPORT_ARRAY_ARGUMENTS("BulkModulus",
"ShearModulus","ViscoelasticBulkModulus[0]","ViscoelasticBulkModulus[1]","ViscoelasticBulkModulus[2]","ViscoelasticShearModulus[0]",
"ViscoelasticShearModulus[1]","ViscoelasticShearModulus[2]","TimeScale[0]","TimeScale[1]","TimeScale[2]"));

MFRONT_EXPORT_SYMBOL(unsigned short, GeneralizedMaxwell_nInternalStateVariables, 4u);
MFRONT_EXPORT_ARRAY_OF_SYMBOLS(const char *, GeneralizedMaxwell_InternalStateVariables, 4, MFRONT_EXPORT_ARRAY_ARGUMENTS("ElasticStrain",
"ViscoelasticStress[0]","ViscoelasticStress[1]","ViscoelasticStress[2]"));

MFRONT_EXPORT_ARRAY_OF_SYMBOLS(int, GeneralizedMaxwell_InternalStateVariablesTypes, 4, MFRONT_EXPORT_ARRAY_ARGUMENTS(1,1,1,1));

MFRONT_EXPORT_SYMBOL(unsigned short, GeneralizedMaxwell_nExternalStateVariables, 0u);
MFRONT_EXPORT_SYMBOL(const char * const *, GeneralizedMaxwell_ExternalStateVariables, nullptr);

MFRONT_EXPORT_SYMBOL(const int *, GeneralizedMaxwell_ExternalStateVariablesTypes, nullptr);

MFRONT_EXPORT_SYMBOL(unsigned short, GeneralizedMaxwell_nParameters, 6u);

MFRONT_EXPORT_ARRAY_OF_SYMBOLS(const char *, GeneralizedMaxwell_Parameters, 6, MFRONT_EXPORT_ARRAY_ARGUMENTS("epsilon",
"theta","numerical_jacobian_epsilon","iterMax","minimal_time_step_scaling_factor","maximal_time_step_scaling_factor"));

MFRONT_EXPORT_ARRAY_OF_SYMBOLS(int, GeneralizedMaxwell_ParametersTypes, 6, MFRONT_EXPORT_ARRAY_ARGUMENTS(0,0,0,2,0,0));

MFRONT_EXPORT_SYMBOL(double, GeneralizedMaxwell_epsilon_ParameterDefaultValue, 1e-12);

MFRONT_EXPORT_SYMBOL(double, GeneralizedMaxwell_theta_ParameterDefaultValue, 0.5);

MFRONT_EXPORT_SYMBOL(double, GeneralizedMaxwell_numerical_jacobian_epsilon_ParameterDefaultValue, 1e-13);

MFRONT_EXPORT_SYMBOL(unsigned short, GeneralizedMaxwell_iterMax_ParameterDefaultValue, 100);

MFRONT_EXPORT_SYMBOL(double, GeneralizedMaxwell_minimal_time_step_scaling_factor_ParameterDefaultValue, 0.1);

MFRONT_EXPORT_SYMBOL(double, GeneralizedMaxwell_maximal_time_step_scaling_factor_ParameterDefaultValue, 1.7976931348623e+308);

MFRONT_EXPORT_SYMBOL(unsigned short, GeneralizedMaxwell_requiresStiffnessTensor, 0u);

MFRONT_EXPORT_SYMBOL(unsigned short, GeneralizedMaxwell_requiresThermalExpansionCoefficientTensor, 0u);

MFRONT_EXPORT_SYMBOL(unsigned short, GeneralizedMaxwell_nInitializeFunctions, 0u);

MFRONT_EXPORT_SYMBOL(const char * const *, GeneralizedMaxwell_InitializeFunctions, nullptr);


MFRONT_EXPORT_SYMBOL(unsigned short, GeneralizedMaxwell_nPostProcessings, 0u);

MFRONT_EXPORT_SYMBOL(const char * const *, GeneralizedMaxwell_PostProcessings, nullptr);


MFRONT_EXPORT_SYMBOL(unsigned short, GeneralizedMaxwell_ComputesInternalEnergy, 0u);

MFRONT_EXPORT_SYMBOL(unsigned short, GeneralizedMaxwell_ComputesDissipatedEnergy, 0u);

MFRONT_SHAREDOBJ void
GeneralizedMaxwell_setOutOfBoundsPolicy(const int p){
if(p==0){
GeneralizedMaxwell_getOutOfBoundsPolicy() = tfel::material::None;
} else if(p==1){
GeneralizedMaxwell_getOutOfBoundsPolicy() = tfel::material::Warning;
} else if(p==2){
GeneralizedMaxwell_getOutOfBoundsPolicy() = tfel::material::Strict;
} else {
std::cerr << "GeneralizedMaxwell_setOutOfBoundsPolicy: invalid argument\n";
}
}

MFRONT_SHAREDOBJ int
GeneralizedMaxwell_setParameter(const char *const key,const double value){
using tfel::material::GeneralizedMaxwellParametersInitializer;
auto& i = GeneralizedMaxwellParametersInitializer::get();
try{
i.set(key,value);
} catch(std::runtime_error& e){
std::cerr << e.what() << std::endl;
return 0;
}
return 1;
}

MFRONT_SHAREDOBJ int
GeneralizedMaxwell_setUnsignedShortParameter(const char *const key,const unsigned short value){
using tfel::material::GeneralizedMaxwellParametersInitializer;
auto& i = GeneralizedMaxwellParametersInitializer::get();
try{
i.set(key,value);
} catch(std::runtime_error& e){
std::cerr << e.what() << std::endl;
return 0;
}
return 1;
}

MFRONT_SHAREDOBJ int GeneralizedMaxwell_Tridimensional(mfront_gb_BehaviourData* const d){
using namespace tfel::material;
using real = mfront::gb::real;
constexpr auto h = ModellingHypothesis::TRIDIMENSIONAL;
using Behaviour = GeneralizedMaxwell<h,real,false>;
const auto r = mfront::gb::integrate<Behaviour>(*d, Behaviour::STANDARDTANGENTOPERATOR, GeneralizedMaxwell_getOutOfBoundsPolicy());
return r;
} // end of GeneralizedMaxwell_Tridimensional

#ifdef __cplusplus
}
#endif /* __cplusplus */

