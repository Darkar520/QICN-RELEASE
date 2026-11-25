import QICNLean.QICNL2PositiveWitness
import Mathlib.Analysis.SpecialFunctions.ExpDeriv
import Mathlib.Analysis.SpecialFunctions.Trigonometric.Basic
import Mathlib.Analysis.SpecialFunctions.Trigonometric.Deriv
import Mathlib.Analysis.SpecialFunctions.Trigonometric.Bounds
import Mathlib.Analysis.Calculus.Deriv.MeanValue
import Mathlib.Data.Matrix.Basic
import Mathlib.MeasureTheory.Integral.Prod
import Mathlib.MeasureTheory.Integral.IntervalIntegral.Basic
import Mathlib.MeasureTheory.Function.SimpleFuncDenseLp
import Mathlib.MeasureTheory.Measure.Regular
import Mathlib.Analysis.Normed.Algebra.Spectrum
import Mathlib.LinearAlgebra.Matrix.Charpoly.Coeff
import Mathlib.Topology.MetricSpace.Contracting
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.NormNum
import Mathlib.Tactic.Ring
import Mathlib.Tactic.Positivity
import Mathlib.Tactic.FieldSimp

/-!
Copyright (c) 2026 QICN-FRAMEWORK. All rights reserved.

# Joint Clipped Energy-Phase-Coherence Bridge and Mesh Consistency (BaseCore Sec. 11)

Mechanizes BaseCore Section 11 "Simultaneous Evolution of Coherence, Energy and Phase":
- `basecore:theorem:thm-joint-energy-phase-bridge`
- `basecore:proposition:prop-joint-energy-phase-rational-sector`
- `basecore:proposition:prop-joint-energy-phase-controls`

Design notes:
- Uses genuine `L²([0, 1])` (`Lp ℝ 2 (volume.restrict (Icc 0 1))`, reusing `QICNL2PositiveWitness`)
  for the continuum box `D` and genuine `N`-cell midpoint discretization on `Fin N → ℝ` with exact
  cell-average isometry `J_N`, adjoint `J_N†`, and orthogonal projection `P_N = J_N J_N†`.
- Proves both directions of the small-gain weight equivalence (`Q < 1` weighted row sums iff
  Neumann series `∑ M^k` converges / spectral radius `< 1`), continuum and discrete `Q`-contraction,
  unique equilibria via Banach's fixed-point theorem, strong mesh consistency `D_ω/N + Q ‖X - P_N X‖_ω`,
  fixed-point error `D_ω / ((1 - Q) N)`, the exact rational sector (`Q < 2/5`, `D_ω = 1/8`,
  error `≤ 5 / (24 N)`, uniform non-collapse `≥ 5/96` in continuum and every mesh `N ≥ 2`),
  and all three failure controls.
-/

namespace QICNLean.JointEnergyPhaseBridge

open MeasureTheory Set Filter Matrix
open scoped Topology ENNReal RealInnerProductSpace

noncomputable section

abbrev μ : Measure ℝ := QICNLean.L2PositiveWitness.μ
abbrev L2 := QICNLean.L2PositiveWitness.H

instance : IsProbabilityMeasure μ := by
  refine ⟨?_⟩
  simp [μ, QICNLean.L2PositiveWitness.μ]

/-! ## Section 1: Scalar Clamp, Weight Kernel, and Derivative Bounds -/

/-- Pointwise clamp onto `[lo, hi]`. -/
def clamp (lo hi x : ℝ) : ℝ := max lo (min hi x)

theorem clamp_mem_Icc {lo hi : ℝ} (h : lo ≤ hi) (x : ℝ) :
    lo ≤ clamp lo hi x ∧ clamp lo hi x ≤ hi := by
  unfold clamp
  exact ⟨le_max_left _ _, max_le h (min_le_left _ _)⟩

theorem clamp_eq_self {lo hi x : ℝ} (hlo : lo ≤ x) (hhi : x ≤ hi) :
    clamp lo hi x = x := by
  unfold clamp
  rw [min_eq_right hhi, max_eq_right hlo]

private theorem abs_sub_le_add (x y : ℝ) : |x - y| ≤ |x| + |y| := by
  simpa [sub_eq_add_neg, abs_neg] using abs_add_le x (-y)

theorem clamp_lipschitz (lo hi x y : ℝ) :
    |clamp lo hi x - clamp lo hi y| ≤ |x - y| := by
  have hmax : ∀ a u v : ℝ, |max a u - max a v| ≤ |u - v| := fun a u v => by
    have hlo : -|u - v| ≤ u - v := neg_abs_le (u - v)
    have hhi : u - v ≤ |u - v| := le_abs_self (u - v)
    rw [abs_le]
    rcases le_total a u with h1 | h1 <;> rcases le_total a v with h2 | h2 <;>
      simp only [max_eq_left, max_eq_right, h1, h2] <;> constructor <;> linarith
  have hmin : ∀ a u v : ℝ, |min a u - min a v| ≤ |u - v| := fun a u v => by
    have hlo : -|u - v| ≤ u - v := neg_abs_le (u - v)
    have hhi : u - v ≤ |u - v| := le_abs_self (u - v)
    rw [abs_le]
    rcases le_total a u with h1 | h1 <;> rcases le_total a v with h2 | h2 <;>
      simp only [min_eq_left, min_eq_right, h1, h2] <;> constructor <;> linarith
  unfold clamp
  exact (hmax lo _ _).trans (hmin hi x y)

/-- Scalar exponential Lipschitz bound on `[0, ∞)`: `|e^{-a} - e^{-b}| ≤ |a - b|`. -/
theorem abs_exp_neg_sub_le {a b : ℝ} (ha : 0 ≤ a) (hb : 0 ≤ b) :
    |Real.exp (-a) - Real.exp (-b)| ≤ |a - b| := by
  have hmv := Convex.norm_image_sub_le_of_norm_hasDerivWithin_le
    (f := fun x : ℝ => Real.exp (-x)) (f' := fun x : ℝ => -Real.exp (-x))
    (C := 1) (s := Set.Ici (0 : ℝ))
    (fun x _ => ((hasDerivAt_id x).neg.exp.congr_deriv (by simp)).hasDerivWithinAt)
    (fun x hx => by
      rw [Real.norm_eq_abs, abs_neg, abs_of_pos (Real.exp_pos _)]
      exact Real.exp_le_one_iff.mpr (by linarith [Set.mem_Ici.mp hx]))
    (convex_Ici 0) hb ha
  simpa [Real.norm_eq_abs] using hmv

/-- Scalar secant Lipschitz bound on `[-θ₀, θ₀]` for `0 < θ₀ < π/2`:
`|(cos x)⁻¹ - (cos y)⁻¹| ≤ (cos θ₀)⁻¹ * tan θ₀ * |x - y|`. -/
theorem abs_sec_sub_le {θ₀ x y : ℝ} (hθ0 : 0 < θ₀) (hθ1 : θ₀ < Real.pi / 2)
    (hx : |x| ≤ θ₀) (hy : |y| ≤ θ₀) :
    |(Real.cos x)⁻¹ - (Real.cos y)⁻¹| ≤ (Real.cos θ₀)⁻¹ * Real.tan θ₀ * |x - y| := by
  have hcos_pos : ∀ t ∈ Set.Icc (-θ₀) θ₀, 0 < Real.cos t := fun t ht =>
    Real.cos_pos_of_mem_Ioo ⟨by linarith [ht.1], by linarith [ht.2]⟩
  have hcos_θ₀_pos : 0 < Real.cos θ₀ := hcos_pos θ₀ ⟨by linarith, le_rfl⟩
  have hmv := Convex.norm_image_sub_le_of_norm_hasDerivWithin_le
    (f := fun t : ℝ => (Real.cos t)⁻¹)
    (f' := fun t : ℝ => Real.sin t / (Real.cos t) ^ 2)
    (C := (Real.cos θ₀)⁻¹ * Real.tan θ₀)
    (s := Set.Icc (-θ₀) θ₀)
    (fun t ht => by
      have hc := (Real.hasDerivAt_cos t).inv (hcos_pos t ht).ne'
      exact (hc.congr_deriv (by ring)).hasDerivWithinAt)
    (fun t ht => by
      have hct : 0 < Real.cos t := hcos_pos t ht
      have ht_abs : |t| ≤ θ₀ := abs_le.mpr ht
      have hcos_ge : Real.cos θ₀ ≤ Real.cos t := by
        rw [← Real.cos_abs t]
        exact Real.strictAntiOn_cos.antitoneOn
          ⟨abs_nonneg t, ht_abs.trans (by linarith)⟩
          ⟨hθ0.le, by linarith⟩ ht_abs
      have hsin_le : |Real.sin t| ≤ Real.sin θ₀ := by
        rcases le_total 0 t with ht0 | ht0
        · rw [abs_of_nonneg (Real.sin_nonneg_of_nonneg_of_le_pi ht0 (by linarith [ht.2]))]
          exact Real.strictMonoOn_sin.monotoneOn
            ⟨by linarith, by linarith [ht.2]⟩ ⟨by linarith, hθ1.le⟩ ht.2
        · have hneg0 : 0 ≤ -t := neg_nonneg.mpr ht0
          have hneg_le : -t ≤ θ₀ := by linarith [ht.1]
          have hsneg : 0 ≤ Real.sin (-t) :=
            Real.sin_nonneg_of_nonneg_of_le_pi hneg0 (by linarith)
          rw [show |Real.sin t| = Real.sin (-t) by
            rw [← abs_neg, ← Real.sin_neg, abs_of_nonneg hsneg]]
          exact Real.strictMonoOn_sin.monotoneOn
            ⟨by linarith, by linarith⟩ ⟨by linarith, hθ1.le⟩ hneg_le
      rw [Real.norm_eq_abs, abs_div, abs_pow, abs_of_pos hct, Real.tan_eq_sin_div_cos]
      have hinv_le : (Real.cos t)⁻¹ ≤ (Real.cos θ₀)⁻¹ := inv_anti₀ hcos_θ₀_pos hcos_ge
      have hsq_inv : ((Real.cos t) ^ 2)⁻¹ ≤ ((Real.cos θ₀) ^ 2)⁻¹ := by
        rw [← inv_pow, ← inv_pow]
        exact pow_le_pow_left₀ (inv_nonneg.mpr hct.le) hinv_le 2
      have h1 : |Real.sin t| / (Real.cos t) ^ 2 = |Real.sin t| * ((Real.cos t) ^ 2)⁻¹ :=
        div_eq_mul_inv _ _
      have h2 : (Real.cos θ₀)⁻¹ * (Real.sin θ₀ / Real.cos θ₀) =
          Real.sin θ₀ * ((Real.cos θ₀) ^ 2)⁻¹ := by field_simp [hcos_θ₀_pos.ne']
      rw [h1, h2]
      exact mul_le_mul hsin_le hsq_inv (by positivity)
        (Real.sin_nonneg_of_nonneg_of_le_pi hθ0.le (by linarith)))
    (convex_Icc (-θ₀) θ₀) (abs_le.mp hy) (abs_le.mp hx)
  simpa [Real.norm_eq_abs] using hmv

/-- Nonlinear coherence weight `w(e₁, e₂, φ₁, φ₂) = exp(-|e₁ - e₂| / ν) / cos(φ₁ - φ₂)`. -/
def weightVal (ν e₁ e₂ φ₁ φ₂ : ℝ) : ℝ :=
  Real.exp (-|e₁ - e₂| / ν) * (Real.cos (φ₁ - φ₂))⁻¹

theorem weightVal_bounds {ν θ₀ e₁ e₂ φ₁ φ₂ : ℝ} (hν : 0 < ν)
    (hθ0 : 0 < θ₀) (hθ1 : θ₀ < Real.pi / 2)
    (hφ₁ : |φ₁| ≤ θ₀ / 2) (hφ₂ : |φ₂| ≤ θ₀ / 2) :
    0 < weightVal ν e₁ e₂ φ₁ φ₂ ∧ weightVal ν e₁ e₂ φ₁ φ₂ ≤ (Real.cos θ₀)⁻¹ := by
  have hdiff : |φ₁ - φ₂| ≤ θ₀ := by
    have := abs_sub_le_add φ₁ φ₂
    linarith
  have hcos_pos : 0 < Real.cos (φ₁ - φ₂) :=
    Real.cos_pos_of_mem_Ioo ⟨by linarith [(abs_le.mp hdiff).1], by linarith [(abs_le.mp hdiff).2]⟩
  have hcos_θ₀_pos : 0 < Real.cos θ₀ :=
    Real.cos_pos_of_mem_Ioo ⟨by linarith, by linarith⟩
  have hcos_ge : Real.cos θ₀ ≤ Real.cos (φ₁ - φ₂) := by
    rw [← Real.cos_abs (φ₁ - φ₂)]
    exact Real.strictAntiOn_cos.antitoneOn
      ⟨abs_nonneg _, hdiff.trans (by linarith)⟩ ⟨hθ0.le, by linarith⟩ hdiff
  have hexp_le : Real.exp (-|e₁ - e₂| / ν) ≤ 1 :=
    Real.exp_le_one_iff.mpr (div_nonpos_of_nonpos_of_nonneg (neg_nonpos.mpr (abs_nonneg _)) hν.le)
  refine ⟨mul_pos (Real.exp_pos _) (inv_pos.mpr hcos_pos), ?_⟩
  calc
    Real.exp (-|e₁ - e₂| / ν) * (Real.cos (φ₁ - φ₂))⁻¹
        ≤ 1 * (Real.cos θ₀)⁻¹ :=
      mul_le_mul hexp_le (inv_anti₀ hcos_θ₀_pos hcos_ge) (inv_nonneg.mpr hcos_pos.le) zero_le_one
    _ = (Real.cos θ₀)⁻¹ := one_mul _

/-- Pointwise Lipschitz bound on `weightVal` (exact inequality of BaseCore Sec. 11 proof):
`|w(e₁, e₂, φ₁, φ₂) - w(e₁', e₂', φ₁', φ₂')| ≤
 sec θ₀ * ((|e₁ - e₁'| + |e₂ - e₂'|) / ν + tan θ₀ * (|φ₁ - φ₁'| + |φ₂ - φ₂'|))`. -/
theorem weightVal_sub_le {ν θ₀ e₁ e₂ e₁' e₂' φ₁ φ₂ φ₁' φ₂' : ℝ}
    (hν : 0 < ν) (hθ0 : 0 < θ₀) (hθ1 : θ₀ < Real.pi / 2)
    (hφ₁ : |φ₁| ≤ θ₀ / 2) (hφ₂ : |φ₂| ≤ θ₀ / 2)
    (hφ₁' : |φ₁'| ≤ θ₀ / 2) (hφ₂' : |φ₂'| ≤ θ₀ / 2) :
    |weightVal ν e₁ e₂ φ₁ φ₂ - weightVal ν e₁' e₂' φ₁' φ₂'| ≤
      (Real.cos θ₀)⁻¹ *
        ((|e₁ - e₁'| + |e₂ - e₂'|) / ν + Real.tan θ₀ * (|φ₁ - φ₁'| + |φ₂ - φ₂'|)) := by
  have hd1 : |φ₁ - φ₂| ≤ θ₀ := by linarith [abs_sub_le_add φ₁ φ₂]
  have hd2 : |φ₁' - φ₂'| ≤ θ₀ := by linarith [abs_sub_le_add φ₁' φ₂']
  have hcos_θ₀ : 0 < Real.cos θ₀ := Real.cos_pos_of_mem_Ioo ⟨by linarith, by linarith⟩
  have hcos1_pos : 0 < Real.cos (φ₁ - φ₂) :=
    Real.cos_pos_of_mem_Ioo ⟨by linarith [(abs_le.mp hd1).1], by linarith [(abs_le.mp hd1).2]⟩
  have hcos1_ge : Real.cos θ₀ ≤ Real.cos (φ₁ - φ₂) := by
    rw [← Real.cos_abs (φ₁ - φ₂)]
    exact Real.strictAntiOn_cos.antitoneOn
      ⟨abs_nonneg _, hd1.trans (by linarith)⟩ ⟨hθ0.le, by linarith⟩ hd1
  have hsec1 : |(Real.cos (φ₁ - φ₂))⁻¹| ≤ (Real.cos θ₀)⁻¹ := by
    rw [abs_of_pos (inv_pos.mpr hcos1_pos)]
    exact inv_anti₀ hcos_θ₀ hcos1_ge
  have hexp2 : |Real.exp (-|e₁' - e₂'| / ν)| ≤ 1 := by
    rw [abs_of_pos (Real.exp_pos _)]
    exact Real.exp_le_one_iff.mpr (div_nonpos_of_nonpos_of_nonneg (neg_nonpos.mpr (abs_nonneg _)) hν.le)
  have hexp_diff : |Real.exp (-|e₁ - e₂| / ν) - Real.exp (-|e₁' - e₂'| / ν)| ≤
      (|e₁ - e₁'| + |e₂ - e₂'|) / ν := by
    have h1 : |Real.exp (-(|e₁ - e₂| / ν)) - Real.exp (-(|e₁' - e₂'| / ν))| ≤
        |(|e₁ - e₂| / ν) - (|e₁' - e₂'| / ν)| :=
      abs_exp_neg_sub_le (div_nonneg (abs_nonneg _) hν.le) (div_nonneg (abs_nonneg _) hν.le)
    have hneg : ∀ x : ℝ, -x / ν = -(x / ν) := fun x => by ring
    rw [hneg, hneg]
    refine h1.trans ?_
    rw [← sub_div, abs_div, abs_of_pos hν]
    apply div_le_div_of_nonneg_right _ hν.le
    calc
      |(|e₁ - e₂|) - (|e₁' - e₂'|)| ≤ |(e₁ - e₂) - (e₁' - e₂')| := abs_abs_sub_abs_le _ _
      _ = |(e₁ - e₁') - (e₂ - e₂')| := by ring_nf
      _ ≤ |e₁ - e₁'| + |e₂ - e₂'| := abs_sub_le_add _ _
  have hsec_diff : |(Real.cos (φ₁ - φ₂))⁻¹ - (Real.cos (φ₁' - φ₂'))⁻¹| ≤
      (Real.cos θ₀)⁻¹ * Real.tan θ₀ * (|φ₁ - φ₁'| + |φ₂ - φ₂'|) := by
    have h1 := abs_sec_sub_le hθ0 hθ1 hd1 hd2
    have htan0 : 0 ≤ Real.tan θ₀ := Real.tan_nonneg_of_nonneg_of_le_pi_div_two hθ0.le hθ1.le
    refine h1.trans (mul_le_mul_of_nonneg_left ?_ (mul_nonneg (inv_nonneg.mpr hcos_θ₀.le) htan0))
    calc
      |(φ₁ - φ₂) - (φ₁' - φ₂')| = |(φ₁ - φ₁') - (φ₂ - φ₂')| := by ring_nf
      _ ≤ |φ₁ - φ₁'| + |φ₂ - φ₂'| := abs_sub_le_add _ _
  unfold weightVal
  have hsplit :
      Real.exp (-|e₁ - e₂| / ν) * (Real.cos (φ₁ - φ₂))⁻¹ -
        Real.exp (-|e₁' - e₂'| / ν) * (Real.cos (φ₁' - φ₂'))⁻¹ =
      (Real.exp (-|e₁ - e₂| / ν) - Real.exp (-|e₁' - e₂'| / ν)) * (Real.cos (φ₁ - φ₂))⁻¹ +
        Real.exp (-|e₁' - e₂'| / ν) * ((Real.cos (φ₁ - φ₂))⁻¹ - (Real.cos (φ₁' - φ₂'))⁻¹) := by
    ring
  rw [hsplit]
  have htri := abs_add_le
    ((Real.exp (-|e₁ - e₂| / ν) - Real.exp (-|e₁' - e₂'| / ν)) * (Real.cos (φ₁ - φ₂))⁻¹)
    (Real.exp (-|e₁' - e₂'| / ν) * ((Real.cos (φ₁ - φ₂))⁻¹ - (Real.cos (φ₁' - φ₂'))⁻¹))
  rw [abs_mul, abs_mul] at htri
  have ht1 : |Real.exp (-|e₁ - e₂| / ν) - Real.exp (-|e₁' - e₂'| / ν)| * |(Real.cos (φ₁ - φ₂))⁻¹| ≤
      ((|e₁ - e₁'| + |e₂ - e₂'|) / ν) * (Real.cos θ₀)⁻¹ :=
    mul_le_mul hexp_diff hsec1 (abs_nonneg _) (by positivity)
  have ht2 : |Real.exp (-|e₁' - e₂'| / ν)| * |(Real.cos (φ₁ - φ₂))⁻¹ - (Real.cos (φ₁' - φ₂'))⁻¹| ≤
      1 * ((Real.cos θ₀)⁻¹ * Real.tan θ₀ * (|φ₁ - φ₁'| + |φ₂ - φ₂'|)) :=
    mul_le_mul hexp2 hsec_diff (abs_nonneg _) zero_le_one
  linarith

/-! ## Section 2: `3 × 3` Small-Gain Matrix and Spectral Radius Equivalence -/

/-- Weighted row-sum gain `Q(M, ω) = max_r ∑_j (ω r / ω j) M r j` for `3 × 3` matrices. -/
def weightedRowGain (M : Matrix (Fin 3) (Fin 3) ℝ) (ω : Fin 3 → ℝ) : ℝ :=
  max (∑ j : Fin 3, (ω 0 / ω j) * M 0 j)
    (max (∑ j : Fin 3, (ω 1 / ω j) * M 1 j)
      (∑ j : Fin 3, (ω 2 / ω j) * M 2 j))

theorem weightedRowGain_ge (M : Matrix (Fin 3) (Fin 3) ℝ) (ω : Fin 3 → ℝ) (r : Fin 3) :
    ∑ j : Fin 3, (ω r / ω j) * M r j ≤ weightedRowGain M ω := by
  fin_cases r
  · exact le_max_left _ _
  · exact (le_max_left _ _).trans (le_max_right _ _)
  · exact (le_max_right _ _).trans (le_max_right _ _)

theorem weightedRowGain_nonneg {M : Matrix (Fin 3) (Fin 3) ℝ} {ω : Fin 3 → ℝ}
    (hM : ∀ r j, 0 ≤ M r j) (hω : ∀ r, 0 < ω r) :
    0 ≤ weightedRowGain M ω := by
  refine (Finset.sum_nonneg fun j _ => ?_).trans (weightedRowGain_ge M ω 0)
  exact mul_nonneg (div_nonneg (hω 0).le (hω j).le) (hM 0 j)

/-- Small-gain weight equivalence (`thm:joint-energy-phase-bridge`, Part 1):
For any entrywise nonnegative `3 × 3` matrix `M`:
1. If positive weights `ω` give `Q = weightedRowGain M ω < 1`, then every entry of `M^k` decays as
   `O(Q^k)` (hence `∑_k M^k` converges) AND every complex eigenvalue `λ` of `M` satisfies `‖λ‖ ≤ Q < 1`.
2. Conversely, if `∑_k M^k` converges (characterizing `ρ(M) < 1`), then `v = ∑_k M^k 1` has
   `v_r ≥ 1` and `ω_r = 1 / v_r > 0` gives `weightedRowGain M ω < 1`. -/
theorem small_gain_weight_iff_neumann
    (M : Matrix (Fin 3) (Fin 3) ℝ) (hM : ∀ r j, 0 ≤ M r j) :
    (∃ ω : Fin 3 → ℝ, (∀ r, 0 < ω r) ∧ weightedRowGain M ω < 1) ↔
      (∀ r j : Fin 3, Summable (fun k : ℕ => (M ^ k) r j)) := by
  have hMk_nonneg : ∀ (k : ℕ) (r j : Fin 3), 0 ≤ (M ^ k) r j := by
    intro k
    induction k with
    | zero =>
      intro r j; simp only [pow_zero, Matrix.one_apply]; split_ifs <;> norm_num
    | succ m ih =>
      intro r j
      rw [pow_succ, Matrix.mul_apply]
      exact Finset.sum_nonneg fun l _ => mul_nonneg (ih r l) (hM l j)
  constructor
  · rintro ⟨ω, hω, hQ⟩
    set Q := weightedRowGain M ω
    have hQ0 : 0 ≤ Q := weightedRowGain_nonneg hM hω
    -- Induction: ∑_j (ω r / ω j) (M^k)_{r j} ≤ Q^k
    have hrow_pow : ∀ (k : ℕ) (r : Fin 3),
        ∑ j : Fin 3, (ω r / ω j) * (M ^ k) r j ≤ Q ^ k := by
      intro k
      induction k with
      | zero =>
        intro r
        rw [pow_zero, pow_zero]
        have : ∑ j : Fin 3, (ω r / ω j) * (1 : Matrix (Fin 3) (Fin 3) ℝ) r j = 1 := by
          rw [Finset.sum_eq_single r]
          · simp [div_self (hω r).ne']
          · intro j _ hj; simp [Ne.symm hj]
          · intro h; exact absurd (Finset.mem_univ r) h
        rw [this]
      | succ m ih =>
        intro r
        calc
          ∑ j : Fin 3, (ω r / ω j) * (M ^ (m + 1)) r j
              = ∑ j : Fin 3, (ω r / ω j) * ∑ l : Fin 3, M r l * (M ^ m) l j := by
                refine Finset.sum_congr rfl fun j _ => ?_
                rw [pow_succ', Matrix.mul_apply]
          _ = ∑ l : Fin 3, ((ω r / ω l) * M r l) * ∑ j : Fin 3, (ω l / ω j) * (M ^ m) l j := by
                simp_rw [Finset.mul_sum]
                rw [Finset.sum_comm]
                refine Finset.sum_congr rfl fun l _ => ?_
                refine Finset.sum_congr rfl fun j _ => ?_
                field_simp [(hω l).ne', (hω j).ne']
          _ ≤ ∑ l : Fin 3, ((ω r / ω l) * M r l) * Q ^ m := by
                refine Finset.sum_le_sum fun l _ => ?_
                exact mul_le_mul_of_nonneg_left (ih l)
                  (mul_nonneg (div_nonneg (hω r).le (hω l).le) (hM r l))
          _ = (∑ l : Fin 3, (ω r / ω l) * M r l) * Q ^ m := (Finset.sum_mul _ _ _).symm
          _ ≤ Q * Q ^ m := mul_le_mul_of_nonneg_right (weightedRowGain_ge M ω r) (pow_nonneg hQ0 m)
          _ = Q ^ (m + 1) := (pow_succ' Q m).symm
    intro r j
    have hdom : Summable (fun k : ℕ => (ω j / ω r) * Q ^ k) :=
      (summable_geometric_of_lt_one hQ0 hQ).mul_left _
    refine Summable.of_nonneg_of_le (fun k => hMk_nonneg k r j) (fun k => ?_) hdom
    have h1 : (ω r / ω j) * (M ^ k) r j ≤ Q ^ k :=
      (Finset.single_le_sum (fun l _ => mul_nonneg (div_nonneg (hω r).le (hω l).le)
        (hMk_nonneg k r l)) (Finset.mem_univ j)).trans (hrow_pow k r)
    have hmul := mul_le_mul_of_nonneg_left h1 (div_nonneg (hω j).le (hω r).le)
    have hcancel : (ω j / ω r) * ((ω r / ω j) * (M ^ k) r j) = (M ^ k) r j := by
      field_simp [(hω r).ne', (hω j).ne']
    linarith
  · intro hsum
    let v : Fin 3 → ℝ := fun r => ∑ j : Fin 3, ∑' k : ℕ, (M ^ k) r j
    have hv_ge_one : ∀ r : Fin 3, 1 ≤ v r := by
      intro r
      have hr : 1 ≤ ∑' k : ℕ, (M ^ k) r r := by
        have h0 : (M ^ 0) r r = 1 := by simp
        rw [← h0]
        exact Summable.le_tsum (hsum r r) 0 (fun k _ => hMk_nonneg k r r)
      exact hr.trans (Finset.single_le_sum
        (fun j _ => tsum_nonneg fun k => hMk_nonneg k r j) (Finset.mem_univ r))
    have hMv : ∀ r : Fin 3, ∑ l : Fin 3, M r l * v l = v r - 1 := by
      intro r
      have hterm : ∀ j : Fin 3,
          (∑ l : Fin 3, M r l * ∑' k : ℕ, (M ^ k) l j) =
            (∑' k : ℕ, (M ^ k) r j) - (if r = j then 1 else 0) := by
        intro j
        have hsplit := (hsum r j).tsum_eq_zero_add
        have h0 : (M ^ 0) r j = if r = j then 1 else 0 := by simp [Matrix.one_apply]
        have hsucc : (∑' k : ℕ, (M ^ (k + 1)) r j) =
            ∑ l : Fin 3, M r l * ∑' k : ℕ, (M ^ k) l j := by
          have heq : (fun k : ℕ => (M ^ (k + 1)) r j) =
              fun k => ∑ l : Fin 3, M r l * (M ^ k) l j := by
            funext k; rw [pow_succ', Matrix.mul_apply]
          rw [heq, Summable.tsum_finsetSum (fun l _ => (hsum l j).mul_left (M r l))]
          refine Finset.sum_congr rfl fun l _ => tsum_mul_left
        linarith
      calc
        ∑ l : Fin 3, M r l * v l
            = ∑ j : Fin 3, ∑ l : Fin 3, M r l * ∑' k : ℕ, (M ^ k) l j := by
              dsimp [v]; simp_rw [Finset.mul_sum]; rw [Finset.sum_comm]
        _ = ∑ j : Fin 3, ((∑' k : ℕ, (M ^ k) r j) - (if r = j then 1 else 0)) :=
              Finset.sum_congr rfl fun j _ => hterm j
        _ = v r - ∑ j : Fin 3, (if r = j then (1 : ℝ) else 0) := Finset.sum_sub_distrib _ _
        _ = v r - 1 := by simp
    let ω : Fin 3 → ℝ := fun r => (v r)⁻¹
    have hω : ∀ r : Fin 3, 0 < ω r := fun r => inv_pos.mpr (lt_of_lt_of_le zero_lt_one (hv_ge_one r))
    refine ⟨ω, hω, ?_⟩
    have hrow : ∀ r : Fin 3, ∑ l : Fin 3, (ω r / ω l) * M r l < 1 := by
      intro r
      have hvr : 0 < v r := lt_of_lt_of_le zero_lt_one (hv_ge_one r)
      have heq : ∑ l : Fin 3, (ω r / ω l) * M r l = (v r)⁻¹ * ∑ l : Fin 3, M r l * v l := by
        rw [Finset.mul_sum]
        refine Finset.sum_congr rfl fun l _ => ?_
        have hvl : 0 < v l := lt_of_lt_of_le zero_lt_one (hv_ge_one l)
        dsimp [ω]; field_simp [hvr.ne', hvl.ne']
      rw [heq, hMv r]
      have hcalc : (v r)⁻¹ * (v r - 1) = 1 - (v r)⁻¹ := by field_simp [hvr.ne']
      rw [hcalc]
      linarith [inv_pos.mpr hvr]
    unfold weightedRowGain
    exact max_lt (hrow 0) (max_lt (hrow 1) (hrow 2))

/-- Weighted row sum bounds every complex eigenvalue magnitude of `M`. -/
theorem eigenvalue_le_weightedRowGain
    (M : Matrix (Fin 3) (Fin 3) ℝ) (hM : ∀ r j, 0 ≤ M r j)
    (ω : Fin 3 → ℝ) (hω : ∀ r, 0 < ω r)
    (μVal : ℂ) (v : Fin 3 → ℂ) (hv : v ≠ 0)
    (heig : ∀ r : Fin 3, ∑ j : Fin 3, (M r j : ℂ) * v j = μVal * v r) :
    ‖μVal‖ ≤ weightedRowGain M ω := by
  -- Pick r maximizing ω r * ‖v r‖ > 0
  have hex : ∃ r : Fin 3, ∀ l : Fin 3, ω l * ‖v l‖ ≤ ω r * ‖v r‖ := by
    obtain ⟨r, _, hr⟩ := Finset.exists_max_image Finset.univ (fun l : Fin 3 => ω l * ‖v l‖)
      ⟨0, Finset.mem_univ 0⟩
    exact ⟨r, fun l => hr l (Finset.mem_univ l)⟩
  rcases hex with ⟨r, hr⟩
  have hpos : 0 < ω r * ‖v r‖ := by
    have hex_ne : ∃ l : Fin 3, v l ≠ 0 := by
      by_contra h; push Not at h; exact hv (funext h)
    rcases hex_ne with ⟨l, hl⟩
    have hl_pos : 0 < ω l * ‖v l‖ := mul_pos (hω l) (norm_pos_iff.mpr hl)
    exact lt_of_lt_of_le hl_pos (hr l)
  have hbound : ‖μVal‖ * (ω r * ‖v r‖) ≤ weightedRowGain M ω * (ω r * ‖v r‖) := by
    calc
      ‖μVal‖ * (ω r * ‖v r‖) = ω r * ‖μVal * v r‖ := by rw [norm_mul]; ring
      _ = ω r * ‖∑ j : Fin 3, (M r j : ℂ) * v j‖ := by rw [heig r]
      _ ≤ ω r * ∑ j : Fin 3, ‖(M r j : ℂ) * v j‖ :=
        mul_le_mul_of_nonneg_left (norm_sum_le _ _) (hω r).le
      _ = ∑ j : Fin 3, (ω r / ω j) * M r j * (ω j * ‖v j‖) := by
        rw [Finset.mul_sum]
        refine Finset.sum_congr rfl fun j _ => ?_
        rw [norm_mul, Complex.norm_real, Real.norm_of_nonneg (hM r j)]
        field_simp [(hω j).ne']
      _ ≤ ∑ j : Fin 3, (ω r / ω j) * M r j * (ω r * ‖v r‖) := by
        refine Finset.sum_le_sum fun j _ => ?_
        exact mul_le_mul_of_nonneg_left (hr j)
          (mul_nonneg (div_nonneg (hω r).le (hω j).le) (hM r j))
      _ = (∑ j : Fin 3, (ω r / ω j) * M r j) * (ω r * ‖v r‖) := (Finset.sum_mul _ _ _).symm
      _ ≤ weightedRowGain M ω * (ω r * ‖v r‖) :=
        mul_le_mul_of_nonneg_right (weightedRowGain_ge M ω r) hpos.le
  exact le_of_mul_le_mul_right hbound hpos

/-- Complexified `3 × 3` matrix as a continuous linear operator on `Fin 3 → ℂ` (sup norm),
used for Gelfand's spectral-radius characterization of `small_gain_weight_iff_neumann`. -/
def complexMatCLM (M : Matrix (Fin 3) (Fin 3) ℝ) : (Fin 3 → ℂ) →L[ℂ] (Fin 3 → ℂ) :=
  LinearMap.toContinuousLinearMap
    { toFun := fun x r => ∑ j : Fin 3, (M r j : ℂ) * x j
      map_add' := fun x y => by
        funext r; simp only [Pi.add_apply, mul_add, Finset.sum_add_distrib]
      map_smul' := fun c x => by
        funext r; simp only [Pi.smul_apply, smul_eq_mul, RingHom.id_apply, Finset.mul_sum]
        refine Finset.sum_congr rfl fun j _ => by ring }

private theorem complexMatCLM_pow (M : Matrix (Fin 3) (Fin 3) ℝ) (k : ℕ) :
    (complexMatCLM M) ^ k = complexMatCLM (M ^ k) := by
  induction k with
  | zero =>
    ext x r
    simp only [pow_zero, ContinuousLinearMap.one_apply, complexMatCLM, LinearMap.coe_toContinuousLinearMap',
      LinearMap.coe_mk, AddHom.coe_mk, Matrix.one_apply]
    rw [Finset.sum_eq_single r]
    · simp
    · intro j _ hj; simp [Ne.symm hj]
    · intro h; exact absurd (Finset.mem_univ r) h
  | succ m ih =>
    ext x r
    rw [pow_succ', ContinuousLinearMap.mul_apply, ih]
    simp only [complexMatCLM, LinearMap.coe_toContinuousLinearMap', LinearMap.coe_mk, AddHom.coe_mk,
      pow_succ', Matrix.mul_apply, Complex.ofReal_sum, Complex.ofReal_mul, Finset.sum_mul, Finset.mul_sum]
    rw [Finset.sum_comm]
    refine Finset.sum_congr rfl fun j _ => Finset.sum_congr rfl fun l _ => by ring

private theorem entry_le_norm_complexMatCLM (M : Matrix (Fin 3) (Fin 3) ℝ) (r j : Fin 3) :
    |M r j| ≤ ‖complexMatCLM M‖ := by
  let e : Fin 3 → ℂ := Pi.single j (1 : ℂ)
  have he_norm : ‖e‖ ≤ 1 := (pi_norm_le_iff_of_nonneg zero_le_one).mpr fun l => by
    dsimp only [e]; by_cases h : l = j <;> simp [h]
  have happ : complexMatCLM M e r = (M r j : ℂ) := by
    simp only [complexMatCLM, LinearMap.coe_toContinuousLinearMap', LinearMap.coe_mk, AddHom.coe_mk, e]
    rw [Finset.sum_eq_single j]
    · simp
    · intro l _ hl; simp [Pi.single_eq_of_ne hl]
    · intro h; exact absurd (Finset.mem_univ j) h
  calc
    |M r j| = ‖(M r j : ℂ)‖ := by rw [Complex.norm_real, Real.norm_eq_abs]
    _ = ‖complexMatCLM M e r‖ := by rw [happ]
    _ ≤ ‖complexMatCLM M e‖ := norm_le_pi_norm (complexMatCLM M e) r
    _ ≤ ‖complexMatCLM M‖ * ‖e‖ := (complexMatCLM M).le_opNorm e
    _ ≤ ‖complexMatCLM M‖ * 1 := mul_le_mul_of_nonneg_left he_norm (norm_nonneg _)
    _ = ‖complexMatCLM M‖ := mul_one _

private theorem norm_complexMatCLM_le (M : Matrix (Fin 3) (Fin 3) ℝ) :
    ‖complexMatCLM M‖ ≤ ∑ r : Fin 3, ∑ j : Fin 3, |M r j| := by
  refine ContinuousLinearMap.opNorm_le_bound _
    (Finset.sum_nonneg fun r _ => Finset.sum_nonneg fun j _ => abs_nonneg _) fun x => ?_
  refine (pi_norm_le_iff_of_nonneg
    (mul_nonneg (Finset.sum_nonneg fun r _ => Finset.sum_nonneg fun j _ => abs_nonneg _) (norm_nonneg x))).mpr ?_
  intro r
  calc
    ‖complexMatCLM M x r‖ = ‖∑ j : Fin 3, (M r j : ℂ) * x j‖ := rfl
    _ ≤ ∑ j : Fin 3, ‖(M r j : ℂ) * x j‖ := norm_sum_le _ _
    _ ≤ ∑ j : Fin 3, |M r j| * ‖x‖ := by
      refine Finset.sum_le_sum fun j _ => ?_
      rw [norm_mul, Complex.norm_real, Real.norm_eq_abs]
      exact mul_le_mul_of_nonneg_left (norm_le_pi_norm x j) (abs_nonneg _)
    _ = (∑ j : Fin 3, |M r j|) * ‖x‖ := (Finset.sum_mul _ _ _).symm
    _ ≤ (∑ r' : Fin 3, ∑ j : Fin 3, |M r' j|) * ‖x‖ := by
      refine mul_le_mul_of_nonneg_right ?_ (norm_nonneg x)
      exact Finset.single_le_sum (f := fun r' : Fin 3 => ∑ j : Fin 3, |M r' j|)
        (fun r' _ => Finset.sum_nonneg fun j _ => abs_nonneg _) (Finset.mem_univ r)

/-- Every monic real cubic polynomial `X^3 + c2 X^2 + c1 X + c0` splits over `ℂ` into 3 linear
factors (elementary proof via Intermediate Value Theorem for a real root + quadratic formula). -/
private theorem real_monic_cubic_splits (c2 c1 c0 : ℝ) :
    ∃ lam1 lam2 lam3 : ℂ,
      Polynomial.X ^ 3 + Polynomial.C (c2 : ℂ) * Polynomial.X ^ 2 +
        Polynomial.C (c1 : ℂ) * Polynomial.X + Polynomial.C (c0 : ℂ) =
        (Polynomial.X - Polynomial.C lam1) * (Polynomial.X - Polynomial.C lam2) *
        (Polynomial.X - Polynomial.C lam3) := by
  let f : ℝ → ℝ := fun x => x ^ 3 + c2 * x ^ 2 + c1 * x + c0
  let R : ℝ := 1 + |c2| + |c1| + |c0|
  have hR1 : 1 ≤ R := by dsimp [R]; linarith [abs_nonneg c2, abs_nonneg c1, abs_nonneg c0]
  have hRsq : R ≤ R ^ 2 := by nlinarith
  have h1Rsq : 1 ≤ R ^ 2 := by nlinarith
  have hf_pos : 0 ≤ f R := by
    dsimp [f]
    have h2 : -(|c2| * R ^ 2) ≤ c2 * R ^ 2 := by nlinarith [neg_abs_le c2, sq_nonneg R]
    have h1 : -(|c1| * R ^ 2) ≤ c1 * R := by
      have ha : -|c1| * R ≤ c1 * R := mul_le_mul_of_nonneg_right (neg_abs_le c1) (by linarith)
      have hb : |c1| * R ≤ |c1| * R ^ 2 := mul_le_mul_of_nonneg_left hRsq (abs_nonneg c1)
      linarith
    have h0 : -(|c0| * R ^ 2) ≤ c0 := by
      have ha : -|c0| ≤ c0 := neg_abs_le c0
      have hb : |c0| * 1 ≤ |c0| * R ^ 2 := mul_le_mul_of_nonneg_left h1Rsq (abs_nonneg c0)
      linarith
    nlinarith [show R ^ 3 - (|c2| + |c1| + |c0|) * R ^ 2 = R ^ 2 by dsimp [R]; ring]
  have hf_neg : f (-R) ≤ 0 := by
    dsimp [f]
    have h2 : c2 * (-R) ^ 2 ≤ |c2| * R ^ 2 := by nlinarith [le_abs_self c2, sq_nonneg R]
    have h1 : c1 * (-R) ≤ |c1| * R ^ 2 := by
      have ha : c1 * (-R) ≤ |c1| * R := by
        have := mul_le_mul_of_nonneg_right (neg_abs_le c1) (by linarith : 0 ≤ R)
        linarith
      have hb : |c1| * R ≤ |c1| * R ^ 2 := mul_le_mul_of_nonneg_left hRsq (abs_nonneg c1)
      linarith
    have h0 : c0 ≤ |c0| * R ^ 2 := by
      have ha : c0 ≤ |c0| := le_abs_self c0
      have hb : |c0| * 1 ≤ |c0| * R ^ 2 := mul_le_mul_of_nonneg_left h1Rsq (abs_nonneg c0)
      linarith
    nlinarith [show -R ^ 3 + (|c2| + |c1| + |c0|) * R ^ 2 = -R ^ 2 by dsimp [R]; ring]
  have hf_cont : ContinuousOn f (Set.Icc (-R) R) := by dsimp [f]; fun_prop
  obtain ⟨r1, _, hr1⟩ := intermediate_value_Icc (by linarith : -R ≤ R) hf_cont ⟨hf_neg, hf_pos⟩
  let b : ℝ := c2 + r1
  let c : ℝ := c1 + r1 * b
  have hc0_eq : c0 = -(r1 * c) := by dsimp [b, c, f] at hr1 ⊢; linarith
  let Δ : ℝ := b ^ 2 - 4 * c
  let lam1 : ℂ := (r1 : ℂ)
  let lam2 : ℂ := if 0 ≤ Δ then (((-b + Real.sqrt Δ) / 2 : ℝ) : ℂ)
    else (((-b / 2 : ℝ) : ℂ) + ((Real.sqrt (-Δ) / 2 : ℝ) : ℂ) * Complex.I)
  let lam3 : ℂ := if 0 ≤ Δ then (((-b - Real.sqrt Δ) / 2 : ℝ) : ℂ)
    else (((-b / 2 : ℝ) : ℂ) - ((Real.sqrt (-Δ) / 2 : ℝ) : ℂ) * Complex.I)
  have hsum23 : lam2 + lam3 = -(b : ℂ) := by
    dsimp only [lam2, lam3]; split_ifs
    · rw [← Complex.ofReal_add, ← Complex.ofReal_neg]; congr 1; ring
    · push_cast; ring
  have hprod23 : lam2 * lam3 = (c : ℂ) := by
    dsimp only [lam2, lam3]; split_ifs with hΔ
    · rw [← Complex.ofReal_mul]
      congr 1
      have hsq : Real.sqrt Δ ^ 2 = Δ := Real.sq_sqrt hΔ
      have halg : (-b + Real.sqrt Δ) / 2 * ((-b - Real.sqrt Δ) / 2) =
          (b ^ 2 - Real.sqrt Δ ^ 2) / 4 := by ring
      rw [halg, hsq]; dsimp only [Δ]; ring
    · have hneg : 0 ≤ -Δ := by linarith
      have hsq : Real.sqrt (-Δ) ^ 2 = -Δ := Real.sq_sqrt hneg
      have heq : ((-(b : ℂ) / 2) + ((Real.sqrt (-Δ) : ℂ) / 2) * Complex.I) *
          ((-(b : ℂ) / 2) - ((Real.sqrt (-Δ) : ℂ) / 2) * Complex.I) =
          ((b ^ 2 + Real.sqrt (-Δ) ^ 2) / 4 : ℝ) := by
        push_cast; ring_nf; rw [Complex.I_sq]; ring
      have hcast : (((-b / 2 : ℝ) : ℂ) + ((Real.sqrt (-Δ) / 2 : ℝ) : ℂ) * Complex.I) *
          (((-b / 2 : ℝ) : ℂ) - ((Real.sqrt (-Δ) / 2 : ℝ) : ℂ) * Complex.I) =
          ((b ^ 2 + Real.sqrt (-Δ) ^ 2) / 4 : ℝ) := by
        convert heq using 1 <;> push_cast <;> ring
      rw [hcast, hsq]; congr 1; dsimp only [Δ]; ring
  refine ⟨lam1, lam2, lam3, ?_⟩
  have hfact : (Polynomial.X - Polynomial.C lam1) * (Polynomial.X - Polynomial.C lam2) *
      (Polynomial.X - Polynomial.C lam3) =
      Polynomial.X ^ 3 + Polynomial.C (-(lam1 + (lam2 + lam3))) * Polynomial.X ^ 2 +
      Polynomial.C (lam1 * (lam2 + lam3) + lam2 * lam3) * Polynomial.X +
      Polynomial.C (-(lam1 * (lam2 * lam3))) := by
    simp only [Polynomial.C_neg, Polynomial.C_add, Polynomial.C_mul]; ring
  rw [hfact, hsum23, hprod23]
  have hc2' : -(lam1 + -(b : ℂ)) = (c2 : ℂ) := by dsimp [lam1, b]; push_cast; ring
  have hc1' : lam1 * -(b : ℂ) + (c : ℂ) = (c1 : ℂ) := by dsimp [lam1, c]; push_cast; ring
  have hc0' : -(lam1 * (c : ℂ)) = (c0 : ℂ) := by dsimp [lam1]; rw [hc0_eq]; push_cast; ring
  rw [hc2', hc1', hc0']

/-- Real `3 × 3` characteristic polynomial splits over `ℂ` into 3 linear factors. -/
private theorem real_cubic_charpoly_splits (M : Matrix (Fin 3) (Fin 3) ℝ) :
    ∃ lam1 lam2 lam3 : ℂ,
      (M.map (algebraMap ℝ ℂ)).charpoly =
        (Polynomial.X - Polynomial.C lam1) * (Polynomial.X - Polynomial.C lam2) *
        (Polynomial.X - Polynomial.C lam3) := by
  let p : Polynomial ℝ := M.charpoly
  have hdeg : p.natDegree = 3 := by
    dsimp only [p]; rw [Matrix.charpoly_natDegree_eq_dim]; simp
  have hmon : p.Monic := Matrix.charpoly_monic M
  have hp_eq : p = Polynomial.X ^ 3 + Polynomial.C (p.coeff 2) * Polynomial.X ^ 2 +
      Polynomial.C (p.coeff 1) * Polynomial.X + Polynomial.C (p.coeff 0) := by
    ext n
    match n with
    | 0 => simp [Polynomial.coeff_X_pow]
    | 1 => simp [Polynomial.coeff_X_pow]
    | 2 => simp [Polynomial.coeff_X_pow]
    | 3 =>
      have h3 : p.coeff 3 = 1 := by rw [← hdeg]; exact hmon.leadingCoeff
      simp [h3, Polynomial.coeff_X_pow]
    | n + 4 =>
      have hgt : p.natDegree < n + 4 := by omega
      rw [Polynomial.coeff_eq_zero_of_natDegree_lt hgt]
      simp [Polynomial.coeff_X_pow]
  obtain ⟨lam1, lam2, lam3, hsplit⟩ := real_monic_cubic_splits (p.coeff 2) (p.coeff 1) (p.coeff 0)
  refine ⟨lam1, lam2, lam3, ?_⟩
  rw [Matrix.charpoly_map M (algebraMap ℝ ℂ)]
  change p.map (algebraMap ℝ ℂ) = _
  rw [hp_eq]
  simp only [Polynomial.map_add, Polynomial.map_mul, Polynomial.map_pow, Polynomial.map_X,
    Polynomial.map_C]
  exact hsplit

/-- Geometric operator-norm decay from a cubic annihilating polynomial with all 3 roots `< 1`. -/
private theorem clm_pow_geometric_of_cubic_roots
    {T : (Fin 3 → ℂ) →L[ℂ] (Fin 3 → ℂ)} {lam1 lam2 lam3 : ℂ}
    (hlam1_lt : ‖lam1‖ < 1) (hlam2_lt : ‖lam2‖ < 1) (hlam3_lt : ‖lam3‖ < 1)
    (hCH : (T - lam1 • 1) * (T - lam2 • 1) * (T - lam3 • 1) = 0) :
    ∃ C s : ℝ, 0 < s ∧ s < 1 ∧ ∀ k : ℕ, ‖T ^ k‖ ≤ C * s ^ k := by
  let r' : ℝ := max (1 / 2) (max ‖lam1‖ (max ‖lam2‖ ‖lam3‖))
  have hr'_pos : 0 < r' := lt_of_lt_of_le (by norm_num) (le_max_left _ _)
  have hr'_lt1 : r' < 1 :=
    max_lt (by norm_num) (max_lt hlam1_lt (max_lt hlam2_lt hlam3_lt))
  have hl1_le : ‖lam1‖ ≤ r' := (le_max_left _ _).trans (le_max_right _ _)
  have hl2_le : ‖lam2‖ ≤ r' := ((le_max_left _ _).trans (le_max_right _ _)).trans (le_max_right _ _)
  have hl3_le : ‖lam3‖ ≤ r' := ((le_max_right _ _).trans (le_max_right _ _)).trans (le_max_right _ _)
  let A1 : (Fin 3 → ℂ) →L[ℂ] (Fin 3 → ℂ) := T - lam1 • 1
  let A2 : (Fin 3 → ℂ) →L[ℂ] (Fin 3 → ℂ) := A1 * (T - lam2 • 1)
  have hTA2 : T * A2 = lam3 • A2 := by
    have hcomm : A2 * T = T * A2 := by
      dsimp only [A2, A1]
      have h1 : (T - lam1 • 1) * T = T * (T - lam1 • 1) := by
        rw [sub_mul, mul_sub, smul_mul_assoc, mul_smul_comm, one_mul, mul_one]
      have h2 : (T - lam2 • 1) * T = T * (T - lam2 • 1) := by
        rw [sub_mul, mul_sub, smul_mul_assoc, mul_smul_comm, one_mul, mul_one]
      calc
        (T - lam1 • 1) * (T - lam2 • 1) * T = (T - lam1 • 1) * ((T - lam2 • 1) * T) := mul_assoc _ _ _
        _ = (T - lam1 • 1) * (T * (T - lam2 • 1)) := by rw [h2]
        _ = ((T - lam1 • 1) * T) * (T - lam2 • 1) := (mul_assoc _ _ _).symm
        _ = (T * (T - lam1 • 1)) * (T - lam2 • 1) := by rw [h1]
        _ = T * ((T - lam1 • 1) * (T - lam2 • 1)) := mul_assoc _ _ _
    have h0 : A2 * (T - lam3 • 1) = 0 := hCH
    rw [mul_sub, mul_smul_comm, mul_one, hcomm, sub_eq_zero] at h0
    exact h0
  have hTA1 : T * A1 = lam2 • A1 + A2 := by
    have hcomm : A1 * T = T * A1 := by
      dsimp only [A1]; rw [sub_mul, mul_sub, smul_mul_assoc, mul_smul_comm, one_mul, mul_one]
    have : A2 = A1 * T - lam2 • A1 := by dsimp only [A2]; rw [mul_sub, mul_smul_comm, mul_one]
    rw [this, hcomm]; abel
  have hT_eq : T = lam1 • 1 + A1 := by dsimp only [A1]; abel
  have hpow_A2 : ∀ k : ℕ, ‖T ^ k * A2‖ ≤ ‖A2‖ * r' ^ k := by
    intro k
    induction k with
    | zero => simp
    | succ m ih =>
      rw [pow_succ, mul_assoc, hTA2, mul_smul_comm, norm_smul]
      calc
        ‖lam3‖ * ‖T ^ m * A2‖ ≤ r' * (‖A2‖ * r' ^ m) :=
          mul_le_mul hl3_le ih (norm_nonneg _) hr'_pos.le
        _ = ‖A2‖ * r' ^ (m + 1) := by rw [pow_succ']; ring
  have hpow_A1 : ∀ k : ℕ, ‖T ^ k * A1‖ ≤ (‖A1‖ + (k : ℝ) * (‖A2‖ / r')) * r' ^ k := by
    intro k
    induction k with
    | zero => simp
    | succ m ih =>
      rw [pow_succ, mul_assoc, hTA1, mul_add, mul_smul_comm]
      calc
        ‖lam2 • (T ^ m * A1) + T ^ m * A2‖
            ≤ ‖lam2‖ * ‖T ^ m * A1‖ + ‖T ^ m * A2‖ := by
              simpa [norm_smul] using norm_add_le (lam2 • (T ^ m * A1)) (T ^ m * A2)
        _ ≤ r' * ((‖A1‖ + (m : ℝ) * (‖A2‖ / r')) * r' ^ m) + ‖A2‖ * r' ^ m :=
              add_le_add (mul_le_mul hl2_le ih (norm_nonneg _) hr'_pos.le) (hpow_A2 m)
        _ = (‖A1‖ + ((m + 1 : ℕ) : ℝ) * (‖A2‖ / r')) * r' ^ (m + 1) := by
              push_cast; rw [pow_succ']; field_simp [hr'_pos.ne']; ring
  have hpow_T : ∀ k : ℕ, ‖T ^ k‖ ≤
      (1 + (k : ℝ) * (‖A1‖ / r') + (k : ℝ) ^ 2 * (‖A2‖ / r' ^ 2)) * r' ^ k := by
    intro k
    induction k with
    | zero =>
      have h1 : ‖(1 : (Fin 3 → ℂ) →L[ℂ] (Fin 3 → ℂ))‖ ≤ 1 := ContinuousLinearMap.norm_id_le
      simpa using h1
    | succ m ih =>
      have hstep : T ^ (m + 1) = lam1 • T ^ m + T ^ m * A1 := by
        rw [pow_succ]
        conv_lhs => rhs; rw [hT_eq]
        rw [mul_add, mul_smul_comm, mul_one]
      rw [hstep]
      have h1 := norm_add_le (lam1 • T ^ m) (T ^ m * A1)
      rw [norm_smul] at h1
      have h2 := mul_le_mul hl1_le ih (norm_nonneg _) hr'_pos.le
      have h3 := hpow_A1 m
      have h4 : r' * ((1 + (m : ℝ) * (‖A1‖ / r') + (m : ℝ) ^ 2 * (‖A2‖ / r' ^ 2)) * r' ^ m) +
          (‖A1‖ + (m : ℝ) * (‖A2‖ / r')) * r' ^ m ≤
          (1 + ((m + 1 : ℕ) : ℝ) * (‖A1‖ / r') + ((m + 1 : ℕ) : ℝ) ^ 2 * (‖A2‖ / r' ^ 2)) *
            r' ^ (m + 1) := by
        push_cast; rw [pow_succ' r' m]
        have hdiff :
            (1 + ((m : ℝ) + 1) * (‖A1‖ / r') + ((m : ℝ) + 1) ^ 2 * (‖A2‖ / r' ^ 2)) * (r' * r' ^ m) -
            (r' * ((1 + (m : ℝ) * (‖A1‖ / r') + (m : ℝ) ^ 2 * (‖A2‖ / r' ^ 2)) * r' ^ m) +
              (‖A1‖ + (m : ℝ) * (‖A2‖ / r')) * r' ^ m) =
            (((m : ℝ) + 1) * (‖A2‖ / r')) * r' ^ m := by
          field_simp [hr'_pos.ne']; ring
        have hnn : 0 ≤ (((m : ℝ) + 1) * (‖A2‖ / r')) * r' ^ m := by positivity
        linarith
      linarith
  let s : ℝ := (r' + 1) / 2
  have hs_gt : r' < s := by dsimp [s]; linarith
  have hs_lt1 : s < 1 := by dsimp [s]; linarith
  have hs_pos : 0 < s := by linarith
  let α : ℝ := s / r' - 1
  have hα_pos : 0 < α := by dsimp [α]; rw [sub_pos, one_lt_div hr'_pos]; exact hs_gt
  have hbin1 : ∀ k : ℕ, (k : ℝ) * α ≤ (s / r') ^ k := by
    intro k
    have h1 : 1 + (k : ℝ) * α ≤ (1 + α) ^ k := one_add_mul_le_pow (by linarith) k
    have h1a : 1 + α = s / r' := by dsimp [α]; ring
    rw [h1a] at h1; linarith
  have hbin2 : ∀ k : ℕ, (k : ℝ) ^ 2 * α ^ 2 ≤ 2 * (s / r') ^ k + (k : ℝ) * α ^ 2 := by
    intro k
    have hquad : (k : ℝ) * ((k : ℝ) - 1) / 2 * α ^ 2 ≤ (1 + α) ^ k := by
      induction k with
      | zero => simp
      | succ m ih =>
        have hlin : (m : ℝ) * α ≤ (1 + α) ^ m := by
          have := one_add_mul_le_pow (by linarith : (-2 : ℝ) ≤ α) m; linarith
        push_cast; rw [pow_succ' (1 + α) m]
        have hexp : (1 + α) * (1 + α) ^ m = (1 + α) ^ m + α * (1 + α) ^ m := by ring
        rw [hexp]
        have hstep : ((m : ℝ) + 1) * ((m : ℝ) + 1 - 1) / 2 * α ^ 2 =
            (m : ℝ) * ((m : ℝ) - 1) / 2 * α ^ 2 + α * ((m : ℝ) * α) := by ring
        rw [hstep]
        exact add_le_add ih (mul_le_mul_of_nonneg_left hlin hα_pos.le)
    have h1a : 1 + α = s / r' := by dsimp [α]; ring
    rw [h1a] at hquad
    nlinarith
  let Ctot : ℝ := 1 + (‖A1‖ / r') / α + (‖A2‖ / r' ^ 2) * (2 / α ^ 2 + 1 / α)
  refine ⟨Ctot, s, hs_pos, hs_lt1, fun k => ?_⟩
  have hk1 : (k : ℝ) ≤ (1 / α) * (s / r') ^ k := by
    have := hbin1 k
    have hmul := mul_le_mul_of_nonneg_left this (inv_nonneg.mpr hα_pos.le)
    rw [show α⁻¹ * ((k : ℝ) * α) = (k : ℝ) by field_simp [hα_pos.ne']] at hmul
    linarith [show α⁻¹ * (s / r') ^ k = (1 / α) * (s / r') ^ k by ring]
  have hk2 : (k : ℝ) ^ 2 ≤ (2 / α ^ 2 + 1 / α) * (s / r') ^ k := by
    have h2 := hbin2 k
    have h1 := mul_le_mul_of_nonneg_left hk1 (sq_nonneg α)
    have hsum : (k : ℝ) ^ 2 * α ^ 2 ≤ (2 + α) * (s / r') ^ k := by
      have : (k : ℝ) * α ^ 2 ≤ α * (s / r') ^ k := by
        linarith [show α ^ 2 * ((1 / α) * (s / r') ^ k) = α * (s / r') ^ k by field_simp [hα_pos.ne']]
      linarith
    have hmul := mul_le_mul_of_nonneg_left hsum (inv_nonneg.mpr (sq_nonneg α))
    rw [show (α ^ 2)⁻¹ * ((k : ℝ) ^ 2 * α ^ 2) = (k : ℝ) ^ 2 by field_simp [hα_pos.ne']] at hmul
    linarith [show (α ^ 2)⁻¹ * ((2 + α) * (s / r') ^ k) = (2 / α ^ 2 + 1 / α) * (s / r') ^ k by
      field_simp [hα_pos.ne']]
  have h1_le : (1 : ℝ) ≤ (s / r') ^ k :=
    one_le_pow₀ (by rw [one_le_div hr'_pos]; exact hs_gt.le)
  have hpoly : 1 + (k : ℝ) * (‖A1‖ / r') + (k : ℝ) ^ 2 * (‖A2‖ / r' ^ 2) ≤ Ctot * (s / r') ^ k := by
    have t1 := mul_le_mul_of_nonneg_right hk1 (div_nonneg (norm_nonneg A1) hr'_pos.le)
    have t2 := mul_le_mul_of_nonneg_right hk2 (div_nonneg (norm_nonneg A2) (sq_nonneg r'))
    dsimp only [Ctot]
    linarith [show (1 / α) * (s / r') ^ k * (‖A1‖ / r') = ((‖A1‖ / r') / α) * (s / r') ^ k by ring,
      show (2 / α ^ 2 + 1 / α) * (s / r') ^ k * (‖A2‖ / r' ^ 2) =
        ((‖A2‖ / r' ^ 2) * (2 / α ^ 2 + 1 / α)) * (s / r') ^ k by ring]
  have hmul := mul_le_mul_of_nonneg_right hpoly (pow_nonneg hr'_pos.le k)
  have hsr : Ctot * (s / r') ^ k * r' ^ k = Ctot * s ^ k := by
    rw [mul_assoc, ← mul_pow, div_mul_cancel₀ _ hr'_pos.ne']
  exact (hpow_T k).trans (hmul.trans_eq hsr)

/-- Exact spectral-radius equivalence (`thm:joint-energy-phase-bridge`):
for any entrywise nonnegative `3 × 3` matrix `M`, positive weights `ω` with
`weightedRowGain M ω < 1` exist if and only if `spectralRadius ℂ (complexMatCLM M) < 1`. -/
theorem small_gain_weight_iff_spectralRadius_lt_one
    (M : Matrix (Fin 3) (Fin 3) ℝ) (hM : ∀ r j, 0 ≤ M r j) :
    (∃ ω : Fin 3 → ℝ, (∀ r, 0 < ω r) ∧ weightedRowGain M ω < 1) ↔
      spectralRadius ℂ (complexMatCLM M) < 1 := by
  have hMk_nonneg : ∀ (k : ℕ) (r j : Fin 3), 0 ≤ (M ^ k) r j := by
    intro k
    induction k with
    | zero => intro r j; simp only [pow_zero, Matrix.one_apply]; split_ifs <;> norm_num
    | succ m ih =>
      intro r j; rw [pow_succ, Matrix.mul_apply]
      exact Finset.sum_nonneg fun l _ => mul_nonneg (ih r l) (hM l j)
  constructor
  · rintro ⟨ω, hω, hQ⟩
    set Q := weightedRowGain M ω
    have hQ0 : 0 ≤ Q := weightedRowGain_nonneg hM hω
    have hrow_pow : ∀ (k : ℕ) (r : Fin 3), ∑ j : Fin 3, (ω r / ω j) * (M ^ k) r j ≤ Q ^ k := by
      intro k
      induction k with
      | zero =>
        intro r; rw [pow_zero, pow_zero]
        have : ∑ j : Fin 3, (ω r / ω j) * (1 : Matrix (Fin 3) (Fin 3) ℝ) r j = 1 := by
          rw [Finset.sum_eq_single r]
          · simp [div_self (hω r).ne']
          · intro j _ hj; simp [Ne.symm hj]
          · intro h; exact absurd (Finset.mem_univ r) h
        rw [this]
      | succ m ih =>
        intro r
        calc
          ∑ j : Fin 3, (ω r / ω j) * (M ^ (m + 1)) r j
              = ∑ j : Fin 3, (ω r / ω j) * ∑ l : Fin 3, M r l * (M ^ m) l j := by
                refine Finset.sum_congr rfl fun j _ => ?_; rw [pow_succ', Matrix.mul_apply]
          _ = ∑ l : Fin 3, ((ω r / ω l) * M r l) * ∑ j : Fin 3, (ω l / ω j) * (M ^ m) l j := by
                simp_rw [Finset.mul_sum]; rw [Finset.sum_comm]
                refine Finset.sum_congr rfl fun l _ => Finset.sum_congr rfl fun j _ => ?_
                field_simp [(hω l).ne', (hω j).ne']
          _ ≤ ∑ l : Fin 3, ((ω r / ω l) * M r l) * Q ^ m :=
                Finset.sum_le_sum fun l _ => mul_le_mul_of_nonneg_left (ih l)
                  (mul_nonneg (div_nonneg (hω r).le (hω l).le) (hM r l))
          _ = (∑ l : Fin 3, (ω r / ω l) * M r l) * Q ^ m := (Finset.sum_mul _ _ _).symm
          _ ≤ Q * Q ^ m := mul_le_mul_of_nonneg_right (weightedRowGain_ge M ω r) (pow_nonneg hQ0 m)
          _ = Q ^ (m + 1) := (pow_succ' Q m).symm
    let C : ℝ := ∑ r : Fin 3, ∑ j : Fin 3, ω j / ω r
    have hnorm_pow : ∀ k : ℕ, ‖(complexMatCLM M) ^ k‖ ≤ C * Q ^ k := by
      intro k
      rw [complexMatCLM_pow]
      refine (norm_complexMatCLM_le (M ^ k)).trans ?_
      have hCeq : C * Q ^ k = ∑ r : Fin 3, ∑ j : Fin 3, (ω j / ω r) * Q ^ k := by
        dsimp only [C]; simp_rw [Finset.sum_mul]
      rw [hCeq]
      refine Finset.sum_le_sum fun r _ => Finset.sum_le_sum fun j _ => ?_
      rw [abs_of_nonneg (hMk_nonneg k r j)]
      have h1 : (ω r / ω j) * (M ^ k) r j ≤ Q ^ k :=
        (Finset.single_le_sum (fun l _ => mul_nonneg (div_nonneg (hω r).le (hω l).le)
          (hMk_nonneg k r l)) (Finset.mem_univ j)).trans (hrow_pow k r)
      have hmul := mul_le_mul_of_nonneg_left h1 (div_nonneg (hω j).le (hω r).le)
      have hcancel : (ω j / ω r) * ((ω r / ω j) * (M ^ k) r j) = (M ^ k) r j := by
        field_simp [(hω r).ne', (hω j).ne']
      linarith
    have htend : Tendsto (fun k : ℕ => C * Q ^ k) atTop (𝓝 0) := by
      simpa using (tendsto_pow_atTop_nhds_zero_of_lt_one hQ0 hQ).const_mul C
    obtain ⟨K, hK⟩ := Filter.eventually_atTop.mp (htend.eventually (Iio_mem_nhds zero_lt_one))
    have hnorm_lt1 : ‖(complexMatCLM M) ^ (K + 1)‖ < 1 :=
      lt_of_le_of_lt (hnorm_pow (K + 1)) (hK (K + 1) (Nat.le_succ K))
    have hnn_lt1 : (‖(complexMatCLM M) ^ (K + 1)‖₊ : ℝ≥0∞) < 1 := by
      rw [← ENNReal.coe_one, ENNReal.coe_lt_coe]; exact hnorm_lt1
    have h1_le : (‖(1 : (Fin 3 → ℂ) →L[ℂ] (Fin 3 → ℂ))‖₊ : ℝ≥0∞) ≤ 1 := by
      rw [← ENNReal.coe_one, ENNReal.coe_le_coe]
      exact ContinuousLinearMap.norm_id_le
    have hexp_pos : 0 < (1 / ((K : ℝ) + 1)) := by positivity
    have hpow_lt : ((‖(complexMatCLM M) ^ (K + 1)‖₊ : ℝ≥0∞) ^ (1 / ((K : ℝ) + 1))) < 1 := by
      simpa using ENNReal.rpow_lt_rpow hnn_lt1 hexp_pos
    have h1_pow : ((‖(1 : (Fin 3 → ℂ) →L[ℂ] (Fin 3 → ℂ))‖₊ : ℝ≥0∞) ^ (1 / ((K : ℝ) + 1))) ≤ 1 := by
      simpa using ENNReal.rpow_le_rpow h1_le hexp_pos.le
    have hspec_le := spectrum.spectralRadius_le_pow_nnnorm_pow_one_div ℂ (complexMatCLM M) K
    have hprod_lt :
        (‖(complexMatCLM M) ^ (K + 1)‖₊ : ℝ≥0∞) ^ (1 / ((K : ℝ) + 1)) *
          (‖(1 : (Fin 3 → ℂ) →L[ℂ] (Fin 3 → ℂ))‖₊ : ℝ≥0∞) ^ (1 / ((K : ℝ) + 1)) < 1 := by
      calc
        _ ≤ (‖(complexMatCLM M) ^ (K + 1)‖₊ : ℝ≥0∞) ^ (1 / ((K : ℝ) + 1)) * 1 :=
            mul_le_mul_left' h1_pow _
        _ = (‖(complexMatCLM M) ^ (K + 1)‖₊ : ℝ≥0∞) ^ (1 / ((K : ℝ) + 1)) := mul_one _
        _ < 1 := hpow_lt
    exact lt_of_le_of_lt hspec_le hprod_lt
  · intro hρ
    refine (small_gain_weight_iff_neumann M hM).mpr ?_
    let MC : Matrix (Fin 3) (Fin 3) ℂ := M.map (algebraMap ℝ ℂ)
    obtain ⟨lam1, lam2, lam3, hMC_charpoly⟩ := real_cubic_charpoly_splits M
    have hroot_lt : ∀ z : ℂ, MC.charpoly.eval z = 0 → ‖z‖ < 1 := by
      intro z hz
      have hdet : (Matrix.scalar (Fin 3) z - MC).det = 0 := by
        rw [← Matrix.eval_charpoly MC z, hz]
      have hmem : z ∈ spectrum ℂ (complexMatCLM M) := by
        intro hunit
        rcases hunit with ⟨u, hu⟩
        let B : Matrix (Fin 3) (Fin 3) ℂ := fun r j => (u.inv (Pi.single j (1 : ℂ))) r
        have hmul : (Matrix.scalar (Fin 3) z - MC) * B = 1 := by
          ext r j
          have hcomp : ((u : (Fin 3 → ℂ) →L[ℂ] (Fin 3 → ℂ)) (u.inv (Pi.single j (1 : ℂ)))) r =
              (Pi.single j (1 : ℂ) : Fin 3 → ℂ) r := by
            have hmul_id : (u : (Fin 3 → ℂ) →L[ℂ] (Fin 3 → ℂ)) * u.inv = 1 := u.val_inv
            have := congrArg (fun (S : (Fin 3 → ℂ) →L[ℂ] (Fin 3 → ℂ)) => S (Pi.single j (1 : ℂ)) r)
              hmul_id
            simpa only [ContinuousLinearMap.mul_apply, ContinuousLinearMap.one_apply] using this
          rw [hu] at hcomp
          have hlhs : ((algebraMap ℂ ((Fin 3 → ℂ) →L[ℂ] (Fin 3 → ℂ)) z - complexMatCLM M)
              (u.inv (Pi.single j (1 : ℂ)))) r =
              ((Matrix.scalar (Fin 3) z - MC) * B) r j := by
            have hMC_entry : ∀ a b : Fin 3, MC a b = (M a b : ℂ) := fun _ _ => rfl
            simp only [ContinuousLinearMap.sub_apply, Algebra.algebraMap_eq_smul_one,
              ContinuousLinearMap.smul_apply, ContinuousLinearMap.one_apply, Pi.sub_apply,
              Pi.smul_apply, smul_eq_mul, complexMatCLM, LinearMap.coe_toContinuousLinearMap',
              LinearMap.coe_mk, AddHom.coe_mk, Matrix.mul_apply, Matrix.sub_apply,
              Matrix.scalar_apply, Matrix.diagonal_apply, hMC_entry, B]
            simp_rw [sub_mul, ite_mul, zero_mul]
            rw [Finset.sum_sub_distrib]
            congr 1
            rw [Finset.sum_eq_single r]
            · simp
            · intro l _ hl; simp [Ne.symm hl]
            · intro h; exact absurd (Finset.mem_univ r) h
          rw [← hlhs, hcomp, Matrix.one_apply, Pi.single_apply]
        have hdet1 : ((Matrix.scalar (Fin 3) z - MC) * B).det = 1 := by rw [hmul, Matrix.det_one]
        rw [Matrix.det_mul, hdet, zero_mul] at hdet1
        exact zero_ne_one hdet1
      have hle : (‖z‖₊ : ℝ≥0∞) ≤ spectralRadius ℂ (complexMatCLM M) :=
        le_iSup₂ (α := ℝ≥0∞) z hmem
      have hlt : (‖z‖₊ : ℝ≥0∞) < 1 := lt_of_le_of_lt hle hρ
      rw [← ENNReal.coe_one, ENNReal.coe_lt_coe] at hlt
      exact hlt
    have hlam1_lt : ‖lam1‖ < 1 := hroot_lt lam1 (by rw [hMC_charpoly]; simp)
    have hlam2_lt : ‖lam2‖ < 1 := hroot_lt lam2 (by rw [hMC_charpoly]; simp)
    have hlam3_lt : ‖lam3‖ < 1 := hroot_lt lam3 (by rw [hMC_charpoly]; simp)
    let T : (Fin 3 → ℂ) →L[ℂ] (Fin 3 → ℂ) := complexMatCLM M
    have hCH_mat : (MC - lam1 • (1 : Matrix (Fin 3) (Fin 3) ℂ)) *
        (MC - lam2 • (1 : Matrix (Fin 3) (Fin 3) ℂ)) *
        (MC - lam3 • (1 : Matrix (Fin 3) (Fin 3) ℂ)) = 0 := by
      have h := Matrix.aeval_self_charpoly MC
      rw [hMC_charpoly] at h
      simpa [map_mul, map_sub, Polynomial.aeval_X, Polynomial.aeval_C,
        Algebra.algebraMap_eq_smul_one] using h
    have htoCLM : ∀ A B : Matrix (Fin 3) (Fin 3) ℂ,
        let fA : (Fin 3 → ℂ) →L[ℂ] (Fin 3 → ℂ) := LinearMap.toContinuousLinearMap
          { toFun := fun x r => ∑ j : Fin 3, A r j * x j
            map_add' := fun x y => by funext r; simp only [Pi.add_apply, mul_add, Finset.sum_add_distrib]
            map_smul' := fun c x => by
              funext r; simp only [Pi.smul_apply, smul_eq_mul, RingHom.id_apply, Finset.mul_sum]
              refine Finset.sum_congr rfl fun j _ => by ring }
        let fB : (Fin 3 → ℂ) →L[ℂ] (Fin 3 → ℂ) := LinearMap.toContinuousLinearMap
          { toFun := fun x r => ∑ j : Fin 3, B r j * x j
            map_add' := fun x y => by funext r; simp only [Pi.add_apply, mul_add, Finset.sum_add_distrib]
            map_smul' := fun c x => by
              funext r; simp only [Pi.smul_apply, smul_eq_mul, RingHom.id_apply, Finset.mul_sum]
              refine Finset.sum_congr rfl fun j _ => by ring }
        fA * fB = LinearMap.toContinuousLinearMap
          { toFun := fun x r => ∑ j : Fin 3, (A * B) r j * x j
            map_add' := fun x y => by funext r; simp only [Pi.add_apply, mul_add, Finset.sum_add_distrib]
            map_smul' := fun c x => by
              funext r; simp only [Pi.smul_apply, smul_eq_mul, RingHom.id_apply, Finset.mul_sum]
              refine Finset.sum_congr rfl fun j _ => by ring } := by
      intro A B
      ext x r
      simp only [ContinuousLinearMap.mul_apply, LinearMap.coe_toContinuousLinearMap',
        LinearMap.coe_mk, AddHom.coe_mk, Matrix.mul_apply, Finset.sum_mul, Finset.mul_sum]
      rw [Finset.sum_comm]
      refine Finset.sum_congr rfl fun j _ => Finset.sum_congr rfl fun l _ => by ring
    have hshift : ∀ z : ℂ, T - z • (1 : (Fin 3 → ℂ) →L[ℂ] (Fin 3 → ℂ)) =
        LinearMap.toContinuousLinearMap
          { toFun := fun x r => ∑ j : Fin 3, (MC - z • (1 : Matrix (Fin 3) (Fin 3) ℂ)) r j * x j
            map_add' := fun x y => by funext r; simp only [Pi.add_apply, mul_add, Finset.sum_add_distrib]
            map_smul' := fun c x => by
              funext r; simp only [Pi.smul_apply, smul_eq_mul, RingHom.id_apply, Finset.mul_sum]
              refine Finset.sum_congr rfl fun j _ => by ring } := by
      intro z
      ext x r
      have hMC_entry : ∀ a b : Fin 3, MC a b = (M a b : ℂ) := fun _ _ => rfl
      simp only [ContinuousLinearMap.sub_apply, ContinuousLinearMap.smul_apply,
        ContinuousLinearMap.one_apply, Pi.sub_apply, Pi.smul_apply, smul_eq_mul,
        T, complexMatCLM, LinearMap.coe_toContinuousLinearMap', LinearMap.coe_mk, AddHom.coe_mk,
        Matrix.sub_apply, Matrix.smul_apply, Matrix.one_apply, hMC_entry, sub_mul,
        Finset.sum_sub_distrib]
      congr 1
      rw [Finset.sum_eq_single r]
      · simp
      · intro j _ hj; simp [Ne.symm hj]
      · intro h; exact absurd (Finset.mem_univ r) h
    have hCH : (T - lam1 • 1) * (T - lam2 • 1) * (T - lam3 • 1) = 0 := by
      rw [hshift lam1, hshift lam2, hshift lam3, htoCLM, htoCLM, hCH_mat]
      ext x r; simp
    obtain ⟨Ctot, s, hs_pos, hs_lt1, hdom_T⟩ :=
      clm_pow_geometric_of_cubic_roots hlam1_lt hlam2_lt hlam3_lt hCH
    intro r₀ j₀
    refine Summable.of_nonneg_of_le (fun k => hMk_nonneg k r₀ j₀) (fun k => ?_)
      ((summable_geometric_of_lt_one hs_pos.le hs_lt1).mul_left Ctot)
    calc
      (M ^ k) r₀ j₀ ≤ |(M ^ k) r₀ j₀| := le_abs_self _
      _ ≤ ‖complexMatCLM (M ^ k)‖ := entry_le_norm_complexMatCLM (M ^ k) r₀ j₀
      _ = ‖T ^ k‖ := by rw [complexMatCLM_pow]
      _ ≤ Ctot * s ^ k := hdom_T k

/-! ## Section 3: Exact Cell-Average Isometry `J_N`, Adjoint `J_N†`, and `L²([0,1])` Estimates -/

/-- Normalized discrete `ℓ²` norm `√(N⁻¹ ∑ v_i²)` on `Fin N → ℝ`. -/
def discNorm {N : ℕ} (v : Fin N → ℝ) : ℝ :=
  Real.sqrt ((N : ℝ)⁻¹ * ∑ i : Fin N, (v i) ^ 2)

theorem discNorm_nonneg {N : ℕ} (v : Fin N → ℝ) : 0 ≤ discNorm v := Real.sqrt_nonneg _

theorem discNorm_sq {N : ℕ} (v : Fin N → ℝ) :
    (discNorm v) ^ 2 = (N : ℝ)⁻¹ * ∑ i : Fin N, (v i) ^ 2 :=
  Real.sq_sqrt (mul_nonneg (inv_nonneg.mpr (Nat.cast_nonneg N))
    (Finset.sum_nonneg fun _ _ => sq_nonneg _))

theorem discNorm_sub_le_of_pointwise {N : ℕ} (hN : 0 < N) (v : Fin N → ℝ) {B : ℝ} (hB : 0 ≤ B)
    (hv : ∀ i : Fin N, |v i| ≤ B) :
    discNorm v ≤ B := by
  suffices hsq : (discNorm v) ^ 2 ≤ B ^ 2 by nlinarith [discNorm_nonneg v]
  rw [discNorm_sq]
  have hsum : ∑ i : Fin N, (v i) ^ 2 ≤ ∑ _i : Fin N, B ^ 2 := by
    refine Finset.sum_le_sum fun i _ => ?_
    rw [← sq_abs]; exact pow_le_pow_left₀ (abs_nonneg _) (hv i) 2
  have hconst : ∑ _i : Fin N, B ^ 2 = (N : ℝ) * B ^ 2 := by simp
  have hNpos : (0 : ℝ) < N := Nat.cast_pos.mpr hN
  have hmul := mul_le_mul_of_nonneg_left (hsum.trans_eq hconst) (inv_nonneg.mpr hNpos.le)
  have hcancel : (N : ℝ)⁻¹ * ((N : ℝ) * B ^ 2) = B ^ 2 := by field_simp [hNpos.ne']
  linarith

/-- Discrete Cauchy–Schwarz: `N⁻¹ ∑ |v_i| ≤ discNorm v`. -/
theorem disc_l1_le_l2 {N : ℕ} (hN : 0 < N) (v : Fin N → ℝ) :
    (N : ℝ)⁻¹ * ∑ i : Fin N, |v i| ≤ discNorm v := by
  have hNpos : (0 : ℝ) < N := Nat.cast_pos.mpr hN
  suffices hsq : ((N : ℝ)⁻¹ * ∑ i : Fin N, |v i|) ^ 2 ≤ (discNorm v) ^ 2 by
    have hsum0 : 0 ≤ ∑ i : Fin N, |v i| := Finset.sum_nonneg fun i _ => abs_nonneg (v i)
    nlinarith [discNorm_nonneg v, mul_nonneg (inv_nonneg.mpr hNpos.le) hsum0]
  rw [discNorm_sq]
  have hcs : (∑ i : Fin N, |v i| * 1) ^ 2 ≤ (∑ i : Fin N, |v i| ^ 2) * (∑ _i : Fin N, (1 : ℝ) ^ 2) :=
    Finset.sum_mul_sq_le_sq_mul_sq Finset.univ (fun i => |v i|) (fun _ => (1 : ℝ))
  simp only [mul_one, sq_abs, one_pow, Finset.sum_const, Finset.card_univ, Fintype.card_fin,
    nsmul_eq_mul] at hcs
  have hcalc : ((N : ℝ)⁻¹ * ∑ i : Fin N, |v i|) ^ 2 =
      ((N : ℝ)⁻¹ ^ 2) * (∑ i : Fin N, |v i|) ^ 2 := by ring
  rw [hcalc]
  have hmul := mul_le_mul_of_nonneg_left hcs (sq_nonneg (N : ℝ)⁻¹)
  have hrhs : (N : ℝ)⁻¹ ^ 2 * ((∑ i : Fin N, v i ^ 2) * (N : ℝ)) =
      (N : ℝ)⁻¹ * ∑ i : Fin N, v i ^ 2 := by field_simp [hNpos.ne']
  linarith

theorem discNorm_add_le {N : ℕ} (hN : 0 < N) (u v : Fin N → ℝ) :
    discNorm (fun i => u i + v i) ≤ discNorm u + discNorm v := by
  have hNpos : (0 : ℝ) < N := Nat.cast_pos.mpr hN
  suffices hsq : (discNorm (fun i => u i + v i)) ^ 2 ≤ (discNorm u + discNorm v) ^ 2 by
    nlinarith [discNorm_nonneg (fun i => u i + v i), discNorm_nonneg u, discNorm_nonneg v]
  rw [discNorm_sq, add_sq, discNorm_sq, discNorm_sq]
  have hexp : ∑ i : Fin N, (u i + v i) ^ 2 =
      (∑ i : Fin N, (u i) ^ 2) + 2 * (∑ i : Fin N, u i * v i) + ∑ i : Fin N, (v i) ^ 2 := by
    have h1 : ∀ i : Fin N, (u i + v i) ^ 2 = u i ^ 2 + 2 * (u i * v i) + v i ^ 2 := fun i => by ring
    simp_rw [h1, Finset.sum_add_distrib, ← Finset.mul_sum]
  have hcs := Finset.sum_mul_sq_le_sq_mul_sq Finset.univ u v
  have hprod : (N : ℝ)⁻¹ * ∑ i : Fin N, u i * v i ≤ discNorm u * discNorm v := by
    have hsq' : ((N : ℝ)⁻¹ * ∑ i : Fin N, u i * v i) ^ 2 ≤ (discNorm u * discNorm v) ^ 2 := by
      rw [mul_pow, mul_pow, discNorm_sq u, discNorm_sq v]
      have hmul := mul_le_mul_of_nonneg_left hcs (sq_nonneg (N : ℝ)⁻¹)
      linarith [show (N : ℝ)⁻¹ ^ 2 * ((∑ i, u i ^ 2) * ∑ i, v i ^ 2) =
        ((N : ℝ)⁻¹ * ∑ i, u i ^ 2) * ((N : ℝ)⁻¹ * ∑ i, v i ^ 2) by ring]
    nlinarith [mul_nonneg (discNorm_nonneg u) (discNorm_nonneg v)]
  rw [hexp, mul_add, mul_add]
  linarith

theorem discNorm_const {N : ℕ} (hN : 0 < N) {c : ℝ} (hc : 0 ≤ c) :
    discNorm (fun _ : Fin N => c) = c := by
  have hNpos : (0 : ℝ) < N := Nat.cast_pos.mpr hN
  suffices hsq : (discNorm (fun _ : Fin N => c)) ^ 2 = c ^ 2 by
    nlinarith [discNorm_nonneg (fun _ : Fin N => c)]
  rw [discNorm_sq]
  simp only [Finset.sum_const, Finset.card_univ, Fintype.card_fin, nsmul_eq_mul]
  field_simp [hNpos.ne']

theorem discNorm_scale_abs {N : ℕ} {α : ℝ} (hα : 0 ≤ α) (w : Fin N → ℝ) :
    discNorm (fun i => α * |w i|) = α * discNorm w := by
  suffices hsq : (discNorm (fun i => α * |w i|)) ^ 2 = (α * discNorm w) ^ 2 by
    nlinarith [discNorm_nonneg (fun i => α * |w i|), mul_nonneg hα (discNorm_nonneg w)]
  rw [discNorm_sq, mul_pow, discNorm_sq]
  simp_rw [mul_pow, sq_abs, ← Finset.mul_sum]; ring

theorem discNorm_mono_abs {N : ℕ} {u v : Fin N → ℝ} (h : ∀ i, |u i| ≤ v i) :
    discNorm u ≤ discNorm v := by
  suffices hsq : (discNorm u) ^ 2 ≤ (discNorm v) ^ 2 by
    nlinarith [discNorm_nonneg u, discNorm_nonneg v]
  rw [discNorm_sq, discNorm_sq]
  refine mul_le_mul_of_nonneg_left (Finset.sum_le_sum fun i _ => ?_)
    (inv_nonneg.mpr (Nat.cast_nonneg N))
  rw [← sq_abs]
  exact pow_le_pow_left₀ (abs_nonneg _) (h i) 2

private theorem l2_integrable (g : L2) : Integrable g μ :=
  (Lp.memLp g).integrable one_le_two

private theorem integrableOn_const_Ioc (a b c : ℝ) :
    IntegrableOn (fun _ : ℝ => c) (Set.Ioc a b) volume :=
  integrableOn_const (hs := by rw [Real.volume_Ioc]; exact ENNReal.ofReal_ne_top)

/-- Cell index `cellIdx N s : Fin N` mapping `[i/N, (i+1)/N)` to `i` (and `1` to `N - 1`). -/
def cellIdx {N : ℕ} (hN : 0 < N) (s : ℝ) : Fin N :=
  ⟨min (N - 1) (Nat.floor ((N : ℝ) * s)), by omega⟩

/-- Cell midpoint `m_i = (i + 1/2) / N`. -/
def cellMid (N : ℕ) (i : Fin N) : ℝ := ((i.val : ℝ) + 1 / 2) / (N : ℝ)

theorem cellMid_mem_Icc {N : ℕ} (hN : 0 < N) (i : Fin N) :
    0 ≤ cellMid N i ∧ cellMid N i ≤ 1 := by
  have hNpos : (0 : ℝ) < N := Nat.cast_pos.mpr hN
  have hi_le : (i.val : ℝ) + 1 ≤ N := by exact_mod_cast i.isLt
  unfold cellMid
  constructor
  · positivity
  · rw [div_le_one hNpos]; linarith

theorem cellIdx_eq_of_mem_Ioo {N : ℕ} (hN : 0 < N) (i : Fin N) {s : ℝ}
    (hs1 : (i.val : ℝ) / (N : ℝ) ≤ s) (hs2 : s < ((i.val + 1 : ℕ) : ℝ) / (N : ℝ)) :
    cellIdx hN s = i := by
  have hNpos : (0 : ℝ) < N := Nat.cast_pos.mpr hN
  have hlo : (i.val : ℝ) ≤ (N : ℝ) * s := by
    have := mul_le_mul_of_nonneg_left hs1 hNpos.le
    rwa [mul_div_cancel₀ _ hNpos.ne'] at this
  have hhi : (N : ℝ) * s < ((i.val + 1 : ℕ) : ℝ) := by
    have := mul_lt_mul_of_pos_left hs2 hNpos
    rwa [mul_div_cancel₀ _ hNpos.ne'] at this
  have hfl : Nat.floor ((N : ℝ) * s) = i.val := by
    rw [Nat.floor_eq_iff (le_trans (Nat.cast_nonneg _) hlo)]
    exact ⟨hlo, by simpa using hhi⟩
  ext
  simp [cellIdx, hfl, show i.val ≤ N - 1 by omega]

theorem dist_cellMid_le {N : ℕ} (hN : 0 < N) {s : ℝ} (hs0 : 0 ≤ s) (hs1 : s ≤ 1) :
    |s - cellMid N (cellIdx hN s)| ≤ 1 / (2 * (N : ℝ)) := by
  have hNpos : (0 : ℝ) < N := Nat.cast_pos.mpr hN
  set k := min (N - 1) (Nat.floor ((N : ℝ) * s))
  have hk_le : (k : ℝ) ≤ (N : ℝ) * s := by
    have h1 : k ≤ Nat.floor ((N : ℝ) * s) := min_le_right _ _
    have h2 : ((Nat.floor ((N : ℝ) * s) : ℕ) : ℝ) ≤ (N : ℝ) * s :=
      Nat.floor_le (mul_nonneg hNpos.le hs0)
    exact le_trans (by exact_mod_cast h1) h2
  have hk_hi : (N : ℝ) * s ≤ (k : ℝ) + 1 := by
    by_cases hlt : Nat.floor ((N : ℝ) * s) < N
    · have hkeq : k = Nat.floor ((N : ℝ) * s) := min_eq_right (by omega)
      rw [hkeq]
      exact (Nat.lt_floor_add_one _).le
    · have hkeq : k = N - 1 := min_eq_left (by omega)
      have hcast : ((N - 1 : ℕ) : ℝ) + 1 = (N : ℝ) := by
        have h1 : 1 ≤ N := hN
        rw [Nat.cast_sub h1, Nat.cast_one]; ring
      rw [hkeq, hcast]
      nlinarith
  have hcell : cellMid N (cellIdx hN s) = ((k : ℝ) + 1 / 2) / (N : ℝ) := rfl
  rw [hcell]
  have hdiff : s - ((k : ℝ) + 1 / 2) / (N : ℝ) = ((N : ℝ) * s - (k : ℝ) - 1 / 2) / (N : ℝ) := by
    field_simp [hNpos.ne']; ring
  rw [hdiff, abs_div, abs_of_pos hNpos]
  have habs : |(N : ℝ) * s - (k : ℝ) - 1 / 2| ≤ 1 / 2 := abs_le.mpr ⟨by linarith, by linarith⟩
  calc
    |(N : ℝ) * s - (k : ℝ) - 1 / 2| / (N : ℝ) ≤ (1 / 2) / (N : ℝ) :=
      div_le_div_of_nonneg_right habs hNpos.le
    _ = 1 / (2 * (N : ℝ)) := by ring

/-- Partition of `[0, 1]` integral into `N` equal cells `Ioc (i/N) ((i+1)/N)`. -/
theorem integral_Icc_eq_sum_cells {N : ℕ} (hN : 0 < N) {g : ℝ → ℝ}
    (hg : Integrable g μ) :
    ∫ s, g s ∂μ = ∑ i : Fin N, ∫ s in Set.Ioc ((i.val : ℝ) / (N : ℝ)) (((i.val + 1 : ℕ) : ℝ) / (N : ℝ)), g s := by
  have hNpos : (0 : ℝ) < N := Nat.cast_pos.mpr hN
  have hInt : ∀ k : ℕ, k ≤ N →
      ∫ s in Set.Ioc (0 : ℝ) ((k : ℝ) / (N : ℝ)), g s =
        ∑ i ∈ Finset.range k,
          ∫ s in Set.Ioc ((i : ℝ) / (N : ℝ)) (((i + 1 : ℕ) : ℝ) / (N : ℝ)), g s := by
    intro k
    induction k with
    | zero => intro _; simp
    | succ m ih =>
      intro hm
      rw [Finset.sum_range_succ, ← ih (by omega)]
      have h1 : (0 : ℝ) ≤ (m : ℝ) / (N : ℝ) := by positivity
      have h2 : (m : ℝ) / (N : ℝ) ≤ ((m + 1 : ℕ) : ℝ) / (N : ℝ) := by
        apply div_le_div_of_nonneg_right _ hNpos.le; exact_mod_cast Nat.le_succ m
      have h3 : ((m + 1 : ℕ) : ℝ) / (N : ℝ) ≤ 1 := by
        rw [div_le_one hNpos]; exact_mod_cast hm
      have hint1 : IntegrableOn g (Set.Ioc 0 ((m : ℝ) / (N : ℝ))) volume :=
        IntegrableOn.mono_set hg (Set.Ioc_subset_Icc_self.trans (Set.Icc_subset_Icc le_rfl (h2.trans h3)))
      have hint2 : IntegrableOn g (Set.Ioc ((m : ℝ) / (N : ℝ)) (((m + 1 : ℕ) : ℝ) / (N : ℝ))) volume :=
        IntegrableOn.mono_set hg (Set.Ioc_subset_Icc_self.trans (Set.Icc_subset_Icc h1 h3))
      have hunion : Set.Ioc (0 : ℝ) (((m + 1 : ℕ) : ℝ) / (N : ℝ)) =
          Set.Ioc 0 ((m : ℝ) / (N : ℝ)) ∪ Set.Ioc ((m : ℝ) / (N : ℝ)) (((m + 1 : ℕ) : ℝ) / (N : ℝ)) :=
        (Set.Ioc_union_Ioc_eq_Ioc h1 h2).symm
      rw [hunion, MeasureTheory.setIntegral_union (Set.Ioc_disjoint_Ioc_of_le le_rfl)
        measurableSet_Ioc hint1 hint2]
  have hfull := hInt N le_rfl
  rw [div_self hNpos.ne', ← integral_Icc_eq_integral_Ioc] at hfull
  change ∫ s in Set.Icc (0 : ℝ) 1, g s = _
  rw [hfull]
  exact (Fin.sum_univ_eq_sum_range (fun i =>
    ∫ s in Set.Ioc ((i : ℝ) / (N : ℝ)) (((i + 1 : ℕ) : ℝ) / (N : ℝ)), g s) N).symm

private theorem measurable_cellIdx {N : ℕ} (hN : 0 < N) : Measurable (cellIdx hN) := by
  have hNpos : (0 : ℝ) < N := Nat.cast_pos.mpr hN
  have hsing : ∀ i : Fin N, MeasurableSet (cellIdx hN ⁻¹' {i}) := by
    intro i
    by_cases h0 : i.val = 0
    · by_cases hlast : i.val = N - 1
      · have heq : cellIdx hN ⁻¹' {i} = Set.univ := by
          ext s; simp only [Set.mem_preimage, Set.mem_singleton_iff, Set.mem_univ, iff_true,
            cellIdx, Fin.ext_iff, hlast, h0]; omega
        rw [heq]; exact MeasurableSet.univ
      · have heq : cellIdx hN ⁻¹' {i} = Set.Iio (1 / (N : ℝ)) := by
          ext s; simp only [Set.mem_preimage, Set.mem_singleton_iff, Set.mem_Iio, cellIdx,
            Fin.ext_iff, h0]
          constructor
          · intro h
            have hfl : Nat.floor ((N : ℝ) * s) = 0 := by omega
            have hlt : (N : ℝ) * s < 1 := by
              by_cases hs : 0 ≤ (N : ℝ) * s
              · exact (Nat.floor_eq_zero.mp hfl)
              · linarith
            exact (lt_div_iff₀' hNpos).mpr (by linarith)
          · intro h
            have hlt : (N : ℝ) * s < 1 := by
              have := mul_lt_mul_of_pos_left h hNpos
              rwa [mul_div_cancel₀ _ hNpos.ne'] at this
            have hfl : Nat.floor ((N : ℝ) * s) = 0 := Nat.floor_eq_zero.mpr hlt
            omega
        rw [heq]; exact measurableSet_Iio
    · by_cases hlast : i.val = N - 1
      · have heq : cellIdx hN ⁻¹' {i} = Set.Ici ((i.val : ℝ) / (N : ℝ)) := by
          ext s; simp only [Set.mem_preimage, Set.mem_singleton_iff, Set.mem_Ici, cellIdx,
            Fin.ext_iff, hlast]
          constructor
          · intro h
            have hge : N - 1 ≤ Nat.floor ((N : ℝ) * s) := by omega
            have hns : ((N - 1 : ℕ) : ℝ) ≤ (N : ℝ) * s := by
              have h1 : 0 ≤ (N : ℝ) * s := by
                by_contra hneg; push Not at hneg
                have : Nat.floor ((N : ℝ) * s) = 0 := Nat.floor_eq_zero.mpr (by linarith)
                omega
              exact (Nat.le_floor_iff h1).mp hge
            rw [div_le_iff₀' hNpos]; exact hns
          · intro h
            have hns : ((N - 1 : ℕ) : ℝ) ≤ (N : ℝ) * s := (div_le_iff₀' hNpos).mp h
            have hge : N - 1 ≤ Nat.floor ((N : ℝ) * s) := Nat.le_floor hns
            omega
        rw [heq]; exact measurableSet_Ici
      · have heq : cellIdx hN ⁻¹' {i} =
            Set.Ico ((i.val : ℝ) / (N : ℝ)) (((i.val + 1 : ℕ) : ℝ) / (N : ℝ)) := by
          ext s; simp only [Set.mem_preimage, Set.mem_singleton_iff, Set.mem_Ico, cellIdx,
            Fin.ext_iff]
          constructor
          · intro h
            have hfl : Nat.floor ((N : ℝ) * s) = i.val := by omega
            have h1 : 0 ≤ (N : ℝ) * s := by
              by_contra hneg; push Not at hneg
              have : Nat.floor ((N : ℝ) * s) = 0 := Nat.floor_eq_zero.mpr (by linarith)
              omega
            obtain ⟨hlo, hhi⟩ := (Nat.floor_eq_iff h1).mp hfl
            exact ⟨(div_le_iff₀' hNpos).mpr hlo, (lt_div_iff₀' hNpos).mpr (by push_cast; exact hhi)⟩
          · rintro ⟨hlo, hhi⟩
            have h1 : (i.val : ℝ) ≤ (N : ℝ) * s := (div_le_iff₀' hNpos).mp hlo
            have h2 : (N : ℝ) * s < (i.val : ℝ) + 1 := by
              have := (lt_div_iff₀' hNpos).mp hhi; push_cast at this; exact this
            have hfl : Nat.floor ((N : ℝ) * s) = i.val :=
              (Nat.floor_eq_iff (le_trans (Nat.cast_nonneg _) h1)).mpr ⟨h1, h2⟩
            omega
        rw [heq]; exact measurableSet_Ico
  intro S _
  rw [show S = ⋃ i ∈ S, ({i} : Set (Fin N)) from (Set.biUnion_of_singleton S).symm,
    Set.preimage_iUnion₂]
  exact MeasurableSet.biUnion (Set.to_countable S) fun i _ => hsing i

/-- Piecewise-constant lift `liftFun N v s := v (cellIdx hN s)` and its `L2` element `liftN`. -/
def liftFun {N : ℕ} (hN : 0 < N) (v : Fin N → ℝ) (s : ℝ) : ℝ := v (cellIdx hN s)

theorem liftFun_memLp {N : ℕ} (hN : 0 < N) (v : Fin N → ℝ) :
    MemLp (liftFun hN v) 2 μ := by
  have hmeas : Measurable (liftFun hN v) :=
    (measurable_of_finite v).comp (measurable_cellIdx hN)
  let B : ℝ := ∑ i : Fin N, |v i|
  refine MemLp.of_bound hmeas.aestronglyMeasurable B (Eventually.of_forall fun s => ?_)
  rw [Real.norm_eq_abs]
  exact Finset.single_le_sum (fun i _ => abs_nonneg (v i)) (Finset.mem_univ (cellIdx hN s))

/-- Cell-average isometry `J_N : (Fin N → ℝ) → L2`. -/
def liftN {N : ℕ} (hN : 0 < N) (v : Fin N → ℝ) : L2 :=
  (liftFun_memLp hN v).toLp (liftFun hN v)

theorem liftN_ae {N : ℕ} (hN : 0 < N) (v : Fin N → ℝ) :
    liftN hN v =ᵐ[μ] liftFun hN v :=
  (liftFun_memLp hN v).coeFn_toLp

/-- Integral of any bounded function composed with `liftFun hN v` over `[0, 1]` equals the
normalized discrete average `N⁻¹ ∑_i g (v i)`. -/
theorem integral_comp_liftFun {N : ℕ} (hN : 0 < N) (v : Fin N → ℝ) (φ : ℝ → ℝ) :
    ∫ s, φ (liftFun hN v s) ∂μ = (N : ℝ)⁻¹ * ∑ i : Fin N, φ (v i) := by
  have hNpos : (0 : ℝ) < N := Nat.cast_pos.mpr hN
  have hmeas : Measurable (fun s => φ (liftFun hN v s)) :=
    (measurable_of_finite (fun i => φ (v i))).comp (measurable_cellIdx hN)
  have hint : Integrable (fun s => φ (liftFun hN v s)) μ := by
    refine Integrable.of_bound hmeas.aestronglyMeasurable (∑ i : Fin N, |φ (v i)|)
      (Eventually.of_forall fun s => ?_)
    rw [Real.norm_eq_abs]
    exact Finset.single_le_sum (f := fun i => |φ (v i)|) (fun i _ => abs_nonneg _)
      (Finset.mem_univ (cellIdx hN s))
  rw [integral_Icc_eq_sum_cells hN hint, Finset.mul_sum]
  refine Finset.sum_congr rfl fun i _ => ?_
  have hae : ∀ᵐ s ∂(volume.restrict (Set.Ioc ((i.val : ℝ) / (N : ℝ)) (((i.val + 1 : ℕ) : ℝ) / (N : ℝ)))),
      φ (liftFun hN v s) = φ (v i) := by
    have hne : volume ({(((i.val + 1 : ℕ) : ℝ) / (N : ℝ))} : Set ℝ) = 0 := measure_singleton _
    filter_upwards [ae_restrict_mem measurableSet_Ioc,
      ae_restrict_of_ae (compl_mem_ae_iff.mpr hne)] with s hs hns
    have hlt : s < ((i.val + 1 : ℕ) : ℝ) / (N : ℝ) := lt_of_le_of_ne hs.2 hns
    rw [liftFun, cellIdx_eq_of_mem_Ioo hN i hs.1.le hlt]
  rw [integral_congr_ae hae, setIntegral_const, smul_eq_mul, Real.volume_real_Ioc_of_le]
  · have hlen : ((i.val + 1 : ℕ) : ℝ) / (N : ℝ) - (i.val : ℝ) / (N : ℝ) = (N : ℝ)⁻¹ := by
      push_cast; field_simp [hNpos.ne']; ring
    rw [hlen]
  · apply div_le_div_of_nonneg_right _ hNpos.le; exact_mod_cast Nat.le_succ i.val

theorem integral_comp_cellIdx {N : ℕ} (hN : 0 < N) (φ : Fin N → ℝ) :
    ∫ s, φ (cellIdx hN s) ∂μ = (N : ℝ)⁻¹ * ∑ i : Fin N, φ i := by
  have h := integral_comp_liftFun hN (fun j : Fin N => (j.val : ℝ))
    (fun x => φ ⟨min (N - 1) (Nat.floor x), by omega⟩)
  have hconv : ∀ j : Fin N, (⟨min (N - 1) (Nat.floor (j.val : ℝ)), by omega⟩ : Fin N) = j := by
    intro j; ext; simp [Nat.floor_natCast, show j.val ≤ N - 1 by omega]
  simpa only [liftFun, hconv] using h

/-- Exact isometry property: `‖J_N v‖_{L2} = discNorm v`. -/
theorem norm_liftN {N : ℕ} (hN : 0 < N) (v : Fin N → ℝ) :
    ‖liftN hN v‖ = discNorm v := by
  suffices hsq : ‖liftN hN v‖ ^ 2 = (discNorm v) ^ 2 by
    nlinarith [norm_nonneg (liftN hN v), discNorm_nonneg v]
  rw [← real_inner_self_eq_norm_sq, L2.inner_def, discNorm_sq]
  have hae : (fun s => inner ℝ (liftN hN v s) (liftN hN v s)) =ᵐ[μ]
      fun s => (liftFun hN v s) ^ 2 := by
    filter_upwards [liftN_ae hN v] with s hs
    rw [hs]; simp [sq]
  rw [integral_congr_ae hae]
  exact integral_comp_liftFun hN v (fun x => x ^ 2)

/-- Adjoint cell-average operator `J_N† : L2 → (Fin N → ℝ)`. -/
def projN {N : ℕ} (hN : 0 < N) (f : L2) : Fin N → ℝ :=
  fun i => (N : ℝ) * ∫ s in Set.Ioc ((i.val : ℝ) / (N : ℝ)) (((i.val + 1 : ℕ) : ℝ) / (N : ℝ)), f s

theorem projN_liftN {N : ℕ} (hN : 0 < N) (v : Fin N → ℝ) :
    projN hN (liftN hN v) = v := by
  have hNpos : (0 : ℝ) < N := Nat.cast_pos.mpr hN
  funext i
  unfold projN
  have hsub : Set.Ioc ((i.val : ℝ) / (N : ℝ)) (((i.val + 1 : ℕ) : ℝ) / (N : ℝ)) ⊆ Set.Icc 0 1 := by
    intro s hs
    have h0 : (0 : ℝ) ≤ (i.val : ℝ) / (N : ℝ) := by positivity
    have h1 : ((i.val + 1 : ℕ) : ℝ) / (N : ℝ) ≤ 1 := by
      rw [div_le_one hNpos]; exact_mod_cast i.isLt
    exact ⟨h0.trans hs.1.le, hs.2.trans h1⟩
  have hae_sub : ∀ᵐ s ∂(volume.restrict (Set.Ioc ((i.val : ℝ) / (N : ℝ)) (((i.val + 1 : ℕ) : ℝ) / (N : ℝ)))),
      liftN hN v s = v i := by
    have h1 : ∀ᵐ s ∂(volume.restrict (Set.Ioc ((i.val : ℝ) / (N : ℝ)) (((i.val + 1 : ℕ) : ℝ) / (N : ℝ)))),
        liftN hN v s = liftFun hN v s :=
      ae_restrict_of_ae_restrict_of_subset hsub (liftN_ae hN v)
    have hne : volume ({(((i.val + 1 : ℕ) : ℝ) / (N : ℝ))} : Set ℝ) = 0 := measure_singleton _
    filter_upwards [h1, ae_restrict_mem measurableSet_Ioc,
      ae_restrict_of_ae (compl_mem_ae_iff.mpr hne)] with s hs1 hs hns
    rw [hs1, liftFun, cellIdx_eq_of_mem_Ioo hN i hs.1.le (lt_of_le_of_ne hs.2 hns)]
  rw [integral_congr_ae hae_sub, setIntegral_const, smul_eq_mul, Real.volume_real_Ioc_of_le]
  · have hlen : ((i.val + 1 : ℕ) : ℝ) / (N : ℝ) - (i.val : ℝ) / (N : ℝ) = (N : ℝ)⁻¹ := by
      push_cast; field_simp [hNpos.ne']; ring
    rw [hlen, ← mul_assoc, mul_inv_cancel₀ hNpos.ne', one_mul]
  · apply div_le_div_of_nonneg_right _ hNpos.le; exact_mod_cast Nat.le_succ i.val

/-- Probability-space `L¹ ≤ L²` inequality on `[0, 1]`: `∫ |g| ∂μ ≤ ‖g‖_{L2}`. -/
theorem integral_abs_le_norm (g : L2) : ∫ s, |g s| ∂μ ≤ ‖g‖ := by
  have habs_mem : MemLp (fun s => |g s|) 2 μ := (Lp.memLp g).abs
  let gabs : L2 := habs_mem.toLp (fun s => |g s|)
  have hgabs_norm : ‖gabs‖ = ‖g‖ := by
    rw [Lp.norm_toLp, Lp.norm_def]
    congr 1
    exact eLpNorm_congr_norm_ae (Eventually.of_forall fun s => by simp)
  have h1 : ∫ s, |g s| ∂μ = inner ℝ QICNLean.L2PositiveWitness.one gabs := by
    rw [QICNLean.L2PositiveWitness.mean_is_integral]
    exact integral_congr_ae habs_mem.coeFn_toLp.symm
  rw [h1]
  calc
    inner ℝ QICNLean.L2PositiveWitness.one gabs ≤ |inner ℝ QICNLean.L2PositiveWitness.one gabs| := le_abs_self _
    _ ≤ ‖QICNLean.L2PositiveWitness.one‖ * ‖gabs‖ := abs_real_inner_le_norm _ _
    _ = ‖g‖ := by rw [QICNLean.L2PositiveWitness.norm_one, one_mul, hgabs_norm]

/-- `L²` norm of a bounded `AEStronglyMeasurable` function is bounded by its pointwise sup `B`. -/
theorem norm_toLp_le_of_bound {f : ℝ → ℝ} (hf : MemLp f 2 μ) {B : ℝ} (hB : 0 ≤ B)
    (hbound : ∀ᵐ s ∂μ, |f s| ≤ B) :
    ‖hf.toLp f‖ ≤ B := by
  suffices hsq : ‖hf.toLp f‖ ^ 2 ≤ B ^ 2 by nlinarith [norm_nonneg (hf.toLp f)]
  rw [← real_inner_self_eq_norm_sq, L2.inner_def]
  have hae : (fun s => inner ℝ (hf.toLp f s) (hf.toLp f s)) =ᵐ[μ] fun s => (f s) ^ 2 := by
    filter_upwards [hf.coeFn_toLp] with s hs; rw [hs]; simp [sq]
  rw [integral_congr_ae hae]
  have hint : Integrable (fun s => (f s) ^ 2) μ := by
    have := hf.integrable_sq; simpa [Real.norm_eq_abs, sq_abs] using this
  have hle : ∫ s, (f s) ^ 2 ∂μ ≤ ∫ _s, B ^ 2 ∂μ := by
    refine integral_mono_ae hint (integrable_const _) ?_
    filter_upwards [hbound] with s hs
    rw [← sq_abs]; exact pow_le_pow_left₀ (abs_nonneg _) hs 2
  simpa [measureReal_def] using hle

/-! ## Section 4: Joint Coupled System Parameters, Small-Gain Matrix, Continuum & Discrete Maps -/

/-- Full parameters of the joint coupled energy–phase–coherence system (`Def 11.4`). -/
structure JointBridgeParams where
  κ : ℝ
  ν : ℝ
  E₀ : ℝ
  θ₀ : ℝ
  γe : ℝ
  γφ : ℝ
  βe : ℝ
  βφ : ℝ
  ηφ : ℝ
  hκ : 0 < κ
  hν : 0 < ν
  hE₀ : 0 < E₀
  hθ₀_pos : 0 < θ₀
  hθ₀_lt : θ₀ < Real.pi / 2
  ke : ℝ → ℝ → ℝ
  kφ : ℝ → ℝ → ℝ
  keBound : ℝ
  kφBound : ℝ
  hkeB : 0 ≤ keBound
  hkφB : 0 ≤ kφBound
  hke_bound : ∀ s t, |ke s t| ≤ keBound
  hkφ_bound : ∀ s t, |kφ s t| ≤ kφBound
  Lke : ℝ
  Lkφ : ℝ
  hLke : 0 ≤ Lke
  hLkφ : 0 ≤ Lkφ
  hke_lip : ∀ s s' t t', |ke s t - ke s' t'| ≤ Lke * (|s - s'| + |t - t'|)
  hkφ_lip : ∀ s s' t t', |kφ s t - kφ s' t'| ≤ Lkφ * (|s - s'| + |t - t'|)
  aBias : ℝ → ℝ
  e₀Bias : ℝ → ℝ
  φ₀Bias : ℝ → ℝ
  La : ℝ
  Le₀ : ℝ
  Lφ₀ : ℝ
  hLa : 0 ≤ La
  hLe₀ : 0 ≤ Le₀
  hLφ₀ : 0 ≤ Lφ₀
  ha_lip : ∀ s s', |aBias s - aBias s'| ≤ La * |s - s'|
  he₀_lip : ∀ s s', |e₀Bias s - e₀Bias s'| ≤ Le₀ * |s - s'|
  hφ₀_lip : ∀ s s', |φ₀Bias s - φ₀Bias s'| ≤ Lφ₀ * |s - s'|

/-- Effective gain `q = κ * sec θ₀`. -/
def JointBridgeParams.qGain (P : JointBridgeParams) : ℝ :=
  P.κ * (Real.cos P.θ₀)⁻¹

/-- `3 × 3` small-gain matrix `M` of Theorem `thm:joint-energy-phase-bridge`. -/
def JointBridgeParams.gainMatrix (P : JointBridgeParams) : Matrix (Fin 3) (Fin 3) ℝ :=
  let q := P.qGain
  let me := |P.βe| * P.keBound
  let mφ := |P.βφ| * P.kφBound
  ![![q, 2 * q / P.ν, 2 * q * Real.tan P.θ₀],
    ![me, |P.γe|, 0],
    ![mφ, |P.ηφ| * mφ, |P.γφ|]]

theorem JointBridgeParams.gainMatrix_nonneg (P : JointBridgeParams) (r j : Fin 3) :
    0 ≤ P.gainMatrix r j := by
  have hcos : 0 < Real.cos P.θ₀ :=
    Real.cos_pos_of_mem_Ioo ⟨by linarith [P.hθ₀_pos, Real.pi_pos], P.hθ₀_lt⟩
  have hκ : 0 ≤ P.κ := P.hκ.le
  have htan : 0 ≤ Real.tan P.θ₀ :=
    Real.tan_nonneg_of_nonneg_of_le_pi_div_two P.hθ₀_pos.le P.hθ₀_lt.le
  have hν : 0 ≤ P.ν := P.hν.le
  have hke : 0 ≤ P.keBound := P.hkeB
  have hkφ : 0 ≤ P.kφBound := P.hkφB
  fin_cases r <;> fin_cases j <;> simp [gainMatrix, qGain] <;> positivity

/-- Consistency constant `D_ω` of Theorem `thm:joint-energy-phase-bridge`. -/
def JointBridgeParams.Domega (P : JointBridgeParams) (ω : Fin 3 → ℝ) : ℝ :=
  max (ω 0 * P.La / 2)
    (max (ω 1 * (|P.βe| * P.Lke + P.Le₀ / 2))
      (ω 2 * (|P.βφ| * P.Lkφ * (1 + |P.ηφ| * P.E₀) + P.Lφ₀ / 2)))

/-- Discrete box state `(f, e, φ) ∈ (Fin N → ℝ)³` satisfying the coordinate box bounds. -/
@[ext]
structure DiscBoxState (P : JointBridgeParams) (N : ℕ) where
  f : Fin N → ℝ
  e : Fin N → ℝ
  φ : Fin N → ℝ
  hf : ∀ i, 0 ≤ f i ∧ f i ≤ 1
  he : ∀ i, 0 ≤ e i ∧ e i ≤ P.E₀
  hφ : ∀ i, -(P.θ₀ / 2) ≤ φ i ∧ φ i ≤ P.θ₀ / 2

/-- Weighted discrete max distance `‖X - Y‖_ω` on `DiscBoxState P N`. -/
def discWeightedDist {P : JointBridgeParams} {N : ℕ} (ω : Fin 3 → ℝ)
    (X Y : DiscBoxState P N) : ℝ :=
  max (ω 0 * discNorm (fun i => X.f i - Y.f i))
    (max (ω 1 * discNorm (fun i => X.e i - Y.e i))
      (ω 2 * discNorm (fun i => X.φ i - Y.φ i)))

/-- Discrete `N`-cell midpoint update `T̂_{N, u}` on `DiscBoxState P N`. -/
def discStep (P : JointBridgeParams) {N : ℕ} (_hN : 0 < N) (u : ℝ)
    (X : DiscBoxState P N) : DiscBoxState P N where
  f := fun i =>
    clamp 0 1 (P.κ * ((N : ℝ)⁻¹ * ∑ j : Fin N, weightVal P.ν (X.e i) (X.e j) (X.φ i) (X.φ j) * X.f j) +
      P.aBias (cellMid N i) + u)
  e := fun i =>
    clamp 0 P.E₀ (P.γe * X.e i +
      P.βe * ((N : ℝ)⁻¹ * ∑ j : Fin N, P.ke (cellMid N i) (cellMid N j) * X.f j) +
      P.e₀Bias (cellMid N i))
  φ := fun i =>
    clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (P.γφ * X.φ i +
      P.βφ * ((N : ℝ)⁻¹ * ∑ j : Fin N, P.kφ (cellMid N i) (cellMid N j) * (X.f j + P.ηφ * X.e j)) +
      P.φ₀Bias (cellMid N i))
  hf := fun i => clamp_mem_Icc zero_le_one _
  he := fun i => clamp_mem_Icc P.hE₀.le _
  hφ := fun i => clamp_mem_Icc (by linarith [P.hθ₀_pos]) _

private theorem discStep_row0 (P : JointBridgeParams) {N : ℕ} (hN : 0 < N) (u : ℝ)
    (X Y : DiscBoxState P N) :
    discNorm (fun i => (discStep P hN u X).f i - (discStep P hN u Y).f i) ≤
      P.qGain * discNorm (fun i => X.f i - Y.f i) +
      (2 * P.qGain / P.ν) * discNorm (fun i => X.e i - Y.e i) +
      (2 * P.qGain * Real.tan P.θ₀) * discNorm (fun i => X.φ i - Y.φ i) := by
  have hNpos : (0 : ℝ) < N := Nat.cast_pos.mpr hN
  have hcos : 0 < Real.cos P.θ₀ :=
    Real.cos_pos_of_mem_Ioo ⟨by linarith [P.hθ₀_pos, Real.pi_pos], P.hθ₀_lt⟩
  have htan0 : 0 ≤ Real.tan P.θ₀ :=
    Real.tan_nonneg_of_nonneg_of_le_pi_div_two P.hθ₀_pos.le P.hθ₀_lt.le
  have hq0 : 0 ≤ P.qGain := mul_nonneg P.hκ.le (inv_nonneg.mpr hcos.le)
  set df := discNorm (fun i => X.f i - Y.f i)
  set de := discNorm (fun i => X.e i - Y.e i)
  set dφ := discNorm (fun i => X.φ i - Y.φ i)
  have hL1f : (N : ℝ)⁻¹ * ∑ j : Fin N, |X.f j - Y.f j| ≤ df := disc_l1_le_l2 hN _
  have hL1e : (N : ℝ)⁻¹ * ∑ j : Fin N, |X.e j - Y.e j| ≤ de := disc_l1_le_l2 hN _
  have hL1φ : (N : ℝ)⁻¹ * ∑ j : Fin N, |X.φ j - Y.φ j| ≤ dφ := disc_l1_le_l2 hN _
  set c0 : ℝ := P.qGain * df + (P.qGain / P.ν) * de + (P.qGain * Real.tan P.θ₀) * dφ
  set a1 : ℝ := P.qGain / P.ν
  set a2 : ℝ := P.qGain * Real.tan P.θ₀
  have ha1 : 0 ≤ a1 := div_nonneg hq0 P.hν.le
  have ha2 : 0 ≤ a2 := mul_nonneg hq0 htan0
  have hc0 : 0 ≤ c0 :=
    add_nonneg (add_nonneg (mul_nonneg hq0 (discNorm_nonneg _)) (mul_nonneg ha1 (discNorm_nonneg _)))
      (mul_nonneg ha2 (discNorm_nonneg _))
  have hpt : ∀ i : Fin N,
      |(discStep P hN u X).f i - (discStep P hN u Y).f i| ≤
        c0 + a1 * |X.e i - Y.e i| + a2 * |X.φ i - Y.φ i| := by
    intro i
    refine (clamp_lipschitz 0 1 _ _).trans ?_
    have hsub :
        (P.κ * ((N : ℝ)⁻¹ * ∑ j : Fin N, weightVal P.ν (X.e i) (X.e j) (X.φ i) (X.φ j) * X.f j) +
          P.aBias (cellMid N i) + u) -
        (P.κ * ((N : ℝ)⁻¹ * ∑ j : Fin N, weightVal P.ν (Y.e i) (Y.e j) (Y.φ i) (Y.φ j) * Y.f j) +
          P.aBias (cellMid N i) + u) =
        P.κ * ((N : ℝ)⁻¹ * ∑ j : Fin N,
          (weightVal P.ν (X.e i) (X.e j) (X.φ i) (X.φ j) * (X.f j - Y.f j) +
           (weightVal P.ν (X.e i) (X.e j) (X.φ i) (X.φ j) -
             weightVal P.ν (Y.e i) (Y.e j) (Y.φ i) (Y.φ j)) * Y.f j)) := by
      rw [add_sub_add_right_eq_sub, add_sub_add_right_eq_sub, ← mul_sub, ← mul_sub,
        ← Finset.sum_sub_distrib]
      congr 2; refine Finset.sum_congr rfl fun j _ => by ring
    rw [hsub, abs_mul, abs_of_pos P.hκ, abs_mul, abs_of_pos (inv_pos.mpr hNpos)]
    have hsum_le :
        |∑ j : Fin N, (weightVal P.ν (X.e i) (X.e j) (X.φ i) (X.φ j) * (X.f j - Y.f j) +
          (weightVal P.ν (X.e i) (X.e j) (X.φ i) (X.φ j) -
            weightVal P.ν (Y.e i) (Y.e j) (Y.φ i) (Y.φ j)) * Y.f j)| ≤
        ∑ j : Fin N, (Real.cos P.θ₀)⁻¹ *
          (|X.f j - Y.f j| + (|X.e i - Y.e i| + |X.e j - Y.e j|) / P.ν +
            Real.tan P.θ₀ * (|X.φ i - Y.φ i| + |X.φ j - Y.φ j|)) := by
      refine (Finset.abs_sum_le_sum_abs _ _).trans (Finset.sum_le_sum fun j _ => ?_)
      have htri := abs_add_le
        (weightVal P.ν (X.e i) (X.e j) (X.φ i) (X.φ j) * (X.f j - Y.f j))
        ((weightVal P.ν (X.e i) (X.e j) (X.φ i) (X.φ j) -
          weightVal P.ν (Y.e i) (Y.e j) (Y.φ i) (Y.φ j)) * Y.f j)
      rw [abs_mul, abs_mul] at htri
      have hw := weightVal_bounds (e₁ := X.e i) (e₂ := X.e j) P.hν P.hθ₀_pos P.hθ₀_lt
        (abs_le.mpr (X.hφ i)) (abs_le.mpr (X.hφ j))
      have hw_abs : |weightVal P.ν (X.e i) (X.e j) (X.φ i) (X.φ j)| ≤ (Real.cos P.θ₀)⁻¹ := by
        rw [abs_of_pos hw.1]; exact hw.2
      have hwd := weightVal_sub_le (e₁ := X.e i) (e₂ := X.e j) (e₁' := Y.e i) (e₂' := Y.e j)
        (φ₁ := X.φ i) (φ₂ := X.φ j) (φ₁' := Y.φ i) (φ₂' := Y.φ j)
        P.hν P.hθ₀_pos P.hθ₀_lt
        (abs_le.mpr (X.hφ i)) (abs_le.mpr (X.hφ j))
        (abs_le.mpr (Y.hφ i)) (abs_le.mpr (Y.hφ j))
      have hYf : |Y.f j| ≤ 1 := by rw [abs_of_nonneg (Y.hf j).1]; exact (Y.hf j).2
      have ht1 := mul_le_mul_of_nonneg_right hw_abs (abs_nonneg (X.f j - Y.f j))
      have ht2 := mul_le_mul hwd hYf (abs_nonneg _)
        (mul_nonneg (inv_nonneg.mpr hcos.le) (add_nonneg
          (div_nonneg (add_nonneg (abs_nonneg _) (abs_nonneg _)) P.hν.le)
          (mul_nonneg htan0 (add_nonneg (abs_nonneg _) (abs_nonneg _)))))
      linarith
    have havg :
        (N : ℝ)⁻¹ * ∑ j : Fin N,
          (|X.f j - Y.f j| + (|X.e i - Y.e i| + |X.e j - Y.e j|) / P.ν +
            Real.tan P.θ₀ * (|X.φ i - Y.φ i| + |X.φ j - Y.φ j|)) ≤
        df + (|X.e i - Y.e i| + de) / P.ν + Real.tan P.θ₀ * (|X.φ i - Y.φ i| + dφ) := by
      have hconst : ∀ x : ℝ, (N : ℝ)⁻¹ * ∑ _j : Fin N, x = x := fun x => by
        simp only [Finset.sum_const, Finset.card_univ, Fintype.card_fin, nsmul_eq_mul]
        field_simp [hNpos.ne']
      have hsplit :
          (N : ℝ)⁻¹ * ∑ j : Fin N,
            (|X.f j - Y.f j| + (|X.e i - Y.e i| + |X.e j - Y.e j|) / P.ν +
              Real.tan P.θ₀ * (|X.φ i - Y.φ i| + |X.φ j - Y.φ j|)) =
          ((N : ℝ)⁻¹ * ∑ j : Fin N, |X.f j - Y.f j|) +
            (|X.e i - Y.e i| + (N : ℝ)⁻¹ * ∑ j : Fin N, |X.e j - Y.e j|) / P.ν +
            Real.tan P.θ₀ * (|X.φ i - Y.φ i| + (N : ℝ)⁻¹ * ∑ j : Fin N, |X.φ j - Y.φ j|) := by
        simp_rw [Finset.sum_add_distrib, ← Finset.sum_div, ← Finset.mul_sum]
        simp_rw [Finset.sum_add_distrib]
        rw [mul_add, mul_add, mul_div_assoc', mul_add, hconst,
          mul_left_comm (N : ℝ)⁻¹ (Real.tan P.θ₀), mul_add, hconst]
      rw [hsplit]
      have he_div : (|X.e i - Y.e i| + (N : ℝ)⁻¹ * ∑ j : Fin N, |X.e j - Y.e j|) / P.ν ≤
          (|X.e i - Y.e i| + de) / P.ν := div_le_div_of_nonneg_right (by linarith) P.hν.le
      have hφ_mul : Real.tan P.θ₀ * (|X.φ i - Y.φ i| + (N : ℝ)⁻¹ * ∑ j : Fin N, |X.φ j - Y.φ j|) ≤
          Real.tan P.θ₀ * (|X.φ i - Y.φ i| + dφ) :=
        mul_le_mul_of_nonneg_left (by linarith) htan0
      linarith
    have hmul1 : P.κ * ((N : ℝ)⁻¹ * ∑ j : Fin N, (Real.cos P.θ₀)⁻¹ *
          (|X.f j - Y.f j| + (|X.e i - Y.e i| + |X.e j - Y.e j|) / P.ν +
            Real.tan P.θ₀ * (|X.φ i - Y.φ i| + |X.φ j - Y.φ j|))) =
        P.qGain * ((N : ℝ)⁻¹ * ∑ j : Fin N,
          (|X.f j - Y.f j| + (|X.e i - Y.e i| + |X.e j - Y.e j|) / P.ν +
            Real.tan P.θ₀ * (|X.φ i - Y.φ i| + |X.φ j - Y.φ j|))) := by
      rw [← Finset.mul_sum]; dsimp [JointBridgeParams.qGain]; ring
    have hstep := mul_le_mul_of_nonneg_left hsum_le (mul_nonneg P.hκ.le (inv_nonneg.mpr hNpos.le))
    have hstep2 := mul_le_mul_of_nonneg_left havg hq0
    have hgoal_eq : P.qGain * (df + (|X.e i - Y.e i| + de) / P.ν +
        Real.tan P.θ₀ * (|X.φ i - Y.φ i| + dφ)) =
        c0 + a1 * |X.e i - Y.e i| + a2 * |X.φ i - Y.φ i| := by dsimp [c0, a1, a2]; ring
    linarith
  have hnorm_le := discNorm_mono_abs hpt
  have ht12 := discNorm_add_le hN (fun i => c0 + a1 * |X.e i - Y.e i|) (fun i => a2 * |X.φ i - Y.φ i|)
  have ht01 := discNorm_add_le hN (fun _ => c0) (fun i => a1 * |X.e i - Y.e i|)
  rw [discNorm_scale_abs ha2 (fun i => X.φ i - Y.φ i)] at ht12
  rw [discNorm_const hN hc0, discNorm_scale_abs ha1 (fun i => X.e i - Y.e i)] at ht01
  have hsum_eq : c0 + a1 * de + a2 * dφ =
      P.qGain * df + (2 * P.qGain / P.ν) * de + (2 * P.qGain * Real.tan P.θ₀) * dφ := by
    dsimp [c0, a1, a2]; ring
  linarith

private theorem discStep_row1 (P : JointBridgeParams) {N : ℕ} (hN : 0 < N) (u : ℝ)
    (X Y : DiscBoxState P N) :
    discNorm (fun i => (discStep P hN u X).e i - (discStep P hN u Y).e i) ≤
      (|P.βe| * P.keBound) * discNorm (fun i => X.f i - Y.f i) +
      |P.γe| * discNorm (fun i => X.e i - Y.e i) := by
  have hNpos : (0 : ℝ) < N := Nat.cast_pos.mpr hN
  set df := discNorm (fun i => X.f i - Y.f i)
  set de := discNorm (fun i => X.e i - Y.e i)
  have hL1f : (N : ℝ)⁻¹ * ∑ j : Fin N, |X.f j - Y.f j| ≤ df := disc_l1_le_l2 hN _
  have hpt : ∀ i : Fin N,
      |(discStep P hN u X).e i - (discStep P hN u Y).e i| ≤
        (|P.βe| * P.keBound) * df + |P.γe| * |X.e i - Y.e i| := by
    intro i
    refine (clamp_lipschitz 0 P.E₀ _ _).trans ?_
    have hsub :
        (P.γe * X.e i + P.βe * ((N : ℝ)⁻¹ * ∑ j : Fin N, P.ke (cellMid N i) (cellMid N j) * X.f j) +
          P.e₀Bias (cellMid N i)) -
        (P.γe * Y.e i + P.βe * ((N : ℝ)⁻¹ * ∑ j : Fin N, P.ke (cellMid N i) (cellMid N j) * Y.f j) +
          P.e₀Bias (cellMid N i)) =
        P.γe * (X.e i - Y.e i) +
          P.βe * ((N : ℝ)⁻¹ * ∑ j : Fin N, P.ke (cellMid N i) (cellMid N j) * (X.f j - Y.f j)) := by
      rw [add_sub_add_right_eq_sub]
      have : ∑ j : Fin N, P.ke (cellMid N i) (cellMid N j) * (X.f j - Y.f j) =
          (∑ j : Fin N, P.ke (cellMid N i) (cellMid N j) * X.f j) -
          (∑ j : Fin N, P.ke (cellMid N i) (cellMid N j) * Y.f j) := by
        rw [← Finset.sum_sub_distrib]; refine Finset.sum_congr rfl fun j _ => by ring
      rw [this]; ring
    rw [hsub]
    have htri := abs_add_le (P.γe * (X.e i - Y.e i))
      (P.βe * ((N : ℝ)⁻¹ * ∑ j : Fin N, P.ke (cellMid N i) (cellMid N j) * (X.f j - Y.f j)))
    rw [abs_mul, abs_mul, abs_mul, abs_of_pos (inv_pos.mpr hNpos)] at htri
    have hsum_le : |∑ j : Fin N, P.ke (cellMid N i) (cellMid N j) * (X.f j - Y.f j)| ≤
        P.keBound * ∑ j : Fin N, |X.f j - Y.f j| := by
      refine (Finset.abs_sum_le_sum_abs _ _).trans ?_
      rw [Finset.mul_sum]
      refine Finset.sum_le_sum fun j _ => ?_
      rw [abs_mul]
      exact mul_le_mul_of_nonneg_right (P.hke_bound _ _) (abs_nonneg _)
    have hterm2 : |P.βe| * ((N : ℝ)⁻¹ * |∑ j : Fin N, P.ke (cellMid N i) (cellMid N j) * (X.f j - Y.f j)|) ≤
        (|P.βe| * P.keBound) * df := by
      have h1 := mul_le_mul_of_nonneg_left hsum_le (mul_nonneg (abs_nonneg P.βe) (inv_nonneg.mpr hNpos.le))
      have h2 : |P.βe| * ((N : ℝ)⁻¹ * (P.keBound * ∑ j : Fin N, |X.f j - Y.f j|)) =
          (|P.βe| * P.keBound) * ((N : ℝ)⁻¹ * ∑ j : Fin N, |X.f j - Y.f j|) := by ring
      have h3 := mul_le_mul_of_nonneg_left hL1f (mul_nonneg (abs_nonneg P.βe) P.hkeB)
      linarith
    linarith
  have hnorm_le := discNorm_mono_abs hpt
  have ht := discNorm_add_le hN (fun _ => (|P.βe| * P.keBound) * df) (fun i => |P.γe| * |X.e i - Y.e i|)
  rw [discNorm_const hN (mul_nonneg (mul_nonneg (abs_nonneg _) P.hkeB) (discNorm_nonneg _)),
    discNorm_scale_abs (abs_nonneg P.γe) (fun i => X.e i - Y.e i)] at ht
  linarith

private theorem discStep_row2 (P : JointBridgeParams) {N : ℕ} (hN : 0 < N) (u : ℝ)
    (X Y : DiscBoxState P N) :
    discNorm (fun i => (discStep P hN u X).φ i - (discStep P hN u Y).φ i) ≤
      (|P.βφ| * P.kφBound) * discNorm (fun i => X.f i - Y.f i) +
      (|P.ηφ| * (|P.βφ| * P.kφBound)) * discNorm (fun i => X.e i - Y.e i) +
      |P.γφ| * discNorm (fun i => X.φ i - Y.φ i) := by
  have hNpos : (0 : ℝ) < N := Nat.cast_pos.mpr hN
  set df := discNorm (fun i => X.f i - Y.f i)
  set de := discNorm (fun i => X.e i - Y.e i)
  set dφ := discNorm (fun i => X.φ i - Y.φ i)
  have hL1f : (N : ℝ)⁻¹ * ∑ j : Fin N, |X.f j - Y.f j| ≤ df := disc_l1_le_l2 hN _
  have hL1e : (N : ℝ)⁻¹ * ∑ j : Fin N, |X.e j - Y.e j| ≤ de := disc_l1_le_l2 hN _
  set c2 := (|P.βφ| * P.kφBound) * df + (|P.ηφ| * (|P.βφ| * P.kφBound)) * de
  have hc2 : 0 ≤ c2 := add_nonneg
    (mul_nonneg (mul_nonneg (abs_nonneg _) P.hkφB) (discNorm_nonneg _))
    (mul_nonneg (mul_nonneg (abs_nonneg _) (mul_nonneg (abs_nonneg _) P.hkφB)) (discNorm_nonneg _))
  have hpt : ∀ i : Fin N,
      |(discStep P hN u X).φ i - (discStep P hN u Y).φ i| ≤
        c2 + |P.γφ| * |X.φ i - Y.φ i| := by
    intro i
    refine (clamp_lipschitz (-(P.θ₀ / 2)) (P.θ₀ / 2) _ _).trans ?_
    have hsub :
        (P.γφ * X.φ i + P.βφ * ((N : ℝ)⁻¹ * ∑ j : Fin N, P.kφ (cellMid N i) (cellMid N j) *
          (X.f j + P.ηφ * X.e j)) + P.φ₀Bias (cellMid N i)) -
        (P.γφ * Y.φ i + P.βφ * ((N : ℝ)⁻¹ * ∑ j : Fin N, P.kφ (cellMid N i) (cellMid N j) *
          (Y.f j + P.ηφ * Y.e j)) + P.φ₀Bias (cellMid N i)) =
        P.γφ * (X.φ i - Y.φ i) +
          P.βφ * ((N : ℝ)⁻¹ * ∑ j : Fin N, P.kφ (cellMid N i) (cellMid N j) *
            ((X.f j - Y.f j) + P.ηφ * (X.e j - Y.e j))) := by
      rw [add_sub_add_right_eq_sub]
      have : ∑ j : Fin N, P.kφ (cellMid N i) (cellMid N j) * ((X.f j - Y.f j) + P.ηφ * (X.e j - Y.e j)) =
          (∑ j : Fin N, P.kφ (cellMid N i) (cellMid N j) * (X.f j + P.ηφ * X.e j)) -
          (∑ j : Fin N, P.kφ (cellMid N i) (cellMid N j) * (Y.f j + P.ηφ * Y.e j)) := by
        rw [← Finset.sum_sub_distrib]; refine Finset.sum_congr rfl fun j _ => by ring
      rw [this]; ring
    rw [hsub]
    have htri := abs_add_le (P.γφ * (X.φ i - Y.φ i))
      (P.βφ * ((N : ℝ)⁻¹ * ∑ j : Fin N, P.kφ (cellMid N i) (cellMid N j) *
        ((X.f j - Y.f j) + P.ηφ * (X.e j - Y.e j))))
    rw [abs_mul, abs_mul, abs_mul, abs_of_pos (inv_pos.mpr hNpos)] at htri
    have hsum_le : |∑ j : Fin N, P.kφ (cellMid N i) (cellMid N j) *
          ((X.f j - Y.f j) + P.ηφ * (X.e j - Y.e j))| ≤
        P.kφBound * ((∑ j : Fin N, |X.f j - Y.f j|) + |P.ηφ| * ∑ j : Fin N, |X.e j - Y.e j|) := by
      refine (Finset.abs_sum_le_sum_abs _ _).trans ?_
      rw [mul_add, Finset.mul_sum, mul_left_comm P.kφBound |P.ηφ|, Finset.mul_sum,
        Finset.mul_sum, ← Finset.sum_add_distrib]
      refine Finset.sum_le_sum fun j _ => ?_
      rw [abs_mul]
      have htr : |(X.f j - Y.f j) + P.ηφ * (X.e j - Y.e j)| ≤
          |X.f j - Y.f j| + |P.ηφ| * |X.e j - Y.e j| := by
        simpa [abs_mul] using abs_add_le (X.f j - Y.f j) (P.ηφ * (X.e j - Y.e j))
      have h1 := mul_le_mul (P.hkφ_bound (cellMid N i) (cellMid N j)) htr (abs_nonneg _) P.hkφB
      linarith
    have hterm2 : |P.βφ| * ((N : ℝ)⁻¹ * |∑ j : Fin N, P.kφ (cellMid N i) (cellMid N j) *
          ((X.f j - Y.f j) + P.ηφ * (X.e j - Y.e j))|) ≤ c2 := by
      have h1 := mul_le_mul_of_nonneg_left hsum_le (mul_nonneg (abs_nonneg P.βφ) (inv_nonneg.mpr hNpos.le))
      have h2 : |P.βφ| * ((N : ℝ)⁻¹ * (P.kφBound * ((∑ j : Fin N, |X.f j - Y.f j|) +
            |P.ηφ| * ∑ j : Fin N, |X.e j - Y.e j|))) =
          (|P.βφ| * P.kφBound) * ((N : ℝ)⁻¹ * ∑ j : Fin N, |X.f j - Y.f j|) +
          (|P.ηφ| * (|P.βφ| * P.kφBound)) * ((N : ℝ)⁻¹ * ∑ j : Fin N, |X.e j - Y.e j|) := by ring
      have h3 := mul_le_mul_of_nonneg_left hL1f (mul_nonneg (abs_nonneg P.βφ) P.hkφB)
      have h4 := mul_le_mul_of_nonneg_left hL1e
        (mul_nonneg (abs_nonneg P.ηφ) (mul_nonneg (abs_nonneg P.βφ) P.hkφB))
      dsimp [c2]; linarith
    linarith
  have hnorm_le := discNorm_mono_abs hpt
  have ht := discNorm_add_le hN (fun _ => c2) (fun i => |P.γφ| * |X.φ i - Y.φ i|)
  rw [discNorm_const hN hc2, discNorm_scale_abs (abs_nonneg P.γφ) (fun i => X.φ i - Y.φ i)] at ht
  linarith

/-- Discrete `Q`-contraction in weighted max norm (`thm:joint-energy-phase-bridge`, discrete half). -/
theorem discStep_contraction (P : JointBridgeParams) {N : ℕ} (hN : 0 < N) (u : ℝ)
    (ω : Fin 3 → ℝ) (hω : ∀ r, 0 < ω r) (X Y : DiscBoxState P N) :
    discWeightedDist ω (discStep P hN u X) (discStep P hN u Y) ≤
      weightedRowGain P.gainMatrix ω * discWeightedDist ω X Y := by
  have hcos : 0 < Real.cos P.θ₀ :=
    Real.cos_pos_of_mem_Ioo ⟨by linarith [P.hθ₀_pos, Real.pi_pos], P.hθ₀_lt⟩
  have htan0 : 0 ≤ Real.tan P.θ₀ :=
    Real.tan_nonneg_of_nonneg_of_le_pi_div_two P.hθ₀_pos.le P.hθ₀_lt.le
  have hq0 : 0 ≤ P.qGain := mul_nonneg P.hκ.le (inv_nonneg.mpr hcos.le)
  set D := discWeightedDist ω X Y
  set df := discNorm (fun i => X.f i - Y.f i)
  set de := discNorm (fun i => X.e i - Y.e i)
  set dφ := discNorm (fun i => X.φ i - Y.φ i)
  have hDf : ω 0 * df ≤ D := le_max_left _ _
  have hDe : ω 1 * de ≤ D := (le_max_left _ _).trans (le_max_right _ _)
  have hDφ : ω 2 * dφ ≤ D := (le_max_right _ _).trans (le_max_right _ _)
  have hD0 : 0 ≤ D := (mul_nonneg (hω 0).le (discNorm_nonneg _)).trans hDf
  have hrow0 := discStep_row0 P hN u X Y
  have hrow1 := discStep_row1 P hN u X Y
  have hrow2 := discStep_row2 P hN u X Y
  have hcombine : ∀ (r : Fin 3) (v : ℝ) (c0 c1 c2 : ℝ),
      0 ≤ c0 → 0 ≤ c1 → 0 ≤ c2 →
      c0 = P.gainMatrix r 0 → c1 = P.gainMatrix r 1 → c2 = P.gainMatrix r 2 →
      v ≤ c0 * df + c1 * de + c2 * dφ →
      ω r * v ≤ weightedRowGain P.gainMatrix ω * D := by
    intro r v c0 c1 c2 hc0 hc1 hc2 h0 h1 h2 hv
    have hm := mul_le_mul_of_nonneg_left hv (hω r).le
    have hsplit : ω r * (c0 * df + c1 * de + c2 * dφ) =
        (ω r / ω 0 * c0) * (ω 0 * df) + (ω r / ω 1 * c1) * (ω 1 * de) +
          (ω r / ω 2 * c2) * (ω 2 * dφ) := by
      field_simp [(hω 0).ne', (hω 1).ne', (hω 2).ne']
    have hbound :
        (ω r / ω 0 * c0) * (ω 0 * df) + (ω r / ω 1 * c1) * (ω 1 * de) +
          (ω r / ω 2 * c2) * (ω 2 * dφ) ≤
        (∑ j : Fin 3, (ω r / ω j) * P.gainMatrix r j) * D := by
      rw [Fin.sum_univ_three, ← h0, ← h1, ← h2]
      have b0 := mul_le_mul_of_nonneg_left hDf (mul_nonneg (div_nonneg (hω r).le (hω 0).le) hc0)
      have b1 := mul_le_mul_of_nonneg_left hDe (mul_nonneg (div_nonneg (hω r).le (hω 1).le) hc1)
      have b2 := mul_le_mul_of_nonneg_left hDφ (mul_nonneg (div_nonneg (hω r).le (hω 2).le) hc2)
      linarith
    have hQ := mul_le_mul_of_nonneg_right (weightedRowGain_ge P.gainMatrix ω r) hD0
    linarith
  unfold discWeightedDist
  refine max_le ?_ (max_le ?_ ?_)
  · exact hcombine 0 _ P.qGain (2 * P.qGain / P.ν) (2 * P.qGain * Real.tan P.θ₀)
      hq0 (div_nonneg (by linarith) P.hν.le) (mul_nonneg (by linarith) htan0) rfl rfl rfl hrow0
  · exact hcombine 1 _ (|P.βe| * P.keBound) |P.γe| 0
      (mul_nonneg (abs_nonneg _) P.hkeB) (abs_nonneg _) le_rfl rfl rfl rfl (by linarith)
  · exact hcombine 2 _ (|P.βφ| * P.kφBound) (|P.ηφ| * (|P.βφ| * P.kφBound)) |P.γφ|
      (mul_nonneg (abs_nonneg _) P.hkφB)
      (mul_nonneg (abs_nonneg _) (mul_nonneg (abs_nonneg _) P.hkφB))
      (abs_nonneg _) rfl rfl rfl hrow2

/-! ### Continuum Box `D ⊂ L²([0,1])³`, Continuum Contraction, and Mesh Consistency -/

/-- Continuum box state `X = (f, e, φ) ∈ D ⊂ L²([0, 1])³`. -/
@[ext]
structure ContBoxState (P : JointBridgeParams) where
  f : L2
  e : L2
  φ : L2
  hf : ∀ᵐ s ∂μ, 0 ≤ f s ∧ f s ≤ 1
  he : ∀ᵐ s ∂μ, 0 ≤ e s ∧ e s ≤ P.E₀
  hφ : ∀ᵐ s ∂μ, -(P.θ₀ / 2) ≤ φ s ∧ φ s ≤ P.θ₀ / 2

/-- Weighted continuum max distance `‖X - Y‖_ω` on `ContBoxState P`. -/
def contWeightedDist {P : JointBridgeParams} (ω : Fin 3 → ℝ) (X Y : ContBoxState P) : ℝ :=
  max (ω 0 * ‖X.f - Y.f‖) (max (ω 1 * ‖X.e - Y.e‖) (ω 2 * ‖X.φ - Y.φ‖))

/-- Lifting a discrete box state `X̂` into the continuum box via `J_N` in each block. -/
def liftBoxState {P : JointBridgeParams} {N : ℕ} (hN : 0 < N) (X : DiscBoxState P N) :
    ContBoxState P where
  f := liftN hN X.f
  e := liftN hN X.e
  φ := liftN hN X.φ
  hf := by filter_upwards [liftN_ae hN X.f] with s hs; rw [hs]; exact X.hf (cellIdx hN s)
  he := by filter_upwards [liftN_ae hN X.e] with s hs; rw [hs]; exact X.he (cellIdx hN s)
  hφ := by filter_upwards [liftN_ae hN X.φ] with s hs; rw [hs]; exact X.hφ (cellIdx hN s)

/-- Projecting a continuum box state `X` to the discrete box via `J_N†` in each block. -/
def projBoxState {P : JointBridgeParams} {N : ℕ} (hN : 0 < N) (X : ContBoxState P) :
    DiscBoxState P N := by
  have hcell_bound : ∀ (g : L2) (lo hi : ℝ), lo ≤ hi → (∀ᵐ s ∂μ, lo ≤ g s ∧ g s ≤ hi) →
      ∀ i : Fin N, lo ≤ projN hN g i ∧ projN hN g i ≤ hi := by
    intro g lo hi _ hgb i
    have hNpos : (0 : ℝ) < N := Nat.cast_pos.mpr hN
    have hsub : Set.Ioc ((i.val : ℝ) / (N : ℝ)) (((i.val + 1 : ℕ) : ℝ) / (N : ℝ)) ⊆ Set.Icc 0 1 := by
      intro s hs
      have h0 : (0 : ℝ) ≤ (i.val : ℝ) / (N : ℝ) := by positivity
      have h1 : ((i.val + 1 : ℕ) : ℝ) / (N : ℝ) ≤ 1 := by
        rw [div_le_one hNpos]; exact_mod_cast i.isLt
      exact ⟨h0.trans hs.1.le, hs.2.trans h1⟩
    have hg_int : IntegrableOn g (Set.Ioc ((i.val : ℝ) / (N : ℝ)) (((i.val + 1 : ℕ) : ℝ) / (N : ℝ))) volume :=
      IntegrableOn.mono_set (l2_integrable g) hsub
    have hgb_cell := ae_restrict_of_ae_restrict_of_subset hsub hgb
    have hvol : ∫ _s in Set.Ioc ((i.val : ℝ) / (N : ℝ)) (((i.val + 1 : ℕ) : ℝ) / (N : ℝ)), (1 : ℝ) =
        (N : ℝ)⁻¹ := by
      rw [setIntegral_const, smul_eq_mul, mul_one, Real.volume_real_Ioc_of_le]
      · push_cast; field_simp [hNpos.ne']; ring
      · apply div_le_div_of_nonneg_right _ hNpos.le; exact_mod_cast Nat.le_succ i.val
    have hconst_int : ∀ c : ℝ,
        (N : ℝ) * ∫ _s in Set.Ioc ((i.val : ℝ) / (N : ℝ)) (((i.val + 1 : ℕ) : ℝ) / (N : ℝ)), c = c := by
      intro c
      rw [setIntegral_const, smul_eq_mul, Real.volume_real_Ioc_of_le]
      · have hlen : ((i.val + 1 : ℕ) : ℝ) / (N : ℝ) - (i.val : ℝ) / (N : ℝ) = (N : ℝ)⁻¹ := by
          push_cast; field_simp [hNpos.ne']; ring
        rw [hlen, ← mul_assoc, mul_inv_cancel₀ hNpos.ne', one_mul]
      · apply div_le_div_of_nonneg_right _ hNpos.le; exact_mod_cast Nat.le_succ i.val
    unfold projN
    constructor
    · have h1 := integral_mono_ae
        (integrableOn_const_Ioc ((i.val : ℝ) / (N : ℝ)) (((i.val + 1 : ℕ) : ℝ) / (N : ℝ)) lo) hg_int
        (hgb_cell.mono fun _ h => h.1)
      have hmul := mul_le_mul_of_nonneg_left h1 hNpos.le
      rwa [hconst_int lo] at hmul
    · have h1 := integral_mono_ae hg_int
        (integrableOn_const_Ioc ((i.val : ℝ) / (N : ℝ)) (((i.val + 1 : ℕ) : ℝ) / (N : ℝ)) hi)
        (hgb_cell.mono fun _ h => h.2)
      have hmul := mul_le_mul_of_nonneg_left h1 hNpos.le
      rwa [hconst_int hi] at hmul
  exact
    { f := projN hN X.f
      e := projN hN X.e
      φ := projN hN X.φ
      hf := hcell_bound X.f 0 1 zero_le_one X.hf
      he := hcell_bound X.e 0 P.E₀ P.hE₀.le X.he
      hφ := hcell_bound X.φ (-(P.θ₀ / 2)) (P.θ₀ / 2) (by linarith [P.hθ₀_pos]) X.hφ }

theorem liftBoxState_isometry {P : JointBridgeParams} {N : ℕ} (hN : 0 < N)
    (ω : Fin 3 → ℝ) (X Y : DiscBoxState P N) :
    contWeightedDist ω (liftBoxState hN X) (liftBoxState hN Y) = discWeightedDist ω X Y := by
  have hsub : ∀ v w : Fin N → ℝ, ‖liftN hN v - liftN hN w‖ = discNorm (fun i => v i - w i) := by
    intro v w
    have heq : liftN hN v - liftN hN w = liftN hN (fun i => v i - w i) := by
      apply Lp.ext
      filter_upwards [Lp.coeFn_sub (liftN hN v) (liftN hN w),
        liftN_ae hN v, liftN_ae hN w, liftN_ae hN (fun i => v i - w i)] with s hs hv hw hvw
      rw [hs, Pi.sub_apply, hv, hw, hvw]; rfl
    rw [heq, norm_liftN]
  simp [contWeightedDist, discWeightedDist, liftBoxState, hsub]

/-- Continuum operator `T_u` on `ContBoxState P`, defined on `L²` representatives with
internal coordinate clamping (which is the identity a.e. on `ContBoxState P`) so every
integrand is unconditionally bounded and strongly measurable. -/
def contStepF_raw (P : JointBridgeParams) (u : ℝ) (X : ContBoxState P) (s : ℝ) : ℝ :=
  let fm := (Lp.aestronglyMeasurable X.f).mk X.f
  let em := (Lp.aestronglyMeasurable X.e).mk X.e
  let φm := (Lp.aestronglyMeasurable X.φ).mk X.φ
  clamp 0 1 (P.κ * (∫ t, weightVal P.ν (clamp 0 P.E₀ (em s)) (clamp 0 P.E₀ (em t))
      (clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (φm s)) (clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (φm t)) *
      clamp 0 1 (fm t) ∂μ) + P.aBias s + u)

def contStepE_raw (P : JointBridgeParams) (X : ContBoxState P) (s : ℝ) : ℝ :=
  let fm := (Lp.aestronglyMeasurable X.f).mk X.f
  let em := (Lp.aestronglyMeasurable X.e).mk X.e
  clamp 0 P.E₀ (P.γe * clamp 0 P.E₀ (em s) +
    P.βe * (∫ t, P.ke s t * clamp 0 1 (fm t) ∂μ) + P.e₀Bias s)

def contStepPhi_raw (P : JointBridgeParams) (X : ContBoxState P) (s : ℝ) : ℝ :=
  let fm := (Lp.aestronglyMeasurable X.f).mk X.f
  let em := (Lp.aestronglyMeasurable X.e).mk X.e
  let φm := (Lp.aestronglyMeasurable X.φ).mk X.φ
  clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (P.γφ * clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (φm s) +
    P.βφ * (∫ t, P.kφ s t * (clamp 0 1 (fm t) + P.ηφ * clamp 0 P.E₀ (em t)) ∂μ) + P.φ₀Bias s)

private theorem continuous_clamp (lo hi : ℝ) : Continuous (clamp lo hi) :=
  continuous_const.max (continuous_const.min continuous_id)

private theorem continuous_ke (P : JointBridgeParams) :
    Continuous (fun p : ℝ × ℝ => P.ke p.1 p.2) := by
  rw [Metric.continuous_iff]
  intro p ε hε
  by_cases hL : P.Lke = 0
  · refine ⟨1, zero_lt_one, fun q _ => ?_⟩
    rw [Real.dist_eq]
    have := P.hke_lip q.1 p.1 q.2 p.2
    rw [hL, zero_mul] at this
    linarith
  · have hLpos : 0 < P.Lke := lt_of_le_of_ne P.hLke (Ne.symm hL)
    refine ⟨ε / (2 * P.Lke), by positivity, fun q hq => ?_⟩
    rw [Real.dist_eq]
    have h1 : |q.1 - p.1| < ε / (2 * P.Lke) := lt_of_le_of_lt (le_max_left _ _) hq
    have h2 : |q.2 - p.2| < ε / (2 * P.Lke) := lt_of_le_of_lt (le_max_right _ _) hq
    have hlip := P.hke_lip q.1 p.1 q.2 p.2
    have hmul : P.Lke * (|q.1 - p.1| + |q.2 - p.2|) < P.Lke * (ε / (2 * P.Lke) + ε / (2 * P.Lke)) :=
      mul_lt_mul_of_pos_left (by linarith) hLpos
    have hrhs : P.Lke * (ε / (2 * P.Lke) + ε / (2 * P.Lke)) = ε := by field_simp [hLpos.ne']; ring
    linarith

private theorem continuous_kφ (P : JointBridgeParams) :
    Continuous (fun p : ℝ × ℝ => P.kφ p.1 p.2) := by
  rw [Metric.continuous_iff]
  intro p ε hε
  by_cases hL : P.Lkφ = 0
  · refine ⟨1, zero_lt_one, fun q _ => ?_⟩
    rw [Real.dist_eq]
    have := P.hkφ_lip q.1 p.1 q.2 p.2
    rw [hL, zero_mul] at this
    linarith
  · have hLpos : 0 < P.Lkφ := lt_of_le_of_ne P.hLkφ (Ne.symm hL)
    refine ⟨ε / (2 * P.Lkφ), by positivity, fun q hq => ?_⟩
    rw [Real.dist_eq]
    have h1 : |q.1 - p.1| < ε / (2 * P.Lkφ) := lt_of_le_of_lt (le_max_left _ _) hq
    have h2 : |q.2 - p.2| < ε / (2 * P.Lkφ) := lt_of_le_of_lt (le_max_right _ _) hq
    have hlip := P.hkφ_lip q.1 p.1 q.2 p.2
    have hmul : P.Lkφ * (|q.1 - p.1| + |q.2 - p.2|) < P.Lkφ * (ε / (2 * P.Lkφ) + ε / (2 * P.Lkφ)) :=
      mul_lt_mul_of_pos_left (by linarith) hLpos
    have hrhs : P.Lkφ * (ε / (2 * P.Lkφ) + ε / (2 * P.Lkφ)) = ε := by field_simp [hLpos.ne']; ring
    linarith

private theorem continuous_lip1D {g : ℝ → ℝ} {L : ℝ} (hL : 0 ≤ L)
    (hg : ∀ s s', |g s - g s'| ≤ L * |s - s'|) : Continuous g := by
  rw [Metric.continuous_iff]
  intro s ε hε
  refine ⟨ε / (L + 1), by positivity, fun s' hs' => ?_⟩
  rw [Real.dist_eq] at hs' ⊢
  have h1 := hg s' s
  have h2 : L * |s' - s| ≤ (L + 1) * |s' - s| := by nlinarith [abs_nonneg (s' - s)]
  have h3 : (L + 1) * |s' - s| < ε := (lt_div_iff₀' (by linarith)).mp hs'
  linarith

theorem contStepF_memLp (P : JointBridgeParams) (u : ℝ) (X : ContBoxState P) :
    MemLp (contStepF_raw P u X) 2 μ := by
  let fm := (Lp.aestronglyMeasurable X.f).mk X.f
  let em := (Lp.aestronglyMeasurable X.e).mk X.e
  let φm := (Lp.aestronglyMeasurable X.φ).mk X.φ
  have hfm : StronglyMeasurable fm := (Lp.aestronglyMeasurable X.f).stronglyMeasurable_mk
  have hem : StronglyMeasurable em := (Lp.aestronglyMeasurable X.e).stronglyMeasurable_mk
  have hφm : StronglyMeasurable φm := (Lp.aestronglyMeasurable X.φ).stronglyMeasurable_mk
  have hprod : StronglyMeasurable (fun p : ℝ × ℝ =>
      weightVal P.ν (clamp 0 P.E₀ (em p.1)) (clamp 0 P.E₀ (em p.2))
        (clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (φm p.1)) (clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (φm p.2)) *
        clamp 0 1 (fm p.2)) := by
    unfold weightVal
    have he1 : StronglyMeasurable (fun p : ℝ × ℝ => clamp 0 P.E₀ (em p.1)) :=
      (continuous_clamp 0 P.E₀).comp_stronglyMeasurable (hem.comp_measurable measurable_fst)
    have he2 : StronglyMeasurable (fun p : ℝ × ℝ => clamp 0 P.E₀ (em p.2)) :=
      (continuous_clamp 0 P.E₀).comp_stronglyMeasurable (hem.comp_measurable measurable_snd)
    have hφ1 : StronglyMeasurable (fun p : ℝ × ℝ => clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (φm p.1)) :=
      (continuous_clamp _ _).comp_stronglyMeasurable (hφm.comp_measurable measurable_fst)
    have hφ2 : StronglyMeasurable (fun p : ℝ × ℝ => clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (φm p.2)) :=
      (continuous_clamp _ _).comp_stronglyMeasurable (hφm.comp_measurable measurable_snd)
    have hf2 : StronglyMeasurable (fun p : ℝ × ℝ => clamp 0 1 (fm p.2)) :=
      (continuous_clamp 0 1).comp_stronglyMeasurable (hfm.comp_measurable measurable_snd)
    have hexp : StronglyMeasurable (fun p : ℝ × ℝ =>
        Real.exp (-|clamp 0 P.E₀ (em p.1) - clamp 0 P.E₀ (em p.2)| / P.ν)) :=
      (Real.continuous_exp.comp (continuous_neg.div_const P.ν)).comp_stronglyMeasurable
        (continuous_abs.comp_stronglyMeasurable (he1.sub he2))
    have hsec : StronglyMeasurable (fun p : ℝ × ℝ =>
        (Real.cos (clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (φm p.1) -
          clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (φm p.2)))⁻¹) :=
      ((Real.continuous_cos.comp_stronglyMeasurable (hφ1.sub hφ2)).measurable.inv).stronglyMeasurable
    exact (hexp.mul hsec).mul hf2
  have hint_sm : StronglyMeasurable (fun s : ℝ => ∫ t,
      weightVal P.ν (clamp 0 P.E₀ (em s)) (clamp 0 P.E₀ (em t))
        (clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (φm s)) (clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (φm t)) *
        clamp 0 1 (fm t) ∂μ) := hprod.integral_prod_right' (ν := μ)
  have hsm : StronglyMeasurable (contStepF_raw P u X) :=
    (continuous_clamp 0 1).comp_stronglyMeasurable
      (((hint_sm.const_mul P.κ).add (continuous_lip1D P.hLa P.ha_lip).stronglyMeasurable).add
        stronglyMeasurable_const)
  refine MemLp.of_bound hsm.aestronglyMeasurable 1 (Eventually.of_forall fun s => ?_)
  rw [Real.norm_eq_abs]; dsimp only [contStepF_raw]
  obtain ⟨h0, h1⟩ := clamp_mem_Icc zero_le_one (P.κ * _ + P.aBias s + u)
  rw [abs_of_nonneg h0]; exact h1

theorem contStepE_memLp (P : JointBridgeParams) (X : ContBoxState P) :
    MemLp (contStepE_raw P X) 2 μ := by
  let fm := (Lp.aestronglyMeasurable X.f).mk X.f
  let em := (Lp.aestronglyMeasurable X.e).mk X.e
  have hfm : StronglyMeasurable fm := (Lp.aestronglyMeasurable X.f).stronglyMeasurable_mk
  have hem : StronglyMeasurable em := (Lp.aestronglyMeasurable X.e).stronglyMeasurable_mk
  have hprod : StronglyMeasurable (fun p : ℝ × ℝ => P.ke p.1 p.2 * clamp 0 1 (fm p.2)) :=
    (continuous_ke P).stronglyMeasurable.mul
      ((continuous_clamp 0 1).comp_stronglyMeasurable (hfm.comp_measurable measurable_snd))
  have hint_sm := hprod.integral_prod_right' (ν := μ)
  have hsm : StronglyMeasurable (contStepE_raw P X) :=
    (continuous_clamp 0 P.E₀).comp_stronglyMeasurable
      ((((continuous_clamp 0 P.E₀).comp_stronglyMeasurable hem).const_mul P.γe).add
        (hint_sm.const_mul P.βe) |>.add (continuous_lip1D P.hLe₀ P.he₀_lip).stronglyMeasurable)
  refine MemLp.of_bound hsm.aestronglyMeasurable P.E₀ (Eventually.of_forall fun s => ?_)
  rw [Real.norm_eq_abs]; dsimp only [contStepE_raw]
  obtain ⟨h0, h1⟩ := clamp_mem_Icc P.hE₀.le (P.γe * _ + _ + P.e₀Bias s)
  rw [abs_of_nonneg h0]; exact h1

theorem contStepPhi_memLp (P : JointBridgeParams) (X : ContBoxState P) :
    MemLp (contStepPhi_raw P X) 2 μ := by
  let fm := (Lp.aestronglyMeasurable X.f).mk X.f
  let em := (Lp.aestronglyMeasurable X.e).mk X.e
  let φm := (Lp.aestronglyMeasurable X.φ).mk X.φ
  have hfm : StronglyMeasurable fm := (Lp.aestronglyMeasurable X.f).stronglyMeasurable_mk
  have hem : StronglyMeasurable em := (Lp.aestronglyMeasurable X.e).stronglyMeasurable_mk
  have hφm : StronglyMeasurable φm := (Lp.aestronglyMeasurable X.φ).stronglyMeasurable_mk
  have hprod : StronglyMeasurable (fun p : ℝ × ℝ =>
      P.kφ p.1 p.2 * (clamp 0 1 (fm p.2) + P.ηφ * clamp 0 P.E₀ (em p.2))) :=
    (continuous_kφ P).stronglyMeasurable.mul
      (((continuous_clamp 0 1).comp_stronglyMeasurable (hfm.comp_measurable measurable_snd)).add
        (((continuous_clamp 0 P.E₀).comp_stronglyMeasurable (hem.comp_measurable measurable_snd)).const_mul P.ηφ))
  have hint_sm := hprod.integral_prod_right' (ν := μ)
  have hsm : StronglyMeasurable (contStepPhi_raw P X) :=
    (continuous_clamp (-(P.θ₀ / 2)) (P.θ₀ / 2)).comp_stronglyMeasurable
      ((((continuous_clamp (-(P.θ₀ / 2)) (P.θ₀ / 2)).comp_stronglyMeasurable hφm).const_mul P.γφ).add
        (hint_sm.const_mul P.βφ) |>.add (continuous_lip1D P.hLφ₀ P.hφ₀_lip).stronglyMeasurable)
  refine MemLp.of_bound hsm.aestronglyMeasurable (P.θ₀ / 2) (Eventually.of_forall fun s => ?_)
  rw [Real.norm_eq_abs]; dsimp only [contStepPhi_raw]
  exact abs_le.mpr (clamp_mem_Icc (by linarith [P.hθ₀_pos]) _)

/-- Continuum coupled update `T_u : ContBoxState P → ContBoxState P`. -/
def contStep (P : JointBridgeParams) (u : ℝ) (X : ContBoxState P) : ContBoxState P where
  f := (contStepF_memLp P u X).toLp (contStepF_raw P u X)
  e := (contStepE_memLp P X).toLp (contStepE_raw P X)
  φ := (contStepPhi_memLp P X).toLp (contStepPhi_raw P X)
  hf := by
    filter_upwards [(contStepF_memLp P u X).coeFn_toLp] with s hs
    rw [hs]; exact clamp_mem_Icc zero_le_one _
  he := by
    filter_upwards [(contStepE_memLp P X).coeFn_toLp] with s hs
    rw [hs]; exact clamp_mem_Icc P.hE₀.le _
  hφ := by
    filter_upwards [(contStepPhi_memLp P X).coeFn_toLp] with s hs
    rw [hs]; exact clamp_mem_Icc (by linarith [P.hθ₀_pos]) _

/-- Continuum `Q`-contraction in weighted max norm (`thm:joint-energy-phase-bridge`, continuum half). -/
theorem contStep_contraction (P : JointBridgeParams) (u : ℝ)
    (ω : Fin 3 → ℝ) (hω : ∀ r, 0 < ω r) (X Y : ContBoxState P) :
    contWeightedDist ω (contStep P u X) (contStep P u Y) ≤
      weightedRowGain P.gainMatrix ω * contWeightedDist ω X Y := by
  have hcos : 0 < Real.cos P.θ₀ := Real.cos_pos_of_mem_Ioo ⟨by linarith [P.hθ₀_pos, Real.pi_pos], P.hθ₀_lt⟩
  have htan0 : 0 ≤ Real.tan P.θ₀ := Real.tan_nonneg_of_nonneg_of_le_pi_div_two P.hθ₀_pos.le P.hθ₀_lt.le
  have hq0 : 0 ≤ P.qGain := mul_nonneg P.hκ.le (inv_nonneg.mpr hcos.le)
  set D := contWeightedDist ω X Y
  set df := ‖X.f - Y.f‖
  set de := ‖X.e - Y.e‖
  set dφ := ‖X.φ - Y.φ‖
  have hDf : ω 0 * df ≤ D := le_max_left _ _
  have hDe : ω 1 * de ≤ D := (le_max_left _ _).trans (le_max_right _ _)
  have hDφ : ω 2 * dφ ≤ D := (le_max_right _ _).trans (le_max_right _ _)
  have hD0 : 0 ≤ D := (mul_nonneg (hω 0).le (norm_nonneg _)).trans hDf
  -- Shorthand for clamped measurable representatives (equal a.e. to X.f, X.e, X.φ, Y.f, Y.e, Y.φ)
  let Xfm := (Lp.aestronglyMeasurable X.f).mk X.f
  let Xem := (Lp.aestronglyMeasurable X.e).mk X.e
  let Xφm := (Lp.aestronglyMeasurable X.φ).mk X.φ
  let Yfm := (Lp.aestronglyMeasurable Y.f).mk Y.f
  let Yem := (Lp.aestronglyMeasurable Y.e).mk Y.e
  let Yφm := (Lp.aestronglyMeasurable Y.φ).mk Y.φ
  have hXf_mk : Xfm =ᵐ[μ] X.f := (Lp.aestronglyMeasurable X.f).ae_eq_mk.symm
  have hXe_mk : Xem =ᵐ[μ] X.e := (Lp.aestronglyMeasurable X.e).ae_eq_mk.symm
  have hXφ_mk : Xφm =ᵐ[μ] X.φ := (Lp.aestronglyMeasurable X.φ).ae_eq_mk.symm
  have hYf_mk : Yfm =ᵐ[μ] Y.f := (Lp.aestronglyMeasurable Y.f).ae_eq_mk.symm
  have hYe_mk : Yem =ᵐ[μ] Y.e := (Lp.aestronglyMeasurable Y.e).ae_eq_mk.symm
  have hYφ_mk : Yφm =ᵐ[μ] Y.φ := (Lp.aestronglyMeasurable Y.φ).ae_eq_mk.symm
  have hXf_ae : (fun s => clamp 0 1 (Xfm s)) =ᵐ[μ] X.f := by
    filter_upwards [hXf_mk, X.hf] with s hs hbox
    rw [hs, clamp_eq_self hbox.1 hbox.2]
  have hXe_ae : (fun s => clamp 0 P.E₀ (Xem s)) =ᵐ[μ] X.e := by
    filter_upwards [hXe_mk, X.he] with s hs hbox
    rw [hs, clamp_eq_self hbox.1 hbox.2]
  have hXφ_ae : (fun s => clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Xφm s)) =ᵐ[μ] X.φ := by
    filter_upwards [hXφ_mk, X.hφ] with s hs hbox
    rw [hs, clamp_eq_self hbox.1 hbox.2]
  have hYf_ae : (fun s => clamp 0 1 (Yfm s)) =ᵐ[μ] Y.f := by
    filter_upwards [hYf_mk, Y.hf] with s hs hbox
    rw [hs, clamp_eq_self hbox.1 hbox.2]
  have hYe_ae : (fun s => clamp 0 P.E₀ (Yem s)) =ᵐ[μ] Y.e := by
    filter_upwards [hYe_mk, Y.he] with s hs hbox
    rw [hs, clamp_eq_self hbox.1 hbox.2]
  have hYφ_ae : (fun s => clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Yφm s)) =ᵐ[μ] Y.φ := by
    filter_upwards [hYφ_mk, Y.hφ] with s hs hbox
    rw [hs, clamp_eq_self hbox.1 hbox.2]
  -- L¹ integrals of differences bounded by L² norms df, de, dφ
  have hInt_df : ∫ t, |clamp 0 1 (Xfm t) - clamp 0 1 (Yfm t)| ∂μ ≤ df := by
    have hae : (fun t => |clamp 0 1 (Xfm t) - clamp 0 1 (Yfm t)|) =ᵐ[μ]
        fun t => |(X.f - Y.f) t| := by
      filter_upwards [hXf_ae, hYf_ae, Lp.coeFn_sub X.f Y.f] with t hx hy hsub
      rw [hx, hy, hsub, Pi.sub_apply]
    rw [integral_congr_ae hae]
    exact integral_abs_le_norm (X.f - Y.f)
  have hInt_de : ∫ t, |clamp 0 P.E₀ (Xem t) - clamp 0 P.E₀ (Yem t)| ∂μ ≤ de := by
    have hae : (fun t => |clamp 0 P.E₀ (Xem t) - clamp 0 P.E₀ (Yem t)|) =ᵐ[μ]
        fun t => |(X.e - Y.e) t| := by
      filter_upwards [hXe_ae, hYe_ae, Lp.coeFn_sub X.e Y.e] with t hx hy hsub
      rw [hx, hy, hsub, Pi.sub_apply]
    rw [integral_congr_ae hae]
    exact integral_abs_le_norm (X.e - Y.e)
  have hInt_dφ : ∫ t, |clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Xφm t) -
      clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Yφm t)| ∂μ ≤ dφ := by
    have hae : (fun t => |clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Xφm t) -
        clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Yφm t)|) =ᵐ[μ] fun t => |(X.φ - Y.φ) t| := by
      filter_upwards [hXφ_ae, hYφ_ae, Lp.coeFn_sub X.φ Y.φ] with t hx hy hsub
      rw [hx, hy, hsub, Pi.sub_apply]
    rw [integral_congr_ae hae]
    exact integral_abs_le_norm (X.φ - Y.φ)
  -- Helper: L² norm of a function bounded a.e. by c + a1 |g1| + a2 |g2|
  have hl2_dom : ∀ (h : L2) (c a1 a2 : ℝ) (g1 g2 : L2),
      0 ≤ c → 0 ≤ a1 → 0 ≤ a2 →
      (∀ᵐ s ∂μ, |h s| ≤ c + a1 * |g1 s| + a2 * |g2 s|) →
      ‖h‖ ≤ c + a1 * ‖g1‖ + a2 * ‖g2‖ := by
    intro h c a1 a2 g1 g2 hc ha1 ha2 hdom
    let g1a : L2 := (Lp.memLp g1).abs.toLp (fun s => |g1 s|)
    let g2a : L2 := (Lp.memLp g2).abs.toLp (fun s => |g2 s|)
    let t0 : L2 := c • QICNLean.L2PositiveWitness.one
    let t1 : L2 := a1 • g1a
    let t2 : L2 := a2 • g2a
    let rhs : L2 := t0 + t1 + t2
    have hle_rhs : ‖h‖ ≤ ‖rhs‖ := by
      rw [Lp.norm_def, Lp.norm_def]
      refine ENNReal.toReal_mono (Lp.memLp rhs).eLpNorm_ne_top (eLpNorm_mono_ae ?_)
      have hg1_ae : (g1a : ℝ → ℝ) =ᵐ[μ] fun s => |g1 s| := (Lp.memLp g1).abs.coeFn_toLp
      have hg2_ae : (g2a : ℝ → ℝ) =ᵐ[μ] fun s => |g2 s| := (Lp.memLp g2).abs.coeFn_toLp
      filter_upwards [hdom, Lp.coeFn_add (t0 + t1) t2, Lp.coeFn_add t0 t1,
        Lp.coeFn_smul c QICNLean.L2PositiveWitness.one, Lp.coeFn_smul a1 g1a,
        Lp.coeFn_smul a2 g2a, QICNLean.L2PositiveWitness.affine_ae 0 1,
        hg1_ae, hg2_ae]
        with s hs hadd1 hadd2 hsc hsa1 hsa2 hone hg1 hg2
      have hrhs_s : rhs s = c + a1 * |g1 s| + a2 * |g2 s| := by
        change (t0 + t1 + t2) s = _
        rw [hadd1, Pi.add_apply, hadd2, Pi.add_apply]
        change t0 s + t1 s + t2 s = _
        rw [hsc, hsa1, hsa2, Pi.smul_apply, Pi.smul_apply, Pi.smul_apply,
          smul_eq_mul, smul_eq_mul, smul_eq_mul]
        change c * (QICNLean.L2PositiveWitness.affine 0 1 s) + a1 * g1a s + a2 * g2a s = _
        rw [hone, hg1, hg2]
        ring
      have hnn : 0 ≤ c + a1 * |g1 s| + a2 * |g2 s| :=
        add_nonneg (add_nonneg hc (mul_nonneg ha1 (abs_nonneg _))) (mul_nonneg ha2 (abs_nonneg _))
      rw [Real.norm_eq_abs, Real.norm_eq_abs, hrhs_s, abs_of_nonneg hnn]
      exact hs
    have hrhs_norm : ‖rhs‖ ≤ c + a1 * ‖g1‖ + a2 * ‖g2‖ := by
      have hg1n : ‖g1a‖ = ‖g1‖ := by
        dsimp only [g1a]; rw [Lp.norm_toLp, Lp.norm_def]; congr 1
        exact eLpNorm_congr_norm_ae (Eventually.of_forall fun s => by simp)
      have hg2n : ‖g2a‖ = ‖g2‖ := by
        dsimp only [g2a]; rw [Lp.norm_toLp, Lp.norm_def]; congr 1
        exact eLpNorm_congr_norm_ae (Eventually.of_forall fun s => by simp)
      have htri1 : ‖rhs‖ ≤ ‖t0 + t1‖ + ‖t2‖ := norm_add_le (t0 + t1) t2
      have htri2 : ‖t0 + t1‖ ≤ ‖t0‖ + ‖t1‖ := norm_add_le t0 t1
      have hn0 : ‖t0‖ = c := by
        dsimp only [t0]; rw [norm_smul, Real.norm_of_nonneg hc, QICNLean.L2PositiveWitness.norm_one, mul_one]
      have hn1 : ‖t1‖ = a1 * ‖g1‖ := by
        dsimp only [t1]; rw [norm_smul, Real.norm_of_nonneg ha1, hg1n]
      have hn2 : ‖t2‖ = a2 * ‖g2‖ := by
        dsimp only [t2]; rw [norm_smul, Real.norm_of_nonneg ha2, hg2n]
      linarith
    exact hle_rhs.trans hrhs_norm
  -- Row 0 (coherence f):
  have hrow0 : ‖(contStep P u X).f - (contStep P u Y).f‖ ≤
      P.qGain * df + (2 * P.qGain / P.ν) * de + (2 * P.qGain * Real.tan P.θ₀) * dφ := by
    let c0 := P.qGain * df + (P.qGain / P.ν) * de + (P.qGain * Real.tan P.θ₀) * dφ
    have hdom : ∀ᵐ s ∂μ, |((contStep P u X).f - (contStep P u Y).f) s| ≤
        c0 + (P.qGain / P.ν) * |(X.e - Y.e) s| + (P.qGain * Real.tan P.θ₀) * |(X.φ - Y.φ) s| := by
      filter_upwards [Lp.coeFn_sub (contStep P u X).f (contStep P u Y).f,
        (contStepF_memLp P u X).coeFn_toLp, (contStepF_memLp P u Y).coeFn_toLp,
        hXe_ae, hYe_ae, hXφ_ae, hYφ_ae, Lp.coeFn_sub X.e Y.e, Lp.coeFn_sub X.φ Y.φ]
        with s hsub hXf hYf hXe hYe hXφ hYφ hsube hsubφ
      rw [hsub, Pi.sub_apply]; dsimp only [contStep]; rw [hXf, hYf, contStepF_raw, contStepF_raw]
      refine (clamp_lipschitz 0 1 _ _).trans ?_
      -- Rewrite difference of integrals and bound integrand pointwise
      set exs := clamp 0 P.E₀ (Xem s)
      set eys := clamp 0 P.E₀ (Yem s)
      set φxs := clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Xφm s)
      set φys := clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Yφm s)
      have hIx : Integrable (fun t => weightVal P.ν exs (clamp 0 P.E₀ (Xem t))
          φxs (clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Xφm t)) * clamp 0 1 (Xfm t)) μ := by
        refine Integrable.of_bound ?_ ((Real.cos P.θ₀)⁻¹) (Eventually.of_forall fun t => ?_)
        · unfold weightVal
          have he2 := (continuous_clamp 0 P.E₀).comp_stronglyMeasurable
            (Lp.aestronglyMeasurable X.e).stronglyMeasurable_mk
          have hφ2 := (continuous_clamp (-(P.θ₀ / 2)) (P.θ₀ / 2)).comp_stronglyMeasurable
            (Lp.aestronglyMeasurable X.φ).stronglyMeasurable_mk
          have hf2 := (continuous_clamp 0 1).comp_stronglyMeasurable
            (Lp.aestronglyMeasurable X.f).stronglyMeasurable_mk
          have hexp_s : StronglyMeasurable (fun t => Real.exp (-|exs - clamp 0 P.E₀ (Xem t)| / P.ν)) :=
            (Real.continuous_exp.comp (continuous_neg.div_const P.ν)).comp_stronglyMeasurable
              (continuous_abs.comp_stronglyMeasurable (stronglyMeasurable_const.sub he2))
          have hsec_s : StronglyMeasurable (fun t =>
              (Real.cos (φxs - clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Xφm t)))⁻¹) :=
            ((Real.continuous_cos.comp_stronglyMeasurable (stronglyMeasurable_const.sub hφ2)).measurable.inv).stronglyMeasurable
          exact ((hexp_s.mul hsec_s).mul hf2).aestronglyMeasurable
        · rw [Real.norm_eq_abs, abs_mul]
          have hw := weightVal_bounds (e₁ := exs) (e₂ := clamp 0 P.E₀ (Xem t))
            P.hν P.hθ₀_pos P.hθ₀_lt
            (abs_le.mpr (clamp_mem_Icc (by linarith [P.hθ₀_pos]) (Xφm s)))
            (abs_le.mpr (clamp_mem_Icc (by linarith [P.hθ₀_pos]) (Xφm t)))
          have hf := clamp_mem_Icc zero_le_one (Xfm t)
          rw [abs_of_pos hw.1, abs_of_nonneg hf.1]
          exact (mul_le_mul hw.2 hf.2 hf.1 (inv_nonneg.mpr hcos.le)).trans_eq (mul_one _)
      have hIy : Integrable (fun t => weightVal P.ν eys (clamp 0 P.E₀ (Yem t))
          φys (clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Yφm t)) * clamp 0 1 (Yfm t)) μ := by
        refine Integrable.of_bound ?_ ((Real.cos P.θ₀)⁻¹) (Eventually.of_forall fun t => ?_)
        · unfold weightVal
          have he2 := (continuous_clamp 0 P.E₀).comp_stronglyMeasurable
            (Lp.aestronglyMeasurable Y.e).stronglyMeasurable_mk
          have hφ2 := (continuous_clamp (-(P.θ₀ / 2)) (P.θ₀ / 2)).comp_stronglyMeasurable
            (Lp.aestronglyMeasurable Y.φ).stronglyMeasurable_mk
          have hf2 := (continuous_clamp 0 1).comp_stronglyMeasurable
            (Lp.aestronglyMeasurable Y.f).stronglyMeasurable_mk
          have hexp_s : StronglyMeasurable (fun t => Real.exp (-|eys - clamp 0 P.E₀ (Yem t)| / P.ν)) :=
            (Real.continuous_exp.comp (continuous_neg.div_const P.ν)).comp_stronglyMeasurable
              (continuous_abs.comp_stronglyMeasurable (stronglyMeasurable_const.sub he2))
          have hsec_s : StronglyMeasurable (fun t =>
              (Real.cos (φys - clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Yφm t)))⁻¹) :=
            ((Real.continuous_cos.comp_stronglyMeasurable (stronglyMeasurable_const.sub hφ2)).measurable.inv).stronglyMeasurable
          exact ((hexp_s.mul hsec_s).mul hf2).aestronglyMeasurable
        · rw [Real.norm_eq_abs, abs_mul]
          have hw := weightVal_bounds (e₁ := eys) (e₂ := clamp 0 P.E₀ (Yem t))
            P.hν P.hθ₀_pos P.hθ₀_lt
            (abs_le.mpr (clamp_mem_Icc (by linarith [P.hθ₀_pos]) (Yφm s)))
            (abs_le.mpr (clamp_mem_Icc (by linarith [P.hθ₀_pos]) (Yφm t)))
          have hf := clamp_mem_Icc zero_le_one (Yfm t)
          rw [abs_of_pos hw.1, abs_of_nonneg hf.1]
          exact (mul_le_mul hw.2 hf.2 hf.1 (inv_nonneg.mpr hcos.le)).trans_eq (mul_one _)
      have hdiff_eq :
          (P.κ * (∫ t, weightVal P.ν exs (clamp 0 P.E₀ (Xem t))
            φxs (clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Xφm t)) * clamp 0 1 (Xfm t) ∂μ) + P.aBias s + u) -
          (P.κ * (∫ t, weightVal P.ν eys (clamp 0 P.E₀ (Yem t))
            φys (clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Yφm t)) * clamp 0 1 (Yfm t) ∂μ) + P.aBias s + u) =
          P.κ * ∫ t, (weightVal P.ν exs (clamp 0 P.E₀ (Xem t))
              φxs (clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Xφm t)) * clamp 0 1 (Xfm t) -
            weightVal P.ν eys (clamp 0 P.E₀ (Yem t))
              φys (clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Yφm t)) * clamp 0 1 (Yfm t)) ∂μ := by
        rw [add_sub_add_right_eq_sub, add_sub_add_right_eq_sub, ← mul_sub, ← integral_sub hIx hIy]
      rw [hdiff_eq, abs_mul, abs_of_pos P.hκ]
      have hdom_t : Integrable (fun t => (Real.cos P.θ₀)⁻¹ *
          (|clamp 0 1 (Xfm t) - clamp 0 1 (Yfm t)| +
            (|exs - eys| + |clamp 0 P.E₀ (Xem t) - clamp 0 P.E₀ (Yem t)|) / P.ν +
            Real.tan P.θ₀ * (|φxs - φys| +
              |clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Xφm t) - clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Yφm t)|))) μ := by
        have h1 : Integrable (fun t => |clamp 0 1 (Xfm t) - clamp 0 1 (Yfm t)|) μ :=
          (Integrable.congr (l2_integrable (X.f - Y.f)).abs (by
            filter_upwards [hXf_ae, hYf_ae, Lp.coeFn_sub X.f Y.f] with t hx hy hs'
            rw [hx, hy, hs', Pi.sub_apply]))
        have h2 : Integrable (fun t => |clamp 0 P.E₀ (Xem t) - clamp 0 P.E₀ (Yem t)|) μ :=
          (Integrable.congr (l2_integrable (X.e - Y.e)).abs (by
            filter_upwards [hXe_ae, hYe_ae, Lp.coeFn_sub X.e Y.e] with t hx hy hs'
            rw [hx, hy, hs', Pi.sub_apply]))
        have h3 : Integrable (fun t => |clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Xφm t) -
            clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Yφm t)|) μ :=
          (Integrable.congr (l2_integrable (X.φ - Y.φ)).abs (by
            filter_upwards [hXφ_ae, hYφ_ae, Lp.coeFn_sub X.φ Y.φ] with t hx hy hs'
            rw [hx, hy, hs', Pi.sub_apply]))
        exact ((h1.add ((integrable_const _ |>.add h2).div_const P.ν)).add
          ((integrable_const _ |>.add h3).const_mul (Real.tan P.θ₀))).const_mul _
      have hint_le : |∫ t, (weightVal P.ν exs (clamp 0 P.E₀ (Xem t))
            φxs (clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Xφm t)) * clamp 0 1 (Xfm t) -
          weightVal P.ν eys (clamp 0 P.E₀ (Yem t))
            φys (clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Yφm t)) * clamp 0 1 (Yfm t)) ∂μ| ≤
          (Real.cos P.θ₀)⁻¹ * (df + (|exs - eys| + de) / P.ν + Real.tan P.θ₀ * (|φxs - φys| + dφ)) := by
        calc
          |∫ t, (weightVal P.ν exs (clamp 0 P.E₀ (Xem t))
                φxs (clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Xφm t)) * clamp 0 1 (Xfm t) -
              weightVal P.ν eys (clamp 0 P.E₀ (Yem t))
                φys (clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Yφm t)) * clamp 0 1 (Yfm t)) ∂μ|
              ≤ ∫ t, |weightVal P.ν exs (clamp 0 P.E₀ (Xem t))
                φxs (clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Xφm t)) * clamp 0 1 (Xfm t) -
              weightVal P.ν eys (clamp 0 P.E₀ (Yem t))
                φys (clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Yφm t)) * clamp 0 1 (Yfm t)| ∂μ := by
            simpa only [Real.norm_eq_abs] using norm_integral_le_integral_norm (μ := μ)
              (fun t => weightVal P.ν exs (clamp 0 P.E₀ (Xem t))
                φxs (clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Xφm t)) * clamp 0 1 (Xfm t) -
              weightVal P.ν eys (clamp 0 P.E₀ (Yem t))
                φys (clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Yφm t)) * clamp 0 1 (Yfm t))
          _ ≤ ∫ t, (Real.cos P.θ₀)⁻¹ *
              (|clamp 0 1 (Xfm t) - clamp 0 1 (Yfm t)| +
                (|exs - eys| + |clamp 0 P.E₀ (Xem t) - clamp 0 P.E₀ (Yem t)|) / P.ν +
                Real.tan P.θ₀ * (|φxs - φys| +
                  |clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Xφm t) - clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Yφm t)|)) ∂μ := by
            refine integral_mono (hIx.sub hIy).abs hdom_t fun t => ?_
            have hsp : weightVal P.ν exs (clamp 0 P.E₀ (Xem t))
                  φxs (clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Xφm t)) * clamp 0 1 (Xfm t) -
                weightVal P.ν eys (clamp 0 P.E₀ (Yem t))
                  φys (clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Yφm t)) * clamp 0 1 (Yfm t) =
                weightVal P.ν exs (clamp 0 P.E₀ (Xem t))
                  φxs (clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Xφm t)) * (clamp 0 1 (Xfm t) - clamp 0 1 (Yfm t)) +
                (weightVal P.ν exs (clamp 0 P.E₀ (Xem t))
                  φxs (clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Xφm t)) -
                weightVal P.ν eys (clamp 0 P.E₀ (Yem t))
                  φys (clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Yφm t))) * clamp 0 1 (Yfm t) := by ring
            rw [hsp]
            have htr := abs_add_le
              (weightVal P.ν exs (clamp 0 P.E₀ (Xem t))
                φxs (clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Xφm t)) * (clamp 0 1 (Xfm t) - clamp 0 1 (Yfm t)))
              ((weightVal P.ν exs (clamp 0 P.E₀ (Xem t))
                φxs (clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Xφm t)) -
              weightVal P.ν eys (clamp 0 P.E₀ (Yem t))
                φys (clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Yφm t))) * clamp 0 1 (Yfm t))
            rw [abs_mul, abs_mul] at htr
            have hφ_le : -(P.θ₀ / 2) ≤ P.θ₀ / 2 := by linarith [P.hθ₀_pos]
            have hw := weightVal_bounds (e₁ := exs) (e₂ := clamp 0 P.E₀ (Xem t))
              P.hν P.hθ₀_pos P.hθ₀_lt
              (abs_le.mpr (clamp_mem_Icc hφ_le (Xφm s)))
              (abs_le.mpr (clamp_mem_Icc hφ_le (Xφm t)))
            have hw_abs : |weightVal P.ν exs (clamp 0 P.E₀ (Xem t))
                φxs (clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Xφm t))| ≤ (Real.cos P.θ₀)⁻¹ := by
              rw [abs_of_pos hw.1]; exact hw.2
            have hwd := weightVal_sub_le (e₁ := exs) (e₂ := clamp 0 P.E₀ (Xem t))
              (e₁' := eys) (e₂' := clamp 0 P.E₀ (Yem t))
              P.hν P.hθ₀_pos P.hθ₀_lt
              (abs_le.mpr (clamp_mem_Icc hφ_le (Xφm s)))
              (abs_le.mpr (clamp_mem_Icc hφ_le (Xφm t)))
              (abs_le.mpr (clamp_mem_Icc hφ_le (Yφm s)))
              (abs_le.mpr (clamp_mem_Icc hφ_le (Yφm t)))
            have hyf : |clamp 0 1 (Yfm t)| ≤ 1 := by
              obtain ⟨h0, h1⟩ := clamp_mem_Icc zero_le_one (Yfm t)
              rw [abs_of_nonneg h0]; exact h1
            have ht1 := mul_le_mul_of_nonneg_right hw_abs (abs_nonneg (clamp 0 1 (Xfm t) - clamp 0 1 (Yfm t)))
            have ht2 := mul_le_mul hwd hyf (abs_nonneg _)
              (mul_nonneg (inv_nonneg.mpr hcos.le) (add_nonneg
                (div_nonneg (add_nonneg (abs_nonneg _) (abs_nonneg _)) P.hν.le)
                (mul_nonneg htan0 (add_nonneg (abs_nonneg _) (abs_nonneg _)))))
            linarith
          _ ≤ (Real.cos P.θ₀)⁻¹ * (df + (|exs - eys| + de) / P.ν + Real.tan P.θ₀ * (|φxs - φys| + dφ)) := by
            rw [integral_const_mul]
            apply mul_le_mul_of_nonneg_left _ (inv_nonneg.mpr hcos.le)
            have hi1 : Integrable (fun t => |clamp 0 1 (Xfm t) - clamp 0 1 (Yfm t)|) μ :=
              Integrable.congr (l2_integrable (X.f - Y.f)).abs (by
                filter_upwards [hXf_ae, hYf_ae, Lp.coeFn_sub X.f Y.f] with t hx hy hs'
                rw [hx, hy, hs', Pi.sub_apply])
            have hi2 : Integrable (fun t => |clamp 0 P.E₀ (Xem t) - clamp 0 P.E₀ (Yem t)|) μ :=
              Integrable.congr (l2_integrable (X.e - Y.e)).abs (by
                filter_upwards [hXe_ae, hYe_ae, Lp.coeFn_sub X.e Y.e] with t hx hy hs'
                rw [hx, hy, hs', Pi.sub_apply])
            have hi3 : Integrable (fun t => |clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Xφm t) -
                clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Yφm t)|) μ :=
              Integrable.congr (l2_integrable (X.φ - Y.φ)).abs (by
                filter_upwards [hXφ_ae, hYφ_ae, Lp.coeFn_sub X.φ Y.φ] with t hx hy hs'
                rw [hx, hy, hs', Pi.sub_apply])
            have hA : Integrable (fun t => (|exs - eys| + |clamp 0 P.E₀ (Xem t) - clamp 0 P.E₀ (Yem t)|) / P.ν) μ :=
              ((integrable_const (|exs - eys|)).add hi2).div_const P.ν
            have hB : Integrable (fun t => Real.tan P.θ₀ * (|φxs - φys| +
                |clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Xφm t) - clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Yφm t)|)) μ :=
              ((integrable_const (|φxs - φys|)).add hi3).const_mul (Real.tan P.θ₀)
            have h12 : Integrable (fun t => |clamp 0 1 (Xfm t) - clamp 0 1 (Yfm t)| +
                (|exs - eys| + |clamp 0 P.E₀ (Xem t) - clamp 0 P.E₀ (Yem t)|) / P.ν) μ := hi1.add hA
            rw [integral_add h12 hB, integral_add hi1 hA, integral_div,
              integral_add (integrable_const _) hi2, integral_const_mul,
              integral_add (integrable_const _) hi3, integral_const, integral_const]
            simp only [probReal_univ, one_smul]
            have h2le : (|exs - eys| + ∫ t, |clamp 0 P.E₀ (Xem t) - clamp 0 P.E₀ (Yem t)| ∂μ) / P.ν ≤
                (|exs - eys| + de) / P.ν := div_le_div_of_nonneg_right (by linarith) P.hν.le
            have h3le : Real.tan P.θ₀ * (|φxs - φys| + ∫ t, |clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Xφm t) -
                clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Yφm t)| ∂μ) ≤
                Real.tan P.θ₀ * (|φxs - φys| + dφ) := mul_le_mul_of_nonneg_left (by linarith) htan0
            linarith
      have hmul := mul_le_mul_of_nonneg_left hint_le P.hκ.le
      have heqs1 : exs - eys = (X.e - Y.e) s := by rw [hsube, Pi.sub_apply, hXe, hYe]
      have heqs2 : φxs - φys = (X.φ - Y.φ) s := by rw [hsubφ, Pi.sub_apply, hXφ, hYφ]
      rw [heqs1, heqs2] at hmul
      have hrhs : P.κ * ((Real.cos P.θ₀)⁻¹ *
          (df + (|(X.e - Y.e) s| + de) / P.ν + Real.tan P.θ₀ * (|(X.φ - Y.φ) s| + dφ))) =
          c0 + (P.qGain / P.ν) * |(X.e - Y.e) s| + (P.qGain * Real.tan P.θ₀) * |(X.φ - Y.φ) s| := by
        dsimp [c0, JointBridgeParams.qGain]; ring
      linarith
    have hc0_nn : 0 ≤ c0 :=
      add_nonneg (add_nonneg (mul_nonneg hq0 (norm_nonneg _))
        (mul_nonneg (div_nonneg hq0 P.hν.le) (norm_nonneg _)))
        (mul_nonneg (mul_nonneg hq0 htan0) (norm_nonneg _))
    have hnorm := hl2_dom ((contStep P u X).f - (contStep P u Y).f) c0 (P.qGain / P.ν)
      (P.qGain * Real.tan P.θ₀) (X.e - Y.e) (X.φ - Y.φ) hc0_nn
      (div_nonneg hq0 P.hν.le) (mul_nonneg hq0 htan0) hdom
    have hsum_eq : c0 + (P.qGain / P.ν) * de + (P.qGain * Real.tan P.θ₀) * dφ =
        P.qGain * df + (2 * P.qGain / P.ν) * de + (2 * P.qGain * Real.tan P.θ₀) * dφ := by
      dsimp [c0]; ring
    linarith
  -- Row 1 (energy e):
  have hrow1 : ‖(contStep P u X).e - (contStep P u Y).e‖ ≤
      (|P.βe| * P.keBound) * df + |P.γe| * de := by
    have hdom : ∀ᵐ s ∂μ, |((contStep P u X).e - (contStep P u Y).e) s| ≤
        (|P.βe| * P.keBound) * df + |P.γe| * |(X.e - Y.e) s| + 0 * |(0 : L2) s| := by
      filter_upwards [Lp.coeFn_sub (contStep P u X).e (contStep P u Y).e,
        (contStepE_memLp P X).coeFn_toLp, (contStepE_memLp P Y).coeFn_toLp,
        hXe_ae, hYe_ae, Lp.coeFn_sub X.e Y.e] with s hsub hXe' hYe' hXe hYe hsube
      rw [zero_mul, add_zero, hsub, Pi.sub_apply]; dsimp only [contStep]
      rw [hXe', hYe', contStepE_raw, contStepE_raw]
      refine (clamp_lipschitz 0 P.E₀ _ _).trans ?_
      have hIx : Integrable (fun t => P.ke s t * clamp 0 1 (Xfm t)) μ :=
        Integrable.of_bound ((continuous_ke P).comp (continuous_const.prodMk continuous_id) |>.stronglyMeasurable.aestronglyMeasurable.mul
          ((continuous_clamp 0 1).comp_aestronglyMeasurable
            (Lp.aestronglyMeasurable X.f).stronglyMeasurable_mk.aestronglyMeasurable))
          P.keBound (Eventually.of_forall fun t => by
            rw [Real.norm_eq_abs, abs_mul]
            obtain ⟨h0, h1⟩ := clamp_mem_Icc zero_le_one (Xfm t)
            rw [abs_of_nonneg h0]
            exact (mul_le_mul (P.hke_bound s t) h1 h0 P.hkeB).trans_eq (mul_one _))
      have hIy : Integrable (fun t => P.ke s t * clamp 0 1 (Yfm t)) μ :=
        Integrable.of_bound ((continuous_ke P).comp (continuous_const.prodMk continuous_id) |>.stronglyMeasurable.aestronglyMeasurable.mul
          ((continuous_clamp 0 1).comp_aestronglyMeasurable
            (Lp.aestronglyMeasurable Y.f).stronglyMeasurable_mk.aestronglyMeasurable))
          P.keBound (Eventually.of_forall fun t => by
            rw [Real.norm_eq_abs, abs_mul]
            obtain ⟨h0, h1⟩ := clamp_mem_Icc zero_le_one (Yfm t)
            rw [abs_of_nonneg h0]
            exact (mul_le_mul (P.hke_bound s t) h1 h0 P.hkeB).trans_eq (mul_one _))
      have hdiff :
          (P.γe * clamp 0 P.E₀ (Xem s) + P.βe * ∫ t, P.ke s t * clamp 0 1 (Xfm t) ∂μ + P.e₀Bias s) -
          (P.γe * clamp 0 P.E₀ (Yem s) + P.βe * ∫ t, P.ke s t * clamp 0 1 (Yfm t) ∂μ + P.e₀Bias s) =
          P.γe * ((X.e - Y.e) s) + P.βe * ∫ t, P.ke s t * (clamp 0 1 (Xfm t) - clamp 0 1 (Yfm t)) ∂μ := by
        rw [add_sub_add_right_eq_sub, hsube, Pi.sub_apply, hXe, hYe]
        have hfac : (P.γe * X.e s + P.βe * ∫ t, P.ke s t * clamp 0 1 (Xfm t) ∂μ) -
            (P.γe * Y.e s + P.βe * ∫ t, P.ke s t * clamp 0 1 (Yfm t) ∂μ) =
            P.γe * (X.e s - Y.e s) + P.βe * ((∫ t, P.ke s t * clamp 0 1 (Xfm t) ∂μ) -
              (∫ t, P.ke s t * clamp 0 1 (Yfm t) ∂μ)) := by ring
        rw [hfac, ← integral_sub hIx hIy]
        have heq : (fun t => P.ke s t * clamp 0 1 (Xfm t) - P.ke s t * clamp 0 1 (Yfm t)) =
            fun t => P.ke s t * (clamp 0 1 (Xfm t) - clamp 0 1 (Yfm t)) := by funext t; ring
        rw [heq]
      rw [hdiff]
      have htr := abs_add_le (P.γe * (X.e - Y.e) s)
        (P.βe * ∫ t, P.ke s t * (clamp 0 1 (Xfm t) - clamp 0 1 (Yfm t)) ∂μ)
      rw [abs_mul, abs_mul] at htr
      have hi_df : Integrable (fun t => |clamp 0 1 (Xfm t) - clamp 0 1 (Yfm t)|) μ :=
        Integrable.congr (l2_integrable (X.f - Y.f)).abs (by
          filter_upwards [hXf_ae, hYf_ae, Lp.coeFn_sub X.f Y.f] with t hx hy hs'
          rw [hx, hy, hs', Pi.sub_apply])
      have hint_le : |∫ t, P.ke s t * (clamp 0 1 (Xfm t) - clamp 0 1 (Yfm t)) ∂μ| ≤
          P.keBound * df := by
        calc
          |∫ t, P.ke s t * (clamp 0 1 (Xfm t) - clamp 0 1 (Yfm t)) ∂μ|
              ≤ ∫ t, |P.ke s t * (clamp 0 1 (Xfm t) - clamp 0 1 (Yfm t))| ∂μ := by
            simpa only [Real.norm_eq_abs] using norm_integral_le_integral_norm (μ := μ)
              (fun t => P.ke s t * (clamp 0 1 (Xfm t) - clamp 0 1 (Yfm t)))
          _ ≤ ∫ t, P.keBound * |clamp 0 1 (Xfm t) - clamp 0 1 (Yfm t)| ∂μ := by
            have hsub_i : Integrable (fun t => P.ke s t * (clamp 0 1 (Xfm t) - clamp 0 1 (Yfm t))) μ := by
              have : (fun t => P.ke s t * (clamp 0 1 (Xfm t) - clamp 0 1 (Yfm t))) =
                  fun t => P.ke s t * clamp 0 1 (Xfm t) - P.ke s t * clamp 0 1 (Yfm t) := by funext t; ring
              rw [this]; exact hIx.sub hIy
            refine integral_mono hsub_i.abs (hi_df.const_mul P.keBound) fun t => ?_
            rw [abs_mul]; exact mul_le_mul_of_nonneg_right (P.hke_bound s t) (abs_nonneg _)
          _ = P.keBound * ∫ t, |clamp 0 1 (Xfm t) - clamp 0 1 (Yfm t)| ∂μ := integral_const_mul _ _
          _ ≤ P.keBound * df := mul_le_mul_of_nonneg_left hInt_df P.hkeB
      have hmul := mul_le_mul_of_nonneg_left hint_le (abs_nonneg P.βe)
      linarith
    have hnorm := hl2_dom ((contStep P u X).e - (contStep P u Y).e)
      ((|P.βe| * P.keBound) * df) |P.γe| 0 (X.e - Y.e) 0
      (mul_nonneg (mul_nonneg (abs_nonneg _) P.hkeB) (norm_nonneg _))
      (abs_nonneg _) le_rfl hdom
    linarith
  -- Row 2 (phase φ):
  have hrow2 : ‖(contStep P u X).φ - (contStep P u Y).φ‖ ≤
      (|P.βφ| * P.kφBound) * df + (|P.ηφ| * (|P.βφ| * P.kφBound)) * de + |P.γφ| * dφ := by
    let c2 := (|P.βφ| * P.kφBound) * df + (|P.ηφ| * (|P.βφ| * P.kφBound)) * de
    have hdom : ∀ᵐ s ∂μ, |((contStep P u X).φ - (contStep P u Y).φ) s| ≤
        c2 + |P.γφ| * |(X.φ - Y.φ) s| + 0 * |(0 : L2) s| := by
      filter_upwards [Lp.coeFn_sub (contStep P u X).φ (contStep P u Y).φ,
        (contStepPhi_memLp P X).coeFn_toLp, (contStepPhi_memLp P Y).coeFn_toLp,
        hXφ_ae, hYφ_ae, Lp.coeFn_sub X.φ Y.φ] with s hsub hXφ' hYφ' hXφ hYφ hsubφ
      rw [zero_mul, add_zero, hsub, Pi.sub_apply]; dsimp only [contStep]
      rw [hXφ', hYφ', contStepPhi_raw, contStepPhi_raw]
      refine (clamp_lipschitz (-(P.θ₀ / 2)) (P.θ₀ / 2) _ _).trans ?_
      have hIx : Integrable (fun t => P.kφ s t * (clamp 0 1 (Xfm t) + P.ηφ * clamp 0 P.E₀ (Xem t))) μ :=
        Integrable.of_bound ((continuous_kφ P).comp (continuous_const.prodMk continuous_id) |>.stronglyMeasurable.aestronglyMeasurable.mul
          (((continuous_clamp 0 1).comp_aestronglyMeasurable
            (Lp.aestronglyMeasurable X.f).stronglyMeasurable_mk.aestronglyMeasurable).add
           (((continuous_clamp 0 P.E₀).comp_aestronglyMeasurable
            (Lp.aestronglyMeasurable X.e).stronglyMeasurable_mk.aestronglyMeasurable).const_mul P.ηφ)))
          (P.kφBound * (1 + |P.ηφ| * P.E₀)) (Eventually.of_forall fun t => by
            rw [Real.norm_eq_abs, abs_mul]
            obtain ⟨hf0, hf1⟩ := clamp_mem_Icc zero_le_one (Xfm t)
            obtain ⟨he0, he1⟩ := clamp_mem_Icc P.hE₀.le (Xem t)
            have hsum : |clamp 0 1 (Xfm t) + P.ηφ * clamp 0 P.E₀ (Xem t)| ≤ 1 + |P.ηφ| * P.E₀ := by
              calc
                |clamp 0 1 (Xfm t) + P.ηφ * clamp 0 P.E₀ (Xem t)|
                    ≤ |clamp 0 1 (Xfm t)| + |P.ηφ * clamp 0 P.E₀ (Xem t)| := abs_add_le _ _
                _ = clamp 0 1 (Xfm t) + |P.ηφ| * clamp 0 P.E₀ (Xem t) := by
                  rw [abs_of_nonneg hf0, abs_mul, abs_of_nonneg he0]
                _ ≤ 1 + |P.ηφ| * P.E₀ := add_le_add hf1 (mul_le_mul_of_nonneg_left he1 (abs_nonneg _))
            exact mul_le_mul (P.hkφ_bound s t) hsum (abs_nonneg _) P.hkφB)
      have hIy : Integrable (fun t => P.kφ s t * (clamp 0 1 (Yfm t) + P.ηφ * clamp 0 P.E₀ (Yem t))) μ :=
        Integrable.of_bound ((continuous_kφ P).comp (continuous_const.prodMk continuous_id) |>.stronglyMeasurable.aestronglyMeasurable.mul
          (((continuous_clamp 0 1).comp_aestronglyMeasurable
            (Lp.aestronglyMeasurable Y.f).stronglyMeasurable_mk.aestronglyMeasurable).add
           (((continuous_clamp 0 P.E₀).comp_aestronglyMeasurable
            (Lp.aestronglyMeasurable Y.e).stronglyMeasurable_mk.aestronglyMeasurable).const_mul P.ηφ)))
          (P.kφBound * (1 + |P.ηφ| * P.E₀)) (Eventually.of_forall fun t => by
            rw [Real.norm_eq_abs, abs_mul]
            obtain ⟨hf0, hf1⟩ := clamp_mem_Icc zero_le_one (Yfm t)
            obtain ⟨he0, he1⟩ := clamp_mem_Icc P.hE₀.le (Yem t)
            have hsum : |clamp 0 1 (Yfm t) + P.ηφ * clamp 0 P.E₀ (Yem t)| ≤ 1 + |P.ηφ| * P.E₀ := by
              calc
                |clamp 0 1 (Yfm t) + P.ηφ * clamp 0 P.E₀ (Yem t)|
                    ≤ |clamp 0 1 (Yfm t)| + |P.ηφ * clamp 0 P.E₀ (Yem t)| := abs_add_le _ _
                _ = clamp 0 1 (Yfm t) + |P.ηφ| * clamp 0 P.E₀ (Yem t) := by
                  rw [abs_of_nonneg hf0, abs_mul, abs_of_nonneg he0]
                _ ≤ 1 + |P.ηφ| * P.E₀ := add_le_add hf1 (mul_le_mul_of_nonneg_left he1 (abs_nonneg _))
            exact mul_le_mul (P.hkφ_bound s t) hsum (abs_nonneg _) P.hkφB)
      have hdiff :
          (P.γφ * clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Xφm s) +
            P.βφ * ∫ t, P.kφ s t * (clamp 0 1 (Xfm t) + P.ηφ * clamp 0 P.E₀ (Xem t)) ∂μ + P.φ₀Bias s) -
          (P.γφ * clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Yφm s) +
            P.βφ * ∫ t, P.kφ s t * (clamp 0 1 (Yfm t) + P.ηφ * clamp 0 P.E₀ (Yem t)) ∂μ + P.φ₀Bias s) =
          P.γφ * ((X.φ - Y.φ) s) + P.βφ * ∫ t, P.kφ s t *
            ((clamp 0 1 (Xfm t) - clamp 0 1 (Yfm t)) +
              P.ηφ * (clamp 0 P.E₀ (Xem t) - clamp 0 P.E₀ (Yem t))) ∂μ := by
        rw [add_sub_add_right_eq_sub, hsubφ, Pi.sub_apply, hXφ, hYφ]
        have hfac :
            (P.γφ * X.φ s + P.βφ * ∫ t, P.kφ s t * (clamp 0 1 (Xfm t) + P.ηφ * clamp 0 P.E₀ (Xem t)) ∂μ) -
            (P.γφ * Y.φ s + P.βφ * ∫ t, P.kφ s t * (clamp 0 1 (Yfm t) + P.ηφ * clamp 0 P.E₀ (Yem t)) ∂μ) =
            P.γφ * (X.φ s - Y.φ s) + P.βφ *
              ((∫ t, P.kφ s t * (clamp 0 1 (Xfm t) + P.ηφ * clamp 0 P.E₀ (Xem t)) ∂μ) -
               (∫ t, P.kφ s t * (clamp 0 1 (Yfm t) + P.ηφ * clamp 0 P.E₀ (Yem t)) ∂μ)) := by ring
        rw [hfac, ← integral_sub hIx hIy]
        have heq : (fun t => P.kφ s t * (clamp 0 1 (Xfm t) + P.ηφ * clamp 0 P.E₀ (Xem t)) -
            P.kφ s t * (clamp 0 1 (Yfm t) + P.ηφ * clamp 0 P.E₀ (Yem t))) =
            fun t => P.kφ s t * ((clamp 0 1 (Xfm t) - clamp 0 1 (Yfm t)) +
              P.ηφ * (clamp 0 P.E₀ (Xem t) - clamp 0 P.E₀ (Yem t))) := by funext t; ring
        rw [heq]
      rw [hdiff]
      have htr := abs_add_le (P.γφ * (X.φ - Y.φ) s)
        (P.βφ * ∫ t, P.kφ s t * ((clamp 0 1 (Xfm t) - clamp 0 1 (Yfm t)) +
          P.ηφ * (clamp 0 P.E₀ (Xem t) - clamp 0 P.E₀ (Yem t))) ∂μ)
      rw [abs_mul, abs_mul] at htr
      have hi_df : Integrable (fun t => |clamp 0 1 (Xfm t) - clamp 0 1 (Yfm t)|) μ :=
        Integrable.congr (l2_integrable (X.f - Y.f)).abs (by
          filter_upwards [hXf_ae, hYf_ae, Lp.coeFn_sub X.f Y.f] with t hx hy hs'
          rw [hx, hy, hs', Pi.sub_apply])
      have hi_de : Integrable (fun t => |clamp 0 P.E₀ (Xem t) - clamp 0 P.E₀ (Yem t)|) μ :=
        Integrable.congr (l2_integrable (X.e - Y.e)).abs (by
          filter_upwards [hXe_ae, hYe_ae, Lp.coeFn_sub X.e Y.e] with t hx hy hs'
          rw [hx, hy, hs', Pi.sub_apply])
      have hint_le : |∫ t, P.kφ s t * ((clamp 0 1 (Xfm t) - clamp 0 1 (Yfm t)) +
            P.ηφ * (clamp 0 P.E₀ (Xem t) - clamp 0 P.E₀ (Yem t))) ∂μ| ≤
          P.kφBound * (df + |P.ηφ| * de) := by
        calc
          |∫ t, P.kφ s t * ((clamp 0 1 (Xfm t) - clamp 0 1 (Yfm t)) +
              P.ηφ * (clamp 0 P.E₀ (Xem t) - clamp 0 P.E₀ (Yem t))) ∂μ|
              ≤ ∫ t, |P.kφ s t * ((clamp 0 1 (Xfm t) - clamp 0 1 (Yfm t)) +
              P.ηφ * (clamp 0 P.E₀ (Xem t) - clamp 0 P.E₀ (Yem t)))| ∂μ := by
            simpa only [Real.norm_eq_abs] using norm_integral_le_integral_norm (μ := μ)
              (fun t => P.kφ s t * ((clamp 0 1 (Xfm t) - clamp 0 1 (Yfm t)) +
                P.ηφ * (clamp 0 P.E₀ (Xem t) - clamp 0 P.E₀ (Yem t))))
          _ ≤ ∫ t, P.kφBound * (|clamp 0 1 (Xfm t) - clamp 0 1 (Yfm t)| +
              |P.ηφ| * |clamp 0 P.E₀ (Xem t) - clamp 0 P.E₀ (Yem t)|) ∂μ := by
            have hsub_i : Integrable (fun t => P.kφ s t * ((clamp 0 1 (Xfm t) - clamp 0 1 (Yfm t)) +
                P.ηφ * (clamp 0 P.E₀ (Xem t) - clamp 0 P.E₀ (Yem t)))) μ := by
              have : (fun t => P.kφ s t * ((clamp 0 1 (Xfm t) - clamp 0 1 (Yfm t)) +
                  P.ηφ * (clamp 0 P.E₀ (Xem t) - clamp 0 P.E₀ (Yem t)))) =
                  fun t => P.kφ s t * (clamp 0 1 (Xfm t) + P.ηφ * clamp 0 P.E₀ (Xem t)) -
                    P.kφ s t * (clamp 0 1 (Yfm t) + P.ηφ * clamp 0 P.E₀ (Yem t)) := by funext t; ring
              rw [this]; exact hIx.sub hIy
            refine integral_mono hsub_i.abs ((hi_df.add (hi_de.const_mul |P.ηφ|)).const_mul P.kφBound)
              fun t => ?_
            rw [abs_mul]
            have htr' : |(clamp 0 1 (Xfm t) - clamp 0 1 (Yfm t)) +
                P.ηφ * (clamp 0 P.E₀ (Xem t) - clamp 0 P.E₀ (Yem t))| ≤
                |clamp 0 1 (Xfm t) - clamp 0 1 (Yfm t)| +
                |P.ηφ| * |clamp 0 P.E₀ (Xem t) - clamp 0 P.E₀ (Yem t)| := by
              simpa [abs_mul] using abs_add_le (clamp 0 1 (Xfm t) - clamp 0 1 (Yfm t))
                (P.ηφ * (clamp 0 P.E₀ (Xem t) - clamp 0 P.E₀ (Yem t)))
            exact mul_le_mul (P.hkφ_bound s t) htr' (abs_nonneg _) P.hkφB
          _ = P.kφBound * ((∫ t, |clamp 0 1 (Xfm t) - clamp 0 1 (Yfm t)| ∂μ) +
              |P.ηφ| * ∫ t, |clamp 0 P.E₀ (Xem t) - clamp 0 P.E₀ (Yem t)| ∂μ) := by
            rw [integral_const_mul, integral_add hi_df (hi_de.const_mul _), integral_const_mul]
          _ ≤ P.kφBound * (df + |P.ηφ| * de) :=
            mul_le_mul_of_nonneg_left (add_le_add hInt_df (mul_le_mul_of_nonneg_left hInt_de (abs_nonneg _)))
              P.hkφB
      have hmul := mul_le_mul_of_nonneg_left hint_le (abs_nonneg P.βφ)
      have hrhs : |P.βφ| * (P.kφBound * (df + |P.ηφ| * de)) = c2 := by dsimp [c2]; ring
      linarith
    have hc2_nn : 0 ≤ c2 :=
      add_nonneg (mul_nonneg (mul_nonneg (abs_nonneg _) P.hkφB) (norm_nonneg _))
        (mul_nonneg (mul_nonneg (abs_nonneg _) (mul_nonneg (abs_nonneg _) P.hkφB)) (norm_nonneg _))
    have hnorm := hl2_dom ((contStep P u X).φ - (contStep P u Y).φ)
      c2 |P.γφ| 0 (X.φ - Y.φ) 0 hc2_nn (abs_nonneg _) le_rfl hdom
    linarith
  -- Combine weighted rows into weightedRowGain
  have hcombine : ∀ (r : Fin 3) (v c0 c1 c2 : ℝ),
      0 ≤ c0 → 0 ≤ c1 → 0 ≤ c2 →
      c0 = P.gainMatrix r 0 → c1 = P.gainMatrix r 1 → c2 = P.gainMatrix r 2 →
      v ≤ c0 * df + c1 * de + c2 * dφ →
      ω r * v ≤ weightedRowGain P.gainMatrix ω * D := by
    intro r v c0 c1 c2 hc0 hc1 hc2 h0 h1 h2 hv
    have hm := mul_le_mul_of_nonneg_left hv (hω r).le
    have hsplit : ω r * (c0 * df + c1 * de + c2 * dφ) =
        (ω r / ω 0 * c0) * (ω 0 * df) + (ω r / ω 1 * c1) * (ω 1 * de) +
          (ω r / ω 2 * c2) * (ω 2 * dφ) := by
      field_simp [(hω 0).ne', (hω 1).ne', (hω 2).ne']
    have hbound :
        (ω r / ω 0 * c0) * (ω 0 * df) + (ω r / ω 1 * c1) * (ω 1 * de) +
          (ω r / ω 2 * c2) * (ω 2 * dφ) ≤
        (∑ j : Fin 3, (ω r / ω j) * P.gainMatrix r j) * D := by
      rw [Fin.sum_univ_three, ← h0, ← h1, ← h2]
      have b0 := mul_le_mul_of_nonneg_left hDf (mul_nonneg (div_nonneg (hω r).le (hω 0).le) hc0)
      have b1 := mul_le_mul_of_nonneg_left hDe (mul_nonneg (div_nonneg (hω r).le (hω 1).le) hc1)
      have b2 := mul_le_mul_of_nonneg_left hDφ (mul_nonneg (div_nonneg (hω r).le (hω 2).le) hc2)
      linarith
    have hQ := mul_le_mul_of_nonneg_right (weightedRowGain_ge P.gainMatrix ω r) hD0
    linarith
  unfold contWeightedDist
  refine max_le ?_ (max_le ?_ ?_)
  · exact hcombine 0 _ P.qGain (2 * P.qGain / P.ν) (2 * P.qGain * Real.tan P.θ₀)
      hq0 (div_nonneg (by linarith) P.hν.le) (mul_nonneg (by linarith) htan0) rfl rfl rfl hrow0
  · exact hcombine 1 _ (|P.βe| * P.keBound) |P.γe| 0
      (mul_nonneg (abs_nonneg _) P.hkeB) (abs_nonneg _) le_rfl rfl rfl rfl (by linarith)
  · exact hcombine 2 _ (|P.βφ| * P.kφBound) (|P.ηφ| * (|P.βφ| * P.kφBound)) |P.γφ|
      (mul_nonneg (abs_nonneg _) P.hkφB)
      (mul_nonneg (abs_nonneg _) (mul_nonneg (abs_nonneg _) P.hkφB))
      (abs_nonneg _) rfl rfl rfl hrow2

/-- Grid consistency bound on piecewise-constant lifted states (`thm:joint-energy-phase-bridge`):
for every discrete box state `X̂ ∈ DiscBoxState P N`,
`‖J_N (T̂_{N,u} X̂) - T_u (J_N X̂)‖_ω ≤ D_ω / N`. -/
theorem grid_consistency_on_lifted (P : JointBridgeParams) {N : ℕ} (hN : 0 < N) (u : ℝ)
    (ω : Fin 3 → ℝ) (hω : ∀ r, 0 < ω r) (X : DiscBoxState P N) :
    contWeightedDist ω (liftBoxState hN (discStep P hN u X))
      (contStep P u (liftBoxState hN X)) ≤ P.Domega ω / (N : ℝ) := by
  have hNpos : (0 : ℝ) < N := Nat.cast_pos.mpr hN
  let Y := liftBoxState hN X
  let Yfm := (Lp.aestronglyMeasurable Y.f).mk Y.f
  let Yem := (Lp.aestronglyMeasurable Y.e).mk Y.e
  let Yφm := (Lp.aestronglyMeasurable Y.φ).mk Y.φ
  have hYf_mk : Yfm =ᵐ[μ] Y.f := (Lp.aestronglyMeasurable Y.f).ae_eq_mk.symm
  have hYe_mk : Yem =ᵐ[μ] Y.e := (Lp.aestronglyMeasurable Y.e).ae_eq_mk.symm
  have hYφ_mk : Yφm =ᵐ[μ] Y.φ := (Lp.aestronglyMeasurable Y.φ).ae_eq_mk.symm
  have hYf_ae : (fun s => clamp 0 1 (Yfm s)) =ᵐ[μ] liftFun hN X.f := by
    filter_upwards [hYf_mk, liftN_ae hN X.f] with s h1 h2
    rw [h1]; dsimp only [Y, liftBoxState]; rw [h2, liftFun, clamp_eq_self (X.hf _).1 (X.hf _).2]
  have hYe_ae : (fun s => clamp 0 P.E₀ (Yem s)) =ᵐ[μ] liftFun hN X.e := by
    filter_upwards [hYe_mk, liftN_ae hN X.e] with s h1 h2
    rw [h1]; dsimp only [Y, liftBoxState]; rw [h2, liftFun, clamp_eq_self (X.he _).1 (X.he _).2]
  have hYφ_ae : (fun s => clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Yφm s)) =ᵐ[μ] liftFun hN X.φ := by
    filter_upwards [hYφ_mk, liftN_ae hN X.φ] with s h1 h2
    rw [h1]; dsimp only [Y, liftBoxState]; rw [h2, liftFun, clamp_eq_self (X.hφ _).1 (X.hφ _).2]
  -- (1) Coherence row: nonlinear weight lifts EXACTLY on piecewise-constant profiles!
  have hF_err : ‖(liftBoxState hN (discStep P hN u X)).f - (contStep P u Y).f‖ ≤ P.La / (2 * (N : ℝ)) := by
    have hEq : (liftBoxState hN (discStep P hN u X)).f - (contStep P u Y).f =
        ((liftFun_memLp hN (discStep P hN u X).f).sub (contStepF_memLp P u Y)).toLp
          (fun s => liftFun hN (discStep P hN u X).f s - contStepF_raw P u Y s) := by
      apply Lp.ext
      filter_upwards [Lp.coeFn_sub (liftN hN (discStep P hN u X).f) (contStep P u Y).f,
        liftN_ae hN (discStep P hN u X).f, (contStepF_memLp P u Y).coeFn_toLp,
        ((liftFun_memLp hN (discStep P hN u X).f).sub (contStepF_memLp P u Y)).coeFn_toLp]
        with s h1 h2 h3 h4
      dsimp only [liftBoxState]
      rw [h1, Pi.sub_apply, h2]
      dsimp only [contStep]
      rw [h3]
      exact h4.symm
    rw [hEq]
    refine norm_toLp_le_of_bound _ (div_nonneg P.hLa (mul_nonneg zero_le_two hNpos.le)) ?_
    filter_upwards [ae_restrict_mem measurableSet_Icc, hYe_ae, hYφ_ae] with s hs hYes hYφs
    -- Exact lift of nonlinear weight integral on piecewise-constant profiles
    have hint_eq :
        ∫ t, weightVal P.ν (clamp 0 P.E₀ (Yem s)) (clamp 0 P.E₀ (Yem t))
            (clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Yφm s)) (clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Yφm t)) *
            clamp 0 1 (Yfm t) ∂μ =
        (N : ℝ)⁻¹ * ∑ j : Fin N, weightVal P.ν (X.e (cellIdx hN s)) (X.e j)
          (X.φ (cellIdx hN s)) (X.φ j) * X.f j := by
      have hae_t : (fun t => weightVal P.ν (clamp 0 P.E₀ (Yem s)) (clamp 0 P.E₀ (Yem t))
          (clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Yφm s)) (clamp (-(P.θ₀ / 2)) (P.θ₀ / 2) (Yφm t)) *
          clamp 0 1 (Yfm t)) =ᵐ[μ]
          fun t => weightVal P.ν (X.e (cellIdx hN s)) (X.e (cellIdx hN t))
            (X.φ (cellIdx hN s)) (X.φ (cellIdx hN t)) * X.f (cellIdx hN t) := by
        filter_upwards [hYe_ae, hYφ_ae, hYf_ae] with t hte htφ htf
        rw [hYes, hYφs, hte, htφ, htf]; rfl
      rw [integral_congr_ae hae_t]
      exact integral_comp_cellIdx hN (fun j =>
        weightVal P.ν (X.e (cellIdx hN s)) (X.e j) (X.φ (cellIdx hN s)) (X.φ j) * X.f j)
    dsimp only [liftFun, discStep, contStepF_raw]
    rw [hint_eq]
    refine (clamp_lipschitz 0 1 _ _).trans ?_
    have hcancel :
        (P.κ * ((N : ℝ)⁻¹ * ∑ j : Fin N, weightVal P.ν (X.e (cellIdx hN s)) (X.e j)
            (X.φ (cellIdx hN s)) (X.φ j) * X.f j) + P.aBias (cellMid N (cellIdx hN s)) + u) -
        (P.κ * ((N : ℝ)⁻¹ * ∑ j : Fin N, weightVal P.ν (X.e (cellIdx hN s)) (X.e j)
            (X.φ (cellIdx hN s)) (X.φ j) * X.f j) + P.aBias s + u) =
        P.aBias (cellMid N (cellIdx hN s)) - P.aBias s := by ring
    rw [hcancel]
    calc
      |P.aBias (cellMid N (cellIdx hN s)) - P.aBias s|
          ≤ P.La * |cellMid N (cellIdx hN s) - s| := P.ha_lip _ _
      _ = P.La * |s - cellMid N (cellIdx hN s)| := by rw [abs_sub_comm]
      _ ≤ P.La * (1 / (2 * (N : ℝ))) := mul_le_mul_of_nonneg_left (dist_cellMid_le hN hs.1 hs.2) P.hLa
      _ = P.La / (2 * (N : ℝ)) := by ring
  -- (2) Energy row: local memory lifts exactly, kernel error ≤ L_e^k / N, bias error ≤ L_{e_0}/(2N)
  have hE_err : ‖(liftBoxState hN (discStep P hN u X)).e - (contStep P u Y).e‖ ≤
      (|P.βe| * P.Lke + P.Le₀ / 2) / (N : ℝ) := by
    have hEq : (liftBoxState hN (discStep P hN u X)).e - (contStep P u Y).e =
        ((liftFun_memLp hN (discStep P hN u X).e).sub (contStepE_memLp P Y)).toLp
          (fun s => liftFun hN (discStep P hN u X).e s - contStepE_raw P Y s) := by
      apply Lp.ext
      filter_upwards [Lp.coeFn_sub (liftN hN (discStep P hN u X).e) (contStep P u Y).e,
        liftN_ae hN (discStep P hN u X).e, (contStepE_memLp P Y).coeFn_toLp,
        ((liftFun_memLp hN (discStep P hN u X).e).sub (contStepE_memLp P Y)).coeFn_toLp]
        with s h1 h2 h3 h4
      dsimp only [liftBoxState]
      rw [h1, Pi.sub_apply, h2]
      dsimp only [contStep]
      rw [h3]
      exact h4.symm
    rw [hEq]
    refine norm_toLp_le_of_bound _
      (div_nonneg (add_nonneg (mul_nonneg (abs_nonneg _) P.hLke) (div_nonneg P.hLe₀ zero_le_two)) hNpos.le) ?_
    filter_upwards [ae_restrict_mem measurableSet_Icc, hYe_ae] with s hs hYes
    have hdisc_int :
        (N : ℝ)⁻¹ * ∑ j : Fin N, P.ke (cellMid N (cellIdx hN s)) (cellMid N j) * X.f j =
        ∫ t, P.ke (cellMid N (cellIdx hN s)) (cellMid N (cellIdx hN t)) * liftFun hN X.f t ∂μ :=
      (integral_comp_cellIdx hN (fun j => P.ke (cellMid N (cellIdx hN s)) (cellMid N j) * X.f j)).symm
    have hcont_int : ∫ t, P.ke s t * clamp 0 1 (Yfm t) ∂μ =
        ∫ t, P.ke s t * liftFun hN X.f t ∂μ := by
      refine integral_congr_ae ?_
      filter_upwards [hYf_ae] with t ht; rw [ht]
    dsimp only [liftFun, discStep, contStepE_raw]
    rw [hYes, liftFun, hdisc_int, hcont_int]
    refine (clamp_lipschitz 0 P.E₀ _ _).trans ?_
    have hI1 : Integrable (fun t => P.ke (cellMid N (cellIdx hN s)) (cellMid N (cellIdx hN t)) *
        liftFun hN X.f t) μ := by
      have hmeas : Measurable (fun t => P.ke (cellMid N (cellIdx hN s)) (cellMid N (cellIdx hN t)) *
          liftFun hN X.f t) := by
        have hidx : Measurable (cellIdx hN) :=
          measurable_cellIdx hN
        exact (measurable_of_finite (fun j => P.ke (cellMid N (cellIdx hN s)) (cellMid N j) * X.f j)).comp hidx
      exact Integrable.of_bound hmeas.aestronglyMeasurable P.keBound (Eventually.of_forall fun t => by
        rw [Real.norm_eq_abs, abs_mul, liftFun, abs_of_nonneg (X.hf _).1]
        exact (mul_le_mul (P.hke_bound _ _) (X.hf _).2 (X.hf _).1 P.hkeB).trans_eq (mul_one _))
    have hI2 : Integrable (fun t => P.ke s t * liftFun hN X.f t) μ := by
      have hmeas : Measurable (fun t => P.ke s t * liftFun hN X.f t) := by
        have hidx : Measurable (cellIdx hN) :=
          measurable_cellIdx hN
        exact ((continuous_ke P).comp (continuous_const.prodMk continuous_id)).measurable.mul
          ((measurable_of_finite X.f).comp hidx)
      exact Integrable.of_bound hmeas.aestronglyMeasurable P.keBound (Eventually.of_forall fun t => by
        rw [Real.norm_eq_abs, abs_mul, liftFun, abs_of_nonneg (X.hf _).1]
        exact (mul_le_mul (P.hke_bound _ _) (X.hf _).2 (X.hf _).1 P.hkeB).trans_eq (mul_one _))
    have hdiff :
        (P.γe * X.e (cellIdx hN s) + P.βe * ∫ t, P.ke (cellMid N (cellIdx hN s)) (cellMid N (cellIdx hN t)) *
            liftFun hN X.f t ∂μ + P.e₀Bias (cellMid N (cellIdx hN s))) -
        (P.γe * X.e (cellIdx hN s) + P.βe * ∫ t, P.ke s t * liftFun hN X.f t ∂μ + P.e₀Bias s) =
        P.βe * ∫ t, (P.ke (cellMid N (cellIdx hN s)) (cellMid N (cellIdx hN t)) - P.ke s t) *
            liftFun hN X.f t ∂μ + (P.e₀Bias (cellMid N (cellIdx hN s)) - P.e₀Bias s) := by
      have hfac :
          (P.γe * X.e (cellIdx hN s) + P.βe * ∫ t, P.ke (cellMid N (cellIdx hN s)) (cellMid N (cellIdx hN t)) *
              liftFun hN X.f t ∂μ + P.e₀Bias (cellMid N (cellIdx hN s))) -
          (P.γe * X.e (cellIdx hN s) + P.βe * ∫ t, P.ke s t * liftFun hN X.f t ∂μ + P.e₀Bias s) =
          P.βe * ((∫ t, P.ke (cellMid N (cellIdx hN s)) (cellMid N (cellIdx hN t)) * liftFun hN X.f t ∂μ) -
            (∫ t, P.ke s t * liftFun hN X.f t ∂μ)) +
            (P.e₀Bias (cellMid N (cellIdx hN s)) - P.e₀Bias s) := by ring
      rw [hfac, ← integral_sub hI1 hI2]
      have heq : (fun t => P.ke (cellMid N (cellIdx hN s)) (cellMid N (cellIdx hN t)) * liftFun hN X.f t -
          P.ke s t * liftFun hN X.f t) =
          fun t => (P.ke (cellMid N (cellIdx hN s)) (cellMid N (cellIdx hN t)) - P.ke s t) * liftFun hN X.f t := by
        funext t; ring
      rw [heq]
    rw [hdiff]
    have htr := abs_add_le
      (P.βe * ∫ t, (P.ke (cellMid N (cellIdx hN s)) (cellMid N (cellIdx hN t)) - P.ke s t) *
        liftFun hN X.f t ∂μ)
      (P.e₀Bias (cellMid N (cellIdx hN s)) - P.e₀Bias s)
    rw [abs_mul] at htr
    have hker : |∫ t, (P.ke (cellMid N (cellIdx hN s)) (cellMid N (cellIdx hN t)) - P.ke s t) *
        liftFun hN X.f t ∂μ| ≤ P.Lke / (N : ℝ) := by
      calc
        |∫ t, (P.ke (cellMid N (cellIdx hN s)) (cellMid N (cellIdx hN t)) - P.ke s t) *
            liftFun hN X.f t ∂μ|
            ≤ ∫ t, |(P.ke (cellMid N (cellIdx hN s)) (cellMid N (cellIdx hN t)) - P.ke s t) *
            liftFun hN X.f t| ∂μ := by
          simpa only [Real.norm_eq_abs] using norm_integral_le_integral_norm (μ := μ)
            (fun t => (P.ke (cellMid N (cellIdx hN s)) (cellMid N (cellIdx hN t)) - P.ke s t) *
              liftFun hN X.f t)
        _ ≤ ∫ _t, P.Lke / (N : ℝ) ∂μ := by
          have hsub_i : Integrable (fun t => (P.ke (cellMid N (cellIdx hN s)) (cellMid N (cellIdx hN t)) -
              P.ke s t) * liftFun hN X.f t) μ := by
            have : (fun t => (P.ke (cellMid N (cellIdx hN s)) (cellMid N (cellIdx hN t)) - P.ke s t) *
                liftFun hN X.f t) =
                fun t => P.ke (cellMid N (cellIdx hN s)) (cellMid N (cellIdx hN t)) * liftFun hN X.f t -
                  P.ke s t * liftFun hN X.f t := by funext t; ring
            rw [this]; exact hI1.sub hI2
          refine integral_mono_ae hsub_i.abs (integrable_const _) ?_
          filter_upwards [ae_restrict_mem measurableSet_Icc] with t ht
          rw [abs_mul, liftFun, abs_of_nonneg (X.hf _).1]
          have hlip := P.hke_lip (cellMid N (cellIdx hN s)) s (cellMid N (cellIdx hN t)) t
          rw [abs_sub_comm (cellMid N (cellIdx hN s)) s, abs_sub_comm (cellMid N (cellIdx hN t)) t] at hlip
          have hs_d := dist_cellMid_le hN hs.1 hs.2
          have ht_d := dist_cellMid_le hN ht.1 ht.2
          have hsum_d : |s - cellMid N (cellIdx hN s)| + |t - cellMid N (cellIdx hN t)| ≤ 1 / (N : ℝ) := by
            linarith [show 1 / (2 * (N : ℝ)) + 1 / (2 * (N : ℝ)) = 1 / (N : ℝ) by ring]
          have hk_le : |P.ke (cellMid N (cellIdx hN s)) (cellMid N (cellIdx hN t)) - P.ke s t| ≤
              P.Lke / (N : ℝ) := by
            have := mul_le_mul_of_nonneg_left hsum_d P.hLke
            linarith [show P.Lke * (1 / (N : ℝ)) = P.Lke / (N : ℝ) by ring]
          exact (mul_le_mul hk_le (X.hf _).2 (X.hf _).1 (div_nonneg P.hLke hNpos.le)).trans_eq (mul_one _)
        _ = P.Lke / (N : ℝ) := by simp [integral_const]
    have hbias : |P.e₀Bias (cellMid N (cellIdx hN s)) - P.e₀Bias s| ≤ P.Le₀ / (2 * (N : ℝ)) := by
      have h1 := P.he₀_lip (cellMid N (cellIdx hN s)) s
      rw [abs_sub_comm (cellMid N (cellIdx hN s)) s] at h1
      have h2 := mul_le_mul_of_nonneg_left (dist_cellMid_le hN hs.1 hs.2) P.hLe₀
      linarith [show P.Le₀ * (1 / (2 * (N : ℝ))) = P.Le₀ / (2 * (N : ℝ)) by ring]
    have hmul := mul_le_mul_of_nonneg_left hker (abs_nonneg P.βe)
    have hrhs : |P.βe| * (P.Lke / (N : ℝ)) + P.Le₀ / (2 * (N : ℝ)) =
        (|P.βe| * P.Lke + P.Le₀ / 2) / (N : ℝ) := by ring
    linarith
  -- (3) Phase row: local memory lifts exactly, kernel error ≤ L_φ^k (1 + |η_φ| E_0) / N, bias ≤ L_{φ_0}/(2N)
  have hPhi_err : ‖(liftBoxState hN (discStep P hN u X)).φ - (contStep P u Y).φ‖ ≤
      (|P.βφ| * P.Lkφ * (1 + |P.ηφ| * P.E₀) + P.Lφ₀ / 2) / (N : ℝ) := by
    have hEq : (liftBoxState hN (discStep P hN u X)).φ - (contStep P u Y).φ =
        ((liftFun_memLp hN (discStep P hN u X).φ).sub (contStepPhi_memLp P Y)).toLp
          (fun s => liftFun hN (discStep P hN u X).φ s - contStepPhi_raw P Y s) := by
      apply Lp.ext
      filter_upwards [Lp.coeFn_sub (liftN hN (discStep P hN u X).φ) (contStep P u Y).φ,
        liftN_ae hN (discStep P hN u X).φ, (contStepPhi_memLp P Y).coeFn_toLp,
        ((liftFun_memLp hN (discStep P hN u X).φ).sub (contStepPhi_memLp P Y)).coeFn_toLp]
        with s h1 h2 h3 h4
      dsimp only [liftBoxState]
      rw [h1, Pi.sub_apply, h2]
      dsimp only [contStep]
      rw [h3]
      exact h4.symm
    rw [hEq]
    refine norm_toLp_le_of_bound _
      (div_nonneg (add_nonneg (mul_nonneg (mul_nonneg (abs_nonneg _) P.hLkφ)
        (add_nonneg zero_le_one (mul_nonneg (abs_nonneg _) P.hE₀.le)))
        (div_nonneg P.hLφ₀ zero_le_two)) hNpos.le) ?_
    filter_upwards [ae_restrict_mem measurableSet_Icc, hYφ_ae] with s hs hYφs
    have hdisc_int :
        (N : ℝ)⁻¹ * ∑ j : Fin N, P.kφ (cellMid N (cellIdx hN s)) (cellMid N j) * (X.f j + P.ηφ * X.e j) =
        ∫ t, P.kφ (cellMid N (cellIdx hN s)) (cellMid N (cellIdx hN t)) *
          (liftFun hN X.f t + P.ηφ * liftFun hN X.e t) ∂μ :=
      (integral_comp_cellIdx hN (fun j =>
        P.kφ (cellMid N (cellIdx hN s)) (cellMid N j) * (X.f j + P.ηφ * X.e j))).symm
    have hcont_int : ∫ t, P.kφ s t * (clamp 0 1 (Yfm t) + P.ηφ * clamp 0 P.E₀ (Yem t)) ∂μ =
        ∫ t, P.kφ s t * (liftFun hN X.f t + P.ηφ * liftFun hN X.e t) ∂μ := by
      refine integral_congr_ae ?_
      filter_upwards [hYf_ae, hYe_ae] with t htf hte; rw [htf, hte]
    dsimp only [liftFun, discStep, contStepPhi_raw]
    rw [hYφs, liftFun, hdisc_int, hcont_int]
    refine (clamp_lipschitz (-(P.θ₀ / 2)) (P.θ₀ / 2) _ _).trans ?_
    have hfe_bound : ∀ t : ℝ, |liftFun hN X.f t + P.ηφ * liftFun hN X.e t| ≤ 1 + |P.ηφ| * P.E₀ := by
      intro t
      calc
        |liftFun hN X.f t + P.ηφ * liftFun hN X.e t|
            ≤ |liftFun hN X.f t| + |P.ηφ * liftFun hN X.e t| := abs_add_le _ _
        _ = liftFun hN X.f t + |P.ηφ| * liftFun hN X.e t := by
          rw [liftFun, liftFun, abs_of_nonneg (X.hf _).1, abs_mul, abs_of_nonneg (X.he _).1]
        _ ≤ 1 + |P.ηφ| * P.E₀ := add_le_add (X.hf _).2 (mul_le_mul_of_nonneg_left (X.he _).2 (abs_nonneg _))
    have hI1 : Integrable (fun t => P.kφ (cellMid N (cellIdx hN s)) (cellMid N (cellIdx hN t)) *
        (liftFun hN X.f t + P.ηφ * liftFun hN X.e t)) μ := by
      have hmeas : Measurable (fun t => P.kφ (cellMid N (cellIdx hN s)) (cellMid N (cellIdx hN t)) *
          (liftFun hN X.f t + P.ηφ * liftFun hN X.e t)) := by
        have hidx : Measurable (cellIdx hN) :=
          measurable_cellIdx hN
        exact (measurable_of_finite (fun j => P.kφ (cellMid N (cellIdx hN s)) (cellMid N j) *
          (X.f j + P.ηφ * X.e j))).comp hidx
      exact Integrable.of_bound hmeas.aestronglyMeasurable (P.kφBound * (1 + |P.ηφ| * P.E₀))
        (Eventually.of_forall fun t => by
          rw [Real.norm_eq_abs, abs_mul]
          exact mul_le_mul (P.hkφ_bound _ _) (hfe_bound t) (abs_nonneg _) P.hkφB)
    have hI2 : Integrable (fun t => P.kφ s t * (liftFun hN X.f t + P.ηφ * liftFun hN X.e t)) μ := by
      have hmeas : Measurable (fun t => P.kφ s t * (liftFun hN X.f t + P.ηφ * liftFun hN X.e t)) := by
        have hidx : Measurable (cellIdx hN) :=
          measurable_cellIdx hN
        exact ((continuous_kφ P).comp (continuous_const.prodMk continuous_id)).measurable.mul
          ((measurable_of_finite (fun j => X.f j + P.ηφ * X.e j)).comp hidx)
      exact Integrable.of_bound hmeas.aestronglyMeasurable (P.kφBound * (1 + |P.ηφ| * P.E₀))
        (Eventually.of_forall fun t => by
          rw [Real.norm_eq_abs, abs_mul]
          exact mul_le_mul (P.hkφ_bound _ _) (hfe_bound t) (abs_nonneg _) P.hkφB)
    have hdiff :
        (P.γφ * X.φ (cellIdx hN s) + P.βφ * ∫ t, P.kφ (cellMid N (cellIdx hN s)) (cellMid N (cellIdx hN t)) *
            (liftFun hN X.f t + P.ηφ * liftFun hN X.e t) ∂μ + P.φ₀Bias (cellMid N (cellIdx hN s))) -
        (P.γφ * X.φ (cellIdx hN s) + P.βφ * ∫ t, P.kφ s t * (liftFun hN X.f t + P.ηφ * liftFun hN X.e t) ∂μ +
            P.φ₀Bias s) =
        P.βφ * ∫ t, (P.kφ (cellMid N (cellIdx hN s)) (cellMid N (cellIdx hN t)) - P.kφ s t) *
            (liftFun hN X.f t + P.ηφ * liftFun hN X.e t) ∂μ +
          (P.φ₀Bias (cellMid N (cellIdx hN s)) - P.φ₀Bias s) := by
      have hfac :
          (P.γφ * X.φ (cellIdx hN s) + P.βφ * ∫ t, P.kφ (cellMid N (cellIdx hN s)) (cellMid N (cellIdx hN t)) *
              (liftFun hN X.f t + P.ηφ * liftFun hN X.e t) ∂μ + P.φ₀Bias (cellMid N (cellIdx hN s))) -
          (P.γφ * X.φ (cellIdx hN s) + P.βφ * ∫ t, P.kφ s t * (liftFun hN X.f t + P.ηφ * liftFun hN X.e t) ∂μ +
              P.φ₀Bias s) =
          P.βφ * ((∫ t, P.kφ (cellMid N (cellIdx hN s)) (cellMid N (cellIdx hN t)) *
              (liftFun hN X.f t + P.ηφ * liftFun hN X.e t) ∂μ) -
            (∫ t, P.kφ s t * (liftFun hN X.f t + P.ηφ * liftFun hN X.e t) ∂μ)) +
            (P.φ₀Bias (cellMid N (cellIdx hN s)) - P.φ₀Bias s) := by ring
      rw [hfac, ← integral_sub hI1 hI2]
      have heq : (fun t => P.kφ (cellMid N (cellIdx hN s)) (cellMid N (cellIdx hN t)) *
            (liftFun hN X.f t + P.ηφ * liftFun hN X.e t) -
          P.kφ s t * (liftFun hN X.f t + P.ηφ * liftFun hN X.e t)) =
          fun t => (P.kφ (cellMid N (cellIdx hN s)) (cellMid N (cellIdx hN t)) - P.kφ s t) *
            (liftFun hN X.f t + P.ηφ * liftFun hN X.e t) := by funext t; ring
      rw [heq]
    rw [hdiff]
    have htr := abs_add_le
      (P.βφ * ∫ t, (P.kφ (cellMid N (cellIdx hN s)) (cellMid N (cellIdx hN t)) - P.kφ s t) *
        (liftFun hN X.f t + P.ηφ * liftFun hN X.e t) ∂μ)
      (P.φ₀Bias (cellMid N (cellIdx hN s)) - P.φ₀Bias s)
    rw [abs_mul] at htr
    have hker : |∫ t, (P.kφ (cellMid N (cellIdx hN s)) (cellMid N (cellIdx hN t)) - P.kφ s t) *
        (liftFun hN X.f t + P.ηφ * liftFun hN X.e t) ∂μ| ≤
        (P.Lkφ * (1 + |P.ηφ| * P.E₀)) / (N : ℝ) := by
      calc
        |∫ t, (P.kφ (cellMid N (cellIdx hN s)) (cellMid N (cellIdx hN t)) - P.kφ s t) *
            (liftFun hN X.f t + P.ηφ * liftFun hN X.e t) ∂μ|
            ≤ ∫ t, |(P.kφ (cellMid N (cellIdx hN s)) (cellMid N (cellIdx hN t)) - P.kφ s t) *
            (liftFun hN X.f t + P.ηφ * liftFun hN X.e t)| ∂μ := by
          simpa only [Real.norm_eq_abs] using norm_integral_le_integral_norm (μ := μ)
            (fun t => (P.kφ (cellMid N (cellIdx hN s)) (cellMid N (cellIdx hN t)) - P.kφ s t) *
              (liftFun hN X.f t + P.ηφ * liftFun hN X.e t))
        _ ≤ ∫ _t, (P.Lkφ * (1 + |P.ηφ| * P.E₀)) / (N : ℝ) ∂μ := by
          have hsub_i : Integrable (fun t => (P.kφ (cellMid N (cellIdx hN s)) (cellMid N (cellIdx hN t)) -
              P.kφ s t) * (liftFun hN X.f t + P.ηφ * liftFun hN X.e t)) μ := by
            have : (fun t => (P.kφ (cellMid N (cellIdx hN s)) (cellMid N (cellIdx hN t)) - P.kφ s t) *
                (liftFun hN X.f t + P.ηφ * liftFun hN X.e t)) =
                fun t => P.kφ (cellMid N (cellIdx hN s)) (cellMid N (cellIdx hN t)) *
                  (liftFun hN X.f t + P.ηφ * liftFun hN X.e t) -
                  P.kφ s t * (liftFun hN X.f t + P.ηφ * liftFun hN X.e t) := by funext t; ring
            rw [this]; exact hI1.sub hI2
          refine integral_mono_ae hsub_i.abs (integrable_const _) ?_
          filter_upwards [ae_restrict_mem measurableSet_Icc] with t ht
          rw [abs_mul]
          have hlip := P.hkφ_lip (cellMid N (cellIdx hN s)) s (cellMid N (cellIdx hN t)) t
          rw [abs_sub_comm (cellMid N (cellIdx hN s)) s, abs_sub_comm (cellMid N (cellIdx hN t)) t] at hlip
          have hsum_d : |s - cellMid N (cellIdx hN s)| + |t - cellMid N (cellIdx hN t)| ≤ 1 / (N : ℝ) := by
            linarith [dist_cellMid_le hN hs.1 hs.2, dist_cellMid_le hN ht.1 ht.2,
              show 1 / (2 * (N : ℝ)) + 1 / (2 * (N : ℝ)) = 1 / (N : ℝ) by ring]
          have hk_le : |P.kφ (cellMid N (cellIdx hN s)) (cellMid N (cellIdx hN t)) - P.kφ s t| ≤
              P.Lkφ / (N : ℝ) := by
            have := mul_le_mul_of_nonneg_left hsum_d P.hLkφ
            linarith [show P.Lkφ * (1 / (N : ℝ)) = P.Lkφ / (N : ℝ) by ring]
          have hmul' := mul_le_mul hk_le (hfe_bound t) (abs_nonneg _) (div_nonneg P.hLkφ hNpos.le)
          linarith [show (P.Lkφ / (N : ℝ)) * (1 + |P.ηφ| * P.E₀) = (P.Lkφ * (1 + |P.ηφ| * P.E₀)) / (N : ℝ) by ring]
        _ = (P.Lkφ * (1 + |P.ηφ| * P.E₀)) / (N : ℝ) := by simp [integral_const]
    have hbias : |P.φ₀Bias (cellMid N (cellIdx hN s)) - P.φ₀Bias s| ≤ P.Lφ₀ / (2 * (N : ℝ)) := by
      have h1 := P.hφ₀_lip (cellMid N (cellIdx hN s)) s
      rw [abs_sub_comm (cellMid N (cellIdx hN s)) s] at h1
      have h2 := mul_le_mul_of_nonneg_left (dist_cellMid_le hN hs.1 hs.2) P.hLφ₀
      linarith [show P.Lφ₀ * (1 / (2 * (N : ℝ))) = P.Lφ₀ / (2 * (N : ℝ)) by ring]
    have hmul := mul_le_mul_of_nonneg_left hker (abs_nonneg P.βφ)
    have hrhs : |P.βφ| * ((P.Lkφ * (1 + |P.ηφ| * P.E₀)) / (N : ℝ)) + P.Lφ₀ / (2 * (N : ℝ)) =
        (|P.βφ| * P.Lkφ * (1 + |P.ηφ| * P.E₀) + P.Lφ₀ / 2) / (N : ℝ) := by ring
    linarith
  -- Combine all 3 rows into D_ω / N
  unfold contWeightedDist JointBridgeParams.Domega
  refine max_le ?_ (max_le ?_ ?_)
  · calc
      ω 0 * ‖(liftBoxState hN (discStep P hN u X)).f - (contStep P u Y).f‖
          ≤ ω 0 * (P.La / (2 * (N : ℝ))) := mul_le_mul_of_nonneg_left hF_err (hω 0).le
      _ = (ω 0 * P.La / 2) / (N : ℝ) := by ring
      _ ≤ _ := div_le_div_of_nonneg_right (le_max_left _ _) hNpos.le
  · calc
      ω 1 * ‖(liftBoxState hN (discStep P hN u X)).e - (contStep P u Y).e‖
          ≤ ω 1 * ((|P.βe| * P.Lke + P.Le₀ / 2) / (N : ℝ)) := mul_le_mul_of_nonneg_left hE_err (hω 1).le
      _ = (ω 1 * (|P.βe| * P.Lke + P.Le₀ / 2)) / (N : ℝ) := by ring
      _ ≤ _ := div_le_div_of_nonneg_right ((le_max_left _ _).trans (le_max_right _ _)) hNpos.le
  · calc
      ω 2 * ‖(liftBoxState hN (discStep P hN u X)).φ - (contStep P u Y).φ‖
          ≤ ω 2 * ((|P.βφ| * P.Lkφ * (1 + |P.ηφ| * P.E₀) + P.Lφ₀ / 2) / (N : ℝ)) :=
            mul_le_mul_of_nonneg_left hPhi_err (hω 2).le
      _ = (ω 2 * (|P.βφ| * P.Lkφ * (1 + |P.ηφ| * P.E₀) + P.Lφ₀ / 2)) / (N : ℝ) := by ring
      _ ≤ _ := div_le_div_of_nonneg_right ((le_max_right _ _).trans (le_max_right _ _)) hNpos.le

/-- Triangle inequality for `contWeightedDist`. -/
theorem contWeightedDist_triangle {P : JointBridgeParams} (ω : Fin 3 → ℝ) (hω : ∀ r, 0 < ω r)
    (X Y Z : ContBoxState P) :
    contWeightedDist ω X Z ≤ contWeightedDist ω X Y + contWeightedDist ω Y Z := by
  unfold contWeightedDist
  refine max_le ?_ (max_le ?_ ?_)
  · calc
      ω 0 * ‖X.f - Z.f‖ ≤ ω 0 * (‖X.f - Y.f‖ + ‖Y.f - Z.f‖) :=
        mul_le_mul_of_nonneg_left (norm_sub_le_norm_sub_add_norm_sub _ _ _) (hω 0).le
      _ = ω 0 * ‖X.f - Y.f‖ + ω 0 * ‖Y.f - Z.f‖ := mul_add _ _ _
      _ ≤ _ := add_le_add (le_max_left _ _) (le_max_left _ _)
  · calc
      ω 1 * ‖X.e - Z.e‖ ≤ ω 1 * (‖X.e - Y.e‖ + ‖Y.e - Z.e‖) :=
        mul_le_mul_of_nonneg_left (norm_sub_le_norm_sub_add_norm_sub _ _ _) (hω 1).le
      _ = ω 1 * ‖X.e - Y.e‖ + ω 1 * ‖Y.e - Z.e‖ := mul_add _ _ _
      _ ≤ _ := add_le_add ((le_max_left _ _).trans (le_max_right _ _))
        ((le_max_left _ _).trans (le_max_right _ _))
  · calc
      ω 2 * ‖X.φ - Z.φ‖ ≤ ω 2 * (‖X.φ - Y.φ‖ + ‖Y.φ - Z.φ‖) :=
        mul_le_mul_of_nonneg_left (norm_sub_le_norm_sub_add_norm_sub _ _ _) (hω 2).le
      _ = ω 2 * ‖X.φ - Y.φ‖ + ω 2 * ‖Y.φ - Z.φ‖ := mul_add _ _ _
      _ ≤ _ := add_le_add ((le_max_right _ _).trans (le_max_right _ _))
        ((le_max_right _ _).trans (le_max_right _ _))

/-- `basecore:theorem:thm-joint-energy-phase-bridge` (Main Mesh Consistency & Fixed-Point Error):
1. For EVERY `X ∈ ContBoxState P` and EVERY `N ≥ 1`:
   `‖J_N (T̂_{N,u} (J_N† X)) - T_u X‖_ω ≤ D_ω / N + Q * ‖X - P_N X‖_ω`.
2. For ANY discrete fixed point `X̂*` of `T̂_{N,u}` and continuum fixed point `X*` of `T_u`
   under `Q < 1`:
   `‖J_N X̂* - X*‖_ω ≤ D_ω / ((1 - Q) * N)`. -/
theorem joint_energy_phase_mesh_and_fixed_point_error
    (P : JointBridgeParams) {N : ℕ} (hN : 0 < N) (u : ℝ)
    (ω : Fin 3 → ℝ) (hω : ∀ r, 0 < ω r) :
    let Q := weightedRowGain P.gainMatrix ω
    (∀ X : ContBoxState P,
      contWeightedDist ω (liftBoxState hN (discStep P hN u (projBoxState hN X))) (contStep P u X) ≤
        P.Domega ω / (N : ℝ) + Q * contWeightedDist ω X (liftBoxState hN (projBoxState hN X))) ∧
    (Q < 1 → ∀ (Xdisc : DiscBoxState P N) (Xcont : ContBoxState P),
      discStep P hN u Xdisc = Xdisc → contStep P u Xcont = Xcont →
      contWeightedDist ω (liftBoxState hN Xdisc) Xcont ≤ P.Domega ω / ((1 - Q) * (N : ℝ))) := by
  intro Q
  have hNpos : (0 : ℝ) < N := Nat.cast_pos.mpr hN
  constructor
  · intro X
    let PNX := liftBoxState hN (projBoxState hN X)
    have htri := contWeightedDist_triangle ω hω
      (liftBoxState hN (discStep P hN u (projBoxState hN X))) (contStep P u PNX) (contStep P u X)
    have h1 := grid_consistency_on_lifted P hN u ω hω (projBoxState hN X)
    have h2 := contStep_contraction P u ω hω PNX X
    have hsym : contWeightedDist ω PNX X = contWeightedDist ω X PNX := by
      unfold contWeightedDist
      rw [norm_sub_rev PNX.f, norm_sub_rev PNX.e, norm_sub_rev PNX.φ]
    rw [hsym] at h2
    linarith
  · intro hQ1 Xdisc Xcont hfd hfc
    let Y := liftBoxState hN Xdisc
    have h1 : contWeightedDist ω Y (contStep P u Y) ≤ P.Domega ω / (N : ℝ) := by
      have h := grid_consistency_on_lifted P hN u ω hω Xdisc
      rwa [hfd] at h
    have h2 : contWeightedDist ω (contStep P u Y) Xcont ≤ Q * contWeightedDist ω Y Xcont := by
      have h := contStep_contraction P u ω hω Y Xcont
      rwa [hfc] at h
    have htri := contWeightedDist_triangle ω hω Y (contStep P u Y) Xcont
    have hsub : (1 - Q) * contWeightedDist ω Y Xcont ≤ P.Domega ω / (N : ℝ) := by linarith
    have h1Q : 0 < 1 - Q := sub_pos.mpr hQ1
    rw [mul_comm (1 - Q) (N : ℝ), ← div_div]
    exact (le_div_iff₀' h1Q).mpr hsub

/-- Closedness of a.e. coordinate boxes `[lo, hi]` in `L²([0, 1])`, proved via 1-Lipschitz clamping. -/
private theorem l2_box_closed {lo hi : ℝ} (hlo : lo ≤ hi) {gseq : ℕ → L2} {g : L2}
    (hbox : ∀ n, ∀ᵐ s ∂μ, lo ≤ gseq n s ∧ gseq n s ≤ hi)
    (htend : Tendsto gseq atTop (𝓝 g)) :
    ∀ᵐ s ∂μ, lo ≤ g s ∧ g s ≤ hi := by
  have hcl_mem : MemLp (fun s => clamp lo hi (g s)) 2 μ :=
    MemLp.of_bound ((continuous_clamp lo hi).comp_aestronglyMeasurable (Lp.aestronglyMeasurable g))
      (max |lo| |hi|) (Eventually.of_forall fun s => by
        rw [Real.norm_eq_abs]
        obtain ⟨h1, h2⟩ := clamp_mem_Icc hlo (g s)
        exact abs_le.mpr ⟨by linarith [neg_abs_le lo, le_max_left |lo| |hi|],
          by linarith [le_abs_self hi, le_max_right |lo| |hi|]⟩)
  let cg : L2 := hcl_mem.toLp (fun s => clamp lo hi (g s))
  have hdist : ∀ n, ‖cg - g‖ ≤ 2 * ‖gseq n - g‖ := by
    intro n
    have hae : ∀ᵐ s ∂μ, |(cg - g) s| ≤ 2 * |(gseq n - g) s| := by
      filter_upwards [Lp.coeFn_sub cg g, hcl_mem.coeFn_toLp, hbox n, Lp.coeFn_sub (gseq n) g]
        with s hs hcg hbn hsub
      rw [hs, Pi.sub_apply, hcg, hsub, Pi.sub_apply]
      have h1 : clamp lo hi (g s) - g s =
          (clamp lo hi (g s) - clamp lo hi (gseq n s)) + (gseq n s - g s) := by
        rw [clamp_eq_self hbn.1 hbn.2]; ring
      rw [h1]
      have htri := abs_add_le (clamp lo hi (g s) - clamp lo hi (gseq n s)) (gseq n s - g s)
      have hlip := clamp_lipschitz lo hi (g s) (gseq n s)
      rw [abs_sub_comm (g s) (gseq n s)] at hlip
      linarith
    have hle : ‖cg - g‖ ≤ ‖(2 : ℝ) • (gseq n - g)‖ := by
      rw [Lp.norm_def, Lp.norm_def]
      refine ENNReal.toReal_mono (Lp.memLp _).eLpNorm_ne_top (eLpNorm_mono_ae ?_)
      filter_upwards [hae, Lp.coeFn_smul (2 : ℝ) (gseq n - g)] with s hs hsm
      rw [hsm, Pi.smul_apply, smul_eq_mul, Real.norm_eq_abs, Real.norm_eq_abs, abs_mul,
        abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 2)]
      exact hs
    rw [norm_smul, Real.norm_of_nonneg (by norm_num : (0 : ℝ) ≤ 2)] at hle
    exact hle
  have hlim : Tendsto (fun n => 2 * ‖gseq n - g‖) atTop (𝓝 0) := by
    have h0 : Tendsto (fun n => ‖gseq n - g‖) atTop (𝓝 0) := by
      simpa [dist_eq_norm] using tendsto_iff_dist_tendsto_zero.mp htend
    simpa using h0.const_mul (2 : ℝ)
  have hzero : ‖cg - g‖ ≤ 0 := ge_of_tendsto hlim (Eventually.of_forall hdist)
  have heq : cg = g := sub_eq_zero.mp (norm_eq_zero.mp (le_antisymm hzero (norm_nonneg _)))
  have hae_eq : (g : ℝ → ℝ) =ᵐ[μ] fun s => clamp lo hi (g s) := by
    conv_lhs => rw [← heq]
    exact hcl_mem.coeFn_toLp
  filter_upwards [hae_eq] with s hs
  rw [hs]; exact clamp_mem_Icc hlo (g s)

/-- Existence and uniqueness of the continuum equilibrium `X_u* ∈ ContBoxState P` whenever
`weightedRowGain P.gainMatrix ω < 1` (`thm:joint-energy-phase-bridge`, existence & uniqueness). -/
theorem existsUnique_contStep_fixedPoint (P : JointBridgeParams) (u : ℝ)
    (ω : Fin 3 → ℝ) (hω : ∀ r, 0 < ω r) (hQ : weightedRowGain P.gainMatrix ω < 1) :
    ∃! X : ContBoxState P, contStep P u X = X := by
  set Q := weightedRowGain P.gainMatrix ω
  have hQ0 : 0 ≤ Q := weightedRowGain_nonneg P.gainMatrix_nonneg hω
  let X₀ : ContBoxState P :=
    { f := 0, e := 0, φ := 0
      hf := by
        filter_upwards [Lp.coeFn_zero ℝ 2 μ] with s hs
        rw [hs, Pi.zero_apply]; exact ⟨le_rfl, zero_le_one⟩
      he := by
        filter_upwards [Lp.coeFn_zero ℝ 2 μ] with s hs
        rw [hs, Pi.zero_apply]; exact ⟨le_rfl, P.hE₀.le⟩
      hφ := by
        filter_upwards [Lp.coeFn_zero ℝ 2 μ] with s hs
        rw [hs, Pi.zero_apply]; exact ⟨by linarith [P.hθ₀_pos], by linarith [P.hθ₀_pos]⟩ }
  let seq : ℕ → ContBoxState P := fun n => (contStep P u)^[n] X₀
  set D₀ := contWeightedDist ω (seq 1) (seq 0)
  have hstep_dist : ∀ n : ℕ, contWeightedDist ω (seq (n + 1)) (seq n) ≤ D₀ * Q ^ n := by
    intro n
    induction n with
    | zero => simp [D₀]
    | succ k ih =>
      have hstep : contWeightedDist ω (seq (k + 2)) (seq (k + 1)) =
          contWeightedDist ω (contStep P u (seq (k + 1))) (contStep P u (seq k)) :=
        congrArg₂ (contWeightedDist ω) (Function.iterate_succ_apply' _ _ _)
          (Function.iterate_succ_apply' _ _ _)
      rw [hstep]
      calc
        contWeightedDist ω (contStep P u (seq (k + 1))) (contStep P u (seq k))
            ≤ Q * contWeightedDist ω (seq (k + 1)) (seq k) :=
              contStep_contraction P u ω hω (seq (k + 1)) (seq k)
        _ ≤ Q * (D₀ * Q ^ k) := mul_le_mul_of_nonneg_left ih hQ0
        _ = D₀ * Q ^ (k + 1) := by rw [pow_succ']; ring
  have hcf : CauchySeq (fun n => (seq n).f) := by
    refine cauchySeq_of_le_geometric Q ((ω 0)⁻¹ * D₀) hQ fun n => ?_
    rw [dist_eq_norm, norm_sub_rev]
    have h1 : ω 0 * ‖(seq (n + 1)).f - (seq n).f‖ ≤ D₀ * Q ^ n :=
      (le_max_left _ _).trans (hstep_dist n)
    have h2 := mul_le_mul_of_nonneg_left h1 (inv_nonneg.mpr (hω 0).le)
    rw [← mul_assoc, inv_mul_cancel₀ (hω 0).ne', one_mul] at h2
    linarith [show (ω 0)⁻¹ * (D₀ * Q ^ n) = (ω 0)⁻¹ * D₀ * Q ^ n by ring]
  have hce : CauchySeq (fun n => (seq n).e) := by
    refine cauchySeq_of_le_geometric Q ((ω 1)⁻¹ * D₀) hQ fun n => ?_
    rw [dist_eq_norm, norm_sub_rev]
    have h1 : ω 1 * ‖(seq (n + 1)).e - (seq n).e‖ ≤ D₀ * Q ^ n :=
      ((le_max_left _ _).trans (le_max_right _ _)).trans (hstep_dist n)
    have h2 := mul_le_mul_of_nonneg_left h1 (inv_nonneg.mpr (hω 1).le)
    rw [← mul_assoc, inv_mul_cancel₀ (hω 1).ne', one_mul] at h2
    linarith [show (ω 1)⁻¹ * (D₀ * Q ^ n) = (ω 1)⁻¹ * D₀ * Q ^ n by ring]
  have hcφ : CauchySeq (fun n => (seq n).φ) := by
    refine cauchySeq_of_le_geometric Q ((ω 2)⁻¹ * D₀) hQ fun n => ?_
    rw [dist_eq_norm, norm_sub_rev]
    have h1 : ω 2 * ‖(seq (n + 1)).φ - (seq n).φ‖ ≤ D₀ * Q ^ n :=
      ((le_max_right _ _).trans (le_max_right _ _)).trans (hstep_dist n)
    have h2 := mul_le_mul_of_nonneg_left h1 (inv_nonneg.mpr (hω 2).le)
    rw [← mul_assoc, inv_mul_cancel₀ (hω 2).ne', one_mul] at h2
    linarith [show (ω 2)⁻¹ * (D₀ * Q ^ n) = (ω 2)⁻¹ * D₀ * Q ^ n by ring]
  obtain ⟨fStar, hfStar⟩ := cauchySeq_tendsto_of_complete hcf
  obtain ⟨eStar, heStar⟩ := cauchySeq_tendsto_of_complete hce
  obtain ⟨φStar, hφStar⟩ := cauchySeq_tendsto_of_complete hcφ
  let XStar : ContBoxState P :=
    { f := fStar, e := eStar, φ := φStar
      hf := l2_box_closed zero_le_one (fun n => (seq n).hf) hfStar
      he := l2_box_closed P.hE₀.le (fun n => (seq n).he) heStar
      hφ := l2_box_closed (by linarith [P.hθ₀_pos]) (fun n => (seq n).hφ) hφStar }
  have htend_dist : Tendsto (fun n => contWeightedDist ω (seq n) XStar) atTop (𝓝 0) := by
    have hf0 : Tendsto (fun n => ω 0 * ‖(seq n).f - fStar‖) atTop (𝓝 0) := by
      simpa [dist_eq_norm] using (tendsto_iff_dist_tendsto_zero.mp hfStar).const_mul (ω 0)
    have he0 : Tendsto (fun n => ω 1 * ‖(seq n).e - eStar‖) atTop (𝓝 0) := by
      simpa [dist_eq_norm] using (tendsto_iff_dist_tendsto_zero.mp heStar).const_mul (ω 1)
    have hφ0 : Tendsto (fun n => ω 2 * ‖(seq n).φ - φStar‖) atTop (𝓝 0) := by
      simpa [dist_eq_norm] using (tendsto_iff_dist_tendsto_zero.mp hφStar).const_mul (ω 2)
    simpa [contWeightedDist] using hf0.max (he0.max hφ0)
  have hdist_zero : contWeightedDist ω (contStep P u XStar) XStar = 0 := by
    have hnonneg : 0 ≤ contWeightedDist ω (contStep P u XStar) XStar :=
      (mul_nonneg (hω 0).le (norm_nonneg _)).trans (le_max_left _ _)
    have hle : ∀ n : ℕ, contWeightedDist ω (contStep P u XStar) XStar ≤
        Q * contWeightedDist ω (seq n) XStar + contWeightedDist ω (seq (n + 1)) XStar := by
      intro n
      have htri := contWeightedDist_triangle ω hω (contStep P u XStar) (seq (n + 1)) XStar
      have h1 : seq (n + 1) = contStep P u (seq n) := Function.iterate_succ_apply' _ _ _
      have hcon := contStep_contraction P u ω hω XStar (seq n)
      have hsym : contWeightedDist ω XStar (seq n) = contWeightedDist ω (seq n) XStar := by
        unfold contWeightedDist
        rw [norm_sub_rev XStar.f, norm_sub_rev XStar.e, norm_sub_rev XStar.φ]
      rw [hsym] at hcon
      rw [← h1] at hcon
      change contWeightedDist ω (contStep P u XStar) (seq (n + 1)) ≤
        Q * contWeightedDist ω (seq n) XStar at hcon
      linarith
    have hrhs : Tendsto (fun n => Q * contWeightedDist ω (seq n) XStar +
        contWeightedDist ω (seq (n + 1)) XStar) atTop (𝓝 0) := by
      simpa using (htend_dist.const_mul Q).add (htend_dist.comp (tendsto_add_atTop_nat 1))
    exact le_antisymm (ge_of_tendsto hrhs (Eventually.of_forall hle)) hnonneg
  have hfix : contStep P u XStar = XStar := by
    have hf0 : ‖(contStep P u XStar).f - XStar.f‖ = 0 := by
      have h1 : ω 0 * ‖(contStep P u XStar).f - XStar.f‖ ≤ 0 := by
        rw [← hdist_zero]; exact le_max_left _ _
      exact le_antisymm (by nlinarith [hω 0, norm_nonneg ((contStep P u XStar).f - XStar.f)])
        (norm_nonneg _)
    have he0 : ‖(contStep P u XStar).e - XStar.e‖ = 0 := by
      have h1 : ω 1 * ‖(contStep P u XStar).e - XStar.e‖ ≤ 0 := by
        rw [← hdist_zero]; exact (le_max_left _ _).trans (le_max_right _ _)
      exact le_antisymm (by nlinarith [hω 1, norm_nonneg ((contStep P u XStar).e - XStar.e)])
        (norm_nonneg _)
    have hφ0 : ‖(contStep P u XStar).φ - XStar.φ‖ = 0 := by
      have h1 : ω 2 * ‖(contStep P u XStar).φ - XStar.φ‖ ≤ 0 := by
        rw [← hdist_zero]; exact (le_max_right _ _).trans (le_max_right _ _)
      exact le_antisymm (by nlinarith [hω 2, norm_nonneg ((contStep P u XStar).φ - XStar.φ)])
        (norm_nonneg _)
    ext1
    · exact sub_eq_zero.mp (norm_eq_zero.mp hf0)
    · exact sub_eq_zero.mp (norm_eq_zero.mp he0)
    · exact sub_eq_zero.mp (norm_eq_zero.mp hφ0)
  refine ⟨XStar, hfix, fun Y hY => ?_⟩
  have hcon : contWeightedDist ω Y XStar ≤ Q * contWeightedDist ω Y XStar := by
    have := contStep_contraction P u ω hω Y XStar
    rwa [hY, hfix] at this
  have hnonneg : 0 ≤ contWeightedDist ω Y XStar :=
    (mul_nonneg (hω 0).le (norm_nonneg _)).trans (le_max_left _ _)
  have hd0 : contWeightedDist ω Y XStar = 0 := by nlinarith
  ext1
  · have h1 : ω 0 * ‖Y.f - XStar.f‖ ≤ 0 := by rw [← hd0]; exact le_max_left _ _
    exact sub_eq_zero.mp (norm_eq_zero.mp
      (le_antisymm (by nlinarith [hω 0, norm_nonneg (Y.f - XStar.f)]) (norm_nonneg _)))
  · have h1 : ω 1 * ‖Y.e - XStar.e‖ ≤ 0 := by
      rw [← hd0]; exact (le_max_left _ _).trans (le_max_right _ _)
    exact sub_eq_zero.mp (norm_eq_zero.mp
      (le_antisymm (by nlinarith [hω 1, norm_nonneg (Y.e - XStar.e)]) (norm_nonneg _)))
  · have h1 : ω 2 * ‖Y.φ - XStar.φ‖ ≤ 0 := by
      rw [← hd0]; exact (le_max_right _ _).trans (le_max_right _ _)
    exact sub_eq_zero.mp (norm_eq_zero.mp
      (le_antisymm (by nlinarith [hω 2, norm_nonneg (Y.φ - XStar.φ)]) (norm_nonneg _)))

/-- Existence and uniqueness of the discrete `N`-cell equilibrium `X̂_{N,u}* ∈ DiscBoxState P N`
whenever `weightedRowGain P.gainMatrix ω < 1` (`thm:joint-energy-phase-bridge`). -/
theorem existsUnique_discStep_fixedPoint (P : JointBridgeParams) {N : ℕ} (hN : 0 < N) (u : ℝ)
    (ω : Fin 3 → ℝ) (hω : ∀ r, 0 < ω r) (hQ : weightedRowGain P.gainMatrix ω < 1) :
    ∃! X : DiscBoxState P N, discStep P hN u X = X := by
  set Q := weightedRowGain P.gainMatrix ω
  have hQ0 : 0 ≤ Q := weightedRowGain_nonneg P.gainMatrix_nonneg hω
  have hNpos : (0 : ℝ) < N := Nat.cast_pos.mpr hN
  let X₀ : DiscBoxState P N :=
    { f := fun _ => 0, e := fun _ => 0, φ := fun _ => 0
      hf := fun _ => ⟨le_rfl, zero_le_one⟩
      he := fun _ => ⟨le_rfl, P.hE₀.le⟩
      hφ := fun _ => ⟨by linarith [P.hθ₀_pos], by linarith [P.hθ₀_pos]⟩ }
  let seq : ℕ → DiscBoxState P N := fun n => (discStep P hN u)^[n] X₀
  set D₀ := discWeightedDist ω (seq 1) (seq 0)
  have hstep_dist : ∀ n : ℕ, discWeightedDist ω (seq (n + 1)) (seq n) ≤ D₀ * Q ^ n := by
    intro n
    induction n with
    | zero => simp [D₀]
    | succ k ih =>
      have hstep : discWeightedDist ω (seq (k + 2)) (seq (k + 1)) =
          discWeightedDist ω (discStep P hN u (seq (k + 1))) (discStep P hN u (seq k)) :=
        congrArg₂ (discWeightedDist ω) (Function.iterate_succ_apply' _ _ _)
          (Function.iterate_succ_apply' _ _ _)
      rw [hstep]
      calc
        discWeightedDist ω (discStep P hN u (seq (k + 1))) (discStep P hN u (seq k))
            ≤ Q * discWeightedDist ω (seq (k + 1)) (seq k) :=
              discStep_contraction P hN u ω hω (seq (k + 1)) (seq k)
        _ ≤ Q * (D₀ * Q ^ k) := mul_le_mul_of_nonneg_left ih hQ0
        _ = D₀ * Q ^ (k + 1) := by rw [pow_succ']; ring
  have hcoord_le : ∀ (v : Fin N → ℝ) (i : Fin N), |v i| ≤ Real.sqrt (N : ℝ) * discNorm v := by
    intro v i
    suffices hsq : |v i| ^ 2 ≤ (Real.sqrt (N : ℝ) * discNorm v) ^ 2 by
      nlinarith [abs_nonneg (v i), mul_nonneg (Real.sqrt_nonneg (N : ℝ)) (discNorm_nonneg v)]
    rw [sq_abs, mul_pow, Real.sq_sqrt hNpos.le, discNorm_sq, ← mul_assoc,
      mul_inv_cancel₀ hNpos.ne', one_mul]
    exact Finset.single_le_sum (fun j _ => sq_nonneg (v j)) (Finset.mem_univ i)
  have hf_lim : ∀ i : Fin N, ∃ l : ℝ, Tendsto (fun n => (seq n).f i) atTop (𝓝 l) := by
    intro i
    refine cauchySeq_tendsto_of_complete (cauchySeq_of_le_geometric Q
      (Real.sqrt (N : ℝ) * ((ω 0)⁻¹ * D₀)) hQ fun n => ?_)
    rw [Real.dist_eq, abs_sub_comm]
    have h1 : ω 0 * discNorm (fun j => (seq (n + 1)).f j - (seq n).f j) ≤ D₀ * Q ^ n :=
      (le_max_left _ _).trans (hstep_dist n)
    have h2 : discNorm (fun j => (seq (n + 1)).f j - (seq n).f j) ≤ (ω 0)⁻¹ * D₀ * Q ^ n := by
      have hm := mul_le_mul_of_nonneg_left h1 (inv_nonneg.mpr (hω 0).le)
      rw [← mul_assoc, inv_mul_cancel₀ (hω 0).ne', one_mul] at hm
      linarith [show (ω 0)⁻¹ * (D₀ * Q ^ n) = (ω 0)⁻¹ * D₀ * Q ^ n by ring]
    have h3 := (hcoord_le (fun j => (seq (n + 1)).f j - (seq n).f j) i).trans
      (mul_le_mul_of_nonneg_left h2 (Real.sqrt_nonneg (N : ℝ)))
    linarith [show Real.sqrt (N : ℝ) * ((ω 0)⁻¹ * D₀ * Q ^ n) =
      Real.sqrt (N : ℝ) * ((ω 0)⁻¹ * D₀) * Q ^ n by ring]
  have he_lim : ∀ i : Fin N, ∃ l : ℝ, Tendsto (fun n => (seq n).e i) atTop (𝓝 l) := by
    intro i
    refine cauchySeq_tendsto_of_complete (cauchySeq_of_le_geometric Q
      (Real.sqrt (N : ℝ) * ((ω 1)⁻¹ * D₀)) hQ fun n => ?_)
    rw [Real.dist_eq, abs_sub_comm]
    have h1 : ω 1 * discNorm (fun j => (seq (n + 1)).e j - (seq n).e j) ≤ D₀ * Q ^ n :=
      ((le_max_left _ _).trans (le_max_right _ _)).trans (hstep_dist n)
    have h2 : discNorm (fun j => (seq (n + 1)).e j - (seq n).e j) ≤ (ω 1)⁻¹ * D₀ * Q ^ n := by
      have hm := mul_le_mul_of_nonneg_left h1 (inv_nonneg.mpr (hω 1).le)
      rw [← mul_assoc, inv_mul_cancel₀ (hω 1).ne', one_mul] at hm
      linarith [show (ω 1)⁻¹ * (D₀ * Q ^ n) = (ω 1)⁻¹ * D₀ * Q ^ n by ring]
    have h3 := (hcoord_le (fun j => (seq (n + 1)).e j - (seq n).e j) i).trans
      (mul_le_mul_of_nonneg_left h2 (Real.sqrt_nonneg (N : ℝ)))
    linarith [show Real.sqrt (N : ℝ) * ((ω 1)⁻¹ * D₀ * Q ^ n) =
      Real.sqrt (N : ℝ) * ((ω 1)⁻¹ * D₀) * Q ^ n by ring]
  have hφ_lim : ∀ i : Fin N, ∃ l : ℝ, Tendsto (fun n => (seq n).φ i) atTop (𝓝 l) := by
    intro i
    refine cauchySeq_tendsto_of_complete (cauchySeq_of_le_geometric Q
      (Real.sqrt (N : ℝ) * ((ω 2)⁻¹ * D₀)) hQ fun n => ?_)
    rw [Real.dist_eq, abs_sub_comm]
    have h1 : ω 2 * discNorm (fun j => (seq (n + 1)).φ j - (seq n).φ j) ≤ D₀ * Q ^ n :=
      ((le_max_right _ _).trans (le_max_right _ _)).trans (hstep_dist n)
    have h2 : discNorm (fun j => (seq (n + 1)).φ j - (seq n).φ j) ≤ (ω 2)⁻¹ * D₀ * Q ^ n := by
      have hm := mul_le_mul_of_nonneg_left h1 (inv_nonneg.mpr (hω 2).le)
      rw [← mul_assoc, inv_mul_cancel₀ (hω 2).ne', one_mul] at hm
      linarith [show (ω 2)⁻¹ * (D₀ * Q ^ n) = (ω 2)⁻¹ * D₀ * Q ^ n by ring]
    have h3 := (hcoord_le (fun j => (seq (n + 1)).φ j - (seq n).φ j) i).trans
      (mul_le_mul_of_nonneg_left h2 (Real.sqrt_nonneg (N : ℝ)))
    linarith [show Real.sqrt (N : ℝ) * ((ω 2)⁻¹ * D₀ * Q ^ n) =
      Real.sqrt (N : ℝ) * ((ω 2)⁻¹ * D₀) * Q ^ n by ring]
  choose fStar hfStar using hf_lim
  choose eStar heStar using he_lim
  choose φStar hφStar using hφ_lim
  let XStar : DiscBoxState P N :=
    { f := fStar, e := eStar, φ := φStar
      hf := fun i => ⟨ge_of_tendsto (hfStar i) (Eventually.of_forall fun n => ((seq n).hf i).1),
        le_of_tendsto (hfStar i) (Eventually.of_forall fun n => ((seq n).hf i).2)⟩
      he := fun i => ⟨ge_of_tendsto (heStar i) (Eventually.of_forall fun n => ((seq n).he i).1),
        le_of_tendsto (heStar i) (Eventually.of_forall fun n => ((seq n).he i).2)⟩
      hφ := fun i => ⟨ge_of_tendsto (hφStar i) (Eventually.of_forall fun n => ((seq n).hφ i).1),
        le_of_tendsto (hφStar i) (Eventually.of_forall fun n => ((seq n).hφ i).2)⟩ }
  have hdn_tend : ∀ (vseq : ℕ → Fin N → ℝ) (v : Fin N → ℝ),
      (∀ i, Tendsto (fun n => vseq n i) atTop (𝓝 (v i))) →
      Tendsto (fun n => discNorm (fun i => vseq n i - v i)) atTop (𝓝 0) := by
    intro vseq v hv
    have hsq : Tendsto (fun n => (N : ℝ)⁻¹ * ∑ i : Fin N, (vseq n i - v i) ^ 2) atTop (𝓝 0) := by
      have hsum : Tendsto (fun n => ∑ i : Fin N, (vseq n i - v i) ^ 2) atTop
          (𝓝 (∑ _i : Fin N, (0 : ℝ))) :=
        tendsto_finsetSum Finset.univ fun i _ => by
          simpa [sub_self] using ((hv i).sub (tendsto_const_nhds (x := v i))).pow 2
      simpa using hsum.const_mul (N : ℝ)⁻¹
    simpa only [discNorm, Function.comp_def, Real.sqrt_zero] using
      (Real.continuous_sqrt.tendsto 0).comp hsq
  have htend_dist : Tendsto (fun n => discWeightedDist ω (seq n) XStar) atTop (𝓝 0) := by
    have hf0 := (hdn_tend (fun n => (seq n).f) fStar hfStar).const_mul (ω 0)
    have he0 := (hdn_tend (fun n => (seq n).e) eStar heStar).const_mul (ω 1)
    have hφ0 := (hdn_tend (fun n => (seq n).φ) φStar hφStar).const_mul (ω 2)
    simpa [discWeightedDist] using hf0.max (he0.max hφ0)
  have htri_disc : ∀ A B C : DiscBoxState P N,
      discWeightedDist ω A C ≤ discWeightedDist ω A B + discWeightedDist ω B C := fun A B C => by
    rw [← liftBoxState_isometry hN ω A C, ← liftBoxState_isometry hN ω A B,
      ← liftBoxState_isometry hN ω B C]
    exact contWeightedDist_triangle ω hω _ _ _
  have hdist_zero : discWeightedDist ω (discStep P hN u XStar) XStar = 0 := by
    have hnonneg : 0 ≤ discWeightedDist ω (discStep P hN u XStar) XStar :=
      (mul_nonneg (hω 0).le (discNorm_nonneg _)).trans (le_max_left _ _)
    have hle : ∀ n : ℕ, discWeightedDist ω (discStep P hN u XStar) XStar ≤
        Q * discWeightedDist ω (seq n) XStar + discWeightedDist ω (seq (n + 1)) XStar := by
      intro n
      have htri := htri_disc (discStep P hN u XStar) (seq (n + 1)) XStar
      have h1 : seq (n + 1) = discStep P hN u (seq n) := Function.iterate_succ_apply' _ _ _
      have hcon := discStep_contraction P hN u ω hω XStar (seq n)
      have hsym : discWeightedDist ω XStar (seq n) = discWeightedDist ω (seq n) XStar := by
        rw [← liftBoxState_isometry hN ω XStar (seq n), ← liftBoxState_isometry hN ω (seq n) XStar]
        unfold contWeightedDist
        rw [norm_sub_rev (liftBoxState hN XStar).f, norm_sub_rev (liftBoxState hN XStar).e,
          norm_sub_rev (liftBoxState hN XStar).φ]
      rw [hsym] at hcon
      rw [← h1] at hcon
      change discWeightedDist ω (discStep P hN u XStar) (seq (n + 1)) ≤
        Q * discWeightedDist ω (seq n) XStar at hcon
      linarith
    have hrhs : Tendsto (fun n => Q * discWeightedDist ω (seq n) XStar +
        discWeightedDist ω (seq (n + 1)) XStar) atTop (𝓝 0) := by
      simpa using (htend_dist.const_mul Q).add (htend_dist.comp (tendsto_add_atTop_nat 1))
    exact le_antisymm (ge_of_tendsto hrhs (Eventually.of_forall hle)) hnonneg
  have hdisc_eq : ∀ A B : DiscBoxState P N, discWeightedDist ω A B = 0 → A = B := by
    intro A B hd0
    have hzero_vec : ∀ v w : Fin N → ℝ, discNorm (fun i => v i - w i) = 0 → v = w := by
      intro v w hdn
      funext i
      have hi := hcoord_le (fun j => v j - w j) i
      rw [hdn, mul_zero] at hi
      exact sub_eq_zero.mp (abs_eq_zero.mp (le_antisymm hi (abs_nonneg _)))
    ext1
    · refine hzero_vec _ _ (le_antisymm ?_ (discNorm_nonneg _))
      have h1 : ω 0 * discNorm (fun i => A.f i - B.f i) ≤ 0 := by rw [← hd0]; exact le_max_left _ _
      nlinarith [hω 0, discNorm_nonneg (fun i => A.f i - B.f i)]
    · refine hzero_vec _ _ (le_antisymm ?_ (discNorm_nonneg _))
      have h1 : ω 1 * discNorm (fun i => A.e i - B.e i) ≤ 0 := by
        rw [← hd0]; exact (le_max_left _ _).trans (le_max_right _ _)
      nlinarith [hω 1, discNorm_nonneg (fun i => A.e i - B.e i)]
    · refine hzero_vec _ _ (le_antisymm ?_ (discNorm_nonneg _))
      have h1 : ω 2 * discNorm (fun i => A.φ i - B.φ i) ≤ 0 := by
        rw [← hd0]; exact (le_max_right _ _).trans (le_max_right _ _)
      nlinarith [hω 2, discNorm_nonneg (fun i => A.φ i - B.φ i)]
  have hfix : discStep P hN u XStar = XStar := hdisc_eq _ _ hdist_zero
  refine ⟨XStar, hfix, fun Y hY => ?_⟩
  have hcon : discWeightedDist ω Y XStar ≤ Q * discWeightedDist ω Y XStar := by
    have := discStep_contraction P hN u ω hω Y XStar
    rwa [hY, hfix] at this
  have hnonneg : 0 ≤ discWeightedDist ω Y XStar :=
    (mul_nonneg (hω 0).le (discNorm_nonneg _)).trans (le_max_left _ _)
  exact hdisc_eq Y XStar (by nlinarith)

/-- Explicit `O(1/N)` cell-average projection rate on Lipschitz functions (`‖g - P_N g‖ ≤ L / N`),
giving quantitative `O(1/N)` mesh consistency on Lipschitz classes in `thm:joint-energy-phase-bridge`. -/
theorem norm_sub_liftN_projN_le_of_lip {N : ℕ} (hN : 0 < N) {g : ℝ → ℝ} {L : ℝ} (hL : 0 ≤ L)
    (hg_lip : ∀ s t, |g s - g t| ≤ L * |s - t|) (gL2 : L2) (hgae : gL2 =ᵐ[μ] g) :
    ‖gL2 - liftN hN (projN hN gL2)‖ ≤ L / (N : ℝ) := by
  have hNpos : (0 : ℝ) < N := Nat.cast_pos.mpr hN
  have hdiff_ae : ∀ᵐ s ∂μ, |(gL2 - liftN hN (projN hN gL2)) s| ≤ L / (N : ℝ) := by
    filter_upwards [Lp.coeFn_sub gL2 (liftN hN (projN hN gL2)), hgae,
      liftN_ae hN (projN hN gL2), ae_restrict_mem measurableSet_Icc] with s hsub hg_s hlift hs
    rw [hsub, Pi.sub_apply, hg_s, hlift, liftFun, projN]
    set i := cellIdx hN s
    let a := (i.val : ℝ) / (N : ℝ)
    let b := ((i.val + 1 : ℕ) : ℝ) / (N : ℝ)
    have hab : a ≤ b := div_le_div_of_nonneg_right (by exact_mod_cast Nat.le_succ i.val) hNpos.le
    have hlen : b - a = (N : ℝ)⁻¹ := by dsimp [a, b]; push_cast; field_simp [hNpos.ne']; ring
    have hsub_icc : Set.Ioc a b ⊆ Set.Icc 0 1 := fun t ht => by
      have h0 : (0 : ℝ) ≤ a := by dsimp [a]; positivity
      have h1 : b ≤ 1 := by dsimp [b]; rw [div_le_one hNpos]; exact_mod_cast i.isLt
      exact ⟨h0.trans ht.1.le, ht.2.trans h1⟩
    have hg_int : IntegrableOn gL2 (Set.Ioc a b) volume :=
      IntegrableOn.mono_set (l2_integrable gL2) hsub_icc
    have hg_ae_i : ∀ᵐ t ∂(volume.restrict (Set.Ioc a b)), gL2 t = g t :=
      ae_restrict_of_ae_restrict_of_subset hsub_icc hgae
    have hconst : g s = (N : ℝ) * ∫ _t in Set.Ioc a b, g s := by
      rw [setIntegral_const, smul_eq_mul, Real.volume_real_Ioc_of_le hab, hlen,
        ← mul_assoc, mul_inv_cancel₀ hNpos.ne', one_mul]
    have hgc : IntegrableOn (fun _ => g s) (Set.Ioc a b) volume :=
      integrableOn_const_Ioc a b (g s)
    have hdiff_eq : g s - (N : ℝ) * ∫ t in Set.Ioc a b, gL2 t =
        (N : ℝ) * ∫ t in Set.Ioc a b, (g s - g t) := by
      conv_lhs => rw [hconst]
      rw [← mul_sub, ← integral_sub hgc hg_int]
      congr 1
      refine integral_congr_ae ?_
      filter_upwards [hg_ae_i] with t ht; rw [ht]
    rw [hdiff_eq, abs_mul, abs_of_pos hNpos]
    have hsi : IntegrableOn (fun t => g s - g t) (Set.Ioc a b) volume :=
      (hgc.sub hg_int).congr_fun_ae (by filter_upwards [hg_ae_i] with t ht; simp [ht])
    have hint_le : |∫ t in Set.Ioc a b, (g s - g t)| ≤ L / (N : ℝ) ^ 2 := by
      calc
        |∫ t in Set.Ioc a b, (g s - g t)| ≤ ∫ t in Set.Ioc a b, |g s - g t| := by
          simpa only [Real.norm_eq_abs] using
            norm_integral_le_integral_norm (μ := volume.restrict (Set.Ioc a b)) (fun t => g s - g t)
        _ ≤ ∫ _t in Set.Ioc a b, L / (N : ℝ) := by
          refine integral_mono_ae hsi.abs (integrableOn_const_Ioc a b (L / (N : ℝ))) ?_
          filter_upwards [ae_restrict_mem measurableSet_Ioc] with t ht
          have hs_mid := dist_cellMid_le hN hs.1 hs.2
          have ht_mid : |t - cellMid N i| ≤ 1 / (2 * (N : ℝ)) := by
            have hmid_def : cellMid N i = (a + b) / 2 := by
              dsimp [cellMid, a, b]; push_cast; field_simp [hNpos.ne']; ring
            have hhalf : (b - a) / 2 = 1 / (2 * (N : ℝ)) := by rw [hlen]; ring
            rw [hmid_def, abs_le]
            constructor <;> linarith [ht.1, ht.2, hhalf]
          have hst : |s - t| ≤ 1 / (N : ℝ) := by
            have htr := abs_add_le (s - cellMid N i) (cellMid N i - t)
            rw [show (s - cellMid N i) + (cellMid N i - t) = s - t by ring,
              abs_sub_comm (cellMid N i) t] at htr
            linarith [show 1 / (2 * (N : ℝ)) + 1 / (2 * (N : ℝ)) = 1 / (N : ℝ) by ring]
          have hmul := mul_le_mul_of_nonneg_left hst hL
          linarith [hg_lip s t, show L * (1 / (N : ℝ)) = L / (N : ℝ) by ring]
        _ = L / (N : ℝ) ^ 2 := by
          rw [setIntegral_const, smul_eq_mul, Real.volume_real_Ioc_of_le hab, hlen]; ring
    have hmul := mul_le_mul_of_nonneg_left hint_le hNpos.le
    have hrhs : (N : ℝ) * (L / (N : ℝ) ^ 2) = L / (N : ℝ) := by field_simp [hNpos.ne']
    linarith
  let d := gL2 - liftN hN (projN hN gL2)
  have heq : d = (Lp.memLp d).toLp d := (Lp.toLp_coeFn d (Lp.memLp d)).symm
  change ‖d‖ ≤ L / (N : ℝ)
  rw [heq]
  exact norm_toLp_le_of_bound (Lp.memLp d) (div_nonneg hL hNpos.le) hdiff_ae

/-- Contraction bound `‖P_N g‖ ≤ ‖g‖` on the orthogonal cell-average projection `P_N = J_N J_N†`. -/
theorem norm_liftN_projN_le {N : ℕ} (hN : 0 < N) (g : L2) :
    ‖liftN hN (projN hN g)‖ ≤ ‖g‖ := by
  have hNpos : (0 : ℝ) < N := Nat.cast_pos.mpr hN
  suffices hsq : ‖liftN hN (projN hN g)‖ ^ 2 ≤ ‖g‖ ^ 2 by
    nlinarith [norm_nonneg (liftN hN (projN hN g)), norm_nonneg g]
  rw [norm_liftN, discNorm_sq, ← real_inner_self_eq_norm_sq, L2.inner_def]
  have hsq_ae : (fun s => inner ℝ (g s) (g s)) =ᵐ[μ] fun s => (g s) ^ 2 :=
    Eventually.of_forall fun s => by simp [sq]
  rw [integral_congr_ae hsq_ae]
  have hgsq_int : Integrable (fun s => (g s) ^ 2) μ := by
    simpa [Real.norm_eq_abs, sq_abs] using (Lp.memLp g).integrable_sq
  rw [integral_Icc_eq_sum_cells hN hgsq_int, Finset.mul_sum]
  refine Finset.sum_le_sum fun i _ => ?_
  let a : ℝ := (i.val : ℝ) / (N : ℝ)
  let b : ℝ := ((i.val + 1 : ℕ) : ℝ) / (N : ℝ)
  have hab : a ≤ b := div_le_div_of_nonneg_right (by exact_mod_cast Nat.le_succ i.val) hNpos.le
  have hlen : b - a = (N : ℝ)⁻¹ := by dsimp [a, b]; push_cast; field_simp [hNpos.ne']; ring
  have hsub : Set.Ioc a b ⊆ Set.Icc 0 1 := fun s hs => by
    have h0 : (0 : ℝ) ≤ a := by dsimp [a]; positivity
    have h1 : b ≤ 1 := by dsimp [b]; rw [div_le_one hNpos]; exact_mod_cast i.isLt
    exact ⟨h0.trans hs.1.le, hs.2.trans h1⟩
  let c : ℝ := projN hN g i
  have hg_i : IntegrableOn g (Set.Ioc a b) volume := IntegrableOn.mono_set (l2_integrable g) hsub
  have hg2_i : IntegrableOn (fun s => (g s) ^ 2) (Set.Ioc a b) volume := IntegrableOn.mono_set hgsq_int hsub
  have hsub_i : IntegrableOn (fun s => (g s) ^ 2 - (2 * c) * g s) (Set.Ioc a b) volume :=
    hg2_i.sub (hg_i.const_mul (2 * c))
  have hc_int : IntegrableOn (fun _ => c ^ 2) (Set.Ioc a b) volume :=
    integrableOn_const_Ioc a b (c ^ 2)
  have hnonneg : 0 ≤ ∫ s in Set.Ioc a b, (g s - c) ^ 2 := integral_nonneg fun s => sq_nonneg _
  have hexp : ∫ s in Set.Ioc a b, (g s - c) ^ 2 =
      (∫ s in Set.Ioc a b, (g s) ^ 2) - 2 * c * (∫ s in Set.Ioc a b, g s) + (N : ℝ)⁻¹ * c ^ 2 := by
    have hfun : (fun s => (g s - c) ^ 2) = fun s => ((g s) ^ 2 - (2 * c) * g s) + c ^ 2 := by
      funext s; ring
    rw [hfun, integral_add hsub_i hc_int, integral_sub hg2_i (hg_i.const_mul (2 * c)),
      integral_const_mul, setIntegral_const, smul_eq_mul, Real.volume_real_Ioc_of_le hab, hlen]
  have havg : ∫ s in Set.Ioc a b, g s = (N : ℝ)⁻¹ * c := by
    dsimp only [c, projN]; change ∫ s in Set.Ioc a b, g s = (N : ℝ)⁻¹ * ((N : ℝ) * ∫ s in Set.Ioc a b, g s)
    rw [← mul_assoc, inv_mul_cancel₀ hNpos.ne', one_mul]
  rw [havg] at hexp
  linarith

/-- Linearity of `P_N = J_N J_N†` on differences. -/
theorem liftN_projN_sub {N : ℕ} (hN : 0 < N) (g h : L2) :
    liftN hN (projN hN (g - h)) = liftN hN (projN hN g) - liftN hN (projN hN h) := by
  have hNpos : (0 : ℝ) < N := Nat.cast_pos.mpr hN
  have hp_sub : ∀ i : Fin N, projN hN (g - h) i = projN hN g i - projN hN h i := by
    intro i
    let a : ℝ := (i.val : ℝ) / (N : ℝ)
    let b : ℝ := ((i.val + 1 : ℕ) : ℝ) / (N : ℝ)
    have hsub : Set.Ioc a b ⊆ Set.Icc 0 1 := fun s hs => by
      have h0 : (0 : ℝ) ≤ a := by dsimp [a]; positivity
      have h1 : b ≤ 1 := by dsimp [b]; rw [div_le_one hNpos]; exact_mod_cast i.isLt
      exact ⟨h0.trans hs.1.le, hs.2.trans h1⟩
    have hgi : IntegrableOn g (Set.Ioc a b) volume := IntegrableOn.mono_set (l2_integrable g) hsub
    have hhi : IntegrableOn h (Set.Ioc a b) volume := IntegrableOn.mono_set (l2_integrable h) hsub
    unfold projN
    change (N : ℝ) * ∫ s in Set.Ioc a b, (g - h) s =
      (N : ℝ) * (∫ s in Set.Ioc a b, g s) - (N : ℝ) * (∫ s in Set.Ioc a b, h s)
    have hae : ∀ᵐ s ∂(volume.restrict (Set.Ioc a b)), (g - h) s = g s - h s := by
      filter_upwards [ae_restrict_of_ae_restrict_of_subset hsub (Lp.coeFn_sub g h)] with s hs
      rw [hs, Pi.sub_apply]
    rw [integral_congr_ae hae, integral_sub hgi hhi, mul_sub]
  apply Lp.ext
  filter_upwards [liftN_ae hN (projN hN (g - h)),
    Lp.coeFn_sub (liftN hN (projN hN g)) (liftN hN (projN hN h)),
    liftN_ae hN (projN hN g), liftN_ae hN (projN hN h)] with s h1 h2 h3 h4
  rw [h1, h2, Pi.sub_apply, h3, h4, liftFun, liftFun, liftFun, hp_sub]

/-- Strong pointwise `L²` convergence `‖g - P_N g‖ → 0` for every `g ∈ L²([0, 1])`
(proved via `MemLp.induction_dense`, outer regularity, rational open-interval exhaustion,
and `‖1_F - P_N 1_F‖² ≤ (2 M c²) / N` on finite unions of open intervals). -/
theorem tendsto_norm_sub_liftN_projN (g : L2) :
    Tendsto (fun N : ℕ => ‖g - liftN (Nat.succ_pos N) (projN (Nat.succ_pos N) g)‖) atTop (𝓝 0) := by
  -- Predicate: MemLp f 2 μ and its Lp class satisfies P_N f → f in L²
  let Good : (ℝ → ℝ) → Prop := fun f =>
    ∃ hf : MemLp f 2 μ,
      Tendsto (fun N : ℕ => ‖hf.toLp f - liftN (Nat.succ_pos N) (projN (Nat.succ_pos N) (hf.toLp f))‖)
        atTop (𝓝 0)
  have hGood_add : ∀ f1 f2 : ℝ → ℝ, Good f1 → Good f2 → Good (f1 + f2) := by
    rintro f1 f2 ⟨hf1, ht1⟩ ⟨hf2, ht2⟩
    refine ⟨hf1.add hf2, ?_⟩
    have hto : (hf1.add hf2).toLp (f1 + f2) = hf1.toLp f1 + hf2.toLp f2 :=
      MemLp.toLp_add hf1 hf2
    have hadd_p : ∀ N : ℕ,
        liftN (Nat.succ_pos N) (projN (Nat.succ_pos N) (hf1.toLp f1 + hf2.toLp f2)) =
          liftN (Nat.succ_pos N) (projN (Nat.succ_pos N) (hf1.toLp f1)) +
          liftN (Nat.succ_pos N) (projN (Nat.succ_pos N) (hf2.toLp f2)) := by
      intro N
      have h1 := liftN_projN_sub (Nat.succ_pos N) (hf1.toLp f1 + hf2.toLp f2) (hf2.toLp f2)
      rw [add_sub_cancel_right] at h1
      exact eq_add_of_sub_eq h1.symm
    refine squeeze_zero (fun _ => norm_nonneg _) (fun N => ?_) (by simpa using ht1.add ht2)
    rw [hto, hadd_p N]
    have hsp : (hf1.toLp f1 + hf2.toLp f2) -
        (liftN (Nat.succ_pos N) (projN (Nat.succ_pos N) (hf1.toLp f1)) +
         liftN (Nat.succ_pos N) (projN (Nat.succ_pos N) (hf2.toLp f2))) =
        (hf1.toLp f1 - liftN (Nat.succ_pos N) (projN (Nat.succ_pos N) (hf1.toLp f1))) +
        (hf2.toLp f2 - liftN (Nat.succ_pos N) (projN (Nat.succ_pos N) (hf2.toLp f2))) := by abel
    rw [hsp]; exact norm_add_le _ _
  -- Step 1: Every finite union of open intervals F = ⋃ k ∈ S, Ioo (a k) (b k) satisfies Good (F.indicator c)
  have hGood_finUnion_Ioo : ∀ (c : ℝ) (S : Finset (ℚ × ℚ)),
      Good ((⋃ q ∈ S, Set.Ioo (q.1 : ℝ) (q.2 : ℝ)).indicator fun _ => c) := by
    intro c S
    let F : Set ℝ := ⋃ q ∈ S, Set.Ioo (q.1 : ℝ) (q.2 : ℝ)
    have hF_meas : MeasurableSet F :=
      Finset.measurableSet_biUnion S fun _ _ => measurableSet_Ioo
    have hF_mem : MemLp (F.indicator fun _ => c) 2 μ :=
      MemLp.of_bound (aestronglyMeasurable_const.indicator hF_meas) |c| (Eventually.of_forall fun s => by
        rw [Real.norm_eq_abs]; by_cases hs : s ∈ F <;> simp [hs])
    refine ⟨hF_mem, ?_⟩
    let fL2 : L2 := hF_mem.toLp (F.indicator fun _ => c)
    -- Bound ‖fL2 - P_N fL2‖^2 ≤ (2 * S.card * (2 * |c|)^2) / N
    have hbound : ∀ N : ℕ,
        ‖fL2 - liftN (Nat.succ_pos N) (projN (Nat.succ_pos N) fL2)‖ ≤
          Real.sqrt ((2 * (S.card : ℝ) * (2 * |c|) ^ 2) / ((N + 1 : ℕ) : ℝ)) := by
      intro N
      have hN : 0 < N + 1 := Nat.succ_pos N
      have hNpos : (0 : ℝ) < (N + 1 : ℕ) := Nat.cast_pos.mpr hN
      suffices hsq : ‖fL2 - liftN hN (projN hN fL2)‖ ^ 2 ≤
          (2 * (S.card : ℝ) * (2 * |c|) ^ 2) / ((N + 1 : ℕ) : ℝ) by
        have hsr := Real.sq_sqrt (div_nonneg (mul_nonneg (mul_nonneg zero_le_two (Nat.cast_nonneg S.card))
          (sq_nonneg (2 * |c|))) hNpos.le)
        nlinarith [norm_nonneg (fL2 - liftN hN (projN hN fL2)),
          Real.sqrt_nonneg ((2 * (S.card : ℝ) * (2 * |c|) ^ 2) / ((N + 1 : ℕ) : ℝ))]
      rw [← real_inner_self_eq_norm_sq, L2.inner_def]
      have hsq_ae : (fun s => inner ℝ ((fL2 - liftN hN (projN hN fL2)) s)
          ((fL2 - liftN hN (projN hN fL2)) s)) =ᵐ[μ]
          fun s => ((fL2 - liftN hN (projN hN fL2)) s) ^ 2 :=
        Eventually.of_forall fun s => by simp [sq]
      rw [integral_congr_ae hsq_ae]
      have hgsq : Integrable (fun s => ((fL2 - liftN hN (projN hN fL2)) s) ^ 2) μ := by
        simpa [Real.norm_eq_abs, sq_abs] using (Lp.memLp (fL2 - liftN hN (projN hN fL2))).integrable_sq
      rw [integral_Icc_eq_sum_cells hN hgsq]
      -- Classify cells: "bad" cells contain some endpoint q.1 or q.2 in (i/N, (i+1)/N)
      let bad : Finset (Fin (N + 1)) :=
        Finset.univ.filter fun i =>
          ∃ q ∈ S,
            (((i.val : ℝ) / ((N + 1 : ℕ) : ℝ) < (q.1 : ℝ) ∧
              (q.1 : ℝ) < ((i.val + 1 : ℕ) : ℝ) / ((N + 1 : ℕ) : ℝ)) ∨
             ((i.val : ℝ) / ((N + 1 : ℕ) : ℝ) < (q.2 : ℝ) ∧
              (q.2 : ℝ) < ((i.val + 1 : ℕ) : ℝ) / ((N + 1 : ℕ) : ℝ)))
      -- At most 2 * S.card bad cells (open intervals (i/N, (i+1)/N) are pairwise disjoint)
      have hbad_card : (bad.card : ℝ) ≤ 2 * (S.card : ℝ) := by
        have hnat : bad.card ≤ 2 * S.card := by
          let B1 := S.biUnion fun q => Finset.univ.filter fun i : Fin (N + 1) =>
            (i.val : ℝ) / ((N + 1 : ℕ) : ℝ) < (q.1 : ℝ) ∧
            (q.1 : ℝ) < ((i.val + 1 : ℕ) : ℝ) / ((N + 1 : ℕ) : ℝ)
          let B2 := S.biUnion fun q => Finset.univ.filter fun i : Fin (N + 1) =>
            (i.val : ℝ) / ((N + 1 : ℕ) : ℝ) < (q.2 : ℝ) ∧
            (q.2 : ℝ) < ((i.val + 1 : ℕ) : ℝ) / ((N + 1 : ℕ) : ℝ)
          have hsub : bad ⊆ B1 ∪ B2 := by
            intro i hi
            simp only [bad, Finset.mem_filter, Finset.mem_univ, true_and] at hi
            rcases hi with ⟨q, hq, h1 | h2⟩
            · exact Finset.mem_union_left _
                (Finset.mem_biUnion.mpr ⟨q, hq, Finset.mem_filter.mpr ⟨Finset.mem_univ _, h1⟩⟩)
            · exact Finset.mem_union_right _
                (Finset.mem_biUnion.mpr ⟨q, hq, Finset.mem_filter.mpr ⟨Finset.mem_univ _, h2⟩⟩)
          have hcard_one : ∀ x : ℝ, (Finset.univ.filter fun i : Fin (N + 1) =>
              (i.val : ℝ) / ((N + 1 : ℕ) : ℝ) < x ∧
              x < ((i.val + 1 : ℕ) : ℝ) / ((N + 1 : ℕ) : ℝ)).card ≤ 1 := by
            intro x
            refine Finset.card_le_one.mpr fun i hi j hj => ?_
            simp only [Finset.mem_filter, Finset.mem_univ, true_and] at hi hj
            have h1 : (i.val : ℝ) < ((j.val + 1 : ℕ) : ℝ) := by
              have := lt_trans hi.1 hj.2
              exact (div_lt_div_iff_of_pos_right hNpos).mp this
            have h2 : (j.val : ℝ) < ((i.val + 1 : ℕ) : ℝ) := by
              have := lt_trans hj.1 hi.2
              exact (div_lt_div_iff_of_pos_right hNpos).mp this
            have h1' : i.val < j.val + 1 := by exact_mod_cast h1
            have h2' : j.val < i.val + 1 := by exact_mod_cast h2
            ext; omega
          have hB1 : B1.card ≤ S.card :=
            (Finset.card_biUnion_le).trans (by
              calc ∑ q ∈ S, (Finset.univ.filter fun i : Fin (N + 1) => _).card
                  ≤ ∑ _q ∈ S, 1 := Finset.sum_le_sum fun q _ => hcard_one (q.1 : ℝ)
                _ = S.card := by simp)
          have hB2 : B2.card ≤ S.card :=
            (Finset.card_biUnion_le).trans (by
              calc ∑ q ∈ S, (Finset.univ.filter fun i : Fin (N + 1) => _).card
                  ≤ ∑ _q ∈ S, 1 := Finset.sum_le_sum fun q _ => hcard_one (q.2 : ℝ)
                _ = S.card := by simp)
          calc bad.card ≤ (B1 ∪ B2).card := Finset.card_le_card hsub
            _ ≤ B1.card + B2.card := Finset.card_union_le _ _
            _ ≤ S.card + S.card := add_le_add hB1 hB2
            _ = 2 * S.card := by ring
        exact_mod_cast hnat
      -- On every cell i: if i ∉ bad, integral = 0; if i ∈ bad, integral ≤ (2|c|)^2 / (N+1)
      have hcell_le : ∀ i : Fin (N + 1),
          ∫ s in Set.Ioc ((i.val : ℝ) / ((N + 1 : ℕ) : ℝ)) (((i.val + 1 : ℕ) : ℝ) / ((N + 1 : ℕ) : ℝ)),
            ((fL2 - liftN hN (projN hN fL2)) s) ^ 2 ≤
          if i ∈ bad then (2 * |c|) ^ 2 / ((N + 1 : ℕ) : ℝ) else 0 := by
        intro i
        let a := (i.val : ℝ) / ((N + 1 : ℕ) : ℝ)
        let b := ((i.val + 1 : ℕ) : ℝ) / ((N + 1 : ℕ) : ℝ)
        have hab : a ≤ b := div_le_div_of_nonneg_right (by exact_mod_cast Nat.le_succ i.val) hNpos.le
        have hlen : b - a = ((N + 1 : ℕ) : ℝ)⁻¹ := by dsimp [a, b]; push_cast; field_simp [hNpos.ne']; ring
        have hsub : Set.Ioc a b ⊆ Set.Icc 0 1 := fun s hs => by
          have h0 : (0 : ℝ) ≤ a := by dsimp [a]; positivity
          have h1 : b ≤ 1 := by dsimp [b]; rw [div_le_one hNpos]; exact_mod_cast i.isLt
          exact ⟨h0.trans hs.1.le, hs.2.trans h1⟩
        have hIoc_lt : volume (Set.Ioc a b) < ⊤ := by rw [Real.volume_Ioc]; exact ENNReal.ofReal_lt_top
        have hne_b : volume ({b} : Set ℝ) = 0 := measure_singleton _
        have hproj_abs : |projN hN fL2 i| ≤ |c| := by
          unfold projN
          change |((N + 1 : ℕ) : ℝ) * ∫ s in Set.Ioc a b, fL2 s| ≤ |c|
          rw [abs_mul, abs_of_pos hNpos]
          have hfa : ∀ᵐ s ∂(volume.restrict (Set.Ioc a b)), fL2 s = F.indicator (fun _ => c) s :=
            ae_restrict_of_ae_restrict_of_subset hsub hF_mem.coeFn_toLp
          have hfi : IntegrableOn fL2 (Set.Ioc a b) volume := IntegrableOn.mono_set (l2_integrable fL2) hsub
          have hint : |∫ s in Set.Ioc a b, fL2 s| ≤ |c| * ((N + 1 : ℕ) : ℝ)⁻¹ := by
            calc
              |∫ s in Set.Ioc a b, fL2 s| ≤ ∫ s in Set.Ioc a b, |fL2 s| := by
                simpa only [Real.norm_eq_abs] using
                  norm_integral_le_integral_norm (μ := volume.restrict (Set.Ioc a b)) (fun s => fL2 s)
              _ ≤ ∫ _s in Set.Ioc a b, |c| := by
                refine integral_mono_ae hfi.abs (integrableOn_const_Ioc a b |c|) ?_
                filter_upwards [hfa] with s hs; rw [hs]; by_cases h : s ∈ F <;> simp [h]
              _ = |c| * ((N + 1 : ℕ) : ℝ)⁻¹ := by
                rw [setIntegral_const, smul_eq_mul, Real.volume_real_Ioc_of_le hab, hlen, mul_comm]
          have hmul := mul_le_mul_of_nonneg_left hint hNpos.le
          have hrhs : ((N + 1 : ℕ) : ℝ) * (|c| * ((N + 1 : ℕ) : ℝ)⁻¹) = |c| := by field_simp [hNpos.ne']
          linarith
        split_ifs with hbad
        · have hgi : IntegrableOn (fun s => ((fL2 - liftN hN (projN hN fL2)) s) ^ 2) (Set.Ioc a b) volume :=
            IntegrableOn.mono_set hgsq hsub
          calc
            ∫ s in Set.Ioc a b, ((fL2 - liftN hN (projN hN fL2)) s) ^ 2
                ≤ ∫ _s in Set.Ioc a b, (2 * |c|) ^ 2 := by
                  refine integral_mono_ae hgi (integrableOn_const_Ioc a b ((2 * |c|) ^ 2)) ?_
                  filter_upwards [ae_restrict_of_ae_restrict_of_subset hsub
                      (Lp.coeFn_sub fL2 (liftN hN (projN hN fL2))),
                    ae_restrict_of_ae_restrict_of_subset hsub hF_mem.coeFn_toLp,
                    ae_restrict_of_ae_restrict_of_subset hsub (liftN_ae hN (projN hN fL2)),
                    ae_restrict_mem measurableSet_Ioc,
                    ae_restrict_of_ae (compl_mem_ae_iff.mpr hne_b)] with s hsub_s hf_s hl_s hs hns
                  rw [hsub_s, Pi.sub_apply, hf_s, hl_s, liftFun,
                    cellIdx_eq_of_mem_Ioo hN i hs.1.le (lt_of_le_of_ne hs.2 hns)]
                  have hf_le : |F.indicator (fun _ => c) s| ≤ |c| := by
                    by_cases h : s ∈ F <;> simp [h]
                  have habs : |F.indicator (fun _ => c) s - projN hN fL2 i| ≤ 2 * |c| := by
                    linarith [abs_sub_le_add (F.indicator (fun _ => c) s) (projN hN fL2 i)]
                  rw [← sq_abs]; exact pow_le_pow_left₀ (abs_nonneg _) habs 2
            _ = (2 * |c|) ^ 2 / ((N + 1 : ℕ) : ℝ) := by
                  rw [setIntegral_const, smul_eq_mul, Real.volume_real_Ioc_of_le hab, hlen,
                    div_eq_mul_inv, mul_comm]
        · -- Good cell: no endpoint in (a, b), so F.indicator c is constant on (a, b)!
          have hno : ∀ q ∈ S, ¬ (a < (q.1 : ℝ) ∧ (q.1 : ℝ) < b) ∧ ¬ (a < (q.2 : ℝ) ∧ (q.2 : ℝ) < b) := by
            intro q hq
            have hnot : ¬ ∃ q ∈ S, (a < (q.1 : ℝ) ∧ (q.1 : ℝ) < b) ∨ (a < (q.2 : ℝ) ∧ (q.2 : ℝ) < b) := by
              simpa [bad, a, b] using hbad
            exact ⟨fun h => hnot ⟨q, hq, Or.inl h⟩, fun h => hnot ⟨q, hq, Or.inr h⟩⟩
          let m := (a + b) / 2
          have hm_in : a < m ∧ m < b := by
            have hlt : a < b := by linarith [inv_pos.mpr hNpos]
            constructor <;> dsimp [m] <;> linarith
          have hconst_F : ∀ s ∈ Set.Ioo a b, F.indicator (fun _ => c) s = F.indicator (fun _ => c) m := by
            intro s hs
            have hiff : s ∈ F ↔ m ∈ F := by
              simp only [F, Set.mem_iUnion, Set.mem_Ioo]
              refine exists_congr fun q => exists_congr fun hq => ?_
              obtain ⟨hn1, hn2⟩ := hno q hq
              constructor <;> rintro ⟨h1, h2⟩ <;> constructor
              · by_contra hle; push Not at hle; exact hn1 ⟨lt_of_lt_of_le hm_in.1 hle, lt_trans h1 hs.2⟩
              · by_contra hle; push Not at hle; exact hn2 ⟨lt_trans hs.1 h2, lt_of_le_of_lt hle hm_in.2⟩
              · by_contra hle; push Not at hle; exact hn1 ⟨lt_of_lt_of_le hs.1 hle, lt_trans h1 hm_in.2⟩
              · by_contra hle; push Not at hle; exact hn2 ⟨lt_trans hm_in.1 h2, lt_of_le_of_lt hle hs.2⟩
            by_cases h : m ∈ F
            · simp [h, hiff.mpr h]
            · simp [h, mt hiff.mp h]
          have hproj_eq : projN hN fL2 i = F.indicator (fun _ => c) m := by
            unfold projN
            change ((N + 1 : ℕ) : ℝ) * ∫ s in Set.Ioc a b, fL2 s = F.indicator (fun _ => c) m
            have hae : ∀ᵐ s ∂(volume.restrict (Set.Ioc a b)), fL2 s = F.indicator (fun _ => c) m := by
              filter_upwards [ae_restrict_of_ae_restrict_of_subset hsub hF_mem.coeFn_toLp,
                ae_restrict_mem measurableSet_Ioc,
                ae_restrict_of_ae (compl_mem_ae_iff.mpr hne_b)] with s hfs hs hns
              rw [hfs]; exact hconst_F s ⟨hs.1, lt_of_le_of_ne hs.2 hns⟩
            rw [integral_congr_ae hae, setIntegral_const, smul_eq_mul, Real.volume_real_Ioc_of_le hab,
              hlen, ← mul_assoc, mul_inv_cancel₀ hNpos.ne', one_mul]
          have hae_zero : ∀ᵐ s ∂(volume.restrict (Set.Ioc a b)),
              ((fL2 - liftN hN (projN hN fL2)) s) ^ 2 = 0 := by
            filter_upwards [ae_restrict_of_ae_restrict_of_subset hsub
                (Lp.coeFn_sub fL2 (liftN hN (projN hN fL2))),
              ae_restrict_of_ae_restrict_of_subset hsub hF_mem.coeFn_toLp,
              ae_restrict_of_ae_restrict_of_subset hsub (liftN_ae hN (projN hN fL2)),
              ae_restrict_mem measurableSet_Ioc,
              ae_restrict_of_ae (compl_mem_ae_iff.mpr hne_b)] with s hsub_s hf_s hl_s hs hns
            rw [hsub_s, Pi.sub_apply, hf_s, hl_s, liftFun,
              cellIdx_eq_of_mem_Ioo hN i hs.1.le (lt_of_le_of_ne hs.2 hns), hproj_eq,
              hconst_F s ⟨hs.1, lt_of_le_of_ne hs.2 hns⟩, sub_self, zero_pow (by norm_num)]
          rw [integral_congr_ae hae_zero, integral_zero]
      calc
        ∑ i : Fin (N + 1), ∫ s in Set.Ioc ((i.val : ℝ) / ((N + 1 : ℕ) : ℝ))
            (((i.val + 1 : ℕ) : ℝ) / ((N + 1 : ℕ) : ℝ)), ((fL2 - liftN hN (projN hN fL2)) s) ^ 2
            ≤ ∑ i : Fin (N + 1), if i ∈ bad then (2 * |c|) ^ 2 / ((N + 1 : ℕ) : ℝ) else 0 :=
              Finset.sum_le_sum fun i _ => hcell_le i
        _ = (bad.card : ℝ) * ((2 * |c|) ^ 2 / ((N + 1 : ℕ) : ℝ)) := by
              rw [← Finset.sum_filter, Finset.filter_mem_eq_inter, Finset.univ_inter,
                Finset.sum_const, nsmul_eq_mul]
        _ ≤ (2 * (S.card : ℝ)) * ((2 * |c|) ^ 2 / ((N + 1 : ℕ) : ℝ)) :=
              mul_le_mul_of_nonneg_right hbad_card (by positivity)
        _ = (2 * (S.card : ℝ) * (2 * |c|) ^ 2) / ((N + 1 : ℕ) : ℝ) := by ring
    have hlim : Tendsto (fun N : ℕ =>
        Real.sqrt ((2 * (S.card : ℝ) * (2 * |c|) ^ 2) / ((N + 1 : ℕ) : ℝ))) atTop (𝓝 0) := by
      have h1 : Tendsto (fun N : ℕ => (1 : ℝ) / ((N : ℝ) + 1)) atTop (𝓝 0) :=
        tendsto_one_div_add_atTop_nhds_zero_nat
      have h2 : Tendsto (fun N : ℕ => (2 * (S.card : ℝ) * (2 * |c|) ^ 2) / ((N + 1 : ℕ) : ℝ))
          atTop (𝓝 0) := by
        simpa [Nat.cast_add, Nat.cast_one, div_eq_mul_inv] using
          h1.const_mul (2 * (S.card : ℝ) * (2 * |c|) ^ 2)
      simpa only [Function.comp_def, Real.sqrt_zero] using (Real.continuous_sqrt.tendsto 0).comp h2
    exact squeeze_zero (fun _ => norm_nonneg _) hbound hlim
  -- Step 2: Density of Good in L² via MemLp.induction_dense + OuterRegular + rational Ioo exhaustion
  have hGood_dense : ∀ (ε : ℝ), 0 < ε → ∃ f : ℝ → ℝ, ∃ hf : Good f, ‖g - hf.1.toLp f‖ ≤ ε := by
    intro ε hε
    obtain ⟨f, hf_dist, hf_good⟩ := (Lp.memLp g).induction_dense (by norm_num : (2 : ℝ≥0∞) ≠ ∞) Good
      (fun c s hs hsμ δ hδ => by
        by_cases hc : c = 0
        · refine ⟨(∅ : Set ℝ).indicator fun _ => c, ?_, ?_⟩
          · simp [hc]
          · simpa using hGood_finUnion_Ioo c ∅
        · have hc_pos : 0 < |c| := abs_pos.mpr hc
          -- Choose η > 0 so that |c| * √(2 η) ≤ δ
          obtain ⟨r, hr_pos, hr_le⟩ : ∃ r : ℝ, 0 < r ∧ ENNReal.ofReal r ≤ δ := by
            rcases eq_or_ne δ ⊤ with rfl | htop
            · exact ⟨1, zero_lt_one, le_top⟩
            · exact ⟨δ.toReal, ENNReal.toReal_pos hδ htop, (ENNReal.ofReal_toReal htop).le⟩
          let η : ℝ := (r / (2 * |c|)) ^ 2
          have hη_pos : 0 < η := by dsimp [η]; positivity
          obtain ⟨U, hsU, hU_open, hU_lt, hUs_lt⟩ :=
            hs.exists_isOpen_sdiff_lt (ne_top_of_lt hsμ) (ENNReal.ofReal_pos.mpr hη_pos).ne'
          -- Cover open U by countable union of rational open intervals Ioo q.1 q.2 ⊆ U
          let Qsub := {q : ℚ × ℚ // Set.Ioo (q.1 : ℝ) (q.2 : ℝ) ⊆ U}
          have hU_eq : U = ⋃ q : Qsub, Set.Ioo (q.1.1 : ℝ) (q.1.2 : ℝ) := by
            ext x; constructor
            · intro hx
              obtain ⟨ε0, hε0, hball⟩ := Metric.isOpen_iff.mp hU_open x hx
              obtain ⟨q1, hq1_lo, hq1_hi⟩ := exists_rat_btwn (by linarith : x - ε0 < x)
              obtain ⟨q2, hq2_lo, hq2_hi⟩ := exists_rat_btwn (by linarith : x < x + ε0)
              have hsub : Set.Ioo (q1 : ℝ) (q2 : ℝ) ⊆ U := fun y hy =>
                hball (Metric.mem_ball.mpr (by rw [Real.dist_eq, abs_lt]; constructor <;> linarith [hy.1, hy.2]))
              exact Set.mem_iUnion.mpr ⟨⟨(q1, q2), hsub⟩, ⟨hq1_hi, hq2_lo⟩⟩
            · intro hx; rcases Set.mem_iUnion.mp hx with ⟨q, hqx⟩; exact q.2 hqx
          -- Exhaust countable Qsub by finite Finset S ⊆ ℚ × ℚ with μ (U \ F) < η
          have hfin_approx : ∃ S : Finset (ℚ × ℚ),
              (∀ q ∈ S, Set.Ioo (q.1 : ℝ) (q.2 : ℝ) ⊆ U) ∧
              μ (U \ ⋃ q ∈ S, Set.Ioo (q.1 : ℝ) (q.2 : ℝ)) < ENNReal.ofReal η := by
            by_cases hne : Nonempty Qsub
            · haveI : Nonempty Qsub := hne
              obtain ⟨enum, hsurj⟩ := exists_surjective_nat Qsub
              let A : ℕ → Set ℝ := fun n => ⋃ k < n, Set.Ioo ((enum k).1.1 : ℝ) ((enum k).1.2 : ℝ)
              have hA_mono : Monotone A := fun m n hmn x hx => by
                rcases Set.mem_iUnion.mp hx with ⟨k, hk⟩
                rcases Set.mem_iUnion.mp hk with ⟨hkm, hxk⟩
                exact Set.mem_iUnion.mpr ⟨k, Set.mem_iUnion.mpr ⟨lt_of_lt_of_le hkm hmn, hxk⟩⟩
              have hA_union : (⋃ n : ℕ, A n) = U := by
                rw [hU_eq]; ext x; constructor
                · intro hx
                  rcases Set.mem_iUnion.mp hx with ⟨n, hn⟩
                  rcases Set.mem_iUnion.mp hn with ⟨k, hk⟩
                  rcases Set.mem_iUnion.mp hk with ⟨_, hxk⟩
                  exact Set.mem_iUnion.mpr ⟨enum k, hxk⟩
                · intro hx
                  rcases Set.mem_iUnion.mp hx with ⟨q, hqx⟩
                  obtain ⟨k, rfl⟩ := hsurj q
                  exact Set.mem_iUnion.mpr ⟨k + 1, Set.mem_iUnion.mpr ⟨k, Set.mem_iUnion.mpr ⟨Nat.lt_succ_self k, hqx⟩⟩⟩
              have htend := MeasureTheory.tendsto_measure_iUnion_atTop (μ := μ) hA_mono
              rw [hA_union] at htend
              have hU_ne : μ U ≠ ⊤ := ne_top_of_lt hU_lt
              have hsub_lim : Tendsto (fun n => μ (U \ A n)) atTop (𝓝 0) := by
                have hdiff : ∀ n, μ (U \ A n) = μ U - μ (A n) := fun n => by
                  have hsub : A n ⊆ U := by
                    intro x hx; rw [← hA_union]; exact Set.mem_iUnion.mpr ⟨n, hx⟩
                  have hAm : MeasurableSet (A n) :=
                    MeasurableSet.iUnion fun k => MeasurableSet.iUnion fun _ => measurableSet_Ioo
                  exact measure_diff hsub hAm.nullMeasurableSet (ne_top_of_lt ((measure_mono hsub).trans_lt hU_lt))
                simp_rw [hdiff]
                have h0 : μ U - μ U = 0 := tsub_self _
                rw [← h0]
                exact ENNReal.Tendsto.sub tendsto_const_nhds htend (Or.inl hU_ne)
              obtain ⟨N0, hN0⟩ := Filter.eventually_atTop.mp
                (hsub_lim.eventually (Iio_mem_nhds (ENNReal.ofReal_pos.mpr hη_pos)))
              let S : Finset (ℚ × ℚ) := (Finset.range N0).image (fun k => (enum k).1)
              have hF_eq : (⋃ q ∈ S, Set.Ioo (q.1 : ℝ) (q.2 : ℝ)) = A N0 := by
                ext x; simp only [S, A, Set.mem_iUnion, Finset.mem_image, Finset.mem_range, exists_prop]
                constructor
                · rintro ⟨q, ⟨k, hk, rfl⟩, hx⟩; exact ⟨k, hk, hx⟩
                · rintro ⟨k, hk, hx⟩; exact ⟨(enum k).1, ⟨k, hk, rfl⟩, hx⟩
              refine ⟨S, fun q hq => ?_, ?_⟩
              · rcases Finset.mem_image.mp hq with ⟨k, _, rfl⟩; exact (enum k).2
              · rw [hF_eq]; exact hN0 N0 le_rfl
            · have hU_empty : U = ∅ := by
                rw [hU_eq]; ext x; simp only [Set.mem_iUnion, Set.mem_empty_iff_false, iff_false, not_exists]
                intro q; exact absurd ⟨q⟩ hne
              refine ⟨∅, fun _ h => (Finset.notMem_empty _ h).elim, ?_⟩
              simp [hU_empty, ENNReal.ofReal_pos.mpr hη_pos]
          obtain ⟨S, hSU, hUF_lt⟩ := hfin_approx
          let F : Set ℝ := ⋃ q ∈ S, Set.Ioo (q.1 : ℝ) (q.2 : ℝ)
          have hFU : F ⊆ U := Set.iUnion₂_subset hSU
          have hF_meas : MeasurableSet F := Finset.measurableSet_biUnion S fun _ _ => measurableSet_Ioo
          refine ⟨F.indicator fun _ => c, ?_, hGood_finUnion_Ioo c S⟩
          -- eLpNorm (F.indicator c - s.indicator c) 2 μ ≤ |c| * √(μ (U \ s) + μ (U \ F)) ≤ r ≤ δ
          have hsym_sub : {x : ℝ | F.indicator (fun _ => c) x - s.indicator (fun _ => c) x ≠ 0} ⊆
              (U \ s) ∪ (U \ F) := by
            intro x hx
            simp only [Set.mem_setOf_eq] at hx
            by_cases hxF : x ∈ F
            · by_cases hxs : x ∈ s
              · simp [hxF, hxs] at hx
              · exact Or.inl ⟨hFU hxF, hxs⟩
            · by_cases hxs : x ∈ s
              · exact Or.inr ⟨hsU hxs, hxF⟩
              · simp [hxF, hxs] at hx
          have hdiff_le : ∀ x : ℝ,
              ‖F.indicator (fun _ => c) x - s.indicator (fun _ => c) x‖ ≤
                ((U \ s) ∪ (U \ F)).indicator (fun _ => |c|) x := by
            intro x
            by_cases hx : x ∈ (U \ s) ∪ (U \ F)
            · rw [Set.indicator_of_mem hx, Real.norm_eq_abs]
              by_cases h1 : x ∈ F <;> by_cases h2 : x ∈ s <;> simp [h1, h2]
            · have hz : F.indicator (fun _ => c) x - s.indicator (fun _ => c) x = 0 := by
                by_contra hne; exact hx (hsym_sub hne)
              rw [hz, norm_zero, Set.indicator_of_notMem hx]
          have hU_diff_meas : MeasurableSet ((U \ s) ∪ (U \ F)) :=
            (hU_open.measurableSet.diff hs).union (hU_open.measurableSet.diff hF_meas)
          have heLp_le : eLpNorm (F.indicator (fun _ => c) - s.indicator (fun _ => c)) 2 μ ≤
              ENNReal.ofReal |c| * (μ ((U \ s) ∪ (U \ F))) ^ ((1 : ℝ) / 2) := by
            have h1 : eLpNorm (F.indicator (fun _ => c) - s.indicator (fun _ => c)) 2 μ ≤
                eLpNorm (((U \ s) ∪ (U \ F)).indicator fun _ => |c|) 2 μ :=
              eLpNorm_mono fun x => by
                simpa [Real.norm_eq_abs, abs_of_nonneg (Set.indicator_nonneg (fun _ _ => abs_nonneg c) x)]
                  using hdiff_le x
            refine h1.trans ?_
            rw [eLpNorm_indicator_const hU_diff_meas (by norm_num) (by norm_num)]
            simp [ENNReal.toReal_ofNat, Real.enorm_eq_ofReal (abs_nonneg c)]
          have hmeas_le : μ ((U \ s) ∪ (U \ F)) ≤ ENNReal.ofReal (2 * η) := by
            calc
              μ ((U \ s) ∪ (U \ F)) ≤ μ (U \ s) + μ (U \ F) := measure_union_le _ _
              _ ≤ ENNReal.ofReal η + ENNReal.ofReal η := add_le_add hUs_lt.le hUF_lt.le
              _ = ENNReal.ofReal (2 * η) := by rw [← ENNReal.ofReal_add hη_pos.le hη_pos.le]; ring_nf
          have hpow_le : (μ ((U \ s) ∪ (U \ F))) ^ ((1 : ℝ) / 2) ≤ ENNReal.ofReal (Real.sqrt (2 * η)) := by
            calc
              (μ ((U \ s) ∪ (U \ F))) ^ ((1 : ℝ) / 2)
                  ≤ (ENNReal.ofReal (2 * η)) ^ ((1 : ℝ) / 2) :=
                    ENNReal.rpow_le_rpow hmeas_le (by norm_num)
              _ = ENNReal.ofReal ((2 * η) ^ ((1 : ℝ) / 2)) :=
                    ENNReal.ofReal_rpow_of_nonneg (mul_nonneg zero_le_two hη_pos.le)
                      (by norm_num : (0 : ℝ) ≤ 1 / 2)
              _ = ENNReal.ofReal (Real.sqrt (2 * η)) := by rw [Real.sqrt_eq_rpow]
          have hfinal : ENNReal.ofReal |c| * ENNReal.ofReal (Real.sqrt (2 * η)) ≤ ENNReal.ofReal r := by
            rw [← ENNReal.ofReal_mul (abs_nonneg c)]
            refine ENNReal.ofReal_le_ofReal ?_
            have hsq_le : (|c| * Real.sqrt (2 * η)) ^ 2 ≤ r ^ 2 := by
              rw [mul_pow, Real.sq_sqrt (by positivity : 0 ≤ 2 * η)]
              dsimp [η]; field_simp [hc_pos.ne']; nlinarith
            nlinarith [mul_nonneg (abs_nonneg c) (Real.sqrt_nonneg (2 * η))]
          exact heLp_le.trans ((mul_le_mul_left' hpow_le _).trans (hfinal.trans hr_le)))
      hGood_add (fun _ ⟨hf, _⟩ => hf.aestronglyMeasurable) (ENNReal.ofReal_pos.mpr hε).ne'
    refine ⟨f, hf_good, ?_⟩
    rw [Lp.norm_def]
    have hae : (fun s => (g - hf_good.1.toLp f) s) =ᵐ[μ] fun s => g s - f s := by
      filter_upwards [Lp.coeFn_sub g (hf_good.1.toLp f), hf_good.1.coeFn_toLp] with s h1 h2
      rw [h1, Pi.sub_apply, h2]
    change (eLpNorm (fun s => (g - hf_good.1.toLp f) s) 2 μ).toReal ≤ ε
    rw [eLpNorm_congr_ae hae]
    exact ENNReal.toReal_le_of_le_ofReal hε.le hf_dist
  -- Step 3: Conclude P_N g → g via ‖P_N‖ ≤ 1 and density of Good
  rw [Metric.tendsto_atTop]
  intro ε hε
  obtain ⟨f, ⟨hf_mem, hf_tend⟩, hgf_le⟩ := hGood_dense (ε / 4) (by linarith)
  let fL2 : L2 := hf_mem.toLp f
  obtain ⟨N0, hN0⟩ := Metric.tendsto_atTop.mp hf_tend (ε / 4) (by linarith)
  refine ⟨N0, fun n hn => ?_⟩
  rw [Real.dist_eq, sub_zero, abs_of_nonneg (norm_nonneg _)]
  have hN : 0 < n + 1 := Nat.succ_pos n
  have hf_n : ‖fL2 - liftN hN (projN hN fL2)‖ < ε / 4 := by
    have := hN0 n hn
    rwa [Real.dist_eq, sub_zero, abs_of_nonneg (norm_nonneg _)] at this
  have htri : ‖g - liftN hN (projN hN g)‖ ≤
      ‖g - fL2‖ + ‖fL2 - liftN hN (projN hN fL2)‖ + ‖liftN hN (projN hN (fL2 - g))‖ := by
    have hsplit : g - liftN hN (projN hN g) =
        (g - fL2) + (fL2 - liftN hN (projN hN fL2)) + liftN hN (projN hN (fL2 - g)) := by
      rw [liftN_projN_sub hN fL2 g]; abel
    rw [hsplit]
    exact (norm_add_le _ _).trans (add_le_add (norm_add_le _ _) le_rfl)
  have hproj_sub : ‖liftN hN (projN hN (fL2 - g))‖ ≤ ε / 4 := by
    refine (norm_liftN_projN_le hN (fL2 - g)).trans ?_
    rw [norm_sub_rev]; exact hgf_le
  linarith

/-- Strong pointwise mesh consistency (`thm:joint-energy-phase-bridge`):
for EVERY `X ∈ ContBoxState P` (with no smoothness assumption on `X`),
`‖J_N (T̂_{N,u} (J_N† X)) - T_u X‖_ω → 0` as `N → ∞`. -/
theorem joint_energy_phase_strong_pointwise_consistency
    (P : JointBridgeParams) (u : ℝ) (ω : Fin 3 → ℝ) (hω : ∀ r, 0 < ω r) (X : ContBoxState P) :
    Tendsto (fun N : ℕ =>
      contWeightedDist ω
        (liftBoxState (Nat.succ_pos N) (discStep P (Nat.succ_pos N) u (projBoxState (Nat.succ_pos N) X)))
        (contStep P u X)) atTop (𝓝 0) := by
  set Q := weightedRowGain P.gainMatrix ω
  have hQ0 : 0 ≤ Q := weightedRowGain_nonneg P.gainMatrix_nonneg hω
  have hPN_lim : Tendsto (fun N : ℕ =>
      contWeightedDist ω X (liftBoxState (Nat.succ_pos N) (projBoxState (Nat.succ_pos N) X))) atTop (𝓝 0) := by
    have hf0 := (tendsto_norm_sub_liftN_projN X.f).const_mul (ω 0)
    have he0 := (tendsto_norm_sub_liftN_projN X.e).const_mul (ω 1)
    have hφ0 := (tendsto_norm_sub_liftN_projN X.φ).const_mul (ω 2)
    simpa [contWeightedDist, liftBoxState, projBoxState] using hf0.max (he0.max hφ0)
  have hD_lim : Tendsto (fun N : ℕ => P.Domega ω / ((N + 1 : ℕ) : ℝ)) atTop (𝓝 0) := by
    have h1 : Tendsto (fun N : ℕ => (1 : ℝ) / ((N : ℝ) + 1)) atTop (𝓝 0) :=
      tendsto_one_div_add_atTop_nhds_zero_nat
    simpa [Nat.cast_add, Nat.cast_one, div_eq_mul_inv] using h1.const_mul (P.Domega ω)
  have hrhs_lim : Tendsto (fun N : ℕ =>
      P.Domega ω / ((N + 1 : ℕ) : ℝ) +
        Q * contWeightedDist ω X (liftBoxState (Nat.succ_pos N) (projBoxState (Nat.succ_pos N) X)))
      atTop (𝓝 0) := by
    simpa using hD_lim.add (hPN_lim.const_mul Q)
  refine squeeze_zero (fun N => (mul_nonneg (hω 0).le (norm_nonneg _)).trans (le_max_left _ _))
    (fun N => (joint_energy_phase_mesh_and_fixed_point_error P (Nat.succ_pos N) u ω hω).1 X) hrhs_lim

/-! ## Section 5: Rational Joint Sector with Nonconstant Equilibria (`prop-joint-energy-phase-rational-sector`) -/

/-- Exact rational parameters of Proposition `prop:joint-energy-phase-rational-sector`. -/
def rationalSectorParams : JointBridgeParams where
  κ := 1 / 4
  ν := 1
  E₀ := 1 / 32
  θ₀ := 1 / 32
  γe := 1 / 4
  γφ := 1 / 4
  βe := 1 / 256
  βφ := 1 / 256
  ηφ := 1
  hκ := by norm_num
  hν := by norm_num
  hE₀ := by norm_num
  hθ₀_pos := by norm_num
  hθ₀_lt := by linarith [Real.two_le_pi]
  ke := fun _ _ => 1
  kφ := fun _ _ => 1
  keBound := 1
  kφBound := 1
  hkeB := by norm_num
  hkφB := by norm_num
  hke_bound := fun _ _ => by norm_num
  hkφ_bound := fun _ _ => by norm_num
  Lke := 0
  Lkφ := 0
  hLke := le_rfl
  hLkφ := le_rfl
  hke_lip := fun _ _ _ _ => by norm_num
  hkφ_lip := fun _ _ _ _ => by norm_num
  aBias := fun s => s / 4
  e₀Bias := fun s => s / 128
  φ₀Bias := fun s => s / 256
  La := 1 / 4
  Le₀ := 1 / 128
  Lφ₀ := 1 / 256
  hLa := by norm_num
  hLe₀ := by norm_num
  hLφ₀ := by norm_num
  ha_lip := fun s s' => by
    rw [show s / 4 - s' / 4 = (1 / 4 : ℝ) * (s - s') by ring, abs_mul,
      abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 4)]
  he₀_lip := fun s s' => by
    rw [show s / 128 - s' / 128 = (1 / 128 : ℝ) * (s - s') by ring, abs_mul,
      abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 128)]
  hφ₀_lip := fun s s' => by
    rw [show s / 256 - s' / 256 = (1 / 256 : ℝ) * (s - s') by ring, abs_mul,
      abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 256)]

/-- Rational weights `ω = (1, 4, 4)`. -/
def rationalWeights : Fin 3 → ℝ := ![1, 4, 4]

/-- Trig bounds at `θ₀ = 1/32`: `sec(1/32) ≤ 33/32` and `tan(1/32) ≤ 1/16`. -/
theorem rational_trig_bounds :
    (Real.cos (1 / 32 : ℝ))⁻¹ ≤ 33 / 32 ∧ Real.tan (1 / 32 : ℝ) ≤ 1 / 16 := by
  have hcos_ge : 1 - (1 / 32 : ℝ) ^ 2 / 2 ≤ Real.cos (1 / 32 : ℝ) :=
    Real.one_sub_sq_div_two_le_cos
  have hcos_num : (2047 / 2048 : ℝ) ≤ Real.cos (1 / 32 : ℝ) := by linarith [show (1 : ℝ) - (1 / 32) ^ 2 / 2 = 2047 / 2048 by norm_num]
  have hcos_pos : 0 < Real.cos (1 / 32 : ℝ) := by linarith
  have hsec : (Real.cos (1 / 32 : ℝ))⁻¹ ≤ 33 / 32 := by
    have h1 : (Real.cos (1 / 32 : ℝ))⁻¹ ≤ (2047 / 2048 : ℝ)⁻¹ :=
      inv_anti₀ (by norm_num) hcos_num
    linarith [show (2047 / 2048 : ℝ)⁻¹ ≤ 33 / 32 by norm_num]
  have hsin_le : Real.sin (1 / 32 : ℝ) ≤ 1 / 32 := Real.sin_le (by norm_num)
  have hsin0 : 0 ≤ Real.sin (1 / 32 : ℝ) :=
    Real.sin_nonneg_of_nonneg_of_le_pi (by norm_num) (by linarith [Real.two_le_pi])
  have htan : Real.tan (1 / 32 : ℝ) ≤ 1 / 16 := by
    rw [Real.tan_eq_sin_div_cos, div_eq_mul_inv]
    have hmul := mul_le_mul hsin_le hsec (inv_nonneg.mpr hcos_pos.le) (by norm_num)
    linarith
  exact ⟨hsec, htan⟩

/-- Exact discrete midpoint variance identity for `N ≥ 1`:
`∑_{i : Fin N} (2 i + 1 - N)² = N * (N² - 1) / 3` (proved cleanly in `ℝ` by induction). -/
theorem discrete_midpoint_variance (N : ℕ) (hN : 1 ≤ N) :
    (N : ℝ)⁻¹ * ∑ i : Fin N, ((cellMid N i) - 1 / 2) ^ 2 = (1 - ((N : ℝ) ^ 2)⁻¹) / 12 := by
  have hNpos : (0 : ℝ) < N := Nat.cast_pos.mpr hN
  have hsum_sq : ∀ n : ℕ, ∑ i ∈ Finset.range n, (2 * (i : ℝ) + 1 - (n : ℝ)) ^ 2 =
      (n : ℝ) * ((n : ℝ) ^ 2 - 1) / 3 := by
    intro n
    induction n with
    | zero => simp
    | succ m ih =>
      -- Shift by 1: (2i + 1 - (m+1))^2 = (2i + 1 - m)^2 - 2(2i + 1 - m) + 1
      rw [Finset.sum_range_succ]
      have hlin : ∑ i ∈ Finset.range m, (2 * (i : ℝ) + 1 - (m : ℝ)) = 0 := by
        clear ih
        induction m with
        | zero => simp
        | succ k ihk =>
          rw [Finset.sum_range_succ]
          have hshift : ∑ i ∈ Finset.range k, (2 * (i : ℝ) + 1 - ((k + 1 : ℕ) : ℝ)) =
              (∑ i ∈ Finset.range k, (2 * (i : ℝ) + 1 - (k : ℝ))) - (k : ℝ) := by
            have : ∑ i ∈ Finset.range k, (2 * (i : ℝ) + 1 - ((k + 1 : ℕ) : ℝ)) =
                ∑ i ∈ Finset.range k, ((2 * (i : ℝ) + 1 - (k : ℝ)) - 1) := by
              refine Finset.sum_congr rfl fun i _ => by push_cast; ring
            rw [this, Finset.sum_sub_distrib]; simp
          rw [hshift, ihk]; push_cast; ring
      have hshift2 : ∑ i ∈ Finset.range m, (2 * (i : ℝ) + 1 - ((m + 1 : ℕ) : ℝ)) ^ 2 =
          (∑ i ∈ Finset.range m, (2 * (i : ℝ) + 1 - (m : ℝ)) ^ 2) -
          2 * (∑ i ∈ Finset.range m, (2 * (i : ℝ) + 1 - (m : ℝ))) + (m : ℝ) := by
        have : ∑ i ∈ Finset.range m, (2 * (i : ℝ) + 1 - ((m + 1 : ℕ) : ℝ)) ^ 2 =
            ∑ i ∈ Finset.range m, ((2 * (i : ℝ) + 1 - (m : ℝ)) ^ 2 -
              2 * (2 * (i : ℝ) + 1 - (m : ℝ)) + 1) := by
          refine Finset.sum_congr rfl fun i _ => by push_cast; ring
        rw [this, Finset.sum_add_distrib, Finset.sum_sub_distrib, ← Finset.mul_sum]; simp
      rw [hshift2, ih, hlin]; push_cast; ring
  have heq : ∑ i : Fin N, (cellMid N i - 1 / 2) ^ 2 =
      (1 / (4 * (N : ℝ) ^ 2)) * ∑ i ∈ Finset.range N, (2 * (i : ℝ) + 1 - (N : ℝ)) ^ 2 := by
    rw [show (∑ i : Fin N, (cellMid N i - 1 / 2) ^ 2) =
      ∑ i ∈ Finset.range N, ((((i : ℝ) + 1 / 2) / (N : ℝ)) - 1 / 2) ^ 2 from
        Fin.sum_univ_eq_sum_range (fun i => ((((i : ℝ) + 1 / 2) / (N : ℝ)) - 1 / 2) ^ 2) N,
      Finset.mul_sum]
    refine Finset.sum_congr rfl fun i _ => ?_
    field_simp [hNpos.ne']; ring
  rw [heq, hsum_sq N]
  field_simp [hNpos.ne']; ring

private theorem rational_weight_prox :
    ∀ e₁ e₂ φ₁ φ₂ : ℝ, 0 ≤ e₁ → e₁ ≤ 1 / 32 → 0 ≤ e₂ → e₂ ≤ 1 / 32 →
      |φ₁| ≤ 1 / 64 → |φ₂| ≤ 1 / 64 → |weightVal 1 e₁ e₂ φ₁ φ₂ - 1| ≤ 1 / 32 := by
  obtain ⟨hsec, _⟩ := rational_trig_bounds
  intro e₁ e₂ φ₁ φ₂ he10 he11 he20 he21 hφ1 hφ2
  have hdiff_e : |e₁ - e₂| ≤ 1 / 32 := abs_le.mpr ⟨by linarith, by linarith⟩
  have hdiff_φ : |φ₁ - φ₂| ≤ 1 / 32 := by linarith [abs_sub_le_add φ₁ φ₂]
  have hcos_ge1 : (Real.cos (φ₁ - φ₂))⁻¹ ≥ 1 := by
    have hcpos : 0 < Real.cos (φ₁ - φ₂) :=
      Real.cos_pos_of_mem_Ioo ⟨by linarith [(abs_le.mp hdiff_φ).1, Real.two_le_pi],
        by linarith [(abs_le.mp hdiff_φ).2, Real.two_le_pi]⟩
    exact (one_le_inv₀ hcpos).mpr (Real.cos_le_one _)
  have hwb := weightVal_bounds (ν := 1) (θ₀ := 1 / 32) (e₁ := e₁) (e₂ := e₂) (φ₁ := φ₁) (φ₂ := φ₂)
    zero_lt_one (by norm_num) (by linarith [Real.two_le_pi])
    (by linarith : |φ₁| ≤ 1 / 32 / 2) (by linarith : |φ₂| ≤ 1 / 32 / 2)
  have hlo : 1 - 1 / 32 ≤ weightVal 1 e₁ e₂ φ₁ φ₂ := by
    unfold weightVal
    have hexp_ge : 1 - |e₁ - e₂| ≤ Real.exp (-|e₁ - e₂| / 1) := by
      rw [div_one]; linarith [Real.add_one_le_exp (-|e₁ - e₂|)]
    have hge1 : 1 - 1 / 32 ≤ Real.exp (-|e₁ - e₂| / 1) := by linarith
    have hmul := mul_le_mul_of_nonneg_left hcos_ge1 (by linarith : (0 : ℝ) ≤ 1 - 1 / 32)
    have hmul2 := mul_le_mul_of_nonneg_right hge1 (by linarith : (0 : ℝ) ≤ (Real.cos (φ₁ - φ₂))⁻¹)
    linarith
  have hhi : weightVal 1 e₁ e₂ φ₁ φ₂ ≤ 1 + 1 / 32 := by linarith [hwb.2]
  exact abs_le.mpr ⟨by linarith, by linarith⟩

private theorem rational_sector_cont_noncollapse :
    let P := rationalSectorParams
    ∀ (u : ℝ), 0 ≤ u → u ≤ 1 / 4 → ∀ (X : ContBoxState P),
      contStep P u X = X →
      (∀ c : ℝ, (5 / 96 : ℝ) ≤ ‖X.f - QICNLean.L2PositiveWitness.affine 0 c‖) ∧
      (∀ c : ℝ, X.e ≠ QICNLean.L2PositiveWitness.affine 0 c) ∧
      (∀ c : ℝ, X.φ ≠ QICNLean.L2PositiveWitness.affine 0 c) := by
  intro P u hu0 hu1 X hfix
  obtain ⟨hsec, _⟩ := rational_trig_bounds
  have hXfeq : (contStep P u X).f = X.f := congrArg ContBoxState.f hfix
  have hXeeq : (contStep P u X).e = X.e := congrArg ContBoxState.e hfix
  have hXφeq : (contStep P u X).φ = X.φ := congrArg ContBoxState.φ hfix
  -- Clamps are inactive for f, e, φ on u ∈ [0, 1/4]!
  let Xfm := (Lp.aestronglyMeasurable X.f).mk X.f
  let Xem := (Lp.aestronglyMeasurable X.e).mk X.e
  let Xφm := (Lp.aestronglyMeasurable X.φ).mk X.φ
  have hXf_mk : Xfm =ᵐ[μ] X.f := (Lp.aestronglyMeasurable X.f).ae_eq_mk.symm
  have hXe_mk : Xem =ᵐ[μ] X.e := (Lp.aestronglyMeasurable X.e).ae_eq_mk.symm
  have hXφ_mk : Xφm =ᵐ[μ] X.φ := (Lp.aestronglyMeasurable X.φ).ae_eq_mk.symm
  have hXf_ae : (fun s => clamp 0 1 (Xfm s)) =ᵐ[μ] X.f := by
    filter_upwards [hXf_mk, X.hf] with s hs hb
    rw [hs, clamp_eq_self hb.1 hb.2]
  have hXe_ae : (fun s => clamp 0 (1 / 32) (Xem s)) =ᵐ[μ] X.e := by
    filter_upwards [hXe_mk, X.he] with s hs hb
    change 0 ≤ X.e s ∧ X.e s ≤ 1 / 32 at hb
    rw [hs, clamp_eq_self hb.1 hb.2]
  have hXφ_ae : (fun s => clamp (-(1 / 32 / 2)) (1 / 32 / 2) (Xφm s)) =ᵐ[μ] X.φ := by
    filter_upwards [hXφ_mk, X.hφ] with s hs hb
    change -(1 / 32 / 2) ≤ X.φ s ∧ X.φ s ≤ 1 / 32 / 2 at hb
    rw [hs, clamp_eq_self hb.1 hb.2]
  -- Compare X.f with mean-model equilibrium f_mean = affine (1/4) (1/24 + 4u/3)
  let fMean := QICNLean.L2PositiveWitness.equilibrium u
  have hres_le : ‖X.f - (QICNLean.L2PositiveWitness.meanOperator X.f + QICNLean.L2PositiveWitness.forcing u)‖ ≤
      1 / 128 := by
    have hmo_ae : (QICNLean.L2PositiveWitness.meanOperator X.f : ℝ → ℝ) =ᵐ[μ]
        fun _ => (1 / 4 : ℝ) * ∫ t, X.f t ∂μ := by
      have h1 : (QICNLean.L2PositiveWitness.meanOperator X.f : ℝ → ℝ) =ᵐ[μ]
          fun s => (1 / 4 : ℝ) • ((∫ t, X.f t ∂μ) • QICNLean.L2PositiveWitness.one) s := by
        rw [QICNLean.L2PositiveWitness.mean_operator_formula]
        exact Lp.coeFn_smul (1 / 4 : ℝ) ((∫ t, X.f t ∂μ) • QICNLean.L2PositiveWitness.one)
      filter_upwards [h1, Lp.coeFn_smul (∫ t, X.f t ∂μ) QICNLean.L2PositiveWitness.one,
        QICNLean.L2PositiveWitness.affine_ae 0 1] with s hs h2 hone
      rw [hs, smul_eq_mul, h2, Pi.smul_apply, smul_eq_mul, QICNLean.L2PositiveWitness.one, hone]
      ring
    have hdiff_ae : ∀ᵐ s ∂μ,
        |(X.f - (QICNLean.L2PositiveWitness.meanOperator X.f + QICNLean.L2PositiveWitness.forcing u)) s| ≤
          1 / 128 := by
      filter_upwards [Lp.coeFn_sub X.f (QICNLean.L2PositiveWitness.meanOperator X.f + QICNLean.L2PositiveWitness.forcing u),
        Lp.coeFn_add (QICNLean.L2PositiveWitness.meanOperator X.f) (QICNLean.L2PositiveWitness.forcing u),
        (by rw [← hXfeq]; exact (contStepF_memLp P u X).coeFn_toLp : X.f =ᵐ[μ] contStepF_raw P u X),
        ae_restrict_mem measurableSet_Icc,
        QICNLean.L2PositiveWitness.affine_ae (1 / 4) u,
        hmo_ae]
        with s hsub hadd hXfraw hs hforc hmo_val
      rw [hsub, Pi.sub_apply, hadd, Pi.add_apply, hXfraw, contStepF_raw]
      have hforc_val : QICNLean.L2PositiveWitness.forcing u s = s / 4 + u := by
        change QICNLean.L2PositiveWitness.affine (1 / 4) u s = _; rw [hforc]; ring
      rw [hmo_val, hforc_val]
      -- Pre-clamp value of X.f lies in [0, 1] so clamp is inactive!
      set Ival := ∫ t, weightVal 1 (clamp 0 (1 / 32) (Xem s)) (clamp 0 (1 / 32) (Xem t))
        (clamp (-(1 / 32 / 2)) (1 / 32 / 2) (Xφm s)) (clamp (-(1 / 32 / 2)) (1 / 32 / 2) (Xφm t)) *
        clamp 0 1 (Xfm t) ∂μ
      have hI_nonneg : 0 ≤ Ival := integral_nonneg fun t => by
        have hw := weightVal_bounds (ν := 1) (θ₀ := 1 / 32)
          (e₁ := clamp 0 (1 / 32) (Xem s)) (e₂ := clamp 0 (1 / 32) (Xem t))
          zero_lt_one (by norm_num) (by linarith [Real.two_le_pi])
          (abs_le.mpr (clamp_mem_Icc (by norm_num : -(1 / 32 / 2 : ℝ) ≤ 1 / 32 / 2) (Xφm s)))
          (abs_le.mpr (clamp_mem_Icc (by norm_num : -(1 / 32 / 2 : ℝ) ≤ 1 / 32 / 2) (Xφm t)))
        exact mul_nonneg hw.1.le (clamp_mem_Icc zero_le_one (Xfm t)).1
      have hIntI : Integrable (fun t => weightVal 1 (clamp 0 (1 / 32) (Xem s)) (clamp 0 (1 / 32) (Xem t))
          (clamp (-(1 / 32 / 2)) (1 / 32 / 2) (Xφm s)) (clamp (-(1 / 32 / 2)) (1 / 32 / 2) (Xφm t)) *
          clamp 0 1 (Xfm t)) μ := by
        refine Integrable.of_bound ?_ (33 / 32) (Eventually.of_forall fun t => ?_)
        · unfold weightVal
          have he2 := (continuous_clamp 0 (1 / 32)).comp_stronglyMeasurable
            (Lp.aestronglyMeasurable X.e).stronglyMeasurable_mk
          have hφ2 := (continuous_clamp (-(1 / 32 / 2)) (1 / 32 / 2)).comp_stronglyMeasurable
            (Lp.aestronglyMeasurable X.φ).stronglyMeasurable_mk
          have hf2 := (continuous_clamp 0 1).comp_stronglyMeasurable
            (Lp.aestronglyMeasurable X.f).stronglyMeasurable_mk
          have hexp_s : StronglyMeasurable (fun t =>
              Real.exp (-|clamp 0 (1 / 32) (Xem s) - clamp 0 (1 / 32) (Xem t)| / 1)) :=
            (Real.continuous_exp.comp (continuous_neg.div_const 1)).comp_stronglyMeasurable
              (continuous_abs.comp_stronglyMeasurable (stronglyMeasurable_const.sub he2))
          have hsec_s : StronglyMeasurable (fun t =>
              (Real.cos (clamp (-(1 / 32 / 2)) (1 / 32 / 2) (Xφm s) -
                clamp (-(1 / 32 / 2)) (1 / 32 / 2) (Xφm t)))⁻¹) :=
            ((Real.continuous_cos.comp_stronglyMeasurable (stronglyMeasurable_const.sub hφ2)).measurable.inv).stronglyMeasurable
          exact ((hexp_s.mul hsec_s).mul hf2).aestronglyMeasurable
        · rw [Real.norm_eq_abs, abs_mul]
          have hw := weightVal_bounds (ν := 1) (θ₀ := 1 / 32)
            (e₁ := clamp 0 (1 / 32) (Xem s)) (e₂ := clamp 0 (1 / 32) (Xem t))
            zero_lt_one (by norm_num) (by linarith [Real.two_le_pi])
            (abs_le.mpr (clamp_mem_Icc (by norm_num : -(1 / 32 / 2 : ℝ) ≤ 1 / 32 / 2) (Xφm s)))
            (abs_le.mpr (clamp_mem_Icc (by norm_num : -(1 / 32 / 2 : ℝ) ≤ 1 / 32 / 2) (Xφm t)))
          have hf := clamp_mem_Icc zero_le_one (Xfm t)
          rw [abs_of_pos hw.1, abs_of_nonneg hf.1]
          exact (mul_le_mul (hw.2.trans hsec) hf.2 hf.1 (by norm_num)).trans_eq (mul_one _)
      have hI_le : Ival ≤ 33 / 32 := by
        calc
          Ival ≤ ∫ _t, (33 / 32 : ℝ) ∂μ := integral_mono hIntI (integrable_const _) fun t => by
            have hw := weightVal_bounds (ν := 1) (θ₀ := 1 / 32)
              (e₁ := clamp 0 (1 / 32) (Xem s)) (e₂ := clamp 0 (1 / 32) (Xem t))
              zero_lt_one (by norm_num) (by linarith [Real.two_le_pi])
              (abs_le.mpr (clamp_mem_Icc (by norm_num : -(1 / 32 / 2 : ℝ) ≤ 1 / 32 / 2) (Xφm s)))
              (abs_le.mpr (clamp_mem_Icc (by norm_num : -(1 / 32 / 2 : ℝ) ≤ 1 / 32 / 2) (Xφm t)))
            have hf := clamp_mem_Icc zero_le_one (Xfm t)
            exact (mul_le_mul (hw.2.trans hsec) hf.2 hf.1 (by norm_num)).trans_eq (mul_one _)
          _ = 33 / 32 := by simp [integral_const]
      have hclamp_eq : clamp 0 1 ((1 / 4 : ℝ) * Ival + s / 4 + u) = (1 / 4 : ℝ) * Ival + s / 4 + u :=
        clamp_eq_self (by linarith [hs.1]) (by linarith [hs.2])
      change |clamp 0 1 ((1 / 4 : ℝ) * Ival + s / 4 + u) - ((1 / 4 : ℝ) * ∫ t, X.f t ∂μ + (s / 4 + u))| ≤ 1 / 128
      rw [hclamp_eq]
      have hsub_eq : ((1 / 4 : ℝ) * Ival + s / 4 + u) - ((1 / 4 : ℝ) * ∫ t, X.f t ∂μ + (s / 4 + u)) =
          (1 / 4 : ℝ) * (Ival - ∫ t, clamp 0 1 (Xfm t) ∂μ) := by
        rw [integral_congr_ae hXf_ae]; ring
      rw [hsub_eq, abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 4)]
      have hI_diff : |Ival - ∫ t, clamp 0 1 (Xfm t) ∂μ| ≤ 1 / 32 := by
        have hI2 : Integrable (fun t => clamp 0 1 (Xfm t)) μ :=
          (l2_integrable X.f).congr hXf_ae.symm
        rw [← integral_sub hIntI hI2]
        calc
          |∫ t, (weightVal 1 (clamp 0 (1 / 32) (Xem s)) (clamp 0 (1 / 32) (Xem t))
              (clamp (-(1 / 32 / 2)) (1 / 32 / 2) (Xφm s)) (clamp (-(1 / 32 / 2)) (1 / 32 / 2) (Xφm t)) *
              clamp 0 1 (Xfm t) - clamp 0 1 (Xfm t)) ∂μ|
              ≤ ∫ t, |weightVal 1 (clamp 0 (1 / 32) (Xem s)) (clamp 0 (1 / 32) (Xem t))
                (clamp (-(1 / 32 / 2)) (1 / 32 / 2) (Xφm s)) (clamp (-(1 / 32 / 2)) (1 / 32 / 2) (Xφm t)) *
                clamp 0 1 (Xfm t) - clamp 0 1 (Xfm t)| ∂μ := by
            simpa only [Real.norm_eq_abs] using
              norm_integral_le_integral_norm (μ := μ) (fun t =>
                weightVal 1 (clamp 0 (1 / 32) (Xem s)) (clamp 0 (1 / 32) (Xem t))
                  (clamp (-(1 / 32 / 2)) (1 / 32 / 2) (Xφm s)) (clamp (-(1 / 32 / 2)) (1 / 32 / 2) (Xφm t)) *
                  clamp 0 1 (Xfm t) - clamp 0 1 (Xfm t))
          _ ≤ ∫ _t, (1 / 32 : ℝ) ∂μ := by
            refine integral_mono (hIntI.sub hI2).abs (integrable_const _) fun t => ?_
            rw [show weightVal 1 _ _ _ _ * clamp 0 1 (Xfm t) - clamp 0 1 (Xfm t) =
              (weightVal 1 _ _ _ _ - 1) * clamp 0 1 (Xfm t) by ring, abs_mul]
            have hf := clamp_mem_Icc zero_le_one (Xfm t)
            rw [abs_of_nonneg hf.1]
            have hφs_b : |clamp (-(1 / 32 / 2)) (1 / 32 / 2) (Xφm s)| ≤ 1 / 64 := by
              obtain ⟨ha, hb⟩ := clamp_mem_Icc (by norm_num : -(1 / 32 / 2 : ℝ) ≤ 1 / 32 / 2) (Xφm s)
              exact abs_le.mpr ⟨by linarith, by linarith⟩
            have hφt_b : |clamp (-(1 / 32 / 2)) (1 / 32 / 2) (Xφm t)| ≤ 1 / 64 := by
              obtain ⟨ha, hb⟩ := clamp_mem_Icc (by norm_num : -(1 / 32 / 2 : ℝ) ≤ 1 / 32 / 2) (Xφm t)
              exact abs_le.mpr ⟨by linarith, by linarith⟩
            have hw1 := rational_weight_prox _ _ _ _
              (clamp_mem_Icc (by norm_num : (0 : ℝ) ≤ 1 / 32) (Xem s)).1
              (clamp_mem_Icc (by norm_num : (0 : ℝ) ≤ 1 / 32) (Xem s)).2
              (clamp_mem_Icc (by norm_num : (0 : ℝ) ≤ 1 / 32) (Xem t)).1
              (clamp_mem_Icc (by norm_num : (0 : ℝ) ≤ 1 / 32) (Xem t)).2
              hφs_b hφt_b
            exact (mul_le_mul hw1 hf.2 hf.1 (by norm_num)).trans_eq (mul_one _)
          _ = 1 / 32 := by simp [integral_const]
      linarith
    -- Bound L² norm of difference from a.e. bound 1/128
    let d := X.f - (QICNLean.L2PositiveWitness.meanOperator X.f + QICNLean.L2PositiveWitness.forcing u)
    have heq : d = (Lp.memLp d).toLp d := (Lp.toLp_coeFn d (Lp.memLp d)).symm
    rw [show X.f - (QICNLean.L2PositiveWitness.meanOperator X.f + QICNLean.L2PositiveWitness.forcing u) = d from rfl, heq]
    exact norm_toLp_le_of_bound (Lp.memLp d) (by norm_num) hdiff_ae
  -- Contraction of meanOperator (norm = 1/4) gives ‖X.f - fMean‖ ≤ (1/128) / (3/4) = 1/96
  have hf_close : ‖X.f - fMean‖ ≤ 1 / 96 := by
    have hfm_eq : QICNLean.L2PositiveWitness.meanOperator fMean + QICNLean.L2PositiveWitness.forcing u = fMean :=
      QICNLean.L2PositiveWitness.affine_equilibrium_equation u
    have htri : ‖X.f - fMean‖ ≤
        ‖X.f - (QICNLean.L2PositiveWitness.meanOperator X.f + QICNLean.L2PositiveWitness.forcing u)‖ +
        ‖(QICNLean.L2PositiveWitness.meanOperator X.f + QICNLean.L2PositiveWitness.forcing u) - fMean‖ :=
      norm_sub_le_norm_sub_add_norm_sub _ _ _
    have hmo_sub :
        ‖(QICNLean.L2PositiveWitness.meanOperator X.f + QICNLean.L2PositiveWitness.forcing u) - fMean‖ ≤
          (1 / 4 : ℝ) * ‖X.f - fMean‖ := by
      conv_lhs => rw [← hfm_eq]
      rw [add_sub_add_right_eq_sub, ← map_sub]
      have hle := QICNLean.L2PositiveWitness.meanOperator.le_opNorm (X.f - fMean)
      rw [QICNLean.L2PositiveWitness.mean_operator_norm] at hle
      exact hle
    linarith
  -- Distance of fMean to any constant ≥ gap = 1 / (4 √12) ≥ 1/16 ⇒ dist(X.f, const) ≥ 5/96
  have hf_dist : ∀ c : ℝ, (5 / 96 : ℝ) ≤ ‖X.f - QICNLean.L2PositiveWitness.affine 0 c‖ := by
    intro c
    have hgap_ge : (1 / 16 : ℝ) ≤ QICNLean.L2PositiveWitness.gap := by
      have hsq := QICNLean.L2PositiveWitness.gap_sq
      have hpos := QICNLean.L2PositiveWitness.gap_pos
      nlinarith [show (1 / 16 : ℝ) ^ 2 ≤ 1 / 192 by norm_num]
    have hfm_dist : QICNLean.L2PositiveWitness.gap ≤ ‖fMean - QICNLean.L2PositiveWitness.affine 0 c‖ :=
      QICNLean.L2PositiveWitness.positive_separation _ c
    have htri : ‖fMean - QICNLean.L2PositiveWitness.affine 0 c‖ ≤
        ‖X.f - fMean‖ + ‖X.f - QICNLean.L2PositiveWitness.affine 0 c‖ := by
      rw [norm_sub_rev X.f fMean]
      exact norm_sub_le_norm_sub_add_norm_sub _ _ _
    linarith
  -- Nonconstant e* and φ*: clamps are inactive so e* = affine (1/96) const and φ* = affine (1/192) const!
  have he_nc : ∀ c : ℝ, X.e ≠ QICNLean.L2PositiveWitness.affine 0 c := by
    intro c hce
    have hXec : (X.e : ℝ → ℝ) =ᵐ[μ] fun _ => c := by
      rw [hce]; filter_upwards [QICNLean.L2PositiveWitness.affine_ae 0 c] with s hs; simpa using hs
    have hae : ∀ᵐ s ∂μ, c = (1 / 4 : ℝ) * c + (1 / 256 : ℝ) * ∫ t, clamp 0 1 (Xfm t) ∂μ + s / 128 := by
      filter_upwards [(by rw [← hXeeq]; exact (contStepE_memLp P X).coeFn_toLp : X.e =ᵐ[μ] contStepE_raw P X),
        hXec, hXe_ae, ae_restrict_mem measurableSet_Icc] with s hraw hconst hcl hs
      have hcl_c : clamp 0 (1 / 32) (Xem s) = c := by rw [hcl, hconst]
      have hc_box : 0 ≤ c ∧ c ≤ 1 / 32 := by
        rw [← hcl_c]; exact clamp_mem_Icc (by norm_num : (0 : ℝ) ≤ 1 / 32) _
      have hIf : 0 ≤ ∫ t, clamp 0 1 (Xfm t) ∂μ ∧ ∫ t, clamp 0 1 (Xfm t) ∂μ ≤ 1 := by
        constructor
        · exact integral_nonneg fun t => (clamp_mem_Icc zero_le_one _).1
        · calc
            ∫ t, clamp 0 1 (Xfm t) ∂μ ≤ ∫ _t, (1 : ℝ) ∂μ :=
              integral_mono ((l2_integrable X.f).congr hXf_ae.symm) (integrable_const _) fun t =>
                (clamp_mem_Icc zero_le_one _).2
            _ = 1 := by simp [integral_const]
      rw [hconst] at hraw
      dsimp only [contStepE_raw, P, rationalSectorParams] at hraw
      have hke_int : ∫ t, (1 : ℝ) * clamp 0 1 (Xfm t) ∂μ = ∫ t, clamp 0 1 (Xfm t) ∂μ := by simp
      change c = clamp 0 (1 / 32)
        ((1 / 4 : ℝ) * clamp 0 (1 / 32) (Xem s) + (1 / 256 : ℝ) * ∫ t, (1 : ℝ) * clamp 0 1 (Xfm t) ∂μ + s / 128) at hraw
      rw [hcl_c, hke_int, clamp_eq_self (by linarith [hc_box.1, hIf.1, hs.1]) (by linarith [hc_box.2, hIf.2, hs.2])] at hraw
      exact hraw
    have hzero : (fun s : ℝ => s / 128) =ᵐ[μ] fun _ => c - ((1 / 4 : ℝ) * c + (1 / 256 : ℝ) * ∫ t, clamp 0 1 (Xfm t) ∂μ) := by
      filter_upwards [hae] with s hs; linarith
    set K := c - ((1 / 4 : ℝ) * c + (1 / 256 : ℝ) * ∫ t, clamp 0 1 (Xfm t) ∂μ)
    have heq_lp : QICNLean.L2PositiveWitness.affine (1 / 128) 0 = QICNLean.L2PositiveWitness.affine 0 K := by
      apply Lp.ext
      filter_upwards [QICNLean.L2PositiveWitness.affine_ae (1 / 128) 0,
        QICNLean.L2PositiveWitness.affine_ae 0 K, hzero] with s h1 h2 hz
      rw [h1, h2]; linarith
    have hnorm : ‖QICNLean.L2PositiveWitness.affine (1 / 128) 0 - QICNLean.L2PositiveWitness.affine 0 K‖ ^ 2 = 0 := by
      rw [heq_lp, sub_self, norm_zero, zero_pow (by norm_num)]
    rw [← real_inner_self_eq_norm_sq] at hnorm
    simp only [inner_sub_left, inner_sub_right, QICNLean.L2PositiveWitness.inner_affine] at hnorm
    nlinarith [sq_nonneg (K - 1 / 256)]
  have hφ_nc : ∀ c : ℝ, X.φ ≠ QICNLean.L2PositiveWitness.affine 0 c := by
    intro c hcφ
    have hXφc : (X.φ : ℝ → ℝ) =ᵐ[μ] fun _ => c := by
      rw [hcφ]; filter_upwards [QICNLean.L2PositiveWitness.affine_ae 0 c] with s hs; simpa using hs
    have hae : ∀ᵐ s ∂μ, c = (1 / 4 : ℝ) * c + (1 / 256 : ℝ) * ∫ t, (clamp 0 1 (Xfm t) + clamp 0 (1 / 32) (Xem t)) ∂μ + s / 256 := by
      filter_upwards [(by rw [← hXφeq]; exact (contStepPhi_memLp P X).coeFn_toLp : X.φ =ᵐ[μ] contStepPhi_raw P X),
        hXφc, hXφ_ae, ae_restrict_mem measurableSet_Icc] with s hraw hconst hcl hs
      have hcl_c : clamp (-(1 / 32 / 2)) (1 / 32 / 2) (Xφm s) = c := by rw [hcl, hconst]
      have hc_box : -(1 / 64 : ℝ) ≤ c ∧ c ≤ 1 / 64 := by
        have := clamp_mem_Icc (by norm_num : -(1 / 32 / 2 : ℝ) ≤ 1 / 32 / 2) (Xφm s)
        rw [hcl_c] at this; exact ⟨by linarith [this.1], by linarith [this.2]⟩
      have hIfe : 0 ≤ ∫ t, (clamp 0 1 (Xfm t) + clamp 0 (1 / 32) (Xem t)) ∂μ ∧
          ∫ t, (clamp 0 1 (Xfm t) + clamp 0 (1 / 32) (Xem t)) ∂μ ≤ 33 / 32 := by
        constructor
        · exact integral_nonneg fun t =>
            add_nonneg (clamp_mem_Icc zero_le_one _).1 (clamp_mem_Icc (by norm_num : (0 : ℝ) ≤ 1 / 32) _).1
        · calc
            ∫ t, (clamp 0 1 (Xfm t) + clamp 0 (1 / 32) (Xem t)) ∂μ ≤ ∫ _t, (33 / 32 : ℝ) ∂μ :=
              integral_mono (((l2_integrable X.f).congr hXf_ae.symm).add ((l2_integrable X.e).congr hXe_ae.symm))
                (integrable_const _) fun t => by
                  linarith [(clamp_mem_Icc zero_le_one (Xfm t)).2,
                    (clamp_mem_Icc (by norm_num : (0 : ℝ) ≤ 1 / 32) (Xem t)).2]
            _ = 33 / 32 := by simp [integral_const]
      rw [hconst] at hraw
      dsimp only [contStepPhi_raw, P, rationalSectorParams] at hraw
      have hkφ_int : ∫ t, (1 : ℝ) * (clamp 0 1 (Xfm t) + (1 : ℝ) * clamp 0 (1 / 32) (Xem t)) ∂μ =
          ∫ t, (clamp 0 1 (Xfm t) + clamp 0 (1 / 32) (Xem t)) ∂μ := by simp
      change c = clamp (-(1 / 32 / 2)) (1 / 32 / 2)
        ((1 / 4 : ℝ) * clamp (-(1 / 32 / 2)) (1 / 32 / 2) (Xφm s) +
          (1 / 256 : ℝ) * ∫ t, (1 : ℝ) * (clamp 0 1 (Xfm t) + (1 : ℝ) * clamp 0 (1 / 32) (Xem t)) ∂μ + s / 256) at hraw
      rw [hcl_c, hkφ_int,
        clamp_eq_self (by linarith [hc_box.1, hIfe.1, hs.1]) (by linarith [hc_box.2, hIfe.2, hs.2])] at hraw
      exact hraw
    set K := c - ((1 / 4 : ℝ) * c + (1 / 256 : ℝ) * ∫ t, (clamp 0 1 (Xfm t) + clamp 0 (1 / 32) (Xem t)) ∂μ)
    have heq_lp : QICNLean.L2PositiveWitness.affine (1 / 256) 0 = QICNLean.L2PositiveWitness.affine 0 K := by
      apply Lp.ext
      filter_upwards [QICNLean.L2PositiveWitness.affine_ae (1 / 256) 0,
        QICNLean.L2PositiveWitness.affine_ae 0 K, hae] with s h1 h2 hs
      rw [h1, h2]; dsimp only [K]; linarith
    have hnorm : ‖QICNLean.L2PositiveWitness.affine (1 / 256) 0 - QICNLean.L2PositiveWitness.affine 0 K‖ ^ 2 = 0 := by
      rw [heq_lp, sub_self, norm_zero, zero_pow (by norm_num)]
    rw [← real_inner_self_eq_norm_sq] at hnorm
    simp only [inner_sub_left, inner_sub_right, QICNLean.L2PositiveWitness.inner_affine] at hnorm
    nlinarith [sq_nonneg (K - 1 / 512)]
  exact ⟨hf_dist, he_nc, hφ_nc⟩

private theorem rational_sector_disc_noncollapse :
    let P := rationalSectorParams
    ∀ (N : ℕ) (hN2 : 2 ≤ N) (u : ℝ), 0 ≤ u → u ≤ 1 / 4 →
      ∀ (X : DiscBoxState P N), discStep P (by omega) u X = X →
      (∀ c : ℝ, (5 / 96 : ℝ) ≤ discNorm (fun i => X.f i - c)) ∧
      (∀ c : ℝ, X.e ≠ fun _ => c) ∧
      (∀ c : ℝ, X.φ ≠ fun _ => c) := by
  intro P N hN2 u hu0 hu1 X hfix
  obtain ⟨hsec, _⟩ := rational_trig_bounds
  have hN : 0 < N := by omega
  have hNpos : (0 : ℝ) < N := Nat.cast_pos.mpr hN
  have hXfeq : ∀ i : Fin N, (discStep P hN u X).f i = X.f i := fun i => congrFun (congrArg DiscBoxState.f hfix) i
  have hXeeq : ∀ i : Fin N, (discStep P hN u X).e i = X.e i := fun i => congrFun (congrArg DiscBoxState.e hfix) i
  have hXφeq : ∀ i : Fin N, (discStep P hN u X).φ i = X.φ i := fun i => congrFun (congrArg DiscBoxState.φ hfix) i
  let fMean : Fin N → ℝ := fun i => cellMid N i / 4 + (1 / 24 + 4 * u / 3)
  have hmid_avg : (N : ℝ)⁻¹ * ∑ i : Fin N, cellMid N i = 1 / 2 := by
    have hlin : ∑ i ∈ Finset.range N, (2 * (i : ℝ) + 1 - (N : ℝ)) = 0 := by
      clear hN2 hN hNpos hfix hXfeq hXeeq hXφeq X
      induction N with
      | zero => simp
      | succ k ihk =>
        rw [Finset.sum_range_succ]
        have hshift : ∑ i ∈ Finset.range k, (2 * (i : ℝ) + 1 - ((k + 1 : ℕ) : ℝ)) =
            (∑ i ∈ Finset.range k, (2 * (i : ℝ) + 1 - (k : ℝ))) - (k : ℝ) := by
          have : ∑ i ∈ Finset.range k, (2 * (i : ℝ) + 1 - ((k + 1 : ℕ) : ℝ)) =
              ∑ i ∈ Finset.range k, ((2 * (i : ℝ) + 1 - (k : ℝ)) - 1) := by
            refine Finset.sum_congr rfl fun i _ => by push_cast; ring
          rw [this, Finset.sum_sub_distrib]; simp
        rw [hshift, ihk]; push_cast; ring
    have heq : ∑ i : Fin N, (cellMid N i - 1 / 2) = 0 := by
      rw [show (∑ i : Fin N, (cellMid N i - 1 / 2)) =
        ∑ i ∈ Finset.range N, (((i : ℝ) + 1 / 2) / (N : ℝ) - 1 / 2) from
          Fin.sum_univ_eq_sum_range (fun i => (((i : ℝ) + 1 / 2) / (N : ℝ) - 1 / 2)) N]
      have hrew : ∑ i ∈ Finset.range N, (((i : ℝ) + 1 / 2) / (N : ℝ) - 1 / 2) =
          (1 / (2 * (N : ℝ))) * ∑ i ∈ Finset.range N, (2 * (i : ℝ) + 1 - (N : ℝ)) := by
        rw [Finset.mul_sum]
        refine Finset.sum_congr rfl fun i _ => by field_simp [hNpos.ne']
      rw [hrew, hlin, mul_zero]
    have hsub : ∑ i : Fin N, cellMid N i - (N : ℝ) * (1 / 2) = 0 := by
      simpa [Finset.sum_sub_distrib] using heq
    have hsum : ∑ i : Fin N, cellMid N i = (N : ℝ) * (1 / 2) := by linarith
    rw [hsum]; field_simp [hNpos.ne']
  have hfMean_eq : ∀ i : Fin N,
      (1 / 4 : ℝ) * ((N : ℝ)⁻¹ * ∑ j : Fin N, fMean j) + cellMid N i / 4 + u = fMean i := by
    intro i
    have havg : (N : ℝ)⁻¹ * ∑ j : Fin N, fMean j = 1 / 8 + (1 / 24 + 4 * u / 3) := by
      dsimp [fMean]
      have h1 : (N : ℝ)⁻¹ * ∑ j : Fin N, cellMid N j / 4 = 1 / 8 := by
        rw [← Finset.sum_div, ← mul_div_assoc, hmid_avg]; norm_num
      rw [Finset.sum_add_distrib, mul_add, h1, Finset.sum_const, Finset.card_univ, Fintype.card_fin,
        nsmul_eq_mul]
      field_simp [hNpos.ne']
    rw [havg]; dsimp [fMean]; ring
  have hres_pt : ∀ i : Fin N,
      |X.f i - ((1 / 4 : ℝ) * ((N : ℝ)⁻¹ * ∑ j : Fin N, X.f j) + cellMid N i / 4 + u)| ≤ 1 / 128 := by
    intro i
    rw [← hXfeq i]
    dsimp [discStep, P, rationalSectorParams]
    set Sval := (N : ℝ)⁻¹ * ∑ j : Fin N, weightVal 1 (X.e i) (X.e j) (X.φ i) (X.φ j) * X.f j
    have hS0 : 0 ≤ Sval := mul_nonneg (inv_nonneg.mpr hNpos.le) (Finset.sum_nonneg fun j _ => by
      have hw := weightVal_bounds (ν := 1) (θ₀ := 1 / 32) (e₁ := X.e i) (e₂ := X.e j)
        zero_lt_one (by norm_num) (by linarith [Real.two_le_pi])
        (abs_le.mpr (X.hφ i)) (abs_le.mpr (X.hφ j))
      exact mul_nonneg hw.1.le (X.hf j).1)
    have hS1 : Sval ≤ 33 / 32 := by
      have hsum : ∑ j : Fin N, weightVal 1 (X.e i) (X.e j) (X.φ i) (X.φ j) * X.f j ≤
          ∑ _j : Fin N, (33 / 32 : ℝ) := Finset.sum_le_sum fun j _ => by
        have hw := weightVal_bounds (ν := 1) (θ₀ := 1 / 32) (e₁ := X.e i) (e₂ := X.e j)
          zero_lt_one (by norm_num) (by linarith [Real.two_le_pi])
          (abs_le.mpr (X.hφ i)) (abs_le.mpr (X.hφ j))
        exact (mul_le_mul (hw.2.trans hsec) (X.hf j).2 (X.hf j).1 (by norm_num)).trans_eq (mul_one _)
      have hmul := mul_le_mul_of_nonneg_left hsum (inv_nonneg.mpr hNpos.le)
      simp only [Finset.sum_const, Finset.card_univ, Fintype.card_fin, nsmul_eq_mul] at hmul
      have hc : (N : ℝ)⁻¹ * ((N : ℝ) * (33 / 32)) = 33 / 32 := by field_simp [hNpos.ne']
      linarith
    have hmid := cellMid_mem_Icc hN i
    have hcl : clamp 0 1 ((1 / 4 : ℝ) * Sval + cellMid N i / 4 + u) =
        (1 / 4 : ℝ) * Sval + cellMid N i / 4 + u :=
      clamp_eq_self (by linarith [hmid.1]) (by linarith [hmid.2])
    rw [hcl]
    have hsub : ((1 / 4 : ℝ) * Sval + cellMid N i / 4 + u) -
        ((1 / 4 : ℝ) * ((N : ℝ)⁻¹ * ∑ j : Fin N, X.f j) + cellMid N i / 4 + u) =
        (1 / 4 : ℝ) * ((N : ℝ)⁻¹ * ∑ j : Fin N, (weightVal 1 (X.e i) (X.e j) (X.φ i) (X.φ j) - 1) * X.f j) := by
      rw [add_sub_add_right_eq_sub, add_sub_add_right_eq_sub]
      dsimp [Sval]; rw [← mul_sub, ← mul_sub, ← Finset.sum_sub_distrib]
      congr 2; refine Finset.sum_congr rfl fun j _ => by ring
    rw [hsub, abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 4), abs_mul,
      abs_of_pos (inv_pos.mpr hNpos)]
    have hsum_le : |∑ j : Fin N, (weightVal 1 (X.e i) (X.e j) (X.φ i) (X.φ j) - 1) * X.f j| ≤
        (N : ℝ) * (1 / 32) := by
      refine (Finset.abs_sum_le_sum_abs _ _).trans ?_
      have hle := Finset.sum_le_sum fun j (_ : j ∈ Finset.univ) => show
          |(weightVal 1 (X.e i) (X.e j) (X.φ i) (X.φ j) - 1) * X.f j| ≤ 1 / 32 by
        rw [abs_mul, abs_of_nonneg (X.hf j).1]
        have hφi : |X.φ i| ≤ 1 / 64 := by
          have := X.hφ i; change -(1 / 32 / 2) ≤ X.φ i ∧ X.φ i ≤ 1 / 32 / 2 at this
          exact abs_le.mpr ⟨by linarith [this.1], by linarith [this.2]⟩
        have hφj : |X.φ j| ≤ 1 / 64 := by
          have := X.hφ j; change -(1 / 32 / 2) ≤ X.φ j ∧ X.φ j ≤ 1 / 32 / 2 at this
          exact abs_le.mpr ⟨by linarith [this.1], by linarith [this.2]⟩
        have hw1 := rational_weight_prox (X.e i) (X.e j) (X.φ i) (X.φ j)
          (X.he i).1 (X.he i).2 (X.he j).1 (X.he j).2 hφi hφj
        exact (mul_le_mul hw1 (X.hf j).2 (X.hf j).1 (by norm_num)).trans_eq (mul_one _)
      simpa using hle
    have hmul := mul_le_mul_of_nonneg_left hsum_le (inv_nonneg.mpr hNpos.le)
    have hc : (N : ℝ)⁻¹ * ((N : ℝ) * (1 / 32)) = 1 / 32 := by field_simp [hNpos.ne']
    linarith
  have hdisc_close : discNorm (fun i => X.f i - fMean i) ≤ 1 / 96 := by
    have hpt : ∀ i : Fin N, |X.f i - fMean i| ≤ 1 / 128 + (1 / 4 : ℝ) * discNorm (fun j => X.f j - fMean j) := by
      intro i
      have hsp : X.f i - fMean i =
          (X.f i - ((1 / 4 : ℝ) * ((N : ℝ)⁻¹ * ∑ j : Fin N, X.f j) + cellMid N i / 4 + u)) +
          (1 / 4 : ℝ) * ((N : ℝ)⁻¹ * ∑ j : Fin N, (X.f j - fMean j)) := by
        have := hfMean_eq i
        rw [Finset.sum_sub_distrib, mul_sub]; linarith
      rw [hsp]
      have htr := abs_add_le
        (X.f i - ((1 / 4 : ℝ) * ((N : ℝ)⁻¹ * ∑ j : Fin N, X.f j) + cellMid N i / 4 + u))
        ((1 / 4 : ℝ) * ((N : ℝ)⁻¹ * ∑ j : Fin N, (X.f j - fMean j)))
      rw [abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 4), abs_mul,
        abs_of_pos (inv_pos.mpr hNpos)] at htr
      have havg : (N : ℝ)⁻¹ * |∑ j : Fin N, (X.f j - fMean j)| ≤ discNorm (fun j => X.f j - fMean j) :=
        (mul_le_mul_of_nonneg_left (Finset.abs_sum_le_sum_abs _ _) (inv_nonneg.mpr hNpos.le)).trans
          (disc_l1_le_l2 hN _)
      linarith [hres_pt i]
    have hdn := discNorm_sub_le_of_pointwise hN (fun i => X.f i - fMean i)
      (by linarith [discNorm_nonneg (fun j => X.f j - fMean j)]) hpt
    linarith
  have hf_dist : ∀ c : ℝ, (5 / 96 : ℝ) ≤ discNorm (fun i => X.f i - c) := by
    intro c
    have hfm_dist : (1 / 16 : ℝ) ≤ discNorm (fun i => fMean i - c) := by
      suffices hsq : (1 / 16 : ℝ) ^ 2 ≤ (discNorm (fun i => fMean i - c)) ^ 2 by
        nlinarith [discNorm_nonneg (fun i => fMean i - c)]
      rw [discNorm_sq]
      let α := 1 / 8 + (1 / 24 + 4 * u / 3) - c
      have hexp : ∑ i : Fin N, (fMean i - c) ^ 2 =
          (1 / 16 : ℝ) * (∑ i : Fin N, (cellMid N i - 1 / 2) ^ 2) +
          (α / 2) * (∑ i : Fin N, (cellMid N i - 1 / 2)) + (N : ℝ) * α ^ 2 := by
        have hterm : ∀ i : Fin N, (fMean i - c) ^ 2 =
            (1 / 16 : ℝ) * (cellMid N i - 1 / 2) ^ 2 + (α / 2) * (cellMid N i - 1 / 2) + α ^ 2 := by
          intro i; dsimp [fMean, α]; ring
        simp_rw [hterm, Finset.sum_add_distrib, ← Finset.mul_sum, Finset.sum_const,
          Finset.card_univ, Fintype.card_fin, nsmul_eq_mul]
      have hzero_lin : ∑ i : Fin N, (cellMid N i - 1 / 2) = 0 := by
        rw [Finset.sum_sub_distrib, Finset.sum_const, Finset.card_univ, Fintype.card_fin, nsmul_eq_mul]
        have h1 : ∑ i : Fin N, cellMid N i = (N : ℝ) * (1 / 2) := by
          have := congrArg ((N : ℝ) * ·) hmid_avg
          rwa [← mul_assoc, mul_inv_cancel₀ hNpos.ne', one_mul] at this
        linarith
      rw [hexp, hzero_lin, mul_zero, add_zero, mul_add, ← mul_assoc,
        mul_comm (N : ℝ)⁻¹ (1 / 16 : ℝ), mul_assoc, discrete_midpoint_variance N (by omega)]
      have hN2r : (2 : ℝ) ≤ (N : ℝ) := by exact_mod_cast hN2
      have hNsq : (4 : ℝ) ≤ (N : ℝ) ^ 2 := by nlinarith
      have hinv_le : ((N : ℝ) ^ 2)⁻¹ ≤ 1 / 4 := by
        have := inv_anti₀ (by norm_num : (0 : ℝ) < 4) hNsq; linarith
      have hterm2 : 0 ≤ (N : ℝ)⁻¹ * ((N : ℝ) * α ^ 2) := by positivity
      nlinarith
    have htri : discNorm (fun i => fMean i - c) ≤
        discNorm (fun i => X.f i - fMean i) + discNorm (fun i => X.f i - c) := by
      have h1 : discNorm (fun i => fMean i - c) = ‖liftN hN fMean - liftN hN (fun _ => c)‖ := by
        have heq : liftN hN fMean - liftN hN (fun _ => c) = liftN hN (fun i => fMean i - c) := by
          apply Lp.ext
          filter_upwards [Lp.coeFn_sub (liftN hN fMean) (liftN hN (fun _ => c)),
            liftN_ae hN fMean, liftN_ae hN (fun _ => c),
            liftN_ae hN (fun i => fMean i - c)] with s h1 h2 h3 h4
          rw [h1, Pi.sub_apply, h2, h3, h4]; rfl
        rw [heq, norm_liftN]
      have h2 : discNorm (fun i => X.f i - fMean i) = ‖liftN hN X.f - liftN hN fMean‖ := by
        have heq : liftN hN X.f - liftN hN fMean = liftN hN (fun i => X.f i - fMean i) := by
          apply Lp.ext
          filter_upwards [Lp.coeFn_sub (liftN hN X.f) (liftN hN fMean),
            liftN_ae hN X.f, liftN_ae hN fMean,
            liftN_ae hN (fun i => X.f i - fMean i)] with s h1 h2 h3 h4
          rw [h1, Pi.sub_apply, h2, h3, h4]; rfl
        rw [heq, norm_liftN]
      have h3 : discNorm (fun i => X.f i - c) = ‖liftN hN X.f - liftN hN (fun _ => c)‖ := by
        have heq : liftN hN X.f - liftN hN (fun _ => c) = liftN hN (fun i => X.f i - c) := by
          apply Lp.ext
          filter_upwards [Lp.coeFn_sub (liftN hN X.f) (liftN hN (fun _ => c)),
            liftN_ae hN X.f, liftN_ae hN (fun _ => c),
            liftN_ae hN (fun i => X.f i - c)] with s h1 h2 h3 h4
          rw [h1, Pi.sub_apply, h2, h3, h4]; rfl
        rw [heq, norm_liftN]
      rw [h1, h2, h3, norm_sub_rev (liftN hN X.f) (liftN hN fMean)]
      exact norm_sub_le_norm_sub_add_norm_sub _ _ _
    linarith
  have he_nc : ∀ c : ℝ, X.e ≠ fun _ => c := by
    intro c hce
    let i0 : Fin N := ⟨0, by omega⟩
    let i1 : Fin N := ⟨1, by omega⟩
    have h0 := hXeeq i0
    have h1 := hXeeq i1
    have hc_box : 0 ≤ c ∧ c ≤ 1 / 32 := by
      have := X.he i0; change 0 ≤ X.e i0 ∧ X.e i0 ≤ 1 / 32 at this; rwa [hce] at this
    have havg : 0 ≤ (N : ℝ)⁻¹ * ∑ j : Fin N, X.f j ∧ (N : ℝ)⁻¹ * ∑ j : Fin N, X.f j ≤ 1 := by
      constructor
      · exact mul_nonneg (inv_nonneg.mpr hNpos.le) (Finset.sum_nonneg fun j _ => (X.hf j).1)
      · have hle : ∑ j : Fin N, X.f j ≤ (N : ℝ) := by
          simpa using Finset.sum_le_sum fun j (_ : j ∈ Finset.univ) => (X.hf j).2
        have := mul_le_mul_of_nonneg_left hle (inv_nonneg.mpr hNpos.le)
        rwa [inv_mul_cancel₀ hNpos.ne'] at this
    have hcl0 : (discStep P hN u X).e i0 =
        (1 / 4 : ℝ) * c + (1 / 256 : ℝ) * ((N : ℝ)⁻¹ * ∑ j : Fin N, X.f j) + cellMid N i0 / 128 := by
      simp only [discStep, P, rationalSectorParams, hce, one_mul]
      exact clamp_eq_self (by linarith [hc_box.1, havg.1, (cellMid_mem_Icc hN i0).1])
        (by linarith [hc_box.2, havg.2, (cellMid_mem_Icc hN i0).2])
    have hcl1 : (discStep P hN u X).e i1 =
        (1 / 4 : ℝ) * c + (1 / 256 : ℝ) * ((N : ℝ)⁻¹ * ∑ j : Fin N, X.f j) + cellMid N i1 / 128 := by
      simp only [discStep, P, rationalSectorParams, hce, one_mul]
      exact clamp_eq_self (by linarith [hc_box.1, havg.1, (cellMid_mem_Icc hN i1).1])
        (by linarith [hc_box.2, havg.2, (cellMid_mem_Icc hN i1).2])
    rw [hcl0, hce] at h0; rw [hcl1, hce] at h1
    have hmid_eq : cellMid N i0 = cellMid N i1 := by linarith
    unfold cellMid at hmid_eq
    simp only [i0, i1, Nat.cast_zero, Nat.cast_one] at hmid_eq
    have := (div_left_inj' hNpos.ne').mp hmid_eq
    linarith
  have hφ_nc : ∀ c : ℝ, X.φ ≠ fun _ => c := by
    intro c hcφ
    let i0 : Fin N := ⟨0, by omega⟩
    let i1 : Fin N := ⟨1, by omega⟩
    have h0 := hXφeq i0
    have h1 := hXφeq i1
    have hc_box : -(1 / 64 : ℝ) ≤ c ∧ c ≤ 1 / 64 := by
      have := X.hφ i0; change -(1 / 32 / 2) ≤ X.φ i0 ∧ X.φ i0 ≤ 1 / 32 / 2 at this
      rw [hcφ] at this; exact ⟨by linarith [this.1], by linarith [this.2]⟩
    have havg : 0 ≤ (N : ℝ)⁻¹ * ∑ j : Fin N, (X.f j + X.e j) ∧
        (N : ℝ)⁻¹ * ∑ j : Fin N, (X.f j + X.e j) ≤ 33 / 32 := by
      constructor
      · exact mul_nonneg (inv_nonneg.mpr hNpos.le) (Finset.sum_nonneg fun j _ => add_nonneg (X.hf j).1 (X.he j).1)
      · have hle : ∑ j : Fin N, (X.f j + X.e j) ≤ (N : ℝ) * (33 / 32) := by
          have := Finset.sum_le_sum fun j (_ : j ∈ Finset.univ) =>
            show X.f j + X.e j ≤ 33 / 32 by
              have hej := (X.he j).2; change X.e j ≤ 1 / 32 at hej
              linarith [(X.hf j).2]
          simpa using this
        have := mul_le_mul_of_nonneg_left hle (inv_nonneg.mpr hNpos.le)
        have hc' : (N : ℝ)⁻¹ * ((N : ℝ) * (33 / 32)) = 33 / 32 := by field_simp [hNpos.ne']
        linarith
    have hcl0 : (discStep P hN u X).φ i0 =
        (1 / 4 : ℝ) * c + (1 / 256 : ℝ) * ((N : ℝ)⁻¹ * ∑ j : Fin N, (X.f j + X.e j)) + cellMid N i0 / 256 := by
      simp only [discStep, P, rationalSectorParams, hcφ, one_mul]
      exact clamp_eq_self (by linarith [hc_box.1, havg.1, (cellMid_mem_Icc hN i0).1])
        (by linarith [hc_box.2, havg.2, (cellMid_mem_Icc hN i0).2])
    have hcl1 : (discStep P hN u X).φ i1 =
        (1 / 4 : ℝ) * c + (1 / 256 : ℝ) * ((N : ℝ)⁻¹ * ∑ j : Fin N, (X.f j + X.e j)) + cellMid N i1 / 256 := by
      simp only [discStep, P, rationalSectorParams, hcφ, one_mul]
      exact clamp_eq_self (by linarith [hc_box.1, havg.1, (cellMid_mem_Icc hN i1).1])
        (by linarith [hc_box.2, havg.2, (cellMid_mem_Icc hN i1).2])
    rw [hcl0, hcφ] at h0; rw [hcl1, hcφ] at h1
    have hmid_eq : cellMid N i0 = cellMid N i1 := by linarith
    unfold cellMid at hmid_eq
    simp only [i0, i1, Nat.cast_zero, Nat.cast_one] at hmid_eq
    have := (div_left_inj' hNpos.ne').mp hmid_eq
    linarith
  exact ⟨hf_dist, he_nc, hφ_nc⟩

/-- `basecore:proposition:prop-joint-energy-phase-rational-sector` (complete proposition):
1. Weighted row sums with `ω = (1, 4, 4)` satisfy `Q < 2/5` (explicit bounds `1617/4096, 17/64, 69/256`),
   `D_ω = 1/8`, and fixed-point error `≤ 5 / (24 N)`.
2. For all admissible profiles in the rational box, `|w - 1| ≤ 1/32` and all three clamps are
   inactive on `u ∈ [0, 1/4]`.
3. For BOTH the continuum equilibrium (`f*`) and every mesh equilibrium (`N ≥ 2`), the coherence
   equilibrium has distance at least `5/96` from EVERY constant profile in normalized `L²` (via
   mean-model comparison `‖f* - f*_mean‖_2 ≤ 1/96` and `dist(f*_mean, const) ≥ 1/16`), and
   `e*`, `φ*` are nonconstant. -/
theorem joint_energy_phase_rational_sector :
    let P := rationalSectorParams
    let ω := rationalWeights
    -- (1) Contraction factor Q < 2/5, D_ω = 1/8, equilibrium error constant ≤ 5/24
    (weightedRowGain P.gainMatrix ω < 2 / 5) ∧
    (P.Domega ω = 1 / 8) ∧
    (P.Domega ω / (1 - weightedRowGain P.gainMatrix ω) ≤ 5 / 24) ∧
    -- (2) Uniform weight proximity |w - 1| ≤ 1/32 on admissible profiles
    (∀ e₁ e₂ φ₁ φ₂ : ℝ, 0 ≤ e₁ → e₁ ≤ 1 / 32 → 0 ≤ e₂ → e₂ ≤ 1 / 32 →
      |φ₁| ≤ 1 / 64 → |φ₂| ≤ 1 / 64 → |weightVal 1 e₁ e₂ φ₁ φ₂ - 1| ≤ 1 / 32) ∧
    -- (3) Continuum coherence distance ≥ 5/96 from every constant (and nonconstant e*, φ*)
    (∀ (u : ℝ), 0 ≤ u → u ≤ 1 / 4 → ∀ (X : ContBoxState P),
      contStep P u X = X →
      (∀ c : ℝ, (5 / 96 : ℝ) ≤ ‖X.f - QICNLean.L2PositiveWitness.affine 0 c‖) ∧
      (∀ c : ℝ, X.e ≠ QICNLean.L2PositiveWitness.affine 0 c) ∧
      (∀ c : ℝ, X.φ ≠ QICNLean.L2PositiveWitness.affine 0 c)) ∧
    -- (4) Discrete coherence distance ≥ 5/96 from every constant for every mesh N ≥ 2
    --     (and nonconstant e*, φ*)
    (∀ (N : ℕ) (hN2 : 2 ≤ N) (u : ℝ), 0 ≤ u → u ≤ 1 / 4 →
      ∀ (X : DiscBoxState P N), discStep P (by omega) u X = X →
      (∀ c : ℝ, (5 / 96 : ℝ) ≤ discNorm (fun i => X.f i - c)) ∧
      (∀ c : ℝ, X.e ≠ fun _ => c) ∧
      (∀ c : ℝ, X.φ ≠ fun _ => c)) := by
  intro P ω
  obtain ⟨hsec, htan⟩ := rational_trig_bounds
  have hQ_lt : weightedRowGain P.gainMatrix ω < 2 / 5 := by
    have hq_le : P.qGain ≤ 33 / 128 := by
      change (1 / 4 : ℝ) * (Real.cos (1 / 32 : ℝ))⁻¹ ≤ 33 / 128; linarith
    have hrow0 : ∑ j : Fin 3, (ω 0 / ω j) * P.gainMatrix 0 j ≤ 1617 / 4096 := by
      rw [Fin.sum_univ_three]
      simp only [ω, rationalWeights, JointBridgeParams.gainMatrix, P, rationalSectorParams,
        Matrix.cons_val_zero, Matrix.cons_val_one, Matrix.cons_val_two, Matrix.head_cons,
        Matrix.tail_cons]
      have hqt : P.qGain * Real.tan (1 / 32 : ℝ) ≤ (33 / 128) * (1 / 16) :=
        mul_le_mul hq_le htan (Real.tan_nonneg_of_nonneg_of_le_pi_div_two (by norm_num) (by linarith [Real.two_le_pi]))
          (by norm_num)
      change (1 / 1) * P.qGain + (1 / 4) * (2 * P.qGain / 1) +
        (1 / 4) * (2 * P.qGain * Real.tan (1 / 32)) ≤ 1617 / 4096
      linarith
    have hrow1 : ∑ j : Fin 3, (ω 1 / ω j) * P.gainMatrix 1 j = 17 / 64 := by
      rw [Fin.sum_univ_three]
      simp [ω, rationalWeights, JointBridgeParams.gainMatrix, P, rationalSectorParams]; norm_num
    have hrow2 : ∑ j : Fin 3, (ω 2 / ω j) * P.gainMatrix 2 j = 69 / 256 := by
      rw [Fin.sum_univ_three]
      simp [ω, rationalWeights, JointBridgeParams.gainMatrix, P, rationalSectorParams]; norm_num
    unfold weightedRowGain
    exact max_lt (by linarith) (max_lt (by linarith) (by linarith))
  have hD_eq : P.Domega ω = 1 / 8 := by
    unfold JointBridgeParams.Domega
    simp [P, rationalSectorParams, ω, rationalWeights]; norm_num
  have hRatio : P.Domega ω / (1 - weightedRowGain P.gainMatrix ω) ≤ 5 / 24 := by
    rw [hD_eq]
    have h1Q : (3 / 5 : ℝ) < 1 - weightedRowGain P.gainMatrix ω := by linarith
    have hinv : (1 - weightedRowGain P.gainMatrix ω)⁻¹ ≤ (3 / 5 : ℝ)⁻¹ :=
      inv_anti₀ (by norm_num) h1Q.le
    rw [div_eq_mul_inv]
    linarith [mul_le_mul_of_nonneg_left hinv (by norm_num : (0 : ℝ) ≤ 1 / 8)]
  exact ⟨hQ_lt, hD_eq, hRatio, rational_weight_prox,
    rational_sector_cont_noncollapse, rational_sector_disc_noncollapse⟩

/-! ## Section 6: Joint Bridge Failure Controls (`prop-joint-energy-phase-controls`) -/

/-- `basecore:proposition:prop-joint-energy-phase-controls` (all three controls):
1. Positive local memory (`e₀ = 0, β_e = 0, γ_e = 1/4`): the half-cell oscillating energy profile
   (`E₀` on left half of each cell, `0` on right half) has constant `L²` discrepancy `γ_e E₀ / 2`
   between lifted discrete update and continuum update for EVERY mesh `N ≥ 1`, ruling out uniform
   consistency on the full `L²` box.
2. Unit local gain (`e₀ = 0, β_e = 0, γ_e = 1`): energy update is the identity on `[0, E₀]`, so
   two states differing only in energy (`e₁ = 0`, `e₂ = E₀`) preserve their weighted distance
   `ω_e E₀ > 0`, making strict contractivity impossible in ANY positively weighted maximum norm.
3. Saturated phase certificate control: in the rational sector with `γ_φ = 0`, `φ₀ = θ₀/2`, and
   arbitrary `β_φ ≥ 0`, the clipped phase update is identically `θ₀/2` (true strict contraction
   with zero phase row), whereas the unclipped upper-bound matrix `M` has `(M^2)_{0,0} ≥ M_{0,2} M_{2,0}`,
   forcing spectral radius `≥ √(M_{0,2} M_{2,0}) > 1` for all large `β_φ`. -/
theorem joint_energy_phase_controls :
    -- Control 1: Positive local memory γ_e = 1/4 gives constant L² discrepancy γ_e E₀ / 2 for ALL N ≥ 1
    (∀ (N : ℕ) (hN : 0 < N) (E₀ : ℝ) (_hE₀ : 0 < E₀),
      let γe : ℝ := 1 / 4
      let eHalf : Fin (2 * N) → ℝ := fun k => if k.val % 2 = 0 then E₀ else 0
      let eL2 : L2 := liftN (by omega : 0 < 2 * N) eHalf
      let eDiscLift : L2 := liftN hN (fun i => γe * projN hN eL2 i)
      ‖eDiscLift - γe • eL2‖ = γe * E₀ / 2) ∧
    -- Control 2: Unit local gain γ_e = 1 prevents strict contractivity in ANY positive weight norm
    (∀ (E₀ : ℝ) (hE₀ : 0 < E₀) (ω : Fin 3 → ℝ) (hω : ∀ r, 0 < ω r) (Q : ℝ) (hQ : Q < 1),
      let e₁ : L2 := 0
      let e₂ : L2 := E₀ • QICNLean.L2PositiveWitness.one
      ¬ (ω 1 * ‖e₁ - e₂‖ ≤ Q * (ω 1 * ‖e₁ - e₂‖))) ∧
    -- Control 3: Saturated phase control (γ_φ = 0, φ₀ = θ₀/2, arbitrary β_φ ≥ 0):
    -- (a) Clipped phase update is identically θ₀/2 on [0, 1] × [0, E₀]
    -- (b) Unclipped matrix M has (M^2) 0 0 ≥ M 0 2 * M 2 0, exceeding 1 for large β_φ
    (∀ (βφ : ℝ) (hβφ : 0 ≤ βφ),
      (∀ (f e : ℝ), 0 ≤ f → 0 ≤ e →
        clamp (-(1 / 64 : ℝ)) (1 / 64) (0 + βφ * (f + e) + 1 / 64) = 1 / 64) ∧
      (let P' : JointBridgeParams := { rationalSectorParams with γφ := 0, βφ := βφ, φ₀Bias := fun _ => 1 / 64, Lφ₀ := 0, hLφ₀ := le_rfl, hφ₀_lip := fun _ _ => by norm_num }
       (P'.gainMatrix ^ 2) 0 0 ≥ P'.gainMatrix 0 2 * P'.gainMatrix 2 0 ∧
       (∀ hbig : (P'.gainMatrix 0 2)⁻¹ < βφ, 1 < (P'.gainMatrix ^ 2) 0 0))) := by
  refine ⟨?_, ?_, ?_⟩
  · -- Control 1: exact L² norm = γ_e * E₀ / 2 using `liftN (2 * N)`
    intro N hN E₀ hE₀ γe eHalf eL2 eDiscLift
    have h2N : 0 < 2 * N := by omega
    have hNpos : (0 : ℝ) < N := Nat.cast_pos.mpr hN
    -- Compute projN hN eL2 i = E₀ / 2 for every cell i : Fin N
    have hproj : ∀ i : Fin N, projN hN eL2 i = E₀ / 2 := by
      intro i
      unfold projN
      let a : ℝ := (i.val : ℝ) / (N : ℝ)
      let mid : ℝ := ((2 * i.val + 1 : ℕ) : ℝ) / ((2 * N : ℕ) : ℝ)
      let b : ℝ := ((i.val + 1 : ℕ) : ℝ) / (N : ℝ)
      have ha_mid : a ≤ mid := by
        dsimp [a, mid]; push_cast; rw [div_le_div_iff₀ hNpos (by positivity)]; nlinarith
      have hmid_b : mid ≤ b := by
        dsimp [mid, b]; push_cast; rw [div_le_div_iff₀ (by positivity) hNpos]; nlinarith
      have hsub1 : Set.Ioc a mid ⊆ Set.Icc 0 1 := fun s hs => by
        have h0 : (0 : ℝ) ≤ a := by dsimp [a]; positivity
        have h1 : b ≤ 1 := by dsimp [b]; rw [div_le_one hNpos]; exact_mod_cast i.isLt
        exact ⟨h0.trans hs.1.le, hs.2.trans (hmid_b.trans h1)⟩
      have hsub2 : Set.Ioc mid b ⊆ Set.Icc 0 1 := fun s hs => by
        have h0 : (0 : ℝ) ≤ a := by dsimp [a]; positivity
        have h1 : b ≤ 1 := by dsimp [b]; rw [div_le_one hNpos]; exact_mod_cast i.isLt
        exact ⟨(h0.trans ha_mid).trans hs.1.le, hs.2.trans h1⟩
      have hunion : Set.Ioc a b = Set.Ioc a mid ∪ Set.Ioc mid b := (Set.Ioc_union_Ioc_eq_Ioc ha_mid hmid_b).symm
      have hint1 : IntegrableOn eL2 (Set.Ioc a mid) volume := IntegrableOn.mono_set (l2_integrable eL2) hsub1
      have hint2 : IntegrableOn eL2 (Set.Ioc mid b) volume := IntegrableOn.mono_set (l2_integrable eL2) hsub2
      change (N : ℝ) * ∫ s in Set.Ioc a b, eL2 s = E₀ / 2
      rw [hunion, MeasureTheory.setIntegral_union (Set.Ioc_disjoint_Ioc_of_le le_rfl)
        measurableSet_Ioc hint1 hint2]
      have hae1 : ∀ᵐ s ∂(volume.restrict (Set.Ioc a mid)), eL2 s = E₀ := by
        have hne : volume ({mid} : Set ℝ) = 0 := measure_singleton _
        filter_upwards [ae_restrict_of_ae_restrict_of_subset hsub1 (liftN_ae h2N eHalf),
          ae_restrict_mem measurableSet_Ioc, ae_restrict_of_ae (compl_mem_ae_iff.mpr hne)] with s hs1 hs hns
        rw [hs1, liftFun]
        have hidx : cellIdx h2N s = ⟨2 * i.val, by omega⟩ := by
          apply cellIdx_eq_of_mem_Ioo h2N ⟨2 * i.val, by omega⟩
          · have heq : ((2 * i.val : ℕ) : ℝ) / ((2 * N : ℕ) : ℝ) = a := by
              dsimp [a]; push_cast; field_simp [hNpos.ne']
            rw [heq]; exact hs.1.le
          · exact lt_of_le_of_ne hs.2 hns
        rw [hidx]; simp [eHalf]
      have hae2 : ∀ᵐ s ∂(volume.restrict (Set.Ioc mid b)), eL2 s = 0 := by
        have hne : volume ({b} : Set ℝ) = 0 := measure_singleton _
        filter_upwards [ae_restrict_of_ae_restrict_of_subset hsub2 (liftN_ae h2N eHalf),
          ae_restrict_mem measurableSet_Ioc, ae_restrict_of_ae (compl_mem_ae_iff.mpr hne)] with s hs1 hs hns
        rw [hs1, liftFun]
        have hidx : cellIdx h2N s = ⟨2 * i.val + 1, by omega⟩ := by
          apply cellIdx_eq_of_mem_Ioo h2N ⟨2 * i.val + 1, by omega⟩
          · exact hs.1.le
          · have heq : (((2 * i.val + 1) + 1 : ℕ) : ℝ) / ((2 * N : ℕ) : ℝ) = b := by
              dsimp [b]; push_cast; field_simp [hNpos.ne']; ring
            rw [heq]; exact lt_of_le_of_ne hs.2 hns
        rw [hidx]; simp [eHalf]
      rw [integral_congr_ae hae1, integral_congr_ae hae2, setIntegral_const, setIntegral_const,
        smul_eq_mul, smul_eq_mul, mul_zero, add_zero, Real.volume_real_Ioc_of_le ha_mid]
      have hlen : mid - a = 1 / (2 * (N : ℝ)) := by dsimp [a, mid]; push_cast; field_simp [hNpos.ne']; ring
      rw [hlen]; field_simp [hNpos.ne']
    -- Now eDiscLift - γe • eL2 = ± (γe * E₀ / 2) a.e. on [0, 1], so its L² norm is γe * E₀ / 2!
    have heq_const : eDiscLift = (γe * (E₀ / 2)) • QICNLean.L2PositiveWitness.one := by
      apply Lp.ext
      filter_upwards [liftN_ae hN (fun i => γe * projN hN eL2 i),
        Lp.coeFn_smul (γe * (E₀ / 2)) QICNLean.L2PositiveWitness.one,
        QICNLean.L2PositiveWitness.affine_ae 0 1] with s hs hsm hone
      rw [hs, liftFun, hproj, hsm, Pi.smul_apply, smul_eq_mul, QICNLean.L2PositiveWitness.one, hone]; ring
    suffices hsq : ‖eDiscLift - γe • eL2‖ ^ 2 = (γe * E₀ / 2) ^ 2 by
      nlinarith [norm_nonneg (eDiscLift - γe • eL2), show (0 : ℝ) ≤ γe * E₀ / 2 by dsimp [γe]; linarith]
    rw [← real_inner_self_eq_norm_sq, L2.inner_def]
    have heq_ae : (eDiscLift : ℝ → ℝ) =ᵐ[μ] fun s => (γe * (E₀ / 2)) * QICNLean.L2PositiveWitness.one s := by
      rw [heq_const]
      filter_upwards [Lp.coeFn_smul (γe * (E₀ / 2)) QICNLean.L2PositiveWitness.one] with s hs
      simpa [smul_eq_mul] using hs
    have hae_sq : (fun s => inner ℝ ((eDiscLift - γe • eL2) s) ((eDiscLift - γe • eL2) s)) =ᵐ[μ]
        fun _ => (γe * E₀ / 2) ^ 2 := by
      filter_upwards [Lp.coeFn_sub eDiscLift (γe • eL2), heq_ae,
        QICNLean.L2PositiveWitness.affine_ae 0 1,
        Lp.coeFn_smul γe eL2, liftN_ae h2N eHalf] with s hsub h1 hone h2 he2
      rw [hsub, Pi.sub_apply, h1, h2, Pi.smul_apply, smul_eq_mul,
        QICNLean.L2PositiveWitness.one, hone, he2, liftFun]
      dsimp [eHalf]
      split_ifs <;> simp <;> ring
    rw [integral_congr_ae hae_sq]
    simp [integral_const]
  · -- Control 2: γ_e = 1 ⇒ ‖e₁ - e₂‖ = E₀ > 0 ⇒ ω₁ E₀ ≤ Q ω₁ E₀ impossible for Q < 1
    intro E₀ hE₀ ω hω Q hQ e₁ e₂ hcontr
    have hnorm : ‖e₁ - e₂‖ = E₀ := by
      dsimp [e₁, e₂]
      rw [zero_sub, norm_neg, norm_smul, Real.norm_of_nonneg hE₀.le, QICNLean.L2PositiveWitness.norm_one, mul_one]
    rw [hnorm] at hcontr
    have hpos : 0 < ω 1 * E₀ := mul_pos (hω 1) hE₀
    nlinarith
  · -- Control 3: saturated phase vs unclipped upper-bound matrix
    intro βφ hβφ
    refine ⟨fun f e hf he => by
      unfold clamp
      rw [min_eq_left (by linarith [mul_nonneg hβφ (add_nonneg hf he)]),
        max_eq_right (by norm_num : -(1 / 64 : ℝ) ≤ 1 / 64)], ?_⟩
    intro P'
    have hM2_ge : (P'.gainMatrix ^ 2) 0 0 ≥ P'.gainMatrix 0 2 * P'.gainMatrix 2 0 := by
      rw [sq, Matrix.mul_apply, Fin.sum_univ_three]
      have h00 : 0 ≤ P'.gainMatrix 0 0 * P'.gainMatrix 0 0 := mul_self_nonneg _
      have h01 : 0 ≤ P'.gainMatrix 0 1 * P'.gainMatrix 1 0 :=
        mul_nonneg (P'.gainMatrix_nonneg 0 1) (P'.gainMatrix_nonneg 1 0)
      linarith
    refine ⟨hM2_ge, fun hbig => ?_⟩
    have hcos_pos : 0 < Real.cos (1 / 32 : ℝ) :=
      Real.cos_pos_of_mem_Ioo ⟨by linarith [Real.two_le_pi], by linarith [Real.two_le_pi]⟩
    have htan_pos : 0 < Real.tan (1 / 32 : ℝ) :=
      Real.tan_pos_of_pos_of_lt_pi_div_two (by norm_num) (by linarith [Real.two_le_pi])
    have hM02_pos : 0 < P'.gainMatrix 0 2 := by
      change 0 < 2 * ((1 / 4 : ℝ) * (Real.cos (1 / 32 : ℝ))⁻¹) * Real.tan (1 / 32 : ℝ)
      positivity
    have hM20 : P'.gainMatrix 2 0 = βφ := by
      change |βφ| * 1 = βφ; rw [abs_of_nonneg hβφ, mul_one]
    have hprod_gt1 : 1 < P'.gainMatrix 0 2 * P'.gainMatrix 2 0 := by
      rw [hM20]
      have h1 := mul_lt_mul_of_pos_left hbig hM02_pos
      rwa [mul_inv_cancel₀ hM02_pos.ne'] at h1
    linarith

end
end QICNLean.JointEnergyPhaseBridge
