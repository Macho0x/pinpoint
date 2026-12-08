import Pinpoint.Units
import Pinpoint.Time
import Pinpoint.Length
import Pinpoint.Record
import Pinpoint.Calendar

/-!
What a bundle must carry, and the one reference bundle used by the examples.

A bundle names the external files. It also carries the recorded states those files produced at the instants the examples use. `pinpoint` looks up a row. It does not integrate a trajectory, rotate an ITRS vector, or solve light time.

`TcbMetres` on a body or crust row is the stored barycentric coordinate. The ITRS catalog triple is a `Frac` of terrestrial metres. No function in this package turns that `Frac` into a `TcbMetres` value.

DE441 kilometres are scaled with `scaleTdbMetres`. The Gaia row is not. The star reduction is already a BCRS length built from the SI astronomical unit. The parallax uncertainty is far larger than the `L_B` scale, and this package does not pretend the catalog angle was a TDB ephemeris length.
-/
namespace Pinpoint

def metresOk (m : TcbMetres) : Bool :=
  m.frac.den > 0

def fracOk (a : Frac) : Bool :=
  a.den > 0

structure BodyRow where
  naif : NaifId
  tcb : TwoPart
  x : TcbMetres
  y : TcbMetres
  z : TcbMetres
  source : String
deriving Repr, BEq

/-- Terrestrial catalog entry. These metres are not a Pinpoint coordinate. -/
structure SiteCatalog where
  anchor : DomesMark
  itrsX : Frac
  itrsY : Frac
  itrsZ : Frac
  source : String
deriving Repr, BEq

/-- Recorded barycentric state of one DOMES mark at one TCB. -/
structure SiteState where
  anchor : DomesMark
  tcb : TwoPart
  x : TcbMetres
  y : TcbMetres
  z : TcbMetres
  source : String
deriving Repr, BEq

structure StarRow where
  sourceId : Nat
  role : LightTime
  tcb : TwoPart
  x : TcbMetres
  y : TcbMetres
  z : TcbMetres
  source : String
deriving Repr, BEq

structure Bundle where
  id : BundleId
  axisRealization : String
  ephemeris : String
  ephemerisTimeArgument : String
  ephemerisLengthUnit : String
  tephStatement : String
  earthOrientation : String
  terrestrialFrame : String
  tideConventions : String
  planetaryOrientation : String
  starCatalogName : String
  leap : LeapTable
  tdbMinusTt : String
  tolerance : String
  bodies : List BodyRow
  catalogs : List SiteCatalog
  sites : List SiteState
  stars : List StarRow
deriving Repr, BEq

def twoPartOk (t : TwoPart) : Bool :=
  (TwoPart.mk? t.day t.fracNum t.fracExp).isSome

def BodyRow.ok (row : BodyRow) : Bool :=
  twoPartOk row.tcb && metresOk row.x && metresOk row.y && metresOk row.z && !row.source.isEmpty

def SiteCatalog.ok (row : SiteCatalog) : Bool :=
  row.anchor.ok && fracOk row.itrsX && fracOk row.itrsY && fracOk row.itrsZ && !row.source.isEmpty

def SiteState.ok (row : SiteState) : Bool :=
  row.anchor.ok && twoPartOk row.tcb && metresOk row.x && metresOk row.y && metresOk row.z &&
    !row.source.isEmpty

def StarRow.ok (row : StarRow) : Bool :=
  0 < row.sourceId && twoPartOk row.tcb && metresOk row.x && metresOk row.y && metresOk row.z &&
    !row.source.isEmpty

