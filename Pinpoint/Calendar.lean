import Pinpoint.Units
import Pinpoint.Time

/-!
Civil dates, the linear TT-to-TCB map, and the two-part rounding used by `pinpoint`.

`jdTtOfUtc` builds a Terrestrial Time Julian date from a Gregorian civil date, a clock, and a leap-second table. The 32.184 second term is `ttMinusTai`. The leap-table seconds are SI seconds. Their sum is a TT clock offset. It is not a `TcbSeconds` value, and it is not added to a length.

`jdTcbOfTt` solves the package formula `tdbMinusTcb` for the TCB Julian date, with the periodic TDB-minus-TT term set to zero. `jdTtOfTcb` is the forward direction of that same linear equation. `quantizeJd` stores the solved date as a `TwoPart` rounded to the nearest `10^-exp` day. A tie rounds away from zero.
-/
namespace Pinpoint

def Frac.add (a b : Frac) : Frac where
  num := a.num * b.den + b.num * a.den
  den := a.den * b.den

def Frac.mul (a b : Frac) : Frac where
  num := a.num * b.num
  den := a.den * b.den

/-- Divide, and keep the denominator positive. A zero divisor becomes `0 / 1`.
The time-scale callers divide by `1 - L_B`, which is not zero. -/
def Frac.div (a b : Frac) : Frac :=
  let n := a.num * b.den
  let d := a.den * b.num
  if d > 0 then { num := n, den := d }
  else if d < 0 then { num := -n, den := -d }
  else { num := 0, den := 1 }

def Frac.norm (a : Frac) : Frac :=
  if a.den ≤ 0 then a
  else
    let g := Nat.gcd a.num.natAbs a.den.natAbs
    if g ≤ 1 then a
    else { num := a.num / (g : Int), den := a.den / (g : Int) }

/-- `|a| < bound` when both denominators are positive and `bound` is positive. -/
def Frac.absLt (a bound : Frac) : Bool :=
  if a.den ≤ 0 || bound.den ≤ 0 || bound.num ≤ 0 then false
  else
    let n := if a.num < 0 then -a.num else a.num
    n * bound.den < bound.num * a.den

def TwoPart.same (a b : TwoPart) : Bool :=
  Frac.same a.toFrac b.toFrac

/-- Leap year in the Gregorian rule. Year 1900 is not a leap year. Year 2000 is. -/
def isLeapYear (year : Int) : Bool :=
  year % 4 == 0 && (year % 100 != 0 || year % 400 == 0)

def daysInMonth (year : Int) (month : Nat) : Nat :=
  match month with
  | 1 => 31
  | 2 => if isLeapYear year then 29 else 28
  | 3 => 31
  | 4 => 30
  | 5 => 31
  | 6 => 30
  | 7 => 31
  | 8 => 31
  | 9 => 30
  | 10 => 31
  | 11 => 30
  | 12 => 31
  | _ => 0

/-- Years 1 through 9999, and a real Gregorian month length.
`CivilDate.valid` still accepts any day from 1 to 31. This check is the simple constructor's. -/
def gregorianOk (d : CivilDate) : Bool :=
  1 ≤ d.year && d.year ≤ 9999 && 1 ≤ d.month && d.month ≤ 12 &&
    1 ≤ d.day && d.day ≤ daysInMonth d.year d.month

/-- Julian day number at noon. For a positive year this matches the integer noon JD. -/
def jdNoon (year : Int) (month day : Nat) : Int :=
  let m : Int := month
  let d : Int := day
  let a := (14 - m) / 12
  let yy := year + 4800 - a
  let mm := m + 12 * a - 3
  d + (153 * mm + 2) / 5 + 365 * yy + yy / 4 - yy / 100 + yy / 400 - 32045

/-- Julian date at 00:00 of a Gregorian civil date. The denominator is 2. -/
def jdMidnight (year : Int) (month day : Nat) : Frac where
  num := 2 * jdNoon year month day - 1
  den := 2

structure Clock where
  hour : Nat
  minute : Nat
  second : Frac
deriving Repr, BEq

def Clock.ok (c : Clock) : Bool :=
  c.hour ≤ 23 && c.minute ≤ 59 && c.second.den > 0 &&
    0 ≤ c.second.num && c.second.num < (60 : Int) * c.second.den

def Clock.seconds (c : Clock) : Frac :=
  Frac.add { num := (c.hour * 3600 + c.minute * 60 : Int), den := 1 } c.second

def pad2 (n : Nat) : String :=
  if n < 10 then s!"0{n}" else toString n

def CivilDate.pad (d : CivilDate) : String :=
  s!"{d.year}-{pad2 d.month}-{pad2 d.day}"

inductive CalendarError where
  | invalidCivilDate (date : CivilDate)
  | invalidClock
  | dateOutsideLeapTable (date first last : CivilDate)
  | badFraction
  | timeNotRepresentable
deriving Repr, BEq

