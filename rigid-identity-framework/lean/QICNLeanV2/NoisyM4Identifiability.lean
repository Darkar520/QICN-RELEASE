import QICNLeanV2.GlobalIdentifiabilityAndZonotopes

set_option linter.style.header false in
/-!
BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER ·
external_support_certified=false · external_holdout_used=false · human_review_signed=false
-/

namespace QICNLeanV2.NoisyM4Identifiability

open Finset
open scoped RealInnerProductSpace
open QICNLeanV2.LureSmallGain (clamp stop_projection_nonexpansive)
open QICNLeanV2.StopPassivity QICNLeanV2.MultivariableStopPassivity
noncomputable section
open QICNLeanV2.GlobalIdentifiabilityAndZonotopes

variable {h ε Δ τ : ℝ}

def weightEstimate (h p z n : ℝ) := -(p - 2 * z + n) / h

theorem stencil_error (hh : 0 < h) {p z n a b c : ℝ}
    (hp : |a - p| ≤ ε) (hz : |b - z| ≤ ε) (hn : |c - n| ≤ ε) :
    |weightEstimate h a b c - weightEstimate h p z n| ≤ 4 * ε / h := by
  unfold weightEstimate
  rw [← sub_div, abs_div, abs_of_pos hh]
  apply div_le_div_of_nonneg_right _ hh.le
  rw [abs_le] at *
  constructor <;> linarith

theorem stencil_sharp (hh : 0 < h) (he : 0 ≤ ε) (p z n : ℝ) :
    |weightEstimate h (p - ε) (z + ε) (n - ε) - weightEstimate h p z n| = 4 * ε / h := by
  unfold weightEstimate
  rw [← sub_div, show -(p - ε - 2 * (z + ε) + (n - ε)) - -(p - 2 * z + n) = 4 * ε by ring,
    abs_of_nonneg (by positivity : 0 ≤ 4 * ε / h)]

theorem branch_noise {a b x y : ℝ} (hx : |x - a| ≤ ε) (hy : |y - b| ≤ ε) :
    |(-(x + y) / 2) - (-(a + b) / 2)| ≤ ε := by
  rw [abs_le] at *
  constructor <;> linarith

