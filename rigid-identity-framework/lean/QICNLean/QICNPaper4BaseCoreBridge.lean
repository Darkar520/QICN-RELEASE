import QICNLean.QICNPaper4Validation
import QICNLean.QICNPaperVPredicates

/-! Paper IV, packet authorization and the necessary policy-off contrast.
The external statistical procedures supply estimates and adjusted p-values.
The results concern the decision rule, not calibration of those procedures.
BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false
-/
namespace QICNLean.Paper4.Bridge
open QICNLean.PaperVPredicates
noncomputable section
open scoped Classical

structure Payload where
  tick : ℕ
  seed : ℕ
  versionHash : String
  tripleHash : String
  metrics : List ℝ
  sensorSummary : List ℝ

structure Packet where
  data : Payload
  checksum : String
  claimedReplay : Bool
  criticalState : List ℝ

structure Manifest where
  digest : Payload → String
  schema : Payload → Prop
  seed : ℕ
  versionHash : String
  tripleHash : String
  reference : ℕ → List ℝ
  replayTolerance : List ℝ → List ℝ → Prop

inductive Check where
  | checksum | schema | seed | version | triple | replay

def passes (m : Manifest) (k : Packet) : Check → Prop
  | .checksum => k.checksum = m.digest k.data
  | .schema => m.schema k.data
  | .seed => k.data.seed = m.seed
  | .version => k.data.versionHash = m.versionHash
  | .triple => k.data.tripleHash = m.tripleHash
  | .replay => k.claimedReplay = true →
      m.replayTolerance k.criticalState (m.reference k.data.tick)

def admissible (m : Manifest) (k : Packet) : Bool := decide (∀ c, passes m k c)

def authorize (m : Manifest) (k : Packet) (condition : Prop) : ℕ :=
  (admissible m k).toNat * (decide condition).toNat

theorem authorize_iff (m : Manifest) (k : Packet) (q : Prop) :
    authorize m k q = 1 ↔
    (k.checksum = m.digest k.data ∧ m.schema k.data ∧ k.data.seed = m.seed ∧
     k.data.versionHash = m.versionHash ∧ k.data.tripleHash = m.tripleHash ∧
     (k.claimedReplay = true → m.replayTolerance k.criticalState (m.reference k.data.tick))) ∧ q := by
  have h : (∀ c, passes m k c) ↔
      passes m k .checksum ∧ passes m k .schema ∧ passes m k .seed ∧
      passes m k .version ∧ passes m k .triple ∧ passes m k .replay := by
    constructor
    · intro a
      exact ⟨a _, a _, a _, a _, a _, a _⟩
    · rintro ⟨a,b,c,d,e,f⟩ i
      cases i <;> assumption
  simp [authorize, admissible, h]
  intro _
  rfl

/-- paper4:proposition:integrity-first-inference-l229. Each failed check
annihilates both products, for arbitrary significance and support conditions. -/
theorem integrity_first_inference (m : Manifest) (k : Packet) (p α : ℝ)
    (support : Prop) (c : Check) (failure : ¬ passes m k c) :
    admissible m k = false ∧ authorize m k (p ≤ α) = 0 ∧ authorize m k support = 0 := by
  have h : admissible m k = false := by
    simp only [admissible, decide_eq_false_iff_not]
    exact fun a => failure (a c)
  exact ⟨h, integrity_first _ _ h, integrity_first _ _ h⟩

variable {X U I : Type} {Y : I → Type} [MetricSpace X] [∀ i, MetricSpace (Y i)]
variable {S : AdmissibleSystem X U I Y} {A : Set X}

/-- A specific decoder with its intervention, sham and compression witnesses.
No policy contrast or support decision is a field of the certificate. -/
structure Decoder (S : AdmissibleSystem X U I Y) (A : Set X) (L : Type) [MetricSpace L] where
  i : I
  project : Y i → ℝ
  decode : ℝ → L
  sigma : ℝ
  radius : ℝ
  miss : ℝ
  fp : ℝ
  distortion : ℝ
  horizon : ℕ
  bits : ℕ
  sham : (ℕ → U) → Prop
  targetPop : Set X
  shamPop : Set X
  treatment : ℕ → U
  control : ℕ → U
  t : ℕ
  s : ℕ
  encode : L → Fin (2 ^ bits)
  restore : Fin (2 ^ bits) → L

