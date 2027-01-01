import QICNLeanV2.MultivariableStopPassivity

set_option linter.style.header false in
/-!
BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER ·
external_support_certified=false · external_holdout_used=false · human_review_signed=false
-/
namespace QICNLeanV2.PlasticDissipationIQC

open StopPassivity PureIntegratorStopPassivity MultivariableStopPassivity Finset
open scoped RealInnerProductSpace
noncomputable section

variable {ι H : Type*} [NormedAddCommGroup H] [InnerProductSpace ℝ H]
variable {I : Finset ι} {α r : ι → ℝ} {c : ι → H} {a b : ℝ}

section Convex
variable [CompleteSpace H] {K : Set H}
/-- Causal FIR on the state paired with the plastic residual. The initial
history may consist of arbitrary admissible points. -/
theorem convexStop_fir_residual (hne : K.Nonempty) (hc : IsClosed K) (hv : Convex ℝ K)
    (m d : H) (J : Finset ι) (w : ι → ℝ) (p : ι → H)
    (hw : ∀ i ∈ J, 0 ≤ w i) (hp : ∀ i ∈ J, p i ∈ K) (unit : ∑ i ∈ J, w i = 1) :
    let s := vecConvexProj K hne hc hv (m + d)
    0 ≤ ⟪s - ∑ i ∈ J, w i • p i, m + d - s⟫ := by
  intro s
  rw [real_inner_comm, inner_sub_right, inner_sum]
  apply sub_nonneg.mpr
  calc
    _ ≤ ∑ i ∈ J, w i * ⟪m + d - s, s⟫ := by
      apply sum_le_sum
      intro i hi
      rw [real_inner_smul_right]
      apply mul_le_mul_of_nonneg_left _ (hw i hi)
      have e : ⟪m + d - s, p i - s⟫ ≤ 0 := (vecConvexProj_spec hne hc hv _).2 _ (hp i hi)
      rwa [inner_sub_right, sub_nonpos] at e
    _ = _ := by rw [← sum_mul, unit, one_mul]


/-- Any admissible past state can test the present normal, including varying lags. -/
theorem convexStop_lag_iqc (hne : K.Nonempty) (hc : IsClosed K) (hv : Convex ℝ K)
    (m d p : H) (hp : p ∈ K) :
    let s := vecConvexProj K hne hc hv (m + d)
    ⟪s - p, s - m⟫ ≤ ⟪s - p, d⟫ := by
  intro s
  have h : ⟪m + d - s, p - s⟫ ≤ 0 := (vecConvexProj_spec hne hc hv (m + d)).2 p hp
  rw [← neg_sub s p, inner_neg_right, real_inner_comm, inner_sub_right, inner_add_right] at h
  rw [inner_sub_right]
  linarith

theorem convexStop_difference_iqc (hne : K.Nonempty) (hc : IsClosed K) (hv : Convex ℝ K)
    (m d : H) (hm : m ∈ K) :
    let s := vecConvexProj K hne hc hv (m + d)
    ‖s - m‖ ^ 2 ≤ ⟪s - m, d⟫ := by
  simpa only [real_inner_self_eq_norm_sq] using convexStop_lag_iqc hne hc hv m d m hm

theorem convexStop_popov_iqc (h0 : (0 : H) ∈ K) (hc : IsClosed K) (hv : Convex ℝ K)
    (ha : 0 ≤ a) (hb : 0 ≤ b) (m d : ℕ → H) (hm : ∀ t, m t ∈ K)
    (step : ∀ t, m (t + 1) = vecConvexProj K ⟨0, h0⟩ hc hv (m t + d t)) (T : ℕ) :
    a * (vecEnergy (m T) - vecEnergy (m 0)) +
      (a / 2 + b) * ∑ t ∈ range T, ‖m (t + 1) - m t‖ ^ 2 ≤
    ∑ t ∈ range T, (a * ⟪m (t + 1), d t⟫ + b * ⟪m (t + 1) - m t, d t⟫) := by
  induction T with
  | zero => simp
  | succ t ih =>
    rw [sum_range_succ, sum_range_succ, step t]
    have u := convexStop_storage h0 hc hv (m t) (d t)
    have v := convexStop_difference_iqc ⟨0, h0⟩ hc hv (m t) (d t) (hm t)
    dsimp only [vecEnergy] at u v ih ⊢
    linarith only [ih, mul_le_mul_of_nonneg_left u ha, mul_le_mul_of_nonneg_left v hb]

end Convex

