# Pinpoint record

This page describes the stored record, the conversions, and the acceptance values. Names in backticks are Lean definitions. `lake build` proves those definitions. Decimal displays and binary64 ticks are checked by `scripts/float_ticks.py`.

## Fields

| Field | Type | Rule |
| --- | --- | --- |
| `tcb` | `TwoPart` | Required. Integer Julian day plus `fracNum / 10^fracExp` of a day. |
| `x`, `y`, `z` | `TcbMetres` | Required. TCB-compatible metres. |
| `vel` | `Option Vel` | Omitted means the velocity is unknown. A present zero is a real velocity. |
| `bundle` | `BundleId` | Required. A non-empty string. |
| `identity` | `Identity` | Required. One of the five constructors below. |
| `posCov` | `PosCov` | Required. Six components, in square metres. |
| `velCov` | `Option VelCov` | Present only together with a velocity. Six components, in square metres per second squared. |

`vel` is three `TcbMetresPerSecond` values. The covariance components are the independent entries `xx`, `yy`, `zz`, `xy`, `xz`, and `yz`. The covariance holds at the stored TCB. This package has no growth model.

`Identity` has five constructors.

| Constructor | Required data | Forbidden data |
| --- | --- | --- |
| `crust` | DOMES number and mark, both non-empty | body, target, source id, light-time role |
| `bodyGrid` | NAIF id | anchor, target, source id, light-time role |
| `comoving` | NAIF id | anchor, body, source id, light-time role |
| `star` | source id greater than 0, and a light-time role | anchor, body, target |
| `inertial` | none | anchor, body, target, source id, light-time role |

The light-time role is `emission` or `arrival`. The bundle names the star catalog. A Gaia `source_id` is the source id when that catalog is Gaia.

The civil-date check used by the leap table accepts any day from 1 to 31 in any month from 1 to 12. Gregorian month lengths stay with the bundle author.

## Constants

| Symbol | Value | Where it is fixed |
| --- | --- | --- |
| `L_B` | `1550519768 / 10^17` | IAU 2006 Resolution B3. `lBNum` and `lBDen`. |
| `T_0` | `2443144.5003725` | IAU 2006 Resolution B3. `t0Num` over `10^7`. |
| `TDB_0` | `-655 / 10^7` seconds | IAU 2006 Resolution B3. |
| TT minus TAI | `32184 / 1000` SI seconds | Defining offset of Terrestrial Time. `ttMinusTai`. |
| `L_G` | `6.969290134 * 10^-10` | IAU 2000 Resolution B1.9. A bundle constant. `tdbMinusTcb` leaves it unused. |
| `c` | `299792458` m/s | SI. `cSi`. |
| astronomical unit | `149597870700` m | IAU 2012 Resolution B2. `siAu`. |

`T_0` is 32.184 seconds after 1977-01-01 00:00 TT. Julian date 2443144.5 is that midnight. `L_G` is not applied on the path from UTC to TCB.

## Time conversion

For a day offset `N / D` from `T_0`,

```text
TDB - TCB = -L_B * (N / D) * 86400 + TDB_0
```

`tdbMinusTcb` multiplies `L_B` by the offset as its own product, then adds `TDB_0`. The result is a `TcbSeconds` value. `tcbMinusTdb` is the negation.

`rate_rearrangement` proves that on the rationals `(1 - L_B) * τ - τ` equals `-L_B * τ` for every integer numerator `τ`. The binary64 evaluation of the rearranged form is in the tick table below.

`dayOffsetFromT0` subtracts `T_0` from a `TwoPart` date. `plus10000` is `T_0` plus 10000 days, stored as day 2453144 and fraction `5003725 / 10^7`. `two_part_plus_10000_days` proves that this date is an offset of 10000 days.

## Length conversion

`scaleTdbMetres` converts a TDB-compatible length in metres.

```text
metres_TCB = metres_TDB * 10^17 / (10^17 - 1550519768)
```

