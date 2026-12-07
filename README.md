# Pinpoint

Pinpoint is one destination a vehicle can accept. The instant is a two-part date in Barycentric Coordinate Time, abbreviated TCB. The position is three TCB-compatible metres. The bundle id names the ephemeris and the frames. A body id is present only when the destination names a body.

Another project uses the name Pinpoint for application performance management. This repository is the barycentric destination record.

## The record

The stored instant is an integer Julian day plus a fraction of a day. The fraction has its own magnitude, so a later digit in the day count cannot move it.

TCB seconds and TCB metres are different types. The package defines no addition of those two types. A screen may show the instant as light-travel metres. That display value has the type `DisplayMetres`.

A star destination carries a catalog source id and a light-time role, emission or arrival. The role is part of the identity.

## Why the types stay split

A shared number still allows the misses named here. The figures come from the exact rationals in the Lean theorems and from `scripts/float_ticks.py`. The speed 29785 m/s is a round figure used only to turn a time gap into metres.

An integer offset of 18237 days from `T_0`, used as a TDB lookup key, is a gap of 24.431245763789824 seconds. At 29785 m/s that gap is 727684.65507447990784 metres. The same gap as light-travel is 7324303219.528638732347392 metres. A single type of metre makes both additions legal.

A single binary64 of `c` times the interval from J2000 to 2026-12-07 00:00 TT ticks by 32 metres. From `T_0`, the same kind of number ticks by 64 metres. A coordinate stored in that float inherits the tick. The two-part date keeps the day as an integer. A binary64 fraction of a day, near one half, ticks by less than one micrometre at 29785 m/s.

## Proof and reference

Lean 4 holds the record, the parser, and the closed forms. `lake build` checks the theorems. The ephemeris, the periodic TDB minus TT series, and the catalogs stay outside the package. The bundle id names them.

[SPEC.md](SPEC.md) lists the fields, the formulas, and the acceptance values. [CHECKING.md](CHECKING.md) gives the two commands. The license is MIT.
