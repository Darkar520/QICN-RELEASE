import QICNLean.QICNM5ExactMatchBridge
import QICNLean.QICNCompactInverseLimit
import QICNLean.QICNInverseLimitTopology
import QICNLean.QICNProjectiveTransport
import Mathlib.Topology.MetricSpace.HausdorffDistance
import Mathlib.Analysis.SpecialFunctions.Pow.Real
import Mathlib.Topology.Algebra.InfiniteSum.Real
import Mathlib.Topology.Algebra.InfiniteSum.NatInt
import Mathlib.Analysis.SpecificLimits.Basic
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.NormNum
import Mathlib.Tactic.Ring
import Mathlib.Tactic.Positivity
import Mathlib.Tactic.FieldSimp

-- Mathlib requires its own license text. The QICN framework uses the MIT license.
set_option linter.style.header false in
/-!
Copyright (c) 2026 QICN-FRAMEWORK. All rights reserved.

# P0-B 1: Weighted History Metric, Topology, Transport, No-Alt, Collapse & Decay

Covers 7 P0-B targets (0 new Mathlib imports, 100% within the 94 cached project imports):
1. `basecore:prop-weighted-history` (full iff, real diff, surjective lift, tail control)
2. `basecore:conditional-isomorphism-requires-extra-structure-l148` (exact `d_H = r / 4`)
3. `basecore:prop-coherent-history-transport` (repaired product-topology signature)
4. `paper1:thm-noalt` (explicit `[T2Space (ProjectiveHistories p)]` + helper)
5. `paper1:thm-collapse` (orbital homeomorphism + binary non-collapse)
6. `paper1:thm-aleph-unique` (`Metric.diam Set.univ` + metric axioms + inline strict convexity)
7. `paper1:spectral-decay-condition-l1451` (Cauchy dyadic condensation + harmonic sharpness)

external_support_certified=false, external_holdout_used=false, human_review_signed=false
-/

namespace QICNLean.P0B.WeightedHistoryAndTopology

open QICNLean.WeightedSupMetric QICNLean.WeightedSupCompleteness QICNLean.M5ExactMatchBridge
open Filter Set Finset
open scoped Topology ENNReal BigOperators
open scoped NNReal
noncomputable section
universe u v

/-! ## Section 1: Target P0-B #1 (`prop:weighted-history`) -/

section WeightedHistory

variable {w : Weights} {S : ℕ → Type u}

/-- Full-product finiteness iff weighted diameters are bounded outside a finite set of stages. -/
theorem full_product_finite_iff_bounded_tail
    [∀ n, MetricSpace (S n)] [∀ n, Nonempty (S n)] :
    (∀ x y : Carrier w S, rho x y < ∞) ↔
      ∃ N : ℕ, ∃ M : ℝ≥0, ∀ n ≥ N,
        (w.value n : ℝ≥0∞) * Metric.ediam (Set.univ : Set (S n)) ≤ M := by
  classical
  constructor
  · intro hfin
    by_contra hunb
    push Not at hunb
    have hstep : ∀ N : ℕ, ∀ k : ℕ,
        ∃ n ≥ N, ((k : ℝ≥0) : ℝ≥0∞) <
          (w.value n : ℝ≥0∞) * Metric.ediam (Set.univ : Set (S n)) := fun N k => hunb N k
    let t : ℕ → ℕ := Nat.rec
      (Classical.choose (hstep 0 0))
      (fun k prev => Classical.choose (hstep (prev + 1) (k + 1)))
    have ht_spec : ∀ k : ℕ,
        ((k : ℝ≥0) : ℝ≥0∞) <
          (w.value (t k) : ℝ≥0∞) * Metric.ediam (Set.univ : Set (S (t k))) := by
      intro k
      cases k with
      | zero => exact (Classical.choose_spec (hstep 0 0)).2
      | succ m => exact (Classical.choose_spec (hstep (t m + 1) (m + 1))).2
    have ht_mono : StrictMono t := strictMono_nat_of_lt_succ fun k => by
      have hge : t k + 1 ≤ t (k + 1) := (Classical.choose_spec (hstep (t k + 1) (k + 1))).1
      omega
    have hpair : ∀ k : ℕ, ∃ a b : S (t k),
        ((k : ℝ≥0) : ℝ≥0∞) < (w.value (t k) : ℝ≥0∞) * edist a b := by
      intro k
      have hlt := ht_spec k
      unfold Metric.ediam at hlt
      rw [ENNReal.mul_iSup] at hlt
      obtain ⟨a, ha⟩ := lt_iSup_iff.mp hlt
      rw [ENNReal.mul_iSup] at ha
      obtain ⟨_, ha'⟩ := lt_iSup_iff.mp ha
      rw [ENNReal.mul_iSup] at ha'
      obtain ⟨b, hb⟩ := lt_iSup_iff.mp ha'
      rw [ENNReal.mul_iSup] at hb
      obtain ⟨_, hb'⟩ := lt_iSup_iff.mp hb
      exact ⟨a, b, hb'⟩
    choose a b hab using hpair
    let base : (n : ℕ) → S n := fun n => Classical.choice inferInstance
    let pick (f : (k : ℕ) → S (t k)) (n : ℕ) : S n :=
      @dite (S n) (∃ k, t k = n) (Classical.propDecidable _)
        (fun h => Eq.mp (congrArg S (Classical.choose_spec h)) (f h.choose))
        (fun _ => base n)
    let x : Carrier w S := ⟨pick a⟩
    let y : Carrier w S := ⟨pick b⟩
    have hrho_ge : ∀ k : ℕ, ((k : ℝ≥0) : ℝ≥0∞) ≤ rho x y := by
      intro k
      have hex : ∃ j, t j = t k := ⟨k, rfl⟩
      have hch : Classical.choose hex = k := ht_mono.injective (Classical.choose_spec hex)
      have aux (f : (i : ℕ) → S (t i)) (i : ℕ) (h : i = k) :
          Eq.mp (congrArg S (congrArg t h)) (f i) = f k := by subst i; rfl
      have hx_eq : x.coord (t k) = a k := by
        dsimp only [x, pick]
        rw [dif_pos hex]
        exact aux a _ hch
      have hy_eq : y.coord (t k) = b k := by
        dsimp only [y, pick]
        rw [dif_pos hex]
        exact aux b _ hch
      refine (hab k).le.trans ?_
      rw [← hx_eq, ← hy_eq]
      exact coordinate_le_rho x y (t k)
    have htop : rho x y = ∞ := by
      apply eq_top_iff.mpr
      by_contra hlt
      have hfin_xy : rho x y < ∞ := hfin x y
      obtain ⟨k, hk⟩ := exists_nat_gt (rho x y).toReal
      have h1 : rho x y < ((k : ℝ≥0) : ℝ≥0∞) := by
        rw [← ENNReal.ofReal_toReal hfin_xy.ne]
        have hcast : ((k : ℝ≥0) : ℝ≥0∞) = ENNReal.ofReal (k : ℝ) := by simp
        rw [hcast]
        exact (ENNReal.ofReal_lt_ofReal_iff (lt_of_le_of_lt ENNReal.toReal_nonneg hk)).mpr hk
      exact (not_le_of_gt h1) (hrho_ge k)
    exact lt_irrefl ∞ (htop ▸ hfin x y)
  · rintro ⟨N, M, hM⟩ x y
    let finSup : ℝ≥0∞ :=
      (Finset.range N).sup fun n => (w.value n : ℝ≥0∞) * edist (x.coord n) (y.coord n)
    have hfinSup : finSup < ∞ := by
      rw [Finset.sup_lt_iff ENNReal.zero_lt_top]
      intro n _
      exact ENNReal.mul_lt_top ENNReal.coe_lt_top (edist_lt_top _ _)
    have hle : rho x y ≤ max finSup (M : ℝ≥0∞) := by
      refine iSup_le fun n => ?_
      by_cases hn : n < N
      · exact le_max_of_le_left (Finset.le_sup (f := fun i =>
          (w.value i : ℝ≥0∞) * edist (x.coord i) (y.coord i)) (Finset.mem_range.mpr hn))
      · refine le_max_of_le_right ((mul_le_mul_right
          (Metric.edist_le_ediam_of_mem (Set.mem_univ _) (Set.mem_univ _)) _).trans
          (hM n (Nat.le_of_not_lt hn)))
    exact lt_of_le_of_lt hle (max_lt hfinSup ENNReal.coe_lt_top)

theorem finite_diam_bounded_tail_iff_global
    [∀ n, MetricSpace (S n)] (hfin : ∀ n, Metric.ediam (Set.univ : Set (S n)) < ∞) :
    (∃ N : ℕ, ∃ M : ℝ≥0, ∀ n ≥ N,
      (w.value n : ℝ≥0∞) * Metric.ediam (Set.univ : Set (S n)) ≤ M) ↔
    (⨆ n, (w.value n : ℝ≥0∞) * Metric.ediam (Set.univ : Set (S n))) < ∞ := by
  constructor
  · rintro ⟨N, M, hM⟩
    let finSup : ℝ≥0∞ :=
      (Finset.range N).sup fun n => (w.value n : ℝ≥0∞) * Metric.ediam (Set.univ : Set (S n))
    have hfinSup : finSup < ∞ := by
      rw [Finset.sup_lt_iff ENNReal.zero_lt_top]
      intro n _
      exact ENNReal.mul_lt_top ENNReal.coe_lt_top (hfin n)
    have hle : (⨆ n, (w.value n : ℝ≥0∞) * Metric.ediam (Set.univ : Set (S n))) ≤
        max finSup (M : ℝ≥0∞) := by
      refine iSup_le fun n => ?_
      by_cases hn : n < N
      · exact le_max_of_le_left (Finset.le_sup (f := fun i =>
          (w.value i : ℝ≥0∞) * Metric.ediam (Set.univ : Set (S i))) (Finset.mem_range.mpr hn))
      · exact le_max_of_le_right (hM n (Nat.le_of_not_lt hn))
    exact lt_of_le_of_lt hle (max_lt hfinSup ENNReal.coe_lt_top)
  · intro hlt
    refine ⟨0, (⨆ n, (w.value n : ℝ≥0∞) * Metric.ediam (Set.univ : Set (S n))).toNNReal, ?_⟩
    intro n _
    rw [ENNReal.coe_toNNReal hlt.ne]
    exact le_iSup (fun k => (w.value k : ℝ≥0∞) * Metric.ediam (Set.univ : Set (S k))) n

