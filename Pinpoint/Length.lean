import Pinpoint.Units
import Pinpoint.Time

/-!
TCB-compatible metres, and the speed conversion that does not use the position scale.

One SI astronomical unit of TDB-compatible length stores as
`149597870700 × 10^17 / (10^17 − 1550519768)` metres.
The four-decimal display is `149597873019.5446`.
The remainder is past one half, so this is not a tie.
Truncation toward zero would leave `149597873019.5445`.
-/
namespace Pinpoint

/-- Multiply a TDB-compatible length in metres by `1 / (1 − L_B)`. -/
def scaleTdbMetres (metres : Frac) : TcbMetres where
  frac := { num := metres.num * lBDen, den := metres.den * posDen }

def tdbAu : Frac where
  num := siAu
  den := 1

def storedAu : TcbMetres :=
  scaleTdbMetres tdbAu

theorem stored_au_four_decimals :
    storedAu.frac.num * 10000 / storedAu.frac.den = 1495978730195445 ∧
      storedAu.frac.num * 10000 % storedAu.frac.den = 93675575976056760 ∧
      storedAu.frac.den = 99999998449480232 ∧
      2 * (storedAu.frac.num * 10000 % storedAu.frac.den) > storedAu.frac.den ∧
      storedAu.frac.num * 10000 / storedAu.frac.den + 1 = 1495978730195446 := by
  native_decide

/-- The exact gain is `AU × L_B / (1 − L_B)`. Its four-decimal display is `2319.5446` metres. -/
theorem gain_four_decimals :
    siAu * lBNum * 10000 / posDen = 23195445 ∧
      2 * (siAu * lBNum * 10000 % posDen) > posDen ∧
      siAu * lBNum * 10000 / posDen + 1 = 23195446 := by
  native_decide

/-- The stored-unit rounding and the gain rounding share a remainder because
`10^17 = (10^17 − L_B × 10^17) + L_B × 10^17`. -/
theorem gain_and_stored_share_the_remainder :
    siAu * lBDen * 10000 = siAu * 10000 * posDen + siAu * lBNum * 10000 ∧
      siAu * lBDen * 10000 / posDen = siAu * 10000 + siAu * lBNum * 10000 / posDen ∧
      siAu * lBDen * 10000 % posDen = siAu * lBNum * 10000 % posDen := by
  native_decide

/-- `29.785` kilometres per second. -/
def tdbSpeedKmPerSec : Frac where
  num := 29785
  den := 1000

/-- Multiply kilometres per second by `1000`. This does not divide by `1 − L_B`. -/
def metresPerSecond (kmPerSec : Frac) : TcbMetresPerSecond where
  frac := { num := kmPerSec.num * 1000, den := kmPerSec.den }

/-- The position scale applied to a speed. This is the conversion the record rejects. -/
def positionScaleAppliedToSpeed (kmPerSec : Frac) : Frac where
  num := kmPerSec.num * 1000 * lBDen
  den := kmPerSec.den * posDen

theorem velocity_is_29785 :
    Frac.same (metresPerSecond tdbSpeedKmPerSec).frac { num := 29785, den := 1 } = true := by
  native_decide

theorem velocity_scale_is_not_the_position_scale :
    Frac.same (metresPerSecond tdbSpeedKmPerSec).frac (positionScaleAppliedToSpeed tdbSpeedKmPerSec) = false := by
  native_decide

/-- Metres a `29785` m/s velocity drifts in one day if the position scale is applied to it. -/
def oneDayPositionScaleDrift : Frac where
  num := 29785 * lBNum * secPerDay
  den := posDen

theorem one_day_drift_num :
    oneDayPositionScaleDrift.num = 3990144783445632000 ∧ oneDayPositionScaleDrift.den = posDen := by
  native_decide

theorem drift_matches_scale_gap :
    Frac.same {
        num := ((positionScaleAppliedToSpeed tdbSpeedKmPerSec).sub { num := 29785, den := 1 }).num * secPerDay
        den := ((positionScaleAppliedToSpeed tdbSpeedKmPerSec).sub { num := 29785, den := 1 }).den
      } oneDayPositionScaleDrift = true := by
  native_decide

/-- `c` times a TCB interval. The result is `DisplayMetres`, not `TcbMetres`. -/
def lightTravel (seconds : TcbSeconds) : DisplayMetres where
  frac := { num := seconds.frac.num * cSi, den := seconds.frac.den }

theorem light_travel_18237 :
    Frac.same (lightTravel (tcbMinusTdb offset18237)).frac
        { num := 732430321952863873234739200, den := lBDen } = true := by
  native_decide

end Pinpoint
