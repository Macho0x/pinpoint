#!/usr/bin/env python3
"""Recompute the reference-bundle integers from the quoted digits.

The Lean theorems own the record and the linear clock. This script owns the
printed Horizons strings, the site-log metres, and the Gaia DR3 angles. It
reads no network and no ephemeris file. Run it from the repository root.
"""

from __future__ import annotations

import sys
from decimal import Decimal, ROUND_HALF_UP, getcontext
from fractions import Fraction
from pathlib import Path

LB_NUM = 1550519768
LB_DEN = 10**17
POS_DEN = LB_DEN - LB_NUM
T0 = Fraction(24431445003725, 10**7)
TDB0 = Fraction(-655, 10**7)
AU = 149597870700

# Horizons geometric ICRF kilometres at TDB 2026-12-07 00:01:09.184.
EARTH_KM = (
    "3.925098514110890E+07",
    "1.296412395493538E+08",
    "5.621093795614089E+07",
)
# Earth minus site, same request, SITE_COORD below.
SITE_REL_KM = (
    "-6.254657812549430E+02",
    "-4.574416277393895E+03",
    "-4.387613421241160E+03",
)
SITE_COORD = "6.9205750000,43.7547388889,1.3193"

EARTH_M = (
    (392509851411089, 10000),
    (648206197746769, 5000),
    (5621093795614089, 100000),
)
SITE_M = (
    (39251610606890154943, 1000000000),
    (25929162793126238779, 200000000),
    (1405383139239053279, 25000000),
)
ITRS_M = (
    Fraction("4581690.811"),
    Fraction("556114.972"),
    Fraction("4389360.88"),
)

EVENT_TCB = (2461381, 501083509799957100, 18)
STAR_TCB = (2457389, 220864544103474, 18)
EVENT_JD_TT = Fraction(3322865026081, 1350000)
SIRIUS = 2947050466531873024
SIRIUS_M = (-15444620981312344, 77386785696835201, -23706442928725344)
RA_DEG = "101.28662552099"
DEC_DEG = "-16.72093252602"
PLX_MAS = "374.4896"
E_PLX_MAS = "0.2313"


def sci(text: str) -> Fraction:
    sign = 1
    body = text.strip()
    if body[0] == "-":
        sign = -1
        body = body[1:]
    elif body[0] == "+":
        body = body[1:]
    mant, exp = body.upper().split("E")
    exp_i = int(exp)
    if "." in mant:
        whole, frac = mant.split(".")
        digits = int(whole + frac)
        scale = 10 ** len(frac)
    else:
        digits = int(mant)
        scale = 1
    return sign * Fraction(digits) * Fraction(10) ** exp_i / scale


def jd_noon(year: int, month: int, day: int) -> int:
    a = (14 - month) // 12
    yy = year + 4800 - a
    mm = month + 12 * a - 3
    return day + (153 * mm + 2) // 5 + 365 * yy + yy // 4 - yy // 100 + yy // 400 - 32045


def jd_midnight(year: int, month: int, day: int) -> Fraction:
    return Fraction(2 * jd_noon(year, month, day) - 1, 2)


def quantize(jd: Fraction, exp: int = 18) -> tuple[int, int, int, bool]:
    day = jd.numerator // jd.denominator
    den = jd.denominator
    rem = jd.numerator - day * den
    scale = 10**exp
    q, r = divmod(rem * scale, den)
    tie = 2 * r == den
    if 2 * r >= den:
        q += 1
    if q == scale:
        return day + 1, 0, exp, tie
    return day, q, exp, tie


def tcb_of_tt(jd_tt: Fraction) -> Fraction:
    one_minus = Fraction(POS_DEN, LB_DEN)
    tau = (jd_tt - T0 - TDB0 / 86400) / one_minus
    return T0 + tau


def tt_of_tcb(jd_tcb: Fraction) -> Fraction:
    one_minus = Fraction(POS_DEN, LB_DEN)
    return T0 + one_minus * (jd_tcb - T0) + TDB0 / 86400


def arctan(x: Decimal) -> Decimal:
    total = Decimal(0)
    term = x
    n = 1
    x2 = x * x
    limit = Decimal(10) ** (-80)
    while abs(term) > limit:
        total += term / Decimal(n)
        term = -term * x2
        n += 2
    return total


def sincos(theta: Decimal) -> tuple[Decimal, Decimal]:
    sine = Decimal(0)
    cosine = Decimal(0)
    limit = Decimal(10) ** (-70)
    term = theta
    k = 1
    while abs(term) > limit:
        sine += term
        term *= -theta * theta / Decimal((k + 1) * (k + 2))
        k += 2
    term = Decimal(1)
    k = 0
    while abs(term) > limit:
        cosine += term
        term *= -theta * theta / Decimal((k + 1) * (k + 2))
        k += 2
    return sine, cosine


def nearest(value: Decimal) -> int:
    if value >= 0:
        return int(value.to_integral_value(rounding=ROUND_HALF_UP))
    return -int((-value).to_integral_value(rounding=ROUND_HALF_UP))