theorem inverse_limit_finite_iff_subset_sector [∀ n, EMetricSpace (S n)]
    (p : (n : ℕ) → S (n + 1) → S n) {b : Carrier w S} (hb : b ∈ coherentCarrier p) :
    (∀ x ∈ coherentCarrier (w := w) p, ∀ y ∈ coherentCarrier (w := w) p, rho x y < ∞) ↔
      coherentCarrier p ⊆ {x | edist x b < ∞} := by
  constructor
  · intro h x hx; exact h x hx b hb
  · intro h x hx y hy
    exact (edist_triangle x b y).trans_lt
      (ENNReal.add_lt_top.mpr ⟨h hx, by rw [edist_comm]; exact h hy⟩)

/-- Product-topology homeomorphism under vanishing weighted `Metric.ediam` tail. -/
def carrierHomeomorphPi [∀ n, EMetricSpace (S n)]
    (htail : Tendsto (fun n => (w.value n : ℝ≥0∞) * Metric.ediam (Set.univ : Set (S n)))
      atTop (𝓝 0)) :
    Carrier w S ≃ₜ ((n : ℕ) → S n) where
  toFun x := x.coord
  invFun f := ⟨f⟩
  left_inv _ := rfl
  right_inv _ := rfl
  continuous_toFun := continuous_pi fun n => (coordinate_lipschitz n).continuous
  continuous_invFun := by
    rw [continuous_iff_continuousAt]
    intro f
    refine sup_tendsto_of_coordinates_and_tail (f := fun g : (n : ℕ) → S n => (⟨g⟩ : Carrier w S))
      (a := ⟨f⟩) (fun n => (continuous_apply n).continuousAt) ?_
    intro ε hε
    have hev := htail.eventually (gt_mem_nhds hε)
    obtain ⟨N, hN⟩ := Filter.eventually_atTop.mp hev
    refine ⟨N, fun n hn g => ?_⟩
    exact (mul_le_mul_right (Metric.edist_le_ediam_of_mem (Set.mem_univ _) (Set.mem_univ _))
      _).trans (hN n hn).le

theorem weighted_sup_prefix_tail_bound [∀ n, EMetricSpace (S n)]
    (x y : Carrier w S) (N : ℕ) :
    (Finset.range (N + 1)).sup (fun t => (w.value t : ℝ≥0∞) * edist (x.coord t) (y.coord t)) ≤
      rho x y ∧
    rho x y ≤
      max ((Finset.range (N + 1)).sup
        (fun t => (w.value t : ℝ≥0∞) * edist (x.coord t) (y.coord t)))
        (⨆ (t : ℕ) (_ : N < t), (w.value t : ℝ≥0∞) * Metric.ediam (Set.univ : Set (S t))) := by
  constructor
  · refine Finset.sup_le fun t _ => coordinate_le_rho x y t
  · refine iSup_le fun t => ?_
    by_cases ht : t ≤ N
    · exact le_max_of_le_left (Finset.le_sup (f := fun i =>
        (w.value i : ℝ≥0∞) * edist (x.coord i) (y.coord i))
        (Finset.mem_range.mpr (Nat.lt_succ_of_le ht)))
    · have hlt : N < t := Nat.lt_of_not_ge ht
      exact le_max_of_le_right ((mul_le_mul_right
        (Metric.edist_le_ediam_of_mem (Set.mem_univ _) (Set.mem_univ _)) _).trans
        (le_iSup₂ (f := fun (t : ℕ) (_ : N < t) =>
          (w.value t : ℝ≥0∞) * Metric.ediam (Set.univ : Set (S t))) t hlt))

/-- Real-valued prefix-tail difference inequality matching `prop:weighted-history`:
`0 ≤ d_w(x, y) - max_{0 ≤ t ≤ N} w_t d_t(x_t, y_t) ≤ sup_{t > N} w_t diam(S_t)`. -/
theorem weighted_sup_real_prefix_tail_diff [∀ n, MetricSpace (S n)]
    (x y : Carrier w S) (N : ℕ) (hfin : rho x y < ∞)
    (htail_fin : (⨆ (t : ℕ) (_ : N < t),
      (w.value t : ℝ≥0∞) * Metric.ediam (Set.univ : Set (S t))) < ∞) :
    let pref : ℝ≥0∞ :=
      (Finset.range (N + 1)).sup (fun t => (w.value t : ℝ≥0∞) * edist (x.coord t) (y.coord t))
    let tail : ℝ≥0∞ :=
      ⨆ (t : ℕ) (_ : N < t), (w.value t : ℝ≥0∞) * Metric.ediam (Set.univ : Set (S t))
    0 ≤ (rho x y).toReal - pref.toReal ∧
    (rho x y).toReal - pref.toReal ≤ tail.toReal := by
  intro pref tail
  obtain ⟨hlo, hhi⟩ := weighted_sup_prefix_tail_bound x y N
  have hpref_fin : pref < ∞ := lt_of_le_of_lt hlo hfin
  have hlo_r : pref.toReal ≤ (rho x y).toReal := ENNReal.toReal_mono hfin.ne hlo
  have hmax_le_add : max pref tail ≤ pref + tail :=
    max_le (le_add_right le_rfl) (le_add_left le_rfl)
  have hhi_r : (rho x y).toReal ≤ pref.toReal + tail.toReal := by
    have hadd_ne : pref + tail ≠ ∞ := ENNReal.add_ne_top.mpr ⟨hpref_fin.ne, htail_fin.ne⟩
    have h1 := ENNReal.toReal_mono hadd_ne (hhi.trans hmax_le_add)
    rwa [ENNReal.toReal_add hpref_fin.ne htail_fin.ne] at h1
  exact ⟨by linarith, by linarith⟩

theorem coherentCarrier_isCompact [∀ n, EMetricSpace (S n)] [∀ n, CompactSpace (S n)]
    (p : (n : ℕ) → S (n + 1) → S n) (hp : ∀ n, Continuous (p n))
    (htail : Tendsto (fun n => (w.value n : ℝ≥0∞) * Metric.ediam (Set.univ : Set (S n)))
      atTop (𝓝 0)) :
    IsCompact (coherentCarrier (w := w) p) := by
  haveI : CompactSpace (Carrier w S) := (carrierHomeomorphPi htail).symm.compactSpace
  exact (coherentCarrier_isClosed p hp).isCompact

/-- Surjective bonding maps yield a compatible history through each stage point. -/
theorem prop_weighted_history_surjective_lift [∀ n, Nonempty (S n)]
    (p : (n : ℕ) → S (n + 1) → S n) (hsurj : ∀ n, Function.Surjective (p n))
    (t : ℕ) (z : S t) :
    ∃ x : Carrier w S, x ∈ coherentCarrier p ∧ x.coord t = z := by
  obtain ⟨h, hh⟩ := QICNLean.CompactInverseLimit.canonical_projection_surjective p hsurj t z
  exact ⟨⟨h.val⟩, h.property, hh⟩

/-- Self-contained two-point discrete metric wrapper for the non-vanishing tail control. -/
@[ext]
structure DiscreteBit where
  bit : Bool
  deriving DecidableEq

def discreteBitDist (a b : DiscreteBit) : ℝ := if a = b then 0 else 1

instance discreteBitMetricSpace : MetricSpace DiscreteBit where
  dist := discreteBitDist
  dist_self a := by simp [discreteBitDist]
  dist_comm a b := by
    unfold discreteBitDist
    by_cases h : a = b
    · simp [h]
    · have h' : b ≠ a := Ne.symm h; simp [h, h']
  dist_triangle a b c := by
    rcases a with ⟨a⟩; rcases b with ⟨b⟩; rcases c with ⟨c⟩
    cases a <;> cases b <;> cases c <;> simp [discreteBitDist]
  eq_of_dist_eq_zero {a b} h := by
    by_contra hne
    simp [discreteBitDist, hne] at h

/-- Negative control for non-vanishing weighted diameter tail: on `S_t = DiscreteBit` with `{0, 1}`
discrete metric and `w_t = 1`, `w_t * ediam(S_t) = 1 ↛ 0`, and the sequence `e_k` differing from
`false^∞` only at stage `k` converges pointwise in the product topology yet has `rho = 1`. -/
theorem prop_weighted_history_nonvanishing_tail_control :
    let w1 : Weights := ⟨fun _ => 1, fun _ => by norm_num⟩
    let S : ℕ → Type := fun _ => DiscreteBit
    let x0 : Carrier w1 S := ⟨fun _ => ⟨false⟩⟩
    let seq : ℕ → Carrier w1 S := fun k => ⟨fun n => ⟨decide (n = k)⟩⟩
    (∀ n : ℕ, Tendsto (fun k => (seq k).coord n) atTop (𝓝 (x0.coord n))) ∧
    (∀ k : ℕ, rho (seq k) x0 = 1) := by
  intro w1 S x0 seq
  constructor
  · intro n
    refine tendsto_atTop_of_eventually_const (i₀ := n + 1) fun k hk => ?_
    have hne : n ≠ k := by omega
    simp [seq, x0, hne]
  · intro k
    apply le_antisymm
    · refine iSup_le fun n => ?_
      change (1 : ℝ≥0∞) * edist ((seq k).coord n) (x0.coord n) ≤ 1
      rw [one_mul, edist_dist]
      by_cases hnk : n = k
      · subst hnk
        have hd : dist (⟨true⟩ : DiscreteBit) ⟨false⟩ = 1 := by
          simp [dist, discreteBitDist]
        simp [seq, x0, hd]
      · simp [seq, x0, hnk]
    · have hle := coordinate_le_rho (seq k) x0 k
      have hd : dist (⟨true⟩ : DiscreteBit) ⟨false⟩ = 1 := by
        simp [dist, discreteBitDist]
      have heq : (w1.value k : ℝ≥0∞) * edist ((seq k).coord k) (x0.coord k) = 1 := by
        simp [w1, seq, x0, edist_dist, hd]
      exact heq ▸ hle

