#include "Check.h"
#include "ScenicBrake.h"
#include <algorithm>
using namespace Scenic;

static double StopDistance(Assembly a)
{
    double v = 25, x = 0; const double dt = 0.01, r = 0.317;
    BrakeState l, rr;
    for (int i = 0; v > 0 && i < 100000; ++i)
    {
        const double t = StepBrake(a, Side::AVG, l, 1, v / r, dt) + StepBrake(a, Side::AVD, rr, 1, v / r, dt);
        v -= std::min(t / r + 3500, 13200.0) / 1500 * dt;
        x += std::max(v, 0.0) * dt;
    }
    return x;
}

int main()
{
    const Data d = RealData();
    const BrakeState cold;
    const char* parts[] = {"etrier", "plaquette_int", "plaquette_ext", "support", "disque"};
    {
        Assembly a(d);
        CHECK_NEAR(BrakeTorqueNm(a, Side::AVG, cold, 1), 1686, 17);
        CHECK_NEAR(BrakeTorqueNm(a, Side::AVG, cold, 0.5), 843, 9);
        CHECK(BrakeTorqueNm(a, Side::AVG, cold, 3) == BrakeTorqueNm(a, Side::AVG, cold, 1));
        CHECK(BrakeTorqueNm(a, Side::AVG, cold, -1) == 0);
        CHECK(BrakeTorqueNm(a, Side::AVG, cold, std::nan("")) == 0);
        const double cool = BrakeTorqueNm(a, Side::AVG, cold, 1);
        BrakeState hot; hot.tempC = 350; CHECK_NEAR(BrakeTorqueNm(a, Side::AVG, hot, 1), cool, 1e-6);
        hot.tempC = 500; CHECK_NEAR(BrakeTorqueNm(a, Side::AVG, hot, 1), cool * 0.75, 1e-6);
        hot.tempC = 800; CHECK_NEAR(BrakeTorqueNm(a, Side::AVG, hot, 1), cool * 0.5, 1e-6);
        a.Part(Side::AVG, "plaquette_int").wear = 0.7; CHECK_NEAR(BrakeTorqueNm(a, Side::AVG, cold, 1), cool, 1e-6);
        a.Part(Side::AVG, "plaquette_int").wear = 0.85; CHECK_NEAR(BrakeTorqueNm(a, Side::AVG, cold, 1), cool * 0.85, 1e-6);
        a.Part(Side::AVG, "plaquette_int").wear = 1; CHECK_NEAR(BrakeTorqueNm(a, Side::AVG, cold, 1), cool * 0.45, 1e-6);
    }
    for (const char* p : parts)
    {
        Assembly a(d);
        a.Part(Side::AVG, p).where = Where::Off;
        CHECK(!BrakeWorks(a, Side::AVG) && BrakeTorqueNm(a, Side::AVG, cold, 1) == 0);
        CHECK(BrakeWorks(a, Side::AVD) && BrakeTorqueNm(a, Side::AVD, cold, 1) > 1600);
    }
    for (const char* p : {"etrier", "support"})
    {
        Assembly a(d);
        a.Bolt(Side::AVG, std::string(p) + "_1").torqueNm = 0;
        CHECK(BrakeWorks(a, Side::AVG));
        a.Bolt(Side::AVG, std::string(p) + "_2").torqueNm = 1;
        CHECK(!BrakeWorks(a, Side::AVG));
    }
    {
        Assembly fresh(d), worn(d);
        for (Side s : {Side::AVG, Side::AVD}) for (const char* p : {"plaquette_int", "plaquette_ext"}) worn.Part(s, p).wear = 1;
        const double a = StopDistance(fresh), b = StopDistance(worn);
        std::cout << "arret depuis 90 km/h : " << a << " m neuf, " << b << " m au metal\n";
        CHECK(b >= 1.3 * a);
    }
    {
        Assembly a(d); BrakeState s;
        a.Part(Side::AVG, "plaquette_ext").wear = a.Part(Side::AVG, "plaquette_int").wear = 0.5;
        StepBrake(a, Side::AVG, s, 1, 80, 0.1);
        CHECK(a.Part(Side::AVG, "disque").wear == 0);
        CHECK(a.Part(Side::AVG, "plaquette_int").wear > 0.5 && s.tempC > 20);
        a.Part(Side::AVG, "plaquette_int").wear = 1;
        StepBrake(a, Side::AVG, s, 1, -80, 0.1); // marche arrière
        CHECK(a.Part(Side::AVG, "disque").wear > 0);
    }
    {
        Assembly a(d); BrakeState s; s.tempC = 200;
        for (double dt : {0.0, -1.0, std::nan("")}) StepBrake(a, Side::AVG, s, 1, 100, dt);
        StepBrake(a, Side::AVG, s, 1, std::nan(""), 0.1);
        CHECK(s.tempC <= 200 && s.tempC > 199);
        CHECK(a.Part(Side::AVG, "plaquette_int").wear == 0);
        for (int i = 0; i < 100000; ++i) StepBrake(a, Side::AVG, s, 1, 100, 1);
        CHECK(s.tempC >= 20 && s.tempC <= 900);
        CHECK(a.Part(Side::AVG, "plaquette_int").wear == 1 && a.Part(Side::AVG, "disque").wear == 1);
        for (int i = 0; i < 3600; ++i) StepBrake(a, Side::AVG, s, 0, 100, 1);
        CHECK_NEAR(s.tempC, 20, 0.1);
    }
    {
        Assembly a(d);
        a.Part(Side::AVG, "plaquette_ext").wear = 0.89; CHECK(!IsSquealing(a, Side::AVG));
        a.Part(Side::AVG, "plaquette_ext").wear = 0.90; CHECK(IsSquealing(a, Side::AVG));
        a.Part(Side::AVG, "plaquette_ext").where = Where::Off; CHECK(!IsSquealing(a, Side::AVG));
    }
    return Done();
}
