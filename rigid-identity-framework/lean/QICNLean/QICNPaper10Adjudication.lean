import Mathlib.Analysis.SpecialFunctions.Log.Basic
import Mathlib.Analysis.SpecialFunctions.Trigonometric.Basic
import Mathlib.Tactic.Abel
import Mathlib.Tactic.FieldSimp
import Mathlib.MeasureTheory.Function.L2Space
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.Ring
import Mathlib.Tactic.NormNum

-- Follow the QICN header convention instead of asserting Mathlib Apache licensing.
set_option linter.style.header false in
/-! Paper X. Abstract records, leakage, finite confidence sets and block scores. -/
namespace QICNLean.Paper10

theorem frozen_record {Bytes Digest : Type*} (H : Bytes → Digest) (p q : Bytes)
    (h : Digest) (before : H p = h) (after : H q = h) :
    q = p ∨ (q ≠ p ∧ H q = H p) :=
  or_iff_not_imp_left.mpr fun hne => ⟨hne, after.trans before.symm⟩

noncomputable section
open MeasureTheory Finset

/-- The leakage penalty is p/2 under clean balance and p under coupling. -/
def bound (γ c penalty : ℝ) := γ * (1 - c) + max 0 (c / 2 - penalty)

theorem antitone_bound {γ c d p q : ℝ} (hg : 1 / 2 ≤ γ) (hc : c ≤ d) (hp : p ≤ q) :
    bound γ d q ≤ bound γ c p := by
  unfold bound
  have h := mul_nonneg (sub_nonneg.mpr hg) (sub_nonneg.mpr hc)
  rcases le_total 0 (d / 2 - q) with hq | hq
  · rw [max_eq_right hq]
    linarith [le_max_right (0 : ℝ) (c / 2 - p)]
  · rw [max_eq_left hq]
    linarith [le_max_left (0 : ℝ) (c / 2 - p)]

theorem forced_minimum {γ c p : ℝ} (hg : 1 / 2 ≤ γ) (hc : c ≤ 1) :
    (1 - p) / 2 ≤ bound γ c (p / 2) ∧ max 0 (1 / 2 - p) ≤ bound γ c p := by
  have h := antitone_bound hg hc (le_refl (p / 2))
  have k := antitone_bound hg hc (le_refl p)
  simp only [bound, sub_self, mul_zero, zero_add] at h k ⊢
  exact ⟨by linarith [le_max_right (0 : ℝ) (1 / 2 - p / 2)], k⟩

