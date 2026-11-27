import Mathlib.Topology.MetricSpace.Pseudo.Defs
import Mathlib.Tactic.FieldSimp
import Mathlib.Tactic.LinearCombination
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.NormNum
import Mathlib.Tactic.Positivity
import Mathlib.Tactic.Ring

/-!
Copyright (c) 2026 QICN-FRAMEWORK. All rights reserved.

# Incremental bounds on an invariant metric sector and a double integrator
-/

namespace QICNLeanV2.DeltaISS

/-- A fixed gain and a uniform bound on input discrepancies give an explicit
finite-time estimate, with the geometric transient and the accumulated gain. -/
theorem recurrence_bound (d : ℕ → ℝ) (q b : ℝ)
    (hq : 0 ≤ q) (hq1 : q < 1) (_hb : 0 ≤ b)
    (step : ∀ n, d (n + 1) ≤ q * d n + b) (n : ℕ) :
    d n ≤ q ^ n * d 0 + (1 - q ^ n) * (b / (1 - q)) := by
  have hden : 0 < 1 - q := sub_pos.mpr hq1
  have hcancel : (1 - q) * (b / (1 - q)) = b := by
    field_simp
  induction n with
  | zero => simp
  | succ n ih =>
    calc
      d (n + 1) ≤ q * d n + b := step n
      _ ≤ q * (q ^ n * d 0 + (1 - q ^ n) * (b / (1 - q))) + b :=
        add_le_add (mul_le_mul_of_nonneg_left ih hq) (le_refl b)
      _ = q ^ (n + 1) * d 0 + (1 - q ^ (n + 1)) * (b / (1 - q)) := by
        rw [pow_succ]
        linear_combination -hcancel

/-- A controlled trajectory whose state type is the invariant sector itself. -/
def trajectory {X U : Type*} (step : X → U → X) (x : X) (u : ℕ → U) : ℕ → X
  | 0 => x
  | n + 1 => step (trajectory step x u n) (u n)

/-- A contraction in any declared sector metric yields incremental ISS. Apply it
to a subtype to impose invariance, or to a return map with phase held fixed. -/
theorem invariant_sector_bound {X U : Type*} [PseudoMetricSpace X] [PseudoMetricSpace U]
    (step : X → U → X) (q L E : ℝ)
    (hq : 0 ≤ q) (hq1 : q < 1) (hL : 0 ≤ L) (hE : 0 ≤ E)
    (stateGain : ∀ x y u, dist (step x u) (step y u) ≤ q * dist x y)
    (inputGain : ∀ x u v, dist (step x u) (step x v) ≤ L * dist u v)
    (x y : X) (u v : ℕ → U) (inputs : ∀ t, dist (u t) (v t) ≤ E) (n : ℕ) :
    dist (trajectory step x u n) (trajectory step y v n) ≤
      q ^ n * dist x y + (1 - q ^ n) * (L * E / (1 - q)) := by
  apply recurrence_bound (fun t => dist (trajectory step x u t) (trajectory step y v t))
    q (L * E) hq hq1 (mul_nonneg hL hE) _ n
  intro t
  simp only [trajectory]
  let a := trajectory step x u t
  let b := trajectory step y v t
  exact (dist_triangle (step a (u t)) (step b (u t)) (step b (v t))).trans
    (add_le_add (stateGain a b (u t))
      ((inputGain b (u t) (v t)).trans (mul_le_mul_of_nonneg_left (inputs t) hL)))

/-- Coordinates are position and position plus velocity. The feedback
`-position - 2 * velocity` gives this nilpotent state update. -/
def integratorStep (x : ℝ × ℝ) (u : ℝ) : ℝ × ℝ := (x.2, u)

def integratorDistance (x y : ℝ × ℝ) : ℝ :=
  |x.1 - y.1| + 2 * |x.2 - y.2|

theorem integrator_feedback_coordinates (p v u : ℝ) :
    integratorStep (p, p + v) u =
      (p + v, (p + v) + (v + (-p - 2 * v + u))) := by
  simp [integratorStep]
  ring

theorem integrator_weighted_step (x y : ℝ × ℝ) (u v : ℝ) :
    integratorDistance (integratorStep x u) (integratorStep y v) ≤
      (1 / 2 : ℝ) * integratorDistance x y + 2 * |u - v| := by
  simp only [integratorDistance, integratorStep]
  linarith [abs_nonneg (x.1 - y.1)]

theorem integrator_bound (x y : ℝ × ℝ) (u v : ℕ → ℝ) (E : ℝ)
    (hE : 0 ≤ E) (inputs : ∀ t, |u t - v t| ≤ E) (n : ℕ) :
    integratorDistance (trajectory integratorStep x u n) (trajectory integratorStep y v n) ≤
      (1 / 2 : ℝ) ^ n * integratorDistance x y +
        (1 - (1 / 2 : ℝ) ^ n) * (2 * E / (1 - 1 / 2)) := by
  apply recurrence_bound (fun t => integratorDistance (trajectory integratorStep x u t)
    (trajectory integratorStep y v t)) (1 / 2) (2 * E)
    (by norm_num) (by norm_num) (by positivity) _ n
  intro t
  simp only [trajectory]
  have h := mul_le_mul_of_nonneg_left (inputs t) (show (0 : ℝ) ≤ 2 by norm_num)
  exact (integrator_weighted_step _ _ _ _).trans (add_le_add (le_refl _) h)

end QICNLeanV2.DeltaISS
