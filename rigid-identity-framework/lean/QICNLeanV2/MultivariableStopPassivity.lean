/-
Copyright (c) 2019 Zhouhang Zhou (Mathlib projection theorem). All rights reserved.
Released under Apache 2.0 license as described in the file LICENSE.
Authors: Zhouhang Zhou, Frédéric Dupuis, Heather Macbeth
-/
-- The notice above is for Mathlib.Analysis.InnerProductSpace.Projection.Minimal
-- (Mathlib LICENSE). QICN code below is copyright (c) 2026 QICN-FRAMEWORK (MIT LICENSE).

import QICNLeanV2.PureIntegratorStopPassivity
import Mathlib.Analysis.InnerProductSpace.PiL2
import Mathlib.Analysis.InnerProductSpace.Projection.Basic
import Mathlib.Topology.MetricSpace.Contracting
import Mathlib.Tactic.Abel
import Mathlib.Tactic.FinCases

/-!
# Passive multivariable stops on a real Hilbert space

A scalar bank observes and actuates along the same directions. Ball stops instead
store a vector. In both cases the port is evaluated at the new memory.
-/
namespace QICNLeanV2.MultivariableStopPassivity

open StopPassivity Finset Filter
open scoped RealInnerProductSpace Topology
noncomputable section
variable {ι H : Type*} [NormedAddCommGroup H] [InnerProductSpace ℝ H]
variable {I : Finset ι} {α r m n : ι → ℝ} {c : ι → H} {d e : H}

def coupledStopStep (r m : ℝ) (c d : H) := stopStep r m ⟪c, d⟫

def coupledBankPort (I : Finset ι) (α : ι → ℝ) (c : ι → H) (m : ι → ℝ) :=
  ∑ i ∈ I, (α i * m i) • c i

def coupledBankNext (r m : ι → ℝ) (c : ι → H) (d : H) (i : ι) :=
  coupledStopStep (r i) (m i) (c i) d

theorem scalar_stop_exact_dissipation {r : ℝ} (hr : 0 ≤ r) (m d : ℝ) :
    let s := stopStep r m d
    s * d - (storage s - storage m) = storage (s - m) + r * |m + d - s| :=
  PureIntegratorStopPassivity.stop_exact_dissipation hr m d

private theorem port_inner (I : Finset ι) (α m : ι → ℝ) (c : ι → H) (d : H) :
    ⟪coupledBankPort I α c m, d⟫ = ∑ i ∈ I, α i * m i * ⟪c i, d⟫ := by
  simp only [coupledBankPort, sum_inner, real_inner_smul_left]

private theorem port_sub (I : Finset ι) (α m n : ι → ℝ) (c : ι → H) :
    coupledBankPort I α c (m - n) = coupledBankPort I α c m - coupledBankPort I α c n := by
  simp only [coupledBankPort, Pi.sub_apply, mul_sub, sub_smul, sum_sub_distrib]

def plastic (I : Finset ι) (α r : ι → ℝ) (c : ι → H) (m n : ι → ℝ) (d : H) :=
  ∑ i ∈ I, α i * r i * |m i + ⟪c i, d⟫ - n i|

theorem coupledBank_exact_dissipation (α : ι → ℝ) (hr : ∀ i ∈ I, 0 ≤ r i)
    (m : ι → ℝ) (c : ι → H) (d : H) :
    let s := coupledBankNext r m c d
    ⟪coupledBankPort I α c s, d⟫ - (bankEnergy I α s - bankEnergy I α m) =
      bankEnergy I α (s - m) + plastic I α r c m s d := by
  intro s
  rw [port_inner, bankEnergy, bankEnergy, bankEnergy, plastic, ← sum_sub_distrib,
    ← sum_sub_distrib, ← sum_add_distrib]
  apply sum_congr rfl
  intro i hi
  have h := scalar_stop_exact_dissipation (hr i hi) (m i) ⟪c i, d⟫
  dsimp only at h
  simp only [s, Pi.sub_apply, coupledBankNext, coupledStopStep]
  linear_combination α i * h

private theorem bank_pos (ha : ∀ i ∈ I, 0 ≤ α i) (m : ι → ℝ) :
    0 ≤ bankEnergy I α m :=
  sum_nonneg fun i hi => mul_nonneg (ha i hi) (by unfold storage; positivity)

private theorem plastic_pos (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i ∈ I, 0 ≤ r i)
    (m n : ι → ℝ) (c : ι → H) (d : H) : 0 ≤ plastic I α r c m n d :=
  sum_nonneg fun i hi => mul_nonneg (mul_nonneg (ha i hi) (hr i hi)) (abs_nonneg _)

theorem coupledBank_storage (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i ∈ I, 0 ≤ r i)
    (m : ι → ℝ) (c : ι → H) (d : H) :
    let s := coupledBankNext r m c d
    bankEnergy I α s - bankEnergy I α m + bankEnergy I α (s - m) ≤
      ⟪coupledBankPort I α c s, d⟫ := by
  intro s
  have hb := coupledBank_exact_dissipation α hr m c d
  change ⟪coupledBankPort I α c s, d⟫ - _ = _ at hb
  linarith [plastic_pos ha hr m s c d]

theorem coupledBank_incremental_storage (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i ∈ I, 0 ≤ r i)
    (m n : ι → ℝ) (c : ι → H) (d e : H) :
    let u := coupledBankNext r m c d - coupledBankNext r n c e
    bankEnergy I α u - bankEnergy I α (m - n) + bankEnergy I α (u - (m - n)) ≤
      ⟪coupledBankPort I α c u, d - e⟫ := by
  intro u
  rw [port_inner, bankEnergy, bankEnergy, bankEnergy, ← sum_sub_distrib, ← sum_add_distrib]
  apply sum_le_sum
  intro i hi
  simp only [u, coupledBankNext, coupledStopStep, Pi.sub_apply, inner_sub_right, mul_assoc]
  rw [← mul_sub, ← mul_add]
  exact mul_le_mul_of_nonneg_left (stop_incremental_storage (hr i hi)) (ha i hi)

def vecEnergy (x : H) := ‖x‖ ^ 2 / 2

private theorem vec_balance (m d s : H) :
    ⟪s, d⟫ - (vecEnergy s - vecEnergy m) =
      vecEnergy (s - m) + ⟪m + d - s, s⟫ := by
  simp only [vecEnergy, norm_sub_sq_real, inner_sub_left, inner_add_left,
    real_inner_self_eq_norm_sq, real_inner_comm m s, real_inner_comm d s]
  ring

private theorem variational_pair {x y p q : H} (hp : ⟪x - p, q - p⟫ ≤ 0)
    (hq : ⟪y - q, p - q⟫ ≤ 0) : 0 ≤ ⟪x - y - (p - q), p - q⟫ := by
  rw [← neg_sub p q, inner_neg_right] at hp
  rw [show x - y - (p - q) = x - p - (y - q) by abel, inner_sub_left]
  linarith

private theorem incremental {x y d e p q : H} (hp : ⟪x + d - p, q - p⟫ ≤ 0)
    (hq : ⟪y + e - q, p - q⟫ ≤ 0) :
    vecEnergy (p - q) - vecEnergy (x - y) + vecEnergy (p - q - (x - y)) ≤
      ⟪p - q, d - e⟫ := by
  have h := variational_pair hp hq
  rw [show x + d - (y + e) = x - y + (d - e) by abel] at h
  linarith [vec_balance (x - y) (d - e) (p - q)]

section Convex
variable [CompleteSpace H] {K : Set H}

def vecConvexProj (K : Set H) (hne : K.Nonempty) (hc : IsClosed K)
    (hv : Convex ℝ K) (x : H) :=
  Classical.choose (exists_norm_eq_iInf_of_complete_convex hne hc.isComplete hv x)

theorem vecConvexProj_spec (hne : K.Nonempty) (hc : IsClosed K) (hv : Convex ℝ K) (x : H) :
    let p := vecConvexProj K hne hc hv x
    p ∈ K ∧ ∀ y ∈ K, ⟪x - p, y - p⟫ ≤ 0 := by
  have h := Classical.choose_spec (exists_norm_eq_iInf_of_complete_convex hne hc.isComplete hv x)
  exact ⟨h.1, (norm_eq_iInf_iff_real_inner_le_zero hv h.1).mp h.2⟩

theorem convexStop_storage (h0 : (0 : H) ∈ K) (hc : IsClosed K) (hv : Convex ℝ K)
    (m d : H) :
    let s := vecConvexProj K ⟨0, h0⟩ hc hv (m + d)
    vecEnergy s - vecEnergy m + vecEnergy (s - m) ≤ ⟪s, d⟫ := by
  intro s
  have h : ⟪m + d - s, 0 - s⟫ ≤ 0 := (vecConvexProj_spec ⟨0, h0⟩ hc hv (m + d)).2 0 h0
  rw [zero_sub, inner_neg_right] at h
  linarith [vec_balance m d s]

theorem convexStop_incremental_storage (hne : K.Nonempty) (hc : IsClosed K)
    (hv : Convex ℝ K) (m n d e : H) :
    let p := vecConvexProj K hne hc hv (m + d)
    let q := vecConvexProj K hne hc hv (n + e)
    vecEnergy (p - q) - vecEnergy (m - n) + vecEnergy (p - q - (m - n)) ≤
      ⟪p - q, d - e⟫ := by
  have hp := vecConvexProj_spec hne hc hv (m + d)
  have hq := vecConvexProj_spec hne hc hv (n + e)
  exact incremental (hp.2 _ hq.1) (hq.2 _ hp.1)

end Convex

def ballProj (r : ℝ) (z : H) := if ‖z‖ ≤ r then z else (r / ‖z‖) • z

def ballStopStep (r : ℝ) (m d : H) := ballProj r (m + d)

section Ball
variable {r : ℝ}

