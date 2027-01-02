import QICNLeanV2.RegionalIncrementalStop
import QICNLeanV2.NoisyM4Identifiability

set_option linter.style.header false in
/-!
BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER ·
external_support_certified=false · external_holdout_used=false · human_review_signed=false
-/
namespace QICNLeanV2.RobustForceSynthesis

open Finset StopPassivity MultivariableStopPassivity PlasticDissipationIQC NonPassiveClosedLoopIQC
open RegionalIncrementalStop NoisyM4Identifiability GlobalIdentifiabilityAndZonotopes
open scoped RealInnerProductSpace
noncomputable section

variable {ι : Type*} {I : Finset ι} {α r m n : ι → ℝ}
variable {K p B x v w d D L g η : ℝ}

def margin (I : Finset ι) (α r : ι → ℝ) (K p B D : ℝ) :=
  1 - K / 2 - p + B * ∑ i ∈ I, α i * rhoIn (r i) D

def V (I : Finset ι) (α : ι → ℝ) (K p B x v : ℝ) (m : ι → ℝ) :=
  energy p K x v + B * bankEnergy I α m

def step (I : Finset ι) (α r : ι → ℝ) (K p B x v w d : ℝ) (m n : ι → ℝ) :=
  (∀ i ∈ I, |m i| ≤ r i) ∧ (∀ i ∈ I, n i = stopStep (r i) (m i) d) ∧
    x + d = plant p K B x v (-bankPort I α n) (-bankPort I α m) w

theorem ce_margin :
    let F := fun k => margin {()} (fun _ => 1) (fun _ => 1) k 1 2 3
    0 < F 1 ∧ F 2 < 0 := by
  norm_num [margin, rhoIn]

theorem schur_iff {a g : ℝ} (hg : 0 < g) :
    (∀ u z : ℝ, u ≠ 0 ∨ z ≠ 0 → 0 < a * u ^ 2 - z * u + g * z ^ 2) ↔ 1 < 4 * g * a := by
  constructor
  · intro h
    have v := h (2 * g) 1 (Or.inr one_ne_zero)
    apply lt_of_mul_lt_mul_left _ hg.le
    linarith
  intro h u z hz
  by_cases e : u = 0
  · rw [e]
    have := hz.resolve_left (not_not.mpr e)
    simp only [ne_eq] at this
    simpa using mul_pos hg (sq_pos_of_ne_zero this)
  apply pos_of_mul_pos_right _ (show 0 ≤ 4 * g by positivity)
  linarith only [mul_lt_mul_of_pos_right h (sq_pos_of_ne_zero e), sq_nonneg (2 * g * z - u)]

variable (ha : ∀ i ∈ I, 0 ≤ α i) (hb : 0 ≤ B)
include ha hb

theorem predictor (hk : 0 ≤ K) (hp : 0 ≤ p) (hg : 0 < g)
    (hl : 0 < L) (slope : K + p + B * ∑ i ∈ I, α i + 1 / (2 * g) ≤ L)
    (h : step I α r K p B x v w d m n) :
    d ^ 2 ≤ 2 * L * (V I α K p B x v m + g * w ^ 2) := by
  have mo : 0 ≤ (bankPort I α n - bankPort I α m) * d := by
    unfold bankPort
    rw [← sum_sub_distrib, sum_mul]
    apply sum_nonneg
    intro i hi
    rw [← mul_sub, mul_assoc, h.2.1 i hi]
    have a := abs_le.mp (h.1 i hi)
    exact mul_nonneg (ha i hi) ((sq_nonneg _).trans
      (stop_motion ((abs_nonneg _).trans (h.1 i hi)) a.1 a.2).1)
  have bank : 0 ≤ 2 * L ^ 2 * bankEnergy I α m + 2 * L * bankPort I α m * d +
      (∑ i ∈ I, α i) * d ^ 2 := by
    unfold bankEnergy bankPort
    rw [mul_sum, mul_sum, sum_mul, sum_mul, ← sum_add_distrib, ← sum_add_distrib]
    apply sum_nonneg
    intro i hi
    unfold storage
    linarith only [mul_nonneg (ha i hi) (sq_nonneg (L * m i + d))]
  have e := h.2.2
  unfold plant at e
  have aux : 2 * L * w * d ≤ 2 * g * L ^ 2 * w ^ 2 + 1 / (2 * g) * d ^ 2 := by
    field_simp
    linarith only [sq_nonneg (2 * g * L * w - d)]
  apply le_of_mul_le_mul_left _ hl
  unfold V energy
  linarith only [congrArg (fun y => 2 * L * d * y) e, aux,
    mul_nonneg hb bank, mul_nonneg hl.le (mul_nonneg hb mo),
    mul_nonneg hp (sq_nonneg (L * v - d)), mul_nonneg hk (sq_nonneg (L * x + d)),
    mul_le_mul_of_nonneg_right slope (sq_nonneg d)]