def motion (I : Finset ι) (α m n : ι → ℝ) := ∑ i ∈ I, α i * (n i - m i)^2

def rayBound (I : Finset ι) (α : ι → ℝ) (c : ι → H) (G : ℝ) :=
  ∀ u, ⟪gram I α c u, u⟫ ≤ G * ‖u‖ ^ 2

theorem trace_rayBound (ha : ∀ i ∈ I, 0 ≤ α i) (c : ι → H) :
    rayBound I α c (∑ i ∈ I, α i * ‖c i‖ ^ 2) := by
  intro u
  simp only [gram, coupledBankPort, sum_inner, real_inner_smul_left, sum_mul]
  apply sum_le_sum
  intro i hi
  rw [mul_assoc, ← sq, mul_assoc, ← mul_pow]
  exact mul_le_mul_of_nonneg_left (by
    rw [← sq_abs]
    exact pow_le_pow_left₀ (abs_nonneg _) (abs_real_inner_le_norm _ _) _) (ha i hi)

/-- The synthesis bound holds exactly for Gram upper bounds, including G = 0. -/
theorem synthesis_iff_rayBound (ha : ∀ i ∈ I, 0 ≤ α i) (c : ι → H) {G : ℝ} (hg : 0 ≤ G) :
    (∀ z, ‖coupledBankPort I α c z‖ ^ 2 ≤ G * ∑ i ∈ I, α i * z i ^ 2) ↔
      rayBound I α c G := by
  have gramEq (u : H) : ⟪gram I α c u, u⟫ = ∑ i ∈ I, α i * ⟪c i, u⟫ ^ 2 := by
    simp only [gram, coupledBankPort, sum_inner, real_inner_smul_left, sq, mul_assoc]
  constructor
  · intro h u
    have e : ‖gram I α c u‖ ^ 2 ≤ G * ⟪gram I α c u, u⟫ := by
      rw [gramEq]
      exact h _
    by_contra! hlt
    have hp := lt_of_le_of_lt (mul_nonneg hg (sq_nonneg _)) hlt
    have hh := pow_le_pow_left₀ hp.le (real_inner_le_norm (gram I α c u) u) 2
    rw [mul_pow] at hh
    nlinarith only [hh, mul_le_mul_of_nonneg_right e (sq_nonneg ‖u‖),
      mul_lt_mul_of_pos_left hlt hp]
  intro h z
  let u := coupledBankPort I α c z
  have e (t : ℝ) : 2*t*‖u‖^2 ≤ t^2 * (∑ i ∈ I, α i * z i^2) + G*‖u‖^2 := by
    have eq : ‖u‖^2 = ∑ i ∈ I, α i * z i * ⟪c i, u⟫ := by
      rw [← real_inner_self_eq_norm_sq]
      exact sum_inner .. |>.trans (by simp only [real_inner_smul_left])
    apply le_trans _ (add_le_add_right (h u) _)
    rw [gramEq, eq, mul_sum, mul_sum, ← sum_add_distrib]
    apply sum_le_sum
    intro i hi
    nlinarith only [mul_nonneg (ha i hi) (sq_nonneg (t * z i - ⟪c i, u⟫))]
  by_cases hp : 0 < G
  · exact le_of_mul_le_mul_left (by linarith only [e G]) hp
  have ez := le_antisymm (le_of_not_gt hp) hg
  subst G
  let A := ∑ i ∈ I, α i * z i ^ 2
  have hA : 0 ≤ A := sum_nonneg fun i hi => mul_nonneg (ha i hi) (sq_nonneg _)
  have ha' : 0 < A + 1 := by positivity
  have ee := e (‖u‖^2 / (A+1))
  change 2 * _ * _ ≤ _ * A + _ at ee
  field_simp at ee
  change ‖u‖^2 ≤ _
  rw [zero_mul]
  nlinarith [mul_nonneg hA (sq_nonneg (‖u‖^2))]

theorem coupledBank_difference_iqc (ha : ∀ i ∈ I, 0 ≤ α i) (m : ι → ℝ)
    (hm : ∀ i ∈ I, |m i| ≤ r i) (d : H) {G : ℝ} (hg : 0 ≤ G) (h : rayBound I α c G) :
    let n := coupledBankNext r m c d
    let p := coupledBankPort I α c n - coupledBankPort I α c m
    motion I α m n ≤ ⟪p, d⟫ ∧ ‖p‖^2 ≤ G * motion I α m n := by
  intro n p
  have eq : p = coupledBankPort I α c (n - m) := by
    simp only [p, coupledBankPort, Pi.sub_apply, mul_sub, sub_smul, sum_sub_distrib]
  rw [eq]
  refine ⟨?_, (synthesis_iff_rayBound ha c hg).mpr h (n - m)⟩
  simp only [coupledBankPort, sum_inner, real_inner_smul_left, Pi.sub_apply, motion, mul_assoc]
  apply sum_le_sum
  intro i hi
  have e := hm i hi
  exact mul_le_mul_of_nonneg_left (stop_motion ((abs_nonneg _).trans e)
    (abs_le.mp e).1 (abs_le.mp e).2).1 (ha i hi)

