import Pinpoint.Units
import Pinpoint.Time

/-!
The Pinpoint record and the only parser.

`Identity` makes the illegal combinations unrepresentable. `parse` is the boundary that reads a raw record into that type. A missing velocity is `none`. A present velocity of zero is a real velocity. A star carries a positive source id and a light-time role, emission or arrival.
-/

namespace Pinpoint

structure BundleId where
  value : String
deriving Repr, BEq, DecidableEq

def BundleId.mk? (value : String) : Option BundleId :=
  if value.isEmpty then none else some { value }

/-- NAIF body id. Spacecraft ids may be negative, so the wrapper does not reject a sign. -/
structure NaifId where
  id : Int
deriving Repr, BEq, DecidableEq

def naifSsb : NaifId := { id := 0 }

def naifEarthMoonBarycenter : NaifId := { id := 3 }

def naifMoon : NaifId := { id := 301 }

def naifEarth : NaifId := { id := 399 }

theorem earth_is_not_the_barycenter : naifEarth ≠ naifEarthMoonBarycenter := by
  native_decide

/-- IERS DOMES installation plus the physical mark on that installation. -/
structure DomesMark where
  number : String
  mark : String
deriving Repr, BEq, DecidableEq

def DomesMark.ok (mark : DomesMark) : Bool :=
  !mark.number.isEmpty && !mark.mark.isEmpty

inductive LightTime where
  | emission
  | arrival
deriving Repr, BEq, DecidableEq

inductive Identity where
  | crust (anchor : DomesMark)
  | bodyGrid (body : NaifId)
  | comoving (target : NaifId)
  | star (sourceId : Nat) (role : LightTime)
  | inertial
deriving Repr, BEq, DecidableEq

structure Vel where
  x : TcbMetresPerSecond
  y : TcbMetresPerSecond
  z : TcbMetresPerSecond
deriving Repr, BEq, DecidableEq

structure PosCov where
  xx : SquareMetres
  yy : SquareMetres
  zz : SquareMetres
  xy : SquareMetres
  xz : SquareMetres
  yz : SquareMetres
deriving Repr, BEq, DecidableEq

structure VelCov where
  xx : SquareMetresPerSecondSquared
  yy : SquareMetresPerSecondSquared
  zz : SquareMetresPerSecondSquared
  xy : SquareMetresPerSecondSquared
  xz : SquareMetresPerSecondSquared
  yz : SquareMetresPerSecondSquared
deriving Repr, BEq, DecidableEq

def zeroSquare : SquareMetres := { frac := { num := 0, den := 1 } }

def zeroSquareRate : SquareMetresPerSecondSquared := { frac := { num := 0, den := 1 } }

def PosCov.zeros : PosCov where
  xx := zeroSquare
  yy := zeroSquare
  zz := zeroSquare
  xy := zeroSquare
  xz := zeroSquare
  yz := zeroSquare

def VelCov.zeros : VelCov where
  xx := zeroSquareRate
  yy := zeroSquareRate
  zz := zeroSquareRate
  xy := zeroSquareRate
  xz := zeroSquareRate
  yz := zeroSquareRate

inductive KindTag where
  | crust
  | bodyGrid
  | comoving
  | star
  | inertial
deriving Repr, BEq, DecidableEq

/-- External record. Numbers are already on the stored brands. The TDB scale is not applied here. -/
structure Raw where
  day : Int := 2453144
  fracNum : Int := 5003725
  fracExp : Nat := 7
  x : Frac := { num := 0, den := 1 }
  y : Frac := { num := 0, den := 1 }
  z : Frac := { num := 0, den := 1 }
  velocity : Option (Frac × Frac × Frac) := none
  velCov : Option VelCov := none
  bundle : Option String := some "bundle"
  kind : KindTag := .inertial
  anchor : Option DomesMark := none
  body : Option Int := none
  target : Option Int := none
  sourceId : Option Nat := none
  lightTime : Option LightTime := none
  posCov : Option PosCov := some PosCov.zeros
deriving Repr, BEq, DecidableEq

inductive ParseError where
  | missingBundle
  | badFraction
  | badCoordinate
  | badVelocity
  | velocityCovWithoutVelocity
  | crustNeedsAnchor
  | crustForbidsOther
  | bodyGridNeedsBody
  | bodyGridForbidsAnchor
  | bodyGridForbidsOther
  | comovingNeedsTarget
  | comovingForbidsOther
  | starNeedsSource
  | starNeedsLightTime
  | starForbidsOther
  | inertialForbidsBody
  | inertialForbidsAnchor
  | missingPosCov
deriving Repr, BEq, DecidableEq