theorem regional_decay (hd : 0 < D) (hg : 0 < g)
    (cert : 1 ≤ 4 * g * (margin I α r K p B D - η))
    (h : step I α r K p B x v w d m n) (tube : |d| ≤ D) :
    V I α K p B (x + d) d n + η * d ^ 2 + p / 2 * (d - v) ^ 2 ≤
      V I α K p B x v m + g * w ^ 2 := by
  have loss : (∑ i ∈ I, α i * rhoIn (r i) D) * d ^ 2 ≤
      ∑ i ∈ I, α i * (huber (r i) d + 2 * (n i - m i) ^ 2) := by
    rw [sum_mul]
    apply sum_le_sum
    intro i hi
    rw [mul_assoc]
    exact mul_le_mul_of_nonneg_left
      ((huber_quadratic_lower_bound ((abs_nonneg _).trans (h.1 i hi)) hd tube).1.trans
        (le_add_of_nonneg_right (by positivity))) (ha i hi)
  have wd : w * d ≤ (margin I α r K p B D - η) * d ^ 2 + g * w ^ 2 := by
    apply le_of_mul_le_mul_left _ hg
    linarith only [mul_le_mul_of_nonneg_right cert (sq_nonneg d), sq_nonneg (2 * g * w - d)]
  unfold margin at wd
  unfold V
  linarith only [wd, mul_le_mul_of_nonneg_left loss hb,
    resonator_popov_huber p K B x v w d hb I α r m n ha h.1 h.2.1 h.2.2]

theorem safe_step (hk : 0 ≤ K) (hp : 0 ≤ p) (hg : 0 < g) (hd : 0 < D)
    (hl : 0 < L) (slope : K + p + B * ∑ i ∈ I, α i + 1 / (2 * g) ≤ L)
    (h : step I α r K p B x v w d m n)
    (reserve : V I α K p B x v m + g * w ^ 2 ≤ D ^ 2 / (2 * L)) : |d| ≤ D := by
  have s := (le_div_iff₀ (by positivity : 0 < 2 * L)).mp reserve
  nlinarith only [s, predictor ha hb hk hp hg hl slope h, sq_abs d, hd, abs_nonneg d]

theorem resonator_invariance (hk : 0 ≤ K) (hp : 0 ≤ p) (hg : 0 < g) (hd : 0 < D)
    (hl : 0 < L) (slope : K + p + B * ∑ i ∈ I, α i + 1 / (2 * g) ≤ L)
    (pos : 0 < η) (cert : 1 ≤ 4 * g * (margin I α r K p B D - η))
    (X U F : ℕ → ℝ) (M : ℕ → ι → ℝ)
    (run : ∀ t, step I α r K p B (X t) (U t) (F t) (U (t + 1)) (M t) (M (t + 1)))
    (shift : ∀ t, X (t + 1) = X t + U (t + 1)) (T : ℕ)
    (afford : V I α K p B (X 0) (U 0) (M 0) + g * ∑ t ∈ range T, (F t) ^ 2 ≤
      D ^ 2 / (2 * L)) :
    (∀ t < T, |U (t + 1)| ≤ D) ∧
    V I α K p B (X T) (U T) (M T) + η * ∑ t ∈ range T, |U (t + 1)| ^ 2 ≤
      V I α K p B (X 0) (U 0) (M 0) + g * ∑ t ∈ range T, (F t) ^ 2 := by
  refine energy_tube (V := fun t => V I α K p B (X t) (U t) (M t))
    (u := fun t => |U (t + 1)|) hg.le pos
    (fun t => safe_step ha hb hk hp hg hd hl slope (run t)) ?_ T afford
  intro t ht
  rw [shift, sq_abs]
  exact (le_add_of_nonneg_right (by positivity : 0 ≤ p / 2 * (U (t + 1) - U t) ^ 2)).trans
    (regional_decay ha hb hd hg cert (run t) ht)