def CalendarError.text : CalendarError → String
  | .invalidCivilDate date =>
      s!"The civil date {date.pad} is not a Gregorian day. The simple constructor accepts years 1 through 9999."
  | .invalidClock =>
      "The clock is not a valid time of day. The hour must be 0 to 23, the minute 0 to 59, and the second a fraction in [0, 60)."
  | .dateOutsideLeapTable date first last =>
      s!"The civil date {date.pad} is outside the leap-second table. The table covers {first.pad} through {last.pad}."
  | .badFraction =>
      "The fraction of the day is below 0 or at least 1."
  | .timeNotRepresentable =>
      "The TCB Julian date does not fit in a two-part day and a fraction of a day."

/-- TT Julian date of a civil UTC timestamp. The periodic TDB-minus-TT term is not applied here. -/
def jdTtOfUtc (table : LeapTable) (date : CivilDate) (clock : Clock) : Except CalendarError Frac := do
  if !gregorianOk date then throw (.invalidCivilDate date)
  if !clock.ok then throw .invalidClock
  let leap ← match taiMinusUtc? table date with
    | none => throw (.dateOutsideLeapTable date table.first table.last)
    | some n => pure n
  let utcSeconds := clock.seconds
  let ttSeconds := Frac.add (Frac.add utcSeconds { num := leap, den := 1 }) ttMinusTai.frac
  let dayFrac := Frac.div ttSeconds { num := secPerDay, den := 1 }
  pure (Frac.norm (Frac.add (jdMidnight date.year date.month date.day) dayFrac))

/-- TCB Julian date solved from a TT Julian date. `TDB` is taken equal to `TT`. -/
def jdTcbOfTt (jdTt : Frac) : Frac :=
  let tdb0Days : Frac := { num := -655, den := t0Den * secPerDay }
  let numer := Frac.sub (Frac.sub jdTt t0) tdb0Days
  let tau := Frac.div numer { num := posDen, den := lBDen }
  Frac.norm (Frac.add t0 tau)

/-- TT Julian date from a TCB Julian date, by the forward linear formula. -/
def jdTtOfTcb (jdTcb : Frac) : Frac :=
  let tau := Frac.sub jdTcb t0
  let scaled := Frac.mul tau { num := posDen, den := lBDen }
  let tdb0Days : Frac := { num := -655, den := t0Den * secPerDay }
  Frac.norm (Frac.add (Frac.add t0 scaled) tdb0Days)

/-- Nearest two-part date at `10^-exp` day. Ties round away from zero. -/
def quantizeJd (jd : Frac) (exp : Nat) : Option TwoPart :=
  let jd := jd.norm
  if jd.den ≤ 0 || jd.num ≤ 0 || exp == 0 then none
  else
    let day := jd.num / jd.den
    let rem := jd.num - day * jd.den
    if rem < 0 then none
    else
      let scale := (10 : Int) ^ exp
      let scaled := rem * scale
      let q := scaled / jd.den
      let r := scaled - q * jd.den
      let q := if 2 * r ≥ jd.den then q + 1 else q
      if q == scale then
        some { day := day + 1, fracNum := 0, fracExp := exp }
      else if q < 0 then
        none
      else if q < scale then
        some { day := day, fracNum := q, fracExp := exp }
      else
        none

def simpleFracExp : Nat := 18

structure CivilReading where
  year : Int
  month : Nat
  day : Nat
  seconds : Frac
deriving Repr, BEq

/-- Split a positive Julian date into a Gregorian civil date and SI seconds past 00:00. -/
def splitJd (jd : Frac) : Option CivilReading :=
  let jd := jd.norm
  if jd.den ≤ 0 || jd.num ≤ 0 then none
  else
    let shifted := Frac.add jd { num := 1, den := 2 }
    if shifted.den ≤ 0 || shifted.num ≤ 0 then none
    else
      let noon := shifted.num / shifted.den
      let a := noon + 32044
      let b := (4 * a + 3) / 146097
      let c := a - (146097 * b) / 4
      let d := (4 * c + 3) / 1461
      let e := c - (1461 * d) / 4
      let m := (5 * e + 2) / 153
      let day := e - (153 * m + 2) / 5 + 1
      let month := m + 3 - 12 * (m / 10)
      let year := 100 * b + d - 4800 + m / 10
      if day ≤ 0 || month ≤ 0 then none
      else
        let midnight : Frac := { num := 2 * noon - 1, den := 2 }
        let seconds := Frac.norm (Frac.mul (Frac.sub jd midnight) { num := secPerDay, den := 1 })
        some { year, month := month.natAbs, day := day.natAbs, seconds }

def tcbOfUtc (table : LeapTable) (date : CivilDate) (clock : Clock) : Except CalendarError TwoPart := do
  let jd ← jdTtOfUtc table date clock
  match quantizeJd (jdTcbOfTt jd) simpleFracExp with
  | none => throw .timeNotRepresentable
  | some t => pure t