def identityOf (r : Raw) : Except ParseError Identity :=
  match r.kind with
  | .crust =>
      match r.anchor with
      | none => .error .crustNeedsAnchor
      | some mark =>
          if !mark.ok then .error .crustNeedsAnchor
          else if r.body.isSome || r.target.isSome || r.sourceId.isSome || r.lightTime.isSome then
            .error .crustForbidsOther
          else .ok (.crust mark)
  | .bodyGrid =>
      if r.anchor.isSome then .error .bodyGridForbidsAnchor
      else if r.target.isSome || r.sourceId.isSome || r.lightTime.isSome then
        .error .bodyGridForbidsOther
      else
        match r.body with
        | none => .error .bodyGridNeedsBody
        | some id => .ok (.bodyGrid { id })
  | .comoving =>
      if r.anchor.isSome || r.body.isSome || r.sourceId.isSome || r.lightTime.isSome then
        .error .comovingForbidsOther
      else
        match r.target with
        | none => .error .comovingNeedsTarget
        | some id => .ok (.comoving { id })
  | .star =>
      if r.anchor.isSome || r.body.isSome || r.target.isSome then .error .starForbidsOther
      else
        match r.sourceId, r.lightTime with
        | some 0, _ => .error .starNeedsSource
        | none, _ => .error .starNeedsSource
        | some _, none => .error .starNeedsLightTime
        | some sourceId, some role => .ok (.star sourceId role)
  | .inertial =>
      if r.sourceId.isSome || r.lightTime.isSome || r.body.isSome || r.target.isSome then
        .error .inertialForbidsBody
      else if r.anchor.isSome then .error .inertialForbidsAnchor
      else .ok .inertial

structure Pinpoint where
  tcb : TwoPart
  x : TcbMetres
  y : TcbMetres
  z : TcbMetres
  vel : Option Vel
  bundle : BundleId
  identity : Identity
  posCov : PosCov
  velCov : Option VelCov
deriving Repr, BEq, DecidableEq

def parse (r : Raw) : Except ParseError Pinpoint := do
  let bundle ← match r.bundle with
    | none => .error ParseError.missingBundle
    | some value =>
        match BundleId.mk? value with
        | none => .error ParseError.missingBundle
        | some id => .ok id
  let tcb ← match TwoPart.mk? r.day r.fracNum r.fracExp with
    | none => .error ParseError.badFraction
    | some t => .ok t
  if r.x.den ≤ 0 || r.y.den ≤ 0 || r.z.den ≤ 0 then
    throw ParseError.badCoordinate
  let vel ← match r.velocity with
    | none => pure (none : Option Vel)
    | some (vx, vy, vz) =>
        if vx.den ≤ 0 || vy.den ≤ 0 || vz.den ≤ 0 then
          throw ParseError.badVelocity
        else
          pure (some {
            x := { frac := vx }
            y := { frac := vy }
            z := { frac := vz }
          })
  if r.velocity.isNone && r.velCov.isSome then
    throw ParseError.velocityCovWithoutVelocity
  let identity ← identityOf r
  let posCov ← match r.posCov with
    | none => .error ParseError.missingPosCov
    | some cov => .ok cov
  pure {
    tcb
    x := { frac := r.x }
    y := { frac := r.y }
    z := { frac := r.z }
    vel
    bundle
    identity
    posCov
    velCov := r.velCov
  }

def exampleRaw : Raw := {}

def zeroFrac : Frac := { num := 0, den := 1 }

def rejects (r : Raw) (e : ParseError) : Bool :=
  match parse r with
  | .error got => got == e
  | .ok _ => false

def velocityIs (r : Raw) (expected : Option Vel) : Bool :=
  match parse r with
  | .ok p => p.vel == expected
  | .error _ => false

def identityIs (r : Raw) (expected : Identity) : Bool :=
  match parse r with
  | .ok p => p.identity == expected
  | .error _ => false

theorem missing_bundle :
    rejects { exampleRaw with bundle := none } .missingBundle = true := by
  native_decide

theorem empty_bundle :
    rejects { exampleRaw with bundle := some "" } .missingBundle = true := by
  native_decide

theorem bad_fraction :
    rejects { exampleRaw with fracNum := -1 } .badFraction = true := by
  native_decide

theorem bad_coordinate :
    rejects { exampleRaw with x := { num := 1, den := 0 } } .badCoordinate = true := by
  native_decide

theorem inertial_rejects_body :
    rejects { exampleRaw with body := some naifEarth.id } .inertialForbidsBody = true := by
  native_decide

theorem inertial_rejects_anchor :
    rejects { exampleRaw with anchor := some { number := "10002M006", mark := "ARP" } }
        .inertialForbidsAnchor = true := by
  native_decide

theorem crust_rejects_missing_anchor :
    rejects { exampleRaw with kind := .crust } .crustNeedsAnchor = true := by
  native_decide

theorem crust_rejects_empty_mark :
    rejects { exampleRaw with
      kind := .crust
      anchor := some { number := "10002M006", mark := "" } }
        .crustNeedsAnchor = true := by
  native_decide

theorem crust_rejects_body :
    rejects { exampleRaw with
      kind := .crust
      anchor := some { number := "10002M006", mark := "ARP" }
      body := some naifEarth.id }
        .crustForbidsOther = true := by
  native_decide

theorem body_grid_needs_body :
    rejects { exampleRaw with kind := .bodyGrid } .bodyGridNeedsBody = true := by
  native_decide

