#pragma once

#include "ScenicBrake.h"

namespace Scenic
{
    SCENICCORE_API std::string Save(const Assembly& assembly, const BrakeState& avg, const BrakeState& avd);

    /** En échec, l'état en cours est inchangé et error est destiné au joueur. */
    SCENICCORE_API bool Load(const std::string& text, Assembly& assembly, BrakeState& avg, BrakeState& avd,
                             std::string& error);
}