theorem robust_design {Kmax pmax : ℝ} (hk : K ≤ Kmax) (hp : p ≤ pmax)
    (hg : 0 < g) (hd : 0 < D) (hl : 0 < L)
    (schur : 1 < 4 * g * (margin I α r Kmax pmax B D - η))
    (k0 : 0 ≤ K) (p0 : 0 ≤ p) (pos : 0 < η)
    (slope : Kmax + pmax + B * ∑ i ∈ I, α i + 1 / (2 * g) ≤ L)
    (hm : ∀ i ∈ I, |m i| ≤ r i) (x v w : ℝ) :
    (∃! d, x + d = plant p K B x v
      (-bankPort I α (fun i => stopStep (r i) (m i) d)) (-bankPort I α m) w) ∧
    η < margin I α r K p B D ∧ 0 < D ^ 2 / (2 * L) ∧
    (∀ u z : ℝ, u ≠ 0 ∨ z ≠ 0 →
      0 < (margin I α r K p B D - η) * u ^ 2 - z * u + g * z ^ 2) ∧
    ∀ (X U F : ℕ → ℝ) (M : ℕ → ι → ℝ),
      (∀ t, step I α r K p B (X t) (U t) (F t) (U (t + 1)) (M t) (M (t + 1))) →
      (∀ t, X (t + 1) = X t + U (t + 1)) → ∀ T : ℕ,
      V I α K p B (X 0) (U 0) (M 0) + g * ∑ t ∈ range T, (F t) ^ 2 ≤ D ^ 2 / (2 * L) →
      (∀ t < T, |U (t + 1)| ≤ D) ∧
      V I α K p B (X T) (U T) (M T) + η * ∑ t ∈ range T, |U (t + 1)| ^ 2 ≤
        V I α K p B (X 0) (U 0) (M 0) + g * ∑ t ∈ range T, (F t) ^ 2 := by
  have s : 1 < 4 * g * (margin I α r K p B D - η) := schur.trans_le
    (mul_le_mul_of_nonneg_left (by unfold margin; linarith) (by positivity))
  refine ⟨resonator_step_unique p K B x v w hb I α r m ha hm, ?_, by positivity,
    (schur_iff hg).mpr s,
    resonator_invariance ha hb k0 p0 hg hd hl (by linarith only [slope, hk, hp]) pos s.le⟩
  by_contra! h
  linarith [mul_nonpos_of_nonneg_of_nonpos hg.le (sub_nonpos.mpr h)]

omit hb in
theorem port_cap (hm : ∀ i ∈ I, |m i| ≤ r i) : |bankPort I α m| ≤ bankPort I α r := by
  refine (abs_sum_le_sum_abs _ _).trans (sum_le_sum ?_)
  intro i hi
  rw [abs_mul, abs_of_nonneg (ha i hi)]
  exact mul_le_mul_of_nonneg_left (hm i hi) (ha i hi)

theorem feedback_cap (h : step I α r K p B x v w d m n) :
    |B * (3 * bankPort I α n - 2 * bankPort I α m)| ≤ 5 * B * bankPort I α r := by
  have hn := port_cap (m := n) ha (r := r) (fun i hi => by
    rw [h.2.1 i hi]
    exact PureIntegratorStopPassivity.stopStep_abs_le ((abs_nonneg _).trans (h.1 i hi)) _ _)
  rw [abs_mul, abs_of_nonneg hb, mul_comm 5, mul_assoc]
  apply mul_le_mul_of_nonneg_left _ hb
  have u := abs_le.mp hn
  have v' := abs_le.mp (port_cap ha h.1)
  rw [abs_le]
  constructor <;> linarith

