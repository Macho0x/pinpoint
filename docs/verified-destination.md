# A Formally Verified Destination Record for Barycentric Coordinate Time

Pinpoint is a Lean 4 library for one fact a navigation program has to store: a single event in the barycentric frame. The event is a Barycentric Coordinate Time, three TCB-compatible metres, an identity, a bundle id, and a covariance. The library does not propagate that event. Orbits, Earth orientation, and light time stay in the external files the bundle names.

This note is about the software boundary. It is not an ephemeris paper. The type separation, the two-part date, and the checked constructor are the parts that are formal. The reference rows are frozen digits from named external products, checked by replaying the arithmetic, not by claiming a new reduction.

## 1. One snapshot

A caller who wants "the comet, next Tuesday" is asking for two different pieces of work. One is the coordinate of an event. The other is the dynamical model that carries a body from one event to another. Pinpoint keeps the first and refuses the second.

The stored record is the structure `Pinpoint`. The required fields are the two-part TCB date, three `TcbMetres` components, a `BundleId`, an `Identity`, and a `PosCov`. Velocity is optional. A velocity covariance is representable only together with a velocity. There is no growth model: the covariance is the covariance at the stored instant, and the package has no function that inflates it to a later time.

That split matches the way a flight program already treats an ephemeris. The ephemeris file is large, versioned, and replaced. The destination handed to a maneuver is small. Two programs that share a bundle id are agreeing to use the same ephemeris hash, the same Earth-orientation series, the same leap-second table, and the same statement of `L_B`. They are not agreeing that this repository recomputed any of those files. `SPEC.md` lists the inputs one bundle id covers. `Bundle.ok` checks that the reference bundle's statements are non-empty and that each lookup key occurs once.

The cost of the split is that a crust coordinate is only as good as the row the bundle author recorded. The gain is that a missing row stays an error. It does not become a silent integration.

## 2. Units that cannot be added

The bugs this record is built to prevent are not failures of astronomy. They are failures of a shared numeric type.

A TCB second and a TCB metre are different structures. `TcbSeconds` and `TcbMetres` each hold a rational, and the package defines no addition of one to the other. A display value, `c` times a TCB interval, has a third type, `DisplayMetres`. An SI second, the 32.184 second offset from TAI to Terrestrial Time, has a fourth type, `SiSeconds`. The civil-time path adds that SI offset to the leap-table seconds because both are SI seconds on the way to a TT Julian date. It does not add them to a coordinate.

The concrete collisions are in `SPEC.md` and are checked by `scripts/float_ticks.py`.

An offset of 18237 days from `T_0`, used as a TDB lookup key, differs from TCB by 24.431245763789824 seconds. At the round figure 29785 m/s that gap is about 727684.66 m. The same gap as light-travel distance is about 7.3243032195 × 10^9 m. A single metre type makes both multiplications type-check. The light-travel result is a legal `DisplayMetres` value. It is not a legal stored coordinate.

The length scale and the speed scale are also different. One SI astronomical unit of TDB-compatible length is stored as that length times `1 / (1 - L_B)`. The four-decimal display is 149597873019.5446 m, and `stored_au_four_decimals` proves the remainder is past one half. A speed is stored by multiplying kilometres per second by 1000 and leaving `L_B` out. `velocity_scale_is_not_the_position_scale` proves those two operations disagree on 29.785 km/s. Applying the position scale to that speed for one day moves the result by about 39.9 m. `one_day_drift_num` is the exact rational.

`L_B` is `1550519768 / 10^17`, from IAU 2006 Resolution B3, as fixed in this package. `T_0` is the Julian date 2443144.5003725. `TDB_0` is `-655 / 10^7` seconds. The package does not re-derive those constants. It keeps them as named rationals and uses them in one place.

## 3. The two-part date

A Julian date stored as a binary64 is already a coordinate error. The day count near 2.46 × 10^6 does not leave enough mantissa for a fraction of a day. `SPEC.md` records the measured ticks. A binary64 of `c` times the interval from J2000 to 2026-12-07 00:00 TT ticks by 32 m. From `T_0`, the same product ticks by 64 m. A binary64 fraction of a day, near one half, ticks by less than a micrometre at 29785 m/s, which is why the fraction is the dangerous one only when it shares a floating significand with the day.