theorem ballProj_mem (hr : 0 ≤ r) (z : H) : ‖ballProj r z‖ ≤ r := by
  unfold ballProj
  split
  · assumption
  · rename_i h
    have hz := hr.trans_lt (lt_of_not_ge h)
    rw [norm_smul, Real.norm_eq_abs, abs_of_nonneg (by positivity), div_mul_cancel₀ _ hz.ne']

theorem ballProj_residual (hr : 0 ≤ r) (z : H) :
    ⟪z - ballProj r z, ballProj r z⟫ = r * ‖z - ballProj r z‖ := by
  unfold ballProj
  split
  · simp
  · rename_i h
    have hz := hr.trans_lt (lt_of_not_ge h)
    have hle : r / ‖z‖ ≤ 1 := (div_le_one hz).mpr (lt_of_not_ge h).le
    rw [show z - (r / ‖z‖) • z = (1 - r / ‖z‖) • z by rw [sub_smul, one_smul],
      real_inner_smul_left, real_inner_smul_right, real_inner_self_eq_norm_sq,
      norm_smul, Real.norm_eq_abs, abs_of_nonneg (sub_nonneg.mpr hle)]
    field_simp

theorem ballProj_variational (hr : 0 ≤ r) (z y : H) (hy : ‖y‖ ≤ r) :
    ⟪z - ballProj r z, y - ballProj r z⟫ ≤ 0 := by
  rw [inner_sub_right, ballProj_residual hr, sub_nonpos, mul_comm]
  exact (real_inner_le_norm _ _).trans (mul_le_mul_of_nonneg_left hy (norm_nonneg _))

private theorem ball_firm (hr : 0 ≤ r) (x y : H) :
    ‖ballProj r x - ballProj r y‖ ^ 2 ≤ ⟪ballProj r x - ballProj r y, x - y⟫ := by
  have h := variational_pair (ballProj_variational hr x _ (ballProj_mem hr y))
    (ballProj_variational hr y _ (ballProj_mem hr x))
  rw [inner_sub_left, real_inner_self_eq_norm_sq, real_inner_comm _ (x - y)] at h
  exact sub_nonneg.mp h

private theorem norm_cancel {a b : ℝ} (ha : 0 ≤ a) (hb : 0 ≤ b)
    (h : a ^ 2 ≤ b * a) : a ≤ b := by
  rcases ha.eq_or_lt with hz | hp
  · exact hz.symm.le.trans hb
  · exact le_of_mul_le_mul_right (by simpa [sq] using h) hp

theorem ballProj_nonexpansive (hr : 0 ≤ r) (x y : H) :
    ‖ballProj r x - ballProj r y‖ ≤ ‖x - y‖ :=
  norm_cancel (norm_nonneg _) (norm_nonneg _) ((ball_firm hr x y).trans
    ((real_inner_le_norm _ _).trans_eq (mul_comm _ _)))

theorem ballStop_exact_dissipation (hr : 0 ≤ r) (m d : H) :
    let s := ballStopStep r m d
    ⟪s, d⟫ - (vecEnergy s - vecEnergy m) = vecEnergy (s - m) + r * ‖m + d - s‖ :=
  (vec_balance m d _).trans (congrArg (_ + ·) (ballProj_residual hr (m + d)))

theorem ballStop_storage (hr : 0 ≤ r) (m d : H) :
    let s := ballStopStep r m d
    vecEnergy s - vecEnergy m + vecEnergy (s - m) ≤ ⟪s, d⟫ := by
  have h := ballStop_exact_dissipation hr m d
  dsimp only at *
  linarith [mul_nonneg hr (norm_nonneg (m + d - ballStopStep r m d))]

theorem ballStop_incremental_storage (hr : 0 ≤ r) (m n d e : H) :
    let p := ballStopStep r m d
    let q := ballStopStep r n e
    vecEnergy (p - q) - vecEnergy (m - n) + vecEnergy (p - q - (m - n)) ≤
      ⟪p - q, d - e⟫ :=
  incremental (ballProj_variational hr _ _ (ballProj_mem hr _))
    (ballProj_variational hr _ _ (ballProj_mem hr _))

end Ball

def ballBankNext (r : ι → ℝ) (m : ι → H) (d : H) (i : ι) := ballStopStep (r i) (m i) d

def ballBankPort (I : Finset ι) (α : ι → ℝ) (m : ι → H) := ∑ i ∈ I, α i • m i

def ballBankEnergy (I : Finset ι) (α : ι → ℝ) (m : ι → H) := ∑ i ∈ I, α i * vecEnergy (m i)

theorem ballBank_exact_dissipation (α : ι → ℝ) (hr : ∀ i ∈ I, 0 ≤ r i) (m : ι → H) (d : H) :
    let s := ballBankNext r m d
    ⟪ballBankPort I α s, d⟫ - (ballBankEnergy I α s - ballBankEnergy I α m) =
      ballBankEnergy I α (s - m) + ∑ i ∈ I, α i * r i * ‖m i + d - s i‖ := by
  intro s
  simp only [ballBankPort, sum_inner, real_inner_smul_left, ballBankEnergy,
    ← sum_sub_distrib, ← sum_add_distrib]
  apply sum_congr rfl
  intro i hi
  rw [Pi.sub_apply, ← mul_sub, ← mul_sub, mul_assoc, ← mul_add]
  exact congrArg (α i * ·) (ballStop_exact_dissipation (hr i hi) (m i) d)

theorem ballBank_incremental_storage (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i ∈ I, 0 ≤ r i)
    (m n : ι → H) (d e : H) :
    let u := ballBankNext r m d - ballBankNext r n e
    ballBankEnergy I α u - ballBankEnergy I α (m - n) + ballBankEnergy I α (u - (m - n)) ≤
      ⟪ballBankPort I α u, d - e⟫ := by
  intro u
  simp only [ballBankPort, sum_inner, real_inner_smul_left, ballBankEnergy,
    ← sum_sub_distrib, ← sum_add_distrib]
  apply sum_le_sum
  intro i hi
  rw [← mul_sub, ← mul_add]
  exact mul_le_mul_of_nonneg_left
    (ballStop_incremental_storage (hr i hi) (m i) (n i) d e) (ha i hi)

abbrev Op (H : Type*) [NormedAddCommGroup H] [InnerProductSpace ℝ H] := H →L[ℝ] H

def IsSymmetricOp (A : Op H) : Prop := ∀ u v, ⟪u, A v⟫ = ⟪A u, v⟫

def LowerBound (A : Op H) (a : ℝ) : Prop := ∀ u, a * ‖u‖ ^ 2 ≤ ⟪u, A u⟫

def mechEnergy (M K : Op H) (x v : H) := (⟪v, M v⟫ + ⟪x, K x⟫) / 2

def totalEnergy (I : Finset ι) (α : ι → ℝ) (M K : Op H) (x v : H) (m : ι → ℝ) :=
  mechEnergy M K x v + bankEnergy I α m

def mid (x y : H) := (1 / 2 : ℝ) • (x + y)

variable {M K D A : Op H} {x X v V y Y w W f g q : H}

private theorem polarization (h : IsSymmetricOp A) (x y : H) :
    ⟪A (y - x), mid x y⟫ = (⟪y, A y⟫ - ⟪x, A x⟫) / 2 := by
  rw [mid, map_sub, real_inner_smul_right, inner_sub_left, inner_add_right, inner_add_right,
    ← h, ← h, ← h, ← h, real_inner_comm (A y) x, h y x]
  ring

theorem mimo_midpoint_balance (hM : IsSymmetricOp M) (hK : IsSymmetricOp K)
    (hx : X - x = mid v V)
    (hv : M (V - v) = f - K (mid x X) - D (X - x) - q) :
    mechEnergy M K X V - mechEnergy M K x v =
      ⟪f - q, X - x⟫ - ⟪X - x, D (X - x)⟫ := by
  have h := polarization hM v V
  rw [← hx, hv, inner_sub_left, inner_sub_left, inner_sub_left,
    real_inner_comm (X - x) (K _), hK, polarization hK, real_inner_comm (X - x) (D _)] at h
  rw [inner_sub_left, mechEnergy, mechEnergy]
  linarith

def mimoStep (I : Finset ι) (M K D : Op H) (α r : ι → ℝ) (c : ι → H)
    (x v : H) (m : ι → ℝ) (f X V : H) (n : ι → ℝ) : Prop :=
  X - x = mid v V ∧
  M (V - v) = f - K (mid x X) - D (X - x) - coupledBankPort I α c n ∧
  n = coupledBankNext r m c (X - x)

theorem mimo_coupled_exact_balance (hM : IsSymmetricOp M) (hK : IsSymmetricOp K)
    (hr : ∀ i ∈ I, 0 ≤ r i) (h : mimoStep I M K D α r c x v m f X V n) :
    totalEnergy I α M K X V n - totalEnergy I α M K x v m =
      ⟪f, X - x⟫ - ⟪X - x, D (X - x)⟫ - bankEnergy I α (n - m) -
        plastic I α r c m n (X - x) := by
  obtain ⟨hx, hv, rfl⟩ := h
  have he := mimo_midpoint_balance hM hK hx hv
  rw [inner_sub_left] at he
  unfold totalEnergy
  linarith [coupledBank_exact_dissipation α hr m c (X - x)]

theorem mimo_coupled_unforced_lyapunov (hM : IsSymmetricOp M) (hK : IsSymmetricOp K)
    (hD : LowerBound D 0) (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i ∈ I, 0 ≤ r i)
    (h : mimoStep I M K D α r c x v m 0 X V n) :
    totalEnergy I α M K X V n ≤ totalEnergy I α M K x v m := by
  apply sub_nonpos.mp
  rw [mimo_coupled_exact_balance hM hK hr h, inner_zero_left]
  linarith [hD (X - x), bank_pos ha (n - m), plastic_pos ha hr m n c (X - x)]

theorem mimo_coupled_incremental_passivity {p s : ι → ℝ}
    (hM : IsSymmetricOp M) (hK : IsSymmetricOp K)
    (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i ∈ I, 0 ≤ r i)
    (h : mimoStep I M K D α r c x v m f X V p) (j : mimoStep I M K D α r c y w n g Y W s) :
    let z := (X - x) - (Y - y)
    totalEnergy I α M K (X - Y) (V - W) (p - s) -
      totalEnergy I α M K (x - y) (v - w) (m - n) ≤
      ⟪f - g, z⟫ - ⟪z, D z⟫ - bankEnergy I α (p - s - (m - n)) := by
  obtain ⟨hx, hv, rfl⟩ := h
  obtain ⟨hy, hw, rfl⟩ := j
  have hmid (a b u z : H) : mid (a - b) (u - z) = mid a u - mid b z := by
    unfold mid
    rw [← smul_sub, sub_add_sub_comm]
  have he := mimo_midpoint_balance hM hK (x := x - y) (X := X - Y) (v := v - w)
    (V := V - W) (f := f - g) (D := D)
    (q := coupledBankPort I α c
      (coupledBankNext r m c (X - x) - coupledBankNext r n c (Y - y)))
    (by rw [sub_sub_sub_comm, hx, hy, hmid])
    (by rw [sub_sub_sub_comm, map_sub, hv, hw, hmid, sub_sub_sub_comm X Y, port_sub]
        simp only [map_sub]
        abel)
  rw [sub_sub_sub_comm X Y, inner_sub_left] at he
  dsimp only [totalEnergy]
  linarith [coupledBank_incremental_storage ha hr m n c (X - x) (Y - y)]

def mimoTraj (I : Finset ι) (M K D : Op H) (α r : ι → ℝ) (c : ι → H)
    (x v : ℕ → H) (m : ℕ → ι → ℝ) (f : ℕ → H) : Prop :=
  ∀ t, mimoStep I M K D α r c (x t) (v t) (m t) (f t) (x (t + 1)) (v (t + 1)) (m (t + 1))

def delta (x : ℕ → H) (t : ℕ) := x (t + 1) - x t

def l2 (x : ℕ → H) (T : ℕ) := Real.sqrt (∑ t ∈ range T, ‖x t‖ ^ 2)

omit [InnerProductSpace ℝ H] in
private theorem l2_sq (z : ℕ → H) (T : ℕ) :
    l2 z T ^ 2 = ∑ t ∈ range T, ‖z t‖ ^ 2 :=
  Real.sq_sqrt (sum_nonneg fun _ _ => sq_nonneg _)

private theorem total_nonneg (hm : LowerBound M 0) (hk : LowerBound K 0)
    (ha : ∀ i ∈ I, 0 ≤ α i) (x v : H) (m : ι → ℝ) : 0 ≤ totalEnergy I α M K x v m := by
  refine add_nonneg ?_ (bank_pos ha _)
  unfold mechEnergy
  linarith [hm v, hk x]

section Trajectories
variable {x v f : ℕ → H} {m : ℕ → ι → ℝ}

theorem mimo_l2_displacement_bound {a : ℝ} (hM : IsSymmetricOp M) (hK : IsSymmetricOp K)
    (hm : LowerBound M 0) (hk : LowerBound K 0) (hd : LowerBound D a) (ha : 0 < a)
    (hw : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i ∈ I, 0 ≤ r i)
    (h : mimoTraj I M K D α r c x v m f) (T : ℕ) :
    l2 (delta x) T ≤ (1 / a) * l2 f T +
      Real.sqrt (totalEnergy I α M K (x 0) (v 0) (m 0) / a) := by
  let E t := totalEnergy I α M K (x t) (v t) (m t)
  have hE (t) : 0 ≤ E t := total_nonneg hm hk hw _ _ _
  have hs (t) : E (t + 1) - E t + a * ‖delta x t‖ ^ 2 ≤ ‖f t‖ * ‖delta x t‖ := by
    have hb := mimo_coupled_exact_balance hM hK hr (h t)
    unfold E delta
    rw [hb]
    linarith [hd (x (t + 1) - x t), real_inner_le_norm (f t) (x (t + 1) - x t),
      bank_pos hw (m (t + 1) - m t), plastic_pos hw hr (m t) (m (t + 1)) c (x (t + 1) - x t)]
  have hu := sum_le_sum (s := range T) (fun t _ => hs t)
  rw [sum_add_distrib, sum_range_sub, ← mul_sum, ← l2_sq] at hu
  have hc := sum_mul_sq_le_sq_mul_sq (range T) (fun t => ‖f t‖) (fun t => ‖delta x t‖)
  rw [← l2_sq, ← l2_sq, ← mul_pow] at hc
  have hf : 0 ≤ l2 f T := Real.sqrt_nonneg _
  have hx : 0 ≤ l2 (delta x) T := Real.sqrt_nonneg _
  have hcs := le_of_sq_le_sq hc (mul_nonneg hf hx)
  have h1 : l2 (delta x) T * (l2 (delta x) T - (1 / a) * l2 f T) ≤ E 0 / a := by
    field_simp
    linarith [hE T]
  by_contra! hn
  have hr0 : Real.sqrt (E 0 / a) < l2 (delta x) T - (1 / a) * l2 f T := by
    change l2 (delta x) T > _ + Real.sqrt (E 0 / a) at hn
    linarith
  have hlt := hr0.trans_le (sub_le_self _ (by positivity))
  have he := mul_lt_mul_of_nonneg_of_pos hlt hr0.le (Real.sqrt_nonneg _)
    ((Real.sqrt_nonneg _).trans_lt hr0)
  nlinarith [Real.sq_sqrt (div_nonneg (hE 0) ha.le)]

end Trajectories

/-! ## Well-posedness by a contraction in the displacement variable -/

def Strong (F : H → H) (μ : ℝ) : Prop :=
  ∀ x y, μ * ‖x - y‖ ^ 2 ≤ ⟪x - y, F x - F y⟫

def Lip (F : H → H) (L : ℝ) : Prop := ∀ x y, ‖F x - F y‖ ≤ L * ‖x - y‖

def stepRate (μ L η : ℝ) : NNReal :=
  ⟨Real.sqrt (1 - 2 * η * μ + η ^ 2 * L ^ 2), Real.sqrt_nonneg _⟩

variable {μ L η : ℝ} {F : H → H}

theorem monotone_lipschitz_contracting (hs : Strong F μ) (hl : Lip F L)
    (hη : 0 < η) (hstep : η < 2 * μ / L ^ 2) (b : H) :
    ContractingWith (stepRate μ L η) (fun z => z - η • (F z - b)) := by
  have hL : 0 < L ^ 2 := by
    by_contra! h
    rw [le_antisymm h (sq_nonneg _), div_zero] at hstep
    exact (not_lt.mpr hη.le) hstep
  have hlt := (lt_div_iff₀ hL).mp hstep
  constructor
  · apply NNReal.coe_lt_coe.mp
    change Real.sqrt (1 - 2 * η * μ + η ^ 2 * L ^ 2) < 1
    rw [Real.sqrt_lt' zero_lt_one]
    nlinarith [mul_lt_mul_of_pos_left hlt hη]
  apply LipschitzWith.of_dist_le_mul
  intro x y
  rw [dist_eq_norm, dist_eq_norm]
  change _ ≤ Real.sqrt (1 - 2 * η * μ + η ^ 2 * L ^ 2) * ‖x - y‖
  apply le_of_sq_le_sq _ (by positivity)
  rw [sub_sub_sub_comm, ← smul_sub, show F x - b - (F y - b) = F x - F y by abel,
    norm_sub_sq_real,
    real_inner_smul_right, norm_smul, Real.norm_eq_abs, abs_of_pos hη,
    mul_pow (Real.sqrt _) _, Real.sq_sqrt']
  refine le_trans ?_ (mul_le_mul_of_nonneg_right (le_max_left _ _) (sq_nonneg _))
  have hsq := pow_le_pow_left₀ (norm_nonneg _) (hl x y) 2
  linarith only [mul_le_mul_of_nonneg_left (hs x y) hη.le,
    mul_le_mul_of_nonneg_left hsq (sq_nonneg η)]

theorem monotone_lipschitz_exists_unique [CompleteSpace H] (hμ : 0 < μ)
    (hs : Strong F μ) (hl : Lip F L) (b : H) : ∃! d, F d = b := by
  let C := max 1 L
  have hC : 0 < C := lt_of_lt_of_le zero_lt_one (le_max_left _ _)
  have hl' : Lip F C := fun x y =>
    (hl x y).trans (mul_le_mul_of_nonneg_right (le_max_right _ _) (norm_nonneg _))
  let a := μ / C ^ 2
  have ha : 0 < a := by unfold a; positivity
  have hc := monotone_lipschitz_contracting hs hl' ha
    (by unfold a; apply (div_lt_div_iff_of_pos_right (by positivity)).mpr; linarith) b
  have he (z : H) : Function.IsFixedPt (fun u => u - a • (F u - b)) z ↔ F z = b := by
    simp [Function.IsFixedPt, sub_eq_self, ha.ne', sub_eq_zero]
  exact ⟨_, (he _).mp hc.fixedPoint_isFixedPt, fun z hz => hc.fixedPoint_unique ((he z).mpr hz)⟩

private theorem strong_inverse (hμ : 0 < μ) (hs : Strong F μ) (x y : H) :
    ‖x - y‖ ≤ ‖F x - F y‖ / μ := by
  apply norm_cancel (norm_nonneg _) (by positivity)
  rw [div_mul_eq_mul_div, le_div_iff₀ hμ, mul_comm _ μ, mul_comm ‖F x - F y‖]
  exact (hs x y).trans (real_inner_le_norm _ _)

private theorem linear_strong (h : LowerBound A μ) : Strong A μ := by
  intro x y
  rw [← map_sub]
  exact h _

private theorem linear_lip (A : Op H) : Lip A ‖A‖ := by
  intro x y
  rw [← map_sub]
  exact A.le_opNorm _

private theorem plus_strong {P : H → H} (h : LowerBound A μ)
    (hp : ∀ x y, 0 ≤ ⟪P x - P y, x - y⟫) : Strong (fun z => A z + P z) μ := by
  intro x y
  rw [add_sub_add_comm, inner_add_right, real_inner_comm (P x - P y)]
  exact (linear_strong h x y).trans (le_add_of_nonneg_right (hp x y))

private theorem plus_lip {P : H → H} (A : Op H) (h : Lip P L) :
    Lip (fun z => A z + P z) (‖A‖ + L) := by
  intro x y
  rw [add_sub_add_comm, add_mul]
  exact (norm_add_le _ _).trans (add_le_add (linear_lip A x y) (h x y))

def mimoPortEq (I : Finset ι) (A : Op H) (α r : ι → ℝ) (c : ι → H) (m : ι → ℝ) (d : H) :=
  A d + coupledBankPort I α c (coupledBankNext r m c d)

theorem coupledBankPort_monotone (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i ∈ I, 0 ≤ r i)
    (m : ι → ℝ) (c : ι → H) (d e : H) :
    0 ≤ ⟪coupledBankPort I α c (coupledBankNext r m c d) -
      coupledBankPort I α c (coupledBankNext r m c e), d - e⟫ := by
  rw [← port_sub]
  have h := coupledBank_incremental_storage ha hr m m c d e
  simp only [sub_self, sub_zero] at h
  have hz : bankEnergy I α 0 = 0 := by simp [bankEnergy, storage]
  rw [hz, sub_zero] at h
  exact (add_nonneg (bank_pos ha _) (bank_pos ha _)).trans h

private theorem port_bound (ha : ∀ i ∈ I, 0 ≤ α i) (c : ι → H)
    {a b u : ι → ℝ} (h : ∀ i ∈ I, |a i - b i| ≤ u i) :
    ‖coupledBankPort I α c a - coupledBankPort I α c b‖ ≤ ∑ i ∈ I, α i * ‖c i‖ * u i := by
  rw [← port_sub]
  refine (norm_sum_le _ _).trans (sum_le_sum ?_)
  intro i hi
  rw [Pi.sub_apply, norm_smul, Real.norm_eq_abs, abs_mul, abs_of_nonneg (ha i hi), mul_right_comm]
  exact mul_le_mul_of_nonneg_left (h i hi) (mul_nonneg (ha i hi) (norm_nonneg _))

private theorem direction_lip (ha : ∀ i ∈ I, 0 ≤ α i) (c : ι → H)
    (z : H → ι → ℝ) (h : ∀ d e, ∀ i ∈ I, |z d i - z e i| ≤ |⟪c i, d - e⟫|) :
    Lip (fun d => coupledBankPort I α c (z d)) (∑ i ∈ I, α i * ‖c i‖ ^ 2) := by
  intro d e
  refine (port_bound ha c (h d e)).trans ?_
  rw [sum_mul]
  apply sum_le_sum
  intro i hi
  rw [sq, ← mul_assoc, mul_assoc (α i * ‖c i‖)]
  exact mul_le_mul_of_nonneg_left (abs_real_inner_le_norm _ _)
    (mul_nonneg (ha i hi) (norm_nonneg _))

theorem coupledBankPort_lipschitz (ha : ∀ i ∈ I, 0 ≤ α i) (r m : ι → ℝ) (c : ι → H) :
    Lip (fun d => coupledBankPort I α c (coupledBankNext r m c d))
      (∑ i ∈ I, α i * ‖c i‖ ^ 2) := by
  apply direction_lip ha
  intro d e i _
  rw [inner_sub_right]
  simpa only [coupledBankNext, coupledStopStep, stopStep, add_sub_add_left_eq_sub] using
    LureSmallGain.stop_projection_nonexpansive (r i) (m i + ⟪c i, d⟫) (m i + ⟪c i, e⟫)

theorem mimoPort_strong_monotone (hA : LowerBound A μ)
    (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i ∈ I, 0 ≤ r i) (m : ι → ℝ) (c : ι → H) :
    Strong (mimoPortEq I A α r c m) μ :=
  plus_strong (P := fun d => coupledBankPort I α c (coupledBankNext r m c d))
    hA (coupledBankPort_monotone ha hr m c)

theorem mimoPort_lipschitz (A : Op H) (ha : ∀ i ∈ I, 0 ≤ α i) (r m : ι → ℝ) (c : ι → H) :
    Lip (mimoPortEq I A α r c m) (‖A‖ + ∑ i ∈ I, α i * ‖c i‖ ^ 2) :=
  plus_lip A (coupledBankPort_lipschitz ha r m c)

theorem mimoPort_exists_unique [CompleteSpace H] (hμ : 0 < μ) (hA : LowerBound A μ)
    (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i ∈ I, 0 ≤ r i) (m : ι → ℝ) (c : ι → H) (b : H) :
    ∃! d, mimoPortEq I A α r c m d = b :=
  monotone_lipschitz_exists_unique hμ (mimoPort_strong_monotone hA ha hr m c)
    (mimoPort_lipschitz A ha r m c) b

theorem ballPort_exists_unique [CompleteSpace H] (hμ : 0 < μ) (hA : LowerBound A μ)
    (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i ∈ I, 0 ≤ r i) (m : ι → H) (b : H) :
    ∃! d, A d + ballBankPort I α (ballBankNext r m d) = b := by
  let P d := ballBankPort I α (ballBankNext r m d)
  have sub (d e : H) : P d - P e =
      ∑ i ∈ I, α i • (ballProj (r i) (m i + d) - ballProj (r i) (m i + e)) := by
    simp only [P, ballBankPort, ballBankNext, ballStopStep, smul_sub, sum_sub_distrib]
  have hp (d e : H) : 0 ≤ ⟪P d - P e, d - e⟫ := by
    rw [sub, sum_inner]
    apply sum_nonneg
    intro i hi
    have hf := ball_firm (hr i hi) (m i + d) (m i + e)
    rw [add_sub_add_left_eq_sub] at hf
    rw [real_inner_smul_left]
    exact mul_nonneg (ha i hi) ((sq_nonneg _).trans hf)
  have hl : Lip P (∑ i ∈ I, α i) := by
    intro d e
    rw [sub, sum_mul]
    refine (norm_sum_le _ _).trans (sum_le_sum ?_)
    intro i hi
    rw [norm_smul, Real.norm_eq_abs, abs_of_nonneg (ha i hi)]
    apply mul_le_mul_of_nonneg_left _ (ha i hi)
    simpa only [add_sub_add_left_eq_sub] using
      ballProj_nonexpansive (hr i hi) (m i + d) (m i + e)
  exact monotone_lipschitz_exists_unique hμ (plus_strong hA hp) (plus_lip A hl) b

theorem mimoPort_joint_stability {b b₂ : H} (hμ : 0 < μ) (hA : LowerBound A μ)
    (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i ∈ I, 0 ≤ r i)
    (hd : mimoPortEq I A α r c m d = b) (he : mimoPortEq I A α r c n e = b₂) :
    ‖d - e‖ ≤ (1 / μ) * (‖b - b₂‖ + ∑ i ∈ I, α i * ‖c i‖ * |m i - n i|) := by
  have hs := strong_inverse hμ (mimoPort_strong_monotone hA ha hr m c) d e
  rw [hd] at hs
  rw [one_div, inv_mul_eq_div]
  apply hs.trans
  apply div_le_div_of_nonneg_right _ hμ.le
  refine (norm_sub_le_norm_sub_add_norm_sub b b₂ _).trans (add_le_add le_rfl ?_)
  rw [← he, mimoPortEq, mimoPortEq, add_sub_add_left_eq_sub]
  apply port_bound ha
  intro i _
  simpa only [coupledBankNext, coupledStopStep, stopStep, add_sub_add_right_eq_sub,
    abs_sub_comm (n i) (m i)] using
    LureSmallGain.stop_projection_nonexpansive (r i) (n i + ⟪c i, e⟫) (m i + ⟪c i, e⟫)

/-! ## The box-constrained dual and the partition certificate -/

def huberPsi (r z : ℝ) :=
  let s := stopStep r 0 z
  z * s - storage s

theorem huberPsi_formula {r : ℝ} (hr : 0 ≤ r) (z : ℝ) :
    huberPsi r z = if |z| ≤ r then z ^ 2 / 2 else r * |z| - r ^ 2 / 2 := by
  simp only [huberPsi, stopStep, LureSmallGain.clamp, zero_add, storage]
  split
  · rename_i h
    rw [max_eq_right (abs_le.mp h).1, min_eq_right (abs_le.mp h).2]
    ring
  · rename_i h
    rcases le_total 0 z with hz | hz
    · rw [abs_of_nonneg hz] at h ⊢
      rw [max_eq_right (by linarith), min_eq_left (by linarith), mul_comm z]
    · rw [abs_of_nonpos hz] at h ⊢
      rw [max_eq_left (by linarith), min_eq_right (by linarith)]
      ring

theorem huberPsi_fenchel_ge {r s : ℝ} (hs : |s| ≤ r) (z : ℝ) :
    z * s - storage s ≤ huberPsi r z := by
  have h := clamp_variational (x := z) ((abs_nonneg _).trans hs) (abs_le.mp hs).1 (abs_le.mp hs).2
  simp only [huberPsi, stopStep, zero_add, storage]
  nlinarith [sq_nonneg (LureSmallGain.clamp (-r) r z - s)]

theorem huberPsi_fenchel_eq (r m z : ℝ) :
    huberPsi r (m + z) = (m + z) * stopStep r m z - storage (stopStep r m z) := by
  simp only [huberPsi, stopStep, zero_add]

theorem huberPsi_subgrad {r : ℝ} (hr : 0 ≤ r) (z y : ℝ) :
    huberPsi r z + stopStep r 0 z * (y - z) ≤ huberPsi r y := by
  have h := huberPsi_fenchel_ge (PureIntegratorStopPassivity.stopStep_abs_le hr 0 z) y
  unfold huberPsi at *
  linarith

def huberCost (I : Finset ι) (A : Op H) (α r : ι → ℝ) (c : ι → H) (m : ι → ℝ) (b w : H) :=
  ⟪w, A w⟫ / 2 - ⟪b, w⟫ + ∑ i ∈ I, α i * huberPsi (r i) (m i + ⟪c i, w⟫)

def boxQPDual (I : Finset ι) (A : Op H) (α : ι → ℝ) (c : ι → H) (m : ι → ℝ) (b : H)
    (s : ι → ℝ) :=
  let u := b - coupledBankPort I α c s
  (∑ i ∈ I, α i * (m i * s i - storage (s i))) - ⟪u, Function.invFun A u⟫ / 2

section Dual
variable [CompleteSpace H] {b : H} {s : ι → ℝ}

private theorem inv_solves (hμ : 0 < μ) (hA : LowerBound A μ) (b : H) :
    A (Function.invFun A b) = b :=
  Function.rightInverse_invFun (f := A)
    (fun z => (monotone_lipschitz_exists_unique hμ (linear_strong hA) (linear_lip A) z).exists) b

private theorem dual_gap (hμ : 0 < μ) (hA : LowerBound A μ) (hs : IsSymmetricOp A)
    (I : Finset ι) (α r m s : ι → ℝ) (c : ι → H) (b w : H) :
    let u := b - coupledBankPort I α c s
    let z := Function.invFun A u
    huberCost I A α r c m b w - boxQPDual I A α c m b s =
      ⟪w - z, A (w - z)⟫ / 2 + ∑ i ∈ I, α i *
        (huberPsi (r i) (m i + ⟪c i, w⟫) - ((m i + ⟪c i, w⟫) * s i - storage (s i))) := by
  intro u z
  have hz : A z = u := inv_solves hμ hA u
  have hw : ⟪w - z, A (w - z)⟫ = ⟪w, A w⟫ - 2 * ⟪u, w⟫ + ⟪u, z⟫ := by
    rw [map_sub, inner_sub_left, inner_sub_right, inner_sub_right, hs z w, hs z z, hz,
      real_inner_comm u w]
    ring
  have hex (i : ι) : α i * (huberPsi (r i) (m i + ⟪c i, w⟫) -
      ((m i + ⟪c i, w⟫) * s i - storage (s i))) =
      α i * huberPsi (r i) (m i + ⟪c i, w⟫) - α i * (m i * s i - storage (s i)) -
        α i * s i * ⟪c i, w⟫ := by ring
  rw [hw]
  simp only [hex, sum_sub_distrib]
  rw [← port_inner, huberCost, boxQPDual]
  dsimp only [z, u]
  rw [inner_sub_left b _ w]
  ring

theorem weak_duality_boxQP (hμ : 0 < μ) (hA : LowerBound A μ) (hs : IsSymmetricOp A)
    (ha : ∀ i ∈ I, 0 ≤ α i) (hb : ∀ i ∈ I, |s i| ≤ r i)
    (c : ι → H) (m : ι → ℝ) (b w : H) :
    let z := Function.invFun A (b - coupledBankPort I α c s)
    boxQPDual I A α c m b s + μ / 2 * ‖w - z‖ ^ 2 ≤ huberCost I A α r c m b w := by
  intro z
  rw [add_comm, ← le_sub_iff_add_le, dual_gap hμ hA hs]
  apply le_add_of_le_of_nonneg
  · change _ ≤ ⟪w - z, A (w - z)⟫ / 2
    linarith [hA (w - z)]
  · exact sum_nonneg fun i hi => mul_nonneg (ha i hi)
      (sub_nonneg.mpr (huberPsi_fenchel_ge (hb i hi) _))

private theorem root_inverse (hμ : 0 < μ) (hA : LowerBound A μ)
    (hd : mimoPortEq I A α r c m d = b) :
    Function.invFun A (b - coupledBankPort I α c (coupledBankNext r m c d)) = d := by
  have he := strong_inverse hμ (linear_strong hA)
    (Function.invFun A (b - coupledBankPort I α c (coupledBankNext r m c d))) d
  rw [inv_solves hμ hA, ← hd, mimoPortEq, add_sub_cancel_right, sub_self, norm_zero, zero_div] at he
  rw [← hd, mimoPortEq, add_sub_cancel_right]
  exact sub_eq_zero.mp (norm_le_zero_iff.mp he)

theorem strong_duality_boxQP (hμ : 0 < μ) (hA : LowerBound A μ) (hs : IsSymmetricOp A)
    (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i ∈ I, 0 ≤ r i)
    (hd : mimoPortEq I A α r c m d = b) :
    let u := coupledBankNext r m c d
    (∀ i ∈ I, |u i| ≤ r i) ∧
    huberCost I A α r c m b d - boxQPDual I A α c m b u = 0 ∧
    ∀ s, (∀ i ∈ I, |s i| ≤ r i) → boxQPDual I A α c m b s ≤ boxQPDual I A α c m b u := by
  intro u
  have hgap : huberCost I A α r c m b d - boxQPDual I A α c m b u = 0 := by
    rw [dual_gap hμ hA hs]
    have hi : Function.invFun A (b - coupledBankPort I α c u) = d := root_inverse hμ hA hd
    simp only [hi, sub_self, inner_zero_left, zero_div, zero_add]
    apply sum_eq_zero
    intro i _
    rw [huberPsi_fenchel_eq]
    simp only [u, coupledBankNext, coupledStopStep, sub_self, mul_zero]
  refine ⟨fun i hi => PureIntegratorStopPassivity.stopStep_abs_le (hr i hi) _ _, hgap, ?_⟩
  intro s hb
  rw [← sub_eq_zero.mp hgap]
  exact (le_add_of_nonneg_right (by positivity)).trans
    (weak_duality_boxQP hμ hA hs ha hb c m b d)

theorem mimoPort_root_is_unique_huber_minimizer (hμ : 0 < μ) (hA : LowerBound A μ)
    (hs : IsSymmetricOp A) (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i ∈ I, 0 ≤ r i)
    (hd : mimoPortEq I A α r c m d = b) (w : H) :
    huberCost I A α r c m b d + μ / 2 * ‖w - d‖ ^ 2 ≤ huberCost I A α r c m b w ∧
      (huberCost I A α r c m b w ≤ huberCost I A α r c m b d → w = d) := by
  obtain ⟨hu, he, _⟩ := strong_duality_boxQP hμ hA hs ha hr hd
  have h := weak_duality_boxQP hμ hA hs ha hu c m b w
  dsimp only at h
  rw [root_inverse hμ hA hd, ← sub_eq_zero.mp he] at h
  refine ⟨h, fun hw => ?_⟩
  by_contra hn
  have hp := mul_pos (half_pos hμ) (sq_pos_of_pos (norm_pos_iff.mpr (sub_ne_zero.mpr hn)))
  linarith

end Dual

/-- The signed active sets are disjoint. Equality at a kink permits either
consistent classification. The remaining rows form the free linear part. -/
theorem pdas_fixed_point_is_exact_solution (pos neg : ι → Bool) {b : H}
    (hr : ∀ i ∈ I, 0 ≤ r i)
    (hc : ∀ i ∈ I, let z := m i + ⟪c i, d⟫
      if pos i then neg i = false ∧ r i ≤ z else if neg i then z ≤ -r i else |z| ≤ r i)
    (he : A d + coupledBankPort I α c (fun i =>
      if pos i then r i else if neg i then -r i else m i + ⟪c i, d⟫) = b) :
    mimoPortEq I A α r c m d = b := by
  refine Eq.trans ?_ he
  unfold mimoPortEq coupledBankPort
  congr 1
  apply sum_congr rfl
  intro i hi
  have hi' := hc i hi
  have h0 := hr i hi
  simp only [coupledBankNext, coupledStopStep, stopStep, LureSmallGain.clamp]
  split
  · rename_i hp
    simp only [hp, if_true] at hi'
    rw [min_eq_left (hi'.2.trans (le_max_right _ _))]
  · rename_i hp
    split
    · rename_i hn
      simp only [hp, hn, if_true] at hi'
      rw [max_eq_left hi', min_eq_right (by linarith)]
    · rename_i hn
      simp only [hp, hn] at hi'
      rw [max_eq_right (abs_le.mp hi').1, min_eq_right (abs_le.mp hi').2]

def effectiveModalGain (I : Finset ι) (α : ι → ℝ) (c : ι → H) (e : H) :=
  ∑ i ∈ I, α i * ⟪c i, e⟫ ^ 2

theorem mimo_small_gain_weight_linear {ρ : ℝ} (hρ : 0 < ρ) (h1 : ρ < 1)
    (ha : ∀ i ∈ I, 0 ≤ α i) (h : 2 * phaseBlindLower ρ * (2 * effectiveModalGain I α c e) < 1) :
    effectiveModalGain I α c e < 4 * (1 - ρ) :=
  small_gain_weight_linear hρ h1 (sum_nonneg fun i hi => mul_nonneg (ha i hi) (sq_nonneg _)) h

theorem mimo_gain_separation (hp : 0 < effectiveModalGain I α c e) {B : ℝ} (hB : 0 < B) :
    ∃ q : ℝ, 0 < q ∧ q < 1 ∧ ∀ ρ : ℝ, q < ρ → ρ < 1 →
      B < phaseBlindLower ρ * (2 * effectiveModalGain I α c e) :=
  gain_separation _ _ hp hB

/-! ## M1-T6. Static equilibria and free motion -/

def zonotope (I : Finset ι) (α r : ι → ℝ) (c : ι → H) : Set H :=
  {p | ∃ m, (∀ i ∈ I, |m i| ≤ r i) ∧ coupledBankPort I α c m = p}

def zonotopeSupport (I : Finset ι) (α r : ι → ℝ) (c : ι → H) (e : H) :=
  ∑ i ∈ I, α i * r i * |⟪c i, e⟫|

theorem zonotope_support_le (ha : ∀ i ∈ I, 0 ≤ α i) (hq : q ∈ zonotope I α r c) (e : H) :
    ⟪q, e⟫ ≤ zonotopeSupport I α r c e := by
  obtain ⟨m, hm, rfl⟩ := hq
  rw [port_inner]
  apply sum_le_sum
  intro i hi
  refine (le_abs_self _).trans ?_
  rw [abs_mul, abs_mul, abs_of_nonneg (ha i hi)]
  exact mul_le_mul_of_nonneg_right (mul_le_mul_of_nonneg_left (hm i hi) (ha i hi)) (abs_nonneg _)

theorem zonotope_support_attained (α : ι → ℝ) (hr : ∀ i ∈ I, 0 ≤ r i) (c : ι → H) (e : H) :
    ∃ q ∈ zonotope I α r c, ⟪q, e⟫ = zonotopeSupport I α r c e := by
  let m i := if 0 ≤ ⟪c i, e⟫ then r i else -r i
  refine ⟨_, ⟨m, ?_, rfl⟩, ?_⟩
  · intro i hi
    unfold m
    split <;> simp [abs_of_nonneg (hr i hi)]
  rw [port_inner]
  apply sum_congr rfl
  intro i _
  unfold m
  split
  · rename_i h
    rw [abs_of_nonneg h]
  · rename_i h
    rw [abs_of_neg (lt_of_not_ge h)]
    ring

theorem zonotope_stiction_iff (I : Finset ι) (α r : ι → ℝ) (c : ι → H) (M D : Op H) (x f : H) :
    (∃ m, (∀ i ∈ I, |m i| ≤ r i) ∧ mimoStep I M 0 D α r c x 0 m f x 0 m) ↔
      f ∈ zonotope I α r c := by
  classical
  constructor
  · rintro ⟨m, hm, _, hv, _⟩
    simp only [sub_self, map_zero, zero_apply, sub_zero] at hv
    exact ⟨m, hm, sub_eq_zero.mp hv.symm |>.symm⟩
  rintro ⟨m, hm, rfl⟩
  let p i := if i ∈ I then m i else r i
  have eq : coupledBankPort I α c p = coupledBankPort I α c m :=
    sum_congr rfl fun i hi => by simp [p, hi]
  refine ⟨p, fun i hi => by simpa only [p, if_pos hi] using hm i hi,
    by simp [mid], by simp [eq], ?_⟩
  funext i
  simp only [coupledBankNext, coupledStopStep, sub_self, inner_zero_right, stopStep,
    LureSmallGain.clamp, add_zero, p]
  split
  · rename_i hi
    rw [max_eq_right (abs_le.mp (hm i hi)).1, min_eq_right (abs_le.mp (hm i hi)).2]
  · exact (min_eq_left (le_max_right _ _)).symm

theorem mimo_two_step_anti_nyquist_identity {d₀ d₁ v₀ v₁ v₂ f₀ f₁ q₁ q₂ : H}
    (hx : d₀ = mid v₀ v₁) (hy : d₁ = mid v₁ v₂)
    (hv : M (v₁ - v₀) = f₀ - D d₀ - q₁) (hw : M (v₂ - v₁) = f₁ - D d₁ - q₂) :
    (4 : ℝ) • M v₁ = ((2 : ℝ) • M d₀ - D d₀) + ((2 : ℝ) • M d₁ + D d₁) +
      (f₀ - f₁) + (q₂ - q₁) := by
  have aux {d u w : H} (h : d = mid u w) : (2 : ℝ) • M d = M u + M w := by
    rw [h, mid, map_smul, smul_smul]
    norm_num [map_add]
  rw [aux hx, aux hy, show (4 : ℝ) = 2 + 2 by norm_num, add_smul, two_smul]
  rw [map_sub] at hv hw
  rw [show f₀ = M v₁ - M v₀ + q₁ + D d₀ by rw [hv]; abel,
    show f₁ = M v₂ - M v₁ + q₂ + D d₁ by rw [hw]; abel]
  abel

theorem psd_symm_op_cauchy_schwarz (hs : IsSymmetricOp D) (hd : LowerBound D 0) (u : H) :
    ‖D u‖ ^ 2 ≤ ‖D‖ * ⟪u, D u⟫ := by
  by_cases h : D = 0
  · simp [h]
  have h₁ := hd (‖D‖ • u - D u)
  rw [zero_mul, map_sub, map_smul, inner_sub_left, real_inner_smul_left, inner_sub_right,
    inner_sub_right, real_inner_smul_right, real_inner_smul_right, hs u (D u),
    real_inner_self_eq_norm_sq] at h₁
  have h₂ : ⟪D u, D (D u)⟫ ≤ ‖D‖ * ‖D u‖ ^ 2 := by
    refine (real_inner_le_norm _ _).trans ?_
    rw [sq, ← mul_assoc, mul_comm _ ‖D u‖]
    nlinarith [mul_le_mul_of_nonneg_left (D.le_opNorm (D u)) (norm_nonneg (D u))]
  apply le_of_mul_le_mul_left _ (norm_pos_iff.mpr h)
  linarith

def play (x : ℕ → H) (m : ℕ → ι → ℝ) (c : ι → H) (i : ι) (t : ℕ) :=
  ⟪c i, x t⟫ - m t i

def active (I : Finset ι) (α r : ι → ℝ) := I.filter fun i => 0 < α i ∧ 0 < r i

def gram (I : Finset ι) (α : ι → ℝ) (c : ι → H) (u : H) :=
  coupledBankPort I α c fun i => ⟪c i, u⟫

private theorem gram_strong (h : ∀ u, μ * ‖u‖ ^ 2 ≤ effectiveModalGain I α c u) :
    Strong (gram I α c) μ := by
  intro x y
  refine (h (x - y)).trans (le_of_eq ?_)
  rw [real_inner_comm, gram, gram, ← port_sub, port_inner]
  apply sum_congr rfl
  intro i _
  rw [Pi.sub_apply, inner_sub_right, sq, mul_assoc]

private theorem inverse_decay {x y : ℕ → H} (hμ : 0 < μ) (hs : Strong F μ)
    (h : Tendsto (fun t => F (x t) - F (y t)) atTop (𝓝 0)) :
    Tendsto (fun t => x t - y t) atTop (𝓝 0) := by
  apply squeeze_zero_norm (fun t => strong_inverse hμ hs (x t) (y t))
  simpa using h.norm.div_const μ

private theorem port_limit {z : ℕ → ι → ℝ} {b : ι → ℝ}
    (h : ∀ i ∈ I, Tendsto (fun t => z t i) atTop (𝓝 (b i))) (α : ι → ℝ) (c : ι → H) :
    Tendsto (fun t => coupledBankPort I α c (z t)) atTop (𝓝 (coupledBankPort I α c b)) :=
  tendsto_finsetSum I fun i hi => ((h i hi).const_mul (α i)).smul_const (c i)

section Free
variable {x v : ℕ → H} {m : ℕ → ι → ℝ}
variable (hs : IsSymmetricOp M) (hm : LowerBound M 0) (hd : LowerBound D 0)
    (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i ∈ I, 0 ≤ r i)
    (h : mimoTraj I M 0 D α r c x v m (fun _ => 0))

include hs hm hd ha hr h in
private theorem play_budget {i : ι} (hi : i ∈ I) (T : ℕ) :
    α i / 2 * (∑ t ∈ range T, (m (t + 1) i - m t i) ^ 2) +
      α i * r i * (∑ t ∈ range T, |delta (play x m c i) t|) ≤
        totalEnergy I α M 0 (x 0) (v 0) (m 0) := by
  let E t := totalEnergy I α M 0 (x t) (v t) (m t)
  have step (t : ℕ) : α i / 2 * (m (t + 1) i - m t i) ^ 2 +
      α i * r i * |delta (play x m c i) t| ≤ -(E (t + 1) - E t) := by
    have hb : α i * storage ((m (t + 1) - m t) i) ≤ bankEnergy I α (m (t + 1) - m t) :=
      single_le_sum (f := fun j => α j * storage ((m (t + 1) - m t) j))
        (fun j hj => mul_nonneg (ha j hj) (by unfold storage; positivity)) hi
    let p j := α j * r j * |m t j + ⟪c j, x (t + 1) - x t⟫ - m (t + 1) j|
    have hp : p i ≤ plastic I α r c (m t) (m (t + 1)) (x (t + 1) - x t) :=
      single_le_sum (f := p)
        (fun j hj => mul_nonneg (mul_nonneg (ha j hj) (hr j hj)) (abs_nonneg _)) hi
    rw [show delta (play x m c i) t = m t i + ⟪c i, x (t + 1) - x t⟫ - m (t + 1) i by
      simp only [delta, play, inner_sub_right]; ring]
    unfold E
    rw [mimo_coupled_exact_balance hs (by intro a b; simp) hr (h t), inner_zero_left]
    simp only [Pi.sub_apply, storage] at hb
    unfold p at hp
    linarith only [hp, hb, hd (x (t + 1) - x t)]
  have hb := sum_le_sum (s := range T) (fun t _ => step t)
  rw [sum_add_distrib, ← mul_sum, ← mul_sum, sum_neg_distrib, sum_range_sub] at hb
  have he : 0 ≤ E T := total_nonneg hm (by intro a; simp) ha _ _ _
  exact hb.trans (by change _ ≤ E 0; linarith)

include hs hm hd ha hr h in
theorem mimo_play_total_variation_bound {i : ι} (hi : i ∈ I) (hai : 0 < α i) (hri : 0 < r i)
    (T : ℕ) : (∑ t ∈ range T, |delta (play x m c i) t|) ≤
      totalEnergy I α M 0 (x 0) (v 0) (m 0) / (α i * r i) := by
  rw [le_div_iff₀ (mul_pos hai hri), mul_comm]
  exact (le_add_of_nonneg_left (mul_nonneg (by positivity : 0 ≤ α i / 2)
    (sum_nonneg fun _ _ => sq_nonneg _))).trans (play_budget hs hm hd ha hr h hi T)

include hs hm hd ha hr h in
private theorem active_limits {i : ι} (hi : i ∈ active I α r) :
    Tendsto (fun t => m (t + 1) i - m t i) atTop (𝓝 0) ∧
      ∃ b, Tendsto (play x m c i) atTop (𝓝 b) := by
  obtain ⟨hj, hai, hri⟩ := mem_filter.mp hi
  constructor
  · have hsq : Summable (fun t => (m (t + 1) i - m t i) ^ 2) := by
      apply summable_of_sum_range_le (c := totalEnergy I α M 0 (x 0) (v 0) (m 0) / (α i / 2))
        (fun _ => sq_nonneg _)
      intro T
      rw [le_div_iff₀ (by positivity), mul_comm]
      exact (le_add_of_nonneg_right
        (mul_nonneg (mul_pos hai hri).le (sum_nonneg fun _ _ => abs_nonneg _))).trans
          (play_budget hs hm hd ha hr h hj T)
    apply (tendsto_zero_iff_abs_tendsto_zero _).mpr
    simpa [Function.comp_def, Real.sqrt_sq_eq_abs] using hsq.tendsto_atTop_zero.sqrt
  have hp : Summable (delta (play x m c i)) := Summable.of_abs
    (summable_of_sum_range_le (fun _ => abs_nonneg _)
      (mimo_play_total_variation_bound hs hm hd ha hr h hj hai hri))
  refine ⟨_, (hp.hasSum.tendsto_sum_nat.add_const (play x m c i 0)).congr'
    (Eventually.of_forall fun t => ?_)⟩
  unfold delta
  rw [sum_range_sub, sub_add_cancel]

include ha hr h in
private theorem restrict_port (t : ℕ) :
    coupledBankPort (active I α r) α c (m (t + 1)) = coupledBankPort I α c (m (t + 1)) := by
  refine sum_subset (filter_subset _ _) ?_
  intro i hi he
  by_cases hz : α i = 0
  · simp [hz]
  have h0 : r i = 0 := by
    by_contra hn
    exact he (mem_filter.mpr ⟨hi, lt_of_le_of_ne (ha i hi) (Ne.symm hz),
      lt_of_le_of_ne (hr i hi) (Ne.symm hn)⟩)
  rw [(h t).2.2]
  simp [coupledBankNext, coupledStopStep, stopStep, LureSmallGain.clamp, h0]

include h in
private theorem velocity_decay (hμ : 0 < μ) (hM : LowerBound M μ)
    (hx : Tendsto (delta x) atTop (𝓝 0))
    (hq : Tendsto (fun t => coupledBankPort I α c (m (t + 1 + 1)) -
      coupledBankPort I α c (m (t + 1))) atTop (𝓝 0)) :
    Tendsto v atTop (𝓝 0) := by
  let q t := coupledBankPort I α c (m (t + 1))
  have eq (t : ℕ) : M (v (t + 1) - v t) = 0 - D (delta x t) - q t := by
    simpa only [zero_apply, sub_zero, delta, q] using (h t).2.1
  have hb : Tendsto (fun t => (4 : ℝ) • M (v (t + 1))) atTop (𝓝 0) := by
    have h₁ := (M.continuous.tendsto 0).comp hx
    have h₂ := (D.continuous.tendsto 0).comp hx
    have H₁ := (h₁.const_smul (2 : ℝ)).sub h₂
    have H₂ := (tendsto_add_atTop_iff_nat 1).mpr ((h₁.const_smul (2 : ℝ)).add h₂)
    have H₃ := (H₁.add H₂).add hq
    simp only [map_zero, smul_zero, sub_zero, add_zero] at H₃
    refine H₃.congr' (Eventually.of_forall fun t => ?_)
    dsimp only [Function.comp_apply]
    rw [mimo_two_step_anti_nyquist_identity (h t).1 (h (t + 1)).1 (eq t) (eq (t + 1)),
      sub_self, add_zero]
    rfl
  have hc : Tendsto (fun t => M (v t) - M 0) atTop (𝓝 0) := by
    apply (tendsto_add_atTop_iff_nat 1).mp
    simpa [smul_smul] using hb.const_smul (1 / 4 : ℝ)
  simpa using inverse_decay (x := v) (y := fun _ => 0) hμ (linear_strong hM) hc

/- Active directions control all displacements through the Gram lower bound.
The two-step identity removes alternating velocities even with zero damping. -/
include hs hd ha hr h in
theorem mimo_unforced_converge_full_rank [CompleteSpace H] {γ : ℝ}
    (hμ : 0 < μ) (hM : LowerBound M μ) (hg : 0 < γ)
    (hg' : ∀ u, γ * ‖u‖ ^ 2 ≤ effectiveModalGain (active I α r) α c u) :
    ∃ a, Tendsto x atTop (𝓝 a) ∧ Tendsto v atTop (𝓝 0) ∧
      Tendsto (fun t => coupledBankPort I α c (m (t + 1))) atTop (𝓝 0) ∧
      ∀ i ∈ active I α r, ∃ b, Tendsto (fun t => m t i) atTop (𝓝 b) := by
  classical
  have hp : LowerBound M 0 := fun u => by
    rw [zero_mul]
    exact (mul_nonneg hμ.le (sq_nonneg _)).trans (hM u)
  let J := active I α r
  let G := gram J α c
  let q t := coupledBankPort I α c (m (t + 1))
  let P t := coupledBankPort J α c (fun i => play x m c i t)
  have hl (i) (hi : i ∈ J) := active_limits hs hp hd ha hr h hi
  have hex (i) (hi : i ∈ J) : ∃ b, Tendsto (play x m c i) atTop (𝓝 b) := (hl i hi).2
  choose! b hb using hex
  let p := coupledBankPort J α c b
  have hP : Tendsto P atTop (𝓝 p) :=
    port_limit (z := fun t i => play x m c i t) hb α c
  have hP' := (tendsto_add_atTop_iff_nat 1).mpr hP
  have he (t : ℕ) : G (x (t + 1)) = q t + P (t + 1) := by
    unfold q P G gram
    rw [← restrict_port ha hr h t]
    change _ = coupledBankPort J α c (m (t + 1)) +
      coupledBankPort J α c ((fun i => ⟪c i, x (t + 1)⟫) - m (t + 1))
    rw [port_sub, add_sub_cancel]
  have hq : Tendsto (delta q) atTop (𝓝 0) := by
    have hdiff := port_limit (z := fun t => m (t + 1) - m t) (b := 0)
      (I := J) (fun i hi => (hl i hi).1) α c
    have ht := (tendsto_add_atTop_iff_nat 1).mpr hdiff
    rw [show coupledBankPort J α c 0 = 0 by simp [coupledBankPort]] at ht
    refine ht.congr' (Eventually.of_forall fun t => ?_)
    rw [port_sub, restrict_port ha hr h, restrict_port ha hr h]
    rfl
  have hG : Strong G γ := gram_strong hg'
  have hx : Tendsto (delta x) atTop (𝓝 0) := by
    apply (tendsto_add_atTop_iff_nat 1).mp
    apply inverse_decay (x := fun t => x (t + 1 + 1)) (y := fun t => x (t + 1)) hg hG
    have ht := hq.add (((tendsto_add_atTop_iff_nat 1).mpr hP').sub hP')
    rw [sub_self, add_zero] at ht
    refine ht.congr' (Eventually.of_forall fun t => ?_)
    dsimp only [delta]
    rw [he, he]
    abel
  have hv := velocity_decay h hμ hM hx hq
  have hv' := (tendsto_add_atTop_iff_nat 1).mpr hv
  have hq' : Tendsto q atTop (𝓝 0) := by
    have ht := ((D.continuous.tendsto 0).comp hx).neg.sub
      ((M.continuous.tendsto (0 - 0)).comp (hv'.sub hv))
    simp only [sub_self, map_zero, neg_zero] at ht
    refine ht.congr' (Eventually.of_forall fun t => ?_)
    simp only [Function.comp_apply, (h t).2.1, zero_apply, sub_zero, zero_sub, delta, q]
    abel
  have hL : Lip G (∑ i ∈ J, α i * ‖c i‖ ^ 2) :=
    direction_lip (fun i hi => ha i (mem_filter.mp hi).1) c (fun u i => ⟪c i, u⟫)
      (by intro d e i _; rw [inner_sub_right])
  obtain ⟨a, ha', _⟩ := monotone_lipschitz_exists_unique hg hG hL p
  have hlim : Tendsto x atTop (𝓝 a) := by
    apply (tendsto_add_atTop_iff_nat 1).mp
    have ht := (hq'.add hP').sub_const p
    rw [zero_add, sub_self] at ht
    have ht' : Tendsto (fun t => G (x (t + 1)) - G a) atTop (𝓝 0) := by
      simpa only [he, ha'] using ht
    exact tendsto_iff_norm_sub_tendsto_zero.mpr
      (tendsto_zero_iff_norm_tendsto_zero.mp
        (inverse_decay (x := fun t => x (t + 1)) (y := fun _ => a) hg hG ht'))
  refine ⟨a, hlim, hv, hq', fun i hi => ?_⟩
  have hu := (tendsto_const_nhds (x := c i)).inner (𝕜 := ℝ) hlim
  exact ⟨_, (hu.sub (hb i hi)).congr' (Eventually.of_forall fun t => sub_sub_cancel _ _)⟩

end Free

/-- A pure damper attains the coefficient in the zero-initial-energy estimate. -/
theorem mimo_l2_gain_sharp {a : ℝ} (ha : 0 < a) (d : H) (hd : d ≠ 0) :
    let D : Op H := a • ContinuousLinearMap.id ℝ H
    let f := a • d
    LowerBound D a ∧ mimoStep (∅ : Finset Unit) 0 0 D 0 0 0 0 0 0 f d ((2 : ℝ) • d) 0 ∧
      totalEnergy (∅ : Finset Unit) 0 (0 : Op H) 0 0 0 0 = 0 ∧
      0 < ‖f‖ ∧ ‖d‖ = 1 / a * ‖f‖ := by
  dsimp only
  refine ⟨?_, ⟨?_, ?_, ?_⟩, ?_, ?_, ?_⟩
  · intro u
    simp [real_inner_smul_right]
  · simp [mid, smul_smul]
  · simp [coupledBankPort]
  · funext i
    simp [coupledBankNext, coupledStopStep, stopStep, LureSmallGain.clamp]
  · simp [totalEnergy, mechEnergy, bankEnergy]
  · exact norm_pos_iff.mpr (smul_ne_zero ha.ne' hd)
  · rw [norm_smul, Real.norm_eq_abs, abs_of_pos ha]
    field_simp

/-! ## Exact obstructions in Euclidean space -/

abbrev Plane := EuclideanSpace ℝ (Fin 2)

def pair (a b : ℝ) : Plane := WithLp.toLp 2 ![a, b]

private theorem dot (a b c d : ℝ) : ⟪pair a b, pair c d⟫ = a * c + b * d := by
  simp [PiLp.inner_apply, Fin.sum_univ_two, pair]
  ring

def singlePort (A : Op Plane) (a : ℝ) (c d : Plane) :=
  mimoPortEq {()} A (fun _ => a) (fun _ => 1) (fun _ => c) (fun _ => 0) d

theorem ce_m1_1_port_sign_failure_R2 :
    let b := pair (3 / 2) (-1 / 5)
    let d := pair (29 / 42) (64 / 105)
    singlePort (ContinuousLinearMap.id ℝ Plane) 10 (pair 1 (-1)) d = b ∧
      b 1 < 0 ∧ 0 < d 1 := by
  dsimp only
  refine ⟨?_, by norm_num [pair], by norm_num [pair]⟩
  norm_num [singlePort, mimoPortEq, coupledBankPort, coupledBankNext, coupledStopStep, dot,
    stopStep, LureSmallGain.clamp, min_def, max_def]
  apply PiLp.ext
  intro i
  fin_cases i <;> norm_num [pair]

/-- Only the sensing direction differs from the effort direction. Both inertia
and damping are the identity, stiffness and external force vanish. -/
theorem ce_m1_2_noncollocated_energy_growth :
    let c := pair 1 0
    let b := pair 0 1
    let Id := ContinuousLinearMap.id ℝ Plane
    ∃ v V d : Plane, ∃ n : ℝ,
      d = mid v V ∧ n = coupledStopStep 1 0 c d ∧
      Id (V - v) = (0 : Plane) - Id d - (4 * n) • b ∧
      mechEnergy Id 0 0 v + 4 * storage 0 = 5 / 2 ∧
      mechEnergy Id 0 d V + 4 * storage n = 29 / 4 ∧ (5 : ℝ) / 2 < 29 / 4 := by
  let a := Real.sqrt 2519 / 32
  have hs : a ^ 2 = 2519 / 1024 := by
    unfold a
    rw [div_pow, Real.sq_sqrt (by norm_num)]
    norm_num
  have h : 1 ≤ 2 * a / 3 := by
    have hn : 0 ≤ a := by unfold a; positivity
    nlinarith
  refine ⟨pair a (-51 / 32), pair (a / 3) (-307 / 96), pair (2 * a / 3) (-115 / 48), 1,
    ?_, ?_, ?_, ?_, ?_, by norm_num⟩
  · apply PiLp.ext
    intro i
    fin_cases i <;> norm_num [mid, pair]
    ring
  · simp only [coupledStopStep, dot, stopStep, LureSmallGain.clamp, zero_add, one_mul, zero_mul,
      add_zero]
    exact (min_eq_left (h.trans (le_max_right _ _))).symm
  · apply PiLp.ext
    intro i
    fin_cases i <;> norm_num [pair]
    ring
  · simp only [mechEnergy, ContinuousLinearMap.id_apply, zero_apply, inner_zero_right,
      dot, storage]
    nlinarith
  · simp only [mechEnergy, ContinuousLinearMap.id_apply, zero_apply, inner_zero_right,
      dot, storage]
    nlinarith

theorem ce_m1_3_singular_psd :
    LowerBound (0 : Op Plane) 0 ∧ pair 0 1 ≠ 0 ∧
      ∀ t, singlePort 0 1 (pair 1 0) (pair 0 t) = 0 := by
  refine ⟨by intro u; simp, ?_, fun t => ?_⟩
  · intro h
    have := congrArg (fun x : Plane => x 1) h
    norm_num [pair] at this
  · norm_num [singlePort, mimoPortEq, coupledBankPort, coupledBankNext, coupledStopStep,
      dot, stopStep, LureSmallGain.clamp]

def reflectionX : Op Plane :=
  ContinuousLinearMap.id ℝ Plane - (2 : ℝ) • (innerSL ℝ (pair 1 0)).smulRight (pair 1 0)

private theorem reflected (x y : ℝ) : reflectionX (pair x y) = pair (-x) y := by
  simp only [reflectionX, sub_apply, ContinuousLinearMap.id_apply,
    smul_apply, ContinuousLinearMap.smulRight_apply, innerSL_apply_apply, dot]
  apply PiLp.ext
  intro i
  fin_cases i <;> norm_num [pair]
  ring

theorem ce_m1_3_indefinite_three_roots :
    IsSymmetricOp reflectionX ∧ ⟪pair 1 0, reflectionX (pair 1 0)⟫ < 0 ∧
      0 < ⟪pair 0 1, reflectionX (pair 0 1)⟫ ∧
      ∀ t ∈ ({-2, 0, 2} : Finset ℝ), singlePort reflectionX 2 (pair 1 0) (pair t 0) = 0 := by
  refine ⟨?_, by norm_num [reflected, dot], by rw [reflected, dot]; norm_num, ?_⟩
  · intro u v
    simp only [reflectionX, sub_apply, ContinuousLinearMap.id_apply,
      smul_apply, ContinuousLinearMap.smulRight_apply, innerSL_apply_apply,
      inner_sub_right, inner_sub_left, real_inner_smul_left, real_inner_smul_right]
    rw [real_inner_comm (pair 1 0) u]
    ring
  intro t ht
  simp only [mem_insert, mem_singleton] at ht
  rcases ht with rfl | rfl | rfl <;>
    norm_num [singlePort, mimoPortEq, reflected, coupledBankPort, coupledBankNext,
      coupledStopStep, dot, stopStep, LureSmallGain.clamp, min_def, max_def] <;>
    apply PiLp.ext <;> intro i <;> fin_cases i <;> norm_num [pair]

theorem ce_m1_3_negative_weight_R2 :
    let Id := ContinuousLinearMap.id ℝ Plane
    LowerBound Id 1 ∧
      ∀ t ∈ ({-2, 0, 2} : Finset ℝ), singlePort Id (-2) (pair 1 0) (pair t 0) = 0 := by
  refine ⟨by intro u; simp, ?_⟩
  intro t ht
  simp only [mem_insert, mem_singleton] at ht
  rcases ht with rfl | rfl | rfl <;>
    norm_num [singlePort, mimoPortEq, coupledBankPort, coupledBankNext,
      coupledStopStep, dot, stopStep, LureSmallGain.clamp, min_def, max_def] <;>
    apply PiLp.ext <;> intro i <;> fin_cases i <;> norm_num [pair]

theorem ce_m1_4_hypercube_vs_ball_sqrt_k (k : ℕ) (hk : 1 ≤ k) :
    let z : EuclideanSpace ℝ (Fin k) := WithLp.toLp 2 (fun _ => (1 : ℝ))
    (∀ i, stopStep 1 0 (z i) = z i) ∧ ‖z‖ = Real.sqrt k ∧ ‖ballProj 1 z‖ = 1 ∧
      ‖z‖ / ‖ballProj 1 z‖ = Real.sqrt k := by
  intro z
  have hn : ‖z‖ = Real.sqrt k := by simp [EuclideanSpace.norm_eq, z]
  have h : 1 ≤ ‖z‖ := by rw [hn, Real.one_le_sqrt]; exact_mod_cast hk
  have hb : ‖ballProj 1 z‖ = 1 := by
    unfold ballProj
    split
    · exact le_antisymm ‹_› h
    · have hz : 0 < ‖z‖ := by linarith
      rw [norm_smul, Real.norm_eq_abs, abs_of_pos (by positivity), div_mul_cancel₀ _ hz.ne']
  exact ⟨by intro i; norm_num [z, stopStep, LureSmallGain.clamp], hn, hb, by rw [hb, div_one, hn]⟩

/-- Exponent n + 1 covers all positive integer powers, including the linear case. -/
def boucWenRate (A β γ : ℝ) (n : ℕ) (z u : ℝ) :=
  (A - γ * |z| ^ (n + 1)) * u - β * |u| * |z| ^ n * z

theorem ce_m1_4_bouc_wen_dissipation_identities (A β γ : ℝ) (n : ℕ) (z u : ℝ)
    (ha : A ≠ 0) (hd : A - γ * |z| ^ (n + 1) ≠ 0) :
    let rate := boucWenRate A β γ n z u
    z * u - z / A * rate =
      (γ * |z| ^ (n + 1) * z * u + β * |u| * |z| ^ n * z ^ 2) / A ∧
    z * u - z / (A - γ * |z| ^ (n + 1)) * rate =
      β * |u| * |z| ^ n * z ^ 2 / (A - γ * |z| ^ (n + 1)) := by
  dsimp only [boucWenRate]
  constructor <;> field_simp <;> ring

/-- At z = u = 1 and A = 2 the effective denominator is positive in both regimes. -/
theorem ce_m1_4_bouc_wen_regime_witnesses :
    let hard := boucWenRate 2 800 (-1100) 0 1 1
    let bad := boucWenRate 2 (-3 / 10) 1 0 1 1
    (800 : ℝ) + (-1100) = -300 ∧ (-300 : ℝ) < 0 ∧
      1 - 1 / 2 * hard < 0 ∧ 0 < 1 - 1 / (2 - (-1100)) * hard ∧
      (-3 : ℝ) / 10 + 1 = 7 / 10 ∧ (0 : ℝ) < 7 / 10 ∧
      0 < 1 - 1 / 2 * bad ∧ 1 - 1 / (2 - 1) * bad < 0 := by
  norm_num [boucWenRate]

theorem ce_m1_t6_rank_deficient_free_drift :
    let I := ({()} : Finset Unit)
    let c := fun _ : Unit => pair 1 0
    let x := fun t : ℕ => pair 0 t
    let v := fun _ : ℕ => pair 0 1
    effectiveModalGain I 1 c (pair 1 0) = 1 ∧ effectiveModalGain I 1 c (pair 0 1) = 0 ∧
      mimoTraj I (ContinuousLinearMap.id ℝ Plane) 0 0 1 1 c x v 0 0 ∧
      ∀ B : ℝ, ∃ t, B < ‖x t‖ := by
  dsimp only
  refine ⟨by simp only [effectiveModalGain, sum_singleton, Pi.one_apply, dot]; norm_num,
    by norm_num [effectiveModalGain, dot], ?_, ?_⟩
  · intro t
    have he : pair 0 (t + 1 : ℕ) - pair 0 t = pair 0 1 := by
      apply PiLp.ext
      intro i
      fin_cases i <;> norm_num [pair]
    refine ⟨?_, ?_, ?_⟩
    · rw [he, mid, ← two_smul ℝ, smul_smul]
      norm_num
    · simp [coupledBankPort]
    · rw [he]
      funext i
      norm_num [coupledBankNext, coupledStopStep, dot, stopStep, LureSmallGain.clamp]
  · intro B
    obtain ⟨t, ht⟩ := exists_nat_gt B
    refine ⟨t, ht.trans_le ?_⟩
    simpa [pair] using PiLp.norm_apply_le (pair 0 t) 1

end
end QICNLeanV2.MultivariableStopPassivity