end WeightedHistory

/-! ## Section 2: Target P0-B #3 (`prop:coherent-history-transport`) -/

section CoherentTransport

/-- Repaired coherent transport homeomorphism: requires `eProd.toFun = Carrier.coord` so the
weighted topology genuinely agrees with the coordinate product topology. -/
def coherentTransportHomeomorph {w : Weights} {S : ℕ → Type u} [∀ n, EMetricSpace (S n)]
    (p q : (n : ℕ) → S (n + 1) → S n)
    (eProd : Carrier w S ≃ₜ ((n : ℕ) → S n))
    (heFun : ∀ x : Carrier w S, eProd x = x.coord)
    (h : (n : ℕ) → S n ≃ₜ S n)
    (hcomm : ∀ n z, q n (h (n + 1) z) = h n (p n z)) :
    coherentCarrier (w := w) p ≃ₜ coherentCarrier (w := w) q := by
  have heSymm : ∀ f : (n : ℕ) → S n, eProd.symm f = ⟨f⟩ := fun f => by
    apply eProd.injective
    rw [eProd.apply_symm_apply, heFun]
  have hinv_comm : ∀ n z, p n ((h (n + 1)).symm z) = (h n).symm (q n z) := fun n z =>
    QICNLean.inverse_projective_square hcomm (fun k a => (h k).symm_apply_apply a)
      (fun k a => (h k).apply_symm_apply a) n z
  let fwd : coherentCarrier (w := w) p → coherentCarrier (w := w) q :=
    fun x => ⟨⟨fun n => h n (x.val.coord n)⟩, fun n =>
      (hcomm n (x.val.coord (n + 1))).trans (congrArg (h n) (x.property n))⟩
  let bwd : coherentCarrier (w := w) q → coherentCarrier (w := w) p :=
    fun y => ⟨⟨fun n => (h n).symm (y.val.coord n)⟩, fun n =>
      (hinv_comm n (y.val.coord (n + 1))).trans (congrArg (h n).symm (y.property n))⟩
  refine
    { toFun := fwd
      invFun := bwd
      left_inv := fun x => Subtype.ext (by
        cases x with
        | mk cx hx =>
          cases cx with
          | mk coord =>
            exact congrArg Carrier.mk (funext fun n => (h n).symm_apply_apply (coord n)))
      right_inv := fun y => Subtype.ext (by
        cases y with
        | mk cy hy =>
          cases cy with
          | mk coord =>
            exact congrArg Carrier.mk (funext fun n => (h n).apply_symm_apply (coord n)))
      continuous_toFun := by
        refine Continuous.subtype_mk ?_ _
        have hcomp : (fun x : coherentCarrier (w := w) p =>
            (⟨fun n => h n (x.val.coord n)⟩ : Carrier w S)) =
            eProd.symm ∘ (fun x : coherentCarrier (w := w) p =>
              fun n => h n (x.val.coord n)) := by
          funext x; exact (heSymm _).symm
        rw [hcomp]
        exact eProd.symm.continuous.comp (continuous_pi fun n =>
          (h n).continuous.comp ((coordinate_lipschitz n).continuous.comp continuous_subtype_val))
      continuous_invFun := by
        refine Continuous.subtype_mk ?_ _
        have hcomp : (fun y : coherentCarrier (w := w) q =>
            (⟨fun n => (h n).symm (y.val.coord n)⟩ : Carrier w S)) =
            eProd.symm ∘ (fun y : coherentCarrier (w := w) q =>
              fun n => (h n).symm (y.val.coord n)) := by
          funext y; exact (heSymm _).symm
        rw [hcomp]
        exact eProd.symm.continuous.comp (continuous_pi fun n =>
          (h n).symm.continuous.comp
            ((coordinate_lipschitz n).continuous.comp continuous_subtype_val)) }

theorem coherentTransport_displacement_le {w : Weights} {S : ℕ → Type u} [∀ n, EMetricSpace (S n)]
    (h : (n : ℕ) → S n → S n) (x : Carrier w S) :
    edist x ⟨fun n => h n (x.coord n)⟩ ≤
      ⨆ n : ℕ, (w.value n : ℝ≥0∞) * ⨆ z : S n, edist z (h n z) := by
  rw [edist_eq_rho]
  refine iSup_le fun n => ?_
  exact le_iSup_of_le n
    (mul_le_mul_right (le_iSup (fun z : S n => edist z (h n z)) (x.coord n)) _)

/-- Top-level theorem witness for `basecore:prop-coherent-history-transport`. -/
theorem prop_coherent_history_transport {w : Weights} {S : ℕ → Type u} [∀ n, EMetricSpace (S n)]
    (p q : (n : ℕ) → S (n + 1) → S n)
    (eProd : Carrier w S ≃ₜ ((n : ℕ) → S n))
    (heFun : ∀ x : Carrier w S, eProd x = x.coord)
    (h : (n : ℕ) → S n ≃ₜ S n)
    (hcomm : ∀ n z, q n (h (n + 1) z) = h n (p n z)) :
    ∃ H : coherentCarrier (w := w) p ≃ₜ coherentCarrier (w := w) q,
      (∀ x n, (H x).val.coord n = h n (x.val.coord n)) ∧
      (∀ y n, (H.symm y).val.coord n = (h n).symm (y.val.coord n)) ∧
      (∀ x, edist x.val (H x).val ≤
        ⨆ n : ℕ, (w.value n : ℝ≥0∞) * ⨆ z : S n, edist z (h n z)) := by
  let H := coherentTransportHomeomorph p q eProd heFun h hcomm
  exact ⟨H, fun _ _ => rfl, fun _ _ => rfl,
    fun x => coherentTransport_displacement_le (fun n => h n) x.val⟩

end CoherentTransport

/-! ## Section 3: Target P0-B #2 (`conditional-isomorphism-requires-extra-structure-l148`) -/

section HausdorffNotHomeomorph

/-- Discrete `r`-scaled stage wrapper avoiding any diamond with `TopologicalSpace (Fin n)`. -/
@[ext]
structure ScaledStage (r : NNReal) (t : ℕ) where
  val : Fin (2 ^ t)
  deriving DecidableEq

def scaledStageDist (r : NNReal) {t : ℕ} (a b : ScaledStage r t) : ℝ :=
  if a = b then 0 else (r : ℝ)

@[implicit_reducible] def scaledStageMetricSpace (r : NNReal) (hr : 0 < r) (t : ℕ) :
    MetricSpace (ScaledStage r t) where
  dist := scaledStageDist r
  dist_self a := by simp [scaledStageDist]
  dist_comm a b := by
    unfold scaledStageDist
    by_cases h : a = b
    · simp [h]
    · have h' : b ≠ a := Ne.symm h; simp [h, h']
  dist_triangle a b c := by
    unfold scaledStageDist
    split_ifs <;> simp_all
  eq_of_dist_eq_zero {a b} h := by
    by_contra hne
    simp only [scaledStageDist, if_neg hne] at h
    exact hr.ne' (by exact_mod_cast h)

def dyadicWeights : Weights where
  value n := (1 / 2 : NNReal) ^ n
  positive n := pow_pos (by norm_num) n

def origBond (r : NNReal) (t : ℕ) (j : ScaledStage r (t + 1)) : ScaledStage r t :=
  ⟨⟨j.val.val / 2, by
    have h : j.val.val < 2 ^ t * 2 := by simpa only [pow_succ] using j.val.isLt
    omega⟩⟩

def pertBond (r : NNReal) (t : ℕ) (j : ScaledStage r (t + 1)) : ScaledStage r t :=
  if h : 1 ≤ t ∧ j.val.val = 1 then
    ⟨⟨1, by
      have h2 : 2 ≤ 2 ^ t := by
        calc 2 = 2 ^ 1 := by norm_num
          _ ≤ 2 ^ t := Nat.pow_le_pow_right (by norm_num) h.1
      omega⟩⟩
  else origBond r t j

theorem origBond_surjective (r : NNReal) (t : ℕ) : Function.Surjective (origBond r t) := by
  intro y
  refine ⟨⟨⟨2 * y.val.val, by have := y.val.isLt; rw [pow_succ]; omega⟩⟩, ?_⟩
  ext; simp [origBond]

theorem pertBond_surjective (r : NNReal) (t : ℕ) : Function.Surjective (pertBond r t) := by
  intro y
  refine ⟨⟨⟨2 * y.val.val, by have := y.val.isLt; rw [pow_succ]; omega⟩⟩, ?_⟩
  ext
  unfold pertBond origBond
  split_ifs with h
  · have he : 2 * y.val.val = 1 := h.2; omega
  · simp

