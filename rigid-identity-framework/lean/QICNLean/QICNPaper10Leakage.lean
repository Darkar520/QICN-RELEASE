import QICNLean.QICNPaper10Adjudication
import Mathlib.MeasureTheory.Integral.Prod

-- Keep the project MIT header convention.
set_option linter.style.header false in
/-! Arbitrary observation spaces and randomized adjudication under the two leakage models. -/
namespace QICNLean.Paper10

open MeasureTheory
noncomputable section

variable {Ω Y U : Type*} [MeasurableSpace Ω] [MeasurableSpace Y] [MeasurableSpace U]

/-- Conditional probabilities after integrating out independent randomization.
The decision depends on the observation alone. The remaining probability is abstention. -/
structure Rule (Y : Type*) [MeasurableSpace Y] where
  pos : Y → ℝ
  neg : Y → ℝ
  mpos : Measurable pos
  mneg : Measurable neg
  loPos : ∀ y, 0 ≤ pos y
  loNeg : ∀ y, 0 ≤ neg y
  total : ∀ y, pos y + neg y ≤ 1

namespace Rule

variable (r : Rule Y)

def cover (y : Y) := r.pos y + r.neg y

def signed (y : Y) := r.pos y - r.neg y

def wrong (y : Y) (label : ℝ) := if label = 1 then r.neg y else r.pos y

theorem signed_bound (y : Y) : |r.signed y| ≤ 1 := by
  unfold signed
  rw [abs_le]
  constructor <;> linarith [r.loPos y, r.loNeg y, r.total y]

theorem point (y : Y) {l : ℝ} (hl : l = -1 ∨ l = 1) :
    0 ≤ r.wrong y l ∧ r.wrong y l ≤ r.cover y ∧
    r.wrong y l - r.cover y / 2 = -(l * r.signed y) / 2 := by
  rcases hl with rfl | rfl <;> norm_num [wrong, cover, signed] <;>
    refine ⟨?_, ?_, ?_⟩ <;> linarith [r.loPos y, r.loNeg y]

variable (μ : Measure Ω) [IsProbabilityMeasure μ]

theorem integrals {obs : Ω → Y} {l : Ω → ℝ}
    (ho : Measurable obs) (hl : Measurable l) (hs : ∀ ω, l ω = -1 ∨ l ω = 1) :
    Integrable (fun ω => r.cover (obs ω)) μ ∧
    Integrable (fun ω => r.wrong (obs ω) (l ω)) μ ∧
    (∫ ω, r.cover (obs ω) ∂μ) ≤ 1 := by
  have hb : Integrable (fun ω => r.cover (obs ω)) μ := by
    apply Integrable.of_bound (((r.mpos.add r.mneg).comp ho).aestronglyMeasurable) 1
    exact Filter.Eventually.of_forall fun ω => by
      rw [Real.norm_eq_abs, Function.comp_apply, abs_of_nonneg (add_nonneg (r.loPos _) (r.loNeg _))]
      exact r.total _
  have hw : Measurable (fun ω => r.wrong (obs ω) (l ω)) :=
    Measurable.ite (measurableSet_eq_fun hl measurable_const) (r.mneg.comp ho) (r.mpos.comp ho)
  refine ⟨hb, hb.mono' hw.aestronglyMeasurable ?_, ?_⟩
  · exact Filter.Eventually.of_forall fun ω => by
      have h := r.point (obs ω) (hs ω)
      rw [Real.norm_eq_abs, abs_of_nonneg h.1]
      exact h.2.1
  · simpa using integral_mono hb (integrable_const (1 : ℝ)) (fun ω => r.total (obs ω))

def coverage (obs : Ω → Y) := ∫ ω, r.cover (obs ω) ∂μ

def loss (obs : Ω → Y) (l : Ω → ℝ) (γ : ℝ) :=
  (∫ ω, r.wrong (obs ω) (l ω) ∂μ) + γ * (1 - r.coverage μ obs)

omit [IsProbabilityMeasure μ] in
theorem centered {obs : Ω → Y} {l mask : Ω → ℝ}
    (hs : ∀ ω, l ω = -1 ∨ l ω = 1) (bal : balanced μ obs l mask) :
    ∫ ω, mask ω * (r.wrong (obs ω) (l ω) - r.cover (obs ω) / 2) ∂μ = 0 := by
  simp_rw [fun ω => (r.point (obs ω) (hs ω)).2.2]
  exact balanced_reference μ obs l mask r.signed (r.mpos.sub r.mneg) r.signed_bound bal

