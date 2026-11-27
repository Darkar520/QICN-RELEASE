import Mathlib.Data.Real.Basic
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.NormNum
import Mathlib.Tactic.Ring

/-!
Copyright (c) 2026 QICN-FRAMEWORK. All rights reserved.

# Interval projection, causal stop memory, and incremental loop gain
-/

namespace QICNLeanV2.LureSmallGain

def clamp (lo hi x : ℝ) : ℝ := min hi (max lo x)

theorem clamp_monotone {l h x l' h' x' : ℝ}
    (hl : l ≤ l') (hh : h ≤ h') (hx : x ≤ x') :
    clamp l h x ≤ clamp l' h' x' :=
  min_le_min hh (max_le_max hl hx)

theorem clamp_translate (lo hi x c : ℝ) :
    clamp (lo + c) (hi + c) (x + c) = clamp lo hi x + c := by
  simp [clamp, min_add_add_right, max_add_add_right]

/-- Joint perturbation bound when both interval endpoints and the argument move. -/
theorem clamp_joint {l h x l' h' x' e : ℝ}
    (hl : |l - l'| ≤ e) (hh : |h - h'| ≤ e) (hx : |x - x'| ≤ e) :
    |clamp l h x - clamp l' h' x'| ≤ e := by
  rcases abs_le.mp hl with ⟨hl₁, hl₂⟩
  rcases abs_le.mp hh with ⟨hh₁, hh₂⟩
  rcases abs_le.mp hx with ⟨hx₁, hx₂⟩
  apply abs_le.mpr
  constructor
  · have bound := clamp_monotone (l := l') (h := h') (x := x')
      (l' := l + e) (h' := h + e) (x' := x + e)
      (by linarith) (by linarith) (by linarith)
    rw [clamp_translate] at bound
    linarith
  · have bound := clamp_monotone (l := l) (h := h) (x := x)
      (l' := l' + e) (h' := h' + e) (x' := x' + e)
      (by linarith) (by linarith) (by linarith)
    rw [clamp_translate] at bound
    linarith

theorem stop_projection_nonexpansive (r x y : ℝ) :
    |clamp (-r) r x - clamp (-r) r y| ≤ |x - y| :=
  clamp_joint (by simp) (by simp) le_rfl

/-- The translated play clamp gives the original stop update by subtraction. -/
theorem stop_play_update (r y y' s : ℝ) (hr : 0 ≤ r) :
    y' - clamp (y' - r) (y' + r) (y - s) =
      clamp (-r) r (s + (y' - y)) := by
  unfold clamp
  by_cases low : y - s ≤ y' - r
  · rw [max_eq_left low, min_eq_right (show y' - r ≤ y' + r by linarith)]
    rw [max_eq_right (show -r ≤ s + (y' - y) by linarith)]
    rw [min_eq_left (show r ≤ s + (y' - y) by linarith)]
    ring
  · have lower : y' - r ≤ y - s := (lt_of_not_ge low).le
    rw [max_eq_right lower]
    by_cases high : y' + r ≤ y - s
    · rw [min_eq_left high, max_eq_left (show s + (y' - y) ≤ -r by linarith)]
      rw [min_eq_right (show -r ≤ r by linarith)]
      ring
    · have upper : y - s ≤ y' + r := (lt_of_not_ge high).le
      rw [min_eq_right upper, max_eq_right (show -r ≤ s + (y' - y) by linarith)]
      rw [min_eq_right (show s + (y' - y) ≤ r by linarith)]
      ring

def play (r p : ℝ) (y : ℕ → ℝ) : ℕ → ℝ
  | 0 => p
  | n + 1 => clamp (y (n + 1) - r) (y (n + 1) + r) (play r p y n)

theorem play_bound (r p p' e : ℝ) (y y' : ℕ → ℝ)
    (initial : |p - p'| ≤ e) (inputs : ∀ t, |y t - y' t| ≤ e) (n : ℕ) :
    |play r p y n - play r p' y' n| ≤ e := by
  induction n with
  | zero => exact initial
  | succ n ih =>
    simp only [play]
    apply clamp_joint _ _ ih
    · convert inputs (n + 1) using 2
      ring
    · convert inputs (n + 1) using 2
      ring

theorem stop_trajectory_bound (r p p' e : ℝ) (y y' : ℕ → ℝ)
    (initial : |p - p'| ≤ e) (inputs : ∀ t, |y t - y' t| ≤ e) (n : ℕ) :
    |(y n - play r p y n) - (y' n - play r p' y' n)| ≤ 2 * e := by
  rw [show (y n - play r p y n) - (y' n - play r p' y' n) =
    (y n - y' n) - (play r p y n - play r p' y' n) by ring]
  have triangle := abs_sub_le (y n - y' n) 0 (play r p y n - play r p' y' n)
  rw [sub_zero, zero_sub, abs_neg] at triangle
  exact triangle.trans (by linarith [inputs n, play_bound r p p' e y y' initial inputs n])

def port (direct weight r p : ℝ) (y : ℕ → ℝ) (n : ℕ) : ℝ :=
  direct * y n + weight * (y n - play r p y n)

theorem port_incremental_gain (direct weight r p e : ℝ) (he : 0 ≤ e)
    (y y' : ℕ → ℝ) (inputs : ∀ t, |y t - y' t| ≤ e) (n : ℕ) :
    |port direct weight r p y n - port direct weight r p y' n| ≤
      (|direct| + 2 * |weight|) * e := by
  have hzero : |p - p| ≤ e := by simpa using he
  have hstop := stop_trajectory_bound r p p e y y' hzero inputs n
  unfold port
  rw [show direct * y n + weight * (y n - play r p y n) -
      (direct * y' n + weight * (y' n - play r p y' n)) =
    direct * (y n - y' n) + weight * ((y n - play r p y n) -
      (y' n - play r p y' n)) by ring]
  apply (abs_add_le _ _).trans
  simp only [abs_mul]
  calc
    |direct| * |y n - y' n| +
        |weight| * |y n - play r p y n - (y' n - play r p y' n)| ≤
        |direct| * e + |weight| * (2 * e) :=
      add_le_add (mul_le_mul_of_nonneg_left (inputs n) (abs_nonneg _))
        (mul_le_mul_of_nonneg_left hstop (abs_nonneg _))
    _ = (|direct| + 2 * |weight|) * e := by ring

/-- With output determined before the next state, closure is a causal
recursion. The local memory update is the exact interval projection. -/
def closedTrajectory {X U : Type*} (transition : X → U → ℝ → X)
    (observe : X → U → ℝ) (direct weight radius : ℝ) (initial : X × ℝ)
    (inputs : ℕ → U) : ℕ → X × ℝ
  | 0 => initial
  | n + 1 =>
    let previous := closedTrajectory transition observe direct weight radius initial inputs n
    let y := observe previous.1 (inputs n)
    let x := transition previous.1 (inputs n) (direct * y + weight * previous.2)
    (x, clamp (-radius) radius (previous.2 + (observe x (inputs (n + 1)) - y)))

theorem causal_trajectory_unique {X U : Type*} (transition : X → U → ℝ → X)
    (observe : X → U → ℝ) (direct weight radius : ℝ) (initial : X × ℝ)
    (inputs : ℕ → U) (candidate : ℕ → X × ℝ)
    (start : candidate 0 = initial)
    (step : ∀ n,
      let previous := candidate n
      let y := observe previous.1 (inputs n)
      let x := transition previous.1 (inputs n) (direct * y + weight * previous.2)
      candidate (n + 1) =
        (x, clamp (-radius) radius (previous.2 + (observe x (inputs (n + 1)) - y)))) :
    candidate = closedTrajectory transition observe direct weight radius initial inputs := by
  funext n
  induction n with
  | zero => exact start
  | succ n ih =>
    rw [step n, ih]
    rfl

/-- The usual finite-horizon incremental estimate, including separate residual
terms for the linear plant and for the initialized nonlinear port. -/
theorem closed_loop_bound (Y W γ L a b : ℝ) (hγ : 0 ≤ γ) (margin : γ * L < 1)
    (plant : Y ≤ a + γ * W) (port : W ≤ b + L * Y) :
    Y ≤ (a + γ * b) / (1 - γ * L) := by
  apply (le_div_iff₀ (sub_pos.mpr margin)).mpr
  have bound := plant.trans (add_le_add (le_refl a) (mul_le_mul_of_nonneg_left port hγ))
  linarith only [show a + γ * (b + L * Y) = a + γ * b + Y * (γ * L) by ring, bound]

theorem closed_loop_unique (Y W γ L : ℝ) (hY : 0 ≤ Y) (hW : 0 ≤ W)
    (hγ : 0 ≤ γ) (margin : γ * L < 1) (plant : Y ≤ γ * W) (port : W ≤ L * Y) :
    Y = 0 ∧ W = 0 := by
  have bound := closed_loop_bound Y W γ L 0 0 hγ margin
    (by simpa using plant) (by simpa using port)
  have zeroY : Y = 0 := le_antisymm (by simpa using bound) hY
  exact ⟨zeroY, le_antisymm (by simpa [zeroY] using port) hW⟩

/-- Strict margin is necessary for this universal implication. The plant
`y(t+1) = w(t)` and port `w(t) = g*y(t)` attain the critical product. -/
theorem violated_margin_counterexample (g : ℝ) (hg : 1 ≤ g) :
    let y : ℕ → ℝ := fun n => g ^ n
    (1 : ℝ) * g ≥ 1 ∧ y 0 = 1 ∧ (∀ n, y (n+1) = g * y n) ∧ ∀ n, 1 ≤ y n := by
  dsimp
  exact ⟨by simpa using hg, pow_zero _, fun n => by rw [pow_succ, mul_comm],
    fun n => one_le_pow₀ hg⟩

/-- Unit loop gain with negative feedback coefficient gives a period-two
trajectory with constant magnitude in a strictly causal plant. -/
theorem unit_margin_oscillation :
    let y : ℕ → ℝ := fun n => (-1) ^ n
    y 0 = 1 ∧ y 1 = -1 ∧ ∀ n, y (n+2) = y n := by
  dsimp
  refine ⟨by norm_num, by norm_num, fun n => ?_⟩
  rw [pow_add]
  norm_num

end QICNLeanV2.LureSmallGain
