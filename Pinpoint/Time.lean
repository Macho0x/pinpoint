import Pinpoint.Units

/-!
TCB and TDB for an offset from `T_0`, the leap-second window of IERS Bulletin C 72, and the 32.184 second TT offset.

`tdbMinusTcb` multiplies `L_B` by the offset as its own product, then adds `TDB_0`. On the rationals that product equals the rearranged form `(1 − L_B) × τ − τ`. Binary64 does not keep the rearranged form. `scripts/float_ticks.py` measures that gap.
-/
namespace Pinpoint

def t0 : Frac where
  num := t0Num
  den := t0Den

def dayOffsetFromT0 (t : TwoPart) : Frac :=
  t.toFrac.sub t0

/-- `T_0` plus 10000 days. The fraction is 0.5003725 of a day. -/
def plus10000 : TwoPart where
  day := 2453144
  fracNum := 5003725
  fracExp := 7

/-- TDB minus TCB, in TCB seconds.
`TDB_0` is `−655 / 10^7`. The day offset is `offset.num / offset.den`. -/
def tdbMinusTcb (offset : Frac) : TcbSeconds where
  frac := {
    num := -lBNum * offset.num * secPerDay * t0Den - 655 * lBDen * offset.den
    den := lBDen * offset.den * t0Den
  }

def tcbMinusTdb (offset : Frac) : TcbSeconds where
  frac := (tdbMinusTcb offset).frac.neg

theorem two_part_plus_10000_days :
    Frac.same (dayOffsetFromT0 plus10000) { num := 10000, den := 1 } = true := by
  native_decide

/-- At `T_0` plus 10000 days, TDB minus TCB is `−13.39655629552` seconds. -/
theorem acceptance_10000 :
    Frac.same (tdbMinusTcb (dayOffsetFromT0 plus10000)).frac
        { num := -1339655629552000000, den := lBDen } = true := by
  native_decide

/-- Integer day count from 1977-01-01 00:00 TT to 2026-12-07 00:00 TT.
The same integer is also an offset from `T_0`, and `T_0` is 32.184 seconds after that 1977 midnight. -/
def offset18237 : Frac where
  num := 18237
  den := 1

/-- TCB minus TDB is `24.431245763789824` seconds at an integer offset of 18237 days from `T_0`. -/
theorem ahead_18237 :
    Frac.same (tcbMinusTdb offset18237).frac
        { num := 2443124576378982400, den := lBDen } = true := by
  native_decide

/-- Offset from `T_0` to 2026-12-07 00:00 TT, which is `18236.9996275` days. -/
def offsetCalendar : Frac where
  num := 182369996275
  den := (10 : Int) ^ 7

/-- TCB minus TDB at 2026-12-07 00:00 TT is `24.43124526477054186688` seconds. -/
theorem calendar_2026_12_07 :
    Frac.same (tcbMinusTdb offsetCalendar).frac
        { num := 24431245264770541866880000, den := (10 : Int) ^ 24 } = true := by
  native_decide

/-- The 18237-day offset and the 2026-12-07 midnight offset differ by `L_B × 32.184` seconds. -/
theorem midnight_versus_t0 :
    Frac.same
        ((tcbMinusTdb offset18237).frac.sub (tcbMinusTdb offsetCalendar).frac)
        { num := lBNum * 32184, den := (10 : Int) ^ 20 } = true := by
  native_decide

/-- For every integer `τ` scaled by `10^17`, `(1 − L_B) × τ − τ = −L_B × τ`. -/
theorem rate_rearrangement (tauNum : Int) :
    (lBDen - lBNum) * tauNum - tauNum * lBDen = -(lBNum * tauNum) := by
  grind

structure CivilDate where
  year : Int
  month : Nat
  day : Nat
deriving Repr, BEq, DecidableEq

/-- Month in `1 .. 12` and day in `1 .. 31`. This check does not apply Gregorian month lengths. -/
def CivilDate.valid (d : CivilDate) : Bool :=
  d.month ≥ 1 && d.month ≤ 12 && d.day ≥ 1 && d.day ≤ 31

def CivilDate.le (a b : CivilDate) : Bool :=
  if a.year != b.year then a.year ≤ b.year
  else if a.month != b.month then a.month ≤ b.month
  else a.day ≤ b.day

structure LeapTable where
  taiMinusUtc : Int
  first : CivilDate
  last : CivilDate
deriving Repr, BEq, DecidableEq

/-- IERS Bulletin C 72, dated Paris, 6 July 2026.
TAI minus UTC is 37 seconds from 2017-01-01 through 2026-12-31.
The bulletin keeps that value until further notice and introduces no leap second at the end of December 2026.
This table stops on the last day that bulletin decided. -/
def bulletinC72 : LeapTable where
  taiMinusUtc := 37
  first := { year := 2017, month := 1, day := 1 }
  last := { year := 2026, month := 12, day := 31 }

def taiMinusUtc? (table : LeapTable) (d : CivilDate) : Option Int :=
  if d.valid && CivilDate.le table.first d && CivilDate.le d table.last then
    some table.taiMinusUtc
  else
    none

theorem bulletin_c72_covers_2026_12_31 :
    taiMinusUtc? bulletinC72 { year := 2026, month := 12, day := 31 } = some 37 := by
  native_decide

theorem bulletin_c72_rejects_2027_01_01 :
    taiMinusUtc? bulletinC72 { year := 2027, month := 1, day := 1 } = none := by
  native_decide

theorem bulletin_c72_rejects_2016_12_31 :
    taiMinusUtc? bulletinC72 { year := 2016, month := 12, day := 31 } = none := by
  native_decide

theorem bulletin_c72_rejects_month_13 :
    taiMinusUtc? bulletinC72 { year := 2026, month := 13, day := 1 } = none := by
  native_decide

/-- TT minus TAI is 32.184 SI seconds. This value is not a TCB second. -/
def ttMinusTai : SiSeconds where
  frac := { num := 32184, den := 1000 }

theorem tt_offset : ttMinusTai.frac = { num := 32184, den := 1000 } := by
  native_decide

end Pinpoint
