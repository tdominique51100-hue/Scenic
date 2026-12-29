#pragma once
#include "ScenicData.h"
#include <cmath>
#include <fstream>
#include <iostream>
#include <sstream>

inline int gFailures = 0;
#define CHECK(c) do { if (!(c)) { ++gFailures; std::cerr << __FILE__ << ":" << __LINE__ << " ECHEC " #c "\n"; } } while (0)
#define CHECK_NEAR(a, b, tol) CHECK(std::fabs((a) - (b)) <= (tol))

inline std::string ReadFile(const std::string& name)
{
    std::ifstream f(std::string(DATA_DIR) + name, std::ios::binary);
    std::stringstream s;
    s << f.rdbuf();
    return s.str();
}

inline Scenic::Data RealData()
{
    Scenic::Data d;
    std::string error;
    CHECK(Scenic::LoadData(ReadFile("parts.csv"), ReadFile("bolts.csv"), ReadFile("values.csv"), d, error));
    if (!error.empty()) std::cerr << error << "\n";
    return d;
}

inline int Done() { return gFailures ? 1 : 0; }
