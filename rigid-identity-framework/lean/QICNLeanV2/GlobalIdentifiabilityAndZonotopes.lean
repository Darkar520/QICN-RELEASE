import QICNLeanV2.MultivariableStopPassivity
import Mathlib.Algebra.BigOperators.Fin
import Mathlib.Algebra.Order.BigOperators.Group.Finset
import Mathlib.Analysis.InnerProductSpace.PiL2
import Mathlib.Analysis.Normed.Operator.Basic
import Mathlib.Analysis.Real.Sqrt
import Mathlib.Tactic.Abel
import Mathlib.Tactic.FieldSimp
import Mathlib.Tactic.FinCases
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.LinearCombination
import Mathlib.Tactic.NormNum
import Mathlib.Tactic.Positivity
import Mathlib.Tactic.Ring

-- Mathlib requires its own license text. The QICN framework uses the MIT license.
set_option linter.style.header false in
/-!
Copyright (c) 2026 QICN-FRAMEWORK. All rights reserved.

# Global identifiability, zonotopes and passive interventions

external_support_certified=false, external_holdout_used=false, human_review_signed=false
-/

namespace QICNLeanV2.GlobalIdentifiabilityAndZonotopes

open Finset
open QICNLeanV2.LureSmallGain (clamp)
open QICNLeanV2.StopPassivity (stopStep)
open QICNLeanV2.MultivariableStopPassivity
  (coupledStopStep coupledBankPort coupledBankNext Op gram zonotopeSupport Plane pair)
open scoped RealInnerProductSpace BigOperators

noncomputable section

/-! ## 1. Block M4-T4: Wiping-Out Reversal & Global Coupled-Bank Identifiability -/

section GlobalIdentifiability

/-- Zero-memory loading response of a coupled stop bank `(I, α, r, c)` evaluated at `v : H`. -/
def zeroMemoryLoading {ι H : Type*} [NormedAddCommGroup H] [InnerProductSpace ℝ H]
    (I : Finset ι) (α r : ι → ℝ) (c : ι → H) (v : H) : H :=
  coupledBankPort I α c (fun i => clamp (-r i) (r i) ⟪c i, v⟫)

open Classical in
/-- Canonical yield-threshold weight `W_B(u, τ)` supported on unit direction `u` and
normalized threshold `τ = r_i / ‖c_i‖`. Summing `α_i * ‖c_i‖^2` over all aligned stops sharing
`(±u, τ)` removes permutation, nonzero scaling gauge, and identical-threshold splitting. -/
def canonicalWeight {ι H : Type*} [NormedAddCommGroup H] [InnerProductSpace ℝ H]
    (I : Finset ι) (α r : ι → ℝ) (c : ι → H) (u : H) (τ : ℝ) : ℝ :=
  ∑ i ∈ I,
    if ⟪c i, u⟫ ≠ 0 ∧ c i = ⟪c i, u⟫ • u ∧ r i / |⟪c i, u⟫| = τ then
      α i * ‖c i‖ ^ 2
    else 0

private theorem clamp_neg_symm {r z : ℝ} (hr : 0 ≤ r) :
    clamp (-r) r (-z) = -clamp (-r) r z := by
  unfold clamp
  by_cases hlo : z ≤ -r
  · rw [max_eq_left hlo, max_eq_right (by linarith), min_eq_left (by linarith),
      min_eq_right (by linarith), neg_neg]
  by_cases hhi : r ≤ z
  · rw [max_eq_right (by linarith : -r ≤ z), min_eq_left hhi,
      max_eq_left (by linarith), min_eq_right (by linarith)]
  rw [max_eq_right (by linarith : -r ≤ z), min_eq_right (by linarith : z ≤ r),
    max_eq_right (by linarith), min_eq_right (by linarith)]

private theorem clamp_abs_le_r {r z : ℝ} (hr : 0 ≤ r) : |clamp (-r) r z| ≤ r := by
  rw [abs_le]
  exact ⟨le_min (by linarith) (le_max_left _ _), min_le_left _ _⟩

