#pragma once

#include "ScenicData.h"

#include <array>
#include <optional>

namespace Scenic
{
    enum class Side { AVG, AVD }; // avant gauche, avant droit
    enum class Where { Mounted, Off };

    struct PartState
    {
        Where where = Where::Mounted;
        double wear = 0; // 0 neuf, 1 usé
    };

    struct BoltState
    {
        bool present = true;
        bool broken = false;
        double torqueNm = 0;
    };

    /** messageFr est vide en cas de succès, sinon il est destiné au joueur. */
    struct Result
    {
        bool ok;
        std::string messageFr;
    };

    /** Pièces et vis des deux côtés avant, et cric. */
    class SCENICCORE_API Assembly
    {
    public:
        explicit Assembly(const Data& data); // voiture sortie d'usine

        Result Remove(Side side, const std::string& part);
        Result Install(Side side, const std::string& part, double wear);
        Result SetTorque(Side side, const std::string& bolt, double nm);
        Result TakeBolt(Side side, const std::string& bolt);
        Result PutBolt(Side side, const std::string& bolt); // vis neuve, non serrée
        Result Lift(Side side, double speedMs);
        Result Lower();
        void LoseWheel(Side side);

        bool IsLifted(Side side) const;
        bool CanDrive() const;
        std::optional<Side> Lifted() const;
        void RestoreLifted(std::optional<Side> side); // réservé à la sauvegarde

        // Un identifiant inconnu donne un état neutre, sans effet sur la voiture.
        const PartState& Part(Side side, const std::string& id) const;
        PartState& Part(Side side, const std::string& id);
        const BoltState& Bolt(Side side, const std::string& id) const;
        BoltState& Bolt(Side side, const std::string& id);
        const Data& GetData() const { return data; }

    private:
        struct Corner
        {
            std::map<std::string, PartState> parts;
            std::map<std::string, BoltState> bolts;
        };

        Corner& At(Side side) { return corners[side == Side::AVG ? 0 : 1]; }
        const Corner& At(Side side) const { return corners[side == Side::AVG ? 0 : 1]; }
        const PartDef* FindPart(const std::string& id) const;
        const BoltDef* FindBolt(const std::string& id) const;
        bool Mounted(Side side, const std::string& id) const;
        std::string Name(const std::string& id) const;
        Result CheckAccess(Side side, const PartDef& part) const;
        Result CheckBolt(Side side, const BoltDef* bolt) const;

        Data data;
        std::array<Corner, 2> corners;
        std::optional<Side> lifted;
        PartState noPart;
        BoltState noBolt;
    };
}
