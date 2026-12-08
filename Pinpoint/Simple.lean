import Pinpoint.Units
import Pinpoint.Time
import Pinpoint.Length
import Pinpoint.Record
import Pinpoint.Calendar
import Pinpoint.Bundle

/-!
The two-argument constructor.

`pinpoint when place` uses `referenceBundle`. A third argument replaces that bundle.
The constructor fills the fields a caller does not pass. Velocity is omitted.
Position covariance is `PosCov.zeros`, which is an uncertainty of zero, not an omitted covariance.
A measured velocity or a covariance still goes through `parse`.

A crust, body, or star place is a lookup. The body offset is added in the barycentric frame.
It is not rotated into a body-fixed frame. `comoving` is not produced here.
-/
namespace Pinpoint

inductive When where
  | civilUtc (date : CivilDate) (clock : Clock)
  | tt (jd : TwoPart)
  | tcb (t : TwoPart)
deriving Repr, BEq

inductive Place where
  | inertial (x y z : TcbMetres)
  | crust (anchor : DomesMark)
  | body (naif : NaifId) (dx dy dz : TcbMetres)
  | star (sourceId : Nat) (role : LightTime)
deriving Repr, BEq

inductive SimpleError where
  | calendar (e : CalendarError)
  | noBodyState (naif : Int)
  | ambiguousBody (naif : Int)
  | noSiteState (number mark : String)
  | ambiguousSite (number mark : String)
  | noStarState (sourceId : Nat) (role : LightTime)
  | ambiguousStar (sourceId : Nat) (role : LightTime)
  | parse (e : ParseError)
deriving Repr, BEq

def lightTimeText : LightTime → String
  | .emission => "emission"
  | .arrival => "arrival"

def SimpleError.text : SimpleError → String
  | .calendar e => e.text
  | .noBodyState naif =>
      s!"The bundle has no recorded state for NAIF {naif} at this TCB. Pinpoint does not integrate an ephemeris."
  | .ambiguousBody naif =>
      s!"The bundle has more than one recorded state for NAIF {naif} at this TCB."
  | .noSiteState number mark =>
      s!"The bundle has no recorded barycentric state for DOMES {number} mark {mark} at this TCB. Pinpoint does not rotate an ITRS coordinate into the barycentric frame."
  | .ambiguousSite number mark =>
      s!"The bundle has more than one recorded barycentric state for DOMES {number} mark {mark} at this TCB."
  | .noStarState sourceId role =>
      s!"The bundle has no recorded state for source {sourceId} and light-time role {lightTimeText role} at this TCB. Pinpoint does not solve light time."
  | .ambiguousStar sourceId role =>
      s!"The bundle has more than one recorded state for source {sourceId} and light-time role {lightTimeText role} at this TCB."
  | .parse e => e.text

def zeroMetres : TcbMetres := { frac := { num := 0, den := 1 } }

def oneMetre : TcbMetres := { frac := { num := 1, den := 1 } }

def eventWhen : When := .civilUtc eventDate eventClock

def rawAt (bundle : BundleId) (t : TwoPart) (x y z : Frac) (kind : KindTag)
    (anchor : Option DomesMark) (body target : Option Int) (sourceId : Option Nat)
    (lightTime : Option LightTime) : Raw where
  day := t.day
  fracNum := t.fracNum
  fracExp := t.fracExp
  x := x
  y := y
  z := z
  velocity := none
  velCov := none
  bundle := some bundle.value
  kind := kind
  anchor := anchor
  body := body
  target := target
  sourceId := sourceId
  lightTime := lightTime
  posCov := some PosCov.zeros

def liftParse (result : Except ParseError Pinpoint) : Except SimpleError Pinpoint :=
  match result with
  | .ok p => .ok p
  | .error e => .error (.parse e)

def resolveTime (bundle : Bundle) (when : When) : Except SimpleError TwoPart :=
  match when with
  | .tcb t =>
      match TwoPart.mk? t.day t.fracNum t.fracExp with
      | none => .error (.calendar .badFraction)
      | some t => .ok t
  | .tt t =>
      match tcbOfTt t with
      | .error e => .error (.calendar e)
      | .ok q => .ok q
  | .civilUtc date clock =>
      match tcbOfUtc bundle.leap date clock with
      | .error e => .error (.calendar e)
      | .ok q => .ok q

def addMetres (a b : TcbMetres) : TcbMetres where
  frac := Frac.add a.frac b.frac

