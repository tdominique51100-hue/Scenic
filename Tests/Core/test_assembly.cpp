#include "Check.h"
#include "ScenicAssembly.h"
#include <initializer_list>
#include <limits>
#include <random>
using namespace Scenic;

#define OK(r) do { const Result r_ = (r); if (!r_.ok) std::cerr << r_.messageFr << "\n"; CHECK(r_.ok); } while (0)
#define NO(r, text) do { const Result r_ = (r); CHECK(!r_.ok); if (r_.messageFr.find(text) == std::string::npos) { std::cerr << r_.messageFr << "\n"; CHECK(false); } } while (0)

static const char* kWheel[] = {"roue_1", "roue_2", "roue_3", "roue_4"};

static void Unbolt(Assembly& a, Side s, const std::string& part)
{
    for (const BoltDef& b : a.GetData().bolts)
    {
        if (b.partId != part || !a.Bolt(s, b.id).present) continue;
        if (!a.Bolt(s, b.id).broken) OK(a.SetTorque(s, b.id, 0));
        OK(a.TakeBolt(s, b.id));
    }
}
static void BoltUp(Assembly& a, Side s, const std::string& part, double share)
{
    for (const BoltDef& b : a.GetData().bolts)
        if (b.partId == part) { OK(a.PutBolt(s, b.id)); OK(a.SetTorque(s, b.id, b.torqueNm * share)); }
}

// Depuis n'importe quel état : démonte tout ce côté puis le remonte à neuf.
static void Rebuild(Assembly& a, Side s)
{
    if (a.IsLifted(s) && a.Part(s, "roue").where == Where::Mounted)
    {
        if (a.Bolt(s, "roue_1").broken) OK(a.TakeBolt(s, "roue_1"));
        if (!a.Bolt(s, "roue_1").present) OK(a.PutBolt(s, "roue_1"));
        OK(a.Lower());
    }
    if (a.Part(s, "roue").where == Where::Mounted)
        for (const char* b : kWheel)
            if (a.Bolt(s, b).present && !a.Bolt(s, b).broken) OK(a.SetTorque(s, b, 0));
    if (!a.IsLifted(s)) OK(a.Lift(s, 0));
    for (const char* p : {"roue", "etrier", "plaquette_int", "plaquette_ext", "support", "disque"})
        if (a.Part(s, p).where == Where::Mounted) { Unbolt(a, s, p); OK(a.Remove(s, p)); }
    for (const char* p : {"disque", "support", "plaquette_int", "plaquette_ext", "etrier"})
    {
        OK(a.Install(s, p, 0));
        BoltUp(a, s, p, 1);
    }
    OK(a.Install(s, "roue", 0));
    BoltUp(a, s, "roue", 30.0 / 130);
    OK(a.Lower());
    for (const char* b : kWheel) OK(a.SetTorque(s, b, 130));
}

