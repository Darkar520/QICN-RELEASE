import Mathlib.MeasureTheory.Function.L2Space
import Mathlib.MeasureTheory.Measure.Count
import Mathlib.MeasureTheory.Integral.Lebesgue.Countable
import Mathlib.MeasureTheory.Integral.Bochner.SumMeasure
import Mathlib.Analysis.InnerProductSpace.PiL2
import Mathlib.Analysis.Normed.Operator.Compact.Basic
import Mathlib.Analysis.Normed.Algebra.Spectrum
import Mathlib.Analysis.Complex.Spectrum
import Mathlib.Analysis.SpecialFunctions.Trigonometric.Basic
import Mathlib.Analysis.SpecialFunctions.ExpDeriv
import Mathlib.Analysis.Calculus.Deriv.Inv
import Mathlib.Topology.MetricSpace.Contracting
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.NormNum
import Mathlib.Tactic.Ring
import Mathlib.Tactic.Positivity
import Mathlib.Tactic.FieldSimp

/-!
Copyright (c) 2026 QICN-FRAMEWORK. All rights reserved.

# Infinite-Dimensional Hilbert Spectral Model and Three Projection Regimes (BaseCore Sec. 2)

Mechanizes BaseCore Section "An Infinite-Dimensional Hilbert Spectral Model":
- `basecore:theorem:thm-hilbert-compact-spectrum`
- `basecore:proposition:prop-hilbert-compact-spectrum-controls`

Design improvements over baseline:
- All three radial unit-ball projection regimes (interior Fréchet `DT_u(p) = K`, exterior
  smooth compact derivative `‖z_u‖⁻¹ (I - ẑ ⊗ ẑ) K` with dense range in `ẑᗮ` and norm/spectral
  bound `≤ q / ‖z_u‖ < q`, and sphere full Hadamard directional derivative
  `D⁺ T_u(p; h) = K h - max(⟨z_u, K h⟩, 0) z_u`, `q`-Lipschitz and non-Fréchet) are proved
  on an ARBITRARY complete real Hilbert space `H` using an exact algebraic identity
  `(‖z + t v‖ - 1) / t = (2 ⟨z, v⟩ + t ‖v‖²) / (‖z + t v‖ + 1)` requiring no finite-dimensional
  truncation.
- A unified block-diagonal operator constructor `blockDiagOp` on `Lp (EuclideanSpace 𝕜 (Fin 2)) 2
  Measure.count` (isometric to `L²([0, 1]; 𝕜²)` via any real trigonometric orthonormal basis)
  simultaneously yields `K_∞`, finite-rank truncations `K_m`, compactness via norm convergence
  (`isCompactOperator_of_tendsto`), exact complexified spectrum `{0} ∪ {λ_n e^{±iθ_n}}` via
  orthogonal eigenvector resolvents, and the rank-ablation control `K_mean`.
-/

namespace QICNLean.HilbertCompactSpectrum

open MeasureTheory Set Filter Complex
open scoped Topology ENNReal RealInnerProductSpace

noncomputable section

/-! ## Section 1: Arbitrary Real Hilbert Space — Radial Projection and Three Regimes -/

section GeneralHilbert

variable {H : Type*} [NormedAddCommGroup H] [InnerProductSpace ℝ H] [CompleteSpace H]

/-- Radial projection onto the closed unit ball `B_1 = {z : ‖z‖ ≤ 1}` in any real Hilbert space. -/
def radialProj (z : H) : H :=
  (max 1 ‖z‖)⁻¹ • z

theorem radialProj_eq_self {z : H} (hz : ‖z‖ ≤ 1) : radialProj z = z := by
  simp [radialProj, max_eq_left hz]

theorem radialProj_eq_inv_norm {z : H} (hz : 1 ≤ ‖z‖) : radialProj z = ‖z‖⁻¹ • z := by
  simp [radialProj, max_eq_right hz]

theorem norm_radialProj_le_one (z : H) : ‖radialProj z‖ ≤ 1 := by
  unfold radialProj
  rw [norm_smul, Real.norm_eq_abs, abs_inv,
    abs_of_pos (lt_of_lt_of_le zero_lt_one (le_max_left _ _))]
  have hmax_pos : 0 < max 1 ‖z‖ := lt_of_lt_of_le zero_lt_one (le_max_left _ _)
  rw [inv_mul_le_iff₀ hmax_pos, mul_one]
  exact le_max_right 1 ‖z‖

