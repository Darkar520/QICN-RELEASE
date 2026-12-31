import QICNLeanV2.WipingOutAndSynchronization
import QICNLeanV2.PassiveOpacityAndHomotopy

set_option linter.style.header false in
/-!
BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER ·
external_support_certified=false · external_holdout_used=false · human_review_signed=false
-/

namespace QICNLeanV2.MultiRateSeparation

open Finset
open scoped RealInnerProductSpace
open QICNLeanV2.LureSmallGain (clamp stop_projection_nonexpansive)
open QICNLeanV2.StopPassivity QICNLeanV2.MultivariableStopPassivity
noncomputable section
open QICNLeanV2.WipingOutAndSynchronization
open Filter Topology

variable {r ρ C : ℝ}

theorem stopRollout_stutter_invariance (hr : 0 ≤ r) {m : ℝ} (hm : |m| ≤ r)
    (x : ℕ → ℝ) (t K : ℕ) (pause : ∀ j < K, x (t + j + 1) = x (t + j)) :
    stopRollout r m x (t + K) = stopRollout r m x t := by
  induction K with
  | zero => rfl
  | succ k ih =>
    have bound := abs_le.mp (stopRollout_abs_le hr hm x t)
    rw [← Nat.add_assoc, stopRollout, pause k (by omega), sub_self,
      ih (fun j hj => pause j (by omega)), stopStep, add_zero, clamp,
      max_eq_right bound.1, min_eq_right bound.2]

theorem coupled_stutter_invariance {ι H : Type*} [NormedAddCommGroup H]
    [InnerProductSpace ℝ H] (I : Finset ι) (α R m : ι → ℝ) (c : ι → H)
    (hm : ∀ i, |m i| ≤ R i) (x : ℕ → H) (t K : ℕ)
    (pause : ∀ j < K, x (t + j + 1) = x (t + j)) :
    coupledRollout R m c x (t + K) = coupledRollout R m c x t ∧
    coupledBankPort I α c (coupledRollout R m c x (t + K)) =
      coupledBankPort I α c (coupledRollout R m c x t) := by
  suffices h : coupledRollout R m c x (t + K) = coupledRollout R m c x t from
    ⟨h, congrArg (coupledBankPort I α c) h⟩
  funext i
  have coord (n : ℕ) : coupledRollout R m c x n i =
      stopRollout (R i) (m i) (fun j => ⟪c i, x j⟫) n := by
    induction n with
    | zero => rfl
    | succ n ih =>
      rw [coupledRollout, coupledBankNext, coupledStopStep, ih, stopRollout]
      simp [inner_sub_right]
  rw [coord, coord]
  apply stopRollout_stutter_invariance ((abs_nonneg _).trans (hm i)) (hm i)
  intro j hj
  rw [pause j hj]

theorem multirate_pause_separation_vs_leaky {E : Type*} [NormedAddCommGroup E]
    (z : ℕ → E) (readout : E → ℝ) (hC : 0 ≤ C) (hρ : 0 ≤ ρ) (lt : ρ < 1)
    (decay : ∀ j, ‖z (j + 1)‖ ≤ ρ * ‖z j‖)
    (bound : ∀ a, |readout a| ≤ C * ‖a‖) (hr : 0 < r) :
    (∀ K, r - C * ‖z 0‖ * ρ ^ K ≤ |r - readout (z K)|) ∧
    Tendsto (fun K => |r - readout (z K)|) atTop (𝓝 r) := by
  have envelope (k : ℕ) : |readout (z k)| ≤ C * ‖z 0‖ * ρ ^ k := by
    have le : ‖z k‖ ≤ ‖z 0‖ * ρ ^ k := by
      induction k with
      | zero => simp
      | succ k ih =>
        apply (decay k).trans
        rw [pow_succ, ← mul_assoc, mul_comm _ ρ]
        exact mul_le_mul_of_nonneg_left ih hρ
    rw [mul_assoc]
    exact (bound _).trans (mul_le_mul_of_nonneg_left le hC)
  constructor
  · intro k
    linarith [le_abs_self (r - readout (z k)), (le_abs_self _).trans (envelope k)]
  · have hzero : Tendsto (fun k : ℕ => C * ‖z 0‖ * ρ ^ k) atTop (𝓝 0) := by
      simpa using (tendsto_pow_atTop_nhds_zero_of_lt_one hρ lt).const_mul (C * ‖z 0‖)
    have hlim : Tendsto (fun k => readout (z k)) atTop (𝓝 0) := by
      apply tendsto_of_tendsto_of_tendsto_of_le_of_le
        (show Tendsto (fun k => -(C * ‖z 0‖ * ρ ^ k)) atTop (𝓝 0) by simpa using hzero.neg)
        hzero (fun k => (abs_le.mp (envelope k)).1) (fun k => (abs_le.mp (envelope k)).2)
    simpa [abs_of_pos hr] using ((tendsto_const_nhds (x := r)).sub hlim).abs

