import Mathlib.Analysis.SpecialFunctions.ExpDeriv
import Mathlib.Analysis.SpecialFunctions.Log.Deriv
import Mathlib.Analysis.SpecialFunctions.Trigonometric.Basic
import Mathlib.Analysis.SpecialFunctions.Trigonometric.Deriv
import Mathlib.Analysis.SpecialFunctions.Pow.Real
import Mathlib.Analysis.SpecialFunctions.Pow.Deriv
import Mathlib.Analysis.Calculus.ContDiff.Basic
import Mathlib.Analysis.Calculus.ContDiff.Comp
import Mathlib.Analysis.Calculus.ContDiff.Deriv
import Mathlib.Analysis.Calculus.ContDiff.Operations
import Mathlib.Analysis.Calculus.Deriv.MeanValue
import Mathlib.Analysis.Calculus.MeanValue
import Mathlib.MeasureTheory.Integral.IntervalIntegral.FundThmCalculus
import Mathlib.Analysis.SpecialFunctions.Integrals.Basic
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.NormNum
import Mathlib.Tactic.Ring
import Mathlib.Tactic.Positivity
import Mathlib.Tactic.FieldSimp

/-!
Copyright (c) 2026 QICN-FRAMEWORK. All rights reserved.

# Reproduction Margin for Charts with a Taylor Bound and Spiral Controls (Paper V)

Mechanizes Paper V Section "Two-Probe Margin under Local Taylor Bounds":
- `paper5:theorem:thm-bilipschitz-rotation-iint-margin`
- `paper5:proposition:prop-bilipschitz-rotation-spiral-control`

Design notes:
- Identifies `ℝ²` with `ℂ` (Euclidean norm `‖z‖ = √(Re(z)² + Im(z)²)`) and product parameter space
  with `ℝ × ℝ` (maximum norm `‖(s, t)‖ = max |s| |t|`), matching the manuscript norms 1:1.
- Proves the `C^∞` (`ContDiff ℝ ⊤`) bump cutoff `smoothCutoff` from first principles via
  `exp(-1/t)` and polynomial derivative recurrence, yielding genuine `C^∞` charts `H_δ` and
  inverses `H_δ⁻¹` with uniform bi-Lipschitz constants independent of `δ ∈ (0, 1)`.
-/

namespace QICNLean.PaperVTaylorSpiral

open Set Filter Metric Complex
open scoped Topology

noncomputable section

/-! ## Section 1: Reproduction Margin for Charts with a Taylor Bound -/

/-- Planar rotation-dilation `F(z) = z* + ρ e^{iθ} (z - z*)` on `ℂ ≃ ℝ²`. -/
def rotDil (zStar : ℂ) (ρ θ : ℝ) (z : ℂ) : ℂ :=
  zStar + ((ρ : ℂ) * Complex.exp ((θ : ℂ) * Complex.I)) * (z - zStar)

theorem norm_rotDil_factor {ρ : ℝ} (hρ : 0 ≤ ρ) (θ : ℝ) :
    ‖(ρ : ℂ) * Complex.exp ((θ : ℂ) * Complex.I)‖ = ρ := by
  rw [norm_mul, Complex.norm_real, Real.norm_of_nonneg hρ, Complex.norm_exp_ofReal_mul_I, mul_one]

theorem rotDil_sub_fixed (zStar : ℂ) (ρ θ : ℝ) (z : ℂ) :
    rotDil zStar ρ θ z - zStar = ((ρ : ℂ) * Complex.exp ((θ : ℂ) * Complex.I)) * (z - zStar) := by
  unfold rotDil; ring

theorem rotDil_fixed (zStar : ℂ) (ρ θ : ℝ) : rotDil zStar ρ θ zStar = zStar := by
  simp [rotDil]

theorem rotDil_dist (zStar : ℂ) {ρ : ℝ} (hρ : 0 ≤ ρ) (θ : ℝ) (z₁ z₂ : ℂ) :
    ‖rotDil zStar ρ θ z₁ - rotDil zStar ρ θ z₂‖ = ρ * ‖z₁ - z₂‖ := by
  have hsub : rotDil zStar ρ θ z₁ - rotDil zStar ρ θ z₂ =
      ((ρ : ℂ) * Complex.exp ((θ : ℂ) * Complex.I)) * (z₁ - z₂) := by
    unfold rotDil; ring
  rw [hsub, norm_mul, norm_rotDil_factor hρ θ]

