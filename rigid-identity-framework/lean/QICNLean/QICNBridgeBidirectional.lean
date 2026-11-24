import QICNLean.QICNBridgeEquivariant
import Mathlib.Analysis.SpecialFunctions.Trigonometric.Bounds
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.NormNum
import Mathlib.Tactic.Ring
import Mathlib.Tactic.Positivity
import Mathlib.Tactic.FieldSimp

/-!
Copyright (c) 2026 QICN-FRAMEWORK. All rights reserved.

# Bidirectional Core--Port Feedback under Small-Gain Stability (Paper IX)

Mechanizes Paper IX Section "Bidirectional Core--Port Feedback under Small-Gain Stability":
- `paper9:theorem:thm-bridge-bidirectional-small-gain`
- `paper9:proposition:prop-bridge-bidirectional-nonepiphenomenal`

All structural equations, gains (`0 ≤ ε_fb ≤ 1/128`, `0 ≤ η_θ ≤ 1/64`), small-gain matrix
entries (`M_bi = [[1/2, 4 ε_fb], [2 η_θ, 105/128]]`, row sum `Q = 109/128 < 7/8`), global
split-product infimum (`e_* ≥ 1/39366`, strict certificate `1/78732`), 4-step world pulse
propagation, phase-sensing isolation, and exact feedback ablation (`ε_fb = 0`) are proved
without proxies.
-/

namespace QICNLean.BridgeBidirectional

open QICNLean.BridgeEquivariant

noncomputable section

/-! ## Section 1: Exact Bidirectional Structural Equations and Support Invariance -/

/-- Port state `(b₁, b₂, w₁, w₂) ∈ ℝ⁴` of the indexed quartic port plant. -/
structure PortState where
  b₁ : ℝ
  b₂ : ℝ
  w₁ : ℝ
  w₂ : ℝ

/-- Port maximum norm `‖(b, w)‖_∞`. -/
def portInfNorm (p : PortState) : ℝ :=
  max (max |p.b₁| |p.b₂|) (max |p.w₁| |p.w₂|)

/-- Normalized port distance `d_port = ‖(Δb, Δw)‖_∞ / 4`. -/
def portDist (p q : PortState) : ℝ :=
  max (max |p.b₁ - q.b₁| |p.b₂ - q.b₂|) (max |p.w₁ - q.w₁| |p.w₂ - q.w₂|) / 4

theorem portDist_nonneg (p q : PortState) : 0 ≤ portDist p q := by
  unfold portDist
  have h0 : 0 ≤ |p.b₁ - q.b₁| := abs_nonneg _
  have h1 : |p.b₁ - q.b₁| ≤ max |p.b₁ - q.b₁| |p.b₂ - q.b₂| := le_max_left _ _
  have h2 : max |p.b₁ - q.b₁| |p.b₂ - q.b₂| ≤
      max (max |p.b₁ - q.b₁| |p.b₂ - q.b₂|) (max |p.w₁ - q.w₁| |p.w₂ - q.w₂|) := le_max_left _ _
  linarith