theorem pause_threshold {B m : ℝ} (hρ : 0 ≤ ρ) (lt : ρ < 1) (hm : m < r) :
    ∃ k : ℕ, m ≤ r - B * ρ ^ k := by
  have h : Tendsto (fun k : ℕ => r - B * ρ ^ k) atTop (𝓝 r) := by
    simpa using (tendsto_const_nhds (x := r)).sub
      ((tendsto_pow_atTop_nhds_zero_of_lt_one hρ lt).const_mul B)
  exact (h.eventually (le_mem_nhds hm)).exists

/-- First admissible integer, including zero leakage and an already adequate margin. -/
def firstPause (B m : ℝ) (hρ : 0 ≤ ρ) (lt : ρ < 1) (hm : m < r) : ℕ :=
  Nat.find (pause_threshold (B := B) hρ lt hm)

theorem firstPause_spec {B m : ℝ} (hB : 0 ≤ B) (hρ : 0 ≤ ρ) (lt : ρ < 1) (hm : m < r)
    (K : ℕ) : firstPause B m hρ lt hm ≤ K ↔ m ≤ r - B * ρ ^ K := by
  constructor
  · intro hk
    have hspec : m ≤ r - B * ρ ^ firstPause B m hρ lt hm :=
      Nat.find_spec (pause_threshold (B := B) hρ lt hm)
    exact hspec.trans (sub_le_sub_left (mul_le_mul_of_nonneg_left
      (pow_le_pow_of_le_one hρ lt.le hk) hB) r)
  · exact Nat.find_min' (pause_threshold (B := B) hρ lt hm)

theorem two_time_margin (hρ : 0 ≤ ρ) (K : ℕ) (y : ℝ) :
    r * (1 - ρ ^ K) / (1 + ρ ^ K) ≤ max |r - y| |r - ρ ^ K * y| := by
  have hp : 0 ≤ ρ ^ K := pow_nonneg hρ _
  rw [div_le_iff₀ (by positivity : 0 < 1 + ρ ^ K)]
  have h1 := (neg_le_abs (r - y)).trans (le_max_left _ |r - ρ ^ K * y|)
  have h2 := (le_abs_self _).trans (le_max_right |r - y| |r - ρ ^ K * y|)
  linarith only [mul_le_mul_of_nonneg_right h1 hp, h2]

theorem ce_v1_single_rate_no_pause_matches_leaky (hr : 0 ≤ r) (ρ : ℝ) :
    stopStep r 0 r = ρ * 0 + r := by
  simp [stopStep, clamp, max_eq_right (show -r ≤ r by linarith)]

theorem ce_v1_pause_only_evaded_by_persistent_integrator (hr : 0 ≤ r) (K : ℕ) :
    stopRollout r r (fun _ => r) K = (1 : ℝ) ^ K * r := by
  simpa [stopRollout] using stopRollout_stutter_invariance hr
    (show |r| ≤ r from (abs_of_nonneg hr).le) (fun _ => r) 0 K (by simp)

section Reversals
variable {a b s t A : ℝ}

def down (a b s t d : ℝ) := a * stopStep s s (-d) + b * stopStep t t (-d)

def nested (a b s t A B : ℝ) :=
  a * stopStep s (stopStep s s (-A)) B + b * stopStep t (stopStep t t (-A)) B

theorem initialise (p R : ℝ) (hm : |p| ≤ R) (h : 2 * R ≤ A) :
    stopStep R p A = R := by
  exact min_eq_left (le_trans (by linarith [(abs_le.mp hm).1]) (le_max_right _ (p + A)))

private theorem descent {R p d : ℝ} (hm : |p| ≤ R) (hd : 0 ≤ d) :
    stopStep R p (-d) = max (-R) (p - d) := by
  obtain ⟨h1, h2⟩ := abs_le.mp hm
  rw [stopStep, clamp, ← sub_eq_add_neg, min_eq_right (max_le (by linarith) (by linarith))]

