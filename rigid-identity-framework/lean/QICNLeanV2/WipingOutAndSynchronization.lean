import QICNLeanV2.MultivariableStopPassivity
import Mathlib.Algebra.BigOperators.Fin
import Mathlib.Algebra.Order.BigOperators.Group.Finset
import Mathlib.Analysis.InnerProductSpace.PiL2
import Mathlib.Analysis.Normed.Operator.Basic
import Mathlib.Analysis.Real.Sqrt
import Mathlib.Analysis.SpecificLimits.Basic
import Mathlib.Tactic.Abel
import Mathlib.Tactic.FieldSimp
import Mathlib.Tactic.FinCases
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.LinearCombination
import Mathlib.Tactic.NormNum
import Mathlib.Tactic.Positivity
import Mathlib.Tactic.Ring
import Mathlib.Topology.Order.Lattice

-- Mathlib requires its own license text. The QICN framework uses the MIT license.
set_option linter.style.header false in
/-!
Copyright (c) 2026 QICN-FRAMEWORK. All rights reserved.

# Wiping-out, non-erasure in a ball, and synchronization

external_support_certified=false, external_holdout_used=false, human_review_signed=false
-/

namespace QICNLeanV2.WipingOutAndSynchronization

open Filter Finset Topology
open QICNLeanV2.LureSmallGain (clamp clamp_monotone stop_projection_nonexpansive stop_play_update)
open QICNLeanV2.StopPassivity (stopStep storage bankEnergy)
open QICNLeanV2.MultivariableStopPassivity
  (coupledStopStep coupledBankPort coupledBankNext ballProj ballStopStep
   Op IsSymmetricOp LowerBound mechEnergy totalEnergy mid mimoStep mimoTraj
   l2 mimo_coupled_incremental_passivity Plane pair)
open scoped RealInnerProductSpace BigOperators

noncomputable section

-- Pointwise increments also apply to memories with an arbitrary index type.
private abbrev delta {G : Type*} [Sub G] (u : ℕ → G) (t : ℕ) := u (t + 1) - u t
/-! ## 1. Block M4-T1: Exact Discrete Wiping-Out (`iff`), Surviving Diameter & Graded Banks -/

section WipingOut

/-- Scalar discrete stop rollout along a driving sequence `x : ℕ → ℝ`. -/
def stopRollout (r m₀ : ℝ) (x : ℕ → ℝ) : ℕ → ℝ
  | 0 => m₀
  | t + 1 => stopStep r (stopRollout r m₀ x t) (x (t + 1) - x t)

/-- Scalar play coordinate `p_t = x_t - m_t` associated with a stop rollout. -/
def playOf (x m : ℕ → ℝ) (t : ℕ) : ℝ := x t - m t

private theorem clamp_abs_le_local {r z : ℝ} (hr : 0 ≤ r) : |clamp (-r) r z| ≤ r := by
  rw [abs_le]
  exact ⟨le_min (by linarith) (le_max_left _ _), min_le_left _ _⟩

private theorem clamp_eq_of_abs_le {r z : ℝ} (h : |z| ≤ r) : clamp (-r) r z = z := by
  rw [clamp, max_eq_right (abs_le.mp h).1, min_eq_right (abs_le.mp h).2]

theorem stopRollout_abs_le {r m₀ : ℝ} (hr : 0 ≤ r) (hm₀ : |m₀| ≤ r) (x : ℕ → ℝ) (t : ℕ) :
    |stopRollout r m₀ x t| ≤ r := by
  cases t with
  | zero => exact hm₀
  | succ k => exact clamp_abs_le_local hr

theorem stopRollout_mono {r m₀ n₀ : ℝ} (hmn : m₀ ≤ n₀) (x : ℕ → ℝ) (t : ℕ) :
    stopRollout r m₀ x t ≤ stopRollout r n₀ x t := by
  induction t with
  | zero => exact hmn
  | succ k ih =>
    exact clamp_monotone le_rfl le_rfl (add_le_add_left ih _)

theorem stopRollout_nonexpansive (r m₀ n₀ : ℝ) (x : ℕ → ℝ) (t : ℕ) :
    |stopRollout r m₀ x t - stopRollout r n₀ x t| ≤ |m₀ - n₀| := by
  induction t with
  | zero => exact le_rfl
  | succ k ih =>
    have h1 := stop_projection_nonexpansive r
      (stopRollout r m₀ x k + (x (k + 1) - x k))
      (stopRollout r n₀ x k + (x (k + 1) - x k))
    have hsub : (stopRollout r m₀ x k + (x (k + 1) - x k)) -
        (stopRollout r n₀ x k + (x (k + 1) - x k)) =
        stopRollout r m₀ x k - stopRollout r n₀ x k := by ring
    rw [hsub] at h1
    exact h1.trans ih

theorem scalar_stop_single_step_wiping_out {r m₀ d : ℝ} (hr : 0 ≤ r) (hm₀ : |m₀| ≤ r) :
    (2 * r ≤ d → stopStep r m₀ d = r) ∧
    (d ≤ -(2 * r) → stopStep r m₀ d = -r) := by
  have hma := abs_le.mp hm₀
  constructor
  · intro hd
    unfold stopStep clamp
    rw [max_eq_right (by linarith), min_eq_left (by linarith)]
  · intro hd
    unfold stopStep clamp
    rw [max_eq_left (by linarith), min_eq_right (by linarith)]

private theorem playOf_step {r m₀ : ℝ} (hr : 0 ≤ r) (x : ℕ → ℝ) (t : ℕ) :
    playOf x (stopRollout r m₀ x) (t + 1) =
      clamp (x (t + 1) - r) (x (t + 1) + r) (playOf x (stopRollout r m₀ x) t) := by
  unfold playOf
  rw [stopRollout, stopStep]
  have h := stop_play_update r (x t) (x (t + 1)) (stopRollout r m₀ x t) hr
  linarith

private theorem playOf_upper_from {r m₀ : ℝ} (hr : 0 ≤ r) (hm₀ : |m₀| ≤ r)
    (x : ℕ → ℝ) {s t : ℕ} (hst : s ≤ t) {M : ℝ}
    (hM : ∀ k, s ≤ k → k ≤ t → x k ≤ M) :
    playOf x (stopRollout r m₀ x) t ≤ max (x s + r) (M - r) := by
  induction t, hst using Nat.le_induction with
  | base =>
    have hs := abs_le.mp (stopRollout_abs_le hr hm₀ x s)
    unfold playOf
    exact le_trans (by linarith) (le_max_left _ _)
  | succ k hsk ih =>
    rw [playOf_step hr]
    have hprev := ih (fun j hj1 hj2 => hM j hj1 (Nat.le_succ_of_le hj2))
    have hxk : x (k + 1) ≤ M := hM (k + 1) (Nat.le_succ_of_le hsk) le_rfl
    unfold clamp
    refine (min_le_right _ _).trans (max_le ?_ hprev)
    exact le_trans (by linarith) (le_max_right _ _)

private theorem playOf_lower_from {r m₀ : ℝ} (hr : 0 ≤ r) (hm₀ : |m₀| ≤ r)
    (x : ℕ → ℝ) {s t : ℕ} (hst : s ≤ t) {μ : ℝ}
    (hμ : ∀ k, s ≤ k → k ≤ t → μ ≤ x k) :
    min (x s - r) (μ + r) ≤ playOf x (stopRollout r m₀ x) t := by
  induction t, hst using Nat.le_induction with
  | base =>
    have hs := abs_le.mp (stopRollout_abs_le hr hm₀ x s)
    unfold playOf
    exact le_trans (min_le_left _ _) (by linarith)
  | succ k hsk ih =>
    rw [playOf_step hr]
    have hprev := ih (fun j hj1 hj2 => hμ j hj1 (Nat.le_succ_of_le hj2))
    have hxk : μ ≤ x (k + 1) := hμ (k + 1) (Nat.le_succ_of_le hsk) le_rfl
    unfold clamp
    refine le_min ?_ (le_trans hprev (le_max_right _ _))
    exact le_trans (min_le_right _ _) (by linarith)

private theorem stopRollout_eq_after {r m₀ n₀ : ℝ} (x : ℕ → ℝ) {k t : ℕ} (hkt : k ≤ t)
    (heq : stopRollout r m₀ x k = stopRollout r n₀ x k) :
    stopRollout r m₀ x t = stopRollout r n₀ x t := by
  induction t, hkt using Nat.le_induction with
  | base => exact heq
  | succ j _ ih =>
    simp only [stopRollout, ih]

private theorem exists_max_index (x : ℕ → ℝ) (T : ℕ) :
    ∃ u ≤ T, ∀ k ≤ T, x k ≤ x u := by
  induction T with
  | zero => exact ⟨0, le_rfl, fun k hk => by rw [Nat.le_zero.mp hk]⟩
  | succ T ih =>
    obtain ⟨u, huT, hmax⟩ := ih
    rcases le_total (x u) (x (T + 1)) with hle | hle
    · refine ⟨T + 1, le_rfl, fun k hk => ?_⟩
      rcases Nat.eq_or_lt_of_le hk with rfl | hlt
      · exact le_rfl
      · exact (hmax k (Nat.lt_succ_iff.mp hlt)).trans hle
    · refine ⟨u, Nat.le_succ_of_le huT, fun k hk => ?_⟩
      rcases Nat.eq_or_lt_of_le hk with rfl | hlt
      · exact hle
      · exact hmax k (Nat.lt_succ_iff.mp hlt)

private theorem exists_min_index (x : ℕ → ℝ) (T : ℕ) :
    ∃ s ≤ T, ∀ k ≤ T, x s ≤ x k := by
  obtain ⟨s, hsT, hmax⟩ := exists_max_index (fun k => -x k) T
  exact ⟨s, hsT, fun k hk => by linarith [hmax k hk]⟩

