import QICNLean.QICNProjectiveTransport
import QICNLean.QICNJointEnergyPhaseBridge
import Mathlib.Topology.MetricSpace.Contracting
import Mathlib.MeasureTheory.Integral.IntervalIntegral.Basic
import Mathlib.MeasureTheory.Integral.IntervalIntegral.FundThmCalculus
import Mathlib.Analysis.SpecialFunctions.Integrals.Basic
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.NormNum
import Mathlib.Tactic.Ring
import Mathlib.Tactic.Positivity
import Mathlib.Tactic.FieldSimp

-- Mathlib requires its own license text. The QICN framework uses the MIT license.
set_option linter.style.header false in
/-!
Copyright (c) 2026 QICN-FRAMEWORK. All rights reserved.

# P0-A 1: Discrete Bridge, Realized Nonconstant Equilibria & Coupled Sector

Covers 7 P0-A targets (0 new Mathlib imports, 100% within the 94 cached project imports):
1. `basecore:lem-two-factor-label-obstruction`
2. `basecore:lem-directed-resonance-bound`
3. `basecore:thm-discrete-contraction`
4. `basecore:thm-bridge`
5. `basecore:cor-bridge-fixed-points`
6. `basecore:thm-realized-nonconstant-bridge` (with 1D midpoint `lem-cell-average-error`)
7. `basecore:prop-coupled-energy-phase-bridge` (rational sector `γ = 90097 / 1572608`)

external_support_certified=false, external_holdout_used=false, human_review_signed=false
-/

namespace QICNLean.P0A.DiscreteBridge

open MeasureTheory Set Filter Finset
open scoped Topology ENNReal BigOperators RealInnerProductSpace
open QICNLean.JointEnergyPhaseBridge hiding μ
open QICNLean.L2PositiveWitness

noncomputable section

/-! ## Section 1: Target P0-A #1 (`lem:two-factor-label-obstruction`) -/

theorem lem_two_factor_label_obstruction {A A₁ A₂ L : Type*}
    (χ : A → A₁ × A₂) (hχ : Function.Surjective χ) (g : A → L)
    (h1 : ∀ x y : A, (χ x).1 = (χ y).1 → g x = g y)
    (h2 : ∀ x y : A, (χ x).2 = (χ y).2 → g x = g y) :
    ∀ x y : A, g x = g y := by
  intro x y
  obtain ⟨z, hz⟩ := hχ ((χ x).1, (χ y).2)
  exact (h1 x z (by rw [hz])).trans (h2 z y (by rw [hz]))

/-! ## Section 2: Target P0-A #2 (`lem:directed-resonance-bound`) -/

/-- Matrix Schur test in normalized Euclidean norm `discNorm`. -/
theorem schur_test_discNorm {N : ℕ} (hN : 0 < N) (W : Fin N → Fin N → ℝ)
    (hW : ∀ i j, 0 ≤ W i j) {R_row R_col : ℝ} (hRr : 0 ≤ R_row) (hRc : 0 ≤ R_col)
    (hrow : ∀ i, ∑ j : Fin N, W i j ≤ R_row)
    (hcol : ∀ j, ∑ i : Fin N, W i j ≤ R_col)
    (v : Fin N → ℝ) :
    discNorm (fun i => ∑ j : Fin N, W i j * v j) ≤ Real.sqrt (R_row * R_col) * discNorm v := by
  have hNpos : (0 : ℝ) < N := Nat.cast_pos.mpr hN
  suffices hsq :
      (discNorm (fun i => ∑ j : Fin N, W i j * v j)) ^ 2 ≤
        (Real.sqrt (R_row * R_col) * discNorm v) ^ 2 by
    nlinarith [discNorm_nonneg (fun i => ∑ j : Fin N, W i j * v j),
      mul_nonneg (Real.sqrt_nonneg (R_row * R_col)) (discNorm_nonneg v)]
  rw [discNorm_sq, mul_pow, Real.sq_sqrt (mul_nonneg hRr hRc), discNorm_sq]
  have hrow_sq : ∀ i : Fin N,
      (∑ j : Fin N, W i j * v j) ^ 2 ≤ R_row * ∑ j : Fin N, W i j * (v j) ^ 2 := by
    intro i
    have habs : |∑ j : Fin N, W i j * v j| ≤ ∑ j : Fin N, W i j * |v j| := by
      calc |∑ j : Fin N, W i j * v j|
          ≤ ∑ j : Fin N, |W i j * v j| := Finset.abs_sum_le_sum_abs _ _
        _ = ∑ j : Fin N, W i j * |v j| := Finset.sum_congr rfl fun j _ => by
            rw [abs_mul, abs_of_nonneg (hW i j)]
    have hcs := Finset.sum_mul_sq_le_sq_mul_sq Finset.univ
      (fun j : Fin N => Real.sqrt (W i j))
      (fun j : Fin N => Real.sqrt (W i j) * |v j|)
    have hprod : ∀ j : Fin N,
        Real.sqrt (W i j) * (Real.sqrt (W i j) * |v j|) = W i j * |v j| := fun j => by
      rw [← mul_assoc, Real.mul_self_sqrt (hW i j)]
    have hsq1 : ∀ j : Fin N, (Real.sqrt (W i j)) ^ 2 = W i j := fun j => Real.sq_sqrt (hW i j)
    have hsq2 : ∀ j : Fin N, (Real.sqrt (W i j) * |v j|) ^ 2 = W i j * (v j) ^ 2 := fun j => by
      rw [mul_pow, Real.sq_sqrt (hW i j), sq_abs]
    simp_rw [hprod, hsq1, hsq2] at hcs
    have h1 : (∑ j : Fin N, W i j * v j) ^ 2 ≤ (∑ j : Fin N, W i j * |v j|) ^ 2 := by
      rw [← sq_abs (∑ j : Fin N, W i j * v j)]
      exact pow_le_pow_left₀ (abs_nonneg _) habs 2
    have hsum_nn : 0 ≤ ∑ j : Fin N, W i j * (v j) ^ 2 :=
      Finset.sum_nonneg fun j _ => mul_nonneg (hW i j) (sq_nonneg _)
    exact h1.trans (hcs.trans (mul_le_mul_of_nonneg_right (hrow i) hsum_nn))
  have hsum_i :
      ∑ i : Fin N, (∑ j : Fin N, W i j * v j) ^ 2 ≤
        (R_row * R_col) * ∑ j : Fin N, (v j) ^ 2 := by
    calc ∑ i : Fin N, (∑ j : Fin N, W i j * v j) ^ 2
        ≤ ∑ i : Fin N, R_row * ∑ j : Fin N, W i j * (v j) ^ 2 :=
          Finset.sum_le_sum fun i _ => hrow_sq i
      _ = R_row * ∑ i : Fin N, ∑ j : Fin N, W i j * (v j) ^ 2 := by rw [← Finset.mul_sum]
      _ = R_row * ∑ j : Fin N, (∑ i : Fin N, W i j) * (v j) ^ 2 := by
          rw [Finset.sum_comm]
          congr 1
          exact Finset.sum_congr rfl fun j _ => (Finset.sum_mul _ _ _).symm
      _ ≤ R_row * ∑ j : Fin N, R_col * (v j) ^ 2 := by
          refine mul_le_mul_of_nonneg_left (Finset.sum_le_sum fun j _ => ?_) hRr
          exact mul_le_mul_of_nonneg_right (hcol j) (sq_nonneg _)
      _ = (R_row * R_col) * ∑ j : Fin N, (v j) ^ 2 := by rw [← Finset.mul_sum]; ring
  have hmul := mul_le_mul_of_nonneg_left hsum_i (inv_nonneg.mpr hNpos.le)
  linarith [show (N : ℝ)⁻¹ * ((R_row * R_col) * ∑ j : Fin N, (v j) ^ 2) =
    (R_row * R_col) * ((N : ℝ)⁻¹ * ∑ j : Fin N, (v j) ^ 2) by ring]

/-- Directed resonance operator `R_i(x; e, φ)`. -/
def resonanceOp {N : ℕ} (conn : Fin N → Finset (Fin N))
    (I_fn : Fin N → ℝ → ℝ) (e φ : Fin N → ℝ) (ν θ : ℝ) (x : Fin N → ℝ) (i : Fin N) : ℝ :=
  ∑ j ∈ conn i, I_fn j (x j) * (Real.exp (-|e i - e j| / ν) / (θ * Real.cos (φ i - φ j)))

theorem lem_directed_resonance_bound {N : ℕ} (hN : 0 < N)
    (conn : Fin N → Finset (Fin N)) (I_fn : Fin N → ℝ → ℝ)
    (e φ : Fin N → ℝ) {ν θ L_I c_φ : ℝ}
    (hν : 0 < ν) (hθ : 0 < θ) (hLI : 0 ≤ L_I) (hcφ : 0 < c_φ)
    (hLip : ∀ j, ∀ a ∈ Icc (0 : ℝ) 1, ∀ b ∈ Icc (0 : ℝ) 1, |I_fn j a - I_fn j b| ≤ L_I * |a - b|)
    (hcos : ∀ i, ∀ j ∈ conn i, c_φ ≤ |Real.cos (φ i - φ j)|)
    (d_in d_out : ℕ)
    (hdin : ∀ i, (conn i).card ≤ d_in)
    (hdout : ∀ j, (Finset.univ.filter (fun i => j ∈ conn i)).card ≤ d_out)
    (x y : Fin N → ℝ) (hx : ∀ i, x i ∈ Icc (0 : ℝ) 1) (hy : ∀ i, y i ∈ Icc (0 : ℝ) 1) :
    discNorm (fun i => resonanceOp conn I_fn e φ ν θ x i - resonanceOp conn I_fn e φ ν θ y i) ≤
      (L_I * Real.sqrt ((d_in : ℝ) * (d_out : ℝ)) / (θ * c_φ)) *
        discNorm (fun i => x i - y i) := by
  let W : Fin N → Fin N → ℝ := fun i j =>
    if j ∈ conn i then |Real.exp (-|e i - e j| / ν) / (θ * Real.cos (φ i - φ j))| else 0
  have hW_nn : ∀ i j, 0 ≤ W i j := fun i j => by
    dsimp only [W]; split_ifs <;> positivity
  have hW_entry : ∀ i, ∀ j ∈ conn i, W i j ≤ 1 / (θ * c_φ) := by
    intro i j hj
    dsimp only [W]
    rw [if_pos hj, abs_div, abs_of_pos (Real.exp_pos _), abs_mul, abs_of_pos hθ]
    have hexp : Real.exp (-|e i - e j| / ν) ≤ 1 :=
      Real.exp_le_one_iff.mpr (div_nonpos_of_nonpos_of_nonneg (neg_nonpos.mpr (abs_nonneg _)) hν.le)
    have hden_pos : 0 < θ * c_φ := mul_pos hθ hcφ
    have hden_le : θ * c_φ ≤ θ * |Real.cos (φ i - φ j)| :=
      mul_le_mul_of_nonneg_left (hcos i j hj) hθ.le
    calc Real.exp (-|e i - e j| / ν) / (θ * |Real.cos (φ i - φ j)|)
        ≤ 1 / (θ * |Real.cos (φ i - φ j)|) :=
          div_le_div_of_nonneg_right hexp (le_trans hden_pos.le hden_le)
      _ ≤ 1 / (θ * c_φ) := one_div_le_one_div_of_le hden_pos hden_le
  have hrow : ∀ i, ∑ j : Fin N, W i j ≤ (d_in : ℝ) / (θ * c_φ) := by
    intro i
    calc ∑ j : Fin N, W i j
        = ∑ j ∈ conn i, W i j := by
          rw [← Finset.sum_subset (Finset.subset_univ (conn i))]
          intro j _ hj; dsimp only [W]; rw [if_neg hj]
      _ ≤ ∑ _j ∈ conn i, (1 / (θ * c_φ)) := Finset.sum_le_sum fun j hj => hW_entry i j hj
      _ = ((conn i).card : ℝ) / (θ * c_φ) := by
          rw [Finset.sum_const, nsmul_eq_mul, mul_one_div]
      _ ≤ (d_in : ℝ) / (θ * c_φ) :=
          div_le_div_of_nonneg_right (by exact_mod_cast hdin i) (mul_pos hθ hcφ).le
  have hcol : ∀ j, ∑ i : Fin N, W i j ≤ (d_out : ℝ) / (θ * c_φ) := by
    intro j
    let S := Finset.univ.filter (fun i : Fin N => j ∈ conn i)
    calc ∑ i : Fin N, W i j
        = ∑ i ∈ S, W i j := by
          rw [← Finset.sum_subset (Finset.subset_univ S)]
          intro i _ hi
          have hni : j ∉ conn i := by simpa [S] using hi
          dsimp only [W]; rw [if_neg hni]
      _ ≤ ∑ _i ∈ S, (1 / (θ * c_φ)) := Finset.sum_le_sum fun i hi =>
          hW_entry i j (Finset.mem_filter.mp hi).2
      _ = (S.card : ℝ) / (θ * c_φ) := by
          rw [Finset.sum_const, nsmul_eq_mul, mul_one_div]
      _ ≤ (d_out : ℝ) / (θ * c_φ) :=
          div_le_div_of_nonneg_right (by exact_mod_cast hdout j) (mul_pos hθ hcφ).le
  have hpt : ∀ i : Fin N,
      |resonanceOp conn I_fn e φ ν θ x i - resonanceOp conn I_fn e φ ν θ y i| ≤
        L_I * |(∑ j : Fin N, W i j * |x j - y j|)| := by
    intro i
    have hsum_nn : 0 ≤ ∑ j : Fin N, W i j * |x j - y j| :=
      Finset.sum_nonneg fun j _ => mul_nonneg (hW_nn i j) (abs_nonneg _)
    rw [abs_of_nonneg hsum_nn, resonanceOp, resonanceOp, ← Finset.sum_sub_distrib]
    calc |∑ j ∈ conn i, (I_fn j (x j) * (Real.exp (-|e i - e j| / ν) / (θ * Real.cos (φ i - φ j))) -
            I_fn j (y j) * (Real.exp (-|e i - e j| / ν) / (θ * Real.cos (φ i - φ j))))|
        ≤ ∑ j ∈ conn i, |(I_fn j (x j) - I_fn j (y j)) *
            (Real.exp (-|e i - e j| / ν) / (θ * Real.cos (φ i - φ j)))| := by
          refine (Finset.abs_sum_le_sum_abs _ _).trans_eq (Finset.sum_congr rfl fun j _ => ?_)
          rw [sub_mul]
      _ ≤ ∑ j ∈ conn i, (L_I * |x j - y j|) * W i j := by
          refine Finset.sum_le_sum fun j hj => ?_
          rw [abs_mul]
          have hWj : W i j = |Real.exp (-|e i - e j| / ν) / (θ * Real.cos (φ i - φ j))| := by
            dsimp only [W]; rw [if_pos hj]
          rw [← hWj]
          exact mul_le_mul_of_nonneg_right (hLip j (x j) (hx j) (y j) (hy j)) (hW_nn i j)
      _ = L_I * ∑ j ∈ conn i, W i j * |x j - y j| := by
          rw [Finset.mul_sum]
          exact Finset.sum_congr rfl fun j _ => by ring
      _ = L_I * ∑ j : Fin N, W i j * |x j - y j| := by
          congr 1
          rw [← Finset.sum_subset (Finset.subset_univ (conn i))]
          intro j _ hj; dsimp only [W]; rw [if_neg hj, zero_mul]
  have h1 : discNorm (fun i => resonanceOp conn I_fn e φ ν θ x i -
      resonanceOp conn I_fn e φ ν θ y i) ≤
      L_I * discNorm (fun i => ∑ j : Fin N, W i j * |x j - y j|) := by
    calc discNorm (fun i => resonanceOp conn I_fn e φ ν θ x i - resonanceOp conn I_fn e φ ν θ y i)
        ≤ discNorm (fun i => L_I * |(∑ j : Fin N, W i j * |x j - y j|)|) :=
          discNorm_mono_abs hpt
      _ = L_I * discNorm (fun i => ∑ j : Fin N, W i j * |x j - y j|) := discNorm_scale_abs hLI _
  have hsch := schur_test_discNorm hN W hW_nn
    (div_nonneg (Nat.cast_nonneg _) (mul_pos hθ hcφ).le)
    (div_nonneg (Nat.cast_nonneg _) (mul_pos hθ hcφ).le) hrow hcol (fun j => |x j - y j|)
  have hnorm_abs : discNorm (fun j => |x j - y j|) = discNorm (fun j => x j - y j) := by
    unfold discNorm; simp_rw [sq_abs]
  rw [hnorm_abs] at hsch
  have hsqrt_eq :
      Real.sqrt (((d_in : ℝ) / (θ * c_φ)) * ((d_out : ℝ) / (θ * c_φ))) =
        Real.sqrt ((d_in : ℝ) * (d_out : ℝ)) / (θ * c_φ) := by
    have hden_pos : 0 < θ * c_φ := mul_pos hθ hcφ
    rw [div_mul_div_comm, ← sq, Real.sqrt_div (by positivity), Real.sqrt_sq hden_pos.le]
  rw [hsqrt_eq] at hsch
  calc discNorm (fun i => resonanceOp conn I_fn e φ ν θ x i - resonanceOp conn I_fn e φ ν θ y i)
      ≤ L_I * (Real.sqrt ((d_in : ℝ) * (d_out : ℝ)) / (θ * c_φ) *
          discNorm (fun j => x j - y j)) :=
        h1.trans (mul_le_mul_of_nonneg_left hsch hLI)
    _ = (L_I * Real.sqrt ((d_in : ℝ) * (d_out : ℝ)) / (θ * c_φ)) *
          discNorm (fun j => x j - y j) := by ring