omit ha hb in
theorem split_force (a b c f : ℝ) :
    (a + b + c + f) ^ 2 ≤ 9 * (a ^ 2 + b ^ 2 + c ^ 2) + 3 / 2 * f ^ 2 := by
  linarith only [sq_nonneg (2 * (a + b + c) - f), sq_nonneg (a - b),
    sq_nonneg (a - c), sq_nonneg (b - c)]

/-- Detectability with a bounded residual from memory. Scale by 2K to avoid division. -/
theorem detect (hk : 0 < K) (hp : 0 ≤ p) (h : step I α r K p B x v w d m n) :
    2 * K * V I α K p B x v m ≤
    (9 * (1 - p) ^ 2 + 2 * K * p) * d ^ 2 +
    (9 * p ^ 2 + 2 * K * p) * (d - v) ^ 2 + 9 * w ^ 2 +
    3 / 2 * (5 * B * bankPort I α r) ^ 2 + 2 * K * B * bankEnergy I α r := by
  have me : bankEnergy I α m ≤ bankEnergy I α r := by
    apply sum_le_sum
    intro i hi
    apply mul_le_mul_of_nonneg_left _ (ha i hi)
    unfold storage
    nlinarith [h.1 i hi, sq_abs (m i), abs_nonneg (m i)]
  let f := -(B * (3 * bankPort I α n - 2 * bankPort I α m))
  have eq : (p - 1) * d + p * (v - d) + w + f = K * x := by
    have e := h.2.2
    unfold plant at e
    unfold f
    linarith
  have u := split_force ((p - 1) * d) (p * (v - d)) w f
  rw [eq] at u
  have hq : |f| ≤ 5 * B * bankPort I α r := by rw [abs_neg]; exact feedback_cap ha hb h
  have hf : f ^ 2 ≤ (5 * B * bankPort I α r) ^ 2 := by
    nlinarith [sq_abs f, abs_nonneg f]
  unfold V energy
  linarith only [u, hf, mul_le_mul_of_nonneg_left me (show 0 ≤ K * B by positivity),
    mul_nonneg (mul_nonneg hk.le hp) (sq_nonneg (2 * d - v))]

theorem persistent_decay {ℓ R : ℝ} (hk : 0 < K) (hp : 0 ≤ p)
    (hg : 0 < g) (hd : 0 < D) (hℓ : 0 < ℓ)
    (cert : 1 ≤ 4 * g * (margin I α r K p B D - η))
    (a : ℓ * (9 * (1 - p) ^ 2 + 2 * K * p) ≤ η)
    (b : ℓ * (9 * p ^ 2 + 2 * K * p) ≤ p / 2)
    (h : step I α r K p B x v w d m n) (tube : |d| ≤ D) (force : |w| ≤ R) :
    V I α K p B (x + d) d n ≤ (1 - 2 * K * ℓ) * V I α K p B x v m +
      (g + 9 * ℓ) * R ^ 2 +
      ℓ * (3 / 2 * (5 * B * bankPort I α r) ^ 2 + 2 * K * B * bankEnergy I α r) := by
  have u : w ^ 2 ≤ R ^ 2 := by nlinarith [sq_abs w, abs_nonneg w]
  linarith only [mul_le_mul_of_nonneg_left (detect ha hb hk hp h) hℓ.le,
    mul_le_mul_of_nonneg_left u (show 0 ≤ g + 9 * ℓ by positivity),
    mul_le_mul_of_nonneg_right a (sq_nonneg d), mul_le_mul_of_nonneg_right b (sq_nonneg (d - v)),
    regional_decay ha hb hd hg cert h tube]

variable {K₀ p₀ δ ε εy A t h τ Δ : ℝ}

def drift (I : Finset ι) (α r : ι → ℝ) (B D δ ε : ℝ) :=
  2 * δ * D + ε + 5 * B * bankPort I α r