int main()
{
    const Data d = RealData();
    for (Side s : {Side::AVG, Side::AVD})
    {
        Assembly a(d);
        CHECK(a.CanDrive());
        Rebuild(a, s);
        CHECK(a.CanDrive());
        for (const BoltDef& b : d.bolts) CHECK_NEAR(a.Bolt(s, b.id).torqueNm, b.torqueNm, 1e-9);
    }
    {
        Assembly a(d); const Side s = Side::AVG;
        NO(a.Remove(s, "roue"), "Lever");
        OK(a.Lift(s, 0));
        CHECK(!a.CanDrive());
        NO(a.Lift(Side::AVD, 0), "cric");
        NO(a.Remove(s, "etrier"), "Retirer d'abord : Roue");
        NO(a.SetTorque(s, "etrier_1", 0), "Roue");
        NO(a.SetTorque(s, "roue_1", 0), "tourne");   // vis encore bloquée, roue en l'air
        NO(a.Remove(s, "roue"), "vis");
        OK(a.Lower());
        for (const char* b : kWheel) OK(a.SetTorque(s, b, 0));
        OK(a.Lift(s, 0));
        NO(a.TakeBolt(s, "etrier_1"), "Roue");
        Unbolt(a, s, "roue");
        NO(a.Lower(), "vis");                         // roue posée mais sans vis
        OK(a.Remove(s, "roue"));
        NO(a.Remove(s, "roue"), "déjà");
        NO(a.Lower(), "roue");
        NO(a.PutBolt(s, "roue_1"), "Roue");
        Unbolt(a, s, "support");
        NO(a.Remove(s, "disque"), "Support");
        NO(a.Install(s, "roue", std::nan("")), "");
        OK(a.Install(s, "roue", 0));
        NO(a.Install(s, "roue", 0), "déjà");
        OK(a.PutBolt(s, "roue_1"));
        NO(a.PutBolt(s, "roue_1"), "déjà");
        NO(a.SetTorque(s, "roue_1", 130), "tourne");
        NO(a.SetTorque(s, "roue_1", 40), "tourne");
        OK(a.SetTorque(s, "roue_1", 30));
        OK(a.Lower());
        OK(a.SetTorque(s, "roue_1", 130));
        NO(a.SetTorque(s, "roue_1", 196), "cass");
        CHECK(a.Bolt(s, "roue_1").broken && a.Bolt(s, "roue_1").torqueNm == 0);
        NO(a.SetTorque(s, "roue_1", 10), "cass");
        OK(a.TakeBolt(s, "roue_1"));
        OK(a.PutBolt(s, "roue_1"));
        CHECK(!a.Bolt(s, "roue_1").broken);
        for (double bad : {-1.0, std::nan(""), std::numeric_limits<double>::infinity()})
            NO(a.SetTorque(s, "roue_1", bad), "");
        NO(a.TakeBolt(Side::AVD, "roue_1"), "Desserrer");
    }
    {
        // Seule vis cassée : la roue n'est pas tenue.
        Assembly a(d); const Side s = Side::AVD;
        for (const char* b : {"roue_2", "roue_3", "roue_4"}) { OK(a.SetTorque(s, b, 0)); OK(a.TakeBolt(s, b)); }
        NO(a.SetTorque(s, "roue_1", 196), "cass");
        OK(a.Lift(s, 0));
        NO(a.Lower(), "vis");
    }
    {
        Assembly a(d);
        NO(a.Lift(Side::AVG, 1), "rrêt");
        NO(a.Lift(Side::AVG, -1), "rrêt");
        NO(a.Lift(Side::AVG, std::nan("")), "rrêt");
        a.LoseWheel(Side::AVG);
        CHECK(!a.CanDrive());
        CHECK(a.Part(Side::AVG, "roue").where == Where::Off && !a.Bolt(Side::AVG, "roue_3").present);
        NO(a.Install(Side::AVG, "roue", 0), "Lever");
        OK(a.Lift(Side::AVG, 0));
        Rebuild(a, Side::AVG);
        CHECK(a.CanDrive());
        NO(a.Lower(), "");
        NO(a.Remove(Side::AVG, "volant"), "inconnu");
        NO(a.PutBolt(Side::AVG, "volant"), "inconnu");
    }
    {
        // Jamais bloqué : après 10 000 actions au hasard, tout se remonte.
        std::mt19937 rng(1);
        Assembly a(d);
        auto pick = [&](size_t n) { return static_cast<size_t>(rng() % n); };
        int accepted = 0;
        for (int i = 0; i < 10000; ++i)
        {
            const Side s = pick(2) ? Side::AVG : Side::AVD;
            const std::string p = d.parts[pick(6)].id, b = d.bolts[pick(10)].id;
            const double torque[] = {0, 0, 0, 10, 30, 130, 200};
            Result r{false, ""};
            switch (pick(8))
            {
            case 0: r = a.Lift(s, 0); break;
            case 1: r = a.Lower(); break;
            case 2: r = a.Remove(s, p); break;
            case 3: r = a.Install(s, p, 0.5); break;
            case 4: r = a.PutBolt(s, b); break;
            case 5: case 6: r = a.TakeBolt(s, b); break;
            default: r = a.SetTorque(s, b, torque[pick(7)]); break;
            }
            CHECK(r.ok == r.messageFr.empty());
            accepted += r.ok;
            if (i % 97 == 0)
            {
                Assembly c = a;
                const Side first = c.IsLifted(Side::AVD) ? Side::AVD : Side::AVG;
                Rebuild(c, first);
                Rebuild(c, first == Side::AVG ? Side::AVD : Side::AVG);
                CHECK(c.CanDrive());
            }
        }
        CHECK(accepted > 1000);
    }
    return Done();
}
