#include "ScenicWheel.h"

#include <algorithm>

namespace Scenic
{
namespace
{
    // Choix de jeu, en part du couple nominal.
    const double kLoosensBelow = 0.80;
    const double kVibratesBelow = 0.40;
    const double kLostBelow = 0.10;
    const double kLossPerMeter = 0.10 / 1000;
    const double kVibratingLossPerMeter = 0.30 / 1000;
    const double kStepMeters = 1;
    const double kEps = 1e-9;
}

WheelHold GetWheelHold(const Assembly& a, Side side)
{
    if (a.Part(side, "roue").where == Where::Off) return WheelHold::Lost;
    double sum = 0, best = 0;
    int count = 0;
    for (const BoltDef& def : a.GetData().bolts)
    {
        if (def.partId != "roue") continue;
        const BoltState& bolt = a.Bolt(side, def.id);
        const double share = bolt.present && !bolt.broken ? std::min(1.0, bolt.torqueNm / def.torqueNm) : 0;
        sum += share;
        best = std::max(best, share);
        ++count;
    }
    if (best < kLostBelow - kEps) return WheelHold::Lost;
    const double mean = sum / count;
    return mean < kVibratesBelow - kEps ? WheelHold::Vibrating
         : mean < kLoosensBelow - kEps  ? WheelHold::Loosening
                                        : WheelHold::Ok;
}

WheelHold DriveWheel(Assembly& a, Side side, double meters)
{
    WheelHold hold = GetWheelHold(a, side);
    if (!(meters > 0) || a.IsLifted(side)) return hold; // à l'arrêt, une roue desserrée reste en place
    while (meters > 0 && hold != WheelHold::Lost)
    {
        const double step = std::min(meters, kStepMeters);
        meters -= step;
        const double loss = step * (hold == WheelHold::Vibrating ? kVibratingLossPerMeter : kLossPerMeter);
        bool changed = false;
        for (const BoltDef& def : a.GetData().bolts)
        {
            BoltState& bolt = a.Bolt(side, def.id);
            if (def.partId != "roue" || !(bolt.torqueNm > 0) || bolt.torqueNm / def.torqueNm >= kLoosensBelow - kEps) continue;
            bolt.torqueNm = std::max(0.0, bolt.torqueNm - loss * def.torqueNm);
            changed = true;
        }
        if (!changed) break;
        hold = GetWheelHold(a, side);
    }
    if (hold == WheelHold::Lost) a.LoseWheel(side);
    return hold;
}
}