def command (I : Finset ι) (α r : ι → ℝ) (K p B K₀ p₀ ε x v t d : ℝ)
    (m n : ι → ℝ) :=
  ∃ u : ℝ, |u| ≤ ε ∧ step I α r K p B x v (t + K₀ * x - p₀ * v + u) d m n

theorem track (hk : |K - K₀| ≤ δ) (hp : |p - p₀| ≤ δ)
    (hx : |x| ≤ D) (hv : |v| ≤ D) (cmd : command I α r K p B K₀ p₀ ε x v t d m n) :
    |d - t| ≤ drift I α r B D δ ε := by
  obtain ⟨u, hu, st⟩ := cmd
  have k := abs_le.mp ((abs_mul (K - K₀) x).le.trans
    (mul_le_mul hk hx (abs_nonneg _) ((abs_nonneg _).trans hk)))
  have a := abs_le.mp ((abs_mul (p - p₀) v).le.trans
    (mul_le_mul hp hv (abs_nonneg _) ((abs_nonneg _).trans hp)))
  have f := abs_le.mp (feedback_cap ha hb st)
  have eu := abs_le.mp hu
  have eq := st.2.2
  unfold plant at eq
  unfold drift
  rw [abs_le]
  constructor <;> linarith

def branch (I : Finset ι) (α r : ι → ℝ) (K p B K₀ p₀ ε εy A t z d y : ℝ)
    (m a n : ι → ℝ) :=
  command I α r K p B K₀ p₀ ε 0 0 A z m a ∧
  command I α r K p B K₀ p₀ ε z z (-2 * t) d a n ∧ |y - bankPort I α n| ≤ εy

theorem branch_safe {a : ι → ℝ} {z y ξ : ℝ} (hk : |K - K₀| ≤ δ) (hp : |p - p₀| ≤ δ)
    (hd : 0 ≤ D) (err : drift I α r B D δ ε ≤ ξ)
    (reset : |A| + ξ ≤ D) (rev : |-2 * t| + ξ ≤ D)
    (run : branch I α r K p B K₀ p₀ ε εy A t z d y m a n) :
    |z| ≤ D ∧ |d| ≤ D ∧ |y - bankPort I α n| ≤ εy ∧
    ∃ b : ι → ℝ, (∀ i ∈ I, |b i - stopStep (r i) (m i) A| ≤ 2 * ξ) ∧
      bankPort I α n = reversePort I α r (fun _ => (1 : ℝ)) b t := by
  have zero : |(0 : ℝ)| ≤ D := by simpa
  have e := (track ha hb hk hp zero zero run.1).trans err
  have hz : |z| ≤ D := by linarith [abs_sub_abs_le_abs_sub z A]
  have f := (track ha hb hk hp hz hz run.2.1).trans err
  refine ⟨hz, by linarith [abs_sub_abs_le_abs_sub d (-2 * t)], run.2.2,
    fun i => a i + (d - -2 * t), ?_, ?_⟩
  · intro i hi
    obtain ⟨_, _, u⟩ := run.1
    have g : |a i - stopStep (r i) (m i) A| ≤ ξ := by
      rw [u.2.1 i hi]
      exact (LureSmallGain.stop_projection_nonexpansive _ _ _).trans
        (by rw [add_sub_add_left_eq_sub]; exact e)
    rw [abs_le]
    constructor <;> linarith [abs_le.mp g, abs_le.mp f]
  · obtain ⟨_, _, u⟩ := run.2.1
    unfold bankPort reversePort coupledBankPort
    apply sum_congr rfl
    intro i hi
    rw [u.2.1 i hi]
    simp [coupledBankNext, coupledStopStep, stopStep, smul_eq_mul, add_assoc]

variable {ξ : ℝ}

def readError (I : Finset ι) (α : ι → ℝ) (εy ξ : ℝ) :=
  εy + ∑ i ∈ I, |α i| * (2 * ξ)