private theorem stopRollout_nonexpansive_from (r m₀ n₀ : ℝ) (x : ℕ → ℝ) {k t : ℕ} (hkt : k ≤ t) :
    |stopRollout r m₀ x t - stopRollout r n₀ x t| ≤
      |stopRollout r m₀ x k - stopRollout r n₀ x k| := by
  induction t, hkt using Nat.le_induction with
  | base => exact le_rfl
  | succ j _ ih =>
    have h1 := stop_projection_nonexpansive r
      (stopRollout r m₀ x j + (x (j + 1) - x j))
      (stopRollout r n₀ x j + (x (j + 1) - x j))
    have hsub : (stopRollout r m₀ x j + (x (j + 1) - x j)) -
        (stopRollout r n₀ x j + (x (j + 1) - x j)) =
        stopRollout r m₀ x j - stopRollout r n₀ x j := by ring
    rw [hsub] at h1
    exact h1.trans ih

/-- Exact surviving memory diameter bound: if `x` has extrema `μ = x s` and `M = x u` on
`[0, T]`, then any two initial memories `m₀, n₀ ∈ [-r, r]` satisfy
`|m_T - n_T| ≤ max 0 (2 * r - (M - μ))`. -/
theorem scalar_stop_surviving_diameter_bound {r m₀ n₀ μ M : ℝ} (hr : 0 ≤ r)
    (hm₀ : |m₀| ≤ r) (hn₀ : |n₀| ≤ r) (x : ℕ → ℝ) {T s u : ℕ}
    (hs : s ≤ T) (hu : u ≤ T) (hxs : x s = μ) (hxu : x u = M)
    (hbounds : ∀ k ≤ T, μ ≤ x k ∧ x k ≤ M) :
    |stopRollout r m₀ x T - stopRollout r n₀ x T| ≤ max 0 (2 * r - (M - μ)) := by
  rcases le_total s u with hsu | hus
  · have hstep (p₀ : ℝ) (hp₀ : |p₀| ≤ r) :
        M - r ≤ playOf x (stopRollout r p₀ x) u ∧
        playOf x (stopRollout r p₀ x) u ≤ max (μ + r) (M - r) := by
      have hlo : M - r ≤ playOf x (stopRollout r p₀ x) u := by
        have hab := abs_le.mp (stopRollout_abs_le hr hp₀ x u)
        unfold playOf
        linarith
      have hhi := playOf_upper_from hr hp₀ x hsu
        (fun k _ hk2 => (hbounds k (hk2.trans hu)).2)
      rw [hxs] at hhi
      exact ⟨hlo, hhi⟩
    have hm := hstep m₀ hm₀
    have hn := hstep n₀ hn₀
    have hdiff : |stopRollout r m₀ x u - stopRollout r n₀ x u| ≤ max 0 (2 * r - (M - μ)) := by
      have hrel : stopRollout r m₀ x u - stopRollout r n₀ x u =
          playOf x (stopRollout r n₀ x) u - playOf x (stopRollout r m₀ x) u := by
        unfold playOf; ring
      rw [hrel, abs_le]
      rcases le_total (μ + r) (M - r) with hle | hle
      · rw [max_eq_right hle] at hm hn
        rw [max_eq_left (by linarith)]
        constructor <;> linarith
      · rw [max_eq_left hle] at hm hn
        rw [max_eq_right (by linarith)]
        constructor <;> linarith
    exact (stopRollout_nonexpansive_from r m₀ n₀ x hu).trans hdiff
  · have hstep (p₀ : ℝ) (hp₀ : |p₀| ≤ r) :
        min (M - r) (μ + r) ≤ playOf x (stopRollout r p₀ x) s ∧
        playOf x (stopRollout r p₀ x) s ≤ μ + r := by
      have hhi : playOf x (stopRollout r p₀ x) s ≤ μ + r := by
        have hab := abs_le.mp (stopRollout_abs_le hr hp₀ x s)
        unfold playOf
        linarith
      have hlo := playOf_lower_from hr hp₀ x hus
        (fun k _ hk2 => (hbounds k (hk2.trans hs)).1)
      rw [hxu] at hlo
      exact ⟨hlo, hhi⟩
    have hm := hstep m₀ hm₀
    have hn := hstep n₀ hn₀
    have hdiff : |stopRollout r m₀ x s - stopRollout r n₀ x s| ≤ max 0 (2 * r - (M - μ)) := by
      have hrel : stopRollout r m₀ x s - stopRollout r n₀ x s =
          playOf x (stopRollout r n₀ x) s - playOf x (stopRollout r m₀ x) s := by
        unfold playOf; ring
      rw [hrel, abs_le]
      rcases le_total (M - r) (μ + r) with hle | hle
      · rw [min_eq_left hle] at hm hn
        rw [max_eq_right (by linarith)]
        constructor <;> linarith
      · rw [min_eq_right hle] at hm hn
        rw [max_eq_left (by linarith)]
        constructor <;> linarith
    exact (stopRollout_nonexpansive_from r m₀ n₀ x hs).trans hdiff

/-- Discrete Mayergoyz wiping-out sufficiency: if `x` has oscillation `≥ 2 * r` on `[0, T]`,
then EVERY two initial memories `m₀, n₀ ∈ [-r, r]` synchronize identically at time `T`. -/
theorem scalar_stop_oscillation_wiping_out {r m₀ n₀ : ℝ} (hr : 0 ≤ r)
    (hm₀ : |m₀| ≤ r) (hn₀ : |n₀| ≤ r) (x : ℕ → ℝ) {T s u : ℕ}
    (hs : s ≤ T) (hu : u ≤ T) (hosc : 2 * r ≤ x u - x s) :
    stopRollout r m₀ x T = stopRollout r n₀ x T := by
  obtain ⟨sMin, hsMin, hmin⟩ := exists_min_index x T
  obtain ⟨uMax, huMax, hmax⟩ := exists_max_index x T
  have hM : 2 * r ≤ x uMax - x sMin := by
    linarith [hmin s hs, hmax u hu]
  have hb := scalar_stop_surviving_diameter_bound hr hm₀ hn₀ x hsMin huMax rfl rfl
    (fun k hk => ⟨hmin k hk, hmax k hk⟩)
  rw [max_eq_left (by linarith)] at hb
  exact sub_eq_zero.mp (abs_nonpos_iff.mp hb)

private theorem stopRollout_elastic_const_play {r p : ℝ} (x : ℕ → ℝ) {T : ℕ}
    (h : ∀ k ≤ T, |x k - p| ≤ r) (t : ℕ) (ht : t ≤ T) :
    stopRollout r (x 0 - p) x t = x t - p := by
  induction t with
  | zero => rfl
  | succ k ih =>
    have hk := ih (Nat.le_of_succ_le ht)
    simp only [stopRollout, hk, stopStep]
    have hsum : x k - p + (x (k + 1) - x k) = x (k + 1) - p := by ring
    rw [hsum]
    exact clamp_eq_of_abs_le (h (k + 1) ht)

/-- Exact necessary and sufficient characterization of discrete finite-time wiping-out for a
scalar stop on `[0, T]`: complete memory erasure holds iff `osc(x, T) ≥ 2 * r`. -/
theorem scalar_stop_wiping_out_iff {r : ℝ} (hr : 0 ≤ r) (x : ℕ → ℝ) (T : ℕ) :
    (∀ m₀ n₀ : ℝ, |m₀| ≤ r → |n₀| ≤ r → stopRollout r m₀ x T = stopRollout r n₀ x T) ↔
      ∃ s ≤ T, ∃ u ≤ T, 2 * r ≤ x u - x s := by
  constructor
  · intro hwipe
    obtain ⟨sMin, hsMin, hmin⟩ := exists_min_index x T
    obtain ⟨uMax, huMax, hmax⟩ := exists_max_index x T
    refine ⟨sMin, hsMin, uMax, huMax, ?_⟩
    by_contra hlt
    push Not at hlt
    set p₁ := x uMax - r
    set p₂ := x sMin + r
    have h1 : ∀ k ≤ T, |x k - p₁| ≤ r := fun k hk => by
      rw [abs_le]
      constructor <;> linarith [hmin k hk, hmax k hk]
    have h2 : ∀ k ≤ T, |x k - p₂| ≤ r := fun k hk => by
      rw [abs_le]
      constructor <;> linarith [hmin k hk, hmax k hk]
    have heq := hwipe (x 0 - p₁) (x 0 - p₂) (h1 0 (Nat.zero_le _)) (h2 0 (Nat.zero_le _))
    rw [stopRollout_elastic_const_play x h1 T le_rfl,
      stopRollout_elastic_const_play x h2 T le_rfl] at heq
    linarith
  · rintro ⟨s, hs, u, hu, hosc⟩ m₀ n₀ hm₀ hn₀
    exact scalar_stop_oscillation_wiping_out hr hm₀ hn₀ x hs hu hosc

/-- Coupled multivariable bank rollout driven by a displacement sequence `x : ℕ → H`. -/
def coupledRollout {ι H : Type*} [NormedAddCommGroup H] [InnerProductSpace ℝ H]
    (r m₀ : ι → ℝ) (c : ι → H) (x : ℕ → H) : ℕ → ι → ℝ
  | 0 => m₀
  | t + 1 => coupledBankNext r (coupledRollout r m₀ c x t) c (delta x t)

private theorem coupledRollout_coord {ι H : Type*} [NormedAddCommGroup H]
    [InnerProductSpace ℝ H] (r m₀ : ι → ℝ) (c : ι → H) (x : ℕ → H) (i : ι) (t : ℕ) :
    coupledRollout r m₀ c x t i = stopRollout (r i) (m₀ i) (fun k => ⟪c i, x k⟫) t := by
  induction t with
  | zero => rfl
  | succ k ih =>
    simp only [coupledRollout, coupledBankNext, coupledStopStep, delta, inner_sub_right, ih,
      stopRollout]

