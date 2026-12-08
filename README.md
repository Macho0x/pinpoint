# Pinpoint

Pinpoint is one destination a vehicle can accept. The instant is a two-part date in Barycentric Coordinate Time, abbreviated TCB. The position is three TCB-compatible metres. The bundle id names the ephemeris and the frames. A body id is present only when the destination names a body.

Another project uses the name Pinpoint for application performance management. This repository is the barycentric destination record.

## Pinpoint for absolute beginners

Pinpoint names one exact event in spacetime. The event is one place at one moment. The coordinates are the barycentric coordinates used for solar-system science and spacecraft navigation.

The record stores the time in Barycentric Coordinate Time. That time is an integer Julian day plus a fraction of a day. The record stores the position in metres from the solar-system barycenter, or from whatever origin the bundle names. Those metres are TCB-compatible metres.

One record can name a fixed point on the Earth's crust, a point on a planet or a comet, a point in free space, or a distant star. The time can be any instant the ephemeris named by the bundle supports, in the past, the present, or the future.

The library stores that one snapshot. It can also store the velocity at that instant. It does not store the motion that carried the Earth or the comet there. That motion stays in the ephemeris the bundle names.

The time scale and the metre are the relativistic ones. The record does not add a separate correction for the Earth moving while the clock reading changes. The ephemeris, the Earth-orientation series, and the periodic TDB-minus-TT term stay outside the record, in the files the bundle names.

## A simple constructor

`pinpoint` builds the full record from a time, a place, and an optional bundle. The bundle defaults to `referenceBundle`. The velocity is omitted. The position covariance is zero on each of the six components. That zero is an uncertainty of zero. It is not an omitted covariance. A measured velocity or a covariance goes through `parse`.

```text
pinpoint (civil UTC 2026-12-07 00:00:00) (inertial x y z)
pinpoint (civil UTC 2026-12-07 00:00:00) (crust DOMES 10002M006, mark BRASS NAIL)
pinpoint (civil UTC 2026-12-07 00:00:00) (body NAIF 399, offset 0 0 0)
pinpoint (TT J2016.0) (star Gaia DR3 2947050466531873024, emission)
```

The time is a civil UTC date, a TT two-part date, or a TCB two-part date. The place is an inertial triple in TCB-compatible metres, a DOMES mark, a NAIF id plus a barycentric offset, or a catalog source id and a light-time role.

A crust, body, or star place is a lookup in the bundle's recorded rows. `pinpoint` does not integrate a trajectory, rotate an ITRS coordinate into the barycentric frame, or solve light time. Scale a TDB-compatible length with `scaleTdbMetres` before passing it as an inertial place. `parse` stores the metres it is given.

The four paths above are proved in Lean. [EXAMPLES.md](EXAMPLES.md) shows the human input, the stored record, and the reverse reading. [SPEC.md](SPEC.md) is the field list and the bundle contract. [docs/verified-destination.md](docs/verified-destination.md) is the short formal note.

A comet center uses the same body constructor. SPK id 1000036 is 1P/Halley. The reference bundle does not carry a Halley row, because the Horizons solution behind that id was fit on a data arc that ends in 1994. The reference body is Earth, NAIF 399, which DE441 contains at the example instant.

## Select this destination

The coordinates below are one destination. The instant is `T_0` plus 10000 days. The position is the origin of the barycentric frame, in TCB metres. Take this record when the vehicle should go to that instant and that origin.

```text
tcb        day 2453144, fraction 5003725 / 10^7
x          0 m
y          0 m
z          0 m
identity   inertial
velocity   omitted
bundle     example-origin
posCov     0 on each of the six components, in square metres
```

`selectedRaw` stores that record. `parse` accepts it. The instant is `plus10000`. `two_part_plus_10000_days` proves the offset is 10000 days.

`example-origin` is the bundle id on this record. It names no ephemeris file. The origin is the solar-system barycenter when the loaded bundle says the frame origin is that barycenter.

The velocity field is omitted. An omitted velocity stays unknown. A present velocity of zero is a real velocity.

The Earth-Moon kilometre figure in [SPEC.md](SPEC.md) is an illustration of two centers. It is not a destination in this package.

## The record

The stored instant is an integer Julian day plus a fraction of a day. The fraction has its own magnitude, so a later digit in the day count cannot move it.

TCB seconds and TCB metres are different types. The package defines no addition of those two types. A screen may show the instant as light-travel metres. That display value has the type `DisplayMetres`.

A star destination carries a catalog source id and a light-time role, emission or arrival. The role is part of the identity.

## Why the types stay split

A shared number still allows the misses named here. The figures come from the exact rationals in the Lean theorems and from `scripts/float_ticks.py`. The speed 29785 m/s is a round figure used only to turn a time gap into metres.

An integer offset of 18237 days from `T_0`, used as a TDB lookup key, is a gap of 24.431245763789824 seconds. At 29785 m/s that gap is 727684.65507447990784 metres. The same gap as light-travel is 7324303219.528638732347392 metres. A single type of metre makes both additions legal.

A single binary64 of `c` times the interval from J2000 to 2026-12-07 00:00 TT ticks by 32 metres. From `T_0`, the same kind of number ticks by 64 metres. A coordinate stored in that float inherits the tick. The two-part date keeps the day as an integer. A binary64 fraction of a day, near one half, ticks by less than one micrometre at 29785 m/s.

## Proof and reference

Lean 4 holds the record, the parser, the linear clock, and the four examples. `lake build` checks the theorems. The ephemeris, the periodic TDB-minus-TT series, and the catalogs stay outside the package. The bundle id names them.

[SPEC.md](SPEC.md) lists the fields, the formulas, and the acceptance values. [EXAMPLES.md](EXAMPLES.md) is the round trip for each reference place. [CHECKING.md](CHECKING.md) gives the commands. The license is MIT.
