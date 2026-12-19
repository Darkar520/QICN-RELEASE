import QICNLeanV2.StopPassivity
import Mathlib.Analysis.Real.Sqrt

/-!
# Midpoint integrator with an implicit bank of stops

The increment is X - x. The port uses the new memory. Energy controls
velocity and memory, while position has a free translation mode.
-/
namespace QICNLeanV2.PureIntegratorStopPassivity

open StopPassivity Finset Filter
open scoped Topology
noncomputable section
variable {ι : Type*}

def pureEnergy (I : Finset ι) (α : ι → ℝ) (v : ℝ) (m : ι → ℝ) :=
  storage v + bankEnergy I α m

def stictionCap (I : Finset ι) (α r : ι → ℝ) := ∑ i ∈ I, α i * r i

def bankStiffness (I : Finset ι) (α : ι → ℝ) := ∑ i ∈ I, α i

def pureDisp (I : Finset ι) (D : ℝ) (α r m : ι → ℝ) (v f : ℝ) :=
  proximal I (2 + D) α r m (2 * v + f)

def pureStep (I : Finset ι) (D : ℝ) (α r : ι → ℝ)
    (x v : ℝ) (m : ι → ℝ) (f X V : ℝ) (n : ι → ℝ) : Prop :=
  X - x = (v + V) / 2 ∧ V - v = f - D * (X - x) - bankPort I α n ∧
  ∀ i ∈ I, n i = stopStep (r i) (m i) (X - x)

def pureTraj (I : Finset ι) (D : ℝ) (α r : ι → ℝ) (x v : ℕ → ℝ)
    (m : ℕ → ι → ℝ) (f : ℕ → ℝ) : Prop :=
  ∀ t, pureStep I D α r (x t) (v t) (m t) (f t) (x (t+1)) (v (t+1)) (m (t+1))

variable {I : Finset ι} {D : ℝ} {α r : ι → ℝ}
variable {x y v w f g : ℕ → ℝ} {m n : ℕ → ι → ℝ}

theorem stopStep_abs_le {r : ℝ} (hr : 0 ≤ r) (m d : ℝ) : |stopStep r m d| ≤ r :=
  abs_le.mpr ⟨le_min (by linarith) (le_max_left _ _), min_le_left _ _⟩

theorem pureTraj_admissible (h : pureTraj I D α r x v m f)
    (hm : ∀ i ∈ I, |m 0 i| ≤ r i) (t : ℕ) : ∀ i ∈ I, |m t i| ≤ r i := by
  cases t with
  | zero => exact hm
  | succ t =>
    intro i hi
    rw [(h t).2.2 i hi]
    exact stopStep_abs_le ((abs_nonneg _).trans (hm i hi)) _ _

section Proximal
variable {m n : ι → ℝ} (hD : -2 < D) (ha : ∀ i ∈ I, 0 ≤ α i) (hm : ∀ i ∈ I, |m i| ≤ r i)
include hD ha hm

theorem pure_proximal_equation (v f : ℝ) :
    portEquation I (2 + D) α r m (pureDisp I D α r m v f) = 2 * v + f :=
  proximal_equation I _ α r m _ (by linarith) ha hm

theorem pure_proximal_unique (v f d : ℝ) :
    portEquation I (2 + D) α r m d = 2 * v + f ↔ d = pureDisp I D α r m v f :=
  proximal_unique I _ α r m _ (by linarith) ha hm d

theorem pure_proximal_lipschitz (v w f g : ℝ) :
    |pureDisp I D α r m v f - pureDisp I D α r m w g| ≤
      |(2*v+f) - (2*w+g)| / (2+D) :=
  proximal_lipschitz I _ α r m (by linarith) ha hm _ _

theorem pure_proximal_stability (hn : ∀ i ∈ I, |n i| ≤ r i) (v w f g : ℝ) :
    |pureDisp I D α r m v f - pureDisp I D α r n w g| ≤
      (|(2*v+f) - (2*w+g)| + ∑ i ∈ I, α i * |m i - n i|) / (2+D) :=
  proximal_stability I _ α r m (by linarith) ha hm n hn _ _

theorem pure_step_passivity (x v f : ℝ) :
    let d := pureDisp I D α r m v f
    let n i := stopStep (r i) (m i) d
    pureStep I D α r x v m f (x+d) (2*d-v) n ∧
    pureEnergy I α (2*d-v) n - pureEnergy I α v m ≤
      f*d - D*d^2 - bankEnergy I α (n - m) := by
  have he := pure_proximal_equation hD ha hm v f
  unfold portEquation at he
  refine ⟨⟨by ring, ?_, ?_⟩, ?_⟩
  · rw [add_sub_cancel_left]
    linarith
  · intro i _
    simp only [add_sub_cancel_left]
  · simpa [pureDisp, pureEnergy, oscillatorEnergy, storage, Pi.sub_def] using
      proximal_midpoint_passivity I α r m 0 D x v f (by linarith) ha hm

end Proximal