`TwoPart` stores the day as an integer and the fraction as `fracNum / 10^fracExp`, with `0 ≤ fracNum < 10^fracExp`. A later digit in the day cannot change the fraction, because they are not digits of one floating value. `TwoPart.mk?` rejects a negative fraction and a fraction of at least one. `two_part_plus_10000_days` proves that the origin example, day 2453144 and fraction `5003725 / 10^7`, is exactly `T_0` plus 10000 days.

The simple constructor needs one more rounding, because the solved TCB Julian date is a rational whose denominator contains `10^17 - 1550519768`. That rational does not fit in a decimal two-part date exactly. `quantizeJd` rounds it to the nearest `10^-18` day. Ties round away from zero. Half of the quantum is 4.32 × 10^-14 seconds. `event_quantized_round_trip` proves that the rounded example, sent back through the forward linear formula, misses the TT date it came from by less than 10^-12 seconds.

The fraction exponent is part of the stored value, so two writings of the same instant can differ in representation. Lookup compares instants with `Frac.same` on the two rationals, not with structural equality of the exponents. A caller who passes a TCB date that is already a `TwoPart` does not get a second rounding. Only the civil and TT entries pass through `quantizeJd`.

## 4. Identities that cannot be built wrong

The identity is an inductive type, not a bundle of optional columns.

| Constructor | What it holds | What it cannot hold |
| --- | --- | --- |
| `crust` | A non-empty DOMES number and mark | A NAIF id, a source id, a light-time role |
| `bodyGrid` | A NAIF id | An anchor, a target, a source id, a light-time role |
| `comoving` | A NAIF target id | An anchor, a body, a source id, a light-time role |
| `star` | A source id greater than 0, and `emission` or `arrival` | An anchor, a body, a target |
| `inertial` | Nothing further | Any of those ids |

`parse` is the only reader of the external `Raw` record. Its rejection order is fixed in `SPEC.md`: bundle, fraction, coordinate denominators, velocity denominators, a covariance without a velocity, the identity rules, then the position covariance. Within a kind, a forbidden id is reported before a missing required id, except for `crust`, which reports an empty anchor first. `ParseError.text` is one sentence for each of those cases.

An omitted velocity is `none`. It is not the velocity zero. `unknown_velocity_is_not_zero` and `present_zero_velocity` are the two directions of that fact. `earth_is_not_the_barycenter` is the small theorem that NAIF 399 and NAIF 3 are different ids. The Earth center and the Earth-Moon barycenter are different destinations even when a caller has not yet supplied coordinates.

The simple constructor does not invent a fifth identity. `inertial`, `crust`, and `star` are stored as themselves. A NAIF body is stored as `bodyGrid`. The barycentric offset is not part of the identity. It is added to the recorded center and disappears into the three metres. `comoving` remains available to `parse` and is not produced by `pinpoint`, so a body-fixed target id and a barycentric offset are not two names for one operation.

## 5. The linear clock

The path from a civil UTC timestamp to a stored TCB date is short, and each step is named.

`gregorianOk` accepts a year from 1 through 9999 and a real Gregorian month length. Year 1900 is not a leap year. Year 2000 is. `CivilDate.valid`, the check used by the leap table itself, still accepts any day from 1 to 31. The simple constructor applies the stricter check first, so 2026-02-29 is an invalid civil date and not a leap-table miss. `example_not_a_gregorian_day` is that error.

`bulletinC72` is IERS Bulletin C 72, issued in Paris on 6 July 2026. TAI minus UTC is 37 seconds from 2017-01-01 through 2026-12-31. The bulletin introduces no leap second at the end of December 2026. A date outside that closed interval, including 2016-12-31 and 2027-01-01, returns no leap value. The simple constructor's message names the date and the table bounds. `example_outside_leap_table` is 2027-01-01.

TT is that TAI plus `32184 / 1000` SI seconds. For every UTC instant inside the bulletin, TT is therefore UTC plus 69.184 seconds. `event_tt_is_69_184_seconds` proves the split of 2026-12-07 00:00:00 UTC: the civil date is unchanged, and the TT seconds past midnight are `8648 / 125`.

