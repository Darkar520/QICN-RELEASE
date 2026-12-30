import QICNLean.QICNPaper4Validation
import Mathlib.Analysis.Calculus.Deriv.MeanValue
import Mathlib.Analysis.SpecialFunctions.ExpDeriv
import Mathlib.Analysis.SpecialFunctions.Log.Deriv
import Mathlib.Tactic.FieldSimp

-- Keep the project MIT header convention.
set_option linter.style.header false in
/-! Hoeffding for bounded scores via the two-point envelope of the exponential. -/
namespace QICNLean.Paper4

open MeasureTheory Real Finset
noncomputable section

def envelope (m s : ℝ) := ((1+m)/2) * exp s + ((1-m)/2) * exp (-s)
def slope (m s : ℝ) := ((1+m)/2) * exp s - ((1-m)/2) * exp (-s)

theorem envelope_pos {m : ℝ} (hm : |m| ≤ 1) (s : ℝ) : 0 < envelope m s := by
  obtain ⟨lo, hi⟩ := abs_le.mp hm
  unfold envelope
  rcases lt_or_eq_of_le hi with h | h
  · exact add_pos_of_nonneg_of_pos (mul_nonneg (by linarith) (exp_pos _).le)
      (mul_pos (by linarith) (exp_pos _))
  · subst m
    norm_num [exp_pos]

