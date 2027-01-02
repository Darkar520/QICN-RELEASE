import QICNLeanV2.NonPassiveClosedLoopIQC
import QICNLeanV2.EllipsoidSynchronization

set_option linter.style.header false in
/-!
BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER ·
external_support_certified=false · external_holdout_used=false · human_review_signed=false
-/
namespace QICNLeanV2.RegionalIncrementalStop

open Finset StopPassivity MultivariableStopPassivity PlasticDissipationIQC NonPassiveClosedLoopIQC
open scoped RealInnerProductSpace
noncomputable section

variable {ι H : Type*} [NormedAddCommGroup H] [InnerProductSpace ℝ H]
variable {I : Finset ι} {α r : ι → ℝ} {c : ι → H}

theorem ce_v6_exit :
    let d : ℝ := 4
    3 < |d| ∧ stopStep 1 0 d = 1 ∧ d = plant 1 1 2 0 0 (-1) 0 10 ∧
    0 < 1 - (1 : ℝ) / 2 - 1 + 2 * rhoIn 1 3 := by
  norm_num [stopStep, LureSmallGain.clamp, plant, rhoIn, min_def, max_def]

theorem elastic_fibre (m : ι → ℝ) (hm : ∀ i, |m i| ≤ r i) (c : ι → H) :
    ∀ t : ℕ, (fun v => coupledBankNext r v c 0)^[t] m = m := by
  intro t
  apply Function.iterate_fixed
  ext i
  simp [coupledBankNext, coupledStopStep, stopStep, LureSmallGain.clamp,
    max_eq_right (abs_le.mp (hm i)).1, min_eq_right (abs_le.mp (hm i)).2]

/-- Any sequence of pre-projection points is realizable by subtracting the last state. -/
theorem prescribe_graph (z : ℕ → ℝ) (t : ℕ) :
    let m := stopStep 1 0 (z t)
    stopStep 1 m (z (t + 1) - m) = stopStep 1 0 (z (t + 1)) := by
  simp [stopStep]

def sat (z : ℝ) := stopStep 1 0 z

/-- Any finite collection of distinct noncurrent taps, on either side in time.
The witness has only one nonzero residual difference and hence also tests sums. -/
theorem fir_iff_zero (J : Finset ι) (h : ι → ℝ) :
    (∀ x y : ℝ, ∀ a b : ι → ℝ,
      0 ≤ (sat x - sat y - ∑ i ∈ J, h i * (sat (a i) - sat (b i))) *
        ((x - sat x) - (y - sat y))) ↔ ∀ i ∈ J, h i = 0 := by
  classical
  constructor
  · intro H i hi
    have test (x y : ℝ) := H x y (fun j => if j = i then 1 else 0) (fun _ => 0)
    have h0 : sat 0 = 0 := by norm_num [sat, stopStep, LureSmallGain.clamp, min_def, max_def]
    have h1 : sat 1 = 1 := by norm_num [sat, stopStep, LureSmallGain.clamp, min_def, max_def]
    have h2 : sat 2 = 1 := by norm_num [sat, stopStep, LureSmallGain.clamp, min_def, max_def]
    have A := test 2 1
    have B := test 1 2
    simp [apply_ite sat, h0, h1, h2, mul_ite, hi] at A B
    linarith
  · intro hh x y a b
    rw [sum_eq_zero (fun i hi => by rw [hh i hi, zero_mul]), sub_zero]
    have e := stop_incremental_storage (m := 0) (n := 0) (d := x) (e := y) zero_le_one
    unfold storage at e
    unfold sat
    linarith

theorem popov_exact (s m d : ℝ) :
    (s - m) ^ 2 ≤ (s - m) * d ↔ 0 ≤ (s - m) * (m + d - s) := by
  constructor <;> intro h <;> linarith

theorem joint_reset {m n r d e : ℝ} (hm : |m| ≤ r) (hn : |n| ≤ r)
    (hd : 2 * r ≤ d) (he : 2 * r ≤ e) : stopStep r m d = stopStep r n e := by
  unfold stopStep LureSmallGain.clamp
  rw [min_eq_left ((show r ≤ m+d by linarith [(abs_le.mp hm).1]).trans (le_max_right _ _)),
    min_eq_left ((show r ≤ n+e by linarith [(abs_le.mp hn).1]).trans (le_max_right _ _))]

def orbit (j : Bool) (t : ℕ) : ℝ × ℝ :=
  let i : Fin 6 := ⟨t % 6, Nat.mod_lt _ (by decide)⟩
  if j then ![(-39/2,-1/2),(20,1),(19,0),(39/2,1/2),(-20,-1),(-19,0)] i
  else ![(-121/8,-1),(15,1),(229/16,5/16),(121/8,1),(-15,-1),(-229/16,-5/16)] i