def resolvePlace (bundle : Bundle) (t : TwoPart) (place : Place) :
    Except SimpleError (Identity × TcbMetres × TcbMetres × TcbMetres) :=
  match place with
  | .inertial x y z => .ok (.inertial, x, y, z)
  | .crust anchor =>
      if !anchor.ok then .error (.parse .crustNeedsAnchor)
      else
        match lookupSite bundle anchor t with
        | [] => .error (.noSiteState anchor.number anchor.mark)
        | [row] => .ok (.crust anchor, row.x, row.y, row.z)
        | _ => .error (.ambiguousSite anchor.number anchor.mark)
  | .body naif dx dy dz =>
      match lookupBody bundle naif t with
      | [] => .error (.noBodyState naif.id)
      | [row] =>
          .ok (.bodyGrid naif, addMetres row.x dx, addMetres row.y dy, addMetres row.z dz)
      | _ => .error (.ambiguousBody naif.id)
  | .star sourceId role =>
      if sourceId == 0 then .error (.parse .starNeedsSource)
      else
        match lookupStar bundle sourceId role t with
        | [] => .error (.noStarState sourceId role)
        | [row] => .ok (.star sourceId role, row.x, row.y, row.z)
        | _ => .error (.ambiguousStar sourceId role)

def store (bundle : Bundle) (t : TwoPart) (identity : Identity) (x y z : TcbMetres) :
    Except SimpleError Pinpoint :=
  match identity with
  | .inertial =>
      liftParse (parse (rawAt bundle.id t x.frac y.frac z.frac .inertial none none none none none))
  | .crust anchor =>
      liftParse (parse (rawAt bundle.id t x.frac y.frac z.frac .crust (some anchor) none none none none))
  | .bodyGrid naif =>
      liftParse (parse (rawAt bundle.id t x.frac y.frac z.frac .bodyGrid none (some naif.id) none none none))
  | .comoving target =>
      liftParse (parse (rawAt bundle.id t x.frac y.frac z.frac .comoving none none (some target.id) none none))
  | .star sourceId role =>
      liftParse (parse (rawAt bundle.id t x.frac y.frac z.frac .star none none none (some sourceId) (some role)))

/-- Build one Pinpoint. The bundle defaults to `referenceBundle`. -/
def pinpoint (when : When) (place : Place) (bundle : Bundle := referenceBundle) :
    Except SimpleError Pinpoint := do
  let t ← resolveTime bundle when
  let (identity, x, y, z) ← resolvePlace bundle t place
  store bundle t identity x y z

structure TimeReading where
  tcb : TwoPart
  tt : Frac
  civil : Option CivilReading
deriving Repr

def timeReading (t : TwoPart) : TimeReading :=
  let tt := jdTtOfTcb t.toFrac
  { tcb := t, tt, civil := splitJd tt }

def secondsNear (got expected : Frac) : Bool :=
  Frac.absLt (Frac.sub got expected) { num := 1, den := (10 : Int) ^ 12 }

def eventCivilOk (t : TwoPart) : Bool :=
  match (timeReading t).civil with
  | some c =>
      c.year == 2026 && c.month == 12 && c.day == 7 &&
        secondsNear c.seconds { num := 8648, den := 125 }
  | none => false

def snapshotOk (p : Pinpoint) : Bool :=
  p.vel == none && p.velCov == none && p.posCov == PosCov.zeros && p.bundle == referenceBundle.id

theorem example_crust_round_trip :
    (match pinpoint eventWhen (.crust grasAnchor) with
      | .ok p =>
          p.tcb == eventTcb && p.identity == .crust grasAnchor &&
            p.x == grasX && p.y == grasY && p.z == grasZ &&
            snapshotOk p && eventCivilOk p.tcb &&
            Frac.same p.x.frac grasCatalog.itrsX == false &&
            Frac.same p.y.frac grasCatalog.itrsY == false &&
            Frac.same p.z.frac grasCatalog.itrsZ == false
      | .error _ => false) = true := by
  native_decide

theorem example_earth_round_trip :
    (match pinpoint eventWhen (.body naifEarth zeroMetres zeroMetres zeroMetres) with
      | .ok p =>
          p.tcb == eventTcb && p.identity == .bodyGrid naifEarth &&
            p.x == earthX && p.y == earthY && p.z == earthZ &&
            snapshotOk p && eventCivilOk p.tcb
      | .error _ => false) = true := by
  native_decide