`metresPerSecond` converts a TDB-compatible speed in kilometres per second by multiplying by 1000. The factor `1 - L_B` stays out of that product. `positionScaleAppliedToSpeed` is the rejected alternative. `velocity_scale_is_not_the_position_scale` proves the two results differ for 29.785 km/s.

`parse` stores the coordinates it is given. A TDB product is scaled before it reaches `parse`.

`lightTravel` multiplies a `TcbSeconds` value by `c` and returns `DisplayMetres`.

## Acceptance values

18237 is the number of days from 1977-01-01 00:00 TT to 2026-12-07 00:00 TT. That count is 49 years of 365 days, plus the 12 leap days of 1980 through 2024, plus the 340 days from 1 January to 7 December in the non-leap year 2026. The integer 18237 is also a day offset from `T_0`. Those two instants differ by 32.184 seconds, because `T_0` is 32.184 seconds after the 1977 midnight.

The offset from `T_0` to 2026-12-07 00:00 TT is 18236.9996275 days. `offsetCalendar` stores that ratio as `182369996275 / 10^7`. `midnight_versus_t0` proves that the two TCB-minus-TDB gaps differ by `L_B` times 32.184 seconds.

The speed 29785 m/s in this table is a round figure. It is not an ephemeris velocity. `oneDayPositionScaleDrift` uses the same figure.

| Value | Exact display | Lean name |
| --- | --- | --- |
| TDB minus TCB at `T_0` plus 10000 days | -13.39655629552 s | `acceptance_10000` |
| TCB minus TDB at integer offset 18237 days | 24.431245763789824 s | `ahead_18237` |
| TCB minus TDB at 2026-12-07 00:00 TT | 24.43124526477054186688 s | `calendar_2026_12_07` |
| Difference of those two gaps | 0.00000049901928213312 s | `midnight_versus_t0` |
| Stored length of one SI astronomical unit, four decimals | 149597873019.5446 m | `stored_au_four_decimals` |
| That stored length, first digits | 149597873019.5445936755 m | `storedAu` |
| Gain of that scaling, four decimals | 2319.5446 m | `gain_four_decimals` |
| Stored 29.785 km/s | 29785 m/s | `velocity_is_29785` |
| One-day drift if the position scale is applied to 29785 m/s | 39.901448453136165984 m, and further digits follow | `one_day_drift_num` |
| Light-travel of the 18237-day gap | 7324303219.528638732347392 m | `light_travel_18237` |
| The 18237-day gap times 29785 m/s | 727684.65507447990784 m | `scripts/float_ticks.py` |

The four-decimal rows are past one half. `stored_au_four_decimals` and `gain_four_decimals` prove `2 * remainder > denominator`. Truncation toward zero would leave 149597873019.5445 m and 2319.5445 m. `gain_and_stored_share_the_remainder` proves the two remainders match, because `10^17 = (10^17 - 1550519768) + 1550519768`.

## Binary64 ticks

`scripts/float_ticks.py` checks every row. The Julian date 2461381.5 is 2026-12-07 00:00 TT. The `c * t` value from J2000 uses 9836.5 days, which is 2461381.5 minus 2451545.0. The `c * t` value from `T_0` uses the calendar offset above.

| Quantity | Value |
| --- | --- |
| Tick of binary64 JD 2461381.5 | `2^-31` days, which is 0.000040233135223388671875 s |
| That tick times 29785 m/s | 1.198343932628631591796875 m |
| `c * t` from J2000 to that midnight | 254785695533308800 m, hex `0x1.c4971ebe0e8dcp+57` |
| Tick of that `c * t` | 32 m |
| `c * t` from `T_0` to that midnight | 472376011237053931.728 m, hex `0x1.a38ddeaf8cd58p+58` |
| Tick of that `c * t` | 64 m |
| Tick of a binary64 fraction of a day at one half, times 29785 m/s | 0.0000002857074576922968844883143901824951171875 m |

The rearranged form `(1 - L_B) * τ + TDB_0 - τ` in binary64, minus the exact TDB-minus-TCB rational, has these sizes at 29785 m/s. A positive millimetre value means the binary64 result is greater than the exact rational.

