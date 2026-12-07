#!/usr/bin/env python3
"""Binary64 ticks for the Pinpoint record, and decimal displays of the Lean rationals.

The Lean theorems own the exact identities. This script checks the IEEE values and
the printed decimals. It reads no input. Run it from the repository root.
"""

from __future__ import annotations

import math
import sys
from decimal import Decimal

LB_NUM = 1550519768
LB_DEN = 10**17
POS_DEN = LB_DEN - LB_NUM
TDB0_NUM = -655
TDB0_DEN = 10**7
AU = 149597870700
C = 299792458
# Round figure used only to turn a time gap into metres. Not an ephemeris speed.
CIRCULAR_M_S = 29785


def dec_str(num: int, den: int) -> str:
    if den <= 0:
        raise SystemExit("denominator must be positive")
    sign = "-" if num < 0 else ""
    num = abs(num)
    whole, rem = divmod(num, den)
    digits: list[str] = []
    while rem:
        rem *= 10
        digit, rem = divmod(rem, den)
        digits.append(str(digit))
        if len(digits) > 80:
            raise SystemExit("decimal did not terminate")
    frac = "".join(digits) if digits else "0"
    return f"{sign}{whole}.{frac}"


def prefix(num: int, den: int, places: int) -> str:
    sign = "-" if num < 0 else ""
    num = abs(num)
    whole, rem = divmod(num, den)
    digits: list[str] = []
    for _ in range(places):
        rem *= 10
        digit, rem = divmod(rem, den)
        digits.append(str(digit))
    return f"{sign}{whole}.{''.join(digits)}"


def tdb_minus_tcb(day_num: int, day_den: int) -> tuple[int, int]:
    # Same arrangement as Pinpoint.tdbMinusTcb.
    num = -LB_NUM * day_num * 86400 * TDB0_DEN - 655 * LB_DEN * day_den
    den = LB_DEN * day_den * TDB0_DEN
    return num, den


def main() -> int:
    num, den = tdb_minus_tcb(10000, 1)
    assert dec_str(num, den) == "-13.39655629552"

    ahead = tdb_minus_tcb(18237, 1)
    assert dec_str(-ahead[0], ahead[1]) == "24.431245763789824"

    calendar = tdb_minus_tcb(182369996275, 10**7)
    assert dec_str(-calendar[0], calendar[1]) == "24.43124526477054186688"
    assert dec_str(182369996275, 10**7) == "18236.9996275"
    assert dec_str(24431445003725, 10**7) == "2443144.5003725"

    # Difference of those two TCB-minus-TDB values. Denominators are 10^17 and 10^24.
    gap_num = 2443124576378982400 * 10**7 - 24431245264770541866880000
    assert dec_str(gap_num, 10**24) == "0.00000049901928213312"
    assert LB_NUM * 32184 == 49901928213312

    stored_num = AU * LB_DEN
    stored_digits = prefix(stored_num, POS_DEN, 20)
    assert stored_digits.startswith("149597873019.5445936755")
    # Past one half. `stored_au_four_decimals` proves the quotient and that this is not a tie.
    n = stored_num * 10000
    q, r = divmod(n, POS_DEN)
    assert 2 * r > POS_DEN
    assert q + 1 == 1495978730195446
    assert f"{(q + 1) // 10000}.{(q + 1) % 10000:04d}" == "149597873019.5446"

    gain_n = AU * LB_NUM * 10000
    gq, gr = divmod(gain_n, POS_DEN)
    assert 2 * gr > POS_DEN
    assert gq + 1 == 23195446
    assert f"{(gq + 1) // 10000}.{(gq + 1) % 10000:04d}" == "2319.5446"

    assert dec_str(29785 * 1000, 1000) == "29785.0"
    drift = prefix(29785 * LB_NUM * 86400, POS_DEN, 18)
    assert drift == "39.901448453136165984"

    light = 2443124576378982400 * C
    assert dec_str(light, LB_DEN) == "7324303219.528638732347392"
    orbit = 2443124576378982400 * CIRCULAR_M_S
    assert dec_str(orbit, LB_DEN) == "727684.65507447990784"

    jd = 2461381.5
    assert float(jd).hex() == "0x1.2c762c0000000p+21"
    assert math.ulp(jd) == 2**-31
    tick_s = dec_str(86400, 2**31)
    tick_m = dec_str(86400 * CIRCULAR_M_S, 2**31)
    assert tick_s == "0.000040233135223388671875"
    assert tick_m == "1.198343932628631591796875"

    frac_m = dec_str(86400 * CIRCULAR_M_S, 2**53)
    assert frac_m == "0.0000002857074576922968844883143901824951171875"

    sec_j2000 = 9836 * 86400 + 43200  # 9836.5 days
    ct = sec_j2000 * C
    assert ct == 254785695533308800
    assert float(ct).hex() == "0x1.c4971ebe0e8dcp+57"
    assert math.ulp(float(ct)) == 32.0

    # Seconds from T_0 to 2026-12-07 00:00 TT, times c.
    sec_t0 = Decimal(182369996275) / Decimal(10**7) * Decimal(86400)
    ct0 = sec_t0 * Decimal(C)
    assert format(ct0, "f") == "472376011237053931.7280000"
    assert float(ct0).hex() == "0x1.a38ddeaf8cd58p+58"
    assert math.ulp(float(ct0)) == 64.0

    lb_f = float(Decimal(LB_NUM) / Decimal(LB_DEN))
    tdb0_f = float(Decimal(TDB0_NUM) / Decimal(TDB0_DEN))
    expected_hex = {
        10000: "-0x1.acb096c000000p+3",
        18237: "-0x1.86e6620000000p+4",
        365250: "-0x1.e94e908000000p+8",
    }
    expected_mm = {
        10000: "1.111529",
        18237: "-1.192686",
        365250: "-17.532986",
    }
    for days, hex_value in expected_hex.items():
        tau = days * 86400.0
        unstable = (1.0 - lb_f) * tau + tdb0_f - tau
        assert unstable.hex() == hex_value
        exact_num, exact_den = tdb_minus_tcb(days, 1)
        exact = Decimal(exact_num) / Decimal(exact_den)
        err_mm = (Decimal(unstable) - exact) * CIRCULAR_M_S * 1000
        assert f"{err_mm:.6f}" == expected_mm[days]

    # Illustration only. 384400 km is a round separation, not an ephemeris state.
    gm_earth = 398600441800000
    gm_moon = 4902800066000
    separation_m = 384400000
    off_num = separation_m * gm_moon
    off_den = gm_earth + gm_moon
    assert prefix(off_num, off_den * 1000, 6) == "4670.684519"
    km_den = off_den * 1000
    remainder = off_num % km_den
    nearest = off_num // km_den + (1 if remainder * 2 > km_den else 0)
    assert remainder * 2 > km_den
    assert nearest == 4671

    print("10000 d TDB-TCB s", dec_str(*tdb_minus_tcb(10000, 1)))
    print("18237 d TCB-TDB s", dec_str(-ahead[0], ahead[1]))
    print("2026-12-07 TCB-TDB s", dec_str(-calendar[0], calendar[1]))
    print("stored AU m", stored_digits[:24])
    print("JD 2461381.5 tick m", tick_m)
    print("ct from J2000 tick m", int(math.ulp(float(ct))))
    print("ct from T0 tick m", int(math.ulp(float(ct0))))
    print("fraction-of-a-day tick m", frac_m)
    print("float_ticks: ok")
    return 0


if __name__ == "__main__":
    sys.exit(main())