/-- Clean cover, leak cover and abstention masses. Split each equally by label,
guess a fixed label on clean cover and reveal the label on leak cover. -/
theorem sharp_clean {c p : ℝ} (γ : ℝ) (hc : 0 ≤ c) (hc' : c ≤ 1) (hp : 0 ≤ p) :
    ∃ u v t : ℝ, 0 ≤ u ∧ 0 ≤ v ∧ 0 ≤ t ∧ v ≤ p ∧ u + v = c ∧
      u + v + t = 1 ∧ u / 2 + γ * t = bound γ c (p / 2) := by
  refine ⟨c - min c p, min c p, 1 - c, sub_nonneg.mpr (min_le_left _ _),
    le_min hc hp, sub_nonneg.mpr hc', min_le_right _ _, by ring, by ring, ?_⟩
  unfold bound
  rcases le_total c p with h | h
  · rw [min_eq_left h, max_eq_left (by linarith)]
    ring
  · rw [min_eq_right h, max_eq_right (by linarith)]
    ring

/-- Covered positive, unchanged negative, corrected negative and abstained
mass per label. Before replacement the covered guess is always positive. -/
theorem sharp_coupled {c p : ℝ} (γ : ℝ) (hc : 0 ≤ c) (hc' : c ≤ 1) (hp : 0 ≤ p) :
    ∃ a b d t : ℝ, 0 ≤ a ∧ 0 ≤ b ∧ 0 ≤ d ∧ 0 ≤ t ∧ d ≤ p ∧
      a = b + d ∧ a + t = 1 / 2 ∧ b + d + t = 1 / 2 ∧ a + b + d = c ∧
      b + γ * (t + t) = bound γ c p := by
  refine ⟨c / 2, c / 2 - min (c / 2) p, min (c / 2) p, (1 - c) / 2, by linarith,
    sub_nonneg.mpr (min_le_left _ _), le_min (by linarith) hp, by linarith,
    min_le_right _ _, by ring, by ring, by ring, by ring, ?_⟩
  unfold bound
  rcases le_total (c / 2) p with h | h
  · rw [min_eq_left h, max_eq_left (by linarith)]
    ring
  · rw [min_eq_right h, max_eq_right (by linarith)]
    ring

/-- Compare the centered error to a balanced reference. For clean balance
use the clean-stratum centered error extended by zero on leakage. -/
theorem risk_bound {Ω : Type*} [MeasurableSpace Ω] (μ : Measure Ω)
    (B W reference budget : Ω → ℝ) (γ p : ℝ)
    (hb : Integrable B μ) (hw : Integrable W μ) (hr : Integrable reference μ)
    (hd : Integrable budget μ) (hn : ∀ ω, 0 ≤ W ω)
    (balance : ∫ ω, reference ω ∂μ = 0)
    (cap : ∫ ω, budget ω ∂μ ≤ p)
    (point : ∀ ω, reference ω - budget ω ≤ W ω - B ω / 2) :
    bound γ (∫ ω, B ω ∂μ) p ≤ (∫ ω, W ω ∂μ) + γ * (1 - ∫ ω, B ω ∂μ) := by
  have h := integral_mono (hr.sub hd) (hw.sub (hb.div_const 2)) point
  change (∫ ω, reference ω - budget ω ∂μ) ≤ ∫ ω, W ω - B ω / 2 ∂μ at h
  rw [integral_sub hr hd, integral_sub hw (hb.div_const 2), integral_div, balance] at h
  unfold bound
  rw [add_comm (∫ ω, W ω ∂μ)]
  exact add_le_add le_rfl (max_le (integral_nonneg hn) (by linarith))

theorem detectability {c cu p pu γ r ru η : ℝ} (hg : 1 / 2 ≤ γ) (hm : 0 < η)
    (null : bound γ c p ≤ r) (cert : ru ≤ bound γ cu pu - η) :
    ¬ (c ≤ cu ∧ p ≤ pu ∧ r ≤ ru) := by
  rintro ⟨hc, hp, hr⟩
  linarith [antitone_bound hg hc hp]

def risk (γ c x : ℝ) := γ * (1 - c) + c * x

theorem corners {γ l c u a x b : ℝ} (hl : 0 ≤ l) (hc : l ≤ c) (hu : c ≤ u)
    (ha : a ≤ x) (hb : x ≤ b) :
    min (risk γ l a) (risk γ u a) ≤ risk γ c x ∧
    risk γ c x ≤ max (risk γ l b) (risk γ u b) := by
  unfold risk
  have h := hl.trans hc
  constructor
  · rcases le_total γ a with t | t
    · apply min_le_of_left_le
      nlinarith [mul_nonneg h (sub_nonneg.mpr ha),
        mul_nonneg (sub_nonneg.mpr hc) (sub_nonneg.mpr t)]
    · apply min_le_of_right_le
      nlinarith [mul_nonneg h (sub_nonneg.mpr ha),
        mul_nonneg (sub_nonneg.mpr hu) (sub_nonneg.mpr t)]
  · rcases le_total γ b with t | t
    · apply le_max_of_le_right
      nlinarith [mul_nonneg h (sub_nonneg.mpr hb),
        mul_nonneg (sub_nonneg.mpr hu) (sub_nonneg.mpr t)]
    · apply le_max_of_le_left
      nlinarith [mul_nonneg h (sub_nonneg.mpr hb),
        mul_nonneg (sub_nonneg.mpr hc) (sub_nonneg.mpr t)]

/-- Inclusive rank, for any finite law. Taking score = mass gives the joint test. -/
def rank {ι : Type*} (s : Finset ι) (w score : ι → ℝ) (i : ι) :=
  ∑ j ∈ s.filter (fun j => score j ≤ score i), w j

theorem superuniform {ι : Type*} (s : Finset ι) (w score : ι → ℝ)
    (hw : ∀ i, 0 ≤ w i) {α : ℝ} (ha : 0 ≤ α) :
    ∑ i ∈ s.filter (fun i => rank s w score i ≤ α), w i ≤ α := by
  let bad := s.filter (fun i => rank s w score i ≤ α)
  by_cases h : bad.Nonempty
  · obtain ⟨i, hi, top⟩ := exists_max_image bad score h
    apply le_trans _ (mem_filter.mp hi).2
    apply sum_le_sum_of_subset_of_nonneg _ (fun j _ _ => hw j)
    exact fun j hj => mem_filter.mpr ⟨(mem_filter.mp hj).1, top j hj⟩
  · rw [show s.filter (fun i => rank s w score i ≤ α) = ∅ from not_nonempty_iff_eq_empty.mp h,
      sum_empty]
    exact ha

/-- The finite set contains exactly the assignments allowed by the frozen
strata and counts. Each has conditional weight 1 / card. -/
theorem permutation {ι : Type*} (s : Finset ι) (score : ι → ℝ)
    {α : ℝ} (ha : 0 ≤ α) :
    ((s.filter fun i => ((s.filter fun j => score j ≤ score i).card : ℝ) / s.card ≤ α).card : ℝ)
      / s.card ≤ α := by
  simpa [rank, div_eq_mul_inv] using superuniform s (fun _ => 1 / s.card) score
    (fun _ => by positivity) ha


open Matrix

variable {n : ℕ}

def innovations (n : ℕ) (r : ℝ) : Matrix (Fin (n + 1)) (Fin (n + 1)) ℝ :=
  of fun i j => (if i = j then 1 else 0) - if i.val = j.val + 1 then r else 0

def weights (n : ℕ) (r : ℝ) : Fin (n + 1) → ℝ := fun i => if i = 0 then 1 - r^2 else 1

def precision (n : ℕ) (r : ℝ) :=
  (innovations n r)ᵀ * diagonal (weights n r) * innovations n r

theorem innovation_det (n : ℕ) (r : ℝ) : (innovations n r).det = 1 := by
  rw [det_of_lowerTriangular]
  · simp [innovations]
  · intro i j h
    change i < j at h
    simp [innovations, ne_of_lt h, show i.val ≠ j.val + 1 by omega]

theorem precision_det (n : ℕ) (r : ℝ) : (precision n r).det = 1 - r^2 := by
  simp [precision, det_mul, det_transpose, innovation_det, det_diagonal, weights]

theorem precision_positive (n : ℕ) {r : ℝ} (hr : |r| < 1) :
    (precision n r).PosDef := by
  have h : (diagonal (weights n r)).PosDef := by
    apply PosDef.diagonal
    intro i
    unfold weights
    split
    · obtain ⟨a, b⟩ := abs_lt.mp hr
      nlinarith
    · norm_num
  have u : IsUnit (innovations n r) := by
    rw [isUnit_iff_isUnit_det, innovation_det]
    exact isUnit_one
  simpa [precision] using h.conjTranspose_mul_mul_same (mulVec_injective_of_isUnit u)

theorem innovation_row (r : ℝ) (e : Fin (n + 1) → ℝ) (i : Fin n) :
    (innovations n r *ᵥ e) i.succ = e i.succ - r * e i.castSucc := by
  simp [mulVec, dotProduct, innovations, sub_mul, sum_sub_distrib, ite_mul,
    show ∀ j : Fin (n + 1), i.val = j.val ↔ i.castSucc = j from fun j => by rw [Fin.ext_iff]; rfl]

theorem quadratic (r : ℝ) (e : Fin (n + 1) → ℝ) :
    e ⬝ᵥ precision n r *ᵥ e =
    (1 - r^2) * (e 0)^2 + ∑ i : Fin n, (e i.succ - r * e i.castSucc)^2 := by
  have h0 : (innovations n r *ᵥ e) 0 = e 0 := by
    simp [mulVec, dotProduct, innovations]
  unfold precision
  rw [← mulVec_mulVec, ← mulVec_mulVec, dotProduct_mulVec, vecMul_transpose]
  simp only [dotProduct, mulVec_diagonal, Fin.sum_univ_succ, h0, innovation_row, weights,
    if_true, Fin.succ_ne_zero, if_false, one_mul, pow_two]
  ring

def covariance (n : ℕ) (r : ℝ) : Matrix (Fin (n + 1)) (Fin (n + 1)) ℝ :=
  of fun i j => r^(i.val - j.val + (j.val - i.val)) / (1 - r^2)

theorem precision_inverse {r : ℝ} (hr : |r| < 1) (n : ℕ) :
    (precision n r)⁻¹ = covariance n r := by
  have hn : 1 - r^2 ≠ 0 := by
    obtain ⟨a, b⟩ := abs_lt.mp hr
    nlinarith
  let U : Matrix (Fin (n + 1)) (Fin (n + 1)) ℝ :=
    of fun i j => if i ≤ j then r^(j.val - i.val) else 0
  have hU : diagonal (weights n r) * (innovations n r * covariance n r) = U := by
    ext i j
    rw [diagonal_mul]
    cases i using Fin.cases with
    | zero =>
      simp [weights, mul_apply, innovations, covariance, U, ite_mul]
      field_simp
    | succ i =>
      change weights n r i.succ * (innovations n r *ᵥ (fun k => covariance n r k j)) i.succ = _
      rw [innovation_row]
      simp only [weights, Fin.succ_ne_zero, if_false, one_mul, covariance, of_apply, U,
        Fin.val_succ, Fin.val_castSucc, Fin.le_def]
      split
      · rw [show i.val+1-j.val = 0 by omega, show i.val-j.val = 0 by omega,
          show j.val-i.val = j.val-(i.val+1)+1 by omega, zero_add, zero_add, pow_succ]
        field_simp
        ring
      · rw [show j.val-i.val = 0 by omega, show j.val-(i.val+1) = 0 by omega,
          show i.val+1-j.val = i.val-j.val+1 by omega, add_zero, add_zero, pow_succ]
        ring
  have right : precision n r * covariance n r = 1 := by
    rw [precision, Matrix.mul_assoc, Matrix.mul_assoc, hU]
    ext i j
    rw [mul_apply, one_apply]
    simp only [transpose_apply, innovations, of_apply, sub_mul, sum_sub_distrib, ite_mul,
      zero_mul, sum_ite_eq', mem_univ, if_true]
    by_cases h : i.val + 1 < n + 1
    · let k : Fin (n + 1) := ⟨i.val+1, h⟩
      have hk : ∀ a : Fin (n + 1), a.val = i.val + 1 ↔ a = k := by
        intro a
        rw [Fin.ext_iff]
      simp only [hk, sum_ite_eq', mem_univ, if_true, U, of_apply]
      have he : k.val = i.val + 1 := rfl
      rcases lt_trichotomy i j with lt | eq | gt
      · rw [if_pos lt.le, if_pos (show k ≤ j by omega), if_neg lt.ne,
          show j.val-i.val = j.val-k.val+1 by omega, pow_succ]
        ring
      · subst j
        simp [show ¬ k ≤ i by omega]
      · simp [not_le.mpr gt, show ¬ k ≤ j by omega, gt.ne']
    · have hk : ∀ a : Fin (n + 1), a.val ≠ i.val + 1 := by intro a; omega
      simp [hk, U, show i ≤ j ↔ i = j by omega]
      split <;> simp_all
  have u := (isUnit_iff_isUnit_det _).mp (precision_positive n hr).isUnit
  calc
    _ = (precision n r)⁻¹ * (precision n r * covariance n r) := by rw [right, mul_one]
    _ = _ := by rw [← Matrix.mul_assoc, nonsing_inv_mul _ u, one_mul]

theorem gls_unique {I J : Type*} [Fintype I] [Fintype J] [DecidableEq J]
    (A : Matrix I I ℝ) (X : Matrix I J ℝ) (y : I → ℝ)
    (ha : A.PosDef) (hx : Function.Injective X.mulVec) :
    let b := (Xᵀ * A * X)⁻¹ *ᵥ ((Xᵀ * A) *ᵥ y)
    ∀ z : J → ℝ, z ≠ b →
      (y - X *ᵥ b) ⬝ᵥ A *ᵥ (y - X *ᵥ b) < (y - X *ᵥ z) ⬝ᵥ A *ᵥ (y - X *ᵥ z) := by
  intro b z hz
  have gram : (Xᵀ * A * X).PosDef := by simpa using ha.conjTranspose_mul_mul_same hx
  have inv := mul_nonsing_inv _ ((isUnit_iff_isUnit_det _).mp gram.isUnit)
  let e := y - X *ᵥ b
  let d := X *ᵥ (z - b)
  have normal : Xᵀ *ᵥ A *ᵥ e = 0 := by
    unfold e
    rw [mulVec_sub, mulVec_sub, mulVec_mulVec, mulVec_mulVec, mulVec_mulVec]
    unfold b
    rw [mulVec_mulVec, inv, one_mulVec, sub_self]
  have cross : d ⬝ᵥ A *ᵥ e = 0 := by
    have h := congrArg (fun v => (z - b) ⬝ᵥ v) normal
    simpa only [dotProduct_mulVec (z - b) Xᵀ, vecMul_transpose, dotProduct_zero] using h
  have sym : Aᵀ = A := by simpa [IsHermitian] using ha.isHermitian
  have other : e ⬝ᵥ A *ᵥ d = 0 := by
    rw [dotProduct_mulVec, ← mulVec_transpose, sym, dotProduct_comm, cross]
  have hd : d ≠ 0 := by
    intro h
    exact hz (sub_eq_zero.mp (hx (h.trans (mulVec_zero X).symm)))
  have pos : 0 < d ⬝ᵥ A *ᵥ d := by simpa using ha.dotProduct_mulVec_pos hd
  have he : y - X *ᵥ z = e - d := by unfold e d; rw [mulVec_sub]; abel
  change e ⬝ᵥ A *ᵥ e < _
  rw [he]
  conv_rhs => rw [mulVec_sub, sub_dotProduct, dotProduct_sub, dotProduct_sub, cross, other]
  linarith

/-- Manuscript length N = n+1, with row zero for the stationary initial residual.
Injectivity of X.mulVec is full column rank, including the one-row case. -/
theorem stationary_ar1_gls_unique {J : Type*} [Fintype J] [DecidableEq J]
    {r : ℝ} (hr : |r| < 1) (X : Matrix (Fin (n + 1)) J ℝ)
    (y : Fin (n + 1) → ℝ) (hx : Function.Injective X.mulVec) :
    let A := precision n r
    let b := (Xᵀ * A * X)⁻¹ *ᵥ ((Xᵀ * A) *ᵥ y)
    ∀ z : J → ℝ, z ≠ b →
      (y - X *ᵥ b) ⬝ᵥ A *ᵥ (y - X *ᵥ b) < (y - X *ᵥ z) ⬝ᵥ A *ᵥ (y - X *ᵥ z) :=
  gls_unique _ X y (precision_positive n hr) hx

def gaussianLog (v x : ℝ) := -Real.log (2 * Real.pi * v) / 2 - x^2 / (2 * v)

def stationaryLog (r v : ℝ) (e : Fin (n + 1) → ℝ) :=
  gaussianLog (v / (1 - r^2)) (e 0) +
    ∑ i : Fin n, gaussianLog v (e i.succ - r * e i.castSucc)

theorem stationary_likelihood {r v : ℝ} (hr : |r| < 1) (hv : 0 < v)
    (e : Fin (n + 1) → ℝ) :
    stationaryLog r v e = -((n : ℝ) + 1) / 2 * Real.log (2 * Real.pi * v) +
      Real.log (1 - r^2) / 2 - (e ⬝ᵥ precision n r *ᵥ e) / (2 * v) := by
  have h : 0 < 1 - r^2 := by
    obtain ⟨a, b⟩ := abs_lt.mp hr
    nlinarith
  rw [quadratic]
  unfold stationaryLog gaussianLog
  rw [← mul_div_assoc, Real.log_div (by positivity) h.ne', sum_sub_distrib, sum_const,
    card_univ, Fintype.card_fin, nsmul_eq_mul, ← Finset.sum_div]
  field_simp
  ring

theorem likelihood_ratio {r v : ℝ} (hr : |r| < 1) (hv : 0 < v)
    (a b : Fin (n + 1) → ℝ) :
    stationaryLog r v a - stationaryLog r v b =
      (b ⬝ᵥ precision n r *ᵥ b - a ⬝ᵥ precision n r *ᵥ a) / (2 * v) := by
  rw [stationary_likelihood hr hv, stationary_likelihood hr hv]
  ring

/-- Equal-tail inversion, including point masses and zero-trial laws.
For a count law use score k = k. -/
theorem equal_tail_failure {ι : Type*} (s : Finset ι) (w score : ι → ℝ)
    (hw : ∀ i, 0 ≤ w i) {α : ℝ} (ha : 0 ≤ α) :
    ∑ i ∈ s.filter (fun i => rank s w score i ≤ α / 2 ∨ rank s w (-score) i ≤ α / 2),
      w i ≤ α := by
  classical
  let l := s.filter (fun i => rank s w score i ≤ α / 2)
  let u := s.filter (fun i => rank s w (-score) i ≤ α / 2)
  have hl : ∑ i ∈ l, w i ≤ α / 2 := superuniform s w score hw (by linarith)
  have hu : ∑ i ∈ u, w i ≤ α / 2 := superuniform s w (-score) hw (by linarith)
  rw [filter_or]
  have hn : 0 ≤ ∑ i ∈ l ∩ u, w i := sum_nonneg (fun i _ => hw i)
  change ∑ i ∈ l ∪ u, w i ≤ α
  have hsum : (∑ i ∈ l ∪ u, w i) + ∑ i ∈ l ∩ u, w i =
      (∑ i ∈ l, w i) + ∑ i ∈ u, w i := sum_union_inter
  linarith

/-- Each assignment preserves group counts. Guesses contain no assignment input. -/
def admissibleAssignments {I G : Type*} [Fintype I] [DecidableEq G]
    (group : I → G) (counts : G → ℕ) :=
  {label : I → Bool // ∀ g, (univ.filter fun i => group i = g ∧ label i = true).card = counts g}

def blockRisk {I : Type*} [Fintype I] (guess : I → Option Bool) (label : I → Bool) (γ : ℝ) : ℝ :=
  (∑ i, match guess i with
    | none => γ
    | some b => if b = label i then (0 : ℝ) else 1) / (Fintype.card I : ℝ)

theorem grouped_permutation {I G : Type*} [Fintype I] [DecidableEq G]
    (group : I → G) (counts : G → ℕ) (guess : I → Option Bool) (γ : ℝ)
    (s : Finset (admissibleAssignments group counts)) {α : ℝ} (ha : 0 ≤ α) :
    let score := fun a : admissibleAssignments group counts => blockRisk guess a.val γ
    ((s.filter fun i => ((s.filter fun j => score j ≤ score i).card : ℝ) / s.card ≤ α).card : ℝ)
      / s.card ≤ α :=
  permutation s (fun a => blockRisk guess a.val γ) ha

/-- Conditional balance in test-function form. Observations may include an
independent seed. The mask restricts the test to the relevant stratum. -/
def balanced {Ω Y : Type*} [MeasurableSpace Ω] [MeasurableSpace Y] (μ : Measure Ω)
    (obs : Ω → Y) (sign mask : Ω → ℝ) :=
  ∀ f : Y → ℝ, Measurable f → (∀ y, |f y| ≤ 1) →
    ∫ ω, mask ω * (sign ω * f (obs ω)) ∂μ = 0

/-- For a guess in {-1,0,1} with 0 denoting abstention, wrong minus
half the coverage is -label * guess / 2. -/
theorem balanced_reference {Ω Y : Type*} [MeasurableSpace Ω] [MeasurableSpace Y]
    (μ : Measure Ω) (obs : Ω → Y) (sign mask : Ω → ℝ)
    (guess : Y → ℝ) (hm : Measurable guess) (hg : ∀ y, |guess y| ≤ 1)
    (h : balanced μ obs sign mask) :
    ∫ ω, mask ω * (-(sign ω * guess (obs ω)) / 2) ∂μ = 0 := by
  simp_rw [← mul_div_assoc, mul_neg]
  rw [integral_div, integral_neg, h guess hm hg]
  norm_num

theorem leakage_point (c w c₀ w₀ d : ℝ) (hc : c ≤ 1) (hw : 0 ≤ w)
    (hw₀ : w₀ ≤ c₀) (hc₀ : c₀ ≤ 1)
    (flag : d = 0 ∨ d = 1) (agree : d = 0 → c = c₀ ∧ w = w₀) :
    (1 - d) * (w - c / 2) - d / 2 ≤ w - c / 2 ∧
    (w₀ - c₀ / 2) - d ≤ w - c / 2 := by
  rcases flag with h | h
  · obtain ⟨rfl, rfl⟩ := agree h
    simp [h]
  · rw [h]
    constructor <;> linarith

theorem decision_identity (label guess : ℝ) (hl : label = -1 ∨ label = 1)
    (hg : guess = -1 ∨ guess = 0 ∨ guess = 1) :
    (if guess ≠ 0 ∧ guess ≠ label then (1 : ℝ) else 0) -
      (if guess ≠ 0 then (1 : ℝ) else 0) / 2 = -(label * guess) / 2 := by
  rcases hl with rfl | rfl <;> rcases hg with rfl | rfl | rfl <;> norm_num

theorem certification_error {Ω : Type*} [MeasurableSpace Ω]
    (μ : Measure Ω) [IsProbabilityMeasure μ] (c p γ r η α β δ : ℝ)
    (cu pu ru : Ω → ℝ) (hg : 1 / 2 ≤ γ) (hm : 0 < η) (null : bound γ c p ≤ r)
    (hc : μ.real {ω | cu ω < c} ≤ α) (hr : μ.real {ω | ru ω < r} ≤ β)
    (hp : μ.real {ω | pu ω < p} ≤ δ) :
    μ.real {ω | ru ω ≤ bound γ (cu ω) (pu ω) - η} ≤ α + β + δ := by
  have h : {ω | ru ω ≤ bound γ (cu ω) (pu ω) - η} ⊆
      {ω | cu ω < c} ∪ {ω | ru ω < r} ∪ {ω | pu ω < p} := by
    intro ω hw
    have contra := detectability hg hm null (show ru ω ≤ _ from hw)
    simp only [Set.mem_union, Set.mem_setOf_eq]
    by_contra! bad
    exact contra ⟨bad.1.1, bad.2, bad.1.2⟩
  apply (measureReal_mono h).trans
  apply (measureReal_union_le _ _).trans
  exact add_le_add ((measureReal_union_le _ _).trans (add_le_add hc hr)) hp

/-- One covered right or wrong decision per non-abstaining block,
for any reassignment of the labels. -/
theorem coverage_fixed {I : Type*} [Fintype I] (guess : I → Option Bool)
    (label : I → Bool) :
    (univ.filter fun i => guess i = some (label i)).card +
    (univ.filter fun i => guess i = some (!label i)).card =
    (univ.filter fun i => (guess i).isSome).card := by
  classical
  let a := univ.filter fun i => guess i = some (label i)
  let b := univ.filter fun i => guess i = some (!label i)
  have hd : Disjoint a b := by
    rw [disjoint_left]
    intro i ha hb
    have h := (mem_filter.mp ha).2.symm.trans (mem_filter.mp hb).2
    cases t : label i <;> simp [t] at h
  have he : a ∪ b = univ.filter fun i => (guess i).isSome := by
    ext i
    cases h : guess i with
    | none => simp [a, b, h]
    | some v => cases v <;> cases t : label i <;> simp [a, b, h, t]
  rw [← he, card_union_of_disjoint hd]

theorem audit_domination {Ω : Type*} [MeasurableSpace Ω] (μ : Measure Ω)
    (leak flag : Ω → ℝ) (hl : Integrable leak μ) (hf : Integrable flag μ)
    (h : ∀ᵐ ω ∂μ, leak ω ≤ flag ω) {p : ℝ} (cap : ∫ ω, flag ω ∂μ ≤ p) :
    ∫ ω, leak ω ∂μ ≤ p :=
  (integral_mono_ae hl hf h).trans cap

theorem zero_margin_failure :
    bound (3 / 4) 1 0 ≤ 1 / 2 ∧ (1 : ℝ) / 2 ≤ bound (3 / 4) 1 0 - 0 := by
  norm_num [bound]

/-- Correcting all wrong guesses of a fixed positive guess at full coverage
can attain zero coupling risk while violating the clean floor. -/
theorem full_coverage_separation :
    bound (3 / 4) 1 (1 / 2) = 0 ∧ bound (3 / 4) 1 ((1 / 2) / 2) = 1 / 4 := by
  norm_num [bound]

/-- With 64 negative flags, the binomial lower tail at 1/8 is already
below 0.05 / 2. An always-silent audit cannot justify that leak cap. -/
theorem silent_audit : (1 - (1 : ℝ) / 8)^64 < (1 / 20) / 2 := by norm_num

end
end QICNLean.Paper10
