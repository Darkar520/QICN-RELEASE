import QICNLeanV2.PlasticDissipationIQC

set_option linter.style.header false in
/-!
BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER ·
external_support_certified=false · external_holdout_used=false · human_review_signed=false
-/
namespace QICNLeanV2.NonPassiveClosedLoopIQC

open Finset StopPassivity MultivariableStopPassivity PlasticDissipationIQC
open scoped RealInnerProductSpace
noncomputable section

variable {ι H : Type*} [NormedAddCommGroup H] [InnerProductSpace ℝ H]
variable {I : Finset ι} {α r : ι → ℝ} {c : ι → H} {a b g μ κ : ℝ}
variable {W : ℕ → ℝ} {m : ℕ → ι → ℝ} {d w : ℕ → H}

/-- W may depend on the plant state and filter history. A negative μ denotes shortage. -/
structure Loop (I : Finset ι) (α r : ι → ℝ) (c : ι → H) (a b g μ : ℝ)
    (W : ℕ → ℝ) (m : ℕ → ι → ℝ) (d w : ℕ → H) : Prop where
  weights : ∀ i ∈ I, 0 ≤ α i
  level : 0 ≤ a
  diff : 0 ≤ b
  gain : 0 ≤ g
  energy : ∀ t, 0 ≤ W t
  mem : ∀ t i, i ∈ I → |m t i| ≤ r i
  step : ∀ t, m (t + 1) = coupledBankNext r (m t) c (d t)
  plant : ∀ t, W (t + 1) - W t + supply I α c a b (m t) (m (t + 1)) (d t) +
    μ * ‖d t‖ ^ 2 ≤ g * ‖w t‖ ^ 2

def budget (I : Finset ι) (α : ι → ℝ) (a : ℝ) (W : ℕ → ℝ)
    (m : ℕ → ι → ℝ) (t : ℕ) := W t + a * bankEnergy I α (m t)

def Stable (I : Finset ι) (α : ι → ℝ) (a g η : ℝ) (W : ℕ → ℝ)
    (m : ℕ → ι → ℝ) (d w : ℕ → H) :=
  ∀ T : ℕ, let e := budget I α a W m
    0 ≤ e T ∧ e T + η * ∑ t ∈ range T, ‖d t‖ ^ 2 ≤ e 0 + g * ∑ t ∈ range T, ‖w t‖ ^ 2 ∧
    ∑ t ∈ range T, ‖d t‖ ^ 2 ≤ e 0 / η + g / η * ∑ t ∈ range T, ‖w t‖ ^ 2

theorem compensated (L : Loop I α r c a b g μ W m d w)
    (credit : ∀ t, κ * ‖d t‖ ^ 2 ≤ loss I α r c (d t)) (pos : 0 < μ + a * κ) :
    Stable I α a g (μ + a * κ) W m d w := by
  intro T
  let E := budget I α a W m
  have ep : 0 ≤ E T := add_nonneg (L.energy T) (mul_nonneg L.level
    (sum_nonneg fun i hi => mul_nonneg (L.weights i hi) (by unfold storage; positivity)))
  have bound (n : ℕ) : E n + (μ + a * κ) * ∑ t ∈ range n, ‖d t‖ ^ 2 ≤
      E 0 + g * ∑ t ∈ range n, ‖w t‖ ^ 2 := by
    induction n with
    | zero => simp
    | succ t ih =>
      have h := hybrid_step L.weights L.level L.diff (m t) (L.mem t) c (d t)
      dsimp only at h
      rw [← L.step t] at h
      have u : 0 ≤ motion I α (m t) (m (t + 1)) :=
        sum_nonneg fun i hi => mul_nonneg (L.weights i hi) (sq_nonneg _)
      rw [sum_range_succ, sum_range_succ]
      unfold E budget at ih ⊢
      linarith only [ih, L.plant t, h, mul_nonneg L.diff u,
        mul_le_mul_of_nonneg_left (credit t) L.level]
  refine ⟨ep, bound T, ?_⟩
  rw [div_mul_eq_mul_div, ← add_div, le_div_iff₀ pos]
  change _ ≤ E 0 + _
  linarith only [ep, bound T]

theorem iqc_closed_loop_l2_stability (L : Loop I α r c a b g μ W m d w)
    (pos : 0 < μ) : Stable I α a g μ W m d w := by
  have h (t : ℕ) : 0 * ‖d t‖ ^ 2 ≤ loss I α r c (d t) := by
    rw [zero_mul]
    apply sum_nonneg
    intro i hi
    apply mul_nonneg (L.weights i hi)
    have hr := (abs_nonneg _).trans (L.mem t i hi)
    unfold huber
    split
    · positivity
    next e => nlinarith [mul_le_mul_of_nonneg_left (le_of_not_ge e) hr]
  simpa using compensated L h (by simpa using pos)