theorem descending_steps {p R d e : ℝ} (hm : |p| ≤ R) (hd : 0 ≤ d) (he : 0 ≤ e) :
    stopStep R (stopStep R p (-d)) (-e) = stopStep R p (-(d + e)) := by
  have hv : |stopStep R p (-d)| ≤ R := by
    rw [descent hm hd, abs_le]
    obtain ⟨h1, h2⟩ := abs_le.mp hm
    exact ⟨le_max_left _ _, max_le (by linarith) (by linarith)⟩
  rw [descent hv he, descent hm hd, descent hm (by linarith : 0 ≤ d + e)]
  simp only [max_def]
  split_ifs <;> linarith

theorem return_point {R p B : ℝ} (hm : |p| ≤ R) (hB : 0 ≤ B) (hA : B ≤ A) :
    stopStep R (stopStep R (stopStep R p (-A)) B) (-B) = stopStep R p (-A) := by
  rw [descent hm (by linarith : 0 ≤ A)]
  have h := abs_le.mp hm
  unfold stopStep clamp
  simp only [min_def, max_def]
  split_ifs <;> linarith

private theorem elastic {d : ℝ} (hd : 0 ≤ d) (h : d ≤ 2 * r) :
    stopStep r r (-d) = r - d := by
  rw [stopStep, clamp, ← sub_eq_add_neg, max_eq_right (by linarith), min_eq_right (by linarith)]

private theorem erased {d : ℝ} (hr : 0 ≤ r) (hd : 2 * r ≤ d) :
    stopStep r r (-d) = -r := by
  rw [stopStep, clamp, max_eq_left (by linarith), min_eq_right (by linarith)]

theorem graded_reversal (hs : 0 < s) (h1 : 2 * s < A) (h2 : A < 2 * t) :
    let R := fun i : Bool => if i then s else t
    let x := fun j : ℕ => if j = 0 then (0 : ℝ) else -A
    (∀ p q : Bool → ℝ, |p true| ≤ s → |q true| ≤ s →
      coupledRollout R p (fun _ => (1 : ℝ)) x 1 true =
      coupledRollout R q (fun _ => (1 : ℝ)) x 1 true) ∧
    ∃ p q : ℝ, |p| ≤ t ∧ |q| ≤ t ∧
      stopRollout t q x 1 - stopRollout t p x 1 = 2 * t - A := by
  intro R x
  have hR (i : Bool) (_ : i ∈ univ) : 0 ≤ R i := by
    cases i <;> simp [R] <;> linarith
  obtain ⟨hw, hk⟩ := graded_bank_selective_erasure_and_retention univ R
    (fun _ => (1 : ℝ)) hR x 1
  constructor
  · apply hw true (mem_univ _)
    exact ⟨1, le_rfl, 0, by decide, by simp [x, R]; linarith⟩
  · have hx : ∀ k ≤ 1, -A ≤ ⟪(1 : ℝ), x k⟫ ∧ ⟪(1 : ℝ), x k⟫ ≤ (0 : ℝ) := by
      intro k _
      simp [x]
      split <;> constructor <;> linarith
    simpa [R] using hk false (mem_univ _) (-A) 0 hx (by simp [R]; linarith)

theorem nested_gap (hs : 0 < s) (h1 : 2 * s < A) (h2 : A < 2 * t) (a b : ℝ) :
    let B := min (2 * s) (A - 2 * s)
    nested a b s t A B - down a b s t (A - B) = a * B := by
  intro B
  have hb : 0 ≤ B := le_min (by linarith) (by linarith)
  have hb1 : B ≤ 2 * s := min_le_left _ _
  have hb2 : B ≤ A - 2 * s := min_le_right _ _
  rw [nested, down, erased hs.le h1.le, elastic (by linarith) h2.le,
    erased hs.le (by linarith : 2 * s ≤ A - B),
    elastic (by linarith : 0 ≤ A - B) (by linarith)]
  unfold stopStep clamp
  rw [max_eq_right (by linarith), min_eq_right (by linarith),
    max_eq_right (by linarith), min_eq_right (by linarith)]
  ring

