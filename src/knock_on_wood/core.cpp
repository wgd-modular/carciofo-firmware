#include "core.h"
#include <cmath>
#include <cstring>
namespace knock {
namespace {
constexpr float pi = 3.14159265358979323846f;
constexpr float min_pitch = 55.f;
constexpr float max_pitch = 14080.f; // P1 at 440 Hz, transposed by 5 V at 1 V/oct.
static_assert(max_pitch<kRate/2.f, "Fundamental must be below Nyquist");
float clamp(float x, float lo, float hi) { return !std::isfinite(x) ? lo : (x < lo ? lo : (x > hi ? hi : x)); }
uint32_t next(uint32_t& state) { state ^= state << 13; state ^= state >> 17; state ^= state << 5; return state; }
float frequency(float n) { return min_pitch * std::exp2(3.f*n); }
float duration(float n) { return .08f * std::exp(std::log(25.f)*n); }
int parameter(int pot) { return pot==0?0:pot==1?1:5; }
constexpr float motion=.008f, noon=.035f, candidate_motion=.06f;
constexpr float audio_edge=.05f, audio_quiet=.02f;
constexpr int audio_rearm_frames=kRate/1000;
constexpr int profile_select=4, velocity=5;
// Keep banks of up to eight patches on well-separated hues.
constexpr float profile_hit_hues[] = {
    0.f, 210.f, 120.f, 285.f, 45.f, 175.f, 330.f, 85.f,
    22.f, 230.f, 143.f, 263.f, 62.f, 192.f, 305.f, 103.f,
};
constexpr int debounce=8, chord_window=60, map_hold=600, reset_warn=1200, reset_hold=2400, map_timeout=15000;
}
void Core::Init(uint32_t seed, bool carciofo_cv) {
    carciofo_cv_=carciofo_cv;
    tuned_pitch_=-1;
    audio_velocity_=-1; pending_gain_=1.f;
    audio_armed_=false; audio_quiet_frames_=0;
    std::memset(voices_,0,sizeof voices_);
    std::memset(buttons_,0,sizeof buttons_);
    std::memset(occupied_,0,sizeof occupied_);
    model_=pending_model_=DefaultModel();
    physical_[0]=1.f/3; physical_[1]=.60f; physical_[2]=.5f;
    physical_[3]=std::log(.45f/.08f)/std::log(25.f);
    target_[0]=physical_[0]; target_[1]=.60f; target_[2]=(.65f-.15f)/.85f;
    target_[3]=.35f; target_[4]=.65f; target_[5]=physical_[3];
    for(int i=0;i<6;++i) smooth_[i]=target_[i];
    for(int i=0;i<4;++i) { previous_[i]=physical_[i]; moved_[i]=false; suppress_[i%2]=false; }
    position_target_=position_smooth_=model_.position;
    cv_[0]=cv_[1]=trigger_=0; hit_event_=ready_=armed_=false;
    random_=seed?seed:1; pending_seed_=serial_=guards_=faults_=steals_=0;
    frames_=0; control_ms_=0; startup_=control_frames_=led_hit_=led_profile_=led_accept_=led_reset_=0;
    led_hit_profile_=-1;
    current_=pending_voice_=-1; pending_follow_=true; low_frames_=-1; pending_={110,.6f,.65f,.35f,.65f,.45f};
    profile_cv_bin_=-1; profile_hold_=-1; bank_count_=0; profile_=-1; ResetCv(); mapping_input_=1;
    candidate_=-1; candidate_peak_=0; routing_=0; gesture_=0; hold_[0]=hold_[1]=chord_ms_=mapping_ms_=0;
    chord_=mapping_hold_=false;
    dc_.Init(kRate);
}
void Core::Seed(uint32_t seed) { random_=seed?seed:1; }
bool Core::SetModelParameter(int field,float value) {
    if(!SetModelField(model_,field,value)) return false;
    if(field==3) { position_target_=position_smooth_=value; previous_[2]=physical_[2]; moved_[2]=false; }
    return true;
}
float Core::GetModelParameter(int field) const { return field==3?position_smooth_:ModelField(model_,field); }
bool Core::SetParameter(int index,float normalized) {
    if(index<0 || index>=6 || !std::isfinite(normalized) || normalized<0 || normalized>1) return false;
    target_[index]=smooth_[index]=normalized;
    for(int i=0;i<4;++i) if(i!=2 && parameter(i)==index) { previous_[i]=physical_[i]; moved_[i]=false; }
    return true;
}
float Core::ModeInfo(int field,int index) const {
    if(field<0 || field>2 || index<0 || index>=kModes) return 0;
    ModalInfo modes[kModes]; ResolveModes(Target(),TargetModel(),modes);
    return field==0?modes[index].hz:field==1?modes[index].t60:modes[index].gain;
}
bool Core::BankBegin(int count) {
    if(count!=0 && (count<8 || count>16)) return false;
    std::memset(occupied_,0,sizeof occupied_); bank_count_=count; profile_=-1; profile_cv_bin_=-1; return true;
}
bool Core::BankSlot(int index,const Profile& p) {
    if(index<0 || index>=bank_count_ || p.seed==0 || p.body>5 || p.loss>4 || p.exciter>4 || p.position_enabled>1) return false;
    for(float x:p.parameters) if(!std::isfinite(x) || x<0 || x>1) return false;
    if(!std::isfinite(p.position) || p.position<0 || p.position>1 || !std::isfinite(p.force_coupling) || p.force_coupling<0 || p.force_coupling>1) return false;
    bank_[index]=p; occupied_[index]=true; return true;
}
bool Core::BankStore(int index) {
    Profile p{};
    for(int i=0;i<6;++i) p.parameters[i]=target_[i];
    p.position=position_target_; p.force_coupling=model_.force_coupling; p.seed=random_;
    p.body=static_cast<uint8_t>(model_.body); p.loss=static_cast<uint8_t>(model_.loss); p.exciter=static_cast<uint8_t>(model_.exciter); p.position_enabled=model_.position_enabled;
    return BankSlot(index,p);
}
void Core::FreezeTails() { current_=-1; pending_follow_=false; } // pending hit and existing two voices retain their full snapshots
bool Core::Recall(int index) {
    if(index<0 || index>=bank_count_ || !occupied_[index]) return false;
    const Profile& p=bank_[index];
    for(int i=0;i<6;++i) target_[i]=smooth_[i]=p.parameters[i];
    if(tuned_pitch_>=0) target_[0]=smooth_[0]=tuned_pitch_;
    model_={static_cast<Body>(p.body),static_cast<Loss>(p.loss),static_cast<Exciter>(p.exciter),p.position,p.position_enabled!=0,p.force_coupling};
    position_target_=position_smooth_=p.position; Seed(p.seed); profile_=index; FreezeTails();
    for(int i=0;i<4;++i) { previous_[i]=physical_[i]; moved_[i]=false; }
    led_profile_=400; return true;
}
void Core::BankActivate() {
    for(int i=0;i<bank_count_;++i) if(Recall(i)) return;
    // Empty/no-bank loads use the factory sound and any live P1 tuning.
    for(int i=0;i<6;++i) target_[i]=smooth_[i]=i==0?1.f/3:i==1?.6f:i==2?(.65f-.15f)/.85f:i==3?.35f:i==4?.65f:std::log(.45f/.08f)/std::log(25.f);
    if(tuned_pitch_>=0) target_[0]=smooth_[0]=tuned_pitch_;
    model_=DefaultModel(); position_target_=position_smooth_=model_.position; Seed(1); profile_=-1; FreezeTails();
    for(int i=0;i<4;++i) { previous_[i]=physical_[i]; moved_[i]=false; }
}
void Core::NextProfile() {
    for(int offset=1;offset<=bank_count_;++offset) if(Recall((profile_+offset)%bank_count_)) return;
}
bool Core::Routing(int mode) {
    if(mode<0 || mode>2 || (mode==2 && !carciofo_cv_)) return false;
    if(mode!=routing_) {
        CancelGesture(); cv_[0]=0; profile_cv_bin_=-1;
        if(carciofo_cv_ && mode!=1) cv_[1]=clamp(cv_[1],0,kCarciofoCvMax);
        audio_armed_=false; audio_quiet_frames_=0; audio_velocity_=-1;
        // The preview can switch between CV1 special destinations supported by different routes.
        if((destination_[0]==profile_select && mode==2) || (destination_[0]==velocity && mode==1)) {
            if(destination_[1]==0) AssignCv(0,-1);
            else { AssignCv(0,0); amount_active_[0]=false; depth_[0]=1.f; }
        }
    }
    routing_=mode; armed_=false; low_frames_=-1; return true;
}
void Core::Trigger(float volts) { trigger_=clamp(volts,0,10); }
void Core::AudioSample(float sample) {
    if(routing_!=2) return;
    const float level=std::fabs(sample);
    if(level<=audio_quiet) {
        if(audio_quiet_frames_<audio_rearm_frames) ++audio_quiet_frames_;
        if(audio_quiet_frames_==audio_rearm_frames) audio_armed_=true;
        return;
    }
    audio_quiet_frames_=0;
    if(level<audio_edge) return;
    // A negative release disarms the detector too, suppressing its ringing.
    if(audio_armed_ && sample>=audio_edge)
        audio_velocity_=destination_[0]==velocity?cv_[0]/kCarciofoCvMax:1.f;
    audio_armed_=false;
}
void Core::Pot(int index,float value) {
    if(index<0 || index>=4 || !std::isfinite(value)) return;
    physical_[index]=clamp(value,0,1);
    if(!ready_) previous_[index]=physical_[index];
    else TrackPot(index);
}
void Core::Cv(int index,float volts) {
    if(index<0 || index>=2) return;
    if(carciofo_cv_ && routing_!=1) {
        cv_[index]=clamp(volts,0,kCarciofoCvMax);
        return;
    }
    const bool modulation=index==1 || routing_==1;
    cv_[index]=clamp(volts,modulation?-5.f:0,modulation?5.f:10.f);
}
void Core::SetButton(int index,bool pressed) { if(index>=0 && index<2) buttons_[index].raw=pressed; }
void Core::Hit() { hit_event_=true; }
void Core::CancelGesture() {
    gesture_=0; candidate_=-1; mapping_hold_=false; profile_hold_=-1;
    for(int i=0;i<4;++i) { previous_[i]=physical_[i]; moved_[i]=false; }
    for(int i=0;i<2;++i) { suppress_[i]=true; if(buttons_[i].stable || buttons_[i].raw) buttons_[i].armed=false; }
}
void Core::MappingStart(int input) {
    mapping_input_=input; profile_hold_=-1;
    gesture_=1; candidate_=-1; mapping_ms_=0; candidate_peak_=0;
    for(int i=0;i<4;++i) mapping_origin_[i]=physical_[i];
}
bool Core::CanMapCv(int input) const { return input==1 || routing_!=0; }
void Core::Gestures(bool pressed[2],bool released[2]) {
    if(gesture_==1) {
        const int input=mapping_input_, other=1-input;
        if(pressed[other]) { CancelGesture(); return; }
        if(pressed[input]) profile_hold_=0;
        if(profile_hold_>=0 && buttons_[input].stable) ++profile_hold_;
        if(released[input] && profile_hold_>=0) {
            const bool accept=profile_hold_>=map_hold;
            CancelGesture();
            if(accept) { AssignCv(input,input==0 && routing_==2?velocity:profile_select); led_accept_=400; }
        }
        return;
    }
    if(pressed[1] && hold_[0]<0) { hold_[0]=0; suppress_[0]=suppress_[1]=true; return; }
    for(int i=0;i<2;++i) {
        if(pressed[i]) { hold_[i]=0; suppress_[i]=false; }
        if(buttons_[i].stable && !suppress_[i]) ++hold_[i];
    }
    if(!chord_ && buttons_[0].stable && buttons_[1].stable && !suppress_[0] && !suppress_[1]) {
        chord_=true; chord_ms_=0; mapping_hold_=false;
    }
    if(chord_) {
        if(buttons_[0].stable && buttons_[1].stable) {
            ++chord_ms_;
            if(chord_ms_>=reset_warn && chord_ms_<reset_hold) gesture_=2;
            if(chord_ms_==reset_hold) {
                ResetCv(); gesture_=0; led_reset_=400;
                suppress_[0]=suppress_[1]=true;
                for(int i=0;i<4;++i) { previous_[i]=physical_[i]; moved_[i]=false; }
            }
        } else {
            gesture_=0; chord_=false; suppress_[0]=suppress_[1]=true;
        }
        return;
    }
    for(int input=0;input<2;++input) if(buttons_[input].stable && !suppress_[input] && hold_[input]>=map_hold && CanMapCv(input)) { mapping_hold_=true; mapping_input_=input; }
    if(released[0] && !suppress_[0]) {
        // Release-triggered B1 prevents any hit during skewed or cancelled chords.
        if(hold_[0]>=map_hold) { if(CanMapCv(0)) MappingStart(0); mapping_hold_=false; suppress_[0]=true; }
        else if(hold_[0]<chord_window) hold_[0]=-chord_window+hold_[0];
        else { Hit(); suppress_[0]=true; }
    }
    if(!buttons_[0].stable && hold_[0]<0 && ++hold_[0]==0 && !suppress_[0]) { Hit(); suppress_[0]=true; }
    if(released[1] && !suppress_[1]) {
        if(mapping_hold_) { MappingStart(1); mapping_hold_=false; }
        else NextProfile();
        suppress_[1]=true;
    }
}
void Core::Poll() {
    ++control_ms_;
    if(led_hit_>0) --led_hit_;
    if(led_profile_>0) --led_profile_;
    if(led_accept_>0) --led_accept_;
    if(led_reset_>0) --led_reset_;
    bool pressed[2]={false,false}, released[2]={false,false};
    for(int i=0;i<2;++i) {
        Button& b=buttons_[i];
        if(startup_==0) { b.candidate=b.stable=b.raw; b.armed=!b.raw; b.ticks=0; suppress_[i]=b.raw; }
        if(b.raw!=b.candidate) { b.candidate=b.raw; b.ticks=1; }
        else if(b.ticks<debounce) ++b.ticks;
        if(b.ticks==debounce && b.stable!=b.candidate) {
            b.stable=b.candidate;
            if(!b.stable) { released[i]=b.armed; b.armed=true; }
            else if(b.armed) { pressed[i]=true; }
        }
    }
    if(startup_<100) {
        for(int i=0;i<2;++i) if(buttons_[i].stable) suppress_[i]=true;
        ++startup_;
        if(startup_==100) { ready_=true; for(int i=0;i<4;++i) previous_[i]=physical_[i]; }
        return;
    }
    Gestures(pressed,released);
    SelectProfileCv();
    if(gesture_==1 && ++mapping_ms_>=map_timeout) CancelGesture();
    for(int i=0;i<4;++i) TrackPot(i);
    constexpr float a=.09516258196f;
    for(int i=0;i<6;++i) smooth_[i]+=(target_[i]-smooth_[i])*a;
    position_smooth_+=(position_target_-position_smooth_)*a;
}
void Core::TrackPot(int i) {
    if(gesture_==1) {
        if(profile_hold_>=0) return;
        if(candidate_<0 && std::fabs(physical_[i]-mapping_origin_[i])>=candidate_motion) { candidate_=i; candidate_peak_=std::fabs(physical_[i]-.5f); }
        if(candidate_==i) {
            candidate_peak_=std::fmax(candidate_peak_,std::fabs(physical_[i]-.5f));
            if(candidate_peak_>=candidate_motion && std::fabs(physical_[i]-.5f)<=noon) {
                AssignCv(mapping_input_,i); gesture_=0; led_accept_=400;
                for(int j=0;j<4;++j) { previous_[j]=physical_[j]; moved_[j]=false; }
            }
        }
        return; // old routing/depth and every base remain intact until acceptance
    }
    if(gesture_==2 || chord_) { previous_[i]=physical_[i]; return; }
    if(std::fabs(physical_[i]-previous_[i])<motion) return;
    previous_[i]=physical_[i]; moved_[i]=true;
    for(int input=0;input<2;++input) if(CanMapCv(input) && amount_active_[input] && destination_[input]==i) { depth_[input]=std::fabs(physical_[i]-.5f)<=noon?0:2*(physical_[i]-.5f); return; }
    if(i==2) { position_target_=physical_[i]; model_.position_enabled=true; }
    else {
        target_[parameter(i)]=physical_[i];
        if(i==0 && carciofo_cv_) tuned_pitch_=physical_[i];
    }
}
void Core::Step(int milliseconds) {
    if(milliseconds<0) return;
    if(milliseconds>10000) milliseconds=10000;
    for(int i=0;i<milliseconds;++i) { Poll(); for(int b=0;b<3;++b) Boundary(); }
}
Parameters Core::Target() const {
    float n[6]; for(int i=0;i<6;++i) n[i]=smooth_[i];
    float pitch_octaves=0;
    for(int input=0;input<2;++input) {
        if(!CanMapCv(input) || destination_[input]<0 || destination_[input]>=profile_select) continue;
        const int dest=destination_[input];
        if(dest==0) pitch_octaves+=cv_[input]*depth_[input];
        else if(dest!=2) n[parameter(dest)]=clamp(n[parameter(dest)]+cv_[input]/5.f*depth_[input],0,1);
    }
    return {clamp(frequency(n[0])*std::exp2(pitch_octaves),min_pitch,max_pitch),n[1],.15f+.85f*n[2],n[3],n[4],duration(n[5])};
}
ModelConfig Core::TargetModel() const {
    ModelConfig result=model_; result.position=position_smooth_;
    for(int input=0;input<2;++input) if(CanMapCv(input) && destination_[input]==2 && depth_[input]!=0 && cv_[input]!=0) {
        result.position=clamp(result.position+cv_[input]/5.f*depth_[input],0,1); result.position_enabled=true;
    }
    return result;
}
bool Core::GateEdge() {
    if(low_frames_>=0 && low_frames_<48) low_frames_+=kBlock;
    if(low_frames_>=48) armed_=true; // completed low intervals, including edge boundary
    const float trigger=routing_==0?cv_[0]:trigger_;
    if(trigger<=.6f) { if(low_frames_<0) low_frames_=0; }
    else low_frames_=-1;
    if(trigger<1.2f || !armed_) return false;
    armed_=false;
    return true;
}
void Core::Boundary() {
    SelectProfileCv();
    const bool gate=routing_!=2 && GateEdge();
    if(ready_ && (hit_event_ || gate || audio_velocity_>=0))
        RequestHit(audio_velocity_>=0?audio_velocity_:1.f);
    hit_event_=false;
    audio_velocity_=-1;
    if(current_>=0 && voices_[current_].active && voices_[current_].fade==0) {
        Voice& v=voices_[current_]; const Parameters t=Target();
        const Parameters before=v.params;
        const float ap=.06449301497f, ab=.01652854618f; // 16 frames / 5 and 20 ms
        v.params.pitch+=(t.pitch-v.params.pitch)*ap;
        v.params.hollow+=(t.hollow-v.params.hollow)*ab;
        v.params.warmth+=(t.warmth-v.params.warmth)*ab;
        v.params.decay+=(t.decay-v.params.decay)*ab;
        if(v.params.pitch!=before.pitch || v.params.hollow!=before.hollow ||
           v.params.warmth!=before.warmth || v.params.decay!=before.decay) Coefficients(v);
    }
}
void Core::RequestHit(float velocity) {
    Parameters p=Target();
    // Full velocity preserves the preset attack. At lower velocities, soften
    // toward the end of the current Softness range and scale the voice separately.
    const float gain=velocity>=1.f?1.f:.30f+.70f*velocity;
    p.softness+=.15f*(1.f-velocity)*(1.f-p.softness);
    const uint32_t seed=next(random_);
    ++serial_; led_hit_=50; led_hit_profile_=profile_;
    if(pending_voice_>=0) { pending_follow_=true; pending_=p; pending_gain_=gain; pending_seed_=seed; pending_model_=TargetModel(); return; }
    for(int i=0;i<2;++i) if(!voices_[i].active) { Start(i,p,seed,gain); current_=i; return; }
    const int oldest=(serial_-voices_[0].serial)>(serial_-voices_[1].serial)?0:1;
    voices_[oldest].fade=48; pending_voice_=oldest; pending_follow_=true; pending_=p; pending_gain_=gain; pending_seed_=seed; ++steals_;
    pending_model_=TargetModel();
    // Existing newest freezes at its last full parameter/coefficient snapshot.
    current_=-1;
}
void Core::Start(int index,const Parameters& p,uint32_t seed,float gain) {
    Start(index,p,seed,TargetModel(),gain);
}
void Core::Start(int index,const Parameters& p,uint32_t seed,const ModelConfig& model,float gain) {
    Voice& v=voices_[index]; std::memset(&v,0,sizeof v);
    v.params=p; v.model=model; v.active=true; v.serial=serial_; v.gain=gain;
    // A dimensionless force proxy, centred at the original default .65.
    // Greater force compresses contact slightly; Softness still spans >26:1.
    const float force_offset=ContactForce(p,model);
    const int contact=static_cast<int>(kRate*(.00015f+.00385f*p.softness)*(1-.30f*force_offset)+.5f);
    if(model.exciter==Exciter::FilteredImpulse) {
        // Original two one-pole lowpass sections driven by one unit impulse.
        // Fixed finite support and absolute-sum normalization; no sample asset.
        v.length=kExcitation;
        const float pole=std::exp(-4.f/contact), a=1-pole;
        float first=0, second=0, sum=0;
        for(int i=1;i<kExcitation-1;++i) {
            first=pole*first+(i==1?a:0);
            second=pole*second+a*first;
            v.excitation[i]=second; sum+=second;
        }
        const float gain=sum>1e-9f?p.strength/sum:0;
        for(int i=0;i<kExcitation;++i) v.excitation[i]*=gain;
        Coefficients(v);
        return;
    }
    if(static_cast<int>(model.exciter)>=2) {
        // Finite, authored organic contact proxies; no measured mallet/hand data.
        // Both signed noise and positive pulse are normalized by bounded sums.
        const float nominal=model.exciter==Exciter::Felt?.00035f+.00450f*p.softness:
            model.exciter==Exciter::WoodTip?.00012f+.00080f*p.softness:.00120f+.00360f*p.softness;
        int length=static_cast<int>(kRate*nominal*(1-.30f*force_offset)+.5f);
        if(length<4)length=4;
        if(length>kExcitation)length=kExcitation;
        v.length=length;
        const float beta=model.exciter==Exciter::Felt?0:model.exciter==Exciter::WoodTip?.015f:.08f+.12f*(1-p.softness);
        const float hp=std::exp(-2*pi*(model.exciter==Exciter::Hand?120:500)/kRate);
        const float lp=1-std::exp(-2*pi*(model.exciter==Exciter::Hand?3500:6000)/kRate);
        const float angle=pi/(length-1), c=std::cos(angle), s=std::sin(angle);
        float wx=1,wy=0,last=0,high=0,low=0,absolute=0,pulse_sum=0;
        // Pulse stored separately on the bounded stack; no allocation in audio.
        float pulse[kExcitation]={};
        for(int i=0;i<length;++i) {
            const float u=static_cast<float>(i)/(length-1), complement=1-u, product=u*complement;
            const bool endpoint=i==0 || i==length-1;
            pulse[i]=endpoint?0:model.exciter==Exciter::Felt?product*product*product:
                model.exciter==Exciter::WoodTip?wy:u*u*complement*complement*complement*complement;
            pulse_sum+=pulse[i];
            if(beta>0) {
                const float white=static_cast<float>(next(seed)>>8)*(2.f/16777215.f)-1.f;
                high=hp*(high+white-last);last=white;low+=lp*(high-low);
                v.excitation[i]=endpoint?0:low*product*product;
                absolute+=std::fabs(v.excitation[i]);
            }
            const float nx=wx*c-wy*s;wy=wx*s+wy*c;wx=nx;
        }
        const float pulse_gain=(1-beta)*p.strength/pulse_sum;
        const float noise_gain=absolute>1e-9f?beta*p.strength/absolute:0;
        for(int i=0;i<length;++i)v.excitation[i]=pulse_gain*pulse[i]+noise_gain*v.excitation[i];
        Coefficients(v);return;
    }
    const int noise=contact*2<kExcitation?contact*2:kExcitation;
    v.length=noise;
    const float hp=std::exp(-2*pi*500/kRate), lp=1-std::exp(-2*pi*6000/kRate);
    float last=0, high=0, low=0, absolute=0;
    const float theta=2*pi/(noise-1), c=std::cos(theta), s=std::sin(theta);
    float wx=1, wy=0;
    for(int i=0;i<noise;++i) {
        const float white=static_cast<float>(next(seed)>>8)*(2.f/16777215.f)-1.f;
        high=hp*(high+white-last); last=white; low+=lp*(high-low);
        // Exact zero endpoints, including recurrence rounding at the far end.
        v.excitation[i]=(i==0 || i==noise-1)?0:low*(.5f-.5f*wx);
        absolute+=std::fabs(v.excitation[i]);
        const float nx=wx*c-wy*s; wy=wx*s+wy*c; wx=nx;
    }
    const float noisegain=absolute>1e-9f?.03f*p.strength/absolute:0;
    for(int i=0;i<noise;++i) v.excitation[i]*=noisegain;
    const float ct=2*pi/(contact-1), cc=std::cos(ct), cs=std::sin(ct);
    wx=1; wy=0;
    float contact_sum=0;
    for(int i=0;i<contact;++i) {
        contact_sum+=(i==0 || i==contact-1)?0:1-wx;
        const float nx=wx*cc-wy*cs; wy=wx*cs+wy*cc; wx=nx;
    }
    // Discrete sum normalization preserves the 97:3 bounded excitation contract.
    const float contact_gain=.97f*p.strength/contact_sum;
    wx=1; wy=0;
    for(int i=0;i<contact;++i) {
        if(i>0 && i<contact-1) v.excitation[i]+=contact_gain*(1-wx);
        const float nx=wx*cc-wy*cs; wy=wx*cs+wy*cc; wx=nx;
    }
    Coefficients(v);
}
void Core::Coefficients(Voice& v) {
    ModalInfo modes[kModes]; ResolveModes(v.params,v.model,modes);
    for(int i=0;i<kModes;++i) {
        Mode& m=v.modes[i]; const float hz=modes[i].hz;
        m.weight=modes[i].gain;
        // An upper mode outside the band has zero output gain. Let an existing
        // tail decay so it can return when pitch falls. Leave fresh modes dormant.
        const bool inaudible=i>0 && hz>=kUpperModeLimitHz;
        if(hz==0 || (i==0 && hz>=kRate/2.f) || (inaudible && m.x==0 && m.y==0)) {
            m.x=m.y=0; m.c=m.s=0; m.radius=0; continue;
        }
        const float angle=2*pi*hz/kRate; m.c=std::cos(angle); m.s=std::sin(angle);
        const float t=modes[i].t60;
        m.radius=std::exp(-6.90775527898f/(kRate*t));
    }
}
float Core::Render(Voice& v) {
    if(!v.active) return 0;
    if(v.faulted) {
        const float out=v.last_output*static_cast<float>(--v.fade)/48.f;
        if(v.fade==0) v.active=false;
        return out;
    }
    const float input=v.position<v.length?v.excitation[v.position++]:0;
    float out=0, magnitude=0;
    for(int i=0;i<kModes;++i) {
        Mode& m=v.modes[i];
        if(m.radius==0) continue;
        const float x=(m.x*m.c-m.y*m.s)*m.radius+input;
        m.y=(m.x*m.s+m.y*m.c)*m.radius; m.x=x;
        if(!std::isfinite(x) || !std::isfinite(m.y) || std::fabs(x)>2 || std::fabs(m.y)>2) {
            ++faults_; std::memset(v.modes,0,sizeof v.modes); v.faulted=true; v.fade=47;
            return v.last_output*(47.f/48.f);
        }
        const float mag=std::fmax(std::fabs(x),std::fabs(m.y)); magnitude=std::fmax(magnitude,mag);
        if(mag<1e-20f) m.x=m.y=0;
        // Contact injects momentum (x); read displacement (y). Reading x here
        // fed the short contact straight through every mode at the same phase,
        // making a broadband electrical click before the resonant wooden attack.
        out+=m.y*m.weight;
    }
    if(v.position>=v.length && magnitude<1e-6f) ++v.quiet; else v.quiet=0;
    if(v.quiet>=960) { v.active=false; return 0; }
    if(v.fade>0) {
        out*=static_cast<float>(v.fade-1)/48.f;
        --v.fade;
        if(v.fade==0) v.active=false;
    }
    v.last_output=out*v.gain;
    return v.last_output;
}
float Core::Process() {
    if(frames_%kBlock==0) Boundary();
    float mix=Render(voices_[0])+Render(voices_[1]);
    if(pending_voice_>=0 && !voices_[pending_voice_].active) {
        const int slot=pending_voice_; pending_voice_=-1; Start(slot,pending_,pending_seed_,pending_model_,pending_gain_); current_=pending_follow_?slot:-1;
    }
    float out=dc_.Process(.35f*mix);
    if(!std::isfinite(out)) { ++faults_; dc_.Init(kRate); out=0; }
    if(std::fabs(out)>.95f) { ++guards_; out=clamp(out,-.95f,.95f); }
    ++frames_;
    if(++control_frames_>=48) { control_frames_=0; Poll(); }
    return out;
}
float Core::State(int f,int i) const {
    if(f==0) return gesture_;
    if(f==1) { const Parameters p=Target(); const float values[6]={p.pitch,p.softness,p.strength,p.hollow,p.warmth,p.decay}; return i>=0 && i<6?values[i]:0; }
    if(f==2) return i>=0 && i<4?physical_[i]:0;
    if(f==3) return i>=0 && i<4?moved_[i]:0;
    if(f==4) return i>=0 && i<4?(i==2?position_target_:target_[parameter(i)]):0;
    if(f==5) return i>=0 && i<2?cv_[i]:0;
    if(f==6) return armed_;
    if(f==7) return ready_;
    if(f==8) return int(voices_[0].active)+int(voices_[1].active);
    if(f==9) return serial_;
    if(f==10) return pending_voice_>=0;
    if(f==11) return guards_;
    if(f==12) return faults_;
    if(f==13) return current_;
    if(f>=14 && f<=18 && i>=0 && i<2) { const Parameters& p=voices_[i].params; return f==14?p.pitch:f==15?p.hollow:f==16?p.warmth:f==17?p.decay:p.strength; }
    if(f==19) return steals_;
    if(f==20) return Target().pitch;
    if(f==21) return sizeof(Core);
    if(f==22) {
        const int kind=static_cast<int>(State(31,0));
        if(kind==2) {
            if(i==0) return led_hit_profile_>=0?profile_hit_hues[led_hit_profile_]/360.f:0.f;
            if(i==1) return led_hit_profile_>=0?1.f:0.f;
            if(i==2) return .65f;
            return 0.f;
        }
        const bool flash=(400-(kind==3?led_profile_:kind==4?led_accept_:led_reset_))%200<90;
        if(i==0) return kind==6?0:kind==5?.78f:(kind==4 || kind==7)?.33f:.10f;
        if(i==1) return 1;
        if(i==2) return kind==6?(control_ms_%120<60?.65f:.04f):kind==5?(control_ms_%700<350?.45f:.12f):kind==3||kind==4||kind==7?(flash?.5f:.035f):.035f;
    }
    if(f==24) return static_cast<float>(frames_);
    if(f==25) return profile_;
    if(f==26) return destination_[1];
    if(f==27) return depth_[1];
    if(f==28) return amount_active_[1];
    if(f==29) return candidate_;
    if(f==30) return routing_;
    if(f==31) return gesture_==2?6:gesture_==1 || mapping_hold_?5:led_reset_>0?7:led_accept_>0?4:led_hit_>0?2:led_profile_>0?3:1;
    if(f==32) return bank_count_;
    if(f==33) return i>=0 && i<bank_count_?occupied_[i]:0;
    if(f==35) return destination_[0];
    if(f==36) return depth_[0];
    if(f==37) return amount_active_[0];
    if(f==38) return mapping_input_;
    if(f==39) return tuned_pitch_>=0;
    if(f==34) return TargetModel().position;
    return 0;
}
}