| Day offset | Error |
| --- | --- |
| 10000 | 1.111529 mm |
| 18237 | -1.192686 mm |
| 365250 | -17.532986 mm |

365250 days is 1000 Julian years of 365.25 days. The script also checks the hex of each binary64 result.

## Parser

`parse` reads a `Raw` value. Rejection runs in this order.

1. Missing bundle, or a bundle string that is empty. Error `missingBundle`.
2. Fraction below 0 or at least 1. Error `badFraction`.
3. A coordinate denominator of 0 or less. Error `badCoordinate`.
4. A present velocity with a denominator of 0 or less. Error `badVelocity`.
5. A velocity covariance with no velocity. Error `velocityCovWithoutVelocity`.
6. The identity rules in the fields table. Within a kind, a forbidden id is reported before a missing required id, except for `crust`, which reports a missing or empty anchor first.
7. A missing position covariance. Error `missingPosCov`.

For `inertial`, a body, target, source id, or light-time role is reported before an anchor. For `star`, a source id of 0 is reported before a missing light-time role.

`ParseError.text` is one sentence for each error above. `parse_error_texts` checks five of those sentences.

`unknown_velocity_is_not_zero` and `present_zero_velocity` cover the velocity flag. `earth_is_not_the_barycenter` proves that NAIF 399 and NAIF 3 are different ids.

## Identifiers

| Body | NAIF id | Lean name |
| --- | --- | --- |
| Solar-system barycenter | 0 | `naifSsb` |
| Earth-Moon barycenter | 3 | `naifEarthMoonBarycenter` |
| Moon | 301 | `naifMoon` |
| Earth | 399 | `naifEarth` |

A crust anchor is an IERS DOMES number plus the mark name. The mark selects the disk, the antenna reference point, or another physical point on that installation.

The following kilometre offset is an illustration, not a defining constant. The Earth GM is the WGS 84 value `3.986004418 × 10^14` m³/s². The lunar GM used here is `4.902800066 × 10^12` m³/s². The separation is 384400 km, a round figure, not an ephemeris state. The Earth center then lies 4670.684519 km from the Earth-Moon barycenter. The nearest kilometre is 4671. The ids 399 and 3 are what keep those centers apart. The script checks the digits.

## Leap seconds

`taiMinusUtc?` returns the table's TAI-minus-UTC value when the civil date is inside the table, inclusive of the first and last days. Otherwise it returns `none`.

`bulletinC72` is one such table. IERS Bulletin C 72 was issued in Paris on 6 July 2026. It sets UTC minus TAI to -37 seconds from 2017 January 1, 0h UTC, until further notice, and it introduces no leap second at the end of December 2026. The text is at <https://hpiers.obspm.fr/iers/bul/bulc/bulletinc.dat>. This table uses TAI minus UTC = 37 seconds from 2017-01-01 through 2026-12-31. That last day is the end of the interval the bulletin decided.

| Date | Result | Lean name |
| --- | --- | --- |
| 2016-12-31 | none | `bulletin_c72_rejects_2016_12_31` |
| 2026-12-31 | 37 | `bulletin_c72_covers_2026_12_31` |
| 2027-01-01 | none | `bulletin_c72_rejects_2027_01_01` |
| 2026-13-01 | none | `bulletin_c72_rejects_month_13` |

A UTC timestamp becomes TAI by this table. Terrestrial Time is that TAI plus `ttMinusTai`. The periodic series from Terrestrial Time to TDB is not in this package.

## Simple constructor

`pinpoint` builds one record from a time, a place, and a bundle. The bundle argument defaults to `referenceBundle`. [EXAMPLES.md](EXAMPLES.md) is the worked path for each place.

The time is one of three forms.

| Form | Lean constructor | What it means |
| --- | --- | --- |
| Civil UTC | `When.civilUtc` | A Gregorian date and a clock. Years 1 through 9999. |
| TT | `When.tt` | A two-part Julian date on the TT scale. |
| TCB | `When.tcb` | A two-part Julian date already on the TCB scale. It is stored as given. |