theorem clean_null {obs : Ω → Y} {l d : Ω → ℝ} {γ p : ℝ}
    (ho : Measurable obs) (hl : Measurable l) (hs : ∀ ω, l ω = -1 ∨ l ω = 1)
    (hd : Measurable d) (bit : ∀ ω, d ω = 0 ∨ d ω = 1) (cap : ∫ ω, d ω ∂μ ≤ p)
    (bal : balanced μ obs l (fun ω => 1 - d ω)) (hg : 1 / 2 ≤ γ) :
    bound γ (r.coverage μ obs) (p / 2) ≤ r.loss μ obs l γ ∧
    (1 - p) / 2 ≤ r.loss μ obs l γ := by
  obtain ⟨hb, hw, top⟩ := r.integrals μ ho hl hs
  have hi : Integrable d μ := Integrable.of_bound hd.aestronglyMeasurable 1
    (Filter.Eventually.of_forall fun ω => by rcases bit ω with h | h <;> simp [h])
  suffices h : bound γ (r.coverage μ obs) (p / 2) ≤ r.loss μ obs l γ from
    ⟨h, (forced_minimum (p := p) hg top).1.trans h⟩
  refine risk_bound μ _ _ _ (fun ω => d ω / 2) γ _ hb hw ?_ (hi.div_const 2)
    (fun ω => (r.point (obs ω) (hs ω)).1) (r.centered μ hs bal) ?_ ?_
  · exact (hw.sub (hb.div_const 2)).bdd_mul
      ((measurable_const.sub hd).aestronglyMeasurable) (c := 1)
      (Filter.Eventually.of_forall fun ω => by rcases bit ω with h | h <;> simp [h])
  · rw [integral_div]
    linarith
  · intro ω
    have h := r.point (obs ω) (hs ω)
    exact (leakage_point _ _ _ _ _ (r.total (obs ω)) h.1 h.2.1
      (r.total (obs ω)) (bit ω) (fun _ => ⟨rfl, rfl⟩)).1

theorem coupling_null {obs ref : Ω → Y} {l d : Ω → ℝ} {γ p : ℝ}
    (ho : Measurable obs) (hr : Measurable ref) (hl : Measurable l)
    (hs : ∀ ω, l ω = -1 ∨ l ω = 1)
    (hd : Measurable d) (bit : ∀ ω, d ω = 0 ∨ d ω = 1) (cap : ∫ ω, d ω ∂μ ≤ p)
    (bal : balanced μ ref l (fun _ => 1)) (agree : ∀ ω, d ω = 0 → obs ω = ref ω)
    (hg : 1 / 2 ≤ γ) :
    bound γ (r.coverage μ obs) p ≤ r.loss μ obs l γ ∧
    max 0 (1 / 2 - p) ≤ r.loss μ obs l γ := by
  obtain ⟨hb, hw, top⟩ := r.integrals μ ho hl hs
  obtain ⟨hb₀, hw₀, _⟩ := r.integrals μ hr hl hs
  have hi : Integrable d μ := Integrable.of_bound hd.aestronglyMeasurable 1
    (Filter.Eventually.of_forall fun ω => by rcases bit ω with h | h <;> simp [h])
  suffices h : bound γ (r.coverage μ obs) p ≤ r.loss μ obs l γ from
    ⟨h, (forced_minimum (p := p) hg top).2.trans h⟩
  have center := r.centered μ hs bal
  simp only [one_mul] at center
  refine risk_bound μ _ _ _ d γ _ hb hw (hw₀.sub (hb₀.div_const 2)) hi
    (fun ω => (r.point (obs ω) (hs ω)).1) center cap ?_
  intro ω
  exact (leakage_point _ _ _ _ _ (r.total (obs ω)) (r.point (obs ω) (hs ω)).1
    (r.point (ref ω) (hs ω)).2.1 (r.total (ref ω)) (bit ω)
    (fun h => by simp [agree ω h, cover])).2

end Rule

/-- The same balance condition holds after adjoining an independent decision seed. -/
theorem independent_seed (μ : Measure Ω) (ν : Measure U)
    [IsProbabilityMeasure μ] [IsProbabilityMeasure ν] (obs : Ω → Y) (l mask : Ω → ℝ)
    (ho : Measurable obs) (hl : Measurable l) (hm : Measurable mask)
    (hs : ∀ ω, |l ω| ≤ 1) (hd : ∀ ω, |mask ω| ≤ 1)
    (h : balanced μ obs l mask) :
    balanced (μ.prod ν) (fun z => (obs z.1, z.2)) (fun z => l z.1) (fun z => mask z.1) := by
  intro f hf hb
  let g := fun z : Ω × U => mask z.1 * (l z.1 * f (obs z.1, z.2))
  have mg : Measurable g :=
    (hm.comp measurable_fst).mul ((hl.comp measurable_fst).mul
      (hf.comp ((ho.comp measurable_fst).prodMk measurable_snd)))
  have ig : Integrable g (μ.prod ν) := by
    apply Integrable.of_bound mg.aestronglyMeasurable 1
    apply Filter.Eventually.of_forall
    intro z
    simp only [g, Real.norm_eq_abs, abs_mul]
    exact mul_le_one₀ (hd _) (by positivity) (mul_le_one₀ (hs _) (abs_nonneg _) (hb _))
  change (∫ z, g z ∂μ.prod ν) = 0
  rw [integral_prod_symm g ig]
  have inner (u : U) : ∫ ω, g (ω, u) ∂μ = 0 :=
    h (fun y => f (y, u)) (hf.comp (measurable_id.prodMk measurable_const)) (fun y => hb (y, u))
  simp_rw [inner]
  exact integral_zero _ _