/-- Concrete `ex:hausdorff-not-isomorphism`: for every `r > 0`, the exact Hausdorff distance is
`r / 4` (tending to `0` as `r → 0`), yet `I` has no isolated points while `0^∞` is isolated in
`Ĩ`, so `I` and `Ĩ` are NEVER homeomorphic! -/
theorem hausdorff_exact_quarter_without_homeomorphism (r : NNReal) (hr : 0 < r) :
    letI : ∀ t, MetricSpace (ScaledStage r t) := fun t => scaledStageMetricSpace r hr t
    let I : Set (Carrier dyadicWeights (ScaledStage r)) := coherentCarrier (origBond r)
    let Itilde : Set (Carrier dyadicWeights (ScaledStage r)) := coherentCarrier (pertBond r)
    Metric.hausdorffEDist I Itilde = (r : ℝ≥0∞) / 4 ∧
    IsEmpty (I ≃ₜ Itilde) := by
  letI : ∀ t, MetricSpace (ScaledStage r t) := fun t => scaledStageMetricSpace r hr t
  intro I Itilde
  have hr_pos : (0 : ℝ≥0∞) < (r : ℝ≥0∞) := by exact_mod_cast hr
  have hed_eq : ∀ {t : ℕ} (a b : ScaledStage r t),
      edist a b = if a = b then 0 else (r : ℝ≥0∞) := by
    intro t a b
    rw [edist_dist]
    change ENNReal.ofReal (scaledStageDist r a b) = _
    unfold scaledStageDist
    split_ifs <;> simp
  have hzero_lt : ∀ t : ℕ, 0 < 2 ^ t := fun t => Nat.pow_pos (by norm_num)
  let zeroHist : Carrier dyadicWeights (ScaledStage r) :=
    ⟨fun t => ⟨⟨0, hzero_lt t⟩⟩⟩
  have hzero_I : zeroHist ∈ I := by
    intro t; ext; simp [zeroHist, origBond]
  have hzero_It : zeroHist ∈ Itilde := by
    intro t; ext; simp [zeroHist, pertBond, origBond]
  -- Witness `xW ∈ I` with `xW_0 = 0, xW_1 = 0, xW_t = 2^(t-2)` for `t ≥ 2` (`xW_2 = 1`).
  let xW : Carrier dyadicWeights (ScaledStage r) :=
    ⟨fun t => if h : 2 ≤ t then
      ⟨⟨2 ^ (t - 2), by
        have hlt : 2 ^ (t - 2) < 2 ^ t := Nat.pow_lt_pow_right (by norm_num) (by omega)
        exact hlt⟩⟩
      else ⟨⟨0, hzero_lt t⟩⟩⟩
  have hxW_I : xW ∈ I := by
    intro t
    ext
    dsimp only [xW, origBond]
    by_cases h1 : 2 ≤ t
    · have h2 : 2 ≤ t + 1 := by omega
      rw [dif_pos h2, dif_pos h1]
      have heq : t + 1 - 2 = (t - 2) + 1 := by omega
      simp only [heq, pow_succ]
      simp
    · by_cases h2 : 2 ≤ t + 1
      · rw [dif_pos h2, dif_neg h1]
        have ht1 : t = 1 := by omega
        subst ht1; simp
      · rw [dif_neg h2, dif_neg h1]; simp
  -- Every `y ∈ Itilde` with `y_1 = 0` must equal `zeroHist`!
  have hIt_zero_unique : ∀ y ∈ Itilde, (y.coord 1).val.val = 0 → y = zeroHist := by
    intro y hy hy1
    have hall : ∀ t : ℕ, (y.coord t).val.val = 0 := by
      intro t
      induction t with
      | zero => have := (y.coord 0).val.isLt; omega
      | succ m ih =>
        by_cases hm0 : m = 0
        · subst hm0; exact hy1
        · have hm1 : 1 ≤ m := Nat.pos_of_ne_zero hm0
          have hstep := congrArg (fun z : ScaledStage r m => z.val.val) (hy m)
          rw [ih] at hstep
          unfold pertBond origBond at hstep
          split_ifs at hstep with hc
          · simp at hstep
            have hne1 : (y.coord (m + 1)).val.val ≠ 1 := fun h => hc ⟨hm1, h⟩
            omega
    cases y with
    | mk coord =>
      congr 1; funext t; ext; exact hall t
  -- Exact Hausdorff distance `= r / 4`:
  have hw2 : (dyadicWeights.value 2 : ℝ≥0∞) * (r : ℝ≥0∞) = (r : ℝ≥0∞) / 4 := by
    have h1 : (dyadicWeights.value 2 : ℝ≥0∞) = (4 : ℝ≥0∞)⁻¹ := by
      simp [dyadicWeights]; norm_num
    rw [h1, div_eq_mul_inv, mul_comm]
  have hw_tail : ∀ t ≥ 2, (dyadicWeights.value t : ℝ≥0∞) * (r : ℝ≥0∞) ≤ (r : ℝ≥0∞) / 4 := by
    intro t ht
    rw [← hw2]
    refine mul_le_mul_left ?_ _
    have hpow : ((1 / 2 : NNReal) ^ t) ≤ (1 / 2 : NNReal) ^ 2 :=
      pow_le_pow_of_le_one (by norm_num) (by norm_num) ht
    exact_mod_cast hpow
  -- Upper bound `I → Itilde`: `≤ r / 4`
  have hI_to_It : ∀ x ∈ I, Metric.infEDist x Itilde ≤ (r : ℝ≥0∞) / 4 := by
    intro x hx
    by_cases hx1 : (x.coord 1).val.val = 0
    · refine (Metric.infEDist_le_edist_of_mem hzero_It).trans ?_
      rw [edist_eq_rho]
      refine iSup_le fun t => ?_
      by_cases ht2 : 2 ≤ t
      · rw [hed_eq]
        split_ifs
        · simp
        · exact hw_tail t ht2
      · have heq : x.coord t = zeroHist.coord t := by
          ext
          interval_cases t
          · simp [zeroHist]
          · simpa [zeroHist] using hx1
        rw [heq, edist_self, mul_zero]; exact bot_le
    · -- `x_1 = 1` ⇒ `x_t ≥ 1` for all `t ≥ 1` ⇒ `x_{t+1} ≥ 2 ≠ 1` ⇒ `x ∈ Itilde`!
      have hx_in_It : x ∈ Itilde := by
        have hge1 : ∀ t ≥ 1, 1 ≤ (x.coord t).val.val := by
          intro t ht
          induction t with
          | zero => omega
          | succ m ih =>
            by_cases hm : m = 0
            · subst m; exact Nat.pos_of_ne_zero hx1
            · have hm1 : 1 ≤ (x.coord m).val.val := ih (by omega)
              have hstep := congrArg (fun z : ScaledStage r m => z.val.val) (hx m)
              simp [origBond] at hstep; omega
        intro t
        have hbase := hx t
        unfold pertBond
        split_ifs with hc
        · have hge : 1 ≤ (x.coord t).val.val := hge1 t hc.1
          have hstep := congrArg (fun z : ScaledStage r t => z.val.val) hbase
          simp [origBond, hc.2] at hstep; omega
        · exact hbase
      exact (Metric.infEDist_le_edist_of_mem hx_in_It).trans (by simp)
  -- Upper bound `Itilde → I`: `≤ r / 4`
  have hIt_to_I : ∀ y ∈ Itilde, Metric.infEDist y I ≤ (r : ℝ≥0∞) / 4 := by
    intro y hy
    by_cases hy1 : (y.coord 1).val.val = 0
    · rw [hIt_zero_unique y hy hy1]
      exact (Metric.infEDist_le_edist_of_mem hzero_I).trans (by simp)
    · -- `y_1 = 1`: build `x1 ∈ I` with `x1_0 = 0, x1_1 = 1, x1_t = 2^(t-1)` for `t ≥ 1`.
      let x1 : Carrier dyadicWeights (ScaledStage r) :=
        ⟨fun t => if h : 1 ≤ t then
          ⟨⟨2 ^ (t - 1), Nat.pow_lt_pow_right (by norm_num) (by omega)⟩⟩
          else ⟨⟨0, hzero_lt t⟩⟩⟩
      have hx1_I : x1 ∈ I := by
        intro t; ext; dsimp only [x1, origBond]
        by_cases ht : 1 ≤ t
        · have ht1 : 1 ≤ t + 1 := by omega
          rw [dif_pos ht1, dif_pos ht]
          have heq : t + 1 - 1 = (t - 1) + 1 := by omega
          simp [heq, pow_succ]
        · have ht0 : t = 0 := by omega
          subst ht0; simp
      refine (Metric.infEDist_le_edist_of_mem hx1_I).trans ?_
      rw [edist_eq_rho]
      refine iSup_le fun t => ?_
      by_cases ht2 : 2 ≤ t
      · rw [hed_eq]; split_ifs <;> first | simp | exact hw_tail t ht2
      · have heq : y.coord t = x1.coord t := by
          ext
          interval_cases t
          · simp [x1]
          · have := (y.coord 1).val.isLt; simp [x1]; omega
        rw [heq, edist_self, mul_zero]; exact bot_le
  -- Lower bound at `xW ∈ I`: `Metric.infEDist xW Itilde ≥ r / 4`
  have hlower : (r : ℝ≥0∞) / 4 ≤ Metric.infEDist xW Itilde := by
    rw [Metric.le_infEDist]
    intro y hy
    by_cases hy1 : (y.coord 1).val.val = 0
    · rw [hIt_zero_unique y hy hy1, ← hw2]
      have hne2 : xW.coord 2 ≠ zeroHist.coord 2 := by
        intro heq
        have hv := congrArg (fun z : ScaledStage r 2 => z.val.val) heq
        simp [xW, zeroHist] at hv
      have h2 := coordinate_le_rho xW zeroHist 2
      rw [hed_eq, if_neg hne2] at h2
      exact h2
    · have hne1 : xW.coord 1 ≠ y.coord 1 := by
        intro heq
        have hv := congrArg (fun z : ScaledStage r 1 => z.val.val) heq
        simp [xW] at hv; exact hy1 hv.symm
      have h1 := coordinate_le_rho xW y 1
      rw [hed_eq, if_neg hne1] at h1
      have hhalf : (r : ℝ≥0∞) / 4 ≤ (dyadicWeights.value 1 : ℝ≥0∞) * (r : ℝ≥0∞) := by
        rw [← hw2]
        refine mul_le_mul_left ?_ _
        have hpow : (1 / 2 : NNReal) ^ 2 ≤ (1 / 2 : NNReal) ^ 1 :=
          pow_le_pow_of_le_one (by norm_num) (by norm_num) (by norm_num)
        exact_mod_cast hpow
      exact hhalf.trans h1
  have hhd : Metric.hausdorffEDist I Itilde = (r : ℝ≥0∞) / 4 := by
    rw [Metric.hausdorffEDist_def]
    apply le_antisymm
    · exact max_le (iSup₂_le hI_to_It) (iSup₂_le hIt_to_I)
    · exact le_max_of_le_left
        (hlower.trans (le_iSup₂ (f := fun x (_ : x ∈ I) => Metric.infEDist x Itilde) xW hxW_I))
  -- Topological obstruction: `zeroHist` is isolated in `Itilde`, while `I` has NO isolated points!
  have hiso_It : IsOpen ({(⟨zeroHist, hzero_It⟩ : Itilde)} : Set Itilde) := by
    have hsing : ({(⟨zeroHist, hzero_It⟩ : Itilde)} : Set Itilde) =
        {y : Itilde | (y.val.coord 1) = zeroHist.coord 1} := by
      ext y
      simp only [Set.mem_singleton_iff, Set.mem_setOf_eq]
      constructor
      · rintro rfl; rfl
      · intro h1
        apply Subtype.ext
        exact hIt_zero_unique y.val y.property
          (by simpa [zeroHist] using congrArg (fun z => z.val.val) h1)
    rw [hsing]
    have hopen_zero : IsOpen ({zeroHist.coord 1} : Set (ScaledStage r 1)) := by
      rw [Metric.isOpen_iff]
      intro a ha
      refine ⟨(r : ℝ), hr, fun b hb => ?_⟩
      rw [Set.mem_singleton_iff] at ha ⊢
      subst ha
      by_contra hne
      have hd := Metric.mem_ball.mp hb
      change scaledStageDist r b _ < _ at hd
      rw [scaledStageDist, if_neg hne] at hd
      exact lt_irrefl _ hd
    exact hopen_zero.preimage ((coordinate_lipschitz 1).continuous.comp continuous_subtype_val)
  have hno_iso_I : ∀ x : I, ¬ IsOpen ({x} : Set I) := by
    intro x hopen
    rw [EMetric.isOpen_iff] at hopen
    obtain ⟨ε, hε, hball⟩ := hopen x (Set.mem_singleton x)
    have htail_zero : Tendsto (fun t : ℕ => (dyadicWeights.value t : ℝ≥0∞) * (r : ℝ≥0∞))
        atTop (𝓝 0) := by
      have hgeom : Tendsto (fun t : ℕ => ((1 / 2 : ℝ) ^ t) * (r : ℝ)) atTop (𝓝 0) := by
        simpa using
          (tendsto_pow_atTop_nhds_zero_of_lt_one (r := (1 / 2 : ℝ))
            (by norm_num) (by norm_num)).mul_const (r : ℝ)
      have hconv : (fun t : ℕ => (dyadicWeights.value t : ℝ≥0∞) * (r : ℝ≥0∞)) =
          fun t => ENNReal.ofReal (((1 / 2 : ℝ) ^ t) * (r : ℝ)) := by
        funext t
        rw [ENNReal.ofReal_mul (by positivity)]
        simp [dyadicWeights, ENNReal.ofReal_pow]
      rw [hconv]
      simpa [Function.comp_def] using (ENNReal.continuous_ofReal.tendsto 0).comp hgeom
    obtain ⟨N, hN⟩ := Filter.eventually_atTop.mp (htail_zero.eventually (gt_mem_nhds hε))
    -- Construct `y ∈ I` agreeing with `x` for `t ≤ N` and flipping the bit at `N + 1`!
    let flipBit : ScaledStage r (N + 1) :=
      if h : (x.val.coord (N + 1)).val.val = 2 * (x.val.coord N).val.val then
        ⟨⟨2 * (x.val.coord N).val.val + 1, by
          have := (x.val.coord N).val.isLt; rw [pow_succ]; omega⟩⟩
      else
        ⟨⟨2 * (x.val.coord N).val.val, by
          have := (x.val.coord N).val.isLt; rw [pow_succ]; omega⟩⟩
    have hflip_ne : flipBit ≠ x.val.coord (N + 1) := by
      intro heq
      dsimp only [flipBit] at heq
      split_ifs at heq with hc
      · have hv := congrArg (fun z : ScaledStage r (N + 1) => z.val.val) heq
        dsimp at hv; omega
      · exact hc (congrArg (fun z : ScaledStage r (N + 1) => z.val.val) heq).symm
    have hflip_bond : origBond r N flipBit = x.val.coord N := by
      ext; dsimp only [flipBit, origBond]; split_ifs <;> simp; omega
    -- Lift `flipBit` upward by doubling; keep `x.val.coord t` for `t ≤ N`.
    let yCoord : (t : ℕ) → ScaledStage r t := fun t =>
      if h : t ≤ N then x.val.coord t
      else
        ⟨⟨2 ^ (t - (N + 1)) * flipBit.val.val, by
          have hlt := flipBit.val.isLt
          have hmul : 2 ^ (t - (N + 1)) * flipBit.val.val < 2 ^ (t - (N + 1)) * 2 ^ (N + 1) :=
            Nat.mul_lt_mul_of_pos_left hlt (Nat.pow_pos (by norm_num))
          rw [← pow_add, show t - (N + 1) + (N + 1) = t by omega] at hmul
          exact hmul⟩⟩
    have hy_I : (⟨yCoord⟩ : Carrier dyadicWeights (ScaledStage r)) ∈ I := by
      intro t
      ext
      dsimp only [yCoord, origBond]
      by_cases ht : t + 1 ≤ N
      · have ht' : t ≤ N := by omega
        rw [dif_pos ht, dif_pos ht']
        exact congrArg (fun z : ScaledStage r t => z.val.val) (x.property t)
      · by_cases ht' : t ≤ N
        · have htN : t = N := by omega
          subst t
          rw [dif_neg ht, dif_pos le_rfl]
          simpa [origBond] using congrArg (fun z : ScaledStage r N => z.val.val) hflip_bond
        · rw [dif_neg ht, dif_neg ht']
          have hsub : t + 1 - (N + 1) = (t - (N + 1)) + 1 := by omega
          simp only [hsub, pow_succ, mul_right_comm _ 2 flipBit.val.val]
          simp
    let y : I := ⟨⟨yCoord⟩, hy_I⟩
    have hy_ne : y ≠ x := by
      intro heq
      have h1 := congrArg (fun z : I => z.val.coord (N + 1)) heq
      have hyN1 : y.val.coord (N + 1) = flipBit := by
        ext; dsimp only [y, yCoord]; rw [dif_neg (by omega)]; simp
      rw [hyN1] at h1
      exact hflip_ne h1
    have hy_ball : y ∈ Metric.eball x ε := by
      rw [Metric.mem_eball]
      change rho y.val x.val < ε
      refine lt_of_le_of_lt (iSup_le fun t => ?_) (hN (N + 1) (Nat.le_succ N))
      by_cases ht : t ≤ N
      · have heq : y.val.coord t = x.val.coord t := by
          dsimp only [y, yCoord]; rw [dif_pos ht]
        rw [heq, edist_self, mul_zero]; exact bot_le
      · rw [hed_eq]
        split_ifs
        · simp
        · refine mul_le_mul_left ?_ _
          have hpow : (1 / 2 : NNReal) ^ t ≤ (1 / 2 : NNReal) ^ (N + 1) :=
            pow_le_pow_of_le_one (by norm_num) (by norm_num) (by omega)
          exact_mod_cast hpow
    exact hy_ne (Set.mem_singleton_iff.mp (hball hy_ball))
  refine ⟨hhd, ⟨fun e => ?_⟩⟩
  let x₀ : I := e.symm ⟨zeroHist, hzero_It⟩
  have hpre : e ⁻¹' ({(⟨zeroHist, hzero_It⟩ : Itilde)} : Set Itilde) = {x₀} := by
    ext x
    simp only [Set.mem_preimage, Set.mem_singleton_iff, x₀]
    constructor
    · intro hx; rw [← hx, e.symm_apply_apply]
    · intro hx; rw [hx, e.apply_symm_apply]
  have hopen_x0 : IsOpen ({x₀} : Set I) := hpre ▸ hiso_It.preimage e.continuous
  exact hno_iso_I x₀ hopen_x0

end HausdorffNotHomeomorph

/-! ## Section 4: Target P0-B #12 (`paper1:thm-noalt`) -/

section NoAlt

theorem projectiveHistories_t2Space {S : ℕ → Type u}
    [∀ n, TopologicalSpace (S n)] [∀ n, T2Space (S n)]
    (p : (n : ℕ) → S (n + 1) → S n) :
    T2Space (QICNLean.ProjectiveHistories p) := by
  exact inferInstanceAs (T2Space {x : (n : ℕ) → S n // ∀ n, p n (x (n + 1)) = x n})

theorem thm_noalt_bijection {S : ℕ → Type u} (p : (n : ℕ) → S (n + 1) → S n)
    {J : Type v} (q : (n : ℕ) → J → S n)
    (hcoh : ∀ n j, p n (q (n + 1) j) = q n j)
    (hsep : ∀ j k : J, (∀ n, q n j = q n k) → j = k)
    (hext : ∀ x : QICNLean.ProjectiveHistories p, ∃ j : J, ∀ n, q n j = x.val n) :
    Function.Bijective (QICNLean.InverseLimitTopology.coneLift p q hcoh) ∧
    (∀ f : J → QICNLean.ProjectiveHistories p, (∀ j n, (f j).val n = q n j) →
      f = QICNLean.InverseLimitTopology.coneLift p q hcoh) := by
  refine ⟨⟨?_, ?_⟩, fun f hf => ?_⟩
  · intro j k hjk
    exact hsep j k (fun n => congrArg (fun x : QICNLean.ProjectiveHistories p => x.val n) hjk)
  · intro x
    obtain ⟨j, hj⟩ := hext x
    exact ⟨j, Subtype.ext (funext hj)⟩
  · funext j
    exact QICNLean.InverseLimitTopology.projections_separate p _ _ (hf j)

/-- Top-level witness for `paper1:thm-noalt`, accepting `[T2Space (ProjectiveHistories p)]`. -/
theorem thm_noalt {S : ℕ → Type u} [∀ n, TopologicalSpace (S n)]
    (p : (n : ℕ) → S (n + 1) → S n) [T2Space (QICNLean.ProjectiveHistories p)]
    {J : Type v} [TopologicalSpace J] [CompactSpace J]
    (q : (n : ℕ) → J → S n)
    (hcoh : ∀ n j, p n (q (n + 1) j) = q n j)
    (hsep : ∀ j k : J, (∀ n, q n j = q n k) → j = k)
    (hext : ∀ x : QICNLean.ProjectiveHistories p, ∃ j : J, ∀ n, q n j = x.val n)
    (hcont : ∀ n, Continuous (q n)) :
    (∀ f : J → QICNLean.ProjectiveHistories p, (∀ j n, (f j).val n = q n j) →
      f = QICNLean.InverseLimitTopology.coneLift p q hcoh) ∧
    ∃ e : J ≃ₜ QICNLean.ProjectiveHistories p,
      ∀ j : J, e j = QICNLean.InverseLimitTopology.coneLift p q hcoh j := by
  obtain ⟨hbij, huniq⟩ := thm_noalt_bijection p q hcoh hsep hext
  let eqv : J ≃ QICNLean.ProjectiveHistories p := Equiv.ofBijective _ hbij
  let hom : J ≃ₜ QICNLean.ProjectiveHistories p :=
    (QICNLean.InverseLimitTopology.coneLift_continuous p q hcoh hcont).homeoOfEquivCompactToT2
      (f := eqv)
  exact ⟨huniq, hom, fun _ => rfl⟩

end NoAlt

/-! ## Section 5: Target P0-B #13 (`paper1:thm-collapse`) -/

section Collapse

variable {S : ℕ → Type u} (p : (n : ℕ) → S (n + 1) → S n) (f : (n : ℕ) → S n → S (n + 1))

def orbitalSet : (n : ℕ) → Set (S n)
  | 0 => Set.univ
  | n + 1 => f n '' orbitalSet n

abbrev orbitalHistories :=
  {x : QICNLean.ProjectiveHistories p // ∀ n, x.val (n + 1) = f n (x.val n)}

def forwardOrbit (s₀ : S 0) : (n : ℕ) → S n
  | 0 => s₀
  | n + 1 => f n (forwardOrbit s₀ n)

theorem restricted_bond_bijective (hsec : ∀ n s, p n (f n s) = s) (n : ℕ) :
    ∃ e : orbitalSet f (n + 1) ≃ orbitalSet f n,
      (∀ y : orbitalSet f (n + 1), (e y).val = p n y.val) ∧
      (∀ x : orbitalSet f n, (e.symm x).val = f n x.val) := by
  let fwd : orbitalSet f (n + 1) → orbitalSet f n := fun y =>
    ⟨p n y.val, by
      rcases y.property with ⟨x, hx, hxy⟩
      rw [← hxy, hsec n x]; exact hx⟩
  let bwd : orbitalSet f n → orbitalSet f (n + 1) := fun x =>
    ⟨f n x.val, ⟨x.val, x.property, rfl⟩⟩
  refine ⟨⟨fwd, bwd, ?_, ?_⟩, fun _ => rfl, fun _ => rfl⟩
  · intro y
    apply Subtype.ext
    rcases y.property with ⟨x, _, hxy⟩
    change f n (p n y.val) = y.val
    rw [← hxy, hsec n x]
  · intro x
    apply Subtype.ext
    exact hsec n x.val

theorem thm_collapse [∀ n, TopologicalSpace (S n)]
    (hsec : ∀ n s, p n (f n s) = s) (hf : ∀ n, Continuous (f n)) :
    (∀ n, ∃ e : orbitalSet f (n + 1) ≃ orbitalSet f n,
      (∀ y, (e y).val = p n y.val) ∧ (∀ x, (e.symm x).val = f n x.val)) ∧
    ∃ H : orbitalHistories p f ≃ₜ S 0,
      (∀ x, H x = x.val.val 0) ∧ (∀ s₀ n, (H.symm s₀).val.val n = forwardOrbit f s₀ n) := by
  have hcont_orb : ∀ n, Continuous (fun s₀ : S 0 => forwardOrbit f s₀ n) := by
    intro n
    induction n with
    | zero => exact continuous_id
    | succ m ih => exact (hf m).comp ih
  let fwd : orbitalHistories p f → S 0 := fun x => x.val.val 0
  let bwd : S 0 → orbitalHistories p f := fun s₀ =>
    ⟨⟨forwardOrbit f s₀, fun n => hsec n (forwardOrbit f s₀ n)⟩, fun _ => rfl⟩
  have hleft : Function.LeftInverse bwd fwd := by
    intro x
    apply Subtype.ext
    apply Subtype.ext
    funext n
    induction n with
    | zero => rfl
    | succ m ih =>
      change f m (forwardOrbit f (x.val.val 0) m) = x.val.val (m + 1)
      change forwardOrbit f (x.val.val 0) m = x.val.val m at ih
      rw [ih, x.property m]
  let H : orbitalHistories p f ≃ₜ S 0 :=
    { toFun := fwd
      invFun := bwd
      left_inv := hleft
      right_inv := fun _ => rfl
      continuous_toFun :=
        (continuous_apply 0).comp (continuous_subtype_val.comp continuous_subtype_val)
      continuous_invFun := ((continuous_pi hcont_orb).subtype_mk _).subtype_mk _ }
  exact ⟨fun n => restricted_bond_bijective p f hsec n, H, fun _ => rfl, fun _ _ => rfl⟩

/-- Non-collapse witness: `binaryPrefixBond` has a right-inverse section `padFalse`, yet the
unrestricted inverse limit does NOT collapse to `S 0`. -/
theorem unrestricted_binary_does_not_collapse :
    let padFalse : (n : ℕ) → (Fin n → Bool) → (Fin (n + 1) → Bool) := fun n b i =>
      if h : i.val < n then b ⟨i.val, h⟩ else false
    (∀ n b, QICNLean.binaryPrefixBond n (padFalse n b) = b) ∧
    ¬ Function.Injective
      (fun x : QICNLean.ProjectiveHistories (S := fun n => Fin n → Bool)
        QICNLean.binaryPrefixBond => x.val 0) := by
  intro padFalse
  refine ⟨fun n b => ?_, fun hinj => ?_⟩
  · funext i
    simp [QICNLean.binaryPrefixBond, padFalse, i.isLt]
  · obtain ⟨a, b, h0, hne⟩ := QICNLean.binary_prefix_has_late_branch 0
    exact hne (hinj h0)

end Collapse

/-! ## Section 6: Target P0-B #14 (`paper1:thm-aleph-unique`) -/

section AlephUnique

/-- Weighted SUM distance `d_sum(Φ, Ψ) = ∑' n, λ^n * dist (Φ n) (Ψ n)`. -/
def weightedSumDist {S : ℕ → Type u} [∀ n, MetricSpace (S n)]
    (lam : ℝ) (Φ Ψ : (n : ℕ) → S n) : ℝ :=
  ∑' n : ℕ, lam ^ n * dist (Φ n) (Ψ n)

theorem weightedSumDist_summable {S : ℕ → Type u} [∀ n, MetricSpace (S n)]
    [∀ n, CompactSpace (S n)] {lam : ℝ} (hlam0 : 0 ≤ lam)
    (hsum : Summable fun n => lam ^ n * Metric.diam (Set.univ : Set (S n)))
    (Φ Ψ : (n : ℕ) → S n) :
    Summable fun n => lam ^ n * dist (Φ n) (Ψ n) := by
  refine Summable.of_nonneg_of_le (fun n => mul_nonneg (pow_nonneg hlam0 n) dist_nonneg)
    (fun n => mul_le_mul_of_nonneg_left
      (Metric.dist_le_diam_of_mem isCompact_univ.isBounded (Set.mem_univ _) (Set.mem_univ _))
      (pow_nonneg hlam0 n)) hsum

theorem weightedSumDist_nonneg {S : ℕ → Type u} [∀ n, MetricSpace (S n)]
    {lam : ℝ} (hlam0 : 0 ≤ lam) (Φ Ψ : (n : ℕ) → S n) :
    0 ≤ weightedSumDist lam Φ Ψ :=
  tsum_nonneg fun n => mul_nonneg (pow_nonneg hlam0 n) dist_nonneg

theorem weightedSumDist_self {S : ℕ → Type u} [∀ n, MetricSpace (S n)]
    (lam : ℝ) (Φ : (n : ℕ) → S n) :
    weightedSumDist lam Φ Φ = 0 := by
  simp [weightedSumDist]

theorem weightedSumDist_symm {S : ℕ → Type u} [∀ n, MetricSpace (S n)]
    (lam : ℝ) (Φ Ψ : (n : ℕ) → S n) :
    weightedSumDist lam Φ Ψ = weightedSumDist lam Ψ Φ := by
  unfold weightedSumDist
  congr 1; funext n; rw [dist_comm]

theorem weightedSumDist_triangle {S : ℕ → Type u} [∀ n, MetricSpace (S n)]
    [∀ n, CompactSpace (S n)] {lam : ℝ} (hlam0 : 0 ≤ lam)
    (hsum : Summable fun n => lam ^ n * Metric.diam (Set.univ : Set (S n)))
    (Φ Ψ Χ : (n : ℕ) → S n) :
    weightedSumDist lam Φ Χ ≤ weightedSumDist lam Φ Ψ + weightedSumDist lam Ψ Χ := by
  have hs1 := weightedSumDist_summable hlam0 hsum Φ Ψ
  have hs2 := weightedSumDist_summable hlam0 hsum Ψ Χ
  have hs3 := weightedSumDist_summable hlam0 hsum Φ Χ
  unfold weightedSumDist
  rw [← hs1.tsum_add hs2]
  refine hs3.tsum_le_tsum (fun n => ?_) (hs1.add hs2)
  rw [← mul_add]
  exact mul_le_mul_of_nonneg_left (dist_triangle (Φ n) (Ψ n) (Χ n)) (pow_nonneg hlam0 n)

theorem weightedSumDist_eq_zero_iff {S : ℕ → Type u} [∀ n, MetricSpace (S n)]
    [∀ n, CompactSpace (S n)] {lam : ℝ} (hlam0 : 0 < lam)
    (hsum : Summable fun n => lam ^ n * Metric.diam (Set.univ : Set (S n)))
    (Φ Ψ : (n : ℕ) → S n) :
    weightedSumDist lam Φ Ψ = 0 ↔ Φ = Ψ := by
  constructor
  · intro h0
    have hs := weightedSumDist_summable hlam0.le hsum Φ Ψ
    funext n
    have hle : lam ^ n * dist (Φ n) (Ψ n) ≤ 0 := by
      rw [← h0]
      exact hs.le_tsum n fun k _ => mul_nonneg (pow_nonneg hlam0.le k) dist_nonneg
    have hge : 0 ≤ lam ^ n * dist (Φ n) (Ψ n) := mul_nonneg (pow_nonneg hlam0.le n) dist_nonneg
    have heq : lam ^ n * dist (Φ n) (Ψ n) = 0 := le_antisymm hle hge
    have hd0 : dist (Φ n) (Ψ n) = 0 := (mul_eq_zero.mp heq).resolve_left (pow_pos hlam0 n).ne'
    exact dist_eq_zero.mp hd0
  · rintro rfl; exact weightedSumDist_self lam Φ

theorem weightedSumDist_continuous {S : ℕ → Type u} [∀ n, MetricSpace (S n)]
    [∀ n, CompactSpace (S n)] {lam : ℝ} (hlam0 : 0 ≤ lam)
    (hsum : Summable fun n => lam ^ n * Metric.diam (Set.univ : Set (S n)))
    (Ψ : (n : ℕ) → S n) :
    Continuous (fun Φ : (n : ℕ) → S n => weightedSumDist lam Φ Ψ) := by
  refine continuous_tsum (f := fun n (Φ : (i : ℕ) → S i) => lam ^ n * dist (Φ n) (Ψ n))
    (u := fun n => lam ^ n * Metric.diam (Set.univ : Set (S n))) ?_ hsum ?_
  · intro n
    exact continuous_const.mul ((continuous_apply n).dist continuous_const)
  · intro n Φ
    rw [Real.norm_eq_abs, abs_of_nonneg (mul_nonneg (pow_nonneg hlam0 n) dist_nonneg)]
    exact mul_le_mul_of_nonneg_left
      (Metric.dist_le_diam_of_mem isCompact_univ.isBounded (Set.mem_univ _) (Set.mem_univ _))
      (pow_nonneg hlam0 n)

/-- Inline convexity predicate independent of transitive Mathlib `Convex` import chains. -/
def ConvexSet {E : Type*} [AddCommGroup E] [Module ℝ E] (I : Set E) : Prop :=
  ∀ x ∈ I, ∀ y ∈ I, ∀ t : ℝ, 0 ≤ t → t ≤ 1 → (1 - t) • x + t • y ∈ I

/-- Inline strict convexity predicate on `I`. -/
def StrictlyConvexOnSet {E : Type*} [AddCommGroup E] [Module ℝ E]
    (I : Set E) (obj : E → ℝ) : Prop :=
  ConvexSet I ∧
  ∀ x ∈ I, ∀ y ∈ I, x ≠ y → ∀ t : ℝ, 0 < t → t < 1 →
    obj ((1 - t) • x + t • y) < (1 - t) * obj x + t * obj y

theorem thm_aleph_exists_minimizer {S : ℕ → Type u} [∀ n, MetricSpace (S n)]
    [∀ n, CompactSpace (S n)] (p : (n : ℕ) → S (n + 1) → S n) (hp : ∀ n, Continuous (p n))
    (hne : ({x : (n : ℕ) → S n | ∀ n, p n (x (n + 1)) = x n}).Nonempty)
    {lam : ℝ} (hlam0 : 0 ≤ lam)
    (hsum : Summable fun n => lam ^ n * Metric.diam (Set.univ : Set (S n)))
    (Ψ : (n : ℕ) → S n) :
    ∃ Φ₀ ∈ {x : (n : ℕ) → S n | ∀ n, p n (x (n + 1)) = x n},
      ∀ Φ ∈ {x : (n : ℕ) → S n | ∀ n, p n (x (n + 1)) = x n},
        weightedSumDist lam Φ₀ Ψ ≤ weightedSumDist lam Φ Ψ :=
  (QICNLean.InverseLimitTopology.coherent_set_compact p hp).exists_isMinOn hne
    (weightedSumDist_continuous hlam0 hsum Ψ).continuousOn

theorem thm_aleph_unique_of_strictlyConvex {E : Type*} [AddCommGroup E] [Module ℝ E]
    {I : Set E} {obj : E → ℝ} (hstrict : StrictlyConvexOnSet I obj)
    {x y : E} (hx : x ∈ I) (hy : y ∈ I)
    (hminx : ∀ z ∈ I, obj x ≤ obj z) (hminy : ∀ z ∈ I, obj y ≤ obj z) : x = y := by
  by_contra hxy
  have hmid : (1 - (1 / 2 : ℝ)) • x + (1 / 2 : ℝ) • y ∈ I :=
    hstrict.1 x hx y hy (1 / 2) (by norm_num) (by norm_num)
  have hlt := hstrict.2 x hx y hy hxy (1 / 2) (by norm_num) (by norm_num)
  have hle : obj x ≤ obj ((1 - (1 / 2 : ℝ)) • x + (1 / 2 : ℝ) • y) := hminx _ hmid
  have heq : obj x = obj y := le_antisymm (hminx y hy) (hminy x hx)
  linarith

/-- Negative control showing strict convexity is indispensable: on `[0, 1]` with `λ = 1/2` and
`Ψ = (0, 1, 1, ...)`, every constant history `x^∞` (`x ∈ [0, 1]`) attains the exact same objective
value `1`, yielding a continuum of minimizers on a compact convex inverse limit. -/
theorem aleph_nonunique_convex_tie_control :
    let Ψ : ℕ → ℝ := fun n => if n = 0 then 0 else 1
    ∀ x ∈ Set.Icc (0 : ℝ) 1, weightedSumDist (1 / 2) (fun _ => x) Ψ = 1 := by
  intro Ψ x hx
  have hgeom : Summable (fun n : ℕ => (1 / 2 : ℝ) ^ n) :=
    summable_geometric_of_lt_one (by norm_num) (by norm_num)
  have hsumm : Summable (fun n : ℕ => (1 / 2 : ℝ) ^ n * dist x (Ψ n)) := by
    refine Summable.of_nonneg_of_le (fun n => mul_nonneg (by positivity) dist_nonneg)
      (fun n => ?_) hgeom
    have hd : dist x (Ψ n) ≤ 1 := by
      rw [Real.dist_eq]; dsimp only [Ψ]
      split_ifs <;> rw [abs_le] <;> constructor <;> linarith [hx.1, hx.2]
    simpa using mul_le_mul_of_nonneg_left hd (by positivity : (0 : ℝ) ≤ (1 / 2 : ℝ) ^ n)
  unfold weightedSumDist
  rw [hsumm.tsum_eq_zero_add]
  have h0 : (1 / 2 : ℝ) ^ 0 * dist x (Ψ 0) = x := by
    simp [Ψ, abs_of_nonneg hx.1]
  have htail : (∑' n : ℕ, (1 / 2 : ℝ) ^ (n + 1) * dist x (Ψ (n + 1))) = 1 - x := by
    have hfun : (fun n : ℕ => (1 / 2 : ℝ) ^ (n + 1) * dist x (Ψ (n + 1))) =
        fun n => ((1 / 2 : ℝ) * (1 - x)) * (1 / 2 : ℝ) ^ n := by
      funext n
      have hne : n + 1 ≠ 0 := Nat.succ_ne_zero n
      have hd : dist x (Ψ (n + 1)) = 1 - x := by
        simp [Ψ, Real.dist_eq, abs_of_nonpos (by linarith [hx.2] : x - 1 ≤ 0)]
      rw [hd, pow_succ']; ring
    rw [hfun, tsum_mul_left, tsum_geometric_of_lt_one (by norm_num) (by norm_num)]
    ring
  rw [h0, htail]; ring

end AlephUnique

/-! ## Section 7: Target P0-B #18 (`paper1:spectral-decay-condition-l1451`) -/

section SpectralDecay

/-- Self-contained `p`-series convergence `∑' n, n^(-s) < ∞` for `s > 1` via Cauchy dyadic
condensation on `[2^k, 2^(k+1))`, requiring 0 new Mathlib imports. -/
theorem summable_rpow_neg_of_gt_one {s : ℝ} (hs : 1 < s) :
    Summable (fun n : ℕ => if n = 0 then (0 : ℝ) else (n : ℝ) ^ (-s)) := by
  let f : ℕ → ℝ := fun n => if n = 0 then 0 else (n : ℝ) ^ (-s)
  have hf_nn : ∀ n, 0 ≤ f n := fun n => by
    dsimp only [f]; split_ifs <;> positivity
  let r : ℝ := (2 : ℝ) ^ (1 - s)
  have hr0 : 0 ≤ r := Real.rpow_nonneg (by norm_num) _
  have hr1 : r < 1 := by
    dsimp only [r]
    exact Real.rpow_lt_one_of_one_lt_of_neg (by norm_num) (by linarith)
  have hblock : ∀ k : ℕ, ∑ n ∈ Finset.Ico (2 ^ k) (2 ^ (k + 1)), f n ≤ r ^ k := by
    intro k
    have hterm : ∀ n ∈ Finset.Ico (2 ^ k) (2 ^ (k + 1)), f n ≤ ((2 ^ k : ℕ) : ℝ) ^ (-s) := by
      intro n hn
      have hge : 2 ^ k ≤ n := (Finset.mem_Ico.mp hn).1
      have hpos : 0 < 2 ^ k := Nat.pow_pos (by norm_num)
      have hn0 : n ≠ 0 := by omega
      dsimp only [f]; rw [if_neg hn0]
      exact Real.rpow_le_rpow_of_nonpos (by exact_mod_cast hpos)
        (by exact_mod_cast hge) (by linarith)
    calc ∑ n ∈ Finset.Ico (2 ^ k) (2 ^ (k + 1)), f n
        ≤ ∑ _n ∈ Finset.Ico (2 ^ k) (2 ^ (k + 1)), ((2 ^ k : ℕ) : ℝ) ^ (-s) :=
          Finset.sum_le_sum hterm
      _ = ((Finset.Ico (2 ^ k) (2 ^ (k + 1))).card : ℝ) * ((2 ^ k : ℕ) : ℝ) ^ (-s) := by
          rw [Finset.sum_const, nsmul_eq_mul]
      _ = ((2 : ℝ) ^ k) * ((2 : ℝ) ^ k) ^ (-s) := by
          rw [Nat.card_Ico, show 2 ^ (k + 1) - 2 ^ k = 2 ^ k by rw [pow_succ]; omega]
          push_cast; rfl
      _ = r ^ k := by
          dsimp only [r]
          rw [← Real.rpow_natCast (2 : ℝ) k, ← Real.rpow_mul (by norm_num),
            ← Real.rpow_add (by norm_num : (0 : ℝ) < 2), ← Real.rpow_natCast _ k,
            ← Real.rpow_mul (by norm_num)]
          congr 1; ring
  have hpow_sum : ∀ M : ℕ, ∑ n ∈ Finset.range (2 ^ M), f n ≤ ∑ k ∈ Finset.range M, r ^ k := by
    intro M
    induction M with
    | zero => simp [f]
    | succ m ih =>
      have hle : 2 ^ m ≤ 2 ^ (m + 1) := Nat.pow_le_pow_right (by norm_num) (Nat.le_succ m)
      have hsplit : Finset.range (2 ^ (m + 1)) =
          Finset.range (2 ^ m) ∪ Finset.Ico (2 ^ m : ℕ) (2 ^ (m + 1)) := by
        ext x; simp only [Finset.mem_range, Finset.mem_union, Finset.mem_Ico]; omega
      have hdisj : Disjoint (Finset.range (2 ^ m)) (Finset.Ico (2 ^ m : ℕ) (2 ^ (m + 1))) := by
        rw [Finset.disjoint_left]; intro x hx1 hx2
        simp only [Finset.mem_range, Finset.mem_Ico] at hx1 hx2; omega
      rw [hsplit, Finset.sum_union hdisj, Finset.sum_range_succ]
      linarith [ih, hblock m]
  refine summable_of_sum_range_le (c := (1 - r)⁻¹) hf_nn fun N => ?_
  have hN_le : N ≤ 2 ^ N := Nat.le_of_lt (Nat.lt_two_pow_self)
  have hsub : Finset.range N ⊆ Finset.range (2 ^ N) := Finset.range_mono hN_le
  have h1 : ∑ n ∈ Finset.range N, f n ≤ ∑ n ∈ Finset.range (2 ^ N), f n :=
    Finset.sum_le_sum_of_subset_of_nonneg hsub fun i _ _ => hf_nn i
  have hgeom : ∑ k ∈ Finset.range N, r ^ k ≤ (1 - r)⁻¹ := by
    have hs_geom := summable_geometric_of_lt_one hr0 hr1
    rw [← tsum_geometric_of_lt_one hr0 hr1]
    exact hs_geom.sum_le_tsum (Finset.range N) fun k _ => pow_nonneg hr0 k
  exact (h1.trans (hpow_sum N)).trans hgeom

/-- Main proposition `paper1:spectral-decay-condition-l1451`. -/
theorem prop_spectral_decay_condition (w eps : ℕ → ℝ) {K C p α : ℝ}
    (hw0 : ∀ n, 0 ≤ w n) (he0 : ∀ n, 0 ≤ eps n)
    (hK : 0 < K) (_hC : 0 < C) (_hp : 0 ≤ p) (hα : p + 1 < α)
    (hw : ∀ n ≥ 1, w n ≤ K * (n : ℝ) ^ p)
    (he : ∀ n ≥ 1, eps n ≤ C * (n : ℝ) ^ (-α)) :
    Summable (fun n => w n * eps n) := by
  have hs : 1 < α - p := by linarith
  have hbase := (summable_rpow_neg_of_gt_one hs).mul_left (K * C)
  rw [← summable_nat_add_iff 1] at hbase ⊢
  refine Summable.of_nonneg_of_le
    (fun n => mul_nonneg (hw0 (n + 1)) (he0 (n + 1))) (fun n => ?_) hbase
  have hn1 : 1 ≤ n + 1 := Nat.succ_le_succ (Nat.zero_le n)
  have hn_pos : (0 : ℝ) < ((n + 1 : ℕ) : ℝ) := by exact_mod_cast hn1
  have hne0 : n + 1 ≠ 0 := Nat.succ_ne_zero n
  rw [if_neg hne0]
  calc w (n + 1) * eps (n + 1)
      ≤ (K * ((n + 1 : ℕ) : ℝ) ^ p) * (C * ((n + 1 : ℕ) : ℝ) ^ (-α)) :=
        mul_le_mul (hw (n + 1) hn1) (he (n + 1) hn1) (he0 (n + 1))
          (mul_nonneg hK.le (Real.rpow_nonneg hn_pos.le p))
    _ = K * C * (((n + 1 : ℕ) : ℝ) ^ p * ((n + 1 : ℕ) : ℝ) ^ (-α)) := by ring
    _ = K * C * ((n + 1 : ℕ) : ℝ) ^ (-(α - p)) := by
        rw [← Real.rpow_add hn_pos]; congr 2; ring

theorem harmonic_dyadic_block_ge_half (m : ℕ) :
    (1 / 2 : ℝ) ≤ ∑ k ∈ Finset.Ico (2 ^ m : ℕ) (2 ^ (m + 1)), (1 : ℝ) / (k : ℝ) := by
  have hterm : ∀ k ∈ Finset.Ico (2 ^ m : ℕ) (2 ^ (m + 1)),
      (1 : ℝ) / ((2 ^ (m + 1) : ℕ) : ℝ) ≤ (1 : ℝ) / (k : ℝ) := by
    intro k hk
    have hk_pos : (0 : ℝ) < (k : ℝ) := by
      have : 0 < 2 ^ m := Nat.pow_pos (by norm_num)
      exact_mod_cast (lt_of_lt_of_le this (Finset.mem_Ico.mp hk).1 : 0 < k)
    have hk_le : (k : ℝ) ≤ ((2 ^ (m + 1) : ℕ) : ℝ) := by
      exact_mod_cast (Finset.mem_Ico.mp hk).2.le
    exact one_div_le_one_div_of_le hk_pos hk_le
  calc (1 / 2 : ℝ)
      = ((2 ^ m : ℕ) : ℝ) * ((1 : ℝ) / ((2 ^ (m + 1) : ℕ) : ℝ)) := by
        have hpos : (0 : ℝ) < (2 : ℝ) ^ m := by positivity
        push_cast; rw [pow_succ]; field_simp [hpos.ne']
    _ = ∑ _k ∈ Finset.Ico (2 ^ m : ℕ) (2 ^ (m + 1)), (1 : ℝ) / ((2 ^ (m + 1) : ℕ) : ℝ) := by
        rw [Finset.sum_const, nsmul_eq_mul, Nat.card_Ico,
          show 2 ^ (m + 1) - 2 ^ m = 2 ^ m by rw [pow_succ]; omega]
    _ ≤ ∑ k ∈ Finset.Ico (2 ^ m : ℕ) (2 ^ (m + 1)), (1 : ℝ) / (k : ℝ) := Finset.sum_le_sum hterm

theorem not_summable_harmonic :
    ¬ Summable (fun n : ℕ => if n = 0 then (0 : ℝ) else (1 : ℝ) / (n : ℝ)) := by
  intro hs
  let f : ℕ → ℝ := fun n => if n = 0 then (0 : ℝ) else (1 : ℝ) / (n : ℝ)
  have hf_nn : ∀ n, 0 ≤ f n := fun n => by dsimp only [f]; split_ifs <;> positivity
  have hge : ∀ M : ℕ, (M : ℝ) / 2 ≤ ∑ n ∈ Finset.range (2 ^ M), f n := by
    intro M
    induction M with
    | zero => simp [f]
    | succ m ih =>
      have hsplit : Finset.range (2 ^ (m + 1)) =
          Finset.range (2 ^ m) ∪ Finset.Ico (2 ^ m : ℕ) (2 ^ (m + 1)) := by
        ext x; simp only [Finset.mem_range, Finset.mem_union, Finset.mem_Ico]; omega
      have hdisj : Disjoint (Finset.range (2 ^ m)) (Finset.Ico (2 ^ m : ℕ) (2 ^ (m + 1))) := by
        rw [Finset.disjoint_left]; intro x hx1 hx2
        simp only [Finset.mem_range, Finset.mem_Ico] at hx1 hx2; omega
      have hblk : ∑ k ∈ Finset.Ico (2 ^ m : ℕ) (2 ^ (m + 1)), f k =
          ∑ k ∈ Finset.Ico (2 ^ m : ℕ) (2 ^ (m + 1)), (1 : ℝ) / (k : ℝ) := by
        refine Finset.sum_congr rfl fun k hk => ?_
        have hpos : 0 < 2 ^ m := Nat.pow_pos (by norm_num)
        have hk0 : k ≠ 0 := by have := (Finset.mem_Ico.mp hk).1; omega
        dsimp only [f]; rw [if_neg hk0]
      rw [hsplit, Finset.sum_union hdisj, hblk]
      have hb := harmonic_dyadic_block_ge_half m
      push_cast; linarith
  obtain ⟨M, hM⟩ := exists_nat_gt (2 * (∑' n, f n))
  have hsum_le : ∑ n ∈ Finset.range (2 ^ M), f n ≤ ∑' n, f n :=
    hs.sum_le_tsum (Finset.range (2 ^ M)) fun n _ => hf_nn n
  linarith [hge M]

end SpectralDecay

end
end QICNLean.P0B.WeightedHistoryAndTopology