theorem example_earth_offset :
    (match pinpoint eventWhen (.body naifEarth oneMetre zeroMetres zeroMetres) with
      | .ok p =>
          p.identity == .bodyGrid naifEarth && p.y == earthY && p.z == earthZ &&
            p.x.frac == Frac.add earthX.frac oneMetre.frac && p.vel == none
      | .error _ => false) = true := by
  native_decide

theorem example_inertial_round_trip :
    (match pinpoint eventWhen (.inertial storedAu zeroMetres zeroMetres) with
      | .ok p =>
          p.tcb == eventTcb && p.identity == .inertial &&
            p.x == storedAu && p.y == zeroMetres && p.z == zeroMetres &&
            snapshotOk p && eventCivilOk p.tcb
      | .error _ => false) = true := by
  native_decide

theorem example_star_round_trip :
    (match pinpoint (.tt j2016Tt) (.star siriusB .emission) with
      | .ok p =>
          p.tcb == starTcb && p.identity == .star siriusB .emission &&
            p.x == siriusX && p.y == siriusY && p.z == siriusZ &&
            snapshotOk p &&
            match (timeReading p.tcb).civil with
            | some c =>
                c.year == 2016 && c.month == 1 && c.day == 1 &&
                  secondsNear c.seconds { num := 43200, den := 1 }
            | none => false
      | .error _ => false) = true := by
  native_decide

theorem example_star_missing_at_event_time :
    (match pinpoint eventWhen (.star siriusB .emission) with
      | .error (.noStarState sourceId role) => sourceId == siriusB && role == .emission
      | _ => false) = true := by
  native_decide

theorem example_mark_is_exact :
    (match pinpoint eventWhen (.crust { number := "10002M006", mark := "A" }) with
      | .error (.noSiteState number mark) => number == "10002M006" && mark == "A"
      | _ => false) = true := by
  native_decide

theorem example_outside_leap_table :
    (match pinpoint (.civilUtc { year := 2027, month := 1, day := 1 } eventClock)
        (.inertial zeroMetres zeroMetres zeroMetres) with
      | .error (.calendar (.dateOutsideLeapTable date first last)) =>
          date == { year := 2027, month := 1, day := 1 } &&
            first == bulletinC72.first && last == bulletinC72.last
      | _ => false) = true := by
  native_decide

theorem example_not_a_gregorian_day :
    (match pinpoint (.civilUtc { year := 2026, month := 2, day := 29 } eventClock)
        (.inertial zeroMetres zeroMetres zeroMetres) with
      | .error (.calendar (.invalidCivilDate date)) =>
          date == { year := 2026, month := 2, day := 29 }
      | _ => false) = true := by
  native_decide

theorem example_empty_mark :
    (match pinpoint eventWhen (.crust { number := "10002M006", mark := "" }) with
      | .error (.parse .crustNeedsAnchor) => true
      | _ => false) = true := by
  native_decide

theorem calendar_error_texts :
    ((CalendarError.invalidCivilDate { year := 2026, month := 2, day := 29 }).text ==
        "The civil date 2026-02-29 is not a Gregorian day. The simple constructor accepts years 1 through 9999." &&
      (CalendarError.dateOutsideLeapTable { year := 2027, month := 1, day := 1 }
          bulletinC72.first bulletinC72.last).text ==
        "The civil date 2027-01-01 is outside the leap-second table. The table covers 2017-01-01 through 2026-12-31." &&
      (SimpleError.noSiteState "10002M006" "A").text ==
        "The bundle has no recorded barycentric state for DOMES 10002M006 mark A at this TCB. Pinpoint does not rotate an ITRS coordinate into the barycentric frame." &&
      (SimpleError.noBodyState naifEarth.id).text ==
        "The bundle has no recorded state for NAIF 399 at this TCB. Pinpoint does not integrate an ephemeris." &&
      (SimpleError.noStarState siriusB .emission).text ==
        "The bundle has no recorded state for source 2947050466531873024 and light-time role emission at this TCB. Pinpoint does not solve light time.") = true := by
  native_decide

theorem parse_error_texts :
    (ParseError.missingBundle.text == "The bundle id is missing or empty." &&
      ParseError.crustNeedsAnchor.text ==
        "A crust destination needs a non-empty DOMES number and mark." &&
      ParseError.starNeedsLightTime.text ==
        "A star destination needs a light-time role, emission or arrival." &&
      ParseError.velocityCovWithoutVelocity.text ==
        "A velocity covariance is present and the velocity is omitted." &&
      ParseError.missingPosCov.text == "The position covariance is missing.") = true := by
  native_decide

end Pinpoint
