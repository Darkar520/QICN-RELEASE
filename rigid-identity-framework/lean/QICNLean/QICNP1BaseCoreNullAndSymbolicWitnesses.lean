import QICNLean.QICNP0C2AtomicityCantorWedgeAndInfo
import QICNLean.QICNP0D2RegimeNullAndWitnessClosure

-- Released under the MIT license.
set_option linter.style.header false in
/-!
Copyright (c) 2026 QICN-FRAMEWORK. All rights reserved.

# BaseCore. Null separation, faithful images and symbolic controls

The full binary shift is invariant under complement for every index set.
The metric example uses the existing compact binary tape and the same sector,
weighted cost and Hausdorff convention as the verified Cantor construction.
The contrast intervention resets every coordinate to zero at the same worst cost.

BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER
external_support_certified=false · external_holdout_used=false · human_review_signed=false
-/

namespace QICNLean.P1.BaseCoreNullAndSymbolicWitnesses

open QICNLean.P0C.AtomicityCantorWedgeAndInfo QICNLean.P0B.WedgeAndSectorResistance
open QICNLean.BridgeTowerSixPredicates QICNLean.BridgeEquivariant
open QICNLean.EpistemicAtomicity Set
open scoped ENNReal

noncomputable section

def flip {ι : Type*} (x : ι → Bool) (i : ι) := !(x i)

theorem flip_involutive {ι : Type*} : Function.Involutive (flip (ι := ι)) := by
  intro x
  funext i
  simp [flip]

/-- Includes the bilateral shift indexed by the integers in any common metric embedding. -/
theorem full_shift_unchanged {ι Z : Type*} [EMetricSpace Z] (j : (ι → Bool) → Z) :
    (∀ (x : ι → Bool) i, flip x i ≠ x i) ∧ range (j ∘ flip) = range j ∧
    Metric.hausdorffEDist (range j) (range (j ∘ flip)) = 0 := by
  have eq : range (j ∘ flip) = range j := by
    ext z
    constructor
    · rintro ⟨x, rfl⟩
      exact ⟨flip x, rfl⟩
    · rintro ⟨x, rfl⟩
      exact ⟨flip x, congrArg j (flip_involutive x)⟩
  refine ⟨fun x i => ?_, eq, ?_⟩
  · unfold flip
    cases x i <;> decide
  · rw [eq, Metric.hausdorffEDist_self]

def allBits : Tape := ⟨fun _ => true⟩