theorem safe_pair {a b l : ι → ℝ} {z Z e y Y : ℝ}
    (hk : |K - K₀| ≤ δ) (hp : |p - p₀| ≤ δ)
    (hd : 0 ≤ D) (err : drift I α r B D δ ε ≤ ξ)
    (reset : |A| + ξ ≤ D) (rev : |-2 * t| + ξ ≤ D)
    (satA : ∀ i ∈ I, 2 * r i ≤ |A|)
    (plus : branch I α r K p B K₀ p₀ ε εy A t z d y m a n)
    (minus : branch I α r K p B K₀ p₀ ε εy (-A) t Z e Y m b l) :
    (|z| ≤ D ∧ |d| ≤ D ∧ |Z| ≤ D ∧ |e| ≤ D) ∧
    |(-(y + Y) / 2) - load I α r (fun _ => (1 : ℝ)) 1 0 t| ≤ readError I α εy ξ := by
  obtain ⟨hz, hd', hy, u, hu, eu⟩ := branch_safe ha hb hk hp hd err reset rev plus
  obtain ⟨hZ, he, hY, v, hv, ev⟩ := branch_safe ha hb hk hp hd err
    (by rwa [abs_neg]) rev minus
  obtain ⟨_, _, st⟩ := plus.1
  have h := imperfect_reversal I α r (fun _ => (1 : ℝ))
    (fun i hi => (abs_nonneg _).trans (st.1 i hi)) m u v (fun _ => 2 * ξ) st.1 A t
    (by simpa using satA) (by simpa [coupledBankNext, coupledStopStep] using hu)
    (by simpa [coupledBankNext, coupledStopStep] using hv)
  rw [← eu, ← ev] at h
  simp only [Real.norm_eq_abs, smul_eq_mul, abs_one, mul_one] at h
  refine ⟨⟨hz, hd', hZ, he⟩, ?_⟩
  simp only [load, readError, smul_eq_mul, mul_one, zero_add, Real.inner_apply, one_mul]
  rw [abs_le]
  constructor <;> linarith [abs_le.mp h, abs_le.mp (branch_noise hy hY)]

omit ha hb

theorem robust_stencil (I : Finset ι) (α r : ι → ℝ)
    (hh : 0 < h) (ht : h ≤ τ) (hx : 0 ≤ ξ) (gap : h + ξ < Δ)
    (sep : separated I r (fun _ => (1 : ℝ)) 1 0 τ Δ)
    (y : ℝ → ℝ) (noise : ∀ t ∈ ({τ + h, τ, τ - h} : Finset ℝ),
      |y t - load I α r (fun _ => (1 : ℝ)) 1 0 t| ≤ readError I α εy ξ) :
    |weightEstimate h (y (τ + h)) (y τ) (y (τ - h)) -
      canonicalWeight I α r (fun _ => (1 : ℝ)) 1 τ| ≤ 4 * readError I α εy ξ / h := by
  let J : Finset ℝ := {τ + h, τ, τ - h}
  let f := fun t => if t ∈ J then y t else load I α r (fun _ => (1 : ℝ)) 1 0 t
  have err (t : ℝ) : |f t - load I α r (fun _ => (1 : ℝ)) 1 0 t| ≤ readError I α εy ξ := by
    unfold f
    split
    next e => exact noise t e
    next =>
      rw [sub_self, abs_zero]
      exact (abs_nonneg _).trans (noise τ (by simp))
  have u := noisy_second_difference_recovers_canonicalWeight I α r (fun _ => (1 : ℝ))
    (u := 1) (e := 0) (by simp) (by simp) hh ht (by linarith : h ≤ Δ) sep f err
  simpa [f, J] using u

theorem separated_actual {s R : ℝ} (gap : h + ξ < Δ) (sep : Δ ≤ |τ - R|)
    (offset : |s - τ| ≤ h + ξ) :
    (τ < R ∧ s < R) ∨ (R < τ ∧ R < s) := by
  have a := abs_le.mp offset
  rcases le_total τ R with e|e
  · rw [abs_of_nonpos (sub_nonpos.mpr e)] at sep
    left
    constructor <;> linarith
  rw [abs_of_nonneg (sub_nonneg.mpr e)] at sep
  right
  constructor <;> linarith

