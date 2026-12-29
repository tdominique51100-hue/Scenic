#include "Check.h"
#include "ScenicWheel.h"
using namespace Scenic;

static Assembly WithShare(const Data& d, double share)
{
    Assembly a(d);
    for (const char* b : {"roue_1", "roue_2", "roue_3", "roue_4"}) a.Bolt(Side::AVG, b).torqueNm = 130 * share;
    return a;
}

int main()
{
    const Data d = RealData();
    for (double share : {0.8, 1.2})
    {
        Assembly a = WithShare(d, share);
        CHECK(DriveWheel(a, Side::AVG, 100000) == WheelHold::Ok);
        CHECK(a.Bolt(Side::AVG, "roue_1").torqueNm == 130 * share);
    }
    {
        Assembly a = WithShare(d, 0.79);
        bool loosening = false, vibrating = false; int m = 0;
        for (; m < 10000; ++m)
        {
            const WheelHold h = DriveWheel(a, Side::AVG, 1);
            loosening |= h == WheelHold::Loosening;
            vibrating |= h == WheelHold::Vibrating;
            if (vibrating) CHECK(h != WheelHold::Loosening);
            if (h == WheelHold::Lost) break;
        }
        CHECK(loosening && vibrating && m > 1000 && m < 10000);
        CHECK(a.Part(Side::AVG, "roue").where == Where::Off);
        CHECK(!a.Bolt(Side::AVG, "roue_1").present);
        CHECK(GetWheelHold(a, Side::AVG) == WheelHold::Lost);
        CHECK(GetWheelHold(a, Side::AVD) == WheelHold::Ok);
        // Un grand pas donne le même résultat qu'une suite de petits.
        Assembly b = WithShare(d, 0.79);
        DriveWheel(b, Side::AVG, m - 20);
        CHECK(GetWheelHold(b, Side::AVG) == WheelHold::Vibrating);
        CHECK(DriveWheel(b, Side::AVG, 40) == WheelHold::Lost);
    }
    {
        Assembly a(d);
        a.Bolt(Side::AVG, "roue_2") = {false, false, 0};
        CHECK(GetWheelHold(a, Side::AVG) == WheelHold::Loosening);
        CHECK(DriveWheel(a, Side::AVG, 100000) == WheelHold::Loosening);
        CHECK(a.Bolt(Side::AVG, "roue_1").torqueNm == 130);
    }
    {
        Assembly a = WithShare(d, 0.5);
        for (double m : {0.0, -5.0, std::nan("")}) DriveWheel(a, Side::AVG, m);
        CHECK(a.Bolt(Side::AVG, "roue_1").torqueNm == 65);
    }
    {
        // Vis desserrées : la roue reste en place à l'arrêt et sur le cric, pas en roulant.
        Assembly a = WithShare(d, 0);
        for (double m : {0.0, -5.0, std::nan("")}) DriveWheel(a, Side::AVG, m);
        CHECK(a.Part(Side::AVG, "roue").where == Where::Mounted);
        CHECK(a.Lift(Side::AVG, 0).ok);
        DriveWheel(a, Side::AVG, 1);
        CHECK(a.Part(Side::AVG, "roue").where == Where::Mounted && a.Bolt(Side::AVG, "roue_1").present);
        CHECK(a.Lower().ok);
        CHECK(DriveWheel(a, Side::AVG, 1) == WheelHold::Lost);
        CHECK(a.Part(Side::AVG, "roue").where == Where::Off);
    }
    {
        // Trop serrer trois vis ne remplace pas la quatrième.
        Assembly a = WithShare(d, 1.1);
        a.Bolt(Side::AVG, "roue_4") = {false, false, 0};
        CHECK(GetWheelHold(a, Side::AVG) == WheelHold::Loosening);
    }
    // Préserrage oublié : 30 Nm ne suffisent pas.
    CHECK(GetWheelHold(WithShare(d, 30.0 / 130), Side::AVG) == WheelHold::Vibrating);
    return Done();
}
