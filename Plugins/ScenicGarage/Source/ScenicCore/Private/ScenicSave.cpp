#include "ScenicSave.h"

#include <cinttypes>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstring>

namespace Scenic
{
namespace
{
    const char* const kHeader = "scenic 1\n";

    std::string Hex(uint64_t v)
    {
        char buf[17];
        std::snprintf(buf, sizeof buf, "%016" PRIx64, v);
        return buf;
    }

    // Les nombres sont écrits bit à bit : exacts, et indépendants de la langue du système.
    std::string Number(double v)
    {
        uint64_t bits;
        std::memcpy(&bits, &v, sizeof bits);
        return Hex(bits);
    }

    bool ReadNumber(const std::string& s, double min, double max, double& out)
    {
        if (s.size() != 16) return false;
        uint64_t bits = 0;
        for (char c : s)
        {
            const int digit = c >= '0' && c <= '9' ? c - '0' : c >= 'a' && c <= 'f' ? c - 'a' + 10 : -1;
            if (digit < 0) return false;
            bits = bits << 4 | static_cast<uint64_t>(digit);
        }
        std::memcpy(&out, &bits, sizeof out);
        return out >= min && out <= max; // faux aussi pour NaN
    }

    std::string Checksum(const std::string& s) // FNV-1a
    {
        uint64_t h = 14695981039346656037ull;
        for (char c : s) h = (h ^ static_cast<unsigned char>(c)) * 1099511628211ull;
        return Hex(h);
    }

    const char* SideName(Side s) { return s == Side::AVG ? "AVG" : "AVD"; }

    bool ReadSide(const std::string& s, Side& out)
    {
        out = s == "AVD" ? Side::AVD : Side::AVG;
        return s == "AVG" || s == "AVD";
    }

    std::vector<std::string> Words(const std::string& line)
    {
        std::vector<std::string> out(1);
        for (char c : line)
        {
            if (c == ' ') out.emplace_back();
            else out.back() += c;
        }
        return out;
    }

    bool ReadLine(const std::vector<std::string>& w, Assembly& a, BrakeState& avg, BrakeState& avd)
    {
        if (w.size() == 2 && w[0] == "cric")
        {
            Side side = Side::AVG;
            if (w[1] == "-") { a.RestoreLifted(std::nullopt); return true; }
            if (!ReadSide(w[1], side)) return false;
            a.RestoreLifted(side);
            return true;
        }
        Side side;
        if (w.size() < 3 || !ReadSide(w[1], side)) return false;
        if (w[0] == "temp" && w.size() == 3) return ReadNumber(w[2], 20, 900, (side == Side::AVG ? avg : avd).tempC);
        if (w[0] == "piece" && w.size() == 5)
        {
            PartState& part = a.Part(side, w[2]);
            part.where = w[3] == "1" ? Where::Mounted : Where::Off;
            return ReadNumber(w[4], 0, 1, part.wear);
        }
        if (w[0] == "vis" && w.size() == 6)
        {
            BoltState& bolt = a.Bolt(side, w[2]);
            bolt.present = w[3] == "1";
            bolt.broken = w[4] == "1";
            return ReadNumber(w[5], 0, 10000, bolt.torqueNm);
        }
        return false;
    }
}

std::string Save(const Assembly& a, const BrakeState& avg, const BrakeState& avd)
{
    std::string s = kHeader;
    const std::optional<Side> lifted = a.Lifted();
    s += std::string("cric ") + (lifted ? SideName(*lifted) : "-") + "\n";
    for (Side side : {Side::AVG, Side::AVD})
    {
        const std::string name = SideName(side);
        s += "temp " + name + " " + Number((side == Side::AVG ? avg : avd).tempC) + "\n";
        for (const PartDef& p : a.GetData().parts)
        {
            const PartState& st = a.Part(side, p.id);
            s += "piece " + name + " " + p.id + (st.where == Where::Mounted ? " 1 " : " 0 ") + Number(st.wear) + "\n";
        }
        for (const BoltDef& b : a.GetData().bolts)
        {
            const BoltState& st = a.Bolt(side, b.id);
            s += "vis " + name + " " + b.id + (st.present ? " 1" : " 0") + (st.broken ? " 1 " : " 0 ") + Number(st.torqueNm) + "\n";
        }
    }
    return s + "fin " + Checksum(s) + "\n";
}

bool Load(const std::string& text, Assembly& assembly, BrakeState& avg, BrakeState& avd, std::string& error)
{
    error.clear();
    const std::string header = kHeader;
    const size_t end = text.rfind("fin ");
    if (text.compare(0, header.size(), header) != 0 || end == std::string::npos ||
        text.substr(end) != "fin " + Checksum(text.substr(0, end)) + "\n")
    {
        error = "Sauvegarde illisible ou abîmée";
        return false;
    }
    // Départ d'une voiture d'usine : une pièce ajoutée au jeu depuis la sauvegarde est montée et neuve.
    Assembly a(assembly.GetData());
    BrakeState l, r;
    for (size_t from = header.size(); from < end;)
    {
        const size_t to = text.find('\n', from);
        if (to == std::string::npos || !ReadLine(Words(text.substr(from, to - from)), a, l, r))
        {
            error = "Sauvegarde illisible ou abîmée";
            return false;
        }
        from = to + 1;
    }
    for (Side side : {Side::AVG, Side::AVD}) // une pièce retirée n'a pas de vis, même ajoutée au jeu depuis
        for (const BoltDef& b : a.GetData().bolts)
            if (a.Part(side, b.partId).where == Where::Off) a.Bolt(side, b.id) = {false, false, 0};
    assembly = a;
    avg = l;
    avd = r;
    return true;
}
}