`gregorianOk` checks the month length, including the Gregorian leap day. `CivilDate.valid` does not. A date such as 2026-02-29 is `invalidCivilDate` before the leap table is consulted. A clock needs an hour from 0 to 23, a minute from 0 to 59, and a second in `[0, 60)`. This table has no leap second, so a second of 60 is rejected.

For civil UTC and for TT, the constructor solves the linear formula below and rounds the result. A caller who already holds a TCB two-part date does not pass through that rounding.

The place is one of four forms. The identity on the stored record is the right-hand column. `comoving` is not produced by `pinpoint`.

| Place | Stored identity | Where the metres come from |
| --- | --- | --- |
| `inertial` | `inertial` | The caller. Already TCB-compatible metres. |
| `crust` | `crust` | One recorded row for that DOMES mark at that TCB. |
| `body` | `bodyGrid` | One recorded row for that NAIF id, plus the caller's barycentric offset. |
| `star` | `star` | One recorded row for that source id and light-time role at that TCB. |

The body offset is three `TcbMetres` added componentwise in the barycentric frame. It is not a body-fixed vector. An offset of zero is the body center. `example_earth_offset` adds one metre to the Earth row.

Velocity is omitted. `posCov` is `PosCov.zeros`. That zero is an uncertainty of zero on each component. It is not an omitted covariance. `velCov` is omitted. A measured velocity or a covariance is a `parse` input, not a `pinpoint` input.

`SimpleError.text` and `CalendarError.text` are the sentences for a missing row, a civil date outside the leap table, a date that is not Gregorian, and an empty DOMES mark. A missing row does not start an integration. An empty mark is `ParseError.crustNeedsAnchor`, reported before the lookup.

## Linear TT and TCB

`calendar_2026_12_07` evaluates `tcbMinusTdb` at the day offset from `T_0` to 2026-12-07 00:00 TT. The simple constructor does not use that substitution. It solves `tdbMinusTcb` for the TCB Julian date, with the periodic TDB-minus-TT term set to zero, so the TDB reading is taken equal to the TT reading.

```text
JD_TCB = T_0 + (JD_TT - T_0 - TDB_0 / 86400) / (1 - L_B)
JD_TT  = T_0 + (1 - L_B) * (JD_TCB - T_0) + TDB_0 / 86400
```

`linear_round_trip` proves that the second equation recovers the TT Julian date of 2026-12-07 00:00:00 UTC before rounding. Under `bulletinC72` that UTC instant is 69.184 SI seconds after 00:00 TT, which is `8648 / 125` seconds. `event_tt_is_69_184_seconds` is that split. This is not the 00:00 TT instant used by `calendar_2026_12_07`. Those two instants differ by 69.184 seconds.

`quantizeJd` stores the solved TCB date as a `TwoPart` at `10^-18` day. The integer day is the floor. The fraction is the nearest multiple of `10^-18`. A tie rounds away from zero. Half of that quantum is `4.32 × 10^-14` seconds. `event_tcb_two_part` is the stored date of the UTC example: day `2461381`, fraction `501083509799957100 / 10^18`. `event_quantized_round_trip` proves that feeding that stored date back through the forward equation misses the original TT Julian date by less than `10^-12` seconds.

J2016.0 is the TT Julian date 2457389, which is 2016-01-01 12:00 TT. `star_epoch_tcb_two_part` is its quantized TCB. The leap table does not cover 2016, so that example is a TT input, not a civil UTC input.

## Bundle contract

One bundle id means the following external inputs match. The files stay outside this package. `Bundle` stores the id, a non-empty statement of each input, the leap-second table, and the recorded rows the examples look up. `reference_bundle_ok` checks that `referenceBundle` has those statements, that every row has a positive denominator, and that each lookup key occurs once.