theorem reset_slack (hm : |x| ≤ D) (hs : 2 * D + ξ ≤ A) (err : |d - A| ≤ ξ) :
    stopStep D x d = D := by
  have h := shortfall D x d hm
  rw [max_eq_left (by linarith [abs_le.mp err])] at h
  exact sub_eq_zero.mp (abs_nonpos_iff.mp h)

theorem ce_probe :
    command {()} (fun _ => 1) (fun _ => 1) 1 1 2 1 1 0 0 0 10 4
      (fun _ => 0) (fun _ => 1) ∧
    (3 : ℝ) < |(4 : ℝ)| ∧ (3 : ℝ) ^ 2 / (2 * 5) < 10 ^ 2 := by
  refine ⟨⟨0, ?_⟩, by norm_num, by norm_num⟩
  norm_num [step, plant, bankPort, stopStep, LureSmallGain.clamp, min_def, max_def]

/-- A bounded force perturbation moves both outer samples past the adjacent
thresholds. Every actual displacement still lies inside the tube of radius eight. -/
theorem ce_command_alias :
    let a := fun i : Bool => if i then (6 : ℝ) else 4
    let R := fun i : Bool => if i then (1 : ℝ) else 3
    let y := fun s => loadB 1 1 (2 + 3 * (s - 2))
    let K := (1001 : ℝ) / 10000
    let p := (19 : ℝ) / 20
    let b := (1 : ℝ) / 100
    0 < margin univ a R K p b 8 ∧
    (∀ s ∈ ({5/2, 2, 3/2} : Finset ℝ),
      let u := -2 * (2 + 3 * (s - 2))
      |u| ≤ 8 ∧ ∃ P N m n M N',
        branch univ a R K p b K p 3 0 6 s 6 u P 0 m n ∧
        branch univ a R K p b K p 3 0 (-6) s (-6) u N 0 M N' ∧
        -(P + N) / 2 = y s) ∧
    weightB 1 1 = 0 ∧ weightEstimate (1/2) (y (5/2)) (y 2) (y (3/2)) = 10 := by
  intro a R y K p b
  have hr (i : Bool) (_ : i ∈ univ) : 0 ≤ R i := by cases i <;> norm_num [R]
  have hm (i : Bool) (hi : i ∈ univ) : |(0 : Bool → ℝ) i| ≤ R i := by
    simpa using hr i hi
  have ha' (i : Bool) (_ : i ∈ univ) : 0 ≤ a i := by cases i <;> norm_num [a]
  let next := fun m d => coupledBankNext R m (fun _ => (1 : ℝ)) d
  have update (m : Bool → ℝ) (d : ℝ) (i : Bool) : next m d i = stopStep (R i) (m i) d := by
    simp [next, coupledBankNext, coupledStopStep]
  have admiss (m : Bool → ℝ) (d : ℝ) (i : Bool) (hi : i ∈ univ) :
      |next m d i| ≤ R i := by
    rw [update]
    exact PureIntegratorStopPassivity.stopStep_abs_le (hr i hi) _ _
  have realize (m : Bool → ℝ) (mem : ∀ i ∈ univ, |m i| ≤ R i)
      (x v t d : ℝ) (err : |d - t| ≤ 2) :
      command univ a R K p b K p 3 x v t d m (next m d) := by
    let e := d - t + b * (3 * bankPort univ a (next m d) - 2 * bankPort univ a m)
    have st : step univ a R K p b x v (t + K * x - p * v + e) d m (next m d) := by
      refine ⟨mem, fun i _ => update m d i, ?_⟩
      unfold plant e
      ring
    have cap := feedback_cap ha' (by norm_num [b] : 0 ≤ b) st
    have force : bankPort univ a R = 18 := by norm_num [bankPort, a, R, Fintype.sum_bool]
    rw [force] at cap
    refine ⟨e, ?_, st⟩
    exact (abs_add_le _ _).trans ((add_le_add err cap).trans (by norm_num [b]))
  obtain ⟨zero, _, bad⟩ := ce_v1_step_exceeds_gap_merges_thresholds
  refine ⟨by norm_num [margin, K, p, b, a, R, Fintype.sum_bool, rhoIn], ?_, zero, ?_⟩
  · intro s hs u
    have h : |u| ≤ 8 ∧ |u - -2 * s| ≤ 2 := by
      simp only [mem_insert, mem_singleton] at hs
      rcases hs with rfl|rfl|rfl <;> norm_num [u]
    let m := next 0 6
    let M := next 0 (-6)
    refine ⟨h.1, bankPort univ a (next m u), bankPort univ a (next M u),
      m, next m u, M, next M u,
      ⟨realize 0 hm 0 0 6 6 (by norm_num), realize m (admiss _ _) 6 6 _ _ h.2, by simp⟩,
      ⟨realize 0 hm 0 0 (-6) (-6) (by norm_num),
        realize M (admiss _ _) (-6) (-6) _ _ h.2, by simp⟩, ?_⟩
    have eq := bank_reversal_recovers_loading univ a R (fun _ => (1 : ℝ)) hr 0 hm
      6 (2 + 3 * (s - 2)) (by intro i _; cases i <;> norm_num [R])
    simp only [coupledBankPort, smul_eq_mul, mul_one] at eq
    simp only [bankPort, m, M, next, u, y, loadB, a, R, mul_one] at eq ⊢
    linarith only [eq]
  · unfold y
    norm_num [weightEstimate] at bad ⊢
    linarith

