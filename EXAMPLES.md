# Round trips

Each example starts from a value a person can write. `pinpoint` returns the stored record. `timeReading` converts the stored TCB back through the linear formula. `lake build` proves the rows below. `scripts/reference_check.py` recomputes the integers from the quoted digits.

The bundle is `reference-snapshot`. The velocity is omitted. `posCov` is zero on each of the six components. That zero is an uncertainty of zero. The periodic TDB-minus-TT term is omitted, so the ephemeris argument is the TT reading used as TDB.

Three of the examples share one civil input, 2026-12-07 00:00:00 UTC. Under `bulletinC72` that instant is 69.184 SI seconds after 00:00 TT, which is `8648 / 125` seconds. The solved TCB, rounded to the nearest `10^-18` day, is day `2461381` and fraction `501083509799957100 / 10^18`. The reverse TT clock is 00:01:09.184, with a residual below `10^-12` seconds. `event_quantized_round_trip` is that bound. This instant is not the 00:00 TT date in `calendar_2026_12_07`.

## Earth crust

Write this.

```text
time    2026-12-07T00:00:00Z
place   DOMES 10002M006, mark BRASS NAIL
```

The mark is the marker description in the IGS site log, not a free index. The string `A` does not match. `example_mark_is_exact` is that rejection. The message says the bundle has no barycentric state for that mark, and that Pinpoint does not rotate an ITRS coordinate.

What the library does:

1. Reject the date if it is not Gregorian or if `bulletinC72` does not cover it.
2. Convert UTC to TT by adding 37 seconds and `ttMinusTai`.
3. Solve the linear TCB date and round it to `10^-18` day.
4. Look up the recorded barycentric row for this DOMES mark at that TCB.
5. Store identity `crust`, with the velocity omitted.

The catalog metres stay on a `SiteCatalog` value. They are not the stored coordinates. The site log `gras.log`, prepared 2023-07-13, gives this approximate ITRF position and labels it IGS2020.

```text
DOMES      10002M006
mark       BRASS NAIL
frame      approximate ITRF, labeled IGS2020
x          4581690.811 m
y          556114.972 m
z          4389360.88 m
```

`gras_barycentric_is_not_the_itrs_triple` proves those three numbers are not the stored triple.

The stored triple comes from Horizons, not from a rotation written in this package. The request was geometric ICRF vectors, `TIME_TYPE=TDB`, start `2026-12-07 00:01:09.184`, `REF_PLANE=FRAME`, `OUT_UNITS=KM-S`, `VEC_CORR=NONE`.

Earth relative to the solar-system barycenter, command `399`, center `500@0`:

```text
3.925098514110890E+07
1.296412395493538E+08
5.621093795614089E+07
```

Earth relative to the site, command `399`, center `coord@399`, `COORD_TYPE=GEODETIC`, `SITE_COORD=6.9205750000,43.7547388889,1.3193`:

```text
-6.254657812549430E+02
-4.574416277393895E+03
-4.387613421241160E+03
```

The site-log latitude `+43°45'17.06"` and longitude `+6°55'14.07"` are the source of that `SITE_COORD`. The height is `1319.3` m. Horizons echoed the geodetic center as `6.920575, 43.7547389, 1.3193` and named the pole and equator `ITRF93`. No plate motion is applied. The site vector stored here is the first Horizons vector minus the second, in kilometres, converted to metres, then `scaleTdbMetres`.

```text
tcb        day 2461381, fraction 501083509799957100 / 10^18
x          scaleTdbMetres(39251610606890154943 / 1000000000) m
y          scaleTdbMetres(25929162793126238779 / 200000000) m
z          scaleTdbMetres(1405383139239053279 / 25000000) m
identity   crust, DOMES 10002M006, mark BRASS NAIL
velocity   omitted
bundle     reference-snapshot
posCov     0 on each of the six components, in square metres
```

A truncated 12-decimal prefix of the stored metres is `39251611215.494146097741`, `129645815975.815198984916`, and `56215326441.191880276410`. The stored value is the exact rational, not the prefix.

The reverse reading is the civil date 2026-12-07, the TT clock 00:01:09.184 within `10^-12` seconds, and the same DOMES mark. `example_crust_round_trip` is the proof.

## Earth center

Write this.