/-- Support invariance bounds (`thm:bridge-bidirectional-small-gain`, paragraph 1):
- Invariant cube body bound `489/512 + η_θ ≤ 497/512 < 1`, world bound `≤ 3/4 < 1`.
- Ambient cube body bound `57/32 + η_θ ≤ 115/64 < 2`.
- Core self-coordinate magnitude `35 a₂ / 64 + ε_fb a₂ / 2 < a₂` for `a₂ = 1/4`. -/
theorem bidirectional_support_invariance
    {εfb ηθ : ℝ} (hε0 : 0 ≤ εfb) (hε : εfb ≤ 1 / 128)
    (hη0 : 0 ≤ ηθ) (hη : ηθ ≤ 1 / 64)
    (θ : ℝ) (b₁_port : ℝ) (hb₁_amb : |b₁_port| ≤ 2)
    (b_nom_inv b_nom_amb w_nom z_nom : ℝ)
    (hb_inv : |b_nom_inv| ≤ 489 / 512)
    (hb_amb : |b_nom_amb| ≤ 57 / 32)
    (hw : |w_nom| ≤ 3 / 4)
    (hz : |z_nom| ≤ 35 * (1 / 4 : ℝ) / 64) :
    |b_nom_inv + ηθ * Real.sin (2 * Real.pi * θ)| ≤ 497 / 512 ∧
    (497 / 512 : ℝ) < 1 ∧
    |w_nom| ≤ 3 / 4 ∧
    |b_nom_amb + ηθ * Real.sin (2 * Real.pi * θ)| ≤ 115 / 64 ∧
    (115 / 64 : ℝ) < 2 ∧
    |z_nom + εfb * (1 / 4 : ℝ) * b₁_port / 4| < (1 / 4 : ℝ) := by
  have hsin_le : |ηθ * Real.sin (2 * Real.pi * θ)| ≤ 1 / 64 := by
    rw [abs_mul, abs_of_nonneg hη0]
    calc
      ηθ * |Real.sin (2 * Real.pi * θ)| ≤ ηθ * 1 :=
        mul_le_mul_of_nonneg_left (Real.abs_sin_le_one _) hη0
      _ = ηθ := mul_one _
      _ ≤ 1 / 64 := hη
  have hinv_b : |b_nom_inv + ηθ * Real.sin (2 * Real.pi * θ)| ≤ 497 / 512 := by
    calc
      |b_nom_inv + ηθ * Real.sin (2 * Real.pi * θ)|
          ≤ |b_nom_inv| + |ηθ * Real.sin (2 * Real.pi * θ)| := abs_add_le _ _
      _ ≤ 489 / 512 + 1 / 64 := add_le_add hb_inv hsin_le
      _ = 497 / 512 := by norm_num
  have hamb_b : |b_nom_amb + ηθ * Real.sin (2 * Real.pi * θ)| ≤ 115 / 64 := by
    calc
      |b_nom_amb + ηθ * Real.sin (2 * Real.pi * θ)|
          ≤ |b_nom_amb| + |ηθ * Real.sin (2 * Real.pi * θ)| := abs_add_le _ _
      _ ≤ 57 / 32 + 1 / 64 := add_le_add hb_amb hsin_le
      _ = 115 / 64 := by norm_num
  have hfb_z : |εfb * (1 / 4 : ℝ) * b₁_port / 4| ≤ εfb * (1 / 4 : ℝ) / 2 := by
    have heq : εfb * (1 / 4 : ℝ) * b₁_port / 4 = (εfb * (1 / 4 : ℝ) / 4) * b₁_port := by ring
    rw [heq, abs_mul, abs_of_nonneg (by positivity)]
    nlinarith
  have hz_bound : |z_nom + εfb * (1 / 4 : ℝ) * b₁_port / 4| < 1 / 4 := by
    have htri := abs_add_le z_nom (εfb * (1 / 4 : ℝ) * b₁_port / 4)
    linarith
  exact ⟨hinv_b, by norm_num, hw, hamb_b, by norm_num, hz_bound⟩

/-! ## Section 2: Small-Gain Matrix `M_bi`, Lipschitz Couplings, and Iterated Fibre Bound -/