def drive (t : ℕ) : ℝ := ![40,9,27,-40,-9,-27] ⟨t % 6, Nat.mod_lt _ (by decide)⟩

def travel (j : Bool) (t : ℕ) := (orbit j (t + 1)).1 - (orbit j t).1

set_option maxHeartbeats 800000 in
-- Check all twelve rational transitions and six output gaps in one table.
theorem forced_cycle (t : ℕ) :
    (∀ j, let a := orbit j t
          let b := orbit j (t + 1)
          |a.2| ≤ 1 ∧ b.2 = stopStep 1 a.2 (travel j t) ∧
            b.1 = plant 0 1 5 a.1 0 (-b.2) (-a.2) (drive t)) ∧
    25 / 256 ≤ (travel true t - travel false t) ^ 2 := by
  have e : (t + 1) % 6 = (t % 6 + 1) % 6 := by omega
  have f : t % 6 = 0 ∨ t % 6 = 1 ∨ t % 6 = 2 ∨ t % 6 = 3 ∨ t % 6 = 4 ∨ t % 6 = 5 := by omega
  rcases f with h|h|h|h|h|h <;>
    norm_num [travel, orbit, drive, e, h, Bool.forall_bool, plant, stopStep,
      LureSmallGain.clamp, min_def, max_def, Matrix.cons_val]

theorem incremental_energy_growth (T : ℕ) :
    let q := fun t => (travel true t - travel false t) ^ 2
    25 * (T : ℝ) / 256 ≤ ∑ t ∈ range T, q t ∧
    ∑ t ∈ range (6 * T), q t = 11275 * (T : ℝ) / 64 := by
  intro q
  have period : ∑ t ∈ range 6, q t = 11275 / 64 := by
    norm_num [sum_range_succ, q, travel, orbit, Matrix.cons_val]
  induction T with
  | zero => simp
  | succ t ih =>
    have per (j : Bool) (i : ℕ) : orbit j (6 * t + i) = orbit j i := by
      unfold orbit
      simp
    have shift (i : ℕ) : q (6 * t + i) = q i := by
      simp only [q, travel, Nat.add_assoc, per]
    rw [sum_range_succ, Nat.cast_succ, Nat.mul_succ, sum_range_add, ih.2]
    simp only [shift, period]
    constructor
    · have e : 25 / 256 ≤ q t := (forced_cycle t).2
      linarith [ih.1]
    · ring

theorem convex_exact [CompleteSpace H] {K : Set H} (hne : K.Nonempty)
    (hc : IsClosed K) (hv : Convex ℝ K) (x y d e : H) :
    let s := vecConvexProj K hne hc hv (x + d) - vecConvexProj K hne hc hv (y + e)
    let u := x - y
    let p := u + (d - e) - s
    0 ≤ ⟪p, s⟫ ∧
    ⟪s, d - e⟫ = vecEnergy s - vecEnergy u + vecEnergy (s - u) + ⟪p, s⟫ := by
  intro s u p
  have E : ⟪s, d - e⟫ = vecEnergy s - vecEnergy u + vecEnergy (s - u) + ⟪p, s⟫ := by
    simp only [p, vecEnergy, norm_sub_sq_real, inner_sub_left, inner_add_left,
      real_inner_self_eq_norm_sq, real_inner_comm u s, real_inner_comm (d - e) s]
    ring
  have l : vecEnergy s - vecEnergy u + vecEnergy (s - u) ≤ ⟪s, d - e⟫ :=
    convexStop_incremental_storage hne hc hv x y d e
  exact ⟨by linarith, E⟩

theorem incremental_gain (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i ∈ I, 0 ≤ r i)
    (m n : ℕ → ι → ℝ) (d e : ℕ → H) (W w : ℕ → ℝ) (g μ : ℝ)
    (hm : ∀ t, m (t + 1) = coupledBankNext r (m t) c (d t))
    (hn : ∀ t, n (t + 1) = coupledBankNext r (n t) c (e t))
    (plantIQC : ∀ t, W (t + 1) - W t +
      ⟪coupledBankPort I α c (m (t + 1) - n (t + 1)), d t - e t⟫ +
      μ * ‖d t - e t‖ ^ 2 ≤ g * (w t) ^ 2) (T : ℕ) :
    let u := fun t => m t - n t
    W T + bankEnergy I α (u T) +
      ∑ t ∈ range T, (μ * ‖d t - e t‖ ^ 2 + bankEnergy I α (u (t + 1) - u t)) ≤
      W 0 + bankEnergy I α (u 0) + g * ∑ t ∈ range T, (w t) ^ 2 := by
  intro u
  induction T with
  | zero => simp
  | succ t ih =>
    have l := coupledBank_incremental_storage ha hr (m t) (n t) c (d t) (e t)
    dsimp only at l
    rw [← hm, ← hn] at l
    rw [sum_range_succ, sum_range_succ]
    unfold u at ih ⊢
    linarith only [l, ih, plantIQC t]