theorem weighted_cost :
    Summable (fun n : ℕ => (1 / 3 : ℝ) ^ (n + 1)) ∧ cantorFlipCost allBits = 1 / 2 := by
  have eq : (fun n : ℕ => (1 / 3 : ℝ) ^ (n + 1)) =
      fun n => (1 / 3 : ℝ) * (1 / 3 : ℝ) ^ n := by
    funext n
    rw [pow_succ']
  constructor
  · rw [eq]
    exact (summable_geometric_of_lt_one (by norm_num) (by norm_num)).mul_left _
  · simp only [cantorFlipCost, allBits, if_true]
    rw [eq, tsum_mul_left, tsum_geometric_of_lt_one (by norm_num) (by norm_num)]
    norm_num

theorem complement_bits (x : Tape) (n : ℕ) : (cantorFlip allBits x).bits n ≠ x.bits n := by
  change Bool.xor (x.bits n) true ≠ x.bits n
  cases x.bits n <;> decide

theorem diameter_upper (x y : Tape) : dist x y ≤ 1 / 3 := by
  classical
  rw [tape_dist_eq, tapeDist]
  split
  · exact pow_le_of_le_one (by norm_num) (by norm_num) (by omega)
  · norm_num

theorem opposite (x y : Tape) (h : x.bits 0 ≠ y.bits 0) : dist x y = 1 / 3 := by
  refine le_antisymm (diameter_upper _ _) ?_
  rw [tape_dist_eq]
  simpa using tapeDist_ge_of_ne_at h

theorem complement_motion (x : Tape) : dist (cantorFlip allBits x) x = 1 / 3 :=
  opposite _ _ (complement_bits x 0)

theorem complement_zero_deformation : deltaH cantorFlipSector allBits = 0 := by
  change Metric.hausdorffEDist (univ : Set Tape) (cantorFlip allBits '' univ) = 0
  rw [cantorFlip_image_univ, Metric.hausdorffEDist_self]

/-- The admitted complement has exact finite positive cost and moves every state.
The entire sector of bit masks still has infinite resistance. -/
theorem symbolic_counterexample :
    (∀ n : ℕ, 0 < (1 / 3 : ℝ) ^ (n + 1)) ∧
    Summable (fun n : ℕ => (1 / 3 : ℝ) ^ (n + 1)) ∧
    cantorFlipSector.cost allBits = ENNReal.ofReal (1 / 2) ∧
    (∀ x n, (cantorFlip allBits x).bits n ≠ x.bits n) ∧
    (∀ x, dist (cantorFlip allBits x) x = 1 / 3) ∧
    deltaH cantorFlipSector allBits = 0 ∧ sectorMass cantorFlipSector = ∞ := by
  refine ⟨fun n => by positivity, weighted_cost.1, ?_, complement_bits, complement_motion,
    complement_zero_deformation, lem_cantor_product_obstruction.2.1⟩
  exact congrArg ENNReal.ofReal weighted_cost.2

theorem prop_symbolic_bound_refuted :
    ¬ ∀ S : InterventionSector Tape Tape, S.baseline = univ →
      S.deformed allBits = cantorFlip allBits '' univ →
      S.cost allBits = ENNReal.ofReal (cantorFlipCost allBits) →
      S.cost allBits < ∞ → (∀ x, 0 < dist (cantorFlip allBits x) x) →
      0 < deltaH S allBits ∧ sectorMass S < ∞ := by
  intro h
  have bad := h cantorFlipSector rfl rfl rfl ENNReal.ofReal_lt_top
    (fun x => by rw [complement_motion]; norm_num)
  exact bad.2.ne lem_cantor_product_obstruction.2.1

/-- A contrasting finite-cost operation sends every history to the zero history. -/
def reset (_ : Tape) : Tape := tapeZero

theorem reset_cost :
    IsGreatest (range cantorFlipCost) (1 / 2 : ℝ) ∧
    ∀ x : Tape, cantorFlip x x = reset x := by
  refine ⟨⟨⟨allBits, weighted_cost.2⟩, ?_⟩, ?_⟩
  · rintro _ ⟨x, rfl⟩
    exact cantorFlipCost_le_half x
  · intro x
    ext n
    change Bool.xor (x.bits n) (x.bits n) = false
    cases x.bits n <;> decide

theorem reset_deformation :
    Metric.hausdorffEDist univ (reset '' univ) = ENNReal.ofReal (1 / 3) := by
  have eq : reset '' univ = {tapeZero} := by
    ext x
    simp [reset]
  rw [eq]
  apply le_antisymm
  · apply Metric.hausdorffEDist_le_of_mem_edist
    · intro x _
      refine ⟨tapeZero, rfl, ?_⟩
      rw [edist_dist]
      exact ENNReal.ofReal_le_ofReal (diameter_upper _ _)
    · intro x _
      exact ⟨x, mem_univ _, by simp⟩
  · have h := Metric.infEDist_le_hausdorffEDist_of_mem (t := {tapeZero}) (mem_univ allBits)
    rwa [Metric.infEDist_singleton, edist_dist, opposite allBits tapeZero (by decide)] at h

theorem reset_forces_finite {Ω : Type*} (S : InterventionSector Tape Ω) (d : Ω)
    (base : S.baseline = univ) (image : S.deformed d = reset '' univ)
    (cost : S.cost d = ENNReal.ofReal (1 / 2)) :
    sectorMass S ≤ ENNReal.ofReal (3 / 2) ∧ sectorMass S < ∞ := by
  have eq : deltaH S d = ENNReal.ofReal (1 / 3) := by
    rw [deltaH, base, image, reset_deformation]
  have hp : isPositiveWitness S d := by
    rw [isPositiveWitness, eq]
    exact ⟨ENNReal.ofReal_pos.mpr (by norm_num), ENNReal.ofReal_lt_top⟩
  have h : sectorMass S ≤ ENNReal.ofReal (3 / 2) := by
    refine iInf_le_of_le d (iInf_le_of_le hp ?_)
    rw [cost, eq, ← ENNReal.ofReal_div_of_pos (by norm_num : (0 : ℝ) < 1 / 3)]
    norm_num
  exact ⟨h, h.trans_lt ENNReal.ofReal_lt_top⟩

open QICNLean.P0D.RegimeNullAndWitnessClosure

/-- The enlarged sector admits every previous mask and a single reset command. -/
def resetSector : InterventionSector Tape (Option Tape) where
  baseline := univ
  deformed d := d.elim (reset '' univ) cantorFlipSector.deformed
  cost d := d.elim (ENNReal.ofReal (1 / 2)) cantorFlipSector.cost
  inComponent d := by
    cases d with
    | none =>
      change Metric.hausdorffEDist univ (reset '' univ) < ∞
      rw [reset_deformation]
      exact ENNReal.ofReal_lt_top
    | some t => exact cantorFlipSector.inComponent t

theorem reset_witness :
    IsGreatest (range cantorFlipCost) (1 / 2 : ℝ) ∧
    deltaH resetSector none = ENNReal.ofReal (1 / 3) ∧
    sectorMass resetSector ≤ ENNReal.ofReal (3 / 2) ∧ sectorMass resetSector < ∞ :=
  ⟨reset_cost.1, reset_deformation, reset_forces_finite resetSector none rfl rfl rfl⟩

universe u v

section Pairs
variable {Z E : Type u} [MetricSpace Z] [MetricSpace E]

theorem lem_null_bridge (x n : E) (h : dist x n = 0) : x = n := dist_eq_zero.mp h

variable (W : Set (Z × Z)) (f : Z → E) (n : E) {C ε : ℝ} (hc : 0 < C) (he : 0 < ε)
    (lower : ∀ p ∈ W, C * dist p.1 p.2 ≤ dist (f p.1) (f p.2))
    {x y : Z} (pair : (x, y) ∈ W) (sep : dist x y = ε)
include hc he lower pair sep

theorem cor_forced_non_nullity :
    (f x ≠ n ∨ f y ≠ n) ∧ (f x = n → C * ε ≤ dist (f y) n) ∧
    (f y = n → C * ε ≤ dist (f x) n) := by
  have h := thm_phenomenological_instability W f n hc he lower pair sep
  exact ⟨or_iff_not_imp_left.mpr fun e b => h.1 ⟨not_not.mp e, b⟩, h.2.2⟩

theorem prop_symbolic_bound (anchor : f x = n) :
    C * ε ≤ dist (f y) n ∧ deltaH cantorFlipSector allBits = 0 ∧
    sectorMass cantorFlipSector = ∞ ∧ sectorMass resetSector ≤ ENNReal.ofReal (3 / 2) ∧
    sectorMass resetSector < ∞ :=
  ⟨(cor_forced_non_nullity W f n hc he lower pair sep).2.1 anchor,
    complement_zero_deformation, lem_cantor_product_obstruction.2.1, reset_witness.2.2⟩

theorem prop_profinite_bound (anchor : f x = n) :
    C * ε ≤ dist (f y) n ∧ Summable (fun i : ℕ => (1 / 3 : ℝ) ^ (i + 1)) ∧
    sectorMass resetSector < ∞ :=
  ⟨(cor_forced_non_nullity W f n hc he lower pair sep).2.1 anchor,
    weighted_cost.1, reset_witness.2.2.2⟩

variable [PartialOrder E] (bot : ∀ e, n ≤ e)
include bot

theorem thm_forced_phenomenological_closure :
    let A := ({f x, f y} : Set E) \ {n}
    ¬ (f x = n ∧ f y = n) ∧ A.Nonempty ∧ (∃ m ∈ A, ∀ z ∈ A, ¬ z < m) ∧
      (f x = n → A = {f y} ∧ C * ε ≤ dist (f y) n) ∧
      (f y = n → A = {f x} ∧ C * ε ≤ dist (f x) n) := by
  intro A
  have h := (thm_null_closure_by_non_alternatives.{u, 0} W f n bot hc he lower pair sep).1
  have k := (cor_forced_non_nullity W f n hc he lower pair sep).2
  refine ⟨h.1, h.2.1, h.2.2.1, fun e => ⟨?_, k.1 e⟩, fun e => ⟨?_, k.2 e⟩⟩
  · exact ((thm_universal_intensity_bound W f n bot hc he lower pair sep).1 e).1
  · have ne : f x ≠ n := fun eq => h.1 ⟨eq, e⟩
    ext z
    constructor
    · rintro ⟨hz | hz, hn⟩
      · exact hz
      · exact False.elim (hn (Eq.trans hz e))
    · rintro (rfl : z = f x)
      exact ⟨Or.inl rfl, ne⟩

theorem thm_minimal_positive_regime :
    let A := ({f x, f y} : Set E) \ {n}
    A.Nonempty ∧ (∃ m ∈ A, ∀ z ∈ A, ¬ z < m) ∧
    (f x ≤ f y ∨ f y ≤ f x → ∃! m, IsLeast A m) := by
  intro A
  have h := thm_forced_phenomenological_closure W f n hc he lower pair sep bot
  obtain ⟨m, hm, minimal⟩ := h.2.2.1
  refine ⟨h.2.1, ⟨m, hm, minimal⟩, fun comp => ?_⟩
  have least : IsLeast A m := by
    refine ⟨hm, fun z hz => ?_⟩
    have rel : m ≤ z ∨ z ≤ m := by
      rcases hm.1 with rfl | rfl <;> rcases hz.1 with rfl | rfl <;>
        first | exact Or.inl le_rfl | exact comp | exact comp.symm
    exact rel.elim id (fun le =>
      Classical.byContradiction fun hne => minimal z hz (lt_of_le_not_ge le hne))
  exact ⟨m, least, fun _ h' => h'.unique least⟩

end Pairs

theorem thm_rigidity_inheritance {X Z E Y : Type*} [MetricSpace X] [MetricSpace Z]
    [MetricSpace E] [MetricSpace Y] (a : X → Z) (f : Z → E) (b : E → Y)
    (W : Set (X × X)) {ca C cb : ℝ} (ha : 0 < ca) (hc : 0 < C) (hb : 0 < cb)
    (la : ∀ p ∈ W, ca * dist p.1 p.2 ≤ dist (a p.1) (a p.2))
    (lf : ∀ p ∈ W, C * dist (a p.1) (a p.2) ≤ dist (f (a p.1)) (f (a p.2)))
    (lb : ∀ p ∈ W, cb * dist (f (a p.1)) (f (a p.2)) ≤
      dist (b (f (a p.1))) (b (f (a p.2)))) :
    0 < ca * cb * C ∧
    (∀ p ∈ W, ca * cb * C * dist p.1 p.2 ≤ dist ((b ∘ f ∘ a) p.1) ((b ∘ f ∘ a) p.2)) ∧
    (∀ n n' x, f (a x) = n → ((b ∘ f ∘ a) x = n' ↔ b n = n')) := by
  refine ⟨by positivity, fun p hp => ?_, fun _ _ _ eq => by simp [eq]⟩
  apply le_trans _ (lb p hp)
  rw [show ca * cb * C * dist p.1 p.2 = cb * (C * (ca * dist p.1 p.2)) by ring]
  exact mul_le_mul_of_nonneg_left
    ((mul_le_mul_of_nonneg_left (la p hp) hc.le).trans (lf p hp)) hb.le

theorem resistance_pullback {Z Y Ω Γ : Type*} [EMetricSpace Z] [EMetricSpace Y]
    (S : InterventionSector Z Ω) (T : InterventionSector Y Γ)
    (pull : ∀ d, T.cost d < ∞ → isPositiveWitness T d →
      ∃ c, S.cost c < ∞ ∧ isPositiveWitness S c) (inf : sectorMass S = ∞) :
    sectorMass T = ∞ := by
  by_contra ne
  obtain ⟨d, hd, pos⟩ := (sectorMass_lt_top_iff T).mp (lt_top_iff_ne_top.mpr ne)
  exact ((sectorMass_lt_top_iff S).mpr (pull d hd pos)).ne inf

section Image
variable {Z E F : Type*} [MetricSpace Z] [MetricSpace E] (f : Z → E)
    {C : ℝ} (hc : 0 < C) (lower : ∀ x y, C * dist x y ≤ dist (f x) (f y))
include hc lower

theorem thm_null_categorical_universality (g : Z → F) :
    ∃! u : range f → F, ∀ z, u (Set.rangeFactorization f z) = g z := by
  have inj : Function.Injective f := by
    intro x y eq
    by_contra ne
    have h := lower x y
    rw [eq, dist_self] at h
    exact (mul_pos hc (dist_pos.mpr ne)).not_ge h
  let e := Equiv.ofInjective f inj
  refine ⟨g ∘ e.symm, fun z => congrArg g (e.symm_apply_apply z), ?_⟩
  intro v hv
  funext p
  obtain ⟨y, rfl⟩ := e.surjective p
  exact (hv y).trans (congrArg g (e.symm_apply_apply y).symm)

theorem image_lipschitz [MetricSpace F] (g : Z → F) {L : ℝ} (hL : 0 ≤ L)
    (hg : ∀ x y, dist (g x) (g y) ≤ L * dist x y)
    (u : range f → F) (hu : ∀ z, u (Set.rangeFactorization f z) = g z) :
    ∀ x y, dist (u x) (u y) ≤ L / C * dist x y := by
  rintro ⟨_, x, rfl⟩ ⟨_, y, rfl⟩
  change dist (u (Set.rangeFactorization f x)) (u (Set.rangeFactorization f y)) ≤
    L / C * dist (f x) (f y)
  rw [hu, hu]
  apply (hg x y).trans
  rw [div_mul_eq_mul_div, le_div_iff₀ hc]
  nlinarith only [mul_le_mul_of_nonneg_left (lower x y) hL]

end Image

end

end QICNLean.P1.BaseCoreNullAndSymbolicWitnesses