```text
time     2026-12-07T00:00:00Z
place    NAIF 399, barycentric offset (0, 0, 0)
```

The lookup key is NAIF 399 at the same TCB as the crust example. The offset is added in the barycentric frame. Zero is the body center. The identity is `bodyGrid`, which is the body constructor on the full record. `comoving` is not used.

The kilometres are the Earth SSB vector quoted in the crust section. They are TDB-compatible metres after multiplying by 1000, then `scaleTdbMetres`.

```text
tcb        day 2461381, fraction 501083509799957100 / 10^18
x          scaleTdbMetres(392509851411089 / 10000) m
y          scaleTdbMetres(648206197746769 / 5000) m
z          scaleTdbMetres(5621093795614089 / 100000) m
identity   bodyGrid, NAIF 399
velocity   omitted
bundle     reference-snapshot
posCov     0 on each of the six components, in square metres
```

A truncated 12-decimal prefix is `39250985749.703193184011`, `129641241559.466877860165`, and `56210938827.702608301916`.

The reverse reading is the same civil date and TT clock as the crust example, and NAIF 399. `example_earth_round_trip` is the proof. `example_earth_offset` adds one TCB-compatible metre to the stored x component and leaves y and z on the row.

A comet uses this same constructor. The reference bundle has no row for SPK 1000036.

## Inertial point

Write this.

```text
time     2026-12-07T00:00:00Z
place    inertial, x = storedAu, y = 0 m, z = 0 m
```

`storedAu` is `scaleTdbMetres` of one SI astronomical unit. The four-decimal display proved by `stored_au_four_decimals` is `149597873019.5446` m. The caller passes metres that are already TCB-compatible. The constructor does not scale them again, and it does not consult a body row.

```text
tcb        day 2461381, fraction 501083509799957100 / 10^18
x          storedAu
y          0 m
z          0 m
identity   inertial
velocity   omitted
bundle     reference-snapshot
posCov     0 on each of the six components, in square metres
```

The reverse reading returns identity `inertial`, the same three metres, and the same TT clock. `example_inertial_round_trip` is the proof. The bundle id is still stored. It names the axes. It is not a claim that the metres were looked up.

## Star

Write this.

```text
time     TT J2016.0, Julian date 2457389
place    Gaia DR3 source 2947050466531873024, role emission
```

J2016.0 is 2016-01-01 12:00 TT. The leap table starts on 2017-01-01, so this example is a TT date, not a civil UTC date. The catalog epoch is the event. The same source id at the 2026 civil instant is rejected, because the bundle has no row at that TCB. `example_star_missing_at_event_time` is that error. The message says Pinpoint does not solve light time.

The rectangular metres are the nearest SI metre of the Gaia DR3 ICRS reduction at epoch 2016.0, from VizieR catalog I/355:

```text
source     2947050466531873024
RA_ICRS    101.28662552099 deg
DE_ICRS    -16.72093252602 deg
Plx        374.4896 mas
e_Plx      0.2313 mas
epoch      2016.0
```

The distance is `1000 / Plx` parsecs. One parsec is `648000 / π` SI astronomical units. The direction cosines use the published angles. `scripts/reference_check.py` recomputes the integers. `scaleTdbMetres` is not applied. This is a BCRS catalog length, not a DE441 kilometre. The parallax uncertainty is about `5.09 × 10^13` m. The `L_B` scale on this distance is about `1.28 × 10^9` m. Neither figure is a light-time solution. The light-travel time of the central distance is about 8.71 years. The role `emission` records that the bundle author attached this catalog vector to the emission event. The library did not iterate the light time, and it did not apply proper motion.

```text
tcb        day 2457389, fraction 220864544103474 / 10^18
x          -15444620981312344 m
y          77386785696835201 m
z          -23706442928725344 m
identity   star, source 2947050466531873024, role emission
velocity   omitted
bundle     reference-snapshot
posCov     0 on each of the six components, in square metres
```

The reverse reading is 2016-01-01, TT clock 12:00:00 within `10^-12` seconds, and the same source id and role. `example_star_round_trip` is the proof.

## What none of the four examples do

They do not integrate a two-body orbit, an N-body trajectory, or a non-gravitational acceleration. They do not rotate the ITRS triple. They do not estimate a covariance. They do not fill in a velocity. A later instant needs another recorded row in the bundle.