/-- Exact necessary and sufficient wiping-out characterization for an arbitrary coupled stop
bank `(I, r, c)` in a real Hilbert space `H`. -/
theorem coupledBank_wiping_out_iff {ι H : Type*} [NormedAddCommGroup H]
    [InnerProductSpace ℝ H] (I : Finset ι) (r : ι → ℝ) (c : ι → H)
    (hr : ∀ i ∈ I, 0 ≤ r i) (x : ℕ → H) (T : ℕ) :
    (∀ m₀ n₀ : ι → ℝ, (∀ i ∈ I, |m₀ i| ≤ r i) → (∀ i ∈ I, |n₀ i| ≤ r i) →
      ∀ i ∈ I, coupledRollout r m₀ c x T i = coupledRollout r n₀ c x T i) ↔
      ∀ i ∈ I, ∃ s ≤ T, ∃ u ≤ T, 2 * r i ≤ ⟪c i, x u - x s⟫ := by
  constructor
  · intro hwipe i hi
    have hsc := (scalar_stop_wiping_out_iff (hr i hi) (fun k => ⟪c i, x k⟫) T).mp
    have hall : ∀ a b : ℝ, |a| ≤ r i → |b| ≤ r i →
        stopRollout (r i) a (fun k => ⟪c i, x k⟫) T =
          stopRollout (r i) b (fun k => ⟪c i, x k⟫) T := by
      classical
      intro a b ha hb
      let m₀ : ι → ℝ := fun j => if j = i then a else 0
      let n₀ : ι → ℝ := fun j => if j = i then b else 0
      have hm₀ : ∀ j ∈ I, |m₀ j| ≤ r j := fun j hj => by
        by_cases hji : j = i
        · subst hji; simpa [m₀] using ha
        · simp [m₀, hji, hr j hj]
      have hn₀ : ∀ j ∈ I, |n₀ j| ≤ r j := fun j hj => by
        by_cases hji : j = i
        · subst hji; simpa [n₀] using hb
        · simp [n₀, hji, hr j hj]
      have hres := hwipe m₀ n₀ hm₀ hn₀ i hi
      simpa [coupledRollout_coord, m₀, n₀] using hres
    obtain ⟨s, hs, u, hu, hosc⟩ := hsc hall
    exact ⟨s, hs, u, hu, by rw [inner_sub_right]; exact hosc⟩
  · intro hosc m₀ n₀ hm₀ hn₀ i hi
    obtain ⟨s, hs, u, hu, hle⟩ := hosc i hi
    rw [coupledRollout_coord, coupledRollout_coord]
    refine scalar_stop_oscillation_wiping_out (hr i hi) (hm₀ i hi) (hn₀ i hi)
      (fun k => ⟪c i, x k⟫) hs hu ?_
    rwa [← inner_sub_right]

/-- Graded bank selective erasure vs history retention: under driving `x`, every shallow stop
`i` with oscillation `≥ 2 * r i` erases initial memory completely, while every deep stop `j`
with extrema `μ_j, M_j` satisfying `M_j - μ_j < 2 * r j` retains exact surviving gap
`2 * r j - (M_j - μ_j) > 0`. -/
theorem graded_bank_selective_erasure_and_retention {ι H : Type*} [NormedAddCommGroup H]
    [InnerProductSpace ℝ H] (I : Finset ι) (r : ι → ℝ) (c : ι → H)
    (hr : ∀ i ∈ I, 0 ≤ r i) (x : ℕ → H) (T : ℕ) :
    (∀ i ∈ I, (∃ s ≤ T, ∃ u ≤ T, 2 * r i ≤ ⟪c i, x u - x s⟫) →
      ∀ m₀ n₀ : ι → ℝ, |m₀ i| ≤ r i → |n₀ i| ≤ r i →
        coupledRollout r m₀ c x T i = coupledRollout r n₀ c x T i) ∧
    (∀ j ∈ I, ∀ μ M : ℝ, (∀ k ≤ T, μ ≤ ⟪c j, x k⟫ ∧ ⟪c j, x k⟫ ≤ M) →
      M - μ < 2 * r j →
      ∃ a b : ℝ, |a| ≤ r j ∧ |b| ≤ r j ∧
        stopRollout (r j) b (fun k => ⟪c j, x k⟫) T -
          stopRollout (r j) a (fun k => ⟪c j, x k⟫) T = 2 * r j - (M - μ)) := by
  constructor
  · intro i hi ⟨s, hs, u, hu, hosc⟩ m₀ n₀ hm₀ hn₀
    rw [coupledRollout_coord, coupledRollout_coord]
    exact scalar_stop_oscillation_wiping_out (hr i hi) hm₀ hn₀ _ hs hu
      (by rwa [← inner_sub_right])
  · intro j _ μ M hb hlt
    set p₁ := M - r j
    set p₂ := μ + r j
    have h1 : ∀ k ≤ T, |⟪c j, x k⟫ - p₁| ≤ r j := fun k hk => by
      rw [abs_le]
      constructor <;> linarith [(hb k hk).1, (hb k hk).2]
    have h2 : ∀ k ≤ T, |⟪c j, x k⟫ - p₂| ≤ r j := fun k hk => by
      rw [abs_le]
      constructor <;> linarith [(hb k hk).1, (hb k hk).2]
    refine ⟨⟪c j, x 0⟫ - p₂, ⟪c j, x 0⟫ - p₁, h2 0 (Nat.zero_le _), h1 0 (Nat.zero_le _), ?_⟩
    rw [stopRollout_elastic_const_play (fun k => ⟪c j, x k⟫) h1 T le_rfl,
      stopRollout_elastic_const_play (fun k => ⟪c j, x k⟫) h2 T le_rfl]
    dsimp only [p₁, p₂]
    ring

end WipingOut

/-! ## 2. Block M4-T2: Vector Ball Stop Non-Erasure & Exponential Synchronization -/

section BallStopSynchronization

/-- Discrete isotropic vector ball stop rollout in a real Hilbert space `H`. -/
def ballRollout {H : Type*} [NormedAddCommGroup H] [InnerProductSpace ℝ H]
    (r : ℝ) (m₀ : H) (d : ℕ → H) : ℕ → H
  | 0 => m₀
  | t + 1 => ballStopStep r (ballRollout r m₀ d t) (d t)

