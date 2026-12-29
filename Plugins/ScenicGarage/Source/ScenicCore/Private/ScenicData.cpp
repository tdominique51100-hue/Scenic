#include "ScenicData.h"

#include <algorithm>
#include <set>

namespace Scenic
{
namespace
{
    struct Row { int line; std::vector<std::string> cells; };

    bool IsUtf8(const std::string& s)
    {
        for (size_t i = 0; i < s.size();)
        {
            const unsigned char c = static_cast<unsigned char>(s[i]);
            const size_t extra = c < 0x80 ? 0 : (c >> 5) == 6 ? 1 : (c >> 4) == 14 ? 2 : (c >> 3) == 30 ? 3 : 9;
            if (extra == 9 || i + extra >= s.size()) return false;
            for (size_t k = 1; k <= extra; ++k)
                if ((static_cast<unsigned char>(s[i + k]) >> 6) != 2) return false;
            i += extra + 1;
        }
        return true;
    }

    // Excel enregistre souvent ses CSV en ANSI : les accents français y sont sur un octet.
    std::string ToUtf8(const std::string& s)
    {
        if (IsUtf8(s)) return s;
        std::string out;
        for (char ch : s)
        {
            const unsigned char c = static_cast<unsigned char>(ch);
            if (c < 0x80) { out += ch; continue; }
            out += static_cast<char>(0xC0 | (c >> 6));
            out += static_cast<char>(0x80 | (c & 0x3F));
        }
        return out;
    }

    std::vector<std::string> Split(const std::string& s, char sep)
    {
        std::vector<std::string> out(1);
        for (char c : s)
        {
            if (c == sep) out.emplace_back();
            else out.back() += c;
        }
        for (std::string& cell : out)
        {
            const size_t a = cell.find_first_not_of(" \t\""), b = cell.find_last_not_of(" \t\"");
            cell = a == std::string::npos ? "" : cell.substr(a, b - a + 1);
        }
        return out;
    }

    std::vector<std::string> List(const std::string& s)
    {
        return s.empty() ? std::vector<std::string>() : Split(s, '|');
    }

    bool Fail(std::string& error, const char* file, int line, const std::string& why)
    {
        error = std::string(file) + ", ligne " + std::to_string(line) + " : " + why;
        return false;
    }

    bool ReadRows(const char* file, const std::string& raw, const std::vector<std::string>& header,
                  std::vector<Row>& rows, std::string& error)
    {
        std::string text = ToUtf8(raw);
        if (text.compare(0, 3, "\xEF\xBB\xBF") == 0) text.erase(0, 3);
        text.erase(std::remove(text.begin(), text.end(), '\r'), text.end());
        const char sep = text.substr(0, text.find('\n')).find(';') != std::string::npos ? ';' : ',';
        int line = 0;
        for (const std::string& l : Split(text, '\n'))
        {
            ++line;
            if (l.find_first_not_of(" ;,\t") == std::string::npos && line > 1) continue;
            std::vector<std::string> cells = Split(l, sep);
            while (cells.size() > header.size() && cells.back().empty()) cells.pop_back();
            if (line == 1)
            {
                if (cells != header) return Fail(error, file, line, "en-tête inattendu");
                continue;
            }
            if (cells.size() != header.size()) return Fail(error, file, line, "nombre de colonnes incorrect");
            if (cells[0].empty()) return Fail(error, file, line, "identifiant vide");
            if (cells[0].find(' ') != std::string::npos) return Fail(error, file, line, "espace interdit : " + cells[0]);
            for (const Row& r : rows)
                if (r.cells[0] == cells[0]) return Fail(error, file, line, "identifiant en double : " + cells[0]);
            rows.push_back({line, cells});
        }
        return true;
    }

    // Excel remplace parfois 1 et 0 par VRAI et FAUX.
    bool Flag(const std::string& s, bool& out)
    {
        out = s == "1" || s == "VRAI" || s == "TRUE";
        return out || s.empty() || s == "0" || s == "FAUX" || s == "FALSE";
    }

