import QICNLeanV2.MultivariableStopPassivity
import QICNLeanV2.EmpiricalBernstein
import Mathlib.Algebra.BigOperators.Fin
import Mathlib.Algebra.BigOperators.Ring.Finset
import Mathlib.Algebra.Order.BigOperators.Group.Finset
import Mathlib.Analysis.InnerProductSpace.PiL2
import Mathlib.Analysis.Normed.Operator.Basic
import Mathlib.Analysis.Real.Sqrt
import Mathlib.Analysis.SpecialFunctions.ExpDeriv
import Mathlib.Analysis.SpecialFunctions.Log.Basic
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

# Passive opacity and homotopy

external_support_certified=false, external_holdout_used=false, human_review_signed=false
-/
namespace QICNLeanV2.PassiveOpacityAndHomotopy

open StopPassivity MultivariableStopPassivity Finset
open scoped RealInnerProductSpace
noncomputable section

open LureSmallGain (clamp stop_projection_nonexpansive)
open EmpiricalBernstein (radius)

variable {ι H : Type*} [NormedAddCommGroup H] [InnerProductSpace ℝ H]
variable {I : Finset ι} {α r : ι → ℝ} {c : ι → H}
variable {M K D : Op H} {x v f : ℕ → H} {m : ℕ → ι → ℝ}

private theorem scale_pos {a : ℝ} (ha : 0 ≤ a) (r m d : ℝ) :
    stopStep (a * r) (a * m) (a * d) = a * stopStep r m d := by
  unfold stopStep clamp
  rw [mul_min_of_nonneg _ _ ha, mul_max_of_nonneg _ _ ha, mul_neg, mul_add]

theorem stop_signed_scaling_gauge (lam : ℝ) {r : ℝ} (hr : 0 ≤ r) (m : ℝ) (c d : H) :
    coupledStopStep (|lam| * r) (lam * m) (lam • c) d = lam * coupledStopStep r m c d := by
  unfold coupledStopStep
  rw [real_inner_smul_left]
  rcases le_total 0 lam with h | h
  · rw [abs_of_nonneg h, scale_pos h]
  have he := scale_pos (neg_nonneg.mpr h) r (-m) (-⟪c, d⟫)
  rwa [neg_mul_neg, neg_mul_neg, stopStep_odd hr, neg_mul_neg, ← abs_of_nonpos h] at he

private theorem scaled_port (I : Finset ι) (α lam : ι → ℝ) (c : ι → H)
    (hl : ∀ i ∈ I, lam i ≠ 0) (m : ι → ℝ) :
    coupledBankPort I (fun i => α i / lam i ^ 2) (fun i => lam i • c i)
      (fun i => lam i * m i) = coupledBankPort I α c m := by
  apply sum_congr rfl
  intro i hi
  have := hl i hi
  rw [smul_smul]
  congr 1
  field_simp

theorem coupledBank_scaling_gauge_invariance (lam : ι → ℝ) (hr : ∀ i, 0 ≤ r i)
    (hl : ∀ i ∈ I, lam i ≠ (0 : ℝ)) (α m n : ι → ℝ) (c : ι → H) (d : H) :
    let a := fun i => α i / lam i ^ 2
    let b := fun i => |lam i| * r i
    let u := fun i => lam i • c i
    let S := fun p : ι → ℝ => fun i => lam i * p i
    coupledBankNext b (S m) u d = S (coupledBankNext r m c d) ∧
    coupledBankPort I a u (S m) = coupledBankPort I α c m ∧
    bankEnergy I a (S m) = bankEnergy I α m ∧
    plastic I a b u (S m) (S n) d = plastic I α r c m n d := by
  intro a b u S
  refine ⟨funext fun i => stop_signed_scaling_gauge _ (hr i) _ _ _,
    scaled_port I α lam c hl m, ?_, ?_⟩
  · apply sum_congr rfl
    intro i hi
    have := hl i hi
    unfold a S storage
    field_simp
  apply sum_congr rfl
  intro i hi
  have := hl i hi
  unfold a b u S
  rw [real_inner_smul_left, ← mul_add, ← mul_sub, abs_mul,
    ← sq_abs (lam i)]
  have hab := abs_ne_zero.mpr this
  field_simp

theorem mimoTraj_scaling_gauge_invariance (lam : ι → ℝ)
    (hl : ∀ i ∈ I, lam i ≠ 0) (hr : ∀ i, 0 ≤ r i)
    (h : mimoTraj I M K D α r c x v m f) :
    mimoTraj I M K D (fun i => α i / lam i ^ 2) (fun i => |lam i| * r i)
      (fun i => lam i • c i) x v (fun t i => lam i * m t i) f := by
  intro t
  obtain ⟨hx, hv, hm⟩ := h t
  refine ⟨hx, ?_, ?_⟩
  · rw [scaled_port I α lam c hl, hv]
  dsimp only
  rw [hm]
  exact funext fun i => (stop_signed_scaling_gauge _ (hr i) _ _ _).symm

structure IsOrthogonalOp (U : Op H) : Prop where
  inner_pres : ∀ u v, ⟪U u, U v⟫ = ⟪u, v⟫
  onto : Function.Surjective U

theorem isOrthogonalOp_norm_pres {U : Op H} (h : IsOrthogonalOp U) (z : H) :
    ‖U z‖ = ‖z‖ := by
  have he := h.inner_pres z z
  rw [real_inner_self_eq_norm_sq, real_inner_self_eq_norm_sq] at he
  exact le_antisymm (le_of_sq_le_sq he.le (norm_nonneg _))
    (le_of_sq_le_sq he.ge (norm_nonneg _))

theorem ballStop_orthogonal_equivariant {U : Op H} (h : IsOrthogonalOp U)
    (r : ℝ) (m d : H) : ballStopStep r (U m) (U d) = U (ballStopStep r m d) := by
  unfold ballStopStep ballProj
  rw [← map_add, isOrthogonalOp_norm_pres h, apply_ite U, map_smul]