include ha hb in
theorem safe_identification
    (hk : |K - K₀| ≤ δ) (hp : |p - p₀| ≤ δ)
    (hd : 0 ≤ D) (err : drift I α r B D δ ε ≤ ξ)
    (reset : |A| + ξ ≤ D) (rev : 2 * (τ + h) + ξ ≤ D)
    (satA : ∀ i ∈ I, 2 * r i ≤ |A|)
    (hh : 0 < h) (ht : h ≤ τ) (hx : 0 ≤ ξ) (gap : h + ξ < Δ)
    (sep : separated I r (fun _ => (1 : ℝ)) 1 0 τ Δ)
    (z Z d e y Y : ℝ → ℝ)
    (data : ∀ t ∈ ({τ + h, τ, τ - h} : Finset ℝ), ∃ m a b n l,
      branch I α r K p B K₀ p₀ ε εy A t (z t) (d t) (y t) m a n ∧
      branch I α r K p B K₀ p₀ ε εy (-A) t (Z t) (e t) (Y t) m b l) :
    let obs := fun t => -(y t + Y t) / 2
    (∀ t ∈ ({τ + h, τ, τ - h} : Finset ℝ),
      |z t| ≤ D ∧ |d t| ≤ D ∧ |Z t| ≤ D ∧ |e t| ≤ D) ∧
    |weightEstimate h (obs (τ + h)) (obs τ) (obs (τ - h)) -
      canonicalWeight I α r (fun _ => (1 : ℝ)) 1 τ| ≤ 4 * readError I α εy ξ / h := by
  intro obs
  have pair (t) (ht' : t ∈ ({τ + h, τ, τ - h} : Finset ℝ)) :
      (|z t| ≤ D ∧ |d t| ≤ D ∧ |Z t| ≤ D ∧ |e t| ≤ D) ∧
      |obs t - load I α r (fun _ => (1 : ℝ)) 1 0 t| ≤ readError I α εy ξ := by
    obtain ⟨m, a, b, n, l, plus, minus⟩ := data t ht'
    apply safe_pair ha hb hk hp hd err reset _ satA plus minus
    simp only [mem_insert, mem_singleton] at ht'
    rw [← le_sub_iff_add_le, abs_le]
    rcases ht' with rfl|rfl|rfl <;> constructor <;> linarith
  exact ⟨fun t ht' => (pair t ht').1, robust_stencil I α r hh ht hx gap sep obs
    (fun t ht' => (pair t ht').2)⟩

end
end QICNLeanV2.RobustForceSynthesis
