#include "Check.h"
using namespace Scenic;

static std::string Swap(std::string s, const std::string& from, const std::string& to)
{
    for (size_t p = 0; (p = s.find(from, p)) != std::string::npos; p += to.size()) s.replace(p, from.size(), to);
    return s;
}

int main()
{
    const std::string parts = ReadFile("parts.csv"), bolts = ReadFile("bolts.csv"), values = ReadFile("values.csv");
    Data d = RealData();
    CHECK(d.parts.size() == 6);
    CHECK(d.bolts.size() == 10);
    CHECK(d.values["piston_diam_mm"] == 54);
    CHECK_NEAR(d.values["disque_epaisseur_min_mm"], 21.8, 1e-12);
    CHECK(d.parts[4].blockedBy.size() == 4);
    CHECK(d.parts[1].requires_.size() == 1 && d.parts[1].requires_[0] == "support");
    CHECK(d.bolts[0].turnsWheel && !d.bolts[4].turnsWheel);

    // Fichier réenregistré par un Excel français.
    auto excel = [](const std::string& s) { return "\xEF\xBB\xBF" + Swap(Swap(Swap(s, ",", ";"), ".", ","), "\n", "\r\n") + ";;;\r\n"; };
    Data e; std::string err;
    CHECK(LoadData(excel(parts), excel(bolts), excel(values), e, err));
    CHECK_NEAR(e.values["frottement_neuf"], 0.40, 1e-12);
    CHECK(e.parts[1].nameFr == "Étrier");
    // Même chose en ANSI (Windows-1252).
    const std::string ansi = Swap(Swap(parts, "É", "\xC9"), "é", "\xE9");
    CHECK(LoadData(ansi, bolts, Swap(values, "é", "\xE9"), e, err));
    CHECK(e.parts[1].nameFr == "Étrier");

    auto bad = [&](const std::string& p, const std::string& b, const std::string& v, const std::string& expect) {
        Data o; std::string why;
        CHECK(!LoadData(p, b, v, o, why));
        if (why.find(expect) == std::string::npos) { std::cerr << "message : " << why << "\n"; CHECK(false); }
    };
    bad(parts, bolts, Swap(values, "54,mm,MR370 30A-8", "54,mm,"), "ligne 2");
    bad(parts, bolts, Swap(values, "280,mm", "28x0,mm"), "ligne 3");
    bad(Swap(parts, "roue|support,", "roue|suport,"), bolts, values, "ligne 7");
    bad(parts, Swap(bolts, "etrier_1,etrier", "etrier_1,etriers"), values, "ligne 6");
    bad(parts, Swap(bolts, "etrier_2", "etrier_1"), values, "ligne 7");
    bad(parts, Swap(bolts, "roue_1,roue,130", "roue_1,roue,0"), values, "ligne 2");
    bad(parts, bolts, Swap(values, "pression_max_bar", "pression"), "pression_max_bar");
    bad(parts, Swap(bolts, "roue_1,", "roue 1,"), values, "ligne 2");
    bad(parts, bolts.substr(0, bolts.find("etrier_1")), values, "etrier");
    bad(parts, Swap(bolts, "roue_1,roue,130,1", "roue_1,roue,130,oui"), values, "ligne 2");
    CHECK(LoadData(parts, Swap(bolts, "roue_1,roue,130,1", "roue_1,roue,130,VRAI"), values, e, err));
    CHECK(e.bolts[0].turnsWheel);
    bad("", bolts, values, "");
    return Done();
}