theorem static_reversal_margin (hs : 0 < s) (h1 : 2 * s < A) (h2 : A < 2 * t)
    (a b peak : ℝ) (Φ : ℝ → ℝ) :
    let B := min (2 * s) (A - 2 * s)
    let y := Φ (peak - (A - B))
    a * B / 2 ≤ max |down a b s t (A - B) - y| |nested a b s t A B - y| := by
  intro B y
  have h := nested_gap hs h1 h2 a b
  change nested a b s t A B - down a b s t (A - B) = a * B at h
  have l := (neg_le_abs (down a b s t (A - B) - y)).trans
    (le_max_left _ |nested a b s t A B - y|)
  have u := (le_abs_self _).trans
    (le_max_right |down a b s t (A - B) - y| |nested a b s t A B - y|)
  linarith only [l, u, h]

theorem accumulator_reversal_margin (hs : 0 < s) (h1 : 2 * s < A) (h2 : A < 2 * t)
    (a b z k : ℝ) (readout : ℝ → ℝ) :
    let B := min (2 * s) (A - 2 * s)
    a * B / 2 ≤ max |down a b s t (A - B) - readout (z + k * (-(A - B)))|
      |nested a b s t A B - readout (z + k * (-A) + k * B)| := by
  intro B
  rw [show z + k * (-A) + k * B = z + k * (-(A - B)) by ring]
  simpa [zero_sub] using static_reversal_margin hs h1 h2 a b 0 (fun x => readout (z + k * x))

/-- A single competing threshold, with arbitrary gain, initial state and offset.
The tests are coordinates on the descending envelope. The inner return
leaves this envelope unchanged by return_point and descending_steps. -/
def rpmMargin (a b s t A : ℝ) :=
  min (a * s * (A - 2 * s) / A) (b * (2 * t - A) / 2)

theorem rpmMargin_pos (ha : 0 < a) (hb : 0 < b) (hs : 0 < s)
    (h1 : 2 * s < A) (h2 : A < 2 * t) : 0 < rpmMargin a b s t A := by
  have := sub_pos.mpr h1
  have := sub_pos.mpr h2
  have : 0 < A := by linarith
  exact lt_min (by positivity) (by positivity)

theorem selective_erasure_rpm_separation (hs : 0 < s) (h1 : 2 * s < A)
    (h2 : A < 2 * t) (a b : ℝ) {p R : ℝ} (hm : |p| ≤ R) (gain offset : ℝ) :
    let err := fun d => |down a b s t d - (offset + gain * stopStep R p (-d))|
    rpmMargin a b s t A ≤ max (max (err 0) (err (2 * s))) (max (err A) (err (2 * t))) := by
  intro err
  let E := max (max (err 0) (err (2 * s))) (max (err A) (err (2 * t)))
  have hA : 0 < A := by linarith
  have h0 : err 0 ≤ E := (le_max_left _ _).trans (le_max_left _ _)
  have hS : err (2 * s) ≤ E := (le_max_right _ _).trans (le_max_left _ _)
  have hM : err A ≤ E := (le_max_left _ _).trans (le_max_right _ _)
  have hT : err (2 * t) ≤ E := (le_max_right _ _).trans (le_max_right _ _)
  change rpmMargin a b s t A ≤ E
  unfold err down at h0 hS hM hT
  rw [erased hs.le h1.le, elastic hA.le h2.le, descent hm hA.le] at hM
  rcases le_total A (p + R) with free | sat
  · apply (min_le_left _ _).trans
    rw [div_le_iff₀ hA]
    rw [elastic le_rfl (by linarith), elastic le_rfl (by linarith),
      descent hm le_rfl, max_eq_right (by linarith)] at h0
    rw [elastic (by linarith) le_rfl, elastic (by linarith) (by linarith),
      descent hm (by linarith), max_eq_right (by linarith)] at hS
    rw [max_eq_right (by linarith)] at hM
    have l := mul_le_mul_of_nonneg_left (abs_le.mp h0).2 (sub_nonneg.mpr h1.le)
    have z := mul_le_mul_of_nonneg_left (abs_le.mp hS).1 hA.le
    have u := mul_le_mul_of_nonneg_left (abs_le.mp hM).2 (by linarith : 0 ≤ 2 * s)
    linarith only [l, z, u]
  · apply (min_le_right _ _).trans
    rw [max_eq_left (by linarith)] at hM
    rw [erased hs.le (by linarith), erased (by linarith) le_rfl,
      descent hm (by linarith), max_eq_left (by linarith)] at hT
    linarith only [(abs_le.mp hM).2, (abs_le.mp hT).1]

end Reversals

end

end QICNLeanV2.MultiRateSeparation
