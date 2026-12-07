/-!
Brands for one Pinpoint.

A TCB second and a TCB metre are different types. A display metre is `c` times a TCB interval, and it is a third type. Nothing in this package adds a time to a position.
-/
namespace Pinpoint

/-- Numerator of `L_B`. The denominator is `10^17`. Defined by IAU 2006 Resolution B3. -/
def lBNum : Int := 1550519768

/-- Denominator of `L_B`. -/
def lBDen : Int := (10 : Int) ^ 17

/-- Denominator of `1 − L_B` after clearing `10^17`. -/
def posDen : Int := lBDen - lBNum

def secPerDay : Int := 86400

/-- Numerator of `T_0 = 2443144.5003725` over `10^7`. -/
def t0Num : Int := 24431445003725

def t0Den : Int := (10 : Int) ^ 7

/-- SI astronomical unit, in metres. Defined by IAU 2012 Resolution B2. -/
def siAu : Int := 149597870700

/-- SI speed of light, in metres per second. -/
def cSi : Int := 299792458

/-- A ratio `num / den`. Callers keep `den` positive. `Frac.mk?` is the check. -/
structure Frac where
  num : Int
  den : Int
deriving Repr, BEq, DecidableEq

def Frac.mk? (num den : Int) : Option Frac :=
  if den > 0 then some { num, den } else none

/-- True when the two ratios are the same rational. -/
def Frac.same (a b : Frac) : Bool :=
  a.num * b.den == b.num * a.den

def Frac.neg (a : Frac) : Frac where
  num := -a.num
  den := a.den

def Frac.sub (a b : Frac) : Frac where
  num := a.num * b.den - b.num * a.den
  den := a.den * b.den

structure TcbSeconds where
  frac : Frac
deriving Repr, BEq, DecidableEq

structure TcbMetres where
  frac : Frac
deriving Repr, BEq, DecidableEq

structure TcbMetresPerSecond where
  frac : Frac
deriving Repr, BEq, DecidableEq

/-- An SI second. Terrestrial Time minus TAI uses this brand, not `TcbSeconds`. -/
structure SiSeconds where
  frac : Frac
deriving Repr, BEq, DecidableEq

structure SquareMetres where
  frac : Frac
deriving Repr, BEq, DecidableEq

structure SquareMetresPerSecondSquared where
  frac : Frac
deriving Repr, BEq, DecidableEq

/-- Metres of light-travel, for display only. Not a stored coordinate. -/
structure DisplayMetres where
  frac : Frac
deriving Repr, BEq, DecidableEq

/-- Julian day `day` plus fraction `fracNum / 10^fracExp` of a day. -/
structure TwoPart where
  day : Int
  fracNum : Int
  fracExp : Nat
deriving Repr, BEq, DecidableEq

def TwoPart.mk? (day fracNum : Int) (fracExp : Nat) : Option TwoPart :=
  if 0 ≤ fracNum && fracNum < (10 : Int) ^ fracExp then
    some { day, fracNum, fracExp }
  else
    none

def TwoPart.toFrac (t : TwoPart) : Frac where
  num := t.day * (10 : Int) ^ t.fracExp + t.fracNum
  den := (10 : Int) ^ t.fracExp

theorem frac_rejects_zero_den : Frac.mk? 1 0 = none := by
  native_decide

theorem frac_rejects_negative_den : Frac.mk? 1 (-1) = none := by
  native_decide

theorem two_part_rejects_negative_fraction : TwoPart.mk? 0 (-1) 7 = none := by
  native_decide

theorem two_part_rejects_fraction_at_least_one : TwoPart.mk? 0 10 1 = none := by
  native_decide

theorem two_part_accepts_half : TwoPart.mk? 2461381 5 1 = some { day := 2461381, fracNum := 5, fracExp := 1 } := by
  native_decide

end Pinpoint
