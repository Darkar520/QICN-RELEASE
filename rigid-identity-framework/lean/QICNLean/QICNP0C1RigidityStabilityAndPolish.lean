import QICNLean.QICNP0B1WeightedHistoryAndTopology
import QICNLean.QICNM5ExactMatchBridge
import QICNLean.QICNCompactInverseLimit
import QICNLean.QICNInverseLimitTopology
import Mathlib.Topology.MetricSpace.HausdorffDistance
import Mathlib.Topology.Algebra.InfiniteSum.Real
import Mathlib.Topology.Algebra.InfiniteSum.NatInt
import Mathlib.Algebra.BigOperators.Ring.Finset
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.NormNum
import Mathlib.Tactic.Ring
import Mathlib.Tactic.Positivity
import Mathlib.Tactic.FieldSimp

-- Mathlib requires its own license text. The QICN framework uses the MIT license.
set_option linter.style.header false in
/-!
Copyright (c) 2026 QICN-FRAMEWORK. All rights reserved.

# P0-C 1: Conditional Rigidity Stability, Weighted Histories & Polish Consistency

Covers 6 P0 targets (0 new Mathlib imports, 100% within the 94 cached project imports):
1. `basecore:theorem:thm-rigidity` (RIG-1..RIG-5 directed lifts + Hausdorff bound `C * E_w`)
2. `paper1:lem-stability` (compact-stage stability + finite Hausdorff distance `C * D_w`)
3. `paper1:proposition:prop-weighted-history` (all clauses + general non-vanishing tail converse)
4. `paper1:theorem:thm-rigidity` (coherent transport homeomorphism & displacement bound)
5. `paper1:corollary:isomorphism-under-vanishing-deformation-l425` (uniform convergence)
6. `paper3:theorem:thm-compact-polish-consistency` (capped metric, completeness, separability,
   product-topology homeomorphism, compact nonemptiness without surjectivity, and controls)

external_support_certified=false, external_holdout_used=false, human_review_signed=false
-/

namespace QICNLean.P0C.RigidityStabilityAndPolish

open QICNLean.WeightedSupMetric QICNLean.WeightedSupCompleteness QICNLean.M5ExactMatchBridge
open QICNLean.P0B.WeightedHistoryAndTopology
open Filter Set Finset
open scoped Topology ENNReal BigOperators NNReal

noncomputable section
universe u v

/-! ## Section 1: Targets `basecore:thm-rigidity` & `paper1:lem-stability` -/

section RigidityStability

/-- Exact inductive unrolling of `a_{t+1} ≤ q_t a_t + q_t c_t` with `a_0 = 0`. -/
theorem rigidity_recurrence_bound (a q c : ℕ → ℝ) (hq : ∀ t, 0 ≤ q t)
    (h0 : a 0 = 0) (hstep : ∀ t, a (t + 1) ≤ q t * a t + q t * c t) :
    ∀ t : ℕ, a t ≤ ∑ k ∈ Finset.range t, (∏ j ∈ Finset.Ico k t, q j) * c k := by
  intro t
  induction t with
  | zero => simp [h0]
  | succ m ih =>
    have hmul : q m * a m ≤
        q m * ∑ k ∈ Finset.range m, (∏ j ∈ Finset.Ico k m, q j) * c k :=
      mul_le_mul_of_nonneg_left ih (hq m)
    have h1 : a (m + 1) ≤
        (∑ k ∈ Finset.range m, q m * ((∏ j ∈ Finset.Ico k m, q j) * c k)) + q m * c m := by
      rw [← Finset.mul_sum]
      linarith [hstep m]
    have h2 : ∑ k ∈ Finset.range (m + 1), (∏ j ∈ Finset.Ico k (m + 1), q j) * c k =
        (∑ k ∈ Finset.range m, q m * ((∏ j ∈ Finset.Ico k m, q j) * c k)) + q m * c m := by
      rw [Finset.sum_range_succ]
      have hlast : (∏ j ∈ Finset.Ico m (m + 1), q j) * c m = q m * c m := by
        simp [Nat.Ico_succ_singleton]
      rw [hlast]
      congr 1
      refine Finset.sum_congr rfl fun k hk => ?_
      have hkm : k ≤ m := Nat.le_of_lt (Finset.mem_range.mp hk)
      rw [Finset.prod_Ico_succ_top hkm]
      ring
    linarith