def huber (r z : ℝ) := if |z| ≤ r then z ^ 2 / 2 else r * |z| - r ^ 2 / 2

def rhoIn (r D : ℝ) := if D ≤ r then 1 / 2 else r / D - r ^ 2 / (2 * D ^ 2)

theorem huber_quadratic_lower_bound {R D z : ℝ} (hr : 0 ≤ R) (hd : 0 < D) (hz : |z| ≤ D) :
    rhoIn R D * z ^ 2 ≤ huber R z ∧ huber R D = rhoIn R D * D ^ 2 := by
  unfold rhoIn huber
  rw [abs_of_pos hd]
  split_ifs with e f g
  · constructor <;> linarith
  · exact False.elim (f (hz.trans e))
  · constructor
    · field_simp
      nlinarith only [sq_nonneg ((D - R)*z)]
    · field_simp
  constructor
  · rw [← sq_abs z]
    field_simp
    have h := mul_nonneg (mul_nonneg hr (sub_nonneg.mpr hz))
      (add_nonneg (mul_nonneg hd.le (sub_nonneg.mpr (le_of_not_ge g)))
        (mul_nonneg (sub_nonneg.mpr (le_of_not_ge e)) (abs_nonneg z)))
    linarith only [h]
  · field_simp

theorem huber_sharp {R D k : ℝ} (hr : 0 ≤ R) (hd : 0 < D) :
    (∀ z : ℝ, |z| ≤ D → k * z ^ 2 ≤ huber R z) ↔ k ≤ rhoIn R D := by
  constructor
  · intro h
    have e : |D| ≤ D := (abs_of_pos hd).le
    exact le_of_mul_le_mul_right ((h D e).trans_eq
      (huber_quadratic_lower_bound hr hd e).2) (by positivity : 0 < D ^ 2)
  intro h z hz
  exact (mul_le_mul_of_nonneg_right h (sq_nonneg z)).trans
    (huber_quadratic_lower_bound hr hd hz).1

/-- On a ball the scalar envelope is sharp along radial lines. -/
theorem ballStop_huber_iqc {R : ℝ} (hr : 0 ≤ R) (m d : H) :
    let s := ballStopStep R m d
    vecEnergy s - vecEnergy m + huber R ‖d‖ ≤ ⟪s, d⟫ := by
  intro s
  have e := ballStop_exact_dissipation hr m d
  change _ - (vecEnergy s - _) = vecEnergy (s - m) + R * ‖m + d - s‖ at e
  have t := norm_add_le (s - m) (m + d - s)
  rw [show s - m + (m + d - s) = d by abel] at t
  unfold huber
  rw [abs_of_nonneg (norm_nonneg _)]
  unfold vecEnergy at *
  split
  next h =>
    linarith only [e, mul_le_mul_of_nonneg_left t (norm_nonneg d),
      mul_le_mul_of_nonneg_right h (norm_nonneg (m + d - s)), sq_nonneg (‖s - m‖ - ‖d‖)]
  next =>
    linarith only [e, mul_le_mul_of_nonneg_left t hr, sq_nonneg (‖s - m‖ - R)]

def loss (I : Finset ι) (α r : ι → ℝ) (c : ι → H) (d : H) :=
  ∑ i ∈ I, α i * huber (r i) ⟪c i, d⟫

def supply (I : Finset ι) (α : ι → ℝ) (c : ι → H) (a b : ℝ) (m n : ι → ℝ) (d : H) :=
  a * ⟪coupledBankPort I α c n, d⟫ +
  b * ⟪coupledBankPort I α c n - coupledBankPort I α c m, d⟫