    // Lecture maison : strtod dépend de la langue du système. Accepte point ou virgule.
    bool PositiveNumber(const std::string& s, double& out)
    {
        double value = 0, scale = 1;
        bool digit = false, decimal = false;
        for (char c : s)
        {
            if (c >= '0' && c <= '9')
            {
                digit = true;
                value = value * 10 + (c - '0');
                if (decimal) scale *= 10;
            }
            else if ((c == '.' || c == ',') && !decimal) decimal = true;
            else return false;
        }
        out = value / scale;
        return digit && s.size() <= 15 && out > 0;
    }
}

bool LoadData(const std::string& partsCsv, const std::string& boltsCsv, const std::string& valuesCsv,
              Data& out, std::string& error)
{
    error.clear();
    Data d;
    std::vector<Row> parts, bolts, values;
    if (!ReadRows("parts.csv", partsCsv, {"id", "nameFr", "blockedBy", "requires", "needsLift"}, parts, error) ||
        !ReadRows("bolts.csv", boltsCsv, {"id", "partId", "torqueNm", "turnsWheel", "source"}, bolts, error) ||
        !ReadRows("values.csv", valuesCsv, {"id", "value", "unit", "source"}, values, error))
        return false;

    std::set<std::string> ids;
    for (const Row& r : parts) ids.insert(r.cells[0]);
    for (const Row& r : parts)
    {
        PartDef p;
        p.id = r.cells[0];
        p.nameFr = r.cells[1];
        p.blockedBy = List(r.cells[2]);
        p.requires_ = List(r.cells[3]);
        if (!Flag(r.cells[4], p.needsLift)) return Fail(error, "parts.csv", r.line, "0 ou 1 attendu : " + r.cells[4]);
        for (const auto* list : {&p.blockedBy, &p.requires_})
            for (const std::string& other : *list)
                if (!ids.count(other) || other == p.id) return Fail(error, "parts.csv", r.line, "pièce inconnue : " + other);
        d.parts.push_back(p);
    }
    for (const Row& r : bolts)
    {
        BoltDef b;
        b.id = r.cells[0];
        b.partId = r.cells[1];
        if (!Flag(r.cells[3], b.turnsWheel)) return Fail(error, "bolts.csv", r.line, "0 ou 1 attendu : " + r.cells[3]);
        b.source = r.cells[4];
        if (!ids.count(b.partId)) return Fail(error, "bolts.csv", r.line, "pièce inconnue : " + b.partId);
        if (!PositiveNumber(r.cells[2], b.torqueNm)) return Fail(error, "bolts.csv", r.line, "couple invalide : " + r.cells[2]);
        if (b.source.empty()) return Fail(error, "bolts.csv", r.line, "source manquante");
        d.bolts.push_back(b);
    }
    for (const Row& r : values)
    {
        if (!PositiveNumber(r.cells[1], d.values[r.cells[0]])) return Fail(error, "values.csv", r.line, "nombre invalide : " + r.cells[1]);
        if (r.cells[3].empty()) return Fail(error, "values.csv", r.line, "source manquante");
    }

    // Ce dont les règles ont besoin : mieux vaut le dire ici que planter en jeu.
    for (const char* id : {"roue", "etrier", "plaquette_int", "plaquette_ext", "support", "disque"})
        if (!ids.count(id)) { error = std::string("parts.csv : pièce manquante : ") + id; return false; }
    for (const char* id : {"roue", "etrier", "support"})
        if (std::none_of(d.bolts.begin(), d.bolts.end(), [&](const BoltDef& b) { return b.partId == id; }))
        {
            error = std::string("bolts.csv : aucune vis pour : ") + id;
            return false;
        }
    for (const char* id : {"piston_diam_mm", "rayon_efficace_mm", "pression_max_bar", "frottement_neuf",
                           "duree_plaquette_MJ", "duree_disque_metal_MJ"})
        if (!d.values.count(id)) { error = std::string("values.csv : valeur manquante : ") + id; return false; }

    out = d;
    return true;
}
}
