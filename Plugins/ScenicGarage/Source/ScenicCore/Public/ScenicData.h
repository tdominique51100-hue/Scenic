#pragma once

#include <map>
#include <string>
#include <vector>

#ifdef SCENICCORE_API
#include "HAL/Platform.h" // compilé par Unreal : définit DLLEXPORT et DLLIMPORT
#else
#define SCENICCORE_API
#endif

namespace Scenic
{
    struct PartDef
    {
        std::string id, nameFr;
        std::vector<std::string> blockedBy; // pièces à retirer avant de toucher à celle-ci
        std::vector<std::string> requires_; // pièces à monter avant celle-ci
        bool needsLift = false;
    };

    struct BoltDef
    {
        std::string id, partId;
        double torqueNm = 0;
        bool turnsWheel = false; // roue en l'air, forcer sur cette vis fait tourner la roue
        std::string source;
    };

    /** Description d'un côté du train avant ; elle sert pour les deux côtés. */
    struct Data
    {
        std::vector<PartDef> parts;
        std::vector<BoltDef> bolts;
        std::map<std::string, double> values;
    };

    /** Lit le contenu des trois CSV. En échec, out est inchangé et error dit pourquoi. */
    SCENICCORE_API bool LoadData(const std::string& partsCsv, const std::string& boltsCsv,
                                 const std::string& valuesCsv, Data& out, std::string& error);
}