private theorem flat_piece {a b r : ℝ} (gap : |b| ≤ |(|a| - r)|) :
    clamp (-r) r (a + b) - 2 * clamp (-r) r a + clamp (-r) r (a - b) = 0 := by
  rcases le_total r |a| with h | h
  · rw [abs_of_nonneg (sub_nonneg.mpr h), abs_le] at gap
    rcases le_total 0 a with s | s
    · rw [abs_of_nonneg s] at gap
      have sat (t : ℝ) (ht : r ≤ t) : clamp (-r) r t = r :=
        min_eq_left (ht.trans (le_max_right _ _))
      rw [sat _ (by linarith), sat _ (by linarith), sat _ (by linarith)]
      ring
    · rw [abs_of_nonpos s] at gap
      have sat (t : ℝ) (ht : t ≤ -r) : clamp (-r) r t = min r (-r) := by
        rw [clamp, max_eq_left ht]
      rw [sat _ (by linarith), sat _ (by linarith), sat _ (by linarith)]
      ring
  · rw [abs_of_nonpos (sub_nonpos.mpr h), abs_le] at gap
    have := le_abs_self a
    have := neg_le_abs a
    have lin (t : ℝ) (ht : -r ≤ t) (ht' : t ≤ r) : clamp (-r) r t = t := by
      rw [clamp, max_eq_right ht, min_eq_right ht']
    rw [lin _ (by linarith) (by linarith), lin _ (by linarith) (by linarith),
      lin _ (by linarith) (by linarith)]
    ring

private theorem kink {s r : ℝ} (hs : s ≠ 0) (hr : r / |s| = τ)
    (hh : 0 < h) (ht : h ≤ τ) :
    clamp (-r) r (τ * s + h * s) - 2 * clamp (-r) r (τ * s) +
      clamp (-r) r (τ * s - h * s) = -(h * s) := by
  have eq := (div_eq_iff (abs_pos.mpr hs).ne').mp hr
  have ht' := mul_nonneg (sub_nonneg.mpr ht) (abs_nonneg s)
  have hp := mul_nonneg hh.le (abs_nonneg s)
  rcases le_total 0 s with st | st
  · rw [abs_of_nonneg st] at eq ht' hp
    unfold clamp
    rw [max_eq_right (by nlinarith), min_eq_left (by nlinarith),
      max_eq_right (by nlinarith), min_eq_left (by nlinarith),
      max_eq_right (by nlinarith), min_eq_right (by nlinarith)]
    linarith
  · rw [abs_of_nonpos st] at eq ht' hp
    unfold clamp
    rw [max_eq_left (by nlinarith), min_eq_right (by nlinarith),
      max_eq_left (by nlinarith), min_eq_right (by nlinarith),
      max_eq_right (by nlinarith), min_eq_right (by nlinarith)]
    linarith

section Bank
variable {ι H : Type*} [NormedAddCommGroup H] [InnerProductSpace ℝ H]
variable (I : Finset ι) (α r : ι → ℝ) (c : ι → H) {u e : H}

def separated (u e : H) (τ Δ : ℝ) :=
  ∀ i ∈ I, ¬(⟪c i, u⟫ ≠ 0 ∧ c i = ⟪c i, u⟫ • u ∧ r i / |⟪c i, u⟫| = τ) →
    Δ * |⟪c i, u⟫| ≤ |(|⟪c i, e + τ • u⟫| - r i)|

def load (u e : H) (τ : ℝ) := ⟪u, zeroMemoryLoading I α r c (e + τ • u)⟫

theorem gap_formula (hu : ‖u‖ = 1) (he : ⟪u, e⟫ = 0)
    (hh : 0 < h) (ht : h ≤ τ) (hd : h ≤ Δ) (sep : separated I r c u e τ Δ) :
    weightEstimate h (load I α r c u e (τ + h)) (load I α r c u e τ)
      (load I α r c u e (τ - h)) = canonicalWeight I α r c u τ := by
  classical
  have port (t : ℝ) : load I α r c u e t =
      ∑ i ∈ I, α i * ⟪c i, u⟫ * clamp (-r i) (r i) ⟪c i, e + t • u⟫ := by
    unfold load zeroMemoryLoading coupledBankPort
    rw [inner_sum]
    apply sum_congr rfl
    intro i _
    rw [real_inner_smul_right, real_inner_comm u]
    ring
  rw [weightEstimate, port, port, port, mul_sum, ← sum_sub_distrib, ← sum_add_distrib,
    ← sum_neg_distrib, sum_div, canonicalWeight]
  apply sum_congr rfl
  intro i hi
  have plus : ⟪c i, e + (τ + h) • u⟫ = ⟪c i, e + τ • u⟫ + h * ⟪c i, u⟫ := by
    rw [add_smul, ← add_assoc, inner_add_right, real_inner_smul_right]
  have minus : ⟪c i, e + (τ - h) • u⟫ = ⟪c i, e + τ • u⟫ - h * ⟪c i, u⟫ := by
    rw [sub_smul, ← add_sub_assoc, inner_sub_right, real_inner_smul_right]
  rw [plus, minus]
  split_ifs with hit
  · have cent : ⟪c i, e + τ • u⟫ = τ * ⟪c i, u⟫ := by
      rw [inner_add_right, real_inner_smul_right]
      have h0 : ⟪c i, e⟫ = 0 := by rw [hit.2.1, real_inner_smul_left, he, mul_zero]
      rw [h0, zero_add]
    have hn : ‖c i‖ ^ 2 = ⟪c i, u⟫ ^ 2 := by
      conv_lhs => rw [hit.2.1]
      rw [norm_smul, Real.norm_eq_abs, hu, mul_one, sq_abs]
    rw [cent, hn, div_eq_iff hh.ne']
    linear_combination -α i * ⟪c i, u⟫ * kink hit.1 hit.2.2 hh ht
  · have small : |h * ⟪c i, u⟫| ≤ |(|⟪c i, e + τ • u⟫| - r i)| := by
      rw [abs_mul, abs_of_pos hh]
      exact (mul_le_mul_of_nonneg_right hd (abs_nonneg _)).trans (sep i hi hit)
    rw [div_eq_iff hh.ne']
    linear_combination -α i * ⟪c i, u⟫ * flat_piece small

theorem noisy_second_difference_recovers_canonicalWeight (hu : ‖u‖ = 1) (he : ⟪u, e⟫ = 0)
    (hh : 0 < h) (ht : h ≤ τ) (hd : h ≤ Δ) (sep : separated I r c u e τ Δ)
    (y : ℝ → ℝ) (noise : ∀ t, |y t - load I α r c u e t| ≤ ε) :
    |weightEstimate h (y (τ + h)) (y τ) (y (τ - h)) - canonicalWeight I α r c u τ| ≤ 4 * ε / h := by
  rw [← gap_formula I α r c hu he hh ht hd sep]
  exact stencil_error hh (noise _) (noise _) (noise _)

theorem noisy_zonotope_support_recovers_axisYieldForce (hu : ‖u‖ = 1) :
    ∃ e : H, ⟪u, e⟫ = 0 ∧ ∃ δ > 0, ∀ h : ℝ, 0 < h → h < δ →
      ∀ y : H → ℝ, (∀ x, |y x - zonotopeSupport I α r c x| ≤ ε) →
        |(y (e + h • u) - 2 * y e + y (e - h • u)) / (2 * h) -
          axisYieldForce I α r c u| ≤ 2 * ε / h := by
  obtain ⟨z, hz, δ, hδ, formula⟩ :=
    zonotope_support_second_difference_recovers_axisYieldForce I α r c hu
  refine ⟨z, hz, δ, hδ, ?_⟩
  intro t ht htd y noise
  rw [← formula t ht htd, ← sub_div, abs_div, abs_of_pos (by positivity : 0 < 2 * t),
    show 2 * ε / t = 4 * ε / (2 * t) by ring]
  apply div_le_div_of_nonneg_right _ (by positivity)
  have hp := abs_le.mp (noise (z + t • u))
  have hn := abs_le.mp (noise (z - t • u))
  have h0 := abs_le.mp (noise z)
  rw [abs_le]
  constructor <;> linarith


def reversePort (m : ι → ℝ) (v : H) :=
  coupledBankPort I α c (coupledBankNext r m c ((-2 : ℝ) • v))

theorem port_residual (m n δ : ι → ℝ) (v : H) (hm : ∀ i ∈ I, |m i - n i| ≤ δ i) :
    ‖reversePort I α r c m v - reversePort I α r c n v‖ ≤
      ∑ i ∈ I, |α i| * δ i * ‖c i‖ := by
  unfold reversePort coupledBankPort
  rw [← sum_sub_distrib]
  refine (norm_sum_le _ _).trans (sum_le_sum ?_)
  intro i hi
  rw [← sub_smul, ← mul_sub, norm_smul, Real.norm_eq_abs, abs_mul]
  apply mul_le_mul_of_nonneg_right _ (norm_nonneg _)
  apply mul_le_mul_of_nonneg_left _ (abs_nonneg _)
  unfold coupledBankNext coupledStopStep stopStep
  exact (stop_projection_nonexpansive _ _ _).trans (by rw [add_sub_add_right_eq_sub]; exact hm i hi)

theorem imperfect_reversal (hr : ∀ i ∈ I, 0 ≤ r i) (m a b δ : ι → ℝ)
    (hm : ∀ i ∈ I, |m i| ≤ r i) (w v : H) (hw : ∀ i ∈ I, 2 * r i ≤ |⟪c i, w⟫|)
    (ha : ∀ i ∈ I, |a i - coupledBankNext r m c w i| ≤ δ i)
    (hb : ∀ i ∈ I, |b i - coupledBankNext r m c (-w) i| ≤ δ i) :
    ‖(-(1 / 2) : ℝ) • (reversePort I α r c a v + reversePort I α r c b v) -
      zeroMemoryLoading I α r c v‖ ≤ ∑ i ∈ I, |α i| * δ i * ‖c i‖ := by
  have eq := bank_reversal_recovers_loading I α r c hr m hm w v hw
  change (-(1 / 2) : ℝ) • (reversePort I α r c (coupledBankNext r m c w) v +
    reversePort I α r c (coupledBankNext r m c (-w)) v) = _ at eq
  rw [← eq, ← smul_sub, add_sub_add_comm, norm_smul, Real.norm_eq_abs, abs_neg,
    abs_of_pos (by norm_num : (0 : ℝ) < 1 / 2)]
  apply (mul_le_mul_of_nonneg_left (norm_add_le _ _) (by norm_num : (0 : ℝ) ≤ 1 / 2)).trans
  linarith only [port_residual I α r c a _ δ v ha, port_residual I α r c b _ δ v hb]

end Bank

theorem shortfall (r m d : ℝ) (hm : |m| ≤ r) :
    |stopStep r m d - r| ≤ max 0 (2 * r - d) := by
  have := abs_le.mp hm
  unfold stopStep clamp
  simp only [min_def, max_def, abs_le]
  split_ifs <;> constructor <;> linarith

theorem ce_v1_undersaturated_reversal_biases_loading :
    let y := fun m : ℝ => -(stopStep 1 (stopStep 1 m 1) 0 +
      stopStep 1 (stopStep 1 m (-1)) 0) / 2
    y 1 = -(1 / 2) ∧ y (-1) = 1 / 2 ∧ clamp (-1) 1 0 = 0 := by
  norm_num [stopStep, clamp]

theorem step_optimum (hh : 0 < h) (hd : h ≤ Δ) (he : 0 ≤ ε) :
    4 * ε / Δ ≤ 4 * ε / h := by
  exact div_le_div_of_nonneg_left (by positivity) hh hd



/-- Scalar banks realized as canonical M4 loadings. -/
def loadA (D q t : ℝ) :=
  zeroMemoryLoading univ (fun _ : Unit => 8 * q) (fun _ => 2 * D) (fun _ => (1 : ℝ)) t

def loadB (D q t : ℝ) :=
  zeroMemoryLoading univ (fun i : Bool => if i then 6 * q else 4 * q)
    (fun i => if i then D else 3 * D) (fun _ => (1 : ℝ)) t

def weightA (D q : ℝ) :=
  canonicalWeight univ (fun _ : Unit => 8 * q) (fun _ => 2 * D) (fun _ => (1 : ℝ)) 1 (2 * D)

def weightB (D q : ℝ) :=
  canonicalWeight univ (fun i : Bool => if i then 6 * q else 4 * q)
    (fun i => if i then D else 3 * D) (fun _ => (1 : ℝ)) 1 (2 * D)

private theorem weights (hd : 0 < Δ) (q : ℝ) :
    weightA Δ q = 8 * q ∧ weightB Δ q = 0 := by
  have h1 : Δ ≠ 2 * Δ := by linarith
  have h3 : 3 * Δ ≠ 2 * Δ := by linarith
  simp [weightA, weightB, canonicalWeight, h1, h3]

private theorem tent (hd : 0 < Δ) {t : ℝ} (ht : 0 ≤ t) :
    |8 * min (2 * Δ) t - 6 * min Δ t - 4 * min (3 * Δ) t| ≤ 2 * Δ := by
  simp only [min_def, abs_le]
  split_ifs <;> constructor <;> linarith

theorem uniform_collision (hd : 0 < Δ) (he : 0 < ε) (t : ℝ) (ht : 0 ≤ t) :
    |loadA Δ (ε / Δ) t - loadB Δ (ε / Δ) t| ≤ 2 * ε := by
  have c1 : -Δ ≤ t := by linarith
  have c2 : -(2 * Δ) ≤ t := by linarith
  have c3 : -(3 * Δ) ≤ t := by linarith
  have eq : loadA Δ (ε / Δ) t - loadB Δ (ε / Δ) t =
      ε / Δ * (8 * min (2 * Δ) t - 6 * min Δ t - 4 * min (3 * Δ) t) := by
    simp [loadA, loadB, zeroMemoryLoading, coupledBankPort, clamp,
      max_eq_right c1, max_eq_right c2, max_eq_right c3]
    ring
  rw [eq, abs_mul, abs_of_pos (by positivity : 0 < ε / Δ)]
  apply (mul_le_mul_of_nonneg_left (tent hd ht) (by positivity : 0 ≤ ε / Δ)).trans
  exact le_of_eq (by field_simp)

/-- One common transcript of the entire half-line, even for adaptive estimators. -/
theorem noisy_m4_minimax_lower_bound (hd : 0 < Δ) (he : 0 < ε) :
    let q := ε / Δ
    weightA Δ q - weightB Δ q = 8 * q ∧
    ∃ y : ℝ → ℝ, (∀ t ≥ 0, |y t - loadA Δ q t| ≤ ε ∧ |y t - loadB Δ q t| ≤ ε) ∧
      ∀ g : (ℝ → ℝ) → ℝ,
        4 * ε / Δ ≤ max |g y - weightA Δ q| |g y - weightB Δ q| := by
  intro q
  obtain ⟨ha, hb⟩ := weights hd q
  rw [ha, hb, sub_zero]
  refine ⟨rfl, fun t => (loadA Δ q t + loadB Δ q t) / 2, ?_, ?_⟩
  · intro t ht
    have hx : |loadA Δ q t - loadB Δ q t| ≤ 2 * ε := uniform_collision hd he t ht
    simp only [abs_le] at hx ⊢
    constructor <;> constructor <;> linarith
  · intro g
    rw [show 4 * ε / Δ = 4 * q by unfold q; ring]
    generalize g _ = a
    have h1 := (neg_le_abs (a - 8 * q)).trans (le_max_left _ |a - 0|)
    have h2 := (le_abs_self (a - 0)).trans (le_max_right |a - 8 * q| _)
    linarith

theorem ce_v1_step_exceeds_gap_merges_thresholds :
    let y := loadB 1 1
    weightB 1 1 = 0 ∧ weightEstimate 1 (y 3) (y 2) (y 1) = 0 ∧
      weightEstimate (3 / 2) (y (7 / 2)) (y 2) (y (1 / 2)) = 10 / 3 := by
  refine ⟨(weights (by norm_num : (0 : ℝ) < 1) 1).2, ?_, ?_⟩ <;>
    norm_num [weightEstimate, loadB, zeroMemoryLoading, coupledBankPort, clamp]

/-- With access to both raw branches, one common noisy trace still hides
a weight difference ε / Δ, since no stop reading exceeds its radius. -/
theorem raw_branches_lower_bound (hd : 0 < Δ) (he : 0 < ε)
    (m : ℝ) (g : (Bool → ℝ → ℝ) → ℝ) :
    let q := ε / Δ
    let z := fun b : Bool => fun t : ℝ =>
      stopStep (2 * Δ) (stopStep (2 * Δ) m (if b then 4 * Δ else -(4 * Δ))) (-2 * t)
    let y := fun b t => (3 * q / 2) * z b t
    (∀ b t, |y b t - q * z b t| ≤ ε ∧ |y b t - 2 * q * z b t| ≤ ε) ∧
      ε / (2 * Δ) ≤ max |g y - weightA Δ (q / 8)| |g y - weightA Δ (q / 4)| := by
  intro q z y
  constructor
  · intro b t
    have hz : |z b t| ≤ 2 * Δ := by
      apply abs_le.mpr
      unfold z stopStep clamp
      exact ⟨le_min (by linarith) (le_max_left _ _), min_le_left _ _⟩
    have hh : |q * z b t| ≤ 2 * ε := by
      rw [abs_mul, abs_of_pos (by unfold q; positivity : 0 < q)]
      apply (mul_le_mul_of_nonneg_left hz (by unfold q; positivity : 0 ≤ q)).trans
      exact le_of_eq (by unfold q; field_simp)
    unfold y
    simp only [abs_le] at hh ⊢
    constructor <;> constructor <;> linarith
  · rw [(weights hd _).1, (weights hd _).1, show ε / (2 * Δ) = q / 2 by unfold q; ring]
    exact le_max_iff.mpr (by
      by_cases h : 3 * q / 2 ≤ g y
      · left; exact le_trans (by linarith) (le_abs_self _)
      · right; exact le_trans (by linarith) (neg_le_abs _))


end

end QICNLeanV2.NoisyM4Identifiability