theorem stop_exact_dissipation {r : ℝ} (hr : 0 ≤ r) (m d : ℝ) :
    let s := stopStep r m d
    s*d - (storage s - storage m) = storage (s-m) + r * |(m+d)-s| := by
  dsimp [stopStep, LureSmallGain.clamp, storage]
  rcases le_total (m+d) (-r) with h | h
  · rw [max_eq_left h, min_eq_right (by linarith), abs_of_nonpos (by linarith)]
    ring
  rw [max_eq_right h]
  rcases le_total (m+d) r with h' | h'
  · rw [min_eq_right h', sub_self, abs_zero]
    ring
  · rw [min_eq_left h', abs_of_nonneg (by linarith)]
    ring

/-- The dual Huber test uses the clipped displacement as a trial stress. -/
theorem stop_huber_lower_bound {r m : ℝ} (hr : 0 ≤ r) (_hm : |m| ≤ r) (d : ℝ) :
    let s := stopStep r m d
    (if |d| ≤ r then d^2/2 else r*|d| - r^2/2) ≤ storage (s-m) + r*|(m+d)-s| := by
  let a := stopStep r m d - m
  have htest (z : ℝ) (hz : |z| ≤ r) :
      z*d - z^2/2 ≤ storage a + r * |(m+d)-stopStep r m d| := by
    rw [show (m+d)-stopStep r m d = d-a by dsimp [a]; ring]
    have hz' := (le_abs_self (z*(d-a))).trans
      (by rw [abs_mul]; exact mul_le_mul_of_nonneg_right hz (abs_nonneg _) :
        |z*(d-a)| ≤ r * |d-a|)
    unfold storage
    nlinarith [sq_nonneg (z-a)]
  dsimp only
  split
  · rename_i h
    convert htest d h using 1
    ring
  · rcases le_total 0 d with hd | hd
    · rw [abs_of_nonneg hd]
      exact htest r (by simp [abs_of_nonneg hr])
    · rw [abs_of_nonpos hd]
      convert htest (-r) (by simp [abs_of_nonneg hr]) using 1
      ring

section Balance
variable {m n : ι → ℝ}

theorem bank_exact_dissipation (α : ι → ℝ) (hr : ∀ i ∈ I, 0 ≤ r i) {d : ℝ}
    (hn : ∀ i ∈ I, n i = stopStep (r i) (m i) d) :
    bankPort I α n * d - (bankEnergy I α n - bankEnergy I α m) =
      bankEnergy I α (n-m) + ∑ i ∈ I, α i * r i * |(m i+d)-n i| := by
  unfold bankPort bankEnergy
  rw [sum_mul, ← sum_sub_distrib, ← sum_sub_distrib, ← sum_add_distrib]
  apply sum_congr rfl
  intro i hi
  rw [Pi.sub_apply, hn i hi]
  have h := stop_exact_dissipation (hr i hi) (m i) d
  dsimp only at h
  linear_combination α i * h

theorem pure_exact_energy_balance (hr : ∀ i ∈ I, 0 ≤ r i) {x X v V f : ℝ}
    (h : pureStep I D α r x v m f X V n) :
    pureEnergy I α V n - pureEnergy I α v m =
      f*(X-x) - D*(X-x)^2 - bankEnergy I α (n-m) -
        ∑ i ∈ I, α i * r i * |(m i+(X-x))-n i| := by
  have hb := bank_exact_dissipation α hr h.2.2
  unfold pureEnergy storage
  linear_combination (X-x) * h.2.1 - (V-v)*h.1 - hb

private theorem bank_nonneg (ha : ∀ i ∈ I, 0 ≤ α i) (m : ι → ℝ) :
    0 ≤ bankEnergy I α m :=
  sum_nonneg fun i hi => mul_nonneg (ha i hi) (by unfold storage; positivity)

private theorem energy_nonneg (ha : ∀ i ∈ I, 0 ≤ α i) (v : ℝ) (m : ι → ℝ) :
    0 ≤ pureEnergy I α v m :=
  add_nonneg (by unfold storage; positivity) (bank_nonneg ha _)

private theorem port_sub (I : Finset ι) (α m n : ι → ℝ) :
    bankPort I α (m-n) = bankPort I α m - bankPort I α n := by
  simp only [bankPort, Pi.sub_apply, mul_sub, sum_sub_distrib]

end Balance

/-- Forward difference, with time starting at zero. -/
def inc (z : ℕ → ℝ) (t : ℕ) := z (t+1) - z t

def sqSum (z : ℕ → ℝ) (T : ℕ) := ∑ t ∈ range T, z t ^ 2

def relativeEnergy (I : Finset ι) (α : ι → ℝ) (v w : ℕ → ℝ)
    (m n : ℕ → ι → ℝ) (t : ℕ) :=
  pureEnergy I α (v t - w t) (m t - n t)

private theorem bank_congr {a b : ι → ℝ} (α : ι → ℝ) (h : ∀ i ∈ I, a i = b i) :
    bankEnergy I α a = bankEnergy I α b :=
  sum_congr rfl fun i hi => by rw [h i hi]

private theorem updated_port {a b : ι → ℝ} {d : ℝ} (α : ι → ℝ)
    (h : ∀ i ∈ I, b i = stopStep (r i) (a i) d) :
    bankPort I α (fun i => stopStep (r i) (a i) d) = bankPort I α b :=
  sum_congr rfl fun i hi => by rw [h i hi]

/-- Reuse the spring inequality with the actual memory vectors on the finite bank.
Coordinates outside the bank are unrestricted. -/
private theorem feedback_incremental {k d x X y Y v V w W f g : ℝ} {m M n N : ι → ℝ}
    (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i ∈ I, 0 ≤ r i)
    (hx : X-x = (v+V)/2) (hy : Y-y = (w+W)/2)
    (hv : V-v = f-k*(x+X)/2-d*(X-x)-bankPort I α M)
    (hw : W-w = g-k*(y+Y)/2-d*(Y-y)-bankPort I α N)
    (hm : ∀ i ∈ I, M i = stopStep (r i) (m i) (X-x))
    (hn : ∀ i ∈ I, N i = stopStep (r i) (n i) (Y-y)) :
    (oscillatorEnergy k (X-Y) (V-W) + bankEnergy I α (M-N)) -
      (oscillatorEnergy k (x-y) (v-w) + bankEnergy I α (m-n)) ≤
        (f-g)*((X-x)-(Y-y))-d*((X-x)-(Y-y))^2-bankEnergy I α ((M-N)-(m-n)) := by
  rw [← updated_port α hm] at hv
  rw [← updated_port α hn] at hw
  have H := passive_closed_incremental I α r m n ha hr hx hy hv hw
  let p i := stopStep (r i) (m i) (X-x) - stopStep (r i) (n i) (Y-y)
  have hp (i) (hi : i ∈ I) : (M-N) i = p i := by simp only [p, Pi.sub_apply, hm i hi, hn i hi]
  rw [bank_congr α hp, bank_congr (a := (M-N)-(m-n)) (b := p-(m-n)) α
    (fun i hi => by simp only [Pi.sub_apply, show M i - N i = p i from hp i hi])]
  exact H

private theorem relative_step (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i ∈ I, 0 ≤ r i)
    (h : pureTraj I D α r x v m f) (j : pureTraj I D α r y w n g) (t : ℕ) :
    inc (relativeEnergy I α v w m n) t ≤
      (f-g) t * inc (x-y) t - D * inc (x-y) t ^ 2 -
        bankEnergy I α ((m (t+1)-n (t+1))-(m t-n t)) := by
  obtain ⟨hx, hv, hm⟩ := h t
  obtain ⟨hy, hw, hn⟩ := j t
  have H := feedback_incremental (k := 0) (d := D) (f := f t) (g := g t) ha hr hx hy
    (by simpa using hv) (by simpa using hw) hm hn
  rw [show inc (x-y) t = (x (t+1)-x t)-(y (t+1)-y t) by simp only [inc, Pi.sub_apply]; ring]
  simpa [inc, relativeEnergy, pureEnergy, storage, oscillatorEnergy] using H

section Telescoping
variable {E d B : ℕ → ℝ}

private theorem sum_inc (z : ℕ → ℝ) (T : ℕ) :
    ∑ t ∈ range T, inc z t = z T - z 0 := sum_range_sub z T

private theorem sum_balance (h : ∀ t, inc E t ≤ f t * d t - D * d t ^ 2 - B t) (T : ℕ) :
    E T - E 0 ≤ (∑ t ∈ range T, f t * d t) - D * sqSum d T - ∑ t ∈ range T, B t := by
  simpa only [sqSum, sum_inc, sum_sub_distrib, ← mul_sum] using
    sum_le_sum (s := range T) (fun t _ => h t)

private theorem displacement_estimate (hD : 0 < D)
    (h : ∀ t, inc E t ≤ f t * d t - D * d t ^ 2) (T : ℕ) :
    sqSum d T ≤ (1/D^2) * sqSum f T + (2/D) * (E 0 - E T) := by
  have he (t : ℕ) : D^2 * d t ^ 2 ≤ f t ^ 2 - 2*D * inc E t := by
    nlinarith [mul_le_mul_of_nonneg_left (h t) hD.le, sq_nonneg (D*d t - f t)]
  have hs := sum_le_sum (s := range T) (fun t _ => he t)
  simp only [sum_sub_distrib, ← mul_sum, sum_inc] at hs
  unfold sqSum
  field_simp
  linarith

theorem telescope_terminal_energy (hD : 0 < D)
    (h : ∀ t, inc E t ≤ f t * d t - D * d t ^ 2) (T : ℕ) :
    E T ≤ E 0 + (1 / (4*D)) * sqSum f T := by
  have he (t : ℕ) : 4*D * inc E t ≤ f t ^ 2 := by
    nlinarith [mul_le_mul_of_nonneg_left (h t) hD.le, sq_nonneg (2*D*d t - f t)]
  have hs := sum_le_sum (s := range T) (fun t _ => he t)
  simp only [inc, ← mul_sum, sum_range_sub] at hs
  unfold sqSum
  field_simp
  linarith

end Telescoping

section Bounds
variable (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i ∈ I, 0 ≤ r i)
    (h : pureTraj I D α r x v m f) (j : pureTraj I D α r y w n g)
include ha hr h

private theorem absolute_step (t : ℕ) :
    inc (fun t => pureEnergy I α (v t) (m t)) t ≤ f t * inc x t - D * inc x t ^ 2 := by
  unfold inc
  rw [pure_exact_energy_balance hr (h t)]
  exact (sub_le_self _ (sum_nonneg fun i hi =>
    mul_nonneg (mul_nonneg (ha i hi) (hr i hi)) (abs_nonneg _))).trans
    (sub_le_self _ (bank_nonneg ha _))

theorem pure_l2_displacement_bound (hD : 0 < D) (T : ℕ) :
    sqSum (inc x) T ≤ (1/D^2) * sqSum f T +
      (2/D) * (pureEnergy I α (v 0) (m 0) - pureEnergy I α (v T) (m T)) :=
  displacement_estimate hD (absolute_step ha hr h) T

theorem pure_terminal_energy_bound (hD : 0 < D) (T : ℕ) :
    pureEnergy I α (v T) (m T) ≤ pureEnergy I α (v 0) (m 0) + (1/(4*D))*sqSum f T :=
  telescope_terminal_energy hD (absolute_step ha hr h) T

include j

theorem pure_incremental_l2_displacement_bound (hD : 0 < D) (T : ℕ) :
    sqSum (inc (x-y)) T ≤ (1/D^2) * sqSum (f-g) T +
      (2/D) * (relativeEnergy I α v w m n 0 - relativeEnergy I α v w m n T) :=
  displacement_estimate hD (fun t => (relative_step ha hr h j t).trans
    (sub_le_self _ (bank_nonneg ha _))) T

theorem pure_incremental_position_horizon_bound (hD : 0 < D) (T : ℕ) :
    ((x T-y T)-(x 0-y 0))^2 ≤ (T : ℝ) * ((1/D^2) * sqSum (f-g) T +
      (2/D) * (relativeEnergy I α v w m n 0 - relativeEnergy I α v w m n T)) := by
  refine le_trans ?_ (mul_le_mul_of_nonneg_left
    (pure_incremental_l2_displacement_bound ha hr h j hD T) (Nat.cast_nonneg T))
  have hc := sum_mul_sq_le_sq_mul_sq (range T) (fun _ => (1 : ℝ)) (inc (x-y))
  simp only [one_mul, sum_inc, one_pow, sum_const, card_range, nsmul_eq_mul, mul_one] at hc
  exact hc

end Bounds

section Equilibria
variable {m : ι → ℝ} {x v f : ℝ}

private theorem stop_elastic {m d r : ℝ} (h : |m+d| ≤ r) : stopStep r m d = m+d := by
  rw [stopStep, LureSmallGain.clamp, max_eq_right (abs_le.mp h).1, min_eq_right (abs_le.mp h).2]

theorem pure_fixed_point_iff (hm : ∀ i ∈ I, |m i| ≤ r i) :
    pureStep I D α r x v m f x v m ↔ v = 0 ∧ bankPort I α m = f := by
  constructor
  · rintro ⟨hx, hv, _⟩
    simp only [sub_self, mul_zero, sub_zero] at hx hv
    constructor <;> linarith
  · rintro ⟨rfl, rfl⟩
    refine ⟨by ring, by ring, fun i hi => ?_⟩
    rw [stop_elastic (by simpa using hm i hi)]
    ring

private theorem port_bound (ha : ∀ i ∈ I, 0 ≤ α i) (hm : ∀ i ∈ I, |m i| ≤ r i) :
    |bankPort I α m| ≤ stictionCap I α r := by
  refine (abs_sum_le_sum_abs _ _).trans (sum_le_sum ?_)
  intro i hi
  rw [abs_mul, abs_of_nonneg (ha i hi)]
  exact mul_le_mul_of_nonneg_left (hm i hi) (ha i hi)

theorem stiction_cone_exists_iff (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i ∈ I, 0 ≤ r i) (f : ℝ) :
    (∃ m, (∀ i ∈ I, |m i| ≤ r i) ∧ bankPort I α m = f) ↔ |f| ≤ stictionCap I α r := by
  constructor
  · rintro ⟨m, hm, rfl⟩
    exact port_bound ha hm
  intro hf
  let Q := stictionCap I α r
  rcases eq_or_lt_of_le ((abs_nonneg f).trans hf) with hz | hp
  · have h0 := abs_eq_zero.mp (le_antisymm (hf.trans_eq hz.symm) (abs_nonneg _))
    exact ⟨fun _ => 0, fun i hi => by simpa using hr i hi, by simp [bankPort, h0]⟩
  have hc : |f / Q| ≤ 1 := by
    rw [abs_div, abs_of_pos hp, div_le_iff₀ hp, one_mul]
    exact hf
  refine ⟨fun i => r i * (f/Q), fun i hi => ?_, ?_⟩
  · rw [abs_mul, abs_of_nonneg (hr i hi)]
    exact mul_le_of_le_one_right (hr i hi) hc
  · unfold bankPort
    simp only [← mul_assoc, ← sum_mul]
    change Q * (f/Q) = f
    exact mul_div_cancel₀ _ hp.ne'

theorem proportional_remanent_deadzone_iff (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i ∈ I, 0 ≤ r i)
    (D x : ℝ) {kp : ℝ} (hk : 0 < kp) :
    (∃ m, (∀ i ∈ I, |m i| ≤ r i) ∧ pureStep I D α r x 0 m (-kp*x) x 0 m) ↔
    |x| ≤ stictionCap I α r / kp := by
  have he : |-kp*x| = |x| * kp := by rw [abs_mul, abs_neg, abs_of_pos hk, mul_comm]
  rw [le_div_iff₀ hk, ← he, ← stiction_cone_exists_iff ha hr]
  exact exists_congr fun m => and_congr_right fun hm => by simp [pure_fixed_point_iff hm]

end Equilibria

section Saturation
variable (I : Finset ι) (α r : ι → ℝ)

private theorem saturated_step {r d : ℝ} (hd : 0 ≤ d) : stopStep r r d = r := by
  exact min_eq_left ((le_add_of_nonneg_right hd).trans (le_max_right _ _))

theorem ce_m3_4_constant_force_linear_drift (hD : 0 < D) (x₀ : ℝ)
    {f : ℝ} (hf : stictionCap I α r < f) :
    let d := (f - stictionCap I α r) / D
    0 < d ∧ pureTraj I D α r (fun t => x₀ + t*d) (fun _ => d) (fun _ => r) (fun _ => f) := by
  let d := (f - stictionCap I α r) / D
  have hd : 0 < d := div_pos (sub_pos.mpr hf) hD
  refine ⟨hd, fun t => ?_⟩
  have hx : x₀ + ↑(t+1)*d - (x₀ + t*d) = d := by push_cast; ring
  change pureStep I D α r (x₀ + t*d) d r f (x₀ + ↑(t+1)*d) d r
  unfold pureStep
  rw [hx]
  refine ⟨by ring, ?_, fun i _ => (saturated_step hd.le).symm⟩
  change d-d = f - D*d - stictionCap I α r
  rw [show D*d = f - stictionCap I α r from mul_div_cancel₀ _ hD.ne']
  ring

/-- Both trajectories are already in the saturated stationary velocity regime. -/
theorem pure_l2_gain_sharp_incremental (hD : 0 < D) {f g : ℝ}
    (hf : g < f) (hg : stictionCap I α r < g) (T : ℕ) :
    let a := (f - stictionCap I α r) / D
    let b := (g - stictionCap I α r) / D
    let x : ℕ → ℝ := fun t => t*a
    let y : ℕ → ℝ := fun t => t*b
    pureTraj I D α r x (fun _ => a) (fun _ => r) (fun _ => f) ∧
    pureTraj I D α r y (fun _ => b) (fun _ => r) (fun _ => g) ∧
    (∀ t, inc (x-y) t = (f-g)/D) ∧
    sqSum (inc (x-y)) T = (1/D^2) * sqSum (fun _ => f-g) T := by
  intro a b x y
  have he (t : ℕ) : inc (x-y) t = (f-g)/D := by
    simp only [inc, Pi.sub_apply, x, y, a, b]
    push_cast
    ring
  refine ⟨?_, ?_, he, ?_⟩
  · simpa only [zero_add] using (ce_m3_4_constant_force_linear_drift I α r hD 0 (hg.trans hf)).2
  · simpa only [zero_add] using (ce_m3_4_constant_force_linear_drift I α r hD 0 hg).2
  · simp only [sqSum, he, div_pow, sum_const, card_range, nsmul_eq_mul]
    ring

end Saturation

theorem two_step_anti_nyquist_identity {k D x₀ x₁ x₂ v₀ v₁ v₂ f₀ f₁ q₁ q₂ : ℝ}
    (hx₀ : x₁-x₀ = (v₀+v₁)/2) (hx₁ : x₂-x₁ = (v₁+v₂)/2)
    (hv₀ : v₁-v₀ = f₀-k*(x₀+x₁)/2-D*(x₁-x₀)-q₁)
    (hv₁ : v₂-v₁ = f₁-k*(x₁+x₂)/2-D*(x₂-x₁)-q₂) :
    4*v₁ = (2-D+k/2)*(x₁-x₀)+(2+D+k/2)*(x₂-x₁)+(f₀-f₁)+(q₂-q₁) := by
  linear_combination -2 * hx₀ - 2 * hx₁ + hv₀ - hv₁

theorem bankPort_sq_le_two_stiffness_bankEnergy (ha : ∀ i ∈ I, 0 ≤ α i) (u : ι → ℝ) :
    bankPort I α u ^ 2 ≤ 2 * bankStiffness I α * bankEnergy I α u := by
  have h := sum_sq_le_sum_mul_sum_of_sq_le_mul I (r := fun i => α i * u i)
    ha (g := fun i => 2 * (α i * storage (u i)))
    (fun i hi => by have := ha i hi; unfold storage; positivity)
    (fun i _ => by unfold storage; exact le_of_eq (by ring))
  rw [← mul_sum] at h
  unfold bankPort bankEnergy bankStiffness
  linarith

private theorem anti (h : pureTraj I D α r x v m f) (t : ℕ) :
    4*v (t+1) = (2-D)*inc x t + (2+D)*inc x (t+1) + (f t-f (t+1)) +
      (bankPort I α (m (t+2)) - bankPort I α (m (t+1))) := by
  simpa [inc] using two_step_anti_nyquist_identity (k := 0) (D := D)
    (f₀ := f t) (f₁ := f (t+1)) (q₁ := bankPort I α (m (t+1))) (q₂ := bankPort I α (m (t+2)))
    (h t).1 (h (t+1)).1 (by simpa using (h t).2.1) (by simpa using (h (t+1)).2.1)

private theorem five_squares {a b c d e v : ℝ} (h : 4*v = a+b+(c-d)+e) :
    v^2 ≤ a^2 + b^2 + c^2 + d^2 + e^2 := by
  have hs (x y : ℝ) : (x+y)^2 ≤ 2*(x^2+y^2) := by nlinarith [sq_nonneg (x-y)]
  have hh := hs (a+b+(c-d)) e
  rw [← h] at hh
  nlinarith only [hh, hs (a+b) (c-d), hs a b, hs c (-d),
    sq_nonneg a, sq_nonneg b, sq_nonneg c, sq_nonneg d, sq_nonneg e]

private theorem sum_neighbors {z u : ℕ → ℝ} (hz : ∀ t, 0 ≤ z t)
    (hu : ∀ t, u (t+1)^2 ≤ z t + z (t+1)) (T : ℕ) :
    sqSum u T ≤ u 0 ^ 2 + 2 * ∑ t ∈ range T, z t := by
  unfold sqSum
  cases T with
  | zero => simpa using sq_nonneg (u 0)
  | succ T =>
    have hs := sum_le_sum (s := range T) (fun t _ => hu t)
    rw [sum_add_distrib] at hs
    rw [sum_range_succ']
    linarith [sum_range_succ z T, sum_range_succ' z T, hz 0, hz T]

private theorem motion_budget {E d B : ℕ → ℝ} (hD : 0 < D) (hE : ∀ t, 0 ≤ E t)
    (h : ∀ t, inc E t ≤ f t * d t - D * d t ^ 2 - B t) (T : ℕ) :
    (∑ t ∈ range T, B t) ≤ E 0 + (1/(4*D)) * sqSum f T := by
  have aux (t : ℕ) : f t * d t ≤ D * d t ^ 2 + (1/(4*D)) * f t ^ 2 := by
    field_simp
    nlinarith [sq_nonneg (2*D*d t - f t)]
  have hs := sum_le_sum (s := range T) (fun t _ => aux t)
  simp only [sum_add_distrib, ← mul_sum] at hs
  have hb := sum_balance h T
  unfold sqSum at *
  linarith [hE T]

/-- A finite-horizon velocity estimate. The coefficient is a convenient
upper bound. Sharpness of the displacement gain does not imply sharpness here. -/
theorem pure_incremental_velocity_l2_bound (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i ∈ I, 0 ≤ r i)
    (h : pureTraj I D α r x v m f) (j : pureTraj I D α r y w n g) (hD : 0 < D) (T : ℕ) :
    let E := relativeEnergy I α v w m n 0
    let F := sqSum (f-g) T
    sqSum (v-w) T ≤ (v 0-w 0)^2 + 2 * (((2-D)^2 + (2+D)^2) *
      ((1/D^2)*F + (2/D)*E) + F + 2*bankStiffness I α * (E + (1/(4*D))*F)) := by
  intro E F
  let K := bankStiffness I α
  let C := (2-D)^2 + (2+D)^2
  let d := inc (x-y)
  let B t := bankEnergy I α ((m (t+1)-n (t+1))-(m t-n t))
  let z t := C*(d t)^2 + (f t-g t)^2 + 2*K*B t
  have hK : 0 ≤ K := sum_nonneg ha
  have hC : 0 ≤ C := add_nonneg (sq_nonneg _) (sq_nonneg _)
  have hB (t) : 0 ≤ B t := bank_nonneg ha _
  have hz (t) : 0 ≤ z t := by dsimp [z]; have := hB t; positivity
  have step (t) : (v-w) (t+1)^2 ≤ z t + z (t+1) := by
    let u := (m (t+2)-n (t+2))-(m (t+1)-n (t+1))
    have he : 4*(v-w) (t+1) = (2-D)*d t + (2+D)*d (t+1) +
        ((f t-g t)-(f (t+1)-g (t+1))) + bankPort I α u := by
      simp only [d, inc, u, Pi.sub_apply, port_sub]
      have hh := anti h t
      have hj := anti j t
      unfold inc at hh hj
      linear_combination hh - hj
    have hq : bankPort I α u ^ 2 ≤ 2*K*B (t+1) :=
      bankPort_sq_le_two_stiffness_bankEnergy ha u
    have hb := five_squares he
    dsimp only [z, C]
    linarith only [hb, hq, sq_nonneg ((2+D)*d t), sq_nonneg ((2-D)*d (t+1)),
      mul_nonneg (mul_nonneg (by norm_num : (0:ℝ) ≤ 2) hK) (hB t)]
  have hE (t) : 0 ≤ relativeEnergy I α v w m n t := energy_nonneg ha _ _
  have hd : sqSum d T ≤ (1/D^2)*F + (2/D)*E :=
    (pure_incremental_l2_displacement_bound ha hr h j hD T).trans
      (add_le_add le_rfl (mul_le_mul_of_nonneg_left (sub_le_self _ (hE T)) (by positivity)))
  have hm : (∑ t ∈ range T, B t) ≤ E + (1/(4*D))*F :=
    motion_budget hD hE (relative_step ha hr h j) T
  refine (sum_neighbors hz step T).trans (add_le_add le_rfl (mul_le_mul_of_nonneg_left ?_ (by norm_num)))
  simp only [z, sum_add_distrib, ← mul_sum]
  exact add_le_add (add_le_add (mul_le_mul_of_nonneg_left hd hC) le_rfl)
    (mul_le_mul_of_nonneg_left hm (by change 0 ≤ 2*K; positivity))

private theorem sq_decay {z : ℕ → ℝ} {C : ℝ} (h : ∀ T, sqSum z T ≤ C) :
    Tendsto z atTop (𝓝 0) := by
  have hs := summable_of_sum_range_le (f := fun t => z t ^ 2) (fun t => sq_nonneg _) h
  apply (tendsto_zero_iff_abs_tendsto_zero z).mpr
  simpa [Function.comp_def, Real.sqrt_sq_eq_abs] using hs.tendsto_atTop_zero.sqrt

theorem pure_incremental_forgetting (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i ∈ I, 0 ≤ r i)
    (h : pureTraj I D α r x v m f) (j : pureTraj I D α r y w n f) (hD : 0 < D) :
    Tendsto (inc (x-y)) atTop (𝓝 0) ∧ Tendsto (v-w) atTop (𝓝 0) ∧
    Tendsto (fun t => bankPort I α (m (t+1))-bankPort I α (n (t+1))) atTop (𝓝 0) := by
  have hz (T) : sqSum (f-f) T = 0 := by simp [sqSum]
  have hd : Tendsto (inc (x-y)) atTop (𝓝 0) := by
    apply sq_decay (C := (2/D)*relativeEnergy I α v w m n 0)
    intro T
    have H := pure_incremental_l2_displacement_bound ha hr h j hD T
    rw [hz, mul_zero, zero_add] at H
    exact H.trans (mul_le_mul_of_nonneg_left (sub_le_self _ (energy_nonneg ha _ _)) (by positivity))
  have hv : Tendsto (v-w) atTop (𝓝 0) := by
    apply sq_decay
    intro T
    have H := pure_incremental_velocity_l2_bound ha hr h j hD T
    dsimp only at H
    rw [hz] at H
    exact H
  refine ⟨hd, hv, ?_⟩
  have hv' := (tendsto_add_atTop_iff_nat 1).mpr hv
  have H := (hv.sub hv').sub (hd.const_mul D)
  simp only [sub_zero, mul_zero] at H
  refine H.congr' (Eventually.of_forall fun t => ?_)
  simp only [inc, Pi.sub_apply]
  linear_combination (j t).2.1 - (h t).2.1

/-- The play coordinate is the residual position after subtracting elastic memory. -/
def playCoord (x : ℕ → ℝ) (m : ℕ → ι → ℝ) (i : ι) (t : ℕ) := x t - m t i

section Free
variable (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i ∈ I, 0 ≤ r i)
    (h : pureTraj I D α r x v m (fun _ => 0)) (hD : 0 ≤ D)
include ha hr h hD

private theorem active_budget {i : ι} (hi : i ∈ I) (T : ℕ) :
    α i / 2 * sqSum (inc (fun t => m t i)) T +
      α i * r i * (∑ t ∈ range T, |inc (playCoord x m i) t|) ≤ pureEnergy I α (v 0) (m 0) := by
  let E t := pureEnergy I α (v t) (m t)
  have step (t : ℕ) : α i / 2 * inc (fun t => m t i) t ^ 2 +
      α i * r i * |inc (playCoord x m i) t| ≤ -inc E t := by
    have hb : α i * storage ((m (t+1)-m t) i) ≤ bankEnergy I α (m (t+1)-m t) :=
      single_le_sum (f := fun j => α j * storage ((m (t+1)-m t) j))
        (fun j hj => mul_nonneg (ha j hj) (by unfold storage; positivity)) hi
    let p j := α j * r j * |(m t j + (x (t+1)-x t))-m (t+1) j|
    have hp : p i ≤ ∑ j ∈ I, p j := single_le_sum (f := p)
      (fun j hj => mul_nonneg (mul_nonneg (ha j hj) (hr j hj)) (abs_nonneg _)) hi
    rw [show inc (playCoord x m i) t = m t i + (x (t+1)-x t) - m (t+1) i by
      unfold inc playCoord; ring]
    simp only [inc, E, pure_exact_energy_balance hr (h t), zero_mul]
    simp only [Pi.sub_apply, storage] at hb
    unfold p at hp
    linarith only [hp, hb, mul_nonneg hD (sq_nonneg (x (t+1)-x t))]
  have hs := sum_le_sum (s := range T) (fun t _ => step t)
  rw [sum_add_distrib, ← mul_sum, ← mul_sum, sum_neg_distrib, sum_inc] at hs
  exact hs.trans (by dsimp [E]; linarith [energy_nonneg ha (v T) (m T)])

theorem play_total_variation_bound {i : ι} (hi : i ∈ I) (hai : 0 < α i) (hri : 0 < r i)
    (T : ℕ) : (∑ t ∈ range T, |inc (playCoord x m i) t|) ≤
      pureEnergy I α (v 0) (m 0) / (α i * r i) := by
  rw [le_div_iff₀ (mul_pos hai hri), mul_comm]
  exact (le_add_of_nonneg_left (mul_nonneg (by positivity : 0 ≤ α i / 2)
    (sum_nonneg fun _ _ => sq_nonneg _))).trans (active_budget ha hr h hD hi T)

private theorem play_summable {i : ι} (hi : i ∈ I) (hai : 0 < α i) (hri : 0 < r i) :
    Summable (inc (playCoord x m i)) :=
  Summable.of_abs (summable_of_sum_range_le (fun _ => abs_nonneg _)
    (play_total_variation_bound ha hr h hD hi hai hri))

private theorem active_displacement_decay {i : ι} (hi : i ∈ I) (hai : 0 < α i) (hri : 0 < r i) :
    Tendsto (inc x) atTop (𝓝 0) := by
  have hm : Tendsto (inc (fun t => m t i)) atTop (𝓝 0) := by
    apply sq_decay (C := pureEnergy I α (v 0) (m 0) / (α i / 2))
    intro T
    rw [le_div_iff₀ (by positivity), mul_comm]
    have hb := active_budget ha hr h hD hi T
    exact (le_add_of_nonneg_right
      (mul_nonneg (mul_pos hai hri).le (sum_nonneg fun _ _ => abs_nonneg _))).trans hb
  have H := hm.add (play_summable ha hr h hD hi hai hri).tendsto_atTop_zero
  rw [zero_add] at H
  refine H.congr' (Eventually.of_forall fun t => ?_)
  unfold inc playCoord
  ring

private theorem play_limit {i : ι} (hi : i ∈ I) (hai : 0 < α i) (hri : 0 < r i) :
    ∃ a, Tendsto (playCoord x m i) atTop (𝓝 a) := by
  have H := (play_summable ha hr h hD hi hai hri).hasSum.tendsto_sum_nat
  refine ⟨_, (H.add_const (playCoord x m i 0)).congr' (Eventually.of_forall fun t => ?_)⟩
  rw [sum_inc, sub_add_cancel]

/-- Active stops have both a square-summable memory increment and a play
coordinate of finite variation. Neither estimate needs positive damping. -/
theorem pure_unforced_converge_active_bank (active : ∃ i ∈ I, 0 < α i ∧ 0 < r i) :
    ∃ a, Tendsto x atTop (𝓝 a) ∧ Tendsto v atTop (𝓝 0) ∧
      Tendsto (fun t => bankPort I α (m (t+1))) atTop (𝓝 0) ∧
      ∀ i ∈ I, 0 < α i → 0 < r i → ∃ b, Tendsto (fun t => m t i) atTop (𝓝 b) := by
  classical
  obtain ⟨i, hi, hai, hri⟩ := active
  have hd := active_displacement_decay ha hr h hD hi hai hri
  let J := I.filter fun j => 0 < α j ∧ 0 < r j
  let K := bankStiffness J α
  have hK : 0 < K := sum_pos' (fun j hj => ha j (mem_filter.mp hj).1)
    ⟨i, mem_filter.mpr ⟨hi, hai, hri⟩, hai⟩
  let P (t : ℕ) := ∑ j ∈ J, α j * playCoord x m j t
  let q (t : ℕ) := bankPort I α (m (t+1))
  have decomp (t : ℕ) : q t = K*x (t+1) - P (t+1) := by
    have hs : bankPort J α (m (t+1)) = q t := by
      refine sum_subset (filter_subset _ _) ?_
      intro j hj he
      by_cases hz : α j = 0
      · rw [hz, zero_mul]
      have h0 : r j = 0 := by
        by_contra hn
        exact he (mem_filter.mpr ⟨hj, lt_of_le_of_ne (ha j hj) (Ne.symm hz),
          lt_of_le_of_ne (hr j hj) (Ne.symm hn)⟩)
      have hs' := stopStep_abs_le (hr j hj) (m t j) (x (t+1)-x t)
      rw [← (h t).2.2 j hj, h0] at hs'
      rw [abs_eq_zero.mp (le_antisymm hs' (abs_nonneg _)), mul_zero]
    rw [← hs]
    unfold K bankStiffness P bankPort playCoord
    rw [sum_mul, ← sum_sub_distrib]
    exact sum_congr rfl fun _ _ => by ring
  have hP : ∃ L, Tendsto P atTop (𝓝 L) := by
    have hex (j) (hj : j ∈ J) : ∃ a, Tendsto (playCoord x m j) atTop (𝓝 a) := by
      obtain ⟨hj', a, b⟩ := mem_filter.mp hj
      exact play_limit ha hr h hD hj' a b
    choose! a ha' using hex
    exact ⟨∑ j ∈ J, α j * a j, tendsto_finsetSum J fun j hj => (ha' j hj).const_mul _⟩
  obtain ⟨L, hL⟩ := hP
  have hL' := (tendsto_add_atTop_iff_nat 1).mpr hL
  have hd' := (tendsto_add_atTop_iff_nat 1).mpr hd
  have hq' : Tendsto (inc q) atTop (𝓝 0) := by
    have H := (hd'.const_mul K).sub (((tendsto_add_atTop_iff_nat 1).mpr hL').sub hL')
    simp only [mul_zero, sub_self] at H
    refine H.congr' (Eventually.of_forall fun t => ?_)
    simp only [inc, decomp]
    ring
  have hv : Tendsto v atTop (𝓝 0) := by
    apply (tendsto_add_atTop_iff_nat 1).mp
    have H := (((hd.const_mul (2-D)).add (hd'.const_mul (2+D))).add hq').div_const 4
    simp only [mul_zero, add_zero, zero_div] at H
    refine H.congr' (Eventually.of_forall fun t => ?_)
    simp only [inc, q]
    have ht := anti h t
    unfold inc at ht
    linarith
  have hv' := (tendsto_add_atTop_iff_nat 1).mpr hv
  have hq : Tendsto q atTop (𝓝 0) := by
    have H := (hv.sub hv').sub (hd.const_mul D)
    simp only [mul_zero, sub_zero] at H
    refine H.congr' (Eventually.of_forall fun t => ?_)
    unfold inc q
    linarith [(h t).2.1]
  have hx : Tendsto x atTop (𝓝 (L/K)) := by
    apply (tendsto_add_atTop_iff_nat 1).mp
    have H := (hq.add hL').div_const K
    rw [zero_add] at H
    refine H.congr' (Eventually.of_forall fun t => ?_)
    rw [decomp, sub_add_cancel, mul_div_cancel_left₀ _ hK.ne']
  refine ⟨_, hx, hv, hq, fun j hj hjα hjr => ?_⟩
  obtain ⟨b, hb⟩ := play_limit ha hr h hD hj hjα hjr
  exact ⟨_, (hx.sub hb).congr' (Eventually.of_forall fun t => by unfold playCoord; ring)⟩

end Free

private theorem zero_capacity_port (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i ∈ I, 0 ≤ r i)
    (hQ : stictionCap I α r = 0) (h : pureTraj I D α r x v m f) (t : ℕ) :
    bankPort I α (m (t+1)) = 0 := by
  have hb := port_bound (r := r) (m := m (t+1)) ha (fun i hi => by
    rw [(h t).2.2 i hi]
    exact stopStep_abs_le (hr i hi) _ _)
  exact abs_eq_zero.mp (le_antisymm (hb.trans_eq hQ) (abs_nonneg _))

theorem pure_unforced_converge_zero_bank (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i ∈ I, 0 ≤ r i)
    (h : pureTraj I D α r x v m (fun _ => 0)) (hQ : stictionCap I α r = 0) (hD : 0 < D) :
    Tendsto x atTop (𝓝 (x 0 + v 0 / D)) ∧ Tendsto v atTop (𝓝 0) := by
  have he (t : ℕ) : v (t+1) - v t = -D * (x (t+1)-x t) := by
    rw [(h t).2.1, zero_capacity_port ha hr hQ h t]
    ring
  have invariant (t : ℕ) : v t + D*x t = v 0 + D*x 0 := by
    induction t with
    | zero => rfl
    | succ t ih => linear_combination he t + ih
  have hd : Tendsto (inc x) atTop (𝓝 0) := by
    apply sq_decay (C := (2/D)*pureEnergy I α (v 0) (m 0))
    intro T
    have hb := pure_l2_displacement_bound ha hr h hD T
    simp only [sqSum, ne_eq, OfNat.ofNat_ne_zero, not_false_eq_true, zero_pow, sum_const_zero,
      mul_zero, zero_add] at hb
    exact hb.trans (mul_le_mul_of_nonneg_left (sub_le_self _ (energy_nonneg ha _ _)) (by positivity))
  have hv : Tendsto v atTop (𝓝 0) := by
    have H := hd.const_mul ((2+D)/2)
    rw [mul_zero] at H
    refine H.congr' (Eventually.of_forall fun t => ?_)
    unfold inc
    linarith [he t, (h t).1]
  refine ⟨?_, hv⟩
  have H := (hv.div_const D).const_sub (x 0 + v 0/D)
  rw [zero_div, sub_zero] at H
  refine H.congr' (Eventually.of_forall fun t => ?_)
  field_simp
  linarith [invariant t]

theorem pure_unforced_free_drift (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i ∈ I, 0 ≤ r i)
    (h : pureTraj I 0 α r x v m (fun _ => 0)) (hQ : stictionCap I α r = 0) (t : ℕ) :
    x t = x 0 + t * v 0 ∧ v t = v 0 := by
  induction t with
  | zero => simp
  | succ t ih =>
    have hv := (h t).2.1
    rw [zero_capacity_port ha hr hQ h t] at hv
    push_cast
    constructor <;> linarith [ih.1, ih.2, (h t).1]

/-- The plant and observer share arbitrary input u. Midpoint position and
increment corrections give the same effective forcing in error coordinates. -/
theorem collocated_midpoint_observer_lyapunov {kp Ld x X y Y v V w W u : ℝ}
    {m M n N : ι → ℝ} (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i ∈ I, 0 ≤ r i)
    (hk : 0 < kp) (hd : 0 ≤ D + Ld)
    (hp : pureStep I D α r x v m u X V M)
    (ho : pureStep I D α r y w n (u + kp*((x+X)-(y+Y))/2 + Ld*((X-x)-(Y-y))) Y W N) :
    let E := oscillatorEnergy kp (x-y) (v-w) + bankEnergy I α (m-n)
    let E' := oscillatorEnergy kp (X-Y) (V-W) + bankEnergy I α (M-N)
    0 ≤ E' ∧ E' - E ≤ -(D+Ld)*((X-x)-(Y-y))^2 - bankEnergy I α ((M-N)-(m-n)) ∧ E' ≤ E := by
  intro E E'
  let F := u + kp*(x+X)/2 + Ld*(X-x)
  have hb := feedback_incremental (k := kp) (d := D+Ld) (f := F) (g := F) ha hr hp.1 ho.1
    (by unfold F; linear_combination hp.2.1) (by unfold F; linear_combination ho.2.1) hp.2.2 ho.2.2
  rw [sub_self, zero_mul, zero_sub, ← neg_mul] at hb
  refine ⟨add_nonneg (by unfold oscillatorEnergy; positivity) (bank_nonneg ha _), hb, ?_⟩
  exact sub_nonpos.mp (hb.trans (sub_nonpos.mpr
    ((mul_nonpos_of_nonpos_of_nonneg (neg_nonpos.mpr hd) (sq_nonneg _)).trans (bank_nonneg ha _))))

theorem ce_m3_1_translation_invariance (h : pureTraj I D α r x v m f) (c : ℝ) :
    pureTraj I D α r (fun t => x t + c) v m f := by
  intro t
  simpa only [pureStep, add_sub_add_right_eq_sub] using h t

/-- In the elastic region, one implicit stop still loses half the squared
increment, scaled by its positive weight. -/
theorem ce_m3_2_implicit_elastic_strict_dissipation {x X v V m r α : ℝ}
    (ha : 0 < α) (he : |m+(X-x)| ≤ r) (hne : X ≠ x)
    (hx : X-x = (v+V)/2) (hv : V-v = -α * stopStep r m (X-x)) :
    let n := stopStep r m (X-x)
    storage V + α*storage n - (storage v + α*storage m) = -α*storage (X-x) ∧
    storage V + α*storage n < storage v + α*storage m := by
  rw [stop_elastic he] at hv
  simp only [stop_elastic he]
  have hb : storage V + α*storage (m+(X-x)) - (storage v + α*storage m) = -α*storage (X-x) := by
    unfold storage
    linear_combination (X-x)*hv - (V-v)*hx
  exact ⟨hb, sub_neg.mp (hb.trans_lt (mul_neg_of_neg_of_pos (neg_lt_zero.mpr ha)
    (div_pos (sq_pos_of_ne_zero (sub_ne_zero.mpr hne)) (by norm_num))))⟩

theorem ce_m3_2_symmetric_midpoint_conserves_energy {x X v V m n α : ℝ}
    (hx : X-x = (v+V)/2) (hm : n-m = X-x) (hv : V-v = -α*(m+n)/2) :
    storage V + α*storage n = storage v + α*storage m := by
  unfold storage
  linear_combination (X-x)*hv - (V-v)*hx + α*(m+n)/2*hm

theorem ce_m3_2_zero_damping_quadratic_runaway (I : Finset ι) (α r : ι → ℝ)
    {f : ℝ} (hf : stictionCap I α r < f) :
    let a := f - stictionCap I α r
    0 < a ∧ pureTraj I 0 α r (fun t => a * t^2 / 2) (fun t => a * t)
      (fun _ => r) (fun _ => f) := by
  intro a
  have ha : 0 < a := sub_pos.mpr hf
  refine ⟨ha, fun t => ?_⟩
  unfold pureStep
  push_cast
  refine ⟨by ring, ?_, fun i _ => (saturated_step ?_).symm⟩
  · change a * _ - a * _ = f - _ - stictionCap I α r
    unfold a
    ring
  · have h : (0:ℝ) ≤ a * (t + 1/2 : ℝ) := by positivity
    linarith

/-- Different equilibrated memories are indistinguishable by any single probe
in the indicated interval. The two stops have unit weight and radius. -/
theorem ce_m3_3_memory_manifold_and_opacity :
    let I := (univ : Finset Bool)
    let a : Bool → ℝ := fun _ => 1
    ∃ m n : Bool → ℝ, m ≠ n ∧ (∀ i, |m i| ≤ 1 ∧ |n i| ≤ 1) ∧
      bankPort I a m = 0 ∧ bankPort I a n = 0 ∧
      ∀ d : ℝ, |d| ≤ 1/2 →
        bankPort I a (fun i => stopStep 1 (m i) d) =
          bankPort I a (fun i => stopStep 1 (n i) d) := by
  intro I a
  let m : Bool → ℝ := fun i => if i then 1/2 else -1/2
  refine ⟨m, fun _ => 0, ?_, ?_, ?_, ?_, ?_⟩
  · intro h
    have ht := congrFun h true
    norm_num [m] at ht
  · intro i
    cases i <;> norm_num [m]
  · norm_num [bankPort, I, a, m, Fintype.sum_bool]
  · simp [bankPort]
  · intro d hd
    have he (i) : stopStep 1 (m i) d = m i+d := by
      apply stop_elastic
      cases i <;> simp [m, abs_le] <;> constructor <;> linarith [(abs_le.mp hd).1, (abs_le.mp hd).2]
    have hz : stopStep 1 0 d = 0+d := stop_elastic (by rw [zero_add]; linarith)
    simp only [bankPort, I, a, Fintype.sum_bool, he, hz]
    norm_num [m]
    ring

theorem ce_m3_5_small_gain_weight_vanishes (k a : ℕ → ℝ) (hk : ∀ t, 0 < k t)
    (ha : ∀ t, 0 ≤ a t) (hg : ∀ t, (1/k t)*(2*a t) < 1) (h0 : Tendsto k atTop (𝓝 0)) :
    (∀ t, a t < k t / 2) ∧ Tendsto a atTop (𝓝 0) := by
  have hb (t) : a t < k t / 2 := by
    have h := hg t
    rw [one_div, inv_mul_lt_iff₀ (hk t)] at h
    linarith
  refine ⟨hb, tendsto_of_tendsto_of_tendsto_of_le_of_le tendsto_const_nhds
    (by simpa using h0.div_const 2) ha (fun t => (hb t).le)⟩

theorem ce_nyquist_forcing_velocity_gain (I : Finset ι) (α : ι → ℝ)
    (hr : ∀ i ∈ I, 0 ≤ r i) (D : ℝ) :
    let f : ℕ → ℝ := fun t => (-1)^t
    let v : ℕ → ℝ := fun t => -(1/2)*f t
    pureTraj I D α r (fun _ => 0) v (fun _ _ => 0) f ∧
      ∀ t, (v t+v (t+1))/2 = 0 ∧ |v t| = (1/2)*|f t| := by
  intro f v
  have hv (t) : v (t+1) = -v t := by simp [v, f, pow_succ]
  constructor
  · intro t
    unfold pureStep
    rw [hv]
    refine ⟨by ring, ?_, fun i hi => ?_⟩
    · simp [bankPort, v]
      ring
    · rw [stop_elastic (by simpa using hr i hi)]
      ring
  · intro t
    rw [hv]
    exact ⟨by ring, by simp [v, abs_mul]⟩

end
end QICNLeanV2.PureIntegratorStopPassivity