def tcbOfTt (t : TwoPart) : Except CalendarError TwoPart := do
  match TwoPart.mk? t.day t.fracNum t.fracExp with
  | none => throw .badFraction
  | some _ =>
      match quantizeJd (jdTcbOfTt t.toFrac) simpleFracExp with
      | none => throw .timeNotRepresentable
      | some q => pure q

def eventDate : CivilDate := { year := 2026, month := 12, day := 7 }

def eventClock : Clock := { hour := 0, minute := 0, second := { num := 0, den := 1 } }

/-- TT Julian date of 2026-12-07 00:00:00 UTC under `bulletinC72`. -/
def eventJdTt : Frac := { num := 3322865026081, den := 1350000 }

/-- Quantized TCB of `eventJdTt`. The fraction is `501083509799957100 / 10^18`. -/
def eventTcb : TwoPart where
  day := 2461381
  fracNum := 501083509799957100
  fracExp := 18

/-- J2016.0 as a TT Julian date. This is 2016-01-01 12:00 TT, JD 2457389. -/
def j2016Tt : TwoPart where
  day := 2457389
  fracNum := 0
  fracExp := 1

/-- Quantized TCB of J2016.0. -/
def starTcb : TwoPart where
  day := 2457389
  fracNum := 220864544103474
  fracExp := 18

theorem leap_year_1900 : isLeapYear 1900 = false := by native_decide

theorem leap_year_2000 : isLeapYear 2000 = true := by native_decide

theorem leap_year_2024 : isLeapYear 2024 = true := by native_decide

theorem leap_year_2026 : isLeapYear 2026 = false := by native_decide

theorem rejects_2026_02_29 :
    gregorianOk { year := 2026, month := 2, day := 29 } = false := by native_decide

theorem accepts_2024_02_29 :
    gregorianOk { year := 2024, month := 2, day := 29 } = true := by native_decide

theorem rejects_2026_04_31 :
    gregorianOk { year := 2026, month := 4, day := 31 } = false := by native_decide

theorem noon_1977_01_01 : jdNoon 1977 1 1 = 2443145 := by native_decide

theorem noon_2000_01_01 : jdNoon 2000 1 1 = 2451545 := by native_decide

theorem noon_2016_01_01 : jdNoon 2016 1 1 = 2457389 := by native_decide

theorem noon_2026_12_07 : jdNoon 2026 12 7 = 2461382 := by native_decide

theorem midnight_2026_12_07 :
    Frac.same (jdMidnight 2026 12 7) { num := 4922763, den := 2 } = true := by native_decide

theorem j2016_is_noon :
    (match splitJd j2016Tt.toFrac with
      | some c =>
          c.year == 2016 && c.month == 1 && c.day == 1 &&
            Frac.same c.seconds { num := 43200, den := 1 }
      | none => false) = true := by
  native_decide

theorem event_tt_fraction :
    (match jdTtOfUtc bulletinC72 eventDate eventClock with
      | .ok jd => Frac.same jd eventJdTt
      | .error _ => false) = true := by
  native_decide

theorem event_tt_is_69_184_seconds :
    (match jdTtOfUtc bulletinC72 eventDate eventClock with
      | .ok jd =>
          match splitJd jd with
          | some c =>
              c.year == 2026 && c.month == 12 && c.day == 7 &&
                Frac.same c.seconds { num := 8648, den := 125 }
          | none => false
      | .error _ => false) = true := by
  native_decide

theorem linear_round_trip :
    (match jdTtOfUtc bulletinC72 eventDate eventClock with
      | .ok jd => Frac.same (jdTtOfTcb (jdTcbOfTt jd)) jd
      | .error _ => false) = true := by
  native_decide

theorem event_tcb_two_part :
    (match tcbOfUtc bulletinC72 eventDate eventClock with
      | .ok t => t == eventTcb
      | .error _ => false) = true := by
  native_decide

theorem star_epoch_tcb_two_part :
    (match tcbOfTt j2016Tt with
      | .ok t => t == starTcb
      | .error _ => false) = true := by
  native_decide

theorem event_quantized_round_trip :
    (Frac.absLt
        (Frac.mul (Frac.sub (jdTtOfTcb eventTcb.toFrac) eventJdTt) { num := secPerDay, den := 1 })
        { num := 1, den := (10 : Int) ^ 12 }) = true := by
  native_decide

theorem star_quantized_round_trip :
    (Frac.absLt
        (Frac.mul (Frac.sub (jdTtOfTcb starTcb.toFrac) j2016Tt.toFrac) { num := secPerDay, den := 1 })
        { num := 1, den := (10 : Int) ^ 12 }) = true := by
  native_decide

theorem outside_2016_12_31 :
    (match jdTtOfUtc bulletinC72 { year := 2016, month := 12, day := 31 } eventClock with
      | .error (.dateOutsideLeapTable date first last) =>
          date == { year := 2016, month := 12, day := 31 } &&
            first == bulletinC72.first && last == bulletinC72.last
      | _ => false) = true := by
  native_decide

end Pinpoint