theorem huber_shortage_compensation_stability (L : Loop I α r c a b g μ W m d w)
    {D : ι → ℝ} (hd : ∀ i ∈ I, 0 < D i) (region : ∀ t i, i ∈ I → |⟪c i, d t⟫| ≤ D i)
    (frame : ∀ z, κ * ‖z‖ ^ 2 ≤ regional I α r D c z) (margin : 0 < μ + a * κ) :
    Stable I α a g (μ + a * κ) W m d w :=
  compensated L (fun t => (frame _).trans (regional_input_strict_passivity L.weights
    (fun i hi => (abs_nonneg _).trans (L.mem t i hi)) hd (d t) (region t))) margin

/-- Signed Popov plant. u is the negative new force and v the previous input. -/
def plant (p K B x old u v w : ℝ) := (1 - K) * x + p * old + B * (3 * u - 2 * v) + w

def energy (p K x old : ℝ) := (K * x ^ 2 + p * old ^ 2) / 2

theorem resonator_balance (p K B x old u v w : ℝ) :
    let y := plant p K B x old u v w
    let d := y - x
    energy p K y d - energy p K x old + (1 - K / 2 - p) * d ^ 2 +
      p / 2 * (d - old) ^ 2 = (w + B * (u + 2 * (u - v))) * d := by
  intro y d
  have e : d + K * x - p * old = w + B * (u + 2 * (u - v)) := by unfold d y plant; ring
  rw [← e]
  unfold energy d
  ring

/-- All implicit steps are well posed, including on the wrong side of the energy margin. -/
theorem resonator_step_unique (p K B x old w : ℝ) (hB : 0 ≤ B)
    (I : Finset ι) (α r m : ι → ℝ) (ha : ∀ i ∈ I, 0 ≤ α i) (hm : ∀ i ∈ I, |m i| ≤ r i) :
    ∃! d : ℝ, x + d = plant p K B x old
      (-bankPort I α (fun i => stopStep (r i) (m i) d)) (-bankPort I α m) w := by
  let β := fun i => 3 * B * α i
  let z := p * old - K * x + 2 * B * bankPort I α m + w
  have eq (d : ℝ) : x + d = plant p K B x old
      (-bankPort I α (fun i => stopStep (r i) (m i) d)) (-bankPort I α m) w ↔
      d = proximal I 1 β r m z := by
    rw [← proximal_unique I 1 β r m z one_pos
      (fun i hi => mul_nonneg (by positivity) (ha i hi)) hm d]
    have scale (s : ι → ℝ) : bankPort I β s = 3 * B * bankPort I α s := by
      simp only [β, bankPort, mul_sum, mul_assoc]
    rw [portEquation, scale]
    unfold plant z
    constructor <;> intro h <;> linarith only [h]
  exact ⟨_, (eq _).mpr rfl, fun d hd => (eq d).mp hd⟩

/-- The exact scalar plant used by the sweep, with a lower bound on the
combined dissipation. The signed coefficient on the left can be negative. -/
theorem resonator_popov_huber (p K B x old w d : ℝ) (hB : 0 ≤ B)
    (I : Finset ι) (α r m n : ι → ℝ) (ha : ∀ i ∈ I, 0 ≤ α i)
    (hm : ∀ i ∈ I, |m i| ≤ r i) (hn : ∀ i ∈ I, n i = stopStep (r i) (m i) d)
    (hy : x + d = plant p K B x old (-bankPort I α n) (-bankPort I α m) w) :
    energy p K (x + d) d - energy p K x old + B * (bankEnergy I α n - bankEnergy I α m) +
      (1 - K / 2 - p) * d ^ 2 + p / 2 * (d - old) ^ 2 +
      B * ∑ i ∈ I, α i * (huber (r i) d + 2 * (n i - m i) ^ 2) ≤ w * d := by
  have e := resonator_balance p K B x old (-bankPort I α n) (-bankPort I α m) w
  dsimp only at e
  rw [← hy, add_sub_cancel_left] at e
  have h : bankEnergy I α n - bankEnergy I α m +
      (∑ i ∈ I, α i * (huber (r i) d + 2 * (n i - m i) ^ 2)) ≤
      (3 * bankPort I α n - 2 * bankPort I α m) * d := by
    unfold bankEnergy bankPort
    rw [← sum_sub_distrib, ← sum_add_distrib, mul_sum, mul_sum, ← sum_sub_distrib, sum_mul]
    apply sum_le_sum
    intro i hi
    have hr := (abs_nonneg _).trans (hm i hi)
    have u := PureIntegratorStopPassivity.stop_exact_dissipation hr (m i) d
    have v := PureIntegratorStopPassivity.stop_huber_lower_bound hr (hm i hi) d
    have z := (stop_motion (d := d) hr (abs_le.mp (hm i hi)).1 (abs_le.mp (hm i hi)).2).1
    dsimp only at u v
    rw [hn i hi]
    unfold huber
    linarith only [mul_le_mul_of_nonneg_left (v.trans_eq u.symm) (ha i hi),
      mul_le_mul_of_nonneg_left z (ha i hi)]
  linarith only [e, mul_le_mul_of_nonneg_left h hB]