private theorem clamp_scale_mul {r s x : ℝ} (hr : 0 ≤ r) (hs : s ≠ 0) :
    clamp (-r) r (s * x) = s * clamp (-(r / |s|)) (r / |s|) x := by
  have hsa : 0 < |s| := abs_pos.mpr hs
  have hpos : ∀ t : ℝ, 0 < t → clamp (-r) r (t * x) = t * clamp (-(r / t)) (r / t) x := by
    intro t ht
    unfold clamp
    by_cases h1 : t * x ≤ -r
    · have h1' : x ≤ -(r / t) := by
        rw [le_neg, div_le_iff₀ ht]; linarith
      rw [max_eq_left h1, min_eq_right (by linarith),
        max_eq_left h1', min_eq_right (by have := div_nonneg hr ht.le; linarith)]
      field_simp [ht.ne']
    · have h1' : -(r / t) ≤ x := by
        rw [neg_le, le_div_iff₀ ht]; linarith
      rw [max_eq_right (le_of_not_ge h1), max_eq_right h1']
      by_cases h2 : r ≤ t * x
      · have h2' : r / t ≤ x := by rw [div_le_iff₀ ht]; linarith
        rw [min_eq_left h2, min_eq_left h2']
        field_simp [ht.ne']
      · have h2' : x ≤ r / t := by rw [le_div_iff₀ ht]; linarith
        rw [min_eq_right (le_of_not_ge h2), min_eq_right h2']
  rcases lt_or_gt_of_ne hs with hneg | hp
  · have habs : |s| = -s := abs_of_neg hneg
    have ht : 0 < -s := by linarith
    have heq : s * x = -((-s) * x) := by ring
    rw [heq, clamp_neg_symm hr, hpos (-s) ht, habs]
    ring
  · rw [abs_of_pos hp]
    exact hpos s hp

private theorem clamp_unit_second_diff {τ h : ℝ} (_hτ : 0 < τ) (hh : 0 < h) (hht : h < τ) :
    -(clamp (-τ) τ (τ + h) - 2 * clamp (-τ) τ τ + clamp (-τ) τ (τ - h)) / h = 1 := by
  have h1 : clamp (-τ) τ (τ + h) = τ := by
    unfold clamp; rw [max_eq_right (by linarith), min_eq_left (by linarith)]
  have h2 : clamp (-τ) τ τ = τ := by
    unfold clamp; rw [max_eq_right (by linarith), min_eq_right le_rfl]
  have h3 : clamp (-τ) τ (τ - h) = τ - h := by
    unfold clamp; rw [max_eq_right (by linarith), min_eq_right (by linarith)]
  rw [h1, h2, h3]
  field_simp [hh.ne']
  ring

private theorem clamp_affine_second_diff {r a s τ h : ℝ} (hr : 0 ≤ r) (hh : 0 < h)
    (havoid : |a + s * τ| ≠ r) (hsmall : h * |s| < |(|a + s * τ| - r)|) :
    clamp (-r) r (a + s * (τ + h)) - 2 * clamp (-r) r (a + s * τ) +
      clamp (-r) r (a + s * (τ - h)) = 0 := by
  have hbnd (δ : ℝ) (hδ : |δ| ≤ h) : |s * δ| < |(|a + s * τ| - r)| := by
    have : |s * δ| = |δ| * |s| := by rw [abs_mul, mul_comm]
    rw [this]
    exact lt_of_le_of_lt (mul_le_mul_of_nonneg_right hδ (abs_nonneg s)) hsmall
  rcases lt_or_gt_of_ne havoid with hlt | hgt
  · have hdist : |(|a + s * τ| - r)| = r - |a + s * τ| := by
      rw [abs_of_neg (by linarith)]; ring
    have hin (δ : ℝ) (hδ : |δ| ≤ h) : clamp (-r) r (a + s * (τ + δ)) = a + s * (τ + δ) := by
      have hs := hbnd δ hδ
      rw [hdist] at hs
      have htri : |a + s * (τ + δ)| ≤ |a + s * τ| + |s * δ| := by
        rw [show a + s * (τ + δ) = (a + s * τ) + s * δ by ring]
        exact abs_add_le _ _
      have hle : |a + s * (τ + δ)| ≤ r := by linarith
      unfold clamp
      rw [max_eq_right (abs_le.mp hle).1, min_eq_right (abs_le.mp hle).2]
    have hp := hin h (by rw [abs_of_pos hh])
    have h0 := hin 0 (by simp [hh.le])
    have hm := hin (-h) (by rw [abs_neg, abs_of_pos hh])
    simp only [add_zero, ← sub_eq_add_neg] at h0 hm
    rw [hp, h0, hm]
    ring
  · have hdist : |(|a + s * τ| - r)| = |a + s * τ| - r := abs_of_pos (by linarith)
    rcases lt_or_gt_of_ne (by
      intro h0
      rw [h0, abs_zero] at hgt
      linarith : a + s * τ ≠ 0) with hneg | hpos
    · have hout (δ : ℝ) (hδ : |δ| ≤ h) : clamp (-r) r (a + s * (τ + δ)) = -r := by
        have hs := hbnd δ hδ
        rw [hdist, abs_lt] at hs
        unfold clamp
        rw [max_eq_left (by linarith [abs_of_neg hneg]), min_eq_right (by linarith)]
      have hp := hout h (by rw [abs_of_pos hh])
      have h0 := hout 0 (by simp [hh.le])
      have hm := hout (-h) (by rw [abs_neg, abs_of_pos hh])
      simp only [add_zero, ← sub_eq_add_neg] at h0 hm
      rw [hp, h0, hm]
      ring
    · have hout (δ : ℝ) (hδ : |δ| ≤ h) : clamp (-r) r (a + s * (τ + δ)) = r := by
        have hs := hbnd δ hδ
        rw [hdist, abs_lt] at hs
        unfold clamp
        rw [max_eq_right (by linarith [abs_of_pos hpos]),
          min_eq_left (by linarith [abs_of_pos hpos])]
      have hp := hout h (by rw [abs_of_pos hh])
      have h0 := hout 0 (by simp [hh.le])
      have hm := hout (-h) (by rw [abs_neg, abs_of_pos hh])
      simp only [add_zero, ← sub_eq_add_neg] at h0 hm
      rw [hp, h0, hm]
      ring

private theorem saturated_pair {r m d : ℝ} (hr : 0 ≤ r) (hm : |m| ≤ r) (hd : 2 * r ≤ d) :
    stopStep r m d = r ∧ stopStep r m (-d) = -r := by
  have hb := abs_le.mp hm
  unfold stopStep clamp
  constructor
  · rw [max_eq_right (by linarith), min_eq_left (by linarith)]
  · rw [max_eq_left (by linarith), min_eq_right (by linarith)]

private theorem opposite_reversals {r x : ℝ} (hr : 0 ≤ r) :
    -(stopStep r r (-2 * x) + stopStep r (-r) (-2 * x)) / 2 = clamp (-r) r x := by
  unfold stopStep clamp
  simp only [min_def, max_def]
  split_ifs <;> linarith

/-- Start two trials at the same memory and saturate in opposite directions.
The negative mean after a common reversal recovers the signed loading for every input. -/
theorem reversal_recovers_zero_memory_loading {r m₀ x : ℝ} (hr : 0 ≤ r) (hm₀ : |m₀| ≤ r) :
    let mPos := stopStep r m₀ (2 * r)
    let mNeg := stopStep r m₀ (-(2 * r));
    -(stopStep r mPos (-2 * x) + stopStep r mNeg (-2 * x)) / 2 = clamp (-r) r x := by
  obtain ⟨hp, hn⟩ := saturated_pair hr hm₀ le_rfl
  dsimp only
  rw [hp, hn]
  exact opposite_reversals hr

/-- Opposite pulses saturate each coupled channel in either order. Only the two
post-reversal port readings are needed, even when the bank has antipodal axes. -/
theorem bank_reversal_recovers_loading {ι H : Type*} [NormedAddCommGroup H]
    [InnerProductSpace ℝ H] (I : Finset ι) (α r : ι → ℝ) (c : ι → H)
    (hr : ∀ i ∈ I, 0 ≤ r i) (m₀ : ι → ℝ) (hm₀ : ∀ i ∈ I, |m₀ i| ≤ r i)
    (w v : H) (hw : ∀ i ∈ I, 2 * r i ≤ |⟪c i, w⟫|) :
    let mPos := coupledBankNext r m₀ c w
    let mNeg := coupledBankNext r m₀ c (-w)
    let mRevPos := coupledBankNext r mPos c ((-2 : ℝ) • v)
    let mRevNeg := coupledBankNext r mNeg c ((-2 : ℝ) • v);
    -(1 / 2 : ℝ) • (coupledBankPort I α c mRevPos + coupledBankPort I α c mRevNeg) =
      zeroMemoryLoading I α r c v := by
  intro mPos mNeg mRevPos mRevNeg
  unfold zeroMemoryLoading coupledBankPort
  rw [← sum_add_distrib, smul_sum]
  apply sum_congr rfl
  intro i hi
  have hrev : -(mRevPos i + mRevNeg i) / 2 = clamp (-r i) (r i) ⟪c i, v⟫ := by
    simp only [mRevPos, mRevNeg, mPos, mNeg, coupledBankNext, coupledStopStep,
      inner_neg_right, real_inner_smul_right]
    have hd := hw i hi
    rcases le_total 0 ⟪c i, w⟫ with hp | hn
    · rw [abs_of_nonneg hp] at hd
      obtain ⟨h₁, h₂⟩ := saturated_pair (hr i hi) (hm₀ i hi) hd
      rw [h₁, h₂]
      exact opposite_reversals (hr i hi)
    · rw [abs_of_nonpos hn] at hd
      obtain ⟨h₁, h₂⟩ := saturated_pair (hr i hi) (hm₀ i hi) hd
      rw [neg_neg] at h₂
      rw [h₁, h₂, add_comm]
      exact opposite_reversals (hr i hi)
  dsimp only
  rw [← add_smul, smul_smul, ← hrev]
  congr 1
  ring

/-- Axis antipodal symmetry: `canonicalWeight` depends only on the unoriented line `±u`. -/
theorem canonicalWeight_neg_axis {ι H : Type*} [NormedAddCommGroup H] [InnerProductSpace ℝ H]
    (I : Finset ι) (α r : ι → ℝ) (c : ι → H) (u : H) (τ : ℝ) :
    canonicalWeight I α r c (-u) τ = canonicalWeight I α r c u τ := by
  unfold canonicalWeight
  apply sum_congr rfl
  intro i _
  have hneg : ⟪c i, -u⟫ = -⟪c i, u⟫ := inner_neg_right _ _
  have hcond : (⟪c i, -u⟫ ≠ 0 ∧ c i = ⟪c i, -u⟫ • (-u) ∧ r i / |⟪c i, -u⟫| = τ) ↔
      (⟪c i, u⟫ ≠ 0 ∧ c i = ⟪c i, u⟫ • u ∧ r i / |⟪c i, u⟫| = τ) := by
    rw [hneg, neg_smul, smul_neg, neg_neg, abs_neg, neg_ne_zero]
  by_cases h : ⟪c i, u⟫ ≠ 0 ∧ c i = ⟪c i, u⟫ • u ∧ r i / |⟪c i, u⟫| = τ
  · rw [if_pos (hcond.mpr h), if_pos h]
  · rw [if_neg (mt hcond.mp h), if_neg h]

/-- Gauge invariance of `canonicalWeight` under nonzero per-stop rescaling
`(α_i, r_i, c_i) ↦ (α_i / s_i^2, |s_i| * r_i, s_i • c_i)`. -/
theorem canonicalWeight_scaling_gauge_invariant {ι H : Type*} [NormedAddCommGroup H]
    [InnerProductSpace ℝ H] (I : Finset ι) (α r s : ι → ℝ) (c : ι → H)
    (hs : ∀ i ∈ I, s i ≠ 0) (u : H) (τ : ℝ) :
    canonicalWeight I (fun i => α i / (s i) ^ 2) (fun i => |s i| * r i)
      (fun i => s i • c i) u τ = canonicalWeight I α r c u τ := by
  unfold canonicalWeight
  apply sum_congr rfl
  intro i hi
  have hsi : s i ≠ 0 := hs i hi
  have hsa : |s i| ≠ 0 := abs_ne_zero.mpr hsi
  have hcond :
      (⟪s i • c i, u⟫ ≠ 0 ∧ s i • c i = ⟪s i • c i, u⟫ • u ∧
        |s i| * r i / |⟪s i • c i, u⟫| = τ) ↔
      (⟪c i, u⟫ ≠ 0 ∧ c i = ⟪c i, u⟫ • u ∧ r i / |⟪c i, u⟫| = τ) := by
    rw [real_inner_smul_left, abs_mul, mul_div_mul_left _ _ hsa]
    constructor
    · rintro ⟨hne, hal, hτ⟩
      refine ⟨right_ne_zero_of_mul hne, ?_, hτ⟩
      rw [mul_smul] at hal
      exact smul_right_injective H hsi hal
    · rintro ⟨hne, hal, hτ⟩
      refine ⟨mul_ne_zero hsi hne, ?_, hτ⟩
      rw [mul_smul, ← hal]
  by_cases h : ⟪c i, u⟫ ≠ 0 ∧ c i = ⟪c i, u⟫ • u ∧ r i / |⟪c i, u⟫| = τ
  · rw [if_pos (hcond.mpr h), if_pos h, norm_smul, Real.norm_eq_abs, mul_pow, sq_abs]
    field_simp [hsi]
  · rw [if_neg (mt hcond.mp h), if_neg h]

/-- Orthogonal equivariance: applying any linear isometry `U : H →ₗᵢ[ℝ] H` preserves
`canonicalWeight` along rotated axes `U u`. -/
theorem canonicalWeight_orthogonal_equivariant {ι H : Type*} [NormedAddCommGroup H]
    [InnerProductSpace ℝ H] (U : H →ₗᵢ[ℝ] H) (I : Finset ι) (α r : ι → ℝ) (c : ι → H)
    (u : H) (τ : ℝ) :
    canonicalWeight I α r (fun i => U (c i)) (U u) τ = canonicalWeight I α r c u τ := by
  unfold canonicalWeight
  apply sum_congr rfl
  intro i _
  have hcond :
      (⟪U (c i), U u⟫ ≠ 0 ∧ U (c i) = ⟪U (c i), U u⟫ • U u ∧
        r i / |⟪U (c i), U u⟫| = τ) ↔
      (⟪c i, u⟫ ≠ 0 ∧ c i = ⟪c i, u⟫ • u ∧ r i / |⟪c i, u⟫| = τ) := by
    rw [U.inner_map_map, ← map_smul U]
    constructor
    · rintro ⟨hne, hal, hτ⟩
      exact ⟨hne, U.injective hal, hτ⟩
    · rintro ⟨hne, hal, hτ⟩
      exact ⟨hne, congrArg U hal, hτ⟩
  by_cases h : ⟪c i, u⟫ ≠ 0 ∧ c i = ⟪c i, u⟫ • u ∧ r i / |⟪c i, u⟫| = τ
  · rw [if_pos (hcond.mpr h), if_pos h, U.norm_map]
  · rw [if_neg (mt hcond.mp h), if_neg h]

private theorem exists_real_avoiding (bad : Finset ℝ) : ∃ t : ℝ, t ∉ bad := by
  classical
  have hex : ∃ n : ℕ, (n : ℝ) ∉ bad := by
    by_contra hall
    push Not at hall
    have hsub : (range (bad.card + 1)).image (fun n : ℕ => (n : ℝ)) ⊆ bad := by
      intro x hx
      obtain ⟨n, _, rfl⟩ := mem_image.mp hx
      exact hall n
    have hcard := card_le_card hsub
    rw [card_image_of_injective _ Nat.cast_injective, card_range] at hcard
    omega
  exact ⟨hex.choose, hex.choose_spec⟩

private theorem exists_dir_avoiding_orth {H : Type*} [NormedAddCommGroup H]
    [InnerProductSpace ℝ H] {u p₀ : H} (hp₀_orth : ⟪u, p₀⟫ = 0) (_hp₀_ne : p₀ ≠ 0)
    (L : List H) (hL : ∀ p ∈ L, ⟪u, p⟫ = 0 ∧ p ≠ 0) :
    ∃ w : H, ⟪u, w⟫ = 0 ∧ ∀ p ∈ L, ⟪p, w⟫ ≠ 0 := by
  classical
  induction L with
  | nil => exact ⟨p₀, hp₀_orth, fun _ h => by cases h⟩
  | cons p rest ih =>
    have hp := hL p List.mem_cons_self
    obtain ⟨w, hw_orth, hw_av⟩ := ih (fun q hq => hL q (List.mem_cons_of_mem _ hq))
    by_cases hpw : ⟪p, w⟫ ≠ 0
    · refine ⟨w, hw_orth, fun q hq => ?_⟩
      rcases List.mem_cons.mp hq with rfl | hmem
      · exact hpw
      · exact hw_av q hmem
    · push Not at hpw
      have hbad : ∃ S : Finset ℝ, (0 : ℝ) ∈ S ∧
          ∀ q ∈ rest, ∀ t : ℝ, ⟪q, w + t • p⟫ = 0 → t ∈ S := by
        clear hL hp hw_orth hpw ih
        induction rest with
        | nil => exact ⟨{0}, mem_singleton_self 0, fun _ h => by cases h⟩
        | cons q qs ihq =>
          obtain ⟨S, h0S, hS⟩ := ihq (fun z hz => hw_av z (List.mem_cons_of_mem _ hz))
          have hqw : ⟪q, w⟫ ≠ 0 := hw_av q List.mem_cons_self
          refine ⟨insert (-⟪q, w⟫ / ⟪q, p⟫) S, mem_insert_of_mem h0S, fun z hz t ht => ?_⟩
          rcases List.mem_cons.mp hz with he | hmem
          · subst z
            have hlin : ⟪q, w⟫ + t * ⟪q, p⟫ = 0 := by
              simpa [inner_add_right, real_inner_smul_right] using ht
            have hqp : ⟪q, p⟫ ≠ 0 := by
              intro h0; rw [h0, mul_zero, add_zero] at hlin; exact hqw hlin
            have hteq : t = -⟪q, w⟫ / ⟪q, p⟫ := by
              field_simp [hqp]; linarith
            rw [hteq]
            exact mem_insert_self _ _
          · exact mem_insert_of_mem (hS z hmem t ht)
      obtain ⟨S, h0S, hS⟩ := hbad
      obtain ⟨t, ht⟩ := exists_real_avoiding S
      have ht0 : t ≠ 0 := fun h => ht (by rwa [h])
      refine ⟨w + t • p, ?_, fun q hq => ?_⟩
      · rw [inner_add_right, real_inner_smul_right, hw_orth, hp.1, mul_zero, add_zero]
      · rcases List.mem_cons.mp hq with rfl | hmem
        · rw [inner_add_right, real_inner_smul_right, hpw, zero_add, real_inner_self_eq_norm_sq]
          exact mul_ne_zero ht0 (pow_ne_zero 2 (norm_ne_zero_iff.mpr hp.2))
        · intro heq
          exact ht (hS q hmem t heq)

/-- Purely algebraic finite-hyperplane avoidance result in ANY real Hilbert space `H`
(works cleanly in `dim H = 1` as well as infinite dimension): for any unit vector `u`,
shift `τ`, and finite bank `(I, r, c)`, there exists `e₀ ∈ u^⊥` such that NO non-aligned
stop `j ∈ I` sits on its yield boundary `|⟪c j, e₀ + τ • u⟫| = r j`. -/
theorem exists_hyperplane_avoiding_point {ι H : Type*} [NormedAddCommGroup H]
    [InnerProductSpace ℝ H] (I : Finset ι) (r : ι → ℝ) (c : ι → H)
    {u : H} (hu : ‖u‖ = 1) (τ : ℝ) :
    ∃ e₀ : H, ⟪u, e₀⟫ = 0 ∧
      ∀ j ∈ I, c j ≠ ⟪c j, u⟫ • u → |⟪c j, e₀ + τ • u⟫| ≠ r j := by
  classical
  let proj : ι → H := fun j => c j - ⟪c j, u⟫ • u
  let badI : Finset ι := I.filter fun j => c j ≠ ⟪c j, u⟫ • u
  have hporth (j : ι) : ⟪u, proj j⟫ = 0 := by
    simp only [proj, inner_sub_right, real_inner_smul_right, real_inner_self_eq_norm_sq, hu,
      one_pow, mul_one, real_inner_comm u (c j), sub_self]
  have hpne (j : ι) (hj : j ∈ badI) : proj j ≠ 0 := by
    have hne := (mem_filter.mp hj).2
    intro h0
    exact hne (sub_eq_zero.mp h0)
  by_cases hemp : badI = ∅
  · refine ⟨0, by simp, fun j hj hne => ?_⟩
    have : j ∈ badI := mem_filter.mpr ⟨hj, hne⟩
    rw [hemp] at this
    cases this
  · obtain ⟨j₀, hj₀⟩ := nonempty_iff_ne_empty.mpr hemp
    let L := badI.toList.map proj
    have hL : ∀ p ∈ L, ⟪u, p⟫ = 0 ∧ p ≠ 0 := by
      intro p hp
      obtain ⟨j, hj, rfl⟩ := List.mem_map.mp hp
      exact ⟨hporth j, hpne j (mem_toList.mp hj)⟩
    obtain ⟨w, hw_orth, hw_av⟩ := exists_dir_avoiding_orth (hporth j₀) (hpne j₀ hj₀) L hL
    have hbad_s : ∃ S : Finset ℝ, ∀ j ∈ badI, ∀ s : ℝ,
        |⟪c j, s • w + τ • u⟫| = r j → s ∈ S := by
      refine ⟨badI.biUnion (fun j =>
        {(r j - τ * ⟪c j, u⟫) / ⟪proj j, w⟫, (-r j - τ * ⟪c j, u⟫) / ⟪proj j, w⟫}), ?_⟩
      intro j hj s heq
      have hpw : ⟪proj j, w⟫ ≠ 0 := hw_av (proj j) (List.mem_map.mpr ⟨j, mem_toList.mpr hj, rfl⟩)
      have hcw : ⟪c j, w⟫ = ⟪proj j, w⟫ := by
        simp only [proj, inner_sub_left, real_inner_smul_left, hw_orth, mul_zero, sub_zero]
      have hlin : ⟪c j, s • w + τ • u⟫ = s * ⟪proj j, w⟫ + τ * ⟪c j, u⟫ := by
        rw [inner_add_right, real_inner_smul_right, real_inner_smul_right, hcw]
      rw [hlin] at heq
      refine mem_biUnion.mpr ⟨j, hj, ?_⟩
      rcases eq_or_eq_neg_of_abs_eq heq with hp | hm
      · have : s = (r j - τ * ⟪c j, u⟫) / ⟪proj j, w⟫ := by field_simp [hpw]; linarith
        rw [this]; exact mem_insert_self _ _
      · have : s = (-r j - τ * ⟪c j, u⟫) / ⟪proj j, w⟫ := by field_simp [hpw]; linarith
        rw [this]; exact mem_insert_of_mem (mem_singleton_self _)
    obtain ⟨S, hS⟩ := hbad_s
    obtain ⟨s, hs⟩ := exists_real_avoiding S
    refine ⟨s • w, by rw [real_inner_smul_right, hw_orth, mul_zero], fun j hj hne heq => ?_⟩
    exact hs (hS j (mem_filter.mpr ⟨hj, hne⟩) s heq)

private theorem exists_small_pos_below (I : Finset ι) (δ : ι → ℝ)
    (hpos : ∀ i ∈ I, 0 < δ i) : ∃ h : ℝ, 0 < h ∧ ∀ i ∈ I, h < δ i := by
  classical
  induction I using Finset.induction_on with
  | empty => exact ⟨1, one_pos, fun _ h => by cases h⟩
  | insert a s ha ih =>
    obtain ⟨h0, hh0, hbd⟩ := ih (fun i hi => hpos i (mem_insert_of_mem hi))
    have ha0 : 0 < δ a := hpos a (mem_insert_self a s)
    refine ⟨min (δ a / 2) h0, lt_min (by positivity) hh0, fun i hi => ?_⟩
    rcases mem_insert.mp hi with rfl | hmem
    · exact lt_of_le_of_lt (min_le_left _ _) (by linarith)
    · exact lt_of_le_of_lt (min_le_right _ _) (hbd i hmem)

/-- Hyperplane centered second-difference extraction (`M4-T4`): along any unit direction `u`
and positive threshold `τ > 0`, evaluating `Φ_B` at `e₀ + (τ ± h) • u` and `e₀ + τ • u` for
sufficiently small `h > 0` recovers `canonicalWeight I α r c u τ` exactly! -/
theorem loading_second_difference_recovers_canonicalWeight {ι H : Type*} [NormedAddCommGroup H]
    [InnerProductSpace ℝ H] (I : Finset ι) (α r : ι → ℝ) (c : ι → H)
    (hr : ∀ i ∈ I, 0 ≤ r i) {u : H} (hu : ‖u‖ = 1) {τ : ℝ} (hτ : 0 < τ) :
    ∃ e₀ : H, ⟪u, e₀⟫ = 0 ∧ ∃ δ > 0, ∀ h : ℝ, 0 < h → h < δ →
      -⟪u, zeroMemoryLoading I α r c (e₀ + (τ + h) • u) -
        (2 : ℝ) • zeroMemoryLoading I α r c (e₀ + τ • u) +
        zeroMemoryLoading I α r c (e₀ + (τ - h) • u)⟫ / h =
        canonicalWeight I α r c u τ := by
  classical
  obtain ⟨e₀, he₀_orth, havoid⟩ := exists_hyperplane_avoiding_point I r c hu τ
  let Δ : ι → ℝ := fun i =>
    if ⟪c i, u⟫ ≠ 0 ∧ c i = ⟪c i, u⟫ • u ∧ r i / |⟪c i, u⟫| = τ then τ
    else if ⟪c i, u⟫ = 0 then 1
    else |(|⟪c i, e₀ + τ • u⟫| - r i)| / |⟪c i, u⟫|
  have hΔ_pos : ∀ i ∈ I, 0 < Δ i := by
    intro i hi
    unfold Δ
    split_ifs with h1 h2
    · exact hτ
    · exact one_pos
    · have hne_abs : |⟪c i, e₀ + τ • u⟫| ≠ r i := by
        by_cases hal : c i = ⟪c i, u⟫ • u
        · have hcu_eq : ⟪c i, e₀ + τ • u⟫ = τ * ⟪c i, u⟫ := by
            conv_lhs => rw [hal]
            rw [real_inner_smul_left, inner_add_right, he₀_orth, zero_add,
              real_inner_smul_right, real_inner_self_eq_norm_sq, hu, one_pow, mul_one, mul_comm]
          rw [hcu_eq, abs_mul, abs_of_pos hτ]
          intro heq
          apply h1
          refine ⟨h2, hal, ?_⟩
          have hab : 0 < |⟪c i, u⟫| := abs_pos.mpr h2
          rw [div_eq_iff hab.ne']
          linarith
        · exact havoid i hi hal
      have hnum : 0 < |(|⟪c i, e₀ + τ • u⟫| - r i)| := abs_pos.mpr (sub_ne_zero.mpr hne_abs)
      exact div_pos hnum (abs_pos.mpr h2)
  obtain ⟨δ, hδ_pos, hδ_lt⟩ := exists_small_pos_below I Δ hΔ_pos
  refine ⟨e₀, he₀_orth, δ, hδ_pos, fun h hh hlt => ?_⟩
  have hsum_rew :
      ⟪u, zeroMemoryLoading I α r c (e₀ + (τ + h) • u) -
        (2 : ℝ) • zeroMemoryLoading I α r c (e₀ + τ • u) +
        zeroMemoryLoading I α r c (e₀ + (τ - h) • u)⟫ =
      ∑ i ∈ I, α i * ⟪c i, u⟫ *
        (clamp (-r i) (r i) ⟪c i, e₀ + (τ + h) • u⟫ -
          2 * clamp (-r i) (r i) ⟪c i, e₀ + τ • u⟫ +
          clamp (-r i) (r i) ⟪c i, e₀ + (τ - h) • u⟫) := by
    have hport (v : H) : ⟪u, zeroMemoryLoading I α r c v⟫ =
        ∑ i ∈ I, α i * ⟪c i, u⟫ * clamp (-r i) (r i) ⟪c i, v⟫ := by
      unfold zeroMemoryLoading coupledBankPort
      rw [inner_sum]
      apply sum_congr rfl
      intro i _
      rw [real_inner_smul_right, real_inner_comm u (c i)]
      ring
    rw [inner_add_right, inner_sub_right, real_inner_smul_right, hport, hport, hport,
      mul_sum, ← sum_sub_distrib, ← sum_add_distrib]
    apply sum_congr rfl
    intro i _
    ring
  rw [hsum_rew, ← sum_neg_distrib, sum_div]
  unfold canonicalWeight
  apply sum_congr rfl
  intro i hi
  have hhi := hlt.trans (hδ_lt i hi)
  have hlin (t : ℝ) : ⟪c i, e₀ + t • u⟫ = ⟪c i, e₀⟫ + ⟪c i, u⟫ * t := by
    rw [inner_add_right, real_inner_smul_right]; ring
  by_cases hhit : ⟪c i, u⟫ ≠ 0 ∧ c i = ⟪c i, u⟫ • u ∧ r i / |⟪c i, u⟫| = τ
  · rw [if_pos hhit]
    have hdt : h < τ := by
      unfold Δ at hhi
      rwa [if_pos hhit] at hhi
    have hce0 : ⟪c i, e₀⟫ = 0 := by
      rw [hhit.2.1, real_inner_smul_left, he₀_orth, mul_zero]
    have hc_sq : ⟪c i, u⟫ ^ 2 = ‖c i‖ ^ 2 := by
      conv_rhs => rw [hhit.2.1]
      rw [norm_smul, Real.norm_eq_abs, hu, mul_one, sq_abs]
    have hsc (t : ℝ) : clamp (-r i) (r i) ⟪c i, e₀ + t • u⟫ =
        ⟪c i, u⟫ * clamp (-τ) τ t := by
      rw [hlin t, hce0, zero_add, clamp_scale_mul (hr i hi) hhit.1, hhit.2.2]
    rw [hsc (τ + h), hsc τ, hsc (τ - h)]
    have hunit := clamp_unit_second_diff hτ hh hdt
    calc -(α i * ⟪c i, u⟫ *
          (⟪c i, u⟫ * clamp (-τ) τ (τ + h) - 2 * (⟪c i, u⟫ * clamp (-τ) τ τ) +
            ⟪c i, u⟫ * clamp (-τ) τ (τ - h))) / h
        = α i * ⟪c i, u⟫ ^ 2 *
          (-(clamp (-τ) τ (τ + h) - 2 * clamp (-τ) τ τ + clamp (-τ) τ (τ - h)) / h) := by ring
      _ = α i * ‖c i‖ ^ 2 := by rw [hunit, mul_one, hc_sq]
  · rw [if_neg hhit]
    by_cases h0 : ⟪c i, u⟫ = 0
    · simp [h0]
    · have hsmall : h * |⟪c i, u⟫| < |(|⟪c i, e₀⟫ + ⟪c i, u⟫ * τ| - r i)| := by
        unfold Δ at hhi
        rw [if_neg hhit, if_neg h0, hlin τ] at hhi
        exact (lt_div_iff₀ (abs_pos.mpr h0)).mp hhi
      have hzero : clamp (-r i) (r i) (⟪c i, e₀⟫ + ⟪c i, u⟫ * (τ + h)) -
          2 * clamp (-r i) (r i) (⟪c i, e₀⟫ + ⟪c i, u⟫ * τ) +
          clamp (-r i) (r i) (⟪c i, e₀⟫ + ⟪c i, u⟫ * (τ - h)) = 0 := by
        exact clamp_affine_second_diff (hr i hi) hh (by
          intro heq
          rw [heq, sub_self, abs_zero] at hsmall
          exact (not_lt.mpr (mul_nonneg hh.le (abs_nonneg _))) hsmall) hsmall
      rw [hlin (τ + h), hlin τ, hlin (τ - h), hzero]
      simp

-- Group a finite signed bank by unoriented lines, without a choice of global orientation.
private def axis {H : Type*} [NormedAddCommGroup H] [InnerProductSpace ℝ H]
    (x : H) : Set H := {y | ∃ s : ℝ, y = s • x}

private theorem axis_scale {H : Type*} [NormedAddCommGroup H] [InnerProductSpace ℝ H]
    (x : H) {s : ℝ} (hs : s ≠ 0) : axis (s • x) = axis x := by
  ext y
  constructor
  · rintro ⟨t, rfl⟩
    exact ⟨t * s, smul_smul _ _ _⟩
  · rintro ⟨t, rfl⟩
    exact ⟨t / s, by rw [smul_smul, div_mul_cancel₀ _ hs]⟩

private theorem axis_unit {H : Type*} [NormedAddCommGroup H] [InnerProductSpace ℝ H]
    {x : H} (hx : x ≠ 0) : ∃ u : H, ‖u‖ = 1 ∧ axis x = axis u := by
  have hn := norm_pos_iff.mpr hx
  refine ⟨‖x‖⁻¹ • x, ?_, (axis_scale x (inv_ne_zero hn.ne')).symm⟩
  rw [norm_smul, Real.norm_eq_abs, abs_of_pos (inv_pos.mpr hn), inv_mul_cancel₀ hn.ne']

private theorem aligned_iff {H : Type*} [NormedAddCommGroup H] [InnerProductSpace ℝ H]
    {x u : H} (hx : x ≠ 0) (hu : ‖u‖ = 1) :
    axis x = axis u ↔ ⟪x, u⟫ ≠ 0 ∧ x = ⟪x, u⟫ • u := by
  constructor
  · intro h
    have hm : x ∈ axis x := ⟨1, (one_smul ℝ x).symm⟩
    rw [h] at hm
    obtain ⟨s, rfl⟩ := hm
    rw [real_inner_smul_left, real_inner_self_eq_norm_sq, hu, one_pow, mul_one]
    exact ⟨fun h0 => hx (by rw [h0, zero_smul]), rfl⟩
  · rintro ⟨hn, he⟩
    exact (congrArg axis he).trans (axis_scale u hn)

private theorem aligned_norm {H : Type*} [NormedAddCommGroup H] [InnerProductSpace ℝ H]
    {x u : H} (hu : ‖u‖ = 1) (he : x = ⟪x, u⟫ • u) : |⟪x, u⟫| = ‖x‖ := by
  conv_rhs => rw [he]
  rw [norm_smul, Real.norm_eq_abs, hu, mul_one]

private theorem zero_loading {ι H : Type*} [NormedAddCommGroup H] [InnerProductSpace ℝ H]
    (I : Finset ι) (α r : ι → ℝ) (c : ι → H)
    (hr : ∀ i ∈ I, 0 < r i) (hc : ∀ i ∈ I, c i ≠ 0)
    (hw : ∀ u : H, ‖u‖ = 1 → ∀ τ : ℝ, 0 < τ → canonicalWeight I α r c u τ = 0)
    (v : H) : zeroMemoryLoading I α r c v = 0 := by
  classical
  let key := fun i => (axis (c i), r i / ‖c i‖)
  have hmap : ∀ i ∈ I, key i ∈ I.image key := fun i hi => mem_image_of_mem key hi
  unfold zeroMemoryLoading coupledBankPort
  rw [← sum_fiberwise_of_maps_to hmap]
  apply sum_eq_zero
  intro k hk
  obtain ⟨j, hj, rfl⟩ := mem_image.mp hk
  obtain ⟨u, hu, hju⟩ := axis_unit (hc j hj)
  let τ := r j / ‖c j‖
  have hτ : 0 < τ := div_pos (hr j hj) (norm_pos_iff.mpr (hc j hj))
  have hsum := hw u hu τ hτ
  let z := clamp (-τ) τ ⟪u, v⟫
  rw [sum_filter]
  calc
    _ = (canonicalWeight I α r c u τ * z) • u := by
      unfold canonicalWeight
      rw [sum_mul, sum_smul]
      apply sum_congr rfl
      intro i hi
      have heq : key i = key j ↔
          ⟪c i, u⟫ ≠ 0 ∧ c i = ⟪c i, u⟫ • u ∧ r i / |⟪c i, u⟫| = τ := by
        change (axis (c i), r i / ‖c i‖) = (axis (c j), τ) ↔ _
        rw [Prod.mk.injEq, hju, aligned_iff (hc i hi) hu, and_assoc]
        exact and_congr_right fun _ => and_congr_right fun hal => by rw [aligned_norm hu hal]
      rw [if_congr heq rfl rfl]
      split_ifs with h
      · have hn := aligned_norm hu h.2.1
        have hcl : clamp (-r i) (r i) ⟪c i, v⟫ = ⟪c i, u⟫ * z := by
          have hin : ⟪c i, v⟫ = ⟪c i, u⟫ * ⟪u, v⟫ := by
            conv_lhs => rw [h.2.1]
            rw [real_inner_smul_left]
          rw [hin, clamp_scale_mul (hr i hi).le h.1, h.2.2]
        dsimp only
        rw [hcl, ← hn, sq_abs]
        calc
          _ = (α i * (⟪c i, u⟫ * z)) • (⟪c i, u⟫ • u) := congrArg (_ • ·) h.2.1
          _ = _ := by rw [smul_smul]; congr 1; ring
      · rw [zero_mul, zero_smul]
    _ = 0 := by rw [hsum, zero_mul, zero_smul]

/-- Full closure of M2's open global identifiability conjecture (`M4-T4`):
for any two finite coupled stop banks `B₁, B₂` with `r_i > 0` and `c_i ≠ 0` in ANY real Hilbert
space `H`, their zero-memory loading responses agree everywhere **if and only if** their
canonical yield-threshold measures `canonicalWeight` agree on every unit axis `u` and every
threshold `τ > 0`! -/
theorem coupledBank_global_identifiability_iff {ι₁ ι₂ H : Type*} [NormedAddCommGroup H]
    [InnerProductSpace ℝ H] (I₁ : Finset ι₁) (α₁ r₁ : ι₁ → ℝ) (c₁ : ι₁ → H)
    (I₂ : Finset ι₂) (α₂ r₂ : ι₂ → ℝ) (c₂ : ι₂ → H)
    (hr₁ : ∀ i ∈ I₁, 0 < r₁ i) (hc₁ : ∀ i ∈ I₁, c₁ i ≠ 0)
    (hr₂ : ∀ i ∈ I₂, 0 < r₂ i) (hc₂ : ∀ i ∈ I₂, c₂ i ≠ 0) :
    (∀ v : H, zeroMemoryLoading I₁ α₁ r₁ c₁ v = zeroMemoryLoading I₂ α₂ r₂ c₂ v) ↔
      (∀ u : H, ‖u‖ = 1 → ∀ τ : ℝ, 0 < τ →
        canonicalWeight I₁ α₁ r₁ c₁ u τ = canonicalWeight I₂ α₂ r₂ c₂ u τ) := by
  classical
  let I := I₁.disjSum I₂
  let a := Sum.elim α₁ (fun j => -α₂ j)
  let r := Sum.elim r₁ r₂
  let c := Sum.elim c₁ c₂
  have hc : ∀ i ∈ I, c i ≠ 0 := by
    rintro (i | i) hi
    · exact hc₁ i (by simpa [I] using hi)
    · exact hc₂ i (by simpa [I] using hi)
  have hr : ∀ i ∈ I, 0 < r i := by
    rintro (i | i) hi
    · exact hr₁ i (by simpa [I] using hi)
    · exact hr₂ i (by simpa [I] using hi)
  have hL (v : H) : zeroMemoryLoading I a r c v =
      zeroMemoryLoading I₁ α₁ r₁ c₁ v - zeroMemoryLoading I₂ α₂ r₂ c₂ v := by
    simp [zeroMemoryLoading, coupledBankPort, I, a, r, c, sum_disjSum, sub_eq_add_neg]
  have hW (u : H) (τ : ℝ) : canonicalWeight I a r c u τ =
      canonicalWeight I₁ α₁ r₁ c₁ u τ - canonicalWeight I₂ α₂ r₂ c₂ u τ := by
    simp only [canonicalWeight, I, a, r, c, sum_disjSum, Sum.elim_inl, Sum.elim_inr,
      sub_eq_add_neg, ← sum_neg_distrib]
    congr 1
    apply sum_congr rfl
    intro i _
    split_ifs <;> simp
  constructor
  · intro heq u hu τ hτ
    obtain ⟨e, _, δ, hδ, hf⟩ := loading_second_difference_recovers_canonicalWeight
      I a r c (fun i hi => (hr i hi).le) hu hτ
    have h := hf (δ / 2) (by linarith) (by linarith)
    have hz (v : H) : zeroMemoryLoading I a r c v = 0 := (hL v).trans (sub_eq_zero.mpr (heq v))
    simpa [hz, hW, sub_eq_zero] using h.symm
  · intro heq v
    apply sub_eq_zero.mp
    rw [← hL]
    exact zero_loading I a r c hr hc (fun u hu τ ht =>
      (hW u τ).trans (sub_eq_zero.mpr (heq u hu τ ht))) v

/-- Orthogonal conjugacy corollary (`M4-T4`): rotating the bank by any orthogonal equivalence
`U : H ≃ₗᵢ[ℝ] H` preserves `zeroMemoryLoading` equivariantly and matches `canonicalWeight`
on rotated axes. -/
theorem coupledBank_orthogonal_identifiability_iff {ι₁ ι₂ H : Type*} [NormedAddCommGroup H]
    [InnerProductSpace ℝ H] (U : H ≃ₗᵢ[ℝ] H)
    (I₁ : Finset ι₁) (α₁ r₁ : ι₁ → ℝ) (c₁ : ι₁ → H)
    (I₂ : Finset ι₂) (α₂ r₂ : ι₂ → ℝ) (c₂ : ι₂ → H)
    (hr₁ : ∀ i ∈ I₁, 0 < r₁ i) (hc₁ : ∀ i ∈ I₁, c₁ i ≠ 0)
    (hr₂ : ∀ i ∈ I₂, 0 < r₂ i) (hc₂ : ∀ i ∈ I₂, c₂ i ≠ 0) :
    (∀ v : H, zeroMemoryLoading I₁ α₁ r₁ (fun i => U (c₁ i)) v =
      zeroMemoryLoading I₂ α₂ r₂ c₂ v) ↔
      (∀ u : H, ‖u‖ = 1 → ∀ τ : ℝ, 0 < τ →
        canonicalWeight I₁ α₁ r₁ c₁ u τ = canonicalWeight I₂ α₂ r₂ c₂ (U u) τ) := by
  have hne : ∀ i ∈ I₁, U (c₁ i) ≠ 0 :=
    fun i hi h0 => hc₁ i hi (U.injective (by simpa using h0))
  rw [coupledBank_global_identifiability_iff I₁ α₁ r₁ (fun i => U (c₁ i)) I₂ α₂ r₂ c₂
    hr₁ hne hr₂ hc₂]
  constructor
  · intro h u hu τ hτ
    have := h (U u) (by rw [U.norm_map, hu]) τ hτ
    exact (canonicalWeight_orthogonal_equivariant U.toLinearIsometry I₁ α₁ r₁ c₁ u τ).symm.trans
      this
  · intro h u hu τ hτ
    have h1 := h (U.symm u) (by rw [U.symm.norm_map, hu]) τ hτ
    have happ : U (U.symm u) = u := U.apply_symm_apply u
    rw [happ] at h1
    have heq := canonicalWeight_orthogonal_equivariant U.toLinearIsometry I₁ α₁ r₁ c₁ (U.symm u) τ
    rw [show (U.toLinearIsometry : H → H) (U.symm u) = u from happ] at heq
    exact heq.trans h1

/-- One-shot finite-difference decoupling of a linear spring `K : Op H` from a saturated stop
bank: for any `v : H` and `s > 0` saturating every active stop along `v`,
`( (K + Φ)(2 s v) - (K + Φ)(s v) ) / s = K v` identically (zero limits needed!). -/
theorem linear_spring_bank_decoupling_identifiability {ι H : Type*} [NormedAddCommGroup H]
    [InnerProductSpace ℝ H] (K : Op H) (I : Finset ι) (α r : ι → ℝ) (c : ι → H)
    (hr : ∀ i ∈ I, 0 ≤ r i) (v : H) {s : ℝ} (hs : 0 < s)
    (hsat : ∀ i ∈ I, ⟪c i, v⟫ ≠ 0 → r i ≤ s * |⟪c i, v⟫|) :
    let F : H → H := fun w => K w + zeroMemoryLoading I α r c w
    (1 / s) • (F ((2 * s) • v) - F (s • v)) = K v := by
  intro F
  have hphi : zeroMemoryLoading I α r c ((2 * s) • v) = zeroMemoryLoading I α r c (s • v) := by
    unfold zeroMemoryLoading coupledBankPort
    apply sum_congr rfl
    intro i hi
    dsimp only
    congr 2
    by_cases h0 : ⟪c i, v⟫ = 0
    · simp [real_inner_smul_right, h0]
    · have hbd := hsat i hi h0
      rw [real_inner_smul_right, real_inner_smul_right]
      rcases lt_or_gt_of_ne h0 with hn | hp
      · rw [abs_of_neg hn] at hbd
        unfold clamp
        rw [max_eq_left (by nlinarith), min_eq_right (by linarith [hr i hi]),
          max_eq_left (by nlinarith), min_eq_right (by linarith [hr i hi])]
      · rw [abs_of_pos hp] at hbd
        unfold clamp
        rw [max_eq_right (by nlinarith [hr i hi]), min_eq_left (by nlinarith),
          max_eq_right (by nlinarith [hr i hi]), min_eq_left (by nlinarith)]
  simp only [F, hphi, add_sub_add_right_eq_sub, ← sub_smul, map_smul, smul_smul]
  have : 1 / s * (2 * s - s) = 1 := by field_simp [hs.ne']; ring
  rw [this, one_smul]

end GlobalIdentifiability

/-! ## 2. Block M4-T5: Bolker Zonotope Uniqueness & Gram+Zonotope Refutation -/

section BolkerZonotopes

open Classical in
/-- Summed axis yield force `F_B(u) = ∑_{c_i ∥ u} α_i * r_i * ‖c_i‖` along unit axis `±u`.
Notice exact consistency with `M4-T4`: `F_B(u) = ∑_τ canonicalWeight(u, τ) * τ`. -/
def axisYieldForce {ι H : Type*} [NormedAddCommGroup H] [InnerProductSpace ℝ H]
    (I : Finset ι) (α r : ι → ℝ) (c : ι → H) (u : H) : ℝ :=
  ∑ i ∈ I,
    if ⟪c i, u⟫ ≠ 0 ∧ c i = ⟪c i, u⟫ • u then α i * r i * ‖c i‖ else 0

private theorem abs_affine_second_diff {a s h : ℝ} (hh : 0 < h) (havoid : a ≠ 0)
    (hsmall : h * |s| < |a|) :
    |a + s * h| - 2 * |a| + |a - s * h| = 0 := by
  have hbd : |s * h| < |a| := by rwa [abs_mul, abs_of_pos hh, mul_comm]
  rcases lt_or_gt_of_ne havoid with hneg | hpos
  · have hlt := abs_lt.mp hbd
    rw [abs_of_neg hneg] at hlt
    rw [abs_of_neg hneg, abs_of_neg (by linarith), abs_of_neg (by linarith)]
    ring
  · have hlt := abs_lt.mp hbd
    rw [abs_of_pos hpos] at hlt
    rw [abs_of_pos hpos, abs_of_pos (by linarith), abs_of_pos (by linarith)]
    ring

/-- Centered second-difference extraction of `axisYieldForce` from the static stiction zonotope
support function `zonotopeSupport` at a generic tangent point `e₀ ∈ u^⊥`. -/
theorem zonotope_support_second_difference_recovers_axisYieldForce {ι H : Type*}
    [NormedAddCommGroup H] [InnerProductSpace ℝ H] (I : Finset ι) (α r : ι → ℝ) (c : ι → H)
    {u : H} (hu : ‖u‖ = 1) :
    ∃ e₀ : H, ⟪u, e₀⟫ = 0 ∧ ∃ δ > 0, ∀ h : ℝ, 0 < h → h < δ →
      (zonotopeSupport I α r c (e₀ + h • u) - 2 * zonotopeSupport I α r c e₀ +
        zonotopeSupport I α r c (e₀ - h • u)) / (2 * h) =
        axisYieldForce I α r c u := by
  classical
  -- Reuse `exists_hyperplane_avoiding_point` with `r = 0, τ = 0`!
  obtain ⟨e₀, he₀_orth, havoid⟩ :=
    exists_hyperplane_avoiding_point I (fun _ => (0 : ℝ)) c hu 0
  have havoid0 : ∀ j ∈ I, c j ≠ ⟪c j, u⟫ • u → ⟪c j, e₀⟫ ≠ 0 := by
    intro j hj hne h0
    apply havoid j hj hne
    simp [h0]
  let Δ : ι → ℝ := fun i =>
    if ⟪c i, u⟫ = 0 ∨ c i = ⟪c i, u⟫ • u then 1
    else |⟪c i, e₀⟫| / |⟪c i, u⟫|
  have hΔ_pos : ∀ i ∈ I, 0 < Δ i := by
    intro i hi
    unfold Δ
    split_ifs with h1
    · exact one_pos
    · push Not at h1
      exact div_pos (abs_pos.mpr (havoid0 i hi h1.2)) (abs_pos.mpr h1.1)
  obtain ⟨δ, hδ_pos, hδ_lt⟩ := exists_small_pos_below I Δ hΔ_pos
  refine ⟨e₀, he₀_orth, δ, hδ_pos, fun h hh hlt => ?_⟩
  unfold zonotopeSupport axisYieldForce
  rw [mul_sum, ← sum_sub_distrib, ← sum_add_distrib, sum_div]
  apply sum_congr rfl
  intro i hi
  have hhi := hlt.trans (hδ_lt i hi)
  have hadd : ⟪c i, e₀ + h • u⟫ = ⟪c i, e₀⟫ + ⟪c i, u⟫ * h := by
    rw [inner_add_right, real_inner_smul_right]; ring
  have hsub : ⟪c i, e₀ - h • u⟫ = ⟪c i, e₀⟫ - ⟪c i, u⟫ * h := by
    rw [inner_sub_right, real_inner_smul_right]; ring
  by_cases hhit : ⟪c i, u⟫ ≠ 0 ∧ c i = ⟪c i, u⟫ • u
  · rw [if_pos hhit]
    have hce0 : ⟪c i, e₀⟫ = 0 := by
      rw [hhit.2, real_inner_smul_left, he₀_orth, mul_zero]
    have hnorm : |⟪c i, u⟫| = ‖c i‖ := by
      conv_rhs => rw [hhit.2]
      rw [norm_smul, Real.norm_eq_abs, hu, mul_one]
    rw [hadd, hsub, hce0, zero_add, zero_sub, abs_zero, abs_neg, abs_mul, abs_of_pos hh, hnorm]
    field_simp [hh.ne']
    ring
  · rw [if_neg hhit]
    by_cases h0 : ⟪c i, u⟫ = 0
    · rw [hadd, hsub, h0]
      simp [hh.ne']
      ring
    · have hne : c i ≠ ⟪c i, u⟫ • u := fun hal => hhit ⟨h0, hal⟩
      have hsmall : h * |⟪c i, u⟫| < |⟪c i, e₀⟫| := by
        unfold Δ at hhi
        rw [if_neg (not_or.mpr ⟨h0, hne⟩)] at hhi
        exact (lt_div_iff₀ (abs_pos.mpr h0)).mp hhi
      have hzero := abs_affine_second_diff hh (havoid0 i hi hne) hsmall
      rw [hadd, hsub]
      calc (α i * r i * |⟪c i, e₀⟫ + ⟪c i, u⟫ * h| - 2 * (α i * r i * |⟪c i, e₀⟫|) +
            α i * r i * |⟪c i, e₀⟫ - ⟪c i, u⟫ * h|) / (2 * h)
          = α i * r i *
            (|⟪c i, e₀⟫ + ⟪c i, u⟫ * h| - 2 * |⟪c i, e₀⟫| + |⟪c i, e₀⟫ - ⟪c i, u⟫ * h|) /
            (2 * h) := by ring
        _ = 0 := by rw [hzero]; simp

private theorem zero_zonotope {ι H : Type*} [NormedAddCommGroup H] [InnerProductSpace ℝ H]
    (I : Finset ι) (α r : ι → ℝ) (c : ι → H) (hc : ∀ i ∈ I, c i ≠ 0)
    (hw : ∀ u : H, ‖u‖ = 1 → axisYieldForce I α r c u = 0)
    (v : H) : zonotopeSupport I α r c v = 0 := by
  classical
  let key := fun i => axis (c i)
  have hmap : ∀ i ∈ I, key i ∈ I.image key := fun i hi => mem_image_of_mem key hi
  unfold zonotopeSupport
  rw [← sum_fiberwise_of_maps_to hmap]
  apply sum_eq_zero
  intro k hk
  obtain ⟨j, hj, rfl⟩ := mem_image.mp hk
  obtain ⟨u, hu, hju⟩ := axis_unit (hc j hj)
  rw [sum_filter]
  calc
    _ = axisYieldForce I α r c u * |⟪u, v⟫| := by
      unfold axisYieldForce
      rw [sum_mul]
      apply sum_congr rfl
      intro i hi
      unfold key
      rw [hju, if_congr (aligned_iff (hc i hi) hu) rfl rfl]
      split_ifs with h
      · have hin : ⟪c i, v⟫ = ⟪c i, u⟫ * ⟪u, v⟫ := by
          conv_lhs => rw [h.2]
          rw [real_inner_smul_left]
        rw [hin, abs_mul, aligned_norm hu h.2, ← mul_assoc]
      · rw [zero_mul]
    _ = 0 := by rw [hw u hu, zero_mul]

/-- Bolker's uniqueness theorem for finite zonotopes in ANY real Hilbert space `H` (`M4-T5`):
two static stiction zonotopes have identical support functions **if and only if** their summed
axis yield forces `axisYieldForce` agree on every unit axis `u`. -/
theorem bolker_zonotope_uniqueness_iff {ι₁ ι₂ H : Type*} [NormedAddCommGroup H]
    [InnerProductSpace ℝ H] (I₁ : Finset ι₁) (α₁ r₁ : ι₁ → ℝ) (c₁ : ι₁ → H)
    (I₂ : Finset ι₂) (α₂ r₂ : ι₂ → ℝ) (c₂ : ι₂ → H)
    (hc₁ : ∀ i ∈ I₁, c₁ i ≠ 0) (hc₂ : ∀ i ∈ I₂, c₂ i ≠ 0) :
    (∀ e : H, zonotopeSupport I₁ α₁ r₁ c₁ e = zonotopeSupport I₂ α₂ r₂ c₂ e) ↔
      (∀ u : H, ‖u‖ = 1 → axisYieldForce I₁ α₁ r₁ c₁ u = axisYieldForce I₂ α₂ r₂ c₂ u) := by
  classical
  let I := I₁.disjSum I₂
  let a := Sum.elim α₁ (fun j => -α₂ j)
  let r := Sum.elim r₁ r₂
  let c := Sum.elim c₁ c₂
  have hc : ∀ i ∈ I, c i ≠ 0 := by
    rintro (i | i) hi
    · exact hc₁ i (by simpa [I] using hi)
    · exact hc₂ i (by simpa [I] using hi)
  have hL (v : H) : zonotopeSupport I a r c v =
      zonotopeSupport I₁ α₁ r₁ c₁ v - zonotopeSupport I₂ α₂ r₂ c₂ v := by
    simp [zonotopeSupport, I, a, r, c, sum_disjSum, sub_eq_add_neg]
  have hW (u : H) : axisYieldForce I a r c u =
      axisYieldForce I₁ α₁ r₁ c₁ u - axisYieldForce I₂ α₂ r₂ c₂ u := by
    simp only [axisYieldForce, I, a, r, c, sum_disjSum, Sum.elim_inl, Sum.elim_inr,
      sub_eq_add_neg, ← sum_neg_distrib]
    congr 1
    apply sum_congr rfl
    intro i _
    split_ifs <;> simp
  constructor
  · intro heq u hu
    obtain ⟨e, _, δ, hδ, hf⟩ := zonotope_support_second_difference_recovers_axisYieldForce
      I a r c hu
    have h := hf (δ / 2) (by linarith) (by linarith)
    have hz (v : H) : zonotopeSupport I a r c v = 0 := (hL v).trans (sub_eq_zero.mpr (heq v))
    simpa [hz, hW, sub_eq_zero] using h.symm
  · intro heq v
    apply sub_eq_zero.mp
    rw [← hL]
    exact zero_zonotope I a r c hc (fun u hu =>
      (hW u).trans (sub_eq_zero.mpr (heq u hu))) v

/-- Refutation witness (`CE-M4-4`): two distinct stop banks along axis `e₁` —
`B₁ = [(α=1, r=1), (α=1, r=2)]` vs `B₂ = [(α=2, r=3/2)]` — have IDENTICAL Gram operator
AND IDENTICAL static zonotope support function, yet strictly DIFFERENT zero-memory loading
at `v = (3/2, 0)` (separation `= 1/2`)! -/
theorem ce_m4_4_same_gram_and_zonotope_different_bank :
    let e₁ : Plane := pair 1 0
    let I₁ : Finset (Fin 2) := univ
    let α₁ : Fin 2 → ℝ := fun _ => 1
    let r₁ : Fin 2 → ℝ := ![1, 2]
    let c₁ : Fin 2 → Plane := fun _ => e₁
    let I₂ : Finset Unit := {()}
    let α₂ : Unit → ℝ := fun _ => 2
    let r₂ : Unit → ℝ := fun _ => 3 / 2
    let c₂ : Unit → Plane := fun _ => e₁
    (∀ u : Plane, gram I₁ α₁ c₁ u = gram I₂ α₂ c₂ u) ∧
    (∀ e : Plane, zonotopeSupport I₁ α₁ r₁ c₁ e = zonotopeSupport I₂ α₂ r₂ c₂ e) ∧
    zeroMemoryLoading I₁ α₁ r₁ c₁ (pair (3 / 2) 0) ≠
      zeroMemoryLoading I₂ α₂ r₂ c₂ (pair (3 / 2) 0) := by
  intro e₁ I₁ α₁ r₁ c₁ I₂ α₂ r₂ c₂
  refine ⟨fun u => ?_, fun e => ?_, ?_⟩
  · unfold gram coupledBankPort
    simp only [I₁, I₂, Fin.sum_univ_two, sum_singleton, α₁, α₂, c₁, c₂, one_mul]
    rw [← add_smul]
    congr 1
    ring
  · unfold zonotopeSupport
    simp only [I₁, I₂, Fin.sum_univ_two, sum_singleton, α₁, α₂, r₁, r₂, c₁, c₂,
      Matrix.cons_val_zero, Matrix.cons_val_one]
    ring
  · intro heq
    have h0 := congrArg (fun z : Plane => z 0) heq
    norm_num [zeroMemoryLoading, coupledBankPort, I₁, I₂, Fin.sum_univ_two, sum_singleton,
      α₁, α₂, r₁, r₂, c₁, c₂, e₁, pair, clamp, PiLp.inner_apply, min_def, max_def] at h0

/-- Invasiveness–identifiability duality witness (`M4-T6` / `CE-M4-6`):
a non-invasive probe (`|x(t)| ≤ 1`) leaves a deep stop `r = 2` completely indistinguishable from
a deeper stop `r = 4` (both remain purely elastic) while preserving the full memory gap `2`,
whereas an invasive probe (`x(1) = 3`) separates them (`2 ≠ 3`) while erasing initial memory! -/
theorem ce_m4_6_invasiveness_identifiability_duality_witness :
    let m₁ := fun m₀ : ℝ => stopStep 2 m₀ 1
    let m₂ := fun m₀ : ℝ => stopStep 4 m₀ 1
    let n₁ := fun m₀ : ℝ => stopStep 2 m₀ 4
    let n₂ := fun m₀ : ℝ => stopStep 4 m₀ 4
    (∀ m₀ : ℝ, |m₀| ≤ 1 → m₁ m₀ = m₂ m₀) ∧
    (m₁ 1 - m₁ (-1) = 2) ∧
    (n₁ 0 ≠ n₂ 0) ∧
    (∀ m₀ : ℝ, |m₀| ≤ 2 → n₁ m₀ = 2) := by
  intro m₁ m₂ n₁ n₂
  refine ⟨fun m₀ hm₀ => ?_, ?_, ?_, fun m₀ hm₀ => ?_⟩
  · have h := abs_le.mp hm₀
    simp only [m₁, m₂, stopStep, clamp]
    rw [max_eq_right (by linarith), min_eq_right (by linarith),
      max_eq_right (by linarith), min_eq_right (by linarith)]
  · norm_num [m₁, stopStep, clamp, min_def, max_def]
  · norm_num [n₁, n₂, stopStep, clamp, min_def, max_def]
  · have h := abs_le.mp hm₀
    simp only [n₁, stopStep, clamp]
    rw [max_eq_right (by linarith), min_eq_left (by linarith)]

end BolkerZonotopes

end
end QICNLeanV2.GlobalIdentifiabilityAndZonotopes