variable {L : Type} [MetricSpace L]

def Decoder.signal (d : Decoder S A L) (x : X) := d.project (S.readout d.i x)
def Decoder.label (d : Decoder S A L) (x : X) := d.decode (d.signal x)

def Decoder.valid (d : Decoder S A L) : Prop :=
  0 < d.sigma ∧ 0 < d.radius ∧ 1 ≤ d.horizon ∧
  0 ≤ d.miss ∧ d.miss < 1 ∧ 0 ≤ d.fp ∧ d.fp < 1 ∧ 0 ≤ d.distortion ∧
  (∃ x ∈ A, ∃ y ∈ A, d.label x ≠ d.label y) ∧
  (∀ x ∈ A, ∀ y ∈ A, d.label x ≠ d.label y → d.sigma ≤ |d.signal x - d.signal y|) ∧
  (∀ x ∈ A, ∀ r, |r - d.signal x| ≤ d.radius → d.decode r = d.label x) ∧
  (∃ u, d.sham u) ∧
  (∀ x ∈ A, ∀ u, d.sham u → ∀ T ≥ d.horizon, ∀ t ≤ T,
    d.label (iterTraj S.Phi u x t) = d.label x) ∧
  d.targetPop.Nonempty ∧ d.targetPop ⊆ A ∧ d.horizon ≤ d.t ∧
  (∀ x ∈ d.targetPop, d.label (iterTraj S.Phi d.treatment x d.t) ≠ d.label x) ∧
  d.shamPop.Nonempty ∧ d.shamPop ⊆ A ∧ d.sham d.control ∧ d.horizon ≤ d.s ∧
  (∀ x ∈ d.shamPop, d.label (iterTraj S.Phi d.control x d.s) = d.label x) ∧
  (∀ c, dist (d.restore (d.encode c)) c ≤ d.distortion)

theorem Decoder.legible (d : Decoder S A L) (h : d.valid) : SatisfiesIleg S A :=
  ⟨⟨L, inferInstance, d.i, d.project, d.decode, d.sigma, d.radius, d.miss, d.fp,
    d.distortion, d.horizon, d.bits, d.sham, d.targetPop, d.shamPop, d.treatment,
    d.control, d.t, d.s, d.encode, d.restore, h⟩⟩

structure Certificate (S : AdmissibleSystem X U I Y) (A : Set X) (L : Type) [MetricSpace L] where
  margins : MarginVector
  decoder : Decoder S A L
  persistence : SatisfiesIper S A margins.deltaPer
  rigidity : SatisfiesIri S A margins.deltaRi
  integration : SatisfiesIint S A margins.deltaInt
  continuity : SatisfiesIcont S A margins.deltaCont
  differentiation : SatisfiesIdiff S A margins.deltaDiff
  legibility : decoder.valid
  ledger : Fin 6 → List String
  traced : ∀ i, ledger i ≠ []

theorem Certificate.conjunctive (c : Certificate S A L) : SatisfiesCop S A c.margins :=
  ⟨c.persistence, c.rigidity, c.integration, c.continuity, c.differentiation,
   c.decoder.legible c.legibility⟩

/-- Both arms receive the same observation of the initial state, have the
same schedule grammar and pay according to one declared cost functional.
The policy switch is the sole parameter of the frozen controller. -/
structure Design (c : Certificate S A L) (Info : Type) (N : ℕ) where
  initial : Fin N → A
  info : A → Info
  controller : Bool → Info → ℕ → U
  rivals : Set (Info → ℕ → U)
  cost : (ℕ → U) → ℝ
  cap : ℝ
  time : ℕ
  endpoint : L → ℝ
  estimate : (Fin N → ℝ) → ℝ
  holmP : (Fin N → ℝ) → (Fin N → ℝ) → ℝ
  lowerCI : (Fin N → ℝ) → (Fin N → ℝ) → ℝ
  alpha : ℝ
  floor : ℝ
  band : ℝ
  thresholds : 0 < alpha ∧ alpha < 1 ∧ 0 < floor ∧ 0 < band
  minimum : ℕ
  manifest : Bool → Fin N → Manifest
  packet : Bool → Fin N → Packet
  metric : Payload → ℝ
  present : Bool → Fin N → Prop
  parseable : Bool → Fin N → Prop
  executable : Bool → Fin N → Prop
  configuration : Bool → Fin N → Prop
  scenario : Bool → Fin N → Prop
  actuators : Bool → Fin N → Prop
  workspace : Bool → Fin N → Prop
  metricContract : Bool → Fin N → Prop
  registered : Bool → Fin N → Prop
  inCell : Bool → Fin N → Prop
  blindSelection : Bool → Fin N → Prop
  withinRuntime : Bool → Fin N → Prop
  exclusionsLogged : Prop
  custody : Prop
  heuristic : Prop
  plannerOff : Prop
  worldModelOff : Prop