/-- RIG-3 exact fiber lift implies surjectivity of the bonding map when the domain is nonempty. -/
theorem fiber_lift_implies_surjective {α β : Type u} [MetricSpace α] [MetricSpace β]
    [Nonempty α] (f : α → β) {K : ℝ}
    (hlift : ∀ (u : α) (v : β), ∃ u' : α, f u' = v ∧ dist u u' ≤ K * dist (f u) v) :
    Function.Surjective f := by
  intro v
  obtain ⟨u', hfu', _⟩ := hlift (Classical.choice inferInstance) v
  exact ⟨u', hfu'⟩

/-- Directed compatible lift: under RIG-1..RIG-5, every history `x ∈ coherentCarrier p` has a
compatible history `y ∈ coherentCarrier q` within `ENNReal.ofReal (C * E_w)`. -/
theorem rigidity_directed_lift {w : Weights} {S : ℕ → Type u}
    [∀ n, MetricSpace (S n)] [∀ n, Nonempty (S n)]
    (p q : (n : ℕ) → S (n + 1) → S n)
    (K eps : ℕ → ℝ) (hK : ∀ t, 0 < K t) (heps0 : ∀ t, 0 ≤ eps t)
    (C : ℝ) (hC : 0 ≤ C)
    (hC_bound : ∀ k t : ℕ, k ≤ t →
      (∏ j ∈ Finset.Ico k (t + 1), ((w.value (j + 1) : ℝ) * K j / (w.value j : ℝ))) ≤ C)
    (hlift_q : ∀ (t : ℕ) (u : S (t + 1)) (v : S t),
      ∃ u' : S (t + 1), q t u' = v ∧ dist u u' ≤ K t * dist (q t u) v)
    (hdef : ∀ (t : ℕ) (u : S (t + 1)), dist (p t u) (q t u) ≤ eps t)
    (hsum : Summable fun t : ℕ => (w.value t : ℝ) * eps t)
    (x : Carrier w S) (hx : x ∈ coherentCarrier p) :
    ∃ y : Carrier w S, y ∈ coherentCarrier q ∧
      edist x y ≤ ENNReal.ofReal (C * ∑' t : ℕ, (w.value t : ℝ) * eps t) := by
  classical
  let stepLift : ∀ (t : ℕ) (v : S t),
      {u' : S (t + 1) // q t u' = v ∧
        dist (x.coord (t + 1)) u' ≤ K t * dist (q t (x.coord (t + 1))) v} :=
    fun t v =>
      ⟨Classical.choose (hlift_q t (x.coord (t + 1)) v),
        Classical.choose_spec (hlift_q t (x.coord (t + 1)) v)⟩
  let yCoord : (t : ℕ) → S t := Nat.rec (x.coord 0) (fun t yt => (stepLift t yt).val)
  let y : Carrier w S := ⟨yCoord⟩
  have hy_coh : y ∈ coherentCarrier q := fun t => (stepLift t (yCoord t)).property.1
  let qt : ℕ → ℝ := fun t => (w.value (t + 1) : ℝ) * K t / (w.value t : ℝ)
  let atSeq : ℕ → ℝ := fun t => (w.value t : ℝ) * dist (x.coord t) (y.coord t)
  have hqt_nn : ∀ t, 0 ≤ qt t := fun t => by
    dsimp only [qt]
    exact div_nonneg (mul_nonneg (w.positive (t + 1)).le (hK t).le) (w.positive t).le
  have ha0 : atSeq 0 = 0 := by simp [atSeq, y, yCoord]
  have hastep : ∀ t, atSeq (t + 1) ≤ qt t * atSeq t + qt t * ((w.value t : ℝ) * eps t) := by
    intro t
    have hlift_bd : dist (x.coord (t + 1)) (yCoord (t + 1)) ≤
        K t * dist (q t (x.coord (t + 1))) (yCoord t) :=
      (stepLift t (yCoord t)).property.2
    have htri : dist (q t (x.coord (t + 1))) (yCoord t) ≤
        dist (q t (x.coord (t + 1))) (p t (x.coord (t + 1))) + dist (x.coord t) (yCoord t) := by
      have h1 := dist_triangle (q t (x.coord (t + 1))) (p t (x.coord (t + 1))) (yCoord t)
      simpa only [hx t] using h1
    have hdef_t : dist (q t (x.coord (t + 1))) (p t (x.coord (t + 1))) ≤ eps t := by
      rw [dist_comm]; exact hdef t (x.coord (t + 1))
    have hd_step : dist (x.coord (t + 1)) (yCoord (t + 1)) ≤
        K t * (dist (x.coord t) (yCoord t) + eps t) :=
      hlift_bd.trans (mul_le_mul_of_nonneg_left (by linarith) (hK t).le)
    have hwt_pos : (0 : ℝ) < (w.value t : ℝ) := w.positive t
    have hwt1_nn : (0 : ℝ) ≤ (w.value (t + 1) : ℝ) := (w.positive (t + 1)).le
    have hmul := mul_le_mul_of_nonneg_left hd_step hwt1_nn
    have hrhs : (w.value (t + 1) : ℝ) * (K t * (dist (x.coord t) (yCoord t) + eps t)) =
        qt t * atSeq t + qt t * ((w.value t : ℝ) * eps t) := by
      dsimp only [qt, atSeq, y]
      field_simp [hwt_pos.ne']
    exact hmul.trans_eq hrhs
  have hrec := rigidity_recurrence_bound atSeq qt (fun t => (w.value t : ℝ) * eps t)
    hqt_nn ha0 hastep
  have hterm_nn : ∀ t, 0 ≤ (w.value t : ℝ) * eps t := fun t =>
    mul_nonneg (w.positive t).le (heps0 t)
  refine ⟨y, hy_coh, ?_⟩
  rw [edist_eq_rho]
  refine iSup_le fun t => ?_
  have hat_le : atSeq t ≤ C * ∑' k : ℕ, (w.value k : ℝ) * eps k := by
    cases t with
    | zero =>
      rw [ha0]
      exact mul_nonneg hC (tsum_nonneg hterm_nn)
    | succ m =>
      have h1 := hrec (m + 1)
      have h2 : ∑ k ∈ Finset.range (m + 1),
          (∏ j ∈ Finset.Ico k (m + 1), qt j) * ((w.value k : ℝ) * eps k) ≤
          ∑ k ∈ Finset.range (m + 1), C * ((w.value k : ℝ) * eps k) := by
        refine Finset.sum_le_sum fun k hk => ?_
        have hkm : k ≤ m := Nat.le_of_lt_succ (Finset.mem_range.mp hk)
        exact mul_le_mul_of_nonneg_right (hC_bound k m hkm) (hterm_nn k)
      have h3 : ∑ k ∈ Finset.range (m + 1), C * ((w.value k : ℝ) * eps k) ≤
          C * ∑' k : ℕ, (w.value k : ℝ) * eps k := by
        rw [← Finset.mul_sum]
        exact mul_le_mul_of_nonneg_left
          (hsum.sum_le_tsum (Finset.range (m + 1)) fun k _ => hterm_nn k) hC
      exact (h1.trans h2).trans h3
  have hconv : (w.value t : ℝ≥0∞) * edist (x.coord t) (y.coord t) =
      ENNReal.ofReal (atSeq t) := by
    rw [edist_dist, ← ENNReal.ofReal_coe_nnreal,
      ← ENNReal.ofReal_mul (show (0 : ℝ) ≤ w.value t from (w.value t).coe_nonneg)]
  rw [hconv]
  exact ENNReal.ofReal_le_ofReal hat_le

/-- Target `basecore:theorem:thm-rigidity`: under RIG-1..RIG-5, both inverse limits `I` and `Ĩ`
are nonempty, every history in either limit admits a compatible counterpart within `C * E_w`,
and `Metric.hausdorffEDist I Ĩ ≤ ENNReal.ofReal (C * E_w)`. -/
theorem thm_rigidity {w : Weights} {S : ℕ → Type u}
    [∀ n, MetricSpace (S n)] [∀ n, Nonempty (S n)]
    (p q : (n : ℕ) → S (n + 1) → S n)
    (K eps : ℕ → ℝ) (hK : ∀ t, 0 < K t) (heps0 : ∀ t, 0 ≤ eps t)
    (C : ℝ) (hC : 0 ≤ C)
    (hC_bound : ∀ k t : ℕ, k ≤ t →
      (∏ j ∈ Finset.Ico k (t + 1), ((w.value (j + 1) : ℝ) * K j / (w.value j : ℝ))) ≤ C)
    (hlift_p : ∀ (t : ℕ) (u : S (t + 1)) (v : S t),
      ∃ u' : S (t + 1), p t u' = v ∧ dist u u' ≤ K t * dist (p t u) v)
    (hlift_q : ∀ (t : ℕ) (u : S (t + 1)) (v : S t),
      ∃ u' : S (t + 1), q t u' = v ∧ dist u u' ≤ K t * dist (q t u) v)
    (hdef : ∀ (t : ℕ) (u : S (t + 1)), dist (p t u) (q t u) ≤ eps t)
    (hsum : Summable fun t : ℕ => (w.value t : ℝ) * eps t) :
    let I : Set (Carrier w S) := coherentCarrier p
    let Itilde : Set (Carrier w S) := coherentCarrier q
    let Ew : ℝ := ∑' t : ℕ, (w.value t : ℝ) * eps t
    I.Nonempty ∧ Itilde.Nonempty ∧
    (∀ x ∈ I, ∃ y ∈ Itilde, edist x y ≤ ENNReal.ofReal (C * Ew)) ∧
    (∀ y ∈ Itilde, ∃ x ∈ I, edist y x ≤ ENNReal.ofReal (C * Ew)) ∧
    Metric.hausdorffEDist I Itilde ≤ ENNReal.ofReal (C * Ew) := by
  intro I Itilde Ew
  have hsurj_p : ∀ t, Function.Surjective (p t) :=
    fun t => fiber_lift_implies_surjective (p t) (hlift_p t)
  have hsurj_q : ∀ t, Function.Surjective (q t) :=
    fun t => fiber_lift_implies_surjective (q t) (hlift_q t)
  have hIne : I.Nonempty := by
    obtain ⟨x⟩ := QICNLean.InverseLimitTopology.inverse_limit_nonempty p hsurj_p
    exact ⟨⟨x.val⟩, x.property⟩
  have hItne : Itilde.Nonempty := by
    obtain ⟨y⟩ := QICNLean.InverseLimitTopology.inverse_limit_nonempty q hsurj_q
    exact ⟨⟨y.val⟩, y.property⟩
  have hfwd : ∀ x ∈ I, ∃ y ∈ Itilde, edist x y ≤ ENNReal.ofReal (C * Ew) :=
    fun x hx => rigidity_directed_lift p q K eps hK heps0 C hC hC_bound hlift_q hdef hsum x hx
  have hdef_symm : ∀ (t : ℕ) (u : S (t + 1)), dist (q t u) (p t u) ≤ eps t :=
    fun t u => by rw [dist_comm]; exact hdef t u
  have hbwd : ∀ y ∈ Itilde, ∃ x ∈ I, edist y x ≤ ENNReal.ofReal (C * Ew) :=
    fun y hy => rigidity_directed_lift q p K eps hK heps0 C hC hC_bound hlift_p hdef_symm hsum y hy
  refine ⟨hIne, hItne, hfwd, hbwd, ?_⟩
  rw [Metric.hausdorffEDist_def]
  refine max_le (iSup₂_le fun x hx => ?_) (iSup₂_le fun y hy => ?_)
  · obtain ⟨y, hy, hxy⟩ := hfwd x hx
    exact (Metric.infEDist_le_edist_of_mem hy).trans hxy
  · obtain ⟨x, hx, hyx⟩ := hbwd y hy
    exact (Metric.infEDist_le_edist_of_mem hx).trans hyx

/-- Target `paper1:lem-stability`: on common compact metric stages with continuous bonds
and vanishing weighted diameter tail `w_t * ediam(S_t) → 0`, both limits are nonempty compact
subsets of the common weighted history metric space and obey `d_H(I, Ĩ) ≤ C * D_w`. -/
theorem lem_stability {w : Weights} {S : ℕ → Type u}
    [∀ n, MetricSpace (S n)] [∀ n, CompactSpace (S n)] [∀ n, Nonempty (S n)]
    (p q : (n : ℕ) → S (n + 1) → S n)
    (hp : ∀ n, Continuous (p n)) (hq : ∀ n, Continuous (q n))
    (htail : Tendsto (fun n => (w.value n : ℝ≥0∞) * Metric.ediam (Set.univ : Set (S n)))
      atTop (𝓝 0))
    (K eps : ℕ → ℝ) (hK : ∀ t, 0 < K t) (heps0 : ∀ t, 0 ≤ eps t)
    (C : ℝ) (hC : 0 ≤ C)
    (hC_bound : ∀ k t : ℕ, k ≤ t →
      (∏ j ∈ Finset.Ico k (t + 1), ((w.value (j + 1) : ℝ) * K j / (w.value j : ℝ))) ≤ C)
    (hlift_p : ∀ (t : ℕ) (u : S (t + 1)) (v : S t),
      ∃ u' : S (t + 1), p t u' = v ∧ dist u u' ≤ K t * dist (p t u) v)
    (hlift_q : ∀ (t : ℕ) (u : S (t + 1)) (v : S t),
      ∃ u' : S (t + 1), q t u' = v ∧ dist u u' ≤ K t * dist (q t u) v)
    (hdef : ∀ (t : ℕ) (u : S (t + 1)), dist (p t u) (q t u) ≤ eps t)
    (hsum : Summable fun t : ℕ => (w.value t : ℝ) * eps t) :
    let I : Set (Carrier w S) := coherentCarrier p
    let Itilde : Set (Carrier w S) := coherentCarrier q
    let Dw : ℝ := ∑' t : ℕ, (w.value t : ℝ) * eps t
    I.Nonempty ∧ Itilde.Nonempty ∧ IsCompact I ∧ IsCompact Itilde ∧
    Metric.hausdorffEDist I Itilde ≤ ENNReal.ofReal (C * Dw) ∧
    (Metric.hausdorffEDist I Itilde).toReal ≤ C * Dw := by
  intro I Itilde Dw
  obtain ⟨hIne, hItne, _, _, hhd⟩ :=
    thm_rigidity p q K eps hK heps0 C hC hC_bound hlift_p hlift_q hdef hsum
  have hDw_nn : 0 ≤ C * Dw :=
    mul_nonneg hC (tsum_nonneg fun t => mul_nonneg (w.positive t).le (heps0 t))
  refine ⟨hIne, hItne, coherentCarrier_isCompact p hp htail,
    coherentCarrier_isCompact q hq htail, hhd,
    ENNReal.toReal_le_of_le_ofReal hDw_nn hhd⟩

/-- Negative control for RIG-2: when `q_t = 2` (`w_t = 2^{-t}`, `K_t = 4`), a single finite-cost
defect `eps_0 = 1` (`E_w = 1`) amplifies geometrically as `a_t = 2^t`, exceeding every bound. -/
theorem rigidity_rig2_blowup_control (M : ℝ) :
    let a : ℕ → ℝ := fun t => if t = 0 then 0 else (2 : ℝ) ^ t
    (∀ t : ℕ, a (t + 1) = 2 * a t + (if t = 0 then 2 else 0)) ∧
    ∃ t : ℕ, M < a t := by
  intro a
  constructor
  · intro t
    cases t with
    | zero => simp [a]
    | succ m =>
      simp [a, pow_succ]
      ring
  · obtain ⟨t, ht⟩ := exists_nat_gt (max M 0)
    refine ⟨t + 1, ?_⟩
    have hpow : ((t + 1 : ℕ) : ℝ) ≤ (2 : ℝ) ^ (t + 1) := by
      have hnat : ∀ k : ℕ, k ≤ 2 ^ k := fun k => by
        induction k with
        | zero => norm_num
        | succ n ih =>
          have hpos : 0 < (2 : ℕ) ^ n := by positivity
          rw [pow_succ]
          omega
      exact_mod_cast hnat (t + 1)
    have hM : M ≤ max M 0 := le_max_left _ _
    simp only [a, Nat.succ_ne_zero, ↓reduceIte]
    push_cast at hpow
    linarith

end RigidityStability

/-! ## Section 2: Target `paper1:prop-weighted-history` (+ General Converse) -/

section WeightedHistoryPaper1

/-- General non-vanishing tail converse on ANY full product (`paper1:prop-weighted-history` proof):
if `w_n * ediam(S_n)` does NOT tend to `0`, then for any base point `x : Carrier w S` there exist
`η > 0` and a sequence `y : ℕ → Carrier w S` converging coordinatewise to `x` yet staying at
`edist (y k) x ≥ η / 2` for every `k`, so the weighted metric cannot induce the product topology. -/
theorem prop_weighted_history_converse_nonvanishing {w : Weights} {S : ℕ → Type u}
    [∀ n, MetricSpace (S n)] (x : Carrier w S)
    (hnot : ¬ Tendsto (fun n => (w.value n : ℝ≥0∞) * Metric.ediam (Set.univ : Set (S n)))
      atTop (𝓝 0)) :
    ∃ η : ℝ≥0∞, 0 < η ∧ η < ∞ ∧
      ∃ y : ℕ → Carrier w S,
        (∀ n : ℕ, Tendsto (fun k => (y k).coord n) atTop (𝓝 (x.coord n))) ∧
        (∀ k : ℕ, η / 2 ≤ edist (y k) x) ∧
        ¬ Tendsto y atTop (𝓝 x) := by
  classical
  have hex_eta : ∃ η : ℝ≥0∞, 0 < η ∧ η < ∞ ∧
      ∀ N : ℕ, ∃ n ≥ N, η < (w.value n : ℝ≥0∞) * Metric.ediam (Set.univ : Set (S n)) := by
    by_contra hall
    push Not at hall
    apply hnot
    rw [ENNReal.tendsto_atTop_zero]
    intro ε hε
    obtain ⟨η, hη0, hηε⟩ := exists_between hε
    have hηtop : η < ∞ := lt_of_lt_of_le hηε le_top
    obtain ⟨N, hN⟩ := hall η hη0 hηtop
    exact ⟨N, fun n hn => (hN n hn).trans hηε.le⟩
  obtain ⟨η, hη0, hηtop, hfreq⟩ := hex_eta
  let idx : ℕ → ℕ := Nat.rec
    (Classical.choose (hfreq 0))
    (fun k prev => Classical.choose (hfreq (prev + 1)))
  have hidx_gt : ∀ k : ℕ,
      η < (w.value (idx k) : ℝ≥0∞) * Metric.ediam (Set.univ : Set (S (idx k))) := by
    intro k
    cases k with
    | zero => exact (Classical.choose_spec (hfreq 0)).2
    | succ m => exact (Classical.choose_spec (hfreq (idx m + 1))).2
  have hidx_mono : StrictMono idx := strictMono_nat_of_lt_succ fun k => by
    have hge : idx k + 1 ≤ idx (k + 1) := (Classical.choose_spec (hfreq (idx k + 1))).1
    omega
  have hfar : ∀ k : ℕ, ∃ z : S (idx k),
      η / 2 ≤ (w.value (idx k) : ℝ≥0∞) * edist z (x.coord (idx k)) := by
    intro k
    have hlt := hidx_gt k
    unfold Metric.ediam at hlt
    rw [ENNReal.mul_iSup] at hlt
    obtain ⟨a, ha⟩ := lt_iSup_iff.mp hlt
    rw [ENNReal.mul_iSup] at ha
    obtain ⟨_, ha'⟩ := lt_iSup_iff.mp ha
    rw [ENNReal.mul_iSup] at ha'
    obtain ⟨b, hb⟩ := lt_iSup_iff.mp ha'
    rw [ENNReal.mul_iSup] at hb
    obtain ⟨_, hab⟩ := lt_iSup_iff.mp hb
    have htri : (w.value (idx k) : ℝ≥0∞) * edist a b ≤
        (w.value (idx k) : ℝ≥0∞) * edist a (x.coord (idx k)) +
        (w.value (idx k) : ℝ≥0∞) * edist b (x.coord (idx k)) := by
      rw [← mul_add]
      refine mul_le_mul_right ?_ _
      rw [edist_comm b (x.coord (idx k))]
      exact edist_triangle a (x.coord (idx k)) b
    have hsum_gt : η < (w.value (idx k) : ℝ≥0∞) * edist a (x.coord (idx k)) +
        (w.value (idx k) : ℝ≥0∞) * edist b (x.coord (idx k)) := lt_of_lt_of_le hab htri
    by_cases h1 : η / 2 ≤ (w.value (idx k) : ℝ≥0∞) * edist a (x.coord (idx k))
    · exact ⟨a, h1⟩
    · refine ⟨b, ?_⟩
      by_contra h2
      have h1lt : (w.value (idx k) : ℝ≥0∞) * edist a (x.coord (idx k)) < η / 2 := not_le.mp h1
      have h2lt : (w.value (idx k) : ℝ≥0∞) * edist b (x.coord (idx k)) < η / 2 := not_le.mp h2
      have hadd : (w.value (idx k) : ℝ≥0∞) * edist a (x.coord (idx k)) +
          (w.value (idx k) : ℝ≥0∞) * edist b (x.coord (idx k)) ≤ η / 2 + η / 2 :=
        add_le_add h1lt.le h2lt.le
      rw [ENNReal.add_halves] at hadd
      exact (not_le_of_gt hsum_gt) hadd
  choose z hz using hfar
  let y : ℕ → Carrier w S := fun k =>
    ⟨Function.update x.coord (idx k) (z k)⟩
  have hcoord : ∀ n : ℕ, Tendsto (fun k => (y k).coord n) atTop (𝓝 (x.coord n)) := by
    intro n
    refine tendsto_atTop_of_eventually_const (i₀ := n + 1) fun k hk => ?_
    have hgt : n < idx k := lt_of_lt_of_le (by omega : n < k) (hidx_mono.id_le k)
    have hne : idx k ≠ n := hgt.ne'
    simp [y, hne.symm]
  have hdist_ge : ∀ k : ℕ, η / 2 ≤ edist (y k) x := by
    intro k
    have hyk : (y k).coord (idx k) = z k := by simp [y]
    rw [edist_eq_rho]
    refine (hz k).trans ?_
    rw [← hyk]
    exact coordinate_le_rho (y k) x (idx k)
  have hnot_tend : ¬ Tendsto y atTop (𝓝 x) := by
    intro ht
    have hhalf_pos : (0 : ℝ≥0∞) < η / 2 :=
      ENNReal.div_pos hη0.ne' (by simp)
    obtain ⟨N, hN⟩ := EMetric.tendsto_atTop.mp ht (η / 2) hhalf_pos
    exact (not_le_of_gt (hN N le_rfl)) (hdist_ge N)
  exact ⟨η, hη0, hηtop, y, hcoord, hdist_ge, hnot_tend⟩

/-- Master witness for `paper1:proposition:prop-weighted-history` assembling every clause:
full-product finiteness iff bounded tail, finite-diameter global bound iff, inverse-limit
finiteness iff `I ⊆ P_b`, completeness of `P_b` and `I ∩ P_b`, real prefix-tail difference bound,
product-topology homeomorphism and compactness under vanishing weighted diameter tails, general
non-vanishing tail converse on any full product, and surjective lift through every stage point. -/
theorem prop_weighted_history_paper1 {w : Weights} {S : ℕ → Type u}
    [∀ n, MetricSpace (S n)] [∀ n, CompleteSpace (S n)] [∀ n, Nonempty (S n)]
    (p : (n : ℕ) → S (n + 1) → S n) (hp : ∀ n, Continuous (p n)) :
    ((∀ x y : Carrier w S, rho x y < ∞) ↔
      ∃ N : ℕ, ∃ M : ℝ≥0, ∀ n ≥ N,
        (w.value n : ℝ≥0∞) * Metric.ediam (Set.univ : Set (S n)) ≤ M) ∧
    ((∀ n, Metric.ediam (Set.univ : Set (S n)) < ∞) →
      ((∃ N : ℕ, ∃ M : ℝ≥0, ∀ n ≥ N,
          (w.value n : ℝ≥0∞) * Metric.ediam (Set.univ : Set (S n)) ≤ M) ↔
        (⨆ n, (w.value n : ℝ≥0∞) * Metric.ediam (Set.univ : Set (S n))) < ∞)) ∧
    (∀ b : Carrier w S, b ∈ coherentCarrier p →
      ((∀ x ∈ coherentCarrier (w := w) p, ∀ y ∈ coherentCarrier (w := w) p, rho x y < ∞) ↔
        coherentCarrier p ⊆ {x | edist x b < ∞})) ∧
    (∀ b : Carrier w S,
      CompleteSpace (Sector b) ∧
      CompleteSpace {x : Carrier w S // x ∈ coherentCarrier p ∧ edist x b < ∞}) ∧
    (∀ (x y : Carrier w S) (N : ℕ), rho x y < ∞ →
      (⨆ (t : ℕ) (_ : N < t),
        (w.value t : ℝ≥0∞) * Metric.ediam (Set.univ : Set (S t))) < ∞ →
      let pref : ℝ≥0∞ :=
        (Finset.range (N + 1)).sup (fun t => (w.value t : ℝ≥0∞) * edist (x.coord t) (y.coord t))
      let tail : ℝ≥0∞ :=
        ⨆ (t : ℕ) (_ : N < t), (w.value t : ℝ≥0∞) * Metric.ediam (Set.univ : Set (S t))
      0 ≤ (rho x y).toReal - pref.toReal ∧ (rho x y).toReal - pref.toReal ≤ tail.toReal) ∧
    (Tendsto (fun n => (w.value n : ℝ≥0∞) * Metric.ediam (Set.univ : Set (S n))) atTop (𝓝 0) →
      Nonempty (Carrier w S ≃ₜ ((n : ℕ) → S n)) ∧
      ((∀ n, CompactSpace (S n)) → IsCompact (coherentCarrier (w := w) p))) ∧
    (∀ x : Carrier w S,
      ¬ Tendsto (fun n => (w.value n : ℝ≥0∞) * Metric.ediam (Set.univ : Set (S n)))
        atTop (𝓝 0) →
      ∃ η : ℝ≥0∞, 0 < η ∧ η < ∞ ∧
        ∃ y : ℕ → Carrier w S,
          (∀ n : ℕ, Tendsto (fun k => (y k).coord n) atTop (𝓝 (x.coord n))) ∧
          (∀ k : ℕ, η / 2 ≤ edist (y k) x) ∧ ¬ Tendsto y atTop (𝓝 x)) ∧
    ((∀ n, Function.Surjective (p n)) →
      ∀ (t : ℕ) (z : S t), ∃ x : Carrier w S, x ∈ coherentCarrier p ∧ x.coord t = z) := by
  refine ⟨full_product_finite_iff_bounded_tail,
    fun hfin => finite_diam_bounded_tail_iff_global hfin,
    fun b hb => inverse_limit_finite_iff_subset_sector p hb,
    fun b => ⟨sector_complete b, coherent_sector_complete p hp b⟩,
    fun x y N hfin htail => weighted_sup_real_prefix_tail_diff x y N hfin htail,
    fun htail => ⟨⟨carrierHomeomorphPi htail⟩, fun hcomp => by
      letI : ∀ n, CompactSpace (S n) := hcomp
      exact coherentCarrier_isCompact p hp htail⟩,
    fun x hnot => prop_weighted_history_converse_nonvanishing x hnot,
    fun hsurj t z => prop_weighted_history_surjective_lift p hsurj t z⟩

end WeightedHistoryPaper1

/-! ## Section 3: Targets `paper1:thm-rigidity` & `isomorphism-under-vanishing-deformation-l425` -/

section CoherentTransportPaper1

/-- Target `paper1:theorem:thm-rigidity`: commuting coordinate homeomorphisms induce a
homeomorphism `H : I ≃ₜ Ĩ` with explicit coordinate inverse and displacement bound. -/
theorem thm_rigidity_coherent_transport {w : Weights} {S : ℕ → Type u}
    [∀ n, EMetricSpace (S n)]
    (p q : (n : ℕ) → S (n + 1) → S n)
    (eProd : Carrier w S ≃ₜ ((n : ℕ) → S n))
    (heFun : ∀ x : Carrier w S, eProd x = x.coord)
    (h : (n : ℕ) → S n ≃ₜ S n)
    (hcomm : ∀ n z, q n (h (n + 1) z) = h n (p n z)) :
    ∃ H : coherentCarrier (w := w) p ≃ₜ coherentCarrier (w := w) q,
      (∀ x n, (H x).val.coord n = h n (x.val.coord n)) ∧
      (∀ y n, (H.symm y).val.coord n = (h n).symm (y.val.coord n)) ∧
      (∀ x, edist x.val (H x).val ≤
        ⨆ n : ℕ, (w.value n : ℝ≥0∞) * ⨆ z : S n, edist z (h n z)) :=
  prop_coherent_history_transport p q eProd heFun h hcomm

/-- Target `paper1:corollary:isomorphism-under-vanishing-deformation-l425`: for any family
`h r` of commuting coordinate homeomorphisms with displacement envelope
`b r = ⨆ t, w_t * ⨆ z, edist z (h r t z) → 0`, the induced transports `H r : I ≃ₜ I_r`
converge uniformly to the inclusion `I ↪ Carrier w S` in the common history space. -/
theorem cor_small_displacement_uniform_convergence {ι : Type v} {l : Filter ι}
    {w : Weights} {S : ℕ → Type u} [∀ n, EMetricSpace (S n)]
    (p : (n : ℕ) → S (n + 1) → S n)
    (q : ι → (n : ℕ) → S (n + 1) → S n)
    (eProd : Carrier w S ≃ₜ ((n : ℕ) → S n))
    (heFun : ∀ x : Carrier w S, eProd x = x.coord)
    (h : ι → (n : ℕ) → S n ≃ₜ S n)
    (hcomm : ∀ r n z, q r n (h r (n + 1) z) = h r n (p n z))
    (hvanish : Tendsto
      (fun r => ⨆ n : ℕ, (w.value n : ℝ≥0∞) * ⨆ z : S n, edist z (h r n z)) l (𝓝 0)) :
    let H : (r : ι) → coherentCarrier (w := w) p ≃ₜ coherentCarrier (w := w) (q r) :=
      fun r => coherentTransportHomeomorph p (q r) eProd heFun (h r) (hcomm r)
    ∀ ε : ℝ≥0∞, 0 < ε → ∀ᶠ r in l, ∀ x : coherentCarrier (w := w) p,
      edist ((H r x).val) x.val < ε := by
  intro H ε hε
  filter_upwards [hvanish.eventually (gt_mem_nhds hε)] with r hr x
  rw [edist_comm]
  exact lt_of_le_of_lt (coherentTransport_displacement_le (fun n => h r n) x.val) hr

end CoherentTransportPaper1

/-! ## Section 4: Target `paper3:theorem:thm-compact-polish-consistency` -/

section CompactPolishConsistency

/-- Truncated coordinate metric wrapper `b(x, y) = min 1 (dist x y)`. -/
@[ext]
structure CappedStage (α : Type u) where
  val : α

def cappedDist {α : Type u} [MetricSpace α] (x y : CappedStage α) : ℝ :=
  min 1 (dist x.val y.val)

theorem cappedDist_nonneg {α : Type u} [MetricSpace α] (x y : CappedStage α) :
    0 ≤ cappedDist x y :=
  le_min zero_le_one dist_nonneg

theorem cappedDist_le_one {α : Type u} [MetricSpace α] (x y : CappedStage α) :
    cappedDist x y ≤ 1 :=
  min_le_left 1 _

theorem cappedDist_le_dist {α : Type u} [MetricSpace α] (x y : CappedStage α) :
    cappedDist x y ≤ dist x.val y.val :=
  min_le_right 1 _

instance cappedStageMetricSpace {α : Type u} [MetricSpace α] : MetricSpace (CappedStage α) where
  dist := cappedDist
  dist_self x := by simp [cappedDist]
  dist_comm x y := by simp [cappedDist, dist_comm]
  dist_triangle x y z := by
    unfold cappedDist
    have htri := dist_triangle x.val y.val z.val
    rcases le_total 1 (dist x.val y.val) with hxy | hxy
    · rw [min_eq_left hxy]
      exact (min_le_left 1 _).trans (le_add_of_nonneg_right (le_min zero_le_one dist_nonneg))
    · rcases le_total 1 (dist y.val z.val) with hyz | hyz
      · rw [min_eq_left hyz]
        exact (min_le_left 1 _).trans (le_add_of_nonneg_left (le_min zero_le_one dist_nonneg))
      · rw [min_eq_right hxy, min_eq_right hyz]
        exact (min_le_right 1 _).trans htri
  eq_of_dist_eq_zero {x y} h := by
    unfold cappedDist at h
    rcases min_eq_iff.mp h with ⟨h1, _⟩ | ⟨hd, _⟩
    · exfalso; norm_num at h1
    · exact CappedStage.ext (dist_eq_zero.mp hd)

/-- Truncating a metric at `1` preserves the exact topology (`α ≃ₜ CappedStage α`). -/
def cappedHomeomorph (α : Type u) [MetricSpace α] : α ≃ₜ CappedStage α where
  toFun := CappedStage.mk
  invFun := CappedStage.val
  left_inv _ := rfl
  right_inv _ := rfl
  continuous_toFun := by
    rw [Metric.continuous_iff]
    intro x ε hε
    exact ⟨ε, hε, fun y hy => (cappedDist_le_dist ⟨y⟩ ⟨x⟩).trans_lt hy⟩
  continuous_invFun := by
    rw [Metric.continuous_iff]
    intro x ε hε
    refine ⟨min 1 ε, lt_min zero_lt_one hε, fun y hy => ?_⟩
    have h1 : min 1 (dist y.val x.val) < min 1 ε := hy
    have hlt1 : min 1 (dist y.val x.val) < 1 := lt_of_lt_of_le h1 (min_le_left 1 ε)
    have hdist_lt1 : dist y.val x.val < 1 := by
      by_contra hge
      rw [min_eq_left (not_lt.mp hge)] at hlt1
      exact lt_irrefl 1 hlt1
    rw [min_eq_right hdist_lt1.le] at h1
    exact lt_of_lt_of_le h1 (min_le_right 1 ε)

theorem cappedStage_completeSpace {α : Type u} [MetricSpace α] [CompleteSpace α] :
    CompleteSpace (CappedStage α) := by
  refine Metric.complete_of_cauchySeq_tendsto fun u hu => ?_
  have hcauchy : CauchySeq (fun k => (u k).val) := by
    rw [Metric.cauchySeq_iff] at hu ⊢
    intro ε hε
    obtain ⟨N, hN⟩ := hu (min 1 ε) (lt_min zero_lt_one hε)
    refine ⟨N, fun m hm n hn => ?_⟩
    have h1 : min 1 (dist (u m).val (u n).val) < min 1 ε := hN m hm n hn
    have hlt1 : min 1 (dist (u m).val (u n).val) < 1 := lt_of_lt_of_le h1 (min_le_left 1 ε)
    have hd1 : dist (u m).val (u n).val < 1 := by
      by_contra hge
      rw [min_eq_left (not_lt.mp hge)] at hlt1
      exact lt_irrefl 1 hlt1
    rw [min_eq_right hd1.le] at h1
    exact lt_of_lt_of_le h1 (min_le_right 1 ε)
  obtain ⟨a, ha⟩ := cauchySeq_tendsto_of_complete hcauchy
  refine ⟨⟨a⟩, ?_⟩
  exact (cappedHomeomorph α).continuous.tendsto a |>.comp ha

/-- Self-contained injective encoding of `List ℕ` into `ℕ` for countable separability without
relying on external `Encodable` imports. -/
def encodeNatList : List ℕ → ℕ
  | [] => 0
  | a :: l => 2 ^ a * (2 * encodeNatList l + 1)

private theorem two_pow_mul_odd_inj {a b m n : ℕ}
    (h : 2 ^ a * (2 * m + 1) = 2 ^ b * (2 * n + 1)) : a = b ∧ m = n := by
  have hab : a = b := by
    by_contra hne
    rcases Nat.lt_or_gt_of_ne hne with hlt | hgt
    · have h1 : 2 ^ a * (2 * m + 1) = 2 ^ a * (2 ^ (b - a) * (2 * n + 1)) := by
        rw [← mul_assoc, ← pow_add, show a + (b - a) = b by omega]; exact h
      have h2 := Nat.eq_of_mul_eq_mul_left (Nat.pow_pos (by norm_num : 0 < 2)) h1
      have heven : 2 ∣ 2 ^ (b - a) * (2 * n + 1) :=
        dvd_mul_of_dvd_left (dvd_pow_self 2 (by omega : b - a ≠ 0)) _
      rw [← h2] at heven
      omega
    · have h1 : 2 ^ b * (2 ^ (a - b) * (2 * m + 1)) = 2 ^ b * (2 * n + 1) := by
        rw [← mul_assoc, ← pow_add, show b + (a - b) = a by omega]; exact h
      have h2 := Nat.eq_of_mul_eq_mul_left (Nat.pow_pos (by norm_num : 0 < 2)) h1
      have heven : 2 ∣ 2 ^ (a - b) * (2 * m + 1) :=
        dvd_mul_of_dvd_left (dvd_pow_self 2 (by omega : a - b ≠ 0)) _
      rw [h2] at heven
      omega
  subst hab
  have h2 := Nat.eq_of_mul_eq_mul_left (Nat.pow_pos (by norm_num : 0 < 2)) h
  exact ⟨rfl, by omega⟩

theorem encodeNatList_injective : Function.Injective encodeNatList := by
  intro l1
  induction l1 with
  | nil =>
    intro l2 h
    cases l2 with
    | nil => rfl
    | cons b t2 =>
      simp only [encodeNatList] at h
      have hpos : 0 < 2 ^ b * (2 * encodeNatList t2 + 1) :=
        Nat.mul_pos (Nat.pow_pos (by norm_num)) (by omega)
      omega
  | cons a t1 ih =>
    intro l2 h
    cases l2 with
    | nil =>
      simp only [encodeNatList] at h
      have hpos : 0 < 2 ^ a * (2 * encodeNatList t1 + 1) :=
        Nat.mul_pos (Nat.pow_pos (by norm_num)) (by omega)
      omega
    | cons b t2 =>
      simp only [encodeNatList] at h
      obtain ⟨hab, htl⟩ := two_pow_mul_odd_inj h
      rw [hab, ih htl]

/-- Explicit surjection `decodeNatList : ℕ → List ℕ` (left inverse of `encodeNatList`). -/
def decodeNatList (k : ℕ) : List ℕ := by
  classical
  exact if h : ∃ l : List ℕ, encodeNatList l = k then Classical.choose h else []

theorem decodeNatList_encode (l : List ℕ) : decodeNatList (encodeNatList l) = l := by
  have hex : ∃ l' : List ℕ, encodeNatList l' = encodeNatList l := ⟨l, rfl⟩
  unfold decodeNatList
  rw [dif_pos hex]
  exact encodeNatList_injective (Classical.choose_spec hex)

/-- Separability predicate: existence of a countable dense sequence `d : ℕ → X`. -/
def IsMetricSeparable (X : Type u) [MetricSpace X] : Prop :=
  ∃ d : ℕ → X, ∀ x : X, ∀ ε : ℝ, 0 < ε → ∃ k : ℕ, dist (d k) x < ε

/-- Separability passes to every nonempty metric subspace (`paper3:thm-compact-polish-consistency`
proof via countable-ball selection). -/
theorem metric_subspace_separable {X : Type u} [MetricSpace X]
    (hsep : IsMetricSeparable X) {A : Set X} (hne : A.Nonempty) :
    IsMetricSeparable A := by
  classical
  obtain ⟨d, hd⟩ := hsep
  obtain ⟨a₀, ha₀⟩ := hne
  let pick : ℕ → ℕ → A := fun m r =>
    if h : ∃ a : A, dist (d m) a.val < 1 / ((r : ℝ) + 1) then
      Classical.choose h
    else ⟨a₀, ha₀⟩
  let seq : ℕ → A := fun k =>
    match decodeNatList k with
    | [m, r] => pick m r
    | _ => ⟨a₀, ha₀⟩
  refine ⟨seq, fun a ε hε => ?_⟩
  obtain ⟨r, hr⟩ := exists_nat_gt (2 / ε)
  have hr_pos : (0 : ℝ) < (r : ℝ) + 1 := by positivity
  have h2r : 2 / ((r : ℝ) + 1) < ε := by
    have h1 : 2 / ε < (r : ℝ) + 1 := lt_trans hr (by linarith)
    exact (div_lt_iff₀ hr_pos).mpr ((div_lt_iff₀ hε).mp h1 |>.trans_eq (mul_comm _ _))
  have h1r_pos : (0 : ℝ) < 1 / ((r : ℝ) + 1) := one_div_pos.mpr hr_pos
  obtain ⟨m, hm⟩ := hd a.val (1 / ((r : ℝ) + 1)) h1r_pos
  have hex : ∃ b : A, dist (d m) b.val < 1 / ((r : ℝ) + 1) := ⟨a, hm⟩
  have hpick : dist (d m) (pick m r).val < 1 / ((r : ℝ) + 1) := by
    dsimp only [pick]; rw [dif_pos hex]; exact Classical.choose_spec hex
  refine ⟨encodeNatList [m, r], ?_⟩
  have hseq : seq (encodeNatList [m, r]) = pick m r := by
    dsimp only [seq]; rw [decodeNatList_encode]
  rw [hseq]
  change dist (pick m r).val a.val < ε
  have htri : dist (pick m r).val a.val ≤ dist (pick m r).val (d m) + dist (d m) a.val :=
    dist_triangle _ _ _
  rw [dist_comm (pick m r).val (d m)] at htri
  have hsum_eq : 1 / ((r : ℝ) + 1) + 1 / ((r : ℝ) + 1) = 2 / ((r : ℝ) + 1) := by ring
  linarith

/-- Every capped stage has extended diameter at most `1`. -/
theorem cappedStage_ediam_le_one {α : Type u} [MetricSpace α] :
    Metric.ediam (Set.univ : Set (CappedStage α)) ≤ 1 := by
  refine Metric.ediam_le fun a _ b _ => ?_
  rw [edist_dist, ← ENNReal.ofReal_one]
  exact ENNReal.ofReal_le_ofReal (cappedDist_le_one a b)

/-- Summable weights yield a vanishing capped weighted diameter tail. -/
theorem capped_tail_tendsto_zero {w : Weights} {S : ℕ → Type u} [∀ n, MetricSpace (S n)]
    (hw : Summable fun n : ℕ => (w.value n : ℝ)) :
    Tendsto (fun n => (w.value n : ℝ≥0∞) * Metric.ediam (Set.univ : Set (CappedStage (S n))))
      atTop (𝓝 0) := by
  have hw0 : Tendsto (fun n => (w.value n : ℝ)) atTop (𝓝 0) := hw.tendsto_atTop_zero
  have hw0e : Tendsto (fun n => (w.value n : ℝ≥0∞)) atTop (𝓝 0) := by
    have hconv : (fun n => (w.value n : ℝ≥0∞)) = fun n => ENNReal.ofReal (w.value n : ℝ) := by
      funext n; exact (ENNReal.ofReal_coe_nnreal).symm
    rw [hconv]
    simpa [Function.comp_def] using (ENNReal.continuous_ofReal.tendsto 0).comp hw0
  refine tendsto_of_tendsto_of_tendsto_of_le_of_le tendsto_const_nhds hw0e
    (fun _ => bot_le) (fun n => mul_le_of_le_one_right' cappedStage_ediam_le_one)

/-- Every pair in the capped weighted SUP carrier has finite extended distance. -/
theorem cappedCarrier_edist_ne_top {w : Weights} {S : ℕ → Type u} [∀ n, MetricSpace (S n)]
    (hw : Summable fun n : ℕ => (w.value n : ℝ))
    (x y : Carrier w (fun n => CappedStage (S n))) : edist x y ≠ ∞ := by
  apply ne_of_lt
  refine lt_of_le_of_lt ?_ (ENNReal.ofReal_lt_top (r := ∑' n, (w.value n : ℝ)))
  rw [edist_eq_rho]
  refine iSup_le fun n => ?_
  have h1 : edist (x.coord n) (y.coord n) ≤ 1 := by
    rw [edist_dist, ← ENNReal.ofReal_one]
    exact ENNReal.ofReal_le_ofReal (cappedDist_le_one (x.coord n) (y.coord n))
  refine (mul_le_of_le_one_right' h1).trans ?_
  rw [← ENNReal.ofReal_coe_nnreal]
  exact ENNReal.ofReal_le_ofReal (hw.le_tsum n fun _ _ => (w.positive _).le)

/-- Explicit finite metric on the capped weighted SUP carrier whose uniformity and topology are
definitionally equal to the ambient `EMetricSpace` structure. -/
@[implicit_reducible]
def cappedCarrierMetricSpace {w : Weights} {S : ℕ → Type u} [∀ n, MetricSpace (S n)]
    (hw : Summable fun n : ℕ => (w.value n : ℝ)) :
    MetricSpace (Carrier w (fun n => CappedStage (S n))) :=
  EMetricSpace.toMetricSpace (cappedCarrier_edist_ne_top hw)

/-- Capped weighted SUP carrier `d_bar_w(x, y) = ⨆ n, w_n * min(1, d_n(x_n, y_n))` for summable
weights `w_n > 0`: finite metric, induces exact product topology, complete, and separable. -/
theorem capped_product_metric_polish {w : Weights} {S : ℕ → Type u}
    [∀ n, MetricSpace (S n)] [∀ n, CompleteSpace (S n)] [∀ n, Nonempty (S n)]
    (hw : Summable fun n : ℕ => (w.value n : ℝ))
    (hsep : ∀ n, IsMetricSeparable (S n)) :
    let CapS : ℕ → Type u := fun n => CappedStage (S n)
    let hM : MetricSpace (Carrier w CapS) := cappedCarrierMetricSpace hw
    (∀ x y : Carrier w CapS, edist x y ≠ ∞) ∧
    @CompleteSpace (Carrier w CapS) hM.toUniformSpace ∧
    @IsMetricSeparable (Carrier w CapS) hM ∧
    Nonempty (Carrier w CapS ≃ₜ ((n : ℕ) → S n)) ∧
    ∀ x y : Carrier w CapS,
      @dist (Carrier w CapS) hM.toDist x y =
        ⨆ n : ℕ, (w.value n : ℝ) * min 1 (dist (x.coord n).val (y.coord n).val) := by
  intro CapS hM
  have hfin : ∀ x y : Carrier w CapS, edist x y ≠ ∞ := cappedCarrier_edist_ne_top hw
  have htail : Tendsto
      (fun n => (w.value n : ℝ≥0∞) * Metric.ediam (Set.univ : Set (CapS n))) atTop (𝓝 0) :=
    capped_tail_tendsto_zero hw
  letI : ∀ n, CompleteSpace (CapS n) := fun n => cappedStage_completeSpace
  have hcomp : @CompleteSpace (Carrier w CapS) hM.toUniformSpace := carrier_complete
  have hdist_eq : ∀ x y : Carrier w CapS,
      @dist (Carrier w CapS) hM.toDist x y =
        ⨆ n : ℕ, (w.value n : ℝ) * min 1 (dist (x.coord n).val (y.coord n).val) := by
    intro x y
    change (rho x y).toReal = _
    unfold rho
    rw [ENNReal.toReal_iSup]
    · apply congrArg iSup
      funext n
      rw [ENNReal.toReal_mul, ENNReal.coe_toReal, edist_dist,
        ENNReal.toReal_ofReal dist_nonneg]
      rfl
    · intro n htop
      exact hfin x y (top_unique (htop ▸ coordinate_le_rho x y n))
  have hhomeo : Carrier w CapS ≃ₜ ((n : ℕ) → S n) :=
    (carrierHomeomorphPi htail).trans
      (Homeomorph.piCongrRight fun n => (cappedHomeomorph (S n)).symm)
  -- Construct explicit countable dense sequence via `decodeNatList`.
  choose s hs using hsep
  let base : (n : ℕ) → S n := fun n => Classical.choice inferInstance
  let densePt : ℕ → Carrier w CapS := fun k =>
    let l := decodeNatList k
    ⟨fun n => if h : n < l.length then ⟨s n (l[n])⟩ else ⟨base n⟩⟩
  have hsep_prod : @IsMetricSeparable (Carrier w CapS) hM := by
    refine ⟨densePt, fun x ε hε => ?_⟩
    have hw0 : Tendsto (fun n => (w.value n : ℝ)) atTop (𝓝 0) := hw.tendsto_atTop_zero
    obtain ⟨N, hN⟩ := Filter.eventually_atTop.mp (hw0.eventually (gt_mem_nhds (half_pos hε)))
    have hchoose : ∀ i : Fin N, ∃ m : ℕ,
        (w.value i.val : ℝ) * dist (s i.val m) (x.coord i.val).val < ε / 2 := by
      intro i
      have hwpos : (0 : ℝ) < (w.value i.val : ℝ) := w.positive i.val
      obtain ⟨m, hm⟩ := hs i.val (x.coord i.val).val ((ε / 2) / (w.value i.val : ℝ))
        (div_pos (half_pos hε) hwpos)
      exact ⟨m, by rwa [mul_comm, ← lt_div_iff₀ hwpos]⟩
    choose idx hidx using hchoose
    let l : List ℕ := List.ofFn idx
    refine ⟨encodeNatList l, ?_⟩
    rw [hdist_eq]
    have hle_half : (⨆ n : ℕ, (w.value n : ℝ) *
        min 1 (dist ((densePt (encodeNatList l)).coord n).val (x.coord n).val)) ≤ ε / 2 := by
      refine ciSup_le fun n => ?_
      by_cases hn : n < N
      · have hcoord_eq : ((densePt (encodeNatList l)).coord n).val = s n (idx ⟨n, hn⟩) := by
          dsimp only [densePt]
          rw [decodeNatList_encode]
          simp [l, hn]
        rw [hcoord_eq]
        exact (mul_le_mul_of_nonneg_left (min_le_right 1 _) (w.value n).coe_nonneg).trans
          (hidx ⟨n, hn⟩).le
      · have hge : N ≤ n := Nat.le_of_not_lt hn
        exact (mul_le_of_le_one_right (w.value n).coe_nonneg (min_le_left 1 _)).trans (hN n hge).le
    linarith
  exact ⟨hfin, hcomp, hsep_prod, ⟨hhomeo⟩, hdist_eq⟩

/-- Target `paper3:theorem:thm-compact-polish-consistency`: complete Polish (complete separable
metrizable) consistency of the capped weighted SUP metric and inverse limits, compact
nonemptiness without surjectivity, surjective canonical projections under surjective bonds,
exact identity `b_n = d_n` and `d_bar_w = d_w` for normalized metrics `d_n ≤ 1`, and raw
unnormalized metric agreement under `w_n * ediam(S_n) → 0`. -/
theorem thm_compact_polish_consistency {w : Weights} {S : ℕ → Type u}
    [∀ n, MetricSpace (S n)] [∀ n, CompleteSpace (S n)] [∀ n, Nonempty (S n)]
    (p : (n : ℕ) → S (n + 1) → S n) (hp : ∀ n, Continuous (p n))
    (hw : Summable fun n : ℕ => (w.value n : ℝ))
    (hsep : ∀ n, IsMetricSeparable (S n)) :
    let CapS : ℕ → Type u := fun n => CappedStage (S n)
    let pCap : (n : ℕ) → CapS (n + 1) → CapS n := fun n z => ⟨p n z.val⟩
    let hM : MetricSpace (Carrier w CapS) := cappedCarrierMetricSpace hw
    (@CompleteSpace (Carrier w CapS) hM.toUniformSpace ∧
      @IsMetricSeparable (Carrier w CapS) hM ∧
      Nonempty (Carrier w CapS ≃ₜ ((n : ℕ) → S n)) ∧
      IsClosed (coherentCarrier (w := w) pCap) ∧
      ((coherentCarrier (w := w) pCap).Nonempty →
        @CompleteSpace (coherentCarrier (w := w) pCap) (hM.toUniformSpace.comap Subtype.val) ∧
        @IsMetricSeparable (coherentCarrier (w := w) pCap)
          (@Subtype.metricSpace _ (coherentCarrier (w := w) pCap) hM))) ∧
    ((∀ n, CompactSpace (S n)) →
      Nonempty (QICNLean.ProjectiveHistories p) ∧
      IsCompact (coherentCarrier (w := w) pCap)) ∧
    ((∀ n, Function.Surjective (p n)) →
      ∀ n, Function.Surjective (fun x : QICNLean.ProjectiveHistories p => x.val n)) ∧
    ((∀ (n : ℕ) (a b : S n), dist a b ≤ 1) →
      (∀ (n : ℕ) (a b : S n), cappedDist (⟨a⟩ : CapS n) ⟨b⟩ = dist a b) ∧
      ∀ x y : Carrier w S,
        let xCap : Carrier w CapS := ⟨fun n => ⟨x.coord n⟩⟩
        let yCap : Carrier w CapS := ⟨fun n => ⟨y.coord n⟩⟩
        edist xCap yCap = edist x y ∧
        @dist (Carrier w CapS) hM.toDist xCap yCap = (rho x y).toReal) ∧
    (Tendsto (fun n => (w.value n : ℝ≥0∞) * Metric.ediam (Set.univ : Set (S n))) atTop (𝓝 0) →
      Nonempty (Carrier w S ≃ₜ ((n : ℕ) → S n)) ∧
      ((∀ n, CompactSpace (S n)) → IsCompact (coherentCarrier (w := w) p))) := by
  intro CapS pCap hM
  obtain ⟨_, hcomp, hsep_prod, hhomeo, _⟩ := capped_product_metric_polish hw hsep
  have hpCap_cont : ∀ n, Continuous (pCap n) := fun n =>
    (cappedHomeomorph (S n)).continuous.comp
      ((hp n).comp (cappedHomeomorph (S (n + 1))).symm.continuous)
  have hcl : IsClosed (coherentCarrier (w := w) pCap) := coherentCarrier_isClosed pCap hpCap_cont
  letI : ∀ n, CompleteSpace (CapS n) := fun n => cappedStage_completeSpace
  refine ⟨⟨hcomp, hsep_prod, hhomeo, hcl, fun hne => ?_⟩, ?_, ?_, ?_, ?_⟩
  · exact ⟨coherentCarrier_complete pCap hpCap_cont,
      @metric_subspace_separable (Carrier w CapS) hM hsep_prod _ hne⟩
  · intro hcompS
    letI : ∀ n, CompactSpace (S n) := hcompS
    letI : ∀ n, CompactSpace (CapS n) := fun n => (cappedHomeomorph (S n)).compactSpace
    exact ⟨QICNLean.CompactInverseLimit.inverse_limit_nonempty_without_surjectivity p hp,
      coherentCarrier_isCompact pCap hpCap_cont (capped_tail_tendsto_zero hw)⟩
  · intro hsurj n
    exact QICNLean.CompactInverseLimit.canonical_projection_surjective p hsurj n
  · intro hnorm
    have hb_eq : ∀ (n : ℕ) (a b : S n), cappedDist (⟨a⟩ : CapS n) ⟨b⟩ = dist a b :=
      fun n a b => min_eq_right (hnorm n a b)
    refine ⟨hb_eq, ?_⟩
    intro x y xCap yCap
    have hed : edist xCap yCap = edist x y := by
      rw [edist_eq_rho, edist_eq_rho]
      unfold rho
      congr 1; funext n; congr 1
      rw [edist_dist, edist_dist]
      change ENNReal.ofReal (cappedDist (⟨x.coord n⟩ : CapS n) ⟨y.coord n⟩) =
        ENNReal.ofReal (dist (x.coord n) (y.coord n))
      rw [hb_eq n (x.coord n) (y.coord n)]
    refine ⟨hed, ?_⟩
    change (edist xCap yCap).toReal = (rho x y).toReal
    rw [hed, edist_eq_rho]
  · intro htail
    refine ⟨⟨carrierHomeomorphPi htail⟩, fun hcompS => ?_⟩
    letI : ∀ n, CompactSpace (S n) := hcompS
    exact coherentCarrier_isCompact p hp htail

/-- Noncompact Polish control (`paper3:main.tex:223-225`): `S_n = [n, ∞)` with inclusion bonds
consists of nonempty complete stages yet has EMPTY inverse limit. -/
theorem polish_noncompact_empty_limit_control :
    let S : ℕ → Type := fun n => {r : ℝ // (n : ℝ) ≤ r}
    let p : (n : ℕ) → S (n + 1) → S n := fun n x =>
      ⟨x.val, le_trans (by exact_mod_cast Nat.le_succ n) x.property⟩
    (∀ n, Nonempty (S n)) ∧ IsEmpty (QICNLean.ProjectiveHistories p) := by
  intro S p
  refine ⟨fun n => ⟨⟨(n : ℝ), le_rfl⟩⟩, ⟨fun h => ?_⟩⟩
  have hconst : ∀ n : ℕ, (h.val n).val = (h.val 0).val := by
    intro n
    induction n with
    | zero => rfl
    | succ m ih =>
      have hstep := congrArg Subtype.val (h.property m)
      exact hstep.trans ih
  obtain ⟨N, hN⟩ := exists_nat_gt (h.val 0).val
  have hge : (N : ℝ) ≤ (h.val N).val := (h.val N).property
  rw [hconst N] at hge
  linarith

end CompactPolishConsistency

end
end QICNLean.P0C.RigidityStabilityAndPolish
