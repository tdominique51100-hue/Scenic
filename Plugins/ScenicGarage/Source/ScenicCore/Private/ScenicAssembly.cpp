#include "ScenicAssembly.h"

#include <cmath>

namespace Scenic
{
namespace
{
    const double kWheelTurnsAbove = 0.30; // part du couple nominal, roue en l'air
    const double kBreaksAbove = 1.50;
    const double kStoppedMs = 0.1;
    const double kEps = 1e-9;

    Result Ok() { return {true, ""}; }
    Result No(const std::string& why) { return {false, why}; }
}

Assembly::Assembly(const Data& d) : data(d)
{
    for (Corner& c : corners)
    {
        for (const PartDef& p : data.parts) c.parts[p.id] = PartState();
        for (const BoltDef& b : data.bolts) c.bolts[b.id].torqueNm = b.torqueNm;
    }
}

const PartDef* Assembly::FindPart(const std::string& id) const
{
    for (const PartDef& p : data.parts) if (p.id == id) return &p;
    return nullptr;
}

const BoltDef* Assembly::FindBolt(const std::string& id) const
{
    for (const BoltDef& b : data.bolts) if (b.id == id) return &b;
    return nullptr;
}

const PartState& Assembly::Part(Side side, const std::string& id) const
{
    const auto it = At(side).parts.find(id);
    return it == At(side).parts.end() ? noPart : it->second;
}

PartState& Assembly::Part(Side side, const std::string& id)
{
    const auto it = At(side).parts.find(id);
    return it == At(side).parts.end() ? (noPart = PartState()) : it->second;
}

const BoltState& Assembly::Bolt(Side side, const std::string& id) const
{
    const auto it = At(side).bolts.find(id);
    return it == At(side).bolts.end() ? noBolt : it->second;
}

BoltState& Assembly::Bolt(Side side, const std::string& id)
{
    const auto it = At(side).bolts.find(id);
    return it == At(side).bolts.end() ? (noBolt = BoltState()) : it->second;
}

bool Assembly::Mounted(Side side, const std::string& id) const { return Part(side, id).where == Where::Mounted; }

std::string Assembly::Name(const std::string& id) const
{
    const PartDef* p = FindPart(id);
    return p ? p->nameFr : id;
}

bool Assembly::IsLifted(Side side) const { return lifted == side; }

std::optional<Side> Assembly::Lifted() const { return lifted; }

void Assembly::RestoreLifted(std::optional<Side> side) { lifted = side; }

bool Assembly::CanDrive() const
{
    return !lifted && Mounted(Side::AVG, "roue") && Mounted(Side::AVD, "roue");
}

Result Assembly::CheckAccess(Side side, const PartDef& part) const
{
    if (part.needsLift && !IsLifted(side)) return No("Lever d'abord ce côté avec le cric");
    std::string names;
    for (const std::string& other : part.blockedBy)
        if (Mounted(side, other)) names += (names.empty() ? "" : ", ") + Name(other);
    return names.empty() ? Ok() : No("Retirer d'abord : " + names);
}

Result Assembly::Remove(Side side, const std::string& id)
{
    const PartDef* part = FindPart(id);
    if (!part) return No("Pièce inconnue");
    if (!Mounted(side, id)) return No("Pièce déjà retirée");
    const Result access = CheckAccess(side, *part);
    if (!access.ok) return access;
    int left = 0;
    for (const BoltDef& b : data.bolts) left += b.partId == id && Bolt(side, b.id).present;
    if (left) return No("Retirer d'abord les vis (" + std::to_string(left) + ")");
    Part(side, id).where = Where::Off;
    return Ok();
}

Result Assembly::Install(Side side, const std::string& id, double wear)
{
    const PartDef* part = FindPart(id);
    if (!part) return No("Pièce inconnue");
    if (Mounted(side, id)) return No("Pièce déjà montée");
    if (!(wear >= 0 && wear <= 1)) return No("Pièce inutilisable");
    const Result access = CheckAccess(side, *part);
    if (!access.ok) return access;
    for (const std::string& other : part->requires_)
        if (!Mounted(side, other)) return No("Monter d'abord : " + Name(other));
    Part(side, id) = {Where::Mounted, wear};
    return Ok();
}

Result Assembly::CheckBolt(Side side, const BoltDef* bolt) const
{
    if (!bolt) return No("Vis inconnue");
    if (!Mounted(side, bolt->partId)) return No("Monter d'abord : " + Name(bolt->partId));
    if (bolt->partId != "roue" && Mounted(side, "roue")) return No("Retirer d'abord : " + Name("roue"));
    return Ok();
}

Result Assembly::SetTorque(Side side, const std::string& id, double nm)
{
    const BoltDef* def = FindBolt(id);
    const Result access = CheckBolt(side, def);
    if (!access.ok) return access;
    BoltState& bolt = Bolt(side, id);
    if (!bolt.present) return No("Vis absente");
    if (bolt.broken) return No("Vis cassée : la remplacer");
    if (!std::isfinite(nm) || nm < 0) return No("Couple invalide");
    const double limit = def->torqueNm * kWheelTurnsAbove + kEps;
    if (def->turnsWheel && IsLifted(side) && (nm > limit || bolt.torqueNm > limit))
        return No("La roue tourne : reposer la voiture au sol");
    if (nm > def->torqueNm * kBreaksAbove + kEps)
    {
        bolt.broken = true;
        bolt.torqueNm = 0;
        return No("Trop serrée : la vis a cassé");
    }
    bolt.torqueNm = nm;
    return Ok();
}

Result Assembly::TakeBolt(Side side, const std::string& id)
{
    const Result access = CheckBolt(side, FindBolt(id));
    if (!access.ok) return access;
    BoltState& bolt = Bolt(side, id);
    if (!bolt.present) return No("Vis déjà retirée");
    if (bolt.torqueNm > 0) return No("Desserrer d'abord la vis");
    bolt = {false, false, 0};
    return Ok();
}

Result Assembly::PutBolt(Side side, const std::string& id)
{
    const Result access = CheckBolt(side, FindBolt(id));
    if (!access.ok) return access;
    BoltState& bolt = Bolt(side, id);
    if (bolt.present) return No("Vis déjà en place");
    bolt = {true, false, 0};
    return Ok();
}

Result Assembly::Lift(Side side, double speedMs)
{
    if (lifted) return No("Le cric est déjà en place");
    if (!(std::fabs(speedMs) <= kStoppedMs)) return No("Arrêter d'abord la voiture");
    lifted = side;
    return Ok();
}

Result Assembly::Lower()
{
    if (!lifted) return No("La voiture n'est pas levée");
    if (!Mounted(*lifted, "roue")) return No("Remonter d'abord la roue");
    bool held = false;
    for (const BoltDef& b : data.bolts)
    {
        const BoltState& s = Bolt(*lifted, b.id);
        held = held || (b.partId == "roue" && s.present && !s.broken);
    }
    if (!held) return No("Mettre d'abord au moins une vis à la roue");
    lifted.reset();
    return Ok();
}

void Assembly::LoseWheel(Side side)
{
    Part(side, "roue").where = Where::Off;
    for (const BoltDef& b : data.bolts)
        if (b.partId == "roue") Bolt(side, b.id) = {false, false, 0};
}
}