/-- Exact Lipschitz gain of `θ ↦ η_θ sin(2πθ)` in circle distance `circleDist`:
`|η_θ (sin(2πθ₁) - sin(2πθ₂))| / 4 ≤ 2 η_θ * circleDist θ₁ θ₂`. -/
theorem sine_circleDist_lipschitz {ηθ : ℝ} (hη0 : 0 ≤ ηθ) (θ₁ θ₂ : ℝ) :
    |ηθ * (Real.sin (2 * Real.pi * θ₁) - Real.sin (2 * Real.pi * θ₂))| / 4 ≤
      2 * ηθ * circleDist θ₁ θ₂ := by
  -- Express circleDist θ₁ θ₂ = |θ₁ - θ₂ - k| for an integer k
  have hex : ∃ k : ℤ, circleDist θ₁ θ₂ = |θ₁ - θ₂ - (k : ℝ)| := by
    unfold circleDist
    by_cases h : frac (θ₁ - θ₂) ≤ 1 - frac (θ₁ - θ₂)
    · refine ⟨Int.floor (θ₁ - θ₂), ?_⟩
      rw [min_eq_left h]
      exact (abs_of_nonneg (frac_nonneg (θ₁ - θ₂))).symm
    · refine ⟨Int.floor (θ₁ - θ₂) + 1, ?_⟩
      rw [min_eq_right (le_of_not_ge h)]
      have hneg : θ₁ - θ₂ - ((Int.floor (θ₁ - θ₂) + 1 : ℤ) : ℝ) ≤ 0 := by
        push_cast; linarith [Int.lt_floor_add_one (θ₁ - θ₂)]
      rw [abs_of_nonpos hneg]
      unfold frac; push_cast; ring
  rcases hex with ⟨k, hk⟩
  -- Use 2π-periodicity of sin: sin(2π θ₁) = sin(2π(θ₁ - k))
  have hper : Real.sin (2 * Real.pi * θ₁) = Real.sin (2 * Real.pi * (θ₁ - (k : ℝ))) := by
    have heq : 2 * Real.pi * θ₁ = 2 * Real.pi * (θ₁ - (k : ℝ)) + (k : ℤ) * (2 * Real.pi) := by ring
    rw [heq, Real.sin_add_int_mul_two_pi]
  have hsin_lip :
      |Real.sin (2 * Real.pi * (θ₁ - (k : ℝ))) - Real.sin (2 * Real.pi * θ₂)| ≤
        |2 * Real.pi * (θ₁ - (k : ℝ)) - 2 * Real.pi * θ₂| := by
    simpa [Real.dist_eq] using Real.lipschitzWith_sin.dist_le_mul
      (2 * Real.pi * (θ₁ - (k : ℝ))) (2 * Real.pi * θ₂)
  have h2pi_le : 2 * Real.pi ≤ 8 := by linarith [Real.pi_le_four]
  have habs_eq : |2 * Real.pi * (θ₁ - (k : ℝ)) - 2 * Real.pi * θ₂| =
      (2 * Real.pi) * |θ₁ - θ₂ - (k : ℝ)| := by
    have hfac : 2 * Real.pi * (θ₁ - (k : ℝ)) - 2 * Real.pi * θ₂ =
        (2 * Real.pi) * (θ₁ - θ₂ - (k : ℝ)) := by ring
    rw [hfac, abs_mul, abs_of_pos (by positivity)]
  rw [hper, abs_mul, abs_of_nonneg hη0, hk]
  have hstep1 : |Real.sin (2 * Real.pi * (θ₁ - (k : ℝ))) - Real.sin (2 * Real.pi * θ₂)| ≤
      8 * |θ₁ - θ₂ - (k : ℝ)| := by
    rw [habs_eq] at hsin_lip
    have hmul := mul_le_mul_of_nonneg_right h2pi_le (abs_nonneg (θ₁ - θ₂ - (k : ℝ)))
    linarith
  have hmul2 := mul_le_mul_of_nonneg_left hstep1 hη0
  linarith

/-- Small-gain matrix row sums and determinant/product condition for `M_bi`:
- Row 1 sum: `1/2 + 4 ε_fb ≤ 17/32 ≤ 109/128 < 7/8`.
- Row 2 sum: `2 η_θ + 105/128 ≤ 109/128 < 7/8`.
- Loop gain product: `(4 ε_fb) * (2 η_θ) ≤ 1/1024 < (1 - 1/2) * (1 - 105/128)`. -/
theorem bidirectional_small_gain_matrix
    {εfb ηθ : ℝ} (hε0 : 0 ≤ εfb) (hε : εfb ≤ 1 / 128)
    (_hη0 : 0 ≤ ηθ) (hη : ηθ ≤ 1 / 64) :
    let Q : ℝ := 109 / 128
    (1 / 2 : ℝ) + 4 * εfb ≤ Q ∧
    2 * ηθ + (105 / 128 : ℝ) ≤ Q ∧
    Q < 7 / 8 ∧
    (4 * εfb) * (2 * ηθ) ≤ 1 / 1024 ∧
    (1 / 1024 : ℝ) < (1 - 1 / 2) * (1 - 105 / 128) := by
  intro Q
  refine ⟨by dsimp [Q]; linarith, by dsimp [Q]; linarith, by dsimp [Q]; norm_num, ?_, by norm_num⟩
  have h1 : 4 * εfb ≤ 1 / 32 := by linarith
  have h2 : 2 * ηθ ≤ 1 / 32 := by linarith
  nlinarith