The package formula, implemented by `tdbMinusTcb`, is the linear IAU relation used here:

```text
TDB - TCB = -L_B * (JD_TCB - T_0) * 86400 + TDB_0
```

The constructor needs the other direction. With the periodic TDB-minus-TT term set to zero, the TDB reading is taken equal to the TT reading, and the TCB Julian date is

```text
JD_TCB = T_0 + (JD_TT - T_0 - TDB_0 / 86400) / (1 - L_B)
```

`linear_round_trip` proves that the forward equation recovers that TT date exactly, before the decimal rounding. `event_tcb_two_part` is the rounded result: Julian day 2461381 and fraction `501083509799957100 / 10^18`.

This is not the quantity `calendar_2026_12_07` already proved. That theorem evaluates the forward gap at the offset of 2026-12-07 00:00 TT, which is 69.184 seconds earlier than the UTC midnight used by the examples. Substituting a TT offset for a TCB offset in the forward formula is a different approximation again. At the example instant those two linear gaps differ by less than a microsecond. The constructor uses the solved form. `scripts/reference_check.py` checks that the difference stays under 10^-6 seconds. Neither number includes the periodic term, whose amplitude is under about 2 ms. The reference bundle says that omission in `tdbMinusTt` and in `tolerance`.

The reverse reading is the same function run backwards. `timeReading` turns the stored two-part date into a TT Julian date and splits that date into a Gregorian day and SI seconds past midnight. For the UTC examples the split is 2026-12-07 and 69.184 seconds, within the 10^-12 second bound. For the star example it is 2016-01-01 and 43200 seconds, which is 12:00 TT, again within that bound.

## 6. The constructor and the four rows

`pinpoint when place` is the whole caller-facing function. The third argument defaults to `referenceBundle`. The function resolves the time, resolves the place, and then calls `parse`, so the identity rules are not reimplemented. It sets the velocity to omitted and the position covariance to zero. Those are decisions of the constructor, not discoveries about the measurement.

The four proved rows are the content of `EXAMPLES.md`.

The crust row is DOMES `10002M006`, mark `BRASS NAIL`, at the UTC example. The mark is the marker description in the IGS site log `gras.log` prepared on 2023-07-13. The string `A` is a different mark. `example_mark_is_exact` expects the missing-row error rather than a match. An empty mark never reaches the lookup. It is `crustNeedsAnchor`.

The site log also records an approximate ITRF position, labeled there as IGS2020: 4581690.811 m, 556114.972 m, and 4389360.88 m. Those numbers live in `SiteCatalog` as ordinary rationals. They are not `TcbMetres`. There is no conversion function. `gras_barycentric_is_not_the_itrs_triple` proves the stored components differ from the catalog components. The stored components are a Horizons reduction: the geometric ICRF state of Earth relative to the solar-system barycenter, minus the geometric ICRF state of Earth relative to the site-log geodetic point, at TDB 2026-12-07 00:01:09.184. Horizons named ITRF93 as the pole and equator of that geodetic center. No plate motion from the site-log date to 2026 is applied. The printed kilometres are scaled with `scaleTdbMetres` because a DE441 length is a TDB-compatible length. The extra printed digits are the digits Horizons returned for that request. They are not a claim of millimetre knowledge of the station.

The body row is the same Earth vector, without the site subtraction. The identity is `bodyGrid` of NAIF 399. `example_earth_offset` adds one metre to the stored x component. The added metre is already a `TcbMetres` value. The constructor does not interpret it as a body-fixed east or north component, because that interpretation needs the orientation the bundle did not apply.

The inertial row is `storedAu` on the x axis and zero on the other two, at the same civil instant. Nothing is looked up. The bundle id is still written, because the axes have to be named even when the metres came from the caller. A caller who holds TDB-compatible metres scales them before the call. The constructor will not guess.