/-- z is the free displacement after subtracting the current memory force.
The only nonlinear term left is the change in port. -/
theorem hilbert_predictor (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i ∈ I, 0 ≤ r i)
    {b : ℝ} (hb : 0 ≤ b) (m : ι → ℝ) (d z : H)
    (step : z = d + b • (coupledBankPort I α c (coupledBankNext r m c d) -
      coupledBankPort I α c (coupledBankNext r m c 0))) : ‖d‖ ≤ ‖z‖ := by
  have l := coupledBankPort_monotone ha hr m c d 0
  rw [sub_zero] at l
  have h := real_inner_le_norm z d
  rw [step, inner_add_left, real_inner_smul_left, real_inner_self_eq_norm_sq, ← step] at h
  nlinarith [mul_nonneg hb l, norm_nonneg z]

variable {V w u : ℕ → ℝ} {g η E D : ℝ}

theorem energy_tube (hg : 0 ≤ g) (hη : 0 < η)
    (predict : ∀ t, V t + g * (w t) ^ 2 ≤ E → u t ≤ D)
    (balance : ∀ t, u t ≤ D → V (t + 1) + η * (u t) ^ 2 ≤ V t + g * (w t) ^ 2)
    (T : ℕ) (afford : V 0 + g * ∑ t ∈ range T, (w t) ^ 2 ≤ E) :
    (∀ t < T, u t ≤ D) ∧
    V T + η * ∑ t ∈ range T, (u t) ^ 2 ≤ V 0 + g * ∑ t ∈ range T, (w t) ^ 2 := by
  induction T with
  | zero => simp
  | succ t ih =>
    rw [sum_range_succ] at afford
    obtain ⟨prev, bound⟩ := ih (by linarith [mul_nonneg hg (sq_nonneg (w t))])
    have hn : 0 ≤ ∑ i ∈ range t, (u i) ^ 2 := sum_nonneg fun _ _ => sq_nonneg _
    have ht := predict t (by linarith [mul_nonneg hη.le hn])
    rw [sum_range_succ, sum_range_succ]
    exact ⟨fun i hi => (Nat.lt_or_eq_of_le (Nat.le_of_lt_succ hi)).elim (prev i)
      (fun e => e.symm ▸ ht), by linarith [balance t ht]⟩

theorem persistent_tube {q L : ℝ} (hq : 0 ≤ q)
    (initial : V 0 ≤ E) (predict : ∀ t, V t ≤ E → u t ≤ D)
    (decay : ∀ t, u t ≤ D → V (t + 1) ≤ q * V t + L)
    (reserve : L ≤ (1 - q) * E) (t : ℕ) : V t ≤ E ∧ u t ≤ D := by
  have bound : V t ≤ E := by
    induction t with
    | zero => exact initial
    | succ t ih =>
      linarith only [decay t (predict t ih), mul_le_mul_of_nonneg_left ih hq, reserve]
  exact ⟨bound, predict t bound⟩

theorem cycle_reachable (j : Bool) :
    let x := if j then (-20 : ℝ) else -121/8
    let u := if j then (-35 : ℝ) else -241/8
    let v := if j then (-17 : ℝ) else -161/8
    let b := orbit j 0
    stopStep 1 0 x = -1 ∧ x = plant 0 1 5 0 0 1 0 u ∧
    b.2 = stopStep 1 (-1) (b.1 - x) ∧ b.1 = plant 0 1 5 x 0 (-b.2) 1 v := by
  cases j <;> norm_num [orbit, plant, stopStep, LureSmallGain.clamp,
    min_def, max_def, Matrix.cons_val]

/-- Popov stability holds for the entire gain ray including the periodic example. -/
theorem family_popov {B m x y w : ℝ} (hb : 0 ≤ B) (hm : |m| ≤ 1)
    (hy : y = plant 0 1 B x 0 (-stopStep 1 m (y - x)) (-m) w) :
    storage y + B * storage (stopStep 1 m (y - x)) + (y - x) ^ 2 / 4 ≤
      storage x + B * storage m + w ^ 2 := by
  have u := stop_storage (m := m) (d := y - x) zero_le_one
  have v := (stop_motion (d := y - x) zero_le_one (abs_le.mp hm).1 (abs_le.mp hm).2).1
  unfold storage at u ⊢
  unfold plant at hy
  linarith only [congrArg (fun z => z * (y - x)) hy, mul_le_mul_of_nonneg_left u hb,
    mul_le_mul_of_nonneg_left v hb, mul_nonneg hb (sq_nonneg (stopStep 1 m (y-x) - m)),
    sq_nonneg (w - (y - x) / 2)]