/-- Directional limit: lower Lipschitz + Taylor remainder bound implies `c ‖v‖_∞ ≤ ‖S v‖_2`. -/
theorem linear_lower_bound_of_taylor
    {H : ℝ × ℝ → ℂ} {p : ℝ × ℝ} {r c M α : ℝ}
    (hr : 0 < r) (hc : 0 < c) (hM : 0 ≤ M) (hα : 0 < α)
    (S : (ℝ × ℝ) →ₗ[ℝ] ℂ)
    (hLipLow : ∀ q : ℝ × ℝ, ‖q - p‖ ≤ r → c * ‖q - p‖ ≤ ‖H q - H p‖)
    (hTaylor : ∀ v : ℝ × ℝ, ‖v‖ ≤ r → ‖H (p + v) - H p - S v‖ ≤ M * ‖v‖ ^ (1 + α))
    (v : ℝ × ℝ) :
    c * ‖v‖ ≤ ‖S v‖ := by
  by_cases hv : v = 0
  · subst hv; simp
  · have hv_pos : 0 < ‖v‖ := norm_pos_iff.mpr hv
    -- Show c * ‖v‖ ≤ ‖S v‖ + ε for every ε > 0
    refine le_of_forall_pos_le_add fun ε hε => ?_
    -- Choose s > 0 small enough that s * ‖v‖ ≤ r and M * ‖v‖^(1+α) * s^α ≤ ε
    let K := M * ‖v‖ ^ (1 + α)
    have hK0 : 0 ≤ K := mul_nonneg hM (Real.rpow_nonneg (norm_nonneg v) _)
    let s₁ := r / ‖v‖
    have hs₁_pos : 0 < s₁ := div_pos hr hv_pos
    let s : ℝ := if hK : K = 0 then s₁ else min s₁ ((ε / K) ^ (1 / α))
    have hs_pos : 0 < s := by
      dsimp [s]
      split_ifs with hK
      · exact hs₁_pos
      · have hK_pos : 0 < K := lt_of_le_of_ne hK0 (Ne.symm hK)
        exact lt_min hs₁_pos (Real.rpow_pos_of_pos (div_pos hε hK_pos) _)
    have hsv_le : ‖s • v‖ ≤ r := by
      rw [norm_smul, Real.norm_of_nonneg hs_pos.le]
      have hs_le : s ≤ s₁ := by dsimp [s]; split_ifs; exact le_rfl; exact min_le_left _ _
      calc
        s * ‖v‖ ≤ (r / ‖v‖) * ‖v‖ := mul_le_mul_of_nonneg_right hs_le (norm_nonneg v)
        _ = r := div_mul_cancel₀ r hv_pos.ne'
    have hlow := hLipLow (p + s • v) (by rw [add_sub_cancel_left]; exact hsv_le)
    simp only [add_sub_cancel_left] at hlow
    have htay := hTaylor (s • v) hsv_le
    have htri : ‖H (p + s • v) - H p‖ ≤ ‖S (s • v)‖ + ‖H (p + s • v) - H p - S (s • v)‖ := by
      have hsplit : H (p + s • v) - H p = S (s • v) + (H (p + s • v) - H p - S (s • v)) := by abel
      conv_lhs => rw [hsplit]
      exact norm_add_le (S (s • v)) (H (p + s • v) - H p - S (s • v))
    have hSsmul : ‖S (s • v)‖ = s * ‖S v‖ := by
      rw [map_smul, norm_smul, Real.norm_of_nonneg hs_pos.le]
    have hpow : ‖s • v‖ ^ (1 + α) = s * (s ^ α * ‖v‖ ^ (1 + α)) := by
      rw [norm_smul, Real.norm_of_nonneg hs_pos.le, Real.mul_rpow hs_pos.le (norm_nonneg v),
        Real.rpow_add hs_pos, Real.rpow_one]
      ring
    have hK_err : K * s ^ α ≤ ε := by
      dsimp [s]
      split_ifs with hK
      · rw [hK, zero_mul]; exact hε.le
      · have hK_pos : 0 < K := lt_of_le_of_ne hK0 (Ne.symm hK)
        have hmin : min s₁ ((ε / K) ^ (1 / α)) ≤ (ε / K) ^ (1 / α) := min_le_right _ _
        have hpow_le : (min s₁ ((ε / K) ^ (1 / α))) ^ α ≤ ((ε / K) ^ (1 / α)) ^ α :=
          Real.rpow_le_rpow (lt_min hs₁_pos (Real.rpow_pos_of_pos (div_pos hε hK_pos) _)).le
            hmin hα.le
        have hcancel : ((ε / K) ^ (1 / α)) ^ α = ε / K := by
          rw [← Real.rpow_mul (div_pos hε hK_pos).le, one_div_mul_cancel hα.ne', Real.rpow_one]
        rw [hcancel] at hpow_le
        calc
          K * (min s₁ ((ε / K) ^ (1 / α))) ^ α ≤ K * (ε / K) :=
            mul_le_mul_of_nonneg_left hpow_le hK_pos.le
          _ = ε := mul_div_cancel₀ ε hK_pos.ne'
    have hcomb : s * (c * ‖v‖) ≤ s * (‖S v‖ + K * s ^ α) := by
      have h1 : c * ‖s • v‖ = s * (c * ‖v‖) := by
        rw [norm_smul, Real.norm_of_nonneg hs_pos.le]; ring
      have h2 : M * ‖s • v‖ ^ (1 + α) = s * (K * s ^ α) := by
        rw [hpow]; dsimp [K]; ring
      linarith [hlow, htri, htay, hSsmul, h1, h2]
    have hdiv := le_of_mul_le_mul_left hcomb hs_pos
    linarith

/-- Any linear map `S : (ℝ × ℝ) →ₗ[ℝ] ℂ` satisfying `c ‖v‖ ≤ ‖S v‖` (`c > 0`) is a linear
equivalence with `‖S⁻¹ w‖ ≤ (1 / c) ‖w‖`. -/
def linearEquivOfLowerBound
    (S : (ℝ × ℝ) →ₗ[ℝ] ℂ) {c : ℝ} (hc : 0 < c)
    (hLow : ∀ v : ℝ × ℝ, c * ‖v‖ ≤ ‖S v‖) : (ℝ × ℝ) ≃ₗ[ℝ] ℂ := by
  -- Use explicit determinant via the 2×2 real coordinates of S
  let a := (S (1, 0)).re
  let b := (S (0, 1)).re
  let d := (S (1, 0)).im
  let e := (S (0, 1)).im
  have hS_eval : ∀ v : ℝ × ℝ, S v = ⟨a * v.1 + b * v.2, d * v.1 + e * v.2⟩ := by
    intro v
    have hv : v = v.1 • ((1 : ℝ), (0 : ℝ)) + v.2 • ((0 : ℝ), (1 : ℝ)) := by ext <;> simp
    conv_lhs => rw [hv]
    rw [map_add, map_smul, map_smul]
    apply Complex.ext <;> simp [a, b, d, e, mul_comm]
  have hdet : a * e - b * d ≠ 0 := by
    intro h0
    by_cases h1 : a = 0 ∧ d = 0
    · have hS10 : S (1, 0) = 0 := by apply Complex.ext <;> simp [a, d, h1.1, h1.2]
      have hl := hLow (1, 0)
      rw [hS10, norm_zero] at hl
      have hn : ‖((1 : ℝ), (0 : ℝ))‖ = 1 := by simp [Prod.norm_def]
      rw [hn, mul_one] at hl
      linarith
    · -- Construct nonzero kernel vector (b, -a) or (e, -d)
      by_cases ha : a ≠ 0
      · let v : ℝ × ℝ := (-b, a)
        have hSv : S v = 0 := by
          rw [hS_eval]
          apply Complex.ext
          · simp [v]; ring
          · simp [v]
            have : a * (d * -b + e * a) = a * (a * e - b * d) := by ring
            have hzero : a * (d * -b + e * a) = 0 := by rw [this, h0, mul_zero]
            have hres := (mul_eq_zero.mp hzero).resolve_left ha
            linarith
        have hl := hLow v
        rw [hSv, norm_zero] at hl
        have hv_pos : 0 < ‖v‖ := by
          have : 0 < |a| := abs_pos.mpr ha
          exact lt_of_lt_of_le this (le_max_right _ _)
        nlinarith
      · push Not at ha
        have hd : d ≠ 0 := fun hd0 => h1 ⟨ha, hd0⟩
        let v : ℝ × ℝ := (-e, d)
        have hSv : S v = 0 := by
          rw [hS_eval]
          apply Complex.ext
          · simp [v, ha]
            have hbd : b * d = 0 := by linarith [show a * e = 0 by simp [ha]]
            have hb : b = 0 := (mul_eq_zero.mp hbd).resolve_right hd
            simp [hb]
          · simp [v]; ring
        have hl := hLow v
        rw [hSv, norm_zero] at hl
        have hv_pos : 0 < ‖v‖ := by
          have : 0 < |d| := abs_pos.mpr hd
          exact lt_of_lt_of_le this (le_max_right _ _)
        nlinarith
  let det := a * e - b * d
  exact
    { toLinearMap := S
      invFun := fun w => ((e * w.re - b * w.im) / det, (-d * w.re + a * w.im) / det)
      left_inv := fun v => by
        change ((e * (S v).re - b * (S v).im) / det, (-d * (S v).re + a * (S v).im) / det) = v
        rw [hS_eval]
        ext
        · change (e * (a * v.1 + b * v.2) - b * (d * v.1 + e * v.2)) / det = v.1
          rw [div_eq_iff hdet]; ring
        · change (-d * (a * v.1 + b * v.2) + a * (d * v.1 + e * v.2)) / det = v.2
          rw [div_eq_iff hdet]; ring
      right_inv := fun w => by
        change S ((e * w.re - b * w.im) / det, (-d * w.re + a * w.im) / det) = w
        rw [hS_eval]
        apply Complex.ext
        · change a * ((e * w.re - b * w.im) / det) + b * ((-d * w.re + a * w.im) / det) = w.re
          rw [mul_div_assoc', mul_div_assoc', ← add_div, div_eq_iff hdet]; ring
        · change d * ((e * w.re - b * w.im) / det) + e * ((-d * w.re + a * w.im) / det) = w.im
          rw [mul_div_assoc', mul_div_assoc', ← add_div, div_eq_iff hdet]; ring }

theorem linearEquivOfLowerBound_symm_norm
    (S : (ℝ × ℝ) →ₗ[ℝ] ℂ) {c : ℝ} (hc : 0 < c)
    (hLow : ∀ v : ℝ × ℝ, c * ‖v‖ ≤ ‖S v‖) (w : ℂ) :
    ‖(linearEquivOfLowerBound S hc hLow).symm w‖ ≤ (1 / c) * ‖w‖ := by
  let e := linearEquivOfLowerBound S hc hLow
  have h1 : c * ‖e.symm w‖ ≤ ‖S (e.symm w)‖ := hLow (e.symm w)
  have h2 : S (e.symm w) = w := e.apply_symm_apply w
  rw [h2] at h1
  have : (1 / c) * (c * ‖e.symm w‖) ≤ (1 / c) * ‖w‖ :=
    mul_le_mul_of_nonneg_left h1 (by positivity)
  have hcancel : (1 / c) * (c * ‖e.symm w‖) = ‖e.symm w‖ := by field_simp [hc.ne']
  linarith

/-- Universal `2×2` off-diagonal bound: any real linear map `J_S` on `ℝ × ℝ` with `J_S² = -I`
has an off-diagonal entry of magnitude at least `1`. -/
theorem off_diagonal_unit_lower_bound (JS : (ℝ × ℝ) →ₗ[ℝ] (ℝ × ℝ))
    (hsq : ∀ v : ℝ × ℝ, JS (JS v) = -v) :
    1 ≤ |(JS (1, 0)).2| ∨ 1 ≤ |(JS (0, 1)).1| := by
  let a := (JS (1, 0)).1
  let b := (JS (0, 1)).1
  let c := (JS (1, 0)).2
  have h10 : JS (JS (1, 0)) = (-1, 0) := by
    have := hsq (1, 0)
    simpa using this
  have hdecomp : JS (1, 0) = a • ((1 : ℝ), (0 : ℝ)) + c • ((0 : ℝ), (1 : ℝ)) := by
    ext <;> simp [a, c]
  have h1 : (JS (JS (1, 0))).1 = a * a + c * b := by
    conv_lhs => rw [hdecomp]
    rw [map_add, map_smul, map_smul]
    simp [a, b]
  have heq : a * a + c * b = -1 := by
    rw [← h1, h10]
  have hprod : |c| * |b| = 1 + a ^ 2 := by
    rw [← abs_mul]
    have hcb : c * b = -(1 + a ^ 2) := by linarith [sq a]
    rw [hcb, abs_neg, abs_of_nonneg (by positivity)]
  have hge1 : 1 ≤ |c| * |b| := by nlinarith [sq_nonneg a]
  by_cases hc1 : 1 ≤ |c|
  · exact Or.inl hc1
  · right
    push Not at hc1
    by_contra hb1
    push Not at hb1
    have hlt : |c| * |b| < 1 * 1 :=
      mul_lt_mul'' hc1 hb1 (abs_nonneg c) (abs_nonneg b)
    linarith

/-- Conjugated rotation-dilation `L = S⁻¹ (ρ e^{iθ}) S` has an off-diagonal entry of magnitude
at least `m = ρ |sin θ|`. -/
theorem conjugated_rotation_off_diagonal
    (eS : (ℝ × ℝ) ≃ₗ[ℝ] ℂ) {ρ : ℝ} (hρ : 0 ≤ ρ) (θ : ℝ) :
    let L : (ℝ × ℝ) →ₗ[ℝ] (ℝ × ℝ) :=
      { toFun := fun v => eS.symm (((ρ : ℂ) * Complex.exp ((θ : ℂ) * Complex.I)) * eS v)
        map_add' := fun u v => by simp [map_add, mul_add]
        map_smul' := fun r v => by
          simp only [map_smul, Complex.real_smul, RingHom.id_apply]
          have : ((ρ : ℂ) * Complex.exp ((θ : ℂ) * Complex.I)) * ((r : ℂ) * eS v) =
              (r : ℂ) * (((ρ : ℂ) * Complex.exp ((θ : ℂ) * Complex.I)) * eS v) := by ring
          rw [this, ← Complex.real_smul, map_smul] }
    ρ * |Real.sin θ| ≤ |(L (1, 0)).2| ∨ ρ * |Real.sin θ| ≤ |(L (0, 1)).1| := by
  intro L
  let JS : (ℝ × ℝ) →ₗ[ℝ] (ℝ × ℝ) :=
    { toFun := fun v => eS.symm (Complex.I * eS v)
      map_add' := fun u v => by simp [map_add, mul_add]
      map_smul' := fun r v => by
        simp only [map_smul, Complex.real_smul, RingHom.id_apply]
        have : Complex.I * ((r : ℂ) * eS v) = (r : ℂ) * (Complex.I * eS v) := by ring
        rw [this, ← Complex.real_smul, map_smul] }
  have hJS_sq : ∀ v : ℝ × ℝ, JS (JS v) = -v := by
    intro v
    dsimp [JS]
    rw [eS.apply_symm_apply, ← mul_assoc, Complex.I_mul_I, neg_one_mul, map_neg,
      eS.symm_apply_apply]
  have hL_eq : ∀ v : ℝ × ℝ, L v = (ρ * Real.cos θ) • v + (ρ * Real.sin θ) • JS v := by
    intro v
    dsimp [L, JS]
    have hexp : ((ρ : ℂ) * Complex.exp ((θ : ℂ) * Complex.I)) * eS v =
        ((ρ * Real.cos θ : ℝ) : ℂ) * eS v + ((ρ * Real.sin θ : ℝ) : ℂ) * (Complex.I * eS v) := by
      rw [Complex.exp_mul_I, ← Complex.ofReal_cos, ← Complex.ofReal_sin]
      push_cast; ring
    rw [hexp, map_add, ← Complex.real_smul, ← Complex.real_smul, map_smul, map_smul,
      eS.symm_apply_apply]
  rcases off_diagonal_unit_lower_bound JS hJS_sq with h21 | h12
  · left
    have hval : (L (1, 0)).2 = (ρ * Real.sin θ) * (JS (1, 0)).2 := by
      rw [hL_eq]; simp
    rw [hval, abs_mul, abs_mul, abs_of_nonneg hρ]
    calc
      ρ * |Real.sin θ| = ρ * |Real.sin θ| * 1 := (mul_one _).symm
      _ ≤ ρ * |Real.sin θ| * |(JS (1, 0)).2| :=
        mul_le_mul_of_nonneg_left h21 (mul_nonneg hρ (abs_nonneg _))
  · right
    have hval : (L (0, 1)).1 = (ρ * Real.sin θ) * (JS (0, 1)).1 := by
      rw [hL_eq]; simp
    rw [hval, abs_mul, abs_mul, abs_of_nonneg hρ]
    calc
      ρ * |Real.sin θ| = ρ * |Real.sin θ| * 1 := (mul_one _).symm
      _ ≤ ρ * |Real.sin θ| * |(JS (0, 1)).1| :=
        mul_le_mul_of_nonneg_left h12 (mul_nonneg hρ (abs_nonneg _))

/-- `paper5:theorem:thm-bilipschitz-rotation-iint-margin` (core deterministic two-probe bound):
for any compact/arbitrary sets `A, B ⊆ ℝ`, bi-Lipschitz chart `H : A × B → Aset` with inverse `Hinv`,
`closedBall p r ⊆ A × B`, Taylor bound `‖H(p+v) - H(p) - Sv‖ ≤ M ‖v‖_∞^{1+α}`, autonomous product
`G(s, t) = (G_A s, G_B t)`, and any uniform one-step error bound `ε`, the margin
`ε ≥ c * m * t / 4` holds with `m = ρ |sin θ|`, `κ = C / c`,
`b = (M / c) * (ρ + (ρ κ)^{1+α})`, and `t = min(r / max(1, ρ κ), (m / (2 b))^{1/α})`
(or `t = r / max(1, ρ κ)` when `b = 0`). -/
theorem bilipschitz_rotation_iint_margin
    {A B : Set ℝ} {Aset : Set ℂ} {zStar : ℂ} {ρ θ c C r M α ε : ℝ}
    (hρ0 : 0 < ρ) (_hρ1 : ρ < 1) (hsin : Real.sin θ ≠ 0)
    (hc : 0 < c) (_hC : c ≤ C) (hr : 0 < r) (hM : 0 ≤ M) (hα0 : 0 < α) (_hα1 : α ≤ 1)
    (H : ℝ × ℝ → ℂ) (Hinv : ℂ → ℝ × ℝ)
    (hInv : ∀ x ∈ Aset, rotDil zStar ρ θ x ∈ Aset)
    (hMap : ∀ q ∈ A ×ˢ B, H q ∈ Aset ∧ Hinv (H q) = q)
    (hMapInv : ∀ x ∈ Aset, Hinv x ∈ A ×ˢ B ∧ H (Hinv x) = x)
    (hBiLip : ∀ q₁ ∈ A ×ˢ B, ∀ q₂ ∈ A ×ˢ B,
      c * ‖q₁ - q₂‖ ≤ ‖H q₁ - H q₂‖ ∧ ‖H q₁ - H q₂‖ ≤ C * ‖q₁ - q₂‖)
    {p : ℝ × ℝ} (hp_eq : H p = zStar) (hBall : Metric.closedBall p r ⊆ A ×ˢ B)
    (S : (ℝ × ℝ) →ₗ[ℝ] ℂ)
    (hTaylor : ∀ v : ℝ × ℝ, ‖v‖ ≤ r → ‖H (p + v) - H p - S v‖ ≤ M * ‖v‖ ^ (1 + α))
    (GA GB : ℝ → ℝ)
    (hG_maps : ∀ q ∈ A ×ˢ B, (GA q.1, GB q.2) ∈ A ×ˢ B)
    (hErr : ∀ q ∈ A ×ˢ B, ‖rotDil zStar ρ θ (H q) - H (GA q.1, GB q.2)‖ ≤ ε) :
    let m : ℝ := ρ * |Real.sin θ|
    let κ : ℝ := C / c
    let b : ℝ := (M / c) * (ρ + (ρ * κ) ^ (1 + α))
    let t : ℝ := if b = 0 then r / max 1 (ρ * κ)
                 else min (r / max 1 (ρ * κ)) ((m / (2 * b)) ^ (1 / α))
    c * m * t / 4 ≤ ε := by
  intro m κ b t
  have hC_pos : 0 < C := lt_of_lt_of_le hc _hC
  have hm_pos : 0 < m := mul_pos hρ0 (abs_pos.mpr hsin)
  have hκ_pos : 0 < κ := div_pos hC_pos hc
  have hmax_pos : 0 < max (1 : ℝ) (ρ * κ) := lt_of_lt_of_le zero_lt_one (le_max_left _ _)
  have hb0 : 0 ≤ b := by
    dsimp [b]
    exact mul_nonneg (div_nonneg hM hc.le) (add_nonneg hρ0.le (Real.rpow_nonneg (by positivity) _))
  have ht_pos : 0 < t := by
    dsimp [t]
    split_ifs with hb
    · exact div_pos hr hmax_pos
    · have hb_pos : 0 < b := lt_of_le_of_ne hb0 (Ne.symm hb)
      exact lt_min (div_pos hr hmax_pos) (Real.rpow_pos_of_pos (div_pos hm_pos (by linarith)) _)
  have ht_le_r : t ≤ r := by
    have h1 : t ≤ r / max 1 (ρ * κ) := by
      dsimp [t]; split_ifs; exact le_rfl; exact min_le_left _ _
    have h2 : r / max 1 (ρ * κ) ≤ r := div_le_self hr.le (le_max_left _ _)
    exact h1.trans h2
  have hρκt_le_r : ρ * κ * t ≤ r := by
    have h1 : t ≤ r / max 1 (ρ * κ) := by
      dsimp [t]; split_ifs; exact le_rfl; exact min_le_left _ _
    have h2 : ρ * κ ≤ max 1 (ρ * κ) := le_max_right _ _
    calc
      ρ * κ * t ≤ max 1 (ρ * κ) * (r / max 1 (ρ * κ)) :=
        mul_le_mul h2 h1 ht_pos.le hmax_pos.le
      _ = r := mul_div_cancel₀ r hmax_pos.ne'
  have hbt_le : b * t ^ α ≤ m / 2 := by
    dsimp [t]
    split_ifs with hb
    · rw [hb, zero_mul]; linarith
    · have hb_pos : 0 < b := lt_of_le_of_ne hb0 (Ne.symm hb)
      have hmin : min (r / max 1 (ρ * κ)) ((m / (2 * b)) ^ (1 / α)) ≤
          (m / (2 * b)) ^ (1 / α) := min_le_right _ _
      have hpow : (min (r / max 1 (ρ * κ)) ((m / (2 * b)) ^ (1 / α))) ^ α ≤
          ((m / (2 * b)) ^ (1 / α)) ^ α :=
        Real.rpow_le_rpow (lt_min (div_pos hr hmax_pos)
          (Real.rpow_pos_of_pos (div_pos hm_pos (by linarith)) _)).le hmin hα0.le
      have hcancel : ((m / (2 * b)) ^ (1 / α)) ^ α = m / (2 * b) := by
        rw [← Real.rpow_mul (div_pos hm_pos (by linarith)).le,
          one_div_mul_cancel hα0.ne', Real.rpow_one]
      rw [hcancel] at hpow
      calc
        b * (min (r / max 1 (ρ * κ)) ((m / (2 * b)) ^ (1 / α))) ^ α
            ≤ b * (m / (2 * b)) := mul_le_mul_of_nonneg_left hpow hb_pos.le
        _ = m / 2 := by field_simp [hb_pos.ne']
  have hp_mem : p ∈ A ×ˢ B := hBall (Metric.mem_closedBall_self hr.le)
  have hLipLow_p : ∀ q : ℝ × ℝ, ‖q - p‖ ≤ r → c * ‖q - p‖ ≤ ‖H q - H p‖ := by
    intro q hq
    have hq_mem : q ∈ A ×ˢ B := hBall (by simpa [Metric.mem_closedBall, dist_eq_norm] using hq)
    exact (hBiLip q hq_mem p hp_mem).1
  have hS_low : ∀ v : ℝ × ℝ, c * ‖v‖ ≤ ‖S v‖ :=
    linear_lower_bound_of_taylor hr hc hM hα0 S hLipLow_p hTaylor
  let eS := linearEquivOfLowerBound S hc hS_low
  let L : (ℝ × ℝ) →ₗ[ℝ] (ℝ × ℝ) :=
    { toFun := fun v => eS.symm (((ρ : ℂ) * Complex.exp ((θ : ℂ) * Complex.I)) * eS v)
      map_add' := fun u v => by simp [map_add, mul_add]
      map_smul' := fun s v => by
        simp only [map_smul, Complex.real_smul, RingHom.id_apply]
        have : ((ρ : ℂ) * Complex.exp ((θ : ℂ) * Complex.I)) * ((s : ℂ) * eS v) =
            (s : ℂ) * (((ρ : ℂ) * Complex.exp ((θ : ℂ) * Complex.I)) * eS v) := by ring
        rw [this, ← Complex.real_smul, map_smul] }
  -- Helper for a probe direction `ei` of unit norm sharing coordinate `j` with `0`
  have hprobe : ∀ (ei : ℝ × ℝ), ‖ei‖ = 1 →
      let q := p + t • ei
      let v := Hinv (rotDil zStar ρ θ (H q)) - p
      ‖v - t • L ei‖ ≤ b * t ^ (1 + α) ∧
      ((ei.2 = 0 → |v.2| ≤ 2 * ε / c) ∧ (ei.1 = 0 → |v.1| ≤ 2 * ε / c)) := by
    intro ei hei q v
    have hq_norm : ‖q - p‖ = t := by
      simp [q, norm_smul, Real.norm_of_nonneg ht_pos.le, hei]
    have hq_mem : q ∈ A ×ˢ B := hBall (by
      rw [Metric.mem_closedBall, dist_eq_norm, hq_norm]; exact ht_le_r)
    have hFq_mem : rotDil zStar ρ θ (H q) ∈ Aset := hInv (H q) (hMap q hq_mem).1
    have hpv_mem : p + v ∈ A ×ˢ B := by
      have : p + v = Hinv (rotDil zStar ρ θ (H q)) := by dsimp [v]; abel
      rw [this]; exact (hMapInv _ hFq_mem).1
    have hHpv : H (p + v) = rotDil zStar ρ θ (H q) := by
      have : p + v = Hinv (rotDil zStar ρ θ (H q)) := by dsimp [v]; abel
      rw [this]; exact (hMapInv _ hFq_mem).2
    have hHpv_sub : H (p + v) - H p =
        ((ρ : ℂ) * Complex.exp ((θ : ℂ) * Complex.I)) * (H q - H p) := by
      rw [hHpv, hp_eq, rotDil_sub_fixed]
    have hv_bound : ‖v‖ ≤ ρ * κ * t := by
      have h1 : c * ‖v‖ ≤ ‖H (p + v) - H p‖ := by
        simpa [add_sub_cancel_left] using (hBiLip (p + v) hpv_mem p hp_mem).1
      have h2 : ‖H (p + v) - H p‖ = ρ * ‖H q - H p‖ := by
        rw [hHpv_sub, norm_mul, norm_rotDil_factor hρ0.le θ]
      have h3 : ‖H q - H p‖ ≤ C * t := by
        have := (hBiLip q hq_mem p hp_mem).2
        rwa [hq_norm] at this
      have h4 : c * ‖v‖ ≤ ρ * C * t := by nlinarith
      have h5 : ρ * C * t = c * (ρ * κ * t) := by dsimp [κ]; field_simp [hc.ne']
      rw [h5] at h4
      exact le_of_mul_le_mul_left h4 hc
    have hv_le_r : ‖v‖ ≤ r := hv_bound.trans hρκt_le_r
    -- Taylor bound on S (v - t • L ei)
    have hSdiff :
        S (v - t • L ei) =
          -(H (p + v) - H p - S v) +
          ((ρ : ℂ) * Complex.exp ((θ : ℂ) * Complex.I)) * (H (p + t • ei) - H p - S (t • ei)) := by
      have hSL : S (t • L ei) = ((ρ : ℂ) * Complex.exp ((θ : ℂ) * Complex.I)) * S (t • ei) := by
        rw [map_smul, map_smul]
        change (t : ℝ) • eS (eS.symm (((ρ : ℂ) * Complex.exp ((θ : ℂ) * Complex.I)) * eS ei)) =
          ((ρ : ℂ) * Complex.exp ((θ : ℂ) * Complex.I)) * ((t : ℝ) • eS ei)
        rw [eS.apply_symm_apply, Complex.real_smul, Complex.real_smul]
        ring
      rw [map_sub, hSL]
      change S v - ((ρ : ℂ) * Complex.exp ((θ : ℂ) * Complex.I)) * S (t • ei) = _
      have hqsub : H (p + v) - H p =
          ((ρ : ℂ) * Complex.exp ((θ : ℂ) * Complex.I)) * (H (p + t • ei) - H p) := hHpv_sub
      rw [hqsub]
      ring
    have hSdiff_norm : ‖S (v - t • L ei)‖ ≤ M * (ρ + (ρ * κ) ^ (1 + α)) * t ^ (1 + α) := by
      rw [hSdiff]
      have ht1 := hTaylor v hv_le_r
      have ht2 := hTaylor (t • ei) (by rw [norm_smul, Real.norm_of_nonneg ht_pos.le, hei, mul_one]; exact ht_le_r)
      have htri := norm_add_le (-(H (p + v) - H p - S v))
        (((ρ : ℂ) * Complex.exp ((θ : ℂ) * Complex.I)) * (H (p + t • ei) - H p - S (t • ei)))
      rw [norm_neg, norm_mul, norm_rotDil_factor hρ0.le θ] at htri
      have htei_norm : ‖t • ei‖ = t := by
        rw [norm_smul, Real.norm_of_nonneg ht_pos.le, hei, mul_one]
      rw [htei_norm] at ht2
      have hv_pow : ‖v‖ ^ (1 + α) ≤ (ρ * κ) ^ (1 + α) * t ^ (1 + α) := by
        rw [← Real.mul_rpow (by positivity) ht_pos.le]
        exact Real.rpow_le_rpow (norm_nonneg v) hv_bound (by linarith)
      have hmul1 : M * ‖v‖ ^ (1 + α) ≤ M * ((ρ * κ) ^ (1 + α) * t ^ (1 + α)) :=
        mul_le_mul_of_nonneg_left hv_pow hM
      have hmul2 : ρ * ‖H (p + t • ei) - H p - S (t • ei)‖ ≤ ρ * (M * t ^ (1 + α)) :=
        mul_le_mul_of_nonneg_left ht2 hρ0.le
      nlinarith
    have hmain : ‖v - t • L ei‖ ≤ b * t ^ (1 + α) := by
      have hsymm := linearEquivOfLowerBound_symm_norm S hc hS_low (S (v - t • L ei))
      have hleft : (linearEquivOfLowerBound S hc hS_low).symm (S (v - t • L ei)) = v - t • L ei :=
        eS.symm_apply_apply _
      rw [hleft] at hsymm
      have hmul := mul_le_mul_of_nonneg_left hSdiff_norm (by positivity : (0 : ℝ) ≤ 1 / c)
      have hrhs : (1 / c) * (M * (ρ + (ρ * κ) ^ (1 + α)) * t ^ (1 + α)) = b * t ^ (1 + α) := by
        dsimp [b]; ring
      linarith
    -- Autonomous product coordinate bound: |v_j| ≤ 2 ε / c when ei_j = 0
    have hGp_err : c * ‖p - (GA p.1, GB p.2)‖ ≤ ε := by
      have h1 := (hBiLip p hp_mem (GA p.1, GB p.2) (hG_maps p hp_mem)).1
      have h2 := hErr p hp_mem
      rw [hp_eq, rotDil_fixed] at h2
      rw [hp_eq] at h1
      linarith
    have hGq_err : c * ‖(p + v) - (GA q.1, GB q.2)‖ ≤ ε := by
      have h1 := (hBiLip (p + v) hpv_mem (GA q.1, GB q.2) (hG_maps q hq_mem)).1
      have h2 := hErr q hq_mem
      rw [hHpv] at h1
      linarith
    refine ⟨hmain, ⟨fun hei2 => ?_, fun hei1 => ?_⟩⟩
    · have hq2 : q.2 = p.2 := by simp [q, hei2]
      have hsplit : v.2 = ((p + v).2 - GB q.2) + (GB p.2 - p.2) := by
        have h1 : (p + v).2 = p.2 + v.2 := rfl
        rw [h1, hq2]; ring
      have htri : |v.2| ≤ |(p + v).2 - GB q.2| + |GB p.2 - p.2| := by
        rw [hsplit]; exact abs_add_le _ _
      have h1 : |(p + v).2 - GB q.2| ≤ ‖(p + v) - (GA q.1, GB q.2)‖ := le_max_right _ _
      have h2 : |GB p.2 - p.2| ≤ ‖p - (GA p.1, GB p.2)‖ := by
        rw [abs_sub_comm]; exact le_max_right _ _
      have hsum : c * |v.2| ≤ 2 * ε := by nlinarith
      have : |v.2| ≤ (2 * ε) / c := (le_div_iff₀ hc).mpr (by linarith)
      exact this
    · have hq1 : q.1 = p.1 := by simp [q, hei1]
      have hsplit : v.1 = ((p + v).1 - GA q.1) + (GA p.1 - p.1) := by
        have h1 : (p + v).1 = p.1 + v.1 := rfl
        rw [h1, hq1]; ring
      have htri : |v.1| ≤ |(p + v).1 - GA q.1| + |GA p.1 - p.1| := by
        rw [hsplit]; exact abs_add_le _ _
      have h1 : |(p + v).1 - GA q.1| ≤ ‖(p + v) - (GA q.1, GB q.2)‖ := le_max_left _ _
      have h2 : |GA p.1 - p.1| ≤ ‖p - (GA p.1, GB p.2)‖ := by
        rw [abs_sub_comm]; exact le_max_left _ _
      have hsum : c * |v.1| ≤ 2 * ε := by nlinarith
      exact (le_div_iff₀ hc).mpr (by linarith)
  -- Pick the off-diagonal coordinate with |(L e_i)_j| ≥ m
  rcases conjugated_rotation_off_diagonal eS hρ0.le θ with h21 | h12
  · have he1 : ‖((1 : ℝ), (0 : ℝ))‖ = 1 := by simp [Prod.norm_def]
    obtain ⟨hvL, hv2, _⟩ := hprobe (1, 0) he1
    have hv2_bound := hv2 rfl
    set v := Hinv (rotDil zStar ρ θ (H (p + t • (1, 0)))) - p
    have hcoord : |v.2 - t * (L (1, 0)).2| ≤ b * t ^ (1 + α) :=
      (le_max_right _ _).trans hvL
    have htri : t * |(L (1, 0)).2| ≤ |v.2| + |v.2 - t * (L (1, 0)).2| := by
      have hsplit : t * (L (1, 0)).2 = v.2 + (-(v.2 - t * (L (1, 0)).2)) := by ring
      have habs : |t * (L (1, 0)).2| = t * |(L (1, 0)).2| := by
        rw [abs_mul, abs_of_pos ht_pos]
      have hle := abs_add_le v.2 (-(v.2 - t * (L (1, 0)).2))
      rw [← hsplit, habs, abs_neg] at hle
      exact hle
    have htm : m * t ≤ t * |(L (1, 0)).2| := by nlinarith
    have hpow_split : t ^ (1 + α) = t * t ^ α := by
      rw [Real.rpow_add ht_pos, Real.rpow_one]
    have hbt_full : b * t ^ (1 + α) ≤ (m / 2) * t := by
      rw [hpow_split]; nlinarith [hbt_le]
    have hfinal : m * t / 2 ≤ 2 * ε / c := by linarith
    have hmul : c * (m * t / 2) ≤ c * (2 * ε / c) := mul_le_mul_of_nonneg_left hfinal hc.le
    have hrhs : c * (2 * ε / c) = 2 * ε := mul_div_cancel₀ _ hc.ne'
    linarith
  · have he2 : ‖((0 : ℝ), (1 : ℝ))‖ = 1 := by simp [Prod.norm_def]
    obtain ⟨hvL, _, hv1⟩ := hprobe (0, 1) he2
    have hv1_bound := hv1 rfl
    set v := Hinv (rotDil zStar ρ θ (H (p + t • (0, 1)))) - p
    have hcoord : |v.1 - t * (L (0, 1)).1| ≤ b * t ^ (1 + α) :=
      (le_max_left _ _).trans hvL
    have htri : t * |(L (0, 1)).1| ≤ |v.1| + |v.1 - t * (L (0, 1)).1| := by
      have hsplit : t * (L (0, 1)).1 = v.1 + (-(v.1 - t * (L (0, 1)).1)) := by ring
      have habs : |t * (L (0, 1)).1| = t * |(L (0, 1)).1| := by
        rw [abs_mul, abs_of_pos ht_pos]
      have hle := abs_add_le v.1 (-(v.1 - t * (L (0, 1)).1))
      rw [← hsplit, habs, abs_neg] at hle
      exact hle
    have htm : m * t ≤ t * |(L (0, 1)).1| := by nlinarith
    have hpow_split : t ^ (1 + α) = t * t ^ α := by
      rw [Real.rpow_add ht_pos, Real.rpow_one]
    have hbt_full : b * t ^ (1 + α) ≤ (m / 2) * t := by
      rw [hpow_split]; nlinarith [hbt_le]
    have hfinal : m * t / 2 ≤ 2 * ε / c := by linarith
    have hmul : c * (m * t / 2) ≤ c * (2 * ε / c) := mul_le_mul_of_nonneg_left hfinal hc.le
    have hrhs : c * (2 * ε / c) = 2 * ε := mul_div_cancel₀ _ hc.ne'
    linarith

/-- Local `C^{1,α}` Hölder bound on `DH` implies the Taylor remainder bound with
`M = M₀ / (1 + α)` via the Fundamental Theorem of Calculus along the segment `[p, p + v]`. -/
theorem taylor_remainder_of_holder_fderiv
    {H : ℝ × ℝ → ℂ} {DH : ℝ × ℝ → (ℝ × ℝ) →L[ℝ] ℂ}
    {p : ℝ × ℝ} {r M₀ α : ℝ} (_hM₀ : 0 ≤ M₀) (hα : 0 < α)
    (hDiff : ∀ y ∈ Metric.closedBall p r, HasFDerivAt H (DH y) y)
    (hHolder : ∀ y ∈ Metric.closedBall p r, ‖DH y - DH p‖ ≤ M₀ * ‖y - p‖ ^ α)
    (v : ℝ × ℝ) (hv : ‖v‖ ≤ r) :
    ‖H (p + v) - H p - DH p v‖ ≤ (M₀ / (1 + α)) * ‖v‖ ^ (1 + α) := by
  let g : ℝ → ℂ := fun s => H (p + s • v) - H p - s • DH p v
  let g' : ℝ → ℂ := fun s => (DH (p + s • v) - DH p) v
  have hseg : ∀ s ∈ Set.uIcc (0 : ℝ) 1, p + s • v ∈ Metric.closedBall p r := by
    intro s hs
    rw [Set.uIcc_of_le zero_le_one] at hs
    rw [Metric.mem_closedBall, dist_eq_norm, add_sub_cancel_left, norm_smul,
      Real.norm_of_nonneg hs.1]
    calc
      s * ‖v‖ ≤ 1 * r := mul_le_mul hs.2 hv (norm_nonneg v) zero_le_one
      _ = r := one_mul r
  have hg_deriv : ∀ s ∈ Set.uIcc (0 : ℝ) 1, HasDerivAt g (g' s) s := by
    intro s hs
    have hline : HasDerivAt (fun t : ℝ => p + t • v) v s := by
      simpa using ((hasDerivAt_id s).smul_const v).const_add p
    have hcomp := (hDiff (p + s • v) (hseg s hs)).comp_hasDerivAt s hline
    have hlin : HasDerivAt (fun t : ℝ => t • DH p v) (DH p v) s := by
      simpa using (hasDerivAt_id s).smul_const (DH p v)
    exact ((hcomp.sub_const (H p)).sub hlin).congr_deriv (by dsimp [g']; simp)
  have hg'_bound : ∀ s ∈ Set.Icc (0 : ℝ) 1,
      ‖g' s‖ ≤ (M₀ * ‖v‖ ^ (1 + α)) * s ^ α := by
    intro s hs
    have hmem : p + s • v ∈ Metric.closedBall p r := hseg s (by rwa [Set.uIcc_of_le zero_le_one])
    calc
      ‖(DH (p + s • v) - DH p) v‖ ≤ ‖DH (p + s • v) - DH p‖ * ‖v‖ :=
        ContinuousLinearMap.le_opNorm _ _
      _ ≤ (M₀ * ‖(p + s • v) - p‖ ^ α) * ‖v‖ :=
        mul_le_mul_of_nonneg_right (hHolder _ hmem) (norm_nonneg v)
      _ = (M₀ * (s * ‖v‖) ^ α) * ‖v‖ := by
        rw [add_sub_cancel_left, norm_smul, Real.norm_of_nonneg hs.1]
      _ = (M₀ * ‖v‖ ^ (1 + α)) * s ^ α := by
        rw [Real.mul_rpow hs.1 (norm_nonneg v), Real.rpow_add' (norm_nonneg v) (by linarith),
          Real.rpow_one]
        ring
  -- Direct fencing theorem requiring ZERO continuity of DH (strictly stronger!):
  let Cval : ℝ := (M₀ / (1 + α)) * ‖v‖ ^ (1 + α)
  let φ : ℝ → ℝ := fun s => Cval * s ^ (1 + α)
  have hφ_deriv : ∀ s ∈ Set.Ico (0 : ℝ) 1,
      HasDerivAt φ ((M₀ * ‖v‖ ^ (1 + α)) * s ^ α) s := by
    intro s _
    have hrp : HasDerivAt (fun t : ℝ => t ^ (1 + α)) ((1 + α) * s ^ (1 + α - 1)) s :=
      Real.hasDerivAt_rpow_const (Or.inr (by linarith : (1 : ℝ) ≤ 1 + α))
    refine (hrp.const_mul Cval).congr_deriv ?_
    have hne : (1 + α) ≠ 0 := by linarith
    dsimp [Cval]
    have hsub : 1 + α - 1 = α := by ring
    rw [hsub]
    field_simp [hne]
  have hg_cont : ContinuousOn g (Set.Icc 0 1) := fun s hs =>
    (hg_deriv s (by rwa [Set.uIcc_of_le zero_le_one])).continuousAt.continuousWithinAt
  have hφ_cont : ContinuousOn φ (Set.Icc 0 1) :=
    continuousOn_const.mul (continuousOn_id.rpow_const fun _ _ => Or.inr (by linarith))
  have hg0 : g 0 = 0 := by simp [g]
  have hg1 : g 1 = H (p + v) - H p - DH p v := by simp [g]
  have hφ0 : φ 0 = 0 := by
    dsimp [φ]
    rw [Real.zero_rpow (by linarith), mul_zero]
  have hφ1 : φ 1 = Cval := by simp [φ]
  have hmv := image_norm_le_of_norm_deriv_right_le_deriv_boundary'
    (f := g) (f' := g') (B := φ) (B' := fun s => (M₀ * ‖v‖ ^ (1 + α)) * s ^ α)
    (a := 0) (b := 1) hg_cont
    (fun s hs => (hg_deriv s (by
      rw [Set.uIcc_of_le zero_le_one]; exact Set.Ico_subset_Icc_self hs)).hasDerivWithinAt)
    (by rw [hg0, hφ0, norm_zero]) hφ_cont
    (fun s hs => (hφ_deriv s hs).hasDerivWithinAt)
    (fun s hs => hg'_bound s (Set.Ico_subset_Icc_self hs))
    (Set.right_mem_Icc.mpr zero_le_one)
  rwa [hg1, hφ1] at hmv

/-- Exact numerical example in `thm:bilipschitz-rotation-iint-margin`:
`ρ = 1/2`, `|sin θ| = 1`, `c = 1`, `C = 2`, `r = 1`, `M = 1/2`, `α = 1` gives
`m = 1/2`, `κ = 2`, `b = 3/4`, `t = 1/3`, and lower bound `c m t / 4 = 1/24`. -/
theorem bilipschitz_rotation_numerical_example :
    let ρ : ℝ := 1 / 2
    let m : ℝ := ρ * 1
    let c : ℝ := 1
    let C : ℝ := 2
    let r : ℝ := 1
    let M : ℝ := 1 / 2
    let α : ℝ := 1
    let κ : ℝ := C / c
    let b : ℝ := (M / c) * (ρ + (ρ * κ) ^ (1 + α))
    let t : ℝ := min (r / max 1 (ρ * κ)) ((m / (2 * b)) ^ (1 / α))
    b = 3 / 4 ∧ t = 1 / 3 ∧ c * m * t / 4 = 1 / 24 := by
  norm_num

/-! ## Section 2: `C^∞` Bump Cutoff and Logarithmic-Spiral Controls -/

/-- Classical flat bump generator `exp(-1/t)` for `t > 0`, `0` for `t ≤ 0`. -/
def expNegInv (t : ℝ) : ℝ :=
  if t ≤ 0 then 0 else Real.exp (-1 / t)

theorem expNegInv_nonneg (t : ℝ) : 0 ≤ expNegInv t := by
  unfold expNegInv
  split_ifs
  · exact le_rfl
  · exact (Real.exp_pos _).le

theorem expNegInv_pos_of_pos {t : ℝ} (ht : 0 < t) : 0 < expNegInv t := by
  have hnot : ¬ t ≤ 0 := not_le.mpr ht
  simp [expNegInv, hnot, Real.exp_pos]

theorem expNegInv_eq_zero_of_nonpos {t : ℝ} (ht : t ≤ 0) : expNegInv t = 0 := by
  simp [expNegInv, ht]

/-- Rapid decay: `(1 / t)^k * exp(-1 / t) → 0` as `t → 0⁺` for every `k : ℕ`. -/
theorem tendsto_inv_pow_mul_expNegInv_zero (k : ℕ) :
    Tendsto (fun t : ℝ => (1 / t) ^ k * Real.exp (-1 / t)) (𝓝[>] 0) (𝓝 0) := by
  have hbound : ∀ t : ℝ, 0 < t →
      ‖(1 / t) ^ k * Real.exp (-1 / t)‖ ≤ ((Nat.factorial (k + 1) : ℝ)) * t := by
    intro t ht
    have hu : 0 < 1 / t := one_div_pos.mpr ht
    have hexp_ge : (1 / t) ^ (k + 1) / (Nat.factorial (k + 1) : ℝ) ≤ Real.exp (1 / t) :=
      Real.pow_div_factorial_le_exp (1 / t) hu.le (k + 1)
    have hfac_pos : (0 : ℝ) < Nat.factorial (k + 1) := Nat.cast_pos.mpr (Nat.factorial_pos _)
    have hexp_inv : Real.exp (-1 / t) = (Real.exp (1 / t))⁻¹ := by
      rw [← Real.exp_neg]; congr 1; ring
    rw [Real.norm_of_nonneg (mul_nonneg (pow_nonneg hu.le k) (Real.exp_pos _).le), hexp_inv]
    have hpos_lhs : 0 < (1 / t) ^ (k + 1) / (Nat.factorial (k + 1) : ℝ) :=
      div_pos (pow_pos hu _) hfac_pos
    have hinv_le : (Real.exp (1 / t))⁻¹ ≤ ((1 / t) ^ (k + 1) / (Nat.factorial (k + 1) : ℝ))⁻¹ :=
      inv_anti₀ hpos_lhs hexp_ge
    calc
      (1 / t) ^ k * (Real.exp (1 / t))⁻¹
          ≤ (1 / t) ^ k * ((1 / t) ^ (k + 1) / (Nat.factorial (k + 1) : ℝ))⁻¹ :=
        mul_le_mul_of_nonneg_left hinv_le (pow_nonneg hu.le k)
      _ = (Nat.factorial (k + 1) : ℝ) * t := by
        rw [inv_div, pow_succ]
        have hne : (1 / t) ^ k ≠ 0 := (pow_pos hu k).ne'
        field_simp [hne, ht.ne']
  refine squeeze_zero_norm' (a := fun t : ℝ => (Nat.factorial (k + 1) : ℝ) * t) ?_ ?_
  · filter_upwards [self_mem_nhdsWithin] with t ht
    exact hbound t ht
  · have ht0 : Tendsto (fun t : ℝ => t) (𝓝[>] 0) (𝓝 0) :=
      tendsto_id.mono_left nhdsWithin_le_nhds
    simpa using (ht0.const_mul (Nat.factorial (k + 1) : ℝ))

/-- Recursive coefficient list for the `n`-th derivative of `exp(-1/t)` as
`P_n(1/t) * exp(-1/t)`: `d/dt [c_k t^{-k} e^{-1/t}] = (c_k t^{-(k+2)} - k c_k t^{-(k+1)}) e^{-1/t}`. -/
def evalList (cs : List ℝ) (u : ℝ) : ℝ :=
  (List.range cs.length).foldl (fun acc i => acc + cs.getD i 0 * u ^ i) 0

/-- Simpler recursive polynomial function `expPoly n u` representing `P_n(u)` together with
its derivative polynomial `expPolyDeriv n u` and degree bound. -/
def expPolyStep (cs : List ℝ) : List ℝ :=
  -- Given c_k u^k, output ∑ (c_k u^{k+2} - k c_k u^{k+1})
  let n := cs.length
  List.ofFn fun (j : Fin (n + 2)) =>
    (if 2 ≤ j.val then cs.getD (j.val - 2) 0 else 0) -
    (if 1 ≤ j.val then ((j.val - 1 : ℕ) : ℝ) * cs.getD (j.val - 1) 0 else 0)

def expPolyCoeffs : ℕ → List ℝ
  | 0 => [1]
  | n + 1 => expPolyStep (expPolyCoeffs n)

def evalCoeffs (cs : List ℝ) (u : ℝ) : ℝ :=
  ∑ j : Fin cs.length, cs[j] * u ^ j.val

theorem hasDerivAt_evalCoeffs_inv_mul_exp (cs : List ℝ) {t : ℝ} (ht : 0 < t) :
    HasDerivAt (fun x : ℝ => evalCoeffs cs (1 / x) * Real.exp (-1 / x))
      (evalCoeffs (expPolyStep cs) (1 / t) * Real.exp (-1 / t)) t := by
  -- Differentiate term by term: d/dx [c_k * x^{-k} * exp(-1/x)]
  have hinv : HasDerivAt (fun x : ℝ => 1 / x) (-(1 / t ^ 2)) t := by
    simpa [one_div] using hasDerivAt_inv ht.ne'
  have hexp : HasDerivAt (fun x : ℝ => Real.exp (-1 / x))
      (Real.exp (-1 / t) * (1 / t ^ 2)) t := by
    have hneg : HasDerivAt (fun x : ℝ => -1 / x) (1 / t ^ 2) t := by
      have hfn : (fun x : ℝ => -1 / x) = (fun x => -(1 / x)) := by funext x; ring
      rw [hfn]
      exact hinv.neg.congr_deriv (by ring)
    exact hneg.exp
  have hsum : HasDerivAt (fun x : ℝ => evalCoeffs cs (1 / x))
      (∑ j : Fin cs.length, cs[j] * ((j.val : ℝ) * (1 / t) ^ (j.val - 1) * (-(1 / t ^ 2)))) t := by
    unfold evalCoeffs
    refine HasDerivAt.fun_sum fun j _ => ?_
    exact (hinv.pow j.val).const_mul cs[j]
  refine (hsum.mul hexp).congr_deriv ?_
  -- Pure algebra: match the coefficient sums of `expPolyStep cs`
  have hmul_assoc :
      (∑ j : Fin cs.length, cs[j] * ((j.val : ℝ) * (1 / t) ^ (j.val - 1) * -(1 / t ^ 2))) *
          Real.exp (-1 / t) +
        evalCoeffs cs (1 / t) * (Real.exp (-1 / t) * (1 / t ^ 2)) =
      ((∑ j : Fin cs.length, cs[j] * ((j.val : ℝ) * (1 / t) ^ (j.val - 1) * -(1 / t ^ 2))) +
        evalCoeffs cs (1 / t) * (1 / t ^ 2)) * Real.exp (-1 / t) := by ring
  rw [hmul_assoc]
  congr 1
  symm
  unfold evalCoeffs expPolyStep
  have hsum_ofFn :
      (∑ j : Fin (List.ofFn (fun (j : Fin (cs.length + 2)) =>
          (if 2 ≤ j.val then cs.getD (j.val - 2) 0 else 0) -
          (if 1 ≤ j.val then ((j.val - 1 : ℕ) : ℝ) * cs.getD (j.val - 1) 0 else 0))).length,
        (List.ofFn (fun (j : Fin (cs.length + 2)) =>
          (if 2 ≤ j.val then cs.getD (j.val - 2) 0 else 0) -
          (if 1 ≤ j.val then ((j.val - 1 : ℕ) : ℝ) * cs.getD (j.val - 1) 0 else 0)))[j] *
          (1 / t) ^ j.val) =
      ∑ j : Fin (cs.length + 2),
        ((if 2 ≤ j.val then cs.getD (j.val - 2) 0 else 0) -
         (if 1 ≤ j.val then ((j.val - 1 : ℕ) : ℝ) * cs.getD (j.val - 1) 0 else 0)) *
          (1 / t) ^ j.val := by
    refine Finset.sum_bij
      (fun j _ => ⟨j.val, Nat.lt_of_lt_of_eq j.isLt List.length_ofFn⟩)
      (fun _ _ => Finset.mem_univ _)
      (fun _ _ _ _ h => Fin.ext (by simpa using congrArg Fin.val h))
      (fun k _ => ⟨⟨k.val, by rw [List.length_ofFn]; exact k.isLt⟩, Finset.mem_univ _, Fin.ext rfl⟩)
      (fun j _ => by simp only [Fin.getElem_fin, List.getElem_ofFn])
  rw [hsum_ofFn]
  have h1 :
      (∑ j : Fin (cs.length + 2),
        ((if 2 ≤ j.val then cs.getD (j.val - 2) 0 else 0) -
         (if 1 ≤ j.val then ((j.val - 1 : ℕ) : ℝ) * cs.getD (j.val - 1) 0 else 0)) *
          (1 / t) ^ j.val) =
      (∑ j : Fin (cs.length + 2),
        (if 2 ≤ j.val then cs.getD (j.val - 2) 0 * (1 / t) ^ j.val else 0)) -
      (∑ j : Fin (cs.length + 2),
        (if 1 ≤ j.val then ((j.val - 1 : ℕ) : ℝ) * cs.getD (j.val - 1) 0 * (1 / t) ^ j.val else 0)) := by
    rw [← Finset.sum_sub_distrib]
    refine Finset.sum_congr rfl fun j _ => ?_
    split_ifs <;> ring
  rw [h1]
  have hA :
      (∑ j : Fin (cs.length + 2),
        (if 2 ≤ j.val then cs.getD (j.val - 2) 0 * (1 / t) ^ j.val else 0)) =
      (∑ j : Fin cs.length, cs[j] * (1 / t) ^ j.val) * (1 / t ^ 2) := by
    rw [Finset.sum_mul, Fin.sum_univ_succ, Fin.sum_univ_succ]
    simp only [Fin.val_zero, Fin.val_succ, show ¬(2 ≤ 0) by decide, show ¬(2 ≤ 1) by decide,
      ↓reduceIte, zero_add]
    refine Finset.sum_congr rfl fun j _ => ?_
    have h2 : 2 ≤ j.val + 2 := by omega
    simp only [h2, ↓reduceIte, List.getD_eq_getElem?_getD]
    have hget : cs[j.val + 2 - 2]?.getD 0 = cs[j] := by
      rw [Nat.add_sub_cancel, List.getElem?_eq_getElem j.isLt, Option.getD_some]; rfl
    rw [hget, pow_succ, pow_succ]
    field_simp [ht.ne']
  have hB :
      (∑ j : Fin (cs.length + 2),
        (if 1 ≤ j.val then ((j.val - 1 : ℕ) : ℝ) * cs.getD (j.val - 1) 0 * (1 / t) ^ j.val else 0)) =
      -(∑ j : Fin cs.length, cs[j] * ((j.val : ℝ) * (1 / t) ^ (j.val - 1) * -(1 / t ^ 2))) := by
    rw [Fin.sum_univ_succ, Fin.sum_univ_castSucc]
    simp only [Fin.val_zero, Fin.val_succ, show ¬(1 ≤ 0) by decide, ↓reduceIte, zero_add]
    have hlast : (if 1 ≤ (Fin.last cs.length).val + 1 then
        (((Fin.last cs.length).val + 1 - 1 : ℕ) : ℝ) *
          cs.getD ((Fin.last cs.length).val + 1 - 1) 0 *
          (1 / t) ^ ((Fin.last cs.length).val + 1) else 0) = 0 := by
      simp [List.getD_eq_getElem?_getD]
    rw [hlast, add_zero, ← Finset.sum_neg_distrib]
    refine Finset.sum_congr rfl fun j _ => ?_
    have h1j : 1 ≤ j.val + 1 := by omega
    simp only [Fin.val_castSucc, h1j, ↓reduceIte, Nat.add_sub_cancel,
      List.getD_eq_getElem?_getD, List.getElem?_eq_getElem j.isLt, Option.getD_some]
    have hget : cs[j.val] = cs[j] := rfl
    rw [hget]
    by_cases hj0 : j.val = 0
    · simp [hj0]
    · obtain ⟨m, hm⟩ := Nat.exists_eq_succ_of_ne_zero hj0
      have hpow : (1 / t) ^ (j.val + 1) = (1 / t) ^ (j.val - 1) * (1 / t ^ 2) := by
        rw [hm, Nat.succ_sub_one, pow_succ, pow_succ]; field_simp [ht.ne']
      rw [hpow]
      ring
  rw [hA, hB]
  ring

theorem tendsto_evalCoeffs_inv_mul_exp_zero (cs : List ℝ) :
    Tendsto (fun t : ℝ => evalCoeffs cs (1 / t) * Real.exp (-1 / t)) (𝓝[>] 0) (𝓝 0) := by
  have heq : (fun t : ℝ => evalCoeffs cs (1 / t) * Real.exp (-1 / t)) =
      fun t => ∑ j : Fin cs.length, cs[j] * ((1 / t) ^ j.val * Real.exp (-1 / t)) := by
    funext t
    unfold evalCoeffs
    rw [Finset.sum_mul]
    refine Finset.sum_congr rfl fun j _ => by ring
  rw [heq]
  have hsum : Tendsto (fun t : ℝ => ∑ j : Fin cs.length,
      cs[j] * ((1 / t) ^ j.val * Real.exp (-1 / t)))
      (𝓝[>] 0) (𝓝 (∑ j : Fin cs.length, cs[j] * (0 : ℝ))) :=
    tendsto_finsetSum _ fun j _ =>
      (tendsto_inv_pow_mul_expNegInv_zero j.val).const_mul cs[j]
  simpa using hsum

/-- `n`-th derivative formula for `expNegInv`. -/
def expNegInvDeriv (n : ℕ) (t : ℝ) : ℝ :=
  if t ≤ 0 then 0 else evalCoeffs (expPolyCoeffs n) (1 / t) * Real.exp (-1 / t)

theorem hasDerivAt_expNegInvDeriv (n : ℕ) (t : ℝ) :
    HasDerivAt (expNegInvDeriv n) (expNegInvDeriv (n + 1) t) t := by
  rcases lt_trichotomy t 0 with ht | rfl | ht
  · -- t < 0: locally identically 0
    have hev : expNegInvDeriv n =ᶠ[𝓝 t] fun _ => 0 := by
      filter_upwards [Iio_mem_nhds ht] with x hx
      simp [expNegInvDeriv, (Set.mem_Iio.mp hx).le]
    have h0 : expNegInvDeriv (n + 1) t = 0 := by simp [expNegInvDeriv, ht.le]
    rw [h0]
    exact (hasDerivAt_const t (0 : ℝ)).congr_of_eventuallyEq hev
  · -- t = 0: both left and right difference quotients tend to 0
    have h0 : expNegInvDeriv (n + 1) 0 = 0 := by simp [expNegInvDeriv]
    rw [h0, hasDerivAt_iff_tendsto_slope]
    have hleft : Tendsto (slope (expNegInvDeriv n) 0) (𝓝[<] 0) (𝓝 0) := by
      refine tendsto_const_nhds.congr' ?_
      filter_upwards [self_mem_nhdsWithin] with x hx
      simp [slope_def_field, expNegInvDeriv, (Set.mem_Iio.mp hx).le]
    have hright : Tendsto (slope (expNegInvDeriv n) 0) (𝓝[>] 0) (𝓝 0) := by
      have hsh := tendsto_evalCoeffs_inv_mul_exp_zero (0 :: expPolyCoeffs n)
      refine hsh.congr' ?_
      filter_upwards [self_mem_nhdsWithin] with x hx
      have hx_pos : 0 < x := Set.mem_Ioi.mp hx
      have hnot : ¬ x ≤ 0 := not_le.mpr hx_pos
      simp only [slope_def_field, expNegInvDeriv, hnot, le_rfl, ↓reduceIte, sub_zero]
      have heval : evalCoeffs (0 :: expPolyCoeffs n) (1 / x) =
          (1 / x) * evalCoeffs (expPolyCoeffs n) (1 / x) := by
        unfold evalCoeffs
        change (∑ j : Fin ((expPolyCoeffs n).length + 1),
          (0 :: expPolyCoeffs n)[j] * (1 / x) ^ j.val) = _
        rw [Fin.sum_univ_succ]
        simp only [Fin.getElem_fin, Fin.val_zero, Fin.val_succ, List.getElem_cons_zero,
          zero_mul, zero_add, List.getElem_cons_succ, Finset.mul_sum]
        refine Finset.sum_congr rfl fun j _ => by rw [pow_succ']; ring
      rw [heval]
      field_simp [hx_pos.ne']
    have hunion : 𝓝[≠] (0 : ℝ) = 𝓝[<] 0 ⊔ 𝓝[>] 0 := by
      rw [← nhdsWithin_union, Set.Iio_union_Ioi]
    rw [hunion]
    exact hleft.sup hright
  · -- t > 0: matches `hasDerivAt_evalCoeffs_inv_mul_exp`
    have hnot : ¬ t ≤ 0 := not_le.mpr ht
    have hev : expNegInvDeriv n =ᶠ[𝓝 t]
        fun x => evalCoeffs (expPolyCoeffs n) (1 / x) * Real.exp (-1 / x) := by
      filter_upwards [Ioi_mem_nhds ht] with x hx
      simp [expNegInvDeriv, not_le.mpr (Set.mem_Ioi.mp hx)]
    have hval : expNegInvDeriv (n + 1) t =
        evalCoeffs (expPolyStep (expPolyCoeffs n)) (1 / t) * Real.exp (-1 / t) := by
      simp [expNegInvDeriv, hnot, expPolyCoeffs]
    rw [hval]
    exact (hasDerivAt_evalCoeffs_inv_mul_exp (expPolyCoeffs n) ht).congr_of_eventuallyEq hev

theorem iteratedDeriv_expNegInv (n : ℕ) :
    iteratedDeriv n expNegInv = expNegInvDeriv n := by
  induction n with
  | zero =>
    funext t
    simp only [iteratedDeriv_zero, expNegInv, expNegInvDeriv, expPolyCoeffs, evalCoeffs]
    split_ifs
    · rfl
    · simp
  | succ k ih =>
    rw [iteratedDeriv_succ, ih]
    funext t
    exact (hasDerivAt_expNegInvDeriv k t).deriv

/-- `expNegInv` is genuinely `C^∞` (`ContDiff ℝ (⊤ : ℕ∞)`) on all of `ℝ`. -/
theorem contDiff_expNegInv : ContDiff ℝ ((⊤ : ℕ∞) : WithTop ℕ∞) expNegInv := by
  rw [contDiff_infty]
  intro n
  exact contDiff_iff_iteratedDeriv.mpr
    ⟨fun k _ => by
      rw [iteratedDeriv_expNegInv]
      exact continuous_iff_continuousAt.mpr fun t =>
        (hasDerivAt_expNegInvDeriv k t).continuousAt,
     fun m _ => by
      rw [iteratedDeriv_expNegInv]
      intro t
      exact (hasDerivAt_expNegInvDeriv m t).differentiableAt⟩

/-- Genuine `C^∞` cutoff `χ : ℝ → ℝ` equal to `0` on `(-∞, 1/2]` and `1` on `[1, ∞)`. -/
def smoothCutoff (s : ℝ) : ℝ :=
  expNegInv (s - 1 / 2) / (expNegInv (s - 1 / 2) + expNegInv (1 - s))

theorem smoothCutoff_denom_pos (s : ℝ) :
    0 < expNegInv (s - 1 / 2) + expNegInv (1 - s) := by
  by_cases h : s ≤ 3 / 4
  · exact add_pos_of_nonneg_of_pos (expNegInv_nonneg _) (expNegInv_pos_of_pos (by linarith))
  · exact add_pos_of_pos_of_nonneg (expNegInv_pos_of_pos (by linarith)) (expNegInv_nonneg _)

theorem smoothCutoff_eq_zero {s : ℝ} (hs : s ≤ 1 / 2) : smoothCutoff s = 0 := by
  unfold smoothCutoff
  rw [expNegInv_eq_zero_of_nonpos (t := s - 1 / 2) (by linarith), zero_div]

theorem smoothCutoff_eq_one {s : ℝ} (hs : 1 ≤ s) : smoothCutoff s = 1 := by
  unfold smoothCutoff
  rw [expNegInv_eq_zero_of_nonpos (t := 1 - s) (by linarith), add_zero]
  exact div_self (expNegInv_pos_of_pos (by linarith)).ne'

theorem smoothCutoff_mem_Icc (s : ℝ) : 0 ≤ smoothCutoff s ∧ smoothCutoff s ≤ 1 := by
  unfold smoothCutoff
  have hden := smoothCutoff_denom_pos s
  constructor
  · exact div_nonneg (expNegInv_nonneg _) hden.le
  · rw [div_le_one hden]
    linarith [expNegInv_nonneg (1 - s)]

theorem contDiff_smoothCutoff : ContDiff ℝ ((⊤ : ℕ∞) : WithTop ℕ∞) smoothCutoff := by
  have h1 : ContDiff ℝ ((⊤ : ℕ∞) : WithTop ℕ∞) (fun s : ℝ => expNegInv (s - 1 / 2)) :=
    contDiff_expNegInv.comp (contDiff_id.sub contDiff_const)
  have h2 : ContDiff ℝ ((⊤ : ℕ∞) : WithTop ℕ∞) (fun s : ℝ => expNegInv (1 - s)) :=
    contDiff_expNegInv.comp (contDiff_const.sub contDiff_id)
  exact h1.div (h1.add h2) fun s => (smoothCutoff_denom_pos s).ne'

theorem exists_smoothCutoff_deriv_bound :
    ∃ Mχ : ℝ, 0 ≤ Mχ ∧ ∀ s : ℝ, |deriv smoothCutoff s| ≤ Mχ := by
  have hcont : Continuous (fun s : ℝ => |deriv smoothCutoff s|) :=
    (contDiff_smoothCutoff.continuous_deriv (by simp)).abs
  obtain ⟨s₀, _, hs₀⟩ := isCompact_Icc.exists_isMaxOn (⟨(1 / 2 : ℝ), by norm_num, by norm_num⟩ :
    (Set.Icc (1 / 2 : ℝ) 1).Nonempty) hcont.continuousOn
  refine ⟨|deriv smoothCutoff s₀|, abs_nonneg _, fun s => ?_⟩
  by_cases h1 : s < 1 / 2
  · have hev : smoothCutoff =ᶠ[𝓝 s] fun _ => 0 := by
      filter_upwards [Iio_mem_nhds h1] with x hx
      exact smoothCutoff_eq_zero hx.le
    rw [hev.deriv_eq, deriv_const, abs_zero]
    exact abs_nonneg _
  · by_cases h2 : 1 < s
    · have hev : smoothCutoff =ᶠ[𝓝 s] fun _ => 1 := by
        filter_upwards [Ioi_mem_nhds h2] with x hx
        exact smoothCutoff_eq_one hx.le
      rw [hev.deriv_eq, deriv_const, abs_zero]
      exact abs_nonneg _
    · exact hs₀ ⟨not_lt.mp h1, not_lt.mp h2⟩

/-! ### Logarithmic-Spiral Chart `H(z) = z exp(i a log |z|)` and Smooth Approximations `H_δ` -/

/-- Exact logarithmic-spiral chart `H_a(z) = z exp(i a log ‖z‖)` (`H_a(0) = 0`). -/
def spiralChart (a : ℝ) (z : ℂ) : ℂ :=
  if z = 0 then 0 else z * Complex.exp (Complex.I * ((a * Real.log ‖z‖ : ℝ) : ℂ))

/-- Canonical identification `ℝ × ℝ → ℂ` via `(s, t) ↦ s + t i`. -/
def ofPair (q : ℝ × ℝ) : ℂ := ⟨q.1, q.2⟩

theorem ofPair_norm_bounds (q₁ q₂ : ℝ × ℝ) :
    ‖q₁ - q₂‖ ≤ ‖ofPair q₁ - ofPair q₂‖ ∧ ‖ofPair q₁ - ofPair q₂‖ ≤ Real.sqrt 2 * ‖q₁ - q₂‖ := by
  have hsub : ofPair q₁ - ofPair q₂ = ⟨q₁.1 - q₂.1, q₁.2 - q₂.2⟩ := rfl
  rw [hsub]
  have hnorm_sq : ‖(⟨q₁.1 - q₂.1, q₁.2 - q₂.2⟩ : ℂ)‖ ^ 2 = (q₁.1 - q₂.1) ^ 2 + (q₁.2 - q₂.2) ^ 2 := by
    rw [Complex.sq_norm, Complex.normSq_apply]
    ring
  have hmax : ‖q₁ - q₂‖ = max |q₁.1 - q₂.1| |q₁.2 - q₂.2| := rfl
  rw [hmax]
  constructor
  · apply max_le
    · have h1 : |q₁.1 - q₂.1| ^ 2 ≤ ‖(⟨q₁.1 - q₂.1, q₁.2 - q₂.2⟩ : ℂ)‖ ^ 2 := by
        rw [sq_abs, hnorm_sq]; linarith [sq_nonneg (q₁.2 - q₂.2)]
      nlinarith [abs_nonneg (q₁.1 - q₂.1), norm_nonneg (⟨q₁.1 - q₂.1, q₁.2 - q₂.2⟩ : ℂ)]
    · have h2 : |q₁.2 - q₂.2| ^ 2 ≤ ‖(⟨q₁.1 - q₂.1, q₁.2 - q₂.2⟩ : ℂ)‖ ^ 2 := by
        rw [sq_abs, hnorm_sq]; linarith [sq_nonneg (q₁.1 - q₂.1)]
      nlinarith [abs_nonneg (q₁.2 - q₂.2), norm_nonneg (⟨q₁.1 - q₂.1, q₁.2 - q₂.2⟩ : ℂ)]
  · set M := max |q₁.1 - q₂.1| |q₁.2 - q₂.2|
    have hM0 : 0 ≤ M := le_max_of_le_left (abs_nonneg _)
    have h1 : (q₁.1 - q₂.1) ^ 2 ≤ M ^ 2 := by
      rw [← sq_abs]; exact pow_le_pow_left₀ (abs_nonneg _) (le_max_left _ _) 2
    have h2 : (q₁.2 - q₂.2) ^ 2 ≤ M ^ 2 := by
      rw [← sq_abs]; exact pow_le_pow_left₀ (abs_nonneg _) (le_max_right _ _) 2
    have hsq : ‖(⟨q₁.1 - q₂.1, q₁.2 - q₂.2⟩ : ℂ)‖ ^ 2 ≤ (Real.sqrt 2 * M) ^ 2 := by
      rw [hnorm_sq, mul_pow, Real.sq_sqrt (by norm_num)]
      nlinarith
    nlinarith [norm_nonneg (⟨q₁.1 - q₂.1, q₁.2 - q₂.2⟩ : ℂ), mul_nonneg (Real.sqrt_nonneg 2) hM0]

theorem spiralChart_norm (a : ℝ) (z : ℂ) : ‖spiralChart a z‖ = ‖z‖ := by
  unfold spiralChart
  split_ifs with hz
  · simp [hz]
  · rw [norm_mul, show Complex.I * ((a * Real.log ‖z‖ : ℝ) : ℂ) =
      ((a * Real.log ‖z‖ : ℝ) : ℂ) * Complex.I by ring,
      Complex.norm_exp_ofReal_mul_I, mul_one]

theorem spiralChart_inv (a : ℝ) (z : ℂ) : spiralChart (-a) (spiralChart a z) = z := by
  by_cases hz : z = 0
  · simp [spiralChart, hz]
  · have hne : z * Complex.exp (Complex.I * ((a * Real.log ‖z‖ : ℝ) : ℂ)) ≠ 0 := by
      intro h0
      have := spiralChart_norm a z
      simp only [spiralChart, hz, ↓reduceIte] at this
      rw [h0, norm_zero] at this
      exact hz (norm_eq_zero.mp this.symm)
    simp only [spiralChart, hz, hne, ↓reduceIte]
    have hnorm : ‖z * Complex.exp (Complex.I * ((a * Real.log ‖z‖ : ℝ) : ℂ))‖ = ‖z‖ := by
      simpa [spiralChart, hz] using spiralChart_norm a z
    rw [hnorm, mul_assoc, ← Complex.exp_add]
    have hzero : Complex.I * ((a * Real.log ‖z‖ : ℝ) : ℂ) +
        Complex.I * ((-a * Real.log ‖z‖ : ℝ) : ℂ) = 0 := by push_cast; ring
    rw [hzero, Complex.exp_zero, mul_one]

/-- Exact conjugacy `H_a(ρ z) = ρ e^{iθ} H_a(z)` for `a = θ / log ρ` (`0 < ρ < 1`). -/
theorem spiralChart_conjugacy {ρ : ℝ} (hρ0 : 0 < ρ) (hρ1 : ρ < 1) (θ : ℝ) (z : ℂ) :
    let a := θ / Real.log ρ
    spiralChart a ((ρ : ℂ) * z) = ((ρ : ℂ) * Complex.exp ((θ : ℂ) * Complex.I)) * spiralChart a z := by
  intro a
  by_cases hz : z = 0
  · simp [spiralChart, hz]
  · have hρz : (ρ : ℂ) * z ≠ 0 := mul_ne_zero (Complex.ofReal_ne_zero.mpr hρ0.ne') hz
    have hlog_ne : Real.log ρ ≠ 0 := (Real.log_neg hρ0 hρ1).ne
    simp only [spiralChart, hz, hρz, ↓reduceIte]
    have hnorm : ‖(ρ : ℂ) * z‖ = ρ * ‖z‖ := by
      rw [norm_mul, Complex.norm_real, Real.norm_of_nonneg hρ0.le]
    rw [hnorm, Real.log_mul hρ0.ne' (norm_ne_zero_iff.mpr hz)]
    have hexp_eq :
        Complex.I * ((a * (Real.log ρ + Real.log ‖z‖) : ℝ) : ℂ) =
          (θ : ℂ) * Complex.I + Complex.I * ((a * Real.log ‖z‖ : ℝ) : ℂ) := by
      have ha : a * Real.log ρ = θ := div_mul_cancel₀ θ hlog_ne
      push_cast
      have h1 : (a : ℂ) * (Real.log ρ : ℂ) = (θ : ℂ) := by exact_mod_cast ha
      linear_combination Complex.I * h1
    rw [hexp_eq, Complex.exp_add]
    ring

/-- General radial-phase Lipschitz lemma: for any radial phase function `φ : ℝ → ℝ` that is
differentiable on `(0, ∞)` with `r |φ'(r)| ≤ K` for all `r > 0`, the radial-rotation map
`z ↦ if z = 0 then 0 else z * exp(i φ(‖z‖))` is globally `(1 + K)`-Lipschitz on `ℂ`. -/
theorem radial_phase_lipschitz {φ : ℝ → ℝ} {K : ℝ} (hK : 0 ≤ K)
    (hDiff : ∀ r : ℝ, 0 < r → DifferentiableAt ℝ φ r)
    (hBound : ∀ r : ℝ, 0 < r → r * |deriv φ r| ≤ K)
    (z₁ z₂ : ℂ) :
    let F : ℂ → ℂ := fun z => if z = 0 then 0 else z * Complex.exp (Complex.I * ((φ ‖z‖ : ℝ) : ℂ))
    ‖F z₁ - F z₂‖ ≤ (1 + K) * ‖z₁ - z₂‖ := by
  intro F
  have hFnorm : ∀ z : ℂ, ‖F z‖ = ‖z‖ := by
    intro z; dsimp [F]; split_ifs with hz
    · simp [hz]
    · rw [norm_mul, show Complex.I * ((φ ‖z‖ : ℝ) : ℂ) = ((φ ‖z‖ : ℝ) : ℂ) * Complex.I by ring,
        Complex.norm_exp_ofReal_mul_I, mul_one]
  -- Case 1: 0 lies on the closed segment [z₁, z₂] ⇒ ‖z₁ - z₂‖ = ‖z₁‖ + ‖z₂‖
  by_cases h0 : ∃ s ∈ Set.Icc (0 : ℝ) 1, z₁ + (s : ℂ) * (z₂ - z₁) = 0
  · rcases h0 with ⟨s, hs, hzs⟩
    have hnorm_add : ‖z₁‖ + ‖z₂‖ = ‖z₁ - z₂‖ := by
      have hz1 : z₁ = -(s : ℂ) * (z₂ - z₁) := by linear_combination hzs
      have hz2 : z₂ = ((1 - s : ℝ) : ℂ) * (z₂ - z₁) := by push_cast; linear_combination hzs
      have hn1 : ‖z₁‖ = s * ‖z₂ - z₁‖ := by
        conv_lhs => rw [hz1]
        rw [norm_mul, norm_neg, Complex.norm_real, Real.norm_of_nonneg hs.1]
      have hn2 : ‖z₂‖ = (1 - s) * ‖z₂ - z₁‖ := by
        conv_lhs => rw [hz2]
        rw [norm_mul, Complex.norm_real, Real.norm_of_nonneg (sub_nonneg.mpr hs.2)]
      rw [hn1, hn2, norm_sub_rev z₁ z₂]
      ring
    calc
      ‖F z₁ - F z₂‖ ≤ ‖F z₁‖ + ‖F z₂‖ := norm_sub_le _ _
      _ = ‖z₁‖ + ‖z₂‖ := by rw [hFnorm, hFnorm]
      _ = ‖z₁ - z₂‖ := hnorm_add
      _ ≤ (1 + K) * ‖z₁ - z₂‖ := by nlinarith [norm_nonneg (z₁ - z₂)]
  · -- Case 2: segment γ(s) = z₁ + s (z₂ - z₁) avoids 0 on [0, 1]
    push Not at h0
    let γ : ℝ → ℂ := fun s => z₁ + (s : ℂ) * (z₂ - z₁)
    let g : ℝ → ℂ := fun s => γ s * Complex.exp (Complex.I * ((φ ‖γ s‖ : ℝ) : ℂ))
    have hγ_ne : ∀ s ∈ Set.Icc (0 : ℝ) 1, γ s ≠ 0 := h0
    have hF_eq_g : F z₁ = g 0 ∧ F z₂ = g 1 := by
      have hz1 : z₁ ≠ 0 := by simpa [γ] using hγ_ne 0 ⟨le_rfl, zero_le_one⟩
      have hz2 : z₂ ≠ 0 := by simpa [γ] using hγ_ne 1 ⟨zero_le_one, le_rfl⟩
      exact ⟨by simp [F, g, γ, hz1], by simp [F, g, γ, hz2]⟩
    -- Compute derivative of g along [0, 1] and bound its norm by (1 + K) ‖z₂ - z₁‖
    have hg_deriv : ∀ s ∈ Set.Icc (0 : ℝ) 1,
        ∃ g' : ℂ, HasDerivAt g g' s ∧ ‖g'‖ ≤ (1 + K) * ‖z₂ - z₁‖ := by
      intro s hs
      have hne : γ s ≠ 0 := hγ_ne s hs
      have hr_pos : 0 < ‖γ s‖ := norm_pos_iff.mpr hne
      have hγ_d : HasDerivAt γ (z₂ - z₁) s := by
        have h1 : HasDerivAt (fun t : ℝ => (t : ℂ)) 1 s := Complex.ofRealCLM.hasDerivAt
        simpa [γ] using (h1.mul_const (z₂ - z₁)).const_add z₁
      let d := z₂ - z₁
      let rdot : ℝ := ((γ s).re * d.re + (γ s).im * d.im) / ‖γ s‖
      have hr_d : HasDerivAt (fun t : ℝ => ‖γ t‖) rdot s := by
        have hre : HasDerivAt (fun t : ℝ => (γ t).re) d.re s := by
          have : (fun t : ℝ => (γ t).re) = fun t => z₁.re + t * d.re := by funext t; simp [γ, d]
          rw [this]; simpa using ((hasDerivAt_id s).mul_const d.re).const_add z₁.re
        have him : HasDerivAt (fun t : ℝ => (γ t).im) d.im s := by
          have : (fun t : ℝ => (γ t).im) = fun t => z₁.im + t * d.im := by funext t; simp [γ, d]
          rw [this]; simpa using ((hasDerivAt_id s).mul_const d.im).const_add z₁.im
        have hsq : HasDerivAt (fun t : ℝ => (γ t).re ^ 2 + (γ t).im ^ 2)
            (2 * (γ s).re * d.re + 2 * (γ s).im * d.im) s := by
          refine ((hre.pow 2).add (him.pow 2)).congr_deriv ?_
          ring
        have hpos_sq : (γ s).re ^ 2 + (γ s).im ^ 2 ≠ 0 := by
          have : (γ s).re ^ 2 + (γ s).im ^ 2 = ‖γ s‖ ^ 2 := by
            rw [Complex.sq_norm, Complex.normSq_apply]; ring
          rw [this]; exact (pow_pos hr_pos 2).ne'
        have hsqrt := hsq.sqrt hpos_sq
        have hfun : (fun t : ℝ => ‖γ t‖) = fun t => Real.sqrt ((γ t).re ^ 2 + (γ t).im ^ 2) := by
          funext t
          have : (γ t).re ^ 2 + (γ t).im ^ 2 = ‖γ t‖ ^ 2 := by
            rw [Complex.sq_norm, Complex.normSq_apply]; ring
          rw [this, Real.sqrt_sq (norm_nonneg _)]
        rw [hfun]
        refine hsqrt.congr_deriv ?_
        have hsq_eq : Real.sqrt ((γ s).re ^ 2 + (γ s).im ^ 2) = ‖γ s‖ := by
          have h : (γ s).re ^ 2 + (γ s).im ^ 2 = ‖γ s‖ ^ 2 := by
            rw [Complex.sq_norm, Complex.normSq_apply]; ring
          rw [h, Real.sqrt_sq (norm_nonneg _)]
        rw [hsq_eq]; dsimp [rdot]; field_simp [hr_pos.ne']
      have hφ_d : HasDerivAt (fun t : ℝ => φ ‖γ t‖) (deriv φ ‖γ s‖ * rdot) s :=
        ((hDiff ‖γ s‖ hr_pos).hasDerivAt).comp s hr_d
      have harg_d : HasDerivAt (fun t : ℝ => Complex.I * ((φ ‖γ t‖ : ℝ) : ℂ))
          (Complex.I * ((deriv φ ‖γ s‖ * rdot : ℝ) : ℂ)) s :=
        hφ_d.ofReal_comp.const_mul Complex.I
      have hexp_d := harg_d.cexp
      have hg_d := hγ_d.mul hexp_d
      refine ⟨_, hg_d, ?_⟩
      have hfac :
          d * Complex.exp (Complex.I * ((φ ‖γ s‖ : ℝ) : ℂ)) +
            γ s * (Complex.exp (Complex.I * ((φ ‖γ s‖ : ℝ) : ℂ)) *
              (Complex.I * ((deriv φ ‖γ s‖ * rdot : ℝ) : ℂ))) =
          (d + γ s * (Complex.I * ((deriv φ ‖γ s‖ * rdot : ℝ) : ℂ))) *
            Complex.exp (Complex.I * ((φ ‖γ s‖ : ℝ) : ℂ)) := by ring
      rw [hfac, norm_mul, show Complex.I * ((φ ‖γ s‖ : ℝ) : ℂ) =
          ((φ ‖γ s‖ : ℝ) : ℂ) * Complex.I by ring,
          Complex.norm_exp_ofReal_mul_I, mul_one]
      have hrdot_le : |rdot| ≤ ‖d‖ := by
        dsimp [rdot]
        rw [abs_div, abs_of_pos hr_pos, div_le_iff₀ hr_pos]
        have hcs : ((γ s).re * d.re + (γ s).im * d.im) ^ 2 ≤
            ((γ s).re ^ 2 + (γ s).im ^ 2) * (d.re ^ 2 + d.im ^ 2) := by
          nlinarith [sq_nonneg ((γ s).re * d.im - (γ s).im * d.re)]
        have h1 : (γ s).re ^ 2 + (γ s).im ^ 2 = ‖γ s‖ ^ 2 := by
          rw [Complex.sq_norm, Complex.normSq_apply]; ring
        have h2 : d.re ^ 2 + d.im ^ 2 = ‖d‖ ^ 2 := by
          rw [Complex.sq_norm, Complex.normSq_apply]; ring
        rw [h1, h2] at hcs
        have hsq : |((γ s).re * d.re + (γ s).im * d.im)| ^ 2 ≤ (‖d‖ * ‖γ s‖) ^ 2 := by
          rw [sq_abs]; nlinarith
        have hnonneg : 0 ≤ ‖d‖ * ‖γ s‖ := mul_nonneg (norm_nonneg d) hr_pos.le
        nlinarith [abs_nonneg ((γ s).re * d.re + (γ s).im * d.im)]
      have hterm2 : ‖γ s * (Complex.I * ((deriv φ ‖γ s‖ * rdot : ℝ) : ℂ))‖ ≤ K * ‖d‖ := by
        rw [norm_mul, norm_mul, Complex.norm_I, one_mul, Complex.norm_real, Real.norm_eq_abs,
          abs_mul]
        calc
          ‖γ s‖ * (|deriv φ ‖γ s‖| * |rdot|) = (‖γ s‖ * |deriv φ ‖γ s‖|) * |rdot| := by ring
          _ ≤ K * ‖d‖ := mul_le_mul (hBound ‖γ s‖ hr_pos) hrdot_le (abs_nonneg _) hK
      have htri := norm_add_le d (γ s * (Complex.I * ((deriv φ ‖γ s‖ * rdot : ℝ) : ℂ)))
      linarith
    have hmv := norm_image_sub_le_of_norm_deriv_le_segment_01'
      (f := g) (f' := deriv g) (C := (1 + K) * ‖z₂ - z₁‖)
      (fun s hs => by
        obtain ⟨g', hd, _⟩ := hg_deriv s hs
        rw [hd.deriv]; exact hd.hasDerivWithinAt)
      (fun s hs => by
        obtain ⟨g', hd, hle⟩ := hg_deriv s (Set.Ico_subset_Icc_self hs)
        rwa [hd.deriv])
    rw [hF_eq_g.1, hF_eq_g.2, norm_sub_rev (g 0) (g 1)]
    simpa [norm_sub_rev z₁ z₂] using hmv

/-- Global `(1 + |a|)`-Lipschitz bound for `spiralChart a` and its inverse `spiralChart (-a)`. -/
theorem spiralChart_lipschitz (a : ℝ) (z₁ z₂ : ℂ) :
    ‖spiralChart a z₁ - spiralChart a z₂‖ ≤ (1 + |a|) * ‖z₁ - z₂‖ := by
  have h := radial_phase_lipschitz (φ := fun r => a * Real.log r) (K := |a|) (abs_nonneg a)
    (fun r hr => (Real.differentiableAt_log hr.ne').const_mul a)
    (fun r hr => by
      have hd : HasDerivAt (fun x => a * Real.log x) (a * r⁻¹) r :=
        (Real.hasDerivAt_log hr.ne').const_mul a
      rw [hd.deriv, abs_mul, abs_inv, abs_of_pos hr]
      have : r * (|a| * r⁻¹) = |a| := by field_simp [hr.ne']
      rw [this])
    z₁ z₂
  exact h

/-- `spiralChart a` is NOT Fréchet differentiable at `0` whenever `a ≠ 0`
(in particular whenever `sin θ ≠ 0`). -/
theorem spiralChart_not_differentiableAt_zero {a : ℝ} (ha : a ≠ 0) :
    ¬ DifferentiableAt ℝ (spiralChart a) 0 := by
  intro hdiff
  obtain ⟨L, hL⟩ := hdiff
  -- Along positive real rays t > 0, (H(t) - 0) / t = exp(i a log t) must tend to L 1
  have htend : Tendsto (fun t : ℝ => t⁻¹ • (spiralChart a (t : ℂ) - spiralChart a 0))
      (𝓝[>] 0) (𝓝 (L 1)) := by
    have hline : HasDerivAt (fun t : ℝ => (t : ℂ)) 1 0 := (hasDerivAt_id (0 : ℝ)).ofReal_comp
    have hcomp := (show HasFDerivAt (spiralChart a) L ((0 : ℝ) : ℂ) by
      simpa using hL).comp_hasDerivAt 0 hline
    simpa [slope_def_module, sub_zero] using hcomp.tendsto_slope_zero_right
  have ha_pos : 0 < |a| := abs_pos.mpr ha
  let tseq : ℕ → ℝ := fun k => Real.exp (-(2 * Real.pi * (k : ℝ)) / |a|)
  let sseq : ℕ → ℝ := fun k => Real.exp (-(Real.pi * (2 * (k : ℝ) + 1)) / |a|)
  have ht_pos : ∀ k, 0 < tseq k := fun k => Real.exp_pos _
  have hs_pos : ∀ k, 0 < sseq k := fun k => Real.exp_pos _
  have ht_tend : Tendsto tseq atTop (𝓝[>] 0) := by
    rw [tendsto_nhdsWithin_iff]
    refine ⟨?_, Eventually.of_forall ht_pos⟩
    have hneg : Tendsto (fun k : ℕ => -(2 * Real.pi * (k : ℝ)) / |a|) atTop atBot := by
      have h1 : Tendsto (fun k : ℕ => (k : ℝ)) atTop atTop := tendsto_natCast_atTop_atTop
      have h2 : Tendsto (fun k : ℕ => ((2 * Real.pi) / |a|) * (k : ℝ)) atTop atTop :=
        h1.const_mul_atTop (div_pos (by positivity) ha_pos)
      have h3 := Filter.tendsto_neg_atTop_atBot.comp h2
      exact h3.congr fun k => by dsimp [Function.comp_def]; ring
    exact Real.tendsto_exp_atBot.comp hneg
  have hs_tend : Tendsto sseq atTop (𝓝[>] 0) := by
    rw [tendsto_nhdsWithin_iff]
    refine ⟨?_, Eventually.of_forall hs_pos⟩
    have hneg : Tendsto (fun k : ℕ => -(Real.pi * (2 * (k : ℝ) + 1)) / |a|) atTop atBot := by
      have h1 : Tendsto (fun k : ℕ => (k : ℝ)) atTop atTop := tendsto_natCast_atTop_atTop
      have h2 : Tendsto (fun k : ℕ => ((2 * Real.pi) / |a|) * (k : ℝ) + Real.pi / |a|) atTop atTop :=
        (h1.const_mul_atTop (div_pos (by positivity) ha_pos)).atTop_add tendsto_const_nhds
      have h3 := Filter.tendsto_neg_atTop_atBot.comp h2
      exact h3.congr fun k => by dsimp [Function.comp_def]; ring
    exact Real.tendsto_exp_atBot.comp hneg
  have ht_val : ∀ k, (tseq k)⁻¹ • (spiralChart a (tseq k : ℂ) - spiralChart a 0) = 1 := by
    intro k
    have hne : (tseq k : ℂ) ≠ 0 := Complex.ofReal_ne_zero.mpr (ht_pos k).ne'
    simp only [spiralChart, ↓reduceIte, hne, sub_zero, Complex.real_smul]
    rw [Complex.norm_real, Real.norm_of_nonneg (ht_pos k).le, Real.log_exp]
    have hinv : (((tseq k)⁻¹ : ℝ) : ℂ) * ((tseq k : ℂ) *
        Complex.exp (Complex.I * ((a * (-(2 * Real.pi * (k : ℝ)) / |a|) : ℝ) : ℂ))) =
        Complex.exp (Complex.I * ((a * (-(2 * Real.pi * (k : ℝ)) / |a|) : ℝ) : ℂ)) := by
      rw [← mul_assoc, ← Complex.ofReal_mul, inv_mul_cancel₀ (ht_pos k).ne',
        Complex.ofReal_one, one_mul]
    rw [hinv]
    by_cases hpos : 0 < a
    · have habs : |a| = a := abs_of_pos hpos
      have harg : Complex.I * ((a * (-(2 * Real.pi * (k : ℝ)) / |a|) : ℝ) : ℂ) =
          ((-k : ℤ) : ℂ) * (2 * Real.pi * Complex.I) := by
        rw [habs]; field_simp [ha]; push_cast; ring
      rw [harg, Complex.exp_int_mul_two_pi_mul_I]
    · have hneg : a < 0 := lt_of_le_of_ne (not_lt.mp hpos) ha
      have habs : |a| = -a := abs_of_neg hneg
      have harg : Complex.I * ((a * (-(2 * Real.pi * (k : ℝ)) / |a|) : ℝ) : ℂ) =
          ((k : ℤ) : ℂ) * (2 * Real.pi * Complex.I) := by
        rw [habs]; field_simp [ha]; push_cast; ring
      rw [harg, Complex.exp_int_mul_two_pi_mul_I]
  have hs_val : ∀ k, (sseq k)⁻¹ • (spiralChart a (sseq k : ℂ) - spiralChart a 0) = -1 := by
    intro k
    have hne : (sseq k : ℂ) ≠ 0 := Complex.ofReal_ne_zero.mpr (hs_pos k).ne'
    simp only [spiralChart, ↓reduceIte, hne, sub_zero, Complex.real_smul]
    rw [Complex.norm_real, Real.norm_of_nonneg (hs_pos k).le, Real.log_exp]
    have hinv : (((sseq k)⁻¹ : ℝ) : ℂ) * ((sseq k : ℂ) *
        Complex.exp (Complex.I * ((a * (-(Real.pi * (2 * (k : ℝ) + 1)) / |a|) : ℝ) : ℂ))) =
        Complex.exp (Complex.I * ((a * (-(Real.pi * (2 * (k : ℝ) + 1)) / |a|) : ℝ) : ℂ)) := by
      rw [← mul_assoc, ← Complex.ofReal_mul, inv_mul_cancel₀ (hs_pos k).ne',
        Complex.ofReal_one, one_mul]
    rw [hinv]
    by_cases hpos : 0 < a
    · have habs : |a| = a := abs_of_pos hpos
      have harg : Complex.I * ((a * (-(Real.pi * (2 * (k : ℝ) + 1)) / |a|) : ℝ) : ℂ) =
          ((-k : ℤ) : ℂ) * (2 * Real.pi * Complex.I) - Real.pi * Complex.I := by
        rw [habs]; field_simp [ha]; push_cast; ring
      rw [harg, Complex.exp_sub, Complex.exp_int_mul_two_pi_mul_I, Complex.exp_pi_mul_I]
      norm_num
    · have hneg : a < 0 := lt_of_le_of_ne (not_lt.mp hpos) ha
      have habs : |a| = -a := abs_of_neg hneg
      have harg : Complex.I * ((a * (-(Real.pi * (2 * (k : ℝ) + 1)) / |a|) : ℝ) : ℂ) =
          ((k : ℤ) : ℂ) * (2 * Real.pi * Complex.I) + Real.pi * Complex.I := by
        rw [habs]; field_simp [ha]; push_cast; ring
      rw [harg, Complex.exp_add, Complex.exp_int_mul_two_pi_mul_I, Complex.exp_pi_mul_I]
      norm_num
  have hL1 : L 1 = 1 :=
    tendsto_nhds_unique (htend.comp ht_tend)
      ((tendsto_const_nhds (x := (1 : ℂ))).congr fun k => (ht_val k).symm)
  have hLm1 : L 1 = -1 :=
    tendsto_nhds_unique (htend.comp hs_tend)
      ((tendsto_const_nhds (x := (-1 : ℂ))).congr fun k => (hs_val k).symm)
  have : (1 : ℂ) = -1 := hL1.symm.trans hLm1
  norm_num at this

/-- Smooth radial logarithm `ℓ_δ(r) = log δ + χ(r / δ) * log (r / δ)` (constant `log δ` for
`r ≤ δ / 2`, equal to `log r` for `r ≥ δ`). -/
def smoothLog (δ r : ℝ) : ℝ :=
  Real.log δ + smoothCutoff (r / δ) * Real.log (r / δ)

/-- Smooth spiral approximation chart `H_{a, δ}(z) = z exp(i a ℓ_δ(‖z‖))`. -/
def smoothSpiralChart (a δ : ℝ) (z : ℂ) : ℂ :=
  z * Complex.exp (Complex.I * ((a * smoothLog δ ‖z‖ : ℝ) : ℂ))

theorem smoothSpiralChart_norm (a δ : ℝ) (z : ℂ) : ‖smoothSpiralChart a δ z‖ = ‖z‖ := by
  unfold smoothSpiralChart
  rw [norm_mul, show Complex.I * ((a * smoothLog δ ‖z‖ : ℝ) : ℂ) =
    ((a * smoothLog δ ‖z‖ : ℝ) : ℂ) * Complex.I by ring,
    Complex.norm_exp_ofReal_mul_I, mul_one]

theorem smoothSpiralChart_inv (a δ : ℝ) (z : ℂ) :
    smoothSpiralChart (-a) δ (smoothSpiralChart a δ z) = z := by
  unfold smoothSpiralChart
  have hnorm : ‖z * Complex.exp (Complex.I * ((a * smoothLog δ ‖z‖ : ℝ) : ℂ))‖ = ‖z‖ :=
    smoothSpiralChart_norm a δ z
  rw [hnorm, mul_assoc, ← Complex.exp_add]
  have hzero : Complex.I * ((a * smoothLog δ ‖z‖ : ℝ) : ℂ) +
      Complex.I * ((-a * smoothLog δ ‖z‖ : ℝ) : ℂ) = 0 := by push_cast; ring
  rw [hzero, Complex.exp_zero, mul_one]

theorem smoothSpiralChart_eq_spiralChart_of_ge (a : ℝ) {δ : ℝ} (hδ : 0 < δ) {z : ℂ}
    (hz : δ ≤ ‖z‖) :
    smoothSpiralChart a δ z = spiralChart a z := by
  have hz_ne : z ≠ 0 := norm_ne_zero_iff.mp (lt_of_lt_of_le hδ hz).ne'
  have hge1 : 1 ≤ ‖z‖ / δ := (one_le_div hδ).mpr hz
  have hlog : smoothLog δ ‖z‖ = Real.log ‖z‖ := by
    unfold smoothLog
    rw [smoothCutoff_eq_one hge1, one_mul, Real.log_div (lt_of_lt_of_le hδ hz).ne' hδ.ne']
    ring
  simp [smoothSpiralChart, spiralChart, hz_ne, hlog]

/-- `smoothSpiralChart a δ` (and hence its inverse `smoothSpiralChart (-a) δ`) is `C^∞` on `ℂ`. -/
theorem contDiff_smoothSpiralChart (a : ℝ) {δ : ℝ} (hδ : 0 < δ) :
    ContDiff ℝ ((⊤ : ℕ∞) : WithTop ℕ∞) (smoothSpiralChart a δ) := by
  rw [contDiff_iff_contDiffAt]
  intro z₀
  by_cases hz : ‖z₀‖ < δ / 2
  · have hev : smoothSpiralChart a δ =ᶠ[𝓝 z₀]
        fun z : ℂ => z * Complex.exp (Complex.I * ((a * Real.log δ : ℝ) : ℂ)) := by
      have hopen : IsOpen {z : ℂ | ‖z‖ < δ / 2} := isOpen_lt continuous_norm continuous_const
      filter_upwards [hopen.mem_nhds hz] with z hzn
      have hle : ‖z‖ / δ ≤ 1 / 2 := (div_le_iff₀ hδ).mpr (by linarith)
      simp [smoothSpiralChart, smoothLog, smoothCutoff_eq_zero hle]
    exact (contDiffAt_id.mul contDiffAt_const).congr_of_eventuallyEq hev
  · have hz_pos : 0 < ‖z₀‖ := lt_of_lt_of_le (by linarith) (not_lt.mp hz)
    have hnorm_sm : ContDiffAt ℝ ((⊤ : ℕ∞) : WithTop ℕ∞) (fun z : ℂ => ‖z‖) z₀ := by
      have hsq : ContDiffAt ℝ ((⊤ : ℕ∞) : WithTop ℕ∞) (fun z : ℂ => z.re ^ 2 + z.im ^ 2) z₀ :=
        ((Complex.reCLM.contDiff.contDiffAt.pow 2).add (Complex.imCLM.contDiff.contDiffAt.pow 2))
      have hne : z₀.re ^ 2 + z₀.im ^ 2 ≠ 0 := by
        have : z₀.re ^ 2 + z₀.im ^ 2 = ‖z₀‖ ^ 2 := by rw [Complex.sq_norm, Complex.normSq_apply]; ring
        rw [this]; exact (pow_pos hz_pos 2).ne'
      have hsqrt := (Real.contDiffAt_sqrt hne).comp z₀ hsq
      refine hsqrt.congr_of_eventuallyEq (Eventually.of_forall fun z => ?_)
      have : z.re ^ 2 + z.im ^ 2 = ‖z‖ ^ 2 := by rw [Complex.sq_norm, Complex.normSq_apply]; ring
      simp [this, Real.sqrt_sq (norm_nonneg z)]
    have hdiv_sm : ContDiffAt ℝ ((⊤ : ℕ∞) : WithTop ℕ∞) (fun z : ℂ => ‖z‖ / δ) z₀ :=
      hnorm_sm.div_const δ
    have hchi_sm : ContDiffAt ℝ ((⊤ : ℕ∞) : WithTop ℕ∞) (fun z : ℂ => smoothCutoff (‖z‖ / δ)) z₀ :=
      contDiff_smoothCutoff.contDiffAt.comp z₀ hdiv_sm
    have hlog_sm : ContDiffAt ℝ ((⊤ : ℕ∞) : WithTop ℕ∞) (fun z : ℂ => Real.log (‖z‖ / δ)) z₀ := by
      have h1 : ContDiffAt ℝ ((⊤ : ℕ∞) : WithTop ℕ∞) Real.log (‖z₀‖ / δ) :=
        Real.contDiffAt_log.mpr (div_pos hz_pos hδ).ne'
      exact h1.comp z₀ hdiv_sm
    have hℓ_sm : ContDiffAt ℝ ((⊤ : ℕ∞) : WithTop ℕ∞) (fun z : ℂ => smoothLog δ ‖z‖) z₀ :=
      contDiffAt_const.add (hchi_sm.mul hlog_sm)
    have harg_sm : ContDiffAt ℝ ((⊤ : ℕ∞) : WithTop ℕ∞)
        (fun z : ℂ => Complex.I * ((a * smoothLog δ ‖z‖ : ℝ) : ℂ)) z₀ :=
      contDiffAt_const.mul (Complex.ofRealCLM.contDiff.contDiffAt.comp z₀ (contDiffAt_const.mul hℓ_sm))
    exact contDiffAt_id.mul harg_sm.cexp

/-- Uniform derivative bound `r * |(smoothLog δ)' r| ≤ 1 + Mχ * log 2` independent of `δ > 0`. -/
theorem smoothLog_radial_deriv_bound {Mχ : ℝ} (hMχ0 : 0 ≤ Mχ)
    (hMχ : ∀ s : ℝ, |deriv smoothCutoff s| ≤ Mχ)
    {δ : ℝ} (hδ : 0 < δ) {r : ℝ} (hr : 0 < r) :
    DifferentiableAt ℝ (smoothLog δ) r ∧
    r * |deriv (smoothLog δ) r| ≤ 1 + Mχ * Real.log 2 := by
  have hd_div : HasDerivAt (fun x : ℝ => x / δ) (1 / δ) r := by
    simpa using (hasDerivAt_id r).div_const δ
  have hd_chi : HasDerivAt (fun x : ℝ => smoothCutoff (x / δ))
      (deriv smoothCutoff (r / δ) * (1 / δ)) r := by
    simpa [Function.comp_def] using
      ((contDiff_smoothCutoff.differentiable (by simp) (r / δ)).hasDerivAt).comp r hd_div
  have hd_log : HasDerivAt (fun x : ℝ => Real.log (x / δ)) (1 / r) r := by
    have h1 : HasDerivAt (fun x : ℝ => Real.log (x / δ)) ((r / δ)⁻¹ * (1 / δ)) r := by
      simpa [Function.comp_def] using (Real.hasDerivAt_log (div_pos hr hδ).ne').comp r hd_div
    refine h1.congr_deriv ?_
    field_simp [hr.ne', hδ.ne']
  have hd_full : HasDerivAt (smoothLog δ)
      (deriv smoothCutoff (r / δ) * (1 / δ) * Real.log (r / δ) +
        smoothCutoff (r / δ) * (1 / r)) r :=
    (hd_chi.mul hd_log).const_add (Real.log δ)
  refine ⟨hd_full.differentiableAt, ?_⟩
  rw [hd_full.deriv]
  set u := r / δ
  have hu_pos : 0 < u := div_pos hr hδ
  have hident : r * (deriv smoothCutoff u * (1 / δ) * Real.log u + smoothCutoff u * (1 / r)) =
      u * deriv smoothCutoff u * Real.log u + smoothCutoff u := by
    dsimp [u]; field_simp [hr.ne', hδ.ne']
  have hchi_le : |smoothCutoff u| ≤ 1 := by
    obtain ⟨h0, h1⟩ := smoothCutoff_mem_Icc u
    rwa [abs_of_nonneg h0]
  have h1st : |u * deriv smoothCutoff u * Real.log u| ≤ Mχ * Real.log 2 := by
    by_cases hlt : u < 1 / 2
    · have hev : smoothCutoff =ᶠ[𝓝 u] fun _ => 0 := by
        filter_upwards [Iio_mem_nhds hlt] with x hx; exact smoothCutoff_eq_zero hx.le
      rw [hev.deriv_eq, deriv_const]
      simp only [mul_zero, zero_mul, abs_zero]
      exact mul_nonneg hMχ0 (Real.log_nonneg (by norm_num))
    · by_cases hgt : 1 < u
      · have hev : smoothCutoff =ᶠ[𝓝 u] fun _ => 1 := by
          filter_upwards [Ioi_mem_nhds hgt] with x hx; exact smoothCutoff_eq_one hx.le
        rw [hev.deriv_eq, deriv_const]
        simp only [mul_zero, zero_mul, abs_zero]
        exact mul_nonneg hMχ0 (Real.log_nonneg (by norm_num))
      · have hu_lo : 1 / 2 ≤ u := not_lt.mp hlt
        have hu_hi : u ≤ 1 := not_lt.mp hgt
        have hlog_le : |Real.log u| ≤ Real.log 2 := by
          have hlog_nonpos : Real.log u ≤ 0 := Real.log_nonpos hu_pos.le hu_hi
          rw [abs_of_nonpos hlog_nonpos]
          have h1 : Real.log (1 / 2 : ℝ) ≤ Real.log u := Real.log_le_log (by norm_num) hu_lo
          have h2 : Real.log (1 / 2 : ℝ) = -Real.log 2 := by rw [one_div, Real.log_inv]
          linarith
        rw [abs_mul, abs_mul, abs_of_pos hu_pos]
        calc
          u * |deriv smoothCutoff u| * |Real.log u|
              ≤ 1 * Mχ * Real.log 2 := by
                have h12 : u * |deriv smoothCutoff u| ≤ 1 * Mχ :=
                  mul_le_mul hu_hi (hMχ u) (abs_nonneg _) zero_le_one
                exact mul_le_mul h12 hlog_le (abs_nonneg _) (by linarith)
          _ = Mχ * Real.log 2 := by ring
  calc
    r * |deriv smoothCutoff u * (1 / δ) * Real.log u + smoothCutoff u * (1 / r)|
        = |r * (deriv smoothCutoff u * (1 / δ) * Real.log u + smoothCutoff u * (1 / r))| := by
          rw [abs_mul, abs_of_pos hr]
    _ = |u * deriv smoothCutoff u * Real.log u + smoothCutoff u| := by rw [hident]
    _ ≤ |u * deriv smoothCutoff u * Real.log u| + |smoothCutoff u| := abs_add_le _ _
    _ ≤ 1 + Mχ * Real.log 2 := by linarith

/-- Uniform bi-Lipschitz bound for `smoothSpiralChart a δ` and its inverse `smoothSpiralChart (-a) δ`,
with constant `1 + |a| * (1 + Mχ * log 2)` INDEPENDENT of `δ > 0`. -/
theorem smoothSpiralChart_uniform_lipschitz {Mχ : ℝ} (hMχ0 : 0 ≤ Mχ)
    (hMχ : ∀ s : ℝ, |deriv smoothCutoff s| ≤ Mχ)
    (a : ℝ) {δ : ℝ} (hδ : 0 < δ) (z₁ z₂ : ℂ) :
    ‖smoothSpiralChart a δ z₁ - smoothSpiralChart a δ z₂‖ ≤
      (1 + |a| * (1 + Mχ * Real.log 2)) * ‖z₁ - z₂‖ := by
  have hK0 : 0 ≤ |a| * (1 + Mχ * Real.log 2) :=
    mul_nonneg (abs_nonneg a) (by linarith [mul_nonneg hMχ0 (Real.log_nonneg (by norm_num : (1 : ℝ) ≤ 2))])
  have h := radial_phase_lipschitz (φ := fun r => a * smoothLog δ r)
    (K := |a| * (1 + Mχ * Real.log 2)) hK0
    (fun r hr => (smoothLog_radial_deriv_bound hMχ0 hMχ hδ hr).1.const_mul a)
    (fun r hr => by
      obtain ⟨hd, hle⟩ := smoothLog_radial_deriv_bound hMχ0 hMχ hδ hr
      have hcm : HasDerivAt (fun x => a * smoothLog δ x) (a * deriv (smoothLog δ) r) r :=
        hd.hasDerivAt.const_mul a
      rw [hcm.deriv, abs_mul]
      calc
        r * (|a| * |deriv (smoothLog δ) r|) = |a| * (r * |deriv (smoothLog δ) r|) := by ring
        _ ≤ |a| * (1 + Mχ * Real.log 2) := mul_le_mul_of_nonneg_left hle (abs_nonneg a))
    z₁ z₂
  have hEq : ∀ z : ℂ,
      (if z = 0 then (0 : ℂ) else z * Complex.exp (Complex.I * ((a * smoothLog δ ‖z‖ : ℝ) : ℂ))) =
        smoothSpiralChart a δ z := by
    intro z; unfold smoothSpiralChart; split_ifs with hz <;> simp [hz]
  simpa only [hEq] using h

/-- `paper5:proposition:prop-bilipschitz-rotation-spiral-control` (complete proposition):
1. Exact bi-Lipschitz logarithmic-spiral chart `H = spiralChart a` (`a = θ / log ρ`) on the
   compact invariant support `Aset = H(ofPair '' [-1,1]²)` containing the closed unit disk `B_1(0)`,
   achieving exact autonomous product `F(H(q)) = H(ρ q)` with bi-Lipschitz distortion and
   non-differentiability at `0` when `sin θ ≠ 0`.
2. Family of genuine `C^∞` charts `H_δ = smoothSpiralChart a δ` (`0 < δ < 1`) with `C^∞` inverses,
   uniformly bounded bi-Lipschitz constants independent of `δ`, mapping `[-1,1]²` onto the EXACT
   same compact invariant support `Aset`, with one-step error `≤ 2 δ` and uniform history error
   `‖F^[n] (H_δ q) - H_δ (ρ^n q)‖ ≤ 2 δ / (1 - ρ)` for all `n : ℕ` and all `q ∈ [-1, 1]²`.
3. When `sin θ = 0`, exact smooth coordinate product on the ordinary square `[-1, 1]²`. -/
theorem bilipschitz_rotation_spiral_control
    {ρ : ℝ} (hρ0 : 0 < ρ) (hρ1 : ρ < 1) (θ : ℝ) :
    let a : ℝ := θ / Real.log ρ
    let F : ℂ → ℂ := rotDil 0 ρ θ
    let sq : Set (ℝ × ℝ) := Set.Icc (-1 : ℝ) 1 ×ˢ Set.Icc (-1 : ℝ) 1
    let Aset : Set ℂ := (fun q => spiralChart a (ofPair q)) '' sq
    -- (1) Exact bi-Lipschitz chart on compact invariant support containing closedBall 0 1
    IsCompact Aset ∧
    Metric.closedBall (0 : ℂ) 1 ⊆ Aset ∧
    (∀ z ∈ Aset, F z ∈ Aset) ∧
    (∀ q : ℝ × ℝ, F (spiralChart a (ofPair q)) = spiralChart a (ofPair (ρ * q.1, ρ * q.2))) ∧
    (∀ q₁ q₂ : ℝ × ℝ,
      (1 / (1 + |a|)) * ‖q₁ - q₂‖ ≤ ‖spiralChart a (ofPair q₁) - spiralChart a (ofPair q₂)‖ ∧
      ‖spiralChart a (ofPair q₁) - spiralChart a (ofPair q₂)‖ ≤
        ((1 + |a|) * Real.sqrt 2) * ‖q₁ - q₂‖) ∧
    -- (2) C^∞ charts H_δ with uniform bi-Lipschitz constant, same support Aset, error ≤ 2δ/(1-ρ)
    (∃ L_unif : ℝ, 0 < L_unif ∧ ∀ δ : ℝ, 0 < δ → δ < 1 →
      ContDiff ℝ ((⊤ : ℕ∞) : WithTop ℕ∞) (smoothSpiralChart a δ) ∧
      ContDiff ℝ ((⊤ : ℕ∞) : WithTop ℕ∞) (smoothSpiralChart (-a) δ) ∧
      ((fun q => smoothSpiralChart a δ (ofPair q)) '' sq = Aset) ∧
      (∀ q₁ q₂ : ℝ × ℝ,
        (1 / L_unif) * ‖q₁ - q₂‖ ≤
          ‖smoothSpiralChart a δ (ofPair q₁) - smoothSpiralChart a δ (ofPair q₂)‖ ∧
        ‖smoothSpiralChart a δ (ofPair q₁) - smoothSpiralChart a δ (ofPair q₂)‖ ≤
          (L_unif * Real.sqrt 2) * ‖q₁ - q₂‖) ∧
      (∀ q : ℝ × ℝ,
        ‖F (smoothSpiralChart a δ (ofPair q)) - smoothSpiralChart a δ (ofPair (ρ * q.1, ρ * q.2))‖ ≤
          2 * δ) ∧
      (∀ (n : ℕ) (q : ℝ × ℝ),
        ‖F^[n] (smoothSpiralChart a δ (ofPair q)) -
          smoothSpiralChart a δ (ofPair (ρ ^ n * q.1, ρ ^ n * q.2))‖ ≤
          2 * δ / (1 - ρ))) ∧
    -- (3) Exact smooth coordinate product on [-1,1]² when sin θ = 0
    (Real.sin θ = 0 → ∀ q : ℝ × ℝ,
      F (ofPair q) = ofPair ((ρ * Real.cos θ) * q.1, (ρ * Real.cos θ) * q.2)) := by
  intro a F sq Aset
  have h1a_pos : 0 < 1 + |a| := by linarith [abs_nonneg a]
  have hofPair_smul : ∀ (r : ℝ) (q : ℝ × ℝ), ofPair (r * q.1, r * q.2) = (r : ℂ) * ofPair q := by
    intro r q; apply Complex.ext <;> simp [ofPair]
  have hF_eq : ∀ z : ℂ, F z = ((ρ : ℂ) * Complex.exp ((θ : ℂ) * Complex.I)) * z := by
    intro z; simp [F, rotDil]
  have hconj : ∀ q : ℝ × ℝ,
      F (spiralChart a (ofPair q)) = spiralChart a (ofPair (ρ * q.1, ρ * q.2)) := by
    intro q
    rw [hF_eq, hofPair_smul, spiralChart_conjugacy hρ0 hρ1 θ (ofPair q)]
  -- Compactness of Aset
  have hsq_comp : IsCompact sq := isCompact_Icc.prod isCompact_Icc
  have hH_cont : Continuous (fun q : ℝ × ℝ => spiralChart a (ofPair q)) := by
    rw [Metric.continuous_iff]
    intro q ε hε
    refine ⟨ε / ((1 + |a|) * Real.sqrt 2), by positivity, fun q' hq' => ?_⟩
    rw [dist_eq_norm] at hq' ⊢
    have h1 := spiralChart_lipschitz a (ofPair q') (ofPair q)
    have h2 := (ofPair_norm_bounds q' q).2
    have hmul : (1 + |a|) * ‖ofPair q' - ofPair q‖ ≤ ((1 + |a|) * Real.sqrt 2) * ‖q' - q‖ := by
      have := mul_le_mul_of_nonneg_left h2 h1a_pos.le; linarith
    have h3 : ((1 + |a|) * Real.sqrt 2) * ‖q' - q‖ < ε := by
      have hpos : 0 < (1 + |a|) * Real.sqrt 2 := by positivity
      exact (lt_div_iff₀' hpos).mp hq'
    linarith
  have hA_comp : IsCompact Aset := hsq_comp.image hH_cont
  -- Unit disk inclusion
  have hDisk : Metric.closedBall (0 : ℂ) 1 ⊆ Aset := by
    intro z hz
    rw [Metric.mem_closedBall, dist_zero_right] at hz
    let w := spiralChart (-a) z
    have hw_norm : ‖w‖ ≤ 1 := by simpa [w, spiralChart_norm] using hz
    let q : ℝ × ℝ := (w.re, w.im)
    have hq_sq : q ∈ sq := by
      have hre : |w.re| ≤ 1 := (Complex.abs_re_le_norm w).trans hw_norm
      have him : |w.im| ≤ 1 := (Complex.abs_im_le_norm w).trans hw_norm
      exact ⟨abs_le.mp hre, abs_le.mp him⟩
    refine ⟨q, hq_sq, ?_⟩
    dsimp only
    have hof : ofPair q = w := by apply Complex.ext <;> rfl
    rw [hof]
    simpa [w] using spiralChart_inv (-a) z
  -- Invariance of Aset under F
  have hInv : ∀ z ∈ Aset, F z ∈ Aset := by
    rintro z ⟨q, hq, rfl⟩
    rw [hconj q]
    refine ⟨(ρ * q.1, ρ * q.2), ?_, rfl⟩
    constructor
    · exact ⟨by nlinarith [hq.1.1], by nlinarith [hq.1.2]⟩
    · exact ⟨by nlinarith [hq.2.1], by nlinarith [hq.2.2]⟩
  -- Bi-Lipschitz bounds for spiralChart a ∘ ofPair
  have hBiLip : ∀ q₁ q₂ : ℝ × ℝ,
      (1 / (1 + |a|)) * ‖q₁ - q₂‖ ≤ ‖spiralChart a (ofPair q₁) - spiralChart a (ofPair q₂)‖ ∧
      ‖spiralChart a (ofPair q₁) - spiralChart a (ofPair q₂)‖ ≤
        ((1 + |a|) * Real.sqrt 2) * ‖q₁ - q₂‖ := by
    intro q₁ q₂
    constructor
    · have hinv := spiralChart_lipschitz (-a) (spiralChart a (ofPair q₁)) (spiralChart a (ofPair q₂))
      rw [spiralChart_inv, spiralChart_inv, abs_neg] at hinv
      have hlow := (ofPair_norm_bounds q₁ q₂).1
      have h1 : ‖q₁ - q₂‖ ≤ (1 + |a|) * ‖spiralChart a (ofPair q₁) - spiralChart a (ofPair q₂)‖ :=
        hlow.trans hinv
      have h2 := mul_le_mul_of_nonneg_left h1 (by positivity : (0 : ℝ) ≤ 1 / (1 + |a|))
      have hcancel : (1 / (1 + |a|)) * ((1 + |a|) *
          ‖spiralChart a (ofPair q₁) - spiralChart a (ofPair q₂)‖) =
          ‖spiralChart a (ofPair q₁) - spiralChart a (ofPair q₂)‖ := by
        field_simp [h1a_pos.ne']
      linarith
    · have hup := spiralChart_lipschitz a (ofPair q₁) (ofPair q₂)
      have h2 := (ofPair_norm_bounds q₁ q₂).2
      have := mul_le_mul_of_nonneg_left h2 h1a_pos.le
      linarith
  -- Smooth approximation family
  obtain ⟨Mχ, hMχ0, hMχ⟩ := exists_smoothCutoff_deriv_bound
  let L_unif : ℝ := 1 + |a| * (1 + Mχ * Real.log 2)
  have hL_pos : 0 < L_unif := by
    have : 0 ≤ Mχ * Real.log 2 := mul_nonneg hMχ0 (Real.log_nonneg (by norm_num))
    dsimp [L_unif]; nlinarith [abs_nonneg a]
  have hSmooth : ∀ δ : ℝ, 0 < δ → δ < 1 →
      ContDiff ℝ ((⊤ : ℕ∞) : WithTop ℕ∞) (smoothSpiralChart a δ) ∧
      ContDiff ℝ ((⊤ : ℕ∞) : WithTop ℕ∞) (smoothSpiralChart (-a) δ) ∧
      ((fun q => smoothSpiralChart a δ (ofPair q)) '' sq = Aset) ∧
      (∀ q₁ q₂ : ℝ × ℝ,
        (1 / L_unif) * ‖q₁ - q₂‖ ≤
          ‖smoothSpiralChart a δ (ofPair q₁) - smoothSpiralChart a δ (ofPair q₂)‖ ∧
        ‖smoothSpiralChart a δ (ofPair q₁) - smoothSpiralChart a δ (ofPair q₂)‖ ≤
          (L_unif * Real.sqrt 2) * ‖q₁ - q₂‖) ∧
      (∀ q : ℝ × ℝ,
        ‖F (smoothSpiralChart a δ (ofPair q)) - smoothSpiralChart a δ (ofPair (ρ * q.1, ρ * q.2))‖ ≤
          2 * δ) ∧
      (∀ (n : ℕ) (q : ℝ × ℝ),
        ‖F^[n] (smoothSpiralChart a δ (ofPair q)) -
          smoothSpiralChart a δ (ofPair (ρ ^ n * q.1, ρ ^ n * q.2))‖ ≤
          2 * δ / (1 - ρ)) := by
    intro δ hδ0 hδ1
    have hImage : (fun q => smoothSpiralChart a δ (ofPair q)) '' sq = Aset := by
      ext z
      constructor
      · rintro ⟨q, hq, rfl⟩
        dsimp only
        by_cases hnorm : δ ≤ ‖ofPair q‖
        · rw [smoothSpiralChart_eq_spiralChart_of_ge a hδ0 hnorm]
          exact ⟨q, hq, rfl⟩
        · have hle1 : ‖smoothSpiralChart a δ (ofPair q)‖ ≤ 1 := by
            rw [smoothSpiralChart_norm]; linarith
          exact hDisk (by simpa [Metric.mem_closedBall, dist_zero_right] using hle1)
      · rintro ⟨q, hq, rfl⟩
        by_cases hnorm : δ ≤ ‖ofPair q‖
        · exact ⟨q, hq, smoothSpiralChart_eq_spiralChart_of_ge a hδ0 hnorm⟩
        · let w := smoothSpiralChart (-a) δ (spiralChart a (ofPair q))
          have hw_norm : ‖w‖ ≤ 1 := by
            rw [show ‖w‖ = ‖spiralChart a (ofPair q)‖ from smoothSpiralChart_norm (-a) δ _,
              spiralChart_norm]
            linarith
          let q' : ℝ × ℝ := (w.re, w.im)
          have hq'_sq : q' ∈ sq := ⟨abs_le.mp ((Complex.abs_re_le_norm w).trans hw_norm),
            abs_le.mp ((Complex.abs_im_le_norm w).trans hw_norm)⟩
          refine ⟨q', hq'_sq, ?_⟩
          dsimp only
          have hof : ofPair q' = w := by apply Complex.ext <;> rfl
          rw [hof]
          simpa [w] using smoothSpiralChart_inv (-a) δ (spiralChart a (ofPair q))
    -- Uniform bi-Lipschitz bounds
    have hUnifBiLip : ∀ q₁ q₂ : ℝ × ℝ,
        (1 / L_unif) * ‖q₁ - q₂‖ ≤
          ‖smoothSpiralChart a δ (ofPair q₁) - smoothSpiralChart a δ (ofPair q₂)‖ ∧
        ‖smoothSpiralChart a δ (ofPair q₁) - smoothSpiralChart a δ (ofPair q₂)‖ ≤
          (L_unif * Real.sqrt 2) * ‖q₁ - q₂‖ := by
      intro q₁ q₂
      constructor
      · have hinv := smoothSpiralChart_uniform_lipschitz hMχ0 hMχ (-a) hδ0
          (smoothSpiralChart a δ (ofPair q₁)) (smoothSpiralChart a δ (ofPair q₂))
        rw [smoothSpiralChart_inv, smoothSpiralChart_inv, abs_neg] at hinv
        have h1 : ‖q₁ - q₂‖ ≤ L_unif *
            ‖smoothSpiralChart a δ (ofPair q₁) - smoothSpiralChart a δ (ofPair q₂)‖ :=
          (ofPair_norm_bounds q₁ q₂).1.trans hinv
        have h2 := mul_le_mul_of_nonneg_left h1 (by positivity : (0 : ℝ) ≤ 1 / L_unif)
        have hcancel : (1 / L_unif) * (L_unif *
            ‖smoothSpiralChart a δ (ofPair q₁) - smoothSpiralChart a δ (ofPair q₂)‖) =
            ‖smoothSpiralChart a δ (ofPair q₁) - smoothSpiralChart a δ (ofPair q₂)‖ := by
          field_simp [hL_pos.ne']
        linarith
      · have hup := smoothSpiralChart_uniform_lipschitz hMχ0 hMχ a hδ0 (ofPair q₁) (ofPair q₂)
        have h2 := (ofPair_norm_bounds q₁ q₂).2
        have := mul_le_mul_of_nonneg_left h2 hL_pos.le
        linarith
    -- One-step error ≤ 2 δ
    have hOneStep : ∀ q : ℝ × ℝ,
        ‖F (smoothSpiralChart a δ (ofPair q)) -
          smoothSpiralChart a δ (ofPair (ρ * q.1, ρ * q.2))‖ ≤ 2 * δ := by
      intro q
      by_cases hge : δ / ρ ≤ ‖ofPair q‖
      · have h1 : δ ≤ ‖ofPair q‖ := by
          have : δ ≤ δ / ρ := by rw [le_div_iff₀ hρ0]; nlinarith
          exact this.trans hge
        have h2 : δ ≤ ‖ofPair (ρ * q.1, ρ * q.2)‖ := by
          rw [hofPair_smul, norm_mul, Complex.norm_real, Real.norm_of_nonneg hρ0.le]
          exact (div_le_iff₀' hρ0).mp hge
        rw [smoothSpiralChart_eq_spiralChart_of_ge a hδ0 h1,
          smoothSpiralChart_eq_spiralChart_of_ge a hδ0 h2, hconj q, sub_self, norm_zero]
        linarith
      · have hlt : ρ * ‖ofPair q‖ < δ := (lt_div_iff₀' hρ0).mp (not_le.mp hge)
        have hn1 : ‖F (smoothSpiralChart a δ (ofPair q))‖ = ρ * ‖ofPair q‖ := by
          rw [hF_eq, norm_mul, norm_rotDil_factor hρ0.le θ, smoothSpiralChart_norm]
        have hn2 : ‖smoothSpiralChart a δ (ofPair (ρ * q.1, ρ * q.2))‖ = ρ * ‖ofPair q‖ := by
          rw [smoothSpiralChart_norm, hofPair_smul, norm_mul, Complex.norm_real,
            Real.norm_of_nonneg hρ0.le]
        have htri := norm_sub_le (F (smoothSpiralChart a δ (ofPair q)))
          (smoothSpiralChart a δ (ofPair (ρ * q.1, ρ * q.2)))
        linarith
    -- Iterated history error ≤ 2 δ / (1 - ρ)
    have hHist : ∀ (n : ℕ) (q : ℝ × ℝ),
        ‖F^[n] (smoothSpiralChart a δ (ofPair q)) -
          smoothSpiralChart a δ (ofPair (ρ ^ n * q.1, ρ ^ n * q.2))‖ ≤
          2 * δ / (1 - ρ) := by
      intro n
      induction n with
      | zero =>
        intro q
        simp only [Function.iterate_zero, id_eq, pow_zero, one_mul, Prod.mk.eta, sub_self, norm_zero]
        exact div_nonneg (by linarith) (sub_nonneg.mpr hρ1.le)
      | succ k ih =>
        intro q
        rw [Function.iterate_succ_apply']
        let qk : ℝ × ℝ := (ρ ^ k * q.1, ρ ^ k * q.2)
        have hstep1 : ‖F (F^[k] (smoothSpiralChart a δ (ofPair q))) -
            F (smoothSpiralChart a δ (ofPair qk))‖ ≤ ρ * (2 * δ / (1 - ρ)) := by
          rw [rotDil_dist 0 hρ0.le θ]
          exact mul_le_mul_of_nonneg_left (ih q) hρ0.le
        have hstep2 := hOneStep qk
        have hqk_next : (ρ * qk.1, ρ * qk.2) = (ρ ^ (k + 1) * q.1, ρ ^ (k + 1) * q.2) := by
          dsimp [qk]; ext <;> rw [pow_succ'] <;> ring
        rw [hqk_next] at hstep2
        have htri :
            ‖F (F^[k] (smoothSpiralChart a δ (ofPair q))) -
              smoothSpiralChart a δ (ofPair (ρ ^ (k + 1) * q.1, ρ ^ (k + 1) * q.2))‖ ≤
            ‖F (F^[k] (smoothSpiralChart a δ (ofPair q))) -
              F (smoothSpiralChart a δ (ofPair qk))‖ +
            ‖F (smoothSpiralChart a δ (ofPair qk)) -
              smoothSpiralChart a δ (ofPair (ρ ^ (k + 1) * q.1, ρ ^ (k + 1) * q.2))‖ :=
          norm_sub_le_norm_sub_add_norm_sub _ _ _
        have hident : ρ * (2 * δ / (1 - ρ)) + 2 * δ = 2 * δ / (1 - ρ) := by
          have hne : (1 - ρ) ≠ 0 := (sub_pos.mpr hρ1).ne'
          field_simp [hne]; ring
        linarith
    exact ⟨contDiff_smoothSpiralChart a hδ0, contDiff_smoothSpiralChart (-a) hδ0,
      hImage, hUnifBiLip, hOneStep, hHist⟩
  -- Part 3: sin θ = 0 ⇒ exact smooth coordinate product on ordinary square
  have hSin0 : Real.sin θ = 0 → ∀ q : ℝ × ℝ,
      F (ofPair q) = ofPair ((ρ * Real.cos θ) * q.1, (ρ * Real.cos θ) * q.2) := by
    intro hsin0 q
    rw [hF_eq, Complex.exp_mul_I, ← Complex.ofReal_cos, ← Complex.ofReal_sin, hsin0]
    simp only [Complex.ofReal_zero, zero_mul, add_zero]
    rw [← Complex.ofReal_mul]
    exact (hofPair_smul (ρ * Real.cos θ) q).symm
  exact ⟨hA_comp, hDisk, hInv, hconj, hBiLip, ⟨L_unif, hL_pos, hSmooth⟩, hSin0⟩

end
end QICNLean.PaperVTaylorSpiral