- The axis realization, an ICRF release.
- The ephemeris file hash, its time argument, and its length unit.
- The publisher's statement relating `T_eph` to TDB.
- The Earth-orientation series and its file hash.
- The terrestrial-frame release.
- The solid-tide, ocean-loading, and pole-tide conventions.
- The planetary-orientation report.
- The star catalog.
- The leap-second table and its expiry.
- The name and version of the TDB-minus-TT software.
- `L_B`, `L_G`, `TDB_0`, `T_0`, the SI astronomical unit, `c`, and Earth's gravitational potential `W_0`.
- The tolerance the bundle claims.
- Any recorded body, crust, or star state the caller expects `pinpoint` to find. A state is one TCB and one barycentric triple. The package does not interpolate between rows.

The reference implementation of the periodic TDB-minus-TT series is SOFA `iauDtdb`, also published as ERFA `eraDtdb`. The bundle names the software and the version it actually used. `referenceBundle` sets that series to omitted and says so in `tdbMinusTt`.

`L_B`, `TDB_0`, `T_0`, the SI astronomical unit, and `c` in the reference bundle are the constants in this package. `L_G` stays unused, as in `tdbMinusTcb`. The reference bundle does not carry a value of `W_0`.

The library computes the linear time conversion, the `10^-18` day rounding, the identity, `scaleTdbMetres` when the row was built from a TDB-compatible length, and the componentwise barycentric offset. It looks up a recorded row.

The library does not compute an ephemeris state, an Earth orientation, a solid tide, a light-time iteration, a velocity, or a covariance. A missing row is an error.

## Reference bundle

`referenceBundle` has the id `reference-snapshot`. Its leap table is `bulletinC72`. It has four recorded inputs, all checked by `lake build` and by `scripts/reference_check.py`.

| Row | Key | Instant | Length |
| --- | --- | --- | --- |
| Earth center | NAIF 399 | TCB of 2026-12-07 00:00:00 UTC | `scaleTdbMetres` of the Horizons kilometres |
| GRAS crust | DOMES `10002M006`, mark `BRASS NAIL` | The same TCB | `scaleTdbMetres` of the Horizons site reduction |
| Inertial | none | The same TCB, supplied by the caller | `storedAu` on the x axis in the example |
| Sirius B | Gaia DR3 `2947050466531873024`, role `emission` | TCB of J2016.0 | Nearest SI metre of the catalog reduction. `scaleTdbMetres` is not applied. |

The GRAS catalog triple is a separate `SiteCatalog` value. Its components are `Frac` terrestrial metres, not `TcbMetres`. No function converts that `Frac` into a stored coordinate. `gras_barycentric_is_not_the_itrs_triple` proves the three stored components differ from the three catalog components. The catalog figures are the approximate ITRF metres in the IGS site log `gras.log` prepared 2023-07-13, labeled there as IGS2020.

The barycentric GRAS row is the Horizons geometric ICRF position of that site-log geodetic point. Horizons named ITRF93 as the pole and equator. The row applies no plate motion from the site-log epoch to 2026. The digits are the printed Horizons digits, not a millimetre survey.

DE441 body and crust kilometres are treated as TDB-compatible lengths and scaled. The Gaia row is a direction and a parallax in the ICRS, converted with the SI astronomical unit. That is a BCRS length, so it is not passed through `scaleTdbMetres`. The parallax uncertainty dominates that choice. [EXAMPLES.md](EXAMPLES.md) records the queries and the omission.

SPK id 1000036 is 1P/Halley in the Horizons small-body index. The reference bundle has no Halley row. The JPL solution that index points at has a data arc ending in 1994. A comet center uses the same `body` constructor once a bundle row exists for its NAIF id. The reference body row is Earth, which DE441 contains at the example instant.

## Outside this package

The ephemeris, the frame series, the catalogs, and the periodic TDB-minus-TT series stay in the files the bundle names. A pulsar arrival stays a constraint until an estimator named by the bundle emits a Pinpoint.

Orbit determination, GNSS processing, and a galactic mass model stay in those named files. Two-body integration, N-body propagation, and non-gravitational force models stay there too. The record is one checked snapshot. It does not advance a state to a later time.

Two readers of one bundle that pass the acceptance rows above agree on the unit, the time argument, the body, and the reported uncertainty. The remaining difference is the error of the named ephemeris, frame, and catalog.
