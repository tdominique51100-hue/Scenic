#include "ScenicBrake.h"

#include <algorithm>
#include <cmath>

namespace Scenic
{
namespace
{
    const double kPi = 3.14159265358979323846;
    const double kAmbientC = 20, kMaxC = 900;
    const double kHeatCapacityJPerK = 3000, kCoolingSeconds = 120;

    double Value(const Assembly& a, const char* id)
    {
        const auto it = a.GetData().values.find(id);
        return it == a.GetData().values.end() ? 0 : it->second;
    }

    double WorstPad(const Assembly& a, Side side)
    {
        return std::max(a.Part(side, "plaquette_int").wear, a.Part(side, "plaquette_ext").wear);
    }

    bool Held(const Assembly& a, Side side, const char* part)
    {
        for (const BoltDef& def : a.GetData().bolts)
        {
            const BoltState& bolt = a.Bolt(side, def.id);
            if (def.partId == part && bolt.present && !bolt.broken && bolt.torqueNm >= 0.10 * def.torqueNm) return true;
        }
        return false;
    }

    double WearFactor(double wear) { return wear >= 1 ? 0.45 : wear <= 0.7 ? 1 : 1 - (wear - 0.7); }

    double HeatFactor(double tempC)
    {
        return 1 - 0.5 * std::min(1.0, std::max(0.0, (tempC - 350) / 300));
    }
}

bool BrakeWorks(const Assembly& a, Side side)
{
    for (const char* part : {"etrier", "plaquette_int", "plaquette_ext", "support", "disque"})
        if (a.Part(side, part).where == Where::Off) return false;
    return Held(a, side, "etrier") && Held(a, side, "support");
}

double BrakeTorqueNm(const Assembly& a, Side side, const BrakeState& state, double pedal01)
{
    if (!(pedal01 > 0) || !BrakeWorks(a, side)) return 0;
    const double pistonM = Value(a, "piston_diam_mm") / 1000;
    const double pressurePa = Value(a, "pression_max_bar") * 1e5 * std::min(pedal01, 1.0);
    const double forceN = pressurePa * kPi * pistonM * pistonM / 4;
    return 2 * Value(a, "frottement_neuf") * forceN * Value(a, "rayon_efficace_mm") / 1000 *
           WearFactor(WorstPad(a, side)) * HeatFactor(state.tempC);
}

double StepBrake(Assembly& a, Side side, BrakeState& state, double pedal01, double wheelRadPerSec, double dt)
{
    const double torque = BrakeTorqueNm(a, side, state, pedal01);
    if (!(dt > 0) || !std::isfinite(dt) || !std::isfinite(wheelRadPerSec)) return torque;

    const double joules = torque * std::fabs(wheelRadPerSec) * dt;
    if (joules > 0)
    {
        if (WorstPad(a, side) >= 1)
        {
            double& disc = a.Part(side, "disque").wear;
            disc = std::min(1.0, disc + joules / 1e6 / Value(a, "duree_disque_metal_MJ"));
        }
        for (const char* pad : {"plaquette_int", "plaquette_ext"})
        {
            double& wear = a.Part(side, pad).wear;
            wear = std::min(1.0, wear + joules / 1e6 / Value(a, "duree_plaquette_MJ"));
        }
    }
    const double heated = state.tempC + joules / kHeatCapacityJPerK;
    state.tempC = std::min(kMaxC, std::max(kAmbientC, kAmbientC + (heated - kAmbientC) * std::exp(-dt / kCoolingSeconds)));
    return torque;
}

bool IsSquealing(const Assembly& a, Side side)
{
    for (const char* pad : {"plaquette_int", "plaquette_ext"})
        if (a.Part(side, pad).where == Where::Mounted && a.Part(side, pad).wear >= 0.90) return true;
    return false;
}
}