def fourWork (K u v z t : ℝ) :=
  let x := plant 0 K 1 0 0 u 0 0
  let y := plant 0 K 1 x 0 v u 0
  let s := plant 0 K 1 y 0 z v 0
  let f := plant 0 K 1 s 0 t z 0
  u * x + v * (y - x) + z * (s - y) + t * (f - s)

def Closed (K : ℝ) (x m w : ℕ → ℝ) :=
  |m 0| ≤ 1 ∧ ∀ t, m (t + 1) = stopStep 1 (m t) (x (t + 1) - x t) ∧
    x (t + 1) = plant 0 K 1 (x t) 0 (-m (t + 1)) (-m t) (w t)

def total (x m : ℝ) := storage x + storage m

theorem closed_step (x m w : ℝ) (hm : |m| ≤ 1) (K : ℝ) :
    ∃! y : ℝ, y = plant 0 K 1 x 0 (-stopStep 1 m (y - x)) (-m) w := by
  have e := resonator_step_unique 0 K 1 x 0 w zero_le_one ({()} : Finset Unit)
    (fun _ => 1) (fun _ => 1) (fun _ => m) (by simp) (by simpa)
  simp only [bankPort, sum_singleton, one_mul] at e
  obtain ⟨d, hd, hu⟩ := e
  refine ⟨x + d, by dsimp only; rwa [add_sub_cancel_left], ?_⟩
  intro y hy
  have h := hu (y - x) (by dsimp only; rwa [add_sub_cancel])
  linarith

theorem witness_gain {x m w : ℕ → ℝ} (h : Closed 1 x m w) (T : ℕ) :
    total (x T) (m T) + (1 / 4) * ∑ t ∈ range T, (x (t + 1) - x t)^2 ≤
      total (x 0) (m 0) + ∑ t ∈ range T, (w t)^2 := by
  induction T with
  | zero => simp
  | succ t ih =>
    have hm : |m t| ≤ 1 := by
      cases t with
      | zero => exact h.1
      | succ i =>
        rw [(h.2 i).1]
        exact PureIntegratorStopPassivity.stopStep_abs_le zero_le_one _ _
    let d := x (t + 1) - x t
    have u := stop_storage (m := m t) (d := d) zero_le_one
    have v := (stop_motion (d := d) zero_le_one (abs_le.mp hm).1 (abs_le.mp hm).2).1
    have hn : m (t + 1) = stopStep 1 (m t) d := (h.2 t).1
    rw [← hn] at u v
    have e := (h.2 t).2
    unfold plant at e
    rw [sum_range_succ, sum_range_succ]
    unfold total storage at ih ⊢
    unfold storage at u
    have y := congrArg (fun z => z * d) e
    dsimp only [d] at u v y
    linarith only [ih, u, v, y, sq_nonneg (m (t + 1) - m t),
      sq_nonneg (w t - (x (t + 1) - x t) / 2)]

/-- Unit impulses lower-bound the two position-loop sup gains by 3 and 1.
The passivity test uses displacement increments. -/
theorem strict_three_way_certificate_separation :
    fourWork 1 1 2 2 1 < 0 ∧
    1 < |plant 0 1 1 0 0 1 0 0| * |stopStep 1 0 1| ∧
    (∀ x m w : ℝ, |m| ≤ 1 → ∃! y : ℝ, y = plant 0 1 1 x 0
      (-stopStep 1 m (y - x)) (-m) w) ∧
    ∀ x m w, Closed 1 x m w → ∀ T : ℕ,
      total (x T) (m T) + (1 / 4) * ∑ t ∈ range T, (x (t + 1) - x t)^2 ≤
      total (x 0) (m 0) + ∑ t ∈ range T, (w t)^2 := by
  refine ⟨?_, ?_, fun x m w hm => closed_step x m w hm 1, fun _ _ _ h => witness_gain h⟩
  · norm_num [fourWork, plant]
  · norm_num [plant, stopStep, LureSmallGain.clamp, min_def, max_def]

theorem ce_v5_uncompensated_shortage_instability :
    let x := fun t : ℕ => 1 + (2 : ℝ) ^ t
    fourWork (-1) 1 0 0 (-1) < 0 ∧ Closed (-1) x (fun _ => 1) (fun _ => 0) ∧
    (∀ t, x (t + 1) - x t = 2 ^ t) ∧ ∀ C : ℝ, ∃ t, C < x (t + 1) - x t := by
  intro x
  have e (t : ℕ) : x (t + 1) - x t = 2 ^ t := by unfold x; rw [pow_succ]; ring
  refine ⟨by norm_num [fourWork, plant], ⟨by norm_num, ?_⟩, e, ?_⟩
  · intro t
    constructor
    · rw [e, stopStep, LureSmallGain.clamp, min_eq_left]
      exact (le_add_of_nonneg_right (by positivity)).trans (le_max_right _ _)
    · unfold x plant
      rw [pow_succ]
      ring
  intro C
  obtain ⟨n, hn⟩ := pow_unbounded_of_one_lt C (by norm_num : (1 : ℝ) < 2)
  exact ⟨n, by rwa [e]⟩

end
end QICNLeanV2.NonPassiveClosedLoopIQC