theorem hybrid_step (ha : ∀ i ∈ I, 0 ≤ α i) (ha₀ : 0 ≤ a) (hb : 0 ≤ b)
    (m : ι → ℝ) (hm : ∀ i ∈ I, |m i| ≤ r i) (c : ι → H) (d : H) :
    let n := coupledBankNext r m c d
    a * (bankEnergy I α n - bankEnergy I α m + loss I α r c d) +
      b * motion I α m n ≤ supply I α c a b m n d := by
  intro n
  have hr (i) (hi : i ∈ I) := (abs_nonneg _).trans (hm i hi)
  have e := coupledBank_exact_dissipation α hr m c d
  change _ - (bankEnergy I α n - _) = bankEnergy I α (n - m) + plastic I α r c m n d at e
  have u : loss I α r c d ≤ bankEnergy I α (n - m) + plastic I α r c m n d := by
    unfold loss bankEnergy plastic
    rw [← sum_add_distrib]
    apply sum_le_sum
    intro i hi
    rw [mul_assoc, ← mul_add]
    exact mul_le_mul_of_nonneg_left
      (stop_huber_lower_bound (hr i hi) (hm i hi) ⟪c i, d⟫) (ha i hi)
  have v := (coupledBank_difference_iqc ha m hm d
    (sum_nonneg fun i hi => mul_nonneg (ha i hi) (sq_nonneg _)) (trace_rayBound ha c)).1
  exact add_le_add (mul_le_mul_of_nonneg_left (by linarith only [e, u]) ha₀)
    (mul_le_mul_of_nonneg_left v hb)

theorem coupledBank_popov_huber_iqc (ha : ∀ i ∈ I, 0 ≤ α i) (ha₀ : 0 ≤ a) (hb : 0 ≤ b)
    (m : ℕ → ι → ℝ) (d : ℕ → H) (hm : ∀ t i, i ∈ I → |m t i| ≤ r i)
    (step : ∀ t, m (t + 1) = coupledBankNext r (m t) c (d t)) (T : ℕ) :
    a * (bankEnergy I α (m T) - bankEnergy I α (m 0)) +
      a * ∑ t ∈ range T, loss I α r c (d t) ≤
    ∑ t ∈ range T, (supply I α c a b (m t) (m (t + 1)) (d t) -
      b * motion I α (m t) (m (t + 1))) := by
  induction T with
  | zero => simp
  | succ t ih =>
    rw [sum_range_succ, sum_range_succ, step t]
    have h := hybrid_step ha ha₀ hb (m t) (hm t) c (d t)
    dsimp only at h
    linarith only [h, ih]

def regional (I : Finset ι) (α r D : ι → ℝ) (c : ι → H) (d : H) :=
  ∑ i ∈ I, α i * rhoIn (r i) (D i) * ⟪c i, d⟫ ^ 2

theorem regional_input_strict_passivity {D : ι → ℝ} (ha : ∀ i ∈ I, 0 ≤ α i)
    (hr : ∀ i ∈ I, 0 ≤ r i) (hd : ∀ i ∈ I, 0 < D i)
    (d : H) (hz : ∀ i ∈ I, |⟪c i, d⟫| ≤ D i) :
    regional I α r D c d ≤ loss I α r c d := by
  apply sum_le_sum
  intro i hi
  rw [mul_assoc]
  exact mul_le_mul_of_nonneg_left
    (huber_quadratic_lower_bound (hr i hi) (hd i hi) (hz i hi)).1 (ha i hi)

theorem ce_v5_no_global_quadratic_input_passivity {R ν : ℝ} (hr : 0 < R) (hn : 0 < ν) :
    ∃ d : ℝ, huber R d < ν * d ^ 2 ∧
      stopStep R 0 d * d - (storage (stopStep R 0 d) - storage 0) = huber R d := by
  let d := R + R / ν
  have e : R < d := lt_add_of_pos_right _ (by positivity)
  have hd := hr.trans e
  have h : R < ν * d := by unfold d; field_simp; nlinarith
  refine ⟨d, ?_⟩
  simp only [huber, abs_of_pos hd, if_neg (not_le.mpr e), stopStep, LureSmallGain.clamp,
    zero_add, max_eq_right (show -R ≤ d by linarith), min_eq_left e.le, storage]
  constructor
  · nlinarith [mul_lt_mul_of_pos_right h hd]
  · ring

theorem ce_v5_popov_difference_multiplier_fails_incrementally :
    let v := (stopStep 1 1 1 - 1) - (stopStep 1 (1/2) (1/2) - 1/2)
    v ^ 2 = 1/4 ∧ v * (1 - 1/2) = -1/4 ∧ v * (1 - 1/2) < v ^ 2 := by
  norm_num [stopStep, LureSmallGain.clamp, min_def, max_def]

end
end QICNLeanV2.PlasticDissipationIQC