theorem norm_radialProj_eq_one {z : H} (hz : 1 ≤ ‖z‖) : ‖radialProj z‖ = 1 := by
  have hz_pos : 0 < ‖z‖ := lt_of_lt_of_le zero_lt_one hz
  rw [radialProj_eq_inv_norm hz, norm_smul, Real.norm_eq_abs, abs_inv, abs_of_pos hz_pos,
    inv_mul_cancel₀ hz_pos.ne']

/-- Metric projection onto the closed unit ball is non-expansive on every real Hilbert space. -/
theorem radialProj_nonexpansive (x y : H) : ‖radialProj x - radialProj y‖ ≤ ‖x - y‖ := by
  -- Prove squared inequality via inner product expansion and Cauchy-Schwarz
  suffices hsq : ‖radialProj x - radialProj y‖ ^ 2 ≤ ‖x - y‖ ^ 2 by
    nlinarith [norm_nonneg (radialProj x - radialProj y), norm_nonneg (x - y)]
  have hcs : inner ℝ x y ≤ ‖x‖ * ‖y‖ :=
    (le_abs_self _).trans (abs_real_inner_le_norm x y)
  have hexp : ∀ u v : H, ‖u - v‖ ^ 2 = ‖u‖ ^ 2 + ‖v‖ ^ 2 - 2 * inner ℝ u v := by
    intro u v
    rw [norm_sub_sq_real]
    ring
  by_cases hx : ‖x‖ ≤ 1
  · by_cases hy : ‖y‖ ≤ 1
    · rw [radialProj_eq_self hx, radialProj_eq_self hy]
    · have hy1 : 1 < ‖y‖ := not_le.mp hy
      have hy_pos : 0 < ‖y‖ := zero_lt_one.trans hy1
      rw [radialProj_eq_self hx, radialProj_eq_inv_norm hy1.le, hexp, hexp,
        norm_smul, Real.norm_eq_abs, abs_inv, abs_of_pos hy_pos, inv_mul_cancel₀ hy_pos.ne',
        inner_smul_right]
      have hfactor : 0 ≤ 1 - ‖y‖⁻¹ := sub_nonneg.mpr (inv_le_one_of_one_le₀ hy1.le)
      have hmul : inner ℝ x y * (1 - ‖y‖⁻¹) ≤ (‖x‖ * ‖y‖) * (1 - ‖y‖⁻¹) :=
        mul_le_mul_of_nonneg_right hcs hfactor
      have h1 : (‖x‖ * ‖y‖) * (1 - ‖y‖⁻¹) = ‖x‖ * (‖y‖ - 1) := by field_simp [hy_pos.ne']
      have h2 : ‖x‖ * (‖y‖ - 1) ≤ 1 * (‖y‖ - 1) := by nlinarith [hy1]
      have hdiff : (‖x‖ ^ 2 + ‖y‖ ^ 2 - 2 * inner ℝ x y) -
          (‖x‖ ^ 2 + 1 ^ 2 - 2 * (‖y‖⁻¹ * inner ℝ x y)) =
          (‖y‖ ^ 2 - 1) - 2 * (inner ℝ x y * (1 - ‖y‖⁻¹)) := by ring
      nlinarith [sq_nonneg (‖y‖ - 1)]
  · have hx1 : 1 < ‖x‖ := not_le.mp hx
    have hx_pos : 0 < ‖x‖ := zero_lt_one.trans hx1
    by_cases hy : ‖y‖ ≤ 1
    · rw [radialProj_eq_inv_norm hx1.le, radialProj_eq_self hy, hexp, hexp,
        norm_smul, Real.norm_eq_abs, abs_inv, abs_of_pos hx_pos, inv_mul_cancel₀ hx_pos.ne',
        inner_smul_left]
      have hfactor : 0 ≤ 1 - ‖x‖⁻¹ := sub_nonneg.mpr (inv_le_one_of_one_le₀ hx1.le)
      have hmul : inner ℝ x y * (1 - ‖x‖⁻¹) ≤ (‖x‖ * ‖y‖) * (1 - ‖x‖⁻¹) :=
        mul_le_mul_of_nonneg_right hcs hfactor
      have h1 : (‖x‖ * ‖y‖) * (1 - ‖x‖⁻¹) = ‖y‖ * (‖x‖ - 1) := by field_simp [hx_pos.ne']
      have h2 : ‖y‖ * (‖x‖ - 1) ≤ 1 * (‖x‖ - 1) := by nlinarith [hx1]
      have hdiff : (‖x‖ ^ 2 + ‖y‖ ^ 2 - 2 * inner ℝ x y) -
          (1 ^ 2 + ‖y‖ ^ 2 - 2 * (‖x‖⁻¹ * inner ℝ x y)) =
          (‖x‖ ^ 2 - 1) - 2 * (inner ℝ x y * (1 - ‖x‖⁻¹)) := by ring
      simp only [conj_trivial]
      nlinarith [sq_nonneg (‖x‖ - 1)]
    · have hy1 : 1 < ‖y‖ := not_le.mp hy
      have hy_pos : 0 < ‖y‖ := zero_lt_one.trans hy1
      rw [radialProj_eq_inv_norm hx1.le, radialProj_eq_inv_norm hy1.le, hexp, hexp,
        norm_smul, norm_smul, Real.norm_eq_abs, Real.norm_eq_abs, abs_inv, abs_inv,
        abs_of_pos hx_pos, abs_of_pos hy_pos, inv_mul_cancel₀ hx_pos.ne',
        inv_mul_cancel₀ hy_pos.ne', inner_smul_left, inner_smul_right]
      simp only [conj_trivial]
      have hxy1 : 1 < ‖x‖ * ‖y‖ := by nlinarith
      have hfac : 0 ≤ 1 - ‖x‖⁻¹ * ‖y‖⁻¹ := by
        rw [← mul_inv]
        exact sub_nonneg.mpr (inv_le_one_of_one_le₀ hxy1.le)
      have hcs_gap : 0 ≤ (‖x‖ * ‖y‖ - inner ℝ x y) * (1 - ‖x‖⁻¹ * ‖y‖⁻¹) :=
        mul_nonneg (sub_nonneg.mpr hcs) hfac
      have hident : (‖x‖ ^ 2 + ‖y‖ ^ 2 - 2 * inner ℝ x y) -
          (1 ^ 2 + 1 ^ 2 - 2 * (‖x‖⁻¹ * (‖y‖⁻¹ * inner ℝ x y))) =
          (‖x‖ - ‖y‖) ^ 2 + 2 * ((‖x‖ * ‖y‖ - inner ℝ x y) * (1 - ‖x‖⁻¹ * ‖y‖⁻¹)) := by
        field_simp [hx_pos.ne', hy_pos.ne']; ring
      nlinarith [sq_nonneg (‖x‖ - ‖y‖)]

/-- Projected affine Hilbert map `T(f) = P_{B_1}(K f + g)`. -/
def projAffine (K : H →L[ℝ] H) (g : H) (f : H) : H :=
  radialProj (K f + g)

theorem projAffine_lipschitz (K : H →L[ℝ] H) {q : ℝ} (hq : ‖K‖ ≤ q) (g : H) :
    ∀ f₁ f₂ : H, ‖projAffine K g f₁ - projAffine K g f₂‖ ≤ q * ‖f₁ - f₂‖ := by
  intro f₁ f₂
  calc
    ‖radialProj (K f₁ + g) - radialProj (K f₂ + g)‖
        ≤ ‖(K f₁ + g) - (K f₂ + g)‖ := radialProj_nonexpansive _ _
    _ = ‖K (f₁ - f₂)‖ := by rw [add_sub_add_right_eq_sub, map_sub]
    _ ≤ ‖K‖ * ‖f₁ - f₂‖ := K.le_opNorm _
    _ ≤ q * ‖f₁ - f₂‖ := mul_le_mul_of_nonneg_right hq (norm_nonneg _)

theorem projAffine_contracting (K : H →L[ℝ] H) {q : ℝ} (hq0 : 0 ≤ q) (hq1 : q < 1)
    (hK : ‖K‖ ≤ q) (g : H) :
    ContractingWith ⟨q, hq0⟩ (projAffine K g) := by
  refine ⟨hq1, LipschitzWith.of_dist_le_mul fun f₁ f₂ => ?_⟩
  rw [dist_eq_norm, dist_eq_norm]
  exact projAffine_lipschitz K hK g f₁ f₂

theorem projAffine_exists_unique_fixed (K : H →L[ℝ] H) {q : ℝ} (hq0 : 0 ≤ q) (hq1 : q < 1)
    (hK : ‖K‖ ≤ q) (g : H) :
    ∃! p : H, projAffine K g p = p ∧ ‖p‖ ≤ 1 := by
  have hc := projAffine_contracting K hq0 hq1 hK g
  let p := hc.fixedPoint (projAffine K g)
  have hp : projAffine K g p = p := hc.fixedPoint_isFixedPt
  refine ⟨p, ⟨hp, by rw [← hp]; exact norm_radialProj_le_one _⟩, ?_⟩
  rintro p' ⟨hp', _⟩
  exact hc.fixedPoint_unique hp'

/-- Fréchet derivative of the Hilbert norm `y ↦ ‖y‖` at any nonzero `z : H`. -/
theorem hasFDerivAt_hilbert_norm {z : H} (hz : z ≠ 0) :
    HasFDerivAt (fun y : H => ‖y‖) (‖z‖⁻¹ • innerSL ℝ z) z := by
  have hz_pos : 0 < ‖z‖ := norm_pos_iff.mpr hz
  rw [hasFDerivAt_iff_isLittleO_nhds_zero]
  rw [Asymptotics.isLittleO_iff]
  intro c hc
  filter_upwards [Metric.ball_mem_nhds (0 : H) (lt_min (half_pos hz_pos) (by positivity : 0 < c * ‖z‖ / 4))] with h hh
  rw [Metric.mem_ball, dist_zero_right] at hh
  have hh1 : ‖h‖ < ‖z‖ / 2 := lt_of_lt_of_le hh (min_le_left _ _)
  have hh2 : ‖h‖ < c * ‖z‖ / 4 := lt_of_lt_of_le hh (min_le_right _ _)
  have hsum_pos : ‖z‖ < ‖z + h‖ + ‖z‖ := by
    have : 0 < ‖z + h‖ := by
      have hrev : ‖z‖ ≤ ‖z + h‖ + ‖h‖ := by
        have h1 := norm_add_le (z + h) (-h)
        simpa [add_neg_cancel_right, norm_neg] using h1
      linarith
    linarith
  have hden_pos : 0 < ‖z‖ * (‖z + h‖ + ‖z‖) := mul_pos hz_pos (hz_pos.trans hsum_pos)
  have hsq : (‖z + h‖ - ‖z‖) * (‖z + h‖ + ‖z‖) = 2 * inner ℝ z h + ‖h‖ ^ 2 := by
    have : (‖z + h‖ - ‖z‖) * (‖z + h‖ + ‖z‖) = ‖z + h‖ ^ 2 - ‖z‖ ^ 2 := by ring
    rw [this, norm_add_sq_real]
    ring
  have hident :
      ‖z + h‖ - ‖z‖ - ‖z‖⁻¹ * inner ℝ z h =
        (‖z‖ * ‖h‖ ^ 2 + inner ℝ z h * (‖z‖ - ‖z + h‖)) / (‖z‖ * (‖z + h‖ + ‖z‖)) := by
    have hsum_ne : ‖z + h‖ + ‖z‖ ≠ 0 := (hz_pos.trans hsum_pos).ne'
    field_simp [hz_pos.ne', hsum_ne]
    nlinarith [hsq]
  change ‖‖z + h‖ - ‖z‖ - ‖z‖⁻¹ * inner ℝ z h‖ ≤ c * ‖h‖
  rw [hident, Real.norm_eq_abs, abs_div, abs_of_pos hden_pos, div_le_iff₀ hden_pos]
  have hcs : |inner ℝ z h| ≤ ‖z‖ * ‖h‖ := abs_real_inner_le_norm z h
  have hdiff_le : |‖z‖ - ‖z + h‖| ≤ ‖h‖ := by
    rw [abs_sub_comm]
    have := abs_norm_sub_norm_le (z + h) z
    simpa [add_sub_cancel_left] using this
  have hnum : |‖z‖ * ‖h‖ ^ 2 + inner ℝ z h * (‖z‖ - ‖z + h‖)| ≤ 2 * ‖z‖ * ‖h‖ ^ 2 := by
    calc
      |‖z‖ * ‖h‖ ^ 2 + inner ℝ z h * (‖z‖ - ‖z + h‖)|
          ≤ |‖z‖ * ‖h‖ ^ 2| + |inner ℝ z h * (‖z‖ - ‖z + h‖)| := abs_add_le _ _
      _ = ‖z‖ * ‖h‖ ^ 2 + |inner ℝ z h| * |‖z‖ - ‖z + h‖| := by
        rw [abs_of_nonneg (by positivity), abs_mul]
      _ ≤ ‖z‖ * ‖h‖ ^ 2 + (‖z‖ * ‖h‖) * ‖h‖ := by
        have := mul_le_mul hcs hdiff_le (abs_nonneg _) (by positivity)
        linarith
      _ = 2 * ‖z‖ * ‖h‖ ^ 2 := by ring
  have hstep : 2 * ‖z‖ * ‖h‖ ^ 2 ≤ c * ‖h‖ * (‖z‖ * ‖z‖) := by
    have hcz : 0 < c * ‖z‖ := mul_pos hc hz_pos
    have : 2 * ‖h‖ ≤ c * ‖z‖ := by linarith
    have hmul := mul_le_mul_of_nonneg_right this (mul_nonneg hz_pos.le (norm_nonneg h))
    linarith
  have hstep2 : c * ‖h‖ * (‖z‖ * ‖z‖) ≤ c * ‖h‖ * (‖z‖ * (‖z + h‖ + ‖z‖)) := by
    have : ‖z‖ * ‖z‖ ≤ ‖z‖ * (‖z + h‖ + ‖z‖) := mul_le_mul_of_nonneg_left hsum_pos.le hz_pos.le
    exact mul_le_mul_of_nonneg_left this (mul_nonneg hc.le (norm_nonneg h))
  linarith

/-- Exterior orthogonal tangent operator `D_ext(z) = ‖z‖⁻¹ (I - ẑ ⊗ ẑ)` for `z ≠ 0`. -/
def exteriorProjDeriv (z : H) : H →L[ℝ] H :=
  let zhat := ‖z‖⁻¹ • z
  ‖z‖⁻¹ • (ContinuousLinearMap.id ℝ H - ContinuousLinearMap.smulRight (innerSL ℝ zhat) zhat)

theorem exteriorProjDeriv_apply (z v : H) :
    exteriorProjDeriv z v = ‖z‖⁻¹ • (v - inner ℝ (‖z‖⁻¹ • z) v • (‖z‖⁻¹ • z)) := by
  dsimp only [exteriorProjDeriv]
  simp [inner_smul_left]

/-- Operator norm bound `‖I - ẑ ⊗ ẑ‖ ≤ 1` and `‖exteriorProjDeriv z‖ ≤ ‖z‖⁻¹`. -/
theorem norm_exteriorProjDeriv_le {z : H} (hz : z ≠ 0) :
    ‖exteriorProjDeriv z‖ ≤ ‖z‖⁻¹ := by
  have hz_pos : 0 < ‖z‖ := norm_pos_iff.mpr hz
  let zhat := ‖z‖⁻¹ • z
  have hzhat_norm : ‖zhat‖ = 1 := by
    dsimp [zhat]; rw [norm_smul, Real.norm_eq_abs, abs_inv, abs_of_pos hz_pos, inv_mul_cancel₀ hz_pos.ne']
  apply ContinuousLinearMap.opNorm_le_bound _ (inv_nonneg.mpr hz_pos.le)
  intro v
  rw [exteriorProjDeriv_apply, norm_smul, Real.norm_eq_abs, abs_inv, abs_of_pos hz_pos]
  apply mul_le_mul_of_nonneg_left _ (inv_nonneg.mpr hz_pos.le)
  -- Pythagorean identity: ‖v - ⟨ẑ, v⟩ ẑ‖² = ‖v‖² - ⟨ẑ, v⟩² ≤ ‖v‖²
  suffices hsq : ‖v - inner ℝ zhat v • zhat‖ ^ 2 ≤ ‖v‖ ^ 2 by
    nlinarith [norm_nonneg (v - inner ℝ zhat v • zhat), norm_nonneg v]
  rw [norm_sub_sq_real, norm_smul, hzhat_norm, mul_one, Real.norm_eq_abs, sq_abs,
    inner_smul_right, real_inner_comm]
  nlinarith [sq_nonneg (inner ℝ zhat v)]

/-- Regime 1 (`‖z_u‖ < 1`): `projAffine K g` is affine near `p` with `HasFDerivAt ... K p`,
and `‖g‖ < 1 - q` is a sufficient condition. -/
theorem regime_interior (K : H →L[ℝ] H) {q : ℝ} (hK : ‖K‖ ≤ q) (g p : H)
    (hzu : ‖K p + g‖ < 1) :
    (projAffine K g =ᶠ[𝓝 p] fun f => K f + g) ∧
    HasFDerivAt (projAffine K g) K p := by
  have hcont : Continuous (fun f : H => ‖K f + g‖) := (K.continuous.add continuous_const).norm
  have hopen : IsOpen {f : H | ‖K f + g‖ < 1} := isOpen_lt hcont continuous_const
  have hev : projAffine K g =ᶠ[𝓝 p] fun f => K f + g := by
    filter_upwards [hopen.mem_nhds hzu] with f hf
    exact radialProj_eq_self hf.le
  have hderiv : HasFDerivAt (fun f : H => K f + g) K p :=
    K.hasFDerivAt.add_const g
  exact ⟨hev, hderiv.congr_of_eventuallyEq hev⟩

theorem interior_sufficient_condition (K : H →L[ℝ] H) {q : ℝ} (hK : ‖K‖ ≤ q) (g p : H)
    (hp : ‖p‖ ≤ 1) (hg : ‖g‖ < 1 - q) :
    ‖K p + g‖ < 1 := by
  have h1 : ‖K p + g‖ ≤ ‖K p‖ + ‖g‖ := norm_add_le _ _
  have h2 : ‖K p‖ ≤ q := by
    calc
      ‖K p‖ ≤ ‖K‖ * ‖p‖ := K.le_opNorm p
      _ ≤ q * 1 := mul_le_mul hK hp (norm_nonneg p) (norm_nonneg K |>.trans hK)
      _ = q := mul_one q
  linarith

/-- Regime 2 (`‖z_u‖ > 1`): `projAffine K g` has Fréchet derivative
`DT_u(p) = ‖z_u‖⁻¹ (I - ẑ_u ⊗ ẑ_u) K`, which is compact (when `K` is compact),
has operator norm `≤ q / ‖z_u‖ < q`, and has dense range in `ẑ_uᗮ` (when `K` has dense range). -/
theorem regime_exterior (K : H →L[ℝ] H) {q : ℝ} (hq0 : 0 < q) (hK : ‖K‖ ≤ q) (g p : H)
    (hzu : 1 < ‖K p + g‖) :
    let z := K p + g
    let DT := (exteriorProjDeriv z).comp K
    HasFDerivAt (projAffine K g) DT p ∧
    ‖DT‖ ≤ q / ‖z‖ ∧
    q / ‖z‖ < q ∧
    (IsCompactOperator K → IsCompactOperator DT) ∧
    (DenseRange K →
      ∀ w : H, inner ℝ (‖z‖⁻¹ • z) w = 0 →
        w ∈ closure (Set.range (DT : H → H))) := by
  intro z DT
  have hz_pos : 0 < ‖z‖ := zero_lt_one.trans hzu
  have hz_ne : z ≠ 0 := norm_ne_zero_iff.mp hz_pos.ne'
  -- Step 1: Fréchet derivative of radialProj at z
  have hrad_fderiv : HasFDerivAt (radialProj : H → H) (exteriorProjDeriv z) z := by
    have hopen : IsOpen {y : H | 1 < ‖y‖} := isOpen_lt continuous_const continuous_norm
    have hev : (radialProj : H → H) =ᶠ[𝓝 z] fun y => ‖y‖⁻¹ • y := by
      filter_upwards [hopen.mem_nhds hzu] with y hy
      exact radialProj_eq_inv_norm hy.le
    have hinv := (hasDerivAt_inv hz_pos.ne').comp_hasFDerivAt z (hasFDerivAt_hilbert_norm hz_ne)
    have hsmul := hinv.smul (hasFDerivAt_id z)
    have hEq :
        ‖z‖⁻¹ • ContinuousLinearMap.id ℝ H +
          ((-(‖z‖ ^ 2)⁻¹ : ℝ) • (‖z‖⁻¹ • innerSL ℝ z)).smulRight z =
        exteriorProjDeriv z := by
      ext v
      simp only [ContinuousLinearMap.add_apply, ContinuousLinearMap.smul_apply,
        ContinuousLinearMap.id_apply, ContinuousLinearMap.smulRight_apply, innerSL_apply_apply,
        exteriorProjDeriv_apply, inner_smul_left, conj_trivial]
      rw [smul_sub, smul_smul, smul_smul, sub_eq_add_neg, ← neg_smul]
      congr 1
      rw [smul_smul]
      congr 1
      simp only [smul_eq_mul]
      field_simp [hz_pos.ne']
    rw [← hEq]
    exact hsmul.congr_of_eventuallyEq hev
  have hcomp : HasFDerivAt (projAffine K g) DT p :=
    hrad_fderiv.comp p (K.hasFDerivAt.add_const g)
  -- Step 2: norm bound ≤ q / ‖z‖ < q
  have hnorm_le : ‖DT‖ ≤ q / ‖z‖ := by
    calc
      ‖(exteriorProjDeriv z).comp K‖ ≤ ‖exteriorProjDeriv z‖ * ‖K‖ :=
        ContinuousLinearMap.opNorm_comp_le _ _
      _ ≤ ‖z‖⁻¹ * q := mul_le_mul (norm_exteriorProjDeriv_le hz_ne) hK (norm_nonneg K)
        (inv_nonneg.mpr hz_pos.le)
      _ = q / ‖z‖ := by ring
  have hstrict : q / ‖z‖ < q := by
    rw [div_lt_iff₀ hz_pos]
    nlinarith
  -- Step 3: compactness
  have hcompact : IsCompactOperator K → IsCompactOperator DT := fun hKc =>
    hKc.clm_comp (exteriorProjDeriv z)
  -- Step 4: dense range in ẑᗮ
  have hdense : DenseRange K →
      ∀ w : H, inner ℝ (‖z‖⁻¹ • z) w = 0 → w ∈ closure (Set.range (DT : H → H)) := by
    intro hDK w hw
    -- Since K has dense range, approximate ‖z‖ • w by K f_n, then apply exteriorProjDeriv z
    have hmem : ‖z‖ • w ∈ closure (Set.range (K : H → H)) := hDK (‖z‖ • w)
    have himg : exteriorProjDeriv z (‖z‖ • w) = w := by
      rw [exteriorProjDeriv_apply, inner_smul_right, hw, mul_zero, zero_smul, sub_zero,
        smul_smul, inv_mul_cancel₀ hz_pos.ne', one_smul]
    rw [← himg]
    have hsub : exteriorProjDeriv z '' closure (Set.range (K : H → H)) ⊆
        closure (exteriorProjDeriv z '' Set.range (K : H → H)) :=
      image_closure_subset_closure_image (exteriorProjDeriv z).continuous
    have hrange : exteriorProjDeriv z '' Set.range (K : H → H) = Set.range (DT : H → H) := by
      ext y; simp [DT, ContinuousLinearMap.comp_apply]
    rw [← hrange]
    exact hsub ⟨‖z‖ • w, hmem, rfl⟩
  exact ⟨hcomp, hnorm_le, hstrict, hcompact, hdense⟩

/-- One-sided Hadamard directional derivative operator on the unit sphere `‖z‖ = 1`:
`D⁺(z; v) = v - max(⟨z, v⟩, 0) z`. -/
def sphereDirDeriv (z v : H) : H :=
  v - max (inner ℝ z v) 0 • z

/-- Exact algebraic identity on the unit sphere `‖z‖ = 1`:
`(‖z + t v‖ - 1) / t = (2 ⟨z, v⟩ + t ‖v‖²) / (‖z + t v‖ + 1)` for every `t ≠ 0`. -/
theorem sphere_norm_slope_identity {z : H} (hz : ‖z‖ = 1) (v : H) {t : ℝ} (ht : t ≠ 0) :
    (‖z + t • v‖ - 1) / t = (2 * inner ℝ z v + t * ‖v‖ ^ 2) / (‖z + t • v‖ + 1) := by
  have hden : ‖z + t • v‖ + 1 ≠ 0 := by linarith [norm_nonneg (z + t • v)]
  have hsq : (‖z + t • v‖ - 1) * (‖z + t • v‖ + 1) = t * (2 * inner ℝ z v + t * ‖v‖ ^ 2) := by
    have h1 : (‖z + t • v‖ - 1) * (‖z + t • v‖ + 1) = ‖z + t • v‖ ^ 2 - 1 := by ring
    rw [h1, norm_add_sq_real, hz, one_pow, inner_smul_right, norm_smul, Real.norm_eq_abs,
      mul_pow, sq_abs]
    ring
  rw [div_eq_div_iff ht hden]
  linarith

/-- Regime 3 (`‖z_u‖ = 1`): Full Hadamard directional derivative (`t_j ↓ 0` AND `h_j → h`),
`q`-Lipschitz bound in `h`, and nonlinearity / absence of Fréchet derivative when `DenseRange K`. -/
theorem regime_sphere (K : H →L[ℝ] H) {q : ℝ} (hq0 : 0 ≤ q) (hK : ‖K‖ ≤ q) (g p : H)
    (hfix : projAffine K g p = p) (hzu : ‖K p + g‖ = 1) :
    let z := K p + g
    -- (a) Full Hadamard directional limit for arbitrary sequences t_j ↓ 0 and h_j → h
    (∀ (h : H) (t : ℕ → ℝ) (hseq : ℕ → H),
      (∀ j, 0 < t j) → Tendsto t atTop (𝓝 0) → Tendsto hseq atTop (𝓝 h) →
      Tendsto (fun j => (t j)⁻¹ • (projAffine K g (p + t j • hseq j) - p)) atTop
        (𝓝 (sphereDirDeriv z (K h)))) ∧
    -- (b) q-Lipschitz bound in the direction h
    (∀ h₁ h₂ : H, ‖sphereDirDeriv z (K h₁) - sphereDirDeriv z (K h₂)‖ ≤ q * ‖h₁ - h₂‖) ∧
    -- (c) Nonlinearity and non-existence of Fréchet derivative when K has dense range
    (DenseRange K →
      (∃ h : H, sphereDirDeriv z (K h) + sphereDirDeriv z (K (-h)) ≠ 0) ∧
      ¬ DifferentiableAt ℝ (projAffine K g) p) := by
  intro z
  have hz_eq_p : z = p := by
    have : radialProj z = p := hfix
    rwa [radialProj_eq_self hzu.le] at this
  -- Part (a): Full Hadamard directional limit
  have hHadamard : ∀ (h : H) (t : ℕ → ℝ) (hseq : ℕ → H),
      (∀ j, 0 < t j) → Tendsto t atTop (𝓝 0) → Tendsto hseq atTop (𝓝 h) →
      Tendsto (fun j => (t j)⁻¹ • (projAffine K g (p + t j • hseq j) - p)) atTop
        (𝓝 (sphereDirDeriv z (K h))) := by
    intro h t hseq ht_pos ht0 hh
    let vseq : ℕ → H := fun j => K (hseq j)
    have hv_tend : Tendsto vseq atTop (𝓝 (K h)) := (K.continuous.tendsto h).comp hh
    have htv_tend : Tendsto (fun j => z + t j • vseq j) atTop (𝓝 z) := by
      simpa using tendsto_const_nhds.add (ht0.smul hv_tend)
    have hnorm_tend : Tendsto (fun j => ‖z + t j • vseq j‖) atTop (𝓝 1) := by
      rw [← hzu]
      exact htv_tend.norm
    have hmax_tend : Tendsto (fun j => (max 1 ‖z + t j • vseq j‖)⁻¹) atTop (𝓝 1) := by
      have h1 : Tendsto (fun j => max 1 ‖z + t j • vseq j‖) atTop (𝓝 (max (1 : ℝ) 1)) :=
        tendsto_const_nhds.max hnorm_tend
      simpa using h1.inv₀ (by norm_num : max (1 : ℝ) 1 ≠ 0)
    have hslope_tend :
        Tendsto (fun j => (‖z + t j • vseq j‖ - 1) / t j) atTop (𝓝 (inner ℝ z (K h))) := by
      have hnum : Tendsto (fun j => 2 * inner ℝ z (vseq j) + t j * ‖vseq j‖ ^ 2) atTop
          (𝓝 (2 * inner ℝ z (K h) + 0 * ‖K h‖ ^ 2)) :=
        (tendsto_const_nhds.mul ((innerSL ℝ z).continuous.tendsto (K h) |>.comp hv_tend)).add
          (ht0.mul (hv_tend.norm.pow 2))
      have hden : Tendsto (fun j => ‖z + t j • vseq j‖ + 1) atTop (𝓝 (1 + 1)) :=
        hnorm_tend.add tendsto_const_nhds
      have hdiv := hnum.div hden (by norm_num : (1 : ℝ) + 1 ≠ 0)
      have hlim : (2 * inner ℝ z (K h) + 0 * ‖K h‖ ^ 2) / (1 + 1) = inner ℝ z (K h) := by ring
      rw [hlim] at hdiv
      refine hdiv.congr fun j => (sphere_norm_slope_identity hzu (vseq j) (ht_pos j).ne').symm
    have hdir_tend :
        Tendsto (fun j => vseq j - max ((‖z + t j • vseq j‖ - 1) / t j) 0 • z) atTop
          (𝓝 (sphereDirDeriv z (K h))) :=
      hv_tend.sub ((hslope_tend.max tendsto_const_nhds).smul tendsto_const_nhds)
    have hfull := hmax_tend.smul hdir_tend
    rw [one_smul] at hfull
    refine hfull.congr fun j => ?_
    -- Exact algebraic difference-quotient identity
    have harg : K (p + t j • hseq j) + g = z + t j • vseq j := by
      dsimp [z, vseq]; rw [map_add, map_smul]; abel
    change (max 1 ‖z + t j • vseq j‖)⁻¹ •
        (vseq j - max ((‖z + t j • vseq j‖ - 1) / t j) 0 • z) =
      (t j)⁻¹ • (radialProj (K (p + t j • hseq j) + g) - p)
    rw [harg, ← hz_eq_p]
    unfold radialProj
    set d := max 1 ‖z + t j • vseq j‖
    set qj := max ((‖z + t j • vseq j‖ - 1) / t j) 0
    have hd_pos : 0 < d := lt_of_lt_of_le zero_lt_one (le_max_left _ _)
    have hdm : d = 1 + t j * qj := by
      dsimp [d, qj]
      by_cases hn : ‖z + t j • vseq j‖ ≤ 1
      · have hq0' : (‖z + t j • vseq j‖ - 1) / t j ≤ 0 :=
          div_nonpos_of_nonpos_of_nonneg (by linarith) (ht_pos j).le
        rw [max_eq_left hn, max_eq_right hq0']; ring
      · have hn' : 1 ≤ ‖z + t j • vseq j‖ := le_of_not_ge hn
        have hq0' : 0 ≤ (‖z + t j • vseq j‖ - 1) / t j :=
          div_nonneg (by linarith) (ht_pos j).le
        rw [max_eq_right hn', max_eq_left hq0']
        field_simp [(ht_pos j).ne']; ring
    have h1 : (t j)⁻¹ * (d⁻¹ * t j) = d⁻¹ := by field_simp [(ht_pos j).ne', hd_pos.ne']
    have h2 : (t j)⁻¹ * d⁻¹ - (t j)⁻¹ = -(d⁻¹ * qj) := by
      field_simp [(ht_pos j).ne', hd_pos.ne']; linarith [hdm]
    generalize z = z0
    have hR : (t j)⁻¹ • (d⁻¹ • (z0 + t j • vseq j) - z0) =
        ((t j)⁻¹ * d⁻¹ - (t j)⁻¹) • z0 + d⁻¹ • vseq j := by
      rw [smul_add, smul_smul, smul_sub, smul_add, smul_smul, smul_smul, h1, sub_smul]
      abel
    rw [hR, h2, smul_sub, smul_smul, neg_smul]
    abel
  -- Part (b): q-Lipschitz bound via limit of finite-difference quotients
  have hLip : ∀ h₁ h₂ : H, ‖sphereDirDeriv z (K h₁) - sphereDirDeriv z (K h₂)‖ ≤ q * ‖h₁ - h₂‖ := by
    intro h₁ h₂
    let tseq : ℕ → ℝ := fun j => ((j : ℝ) + 1)⁻¹
    have ht_pos : ∀ j, 0 < tseq j := fun j => by dsimp [tseq]; positivity
    have ht0 : Tendsto tseq atTop (𝓝 0) :=
      tendsto_inv_atTop_zero.comp (tendsto_natCast_atTop_atTop.atTop_add tendsto_const_nhds)
    have hl1 := hHadamard h₁ tseq (fun _ => h₁) ht_pos ht0 tendsto_const_nhds
    have hl2 := hHadamard h₂ tseq (fun _ => h₂) ht_pos ht0 tendsto_const_nhds
    have hdiff := (hl1.sub hl2).norm
    refine le_of_tendsto hdiff (Eventually.of_forall fun j => ?_)
    have hsub : (tseq j)⁻¹ • (projAffine K g (p + tseq j • h₁) - p) -
        (tseq j)⁻¹ • (projAffine K g (p + tseq j • h₂) - p) =
        (tseq j)⁻¹ • (projAffine K g (p + tseq j • h₁) - projAffine K g (p + tseq j • h₂)) := by
      rw [← smul_sub]; congr 1; abel
    rw [hsub, norm_smul, Real.norm_eq_abs, abs_inv, abs_of_pos (ht_pos j)]
    have hstep := projAffine_lipschitz K hK g (p + tseq j • h₁) (p + tseq j • h₂)
    have harg : (p + tseq j • h₁) - (p + tseq j • h₂) = tseq j • (h₁ - h₂) := by
      rw [add_sub_add_left_eq_sub, ← smul_sub]
    rw [harg, norm_smul, Real.norm_eq_abs, abs_of_pos (ht_pos j)] at hstep
    calc
      (tseq j)⁻¹ * ‖projAffine K g (p + tseq j • h₁) - projAffine K g (p + tseq j • h₂)‖
          ≤ (tseq j)⁻¹ * (q * (tseq j * ‖h₁ - h₂‖)) :=
            mul_le_mul_of_nonneg_left hstep (inv_nonneg.mpr (ht_pos j).le)
      _ = q * ‖h₁ - h₂‖ := by field_simp [(ht_pos j).ne']
  -- Part (c): Nonlinearity and no Fréchet derivative when DenseRange K
  have hNonlin : DenseRange K →
      (∃ h : H, sphereDirDeriv z (K h) + sphereDirDeriv z (K (-h)) ≠ 0) ∧
      ¬ DifferentiableAt ℝ (projAffine K g) p := by
    intro hDK
    -- Since z ≠ 0 (‖z‖ = 1) and K has dense range, pick h with ‖K h - z‖ < 1/2 ⇒ ⟨z, K h⟩ > 1/2 > 0
    have hmem : z ∈ closure (Set.range (K : H → H)) := hDK z
    rw [Metric.mem_closure_iff] at hmem
    obtain ⟨y, hy_range, hy_dist⟩ := hmem (1 / 2) (by norm_num)
    rcases hy_range with ⟨h, rfl⟩
    have hinner_pos : 0 < inner ℝ z (K h) := by
      have hcs : |inner ℝ z (z - K h)| ≤ ‖z‖ * ‖z - K h‖ := abs_real_inner_le_norm z (z - K h)
      rw [hzu, one_mul] at hcs
      have hd : ‖z - K h‖ < 1 / 2 := by simpa [dist_eq_norm] using hy_dist
      have hsub : inner ℝ z (z - K h) = 1 - inner ℝ z (K h) := by
        rw [inner_sub_right, real_inner_self_eq_norm_sq, hzu, one_pow]
      have hle := (abs_le.mp hcs).2
      linarith
    have hsum_eq :
        sphereDirDeriv z (K h) + sphereDirDeriv z (K (-h)) = -(inner ℝ z (K h)) • z := by
      unfold sphereDirDeriv
      rw [map_neg, inner_neg_right, max_eq_left hinner_pos.le,
        max_eq_right (neg_nonpos.mpr hinner_pos.le), zero_smul, sub_zero]
      rw [neg_smul]
      abel
    have hsum_ne : sphereDirDeriv z (K h) + sphereDirDeriv z (K (-h)) ≠ 0 := by
      rw [hsum_eq]
      intro h0
      have hn := congrArg norm h0
      rw [norm_smul, hzu, mul_one, norm_zero, Real.norm_eq_abs, abs_neg,
        abs_of_pos hinner_pos] at hn
      linarith
    refine ⟨⟨h, hsum_ne⟩, fun hdiff => ?_⟩
    obtain ⟨L, hL⟩ := hdiff
    let tseq : ℕ → ℝ := fun j => ((j : ℝ) + 1)⁻¹
    have ht_pos : ∀ j, 0 < tseq j := fun j => by dsimp [tseq]; positivity
    have ht0 : Tendsto tseq atTop (𝓝 0) :=
      tendsto_inv_atTop_zero.comp (tendsto_natCast_atTop_atTop.atTop_add tendsto_const_nhds)
    have hdir_lin : ∀ u : H, L u = sphereDirDeriv z (K u) := by
      intro u
      have hline : HasDerivAt (fun s : ℝ => p + s • u) u 0 := by
        simpa using ((hasDerivAt_id (0 : ℝ)).smul_const u).const_add p
      have hcomp := (show HasFDerivAt (projAffine K g) L (p + (0 : ℝ) • u) by
        simpa using hL).comp_hasDerivAt 0 hline
      have htend1 : Tendsto (fun j => (tseq j)⁻¹ • (projAffine K g (p + tseq j • u) - p))
          atTop (𝓝 (L u)) := by
        have ht_nhds : Tendsto tseq atTop (𝓝[>] 0) :=
          tendsto_nhdsWithin_iff.mpr ⟨ht0, Eventually.of_forall ht_pos⟩
        simpa [slope_def_module, Function.comp_def, hfix] using
          (hcomp.tendsto_slope_zero_right).comp ht_nhds
      have htend2 := hHadamard u tseq (fun _ => u) ht_pos ht0 tendsto_const_nhds
      exact tendsto_nhds_unique htend1 htend2
    have hlin_zero : sphereDirDeriv z (K h) + sphereDirDeriv z (K (-h)) = 0 := by
      rw [← hdir_lin h, ← hdir_lin (-h), ← map_add, add_neg_cancel, map_zero]
    exact hsum_ne hlin_zero
  exact ⟨hHadamard, hLip, hNonlin⟩

end GeneralHilbert

/-! ## Section 2: Unified Block-Diagonal Operator on `ℓ²(ℕ, 𝔽²)` -/

section BlockDiag

variable {𝕜 E : Type*} [RCLike 𝕜] [NormedAddCommGroup E] [NormedSpace 𝕜 E] [CompleteSpace E]

abbrev countμ : Measure ℕ := Measure.count

abbrev L2Seq (E : Type*) [NormedAddCommGroup E] := Lp E 2 countμ

theorem ae_count_eq_iff {α : Type*} {f g : ℕ → α} :
    (f =ᵐ[countμ] g) ↔ ∀ n : ℕ, f n = g n :=
  Measure.ae_count_iff

omit [CompleteSpace E] in
/-- Every function `ℕ → E` is `AEStronglyMeasurable` for counting measure (discrete space),
requiring no `MeasurableSpace E` instance. -/
theorem aesm_count (f : ℕ → E) : AEStronglyMeasurable f countμ := by
  refine StronglyMeasurable.aestronglyMeasurable ?_
  refine ⟨fun m => ⟨fun n => if n < m then f n else 0, fun _ => trivial, ?_⟩, fun n => ?_⟩
  · refine (((Finset.range m).finite_toSet.image f).union (Set.finite_singleton 0)).subset ?_
    rintro _ ⟨k, rfl⟩
    by_cases hk : k < m
    · exact Or.inl ⟨k, Finset.mem_range.mpr hk, (if_pos hk).symm⟩
    · exact Or.inr (by simp [hk])
  · exact tendsto_atTop_of_eventually_const (i₀ := n + 1) fun m hm => by
      simp [show n < m by omega]

/-- Pointwise evaluation of a `BlockDiag` sequence is `MemLp 2` with `‖toLp‖ ≤ M * ‖f‖`. -/
theorem blockDiag_memLp (T : ℕ → E →L[𝕜] E) {M : ℝ} (_hM0 : 0 ≤ M) (hT : ∀ n, ‖T n‖ ≤ M)
    (f : L2Seq E) :
    MemLp (fun n : ℕ => T n (f n)) 2 countμ := by
  have hdom : MemLp (fun n : ℕ => M * ‖f n‖) 2 countμ := (Lp.memLp f).norm.const_mul M
  refine hdom.mono' (aesm_count _) (Eventually.of_forall fun n => ?_)
  calc
    ‖T n (f n)‖ ≤ ‖T n‖ * ‖f n‖ := (T n).le_opNorm (f n)
    _ ≤ M * ‖f n‖ := mul_le_mul_of_nonneg_right (hT n) (norm_nonneg _)

/-- Unified bounded block-diagonal operator on `Lp E 2 Measure.count`. -/
def blockDiagOp (T : ℕ → E →L[𝕜] E) (M : ℝ) (hM0 : 0 ≤ M) (hT : ∀ n, ‖T n‖ ≤ M) :
    L2Seq E →L[𝕜] L2Seq E :=
  LinearMap.mkContinuous
    { toFun := fun f => (blockDiag_memLp T hM0 hT f).toLp (fun n => T n (f n))
      map_add' := fun f g => by
        apply Lp.ext
        have h1 := (blockDiag_memLp T hM0 hT (f + g)).coeFn_toLp
        have h2 := (blockDiag_memLp T hM0 hT f).coeFn_toLp
        have h3 := (blockDiag_memLp T hM0 hT g).coeFn_toLp
        have h4 := Lp.coeFn_add f g
        have h5 := Lp.coeFn_add ((blockDiag_memLp T hM0 hT f).toLp _)
          ((blockDiag_memLp T hM0 hT g).toLp _)
        filter_upwards [h1, h2, h3, h4, h5] with n hn1 hn2 hn3 hn4 hn5
        rw [hn1, hn5, Pi.add_apply, hn2, hn3, hn4, Pi.add_apply, map_add]
      map_smul' := fun c f => by
        apply Lp.ext
        have h1 := (blockDiag_memLp T hM0 hT (c • f)).coeFn_toLp
        have h2 := (blockDiag_memLp T hM0 hT f).coeFn_toLp
        have h3 := Lp.coeFn_smul c f
        have h4 := Lp.coeFn_smul c ((blockDiag_memLp T hM0 hT f).toLp _)
        filter_upwards [h1, h2, h3, h4] with n hn1 hn2 hn3 hn4
        simp only [RingHom.id_apply] at hn4 ⊢
        rw [hn1, hn4, Pi.smul_apply, hn2, hn3, Pi.smul_apply, map_smul] }
    M
    (fun f => by
      change ‖(blockDiag_memLp T hM0 hT f).toLp (fun n => T n (f n))‖ ≤ M * ‖f‖
      rw [Lp.norm_toLp, Lp.norm_def]
      have hle : eLpNorm (fun n => T n (f n)) 2 countμ ≤
          eLpNorm (fun n => M * ‖f n‖) 2 countμ := by
        refine eLpNorm_mono_ae (Eventually.of_forall fun n => ?_)
        rw [Real.norm_of_nonneg (mul_nonneg hM0 (norm_nonneg _))]
        exact ((T n).le_opNorm (f n)).trans (mul_le_mul_of_nonneg_right (hT n) (norm_nonneg _))
      have hmul : eLpNorm (fun n => M * ‖f n‖) 2 countμ =
          ENNReal.ofReal M * eLpNorm f 2 countμ := by
        have hsmul : (fun n : ℕ => M * ‖f n‖) = M • (fun n => ‖f n‖) := rfl
        rw [hsmul, eLpNorm_const_smul, eLpNorm_norm]
        simp [Real.enorm_eq_ofReal hM0]
      rw [hmul] at hle
      have hfin : eLpNorm f 2 countμ ≠ ⊤ := (Lp.memLp f).eLpNorm_ne_top
      calc
        (eLpNorm (fun n => T n (f n)) 2 countμ).toReal
            ≤ (ENNReal.ofReal M * eLpNorm f 2 countμ).toReal :=
          ENNReal.toReal_mono (ENNReal.mul_ne_top ENNReal.ofReal_ne_top hfin) hle
        _ = M * (eLpNorm f 2 countμ).toReal := by
          rw [ENNReal.toReal_mul, ENNReal.toReal_ofReal hM0])

theorem blockDiagOp_apply (T : ℕ → E →L[𝕜] E) (M : ℝ) (hM0 : 0 ≤ M) (hT : ∀ n, ‖T n‖ ≤ M)
    (f : L2Seq E) (n : ℕ) :
    (blockDiagOp T M hM0 hT f) n = T n (f n) := by
  have hae := (blockDiag_memLp T hM0 hT f).coeFn_toLp
  rw [ae_count_eq_iff] at hae
  exact hae n

theorem blockDiagOp_norm_le (T : ℕ → E →L[𝕜] E) (M : ℝ) (hM0 : 0 ≤ M) (hT : ∀ n, ‖T n‖ ≤ M) :
    ‖blockDiagOp T M hM0 hT‖ ≤ M :=
  LinearMap.mkContinuous_norm_le _ hM0 _

/-- Single-block vector `singleBlock n v` supported solely at index `n` with value `v`. -/
def singleBlockFun (n : ℕ) (v : E) : ℕ → E := fun k => if k = n then v else 0

theorem singleBlock_memLp (n : ℕ) (v : E) : MemLp (singleBlockFun n v) 2 countμ := by
  refine ⟨aesm_count _, ?_⟩
  rw [eLpNorm_eq_lintegral_rpow_enorm_toReal (by norm_num) (by norm_num)]
  simp only [ENNReal.toReal_ofNat, one_div]
  rw [lintegral_count]
  have htsum : (∑' k : ℕ, ‖singleBlockFun n v k‖ₑ ^ (2 : ℝ)) = ‖v‖ₑ ^ (2 : ℝ) := by
    rw [tsum_eq_single n]
    · simp [singleBlockFun]
    · intro k hk; simp [singleBlockFun, hk]
  rw [htsum, ← ENNReal.rpow_mul, mul_inv_cancel₀ (by norm_num : (2 : ℝ) ≠ 0), ENNReal.rpow_one]
  exact enorm_lt_top

def singleBlock (n : ℕ) (v : E) : L2Seq E :=
  (singleBlock_memLp n v).toLp (singleBlockFun n v)

theorem singleBlock_apply (n : ℕ) (v : E) (k : ℕ) :
    (singleBlock n v) k = if k = n then v else 0 := by
  have hae := (singleBlock_memLp n v).coeFn_toLp
  rw [ae_count_eq_iff] at hae
  exact hae k

theorem norm_singleBlock (n : ℕ) (v : E) : ‖singleBlock n v‖ = ‖v‖ := by
  unfold singleBlock
  rw [Lp.norm_toLp, eLpNorm_eq_lintegral_rpow_enorm_toReal (by norm_num) (by norm_num)]
  simp only [ENNReal.toReal_ofNat, one_div]
  rw [lintegral_count]
  have htsum : (∑' k : ℕ, ‖singleBlockFun n v k‖ₑ ^ (2 : ℝ)) = ‖v‖ₑ ^ (2 : ℝ) := by
    rw [tsum_eq_single n]
    · simp [singleBlockFun]
    · intro k hk; simp [singleBlockFun, hk]
  rw [htsum, ← ENNReal.rpow_mul, mul_inv_cancel₀ (by norm_num : (2 : ℝ) ≠ 0), ENNReal.rpow_one,
    toReal_enorm]

theorem blockDiagOp_singleBlock (T : ℕ → E →L[𝕜] E) (M : ℝ) (hM0 : 0 ≤ M) (hT : ∀ n, ‖T n‖ ≤ M)
    (n : ℕ) (v : E) :
    blockDiagOp T M hM0 hT (singleBlock n v) = singleBlock n (T n v) := by
  apply Lp.ext
  rw [ae_count_eq_iff]
  intro k
  rw [blockDiagOp_apply, singleBlock_apply, singleBlock_apply]
  split_ifs with hk
  · subst hk; rfl
  · simp

/-- `L²` norm squared of `f : L2Seq E` equals `∑' n, ‖f n‖ ^ 2`. -/
theorem norm_sq_eq_tsum (f : L2Seq E) :
    Summable (fun n : ℕ => ‖f n‖ ^ 2) ∧ ‖f‖ ^ 2 = ∑' n : ℕ, ‖f n‖ ^ 2 := by
  have hlt : eLpNorm f 2 countμ < ⊤ := (Lp.memLp f).eLpNorm_lt_top
  rw [eLpNorm_eq_lintegral_rpow_enorm_toReal (by norm_num) (by norm_num)] at hlt
  simp only [ENNReal.toReal_ofNat, one_div] at hlt
  rw [lintegral_count] at hlt
  have hsum_lt : (∑' n : ℕ, ‖f n‖ₑ ^ (2 : ℝ)) < ⊤ := by
    by_contra htop
    have heq : (∑' n : ℕ, ‖f n‖ₑ ^ (2 : ℝ)) = ⊤ := top_unique (le_of_not_gt htop)
    rw [heq, ENNReal.top_rpow_of_pos (by norm_num : (0 : ℝ) < 2⁻¹)] at hlt
    exact lt_irrefl _ hlt
  have hterm : ∀ n : ℕ, ‖f n‖ₑ ^ (2 : ℝ) = ENNReal.ofReal (‖f n‖ ^ 2) := by
    intro n
    rw [← ofReal_norm, ENNReal.ofReal_rpow_of_nonneg (norm_nonneg _) (by norm_num),
      Real.rpow_two]
  have hsum_ofReal : (∑' n : ℕ, ENNReal.ofReal (‖f n‖ ^ 2)) ≠ ⊤ := by
    simpa only [hterm] using hsum_lt.ne
  have hs : Summable (fun n : ℕ => ‖f n‖ ^ 2) :=
    ENNReal.summable_toReal hsum_ofReal |>.congr fun n => ENNReal.toReal_ofReal (sq_nonneg _)
  refine ⟨hs, ?_⟩
  rw [Lp.norm_def, eLpNorm_eq_lintegral_rpow_enorm_toReal (by norm_num) (by norm_num)]
  simp only [ENNReal.toReal_ofNat, one_div]
  rw [lintegral_count]
  have heq_tsum : (∑' n : ℕ, ‖f n‖ₑ ^ (2 : ℝ)) = ENNReal.ofReal (∑' n : ℕ, ‖f n‖ ^ 2) := by
    simp only [hterm]
    exact (ENNReal.ofReal_tsum_of_nonneg (fun n => sq_nonneg _) hs).symm
  rw [heq_tsum, ENNReal.ofReal_rpow_of_nonneg (tsum_nonneg fun n => sq_nonneg _) (by norm_num),
    ENNReal.toReal_ofReal (Real.rpow_nonneg (tsum_nonneg fun n => sq_nonneg _) _),
    ← Real.rpow_natCast, ← Real.rpow_mul (tsum_nonneg fun n => sq_nonneg _)]
  norm_num

/-- Finite-block truncation of `f : L2Seq E` to indices `n < m`. -/
def truncSeq (m : ℕ) (f : L2Seq E) : L2Seq E :=
  blockDiagOp (𝕜 := 𝕜) (fun n => if n < m then ContinuousLinearMap.id 𝕜 E else 0) 1 zero_le_one
    (fun n => by
      split_ifs
      · exact ContinuousLinearMap.norm_id_le
      · simp) f

theorem tendsto_truncSeq (f : L2Seq E) :
    Tendsto (fun m : ℕ => truncSeq (𝕜 := 𝕜) m f) atTop (𝓝 f) := by
  obtain ⟨hs, _⟩ := norm_sq_eq_tsum f
  rw [Metric.tendsto_atTop]
  intro ε hε
  have htail : Tendsto (fun m : ℕ => ∑' n : ℕ, ‖f (n + m)‖ ^ 2) atTop (𝓝 0) := by
    have hsplit : ∀ m : ℕ, ∑' n : ℕ, ‖f (n + m)‖ ^ 2 =
        (∑' n : ℕ, ‖f n‖ ^ 2) - ∑ n ∈ Finset.range m, ‖f n‖ ^ 2 := by
      intro m; linarith [hs.sum_add_tsum_nat_add m]
    have htend_part : Tendsto (fun m : ℕ => ∑ n ∈ Finset.range m, ‖f n‖ ^ 2) atTop
        (𝓝 (∑' n : ℕ, ‖f n‖ ^ 2)) := hs.hasSum.tendsto_sum_nat
    have hsub_t := (tendsto_const_nhds (x := ∑' n : ℕ, ‖f n‖ ^ 2)).sub htend_part
    rw [sub_self] at hsub_t
    exact hsub_t.congr fun m => (hsplit m).symm
  rw [Metric.tendsto_atTop] at htail
  obtain ⟨N, hN⟩ := htail (ε ^ 2) (sq_pos_of_pos hε)
  refine ⟨N, fun m hm => ?_⟩
  rw [dist_eq_norm]
  have hdiff_sq : ‖truncSeq (𝕜 := 𝕜) m f - f‖ ^ 2 = ∑' n : ℕ, ‖f (n + m)‖ ^ 2 := by
    have hsq := (norm_sq_eq_tsum (truncSeq (𝕜 := 𝕜) m f - f)).2
    have heval : ∀ n : ℕ, ‖(truncSeq (𝕜 := 𝕜) m f - f) n‖ ^ 2 =
        if n < m then 0 else ‖f n‖ ^ 2 := by
      intro n
      have hsub := Lp.coeFn_sub (truncSeq (𝕜 := 𝕜) m f) f
      rw [ae_count_eq_iff] at hsub
      rw [hsub n, Pi.sub_apply, truncSeq, blockDiagOp_apply]
      split_ifs <;> simp
    rw [hsq]
    have hhs : Summable (fun n : ℕ => ‖(truncSeq (𝕜 := 𝕜) m f - f) n‖ ^ 2) :=
      (norm_sq_eq_tsum _).1
    rw [← hhs.sum_add_tsum_nat_add m]
    have hpref : ∑ n ∈ Finset.range m, ‖(truncSeq (𝕜 := 𝕜) m f - f) n‖ ^ 2 = 0 := by
      refine Finset.sum_eq_zero fun n hn => ?_
      rw [heval n, if_pos (Finset.mem_range.mp hn)]
    rw [hpref, zero_add]
    refine tsum_congr fun n => ?_
    rw [heval (n + m), if_neg (by omega)]
  have hlt := hN m hm
  rw [Real.dist_eq, sub_zero, abs_of_nonneg (tsum_nonneg fun n => sq_nonneg _)] at hlt
  rw [← hdiff_sq] at hlt
  nlinarith [norm_nonneg (truncSeq (𝕜 := 𝕜) m f - f), hε]

/-- Finite-rank block-diagonal operator (`T n = 0` for `n ≥ m`) is compact when `E` is
finite-dimensional (hence `Fin m → E` is locally compact). -/
theorem isCompactOperator_blockDiag_finite [ProperSpace E]
    (T : ℕ → E →L[𝕜] E) (M : ℝ) (hM0 : 0 ≤ M) (hT : ∀ n, ‖T n‖ ≤ M) (m : ℕ)
    (hvan : ∀ n ≥ m, T n = 0) :
    IsCompactOperator (blockDiagOp T M hM0 hT) := by
  let P : L2Seq E →L[𝕜] (Fin m → E) :=
    ContinuousLinearMap.pi fun j : Fin m =>
      (T j.val).comp
        (LinearMap.mkContinuous
          ({ toFun := fun f : L2Seq E => f j.val
             map_add' := fun f g => by
               have h := Lp.coeFn_add f g; rw [ae_count_eq_iff] at h; exact h j.val
             map_smul' := fun c f => by
               have h := Lp.coeFn_smul c f; rw [ae_count_eq_iff] at h; exact h j.val } :
            L2Seq E →ₗ[𝕜] E)
          1
          (fun f => by
            change ‖f j.val‖ ≤ 1 * ‖f‖
            rw [one_mul]
            obtain ⟨hs, hsq⟩ := norm_sq_eq_tsum f
            have hle : ‖f j.val‖ ^ 2 ≤ ‖f‖ ^ 2 := by
              rw [hsq]
              exact Summable.le_tsum hs j.val (fun _ _ => sq_nonneg _)
            nlinarith [norm_nonneg (f j.val), norm_nonneg f]))
  let emb : (Fin m → E) →L[𝕜] L2Seq E :=
    ∑ j : Fin m,
      (LinearMap.mkContinuous
        ({ toFun := fun v : E => singleBlock j.val v
           map_add' := fun u v => by
             apply Lp.ext; rw [ae_count_eq_iff]; intro k
             have h := Lp.coeFn_add (singleBlock j.val u) (singleBlock j.val v)
             rw [ae_count_eq_iff] at h
             rw [h k, Pi.add_apply, singleBlock_apply, singleBlock_apply, singleBlock_apply]
             split_ifs <;> simp
           map_smul' := fun c v => by
             apply Lp.ext; rw [ae_count_eq_iff]; intro k
             simp only [RingHom.id_apply]
             have h := Lp.coeFn_smul c (singleBlock j.val v)
             rw [ae_count_eq_iff] at h
             rw [h k, Pi.smul_apply, singleBlock_apply, singleBlock_apply]
             split_ifs <;> simp } :
          E →ₗ[𝕜] L2Seq E)
        1
        (fun v => by change ‖singleBlock j.val v‖ ≤ 1 * ‖v‖; rw [one_mul, norm_singleBlock])).comp
          (ContinuousLinearMap.proj j)
  have hcomp_eq : (blockDiagOp T M hM0 hT : L2Seq E → L2Seq E) = emb ∘ P := by
    funext f
    apply Lp.ext
    rw [ae_count_eq_iff]
    intro k
    rw [Function.comp_apply, blockDiagOp_apply]
    have hemb : (emb (P f)) k = ∑ j : Fin m, (singleBlock j.val (T j.val (f j.val))) k := by
      dsimp [emb, P]
      rw [ContinuousLinearMap.sum_apply]
      have hfin : ∀ (s : Finset (Fin m)) (g : Fin m → L2Seq E),
          (∑ j ∈ s, g j) k = ∑ j ∈ s, (g j) k := by
        intro s g
        induction s using Finset.cons_induction with
        | empty =>
          have h0 : (0 : L2Seq E) k = 0 := by
            have := Lp.coeFn_zero E 2 countμ; rw [ae_count_eq_iff] at this; exact this k
          simpa using h0
        | cons a s ha ih =>
          rw [Finset.sum_cons, Finset.sum_cons]
          have hadd := Lp.coeFn_add (g a) (∑ j ∈ s, g j)
          rw [ae_count_eq_iff] at hadd
          rw [hadd k, Pi.add_apply, ih]
      rw [hfin]
      rfl
    rw [hemb]
    by_cases hkm : k < m
    · rw [Finset.sum_eq_single (⟨k, hkm⟩ : Fin m)]
      · simp [singleBlock_apply]
      · intro j _ hjk
        have hne : k ≠ j.val := fun h => hjk (Fin.ext h.symm)
        simp [singleBlock_apply, hne]
      · intro h; exact absurd (Finset.mem_univ _) h
    · rw [hvan k (not_lt.mp hkm), ContinuousLinearMap.zero_apply]
      symm
      refine Finset.sum_eq_zero fun j _ => ?_
      have hne : k ≠ j.val := by omega
      simp [singleBlock_apply, hne]
  rw [hcomp_eq]
  exact (isCompactOperator_of_locallyCompactSpace_dom P).clm_comp emb

/-- Norm-limit compactness criterion: if `‖T n‖ → 0` and `E` is finite-dimensional, then
`blockDiagOp T` is a compact operator on `Lp E 2 Measure.count`. -/
theorem isCompactOperator_blockDiag_of_tendsto_zero [ProperSpace E]
    (T : ℕ → E →L[𝕜] E) (M : ℝ) (hM0 : 0 ≤ M) (hT : ∀ n, ‖T n‖ ≤ M)
    (htend : Tendsto (fun n : ℕ => ‖T n‖) atTop (𝓝 0)) :
    IsCompactOperator (blockDiagOp T M hM0 hT) := by
  let Tm : ℕ → ℕ → E →L[𝕜] E := fun m n => if n < m then T n else 0
  have hTm_bound : ∀ m n, ‖Tm m n‖ ≤ M := fun m n => by
    dsimp [Tm]
    split_ifs
    · exact hT n
    · simp [hM0]
  let Fm : ℕ → (L2Seq E →L[𝕜] L2Seq E) := fun m => blockDiagOp (Tm m) M hM0 (hTm_bound m)
  have hFm_comp : ∀ m, IsCompactOperator (Fm m) := fun m =>
    isCompactOperator_blockDiag_finite (Tm m) M hM0 (hTm_bound m) m (fun n hn => by
      dsimp [Tm]; exact if_neg (not_lt.mpr hn))
  have hFm_tend : Tendsto Fm atTop (𝓝 (blockDiagOp T M hM0 hT)) := by
    rw [Metric.tendsto_atTop]
    intro ε hε
    rw [Metric.tendsto_atTop] at htend
    obtain ⟨N, hN⟩ := htend (ε / 2) (half_pos hε)
    refine ⟨N, fun m hm => ?_⟩
    rw [dist_eq_norm]
    have hdiff_bound : ∀ n : ℕ, ‖(if n < m then (0 : E →L[𝕜] E) else -(T n))‖ ≤ ε / 2 := fun n => by
      split_ifs with hnm
      · simp [(half_pos hε).le]
      · rw [norm_neg]
        have hle := hN n (hm.trans (not_lt.mp hnm))
        rw [Real.dist_eq, sub_zero, abs_of_nonneg (norm_nonneg _)] at hle
        exact hle.le
    have hdiff_eq : Fm m - blockDiagOp T M hM0 hT =
        blockDiagOp (fun n => if n < m then 0 else -(T n)) (ε / 2) (half_pos hε).le hdiff_bound := by
      apply ContinuousLinearMap.ext
      intro f
      apply Lp.ext
      rw [ae_count_eq_iff]
      intro k
      have hsub := Lp.coeFn_sub (Fm m f) (blockDiagOp T M hM0 hT f)
      rw [ae_count_eq_iff] at hsub
      rw [ContinuousLinearMap.sub_apply, hsub k, Pi.sub_apply, blockDiagOp_apply,
        blockDiagOp_apply, blockDiagOp_apply]
      dsimp [Tm]
      split_ifs <;> simp
    rw [hdiff_eq]
    have hle := blockDiagOp_norm_le (𝕜 := 𝕜) (fun n => if n < m then 0 else -(T n)) (ε / 2)
      (half_pos hε).le hdiff_bound
    linarith
  exact isCompactOperator_of_tendsto hFm_tend (Eventually.of_forall hFm_comp)

end BlockDiag

/-! ## Section 3: Concrete Rotation-Block Operator `K_∞`, Complexification, and Spectrum -/

abbrev R2 := EuclideanSpace ℝ (Fin 2)
abbrev C2 := EuclideanSpace ℂ (Fin 2)
abbrev HilbR := L2Seq R2
abbrev HilbC := L2Seq C2

/-- Planar rotation `R(θ)` on `ℝ² = EuclideanSpace ℝ (Fin 2)`. -/
def rot2R (θ : ℝ) : R2 →L[ℝ] R2 :=
  LinearMap.mkContinuous
    { toFun := fun v => WithLp.toLp 2 ![Real.cos θ * v 0 - Real.sin θ * v 1,
        Real.sin θ * v 0 + Real.cos θ * v 1]
      map_add' := fun u v => by ext i; fin_cases i <;> simp <;> ring
      map_smul' := fun r v => by ext i; fin_cases i <;> simp <;> ring }
    1
    (fun v => by
      change ‖WithLp.toLp 2 ![Real.cos θ * v 0 - Real.sin θ * v 1,
          Real.sin θ * v 0 + Real.cos θ * v 1]‖ ≤ 1 * ‖v‖
      rw [one_mul]
      suffices hsq : ‖WithLp.toLp 2 ![Real.cos θ * v 0 - Real.sin θ * v 1,
          Real.sin θ * v 0 + Real.cos θ * v 1]‖ ^ 2 = ‖v‖ ^ 2 by
        nlinarith [norm_nonneg (WithLp.toLp 2 ![Real.cos θ * v 0 - Real.sin θ * v 1,
          Real.sin θ * v 0 + Real.cos θ * v 1]), norm_nonneg v]
      simp only [EuclideanSpace.norm_sq_eq, Fin.sum_univ_two, Real.norm_eq_abs, sq_abs,
        Matrix.cons_val_zero, Matrix.cons_val_one, Matrix.head_cons]
      have hcs := Real.sin_sq_add_cos_sq θ
      nlinarith)

theorem rot2R_norm_eq (θ : ℝ) (v : R2) : ‖rot2R θ v‖ = ‖v‖ := by
  suffices hsq : ‖rot2R θ v‖ ^ 2 = ‖v‖ ^ 2 by nlinarith [norm_nonneg (rot2R θ v), norm_nonneg v]
  simp only [rot2R, LinearMap.mkContinuous_apply, LinearMap.coe_mk, AddHom.coe_mk,
    EuclideanSpace.norm_sq_eq, Fin.sum_univ_two, Real.norm_eq_abs, sq_abs,
    Matrix.cons_val_zero, Matrix.cons_val_one, Matrix.head_cons]
  have hcs := Real.sin_sq_add_cos_sq θ
  nlinarith

theorem rot2R_comp_neg (θ : ℝ) (v : R2) : rot2R θ (rot2R (-θ) v) = v := by
  ext i
  fin_cases i <;>
    simp [rot2R, Real.cos_neg, Real.sin_neg]
  · linear_combination (v.ofLp 0) * Real.sin_sq_add_cos_sq θ
  · linear_combination (v.ofLp 1) * Real.sin_sq_add_cos_sq θ

/-- Complexified planar rotation `R_ℂ(θ)` on `ℂ² = EuclideanSpace ℂ (Fin 2)`. -/
def rot2C (θ : ℝ) : C2 →L[ℂ] C2 :=
  LinearMap.mkContinuous
    { toFun := fun v => WithLp.toLp 2 ![(Real.cos θ : ℂ) * v 0 - (Real.sin θ : ℂ) * v 1,
        (Real.sin θ : ℂ) * v 0 + (Real.cos θ : ℂ) * v 1]
      map_add' := fun u v => by ext i; fin_cases i <;> simp <;> ring
      map_smul' := fun r v => by ext i; fin_cases i <;> simp <;> ring }
    1
    (fun v => by
      change ‖WithLp.toLp 2 ![(Real.cos θ : ℂ) * v 0 - (Real.sin θ : ℂ) * v 1,
          (Real.sin θ : ℂ) * v 0 + (Real.cos θ : ℂ) * v 1]‖ ≤ 1 * ‖v‖
      rw [one_mul]
      suffices hsq : ‖WithLp.toLp 2 ![(Real.cos θ : ℂ) * v 0 - (Real.sin θ : ℂ) * v 1,
          (Real.sin θ : ℂ) * v 0 + (Real.cos θ : ℂ) * v 1]‖ ^ 2 = ‖v‖ ^ 2 by
        nlinarith [norm_nonneg (WithLp.toLp 2 ![(Real.cos θ : ℂ) * v 0 - (Real.sin θ : ℂ) * v 1,
          (Real.sin θ : ℂ) * v 0 + (Real.cos θ : ℂ) * v 1]), norm_nonneg v]
      simp only [EuclideanSpace.norm_sq_eq, Fin.sum_univ_two, Complex.sq_norm,
        Complex.normSq_apply, Matrix.cons_val_zero, Matrix.cons_val_one, Matrix.head_cons,
        Complex.sub_re, Complex.sub_im, Complex.add_re, Complex.add_im,
        Complex.mul_re, Complex.mul_im, Complex.ofReal_re, Complex.ofReal_im]
      have hcs := Real.sin_sq_add_cos_sq θ
      nlinarith)

theorem rot2C_norm_eq (θ : ℝ) (v : C2) : ‖rot2C θ v‖ = ‖v‖ := by
  suffices hsq : ‖rot2C θ v‖ ^ 2 = ‖v‖ ^ 2 by nlinarith [norm_nonneg (rot2C θ v), norm_nonneg v]
  simp only [rot2C, LinearMap.mkContinuous_apply, LinearMap.coe_mk, AddHom.coe_mk,
    EuclideanSpace.norm_sq_eq, Fin.sum_univ_two, Complex.sq_norm, Complex.normSq_apply,
    Matrix.cons_val_zero, Matrix.cons_val_one, Matrix.head_cons,
    Complex.sub_re, Complex.sub_im, Complex.add_re, Complex.add_im,
    Complex.mul_re, Complex.mul_im, Complex.ofReal_re, Complex.ofReal_im]
  have hcs := Real.sin_sq_add_cos_sq θ
  nlinarith

/-- Explicit complex eigenvectors `v_+ = (1, -i)` and `v_- = (1, i)` of `rot2C θ`. -/
def eigVecPlus : C2 := WithLp.toLp 2 ![(1 : ℂ), -Complex.I]
def eigVecMinus : C2 := WithLp.toLp 2 ![(1 : ℂ), Complex.I]

theorem eigVecPlus_ne_zero : eigVecPlus ≠ 0 := by
  intro h
  have := congrFun (congrArg WithLp.ofLp h) 0
  simp [eigVecPlus] at this

theorem eigVecMinus_ne_zero : eigVecMinus ≠ 0 := by
  intro h
  have := congrFun (congrArg WithLp.ofLp h) 0
  simp [eigVecMinus] at this

theorem rot2C_eigVecPlus (θ : ℝ) :
    rot2C θ eigVecPlus = Complex.exp ((θ : ℂ) * Complex.I) • eigVecPlus := by
  ext i
  fin_cases i <;>
    simp [rot2C, eigVecPlus, Complex.exp_mul_I, ← Complex.ofReal_cos, ← Complex.ofReal_sin] <;>
    ring_nf <;> simp [Complex.I_sq] <;> ring

theorem rot2C_eigVecMinus (θ : ℝ) :
    rot2C θ eigVecMinus = Complex.exp (-((θ : ℂ) * Complex.I)) • eigVecMinus := by
  have hneg : Complex.exp (-((θ : ℂ) * Complex.I)) =
      (Real.cos θ : ℂ) - (Real.sin θ : ℂ) * Complex.I := by
    have : -((θ : ℂ) * Complex.I) = ((-θ : ℝ) : ℂ) * Complex.I := by push_cast; ring
    rw [this, Complex.exp_mul_I, ← Complex.ofReal_cos, ← Complex.ofReal_sin,
      Real.cos_neg, Real.sin_neg]
    push_cast; ring
  ext i
  fin_cases i <;> simp [rot2C, eigVecMinus, hneg] <;> ring_nf <;> simp [Complex.I_sq] <;> ring

/-- Explicit `2×2` block resolvent `(μ I - λ rot2C θ)⁻¹` via the orthogonal eigenbasis
`{v_+, v_-}`, with exact operator norm bound `≤ δ⁻¹` whenever `δ ≤ ‖μ - λ e^{±iθ}‖`. -/
private theorem blockResolvent2C_lin_bound (μ : ℂ) (lam θ : ℝ) (δ : ℝ) (hδ : 0 < δ)
    (hp : δ ≤ ‖μ - (lam : ℂ) * Complex.exp ((θ : ℂ) * Complex.I)‖)
    (hm : δ ≤ ‖μ - (lam : ℂ) * Complex.exp (-((θ : ℂ) * Complex.I))‖) (v : C2) :
    ‖(((v 0 + Complex.I * v 1) / 2) / (μ - (lam : ℂ) * Complex.exp ((θ : ℂ) * Complex.I))) • eigVecPlus +
      (((v 0 - Complex.I * v 1) / 2) / (μ - (lam : ℂ) * Complex.exp (-((θ : ℂ) * Complex.I)))) • eigVecMinus‖ ≤
      δ⁻¹ * ‖v‖ := by
  let dPlus := μ - (lam : ℂ) * Complex.exp ((θ : ℂ) * Complex.I)
  let dMinus := μ - (lam : ℂ) * Complex.exp (-((θ : ℂ) * Complex.I))
  set a := ((v 0 + Complex.I * v 1) / 2) / dPlus
  set b := ((v 0 - Complex.I * v 1) / 2) / dMinus
  suffices hsq : ‖a • eigVecPlus + b • eigVecMinus‖ ^ 2 ≤ (δ⁻¹ * ‖v‖) ^ 2 by
    nlinarith [norm_nonneg (a • eigVecPlus + b • eigVecMinus),
      mul_nonneg (inv_nonneg.mpr hδ.le) (norm_nonneg v)]
  have hlhs : ‖a • eigVecPlus + b • eigVecMinus‖ ^ 2 = 2 * (‖a‖ ^ 2 + ‖b‖ ^ 2) := by
    simp only [EuclideanSpace.norm_sq_eq, Fin.sum_univ_two, PiLp.add_apply, PiLp.smul_apply,
      smul_eq_mul, eigVecPlus, eigVecMinus, Matrix.cons_val_zero, Matrix.cons_val_one,
      mul_one, Complex.sq_norm, Complex.normSq_apply,
      Complex.add_re, Complex.add_im, Complex.mul_re, Complex.mul_im,
      Complex.neg_re, Complex.neg_im, Complex.I_re, Complex.I_im,
      Complex.one_re, Complex.one_im]
    ring
  have ha_le : ‖a‖ ≤ δ⁻¹ * (‖v 0 + Complex.I * v 1‖ / 2) := by
    dsimp [a]; rw [norm_div, norm_div, Complex.norm_ofNat]
    have hinv : ‖dPlus‖⁻¹ ≤ δ⁻¹ := inv_anti₀ hδ hp
    rw [div_eq_inv_mul]
    exact mul_le_mul_of_nonneg_right hinv (by positivity)
  have hb_le : ‖b‖ ≤ δ⁻¹ * (‖v 0 - Complex.I * v 1‖ / 2) := by
    dsimp [b]; rw [norm_div, norm_div, Complex.norm_ofNat]
    have hinv : ‖dMinus‖⁻¹ ≤ δ⁻¹ := inv_anti₀ hδ hm
    rw [div_eq_inv_mul]
    exact mul_le_mul_of_nonneg_right hinv (by positivity)
  have hpara : ‖v 0 + Complex.I * v 1‖ ^ 2 + ‖v 0 - Complex.I * v 1‖ ^ 2 = 2 * ‖v‖ ^ 2 := by
    simp only [EuclideanSpace.norm_sq_eq, Fin.sum_univ_two, Complex.sq_norm,
      Complex.normSq_apply, Complex.add_re, Complex.add_im, Complex.sub_re, Complex.sub_im,
      Complex.mul_re, Complex.mul_im, Complex.I_re, Complex.I_im]
    ring
  have ha_sq : ‖a‖ ^ 2 ≤ δ⁻¹ ^ 2 * (‖v 0 + Complex.I * v 1‖ ^ 2 / 4) := by
    have := pow_le_pow_left₀ (norm_nonneg a) ha_le 2
    linarith [show (δ⁻¹ * (‖v 0 + Complex.I * v 1‖ / 2)) ^ 2 =
      δ⁻¹ ^ 2 * (‖v 0 + Complex.I * v 1‖ ^ 2 / 4) by ring]
  have hb_sq : ‖b‖ ^ 2 ≤ δ⁻¹ ^ 2 * (‖v 0 - Complex.I * v 1‖ ^ 2 / 4) := by
    have := pow_le_pow_left₀ (norm_nonneg b) hb_le 2
    linarith [show (δ⁻¹ * (‖v 0 - Complex.I * v 1‖ / 2)) ^ 2 =
      δ⁻¹ ^ 2 * (‖v 0 - Complex.I * v 1‖ ^ 2 / 4) by ring]
  rw [hlhs, mul_pow]
  nlinarith

def blockResolvent2C (μ : ℂ) (lam θ : ℝ) (δ : ℝ) (hδ : 0 < δ)
    (hp : δ ≤ ‖μ - (lam : ℂ) * Complex.exp ((θ : ℂ) * Complex.I)‖)
    (hm : δ ≤ ‖μ - (lam : ℂ) * Complex.exp (-((θ : ℂ) * Complex.I))‖) : C2 →L[ℂ] C2 :=
  LinearMap.mkContinuous
    { toFun := fun v =>
        (((v 0 + Complex.I * v 1) / 2) / (μ - (lam : ℂ) * Complex.exp ((θ : ℂ) * Complex.I))) • eigVecPlus +
        (((v 0 - Complex.I * v 1) / 2) / (μ - (lam : ℂ) * Complex.exp (-((θ : ℂ) * Complex.I)))) • eigVecMinus
      map_add' := fun u v => by
        ext i; fin_cases i <;> simp [eigVecPlus, eigVecMinus] <;> ring
      map_smul' := fun r v => by
        ext i; fin_cases i <;> simp [eigVecPlus, eigVecMinus] <;> ring }
    δ⁻¹ (blockResolvent2C_lin_bound μ lam θ δ hδ hp hm)

theorem blockResolvent2C_norm_le (μ : ℂ) (lam θ : ℝ) (δ : ℝ) (hδ : 0 < δ)
    (hp : δ ≤ ‖μ - (lam : ℂ) * Complex.exp ((θ : ℂ) * Complex.I)‖)
    (hm : δ ≤ ‖μ - (lam : ℂ) * Complex.exp (-((θ : ℂ) * Complex.I))‖) :
    ‖blockResolvent2C μ lam θ δ hδ hp hm‖ ≤ δ⁻¹ :=
  LinearMap.mkContinuous_norm_le _ (inv_nonneg.mpr hδ.le)
    (blockResolvent2C_lin_bound μ lam θ δ hδ hp hm)

/-- Parameters of the infinite-dimensional compact rotation-block model (`Def 2`). -/
structure HilbertCompactParams where
  q : ℝ
  hq0 : 0 < q
  hq1 : q < 1
  lam : ℕ → ℝ
  hlam_ne : ∀ n, lam n ≠ 0
  hlam_le : ∀ n, |lam n| ≤ q
  hlam_sup : ∀ ε > 0, ∃ n, q - ε < |lam n|
  hlam_l2 : Summable (fun n : ℕ => (lam n) ^ 2)
  theta : ℕ → ℝ
  htheta0 : ∀ n, 0 < theta n
  htheta1 : ∀ n, theta n < Real.pi

theorem HilbertCompactParams.tendsto_lam_zero (P : HilbertCompactParams) :
    Tendsto (fun n : ℕ => |P.lam n|) atTop (𝓝 0) := by
  have hsq : Tendsto (fun n : ℕ => (P.lam n) ^ 2) atTop (𝓝 0) := P.hlam_l2.tendsto_atTop_zero
  have hsqrt := (Real.continuous_sqrt.tendsto 0).comp hsq
  simp only [Real.sqrt_zero, Function.comp_def, Real.sqrt_sq_eq_abs] at hsqrt
  exact hsqrt

/-- Real compact block-diagonal operator `K_∞ : HilbR →L[ℝ] HilbR`. -/
def KinfR (P : HilbertCompactParams) : HilbR →L[ℝ] HilbR :=
  blockDiagOp (𝕜 := ℝ) (fun n => P.lam n • rot2R (P.theta n)) P.q P.hq0.le fun n => by
    apply ContinuousLinearMap.opNorm_le_bound _ P.hq0.le
    intro v
    rw [ContinuousLinearMap.smul_apply, norm_smul, Real.norm_eq_abs, rot2R_norm_eq]
    exact mul_le_mul_of_nonneg_right (P.hlam_le n) (norm_nonneg v)

/-- Complexified compact block-diagonal operator `K_∞,ℂ : HilbC →L[ℂ] HilbC`. -/
def KinfC (P : HilbertCompactParams) : HilbC →L[ℂ] HilbC :=
  blockDiagOp (𝕜 := ℂ) (fun n => (P.lam n : ℂ) • rot2C (P.theta n)) P.q P.hq0.le fun n => by
    apply ContinuousLinearMap.opNorm_le_bound _ P.hq0.le
    intro v
    rw [ContinuousLinearMap.smul_apply, norm_smul, Complex.norm_real, Real.norm_eq_abs,
      rot2C_norm_eq]
    exact mul_le_mul_of_nonneg_right (P.hlam_le n) (norm_nonneg v)

/-- Constant subspace `N` (block `n = 0`) and its orthogonal complement `Nᗮ` (blocks `n ≥ 1`). -/
def constBlockSubspace : Submodule ℝ HilbR where
  carrier := {f : HilbR | ∀ n ≥ 1, f n = 0}
  add_mem' := fun {f g} hf hg n hn => by
    have h := Lp.coeFn_add f g; rw [ae_count_eq_iff] at h
    rw [h n, Pi.add_apply, hf n hn, hg n hn, add_zero]
  zero_mem' n _ := by
    have h := Lp.coeFn_zero R2 2 countμ; rw [ae_count_eq_iff] at h; exact h n
  smul_mem' c f hf n hn := by
    have h := Lp.coeFn_smul c f; rw [ae_count_eq_iff] at h
    rw [h n, Pi.smul_apply, hf n hn, smul_zero]

def nonconstSubspace : Submodule ℝ HilbR where
  carrier := {f : HilbR | f 0 = 0}
  add_mem' := fun {f g} hf hg => by
    change (f + g) 0 = 0
    have h := Lp.coeFn_add f g; rw [ae_count_eq_iff] at h
    rw [h 0, Pi.add_apply, hf, hg, add_zero]
  zero_mem' := by
    change (0 : HilbR) 0 = 0
    have h := Lp.coeFn_zero R2 2 countμ; rw [ae_count_eq_iff] at h; exact h 0
  smul_mem' c f hf := by
    change (c • f) 0 = 0
    have h := Lp.coeFn_smul c f; rw [ae_count_eq_iff] at h
    rw [h 0, Pi.smul_apply, hf, smul_zero]

/-- Exact complexified spectrum of `KinfC P`:
`spectrum ℂ (KinfC P) = {0} ∪ {λ_n e^{±iθ_n} : n ≥ 0}`. -/
theorem KinfC_spectrum (P : HilbertCompactParams) :
    spectrum ℂ (KinfC P) = {0} ∪ {μ : ℂ | ∃ n : ℕ,
      μ = (P.lam n : ℂ) * Complex.exp ((P.theta n : ℂ) * Complex.I) ∨
      μ = (P.lam n : ℂ) * Complex.exp (-((P.theta n : ℂ) * Complex.I))} := by
  ext μ
  constructor
  · -- μ ∈ spectrum ℂ (KinfC P) → μ ∈ specSet (contrapositive: μ ∉ specSet → invertible)
    intro hmem
    by_contra hnot
    have hμ0 : μ ≠ 0 := fun h => hnot (Or.inl h)
    have hμ_pos : 0 < ‖μ‖ := norm_pos_iff.mpr hμ0
    have htend := P.tendsto_lam_zero
    rw [Metric.tendsto_atTop] at htend
    obtain ⟨N, hN⟩ := htend (‖μ‖ / 2) (half_pos hμ_pos)
    have hpos_all : ∀ n : ℕ,
        0 < ‖μ - (P.lam n : ℂ) * Complex.exp ((P.theta n : ℂ) * Complex.I)‖ ∧
        0 < ‖μ - (P.lam n : ℂ) * Complex.exp (-((P.theta n : ℂ) * Complex.I))‖ := by
      intro n
      constructor <;> apply norm_pos_iff.mpr <;> intro h0
      · exact hnot (Or.inr ⟨n, Or.inl (sub_eq_zero.mp h0)⟩)
      · exact hnot (Or.inr ⟨n, Or.inr (sub_eq_zero.mp h0)⟩)
    let distAt : ℕ → ℝ := fun n =>
      min ‖μ - (P.lam n : ℂ) * Complex.exp ((P.theta n : ℂ) * Complex.I)‖
          ‖μ - (P.lam n : ℂ) * Complex.exp (-((P.theta n : ℂ) * Complex.I))‖
    have hdist_pos : ∀ n, 0 < distAt n := fun n => lt_min (hpos_all n).1 (hpos_all n).2
    let S : Finset ℝ := insert (‖μ‖ / 2) ((Finset.range N).image distAt)
    have hSne : S.Nonempty := ⟨‖μ‖ / 2, Finset.mem_insert_self _ _⟩
    set δ := S.min' hSne
    have hδ_pos : 0 < δ := by
      have hmemS : δ ∈ S := Finset.min'_mem S hSne
      rcases Finset.mem_insert.mp hmemS with h | h
      · rw [h]; exact half_pos hμ_pos
      · rcases Finset.mem_image.mp h with ⟨n, _, hdn⟩
        rw [← hdn]; exact hdist_pos n
    have hδ_le : ∀ n : ℕ,
        δ ≤ ‖μ - (P.lam n : ℂ) * Complex.exp ((P.theta n : ℂ) * Complex.I)‖ ∧
        δ ≤ ‖μ - (P.lam n : ℂ) * Complex.exp (-((P.theta n : ℂ) * Complex.I))‖ := by
      intro n
      by_cases hn : n < N
      · have hmem' : distAt n ∈ S :=
          Finset.mem_insert_of_mem (Finset.mem_image_of_mem distAt (Finset.mem_range.mpr hn))
        have hle : δ ≤ distAt n := Finset.min'_le S _ hmem'
        exact ⟨hle.trans (min_le_left _ _), hle.trans (min_le_right _ _)⟩
      · have hle_half : δ ≤ ‖μ‖ / 2 := Finset.min'_le S _ (Finset.mem_insert_self _ _)
        have hlam_small : |P.lam n| < ‖μ‖ / 2 := by
          have := hN n (not_lt.mp hn)
          simpa [Real.dist_eq, abs_of_nonneg (abs_nonneg _)] using this
        have hnorm_p : ‖(P.lam n : ℂ) * Complex.exp ((P.theta n : ℂ) * Complex.I)‖ = |P.lam n| := by
          rw [norm_mul, Complex.norm_real, Real.norm_eq_abs, Complex.norm_exp_ofReal_mul_I, mul_one]
        have hnorm_m : ‖(P.lam n : ℂ) * Complex.exp (-((P.theta n : ℂ) * Complex.I))‖ = |P.lam n| := by
          have : -((P.theta n : ℂ) * Complex.I) = ((-P.theta n : ℝ) : ℂ) * Complex.I := by push_cast; ring
          rw [this, norm_mul, Complex.norm_real, Real.norm_eq_abs, Complex.norm_exp_ofReal_mul_I, mul_one]
        have h1 : ‖μ‖ - |P.lam n| ≤ ‖μ - (P.lam n : ℂ) * Complex.exp ((P.theta n : ℂ) * Complex.I)‖ := by
          rw [← hnorm_p]; exact norm_sub_norm_le _ _
        have h2 : ‖μ‖ - |P.lam n| ≤ ‖μ - (P.lam n : ℂ) * Complex.exp (-((P.theta n : ℂ) * Complex.I))‖ := by
          rw [← hnorm_m]; exact norm_sub_norm_le _ _
        exact ⟨by linarith, by linarith⟩
    let R : HilbC →L[ℂ] HilbC :=
      blockDiagOp (𝕜 := ℂ)
        (fun n => blockResolvent2C μ (P.lam n) (P.theta n) δ hδ_pos (hδ_le n).1 (hδ_le n).2)
        δ⁻¹ (inv_nonneg.mpr hδ_pos.le)
        (fun n => blockResolvent2C_norm_le μ (P.lam n) (P.theta n) δ hδ_pos (hδ_le n).1 (hδ_le n).2)
    let A : HilbC →L[ℂ] HilbC := algebraMap ℂ (HilbC →L[ℂ] HilbC) μ - KinfC P
    have hblock_inv : ∀ (n : ℕ) (v : C2),
        (μ • v - (P.lam n : ℂ) • rot2C (P.theta n) v) =
          let dPlus := μ - (P.lam n : ℂ) * Complex.exp ((P.theta n : ℂ) * Complex.I)
          let dMinus := μ - (P.lam n : ℂ) * Complex.exp (-((P.theta n : ℂ) * Complex.I))
          (dPlus * ((v 0 + Complex.I * v 1) / 2)) • eigVecPlus +
          (dMinus * ((v 0 - Complex.I * v 1) / 2)) • eigVecMinus := by
      intro n v
      have hv : v = ((v 0 + Complex.I * v 1) / 2) • eigVecPlus +
          ((v 0 - Complex.I * v 1) / 2) • eigVecMinus := by
        ext i; fin_cases i <;> simp [eigVecPlus, eigVecMinus] <;> ring_nf <;> simp [Complex.I_sq] <;> ring
      conv_lhs => rw [hv]
      rw [smul_add, map_add, map_smul, map_smul, rot2C_eigVecPlus, rot2C_eigVecMinus,
        smul_add, smul_smul, smul_smul, smul_smul, smul_smul, smul_smul, smul_smul]
      ext i; fin_cases i <;> simp [eigVecPlus, eigVecMinus] <;> ring_nf <;> simp [Complex.I_sq] <;> ring
    have hcoord : ∀ (a b : ℂ),
        let w : C2 := a • eigVecPlus + b • eigVecMinus
        (w 0 + Complex.I * w 1) / 2 = a ∧ (w 0 - Complex.I * w 1) / 2 = b := by
      intro a b
      constructor <;> (simp [eigVecPlus, eigVecMinus]; ring_nf; simp [Complex.I_sq]; ring)
    have hrecon : ∀ v : C2,
        ((v 0 + Complex.I * v 1) / 2) • eigVecPlus +
          ((v 0 - Complex.I * v 1) / 2) • eigVecMinus = v := by
      intro v
      ext i; fin_cases i <;> simp [eigVecPlus, eigVecMinus] <;> ring_nf <;> simp [Complex.I_sq] <;> ring
    have hAR : A * R = 1 := by
      apply ContinuousLinearMap.ext
      intro f
      apply Lp.ext
      rw [ae_count_eq_iff]
      intro n
      have hsub := Lp.coeFn_sub (μ • R f) (KinfC P (R f))
      have hsm := Lp.coeFn_smul μ (R f)
      rw [ae_count_eq_iff] at hsub hsm
      change (μ • R f - KinfC P (R f)) n = f n
      rw [hsub n, Pi.sub_apply, hsm n, Pi.smul_apply, KinfC]
      rw [blockDiagOp_apply (fun n => (P.lam n : ℂ) • rot2C (P.theta n)), ContinuousLinearMap.smul_apply]
      dsimp [R]
      rw [blockDiagOp_apply]
      set dPlus := μ - (P.lam n : ℂ) * Complex.exp ((P.theta n : ℂ) * Complex.I)
      set dMinus := μ - (P.lam n : ℂ) * Complex.exp (-((P.theta n : ℂ) * Complex.I))
      have hdP : dPlus ≠ 0 := norm_ne_zero_iff.mp (lt_of_lt_of_le hδ_pos (hδ_le n).1).ne'
      have hdM : dMinus ≠ 0 := norm_ne_zero_iff.mp (lt_of_lt_of_le hδ_pos (hδ_le n).2).ne'
      have hrf := hblock_inv n
        (blockResolvent2C μ (P.lam n) (P.theta n) δ hδ_pos (hδ_le n).1 (hδ_le n).2 (f n))
      have hsm_cast :
          P.lam n • (rot2C (P.theta n))
            (blockResolvent2C μ (P.lam n) (P.theta n) δ hδ_pos (hδ_le n).1 (hδ_le n).2 (f n)) =
          (P.lam n : ℂ) • (rot2C (P.theta n))
            (blockResolvent2C μ (P.lam n) (P.theta n) δ hδ_pos (hδ_le n).1 (hδ_le n).2 (f n)) := by
        ext i; simp [Complex.real_smul]
      rw [hsm_cast, hrf]
      have hres_eq : blockResolvent2C μ (P.lam n) (P.theta n) δ hδ_pos (hδ_le n).1 (hδ_le n).2 (f n) =
          (((f n 0 + Complex.I * f n 1) / 2) / dPlus) • eigVecPlus +
          (((f n 0 - Complex.I * f n 1) / 2) / dMinus) • eigVecMinus := rfl
      rw [hres_eq]
      obtain ⟨hc1, hc2⟩ := hcoord (((f n 0 + Complex.I * f n 1) / 2) / dPlus)
        (((f n 0 - Complex.I * f n 1) / 2) / dMinus)
      dsimp only at hc1 hc2 ⊢
      rw [hc1, hc2, mul_div_cancel₀ _ hdP, mul_div_cancel₀ _ hdM, hrecon (f n)]
    have hRA : R * A = 1 := by
      apply ContinuousLinearMap.ext
      intro f
      apply Lp.ext
      rw [ae_count_eq_iff]
      intro n
      change (R (μ • f - KinfC P f)) n = f n
      dsimp [R]
      rw [blockDiagOp_apply]
      have hsub := Lp.coeFn_sub (μ • f) (KinfC P f)
      have hsm := Lp.coeFn_smul μ f
      rw [ae_count_eq_iff] at hsub hsm
      rw [hsub n, Pi.sub_apply, hsm n, Pi.smul_apply, KinfC, blockDiagOp_apply,
        ContinuousLinearMap.smul_apply, hblock_inv n (f n)]
      set dPlus := μ - (P.lam n : ℂ) * Complex.exp ((P.theta n : ℂ) * Complex.I)
      set dMinus := μ - (P.lam n : ℂ) * Complex.exp (-((P.theta n : ℂ) * Complex.I))
      have hdP : dPlus ≠ 0 := norm_ne_zero_iff.mp (lt_of_lt_of_le hδ_pos (hδ_le n).1).ne'
      have hdM : dMinus ≠ 0 := norm_ne_zero_iff.mp (lt_of_lt_of_le hδ_pos (hδ_le n).2).ne'
      have hres_eq : ∀ w : C2,
          blockResolvent2C μ (P.lam n) (P.theta n) δ hδ_pos (hδ_le n).1 (hδ_le n).2 w =
          (((w 0 + Complex.I * w 1) / 2) / dPlus) • eigVecPlus +
          (((w 0 - Complex.I * w 1) / 2) / dMinus) • eigVecMinus := fun _ => rfl
      rw [hres_eq]
      obtain ⟨hc1, hc2⟩ := hcoord (dPlus * ((f n 0 + Complex.I * f n 1) / 2))
        (dMinus * ((f n 0 - Complex.I * f n 1) / 2))
      dsimp only at hc1 hc2 ⊢
      rw [hc1, hc2, mul_div_cancel_left₀ _ hdP, mul_div_cancel_left₀ _ hdM, hrecon (f n)]
    have hunit : IsUnit A := ⟨⟨A, R, hAR, hRA⟩, rfl⟩
    exact hmem hunit
  · rintro (rfl | ⟨n, rfl | rfl⟩)
    · intro hunit
      rcases hunit with ⟨u, hu⟩
      have hmul : (u.inv : HilbC →L[ℂ] HilbC) * (-KinfC P) = 1 := by
        have : (u : HilbC →L[ℂ] HilbC) = -KinfC P := by simpa using hu
        rw [← this]; exact u.inv_mul
      have hnorm_bound : ∀ n : ℕ, 1 ≤ ‖(u.inv : HilbC →L[ℂ] HilbC)‖ * |P.lam n| := by
        intro n
        let e := singleBlock n (EuclideanSpace.single (0 : Fin 2) (1 : ℂ))
        have he1 : ‖e‖ = 1 := by simp [e, norm_singleBlock, EuclideanSpace.norm_single]
        have hact : (u.inv : HilbC →L[ℂ] HilbC) (-(KinfC P e)) = e :=
          congrArg (fun T : HilbC →L[ℂ] HilbC => T e) hmul
        have hKe : ‖KinfC P e‖ = |P.lam n| := by
          dsimp [KinfC, e]
          rw [blockDiagOp_singleBlock, norm_singleBlock, ContinuousLinearMap.smul_apply,
            norm_smul, rot2C_norm_eq, EuclideanSpace.norm_single]
          simp [Real.norm_eq_abs]
        calc
          1 = ‖e‖ := he1.symm
          _ = ‖(u.inv : HilbC →L[ℂ] HilbC) (-(KinfC P e))‖ := by rw [hact]
          _ ≤ ‖(u.inv : HilbC →L[ℂ] HilbC)‖ * ‖-(KinfC P e)‖ := ContinuousLinearMap.le_opNorm _ _
          _ = ‖(u.inv : HilbC →L[ℂ] HilbC)‖ * |P.lam n| := by rw [norm_neg, hKe]
      have ht0 : Tendsto (fun n : ℕ => ‖(u.inv : HilbC →L[ℂ] HilbC)‖ * |P.lam n|) atTop (𝓝 0) := by
        simpa using P.tendsto_lam_zero.const_mul ‖(u.inv : HilbC →L[ℂ] HilbC)‖
      have h10 : (1 : ℝ) ≤ 0 := ge_of_tendsto ht0 (Eventually.of_forall hnorm_bound)
      linarith
    · intro hunit
      rcases hunit with ⟨u, hu⟩
      let v := singleBlock n eigVecPlus
      have hv_ne : v ≠ 0 := by
        intro h0
        have := congrArg (fun f : HilbC => f n) h0
        have hz : (0 : HilbC) n = 0 := by
          have h := Lp.coeFn_zero C2 2 countμ; rw [ae_count_eq_iff] at h; exact h n
        rw [singleBlock_apply, if_pos rfl, hz] at this
        exact eigVecPlus_ne_zero this
      have hAv : (algebraMap ℂ (HilbC →L[ℂ] HilbC)
          ((P.lam n : ℂ) * Complex.exp ((P.theta n : ℂ) * Complex.I)) - KinfC P) v = 0 := by
        apply Lp.ext
        rw [ae_count_eq_iff]
        intro k
        have hsub := Lp.coeFn_sub
          (((P.lam n : ℂ) * Complex.exp ((P.theta n : ℂ) * Complex.I)) • v) (KinfC P v)
        have hsm := Lp.coeFn_smul
          ((P.lam n : ℂ) * Complex.exp ((P.theta n : ℂ) * Complex.I)) v
        have hz := Lp.coeFn_zero C2 2 countμ
        rw [ae_count_eq_iff] at hsub hsm hz
        change (((P.lam n : ℂ) * Complex.exp ((P.theta n : ℂ) * Complex.I)) • v - KinfC P v) k =
          (0 : HilbC) k
        rw [hsub k, Pi.sub_apply, hsm k, Pi.smul_apply, hz k, Pi.zero_apply, KinfC,
          blockDiagOp_singleBlock, singleBlock_apply, singleBlock_apply]
        split_ifs with hk
        · subst hk
          rw [ContinuousLinearMap.smul_apply, rot2C_eigVecPlus, smul_smul, sub_self]
        · simp
      have h0 : v = 0 := by
        have h1 : (u.inv : HilbC →L[ℂ] HilbC) ((u : HilbC →L[ℂ] HilbC) v) = v :=
          congrArg (fun T : HilbC →L[ℂ] HilbC => T v) u.inv_mul
        rw [hu, hAv, map_zero] at h1
        exact h1.symm
      exact hv_ne h0
    · intro hunit
      rcases hunit with ⟨u, hu⟩
      let v := singleBlock n eigVecMinus
      have hv_ne : v ≠ 0 := by
        intro h0
        have := congrArg (fun f : HilbC => f n) h0
        have hz : (0 : HilbC) n = 0 := by
          have h := Lp.coeFn_zero C2 2 countμ; rw [ae_count_eq_iff] at h; exact h n
        rw [singleBlock_apply, if_pos rfl, hz] at this
        exact eigVecMinus_ne_zero this
      have hAv : (algebraMap ℂ (HilbC →L[ℂ] HilbC)
          ((P.lam n : ℂ) * Complex.exp (-((P.theta n : ℂ) * Complex.I))) - KinfC P) v = 0 := by
        apply Lp.ext
        rw [ae_count_eq_iff]
        intro k
        have hsub := Lp.coeFn_sub
          (((P.lam n : ℂ) * Complex.exp (-((P.theta n : ℂ) * Complex.I))) • v) (KinfC P v)
        have hsm := Lp.coeFn_smul
          ((P.lam n : ℂ) * Complex.exp (-((P.theta n : ℂ) * Complex.I))) v
        have hz := Lp.coeFn_zero C2 2 countμ
        rw [ae_count_eq_iff] at hsub hsm hz
        change (((P.lam n : ℂ) * Complex.exp (-((P.theta n : ℂ) * Complex.I))) • v - KinfC P v) k =
          (0 : HilbC) k
        rw [hsub k, Pi.sub_apply, hsm k, Pi.smul_apply, hz k, Pi.zero_apply, KinfC,
          blockDiagOp_singleBlock, singleBlock_apply, singleBlock_apply]
        split_ifs with hk
        · subst hk
          rw [ContinuousLinearMap.smul_apply, rot2C_eigVecMinus, smul_smul, sub_self]
        · simp
      have h0 : v = 0 := by
        have h1 : (u.inv : HilbC →L[ℂ] HilbC) ((u : HilbC →L[ℂ] HilbC) v) = v :=
          congrArg (fun T : HilbC →L[ℂ] HilbC => T v) u.inv_mul
        rw [hu, hAv, map_zero] at h1
        exact h1.symm
      exact hv_ne h0

/-- `basecore:theorem:thm-hilbert-compact-spectrum` (Part 1 — Spectral & Operator Properties):
- `‖K_∞‖ = q`
- Hilbert–Schmidt sum `∑' n, (‖K_∞ e_{n,0}‖² + ‖K_∞ e_{n,1}‖²) = 2 * ∑' n, λ_n²`
- `IsCompactOperator (KinfR P)`
- `Function.Injective (KinfR P)` and `DenseRange (KinfR P)`
- Exact complexified spectrum: `spectrum ℂ (KinfC P) = {0} ∪ {λ_n e^{±iθ_n} : n ≥ 0}`
- Infinitely many distinct nonzero eigenvalues
- Spectral gap `1 - q` from the unit circle
- On `Nᗮ`: gap `1 - sup_{n ≥ 1} |λ_n|`, and no nonzero mode is annihilated by any finite power. -/
theorem hilbert_compact_spectrum_properties (P : HilbertCompactParams) :
    -- (1) Exact operator norm = q
    ‖KinfR P‖ = P.q ∧
    -- (2) Hilbert-Schmidt sum = 2 ∑ λ_n²
    (∑' n : ℕ, (‖KinfR P (singleBlock n (EuclideanSpace.single 0 (1 : ℝ)))‖ ^ 2 +
      ‖KinfR P (singleBlock n (EuclideanSpace.single 1 (1 : ℝ)))‖ ^ 2) =
      2 * ∑' n : ℕ, (P.lam n) ^ 2) ∧
    -- (3) Compactness
    IsCompactOperator (KinfR P) ∧
    -- (4) Injectivity and dense range
    Function.Injective (KinfR P) ∧
    DenseRange (KinfR P) ∧
    -- (5) Exact complexified spectrum
    (spectrum ℂ (KinfC P) = {0} ∪ {μ : ℂ | ∃ n : ℕ,
      μ = (P.lam n : ℂ) * Complex.exp ((P.theta n : ℂ) * Complex.I) ∨
      μ = (P.lam n : ℂ) * Complex.exp (-((P.theta n : ℂ) * Complex.I))}) ∧
    -- (6) Infinitely many distinct nonzero eigenvalues
    ({μ : ℂ | ∃ n : ℕ, μ = (P.lam n : ℂ) * Complex.exp ((P.theta n : ℂ) * Complex.I)}).Infinite ∧
    -- (7) Unit-circle gap ≥ 1 - q
    (∀ μ ∈ spectrum ℂ (KinfC P), ∀ w : ℂ, ‖w‖ = 1 → 1 - P.q ≤ ‖w - μ‖) ∧
    -- (8) Nᗮ gap and no finite-power annihilation
    (∀ f ∈ nonconstSubspace, f ≠ 0 → ∀ k : ℕ, (KinfR P)^[k] f ≠ 0) ∧
    (∀ f ∈ nonconstSubspace, ‖KinfR P f‖ ≤ (⨆ n : ℕ, |P.lam (n + 1)|) * ‖f‖) := by
  -- (1) Operator norm = q
  have hNorm : ‖KinfR P‖ = P.q := by
    have hle_q : ‖KinfR P‖ ≤ P.q := blockDiagOp_norm_le _ _ _ _
    apply le_antisymm hle_q
    refine le_of_forall_pos_le_add fun ε hε => ?_
    obtain ⟨n, hn⟩ := P.hlam_sup ε hε
    let e := singleBlock n (EuclideanSpace.single (0 : Fin 2) (1 : ℝ))
    have he_norm : ‖e‖ = 1 := by simp [e, norm_singleBlock]
    have hKe : ‖KinfR P e‖ = |P.lam n| := by
      dsimp [KinfR, e]
      rw [blockDiagOp_singleBlock, norm_singleBlock, ContinuousLinearMap.smul_apply,
        norm_smul, Real.norm_eq_abs, rot2R_norm_eq]
      simp
    have hle := (KinfR P).le_opNorm e
    rw [hKe, he_norm, mul_one] at hle
    linarith
  -- (2) Hilbert-Schmidt sum
  have hHS : (∑' n : ℕ, (‖KinfR P (singleBlock n (EuclideanSpace.single 0 (1 : ℝ)))‖ ^ 2 +
      ‖KinfR P (singleBlock n (EuclideanSpace.single 1 (1 : ℝ)))‖ ^ 2)) =
      2 * ∑' n : ℕ, (P.lam n) ^ 2 := by
    have hterm : ∀ n : ℕ,
        ‖KinfR P (singleBlock n (EuclideanSpace.single 0 (1 : ℝ)))‖ ^ 2 +
        ‖KinfR P (singleBlock n (EuclideanSpace.single 1 (1 : ℝ)))‖ ^ 2 =
        2 * (P.lam n) ^ 2 := by
      intro n
      have h0 : ‖KinfR P (singleBlock n (EuclideanSpace.single (0 : Fin 2) (1 : ℝ)))‖ = |P.lam n| := by
        dsimp [KinfR]
        rw [blockDiagOp_singleBlock, norm_singleBlock, ContinuousLinearMap.smul_apply,
          norm_smul, Real.norm_eq_abs, rot2R_norm_eq, EuclideanSpace.norm_single]; simp
      have h1 : ‖KinfR P (singleBlock n (EuclideanSpace.single (1 : Fin 2) (1 : ℝ)))‖ = |P.lam n| := by
        dsimp [KinfR]
        rw [blockDiagOp_singleBlock, norm_singleBlock, ContinuousLinearMap.smul_apply,
          norm_smul, Real.norm_eq_abs, rot2R_norm_eq, EuclideanSpace.norm_single]; simp
      rw [h0, h1, sq_abs]; ring
    simp_rw [hterm, tsum_mul_left]
  -- (3) Compactness
  have hComp : IsCompactOperator (KinfR P) := by
    refine isCompactOperator_blockDiag_of_tendsto_zero (𝕜 := ℝ)
      (fun n => P.lam n • rot2R (P.theta n)) P.q P.hq0.le _ ?_
    refine squeeze_zero (fun _ => norm_nonneg _) (fun n => ?_) P.tendsto_lam_zero
    apply ContinuousLinearMap.opNorm_le_bound _ (abs_nonneg _)
    intro v
    rw [ContinuousLinearMap.smul_apply, norm_smul, Real.norm_eq_abs, rot2R_norm_eq]
  -- (4a) Injectivity
  have hInj : Function.Injective (KinfR P) := by
    intro f g hfg
    apply Lp.ext
    rw [ae_count_eq_iff]
    intro n
    have hn : (KinfR P f) n = (KinfR P g) n := by rw [hfg]
    rw [KinfR, blockDiagOp_apply, blockDiagOp_apply, ContinuousLinearMap.smul_apply,
      ContinuousLinearMap.smul_apply] at hn
    have hrot : rot2R (P.theta n) (f n) = rot2R (P.theta n) (g n) :=
      smul_right_injective R2 (P.hlam_ne n) hn
    have hinv := congrArg (rot2R (-(P.theta n))) hrot
    have hcancel : ∀ v : R2, rot2R (-(P.theta n)) (rot2R (P.theta n) v) = v := fun v => by
      simpa using rot2R_comp_neg (-(P.theta n)) v
    rwa [hcancel, hcancel] at hinv
  -- (4b) Dense range
  have hDense : DenseRange (KinfR P) := by
    intro f
    -- Truncations `truncSeq m f` converge to `f` and each lies in `range (KinfR P)`
    have hin : ∀ m : ℕ, truncSeq (𝕜 := ℝ) m f ∈ Set.range (KinfR P) := by
      intro m
      let g : HilbR := blockDiagOp (𝕜 := ℝ)
        (fun n => if n < m then (P.lam n)⁻¹ • rot2R (-(P.theta n)) else 0)
        (∑ j ∈ Finset.range m, |(P.lam j)⁻¹|)
        (Finset.sum_nonneg fun _ _ => abs_nonneg _)
        (fun n => by
          split_ifs with hnm
          · apply ContinuousLinearMap.opNorm_le_bound _ (Finset.sum_nonneg fun _ _ => abs_nonneg _)
            intro v
            rw [ContinuousLinearMap.smul_apply, norm_smul, Real.norm_eq_abs, rot2R_norm_eq]
            have hle : |(P.lam n)⁻¹| ≤ ∑ j ∈ Finset.range m, |(P.lam j)⁻¹| :=
              Finset.single_le_sum (f := fun j => |(P.lam j)⁻¹|) (fun _ _ => abs_nonneg _)
                (Finset.mem_range.mpr hnm)
            exact mul_le_mul_of_nonneg_right hle (norm_nonneg v)
          · rw [norm_zero]
            exact Finset.sum_nonneg fun _ _ => abs_nonneg _) f
      refine ⟨g, ?_⟩
      apply Lp.ext
      rw [ae_count_eq_iff]
      intro n
      simp only [KinfR, truncSeq, g, blockDiagOp_apply]
      split_ifs with hnm
      · simp only [ContinuousLinearMap.smul_apply, ContinuousLinearMap.id_apply, map_smul,
          smul_smul, inv_mul_cancel₀ (P.hlam_ne n), one_smul, rot2R_comp_neg]
      · simp
    exact mem_closure_of_tendsto (tendsto_truncSeq (𝕜 := ℝ) f) (Eventually.of_forall hin)
  -- (5) Exact complexified spectrum
  have hSpec := KinfC_spectrum P
  -- (6) Infinitely many distinct nonzero eigenvalues
  have hInf : ({μ : ℂ | ∃ n : ℕ,
      μ = (P.lam n : ℂ) * Complex.exp ((P.theta n : ℂ) * Complex.I)}).Infinite := by
    intro hfin
    let S : Finset ℝ := hfin.toFinset.image norm
    have hSne : S.Nonempty := by
      refine ⟨‖(P.lam 0 : ℂ) * Complex.exp ((P.theta 0 : ℂ) * Complex.I)‖, ?_⟩
      exact Finset.mem_image_of_mem norm (hfin.mem_toFinset.mpr ⟨0, rfl⟩)
    set m := S.min' hSne
    have hm_pos : 0 < m := by
      have hmemS : m ∈ S := Finset.min'_mem S hSne
      rcases Finset.mem_image.mp hmemS with ⟨μ, hμ, hμm⟩
      rw [← hμm]
      rcases hfin.mem_toFinset.mp hμ with ⟨n, rfl⟩
      rw [norm_mul, Complex.norm_real, Real.norm_eq_abs, Complex.norm_exp_ofReal_mul_I, mul_one]
      exact abs_pos.mpr (P.hlam_ne n)
    have htend := P.tendsto_lam_zero
    rw [Metric.tendsto_atTop] at htend
    obtain ⟨N, hN⟩ := htend m hm_pos
    have hlt := hN N le_rfl
    rw [Real.dist_eq, sub_zero, abs_of_nonneg (abs_nonneg _)] at hlt
    have hmemN : |P.lam N| ∈ S := by
      have hnorm : ‖(P.lam N : ℂ) * Complex.exp ((P.theta N : ℂ) * Complex.I)‖ = |P.lam N| := by
        rw [norm_mul, Complex.norm_real, Real.norm_eq_abs, Complex.norm_exp_ofReal_mul_I, mul_one]
      rw [← hnorm]
      exact Finset.mem_image_of_mem norm (hfin.mem_toFinset.mpr ⟨N, rfl⟩)
    have hge : m ≤ |P.lam N| := Finset.min'_le S _ hmemN
    linarith
  -- (7) Unit-circle spectral gap ≥ 1 - q
  have hGap : ∀ μ ∈ spectrum ℂ (KinfC P), ∀ w : ℂ, ‖w‖ = 1 → 1 - P.q ≤ ‖w - μ‖ := by
    intro μ hμ w hw
    have hμ_le : ‖μ‖ ≤ P.q := by
      rw [hSpec] at hμ
      rcases hμ with rfl | ⟨n, rfl | rfl⟩
      · simp [P.hq0.le]
      · rw [norm_mul, Complex.norm_real, Real.norm_eq_abs, Complex.norm_exp_ofReal_mul_I, mul_one]
        exact P.hlam_le n
      · have : -((P.theta n : ℂ) * Complex.I) = ((-P.theta n : ℝ) : ℂ) * Complex.I := by push_cast; ring
        rw [this, norm_mul, Complex.norm_real, Real.norm_eq_abs, Complex.norm_exp_ofReal_mul_I, mul_one]
        exact P.hlam_le n
    have hrev : ‖w‖ - ‖μ‖ ≤ ‖w - μ‖ := norm_sub_norm_le w μ
    linarith
  -- (8a) No finite-power annihilation on Nᗮ
  have hNoAnn : ∀ f ∈ nonconstSubspace, f ≠ 0 → ∀ k : ℕ, (KinfR P)^[k] f ≠ 0 := by
    intro f _ hfne k
    induction k with
    | zero => simpa using hfne
    | succ m ih =>
      rw [Function.iterate_succ_apply']
      intro h0
      exact ih (hInj (h0.trans (map_zero (KinfR P)).symm))
  -- (8b) Restriction norm on Nᗮ ≤ sup_{n ≥ 1} |λ_n|
  have hRestr : ∀ f ∈ nonconstSubspace, ‖KinfR P f‖ ≤ (⨆ n : ℕ, |P.lam (n + 1)|) * ‖f‖ := by
    intro f hf
    set q1 := ⨆ n : ℕ, |P.lam (n + 1)|
    have hbdd : BddAbove (Set.range (fun n : ℕ => |P.lam (n + 1)|)) :=
      ⟨P.q, by rintro _ ⟨n, rfl⟩; exact P.hlam_le (n + 1)⟩
    have hq1_nonneg : 0 ≤ q1 := (abs_nonneg _).trans (le_ciSup hbdd 0)
    have hle_n : ∀ n : ℕ, ‖(KinfR P f) n‖ ≤ q1 * ‖f n‖ := by
      intro n
      rw [KinfR, blockDiagOp_apply, ContinuousLinearMap.smul_apply, norm_smul, Real.norm_eq_abs,
        rot2R_norm_eq]
      cases n with
      | zero =>
        have hf0 : f 0 = 0 := hf
        simp [hf0]
      | succ m =>
        exact mul_le_mul_of_nonneg_right (le_ciSup hbdd m) (norm_nonneg _)
    obtain ⟨hsf, hsqf⟩ := norm_sq_eq_tsum f
    obtain ⟨hsKf, hsqKf⟩ := norm_sq_eq_tsum (KinfR P f)
    suffices hsq : ‖KinfR P f‖ ^ 2 ≤ (q1 * ‖f‖) ^ 2 by
      nlinarith [norm_nonneg (KinfR P f), mul_nonneg hq1_nonneg (norm_nonneg f)]
    rw [hsqKf, mul_pow, hsqf, ← tsum_mul_left]
    refine Summable.tsum_le_tsum (fun n => ?_) hsKf (hsf.mul_left _)
    have := pow_le_pow_left₀ (norm_nonneg _) (hle_n n) 2
    linarith [show (q1 * ‖f n‖) ^ 2 = q1 ^ 2 * ‖f n‖ ^ 2 by ring]
  exact ⟨hNorm, hHS, hComp, hInj, hDense, hSpec, hInf, hGap, hNoAnn, hRestr⟩

/-! ## Section 4: Realization of the Three Regimes and Rank-1 Ablation Control -/

/-- Standard concrete parameter witness (`λ_n = q 2^{-n}`, `θ_n = π/2`). -/
def standardCompactParams (q : ℝ) (hq0 : 0 < q) (hq1 : q < 1) : HilbertCompactParams where
  q := q
  hq0 := hq0
  hq1 := hq1
  lam := fun n => q * (1 / 2 : ℝ) ^ n
  hlam_ne := fun n => by positivity
  hlam_le := fun n => by
    rw [abs_of_pos (by positivity)]
    have hpow : (1 / 2 : ℝ) ^ n ≤ 1 := pow_le_one₀ (by norm_num) (by norm_num)
    nlinarith
  hlam_sup := fun ε hε => ⟨0, by simp [abs_of_pos hq0]; linarith⟩
  hlam_l2 := by
    have : (fun n : ℕ => (q * (1 / 2 : ℝ) ^ n) ^ 2) = fun n => q ^ 2 * (1 / 4 : ℝ) ^ n := by
      funext n; rw [mul_pow, ← pow_mul]; congr 1
      have : ((1 / 2 : ℝ) ^ (n * 2)) = ((1 / 2 : ℝ) ^ 2) ^ n := by rw [mul_comm, pow_mul]
      rw [this]; norm_num
    rw [this]
    exact (summable_geometric_of_lt_one (by norm_num) (by norm_num)).mul_left _
  theta := fun _ => Real.pi / 2
  htheta0 := fun _ => by linarith [Real.pi_pos]
  htheta1 := fun _ => by linarith [Real.pi_pos]

/-- Rank-1 mean-only ablation operator `K_mean f = q f_0 e_0` on `HilbR` and `HilbC`. -/
def KmeanR (q : ℝ) (hq0 : 0 ≤ q) : HilbR →L[ℝ] HilbR :=
  blockDiagOp (𝕜 := ℝ)
    (fun n => if n = 0 then q • ContinuousLinearMap.id ℝ R2 else 0)
    q hq0
    (fun n => by
      split_ifs
      · apply ContinuousLinearMap.opNorm_le_bound _ hq0
        intro v; simp [norm_smul, Real.norm_of_nonneg hq0]
      · simp [hq0])

def KmeanC (q : ℝ) (hq0 : 0 ≤ q) : HilbC →L[ℂ] HilbC :=
  blockDiagOp (𝕜 := ℂ)
    (fun n => if n = 0 then (q : ℂ) • ContinuousLinearMap.id ℂ C2 else 0)
    q hq0
    (fun n => by
      split_ifs
      · apply ContinuousLinearMap.opNorm_le_bound _ hq0
        intro v; simp [norm_smul, Real.norm_of_nonneg hq0]
      · simp [hq0])

/-- `basecore:proposition:prop-hilbert-compact-spectrum-controls` (complete proposition):
1. For any unit `v ∈ Nᗮ`, the continuous forcing `Γ(t) = t v - K_∞ P_{B_1}(t v)` on `0 ≤ t ≤ 2`
   makes `p(t) = P_{B_1}(t v) = min(t, 1) v` the unique equilibrium with pre-projection value
   `z(t) = t v` (`‖z(t)‖ = t`), realizing interior (`t < 1`), sphere (`t = 1`), and exterior
   (`t > 1`), with `p(t) ∉ N` (nonconstant) whenever `t > 0`.
2. Replacing `K_∞` by `K_mean` yields complexified spectrum `{0, q}`, annihilates every
   nonconstant mode `f ∈ Nᗮ` in one step (`K_mean f = 0`), and makes any two states with the
   same mean block (`f 0 = g 0`) produce identical outputs under `projAffine K_mean`. -/
theorem hilbert_compact_spectrum_controls (P : HilbertCompactParams)
    (v : HilbR) (hv_mem : v ∈ nonconstSubspace) (hv_norm : ‖v‖ = 1) :
    let Γ : ℝ → HilbR := fun t => t • v - KinfR P (radialProj (t • v))
    -- (1) Continuity of Γ and exact equilibrium realization of all three regimes
    Continuous Γ ∧
    (∀ t : ℝ, 0 ≤ t → t ≤ 2 →
      let p := radialProj (t • v)
      projAffine (KinfR P) (Γ t) p = p ∧
      KinfR P p + Γ t = t • v ∧
      ‖KinfR P p + Γ t‖ = t ∧
      p = min t 1 • v ∧
      (0 < t → p ∉ constBlockSubspace)) ∧
    -- (2) Rank-ablation control K_mean: exact spectrum {0, q}, 1-step annihilation of Nᗮ,
    --     and identical projected affine output for states sharing mean block f 0 = g 0
    (spectrum ℂ (KmeanC P.q P.hq0.le) = {0, (P.q : ℂ)}) ∧
    (∀ f ∈ nonconstSubspace, KmeanR P.q P.hq0.le f = 0) ∧
    (∀ (g f₁ f₂ : HilbR), f₁ 0 = f₂ 0 →
      projAffine (KmeanR P.q P.hq0.le) g f₁ = projAffine (KmeanR P.q P.hq0.le) g f₂) := by
  intro Γ
  -- Continuity of radialProj (1-Lipschitz) ⇒ continuity of Γ
  have hrad_cont : Continuous (radialProj : HilbR → HilbR) := by
    rw [Metric.continuous_iff]
    intro x ε hε
    exact ⟨ε, hε, fun y hy => by
      rw [dist_eq_norm] at hy ⊢; exact (radialProj_nonexpansive y x).trans_lt hy⟩
  have hΓ_cont : Continuous Γ :=
    (continuous_id.smul continuous_const).sub
      ((KinfR P).continuous.comp (hrad_cont.comp (continuous_id.smul continuous_const)))
  -- Realization of interior, sphere, exterior
  have hRegimes : ∀ t : ℝ, 0 ≤ t → t ≤ 2 →
      let p := radialProj (t • v)
      projAffine (KinfR P) (Γ t) p = p ∧
      KinfR P p + Γ t = t • v ∧
      ‖KinfR P p + Γ t‖ = t ∧
      p = min t 1 • v ∧
      (0 < t → p ∉ constBlockSubspace) := by
    intro t ht0 _ p
    have hpre : KinfR P p + Γ t = t • v := by dsimp [Γ, p]; abel
    have hfix : projAffine (KinfR P) (Γ t) p = p := by
      unfold projAffine; rw [hpre]
    have hnorm : ‖KinfR P p + Γ t‖ = t := by
      rw [hpre, norm_smul, hv_norm, mul_one, Real.norm_of_nonneg ht0]
    have hp_eq : p = min t 1 • v := by
      dsimp [p]
      by_cases ht1 : t ≤ 1
      · have hnt : ‖t • v‖ ≤ 1 := by rw [norm_smul, hv_norm, mul_one, Real.norm_of_nonneg ht0]; exact ht1
        rw [radialProj_eq_self hnt, min_eq_left ht1]
      · have ht1' : 1 ≤ t := le_of_not_ge ht1
        have hnt : ‖t • v‖ = t := by rw [norm_smul, hv_norm, mul_one, Real.norm_of_nonneg ht0]
        rw [radialProj_eq_inv_norm (by rw [hnt]; exact ht1'), hnt, smul_smul,
          inv_mul_cancel₀ (zero_lt_one.trans_le ht1').ne', min_eq_right ht1']
    have hnonconst : 0 < t → p ∉ constBlockSubspace := by
      intro htpos hmem
      have hmin_pos : 0 < min t 1 := lt_min htpos zero_lt_one
      -- Since v ∈ Nᗮ (v 0 = 0) and p = min t 1 • v ∈ N (p n = 0 for n ≥ 1), v = 0, contradicting ‖v‖ = 1
      have hv_zero : v = 0 := by
        apply Lp.ext
        rw [ae_count_eq_iff]
        intro n
        have hz := Lp.coeFn_zero R2 2 countμ
        rw [ae_count_eq_iff] at hz
        rw [hz n]
        cases n with
        | zero => exact hv_mem
        | succ m =>
          have hpn : p (m + 1) = 0 := hmem (m + 1) (Nat.succ_le_succ (Nat.zero_le m))
          have hsm := Lp.coeFn_smul (min t 1) v
          rw [ae_count_eq_iff] at hsm
          rw [hp_eq, hsm (m + 1), Pi.smul_apply] at hpn
          exact (smul_eq_zero.mp hpn).resolve_left hmin_pos.ne'
      rw [hv_zero, norm_zero] at hv_norm
      norm_num at hv_norm
    exact ⟨hfix, hpre, hnorm, hp_eq, hnonconst⟩
  -- Rank-ablation control: spectrum {0, q}
  have hSpecMean : spectrum ℂ (KmeanC P.q P.hq0.le) = {0, (P.q : ℂ)} := by
    ext μ
    constructor
    · intro hmem
      by_contra hnot
      have hμ0 : μ ≠ 0 := fun h => hnot (by simp [h])
      have hμq : μ ≠ (P.q : ℂ) := fun h => hnot (by simp [h])
      have hμq_ne : μ - (P.q : ℂ) ≠ 0 := sub_ne_zero.mpr hμq
      -- Explicit inverse R_mean: (μ - q)⁻¹ on block 0, μ⁻¹ on blocks n ≥ 1
      let Mbound := max ‖(μ - (P.q : ℂ))⁻¹‖ ‖μ⁻¹‖
      have hMb0 : 0 ≤ Mbound := le_max_of_le_left (norm_nonneg _)
      let Rmean : HilbC →L[ℂ] HilbC :=
        blockDiagOp (𝕜 := ℂ)
          (fun n => if n = 0 then (μ - (P.q : ℂ))⁻¹ • ContinuousLinearMap.id ℂ C2
            else μ⁻¹ • ContinuousLinearMap.id ℂ C2)
          Mbound hMb0
          (fun n => by
            split_ifs
            · apply ContinuousLinearMap.opNorm_le_bound _ hMb0
              intro x; rw [ContinuousLinearMap.smul_apply, ContinuousLinearMap.id_apply, norm_smul]
              exact mul_le_mul_of_nonneg_right (le_max_left _ _) (norm_nonneg x)
            · apply ContinuousLinearMap.opNorm_le_bound _ hMb0
              intro x; rw [ContinuousLinearMap.smul_apply, ContinuousLinearMap.id_apply, norm_smul]
              exact mul_le_mul_of_nonneg_right (le_max_right _ _) (norm_nonneg x))
      let A := algebraMap ℂ (HilbC →L[ℂ] HilbC) μ - KmeanC P.q P.hq0.le
      have hAR : A * Rmean = 1 := by
        apply ContinuousLinearMap.ext; intro f; apply Lp.ext; rw [ae_count_eq_iff]; intro n
        have hsub := Lp.coeFn_sub (μ • Rmean f) (KmeanC P.q P.hq0.le (Rmean f))
        have hsm := Lp.coeFn_smul μ (Rmean f)
        rw [ae_count_eq_iff] at hsub hsm
        change (μ • Rmean f - KmeanC P.q P.hq0.le (Rmean f)) n = f n
        rw [hsub n, Pi.sub_apply, hsm n, Pi.smul_apply, KmeanC, blockDiagOp_apply]
        dsimp [Rmean]; rw [blockDiagOp_apply, blockDiagOp_apply]
        split_ifs with hn0
        · simp only [ContinuousLinearMap.smul_apply, ContinuousLinearMap.id_apply, smul_smul]
          ext i
          simp only [PiLp.sub_apply, PiLp.smul_apply, smul_eq_mul, Complex.real_smul]
          rw [← mul_assoc, ← sub_mul,
            show μ * (μ - (P.q : ℂ))⁻¹ - (P.q : ℂ) * (μ - (P.q : ℂ))⁻¹ =
              (μ - (P.q : ℂ)) * (μ - (P.q : ℂ))⁻¹ by ring,
            mul_inv_cancel₀ hμq_ne, one_mul]
        · simp only [ContinuousLinearMap.zero_apply, sub_zero, ContinuousLinearMap.smul_apply,
            ContinuousLinearMap.id_apply, smul_smul, mul_inv_cancel₀ hμ0, one_smul]
      have hRA : Rmean * A = 1 := by
        apply ContinuousLinearMap.ext; intro f; apply Lp.ext; rw [ae_count_eq_iff]; intro n
        change (Rmean (μ • f - KmeanC P.q P.hq0.le f)) n = f n
        dsimp [Rmean]; rw [blockDiagOp_apply]
        have hsub := Lp.coeFn_sub (μ • f) (KmeanC P.q P.hq0.le f)
        have hsm := Lp.coeFn_smul μ f
        rw [ae_count_eq_iff] at hsub hsm
        rw [hsub n, Pi.sub_apply, hsm n, Pi.smul_apply, KmeanC, blockDiagOp_apply]
        split_ifs with hn0
        · simp only [ContinuousLinearMap.smul_apply, ContinuousLinearMap.id_apply, smul_sub, smul_smul]
          rw [← sub_smul, show (μ - (P.q : ℂ))⁻¹ * μ - (μ - (P.q : ℂ))⁻¹ * (P.q : ℂ) =
            (μ - (P.q : ℂ))⁻¹ * (μ - (P.q : ℂ)) by ring, inv_mul_cancel₀ hμq_ne, one_smul]
        · simp only [ContinuousLinearMap.zero_apply, sub_zero, ContinuousLinearMap.smul_apply,
            ContinuousLinearMap.id_apply, smul_smul, inv_mul_cancel₀ hμ0, one_smul]
      exact hmem ⟨⟨A, Rmean, hAR, hRA⟩, rfl⟩
    · rintro (rfl | rfl)
      · -- 0 ∈ spectrum ℂ KmeanC (eigenvector at block 1)
        intro hunit; rcases hunit with ⟨u, hu⟩
        set e1 := singleBlock 1 (EuclideanSpace.single (0 : Fin 2) (1 : ℂ))
        have he1 : e1 ≠ 0 := by
          intro h0
          have hnorm : ‖e1‖ = ‖EuclideanSpace.single (0 : Fin 2) (1 : ℂ)‖ :=
            norm_singleBlock 1 _
          rw [h0, norm_zero] at hnorm; simp at hnorm
        have hK0 : KmeanC P.q P.hq0.le e1 = 0 := by
          apply Lp.ext; rw [ae_count_eq_iff]; intro k
          have hz := Lp.coeFn_zero C2 2 countμ; rw [ae_count_eq_iff] at hz
          rw [KmeanC, blockDiagOp_singleBlock, if_neg (by decide), ContinuousLinearMap.zero_apply,
            singleBlock_apply, hz k]; split_ifs <;> rfl
        have h1 : (u.inv : HilbC →L[ℂ] HilbC) ((u : HilbC →L[ℂ] HilbC) e1) = e1 :=
          congrArg (fun T : HilbC →L[ℂ] HilbC => T e1) u.inv_mul
        have hu' : (u : HilbC →L[ℂ] HilbC) = -KmeanC P.q P.hq0.le := by simpa using hu
        rw [hu', ContinuousLinearMap.neg_apply, hK0, neg_zero, map_zero] at h1
        exact he1 h1.symm
      · -- q ∈ spectrum ℂ KmeanC (eigenvector at block 0)
        intro hunit; rcases hunit with ⟨u, hu⟩
        set e0 := singleBlock 0 (EuclideanSpace.single (0 : Fin 2) (1 : ℂ))
        have he0 : e0 ≠ 0 := by
          intro h0
          have hnorm : ‖e0‖ = ‖EuclideanSpace.single (0 : Fin 2) (1 : ℂ)‖ :=
            norm_singleBlock 0 _
          rw [h0, norm_zero] at hnorm; simp at hnorm
        have hAq : (algebraMap ℂ (HilbC →L[ℂ] HilbC) (P.q : ℂ) - KmeanC P.q P.hq0.le) e0 = 0 := by
          apply Lp.ext; rw [ae_count_eq_iff]; intro k
          have hsub := Lp.coeFn_sub ((P.q : ℂ) • e0) (KmeanC P.q P.hq0.le e0)
          have hsm := Lp.coeFn_smul (P.q : ℂ) e0
          have hz := Lp.coeFn_zero C2 2 countμ
          rw [ae_count_eq_iff] at hsub hsm hz
          change ((P.q : ℂ) • e0 - KmeanC P.q P.hq0.le e0) k = (0 : HilbC) k
          rw [hsub k, Pi.sub_apply, hsm k, Pi.smul_apply, hz k, KmeanC, blockDiagOp_singleBlock,
            if_pos rfl, singleBlock_apply, singleBlock_apply]
          split_ifs <;> simp
        have h1 : (u.inv : HilbC →L[ℂ] HilbC) ((u : HilbC →L[ℂ] HilbC) e0) = e0 :=
          congrArg (fun T : HilbC →L[ℂ] HilbC => T e0) u.inv_mul
        rw [hu, hAq, map_zero] at h1
        exact he0 h1.symm
  -- One-step annihilation of Nᗮ
  have hAnn : ∀ f ∈ nonconstSubspace, KmeanR P.q P.hq0.le f = 0 := by
    intro f hf
    apply Lp.ext; rw [ae_count_eq_iff]; intro n
    have hz := Lp.coeFn_zero R2 2 countμ; rw [ae_count_eq_iff] at hz
    rw [KmeanR, blockDiagOp_apply, hz n]
    split_ifs with hn0
    · subst hn0
      have hf0 : f 0 = 0 := hf
      simp [hf0]
    · simp
  -- Same mean block ⇒ identical projected affine output
  have hSameMean : ∀ (g f₁ f₂ : HilbR), f₁ 0 = f₂ 0 →
      projAffine (KmeanR P.q P.hq0.le) g f₁ = projAffine (KmeanR P.q P.hq0.le) g f₂ := by
    intro g f₁ f₂ h0
    have hKeq : KmeanR P.q P.hq0.le f₁ = KmeanR P.q P.hq0.le f₂ := by
      apply Lp.ext; rw [ae_count_eq_iff]; intro n
      rw [KmeanR, blockDiagOp_apply, blockDiagOp_apply]
      split_ifs with hn0
      · subst hn0; rw [h0]
      · rfl
    simp [projAffine, hKeq]
  exact ⟨hΓ_cont, hRegimes, hSpecMean, hAnn, hSameMean⟩

end
end QICNLean.HilbertCompactSpectrum