namespace Design
variable {c : Certificate S A L} {Info : Type} {N : ℕ} (d : Design c Info N)

def schedule (on : Bool) (j : Fin N) := d.controller on (d.info (d.initial j))
def state (on : Bool) (j : Fin N) := iterTraj S.Phi (d.schedule on j) (d.initial j).val d.time
def scores (on : Bool) (j : Fin N) := d.endpoint (c.decoder.label (d.state on j))

theorem stays (on : Bool) (j : Fin N) : d.state on j ∈ A :=
  iterTraj_mem_of_invariant S.Phi c.persistence.hForwardInvariant _ (d.initial j).property _

def checks (on : Bool) (j : Fin N) : Prop :=
  d.present on j ∧ d.parseable on j ∧ d.executable on j ∧ d.configuration on j ∧
  d.scenario on j ∧ d.actuators on j ∧ d.workspace on j ∧ d.metricContract on j ∧
  d.registered on j ∧ d.inCell on j ∧ d.blindSelection on j ∧ d.withinRuntime on j ∧
  d.cost (d.schedule on j) ≤ d.cap ∧ d.metric (d.packet on j).data = d.scores on j

def authorized : Prop :=
  (∀ on j, authorize (d.manifest on j) (d.packet on j) (d.checks on j) = 1) ∧
  (∀ on, d.controller on ∈ d.rivals) ∧ d.exclusionsLogged ∧ d.custody ∧
  d.heuristic ∧ d.plannerOff ∧ d.worldModelOff ∧ 0 < N ∧ d.minimum ≤ N

def delta := d.estimate (d.scores true) - d.estimate (d.scores false)
def adjusted := d.holmP (d.scores true) (d.scores false)
def lower := d.lowerCI (d.scores true) (d.scores false)

/-- Numeric implementation of the hierarchical decision with an oriented
endpoint. A confidence interval touching the closed band is inconclusive. -/
def count : ℕ :=
  (decide d.authorized).toNat * (decide (0 < d.delta)).toNat *
  (decide (d.adjusted ≤ d.alpha)).toNat * (decide (d.floor ≤ d.delta)).toNat *
  (decide (d.band < d.lower)).toNat

theorem decision :
    d.count = 1 ↔ escalate d.authorized (0 < d.delta) (d.adjusted ≤ d.alpha)
      (d.floor ≤ d.delta ∧ d.band < d.lower) := by
  simp [count, escalate, and_assoc]

theorem eligibility (h : d.count = 1) (on : Bool) (j : Fin N) :
    SatisfiesCop S A c.margins ∧ d.state on j ∈ A ∧ d.controller on ∈ d.rivals ∧
    (∀ a, passes (d.manifest on j) (d.packet on j) a) ∧ d.checks on j := by
  have ha := (d.decision.mp h).1
  have hp := ha.1 on j
  simp [authorize, admissible] at hp
  exact ⟨c.conjunctive, d.stays on j, ha.2.1 on, hp⟩

/-- paper4:corollary:corollary-l273. Failure of this required contrast
blocks integration escalation regardless of unrelated favorable endpoints. -/
theorem policy_off_blocks (failure : d.delta ≤ 0 ∨ d.alpha < d.adjusted ∨
    d.delta < d.floor ∨ d.lower ≤ d.band) : d.count ≠ 1 := by
  apply mt d.decision.mp
  apply policy_off
  rintro ⟨hd, hs, he, hb⟩
  rcases failure with h | h | h | h
  · exact hd.not_ge h
  · exact hs.not_gt h
  · exact he.not_gt h
  · exact hb.not_ge h

end Design
end
end QICNLean.Paper4.Bridge