theorem mimoTraj_orthogonal_gauge_invariance {U M' K' D' : Op H} (hu : IsOrthogonalOp U)
    (hM : ∀ u, M' (U u) = U (M u)) (hK : ∀ u, K' (U u) = U (K u))
    (hD : ∀ u, D' (U u) = U (D u)) (h : mimoTraj I M K D α r c x v m f) :
    mimoTraj I M' K' D' α r (U ∘ c) (U ∘ x) (U ∘ v) m (U ∘ f) := by
  have hm (u w : H) : mid (U u) (U w) = U (mid u w) := by rw [mid, mid, map_smul, map_add]
  intro t
  obtain ⟨hx, hv, hn⟩ := h t
  dsimp only [Function.comp_apply]
  refine ⟨by rw [← map_sub, hx, hm], ?_, ?_⟩
  · rw [← map_sub, hM, hv, hm, hK, ← map_sub U (x _), hD]
    simp [coupledBankPort, map_sum]
  rw [hn, ← map_sub]
  funext i
  rw [coupledBankNext, coupledBankNext, coupledStopStep, coupledStopStep,
    Function.comp_apply, hu.inner_pres]

theorem stop_splitting_exact_equivalence (a b r m n : ℝ) (c d : H) :
    let w := fun i : Bool => if i then a else b
    coupledBankPort univ w (fun _ => c) (fun _ => n) =
      coupledBankPort (univ : Finset Unit) (fun _ => a + b) (fun _ => c) (fun _ => n) ∧
    bankEnergy univ w (fun _ => n) =
      bankEnergy (univ : Finset Unit) (fun _ => a + b) (fun _ => n) ∧
    plastic univ w (fun _ => r) (fun _ => c) (fun _ => m) (fun _ => n) d =
      plastic (univ : Finset Unit) (fun _ => a + b) (fun _ => r) (fun _ => c)
        (fun _ => m) (fun _ => n) d := by
  simp [coupledBankPort, bankEnergy, plastic, add_mul, add_smul]

-- Inactive indices evolve too. Their signed relabeling need only intertwine the scalar update.
theorem mimoTraj_automorphism_memory_opacity (σ : ι ≃ ι) (s : ι → ℝ)
    (hi : ∀ i, i ∈ I ↔ σ i ∈ I) (hs : ∀ i ∈ I, s i ^ 2 = 1)
    (ha : ∀ i ∈ I, α i = α (σ i)) (hr : ∀ i ∈ I, 0 ≤ r i ∧ r i = r (σ i))
    (hc : ∀ i ∈ I, c i = s i • c (σ i))
    (hout : ∀ i ∉ I, ∀ p d, coupledStopStep (r i) (s i * p) (c i) d =
      s i * coupledStopStep (r (σ i)) p (c (σ i)) d)
    (h : mimoTraj I M K D α r c x v m f) :
    let n := fun t i => s i * m t (σ i)
    mimoTraj I M K D α r c x v n f ∧
      ∀ t, coupledBankPort I α c (n t) = coupledBankPort I α c (m t) ∧
        bankEnergy I α (n t) = bankEnergy I α (m t) := by
  intro n
  have port (t) : coupledBankPort I α c (n t) = coupledBankPort I α c (m t) := by
    apply sum_equiv σ hi
    intro i hmem
    unfold n
    rw [ha i hmem, hc i hmem, smul_smul]
    congr 1
    linear_combination α (σ i) * m t (σ i) * hs i hmem
  constructor
  · intro t
    obtain ⟨hx, hv, hm⟩ := h t
    refine ⟨hx, by rw [port, hv], ?_⟩
    funext i
    unfold n
    rw [hm, coupledBankNext, coupledBankNext]
    symm
    by_cases he : i ∈ I
    · obtain ⟨hr0, heq⟩ := hr i he
      have h1 : |s i| = 1 := by
        rw [← Real.sqrt_sq_eq_abs, hs i he, Real.sqrt_one]
      have hstep := stop_signed_scaling_gauge (s i) (heq ▸ hr0 : 0 ≤ r (σ i))
        (m t (σ i)) (c (σ i)) (x (t + 1) - x t)
      rw [heq, hc i he]
      rwa [h1, one_mul] at hstep
    exact hout i he _ _
  intro t
  refine ⟨port t, sum_equiv σ hi ?_⟩
  intro i he
  unfold n storage
  rw [ha i he, mul_pow, hs i he, one_mul]

theorem ce_m2_3_automorphism_opacity_witness (M K D : Op ℝ) :
    let a := fun _ : Bool => (1 : ℝ)
    let x := fun _ : ℕ => (0 : ℝ)
    let twin := fun i : Bool => if i then (1 : ℝ) / 2 else -1 / 2
    let m := fun _ : ℕ => twin
    let n := fun t i => m t (!i)
    m 0 true = 1 / 2 ∧ m 0 false = -1 / 2 ∧ n 0 ≠ m 0 ∧
    mimoTraj univ M K D a a a x x m x ∧ mimoTraj univ M K D a a a x x n x ∧
    ∀ t, coupledBankPort univ a a (n t) = coupledBankPort univ a a (m t) ∧
      bankEnergy univ a (n t) = bankEnergy univ a (m t) := by
  intro a x twin m n
  have h : mimoTraj univ M K D a a a x x m x := by
    intro t
    refine ⟨by simp [x, mid], ?_, ?_⟩
    · norm_num [x, mid, coupledBankPort, a, m, twin, Fintype.sum_bool]
    funext i
    cases i <;> norm_num [m, twin, x, a, coupledBankNext, coupledStopStep, stopStep, clamp]
  refine ⟨rfl, rfl, ?_, h, ?_⟩
  · intro he
    have := congrFun he true
    norm_num [n, m, twin] at this
  let σ : Bool ≃ Bool := ⟨Bool.not, Bool.not, Bool.not_not, Bool.not_not⟩
  have hi := mimoTraj_automorphism_memory_opacity σ (fun _ => 1)
    (by simp) (by simp) (by simp [a]) (by simp [a]) (by simp [a]) (by simp) h
  simpa [n, σ] using hi

/-! ## Underdetermined banks and elastic tubes -/

private theorem eliminate {k N : ℕ} (a : Fin k → Fin N → ℝ) (I : Finset (Fin N))
    (h : k < I.card) :
    ∃ d : Fin N → ℝ, (∃ i ∈ I, d i ≠ 0) ∧ ∀ j, ∑ i ∈ I, a j i * d i = 0 := by
  induction k generalizing I with
  | zero =>
    obtain ⟨i, hi⟩ := card_pos.mp h
    exact ⟨fun _ => 1, ⟨i, hi, one_ne_zero⟩, fun j => Fin.elim0 j⟩
  | succ k ih =>
    let l := Fin.last k
    by_cases hz : ∀ i ∈ I, a l i = 0
    · obtain ⟨d, hd, he⟩ := ih (fun j => a j.castSucc) I (by omega)
      refine ⟨d, hd, ?_⟩
      intro j
      refine Fin.lastCases ?_ he j
      exact sum_eq_zero fun i hi => by rw [hz i hi, zero_mul]
    push Not at hz
    obtain ⟨p, hp, hne⟩ := hz
    let J := I.erase p
    let b (j : Fin k) := a j.castSucc p / a l p
    have hj : k < J.card := by rw [show J = I.erase p from rfl, card_erase_of_mem hp]; omega
    obtain ⟨d, ⟨q, hq, hd⟩, he⟩ :=
      ih (fun j i => a j.castSucc i - b j * a l i) J hj
    let S (j) := ∑ i ∈ J, a j i * d i
    let u (i) := if i = p then -S l / a l p else d i
    have hu (i) (hi : i ∈ J) : u i = d i := if_neg (mem_erase.mp hi).1
    refine ⟨u, ⟨q, (mem_erase.mp hq).2, (hu q hq).symm ▸ hd⟩, ?_⟩
    intro j
    rw [← sum_erase_add I _ hp]
    have ht : ∑ i ∈ J, a j i * u i = S j :=
      sum_congr rfl fun i hi => by rw [hu i hi]
    rw [ht, show u p = -S l / a l p from if_pos rfl]
    induction j using Fin.lastCases with
    | last =>
      change S l + a l p * (-S l / a l p) = 0
      field_simp
      ring
    | cast j =>
      have hj' : S j.castSucc - b j * S l = 0 := by
        unfold S
        rw [mul_sum, ← sum_sub_distrib]
        refine Eq.trans (sum_congr rfl ?_) (he j)
        intro i _
        ring
      rw [sub_eq_zero.mp hj']
      unfold b
      ring

theorem homogeneous_underdetermined_has_nonzero_solution {k N : ℕ} (h : k < N)
    (a : Fin k → Fin N → ℝ) :
    ∃ d : Fin N → ℝ, d ≠ 0 ∧ ∀ j, ∑ i, a j i * d i = 0 := by
  obtain ⟨d, ⟨i, _, hd⟩, he⟩ := eliminate a univ (by simpa using h)
  exact ⟨d, fun h0 => hd (congrFun h0 i), he⟩

theorem overcomplete_bank_nontrivial_kernel {k N : ℕ} (h : k < N)
    (α : Fin N → ℝ) (c : Fin N → EuclideanSpace ℝ (Fin k)) :
    ∃ δ : Fin N → ℝ, δ ≠ 0 ∧ coupledBankPort univ α c δ = 0 := by
  obtain ⟨δ, hn, he⟩ := homogeneous_underdetermined_has_nonzero_solution h
    (fun j i => α i * c i j)
  refine ⟨δ, hn, ?_⟩
  apply PiLp.ext
  intro j
  unfold coupledBankPort
  rw [← PiLp.proj_apply (𝕜 := ℝ), map_sum, PiLp.zero_apply]
  refine Eq.trans (sum_congr rfl ?_) (he j)
  intro i _
  rw [map_smul, PiLp.proj_apply, smul_eq_mul, mul_right_comm]

def bankRollout (r : ι → ℝ) (c : ι → H) (p : ι → ℝ) (x : ℕ → H) : ℕ → ι → ℝ
  | 0 => p
  | t + 1 => coupledBankNext r (bankRollout r c p x t) c (delta x t)

private theorem clip_inside {z b : ℝ} (h : |z| ≤ b) : clamp (-b) b z = z := by
  rw [clamp, max_eq_right (abs_le.mp h).1, min_eq_right (abs_le.mp h).2]

private theorem elastic_formula {T : ℕ}
    (h : ∀ t, m (t + 1) = coupledBankNext r (m t) c (delta x t))
    (htube : ∀ t ≤ T, ∀ i ∈ I, |m 0 i + ⟪c i, x t - x 0⟫| ≤ r i)
    (t : ℕ) (ht : t ≤ T) (i : ι) (hi : i ∈ I) :
    m t i = m 0 i + ⟪c i, x t - x 0⟫ := by
  induction t with
  | zero => simp
  | succ t ih =>
    rw [h t, coupledBankNext, coupledStopStep, stopStep, ih (by omega), delta,
      add_assoc, ← inner_add_right, add_comm (x t - x 0), sub_add_sub_cancel]
    exact clip_inside (htube _ ht i hi)

theorem elastic_fiber_trajectory_invariance [DecidableEq ι] {n₀ : ι → ℝ} {T : ℕ}
    (h : mimoTraj I M K D α r c x v m f)
    (hp : coupledBankPort I α c (m 0) = coupledBankPort I α c n₀)
    (htube : ∀ t ≤ T, ∀ i ∈ I, |m 0 i + ⟪c i, x t - x 0⟫| ≤ r i ∧
      |n₀ i + ⟪c i, x t - x 0⟫| ≤ r i) :
    let n := bankRollout r c n₀ x
    (∀ t < T, mimoStep I M K D α r c (x t) (v t) (n t) (f t)
      (x (t + 1)) (v (t + 1)) (n (t + 1))) ∧
    ∀ t ≤ T, coupledBankPort I α c (m t) = coupledBankPort I α c (n t) ∧
      (∀ i ∈ I, m t i - n t i = m 0 i - n₀ i) ∧
      ∀ j ∈ I, coupledBankPort (I.erase j) α c (m t) - coupledBankPort (I.erase j) α c (n t) =
        coupledBankPort (I.erase j) α c (m 0) - coupledBankPort (I.erase j) α c n₀ := by
  intro n
  have sep (t) (ht : t ≤ T) (i) (hi : i ∈ I) : m t i - n t i = m 0 i - n₀ i := by
    have hn : ∀ j, n (j + 1) = coupledBankNext r (n j) c (delta x j) := fun _ => rfl
    have hm : ∀ j, m (j + 1) = coupledBankNext r (m j) c (delta x j) := fun j => (h j).2.2
    rw [elastic_formula hm (fun j hj a ha => (htube j hj a ha).1) t ht i hi,
      elastic_formula hn (fun j hj a ha => (htube j hj a ha).2) t ht i hi,
      add_sub_add_right_eq_sub]
    rfl
  have diff (t) (ht : t ≤ T) (J : Finset ι) (hj : J ⊆ I) :
      coupledBankPort J α c (m t) - coupledBankPort J α c (n t) =
      coupledBankPort J α c (m 0) - coupledBankPort J α c n₀ := by
    unfold coupledBankPort
    rw [← sum_sub_distrib, ← sum_sub_distrib]
    apply sum_congr rfl
    intro i hi
    rw [← sub_smul, ← sub_smul, ← mul_sub, ← mul_sub, sep t ht i (hj hi)]
  have port (t) (ht : t ≤ T) := sub_eq_zero.mp ((diff t ht I (Subset.refl _)).trans
    (sub_eq_zero.mpr hp))
  refine ⟨?_, fun t ht => ⟨port t ht, sep t ht, fun j _ => diff t ht _ (erase_subset _ _)⟩⟩
  intro t ht
  exact ⟨(h t).1, by rw [← port (t + 1) ht, (h t).2.1], rfl⟩

private theorem energy_nonneg (ha : ∀ i ∈ I, 0 ≤ α i) (p : ι → ℝ) :
    0 ≤ bankEnergy I α p :=
  sum_nonneg fun i hi => mul_nonneg (ha i hi) (div_nonneg (sq_nonneg _) (by norm_num))

omit [InnerProductSpace ℝ H] in
private theorem l2_square (z : ℕ → H) (T : ℕ) :
    l2 z T ^ 2 = ∑ t ∈ range T, ‖z t‖ ^ 2 :=
  Real.sq_sqrt (sum_nonneg fun _ _ => sq_nonneg _)

variable {κ γD ρ : ℝ}

private theorem relative_budget (hM : IsSymmetricOp M) (hK : IsSymmetricOp K)
    (hm : LowerBound M 0) (hk : LowerBound K κ) (hd : LowerBound D γD)
    (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i, |m 0 i| ≤ r i)
    (h : mimoTraj I M K D α r c x v m f) (hv : v 0 = 0)
    (heq : K (x 0) + coupledBankPort I α c (m 0) = 0) (T : ℕ) :
    κ / 2 * ‖x T - x 0‖ ^ 2 + γD * l2 (delta x) T ^ 2 ≤ l2 f T * l2 (delta x) T := by
  have fix : mimoStep I M K D α r c (x 0) 0 (m 0) 0 (x 0) 0 (m 0) := by
    refine ⟨by simp [mid], ?_, ?_⟩
    · have hmid : mid (x 0) (x 0) = x 0 := by
        rw [mid, ← two_smul ℝ, smul_smul, one_div, inv_mul_cancel₀ (by norm_num), one_smul]
      rw [hmid, sub_self, sub_self, map_zero, map_zero, sub_zero, ← sub_add_eq_sub_sub, heq,
        sub_zero]
    funext i
    rw [coupledBankNext, coupledStopStep, stopStep, sub_self, inner_zero_right, add_zero,
      clip_inside (hr i)]
  let E t := totalEnergy I α M K (x t - x 0) (v t) (m t - m 0)
  have h0 : E 0 = 0 := by simp [E, hv, totalEnergy, mechEnergy, bankEnergy, storage]
  have hT : κ / 2 * ‖x T - x 0‖ ^ 2 ≤ E T := by
    unfold E totalEnergy mechEnergy
    linarith [hm (v T), hk (x T - x 0), energy_nonneg ha (m T - m 0)]
  have step (t) : E (t + 1) - E t + γD * ‖delta x t‖ ^ 2 ≤ ‖f t‖ * ‖delta x t‖ := by
    have hb := mimo_coupled_incremental_passivity hM hK ha
      (fun i _ => (abs_nonneg _).trans (hr i)) (h t) fix
    have hrel : E (t + 1) - E t ≤ ⟪f t, delta x t⟫ - ⟪delta x t, D (delta x t)⟫ -
        bankEnergy I α (m (t + 1) - m 0 - (m t - m 0)) := by
      simpa only [E, delta, sub_self, sub_zero] using hb
    linarith only [hrel, hd (delta x t), real_inner_le_norm (f t) (delta x t),
      energy_nonneg ha (m (t + 1) - m 0 - (m t - m 0))]
  have hu := sum_le_sum (s := range T) (fun t _ => step t)
  rw [sum_add_distrib, sum_range_sub, h0, sub_zero, ← mul_sum, ← l2_square] at hu
  have hc := sum_mul_sq_le_sq_mul_sq (range T) (fun t => ‖f t‖) (fun t => ‖delta x t‖)
  rw [← l2_square, ← l2_square, ← mul_pow] at hc
  have hcs := le_of_sq_le_sq hc (mul_nonneg (Real.sqrt_nonneg _) (Real.sqrt_nonneg _))
  exact (add_le_add_left hT _).trans (hu.trans hcs)

theorem mimo_relative_displacement_bound_stiff (hM : IsSymmetricOp M) (hK : IsSymmetricOp K)
    (hm : LowerBound M 0) (hk : LowerBound K κ) (hd : LowerBound D γD)
    (hκ : 0 < κ) (hg : 0 < γD) (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i, |m 0 i| ≤ r i)
    (h : mimoTraj I M K D α r c x v m f) (hv : v 0 = 0)
    (heq : K (x 0) + coupledBankPort I α c (m 0) = 0) (T : ℕ) :
    ‖x T - x 0‖ ≤ l2 f T / Real.sqrt (2 * κ * γD) := by
  have hb := relative_budget hM hK hm hk hd ha hr h hv heq T
  apply (le_div_iff₀ (by positivity)).mpr
  apply le_of_sq_le_sq _ (show 0 ≤ l2 f T from Real.sqrt_nonneg _)
  rw [mul_pow, Real.sq_sqrt (by positivity)]
  linarith only [mul_le_mul_of_nonneg_left hb hg.le,
    sq_nonneg (l2 f T - 2 * γD * l2 (delta x) T)]

private theorem tube_from_slack {n₀ : ι → ℝ} {T : ℕ}
    (hsl : ∀ i ∈ I, max |m 0 i| |n₀ i| + ‖c i‖ * ρ ≤ r i)
    (hb : ∀ t ≤ T, ‖x t - x 0‖ ≤ ρ) :
    ∀ t ≤ T, ∀ i ∈ I, |m 0 i + ⟪c i, x t - x 0⟫| ≤ r i ∧
      |n₀ i + ⟪c i, x t - x 0⟫| ≤ r i := by
  intro t ht i hi
  have hu := (abs_real_inner_le_norm (c i) (x t - x 0)).trans
    (mul_le_mul_of_nonneg_left (hb t ht) (norm_nonneg _))
  exact ⟨(abs_add_le _ _).trans ((add_le_add (le_max_left _ _) hu).trans (hsl i hi)),
    (abs_add_le _ _).trans ((add_le_add (le_max_right _ _) hu).trans (hsl i hi))⟩

theorem closed_loop_energy_opacity_stiff {n₀ : ι → ℝ}
    (hM : IsSymmetricOp M) (hK : IsSymmetricOp K)
    (hm : LowerBound M 0) (hk : LowerBound K κ) (hd : LowerBound D γD)
    (hκ : 0 < κ) (hg : 0 < γD) (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i, |m 0 i| ≤ r i)
    (h : mimoTraj I M K D α r c x v m f) (hv : v 0 = 0)
    (heq : K (x 0) + coupledBankPort I α c (m 0) = 0)
    (hp : coupledBankPort I α c (m 0) = coupledBankPort I α c n₀)
    (hsl : ∀ i ∈ I, max |m 0 i| |n₀ i| + ‖c i‖ * ρ ≤ r i)
    (budget : ∀ T, l2 f T ≤ Real.sqrt (2 * κ * γD) * ρ) :
    ∃ n : ℕ → ι → ℝ, n 0 = n₀ ∧ mimoTraj I M K D α r c x v n f ∧
      ∀ t, coupledBankPort I α c (m t) = coupledBankPort I α c (n t) ∧
        ∀ i ∈ I, m t i - n t i = m 0 i - n₀ i := by
  classical
  have hb (t) : ‖x t - x 0‖ ≤ ρ := by
    refine (mimo_relative_displacement_bound_stiff hM hK hm hk hd hκ hg ha hr h hv heq t).trans ?_
    exact (div_le_iff₀ (by positivity)).mpr ((budget t).trans_eq (mul_comm _ _))
  have he (T : ℕ) := elastic_fiber_trajectory_invariance h hp
    (tube_from_slack (T := T) hsl (fun t _ => hb t))
  refine ⟨bankRollout r c n₀ x, rfl, fun t => (he (t + 1)).1 t (Nat.lt_succ_self _), ?_⟩
  intro t
  obtain ⟨hq, hs, _⟩ := (he t).2 t le_rfl
  exact ⟨hq, hs⟩

theorem mimo_relative_displacement_bound_integrator (hM : IsSymmetricOp M)
    (hm : LowerBound M 0) (hd : LowerBound D γD) (hg : 0 < γD)
    (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i, |m 0 i| ≤ r i)
    (h : mimoTraj I M 0 D α r c x v m f) (hv : v 0 = 0)
    (heq : coupledBankPort I α c (m 0) = 0) (T : ℕ) :
    ‖x T - x 0‖ ≤ Real.sqrt T * l2 f T / γD := by
  have hK : IsSymmetricOp (0 : Op H) := by intro u w; simp
  have hk : LowerBound (0 : Op H) 0 := by intro u; simp
  have hb := relative_budget hM hK hm hk hd ha hr h hv (by simp [heq]) T
  have hf : 0 ≤ l2 f T := Real.sqrt_nonneg _
  have hd' : γD * l2 (delta x) T ≤ l2 f T := by
    rcases (show 0 ≤ l2 (delta x) T from Real.sqrt_nonneg _).eq_or_lt with hz | hz
    · rw [← hz, mul_zero]
      exact hf
    exact le_of_mul_le_mul_right (by linarith only [hb]) hz
  have hc := sum_mul_sq_le_sq_mul_sq (range T) (fun _ => (1 : ℝ)) (fun t => ‖delta x t‖)
  have hcs : (∑ t ∈ range T, ‖delta x t‖) ^ 2 ≤ (Real.sqrt T * l2 (delta x) T) ^ 2 := by
    rw [mul_pow, Real.sq_sqrt (by positivity), l2_square]
    simpa using hc
  have ht : ∑ t ∈ range T, delta x t = x T - x 0 := sum_range_sub x T
  rw [← ht]
  refine (norm_sum_le _ _).trans ((le_of_sq_le_sq hcs
    (mul_nonneg (Real.sqrt_nonneg _) (Real.sqrt_nonneg _))).trans ?_)
  rw [mul_div_assoc]
  exact mul_le_mul_of_nonneg_left ((le_div_iff₀ hg).mpr
    ((mul_comm _ _).le.trans hd')) (Real.sqrt_nonneg _)

theorem closed_loop_energy_opacity_integrator {n₀ : ι → ℝ} {T : ℕ}
    (hM : IsSymmetricOp M) (hm : LowerBound M 0) (hd : LowerBound D γD) (hg : 0 < γD)
    (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i, |m 0 i| ≤ r i)
    (h : mimoTraj I M 0 D α r c x v m f) (hv : v 0 = 0)
    (heq : coupledBankPort I α c (m 0) = 0)
    (hp : coupledBankPort I α c (m 0) = coupledBankPort I α c n₀)
    (hsl : ∀ i ∈ I, max |m 0 i| |n₀ i| + ‖c i‖ * ρ ≤ r i)
    (budget : Real.sqrt T * l2 f T ≤ γD * ρ) :
    ∃ n : ℕ → ι → ℝ, n 0 = n₀ ∧ (∀ t < T, mimoStep I M 0 D α r c (x t) (v t) (n t) (f t)
      (x (t + 1)) (v (t + 1)) (n (t + 1))) ∧
      ∀ t ≤ T, coupledBankPort I α c (m t) = coupledBankPort I α c (n t) ∧
        ∀ i ∈ I, m t i - n t i = m 0 i - n₀ i := by
  classical
  have hb (t) (ht : t ≤ T) : ‖x t - x 0‖ ≤ ρ := by
    refine (mimo_relative_displacement_bound_integrator hM hm hd hg ha hr h hv heq t).trans ?_
    apply (div_le_iff₀ hg).mpr
    rw [mul_comm ρ]
    refine le_trans ?_ budget
    have hl : l2 f t ≤ l2 f T := Real.sqrt_le_sqrt
      (sum_le_sum_of_subset_of_nonneg (range_mono ht) fun _ _ _ => sq_nonneg _)
    exact mul_le_mul (Real.sqrt_le_sqrt (by exact_mod_cast ht)) hl
      (Real.sqrt_nonneg _) (Real.sqrt_nonneg _)
  obtain ⟨step, sep⟩ := elastic_fiber_trajectory_invariance h hp (tube_from_slack hsl hb)
  exact ⟨bankRollout r c n₀ x, rfl, step, fun t ht =>
    ⟨(sep t ht).1, (sep t ht).2.1⟩⟩

private theorem zero_port {T : ℕ}
    (htube : ∀ t ≤ T, ∀ i ∈ I, |⟪c i, x t - x 0⟫| ≤ r i)
    (α : ι → ℝ) (t) (ht : t ≤ T) :
    coupledBankPort I α c (bankRollout r c 0 x t) = gram I α c (x t - x 0) := by
  let n := bankRollout r c 0 x
  have hn : ∀ j, n (j + 1) = coupledBankNext r (n j) c (delta x j) := fun _ => rfl
  have hs : ∀ j ≤ T, ∀ i ∈ I, |n 0 i + ⟪c i, x j - x 0⟫| ≤ r i := by
    simpa [n, bankRollout] using htube
  apply sum_congr rfl
  intro i hi
  have he : n t i = ⟪c i, x t - x 0⟫ := by
    rw [elastic_formula hn hs t ht i hi, show n 0 i = 0 from rfl, zero_add]
  change (α i * n t i) • c i = _
  rw [he]

theorem sub_saturation_gram_degeneracy {ι' : Type*}
    {J : Finset ι'} {b s : ι' → ℝ} {u : ι' → H} {T : ℕ}
    (hg : ∀ z, gram I α c z = gram J b u z)
    (h₁ : ∀ t ≤ T, ∀ i ∈ I, |⟪c i, x t - x 0⟫| ≤ r i)
    (h₂ : ∀ t ≤ T, ∀ j ∈ J, |⟪u j, x t - x 0⟫| ≤ s j)
    (M K D : Op H) (v f : ℕ → H) :
    let p := bankRollout r c 0 x
    let q := bankRollout s u 0 x
    (∀ t ≤ T, coupledBankPort I α c (p t) = coupledBankPort J b u (q t)) ∧
    ∀ t < T, mimoStep I M K D α r c (x t) (v t) (p t) (f t)
        (x (t + 1)) (v (t + 1)) (p (t + 1)) ↔
      mimoStep J M K D b s u (x t) (v t) (q t) (f t)
        (x (t + 1)) (v (t + 1)) (q (t + 1)) := by
  intro p q
  have port (t) (ht : t ≤ T) : coupledBankPort I α c (p t) = coupledBankPort J b u (q t) :=
    (zero_port h₁ α t ht).trans ((hg _).trans (zero_port h₂ b t ht).symm)
  refine ⟨port, ?_⟩
  intro t ht
  rw [mimoStep, mimoStep, port (t + 1) ht]
  exact ⟨fun h => ⟨h.1, h.2.1, rfl⟩, fun h => ⟨h.1, h.2.1, rfl⟩⟩

/-! ## Smooth stops and the finite sample penalty -/

def softplus (a : ℝ) := Real.log (1 + Real.exp a)

def softclip (τ r v : ℝ) :=
  τ * (softplus ((v + r) / τ) - softplus ((v - r) / τ)) - r

theorem softplus_sub_max_bounds (a : ℝ) :
    max a 0 ≤ softplus a ∧ softplus a ≤ max a 0 + Real.log 2 := by
  unfold softplus
  constructor
  · apply Real.exp_le_exp.mp
    rw [Real.exp_log (by positivity)]
    rcases le_total 0 a with h | h
    · rw [max_eq_left h]
      linarith
    rw [max_eq_right h, Real.exp_zero]
    linarith [Real.exp_pos a]
  apply (Real.log_le_iff_le_exp (by positivity)).mpr
  rw [Real.exp_add, Real.exp_log (by norm_num)]
  linarith [Real.one_le_exp_iff.mpr (le_max_right a 0),
    Real.exp_le_exp.mpr (le_max_left a 0)]

theorem clamp_eq_max_sub_max {r : ℝ} (hr : 0 ≤ r) (v : ℝ) :
    clamp (-r) r v = max (v + r) 0 - max (v - r) 0 - r := by
  unfold clamp
  rcases le_total v (-r) with h | h
  · rw [max_eq_left h, min_eq_right (by linarith : -r ≤ r),
      max_eq_right (by linarith : v + r ≤ 0), max_eq_right (by linarith : v - r ≤ 0)]
    ring
  rw [max_eq_right h, max_eq_left (by linarith : 0 ≤ v + r)]
  rcases le_total v r with hv | hv
  · rw [min_eq_right hv, max_eq_right (sub_nonpos.mpr hv)]
    ring
  rw [min_eq_left hv, max_eq_left (sub_nonneg.mpr hv)]
  ring

theorem softclip_stop_gap {τ r : ℝ} (ht : 0 < τ) (hr : 0 ≤ r) (v : ℝ) :
    |softclip τ r v - clamp (-r) r v| ≤ τ * Real.log 2 := by
  have aux (z : ℝ) : max z 0 ≤ τ * softplus (z / τ) ∧
      τ * softplus (z / τ) ≤ max z 0 + τ * Real.log 2 := by
    obtain ⟨hl, hu⟩ := softplus_sub_max_bounds (z / τ)
    have hw := mul_le_mul_of_nonneg_left hl ht.le
    have hy := mul_le_mul_of_nonneg_left hu ht.le
    rw [mul_max_of_nonneg _ _ ht.le, mul_div_cancel₀ _ ht.ne', mul_zero] at hw
    rw [mul_add, mul_max_of_nonneg _ _ ht.le, mul_div_cancel₀ _ ht.ne', mul_zero] at hy
    exact ⟨hw, hy⟩
  rw [softclip, clamp_eq_max_sub_max hr]
  obtain ⟨hl, hu⟩ := aux (v + r)
  obtain ⟨hl', hu'⟩ := aux (v - r)
  exact abs_le.mpr ⟨by linarith, by linarith⟩

theorem softclip_abs_le {τ r : ℝ} (ht : 0 < τ) (hr : 0 ≤ r) (v : ℝ) :
    |softclip τ r v| ≤ r := by
  let a := (v + r) / τ
  let b := (v - r) / τ
  have hab : b ≤ a := div_le_div_of_nonneg_right (by linarith) ht.le
  have hl : softplus b ≤ softplus a :=
    Real.log_le_log (by positivity) (add_le_add_right (Real.exp_le_exp.mpr hab) 1)
  have hu : softplus a ≤ (a - b) + softplus b := by
    apply (Real.log_le_iff_le_exp (by positivity)).mpr
    rw [Real.exp_add, softplus, Real.exp_log (by positivity), mul_add, mul_one,
      ← Real.exp_add, sub_add_cancel]
    exact add_le_add_left (Real.one_le_exp_iff.mpr (sub_nonneg.mpr hab)) _
  have he : τ * (a - b) = 2 * r := by unfold a b; field_simp; ring
  change |τ * (softplus a - softplus b) - r| ≤ r
  exact abs_le.mpr ⟨by linarith [mul_le_mul_of_nonneg_left hl ht.le],
    by linarith [mul_le_mul_of_nonneg_left hu ht.le]⟩

theorem homotopy_step_error {τ r a p Pmax u : ℝ} (ht : 0 < τ) (hr : 0 ≤ r)
    (ha : a ≤ 1) (hp : |p| ≤ Pmax) (hu : |u| ≤ r) (v d : ℝ) :
    |softclip τ r (a * u + d + p) - stopStep r v d| ≤
      |u - v| + ((1 - a) * r + Pmax + τ * Real.log 2) := by
  have hpert : |a * u + d + p - (v + d)| ≤ |u - v| + ((1 - a) * r + Pmax) := by
    rw [show a * u + d + p - (v + d) = u - v + (-(1 - a) * u + p) by ring]
    refine (abs_add_le _ _).trans (add_le_add_right ((abs_add_le _ _).trans ?_) _)
    rw [abs_mul, abs_neg, abs_of_nonneg (sub_nonneg.mpr ha)]
    exact add_le_add (mul_le_mul_of_nonneg_left hu (sub_nonneg.mpr ha)) hp
  let z := a * u + d + p
  unfold stopStep
  refine (abs_sub_le _ (clamp (-r) r z) _).trans ?_
  have hstop := (stop_projection_nonexpansive r z (v + d)).trans hpert
  linarith only [softclip_stop_gap ht hr z, hstop]

theorem homotopy_trajectory_linear_bound {τ r a Pmax : ℝ} {u v d p : ℕ → ℝ}
    (ht : 0 < τ) (ha : a ≤ 1) (h0 : |u 0| ≤ r) (hi : u 0 = v 0)
    (hp : ∀ t, |p t| ≤ Pmax)
    (hu : ∀ t, u (t + 1) = softclip τ r (a * u t + d t + p t))
    (hv : ∀ t, v (t + 1) = stopStep r (v t) (d t)) (T : ℕ) :
    |u T - v T| ≤ T * ((1 - a) * r + Pmax + τ * Real.log 2) := by
  have hr := (abs_nonneg _).trans h0
  have mem (t) : |u t| ≤ r := by
    cases t with
    | zero => exact h0
    | succ t => rw [hu]; exact softclip_abs_le ht hr _
  induction T with
  | zero => simp [hi]
  | succ t ih =>
    rw [hu, hv, Nat.cast_succ, add_mul, one_mul]
    exact (homotopy_step_error ht hr ha (hp t) (mem t) _ _).trans (add_le_add_left ih _)

theorem eb_zero_variance_floor (V w n k : ℝ) :
    7 * w * k / (3 * (n - 1)) ≤ radius V w n k :=
  le_add_of_nonneg_left (Real.sqrt_nonneg _)

theorem eb_sample_complexity_lower_bound {V w n k g : ℝ}
    (hV : 0 ≤ V) (hw : 0 ≤ w) (hn : 1 < n) (hk : 0 ≤ k)
    (h : radius V w n k < g) :
    1 + 7 * w * k / (3 * g) < n ∧ 2 * V * k / g ^ 2 + 7 * w * k / (3 * g) < n := by
  let u := Real.sqrt (2 * V * k / n)
  let p := 7 * w * k / (3 * (n - 1))
  have h1 : 0 < n - 1 := sub_pos.mpr hn
  have h0 : 0 < n := by linarith
  have hu : 0 ≤ u := Real.sqrt_nonneg _
  have hp : 0 ≤ p := by unfold p; positivity
  change u + p < g at h
  have hg : 0 < g := by linarith
  have e : p * (3 * (n - 1)) = 7 * w * k := div_mul_cancel₀ _ (by positivity)
  constructor
  · rw [add_comm, ← lt_sub_iff_add_lt, div_lt_iff₀ (by positivity)]
    linarith only [e, mul_lt_mul_of_pos_right (show p < g by linarith) h1]
  have sq : u ^ 2 * n = 2 * V * k := by
    unfold u
    rw [Real.sq_sqrt (by positivity), div_mul_cancel₀ _ h0.ne']
  have hsum : u ^ 2 + p * g < g ^ 2 := by
    nlinarith only [mul_lt_mul_of_pos_right h hg,
      mul_le_mul_of_nonneg_left (show u ≤ g by linarith) hu]
  apply (mul_lt_mul_iff_left₀ (show 0 < g ^ 2 by positivity)).mp
  rw [add_mul, div_mul_cancel₀ _ (by positivity)]
  have eq : 7 * w * k / (3 * g) * g ^ 2 = 7 * w * k * g / 3 := by field_simp
  rw [eq]
  linarith only [sq, mul_lt_mul_of_pos_right hsum h0, congrArg (· * g) e, mul_nonneg hp hg.le]

theorem homotopy_eb_uncertifiability {τ r a Pmax L V w n k : ℝ} {u v d p : ℕ → ℝ}
    (ht : 0 < τ) (ha : a ≤ 1) (h0 : |u 0| ≤ r) (hi : u 0 = v 0)
    (hp : ∀ t, |p t| ≤ Pmax)
    (hu : ∀ t, u (t + 1) = softclip τ r (a * u t + d t + p t))
    (hv : ∀ t, v (t + 1) = stopStep r (v t) (d t))
    (score : ℝ → ℝ) (hL : 0 ≤ L) (lip : ∀ x y, |score x - score y| ≤ L * |x - y|)
    (T : ℕ) (budget : L * (T * ((1 - a) * r + Pmax + τ * Real.log 2)) ≤
      7 * w * k / (3 * (n - 1))) :
    |score (u T) - score (v T)| - radius V w n k ≤ 0 := by
  have hb := homotopy_trajectory_linear_bound ht ha h0 hi hp hu hv T
  exact sub_nonpos.mpr ((lip _ _).trans ((mul_le_mul_of_nonneg_left hb hL).trans
    (budget.trans (eb_zero_variance_floor _ _ _ _))))

/-! ## Exact witnesses for saturation and intervention -/

private theorem two_ports (a d : ℝ) :
    let u := fun _ : Bool => (1 : ℝ)
    let p := fun i : Bool => if i then a else -a
    let z := coupledBankNext u p u d
    coupledBankPort univ u u z =
        clamp (-1) 1 (a + d) + clamp (-1) 1 (-a + d) ∧
      coupledBankPort (univ.erase true) u u z = clamp (-1) 1 (-a + d) := by
  simp [coupledBankPort, coupledBankNext, coupledStopStep, stopStep]

private theorem inside (a d : ℝ) (h : |d| + |a| ≤ 1) :
    let u := fun _ : Bool => (1 : ℝ)
    let p := fun i : Bool => if i then a else -a
    let z := coupledBankNext u p u d
    coupledBankPort univ u u z = 2 * d ∧ coupledBankPort (univ.erase true) u u z = d - a := by
  intro u p z
  obtain ⟨hp, hl⟩ := two_ports a d
  have h₁ := clip_inside ((abs_add_le a d).trans ((add_comm _ _).le.trans h))
  have h₂ := clip_inside (b := 1) ((abs_add_le (-a) d).trans (by rwa [abs_neg, add_comm]))
  rw [hp, hl, h₁, h₂]
  constructor <;> ring

theorem ce_m2_3_sharp_slack_breakage_witness :
    let u := fun _ : Bool => (1 : ℝ)
    let q := fun a d : ℝ => coupledBankPort univ u u
      (coupledBankNext u (fun i => if i then a else -a) u d)
    (∀ d, |d| ≤ 3 / 5 → q (2 / 5) d = q 0 d) ∧
      ∀ ε, 0 < ε → ε ≤ 2 / 5 → q 0 (3 / 5 + ε) - q (2 / 5) (3 / 5 + ε) = ε := by
  intro u q
  constructor
  · intro d hd
    exact (inside (2 / 5) d (by rw [abs_of_pos (by norm_num : (0 : ℝ) < 2 / 5)]
                                linarith)).1.trans
      (inside 0 d (by rw [abs_zero]; linarith)).1.symm
  intro ε he hu
  let d := 3 / 5 + ε
  have hd : |d| + |(0 : ℝ)| ≤ 1 := by
    rw [abs_zero, abs_of_pos (by unfold d; positivity)]
    unfold d
    linarith
  have h₁ : clamp (-1) 1 (2 / 5 + d) = 1 := by
    unfold d clamp
    exact min_eq_left (le_trans (by linarith) (le_max_right _ _))
  have h₂ : |- (2 / 5) + d| ≤ 1 := by unfold d; exact abs_le.mpr ⟨by linarith, by linarith⟩
  change q 0 d - q (2 / 5) d = ε
  rw [show q 0 d = 2 * d from (inside 0 d hd).1,
    show q (2 / 5) d = _ from (two_ports (2 / 5) d).1, h₁, clip_inside h₂]
  unfold d
  ring

theorem ce_m2_4_gram_degeneracy_N2_vs_N3_witness :
    let a := fun _ : Fin 2 => (3 : ℝ) / 2
    let b := fun _ : Fin 3 => (1 : ℝ)
    let C := ![pair 1 0, pair 0 1]
    let D := ![pair 1 0, pair (-1 / 2) (Real.sqrt 3 / 2), pair (-1 / 2) (-Real.sqrt 3 / 2)]
    let d := pair 2 0
    let q := coupledBankPort univ a C (coupledBankNext (fun _ => 1) 0 C d)
    let z := coupledBankPort univ b D (coupledBankNext b 0 D d)
    (∀ u, gram univ a C u = (3 / 2 : ℝ) • u ∧ gram univ b D u = (3 / 2 : ℝ) • u) ∧
      q 0 = 3 / 2 ∧ z 0 = 2 ∧ q 0 ≠ z 0 := by
  intro a b C D d q z
  have h₀ : D 0 = pair 1 0 := rfl
  have h₁ : D 1 = pair (-1 / 2) (Real.sqrt 3 / 2) := rfl
  have h₂ : D 2 = pair (-1 / 2) (-Real.sqrt 3 / 2) := rfl
  constructor
  · intro u
    constructor
    · apply PiLp.ext
      intro i
      fin_cases i <;> norm_num [gram, coupledBankPort, a, C, PiLp.inner_apply,
        Fin.sum_univ_two, pair]
    apply PiLp.ext
    intro i
    fin_cases i <;> norm_num [gram, coupledBankPort, b, h₀, h₁, h₂, PiLp.inner_apply,
      Fin.sum_univ_three, Fin.sum_univ_two, pair]
    · ring
    linear_combination (u 1 / 2) * Real.sq_sqrt (by norm_num : (0 : ℝ) ≤ 3)
  norm_num [q, z, coupledBankPort, coupledBankNext, coupledStopStep, stopStep,
    clamp, PiLp.inner_apply, Fin.sum_univ_three, Fin.sum_univ_two, pair, a, b, C, h₀, h₁, h₂, d]

theorem ce_m2_6_observational_vs_lesion_divergence :
    let u := fun _ : Bool => (1 : ℝ)
    let q := fun (J : Finset Bool) (a d : ℝ) => coupledBankPort J u u
      (coupledBankNext u (fun i => if i then a else -a) u d)
    ∀ d, |d| ≤ 1 / 2 → q univ (1 / 2) d = q univ 0 d ∧
      q (univ.erase true) 0 d - q (univ.erase true) (1 / 2) d = 1 / 2 := by
  intro u q d hd
  have h : |d| + |(1 : ℝ) / 2| ≤ 1 := by
    rw [abs_of_pos (by norm_num : (0 : ℝ) < 1 / 2)]
    linarith
  obtain ⟨hp, hl⟩ := inside (1 / 2) d h
  obtain ⟨hp', hl'⟩ := inside 0 d (by rw [abs_zero]; linarith)
  exact ⟨hp.trans hp'.symm, by unfold q u; rw [hl, hl']; ring⟩

theorem ce_m2_6_control_boundary_nonidentifiability (x₀ : ℝ) :
    let stepClosed := fun x : ℝ => x / 2 + (-x / 4)
    let uOracle := fun t : ℕ => -x₀ / 4 ^ (t + 1)
    let trajOpen := fun z : ℝ => Nat.rec (motive := fun _ => ℝ) z
      (fun t y => y / 2 + uOracle t)
    (∀ t, stepClosed^[t] x₀ = trajOpen x₀ t) ∧
      stepClosed (x₀ + 1) ≠ trajOpen (x₀ + 1) 1 := by
  intro stepClosed uOracle trajOpen
  have e (t : ℕ) : stepClosed^[t] x₀ = x₀ / 4 ^ t ∧ trajOpen x₀ t = x₀ / 4 ^ t := by
    induction t with
    | zero => simp [trajOpen]
    | succ t ih =>
      have ho : trajOpen x₀ (t + 1) = trajOpen x₀ t / 2 + uOracle t := rfl
      rw [Function.iterate_succ_apply', ho, ih.1, ih.2]
      unfold stepClosed uOracle
      rw [pow_succ]
      constructor <;> ring
  refine ⟨fun t => (e t).1.trans (e t).2.symm, ?_⟩
  change (x₀ + 1) / 2 + (-(x₀ + 1) / 4) ≠ (x₀ + 1) / 2 + (-x₀ / 4 ^ (0 + 1 : ℕ))
  linarith

end
end QICNLeanV2.PassiveOpacityAndHomotopy