theorem ballRollout_norm_le {H : Type*} [NormedAddCommGroup H] [InnerProductSpace ℝ H]
    {r : ℝ} (hr : 0 ≤ r) {m₀ : H} (hm₀ : ‖m₀‖ ≤ r) (d : ℕ → H) (t : ℕ) :
    ‖ballRollout r m₀ d t‖ ≤ r := by
  cases t with
  | zero => exact hm₀
  | succ k =>
    unfold ballRollout ballStopStep ballProj
    split
    · assumption
    · rename_i hlt
      have hpos : 0 < ‖ballRollout r m₀ d k + d k‖ := lt_of_le_of_lt hr (lt_of_not_ge hlt)
      rw [norm_smul, Real.norm_eq_abs, abs_of_nonneg (div_nonneg hr hpos.le),
        div_mul_cancel₀ _ hpos.ne']

/-- Exact sharp radial contraction of `ballProj r` outside the sphere of radius `R ≥ r > 0`:
`‖ballProj r u - ballProj r v‖ ≤ (r / R) * ‖u - v‖` in ANY real Hilbert space `H`. -/
theorem ballProj_radial_strict_contraction {H : Type*} [NormedAddCommGroup H]
    [InnerProductSpace ℝ H] {r R : ℝ} (hr : 0 < r) (hR : r ≤ R) {u v : H}
    (hu : R ≤ ‖u‖) (hv : R ≤ ‖v‖) :
    ‖ballProj r u - ballProj r v‖ ≤ (r / R) * ‖u - v‖ := by
  have hRpos : 0 < R := lt_of_lt_of_le hr hR
  have hupos : 0 < ‖u‖ := lt_of_lt_of_le hRpos hu
  have hvpos : 0 < ‖v‖ := lt_of_lt_of_le hRpos hv
  have hproj_u : ballProj r u = (r / ‖u‖) • u := by
    unfold ballProj
    by_cases h : ‖u‖ ≤ r
    · have heq : ‖u‖ = r := le_antisymm h (hR.trans hu)
      rw [if_pos h, heq, div_self hr.ne', one_smul]
    · rw [if_neg h]
  have hproj_v : ballProj r v = (r / ‖v‖) • v := by
    unfold ballProj
    by_cases h : ‖v‖ ≤ r
    · have heq : ‖v‖ = r := le_antisymm h (hR.trans hv)
      rw [if_pos h, heq, div_self hr.ne', one_smul]
    · rw [if_neg h]
  rw [hproj_u, hproj_v]
  have hsq : ‖(r / ‖u‖) • u - (r / ‖v‖) • v‖ ^ 2 ≤ ((r / R) * ‖u - v‖) ^ 2 := by
    rw [norm_sub_sq_real, norm_smul, norm_smul, Real.norm_eq_abs, Real.norm_eq_abs,
      abs_of_pos (div_pos hr hupos), abs_of_pos (div_pos hr hvpos),
      div_mul_cancel₀ _ hupos.ne', div_mul_cancel₀ _ hvpos.ne',
      real_inner_smul_left, real_inner_smul_right, mul_pow, norm_sub_sq_real]
    have hcs : ⟪u, v⟫ ≤ ‖u‖ * ‖v‖ := real_inner_le_norm u v
    have hprod : R ^ 2 ≤ ‖u‖ * ‖v‖ := by nlinarith
    have hkey : 2 * (‖u‖ * ‖v‖ - ⟪u, v⟫) * R ^ 2 ≤
        ((‖u‖ - ‖v‖) ^ 2 + 2 * (‖u‖ * ‖v‖ - ⟪u, v⟫)) * (‖u‖ * ‖v‖) := by
      nlinarith [sq_nonneg (‖u‖ - ‖v‖), mul_nonneg (sub_nonneg.mpr hcs) (sub_nonneg.mpr hprod)]
    have hscale : (r ^ 2 + r ^ 2 - 2 * (r / ‖u‖ * (r / ‖v‖ * ⟪u, v⟫))) *
        (R ^ 2 * (‖u‖ * ‖v‖)) ≤
        ((r / R) ^ 2 * (‖u‖ ^ 2 - 2 * ⟪u, v⟫ + ‖v‖ ^ 2)) * (R ^ 2 * (‖u‖ * ‖v‖)) := by
      have hl : (r ^ 2 + r ^ 2 - 2 * (r / ‖u‖ * (r / ‖v‖ * ⟪u, v⟫))) *
          (R ^ 2 * (‖u‖ * ‖v‖)) = r ^ 2 * (2 * (‖u‖ * ‖v‖ - ⟪u, v⟫) * R ^ 2) := by
        field_simp [hupos.ne', hvpos.ne']
        ring
      have hrhs : ((r / R) ^ 2 * (‖u‖ ^ 2 - 2 * ⟪u, v⟫ + ‖v‖ ^ 2)) *
          (R ^ 2 * (‖u‖ * ‖v‖)) =
          r ^ 2 * (((‖u‖ - ‖v‖) ^ 2 + 2 * (‖u‖ * ‖v‖ - ⟪u, v⟫)) * (‖u‖ * ‖v‖)) := by
        field_simp [hRpos.ne']
        ring
      rw [hl, hrhs]
      exact mul_le_mul_of_nonneg_left hkey (sq_nonneg r)
    have hpos : 0 < R ^ 2 * (‖u‖ * ‖v‖) := by positivity
    linarith only [le_of_mul_le_mul_right hscale hpos]
  exact le_of_sq_le_sq hsq (mul_nonneg (div_nonneg hr.le hRpos.le) (norm_nonneg _))

/-- Exponential asymptotic synchronization of `ballRollout` under repeated kicks `‖d t‖ ≥ L > 2 r`:
`‖m_T - n_T‖ ≤ (r / (L - r)) ^ T * ‖m₀ - n₀‖`. -/
theorem ballStop_exponential_synchronization {H : Type*} [NormedAddCommGroup H]
    [InnerProductSpace ℝ H] {r L : ℝ} (hr : 0 < r) (hL : 2 * r < L)
    {m₀ n₀ : H} (hm₀ : ‖m₀‖ ≤ r) (hn₀ : ‖n₀‖ ≤ r) (d : ℕ → H) (T : ℕ)
    (hd : ∀ t < T, L ≤ ‖d t‖) :
    ‖ballRollout r m₀ d T - ballRollout r n₀ d T‖ ≤
      (r / (L - r)) ^ T * ‖m₀ - n₀‖ := by
  induction T with
  | zero => simp [ballRollout]
  | succ t ih =>
    have hprev := ih (fun k hk => hd k (Nat.lt_succ_of_lt hk))
    have hmt := ballRollout_norm_le hr.le hm₀ d t
    have hnt := ballRollout_norm_le hr.le hn₀ d t
    have hdt := hd t (Nat.lt_succ_self t)
    have hmu : L - r ≤ ‖ballRollout r m₀ d t + d t‖ := by
      have htri := norm_sub_norm_le (d t) (-ballRollout r m₀ d t)
      rw [sub_neg_eq_add, norm_neg, add_comm] at htri
      linarith
    have hnu : L - r ≤ ‖ballRollout r n₀ d t + d t‖ := by
      have htri := norm_sub_norm_le (d t) (-ballRollout r n₀ d t)
      rw [sub_neg_eq_add, norm_neg, add_comm] at htri
      linarith
    have hstep := ballProj_radial_strict_contraction hr (by linarith : r ≤ L - r) hmu hnu
    have hsub : (ballRollout r m₀ d t + d t) - (ballRollout r n₀ d t + d t) =
        ballRollout r m₀ d t - ballRollout r n₀ d t := by abel
    rw [hsub] at hstep
    calc ‖ballRollout r m₀ d (t + 1) - ballRollout r n₀ d (t + 1)‖
        ≤ (r / (L - r)) * ‖ballRollout r m₀ d t - ballRollout r n₀ d t‖ := hstep
      _ ≤ (r / (L - r)) * ((r / (L - r)) ^ t * ‖m₀ - n₀‖) :=
          mul_le_mul_of_nonneg_left hprev (div_nonneg hr.le (by linarith))
      _ = (r / (L - r)) ^ (t + 1) * ‖m₀ - n₀‖ := by rw [pow_succ']; ring

/-- Concrete single-kick refutation witness (`CE-M4-2`): even an arbitrarily large horizontal
kick `d = pair L 0` (`L > 0`) NEVER erases the vertical memory gap between `pair 0 r` and
`pair 0 (-r)` in `ℝ²`. -/
theorem ce_m4_2_ball_single_kick_non_erasure {r L : ℝ} (hr : 0 < r) (hL : 0 < L) :
    let m₀ := pair 0 r
    let n₀ := pair 0 (-r)
    let d := pair L 0
    ‖m₀‖ = r ∧ ‖n₀‖ = r ∧
    ballStopStep r m₀ d ≠ ballStopStep r n₀ d := by
  intro m₀ n₀ d
  have hsq (a b : ℝ) : ‖pair a b‖ ^ 2 = a ^ 2 + b ^ 2 := by
    rw [EuclideanSpace.norm_sq_eq, Fin.sum_univ_two]
    simp only [pair, PiLp.toLp_apply, Matrix.cons_val_zero, Matrix.cons_val_one,
      Real.norm_eq_abs, sq_abs]
  have hm : ‖m₀‖ = r := by
    have h2 : ‖m₀‖ ^ 2 = r ^ 2 := by rw [hsq]; ring
    exact le_antisymm (le_of_sq_le_sq h2.le hr.le) (le_of_sq_le_sq h2.ge (norm_nonneg _))
  have hn : ‖n₀‖ = r := by
    have h2 : ‖n₀‖ ^ 2 = r ^ 2 := by rw [hsq]; ring
    exact le_antisymm (le_of_sq_le_sq h2.le hr.le) (le_of_sq_le_sq h2.ge (norm_nonneg _))
  refine ⟨hm, hn, ?_⟩
  intro heq
  have h1 := congrArg (fun z : Plane => z 1) heq
  have hmn1 : (m₀ + d) 1 = r := by simp [m₀, d, pair]
  have hnn1 : (n₀ + d) 1 = -r := by simp [n₀, d, pair]
  have hm_out : ¬ ‖m₀ + d‖ ≤ r := by
    intro hle
    have hadd : m₀ + d = pair L r := by
      apply PiLp.ext; intro i; fin_cases i <;> simp [m₀, d, pair]
    have h2 : ‖m₀ + d‖ ^ 2 = L ^ 2 + r ^ 2 := by rw [hadd, hsq]
    nlinarith [sq_pos_of_pos hL, norm_nonneg (m₀ + d)]
  have hn_out : ¬ ‖n₀ + d‖ ≤ r := by
    intro hle
    have hadd : n₀ + d = pair L (-r) := by
      apply PiLp.ext; intro i; fin_cases i <;> simp [n₀, d, pair]
    have h2 : ‖n₀ + d‖ ^ 2 = L ^ 2 + r ^ 2 := by rw [hadd, hsq]; ring
    nlinarith [sq_pos_of_pos hL, norm_nonneg (n₀ + d)]
  simp only [ballStopStep, ballProj, hm_out, hn_out, ↓reduceIte, PiLp.smul_apply, smul_eq_mul,
    hmn1, hnn1] at h1
  have hpos1 : 0 < r / ‖m₀ + d‖ * r := by
    have : 0 < ‖m₀ + d‖ := lt_of_lt_of_le hr (lt_of_not_ge hm_out).le
    positivity
  have hneg1 : r / ‖n₀ + d‖ * (-r) < 0 := by
    have : 0 < ‖n₀ + d‖ := lt_of_lt_of_le hr (lt_of_not_ge hn_out).le
    nlinarith [div_pos hr this]
  linarith

private def OnLine (p v x : Plane) : Prop := ∃ t : ℝ, x = p + t • v

private theorem line_hits_sphere_at_most_two {r : ℝ} (p v : Plane) :
    ∃ z₁ z₂ : Plane, ∀ z : Plane, OnLine p v z → ‖z‖ = r → z = z₁ ∨ z = z₂ := by
  classical
  by_cases hv : v = 0
  · refine ⟨p, p, fun z ⟨t, ht⟩ _ => Or.inl ?_⟩
    rw [ht, hv, smul_zero, add_zero]
  · by_cases hex : ∃ z : Plane, OnLine p v z ∧ ‖z‖ = r
    · obtain ⟨z₁, ⟨t₁, hz₁⟩, hn₁⟩ := hex
      by_cases hex2 : ∃ z : Plane, OnLine p v z ∧ ‖z‖ = r ∧ z ≠ z₁
      · obtain ⟨z₂, ⟨t₂, hz₂⟩, hn₂, hne⟩ := hex2
        refine ⟨z₁, z₂, fun z ⟨t, hz⟩ hnz => ?_⟩
        have hq (s : ℝ) (hs : ‖p + s • v‖ = r) :
            ‖v‖ ^ 2 * s ^ 2 + 2 * ⟪p, v⟫ * s + (‖p‖ ^ 2 - r ^ 2) = 0 := by
          have h := norm_add_sq_real p (s • v)
          rw [hs, norm_smul, Real.norm_eq_abs, real_inner_smul_right, mul_pow, sq_abs] at h
          linarith
        have heq1 := hq t₁ (by rw [← hz₁, hn₁])
        have heq2 := hq t₂ (by rw [← hz₂, hn₂])
        have heq3 := hq t (by rw [← hz, hnz])
        have hv2 : ‖v‖ ^ 2 ≠ 0 := pow_ne_zero 2 (norm_ne_zero_iff.mpr hv)
        have ht12 : t₁ ≠ t₂ := fun h => hne (by rw [hz₂, hz₁, h])
        have hfac : ‖v‖ ^ 2 * ((t - t₁) * (t - t₂)) = 0 := by
          have h12 : ‖v‖ ^ 2 * (t₁ + t₂) + 2 * ⟪p, v⟫ = 0 := by
            have hsub : (t₁ - t₂) * (‖v‖ ^ 2 * (t₁ + t₂) + 2 * ⟪p, v⟫) = 0 := by
              linear_combination heq1 - heq2
            exact (mul_eq_zero.mp hsub).resolve_left (sub_ne_zero.mpr ht12)
          linear_combination heq3 - heq1 - (t - t₁) * h12
        rcases mul_eq_zero.mp ((mul_eq_zero.mp hfac).resolve_left hv2) with h0 | h0
        · exact Or.inl (by rw [hz, hz₁, sub_eq_zero.mp h0])
        · exact Or.inr (by rw [hz, hz₂, sub_eq_zero.mp h0])
      · push Not at hex2
        exact ⟨z₁, z₁, fun z hl hn => Or.inl (hex2 z hl hn)⟩
    · push Not at hex
      exact ⟨0, 0, fun z hl hn => absurd hn (hex z hl)⟩

private theorem ballStopStep_preimage_one_line {r : ℝ} (hr : 0 < r) (d p v : Plane) :
    ∃ L : List (Plane × Plane), L.length ≤ 3 ∧
      ∀ m : Plane, OnLine p v (ballStopStep r m d) →
        ∃ pv ∈ L, OnLine pv.1 pv.2 m := by
  obtain ⟨z₁, z₂, hhits⟩ := line_hits_sphere_at_most_two (r := r) p v
  refine ⟨[(p - d, v), (-d, z₁), (-d, z₂)], by norm_num, fun m hm => ?_⟩
  by_cases hin : ‖m + d‖ ≤ r
  · have hb : ballStopStep r m d = m + d := by simp [ballStopStep, ballProj, hin]
    rw [hb] at hm
    obtain ⟨t, ht⟩ := hm
    refine ⟨(p - d, v), List.mem_cons_self, t, ?_⟩
    have : m = (m + d) - d := by abel
    rw [this, ht]
    change p + t • v - d = p - d + t • v
    abel
  · have hpos : 0 < ‖m + d‖ := lt_of_lt_of_le hr (lt_of_not_ge hin).le
    have hnorm : ‖ballStopStep r m d‖ = r := by
      simp only [ballStopStep, ballProj, hin, ↓reduceIte, norm_smul, Real.norm_eq_abs,
        abs_of_pos (div_pos hr hpos), div_mul_cancel₀ _ hpos.ne']
    have hray : m + d = (‖m + d‖ / r) • ballStopStep r m d := by
      simp only [ballStopStep, ballProj, hin, ↓reduceIte, smul_smul]
      rw [show ‖m + d‖ / r * (r / ‖m + d‖) = 1 by field_simp [hr.ne', hpos.ne'], one_smul]
    rcases hhits (ballStopStep r m d) hm hnorm with h1 | h2
    · refine ⟨(-d, z₁), List.mem_cons_of_mem _ List.mem_cons_self, ‖m + d‖ / r, ?_⟩
      rw [h1] at hray
      have : m = -d + (m + d) := by abel
      exact this.trans (congrArg (-d + ·) hray)
    · refine ⟨(-d, z₂), List.mem_cons_of_mem _ (List.mem_cons_of_mem _ List.mem_cons_self),
        ‖m + d‖ / r, ?_⟩
      rw [h2] at hray
      have : m = -d + (m + d) := by abel
      exact this.trans (congrArg (-d + ·) hray)

private theorem ballRollout_preimage_lines {r : ℝ} (hr : 0 < r) (d : ℕ → Plane)
    (T : ℕ) (z₀ : Plane) :
    ∃ L : List (Plane × Plane),
      ∀ m : Plane, ballRollout r m d T = z₀ → ∃ pv ∈ L, OnLine pv.1 pv.2 m := by
  have hstep : ∀ (k : ℕ) (L₀ : List (Plane × Plane)),
      ∃ L₁ : List (Plane × Plane), ∀ m : Plane,
        (∃ pv ∈ L₀, OnLine pv.1 pv.2 (ballRollout r m d k)) →
        ∃ pv ∈ L₁, OnLine pv.1 pv.2 m := by
    intro k
    induction k with
    | zero => intro L₀; exact ⟨L₀, fun _ h => h⟩
    | succ k ihk =>
      intro L₀
      have pull1 : ∀ (M₀ : List (Plane × Plane)),
          ∃ M₁ : List (Plane × Plane), ∀ u : Plane,
            (∃ pv ∈ M₀, OnLine pv.1 pv.2 (ballStopStep r u (d k))) →
            ∃ pv ∈ M₁, OnLine pv.1 pv.2 u := by
        intro M₀
        induction M₀ with
        | nil => exact ⟨[], fun _ ⟨_, h, _⟩ => by cases h⟩
        | cons a rest ihm =>
          obtain ⟨La, _, ha⟩ := ballStopStep_preimage_one_line hr (d k) a.1 a.2
          obtain ⟨Lr, hr'⟩ := ihm
          refine ⟨La ++ Lr, fun u ⟨pv, hpv, hon⟩ => ?_⟩
          rcases List.mem_cons.mp hpv with rfl | hmem
          · obtain ⟨q, hq, hqon⟩ := ha u hon
            exact ⟨q, List.mem_append_left Lr hq, hqon⟩
          · obtain ⟨q, hq, hqon⟩ := hr' u ⟨pv, hmem, hon⟩
            exact ⟨q, List.mem_append_right La hq, hqon⟩
      obtain ⟨M₁, hM₁⟩ := pull1 L₀
      obtain ⟨L₁, hL₁⟩ := ihk M₁
      exact ⟨L₁, fun m hm => hL₁ m (hM₁ (ballRollout r m d k) hm)⟩
  obtain ⟨L, hL⟩ := hstep T [(z₀, 0)]
  refine ⟨L, fun m hm => hL m ⟨(z₀, 0), List.mem_cons_self, 0, ?_⟩⟩
  simp [hm]

private theorem exists_circle_point_avoiding_lines {r : ℝ} (hr : 0 < r)
    (L : List (Plane × Plane)) :
    ∃ m : Plane, ‖m‖ = r ∧ ∀ pv ∈ L, ¬ OnLine pv.1 pv.2 m := by
  classical
  -- Each line hits the circle in at most 2 points, so L covers a finite set `bad : Finset Plane`.
  have hbad : ∃ bad : Finset Plane,
      ∀ z : Plane, ‖z‖ = r → (∃ pv ∈ L, OnLine pv.1 pv.2 z) → z ∈ bad := by
    induction L with
    | nil => exact ⟨∅, fun _ _ ⟨_, h, _⟩ => by cases h⟩
    | cons a rest ih =>
      obtain ⟨z₁, z₂, hhits⟩ := line_hits_sphere_at_most_two (r := r) a.1 a.2
      obtain ⟨b, hb⟩ := ih
      refine ⟨insert z₁ (insert z₂ b), fun z hnz ⟨pv, hpv, hon⟩ => ?_⟩
      rcases List.mem_cons.mp hpv with rfl | hmem
      · rcases hhits z hon hnz with rfl | rfl
        · exact mem_insert_self _ _
        · exact mem_insert_of_mem (mem_insert_self _ _)
      · exact mem_insert_of_mem (mem_insert_of_mem (hb z hnz ⟨pv, hmem, hon⟩))
  obtain ⟨bad, hbad⟩ := hbad
  -- Rational circle parameterization `γ(k) = r * ((1 - k^2)/(1 + k^2), 2k/(1 + k^2))` is injective.
  let γ : ℕ → Plane := fun k =>
    let t : ℝ := (k : ℝ)
    pair (r * (1 - t ^ 2) / (1 + t ^ 2)) (r * (2 * t) / (1 + t ^ 2))
  have hγ_norm (k : ℕ) : ‖γ k‖ = r := by
    have hsq : ‖γ k‖ ^ 2 = r ^ 2 := by
      rw [EuclideanSpace.norm_sq_eq, Fin.sum_univ_two]
      simp only [γ, pair, PiLp.toLp_apply, Matrix.cons_val_zero, Matrix.cons_val_one,
        Real.norm_eq_abs, sq_abs]
      have hpos : (1 : ℝ) + ((k : ℝ)) ^ 2 ≠ 0 := by positivity
      field_simp [hpos]
      ring
    exact le_antisymm (le_of_sq_le_sq hsq.le hr.le) (le_of_sq_le_sq hsq.ge (norm_nonneg _))
  have hγ_inj : Function.Injective γ := by
    intro a b hab
    have h0 := congrArg (fun z : Plane => z 0) hab
    have h1 := congrArg (fun z : Plane => z 1) hab
    simp only [γ, pair, PiLp.toLp_apply, Matrix.cons_val_zero, Matrix.cons_val_one] at h0 h1
    have ha : (0 : ℝ) < 1 + (a : ℝ) ^ 2 := by positivity
    have hb : (0 : ℝ) < 1 + (b : ℝ) ^ 2 := by positivity
    have hcross0 : r * (1 - (a : ℝ) ^ 2) * (1 + (b : ℝ) ^ 2) =
        r * (1 - (b : ℝ) ^ 2) * (1 + (a : ℝ) ^ 2) := by
      have := (div_eq_div_iff ha.ne' hb.ne').mp h0
      linarith
    have hsq_eq : (a : ℝ) ^ 2 = (b : ℝ) ^ 2 := by
      have h2 : 2 * r * ((b : ℝ) ^ 2 - (a : ℝ) ^ 2) = 0 := by linear_combination hcross0
      have h3 := (mul_eq_zero.mp h2).resolve_left (by positivity)
      linarith
    have hcast : (a : ℝ) = (b : ℝ) :=
      le_antisymm (le_of_sq_le_sq hsq_eq.le (Nat.cast_nonneg b))
        (le_of_sq_le_sq hsq_eq.ge (Nat.cast_nonneg a))
    exact Nat.cast_injective hcast
  have hex : ∃ k : ℕ, γ k ∉ bad := by
    by_contra hall
    push Not at hall
    have hsub : (range (bad.card + 1)).image γ ⊆ bad := by
      intro z hz
      obtain ⟨k, _, rfl⟩ := mem_image.mp hz
      exact hall k
    have hcard := card_le_card hsub
    rw [card_image_of_injective _ hγ_inj, card_range] at hcard
    omega
  obtain ⟨k, hk⟩ := hex
  refine ⟨γ k, hγ_norm k, fun pv hpv hon => hk (hbad (γ k) (hγ_norm k) ⟨pv, hpv, hon⟩)⟩

/-- Refutation of finite-time wiping-out for isotropic vector ball stops in `ℝ²` (`M4-T2`):
for EVERY `r > 0`, EVERY finite horizon `T : ℕ`, and EVERY driving sequence `d : ℕ → Plane`
of arbitrary amplitude, there exist `m₀, n₀ ∈ B_r(0)` with
`ballRollout r m₀ d T ≠ ballRollout r n₀ d T`. -/
theorem ballStop_no_finite_time_wiping_out {r : ℝ} (hr : 0 < r) (d : ℕ → Plane) (T : ℕ) :
    ∃ m₀ n₀ : Plane, ‖m₀‖ ≤ r ∧ ‖n₀‖ ≤ r ∧
      ballRollout r m₀ d T ≠ ballRollout r n₀ d T := by
  let z₀ := ballRollout r 0 d T
  obtain ⟨L, hL⟩ := ballRollout_preimage_lines hr d T z₀
  obtain ⟨m₀, hm₀, havoid⟩ := exists_circle_point_avoiding_lines hr L
  refine ⟨m₀, 0, hm₀.le, by simp [hr.le], fun heq => ?_⟩
  obtain ⟨pv, hpv, hon⟩ := hL m₀ heq
  exact havoid pv hpv hon

end BallStopSynchronization

/-! ## 3. Block M4-T3: Closed-Loop MIMO Incremental Forgetting & Asymptotic Synchronization -/

section ClosedLoopSynchronization

private theorem sq_decay_real {z : ℕ → ℝ} {C : ℝ} (h : ∀ T, ∑ t ∈ range T, z t ^ 2 ≤ C) :
    Tendsto z atTop (𝓝 0) := by
  have hs := summable_of_sum_range_le (f := fun t => z t ^ 2) (fun _ => sq_nonneg _) h
  apply (tendsto_zero_iff_abs_tendsto_zero z).mpr
  simpa [Function.comp_def, Real.sqrt_sq_eq_abs] using hs.tendsto_atTop_zero.sqrt

private theorem sq_decay_vec {H : Type*} [NormedAddCommGroup H] {z : ℕ → H} {C : ℝ}
    (h : ∀ T, ∑ t ∈ range T, ‖z t‖ ^ 2 ≤ C) :
    Tendsto z atTop (𝓝 0) := by
  have hn : Tendsto (fun t => ‖z t‖) atTop (𝓝 0) := sq_decay_real h
  exact tendsto_zero_iff_norm_tendsto_zero.mpr hn

/-- One-step incremental energy dissipation for two MIMO closed-loop trajectories driven by the
same forcing `f : ℕ → H`. -/
theorem mimo_incremental_energy_dissipation {ι H : Type*} [NormedAddCommGroup H]
    [InnerProductSpace ℝ H] {I : Finset ι} {M K D : Op H} {α r : ι → ℝ} {c : ι → H}
    {γD : ℝ} (hM : IsSymmetricOp M) (hK : IsSymmetricOp K) (hD : LowerBound D γD)
    (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i ∈ I, 0 ≤ r i)
    {x v y w f : ℕ → H} {m n : ℕ → ι → ℝ}
    (hx : mimoTraj I M K D α r c x v m f) (hy : mimoTraj I M K D α r c y w n f) (t : ℕ) :
    totalEnergy I α M K (x (t + 1) - y (t + 1)) (v (t + 1) - w (t + 1)) (m (t + 1) - n (t + 1)) -
      totalEnergy I α M K (x t - y t) (v t - w t) (m t - n t) +
      γD * ‖delta (fun k => x k - y k) t‖ ^ 2 +
      bankEnergy I α (delta (fun k => m k - n k) t) ≤ 0 := by
  have hinc := mimo_coupled_incremental_passivity hM hK ha hr (hx t) (hy t)
  simp only [sub_self, inner_zero_left] at hinc
  have hDt := hD (delta (fun k => x k - y k) t)
  have hdx : (x (t + 1) - x t) - (y (t + 1) - y t) = delta (fun k => x k - y k) t := by
    exact sub_sub_sub_comm _ _ _ _
  rw [hdx] at hinc
  unfold delta at hinc hDt ⊢
  linarith

/-- Two-step relative anti-Nyquist identity with stiffness `K`: expresses `4 • M (v₁ - w₁)` in
terms of relative displacement increments and port increments (zero forcing cancellation). -/
theorem mimo_two_step_relative_anti_nyquist {ι H : Type*} [NormedAddCommGroup H]
    [InnerProductSpace ℝ H] {I : Finset ι} {M K D : Op H} {α r : ι → ℝ} {c : ι → H}
    {x v y w f : ℕ → H} {m n : ℕ → ι → ℝ}
    (hx : mimoTraj I M K D α r c x v m f) (hy : mimoTraj I M K D α r c y w n f) (t : ℕ) :
    let dx := delta (fun k => x k - y k)
    let dv := fun k => v k - w k
    let dq := fun k => coupledBankPort I α c (m k) - coupledBankPort I α c (n k)
    (4 : ℝ) • M (dv (t + 1)) =
      ((2 : ℝ) • M (dx t) - D (dx t)) + ((2 : ℝ) • M (dx (t + 1)) + D (dx (t + 1))) +
      (1 / 2 : ℝ) • K (dx t + dx (t + 1)) + (dq (t + 2) - dq (t + 1)) := by
  intro dx dv dq
  have h1 := (hx t).1
  have h2 := (hy t).1
  have h3 := (hx (t + 1)).1
  have h4 := (hy (t + 1)).1
  have hv1 := (hx t).2.1
  have hv2 := (hy t).2.1
  have hv3 := (hx (t + 1)).2.1
  have hv4 := (hy (t + 1)).2.1
  have hd0 : (2 : ℝ) • M (dx t) = M (dv (t + 1)) + M (dv t) := by
    have hmid : dx t = (1 / 2 : ℝ) • (dv t + dv (t + 1)) := by
      simp only [dx, dv, delta, mid] at h1 h2 ⊢
      have : (x (t + 1) - y (t + 1)) - (x t - y t) = (x (t + 1) - x t) - (y (t + 1) - y t) := by
        abel
      rw [this, h1, h2]
      simp only [smul_add, smul_sub]
      abel
    rw [hmid, map_smul, smul_smul]
    norm_num [map_add, add_comm]
  have hd1 : (2 : ℝ) • M (dx (t + 1)) = M (dv (t + 2)) + M (dv (t + 1)) := by
    have hmid : dx (t + 1) = (1 / 2 : ℝ) • (dv (t + 1) + dv (t + 2)) := by
      simp only [dx, dv, delta, mid] at h3 h4 ⊢
      have : (x (t + 2) - y (t + 2)) - (x (t + 1) - y (t + 1)) =
          (x (t + 2) - x (t + 1)) - (y (t + 2) - y (t + 1)) := by abel
      rw [this, h3, h4]
      simp only [smul_add, smul_sub]
      abel
    rw [hmid, map_smul, smul_smul]
    norm_num [map_add, add_comm]
  have hmom0 : M (dv (t + 1)) - M (dv t) =
      -K (mid (x t - y t) (x (t + 1) - y (t + 1))) - D (dx t) - dq (t + 1) := by
    have : M (dv (t + 1)) - M (dv t) = M (v (t + 1) - v t) - M (w (t + 1) - w t) := by
      simp only [dv, map_sub]; abel
    rw [this, hv1, hv2]
    have hm : mid (x t) (x (t + 1)) - mid (y t) (y (t + 1)) =
        mid (x t - y t) (x (t + 1) - y (t + 1)) := by
      simp only [mid, smul_add, smul_sub]; abel
    have hdx0 : (x (t + 1) - x t) - (y (t + 1) - y t) = dx t := by
      simp only [dx, delta]; abel
    rw [← hm, ← hdx0]
    simp only [dq, map_sub]
    abel
  have hmom1 : M (dv (t + 2)) - M (dv (t + 1)) =
      -K (mid (x (t + 1) - y (t + 1)) (x (t + 2) - y (t + 2))) - D (dx (t + 1)) - dq (t + 2) := by
    have : M (dv (t + 2)) - M (dv (t + 1)) =
        M (v (t + 2) - v (t + 1)) - M (w (t + 2) - w (t + 1)) := by
      simp only [dv, map_sub]; abel
    rw [this, hv3, hv4]
    have hm : mid (x (t + 1)) (x (t + 2)) - mid (y (t + 1)) (y (t + 2)) =
        mid (x (t + 1) - y (t + 1)) (x (t + 2) - y (t + 2)) := by
      simp only [mid, smul_add, smul_sub]; abel
    have hdx1 : (x (t + 2) - x (t + 1)) - (y (t + 2) - y (t + 1)) = dx (t + 1) := by
      simp only [dx, delta]; abel
    rw [← hm, ← hdx1]
    simp only [dq, map_sub]
    abel
  have hkdiff : mid (x (t + 1) - y (t + 1)) (x (t + 2) - y (t + 2)) -
      mid (x t - y t) (x (t + 1) - y (t + 1)) = (1 / 2 : ℝ) • (dx t + dx (t + 1)) := by
    simp only [mid, dx, delta, smul_add, smul_sub]
    abel
  have h4m : (4 : ℝ) • M (dv (t + 1)) =
      (M (dv (t + 1)) + M (dv t)) + (M (dv (t + 2)) + M (dv (t + 1))) +
      (M (dv (t + 1)) - M (dv t)) - (M (dv (t + 2)) - M (dv (t + 1))) := by
    rw [show (4 : ℝ) = 2 + 2 by norm_num, add_smul, two_smul]
    abel
  rw [h4m, ← hd0, ← hd1, hmom0, hmom1]
  have hkd : K (mid (x (t + 1) - y (t + 1)) (x (t + 2) - y (t + 2))) -
      K (mid (x t - y t) (x (t + 1) - y (t + 1))) = (1 / 2 : ℝ) • K (dx t + dx (t + 1)) := by
    rw [← map_sub, hkdiff, map_smul]
  rw [← hkd]
  abel

private theorem lowerBound_tendsto_zero {H : Type*} [NormedAddCommGroup H]
    [InnerProductSpace ℝ H] {A : Op H} {μ : ℝ} (hμ : 0 < μ) (hA : LowerBound A μ)
    {z : ℕ → H} (hz : Tendsto (fun t => A (z t)) atTop (𝓝 0)) :
    Tendsto z atTop (𝓝 0) := by
  have hle (t : ℕ) : ‖z t‖ ≤ ‖A (z t)‖ / μ := by
    rw [le_div_iff₀ hμ]
    have h1 := (hA (z t)).trans (real_inner_le_norm (z t) (A (z t)))
    rcases eq_or_lt_of_le (norm_nonneg (z t)) with h0 | hpos
    · rw [← h0, zero_mul]; exact norm_nonneg _
    · exact le_of_mul_le_mul_right (by nlinarith) hpos
  exact squeeze_zero_norm hle (by simpa using hz.norm.div_const μ)

/-- Hilbert-space MIMO closed-loop incremental forgetting (`M4-T3` core): under `M ⪰ μM I`,
`K ⪰ 0`, `D ⪰ γD I` (`μM, γD > 0`), any two trajectories driven by the same forcing `f` satisfy
`Δ(x - y) → 0`, `v - w → 0`, `Δ(m_i - n_i) → 0` for every active stop, and
`K mid(x - y) + (q_m - q_n) → 0`. -/
theorem mimo_incremental_forgetting {ι H : Type*} [NormedAddCommGroup H]
    [InnerProductSpace ℝ H] {I : Finset ι} {M K D : Op H} {α r : ι → ℝ} {c : ι → H}
    {μM γD : ℝ} (hM : IsSymmetricOp M) (hK : IsSymmetricOp K)
    (hMlb : LowerBound M μM) (hKlb : LowerBound K 0) (hDlb : LowerBound D γD)
    (hμM : 0 < μM) (hγD : 0 < γD)
    (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i ∈ I, 0 ≤ r i)
    {x v y w f : ℕ → H} {m n : ℕ → ι → ℝ}
    (hx : mimoTraj I M K D α r c x v m f) (hy : mimoTraj I M K D α r c y w n f) :
    Tendsto (delta (fun k => x k - y k)) atTop (𝓝 0) ∧
    Tendsto (fun k => v k - w k) atTop (𝓝 0) ∧
    (∀ i ∈ I, 0 < α i → Tendsto (delta (fun k => m k i - n k i)) atTop (𝓝 0)) ∧
    Tendsto (fun t => K (mid (x t - y t) (x (t + 1) - y (t + 1))) +
      (coupledBankPort I α c (m (t + 1)) - coupledBankPort I α c (n (t + 1)))) atTop (𝓝 0) := by
  let E t := totalEnergy I α M K (x t - y t) (v t - w t) (m t - n t)
  have hEnn (t : ℕ) : 0 ≤ E t := by
    unfold E totalEnergy mechEnergy bankEnergy storage
    have h1 : 0 ≤ ⟪v t - w t, M (v t - w t)⟫ :=
      (mul_nonneg hμM.le (sq_nonneg _)).trans (hMlb (v t - w t))
    have h2 : 0 ≤ ⟪x t - y t, K (x t - y t)⟫ := by
      have := hKlb (x t - y t); linarith
    have h3 : 0 ≤ ∑ i ∈ I, α i * ((m t - n t) i ^ 2 / 2) :=
      sum_nonneg fun i hi => mul_nonneg (ha i hi) (by positivity)
    linarith
  have hsum (T : ℕ) : γD * (∑ t ∈ range T, ‖delta (fun k => x k - y k) t‖ ^ 2) +
      ∑ t ∈ range T, bankEnergy I α (delta (fun k => m k - n k) t) ≤ E 0 := by
    have hs := sum_le_sum (s := range T) fun t _ =>
      mimo_incremental_energy_dissipation hM hK hDlb ha hr hx hy t
    rw [sum_add_distrib, sum_add_distrib, sum_range_sub E, ← mul_sum, sum_const_zero] at hs
    have hET := hEnn T
    dsimp only [E] at hET ⊢
    linarith
  have hdx : Tendsto (delta (fun k => x k - y k)) atTop (𝓝 0) := by
    apply sq_decay_vec (C := E 0 / γD)
    intro T
    rw [le_div_iff₀ hγD, mul_comm]
    have hbn : 0 ≤ ∑ t ∈ range T, bankEnergy I α (delta (fun k => m k - n k) t) :=
      sum_nonneg fun t _ =>
        sum_nonneg fun i hi => mul_nonneg (ha i hi) (by unfold storage; positivity)
    linarith [hsum T]
  have hdm : ∀ i ∈ I, 0 < α i → Tendsto (delta (fun k => m k i - n k i)) atTop (𝓝 0) := by
    intro i hi hai
    apply sq_decay_real (C := 2 * E 0 / α i)
    intro T
    rw [le_div_iff₀ hai]
    have hle : (∑ t ∈ range T, (delta (fun k => m k i - n k i) t) ^ 2) * (α i / 2) ≤
        ∑ t ∈ range T, bankEnergy I α (delta (fun k => m k - n k) t) := by
      rw [sum_mul]
      apply sum_le_sum
      intro t _
      have hterm := single_le_sum (f := fun j => α j * storage (delta (fun k => m k - n k) t j))
        (fun j hj => mul_nonneg (ha j hj) (by unfold storage; positivity)) hi
      unfold bankEnergy storage delta at hterm ⊢
      simp only [Pi.sub_apply] at hterm ⊢
      linarith
    have hdxnn : 0 ≤ γD * (∑ t ∈ range T, ‖delta (fun k => x k - y k) t‖ ^ 2) :=
      mul_nonneg hγD.le (sum_nonneg fun _ _ => sq_nonneg _)
    linarith [hsum T]
  have hdq : Tendsto (fun t => (coupledBankPort I α c (m (t + 2)) -
      coupledBankPort I α c (n (t + 2))) - (coupledBankPort I α c (m (t + 1)) -
      coupledBankPort I α c (n (t + 1)))) atTop (𝓝 0) := by
    have hrew (t : ℕ) : (coupledBankPort I α c (m (t + 2)) - coupledBankPort I α c (n (t + 2))) -
        (coupledBankPort I α c (m (t + 1)) - coupledBankPort I α c (n (t + 1))) =
        ∑ i ∈ I, (α i * delta (fun k => m k i - n k i) (t + 1)) • c i := by
      unfold coupledBankPort delta
      rw [← sum_sub_distrib, ← sum_sub_distrib, ← sum_sub_distrib]
      apply sum_congr rfl
      intro i _
      rw [← sub_smul, ← sub_smul, ← sub_smul]
      congr 1
      ring
    simp_rw [hrew]
    have hlim : Tendsto (fun t => ∑ i ∈ I,
        (α i * delta (fun k => m k i - n k i) (t + 1)) • c i) atTop (𝓝 (∑ _ ∈ I, (0 : H))) := by
      refine tendsto_finsetSum I fun i hi => ?_
      rcases eq_or_lt_of_le (ha i hi) with h0 | hpos
      · simp [← h0]
      · have h1 := (tendsto_add_atTop_iff_nat 1).mpr (hdm i hi hpos)
        simpa using (h1.const_mul (α i)).smul_const (c i)
    simpa using hlim
  have hv_shift : Tendsto (fun t => (4 : ℝ) • M (v (t + 1) - w (t + 1))) atTop (𝓝 0) := by
    have hdx1 := (tendsto_add_atTop_iff_nat 1).mpr hdx
    have hM0 : Tendsto (fun t => (2 : ℝ) • M (delta (fun k => x k - y k) t)) atTop (𝓝 0) := by
      simpa using (M.continuous.tendsto 0 |>.comp hdx).const_smul (2 : ℝ)
    have hM1 : Tendsto (fun t => (2 : ℝ) • M (delta (fun k => x k - y k) (t + 1))) atTop (𝓝 0) := by
      simpa using (M.continuous.tendsto 0 |>.comp hdx1).const_smul (2 : ℝ)
    have hD0 : Tendsto (fun t => D (delta (fun k => x k - y k) t)) atTop (𝓝 0) := by
      simpa [Function.comp_def] using (D.continuous.tendsto 0 |>.comp hdx)
    have hD1 : Tendsto (fun t => D (delta (fun k => x k - y k) (t + 1))) atTop (𝓝 0) := by
      simpa [Function.comp_def] using (D.continuous.tendsto 0 |>.comp hdx1)
    have hK01 : Tendsto (fun t => (1 / 2 : ℝ) •
        K (delta (fun k => x k - y k) t + delta (fun k => x k - y k) (t + 1))) atTop (𝓝 0) := by
      have ha01 : Tendsto (fun t => delta (fun k => x k - y k) t +
          delta (fun k => x k - y k) (t + 1)) atTop (𝓝 0) := by
        simpa using hdx.add hdx1
      simpa using (K.continuous.tendsto 0 |>.comp ha01).const_smul (1 / 2 : ℝ)
    have hrhs := (((hM0.sub hD0).add (hM1.add hD1)).add hK01).add hdq
    simp only [sub_zero, add_zero] at hrhs
    exact hrhs.congr (fun t => (mimo_two_step_relative_anti_nyquist hx hy t).symm)
  have hMv : Tendsto (fun t => M (v t - w t)) atTop (𝓝 0) := by
    rw [← tendsto_add_atTop_iff_nat 1]
    have hdiv := hv_shift.const_smul (1 / 4 : ℝ)
    simpa [smul_smul] using hdiv
  have hv : Tendsto (fun t => v t - w t) atTop (𝓝 0) := lowerBound_tendsto_zero hμM hMlb hMv
  have hbal : Tendsto (fun t => K (mid (x t - y t) (x (t + 1) - y (t + 1))) +
      (coupledBankPort I α c (m (t + 1)) - coupledBankPort I α c (n (t + 1)))) atTop (𝓝 0) := by
    have hMv1 := (tendsto_add_atTop_iff_nat 1).mpr hMv
    have hD0 : Tendsto (fun t => D (delta (fun k => x k - y k) t)) atTop (𝓝 0) := by
      simpa [Function.comp_def] using (D.continuous.tendsto 0 |>.comp hdx)
    have hlim := ((hMv.sub hMv1).sub hD0)
    simp only [sub_zero] at hlim
    refine hlim.congr fun t => ?_
    have hv1 := (hx t).2.1
    have hv2 := (hy t).2.1
    have hm : mid (x t) (x (t + 1)) - mid (y t) (y (t + 1)) =
        mid (x t - y t) (x (t + 1) - y (t + 1)) := by
      simp only [mid, smul_add, smul_sub]; abel
    have hdx0 : (x (t + 1) - x t) - (y (t + 1) - y t) = delta (fun k => x k - y k) t := by
      simp only [delta]; abel
    have hsub : M (v t - w t) - M (v (t + 1) - w (t + 1)) =
        -(M (v (t + 1) - v t) - M (w (t + 1) - w t)) := by
      simp only [map_sub]; abel
    rw [hsub, hv1, hv2, ← hm, ← hdx0]
    simp only [map_sub]
    abel
  exact ⟨hdx, hv, hdm, hbal⟩

/-- Pure-integrator MIMO corollary (`K = 0`): lifts `pure_incremental_forgetting` from 1D to
arbitrary Hilbert spaces `H`. -/
theorem mimo_incremental_forgetting_integrator {ι H : Type*} [NormedAddCommGroup H]
    [InnerProductSpace ℝ H] {I : Finset ι} {M D : Op H} {α r : ι → ℝ} {c : ι → H}
    {μM γD : ℝ} (hM : IsSymmetricOp M) (hMlb : LowerBound M μM) (hDlb : LowerBound D γD)
    (hμM : 0 < μM) (hγD : 0 < γD)
    (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i ∈ I, 0 ≤ r i)
    {x v y w f : ℕ → H} {m n : ℕ → ι → ℝ}
    (hx : mimoTraj I M 0 D α r c x v m f) (hy : mimoTraj I M 0 D α r c y w n f) :
    Tendsto (delta (fun k => x k - y k)) atTop (𝓝 0) ∧
    Tendsto (fun k => v k - w k) atTop (𝓝 0) ∧
    Tendsto (fun t => coupledBankPort I α c (m (t + 1)) -
      coupledBankPort I α c (n (t + 1))) atTop (𝓝 0) := by
  have h := mimo_incremental_forgetting hM (fun _ _ => by simp) hMlb (fun _ => by simp) hDlb
    hμM hγD ha hr hx hy
  exact ⟨h.1, h.2.1, by simpa using h.2.2.2⟩

/-- Complete closed-loop asymptotic synchronization (`M4-T3`): under `M ⪰ μM I`, `K ⪰ κ I`,
`D ⪰ γD I` (`μM, κ, γD > 0`), `α_i > 0`, and bounded-recurrence saturation of every stop, BOTH
macro-states `(x, v)` AND all internal memories `m_i` synchronize completely to `(y, w, n)`. -/
theorem closed_loop_asymptotic_synchronization {ι H : Type*} [NormedAddCommGroup H]
    [InnerProductSpace ℝ H] {I : Finset ι} {M K D : Op H} {α r : ι → ℝ} {c : ι → H}
    {μM κ γD : ℝ} (hM : IsSymmetricOp M) (hK : IsSymmetricOp K)
    (hMlb : LowerBound M μM) (hKlb : LowerBound K κ) (hDlb : LowerBound D γD)
    (hμM : 0 < μM) (hκ : 0 < κ) (hγD : 0 < γD)
    (ha : ∀ i ∈ I, 0 < α i) (hr : ∀ i ∈ I, 0 ≤ r i)
    {x v y w f : ℕ → H} {m n : ℕ → ι → ℝ}
    (hx : mimoTraj I M K D α r c x v m f) (hy : mimoTraj I M K D α r c y w n f)
    (L : ℕ) (hrec : ∀ i ∈ I, ∀ t₀ : ℕ, ∃ s : ℕ, t₀ ≤ s ∧ s ≤ t₀ + L ∧ m s i = n s i) :
    Tendsto (fun k => x k - y k) atTop (𝓝 0) ∧
    Tendsto (fun k => v k - w k) atTop (𝓝 0) ∧
    ∀ i ∈ I, Tendsto (fun k => m k i - n k i) atTop (𝓝 0) := by
  have hK0 : LowerBound K 0 := fun u =>
    (by nlinarith [sq_nonneg ‖u‖] : 0 * ‖u‖ ^ 2 ≤ κ * ‖u‖ ^ 2).trans (hKlb u)
  have hfg := mimo_incremental_forgetting hM hK hMlb hK0 hDlb hμM hγD
    (fun i hi => (ha i hi).le) hr hx hy
  have hmem : ∀ i ∈ I, Tendsto (fun k => m k i - n k i) atTop (𝓝 0) := by
    intro i hi
    have hd := hfg.2.2.1 i hi (ha i hi)
    rw [Metric.tendsto_atTop] at hd ⊢
    intro ε hε
    obtain ⟨N₀, hN₀⟩ := hd (ε / ((L : ℝ) + 1)) (by positivity)
    refine ⟨N₀ + L, fun t ht => ?_⟩
    obtain ⟨s, hs1, hs2, heq⟩ := hrec i hi (t - L)
    have hst : s ≤ t := by omega
    have hgap : |m t i - n t i| ≤ ((t - s : ℕ) : ℝ) * (ε / ((L : ℝ) + 1)) := by
      have hind : ∀ u : ℕ, s ≤ u →
          |m u i - n u i| ≤ ((u - s : ℕ) : ℝ) * (ε / ((L : ℝ) + 1)) := by
        intro u hsu
        induction u, hsu using Nat.le_induction with
        | base =>
          simp [heq]
        | succ j hsj ih =>
          have hjN : N₀ ≤ j := by omega
          have hdj : |delta (fun k => m k i - n k i) j| < ε / ((L : ℝ) + 1) := by
            simpa [Real.dist_eq] using hN₀ j hjN
          have hstep : m (j + 1) i - n (j + 1) i =
              (m j i - n j i) + delta (fun k => m k i - n k i) j := by
            unfold delta; ring
          have htri := abs_add_le (m j i - n j i) (delta (fun k => m k i - n k i) j)
          rw [← hstep] at htri
          have hcast : ((j + 1 - s : ℕ) : ℝ) = ((j - s : ℕ) : ℝ) + 1 := by
            have : j + 1 - s = (j - s) + 1 := by omega
            rw [this, Nat.cast_add, Nat.cast_one]
          rw [hcast, add_mul, one_mul]
          linarith
      exact hind t hst
    rw [Real.dist_eq, sub_zero]
    have hc1 : ((t - s : ℕ) : ℝ) ≤ (L : ℝ) := by
      exact_mod_cast (by omega : t - s ≤ L)
    have hpos : (0 : ℝ) < (L : ℝ) + 1 := by positivity
    have hc2 : (L : ℝ) * (ε / ((L : ℝ) + 1)) < ε := by
      rw [mul_div_assoc', div_lt_iff₀ hpos]
      nlinarith
    have hstep_le : ((t - s : ℕ) : ℝ) * (ε / ((L : ℝ) + 1)) ≤
        (L : ℝ) * (ε / ((L : ℝ) + 1)) :=
      mul_le_mul_of_nonneg_right hc1 (by positivity)
    exact lt_of_le_of_lt (hgap.trans hstep_le) hc2
  have hq : Tendsto (fun t => coupledBankPort I α c (m (t + 1)) -
      coupledBankPort I α c (n (t + 1))) atTop (𝓝 0) := by
    have hrew (t : ℕ) : coupledBankPort I α c (m (t + 1)) - coupledBankPort I α c (n (t + 1)) =
        ∑ i ∈ I, (α i * (m (t + 1) i - n (t + 1) i)) • c i := by
      unfold coupledBankPort
      rw [← sum_sub_distrib]
      apply sum_congr rfl
      intro i _
      rw [← sub_smul, ← mul_sub]
    simp_rw [hrew]
    have hlim : Tendsto (fun t => ∑ i ∈ I,
        (α i * (m (t + 1) i - n (t + 1) i)) • c i) atTop (𝓝 (∑ _ ∈ I, (0 : H))) := by
      refine tendsto_finsetSum I fun i hi => ?_
      have h1 := (tendsto_add_atTop_iff_nat 1).mpr (hmem i hi)
      simpa using (h1.const_mul (α i)).smul_const (c i)
    simpa using hlim
  have hKmid : Tendsto (fun t => K (mid (x t - y t) (x (t + 1) - y (t + 1)))) atTop (𝓝 0) := by
    have h1 := hfg.2.2.2.sub hq
    simpa using h1
  have hmid : Tendsto (fun t => mid (x t - y t) (x (t + 1) - y (t + 1))) atTop (𝓝 0) :=
    lowerBound_tendsto_zero hκ hKlb hKmid
  have hx_lim : Tendsto (fun t => x t - y t) atTop (𝓝 0) := by
    have h1 := hmid.sub (hfg.1.const_smul (1 / 2 : ℝ))
    simp only [smul_zero, sub_zero] at h1
    refine h1.congr fun t => ?_
    simp only [mid, delta, ← smul_sub]
    rw [show (x t - y t + (x (t + 1) - y (t + 1))) -
      (x (t + 1) - y (t + 1) - (x t - y t)) = (2 : ℝ) • (x t - y t) by
        rw [two_smul]
        abel, smul_smul]
    norm_num
  exact ⟨hx_lim, hfg.2.1, hmem⟩

/-- Concrete refutation witness (`CE-M4-3`): unforced closed-loop stiction (`K = I, D = I, f = 0`)
permanently locks distinct equilibria `(x = 0, m = 0)` vs `(x = -1/2, m = 1/2)`. -/
theorem ce_m4_3_stiction_blocks_unforced_sync :
    let idOp : Op ℝ := ContinuousLinearMap.id ℝ ℝ
    let I : Finset Unit := {()}
    let a : Unit → ℝ := fun _ => 1
    let r : Unit → ℝ := fun _ => 1
    let c : Unit → ℝ := fun _ => 1
    let x := fun _ : ℕ => (0 : ℝ)
    let y := fun _ : ℕ => (-1 / 2 : ℝ)
    let v := fun _ : ℕ => (0 : ℝ)
    let m := fun _ : ℕ => fun _ : Unit => (0 : ℝ)
    let n := fun _ : ℕ => fun _ : Unit => (1 / 2 : ℝ)
    mimoTraj I idOp idOp idOp a r c x v m v ∧
    mimoTraj I idOp idOp idOp a r c y v n v ∧
    ∀ t : ℕ, x t - y t = 1 / 2 ∧ m t () - n t () = -1 / 2 := by
  intro idOp I a r c x y v m n
  refine ⟨fun t => ?_, fun t => ?_, fun t => by norm_num [x, y, m, n]⟩
  · refine ⟨by simp [x, v, mid], ?_, ?_⟩
    · simp [idOp, I, a, c, x, v, m, mid, coupledBankPort]
    · funext i
      simp [coupledBankNext, coupledStopStep, stopStep, clamp, m, x, r, c]
  · refine ⟨by simp [y, v, mid], ?_, ?_⟩
    · norm_num [idOp, I, a, c, y, v, n, mid, coupledBankPort]
    · funext i
      norm_num [coupledBankNext, coupledStopStep, stopStep, clamp, n, y, r, c]

end ClosedLoopSynchronization

end
end QICNLeanV2.WipingOutAndSynchronization