theorem envelope_deriv (m s : ℝ) : HasDerivAt (envelope m) (slope m s) s := by
  have d : HasDerivAt (fun x => exp (-x)) (-exp (-s)) s := by
    simpa using (hasDerivAt_id' s).neg.exp
  have h := ((hasDerivAt_exp s).const_mul ((1+m)/2)).add (d.const_mul ((1-m)/2))
  convert h using 1 <;> first | rfl | (unfold slope; ring)

theorem slope_deriv (m s : ℝ) : HasDerivAt (slope m) (envelope m s) s := by
  have d : HasDerivAt (fun x => exp (-x)) (-exp (-s)) s := by
    simpa using (hasDerivAt_id' s).neg.exp
  have h := ((hasDerivAt_exp s).const_mul ((1+m)/2)).sub (d.const_mul ((1-m)/2))
  convert h using 1 <;> first | rfl | (unfold envelope; ring)

theorem increasing_from_zero (f d : ℝ → ℝ) (h : ∀ s, HasDerivAt f (d s) s)
    (hd : ∀ s, 0 ≤ s → 0 ≤ d s) {t : ℝ} (ht : 0 ≤ t) : f 0 ≤ f t := by
  have mono := monotoneOn_of_hasDerivWithinAt_nonneg (convex_Ici (0 : ℝ))
    (f := f) (f' := d) (fun x _ => (h x).continuousAt.continuousWithinAt)
    (fun x _ => (h x).hasDerivWithinAt) (fun x hx => hd x (interior_subset hx))
  exact mono (Set.self_mem_Ici) ht ht

/-- The derivative of s+m-M'/M is (M'/M)^2, also at m = ±1. -/
theorem envelope_bound {m t : ℝ} (hm : |m| ≤ 1) (ht : 0 ≤ t) :
    envelope m t ≤ exp (t*m + t^2/2) := by
  let f := fun s => s + m - slope m s / envelope m s
  have df (s : ℝ) : HasDerivAt f ((slope m s / envelope m s)^2) s := by
    have pos := envelope_pos hm s
    have h := ((hasDerivAt_id' s).add_const m).sub
      ((slope_deriv m s).div (envelope_deriv m s) pos.ne')
    convert h using 1 <;> first | rfl | (field_simp; ring)
  have hf (s : ℝ) (hs : 0 ≤ s) : 0 ≤ f s := by
    have h := increasing_from_zero f _ df (fun _ _ => sq_nonneg _) hs
    have h0 : f 0 = 0 := by
      have a : envelope m 0 = 1 := by simp [envelope]; ring
      simp [f, a, slope]
      ring
    exact h0 ▸ h
  let g := fun s => s*m + s^2/2 - log (envelope m s)
  have dg (s : ℝ) : HasDerivAt g (f s) s := by
    have h := (((hasDerivAt_id' s).mul_const m).add
      (((hasDerivAt_id' s).pow 2).div_const 2)).sub
        ((envelope_deriv m s).log (envelope_pos hm s).ne')
    convert h using 1 <;> first | rfl | simp [f, add_comm]
  have h := increasing_from_zero g f dg hf ht
  have h0 : envelope m 0 = 1 := by simp [envelope]; ring
  rw [← log_le_iff_le_exp (envelope_pos hm t)]
  simp only [g, h0, log_one, zero_mul, ne_eq, OfNat.ofNat_ne_zero, not_false_eq_true,
    zero_pow, zero_div, add_zero, sub_zero] at h
  linarith

theorem chord {x : ℝ} (hx : |x| ≤ 1) (s : ℝ) : exp (s*x) ≤ envelope x s := by
  have tangent (y : ℝ) : exp (s*x) * (y - s*x + 1) ≤ exp y := by
    apply (mul_le_mul_of_nonneg_left (add_one_le_exp (y - s*x)) (exp_pos (s*x)).le).trans
    rw [← exp_add, add_sub_cancel]
  obtain ⟨lo, hi⟩ := abs_le.mp hx
  have a := mul_le_mul_of_nonneg_left (tangent s) (show 0 ≤ (1+x)/2 by linarith)
  have b := mul_le_mul_of_nonneg_left (tangent (-s)) (show 0 ≤ (1-x)/2 by linarith)
  unfold envelope
  linarith

variable {Ω : Type*} [MeasurableSpace Ω] (μ : Measure Ω) [IsProbabilityMeasure μ]

theorem exp_integrable {X : Ω → ℝ} (hx : Measurable X) (hb : ∀ ω, |X ω| ≤ 1)
    {s : ℝ} (hs : 0 ≤ s) : Integrable (fun ω => exp (s * X ω)) μ := by
  apply Integrable.of_bound (measurable_const.mul hx).exp.aestronglyMeasurable (exp s)
  apply Filter.Eventually.of_forall
  intro ω
  rw [Real.norm_eq_abs, abs_of_pos (exp_pos _), exp_le_exp]
  exact mul_le_of_le_one_right hs (abs_le.mp (hb ω)).2

theorem bounded_mgf {X : Ω → ℝ} (hx : Measurable X) (hb : ∀ ω, |X ω| ≤ 1)
    {s : ℝ} (hs : 0 ≤ s) :
    (∫ ω, exp (s * X ω) ∂μ) ≤ exp (s * (∫ ω, X ω ∂μ) + s^2/2) := by
  have hi := Integrable.of_mem_Icc (-1) 1 hx.aemeasurable
    (μ := μ) (Filter.Eventually.of_forall fun ω => abs_le.mp (hb ω))
  have hm : |∫ ω, X ω ∂μ| ≤ 1 := by
    rw [abs_le]
    constructor
    · simpa using integral_mono (integrable_const (-1 : ℝ)) hi
        (fun ω => (abs_le.mp (hb ω)).1)
    · simpa using integral_mono hi (integrable_const (1 : ℝ))
        (fun ω => (abs_le.mp (hb ω)).2)
  have h1 := integrable_const (μ := μ) (1 : ℝ)
  have ha := ((h1.add hi).div_const 2).mul_const (exp s)
  have hd := ((h1.sub hi).div_const 2).mul_const (exp (-s))
  simp only [Pi.add_apply, Pi.sub_apply] at ha hd
  apply le_trans _ (envelope_bound hm hs)
  apply (integral_mono (exp_integrable μ hx hb hs) (ha.add hd) (fun ω => chord (hb ω) s)).trans
  change (∫ ω, ((1 + X ω) / 2) * exp s + ((1 - X ω) / 2) * exp (-s) ∂μ) ≤ _
  rw [integral_add ha hd, integral_mul_const, integral_mul_const, integral_div, integral_div,
    integral_add h1 hi, integral_sub h1 hi]
  simp [envelope]

/-- Independence in test-function form on the compact score range.
Continuous functions are bounded there. No common marginal law is assumed. -/
def IndependentScores {n : ℕ} (X : Fin n → Ω → ℝ) :=
  ∀ f : Fin n → ℝ → ℝ, (∀ i, Continuous (f i)) →
    (∫ ω, ∏ i, f i (X i ω) ∂μ) = ∏ i, ∫ ω, f i (X i ω) ∂μ

def average {n : ℕ} (X : Fin n → Ω → ℝ) (ω : Ω) := (∑ i, X i ω) / n

def population {n : ℕ} (X : Fin n → Ω → ℝ) := (∑ i, ∫ ω, X i ω ∂μ) / n

theorem hoeffding_upper {n : ℕ} (hn : 0 < n) (X : Fin n → Ω → ℝ)
    (hx : ∀ i, Measurable (X i)) (hb : ∀ i ω, |X i ω| ≤ 1) (ind : IndependentScores μ X)
    {t : ℝ} (ht : 0 ≤ t) :
    μ.real {ω | population μ X + t < average X ω} ≤ exp (-(n : ℝ) * t^2 / 2) := by
  let m := ∑ i, ∫ ω, X i ω ∂μ
  let Z := fun ω => exp (t * ∑ i, X i ω)
  have nz : 0 < (n : ℝ) := by exact_mod_cast hn
  have hZ : Integrable Z μ := by
    have hmeas : Measurable Z :=
      (measurable_const.mul (Finset.measurable_fun_sum _ (fun i _ => hx i))).exp
    apply Integrable.of_bound hmeas.aestronglyMeasurable (exp (t * n))
    apply Filter.Eventually.of_forall
    intro ω
    simp only [Z, Real.norm_eq_abs, abs_of_pos (exp_pos _), exp_le_exp]
    apply mul_le_mul_of_nonneg_left _ ht
    simpa using (sum_le_sum (s := univ) (fun i _ => (abs_le.mp (hb i ω)).2))
  have hmgf : (∫ ω, Z ω ∂μ) ≤ exp (t*m + n*(t^2/2)) := by
    simp only [Z, mul_sum, exp_sum]
    rw [ind (fun _ x => exp (t*x)) (fun _ => by fun_prop)]
    calc
      _ ≤ ∏ i, exp (t * (∫ ω, X i ω ∂μ) + t^2/2) :=
        prod_le_prod (fun _ _ => integral_nonneg (fun _ => (exp_pos _).le))
          (fun i _ => bounded_mgf μ (hx i) (hb i) ht)
      _ = _ := by rw [← exp_sum, sum_add_distrib, ← mul_sum]; simp [m]
  let a := t * (m + n*t)
  have markov := mul_meas_ge_le_integral_of_nonneg
    (Filter.Eventually.of_forall fun ω => (exp_pos (t * ∑ i, X i ω)).le) hZ (exp a)
  have sub : {ω | population μ X + t < average X ω} ⊆ {ω | exp a ≤ Z ω} := by
    intro ω hw
    change m / n + t < (∑ i, X i ω) / n at hw
    change exp a ≤ exp _
    rw [exp_le_exp]
    apply mul_le_mul_of_nonneg_left _ ht
    field_simp at hw
    linarith
  apply (measureReal_mono sub).trans
  apply (mul_le_mul_iff_right₀ (exp_pos a)).mp
  apply markov.trans
  rw [← exp_add]
  rw [show a + -(n : ℝ) * t^2 / 2 = t*m + n*(t^2/2) by unfold a; ring]
  exact hmgf

theorem hoeffding_lower {n : ℕ} (hn : 0 < n) (X : Fin n → Ω → ℝ)
    (hx : ∀ i, Measurable (X i)) (hb : ∀ i ω, |X i ω| ≤ 1) (ind : IndependentScores μ X)
    {t : ℝ} (ht : 0 ≤ t) :
    μ.real {ω | average X ω < population μ X - t} ≤ exp (-(n : ℝ) * t^2 / 2) := by
  let Y := fun i ω => -X i ω
  have hy : IndependentScores μ Y := fun f hf =>
    ind (fun i x => f i (-x)) (fun i => (hf i).comp continuous_neg)
  have h := hoeffding_upper μ hn Y (fun i => (hx i).neg)
    (fun i ω => by simpa [Y] using hb i ω) hy ht
  apply le_trans _ h
  refine measureReal_mono ?_
  intro ω hw
  simp only [average, population, Y, integral_neg, sum_neg_distrib, neg_div,
    Set.mem_setOf_eq] at hw ⊢
  linarith

def radius (n m : ℕ) (α : ℝ) := √(2 * log (m / α) / n)

theorem radius_tail {n m : ℕ} {α : ℝ} (hn : 0 < n) (hm : 0 < m) (ha : α ∈ Set.Ioo (0 : ℝ) 1) :
    exp (-(n : ℝ) * (radius n m α)^2 / 2) = α / m := by
  have nz : 0 < (n : ℝ) := by exact_mod_cast hn
  have mz : (1 : ℝ) ≤ m := by exact_mod_cast hm
  have hp := ha.1
  have h : 0 ≤ log (m / α) := Real.log_nonneg ((le_div_iff₀ hp).mpr (by linarith [ha.2]))
  have mp : 0 < (m : ℝ) := by linarith
  rw [radius, Real.sq_sqrt (by positivity),
    show -(n : ℝ) * (2 * log (m / α) / n) / 2 = -log (m / α) by field_simp,
    exp_neg, exp_log (by positivity), inv_div]

theorem calibrated_null {n m : ℕ} {α : ℝ} (hn : 0 < n) (hm : 0 < m)
    (ha : α ∈ Set.Ioo (0 : ℝ) 1) (X : Fin m → Fin n → Ω → ℝ)
    (hx : ∀ k i, Measurable (X k i)) (hb : ∀ k i ω, |X k i ω| ≤ 1)
    (ind : ∀ k, IndependentScores μ (X k))
    (recorded : Ω → Fin m → ℝ) (η : Fin m → ℝ) (L e β p : ℝ) (reject cal mismatch : Set Ω)
    (pred : ∀ k, η k ≤ population μ (X k))
    (hc : μ.real cal ≤ β) (hp : μ.real mismatch ≤ p)
    (error : ∀ ω ∉ cal, ∀ k, average (X k) ω ≤ recorded ω k + 2 * L * e)
    (agree : ∀ ω ∉ mismatch, ω ∈ reject ↔
      ∃ k, recorded ω k < η k - radius n m α - 2 * L * e) :
    μ.real reject ≤ min 1 (α + β + p) := by
  refine falsation μ hm (fun ω k => average (X k) ω) recorded η
    (fun k => population μ (X k)) _ L e α β p reject cal mismatch pred ?_ hc hp error agree
  intro k
  exact (hoeffding_lower μ hn (X k) (hx k) (hb k) (ind k)
    (show 0 ≤ radius n m α from sqrt_nonneg _)).trans_eq (radius_tail hn hm ha)

theorem calibrated_power {n : ℕ} {ζ : ℝ} (hn : 0 < n) (hz : ζ ∈ Set.Ioo (0 : ℝ) 1)
    (X : Fin n → Ω → ℝ) (hx : ∀ i, Measurable (X i)) (hb : ∀ i ω, |X i ω| ≤ 1)
    (ind : IndependentScores μ X) (recorded : Ω → ℝ) (η t g L e β p : ℝ)
    (reject cal mismatch : Set Ω) (meas : MeasurableSet reject)
    (alt : population μ X ≤ η - g) (gap : t + radius n 1 ζ + 4 * L * e < g)
    (hc : μ.real cal ≤ β) (hp : μ.real mismatch ≤ p)
    (error : ∀ ω ∉ cal, recorded ω ≤ average X ω + 2 * L * e)
    (agree : ∀ ω ∉ mismatch, recorded ω < η - t - 2 * L * e → ω ∈ reject) :
    max 0 (1 - ζ - β - p) ≤ μ.real reject := by
  refine alternative_power μ (average X) recorded η _ t _ g L e ζ β p reject cal mismatch
    meas alt gap ?_ hc hp error agree
  have h := hoeffding_upper μ hn X hx hb ind (show 0 ≤ radius n 1 ζ from sqrt_nonneg _)
  simpa only [radius_tail hn Nat.one_pos hz, Nat.cast_one, div_one] using h

theorem sufficient_size {n m : ℕ} {g L e α ζ : ℝ} (hn : 0 < n) (gap : 4 * L * e < g)
    (size : (√(2 * log (m / α)) + √(2 * log (1 / ζ))) ^ 2 / (g - 4 * L * e) ^ 2 < n) :
    radius n m α + radius n 1 ζ + 4 * L * e < g := by
  have nz : 0 < (n : ℝ) := by exact_mod_cast hn
  have h := sub_pos.mpr gap
  rw [radius, radius, Nat.cast_one, sqrt_div' _ nz.le, sqrt_div' _ nz.le, ← add_div,
    ← lt_sub_iff_add_lt, div_lt_iff₀ (sqrt_pos_of_pos nz)]
  rw [div_lt_iff₀ (by positivity)] at size
  apply lt_of_pow_lt_pow_left₀ 2 (by positivity)
  rw [mul_pow, Real.sq_sqrt nz.le, mul_comm ((g - 4 * L * e)^2)]
  exact size

end
end QICNLean.Paper4
