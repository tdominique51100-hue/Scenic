#pragma once

#include "ScenicAssembly.h"

namespace Scenic
{
    struct BrakeState
    {
        double tempC = 20;
    };

    /** Toutes les pièces sont là, étrier et support tenus. */
    SCENICCORE_API bool BrakeWorks(const Assembly& assembly, Side side);

    /** Couple de freinage maximal de la roue pour cette pédale (0 à 1). */
    SCENICCORE_API double BrakeTorqueNm(const Assembly& assembly, Side side, const BrakeState& state, double pedal01);

    /** Avance d'un pas de temps : renvoie le couple, use les pièces et chauffe le disque. */
    SCENICCORE_API double StepBrake(Assembly& assembly, Side side, BrakeState& state, double pedal01,
                                    double wheelRadPerSec, double dt);

    SCENICCORE_API bool IsSquealing(const Assembly& assembly, Side side);
}