The star row is Gaia DR3 source `2947050466531873024` at the catalog epoch J2016.0, role `emission`. The published values used here are right ascension 101.28662552099 degrees, declination -16.72093252602 degrees, and parallax 374.4896 mas, with a stated parallax uncertainty of 0.2313 mas. The rectangular position is the nearest SI metre of that direction at the distance implied by the central parallax, using the SI astronomical unit and the exact definition of the parsec. `scaleTdbMetres` is not applied. A catalog angle in the ICRS is not a DE441 kilometre. The parallax uncertainty is about 5.09 × 10^13 m. The `L_B` scale on the central distance is about 1.28 × 10^9 m. The light-travel time is about 8.71 years. The role records which event the bundle author assigned the vector to. The library stores the role and the vector. It does not iterate the light time, and it does not apply proper motion. Asking for that source at the 2026 civil instant returns `noStarState`.

SPK id 1000036 indexes 1P/Halley in the Horizons small-body search. The reference bundle does not include it. The solution that search returns was fit to observations through 1994. A comet center is the body constructor once a bundle contains a row at the requested TCB. Shipping an extrapolation past the data arc as a reference coordinate would hide the same kind of boundary the types are there to show.

## 7. What is proved, and what is not

`lake build` runs the Lean kernel on every theorem. Most of the numeric facts are `native_decide`: the kernel evaluates a Boolean. That is a proof of those particular values, not a quantified proof about every future date. The general facts are smaller and are marked as such. `rate_rearrangement` proves, for every integer numerator, that `(1 - L_B) * τ - τ` equals `-L_B * τ` on the rationals. The binary64 evaluation of the rearranged form is not that identity. The float script measures the gap.

The parser theorems cover a missing bundle, an empty bundle, a bad fraction, a bad coordinate, each forbidden identity combination, a missing position covariance, and a velocity covariance without a velocity. The constructor theorems cover the four round trips, the one-metre offset, the wrong star time, the unmatched mark, the date outside the leap table, the non-Gregorian day, and the empty mark. `reference_bundle_ok` covers the contract fields on the one shipped bundle.

Nothing in that list proves that DE441, Horizons, the IGS site log, or Gaia DR3 is correct. The Lean file stores the integers. `scripts/reference_check.py` recomputes them from the quoted Horizons strings and from the catalog angles, and it checks that the same integers appear in the Lean sources and in `EXAMPLES.md`. The script does not call the network. A change to a printed digit fails the script. A change to the linear formula fails both the script and `event_tcb_two_part`.

The proofs do not cover a general error bound for the omitted periodic term. The bundle states the omission, and the tolerance text states the two-millisecond scale. They do not cover Earth orientation. The GRAS row names ITRF93 because Horizons printed that name. They do not cover the Gaia reduction beyond the arithmetic of the published central values: the nearest-metre step is deterministic in the script, and the parallax uncertainty is larger than a metre by many orders.

## 8. Checking

The commands are in `CHECKING.md`. From the repository root, `lake build` checks the theorems and `python3 scripts/float_ticks.py` checks the binary64 ticks and the decimal displays. `python3 scripts/reference_check.py` checks the reference integers. The same three commands run in `.github/workflows/check.yml`.

A reader who wants the field list should start at `SPEC.md`. A reader who wants one worked input and its stored record should start at `EXAMPLES.md`. The beginner account in `README.md` is the shorter version of the boundary in section 1: one event, the relativistic coordinates, and no trajectory inside the record.

## Sources named by the reference bundle

The constants `L_B`, `T_0`, and `TDB_0` are the IAU 2006 Resolution B3 values as fixed in `Pinpoint/Units.lean`. The SI astronomical unit is the IAU 2012 Resolution B2 value, also fixed there. The leap-second interval is IERS Bulletin C 72, Paris, 6 July 2026, at `https://hpiers.obspm.fr/iers/bul/bulc/bulletinc.dat`.

The Earth and GRAS vectors are geometric ICRF states from the JPL Horizons API, source DE441, at TDB 2026-12-07 00:01:09.184. The requests are copied in `EXAMPLES.md`. Horizons named ITRF93 for the geodetic center. The terrestrial catalog metres and the geodetic angles are the approximate position in the IGS site log `gras.log` for GRAS, DOMES `10002M006`, prepared 2023-07-13.

The star angles are Gaia DR3 source `2947050466531873024` at epoch 2016.0, as returned by VizieR catalog I/355 (`2022yCat.1355....0G`, `doi:10.26093/cds/vizier.1355`). The rectangular metres are this repository's reduction of those published numbers, not a column of the catalog.