def sirius_metres(prec: int) -> tuple[int, int, int]:
    getcontext().prec = prec
    pi = 4 * (4 * arctan(Decimal(1) / 5) - arctan(Decimal(1) / 239))
    ra = Decimal(RA_DEG) * pi / Decimal(180)
    dec = Decimal(DEC_DEG) * pi / Decimal(180)
    plx = Decimal(PLX_MAS)
    dist = (Decimal(1000) / plx) * (Decimal(648000) / pi) * Decimal(AU)
    sdec, cdec = sincos(dec)
    sra, cra = sincos(ra)
    return (
        nearest(dist * cdec * cra),
        nearest(dist * cdec * sra),
        nearest(dist * sdec),
    )


def lean_blob() -> str:
    root = Path(__file__).resolve().parents[1]
    parts = [(root / "Pinpoint.lean").read_text()]
    for path in (root / "Pinpoint").glob("*.lean"):
        parts.append(path.read_text())
    return "\n".join(parts)


def main() -> int:
    assert jd_noon(1977, 1, 1) == 2443145
    assert jd_noon(2000, 1, 1) == 2451545
    assert jd_noon(2016, 1, 1) == 2457389
    assert jd_noon(2026, 12, 7) == 2461382
    assert jd_midnight(2026, 12, 7) == Fraction(4922763, 2)

    jd_tt = jd_midnight(2026, 12, 7) + Fraction(69184, 1000) / 86400
    assert jd_tt == EVENT_JD_TT
    assert tt_of_tcb(tcb_of_tt(jd_tt)) == jd_tt
    day, frac, exp, tie = quantize(tcb_of_tt(jd_tt))
    assert (day, frac, exp) == EVENT_TCB
    assert tie is False
    stored = day + Fraction(frac, 10**exp)
    assert abs(tt_of_tcb(stored) - jd_tt) * 86400 < Fraction(1, 10**12)
    assert f"{float(jd_tt):.9f}" == "2461381.500800741"

    jd_star = Fraction(2457389, 1)
    sday, sfrac, sexp, stie = quantize(tcb_of_tt(jd_star))
    assert (sday, sfrac, sexp) == STAR_TCB
    assert stie is False
    stored_star = sday + Fraction(sfrac, 10**sexp)
    assert abs(tt_of_tcb(stored_star) - jd_star) * 86400 < Fraction(1, 10**12)

    offset = jd_tt - T0
    gap_tt = Fraction(LB_NUM) * offset * 86400 / LB_DEN - TDB0
    gap_solved = Fraction(LB_NUM) * (tcb_of_tt(jd_tt) - T0) * 86400 / LB_DEN - TDB0
    assert abs(gap_solved - gap_tt) < Fraction(1, 10**6)

    earth = [sci(item) * 1000 for item in EARTH_KM]
    assert [(item.numerator, item.denominator) for item in earth] == list(EARTH_M)
    rel = [sci(item) for item in SITE_REL_KM]
    site = [(e - r) * 1000 for e, r in zip((sci(item) for item in EARTH_KM), rel)]
    assert [(item.numerator, item.denominator) for item in site] == list(SITE_M)
    offset_km = sum((float(-r) ** 2 for r in rel)) ** 0.5
    assert 6350 < offset_km < 6400
    for got, cat in zip(site, ITRS_M):
        assert got != cat

    assert sirius_metres(100) == SIRIUS_M
    assert sirius_metres(80) == SIRIUS_M
    assert sirius_metres(120) == SIRIUS_M

    blob = lean_blob()
    for token in (
        "392509851411089",
        "648206197746769",
        "5621093795614089",
        "39251610606890154943",
        "25929162793126238779",
        "1405383139239053279",
        "501083509799957100",
        "220864544103474",
        "2947050466531873024",
        "-15444620981312344",
        "77386785696835201",
        "-23706442928725344",
        "4581690811",
        "BRASS NAIL",
        "reference-snapshot",
        str(SIRIUS),
    ):
        if token not in blob:
            raise SystemExit(f"missing from Lean sources: {token}")

    examples = (Path(__file__).resolve().parents[1] / "EXAMPLES.md").read_text()
    for token in (
        *EARTH_KM,
        *SITE_REL_KM,
        SITE_COORD,
        "ITRF93",
        RA_DEG,
        DEC_DEG,
        PLX_MAS,
        E_PLX_MAS,
        "10002M006",
        "4581690.811",
        "556114.972",
        "4389360.88",
        "BRASS NAIL",
    ):
        if token not in examples:
            raise SystemExit(f"missing from EXAMPLES.md: {token}")

    print("event TCB", EVENT_TCB[0], EVENT_TCB[1], "/", 10 ** EVENT_TCB[2])
    print("star TCB", STAR_TCB[0], STAR_TCB[1], "/", 10 ** STAR_TCB[2])
    print("site offset km", round(offset_km, 3))
    print("reference_check: ok")
    return 0


if __name__ == "__main__":
    sys.exit(main())