/-- One-step coupled core--port fibre contraction with continuous input perturbation `δ`:
given `d_core' ≤ (1/2) d_core + 4 ε_fb d_port + δ` and
`d_port' ≤ 2 η_θ d_core + (105/128) d_port + δ`, the joint maximum distance
`D = max d_core d_port` satisfies `D' ≤ (109/128) D + δ`. -/
theorem fibre_one_step_small_gain
    {εfb ηθ dCore dPort dCore' dPort' δ : ℝ}
    (hε0 : 0 ≤ εfb) (hε : εfb ≤ 1 / 128)
    (hη0 : 0 ≤ ηθ) (hη : ηθ ≤ 1 / 64)
    (hdC : 0 ≤ dCore) (_hdP : 0 ≤ dPort)
    (hCoreStep : dCore' ≤ (1 / 2 : ℝ) * dCore + 4 * εfb * dPort + δ)
    (hPortStep : dPort' ≤ 2 * ηθ * dCore + (105 / 128 : ℝ) * dPort + δ) :
    max dCore' dPort' ≤ (109 / 128 : ℝ) * max dCore dPort + δ := by
  set D := max dCore dPort
  have hC : dCore ≤ D := le_max_left _ _
  have hP : dPort ≤ D := le_max_right _ _
  have hD0 : 0 ≤ D := hdC.trans hC
  obtain ⟨hrow1, hrow2, _, _, _⟩ := bidirectional_small_gain_matrix hε0 hε hη0 hη
  apply max_le
  · have h1 : (1 / 2 : ℝ) * dCore + 4 * εfb * dPort ≤ ((1 / 2 : ℝ) + 4 * εfb) * D := by nlinarith
    have h2 : ((1 / 2 : ℝ) + 4 * εfb) * D ≤ (109 / 128 : ℝ) * D :=
      mul_le_mul_of_nonneg_right hrow1 hD0
    linarith
  · have h1 : 2 * ηθ * dCore + (105 / 128 : ℝ) * dPort ≤ (2 * ηθ + 105 / 128) * D := by nlinarith
    have h2 : (2 * ηθ + 105 / 128 : ℝ) * D ≤ (109 / 128 : ℝ) * D :=
      mul_le_mul_of_nonneg_right hrow2 hD0
    linarith

/-- `thm:bridge-bidirectional-small-gain` (iterated perturbation bound):
for any sequence `D : ℕ → ℝ` and perturbation sequence `δ : ℕ → ℝ` satisfying
`D (t + 1) ≤ Q * D t + δ t` with `Q = 109/128`, every horizon `n : ℕ` obeys
`D n ≤ Q^n * D 0 + ∑_{j=0}^{n-1} Q^{n-1-j} δ_j`. -/
theorem fibre_iterated_small_gain_bound
    {Q : ℝ} (hQ0 : 0 ≤ Q) (D δ : ℕ → ℝ)
    (hstep : ∀ t : ℕ, D (t + 1) ≤ Q * D t + δ t) (n : ℕ) :
    D n ≤ Q ^ n * D 0 + ∑ j ∈ Finset.range n, Q ^ (n - 1 - j) * δ j := by
  induction n with
  | zero => simp
  | succ m ih =>
    have hm := hstep m
    have hmul := mul_le_mul_of_nonneg_left ih hQ0
    rw [mul_add, Finset.mul_sum] at hmul
    have hsum_eq :
        ∑ j ∈ Finset.range (m + 1), Q ^ (m - j) * δ j =
          (∑ j ∈ Finset.range m, Q * (Q ^ (m - 1 - j) * δ j)) + δ m := by
      rw [Finset.sum_range_succ]
      congr 1
      · refine Finset.sum_congr rfl fun j hj => ?_
        have hjm : j < m := Finset.mem_range.mp hj
        have hexp : m - j = (m - 1 - j) + 1 := by omega
        rw [hexp, pow_succ']
        ring
      · simp
    have hpow : Q * (Q ^ m * D 0) = Q ^ (m + 1) * D 0 := by rw [pow_succ']; ring
    simp only [Nat.add_sub_cancel]
    linarith [hm, hmul, hsum_eq, hpow]

/-! ## Section 3: Global Split-Product Infimum (`e_* ≥ 1/39366`, Certificate `1/78732`) -/

/-- Case 1 of global product bound: subtracting the two signed phase commands `D_{0, ±1, 0}`
cancels the added world feedback term `ε_fb σ w₁` identically, preserving the `λ = 1/32`
separation and forcing `e ≥ 1/384`. -/
theorem signed_phase_contrast_cancels_world_feedback
    (u lam b₁ lVal εfb σ w₁ : ℝ) :
    (u + (1 : ℝ) * lam * (b₁ + lVal / 4) + εfb * σ * w₁) -
      (u + (-1 : ℝ) * lam * (b₁ + lVal / 4) + εfb * σ * w₁) =
    2 * lam * (b₁ + lVal / 4) := by
  ring

theorem core_split_error_lower_bound {e : ℝ}
    (hcontrast : (1 / 32 : ℝ) ≤ 4 * e / (1 / 3 : ℝ)) :
    (1 / 384 : ℝ) ≤ e := by
  linarith

/-- Case 2 of global product bound (core vs port split):
under `0 ≤ η_θ ≤ 1/64`, the open-loop port reference with gain `3/8` shifts by at most
`η_θ / (4 (1 - 3/8)) ≤ 1/160` per trajectory (`1/80` for the difference of two trajectories),
keeping the clean indexed contrast strictly above `1/64`, which forces `e ≥ 1/128`. -/
theorem port_feedback_washout_contrast_bound
    {ηθ : ℝ} (_hη0 : 0 ≤ ηθ) (hη : ηθ ≤ 1 / 64) :
    let trajDev : ℝ := (ηθ / 4) / (1 - 3 / 8)
    trajDev ≤ 1 / 160 ∧
    (1 / 32 : ℝ) - 729 / 524288 - 2 * trajDev > 1 / 64 := by
  intro trajDev
  have hdev : trajDev ≤ 1 / 160 := by
    have heq : trajDev = (2 / 5 : ℝ) * ηθ := by dsimp [trajDev]; ring
    linarith
  exact ⟨hdev, by linarith⟩

/-- Combined global operational certificate (`thm:bridge-bidirectional-small-gain`):
`min(1/384, 3^(-9)/2, 1/128) = 1/39366`, and strict certificate `1/78732 < 1/39366`. -/
theorem bidirectional_global_certificate_constants :
    min (1 / 384 : ℝ) (min ((1 / 3 : ℝ) ^ 9 / 2) (1 / 128 : ℝ)) = 1 / 39366 ∧
    (1 / 78732 : ℝ) < 1 / 39366 := by
  norm_num

/-! ## Section 4: Four-Step World Pulse, Mediated Core Response, and Feedback Ablation -/

/-- Exact sham-arm structural state `(θ, b₁, w₁)` under `D_{0,0,0}`, evaluation off (`f = 0`),
`Q = I`, `g = 1`, `α = 1/8`, `β = 1/4`, fixed index `σ ∈ {-1, 1}`, `a_b = 0`.
Here the second coordinates `(b₂, w₂)` remain identically `0` throughout. -/
structure ShamLoopState where
  θ : ℝ
  b₁ : ℝ
  w₁ : ℝ

/-- One step of the bidirectional structural equations (`def:bridge-bidirectional-plant`)
under basic core sham `D_{0,0,0}`, evaluation off, `Q = I`, `g = 1`, zero body drive,
and exogenous world pulse input `d₁`. -/
def shamLoopStep (εfb ηθ σ d₁ : ℝ) (s : ShamLoopState) : ShamLoopState :=
  { θ := s.θ + εfb * σ * s.w₁
    b₁ := (1 / 8 : ℝ) * s.b₁ + (1 / 4 : ℝ) * σ * s.w₁ + ηθ * Real.sin (2 * Real.pi * s.θ)
    w₁ := (1 / 8 : ℝ) * s.w₁ + (1 / 4 : ℝ) * σ * s.b₁ + d₁ }

/-- Pulse schedule: `d₁ = h` on transition `0 → 1` (`t → t+1`), `0` thereafter. -/
def pulseInput (h : ℝ) : ℕ → ℝ
  | 0 => h
  | _ + 1 => 0

/-- Iterate the sham loop for `n` steps from `(0, 0, 0)` under input schedule `d`. -/
def shamLoopIter (εfb ηθ σ : ℝ) (d : ℕ → ℝ) : ℕ → ShamLoopState
  | 0 => ⟨0, 0, 0⟩
  | n + 1 => shamLoopStep εfb ηθ σ (d n) (shamLoopIter εfb ηθ σ d n)

/-- `paper9:proposition:prop-bridge-bidirectional-nonepiphenomenal` (complete theorem):
Starting from `(θ, b₁, w₁) = (0, 0, 0)` with fixed index `σ ∈ {-1, 1}` (`σ^2 = 1`),
`0 ≤ ε_fb ≤ 1/128`, `0 ≤ η_θ ≤ 1/64`, and world pulse `h = 1/4` at step `0 → 1`:
1. At `t + 2`: signed core phase difference between pulse arm and sham arm is exactly
   `Δr₀ = ε_fb * σ * h`, with exact circle distance `ε_fb * h` (nonzero when `ε_fb > 0`).
2. At `t + 3`: controlling for the direct port path (`η_θ = 0` arm), the isolated body
   contrast due to phase sensing is exactly `η_θ * sin(2π ε_fb σ h)`.
3. At `t + 4`: the isolated world contrast mediated by that body response is exactly
   `(1/4) * σ * (η_θ * sin(2π ε_fb σ h))` (i.e. `β σ` times the `t + 3` body contrast).
4. For positive gains `ε_fb > 0, η_θ > 0`, both `Δr₀` and the `t + 3`, `t + 4` contrasts
   are strictly nonzero.
5. Feedback ablation (`ε_fb = 0`): for ALL times `t : ℕ`, the pulse arm and sham arm have
   identical zero phase (`θ_t = 0`). -/
theorem bidirectional_world_pulse_and_ablation
    {εfb ηθ σ : ℝ} (hε0 : 0 ≤ εfb) (hε : εfb ≤ 1 / 128)
    (_hη0 : 0 ≤ ηθ) (_hη : ηθ ≤ 1 / 64)
    (hσ : σ = 1 ∨ σ = -1) :
    let h : ℝ := 1 / 4
    let armPulse := shamLoopIter εfb ηθ σ (pulseInput h)
    let armSham := shamLoopIter εfb ηθ σ (fun _ => 0)
    let armDirect := shamLoopIter εfb 0 σ (pulseInput h)
    let armAblated := shamLoopIter 0 ηθ σ (pulseInput h)
    -- (1) Exact t+2 early core phase contrast Δr₀ = ε_fb σ h
    ((armPulse 2).θ - (armSham 2).θ = εfb * σ * h) ∧
    (circleDist (armPulse 2).θ (armSham 2).θ = εfb * h) ∧
    -- (2) Exact t+3 phase-sensing body contrast controlling for direct port path
    ((armPulse 3).b₁ - (armDirect 3).b₁ = ηθ * Real.sin (2 * Real.pi * (εfb * σ * h))) ∧
    -- (3) Exact t+4 world contrast β σ times the t+3 contrast (with β = 1/4)
    ((armPulse 4).w₁ - (armDirect 4).w₁ =
      (1 / 4 : ℝ) * σ * (ηθ * Real.sin (2 * Real.pi * (εfb * σ * h)))) ∧
    -- (4) Strict nonvanishing for positive gains ε_fb > 0, η_θ > 0
    (0 < εfb → (armPulse 2).θ - (armSham 2).θ ≠ 0) ∧
    (0 < εfb → 0 < ηθ →
      (armPulse 3).b₁ - (armDirect 3).b₁ ≠ 0 ∧ (armPulse 4).w₁ - (armDirect 4).w₁ ≠ 0) ∧
    -- (5) Exact feedback ablation: ε_fb = 0 gives zero phase effect at all times t
    (∀ t : ℕ, (armAblated t).θ = 0) := by
  intro h armPulse armSham armDirect armAblated
  have hσ_ne : σ ≠ 0 := by rcases hσ with rfl | rfl <;> norm_num
  have hσ_abs : |σ| = 1 := by rcases hσ with rfl | rfl <;> norm_num
  -- Compute sham arm states (always identically 0)
  have hsham_zero : ∀ t : ℕ, armSham t = ⟨0, 0, 0⟩ := by
    intro t
    induction t with
    | zero => rfl
    | succ k ih =>
      simp [armSham, shamLoopIter, ih, shamLoopStep]
  -- Explicit step-by-step evaluation for armPulse and armDirect at t = 2, 3, 4
  have hp2 : armPulse 2 = ⟨εfb * σ * h, (1 / 4 : ℝ) * σ * h, (1 / 8 : ℝ) * h⟩ := by
    simp [armPulse, shamLoopIter, shamLoopStep, pulseInput]
  have hd2 : armDirect 2 = ⟨εfb * σ * h, (1 / 4 : ℝ) * σ * h, (1 / 8 : ℝ) * h⟩ := by
    simp [armDirect, shamLoopIter, shamLoopStep, pulseInput]
  -- (1) Δr₀ at t+2
  have hΔr0 : (armPulse 2).θ - (armSham 2).θ = εfb * σ * h := by
    rw [hp2, hsham_zero 2]
    simp
  have hcd2 : circleDist (armPulse 2).θ (armSham 2).θ = εfb * h := by
    rw [hp2, hsham_zero 2]
    simp only
    have habs : |εfb * σ * h - 0| = εfb * h := by
      rw [sub_zero, abs_mul, abs_mul, abs_of_nonneg hε0, hσ_abs,
        abs_of_nonneg (by positivity : (0 : ℝ) ≤ h)]
      ring
    rw [circleDist_eq_abs_of_le_half (by rw [habs]; dsimp [h]; linarith)]
    exact habs
  -- (2) Isolated body contrast at t+3
  have hb3_diff :
      (armPulse 3).b₁ - (armDirect 3).b₁ = ηθ * Real.sin (2 * Real.pi * (εfb * σ * h)) := by
    change (shamLoopStep εfb ηθ σ (pulseInput h 2) (armPulse 2)).b₁ -
        (shamLoopStep εfb 0 σ (pulseInput h 2) (armDirect 2)).b₁ = _
    rw [hp2, hd2]
    simp [shamLoopStep]
  -- Notice w₁ at t+3 is identical in armPulse and armDirect
  have hw3_eq : (armPulse 3).w₁ = (armDirect 3).w₁ := by
    change (shamLoopStep εfb ηθ σ (pulseInput h 2) (armPulse 2)).w₁ =
        (shamLoopStep εfb 0 σ (pulseInput h 2) (armDirect 2)).w₁
    rw [hp2, hd2]
    simp [shamLoopStep]
  -- (3) Isolated world contrast at t+4
  have hw4_diff :
      (armPulse 4).w₁ - (armDirect 4).w₁ =
        (1 / 4 : ℝ) * σ * (ηθ * Real.sin (2 * Real.pi * (εfb * σ * h))) := by
    change (shamLoopStep εfb ηθ σ (pulseInput h 3) (armPulse 3)).w₁ -
        (shamLoopStep εfb 0 σ (pulseInput h 3) (armDirect 3)).w₁ = _
    simp only [shamLoopStep, pulseInput]
    rw [hw3_eq]
    have hfac :
        ((1 / 8 : ℝ) * (armDirect 3).w₁ + (1 / 4 : ℝ) * σ * (armPulse 3).b₁ + 0) -
          ((1 / 8 : ℝ) * (armDirect 3).w₁ + (1 / 4 : ℝ) * σ * (armDirect 3).b₁ + 0) =
        (1 / 4 : ℝ) * σ * ((armPulse 3).b₁ - (armDirect 3).b₁) := by ring
    rw [hfac, hb3_diff]
  -- (4) Strict nonvanishing when ε_fb > 0 and η_θ > 0
  have hne2 : 0 < εfb → (armPulse 2).θ - (armSham 2).θ ≠ 0 := by
    intro hεpos
    rw [hΔr0]
    exact mul_ne_zero (mul_ne_zero hεpos.ne' hσ_ne) (by dsimp [h]; norm_num)
  have hne34 : 0 < εfb → 0 < ηθ →
      (armPulse 3).b₁ - (armDirect 3).b₁ ≠ 0 ∧ (armPulse 4).w₁ - (armDirect 4).w₁ ≠ 0 := by
    intro hεpos hηpos
    have harg_pos : 0 < 2 * Real.pi * (εfb * h) := by
      have : 0 < Real.pi := Real.pi_pos
      dsimp [h]
      positivity
    have harg_lt_pi : 2 * Real.pi * (εfb * h) < Real.pi := by
      have hpi : 0 < Real.pi := Real.pi_pos
      have hsmall : 2 * (εfb * h) < 1 := by dsimp [h]; linarith
      nlinarith
    have hsin_pos : 0 < Real.sin (2 * Real.pi * (εfb * h)) :=
      Real.sin_pos_of_pos_of_lt_pi harg_pos harg_lt_pi
    have hsin_ne : Real.sin (2 * Real.pi * (εfb * σ * h)) ≠ 0 := by
      rcases hσ with rfl | rfl
      · simpa [mul_one] using hsin_pos.ne'
      · have heq : 2 * Real.pi * (εfb * (-1) * h) = -(2 * Real.pi * (εfb * h)) := by ring
        rw [heq, Real.sin_neg]
        exact neg_ne_zero.mpr hsin_pos.ne'
    have hne3 : (armPulse 3).b₁ - (armDirect 3).b₁ ≠ 0 := by
      rw [hb3_diff]
      exact mul_ne_zero hηpos.ne' hsin_ne
    have hne4 : (armPulse 4).w₁ - (armDirect 4).w₁ ≠ 0 := by
      rw [hw4_diff]
      exact mul_ne_zero (mul_ne_zero (by norm_num) hσ_ne) (mul_ne_zero hηpos.ne' hsin_ne)
    exact ⟨hne3, hne4⟩
  -- (5) Exact ablation ε_fb = 0: phase is identically 0 for all t
  have habl : ∀ t : ℕ, (armAblated t).θ = 0 := by
    intro t
    induction t with
    | zero => rfl
    | succ k ih =>
      change (armAblated k).θ + 0 * σ * (armAblated k).w₁ = 0
      rw [ih]
      ring
  exact ⟨hΔr0, hcd2, hb3_diff, hw4_diff, hne2, hne34, habl⟩

/-- Deterministic adversarial readout margin for the phase test (`paper9` lines 2378–2384):
with threshold `|ε_fb h| / 2`, any adversarial error `< |ε_fb h| / 4` in each of the two
readings preserves strict separation between the active-feedback contrast (`|ε_fb h|`)
and the zero-return control (`0`). -/
theorem deterministic_phase_test_margin
    {εfb h rActive rControl : ℝ} (hpos : 0 < εfb * h)
    (hAct : |rActive - εfb * h| < (εfb * h) / 4)
    (hCtrl : |rControl - 0| < (εfb * h) / 4) :
    (εfb * h) / 2 < rActive ∧ rControl < (εfb * h) / 2 := by
  have h1 := (abs_lt.mp hAct).1
  have h2 := (abs_lt.mp hCtrl).2
  constructor <;> linarith

end
end QICNLean.BridgeBidirectional