/-! ## Section 3: Target P0-A #3 (`thm:discrete-contraction`) -/

/-- Complete normalized cube `C_N = [0, 1]^N` with normalized Euclidean metric `discNorm`. -/
@[ext]
structure DiscCube (N : ℕ) where
  val : Fin N → ℝ
  mem : ∀ i, val i ∈ Icc (0 : ℝ) 1

theorem discNorm_eq_zero_iff {N : ℕ} (hN : 0 < N) (v : Fin N → ℝ) :
    discNorm v = 0 ↔ v = 0 := by
  have hNpos : (0 : ℝ) < N := Nat.cast_pos.mpr hN
  constructor
  · intro hv
    have hsq : (N : ℝ)⁻¹ * ∑ i : Fin N, (v i) ^ 2 = 0 := by
      rw [← discNorm_sq, hv, zero_pow (by norm_num)]
    have hsum : ∑ i : Fin N, (v i) ^ 2 = 0 := by
      rcases mul_eq_zero.mp hsq with hinv | hs
      · exact absurd hinv (inv_ne_zero hNpos.ne')
      · exact hs
    funext i
    have hi : (v i) ^ 2 = 0 :=
      (Finset.sum_eq_zero_iff_of_nonneg fun j _ => sq_nonneg (v j)).mp hsum i (Finset.mem_univ i)
    exact sq_eq_zero_iff.mp hi
  · rintro rfl
    unfold discNorm
    simp

theorem abs_coord_le_sqrt_mul_discNorm {N : ℕ} (hN : 0 < N) (v : Fin N → ℝ) (i : Fin N) :
    |v i| ≤ Real.sqrt (N : ℝ) * discNorm v := by
  have hNpos : (0 : ℝ) < N := Nat.cast_pos.mpr hN
  suffices hsq : |v i| ^ 2 ≤ (Real.sqrt (N : ℝ) * discNorm v) ^ 2 by
    nlinarith [abs_nonneg (v i), mul_nonneg (Real.sqrt_nonneg (N : ℝ)) (discNorm_nonneg v)]
  rw [sq_abs, mul_pow, Real.sq_sqrt hNpos.le, discNorm_sq, ← mul_assoc,
    mul_inv_cancel₀ hNpos.ne', one_mul]
  exact Finset.single_le_sum (fun j _ => sq_nonneg (v j)) (Finset.mem_univ i)

instance discCubeMetricSpace {N : ℕ} [NeZero N] : MetricSpace (DiscCube N) where
  dist x y := discNorm (fun i => x.val i - y.val i)
  dist_self x := by
    have hN : 0 < N := Nat.pos_of_ne_zero (NeZero.ne N)
    exact (discNorm_eq_zero_iff hN _).mpr (funext fun i => sub_self (x.val i))
  dist_comm x y := by
    unfold discNorm
    congr 2
    exact Finset.sum_congr rfl fun i _ => by ring
  dist_triangle x y z := by
    have hN : 0 < N := Nat.pos_of_ne_zero (NeZero.ne N)
    have hfun : (fun i => x.val i - z.val i) =
        fun i => (x.val i - y.val i) + (y.val i - z.val i) := funext fun i => by ring
    rw [hfun]
    exact discNorm_add_le hN _ _
  eq_of_dist_eq_zero {x y} h := by
    have hN : 0 < N := Nat.pos_of_ne_zero (NeZero.ne N)
    have h0 := (discNorm_eq_zero_iff hN _).mp h
    ext i
    exact sub_eq_zero.mp (congrFun h0 i)

theorem discCube_dist_eq {N : ℕ} [NeZero N] (x y : DiscCube N) :
    dist x y = discNorm (fun i => x.val i - y.val i) := rfl

instance discCubeCompleteSpace {N : ℕ} [NeZero N] : CompleteSpace (DiscCube N) := by
  have hN : 0 < N := Nat.pos_of_ne_zero (NeZero.ne N)
  have hsqN_pos : 0 < Real.sqrt (N : ℝ) := Real.sqrt_pos.mpr (Nat.cast_pos.mpr hN)
  refine Metric.complete_of_cauchySeq_tendsto fun f hf => ?_
  have hcoord : ∀ i : Fin N, CauchySeq (fun k => (f k).val i) := by
    intro i
    rw [Metric.cauchySeq_iff] at hf ⊢
    intro ε hε
    obtain ⟨M, hM⟩ := hf (ε / Real.sqrt (N : ℝ)) (div_pos hε hsqN_pos)
    refine ⟨M, fun m hm n hn => ?_⟩
    rw [Real.dist_eq]
    have h1 := abs_coord_le_sqrt_mul_discNorm hN (fun j => (f m).val j - (f n).val j) i
    have h2 : discNorm (fun j => (f m).val j - (f n).val j) < ε / Real.sqrt (N : ℝ) := hM m hm n hn
    have h3 : Real.sqrt (N : ℝ) * discNorm (fun j => (f m).val j - (f n).val j) < ε := by
      calc Real.sqrt (N : ℝ) * discNorm (fun j => (f m).val j - (f n).val j)
          < Real.sqrt (N : ℝ) * (ε / Real.sqrt (N : ℝ)) := mul_lt_mul_of_pos_left h2 hsqN_pos
        _ = ε := mul_div_cancel₀ ε hsqN_pos.ne'
    exact h1.trans_lt h3
  have hex : ∀ i : Fin N, ∃ a : ℝ,
      a ∈ Icc (0 : ℝ) 1 ∧ Tendsto (fun k => (f k).val i) atTop (𝓝 a) := by
    intro i
    obtain ⟨a, ha⟩ := cauchySeq_tendsto_of_complete (hcoord i)
    have hmem : a ∈ Icc (0 : ℝ) 1 :=
      isClosed_Icc.mem_of_tendsto ha (Eventually.of_forall fun k => (f k).mem i)
    exact ⟨a, hmem, ha⟩
  choose a ha_mem ha_lim using hex
  refine ⟨⟨a, ha_mem⟩, Metric.tendsto_atTop.mpr fun ε hε => ?_⟩
  have hcoord_ev : ∀ i : Fin N, ∀ᶠ k in atTop, |(f k).val i - a i| < ε := fun i => by
    have h := Metric.tendsto_atTop.mp (ha_lim i) ε hε
    exact Filter.eventually_atTop.mpr h
  have hall : ∀ᶠ k in atTop, ∀ i : Fin N, |(f k).val i - a i| < ε :=
    Filter.eventually_all.mpr hcoord_ev
  obtain ⟨M, hM⟩ := Filter.eventually_atTop.mp hall
  refine ⟨M, fun k hk => ?_⟩
  rw [discCube_dist_eq]
  have hmax_lt : ∀ i : Fin N, |(f k).val i - a i| < ε := hM k hk
  have hsq_lt : (discNorm (fun i => (f k).val i - a i)) ^ 2 < ε ^ 2 := by
    rw [discNorm_sq]
    have hNpos : (0 : ℝ) < N := Nat.cast_pos.mpr hN
    have hsum_lt : ∑ i : Fin N, ((f k).val i - a i) ^ 2 < ∑ _i : Fin N, ε ^ 2 := by
      refine Finset.sum_lt_sum_of_nonempty Finset.univ_nonempty fun i _ => ?_
      rw [← sq_abs]
      exact pow_lt_pow_left₀ (hmax_lt i) (abs_nonneg _) (by norm_num)
    have hconst : ∑ _i : Fin N, ε ^ 2 = (N : ℝ) * ε ^ 2 := by simp
    rw [hconst] at hsum_lt
    calc (N : ℝ)⁻¹ * ∑ i : Fin N, ((f k).val i - a i) ^ 2
        < (N : ℝ)⁻¹ * ((N : ℝ) * ε ^ 2) := mul_lt_mul_of_pos_left hsum_lt (inv_pos.mpr hNpos)
      _ = ε ^ 2 := by field_simp [hNpos.ne']
  nlinarith [discNorm_nonneg (fun i => (f k).val i - a i)]

/-- Dissipation-drift map `B(x) = -β x + D(x)` on `Fin N → ℝ`. -/
def discreteB {N : ℕ} (β : ℝ) (D : (Fin N → ℝ) → (Fin N → ℝ))
    (x : Fin N → ℝ) (i : Fin N) : ℝ :=
  -β * x i + D x i

/-- Discrete transition operator `T̂_{N,u}^{e,φ}` on `DiscCube N` using `B(x) = -β x + D(x)`. -/
def discreteTransition {N : ℕ} (conn : Fin N → Finset (Fin N))
    (I_fn : Fin N → ℝ → ℝ) (e φ : Fin N → ℝ) (ν θ η α β : ℝ)
    (D : (Fin N → ℝ) → (Fin N → ℝ)) (Γ : Fin N → ℝ) (x : DiscCube N) : DiscCube N where
  val i := clamp 0 1 (x.val i + η * resonanceOp conn I_fn e φ ν θ x.val i +
    α * discreteB β D x.val i + Γ i)
  mem _ := clamp_mem_Icc zero_le_one _

theorem thm_discrete_contraction {N : ℕ} (hN : 0 < N)
    (conn : Fin N → Finset (Fin N)) (I_fn : Fin N → ℝ → ℝ)
    (e φ : Fin N → ℝ) {ν θ η α β L_I c_φ L_D : ℝ}
    (D : (Fin N → ℝ) → (Fin N → ℝ)) (Γ : Fin N → ℝ)
    (hν : 0 < ν) (hθ : 0 < θ) (hη : 0 ≤ η) (hα : 0 ≤ α) (hLI : 0 ≤ L_I)
    (hcφ : 0 < c_φ) (hLD : 0 ≤ L_D)
    (hLip : ∀ j, ∀ a ∈ Icc (0 : ℝ) 1, ∀ b ∈ Icc (0 : ℝ) 1, |I_fn j a - I_fn j b| ≤ L_I * |a - b|)
    (hcos : ∀ i, ∀ j ∈ conn i, c_φ ≤ |Real.cos (φ i - φ j)|)
    (d_in d_out : ℕ)
    (hdin : ∀ i, (conn i).card ≤ d_in)
    (hdout : ∀ j, (Finset.univ.filter (fun i => j ∈ conn i)).card ≤ d_out)
    (hD : ∀ x y : DiscCube N,
      discNorm (fun i => D x.val i - D y.val i) ≤ L_D * discNorm (fun i => x.val i - y.val i))
    (hρ : |1 - α * β| + η * (L_I * Real.sqrt ((d_in : ℝ) * (d_out : ℝ)) / (θ * c_φ)) +
      α * L_D < 1) :
    letI : NeZero N := ⟨Nat.ne_of_gt hN⟩
    let ρ : ℝ := |1 - α * β| + η * (L_I * Real.sqrt ((d_in : ℝ) * (d_out : ℝ)) / (θ * c_φ)) +
      α * L_D
    let T := discreteTransition conn I_fn e φ ν θ η α β D Γ
    (∀ x y : DiscCube N, dist (T x) (T y) ≤ ρ * dist x y) ∧
    (∃! xStar : DiscCube N, T xStar = xStar ∧
      ∀ x₀ : DiscCube N, Tendsto (fun n : ℕ => T^[n] x₀) atTop (𝓝 xStar)) := by
  letI : NeZero N := ⟨Nat.ne_of_gt hN⟩
  set L_R : ℝ := L_I * Real.sqrt ((d_in : ℝ) * (d_out : ℝ)) / (θ * c_φ)
  set ρ : ℝ := |1 - α * β| + η * L_R + α * L_D
  set T := discreteTransition conn I_fn e φ ν θ η α β D Γ
  have hLR0 : 0 ≤ L_R := div_nonneg (mul_nonneg hLI (Real.sqrt_nonneg _)) (mul_pos hθ hcφ).le
  have hρ0 : 0 ≤ ρ := by positivity
  have hdist : ∀ x y : DiscCube N, dist (T x) (T y) ≤ ρ * dist x y := by
    intro x y
    rw [discCube_dist_eq, discCube_dist_eq]
    have hpt : ∀ i : Fin N, |(T x).val i - (T y).val i| ≤
        |(1 - α * β) * (x.val i - y.val i) +
          η * (resonanceOp conn I_fn e φ ν θ x.val i - resonanceOp conn I_fn e φ ν θ y.val i) +
          α * (D x.val i - D y.val i)| := by
      intro i
      have h1 := clamp_lipschitz 0 1
        (x.val i + η * resonanceOp conn I_fn e φ ν θ x.val i +
          α * discreteB β D x.val i + Γ i)
        (y.val i + η * resonanceOp conn I_fn e φ ν θ y.val i +
          α * discreteB β D y.val i + Γ i)
      refine h1.trans_eq ?_
      congr 1; unfold discreteB; ring
    have hstep1 : discNorm (fun i => (T x).val i - (T y).val i) ≤
        discNorm (fun i => (1 - α * β) * (x.val i - y.val i)) +
        discNorm (fun i => η * (resonanceOp conn I_fn e φ ν θ x.val i -
          resonanceOp conn I_fn e φ ν θ y.val i)) +
        discNorm (fun i => α * (D x.val i - D y.val i)) := by
      have hm' : discNorm (fun i => (T x).val i - (T y).val i) ≤
          discNorm (fun i => (1 - α * β) * (x.val i - y.val i) +
            η * (resonanceOp conn I_fn e φ ν θ x.val i - resonanceOp conn I_fn e φ ν θ y.val i) +
            α * (D x.val i - D y.val i)) := by
        suffices hsq : (discNorm (fun i => (T x).val i - (T y).val i)) ^ 2 ≤
            (discNorm (fun i => (1 - α * β) * (x.val i - y.val i) +
              η * (resonanceOp conn I_fn e φ ν θ x.val i -
                resonanceOp conn I_fn e φ ν θ y.val i) +
              α * (D x.val i - D y.val i))) ^ 2 by
          nlinarith [discNorm_nonneg (fun i => (T x).val i - (T y).val i),
            discNorm_nonneg (fun i => (1 - α * β) * (x.val i - y.val i) +
              η * (resonanceOp conn I_fn e φ ν θ x.val i -
                resonanceOp conn I_fn e φ ν θ y.val i) +
              α * (D x.val i - D y.val i))]
        rw [discNorm_sq, discNorm_sq]
        refine mul_le_mul_of_nonneg_left (Finset.sum_le_sum fun i _ => ?_)
          (inv_nonneg.mpr (Nat.cast_nonneg N))
        rw [← sq_abs]; conv_rhs => rw [← sq_abs]
        exact pow_le_pow_left₀ (abs_nonneg _) (hpt i) 2
      have ha1 := discNorm_add_le hN
        (fun i => (1 - α * β) * (x.val i - y.val i) +
          η * (resonanceOp conn I_fn e φ ν θ x.val i - resonanceOp conn I_fn e φ ν θ y.val i))
        (fun i => α * (D x.val i - D y.val i))
      have ha2 := discNorm_add_le hN
        (fun i => (1 - α * β) * (x.val i - y.val i))
        (fun i => η * (resonanceOp conn I_fn e φ ν θ x.val i -
          resonanceOp conn I_fn e φ ν θ y.val i))
      linarith
    have hscale : ∀ (c : ℝ) (v : Fin N → ℝ), discNorm (fun i => c * v i) = |c| * discNorm v := by
      intro c v
      have h1 : discNorm (fun i => c * v i) = discNorm (fun i => |c| * |v i|) := by
        unfold discNorm; congr 2
        exact Finset.sum_congr rfl fun i _ => by rw [mul_pow, mul_pow, sq_abs, sq_abs]
      rw [h1, discNorm_scale_abs (abs_nonneg c) v]
    rw [hscale, hscale, hscale, abs_of_nonneg hη, abs_of_nonneg hα] at hstep1
    have hR := lem_directed_resonance_bound hN conn I_fn e φ hν hθ hLI hcφ hLip hcos
      d_in d_out hdin hdout x.val y.val x.mem y.mem
    have hDb := hD x y
    calc discNorm (fun i => (T x).val i - (T y).val i)
        ≤ |1 - α * β| * discNorm (fun i => x.val i - y.val i) +
          η * (L_R * discNorm (fun i => x.val i - y.val i)) +
          α * (L_D * discNorm (fun i => x.val i - y.val i)) := by
          have h1 := mul_le_mul_of_nonneg_left hR hη
          have h2 := mul_le_mul_of_nonneg_left hDb hα
          linarith
      _ = ρ * discNorm (fun i => x.val i - y.val i) := by ring
  let K : NNReal := ⟨ρ, hρ0⟩
  have hcontr : ContractingWith K T := by
    refine ⟨?_, LipschitzWith.of_dist_le_mul fun x y => hdist x y⟩
    exact_mod_cast hρ
  let x0 : DiscCube N := ⟨fun _ => 0, fun _ => ⟨le_rfl, zero_le_one⟩⟩
  haveI : Nonempty (DiscCube N) := ⟨x0⟩
  refine ⟨hdist, hcontr.fixedPoint T,
    ⟨hcontr.fixedPoint_isFixedPt, fun z => hcontr.tendsto_iterate_fixedPoint z⟩, ?_⟩
  intro y ⟨hy, _⟩
  exact hcontr.fixedPoint_unique hy

/-! ## Section 4: Targets P0-A #4 & #5 (`thm:bridge` & `cor:bridge-fixed-points`) -/

theorem projN_mem_discCube {N : ℕ} (hN : 0 < N) {f : L2} (hf : f ∈ box) (i : Fin N) :
    projN hN f i ∈ Icc (0 : ℝ) 1 := by
  have hNpos : (0 : ℝ) < N := Nat.cast_pos.mpr hN
  let a : ℝ := (i.val : ℝ) / (N : ℝ)
  let b : ℝ := ((i.val + 1 : ℕ) : ℝ) / (N : ℝ)
  have hab : a ≤ b := div_le_div_of_nonneg_right (by exact_mod_cast Nat.le_succ i.val) hNpos.le
  have hlen : b - a = (N : ℝ)⁻¹ := by dsimp [a, b]; push_cast; field_simp [hNpos.ne']; ring
  have hsub : Set.Ioc a b ⊆ Set.Icc (0 : ℝ) 1 := fun s hs => by
    have h0 : (0 : ℝ) ≤ a := by dsimp [a]; positivity
    have h1 : b ≤ 1 := by dsimp [b]; rw [div_le_one hNpos]; exact_mod_cast i.isLt
    exact ⟨h0.trans hs.1.le, hs.2.trans h1⟩
  have hf_int : IntegrableOn f (Set.Ioc a b) volume :=
    IntegrableOn.mono_set ((Lp.memLp f).integrable one_le_two) hsub
  have hf_nn : ∀ᵐ s ∂(volume.restrict (Set.Ioc a b)), (0 : ℝ) ≤ f s :=
    ae_restrict_of_ae_restrict_of_subset hsub ((Lp.coeFn_nonneg f).mpr hf.1)
  have hf_le : ∀ᵐ s ∂(volume.restrict (Set.Ioc a b)), f s ≤ 1 := by
    have h1 := ae_restrict_of_ae_restrict_of_subset hsub ((Lp.coeFn_le f one).mpr hf.2)
    have h2 := ae_restrict_of_ae_restrict_of_subset hsub (affine_ae 0 1)
    filter_upwards [h1, h2] with s hs1 hs2
    have h01 : one s = 1 := by simpa [one] using hs2
    linarith
  unfold projN
  constructor
  · exact mul_nonneg hNpos.le (integral_nonneg_of_ae hf_nn)
  · have hconst_int : IntegrableOn (fun _ : ℝ => (1 : ℝ)) (Set.Ioc a b) volume :=
      integrableOn_const (hs := by rw [Real.volume_Ioc]; exact ENNReal.ofReal_ne_top)
    have hle := integral_mono_ae hf_int hconst_int hf_le
    rw [setIntegral_const, smul_eq_mul, Real.volume_real_Ioc_of_le hab, hlen, mul_one] at hle
    have hmul := mul_le_mul_of_nonneg_left hle hNpos.le
    rwa [mul_inv_cancel₀ hNpos.ne'] at hmul

def projDisc {N : ℕ} (hN : 0 < N) (f : L2) (hf : f ∈ box) : DiscCube N :=
  ⟨projN hN f, projN_mem_discCube hN hf⟩

theorem liftN_mem_box {N : ℕ} (hN : 0 < N) (x : DiscCube N) : liftN hN x.val ∈ box := by
  constructor
  · apply (Lp.coeFn_nonneg _).mp
    filter_upwards [liftN_ae hN x.val] with s hs
    rw [hs, liftFun]
    exact (x.mem (cellIdx hN s)).1
  · apply (Lp.coeFn_le _ _).mp
    filter_upwards [liftN_ae hN x.val, affine_ae 0 1] with s hs hone
    change liftN hN x.val s ≤ one s
    have h01 : one s = 1 := by simpa [one] using hone
    rw [hs, liftFun, h01]
    exact (x.mem (cellIdx hN s)).2

theorem thm_bridge_orbit_bound {N : ℕ} (hN : 0 < N)
    (T_cont : L2 → L2) (T_disc : DiscCube N → DiscCube N)
    {κ ε_N : ℝ} (hκ0 : 0 ≤ κ) (hκ1 : κ < 1) (_hε0 : 0 ≤ ε_N)
    (hT_inv : ∀ f ∈ box, T_cont f ∈ box)
    (hT_lip : ∀ f ∈ box, ∀ g ∈ box, ‖T_cont f - T_cont g‖ ≤ κ * ‖f - g‖)
    (hcons : ∀ (f : L2) (hf : f ∈ box),
      ‖liftN hN (T_disc (projDisc hN f hf)).val - T_cont f‖ ≤ ε_N)
    (f₀ : L2) (hf₀ : f₀ ∈ box) (x₀ : DiscCube N) (n : ℕ) :
    ‖liftN hN ((T_disc^[n] x₀).val) - T_cont^[n] f₀‖ ≤
      κ ^ n * ‖liftN hN x₀.val - f₀‖ + ε_N * ((1 - κ ^ n) / (1 - κ)) := by
  have hiter_mem : ∀ m : ℕ, T_cont^[m] f₀ ∈ box := by
    intro m
    induction m with
    | zero => exact hf₀
    | succ k ih => rw [Function.iterate_succ_apply']; exact hT_inv _ ih
  induction n with
  | zero =>
    simp
  | succ m ih =>
    rw [Function.iterate_succ_apply', Function.iterate_succ_apply']
    set xm := T_disc^[m] x₀
    set fm := T_cont^[m] f₀
    have hxm_mem : liftN hN xm.val ∈ box := liftN_mem_box hN xm
    have hproj_eq : projDisc hN (liftN hN xm.val) hxm_mem = xm := by
      ext i; exact congrFun (projN_liftN hN xm.val) i
    have hc1 : ‖liftN hN (T_disc xm).val - T_cont (liftN hN xm.val)‖ ≤ ε_N := by
      simpa only [hproj_eq] using hcons (liftN hN xm.val) hxm_mem
    have hc2 : ‖T_cont (liftN hN xm.val) - T_cont fm‖ ≤ κ * ‖liftN hN xm.val - fm‖ :=
      hT_lip _ hxm_mem _ (hiter_mem m)
    have htri : ‖liftN hN (T_disc xm).val - T_cont fm‖ ≤
        ‖liftN hN (T_disc xm).val - T_cont (liftN hN xm.val)‖ +
        ‖T_cont (liftN hN xm.val) - T_cont fm‖ := by
      simpa using norm_sub_le_norm_sub_add_norm_sub
        (liftN hN (T_disc xm).val) (T_cont (liftN hN xm.val)) (T_cont fm)
    have h1mκ : 0 < 1 - κ := sub_pos.mpr hκ1
    have hmul := mul_le_mul_of_nonneg_left ih hκ0
    have halg : κ * (κ ^ m * ‖liftN hN x₀.val - f₀‖ + ε_N * ((1 - κ ^ m) / (1 - κ))) + ε_N =
        κ ^ (m + 1) * ‖liftN hN x₀.val - f₀‖ + ε_N * ((1 - κ ^ (m + 1)) / (1 - κ)) := by
      rw [pow_succ']
      field_simp [h1mκ.ne']
      ring
    linarith

theorem thm_bridge_uniform_convergence
    (T_cont : L2 → L2) (T_disc : (N : ℕ) → DiscCube (N + 1) → DiscCube (N + 1))
    (ε : ℕ → ℝ) (hε_lim : Tendsto ε atTop (𝓝 0))
    (hcons : ∀ (N : ℕ) (f : L2) (hf : f ∈ box),
      ‖liftN (Nat.succ_pos N) (T_disc N (projDisc (Nat.succ_pos N) f hf)).val - T_cont f‖ ≤ ε N) :
    ∀ δ > 0, ∃ N₀ : ℕ, ∀ N ≥ N₀, ∀ (f : L2) (hf : f ∈ box),
      ‖liftN (Nat.succ_pos N) (T_disc N (projDisc (Nat.succ_pos N) f hf)).val - T_cont f‖ < δ := by
  intro δ hδ
  have hev := (Metric.tendsto_atTop.mp hε_lim) δ hδ
  obtain ⟨N₀, hN₀⟩ := hev
  refine ⟨N₀, fun N hN f hf => ?_⟩
  have h1 := hcons N f hf
  have h2 := hN₀ N hN
  rw [Real.dist_eq, sub_zero] at h2
  exact lt_of_le_of_lt h1 ((le_abs_self (ε N)).trans_lt h2)

theorem cor_bridge_fixed_points {N : ℕ} (hN : 0 < N)
    (T_cont : L2 → L2) (T_disc : DiscCube N → DiscCube N)
    {κ ε_N : ℝ} (_hκ0 : 0 ≤ κ) (hκ1 : κ < 1) (_hε0 : 0 ≤ ε_N)
    (hT_lip : ∀ f ∈ box, ∀ g ∈ box, ‖T_cont f - T_cont g‖ ≤ κ * ‖f - g‖)
    (hcons : ∀ (f : L2) (hf : f ∈ box),
      ‖liftN hN (T_disc (projDisc hN f hf)).val - T_cont f‖ ≤ ε_N)
    {fStar : L2} (hfStar_mem : fStar ∈ box) (hfStar : T_cont fStar = fStar)
    {xStar : DiscCube N} (hxStar : T_disc xStar = xStar) :
    ‖liftN hN xStar.val - fStar‖ ≤ ε_N / (1 - κ) := by
  have hx_mem : liftN hN xStar.val ∈ box := liftN_mem_box hN xStar
  have hproj_eq : projDisc hN (liftN hN xStar.val) hx_mem = xStar := by
    ext i; exact congrFun (projN_liftN hN xStar.val) i
  have hc1 : ‖liftN hN xStar.val - T_cont (liftN hN xStar.val)‖ ≤ ε_N := by
    have h := hcons (liftN hN xStar.val) hx_mem
    rwa [hproj_eq, hxStar] at h
  have hc2 : ‖T_cont (liftN hN xStar.val) - fStar‖ ≤ κ * ‖liftN hN xStar.val - fStar‖ := by
    simpa only [hfStar] using hT_lip _ hx_mem _ hfStar_mem
  have htri : ‖liftN hN xStar.val - fStar‖ ≤
      ‖liftN hN xStar.val - T_cont (liftN hN xStar.val)‖ +
      ‖T_cont (liftN hN xStar.val) - fStar‖ := by
    simpa using norm_sub_le_norm_sub_add_norm_sub
      (liftN hN xStar.val) (T_cont (liftN hN xStar.val)) fStar
  have h1mκ : 0 < 1 - κ := sub_pos.mpr hκ1
  rw [le_div_iff₀ h1mκ]
  linarith

theorem cor_bridge_fixed_points_tendsto
    (T_cont : L2 → L2) (T_disc : (N : ℕ) → DiscCube (N + 1) → DiscCube (N + 1))
    {κ : ℝ} (hκ0 : 0 ≤ κ) (hκ1 : κ < 1)
    (ε : ℕ → ℝ) (hε0 : ∀ N, 0 ≤ ε N) (hε_lim : Tendsto ε atTop (𝓝 0))
    (hT_lip : ∀ f ∈ box, ∀ g ∈ box, ‖T_cont f - T_cont g‖ ≤ κ * ‖f - g‖)
    (hcons : ∀ (N : ℕ) (f : L2) (hf : f ∈ box),
      ‖liftN (Nat.succ_pos N) (T_disc N (projDisc (Nat.succ_pos N) f hf)).val - T_cont f‖ ≤ ε N)
    {fStar : L2} (hfStar_mem : fStar ∈ box) (hfStar : T_cont fStar = fStar)
    (xStar : (N : ℕ) → DiscCube (N + 1)) (hxStar : ∀ N, T_disc N (xStar N) = xStar N) :
    Tendsto (fun N : ℕ => ‖liftN (Nat.succ_pos N) (xStar N).val - fStar‖) atTop (𝓝 0) := by
  have hdom : Tendsto (fun N : ℕ => ε N / (1 - κ)) atTop (𝓝 0) := by
    simpa using hε_lim.div_const (1 - κ)
  refine squeeze_zero (fun N => norm_nonneg _) (fun N => ?_) hdom
  exact cor_bridge_fixed_points (Nat.succ_pos N) T_cont (T_disc N) hκ0 hκ1 (hε0 N)
    hT_lip (hcons N) hfStar_mem hfStar (hxStar N)

/-! ## Section 5: Target P0-A #6 (`lem:cell-average-error` & `thm:realized-nonconstant-bridge`) -/

private theorem integral_sq_sub_mid (c h : ℝ) (hh : 0 ≤ h) :
    ∫ s in Set.Ioc c (c + h), (s - (c + h / 2)) ^ 2 = h ^ 3 / 12 := by
  rw [← intervalIntegral.integral_of_le (by linarith : c ≤ c + h)]
  have hderiv : ∀ s ∈ Set.uIcc c (c + h),
      HasDerivAt (fun t : ℝ => (t - (c + h / 2)) ^ 3 / 3) ((s - (c + h / 2)) ^ 2) s := by
    intro s _
    have h1 := ((hasDerivAt_id s).sub_const (c + h / 2)).pow 3
    have h2 := h1.div_const (3 : ℝ)
    exact h2.congr_deriv (by simp only [id]; ring)
  have hint : IntervalIntegrable (fun s : ℝ => (s - (c + h / 2)) ^ 2) volume c (c + h) :=
    ((continuous_id.sub continuous_const).pow 2).intervalIntegrable _ _
  rw [intervalIntegral.integral_eq_sub_of_hasDerivAt hderiv hint]
  ring

/-- Sharp 1D cell-average error bound `‖P_N a - a‖ ≤ L_a / (√12 N)` proved via midpoint FTC. -/
theorem lem_cell_average_error {N : ℕ} (hN : 0 < N) {a : ℝ → ℝ} {L_a : ℝ} (hL : 0 ≤ L_a)
    (ha_lip : ∀ s ∈ Icc (0 : ℝ) 1, ∀ t ∈ Icc (0 : ℝ) 1, |a s - a t| ≤ L_a * |s - t|)
    (aL2 : L2) (hae : aL2 =ᵐ[μ] a) :
    ‖liftN hN (projN hN aL2) - aL2‖ ≤ L_a / (Real.sqrt 12 * (N : ℝ)) := by
  have hNpos : (0 : ℝ) < N := Nat.cast_pos.mpr hN
  suffices hsq : ‖liftN hN (projN hN aL2) - aL2‖ ^ 2 ≤
      (L_a / (Real.sqrt 12 * (N : ℝ))) ^ 2 by
    nlinarith [norm_nonneg (liftN hN (projN hN aL2) - aL2),
      div_nonneg hL (mul_nonneg (Real.sqrt_nonneg 12) hNpos.le)]
  rw [← real_inner_self_eq_norm_sq, L2.inner_def]
  have hdiff_ae : (fun s => inner ℝ ((liftN hN (projN hN aL2) - aL2) s)
      ((liftN hN (projN hN aL2) - aL2) s)) =ᵐ[μ]
      fun s => (liftFun hN (projN hN aL2) s - aL2 s) ^ 2 := by
    filter_upwards [Lp.coeFn_sub (liftN hN (projN hN aL2)) aL2,
      liftN_ae hN (projN hN aL2)] with s hsub hlift
    rw [hsub, Pi.sub_apply, hlift]; simp [sq]
  rw [integral_congr_ae hdiff_ae]
  have hint_sq : Integrable (fun s => (liftFun hN (projN hN aL2) s - aL2 s) ^ 2) μ := by
    have hmem : MemLp (fun s => liftFun hN (projN hN aL2) s - aL2 s) 2 μ :=
      (liftFun_memLp hN (projN hN aL2)).sub (Lp.memLp aL2)
    simpa [Real.norm_eq_abs, sq_abs] using hmem.integrable_sq
  rw [integral_Icc_eq_sum_cells hN hint_sq]
  have hcell : ∀ i : Fin N,
      ∫ s in Set.Ioc ((i.val : ℝ) / (N : ℝ)) (((i.val + 1 : ℕ) : ℝ) / (N : ℝ)),
        (liftFun hN (projN hN aL2) s - aL2 s) ^ 2 ≤
      L_a ^ 2 / (12 * (N : ℝ) ^ 3) := by
    intro i
    let c : ℝ := (i.val : ℝ) / (N : ℝ)
    let h : ℝ := (N : ℝ)⁻¹
    let d : ℝ := ((i.val + 1 : ℕ) : ℝ) / (N : ℝ)
    let m : ℝ := c + h / 2
    let abar : ℝ := projN hN aL2 i
    have hd_eq : d = c + h := by dsimp [c, d, h]; push_cast; field_simp [hNpos.ne']
    have hcd : c ≤ d := by rw [hd_eq]; linarith [inv_pos.mpr hNpos]
    have hsub : Set.Ioc c d ⊆ Set.Icc (0 : ℝ) 1 := fun s hs => by
      have h0 : (0 : ℝ) ≤ c := by dsimp [c]; positivity
      have h1 : d ≤ 1 := by dsimp [d]; rw [div_le_one hNpos]; exact_mod_cast i.isLt
      exact ⟨h0.trans hs.1.le, hs.2.trans h1⟩
    have hm_mem : m ∈ Set.Icc (0 : ℝ) 1 := by
      have h0 : (0 : ℝ) ≤ c := by dsimp [c]; positivity
      have h1 : d ≤ 1 := by dsimp [d]; rw [div_le_one hNpos]; exact_mod_cast i.isLt
      exact ⟨by dsimp [m]; linarith [inv_pos.mpr hNpos],
        by dsimp [m]; linarith [hd_eq, inv_pos.mpr hNpos]⟩
    have ha_int : IntegrableOn aL2 (Set.Ioc c d) volume :=
      IntegrableOn.mono_set ((Lp.memLp aL2).integrable one_le_two) hsub
    have ha2_int : IntegrableOn (fun s => (aL2 s) ^ 2) (Set.Ioc c d) volume := by
      have hsq_mu : Integrable (fun s => (aL2 s) ^ 2) μ := by
        simpa [Real.norm_eq_abs, sq_abs] using (Lp.memLp aL2).integrable_sq
      exact IntegrableOn.mono_set hsq_mu hsub
    have hae_sub : ∀ᵐ s ∂(volume.restrict (Set.Ioc c d)), aL2 s = a s :=
      ae_restrict_of_ae_restrict_of_subset hsub hae
    have hconst_int : ∀ r : ℝ, IntegrableOn (fun _ : ℝ => r) (Set.Ioc c d) volume := fun r =>
      integrableOn_const (hs := by rw [Real.volume_Ioc]; exact ENNReal.ofReal_ne_top)
    have hlift_ae : ∀ᵐ s ∂(volume.restrict (Set.Ioc c d)),
        (liftFun hN (projN hN aL2) s - aL2 s) ^ 2 = (aL2 s - abar) ^ 2 := by
      have hne : volume ({d} : Set ℝ) = 0 := measure_singleton d
      filter_upwards [ae_restrict_mem measurableSet_Ioc,
        ae_restrict_of_ae (compl_mem_ae_iff.mpr hne)] with s hs hns
      rw [liftFun, cellIdx_eq_of_mem_Ioo hN i hs.1.le (lt_of_le_of_ne hs.2 hns)]
      ring
    have hquad_int : ∀ k : ℝ, IntegrableOn (fun s => (aL2 s - k) ^ 2) (Set.Ioc c d) volume := by
      intro k
      have hfun : (fun s => (aL2 s - k) ^ 2) =
          fun s => ((aL2 s) ^ 2 - (2 * k) * aL2 s) + k ^ 2 := by
        funext s; ring
      rw [hfun]
      exact (ha2_int.sub (ha_int.const_mul (2 * k))).add (hconst_int (k ^ 2))
    have hvar_min :
        ∫ s in Set.Ioc c d, (aL2 s - abar) ^ 2 ≤ ∫ s in Set.Ioc c d, (aL2 s - a m) ^ 2 := by
      have hsplit : (fun s => (aL2 s - a m) ^ 2) =
          fun s => (aL2 s - abar) ^ 2 + (2 * (abar - a m)) * (aL2 s - abar) + (abar - a m) ^ 2 := by
        funext s; ring
      have hlin_int :
          IntegrableOn (fun s => (2 * (abar - a m)) * (aL2 s - abar)) (Set.Ioc c d) volume :=
        (ha_int.sub (hconst_int abar)).const_mul _
      have hsum := ((hquad_int abar).add hlin_int)
      simp only [Pi.add_def] at hsum
      rw [hsplit, integral_add hsum (hconst_int _),
        integral_add (hquad_int abar) hlin_int, integral_const_mul,
        integral_sub ha_int (hconst_int abar), setIntegral_const, setIntegral_const,
        smul_eq_mul, smul_eq_mul, Real.volume_real_Ioc_of_le hcd]
      have hdiff_cd : d - c = h := by linarith
      have hmean : ∫ s in Set.Ioc c d, aL2 s = h * abar := by
        dsimp only [abar, projN, h]
        change ∫ s in Set.Ioc c d, aL2 s = (N : ℝ)⁻¹ * ((N : ℝ) * ∫ s in Set.Ioc c d, aL2 s)
        rw [← mul_assoc, inv_mul_cancel₀ hNpos.ne', one_mul]
      rw [hdiff_cd, hmean]
      have hsq_nn : 0 ≤ h * (abar - a m) ^ 2 := mul_nonneg (inv_nonneg.mpr hNpos.le) (sq_nonneg _)
      linarith
    have hlip_bound :
        ∫ s in Set.Ioc c d, (aL2 s - a m) ^ 2 ≤
          ∫ s in Set.Ioc c d, L_a ^ 2 * (s - m) ^ 2 := by
      have hrhs_int : IntegrableOn (fun s => L_a ^ 2 * (s - m) ^ 2) (Set.Ioc c d) volume := by
        have hc : Continuous (fun s : ℝ => L_a ^ 2 * (s - m) ^ 2) := by fun_prop
        exact hc.integrableOn_Icc.mono_set Set.Ioc_subset_Icc_self
      refine integral_mono_ae (hquad_int (a m)) hrhs_int ?_
      filter_upwards [hae_sub, ae_restrict_mem measurableSet_Ioc] with s hsa hs
      rw [hsa, ← sq_abs (a s - a m)]
      have h1 := ha_lip s (hsub hs) m hm_mem
      have h2 := pow_le_pow_left₀ (abs_nonneg _) h1 2
      simpa [mul_pow, sq_abs] using h2
    rw [integral_congr_ae hlift_ae]
    calc ∫ s in Set.Ioc c d, (aL2 s - abar) ^ 2
        ≤ ∫ s in Set.Ioc c d, (aL2 s - a m) ^ 2 := hvar_min
      _ ≤ ∫ s in Set.Ioc c d, L_a ^ 2 * (s - m) ^ 2 := hlip_bound
      _ = L_a ^ 2 * ∫ s in Set.Ioc c (c + h), (s - (c + h / 2)) ^ 2 := by
          rw [integral_const_mul, hd_eq]
      _ = L_a ^ 2 * (h ^ 3 / 12) := by rw [integral_sq_sub_mid c h (inv_nonneg.mpr hNpos.le)]
      _ = L_a ^ 2 / (12 * (N : ℝ) ^ 3) := by dsimp only [h]; field_simp [hNpos.ne']
  calc ∑ i : Fin N, ∫ s in Set.Ioc ((i.val : ℝ) / (N : ℝ)) (((i.val + 1 : ℕ) : ℝ) / (N : ℝ)),
        (liftFun hN (projN hN aL2) s - aL2 s) ^ 2
      ≤ ∑ _i : Fin N, L_a ^ 2 / (12 * (N : ℝ) ^ 3) := Finset.sum_le_sum fun i _ => hcell i
    _ = (N : ℝ) * (L_a ^ 2 / (12 * (N : ℝ) ^ 3)) := by simp
    _ = (L_a / (Real.sqrt 12 * (N : ℝ))) ^ 2 := by
        rw [div_pow, mul_pow, Real.sq_sqrt (by norm_num : (0 : ℝ) ≤ 12)]
        field_simp [hNpos.ne']

theorem thm_realized_nonconstant_bridge {N : ℕ} (hN : 0 < N)
    {κ L_a : ℝ} (hκ0 : 0 < κ) (hκ1 : κ < 1) (hL : 0 ≤ L_a)
    (U : Set ℝ) (a : ℝ → ℝ) (aL2 : L2) (hae : aL2 =ᵐ[μ] a)
    (ha_lip : ∀ s ∈ Icc (0 : ℝ) 1, ∀ t ∈ Icc (0 : ℝ) 1, |a s - a t| ≤ L_a * |s - t|)
    (hrange : ∀ s ∈ Icc (0 : ℝ) 1, ∀ u ∈ U, 0 ≤ a s + u ∧ a s + u ≤ 1 - κ)
    (hnonconst : ‖aL2 - (∫ s, aL2 s ∂μ) • one‖ > 0) :
    let abar : ℝ := ∫ s, aL2 s ∂μ
    let K : L2 →L[ℝ] L2 := κ • InnerProductSpace.rankOne ℝ one one
    let T_cont : ℝ → L2 → L2 := fun u f =>
      convexProjection box box_nonempty box_closed.isComplete box_convex (K f + (aL2 + u • one))
    let T_disc : ℝ → DiscCube N → DiscCube N := fun u =>
      discreteTransition (fun _ => Finset.univ) (fun _ x => x) (fun _ => 0) (fun _ => 0)
        1 ((N : ℝ) / κ) 1 1 1 (fun _ _ => 0) (fun i => projN hN aL2 i + u)
    ∀ u ∈ U,
      let fStar : L2 := aL2 + (u + κ * (abar + u) / (1 - κ)) • one
      let xStarVal : Fin N → ℝ := fun i => projN hN aL2 i + u + κ * (abar + u) / (1 - κ)
      (∀ f ∈ box, ∀ g ∈ box, ‖T_cont u f - T_cont u g‖ ≤ κ * ‖f - g‖) ∧
      (∀ (x : DiscCube N) (i : Fin N), (T_disc u x).val i =
        clamp 0 1 (κ * ((N : ℝ)⁻¹ * ∑ j : Fin N, x.val j) + projN hN aL2 i + u)) ∧
      (fStar ∈ box ∧ T_cont u fStar = fStar) ∧
      (∃ hxStar : ∀ i, xStarVal i ∈ Icc (0 : ℝ) 1,
        T_disc u ⟨xStarVal, hxStar⟩ = ⟨xStarVal, hxStar⟩ ∧
        ‖liftN hN xStarVal - fStar‖ = ‖liftN hN (projN hN aL2) - aL2‖ ∧
        ‖liftN hN xStarVal - fStar‖ ≤ L_a / (Real.sqrt 12 * (N : ℝ))) ∧
      Metric.infDist fStar constants = ‖aL2 - abar • one‖ ∧
      0 < Metric.infDist fStar constants := by
  intro abar K T_cont T_disc u hu fStar xStarVal
  have hNpos : (0 : ℝ) < N := Nat.cast_pos.mpr hN
  have h1mκ : 0 < 1 - κ := sub_pos.mpr hκ1
  have hK_norm : ‖K‖ = κ := by
    dsimp only [K]
    rw [norm_smul, InnerProductSpace.norm_rankOne, QICNLean.L2PositiveWitness.norm_one, mul_one,
      Real.norm_eq_abs, abs_of_pos hκ0, mul_one]
  have hK_apply : ∀ f : L2, K f = κ • ((∫ s, f s ∂μ) • one) := fun f => by
    simp [K, InnerProductSpace.rankOne_apply, mean_is_integral]
  have hT_lip : ∀ f ∈ box, ∀ g ∈ box, ‖T_cont u f - T_cont u g‖ ≤ κ * ‖f - g‖ := by
    intro f _ g _
    have hp := convexProjection_lipschitz box box_nonempty box_closed.isComplete box_convex
    have h1 := hp.dist_le_mul (K f + (aL2 + u • one)) (K g + (aL2 + u • one))
    simp only [NNReal.coe_one, one_mul, dist_eq_norm, add_sub_add_right_eq_sub, ← map_sub] at h1
    exact h1.trans ((K.le_opNorm (f - g)).trans_eq (by rw [hK_norm]))
  have hT_disc_eq : ∀ (x : DiscCube N) (i : Fin N), (T_disc u x).val i =
      clamp 0 1 (κ * ((N : ℝ)⁻¹ * ∑ j : Fin N, x.val j) + projN hN aL2 i + u) := by
    intro x i
    dsimp only [T_disc, discreteTransition, discreteB, resonanceOp]
    have hsum : ∑ j : Fin N,
        x.val j * (Real.exp (-|(0 : ℝ) - 0| / 1) / ((N : ℝ) / κ * Real.cos (0 - 0))) =
        κ * ((N : ℝ)⁻¹ * ∑ j : Fin N, x.val j) := by
      simp only [sub_self, abs_zero, neg_zero, zero_div, Real.exp_zero, Real.cos_zero, mul_one,
        one_div, inv_div]
      rw [Finset.mul_sum, Finset.mul_sum]
      exact Finset.sum_congr rfl fun j _ => by field_simp [hNpos.ne']
    rw [hsum]; congr 1; ring
  have habar_bounds : 0 ≤ abar + u ∧ abar + u ≤ 1 - κ := by
    have h1 : ∫ s, (aL2 s + u) ∂μ = abar + u := by
      rw [integral_add ((Lp.memLp aL2).integrable one_le_two) (integrable_const u),
        integral_const, probReal_univ, one_smul]
    have hlo : ∀ᵐ s ∂μ, (0 : ℝ) ≤ aL2 s + u := by
      filter_upwards [hae, ae_restrict_mem measurableSet_Icc] with s hs hsI
      rw [hs]; exact (hrange s hsI u hu).1
    have hhi : ∀ᵐ s ∂μ, aL2 s + u ≤ 1 - κ := by
      filter_upwards [hae, ae_restrict_mem measurableSet_Icc] with s hs hsI
      rw [hs]; exact (hrange s hsI u hu).2
    constructor
    · rw [← h1]; exact integral_nonneg_of_ae hlo
    · rw [← h1]
      have h := integral_mono_ae (((Lp.memLp aL2).integrable one_le_two).add (integrable_const u))
        (integrable_const (1 - κ)) hhi
      simpa [integral_const, probReal_univ] using h
  have hfStar_mem : fStar ∈ box := by
    have hshift0 : 0 ≤ κ * (abar + u) / (1 - κ) :=
      div_nonneg (mul_nonneg hκ0.le habar_bounds.1) h1mκ.le
    have hshift1 : κ * (abar + u) / (1 - κ) ≤ κ := by
      rw [div_le_iff₀ h1mκ]
      nlinarith [habar_bounds.2]
    constructor
    · apply (Lp.coeFn_nonneg _).mp
      filter_upwards [Lp.coeFn_add aL2 ((u + κ * (abar + u) / (1 - κ)) • one),
        Lp.coeFn_smul (u + κ * (abar + u) / (1 - κ)) one,
        hae, affine_ae 0 1, ae_restrict_mem measurableSet_Icc] with s hadd hsm hsa hone hsI
      have h01 : one s = 1 := by simpa [one] using hone
      rw [hadd, Pi.add_apply, hsm, Pi.smul_apply, smul_eq_mul, h01, mul_one, hsa]
      change (0 : ℝ) ≤ _
      linarith [(hrange s hsI u hu).1]
    · apply (Lp.coeFn_le _ _).mp
      filter_upwards [Lp.coeFn_add aL2 ((u + κ * (abar + u) / (1 - κ)) • one),
        Lp.coeFn_smul (u + κ * (abar + u) / (1 - κ)) one,
        hae, affine_ae 0 1, ae_restrict_mem measurableSet_Icc] with s hadd hsm hsa hone hsI
      have h01 : one s = 1 := by simpa [one] using hone
      change fStar s ≤ one s
      rw [hadd, Pi.add_apply, hsm, Pi.smul_apply, smul_eq_mul, h01, mul_one, hsa]
      linarith [(hrange s hsI u hu).2]
  have hfStar_int : ∫ s, fStar s ∂μ = (abar + u) / (1 - κ) := by
    have h1 : ∫ s, fStar s ∂μ = abar + (u + κ * (abar + u) / (1 - κ)) := by
      rw [← mean_is_integral, inner_add_right, inner_smul_right, mean_is_integral,
        real_inner_self_eq_norm_sq, QICNLean.L2PositiveWitness.norm_one]
      ring
    rw [h1]; field_simp [h1mκ.ne']; ring
  have hfStar_fix : T_cont u fStar = fStar := by
    dsimp only [T_cont]
    have heq : K fStar + (aL2 + u • one) = fStar := by
      rw [hK_apply, hfStar_int, smul_smul]
      dsimp only [fStar]
      rw [mul_div_assoc, add_smul u]; abel
    rw [heq]
    exact projection_eq_self hfStar_mem
  have haN_bounds : ∀ i : Fin N, 0 ≤ projN hN aL2 i + u ∧ projN hN aL2 i + u ≤ 1 - κ := by
    intro i
    let c : ℝ := (i.val : ℝ) / (N : ℝ)
    let d : ℝ := ((i.val + 1 : ℕ) : ℝ) / (N : ℝ)
    have hcd : c ≤ d := div_le_div_of_nonneg_right (by exact_mod_cast Nat.le_succ i.val) hNpos.le
    have hlen : d - c = (N : ℝ)⁻¹ := by dsimp [c, d]; push_cast; field_simp [hNpos.ne']; ring
    have hsub : Set.Ioc c d ⊆ Set.Icc (0 : ℝ) 1 := fun s hs => by
      have h0 : (0 : ℝ) ≤ c := by dsimp [c]; positivity
      have h1 : d ≤ 1 := by dsimp [d]; rw [div_le_one hNpos]; exact_mod_cast i.isLt
      exact ⟨h0.trans hs.1.le, hs.2.trans h1⟩
    have ha_int : IntegrableOn aL2 (Set.Ioc c d) volume :=
      IntegrableOn.mono_set ((Lp.memLp aL2).integrable one_le_two) hsub
    have hu_int : IntegrableOn (fun _ : ℝ => u) (Set.Ioc c d) volume :=
      integrableOn_const (hs := by rw [Real.volume_Ioc]; exact ENNReal.ofReal_ne_top)
    have hsum_eq : projN hN aL2 i + u = (N : ℝ) * ∫ s in Set.Ioc c d, (aL2 s + u) := by
      rw [integral_add ha_int hu_int, setIntegral_const, smul_eq_mul,
        Real.volume_real_Ioc_of_le hcd, hlen, mul_add]
      unfold projN
      congr 1; field_simp [hNpos.ne']
    rw [hsum_eq]
    have hae_sub := ae_restrict_of_ae_restrict_of_subset hsub hae
    constructor
    · refine mul_nonneg hNpos.le (integral_nonneg_of_ae ?_)
      filter_upwards [hae_sub, ae_restrict_mem measurableSet_Ioc] with s hsa hs
      rw [hsa]; exact (hrange s (hsub hs) u hu).1
    · have hci : IntegrableOn (fun _ : ℝ => 1 - κ) (Set.Ioc c d) volume :=
        integrableOn_const (hs := by rw [Real.volume_Ioc]; exact ENNReal.ofReal_ne_top)
      have hle := integral_mono_ae (ha_int.add hu_int) hci (by
        filter_upwards [hae_sub, ae_restrict_mem measurableSet_Ioc] with s hsa hs
        rw [Pi.add_apply, hsa]; exact (hrange s (hsub hs) u hu).2)
      rw [setIntegral_const, smul_eq_mul, Real.volume_real_Ioc_of_le hcd, hlen] at hle
      have hmul := mul_le_mul_of_nonneg_left hle hNpos.le
      rwa [← mul_assoc, mul_inv_cancel₀ hNpos.ne', one_mul] at hmul
  have hxStar_mem : ∀ i : Fin N, xStarVal i ∈ Icc (0 : ℝ) 1 := by
    intro i
    have hshift0 : 0 ≤ κ * (abar + u) / (1 - κ) :=
      div_nonneg (mul_nonneg hκ0.le habar_bounds.1) h1mκ.le
    have hshift1 : κ * (abar + u) / (1 - κ) ≤ κ := by
      rw [div_le_iff₀ h1mκ]; nlinarith [habar_bounds.2]
    exact ⟨by dsimp [xStarVal]; linarith [(haN_bounds i).1],
      by dsimp [xStarVal]; linarith [(haN_bounds i).2]⟩
  have havg_aN : (N : ℝ)⁻¹ * ∑ j : Fin N, projN hN aL2 j = abar := by
    dsimp only [abar, projN]
    rw [integral_Icc_eq_sum_cells hN ((Lp.memLp aL2).integrable one_le_two), Finset.mul_sum]
    exact Finset.sum_congr rfl fun j _ => by rw [← mul_assoc, inv_mul_cancel₀ hNpos.ne', one_mul]
  have hxStar_fix : T_disc u ⟨xStarVal, hxStar_mem⟩ = ⟨xStarVal, hxStar_mem⟩ := by
    ext i
    rw [hT_disc_eq]
    have hmean : (N : ℝ)⁻¹ * ∑ j : Fin N, xStarVal j = (abar + u) / (1 - κ) := by
      have hsum : ∑ j : Fin N, xStarVal j =
          (∑ j : Fin N, projN hN aL2 j) + (N : ℝ) * (u + κ * (abar + u) / (1 - κ)) := by
        dsimp only [xStarVal]
        have h1 : ∀ j : Fin N, projN hN aL2 j + u + κ * (abar + u) / (1 - κ) =
            projN hN aL2 j + (u + κ * (abar + u) / (1 - κ)) := fun _ => by ring
        simp_rw [h1, Finset.sum_add_distrib, Finset.sum_const, Finset.card_univ,
          Fintype.card_fin, nsmul_eq_mul]
        ring
      rw [hsum, mul_add, havg_aN, ← mul_assoc, inv_mul_cancel₀ hNpos.ne', one_mul]
      field_simp [h1mκ.ne']; ring
    rw [hmean]
    have heq : κ * ((abar + u) / (1 - κ)) + projN hN aL2 i + u = xStarVal i := by
      dsimp only [xStarVal]; ring
    rw [heq]
    exact clamp_eq_self (hxStar_mem i).1 (hxStar_mem i).2
  have hlift_diff : liftN hN xStarVal - fStar = liftN hN (projN hN aL2) - aL2 := by
    have hlift_x : liftN hN xStarVal =
        liftN hN (projN hN aL2) + (u + κ * (abar + u) / (1 - κ)) • one := by
      apply Lp.ext
      filter_upwards [liftN_ae hN xStarVal,
        Lp.coeFn_add (liftN hN (projN hN aL2)) ((u + κ * (abar + u) / (1 - κ)) • one),
        liftN_ae hN (projN hN aL2),
        Lp.coeFn_smul (u + κ * (abar + u) / (1 - κ)) one, affine_ae 0 1] with s h1 h2 h3 h4 h5
      have h01 : one s = 1 := by simpa [one] using h5
      rw [h1, h2, Pi.add_apply, h3, h4, Pi.smul_apply, smul_eq_mul, h01, mul_one,
        liftFun, liftFun]
      dsimp only [xStarVal]; ring
    rw [hlift_x]; dsimp only [fStar]; abel
  have hdist_const : Metric.infDist fStar constants = ‖aL2 - abar • one‖ := by
    have hne : constants.Nonempty := ⟨affine 0 0, 0, rfl⟩
    have horth : ∀ c : ℝ, ‖fStar - affine 0 c‖ ^ 2 =
        ‖aL2 - abar • one‖ ^ 2 + (abar + u + κ * (abar + u) / (1 - κ) - c) ^ 2 := by
      intro c
      set r : ℝ := abar + u + κ * (abar + u) / (1 - κ) - c
      have hdec : fStar - affine 0 c = (aL2 - abar • one) + r • one := by
        rw [← constants_embedding_eq, constantsEmbedding]
        dsimp only [fStar, r]
        simp only [sub_smul, add_smul]; abel
      have hip : inner ℝ (aL2 - abar • one) one = 0 := by
        rw [inner_sub_left, inner_smul_left, real_inner_comm one aL2, mean_is_integral]
        rw [real_inner_self_eq_norm_sq, QICNLean.L2PositiveWitness.norm_one]; simp [abar]
      rw [hdec, norm_add_sq_real, inner_smul_right, hip, norm_smul,
        QICNLean.L2PositiveWitness.norm_one, Real.norm_eq_abs]
      simp only [mul_one, mul_zero, add_zero, sq_abs]
    apply le_antisymm
    · refine (Metric.infDist_le_dist_of_mem (x := fStar) (s := constants)
        (⟨abar + u + κ * (abar + u) / (1 - κ), rfl⟩ :
          affine 0 (abar + u + κ * (abar + u) / (1 - κ)) ∈ constants)).trans_eq ?_
      rw [dist_eq_norm]
      have h := horth (abar + u + κ * (abar + u) / (1 - κ))
      nlinarith [norm_nonneg (fStar - affine 0 (abar + u + κ * (abar + u) / (1 - κ))),
        norm_nonneg (aL2 - abar • one)]
    · rw [Metric.le_infDist hne]
      rintro _ ⟨c, rfl⟩
      rw [dist_eq_norm]
      have h := horth c
      nlinarith [sq_nonneg (abar + u + κ * (abar + u) / (1 - κ) - c),
        norm_nonneg (fStar - affine 0 c), norm_nonneg (aL2 - abar • one)]
  refine ⟨hT_lip, hT_disc_eq, ⟨hfStar_mem, hfStar_fix⟩,
    ⟨hxStar_mem, hxStar_fix, by rw [hlift_diff],
      by rw [hlift_diff]; exact lem_cell_average_error hN hL ha_lip aL2 hae⟩,
    hdist_const, hdist_const.symm ▸ hnonconst⟩

/-! ## Section 6: Target P0-A #9 (`prop:coupled-energy-phase-bridge`) -/

/-- Diff-only variant of `weightVal_sub_le` allowing `0 ≤ θ₀ < π/2` and `|φ₁ - φ₂| ≤ θ₀`. -/
theorem weightVal_sub_le_of_diff {ν θ₀ e₁ e₂ e₁' e₂' φ₁ φ₂ φ₁' φ₂' : ℝ}
    (hν : 0 < ν) (hθ0 : 0 ≤ θ₀) (hθ1 : θ₀ < Real.pi / 2)
    (hd1 : |φ₁ - φ₂| ≤ θ₀) (hd2 : |φ₁' - φ₂'| ≤ θ₀) :
    |weightVal ν e₁ e₂ φ₁ φ₂ - weightVal ν e₁' e₂' φ₁' φ₂'| ≤
      (Real.cos θ₀)⁻¹ *
        ((|e₁ - e₁'| + |e₂ - e₂'|) / ν + Real.tan θ₀ * (|φ₁ - φ₁'| + |φ₂ - φ₂'|)) := by
  have hexp_diff : |Real.exp (-|e₁ - e₂| / ν) - Real.exp (-|e₁' - e₂'| / ν)| ≤
      (|e₁ - e₁'| + |e₂ - e₂'|) / ν := by
    have h1 := abs_exp_neg_sub_le (div_nonneg (abs_nonneg (e₁ - e₂)) hν.le)
      (div_nonneg (abs_nonneg (e₁' - e₂')) hν.le)
    have hneg : ∀ x : ℝ, -x / ν = -(x / ν) := fun x => by ring
    rw [hneg, hneg]
    refine h1.trans ?_
    rw [← sub_div, abs_div, abs_of_pos hν]
    apply div_le_div_of_nonneg_right _ hν.le
    calc |(|e₁ - e₂|) - (|e₁' - e₂'|)| ≤ |(e₁ - e₂) - (e₁' - e₂')| := abs_abs_sub_abs_le _ _
      _ = |(e₁ - e₁') - (e₂ - e₂')| := by ring_nf
      _ ≤ |e₁ - e₁'| + |e₂ - e₂'| := by
          simpa only [sub_eq_add_neg, abs_neg] using abs_add_le (e₁ - e₁') (-(e₂ - e₂'))
  rcases hθ0.eq_or_lt with rfl | hθpos
  · have h1 : φ₁ - φ₂ = 0 := abs_nonpos_iff.mp hd1
    have h2 : φ₁' - φ₂' = 0 := abs_nonpos_iff.mp hd2
    unfold weightVal
    rw [h1, h2, Real.cos_zero, inv_one, mul_one, mul_one,
      Real.tan_zero, zero_mul, add_zero, one_mul]
    exact hexp_diff
  · have hcos_θ₀ : 0 < Real.cos θ₀ := Real.cos_pos_of_mem_Ioo ⟨by linarith, by linarith⟩
    have hcos1_pos : 0 < Real.cos (φ₁ - φ₂) :=
      Real.cos_pos_of_mem_Ioo ⟨by linarith [(abs_le.mp hd1).1], by linarith [(abs_le.mp hd1).2]⟩
    have hcos1_ge : Real.cos θ₀ ≤ Real.cos (φ₁ - φ₂) := by
      rw [← Real.cos_abs (φ₁ - φ₂)]
      exact Real.strictAntiOn_cos.antitoneOn
        ⟨abs_nonneg _, hd1.trans (by linarith)⟩ ⟨hθpos.le, by linarith⟩ hd1
    have hsec1 : |(Real.cos (φ₁ - φ₂))⁻¹| ≤ (Real.cos θ₀)⁻¹ := by
      rw [abs_of_pos (inv_pos.mpr hcos1_pos)]
      exact inv_anti₀ hcos_θ₀ hcos1_ge
    have hexp2 : |Real.exp (-|e₁' - e₂'| / ν)| ≤ 1 := by
      rw [abs_of_pos (Real.exp_pos _)]
      exact Real.exp_le_one_iff.mpr
        (div_nonpos_of_nonpos_of_nonneg (neg_nonpos.mpr (abs_nonneg _)) hν.le)
    have hsec_diff : |(Real.cos (φ₁ - φ₂))⁻¹ - (Real.cos (φ₁' - φ₂'))⁻¹| ≤
        (Real.cos θ₀)⁻¹ * Real.tan θ₀ * (|φ₁ - φ₁'| + |φ₂ - φ₂'|) := by
      have h1 := abs_sec_sub_le hθpos hθ1 hd1 hd2
      have htan0 : 0 ≤ Real.tan θ₀ := Real.tan_nonneg_of_nonneg_of_le_pi_div_two hθpos.le hθ1.le
      refine h1.trans (mul_le_mul_of_nonneg_left ?_ (mul_nonneg (inv_nonneg.mpr hcos_θ₀.le) htan0))
      calc |(φ₁ - φ₂) - (φ₁' - φ₂')| = |(φ₁ - φ₁') - (φ₂ - φ₂')| := by ring_nf
        _ ≤ |φ₁ - φ₁'| + |φ₂ - φ₂'| := by
            simpa only [sub_eq_add_neg, abs_neg] using abs_add_le (φ₁ - φ₁') (-(φ₂ - φ₂'))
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
    have ht1 : |Real.exp (-|e₁ - e₂| / ν) - Real.exp (-|e₁' - e₂'| / ν)| *
        |(Real.cos (φ₁ - φ₂))⁻¹| ≤ ((|e₁ - e₁'| + |e₂ - e₂'|) / ν) * (Real.cos θ₀)⁻¹ :=
      mul_le_mul hexp_diff hsec1 (abs_nonneg _) (by positivity)
    have ht2 : |Real.exp (-|e₁' - e₂'| / ν)| *
        |(Real.cos (φ₁ - φ₂))⁻¹ - (Real.cos (φ₁' - φ₂'))⁻¹| ≤
        1 * ((Real.cos θ₀)⁻¹ * Real.tan θ₀ * (|φ₁ - φ₁'| + |φ₂ - φ₂'|)) :=
      mul_le_mul hexp2 hsec_diff (abs_nonneg _) zero_le_one
    linarith

/-- Exact rational sector constants for `prop:coupled-energy-phase-bridge`:
`ν = 1, κ = 1/4, a(s) = s/4, U = [0, 1/4], e(s) = φ(s) = s/64`. -/
theorem coupled_rational_sector_constants (N : ℕ) (hN : 2 ≤ N) :
    (1 / 4 : ℝ) * (Real.cos (1 / 64 : ℝ))⁻¹ ≤ 2048 / 8191 ∧
    max (1 - Real.exp (-(1 / 64 : ℝ))) ((Real.cos (1 / 64 : ℝ))⁻¹ - 1) ≤ 1 / 64 ∧
    (1 / 4 : ℝ) * (1 / 64 : ℝ) / (1 - 2048 / 8191) = 8191 / (256 * 6143) ∧
    (1 / 16 : ℝ) - 8191 / (256 * 6143) = 90097 / 1572608 ∧
    (0 : ℝ) < 90097 / 1572608 ∧
    (1 / 16 : ℝ) ≤ (1 / (4 * Real.sqrt 12)) * Real.sqrt (1 - ((N : ℝ) ^ 2)⁻¹) := by
  have hcos_ge : (8191 / 8192 : ℝ) ≤ Real.cos (1 / 64 : ℝ) := by
    have h := Real.one_sub_sq_div_two_le_cos (x := (1 / 64 : ℝ))
    linarith [show (1 : ℝ) - (1 / 64) ^ 2 / 2 = 8191 / 8192 by norm_num]
  have hsec_le : (Real.cos (1 / 64 : ℝ))⁻¹ ≤ 8192 / 8191 := by
    have h := inv_anti₀ (by norm_num : (0 : ℝ) < 8191 / 8192) hcos_ge
    linarith [show (8191 / 8192 : ℝ)⁻¹ = 8192 / 8191 by norm_num]
  have hexp_ge : 1 - (1 / 64 : ℝ) ≤ Real.exp (-(1 / 64 : ℝ)) := by
    have h := Real.add_one_le_exp (-(1 / 64 : ℝ))
    linarith
  have hN2 : (4 : ℝ) ≤ (N : ℝ) ^ 2 := by
    have h2 : (2 : ℝ) ≤ N := by exact_mod_cast hN
    nlinarith
  have hinv_le : ((N : ℝ) ^ 2)⁻¹ ≤ 1 / 4 := by
    have h := inv_anti₀ (by norm_num : (0 : ℝ) < 4) hN2
    linarith [show (4 : ℝ)⁻¹ = 1 / 4 by norm_num]
  have hsqrt_ge : (1 / 16 : ℝ) ≤ (1 / (4 * Real.sqrt 12)) * Real.sqrt (1 - ((N : ℝ) ^ 2)⁻¹) := by
    suffices hsq : (1 / 16 : ℝ) ^ 2 ≤
        ((1 / (4 * Real.sqrt 12)) * Real.sqrt (1 - ((N : ℝ) ^ 2)⁻¹)) ^ 2 by
      nlinarith [mul_nonneg (by positivity : (0 : ℝ) ≤ 1 / (4 * Real.sqrt 12))
        (Real.sqrt_nonneg (1 - ((N : ℝ) ^ 2)⁻¹))]
    rw [mul_pow, div_pow, one_pow, div_pow, one_pow, mul_pow,
      Real.sq_sqrt (by norm_num : (0 : ℝ) ≤ 12),
      Real.sq_sqrt (by linarith)]
    linarith
  refine ⟨by linarith, max_le (by linarith) (by linarith), by norm_num, by norm_num,
    by norm_num, hsqrt_ge⟩

theorem weightVal_sub_one_le {ν E₀ θ₀ e₁ e₂ φ₁ φ₂ : ℝ}
    (hν : 0 < ν) (_hE0 : 0 ≤ E₀) (hθ0 : 0 ≤ θ₀) (hθ1 : θ₀ < Real.pi / 2)
    (he : |e₁ - e₂| ≤ E₀) (hφ : |φ₁ - φ₂| ≤ θ₀) :
    |weightVal ν e₁ e₂ φ₁ φ₂ - 1| ≤ max (1 - Real.exp (-E₀ / ν)) ((Real.cos θ₀)⁻¹ - 1) := by
  have hcos_θ₀ : 0 < Real.cos θ₀ := Real.cos_pos_of_mem_Ioo ⟨by linarith, by linarith⟩
  have hcos_pos : 0 < Real.cos (φ₁ - φ₂) :=
    Real.cos_pos_of_mem_Ioo ⟨by linarith [(abs_le.mp hφ).1], by linarith [(abs_le.mp hφ).2]⟩
  have hcos_ge : Real.cos θ₀ ≤ Real.cos (φ₁ - φ₂) := by
    rw [← Real.cos_abs (φ₁ - φ₂)]
    exact Real.strictAntiOn_cos.antitoneOn
      ⟨abs_nonneg _, hφ.trans (by linarith)⟩ ⟨hθ0, by linarith⟩ hφ
  have hcos_le1 : Real.cos (φ₁ - φ₂) ≤ 1 := Real.cos_le_one _
  have hsec_ge1 : 1 ≤ (Real.cos (φ₁ - φ₂))⁻¹ := (one_le_inv₀ hcos_pos).mpr hcos_le1
  have hsec_le : (Real.cos (φ₁ - φ₂))⁻¹ ≤ (Real.cos θ₀)⁻¹ := inv_anti₀ hcos_θ₀ hcos_ge
  have hexp_ge : Real.exp (-E₀ / ν) ≤ Real.exp (-|e₁ - e₂| / ν) :=
    Real.exp_le_exp.mpr (div_le_div_of_nonneg_right (by linarith) hν.le)
  have hexp_le1 : Real.exp (-|e₁ - e₂| / ν) ≤ 1 :=
    Real.exp_le_one_iff.mpr (div_nonpos_of_nonpos_of_nonneg (neg_nonpos.mpr (abs_nonneg _)) hν.le)
  unfold weightVal
  have hw_lo : Real.exp (-E₀ / ν) ≤ Real.exp (-|e₁ - e₂| / ν) * (Real.cos (φ₁ - φ₂))⁻¹ := by
    calc Real.exp (-E₀ / ν) = Real.exp (-E₀ / ν) * 1 := (mul_one _).symm
      _ ≤ Real.exp (-|e₁ - e₂| / ν) * (Real.cos (φ₁ - φ₂))⁻¹ :=
          mul_le_mul hexp_ge hsec_ge1 zero_le_one (Real.exp_pos _).le
  have hw_hi : Real.exp (-|e₁ - e₂| / ν) * (Real.cos (φ₁ - φ₂))⁻¹ ≤ (Real.cos θ₀)⁻¹ := by
    calc Real.exp (-|e₁ - e₂| / ν) * (Real.cos (φ₁ - φ₂))⁻¹
        ≤ 1 * (Real.cos θ₀)⁻¹ :=
          mul_le_mul hexp_le1 hsec_le (inv_nonneg.mpr hcos_pos.le) zero_le_one
      _ = (Real.cos θ₀)⁻¹ := one_mul _
  rw [abs_le]
  exact ⟨by linarith [le_max_left (1 - Real.exp (-E₀ / ν)) ((Real.cos θ₀)⁻¹ - 1)],
    by linarith [le_max_right (1 - Real.exp (-E₀ / ν)) ((Real.cos θ₀)⁻¹ - 1)]⟩

/-- Main proposition `prop:coupled-energy-phase-bridge`: midpoint kernel discrepancy `L_w / N`,
uniform `O(1/N)` coupled bridge error, perturbation non-collapse `d_0 - b_*` / `d_{0,N} - b_*`,
and explicit coupled rational sector with gap `≥ γ = 90097 / 1572608 > 0` for all `N ≥ 2`. -/
theorem prop_coupled_energy_phase_bridge {N : ℕ} (hN : 2 ≤ N)
    {ν κ E₀ θ₀ L_e L_φ L_a : ℝ}
    (hν : 0 < ν) (_hκ : 0 < κ) (hE0 : 0 ≤ E₀) (hθ0 : 0 ≤ θ₀) (hθ1 : θ₀ < Real.pi / 2)
    (hLe : 0 ≤ L_e) (hLφ : 0 ≤ L_φ) (hLa : 0 ≤ L_a)
    (_hq : κ * (Real.cos θ₀)⁻¹ < 1)
    (e φ a : ℝ → ℝ)
    (he_lip : ∀ s ∈ Icc (0 : ℝ) 1, ∀ t ∈ Icc (0 : ℝ) 1, |e s - e t| ≤ L_e * |s - t|)
    (hφ_lip : ∀ s ∈ Icc (0 : ℝ) 1, ∀ t ∈ Icc (0 : ℝ) 1, |φ s - φ t| ≤ L_φ * |s - t|)
    (ha_lip : ∀ s ∈ Icc (0 : ℝ) 1, ∀ t ∈ Icc (0 : ℝ) 1, |a s - a t| ≤ L_a * |s - t|)
    (he_bd : ∀ s ∈ Icc (0 : ℝ) 1, ∀ t ∈ Icc (0 : ℝ) 1, |e s - e t| ≤ E₀)
    (hφ_bd : ∀ s ∈ Icc (0 : ℝ) 1, ∀ t ∈ Icc (0 : ℝ) 1, |φ s - φ t| ≤ θ₀)
    (aL2 : L2) (hae : aL2 =ᵐ[μ] a) :
    let hNpos : 0 < N := lt_of_lt_of_le (by norm_num : 0 < 2) hN
    let q : ℝ := κ * (Real.cos θ₀)⁻¹
    let L_w : ℝ := (Real.cos θ₀)⁻¹ * (L_e / ν + Real.tan θ₀ * L_φ)
    let b_w : ℝ := max (1 - Real.exp (-E₀ / ν)) ((Real.cos θ₀)⁻¹ - 1)
    let b_star : ℝ := κ * b_w / (1 - q)
    (∀ s ∈ Icc (0 : ℝ) 1, ∀ t ∈ Icc (0 : ℝ) 1,
      |weightVal ν (e s) (e t) (φ s) (φ t) -
        weightVal ν (e (cellMid N (cellIdx hNpos s))) (e (cellMid N (cellIdx hNpos t)))
          (φ (cellMid N (cellIdx hNpos s))) (φ (cellMid N (cellIdx hNpos t)))| ≤
      L_w / (N : ℝ)) ∧
    (∀ s ∈ Icc (0 : ℝ) 1, ∀ t ∈ Icc (0 : ℝ) 1,
      |weightVal ν (e s) (e t) (φ s) (φ t) - 1| ≤ b_w) ∧
    (‖liftN hNpos (projN hNpos aL2) - aL2‖ ≤ L_a / (Real.sqrt 12 * (N : ℝ))) ∧
    (∀ fStar fUnc : L2, ‖fStar - fUnc‖ ≤ b_star →
      Metric.infDist fUnc constants - b_star ≤ Metric.infDist fStar constants) ∧
    (∀ (γ : ℝ), γ = 90097 / 1572608 →
      0 < γ ∧
      (1 / 4 : ℝ) * (Real.cos (1 / 64 : ℝ))⁻¹ ≤ 2048 / 8191 ∧
      γ ≤ (1 / (4 * Real.sqrt 12)) * Real.sqrt (1 - ((N : ℝ) ^ 2)⁻¹) -
        8191 / (256 * 6143)) := by
  intro hNpos q L_w b_w b_star
  have hNr : (0 : ℝ) < N := Nat.cast_pos.mpr hNpos
  have hcos_θ₀ : 0 < Real.cos θ₀ := Real.cos_pos_of_mem_Ioo ⟨by linarith, by linarith⟩
  have htan0 : 0 ≤ Real.tan θ₀ := Real.tan_nonneg_of_nonneg_of_le_pi_div_two hθ0 hθ1.le
  refine ⟨?_, ?_, lem_cell_average_error hNpos hLa ha_lip aL2 hae, ?_, ?_⟩
  · intro s hs t ht
    set si := cellMid N (cellIdx hNpos s)
    set tj := cellMid N (cellIdx hNpos t)
    have hsi : si ∈ Icc (0 : ℝ) 1 := cellMid_mem_Icc hNpos _
    have htj : tj ∈ Icc (0 : ℝ) 1 := cellMid_mem_Icc hNpos _
    have h1 := weightVal_sub_le_of_diff (e₁ := e s) (e₂ := e t) (e₁' := e si) (e₂' := e tj)
      hν hθ0 hθ1 (hφ_bd s hs t ht) (hφ_bd si hsi tj htj)
    have hds := dist_cellMid_le hNpos hs.1 hs.2
    have hdt := dist_cellMid_le hNpos ht.1 ht.2
    have he1 : |e s - e si| + |e t - e tj| ≤ L_e / (N : ℝ) := by
      have a1 := (he_lip s hs si hsi).trans (mul_le_mul_of_nonneg_left hds hLe)
      have a2 := (he_lip t ht tj htj).trans (mul_le_mul_of_nonneg_left hdt hLe)
      linarith [show L_e * (1 / (2 * (N : ℝ))) + L_e * (1 / (2 * (N : ℝ))) = L_e / (N : ℝ) by ring]
    have hφ1 : |φ s - φ si| + |φ t - φ tj| ≤ L_φ / (N : ℝ) := by
      have a1 := (hφ_lip s hs si hsi).trans (mul_le_mul_of_nonneg_left hds hLφ)
      have a2 := (hφ_lip t ht tj htj).trans (mul_le_mul_of_nonneg_left hdt hLφ)
      linarith [show L_φ * (1 / (2 * (N : ℝ))) + L_φ * (1 / (2 * (N : ℝ))) = L_φ / (N : ℝ) by ring]
    refine h1.trans ?_
    calc (Real.cos θ₀)⁻¹ * ((|e s - e si| + |e t - e tj|) / ν +
            Real.tan θ₀ * (|φ s - φ si| + |φ t - φ tj|))
        ≤ (Real.cos θ₀)⁻¹ * ((L_e / (N : ℝ)) / ν + Real.tan θ₀ * (L_φ / (N : ℝ))) := by
          refine mul_le_mul_of_nonneg_left (add_le_add ?_ ?_) (inv_nonneg.mpr hcos_θ₀.le)
          · exact div_le_div_of_nonneg_right he1 hν.le
          · exact mul_le_mul_of_nonneg_left hφ1 htan0
      _ = L_w / (N : ℝ) := by dsimp only [L_w]; ring
  · intro s hs t ht
    exact weightVal_sub_one_le hν hE0 hθ0 hθ1 (he_bd s hs t ht) (hφ_bd s hs t ht)
  · intro fStar fUnc hdiff
    have hne : constants.Nonempty := ⟨affine 0 0, 0, rfl⟩
    rw [Metric.le_infDist hne]
    intro c hc
    have h1 : Metric.infDist fUnc constants ≤ dist fUnc c := Metric.infDist_le_dist_of_mem hc
    have h2 : dist fUnc c ≤ dist fUnc fStar + dist fStar c := dist_triangle _ _ _
    rw [dist_comm fUnc fStar, dist_eq_norm fStar fUnc] at h2
    linarith
  · intro γ hγ
    obtain ⟨hq_r, _, _, hgam_eq, hgam_pos, hd0_ge⟩ := coupled_rational_sector_constants N hN
    refine ⟨by linarith, hq_r, by linarith⟩

/-- Exact cell quadrature for a frozen row acting on a general square-integrable input. -/
theorem frozen_row_quadrature {N : ℕ} (hN : 0 < N) (v : Fin N → ℝ) (f : L2) :
    (∫ t, v (cellIdx hN t) * f t ∂μ) =
      (N : ℝ)⁻¹ * ∑ i, v i * projN hN f i := by
  have hi : Integrable (fun t => v (cellIdx hN t) * f t) μ :=
    (liftFun_memLp hN v).integrable_mul (Lp.memLp f)
  rw [integral_Icc_eq_sum_cells hN hi, Finset.mul_sum]
  refine Finset.sum_congr rfl fun i _ => ?_
  let b := ((i.val + 1 : ℕ) : ℝ) / (N : ℝ)
  have hae : ∀ᵐ t ∂(volume.restrict (Set.Ioc ((i.val : ℝ) / (N : ℝ)) b)),
      v (cellIdx hN t) * f t = v i * f t := by
    have hne : volume ({b} : Set ℝ) = 0 := measure_singleton _
    filter_upwards [ae_restrict_mem measurableSet_Ioc,
      ae_restrict_of_ae (compl_mem_ae_iff.mpr hne)] with t ht hnt
    rw [cellIdx_eq_of_mem_Ioo hN i ht.1.le (lt_of_le_of_ne ht.2 hnt)]
  rw [integral_congr_ae hae, integral_const_mul, projN]
  have hn : (0 : ℝ) < N := Nat.cast_pos.mpr hN
  field_simp; rfl

/-- Row representation of an integral response, including piecewise frozen kernels. -/
def RowResponse (w : ℝ → ℝ → ℝ) (f y : L2) : Prop :=
  ∀ᵐ s ∂μ, Integrable (fun t => w s t * f t) μ ∧ y s = ∫ t, w s t * f t ∂μ

theorem frozen_response {N : ℕ} (hN : 0 < N) (W : Fin N → Fin N → ℝ) (f : L2) :
    RowResponse (fun s t => W (cellIdx hN s) (cellIdx hN t)) f
      (liftN hN (fun i => (N : ℝ)⁻¹ * ∑ j, W i j * projN hN f j)) := by
  filter_upwards [liftN_ae hN (fun i => (N : ℝ)⁻¹ * ∑ j, W i j * projN hN f j)] with s hs
  exact ⟨(liftFun_memLp hN (W (cellIdx hN s))).integrable_mul (Lp.memLp f),
    hs.trans (frozen_row_quadrature hN _ f).symm⟩

/-- Both input and kernel may vary. Taking equal inputs bounds the consistency defect.
Taking equal kernels gives the contraction estimate, with the same proof for frozen rows. -/
theorem coupled_response_estimate {w v : ℝ → ℝ → ℝ} {f g x y : L2} {M δ : ℝ}
    (hM : 0 ≤ M) (hδ : 0 ≤ δ) (hx : RowResponse w f x) (hy : RowResponse v g y)
    (hw : ∀ s ∈ Icc (0 : ℝ) 1, ∀ t ∈ Icc (0 : ℝ) 1, |w s t| ≤ M)
    (hd : ∀ s ∈ Icc (0 : ℝ) 1, ∀ t ∈ Icc (0 : ℝ) 1, |w s t - v s t| ≤ δ) :
    ‖x - y‖ ≤ M * ‖f - g‖ + δ * ‖g‖ := by
  have bound : ∀ᵐ s ∂μ, |(x - y) s| ≤ M * ‖f - g‖ + δ * ‖g‖ := by
    filter_upwards [hx, hy, Lp.coeFn_sub x y, ae_restrict_mem measurableSet_Icc]
      with s hxs hys hs hI
    rw [hs, Pi.sub_apply, hxs.2, hys.2, ← integral_sub hxs.1 hys.1, ← Real.norm_eq_abs]
    have hdif := ((Lp.memLp (f - g)).integrable one_le_two).abs.const_mul M
    have hg := ((Lp.memLp g).integrable one_le_two).abs.const_mul δ
    refine (norm_integral_le_integral_norm _).trans
      ((integral_mono_ae (hxs.1.sub hys.1).norm (hdif.add hg) ?_).trans ?_)
    · filter_upwards [Lp.coeFn_sub f g, ae_restrict_mem measurableSet_Icc] with t ht hJ
      simp only [Pi.add_apply, Pi.sub_apply, Real.norm_eq_abs, ht]
      rw [show w s t * f t - v s t * g t =
        w s t * (f t - g t) + (w s t - v s t) * g t by ring]
      refine (abs_add_le _ _).trans ?_
      rw [abs_mul, abs_mul]
      exact add_le_add (mul_le_mul_of_nonneg_right (hw s hI t hJ) (abs_nonneg _))
        (mul_le_mul_of_nonneg_right (hd s hI t hJ) (abs_nonneg _))
    · simp only [Pi.add_def] at hdif hg ⊢
      rw [integral_add hdif hg, integral_const_mul, integral_const_mul]
      exact add_le_add (mul_le_mul_of_nonneg_left (integral_abs_le_norm _) hM)
        (mul_le_mul_of_nonneg_left (integral_abs_le_norm _) hδ)
  simpa only [Lp.toLp_coeFn] using
    norm_toLp_le_of_bound (Lp.memLp (x - y)) (by positivity) bound

/-- Comparison after the box projection with independent forcing profiles. -/
theorem coupled_clamp_estimate {x y a b X Y : L2} {κ : ℝ} (hk : 0 ≤ κ) (u : ℝ)
    (hX : ∀ᵐ s ∂μ, X s = clamp 0 1 (κ * x s + a s + u))
    (hY : ∀ᵐ s ∂μ, Y s = clamp 0 1 (κ * y s + b s + u)) :
    ‖X - Y‖ ≤ κ * ‖x - y‖ + ‖a - b‖ := by
  have h : ‖X - Y‖ ≤ ‖κ • (x - y) + (a - b)‖ := by
    apply Lp.norm_le_norm_of_ae_le
    filter_upwards [hX, hY, Lp.coeFn_sub X Y, Lp.coeFn_add (κ • (x - y)) (a - b),
      Lp.coeFn_smul κ (x - y), Lp.coeFn_sub x y, Lp.coeFn_sub a b]
      with s hx hy hsub hadd hsm hxy hab
    rw [hsub, Pi.sub_apply, hx, hy, hadd, Pi.add_apply, hsm, Pi.smul_apply,
      hxy, hab, Pi.sub_apply, Pi.sub_apply, smul_eq_mul, Real.norm_eq_abs, Real.norm_eq_abs]
    exact (clamp_lipschitz _ _ _ _).trans_eq (by ring_nf)
  simpa [norm_smul, abs_of_nonneg hk] using h.trans (norm_add_le _ _)

/-- A uniform comparison of the maps gives a quantitative separation at their equilibria. -/
theorem coupled_equilibrium_gap {X : Type*} [MetricSpace X] {A : Set X}
    {T U : X → X} {x y : X} {q ε : ℝ} (hq : q < 1)
    (hx : T x = x) (hy : U y = y)
    (hlip : dist (T x) (T y) ≤ q * dist x y) (herr : dist (T y) (U y) ≤ ε)
    (hA : A.Nonempty) :
    dist x y ≤ ε / (1 - q) ∧ Metric.infDist y A - ε / (1 - q) ≤ Metric.infDist x A := by
  have hd : dist x y ≤ ε / (1 - q) := by
    rw [le_div_iff₀ (by linarith : 0 < 1 - q)]
    have htri := dist_triangle (T x) (T y) (U y)
    rw [hx] at hlip htri
    rw [hy] at herr htri
    linarith
  refine ⟨hd, (Metric.le_infDist hA).mpr fun z hz => ?_⟩
  have h := dist_triangle y x z
  rw [dist_comm y x] at h
  linarith [show Metric.infDist y A ≤ dist y z from Metric.infDist_le_dist_of_mem hz]

/-- Full one-step error for the cell-averaged forcing and a frozen kernel.
The row error is supplied by the midpoint estimate, including the zero-oscillation case. -/
theorem coupled_one_step {N : ℕ} (hN : 0 < N) (W : Fin N → Fin N → ℝ)
    {w : ℝ → ℝ → ℝ} {f x X a : L2} {κ M L A : ℝ} (u : ℝ)
    (hf : f ∈ box) (hx : RowResponse w f x) (hk : 0 ≤ κ)
    (hM : 0 ≤ M) (hL : 0 ≤ L) (hA : 0 ≤ A)
    (hw : ∀ s ∈ Icc (0 : ℝ) 1, ∀ t ∈ Icc (0 : ℝ) 1, |w s t| ≤ M)
    (hd : ∀ s ∈ Icc (0 : ℝ) 1, ∀ t ∈ Icc (0 : ℝ) 1,
      |w s t - W (cellIdx hN s) (cellIdx hN t)| ≤ L / (N : ℝ))
    (ha : ∀ s ∈ Icc (0 : ℝ) 1, ∀ t ∈ Icc (0 : ℝ) 1, |a s - a t| ≤ A * |s - t|)
    (hX : ∀ᵐ s ∂μ, X s = clamp 0 1 (κ * x s + a s + u)) :
    let v := fun i => (N : ℝ)⁻¹ * ∑ j, W i j * projN hN f j
    let y := fun i => clamp 0 1 (κ * v i + projN hN a i + u)
    ‖liftN hN y - X‖ ≤ (κ * L + A / Real.sqrt 12) / (N : ℝ) := by
  intro v y
  have hn : (0 : ℝ) < N := Nat.cast_pos.mpr hN
  have hf1 : ‖f‖ ≤ 1 := by
    rw [← QICNLean.L2PositiveWitness.norm_one]
    apply Lp.norm_le_norm_of_ae_le
    filter_upwards [(Lp.coeFn_nonneg f).mpr hf.1, (Lp.coeFn_le f one).mpr hf.2] with s hs ht
    rw [Real.norm_eq_abs, abs_of_nonneg hs, Real.norm_eq_abs]
    exact ht.trans (le_abs_self _)
  have hdiff : ‖x - liftN hN v‖ ≤ L / (N : ℝ) := by
    have h := coupled_response_estimate hM (by positivity : 0 ≤ L / (N : ℝ))
      hx (frozen_response hN W f) hw hd
    rw [sub_self, norm_zero, mul_zero, zero_add] at h
    exact h.trans (mul_le_of_le_one_right (by positivity) hf1)
  have hy : ∀ᵐ s ∂μ, liftN hN y s =
      clamp 0 1 (κ * liftN hN v s + liftN hN (projN hN a) s + u) := by
    filter_upwards [liftN_ae hN y, liftN_ae hN v, liftN_ae hN (projN hN a)] with s h₁ h₂ h₃
    rw [h₁, h₂, h₃]; rfl
  have hproj := lem_cell_average_error hN hA ha a Filter.EventuallyEq.rfl
  rw [norm_sub_rev] at hdiff
  refine (coupled_clamp_estimate hk u hy hX).trans ?_
  exact (add_le_add (mul_le_mul_of_nonneg_left hdiff hk) hproj).trans_eq (by ring)

end
end QICNLean.P0A.DiscreteBridge