/-- One step, possibly distinct inputs. Positive normal lengths yield a strict factor. -/
theorem curved_contraction {x y s t : H} {a b : ℝ}
    (hx : a * ‖s - t‖ ^ 2 ≤ ⟪x - s, s - t⟫)
    (hy : b * ‖s - t‖ ^ 2 ≤ ⟪y - t, t - s⟫) :
    (1 + a + b) * ‖s - t‖ ≤ ‖x - y‖ := by
  rw [← neg_sub s t, inner_neg_right] at hy
  have h := real_inner_le_norm (x - y) (s - t)
  rw [inner_sub_left] at hx hy h
  have e := real_inner_self_eq_norm_sq (s - t)
  rw [inner_sub_left] at e
  rcases (norm_nonneg (s - t)).eq_or_lt with he|he
  · rw [← he, mul_zero]
    exact norm_nonneg _
  apply le_of_mul_le_mul_right _ he
  linarith only [hx, hy, h, e]

theorem hilbert_invariance {a b μ κ : ℝ} {W : ℕ → ℝ} {m : ℕ → ι → ℝ}
    {d f z : ℕ → H} {R : ι → ℝ}
    (L : Loop I α r c a b g μ W m d f)
    (free : ∀ t, z t = d t + (a + b) •
      (coupledBankPort I α c (coupledBankNext r (m t) c (d t)) -
       coupledBankPort I α c (coupledBankNext r (m t) c 0)))
    (control : ∀ t, budget I α a W m t + g * ‖f t‖ ^ 2 ≤ E → ‖z t‖ ≤ D)
    (channels : ∀ i ∈ I, ‖c i‖ * D ≤ R i) (hr : ∀ i ∈ I, 0 < R i)
    (frame : ∀ y, κ * ‖y‖ ^ 2 ≤ regional I α r R c y) (pos : 0 < μ + a * κ)
    (T : ℕ) (afford : budget I α a W m 0 + g * ∑ t ∈ range T, ‖f t‖ ^ 2 ≤ E) :
    (∀ t < T, ‖d t‖ ≤ D) ∧ budget I α a W m T + (μ + a * κ) * ∑ t ∈ range T, ‖d t‖ ^ 2 ≤
      budget I α a W m 0 + g * ∑ t ∈ range T, ‖f t‖ ^ 2 := by
  have rad (i) (hi : i ∈ I) := (abs_nonneg _).trans (L.mem 0 i hi)
  refine energy_tube (u := fun t => ‖d t‖) (w := fun t => ‖f t‖)
    (V := budget I α a W m) L.gain pos (fun t h =>
      (hilbert_predictor L.weights rad (add_nonneg L.level L.diff) _ _ _ (free t)).trans
        (control t h)) ?_ T afford
  intro t ht
  have credit := (frame (d t)).trans (regional_input_strict_passivity L.weights rad hr (d t)
    (fun i hi => (abs_real_inner_le_norm (c i) (d t)).trans
      ((mul_le_mul_of_nonneg_left ht (norm_nonneg _)).trans (channels i hi))))
  have h := hybrid_step L.weights L.level L.diff (m t) (L.mem t) c (d t)
  dsimp only at h
  rw [← L.step t] at h
  have u : 0 ≤ motion I α (m t) (m (t + 1)) :=
    sum_nonneg fun i hi => mul_nonneg (L.weights i hi) (sq_nonneg _)
  unfold budget
  linarith only [L.plant t, h, mul_nonneg L.diff u, mul_le_mul_of_nonneg_left credit L.level]

theorem bank_exact (m n : ι → ℝ) (c : ι → H) (d e : H) (I : Finset ι) (α r : ι → ℝ) :
    let s := coupledBankNext r m c d - coupledBankNext r n c e
    let u := m - n
    ⟪coupledBankPort I α c s, d - e⟫ =
      bankEnergy I α s - bankEnergy I α u + bankEnergy I α (s - u) +
        ∑ i ∈ I, α i * s i * (u i + ⟪c i, d - e⟫ - s i) := by
  intro s u
  simp only [coupledBankPort, sum_inner, real_inner_smul_left, bankEnergy,
    ← sum_sub_distrib, ← sum_add_distrib]
  apply sum_congr rfl
  intro i _
  rw [Pi.sub_apply]
  unfold storage
  ring

end
end QICNLeanV2.RegionalIncrementalStop
