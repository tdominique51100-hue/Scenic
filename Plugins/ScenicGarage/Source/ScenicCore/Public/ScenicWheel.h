#pragma once

#include "ScenicAssembly.h"

namespace Scenic
{
    enum class WheelHold { Ok, Loosening, Vibrating, Lost };

    SCENICCORE_API WheelHold GetWheelHold(const Assembly& assembly, Side side);

    /** Fait rouler la roue : desserre ses vis mal serrées et la retire si elle n'est plus tenue.
        Sans effet à l'arrêt ou sur le cric. */
    SCENICCORE_API WheelHold DriveWheel(Assembly& assembly, Side side, double meters);
}