def Bundle.rowsOk (b : Bundle) : Bool :=
  let bodiesOk := b.bodies.all BodyRow.ok
  let catalogsOk := b.catalogs.all SiteCatalog.ok
  let sitesOk := b.sites.all SiteState.ok
  let starsOk := b.stars.all StarRow.ok
  let linked := b.sites.all fun site => b.catalogs.any fun cat => cat.anchor == site.anchor
  let bodiesUnique := b.bodies.all fun row =>
    (b.bodies.filter fun other => other.naif == row.naif && TwoPart.same other.tcb row.tcb).length == 1
  let sitesUnique := b.sites.all fun row =>
    (b.sites.filter fun other => other.anchor == row.anchor && TwoPart.same other.tcb row.tcb).length == 1
  let starsUnique := b.stars.all fun row =>
    (b.stars.filter fun other =>
      other.sourceId == row.sourceId && other.role == row.role && TwoPart.same other.tcb row.tcb).length == 1
  bodiesOk && catalogsOk && sitesOk && starsOk && linked && bodiesUnique && sitesUnique && starsUnique

def Bundle.ok (b : Bundle) : Bool :=
  !b.id.value.isEmpty && !b.axisRealization.isEmpty && !b.ephemeris.isEmpty &&
    !b.ephemerisTimeArgument.isEmpty && !b.ephemerisLengthUnit.isEmpty &&
    !b.tephStatement.isEmpty && !b.earthOrientation.isEmpty && !b.terrestrialFrame.isEmpty &&
    !b.tideConventions.isEmpty && !b.planetaryOrientation.isEmpty && !b.starCatalogName.isEmpty &&
    !b.tdbMinusTt.isEmpty && !b.tolerance.isEmpty &&
    gregorianOk b.leap.first && gregorianOk b.leap.last &&
    CivilDate.le b.leap.first b.leap.last && b.rowsOk

def lookupBody (b : Bundle) (naif : NaifId) (t : TwoPart) : List BodyRow :=
  b.bodies.filter fun row => row.naif == naif && TwoPart.same row.tcb t

def lookupSite (b : Bundle) (anchor : DomesMark) (t : TwoPart) : List SiteState :=
  b.sites.filter fun row => row.anchor == anchor && TwoPart.same row.tcb t

def lookupStar (b : Bundle) (sourceId : Nat) (role : LightTime) (t : TwoPart) : List StarRow :=
  b.stars.filter fun row => row.sourceId == sourceId && row.role == role && TwoPart.same row.tcb t

/-! DE441 geometric ICRF kilometres of Earth (399) at TDB 2026-12-07 00:01:09.184,
printed by Horizons and converted to TDB-compatible metres. -/

def earthTdbX : Frac := { num := 392509851411089, den := 10000 }

def earthTdbY : Frac := { num := 648206197746769, den := 5000 }

def earthTdbZ : Frac := { num := 5621093795614089, den := 100000 }

def earthX : TcbMetres := scaleTdbMetres earthTdbX

def earthY : TcbMetres := scaleTdbMetres earthTdbY

def earthZ : TcbMetres := scaleTdbMetres earthTdbZ

def earthRow : BodyRow where
  naif := naifEarth
  tcb := eventTcb
  x := earthX
  y := earthY
  z := earthZ
  source := "DE441 geometric ICRF state of NAIF 399 from Horizons at TDB 2026-12-07 00:01:09.184. The printed kilometres were converted to metres and passed through scaleTdbMetres."

/-! Site-log approximate ITRF metres, and the separate barycentric snapshot.
The barycentric metres are the scaled difference of two Horizons vectors. They are not these ITRS numbers. -/

def grasAnchor : DomesMark := { number := "10002M006", mark := "BRASS NAIL" }

def grasCatalog : SiteCatalog where
  anchor := grasAnchor
  itrsX := { num := 4581690811, den := 1000 }
  itrsY := { num := 556114972, den := 1000 }
  itrsZ := { num := 438936088, den := 100 }
  source := "IGS site log gras.log, prepared 2023-07-13. Approximate ITRF metres, labeled IGS2020, for the brass nail. Not a barycentric coordinate."

def grasTdbX : Frac := { num := 39251610606890154943, den := 1000000000 }