theorem comoving_needs_target :
    rejects { exampleRaw with kind := .comoving } .comovingNeedsTarget = true := by
  native_decide

theorem missing_position_covariance :
    rejects { exampleRaw with posCov := none } .missingPosCov = true := by
  native_decide

theorem velocity_covariance_requires_velocity :
    rejects { exampleRaw with velCov := some VelCov.zeros } .velocityCovWithoutVelocity = true := by
  native_decide

theorem unknown_velocity_is_not_zero :
    velocityIs exampleRaw none = true := by
  native_decide

theorem present_zero_velocity :
    velocityIs { exampleRaw with velocity := some (zeroFrac, zeroFrac, zeroFrac) }
        (some { x := { frac := zeroFrac }, y := { frac := zeroFrac }, z := { frac := zeroFrac } })
      = true := by
  native_decide

theorem crust_ok :
    identityIs { exampleRaw with
      kind := .crust
      anchor := some { number := "10002M006", mark := "ARP" } }
        (.crust { number := "10002M006", mark := "ARP" }) = true := by
  native_decide

theorem body_grid_ok :
    identityIs { exampleRaw with kind := .bodyGrid, body := some naifEarth.id }
        (.bodyGrid naifEarth) = true := by
  native_decide

theorem comoving_ok :
    identityIs { exampleRaw with kind := .comoving, target := some naifMoon.id }
        (.comoving naifMoon) = true := by
  native_decide

theorem star_needs_source :
    rejects { exampleRaw with kind := .star, lightTime := some .arrival } .starNeedsSource = true := by
  native_decide

theorem star_rejects_zero_source :
    rejects { exampleRaw with kind := .star, sourceId := some 0, lightTime := some .arrival }
        .starNeedsSource = true := by
  native_decide

theorem star_needs_light_time :
    rejects { exampleRaw with kind := .star, sourceId := some 1 } .starNeedsLightTime = true := by
  native_decide

theorem star_ok :
    identityIs { exampleRaw with kind := .star, sourceId := some 1, lightTime := some .emission }
        (.star 1 .emission) = true := by
  native_decide

theorem inertial_rejects_light_time :
    rejects { exampleRaw with lightTime := some .arrival } .inertialForbidsBody = true := by
  native_decide

theorem inertial_ok : identityIs exampleRaw .inertial = true := by
  native_decide

/-- Frame origin at `T_0` plus 10000 days. The README tells a reader to select this destination. -/
def selectedRaw : Raw where
  day := plus10000.day
  fracNum := plus10000.fracNum
  fracExp := plus10000.fracExp
  x := { num := 0, den := 1 }
  y := { num := 0, den := 1 }
  z := { num := 0, den := 1 }
  velocity := none
  velCov := none
  bundle := some "example-origin"
  kind := .inertial
  anchor := none
  body := none
  target := none
  sourceId := none
  lightTime := none
  posCov := some PosCov.zeros

def selectedIs (expected : Pinpoint) : Bool :=
  match parse selectedRaw with
  | .ok got => got == expected
  | .error _ => false

theorem selected_parses :
    selectedIs {
      tcb := plus10000
      x := { frac := { num := 0, den := 1 } }
      y := { frac := { num := 0, den := 1 } }
      z := { frac := { num := 0, den := 1 } }
      vel := none
      bundle := { value := "example-origin" }
      identity := .inertial
      posCov := PosCov.zeros
      velCov := none
    } = true := by
  native_decide

/-- One sentence for each rejection. The order of `parse` is unchanged. -/
def ParseError.text : ParseError → String
  | .missingBundle => "The bundle id is missing or empty."
  | .badFraction => "The fraction of the day is below 0 or at least 1."
  | .badCoordinate => "A coordinate denominator is 0 or negative."
  | .badVelocity => "A velocity denominator is 0 or negative."
  | .velocityCovWithoutVelocity => "A velocity covariance is present and the velocity is omitted."
  | .crustNeedsAnchor => "A crust destination needs a non-empty DOMES number and mark."
  | .crustForbidsOther => "A crust destination cannot carry a body, target, source id, or light-time role."
  | .bodyGridNeedsBody => "A bodyGrid destination needs a NAIF id."
  | .bodyGridForbidsAnchor => "A bodyGrid destination cannot carry a DOMES anchor."
  | .bodyGridForbidsOther => "A bodyGrid destination cannot carry a target, source id, or light-time role."
  | .comovingNeedsTarget => "A comoving destination needs a NAIF target id."
  | .comovingForbidsOther => "A comoving destination cannot carry an anchor, body, source id, or light-time role."
  | .starNeedsSource => "A star destination needs a source id greater than 0."
  | .starNeedsLightTime => "A star destination needs a light-time role, emission or arrival."
  | .starForbidsOther => "A star destination cannot carry an anchor, body, or target."
  | .inertialForbidsBody => "An inertial destination cannot carry a body, target, source id, or light-time role."
  | .inertialForbidsAnchor => "An inertial destination cannot carry a DOMES anchor."
  | .missingPosCov => "The position covariance is missing."

end Pinpoint
