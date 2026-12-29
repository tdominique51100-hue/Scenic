#include "Check.h"
#include "ScenicSave.h"
using namespace Scenic;

int main()
{
    const Data d = RealData();
    Assembly a(d); BrakeState l, r; l.tempC = 312.123456789;
    for (const char* b : {"roue_1", "roue_2", "roue_3", "roue_4"}) { a.SetTorque(Side::AVD, b, 0); }
    a.SetTorque(Side::AVG, "roue_2", 200); // cassée
    CHECK(a.Lift(Side::AVD, 0).ok);
    for (const char* b : {"roue_1", "roue_2", "roue_3", "roue_4"}) a.TakeBolt(Side::AVD, b);
    CHECK(a.Remove(Side::AVD, "roue").ok);
    for (const char* b : {"etrier_1", "etrier_2"}) { a.SetTorque(Side::AVD, b, 0); a.TakeBolt(Side::AVD, b); }
    CHECK(a.Remove(Side::AVD, "etrier").ok);
    // Une plaquette usée, retirée puis remontée, reste usée.
    a.Part(Side::AVD, "plaquette_int").wear = 0.8;
    CHECK(a.Remove(Side::AVD, "plaquette_int").ok);
    CHECK(a.Part(Side::AVD, "plaquette_int").wear == 0.8);
    CHECK(a.Install(Side::AVD, "plaquette_int", a.Part(Side::AVD, "plaquette_int").wear).ok);
    a.Part(Side::AVG, "disque").wear = 0.37;

    const std::string text = Save(a, l, r);
    Assembly b(d); BrakeState bl, br; std::string err;
    CHECK(Load(text, b, bl, br, err));
    CHECK(err.empty());
    CHECK(Save(b, bl, br) == text);
    CHECK(b.IsLifted(Side::AVD) && !b.IsLifted(Side::AVG));
    CHECK(b.Part(Side::AVD, "roue").where == Where::Off);
    CHECK(b.Bolt(Side::AVG, "roue_2").broken && !b.Bolt(Side::AVD, "etrier_1").present);
    CHECK(b.Part(Side::AVG, "disque").wear == 0.37 && b.Part(Side::AVD, "plaquette_int").wear == 0.8);
    CHECK(bl.tempC == 312.123456789 && br.tempC == 20);

    // Cric reposé : l'état chargé remplace bien l'ancien.
    CHECK(Load(Save(Assembly(d), {}, {}), b, bl, br, err));
    CHECK(b.CanDrive());

    const std::string before = Save(b, bl, br);
    auto refused = [&](const std::string& t) {
        const bool ok = Load(t, b, bl, br, err);
        CHECK(!ok && !err.empty());
    };
    for (size_t n = 0; n < text.size(); ++n) refused(text.substr(0, n));
    for (size_t n = 0; n < text.size(); ++n) { std::string t = text; t[n] = t[n] == '1' ? '0' : '1'; refused(t); }
    refused(text + "x");
    std::string v2 = text; v2.replace(0, 8, "scenic 2"); refused(v2);
    CHECK(Save(b, bl, br) == before);

    // Un ensemble ajouté plus tard au jeu ne doit pas invalider une ancienne sauvegarde.
    Data more = d; PartDef p; p.id = "amortisseur"; more.parts.push_back(p);
    BoltDef fifth = d.bolts[0]; fifth.id = "roue_5"; more.bolts.push_back(fifth);
    Assembly c(more);
    CHECK(Load(text, c, bl, br, err));
    CHECK(c.Part(Side::AVG, "amortisseur").where == Where::Mounted && c.Part(Side::AVG, "disque").wear == 0.37);
    CHECK(!c.Bolt(Side::AVD, "roue_5").present && c.Bolt(Side::AVG, "roue_5").present); // roue AVD retirée
    return Done();
}