def grasTdbY : Frac := { num := 25929162793126238779, den := 200000000 }

def grasTdbZ : Frac := { num := 1405383139239053279, den := 25000000 }

def grasX : TcbMetres := scaleTdbMetres grasTdbX

def grasY : TcbMetres := scaleTdbMetres grasTdbY

def grasZ : TcbMetres := scaleTdbMetres grasTdbZ

def grasState : SiteState where
  anchor := grasAnchor
  tcb := eventTcb
  x := grasX
  y := grasY
  z := grasZ
  source := "Horizons geometric ICRF position of the site-log geodetic point at the same TDB, obtained as the Earth SSB vector minus the Earth-from-site vector, then scaleTdbMetres. Horizons named ITRF93. No plate motion is applied."

/-! Gaia DR3 2947050466531873024 at epoch 2016.0.
Nearest SI metre of the published right ascension, declination, and parallax. `scaleTdbMetres` is not applied. -/

def siriusB : Nat := 2947050466531873024

def siriusX : TcbMetres := { frac := { num := -15444620981312344, den := 1 } }

def siriusY : TcbMetres := { frac := { num := 77386785696835201, den := 1 } }

def siriusZ : TcbMetres := { frac := { num := -23706442928725344, den := 1 } }

def siriusRow : StarRow where
  sourceId := siriusB
  role := .emission
  tcb := starTcb
  x := siriusX
  y := siriusY
  z := siriusZ
  source := "Gaia DR3 I/355 source 2947050466531873024 at epoch 2016.0. SI metres from the published angles and parallax, rounded to the nearest metre. Light time is not solved. scaleTdbMetres is not applied."

def referenceBundle : Bundle where
  id := { value := "reference-snapshot" }
  axisRealization := "ICRF, from the DE441 Horizons vectors and the Gaia DR3 ICRS angles."
  ephemeris := "JPL DE441 through the Horizons API. Geometric states. No SPK file hash is stored."
  ephemerisTimeArgument := "TDB. The periodic TDB-minus-TT term is set to zero, so the TDB argument equals the TT reading."
  ephemerisLengthUnit := "DE441 kilometres are TDB-compatible lengths. Body and crust rows pass through scaleTdbMetres. The star row is a Gaia parallax reduction in SI metres and does not."
  tephStatement := "DE441 is evaluated at TDB. This bundle does not apply a separate Teph-to-TDB rate."
  earthOrientation := "Horizons printed ITRF93 as the pole and equator of the GRAS geodetic reduction. No IERS EOP file is stored."
  terrestrialFrame := "IGS site log gras.log, prepared 2023-07-13. Approximate ITRF position, labeled IGS2020, for DOMES 10002M006."
  tideConventions := "None. The crust row is not a tide model."
  planetaryOrientation := "None for a body center. The crust reduction uses the Horizons ITRF93 geodetic model."
  starCatalogName := "Gaia DR3 catalog I/355, source 2947050466531873024, epoch 2016.0."
  leap := bulletinC72
  tdbMinusTt := "Omitted. The periodic series is not evaluated."
  tolerance := "Printed Horizons digits are kept exactly and then scaled for DE441 lengths. The omitted periodic TDB-minus-TT term is at most about 2 ms. The Gaia metre is the central parallax rounded to the nearest metre. The parallax uncertainty is much larger."
  bodies := [earthRow]
  catalogs := [grasCatalog]
  sites := [grasState]
  stars := [siriusRow]

theorem reference_bundle_ok : referenceBundle.ok = true := by
  native_decide

theorem gras_barycentric_is_not_the_itrs_triple :
    (Frac.same grasX.frac grasCatalog.itrsX = false &&
      Frac.same grasY.frac grasCatalog.itrsY = false &&
      Frac.same grasZ.frac grasCatalog.itrsZ = false) = true := by
  native_decide

end Pinpoint