/-- In the sharp examples the bundle is itself the output of the frozen identity rule. -/
structure Atom where
  mass : ℝ
  label : Bool
  leak : Bool
  baseline : Option Bool
  seen : Option Bool

namespace Atom

def avg (s : List Atom) (f : Atom → ℝ) : ℝ := (s.map fun i => i.mass * f i).sum

def valid (s : List Atom) : Prop :=
  (∀ i ∈ s, 0 ≤ i.mass ∧ (i.leak = false → i.seen = i.baseline)) ∧
  avg s (fun _ => 1) = 1 ∧ avg s (fun i => if i.label then 1 else 0) = 1 / 2

def leakRate (s : List Atom) := avg s (fun i => if i.leak then 1 else 0)

def coverRate (s : List Atom) := avg s (fun i => if i.seen.isSome then 1 else 0)

def expectedLoss (s : List Atom) (γ : ℝ) := avg s (fun i =>
  match i.seen with
  | none => γ
  | some b => if b = i.label then 0 else 1)

def cleanBalance (s : List Atom) : Prop :=
  ∀ f : Option Bool → ℝ, avg s (fun i =>
    if i.leak then 0 else if i.label then f i.seen else -f i.seen) = 0

def coupledBalance (s : List Atom) : Prop :=
  ∀ f : Option Bool → ℝ, avg s (fun i =>
    if i.label then f i.baseline else -f i.baseline) = 0

theorem realize_clean {c p : ℝ} (γ : ℝ) (hc : 0 ≤ c) (hc' : c ≤ 1) (hp : 0 ≤ p) :
    ∃ s, valid s ∧ cleanBalance s ∧ leakRate s ≤ p ∧ coverRate s = c ∧
      expectedLoss s γ = bound γ c (p / 2) := by
  obtain ⟨u, v, t, hu, hv, ht, cap, cover, total, risk⟩ := sharp_clean γ hc hc' hp
  let s : List Atom := [
    ⟨u/2, true, false, some true, some true⟩, ⟨u/2, false, false, some true, some true⟩,
    ⟨v/2, true, true, none, some true⟩, ⟨v/2, false, true, none, some false⟩,
    ⟨t/2, true, false, none, none⟩, ⟨t/2, false, false, none, none⟩]
  refine ⟨s, ⟨?_, ?_, ?_⟩, ?_, ?_, ?_, ?_⟩
  · simp [s, show 0 ≤ u / 2 by linarith, show 0 ≤ v / 2 by linarith,
      show 0 ≤ t / 2 by linarith]
  · simp [s, avg]; linarith
  · simp [s, avg]; linarith
  · intro f
    simp [s, avg]
  · simp [s, leakRate, avg]; linarith
  · simp [s, coverRate, avg]; linarith
  · simp [s, expectedLoss, avg]; linarith

theorem realize_coupled {c p : ℝ} (γ : ℝ) (hc : 0 ≤ c) (hc' : c ≤ 1) (hp : 0 ≤ p) :
    ∃ s, valid s ∧ coupledBalance s ∧ leakRate s ≤ p ∧ coverRate s = c ∧
      expectedLoss s γ = bound γ c p := by
  obtain ⟨a, b, d, t, ha, hb, hd, ht, cap, eq, pos, neg, cover, risk⟩ := sharp_coupled γ hc hc' hp
  let s : List Atom := [
    ⟨a, true, false, some true, some true⟩, ⟨b, false, false, some true, some true⟩,
    ⟨d, false, true, some true, some false⟩, ⟨t, true, false, none, none⟩,
    ⟨t, false, false, none, none⟩]
  refine ⟨s, ⟨?_, ?_, ?_⟩, ?_, ?_, ?_, ?_⟩
  · simp [s, ha, hb, hd, ht]
  · simp [s, avg]; linarith
  · simp [s, avg, pos]
  · intro f
    simp [s, avg, eq]
    ring
  · simpa [s, leakRate, avg] using cap
  · simp [s, coverRate, avg]; linarith
  · simp [s, expectedLoss, avg]; linarith

end Atom
end
end QICNLean.Paper10
