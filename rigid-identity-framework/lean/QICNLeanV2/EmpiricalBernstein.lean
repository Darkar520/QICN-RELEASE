import Mathlib.Analysis.Real.Sqrt
import Mathlib.Tactic.FieldSimp
import Mathlib.Tactic.GCongr
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.Ring

/-!
Copyright (c) 2026 QICN-FRAMEWORK. All rights reserved.

# Algebraic properties of the finite empirical Bernstein radius
-/

namespace QICNLeanV2.EmpiricalBernstein

/-- Inputs include the frozen log factor and the exact observed variance.
Concentration is supplied separately by the Maurer–Pontil theorem. -/
noncomputable def radius (variance width n logFactor : ℝ) : ℝ :=
  Real.sqrt (2 * variance * logFactor / n) + 7 * width * logFactor / (3 * (n - 1))

theorem radius_monotone {V V' w n k : ℝ}
    (hV : V ≤ V') (hn : 0 < n) (hk : 0 ≤ k) :
    radius V w n k ≤ radius V' w n k := by
  unfold radius
  gcongr

theorem radius_strictly_below_hoeffding {V w n k H : ℝ}
    (budget : 0 < H - 7 * w * k / (3 * (n - 1)))
    (variance : 2 * V * k / n < (H - 7 * w * k / (3 * (n - 1))) ^ 2) :
    radius V w n k < H := by
  unfold radius
  have b := (Real.sqrt_lt' budget).mpr variance
  linarith

/-- Finite sample Popoviciu correction including the n/(n-1) factor for
the usual unbiased sample variance. This form uses the raw second moment. -/
theorem sample_variance_cap {n a b m second : ℝ}
    (hn : 1 < n) (moment : second ≤ (a + b) * m - a * b) :
    n * (second - m ^ 2) / (n - 1) ≤ n * (b - a) ^ 2 / (4 * (n - 1)) := by
  have hd : 0 < n - 1 := sub_pos.mpr hn
  have h : second - m ^ 2 ≤ (b - a) ^ 2 / 4 := by
    nlinarith [sq_nonneg (m - (a + b) / 2)]
  calc
    n * (second - m ^ 2) / (n - 1) ≤ n * ((b - a) ^ 2 / 4) / (n - 1) :=
      div_le_div_of_nonneg_right
        (mul_le_mul_of_nonneg_left h (by linarith : 0 ≤ n)) hd.le
    _ = n * (b - a) ^ 2 / (4 * (n - 1)) := by
      field_simp [ne_of_gt hd]

theorem bounded_observation_moment {a b x : ℝ} (lo : a ≤ x) (hi : x ≤ b) :
    x ^ 2 ≤ (a + b) * x - a * b := by
  nlinarith [mul_nonneg (sub_nonneg.mpr lo) (sub_nonneg.mpr hi)]

theorem bounded_empirical_second_moment {ι : Type*} (s : Finset ι) (x : ι → ℝ)
    (a b : ℝ) (hn : 0 < (s.card : ℝ)) (bounded : ∀ i ∈ s, a ≤ x i ∧ x i ≤ b) :
    (∑ i ∈ s, x i ^ 2) / (s.card : ℝ) ≤
      (a + b) * ((∑ i ∈ s, x i) / (s.card : ℝ)) - a * b := by
  have sumBound := Finset.sum_le_sum (fun i hi =>
    bounded_observation_moment (bounded i hi).1 (bounded i hi).2)
  rw [Finset.sum_sub_distrib, ← Finset.mul_sum, Finset.sum_const, nsmul_eq_mul] at sumBound
  apply (div_le_iff₀ hn).mpr
  calc
    (∑ i ∈ s, x i ^ 2) ≤ (a + b) * (∑ i ∈ s, x i) - (s.card : ℝ) * (a * b) := sumBound
    _ = ((a + b) * ((∑ i ∈ s, x i) / (s.card : ℝ)) - a * b) * (s.card : ℝ) := by
      field_simp [ne_of_gt hn]

theorem radius_at_sample_variance_cap {V w n k : ℝ} (hn : 1 < n) (hk : 0 ≤ k)
    (variance : V ≤ n * w ^ 2 / (4 * (n - 1))) :
    radius V w n k ≤ radius (n * w ^ 2 / (4 * (n - 1))) w n k :=
  radius_monotone variance (by linarith) hk

/-- Exact composition by the union bound, represented as an additive
budget on the individual failure upper bounds. -/
theorem family_budget {ι : Type*} (claims : Finset ι) (failure alpha : ι → ℝ) (cap : ℝ)
    (individual : ∀ i ∈ claims, failure i ≤ alpha i)
    (family : ∑ i ∈ claims, alpha i ≤ cap) :
    ∑ i ∈ claims, failure i ≤ cap :=
  (Finset.sum_le_sum individual).trans family

theorem instrument_penalty (observed latent measured reference r ε : ℝ)
    (fit : |observed - measured| ≤ r) (armOne : |reference - latent| ≤ ε)
    (armTwo : |measured - reference| ≤ ε) :
    |observed - latent| ≤ r + 2 * ε := by
  have first := (abs_sub_le observed measured latent).trans (add_le_add fit (le_refl _))
  have second := (abs_sub_le measured reference latent).trans (add_le_add armTwo armOne)
  linarith

end QICNLeanV2.EmpiricalBernstein
