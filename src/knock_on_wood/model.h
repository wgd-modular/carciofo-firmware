#pragma once
#include <cmath>
#include "organic_tables.h"

// Reusable, fixed-size impact model data and coefficient laws. No third-party
// runtime. STK Wood ratios/gains retain notices/STK-LICENSE; see NOTICES.md.
namespace knock {
constexpr int kRate = 48000, kBlock = 16, kModes = 12, kExcitation = 288;
constexpr float kUpperModeTaperHz = 6000.f, kUpperModeLimitHz = 9600.f;
constexpr float kPi = 3.14159265358979323846f;
struct Parameters { float pitch, softness, strength, hollow, warmth, decay; };
enum class Body : int { Original = 0, Wood1 = 1, Wood2 = 2, FreeBar = 3, String = 4, Skin = 5 };
enum class Loss : int { Original = 0, Quadratic = 1, Bark = 2, Linear = 3, SkinRadiation = 4 };
enum class Exciter : int { Contact = 0, FilteredImpulse = 1, Felt = 2, WoodTip = 3, Hand = 4 };
struct ModelConfig {
    Body body;
    Loss loss;
    Exciter exciter;
    float position;
    bool position_enabled;
    float force_coupling;
};
inline ModelConfig DefaultModel() {
    return {Body::Original, Loss::Original, Exciter::Contact, .5f, false, 1.f};
}
// Reject invalid fields/values before mutation; enums never truncate fractions.
inline bool SetModelField(ModelConfig& model, int field, float value) {
    if(field<0 || field>5 || !std::isfinite(value) || value<0 || value>(field==0?5.f:field==1?4.f:field==2?4.f:1.f)) return false;
    switch(field) {
        case 0: if(value!=std::floor(value)) return false; model.body=static_cast<Body>(static_cast<int>(value)); break;
        case 1: if(value!=std::floor(value)) return false; model.loss=static_cast<Loss>(static_cast<int>(value)); break;
        case 2: if(value!=std::floor(value)) return false; model.exciter=static_cast<Exciter>(static_cast<int>(value)); break;
        case 3: model.position=value; break;
        case 4: if(value!=0 && value!=1) return false; model.position_enabled=value==1; break;
        case 5: model.force_coupling=value; break;
        default: return false;
    }
    return true;
}
inline float ModelField(const ModelConfig& model, int field) {
    switch(field) {
        case 0: return static_cast<int>(model.body);
        case 1: return static_cast<int>(model.loss);
        case 2: return static_cast<int>(model.exciter);
        case 3: return model.position;
        case 4: return model.position_enabled?1.f:0.f;
        case 5: return model.force_coupling;
        default: return 0;
    }
}
struct ModalInfo { float hz, t60, gain; };
namespace model_detail {
constexpr float original_ratios[kModes] = {1,1.47f,2.68f,3.91f,5.43f,6.82f,8.21f,9.76f,11.44f,13.35f,15.47f,17.83f};
constexpr float solid[kModes] = {1,.05f,.40f,.22f,.15f,.10f,.075f,.055f,.040f,.030f,.022f,.015f};
constexpr float hollow[kModes] = {.70f,.58f,.23f,.30f,.09f,.13f,.045f,.070f,.025f,.035f,.014f,.020f};
// (ratio-1)^1.2; preserve the legacy fixture's exact float constants.
constexpr float original_loss[kModes] = {0.000000000f, 0.404126593f, 1.863679114f, 3.603060767f, 5.966016793f, 8.277659953f, 10.703413845f, 13.520879036f, 16.689395187f, 20.417395860f, 24.692339375f, 29.600628963f};
// STK src/ModalBar.cpp Wood1/Wood2, 6aacd357d76250bb7da2b1ddf675651828784bbc.
// Copyright (c) 1995-2023 Perry R. Cook and Gary P. Scavone.
constexpr float wood1[4] = {1,2.777f,7.378f,15.377f};
constexpr float wood2[4] = {1,1.777f,2.378f,3.377f};
constexpr float wood_gain[4] = {.04f,.01f,.01f,.008f};
// Original hollow morph multipliers, not part of the STK presets.
constexpr float wood_hollow[4] = {.7f,2.3f,.6f,1.4f};
inline float Bark(float hz) {
    const float q=hz/7500.f;
    return 13.f*std::atan(.00076f*hz)+3.5f*std::atan(q*q);
}
}
inline int ModeCount(const ModelConfig& model) {
    return model.body==Body::Wood1 || model.body==Body::Wood2?4:model.body==Body::FreeBar?6:kModes;
}
inline float ContactForce(const Parameters& p, const ModelConfig& model) {
    return ((p.strength-.65f)/.85f)*model.force_coupling;
}
inline float UpperModeTaper(float hz) {
    if(hz<=kUpperModeTaperHz) return 1.f;
    if(hz>=kUpperModeLimitHz) return 0.f;
    return .5f+.5f*std::cos(kPi*(hz-kUpperModeTaperHz)/(kUpperModeLimitHz-kUpperModeTaperHz));
}
// p uses physical units from Core.Target(), not the recipe's normalized values.
// Frequencies/gains describe the mode bank, not FFT peaks after the exciter/DC filter.
inline void ResolveModes(const Parameters& p, const ModelConfig& model, ModalInfo (&out)[kModes]) {
    using namespace model_detail;
    const int count=ModeCount(model);
    const float* ratios=model.body==Body::Original?original_ratios:model.body==Body::Wood1?wood1:
        model.body==Body::Wood2?wood2:model.body==Body::FreeBar?bar_ratios:
        model.body==Body::String?string_ratios:skin_ratios;
    const float position_mix=model.position_enabled?UpperModeTaper(p.pitch*ratios[1]):1.f;
    const bool organic=static_cast<int>(model.body)>=3;
    float weights[kModes]={}, sum=0;
    for(int i=0;i<count;++i) {
        if(organic) {
            // Authored positive spectral balance, separate from analytic geometry.
            // Hollow brightens upper modal participation without new frequencies.
            const float denominator=model.body==Body::String?ratios[i]*ratios[i]:ratios[i];
            weights[i]=(1+.6f*p.hollow*(1-1/ratios[i]))/denominator;
        } else weights[i]=model.body==Body::Original?solid[i]+p.hollow*(hollow[i]-solid[i]):
            wood_gain[i]+p.hollow*(wood_gain[i]*wood_hollow[i]-wood_gain[i]);
        sum+=weights[i];
    }
    const float force=ContactForce(p,model);
    for(int i=0;i<kModes;++i) {
        if(i>=count) { out[i]={0,0,0}; continue; }
        const float ratio=ratios[i], hz=p.pitch*ratio;
        const float taper=i==0?1.f:UpperModeTaper(hz);
        const float impact=1+.75f*force*(1-1/ratio);
        float gain=weights[i]/sum*taper*impact;
        if(model.position_enabled) {
            float position_gain;
            if(model.body==Body::FreeBar) position_gain=PositionLut(bar_position[i],model.position);
            else if(model.body==Body::String) position_gain=std::sin(kPi*(i+1)*(.08f+.84f*model.position));
            else if(model.body==Body::Skin) position_gain=PositionLut(skin_position[i],model.position);
            else position_gain=std::cos(kPi*(i+1)*model.position);
            // Fade out the fundamental's position response as the first upper
            // mode fades out, so a position node cannot mute the last mode.
            if(i==0 && position_mix<1.f)
                position_gain=std::copysign(1.f+(std::fabs(position_gain)-1.f)*position_mix,position_gain);
            gain*=position_gain;
        }
        float relative;
        if(model.loss==Loss::Original) {
            const float loss=model.body==Body::Original?original_loss[i]:std::pow(ratio-1,1.2f);
            relative=1+(.25f+3.75f*p.warmth)*loss;
        } else if(model.loss==Loss::Quadratic) {
            const float mu=.05f+.90f*p.warmth;
            relative=1+mu*(ratio*ratio-1);
        } else if(model.loss==Loss::SkinRadiation) {
            // Authored radiation ordering only for circular skin; other bodies use
            // the explicitly documented gentle quadratic law (q=1).
            const float q=model.body==Body::Skin?skin_radiation[i]:1.f;
            relative=q+(.015f+.25f*p.warmth)*(ratio*ratio-1);
        } else if(model.loss==Loss::Linear) {
            // Warmth blends equal T60 into constant-Q loss; fundamental unchanged.
            relative=1+(.10f+.90f*p.warmth)*(ratio-1);
        } else {
            relative=std::exp((.02f+.18f*p.warmth)*(Bark(hz)-Bark(p.pitch)));
        }
        out[i]={hz,model.loss==Loss::SkinRadiation?std::fmin(2.f,std::fmax(.008f,p.decay/relative)):std::fmax(.008f,p.decay/relative),gain};
    }
}
}