namespace knock {
void Core::ResetCv() {
    profile_cv_bin_=-1;
    destination_[0]=0; destination_[1]=3;
    depth_[0]=1; depth_[1]=carciofo_cv_?1.f:0.f;
    amount_active_[0]=amount_active_[1]=false;
}
void Core::AssignCv(int input,int destination) {
    profile_cv_bin_=-1;
    const int other=1-input;
    if(destination>=0 && destination_[other]==destination) {
        destination_[other]=-1; depth_[other]=0; amount_active_[other]=false;
    }
    destination_[input]=destination; depth_[input]=0; amount_active_[input]=destination>=0 && destination<4;
}
bool Core::PreviewCvInput(int input,int destination,float depth) {
    if(input<0 || input>1 || !CanMapCv(input) || destination<-1 || destination>velocity || !std::isfinite(depth) || depth<-1 || depth>1) return false;
    if((destination==profile_select && input==0 && routing_==2) || (destination==velocity && (input!=0 || routing_!=2))) return false;
    CancelGesture(); AssignCv(input,destination);
    depth_[input]=destination>=0 && destination<4?depth:0;
    if(destination>=0 && destination<4) physical_[destination]=.5f+.5f*depth;
    for(int i=0;i<4;++i) { previous_[i]=physical_[i]; moved_[i]=false; }
    led_accept_=400; return true;
}
void Core::SelectProfileCv() {
    int input=-1;
    for(int c=0;c<2;++c) if(CanMapCv(c) && destination_[c]==profile_select) input=c;
    if(input<0) return;
    int slots[16], count=0;
    for(int slot=0;slot<bank_count_;++slot) if(occupied_[slot]) slots[count++]=slot;
    if(count==0) { profile_cv_bin_=-1; return; }
    const bool unipolar=carciofo_cv_ && routing_!=1;
    const float minimum=unipolar?0.f:-5.f;
    const float maximum=unipolar?kCarciofoCvMax:5.f;
    const float volts=clamp(cv_[input],minimum,maximum)-minimum;
    const float width=(maximum-minimum)/count;
    if(profile_cv_bin_>=0 && profile_cv_bin_<count) {
        const float lower=profile_cv_bin_*width-.02f, upper=(profile_cv_bin_+1)*width+.02f;
        if(volts>=lower && volts<=upper) return;
    }
    const int bin=static_cast<int>(volts/width);
    const int selected=bin<count?bin:count-1;
    profile_cv_bin_=selected;
    if(profile_!=slots[selected]) Recall(slots[selected]);
}
void Core::PreviewCvReset() {
    CancelGesture(); ResetCv(); led_reset_=400;
}
bool Core::PreviewCv(int destination,float depth,bool active) {
    if(!active) { PreviewCvReset(); return true; }
    return PreviewCvInput(1,destination,depth);
}
}
