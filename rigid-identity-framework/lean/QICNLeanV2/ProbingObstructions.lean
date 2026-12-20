import QICNLeanV2.MultivariableStopPassivity
import Mathlib.Algebra.BigOperators.Fin
import Mathlib.Algebra.BigOperators.Ring.Finset
import Mathlib.Algebra.Order.BigOperators.Group.Finset
import Mathlib.Analysis.InnerProductSpace.PiL2
import Mathlib.Analysis.Real.Sqrt
import Mathlib.Tactic.Abel
import Mathlib.Tactic.FieldSimp
import Mathlib.Tactic.FinCases
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.NormNum
import Mathlib.Tactic.Positivity
import Mathlib.Tactic.Ring
import Mathlib.Topology.MetricSpace.Basic

-- Mathlib requires its own license text. The QICN framework uses the MIT license.
set_option linter.style.header false in
/-!
Copyright (c) 2026 QICN-FRAMEWORK. All rights reserved.

# Probing on fibers and signed dictionaries

external_support_certified=false, external_holdout_used=false, human_review_signed=false
-/
namespace QICNLeanV2.ProbingObstructions

open StopPassivity MultivariableStopPassivity Finset
open scoped RealInnerProductSpace
noncomputable section

section Fibers
variable {X Y Z : Type*} [PseudoMetricSpace Z] {π : X → Y} {F : X → Z}
    {x₁ x₂ : X} {σ ε δ L c : ℝ}

theorem fiber_probe_minimax_lower (eq : π x₁ = π x₂) (sep : σ ≤ dist (F x₁) (F x₂))
    (g : Y → Z) (h₁ : dist (F x₁) (g (π x₁)) ≤ ε) (h₂ : dist (F x₂) (g (π x₂)) ≤ ε) :
    σ / 2 ≤ ε := by
  rw [eq] at h₁
  linarith [dist_triangle_right (F x₁) (F x₂) (g (π x₂))]

theorem fiber_quotient_coercivity_impossible [MetricSpace X] [PseudoMetricSpace Y]
    (eq : π x₁ = π x₂) (ne : x₁ ≠ x₂) :
    ¬ ∃ c : ℝ, 0 < c ∧ c * dist x₁ x₂ ≤ dist (π x₁) (π x₂) := by
  rintro ⟨a, ha, h⟩
  rw [eq, dist_self] at h
  exact (mul_pos ha (dist_pos.mpr ne)).not_ge h

theorem near_fiber_lipschitz_probe_lower [PseudoMetricSpace Y]
    (near : dist (π x₁) (π x₂) ≤ δ) (sep : σ ≤ dist (F x₁) (F x₂))
    (g : Y → Z) (hl : 0 ≤ L) (lip : ∀ a b, dist (g a) (g b) ≤ L * dist a b)
    (h₁ : dist (F x₁) (g (π x₁)) ≤ ε) (h₂ : dist (F x₂) (g (π x₂)) ≤ ε) :
    (σ - L * δ) / 2 ≤ ε := by
  linarith [lip (π x₁) (π x₂), mul_le_mul_of_nonneg_left near hl,
    dist_triangle (F x₁) (g (π x₁)) (g (π x₂)), dist_triangle_right (F x₁) (F x₂) (g (π x₂))]

theorem lipschitz_blowup_of_near_fiber [PseudoMetricSpace Y] (hd : 0 < δ)
    (near : dist (π x₁) (π x₂) ≤ δ) (sep : σ ≤ dist (F x₁) (F x₂))
    (g : Y → Z) (hl : 0 ≤ L) (lip : ∀ a b, dist (g a) (g b) ≤ L * dist a b)
    (h₁ : dist (F x₁) (g (π x₁)) ≤ ε) (h₂ : dist (F x₂) (g (π x₂)) ≤ ε) :
    (σ - 2 * ε) / δ ≤ L := by
  rw [div_le_iff₀ hd]
  linarith [near_fiber_lipschitz_probe_lower near sep g hl lip h₁ h₂]

theorem coercivity_latent_fiber_bound [PseudoMetricSpace X] (eq : π x₁ = π x₂)
    (hc : 0 < c) (sep : c * dist x₁ x₂ ≤ dist (F x₁) (F x₂)) (g : Y → Z)
    (h₁ : dist (F x₁) (g (π x₁)) ≤ ε) (h₂ : dist (F x₂) (g (π x₂)) ≤ ε) :
    dist x₁ x₂ ≤ 2 * ε / c := by
  rw [le_div_iff₀ hc, mul_comm]
  linarith [fiber_probe_minimax_lower eq sep g h₁ h₂]

theorem scalar_fiber_midpoint_attains {S : Set ℝ} {a b : ℝ} (ha : a ∈ S) (hb : b ∈ S)
    (h : ∀ s ∈ S, a ≤ s ∧ s ≤ b) :
    (∀ s ∈ S, |s - (a + b) / 2| ≤ (b - a) / 2) ∧
    |b - (a + b) / 2| = (b - a) / 2 ∧
    ∀ u, ∃ s ∈ S, (b - a) / 2 ≤ |s - u| := by
  refine ⟨?_, ?_, ?_⟩
  · intro s hs
    rw [abs_le]
    constructor <;> linarith [(h s hs).1, (h s hs).2]
  · rw [abs_of_nonneg (by linarith [(h a ha).2])]
    ring
  intro u
  by_cases hu : (a + b) / 2 ≤ u
  · exact ⟨a, ha, by linarith [neg_le_abs (a - u)]⟩
  · exact ⟨b, hb, by linarith [le_abs_self (b - u)]⟩

private theorem plane_sq (u : Plane) (a b : ℝ) :
    ‖u - pair a b‖ ^ 2 = (u 0 - a) ^ 2 + (u 1 - b) ^ 2 := by
  simp [EuclideanSpace.norm_sq_eq, Fin.sum_univ_two, pair, Real.norm_eq_abs]

private theorem pair_sq (x y a b : ℝ) :
    ‖pair x y - pair a b‖ ^ 2 = (x - a) ^ 2 + (y - b) ^ 2 := by
  rw [plane_sq]
  rfl

theorem ce_m2_1_jung_rational_triangle_obstruction :
    let z₁ := pair 0 0
    let z₂ := pair 2 0
    let z₃ := pair 1 (3 / 2)
    let cStar := pair 1 (5 / 12)
    ‖z₁ - z₂‖ = 2 ∧ ‖z₁ - z₃‖ ≤ 2 ∧ ‖z₂ - z₃‖ ≤ 2 ∧
    (∀ u : Plane, 13 / 36 * ‖u - z₁‖ ^ 2 + 13 / 36 * ‖u - z₂‖ ^ 2 +
      5 / 18 * ‖u - z₃‖ ^ 2 = ‖u - cStar‖ ^ 2 + (13 / 12) ^ 2) ∧
    (∀ u : Plane, 13 / 12 ≤ max ‖u - z₁‖ (max ‖u - z₂‖ ‖u - z₃‖)) ∧
    (1 : ℝ) < 13 / 12 ∧ ‖cStar - z₁‖ = 13 / 12 ∧
      ‖cStar - z₂‖ = 13 / 12 ∧ ‖cStar - z₃‖ = 13 / 12 := by
  intro z₁ z₂ z₃ cStar
  have he (u : Plane) : 13 / 36 * ‖u - z₁‖ ^ 2 + 13 / 36 * ‖u - z₂‖ ^ 2 +
      5 / 18 * ‖u - z₃‖ ^ 2 = ‖u - cStar‖ ^ 2 + (13 / 12) ^ 2 := by
    unfold z₁ z₂ z₃ cStar
    rw [plane_sq, plane_sq, plane_sq, plane_sq]
    ring
  have aux {a b : ℝ} (ha : 0 ≤ a) (hb : 0 ≤ b) (h : a ^ 2 = b ^ 2) : a = b :=
    le_antisymm (le_of_sq_le_sq h.le hb) (le_of_sq_le_sq h.ge ha)
  refine ⟨aux (norm_nonneg _) (by norm_num) ?_, le_of_sq_le_sq ?_ (by norm_num),
    le_of_sq_le_sq ?_ (by norm_num), he, ?_, by norm_num, aux (norm_nonneg _) (by norm_num) ?_,
    aux (norm_nonneg _) (by norm_num) ?_, aux (norm_nonneg _) (by norm_num) ?_⟩
  · norm_num [z₁, z₂, pair_sq]
  · norm_num [z₁, z₃, pair_sq]
  · norm_num [z₂, z₃, pair_sq]
  · intro u
    by_contra! h
    obtain ⟨h₁, h₂⟩ := max_lt_iff.mp h
    obtain ⟨h₂, h₃⟩ := max_lt_iff.mp h₂
    linarith [pow_lt_pow_left₀ h₁ (norm_nonneg _) (by decide : (2 : ℕ) ≠ 0),
      pow_lt_pow_left₀ h₂ (norm_nonneg _) (by decide : (2 : ℕ) ≠ 0),
      pow_lt_pow_left₀ h₃ (norm_nonneg _) (by decide : (2 : ℕ) ≠ 0), he u,
      sq_nonneg ‖u - cStar‖]
  · norm_num [cStar, z₁, pair_sq]
  · norm_num [cStar, z₂, pair_sq]
  · norm_num [cStar, z₃, pair_sq]

theorem finite_budget_metric_packing_obstruction {m n : ℕ} (small : m < n)
    (x : Fin n → X) (sep : ∀ i j, i ≠ j → σ ≤ dist (F (x i)) (F (x j)))
    (code : X → Fin m) (g : Fin m → Z) (h : ∀ i, dist (F (x i)) (g (code (x i))) ≤ ε) :
    σ / 2 ≤ ε := by
  obtain ⟨i, j, ne, eq⟩ := Fintype.exists_ne_map_eq_of_card_lt (fun i => code (x i))
    (by simpa using small)
  exact fiber_probe_minimax_lower (π := code) eq (sep i j ne) g (h i) (h j)

end Fibers

variable {H : Type*} [NormedAddCommGroup H] [InnerProductSpace ℝ H]

section Bayes
variable {Ω Y : Type*} [DecidableEq Y] {S : Finset Ω} {w : Ω → ℝ}

def fiberMass (S : Finset Ω) (w : Ω → ℝ) (y : Ω → Y) (b : Y) :=
  ∑ i ∈ S with y i = b, w i

def condExp (S : Finset Ω) (w : Ω → ℝ) (y : Ω → Y) (F : Ω → H) (b : Y) :=
  if fiberMass S w y b = 0 then 0 else
    (fiberMass S w y b)⁻¹ • ∑ i ∈ S with y i = b, w i • F i

private theorem centered (hw : ∀ i ∈ S, 0 ≤ w i) (y : Ω → Y) (F : Ω → H) (b : Y) :
    ∑ i ∈ S with y i = b, w i • (F i - condExp S w y F b) = 0 := by
  rw [sum_congr rfl (fun i _ => smul_sub (w i) (F i) (condExp S w y F b)),
    sum_sub_distrib, ← sum_smul, ← fiberMass, condExp]
  split
  · rename_i hz
    have hh := (sum_eq_zero_iff_of_nonneg
      (s := S.filter fun i => y i = b) (fun i hi => hw i (mem_filter.mp hi).1)).mp hz
    rw [smul_zero, sub_zero]
    exact sum_eq_zero fun i hi => by rw [hh i hi, zero_smul]
  · rename_i hn
    rw [smul_inv_smul₀ hn, sub_self]

theorem hilbert_l2_pythagorean_probe_decomposition (hw : ∀ i ∈ S, 0 ≤ w i)
    (y : Ω → Y) (F : Ω → H) (g : Y → H) :
    let u := condExp S w y F
    ∑ i ∈ S, w i * ‖F i - g (y i)‖ ^ 2 =
      (∑ i ∈ S, w i * ‖F i - u (y i)‖ ^ 2) + ∑ i ∈ S, w i * ‖u (y i) - g (y i)‖ ^ 2 := by
  intro u
  have hz : ∑ i ∈ S, w i * ⟪F i - u (y i), u (y i) - g (y i)⟫ = 0 := by
    rw [← sum_fiberwise_of_maps_to (g := y) (t := S.image y) (fun i hi => mem_image_of_mem y hi)]
    apply sum_eq_zero
    intro b _
    have he := congrArg (fun v => ⟪v, u b - g b⟫) (centered hw y F b)
    rw [sum_inner, inner_zero_left] at he
    refine Eq.trans (sum_congr rfl ?_) he
    intro i hi
    rw [(mem_filter.mp hi).2, real_inner_smul_left]
  rw [← sum_add_distrib, ← sub_eq_zero, ← sum_sub_distrib, ← mul_zero (2 : ℝ), ← hz, mul_sum]
  apply sum_congr rfl
  intro i _
  have he := norm_add_sq_real (F i - u (y i)) (u (y i) - g (y i))
  rw [sub_add_sub_cancel] at he
  rw [he]
  ring

theorem hilbert_l2_bayes_probing_lower_bound (hw : ∀ i ∈ S, 0 ≤ w i)
    (y : Ω → Y) (F : Ω → H) (g : Y → H) :
    ∑ i ∈ S, w i * ‖F i - condExp S w y F (y i)‖ ^ 2 ≤
      ∑ i ∈ S, w i * ‖F i - g (y i)‖ ^ 2 := by
  have h := hilbert_l2_pythagorean_probe_decomposition hw y F g
  dsimp only at h
  exact (le_add_of_nonneg_right
    (sum_nonneg fun i hi => mul_nonneg (hw i hi) (sq_nonneg _))).trans_eq h.symm

theorem linear_probe_excess_over_bayes [AddCommGroup Y] [Module ℝ Y]
    (hw : ∀ i ∈ S, 0 ≤ w i) (y : Ω → Y) (F : Ω → H) (P : Y →ₗ[ℝ] H) :
    let u := condExp S w y F
    (∑ i ∈ S, w i * ‖F i - P (y i)‖ ^ 2) - (∑ i ∈ S, w i * ‖F i - u (y i)‖ ^ 2) =
      ∑ i ∈ S, w i * ‖u (y i) - P (y i)‖ ^ 2 := by
  intro u
  have h := hilbert_l2_pythagorean_probe_decomposition hw y F P
  dsimp only at h
  rw [h, add_sub_cancel_left]

omit [DecidableEq Y] in
theorem bayes_binary_classification_floor (B : Finset Y) (p q : Y → ℝ)
    (hp : ∀ b ∈ B, 0 ≤ p b) :
    let risk := fun h : Y → Bool => ∑ b ∈ B, p b * (if h b then 1 - q b else q b)
    let floor := ∑ b ∈ B, p b * min (q b) (1 - q b)
    (∀ h, floor ≤ risk h) ∧ risk (fun b => decide (1 / 2 ≤ q b)) = floor := by
  intro risk floor
  constructor
  · intro h
    apply sum_le_sum
    intro b hb
    apply mul_le_mul_of_nonneg_left _ (hp b hb)
    split
    · exact min_le_right _ _
    · exact min_le_left _ _
  apply sum_congr rfl
  intro b _
  by_cases h : 1 / 2 ≤ q b
  · simp only [decide_eq_true_eq, h, if_true, min_eq_right (show 1 - q b ≤ q b by linarith)]
  · simp only [decide_eq_true_eq, h, if_false, min_eq_left (show q b ≤ 1 - q b by linarith)]

end Bayes

theorem affine_probe_convex_hull_obstruction {E : Type*} [AddCommGroup E] [Module ℝ E]
    {x₀ x₁ x₂ : E} {t Δ : ℝ} (ht : t ∈ Set.Icc (0 : ℝ) 1)
    (hx : x₀ = t • x₁ + (1 - t) • x₂) (f : E → ℝ)
    (gap : Δ ≤ |f x₀ - (t * f x₁ + (1 - t) * f x₂)|) (L : E →ₗ[ℝ] ℝ) (c : ℝ) :
    let err x := |f x - (L x + c)|
    Δ / 2 ≤ max (err x₀) (max (err x₁) (err x₂)) := by
  intro err
  let e := max (err x₀) (max (err x₁) (err x₂))
  have bound (x) (h : err x ≤ e) := abs_le.mp h
  have h₀ := bound x₀ (le_max_left _ _)
  have h₁ := bound x₁ ((le_max_left _ _).trans (le_max_right _ _))
  have h₂ := bound x₂ ((le_max_right _ _).trans (le_max_right _ _))
  have hl : L x₀ = t * L x₁ + (1 - t) * L x₂ := by
    rw [hx, map_add, map_smul, map_smul, smul_eq_mul, smul_eq_mul]
  suffices Δ ≤ 2 * e by change Δ / 2 ≤ e; linarith
  refine gap.trans (abs_le.mpr ?_)
  have hu := sub_nonneg.mpr ht.2
  constructor <;> linarith only [hl, h₀.1, h₀.2, mul_le_mul_of_nonneg_left h₁.1 ht.1,
    mul_le_mul_of_nonneg_left h₁.2 ht.1, mul_le_mul_of_nonneg_left h₂.1 hu,
    mul_le_mul_of_nonneg_left h₂.2 hu]

theorem whitebox_stop_energy_affine_probe_obstruction {ι : Type*} (I : Finset ι)
    (α m : ι → ℝ) (L : (ι → ℝ) →ₗ[ℝ] ℝ) (c : ℝ) :
    let err x := |bankEnergy I α x - (L x + c)|
    bankEnergy I α m / 2 ≤ max (err 0) (max (err m) (err (-m))) := by
  apply affine_probe_convex_hull_obstruction (t := 1 / 2) (by constructor <;> norm_num)
  · rw [show (1 : ℝ) - 1 / 2 = 1 / 2 by norm_num, smul_neg, add_neg_cancel]
  · have he : bankEnergy I α (-m) = bankEnergy I α m := by
      simp [bankEnergy, storage]
    have hz : bankEnergy I α 0 = 0 := by simp [bankEnergy, storage]
    rw [he, hz]
    exact (le_of_eq (by ring : bankEnergy I α m =
      -(0 - (1 / 2 * bankEnergy I α m + (1 - 1 / 2) * bankEnergy I α m)))).trans
        (neg_le_abs _)

/-! ## A finite orthogonal construction for signed dictionaries -/

abbrev Rd (d : ℕ) := EuclideanSpace ℝ (Fin d)

def orthoListProj (l : List H) (x : H) := (l.map fun u => ⟪x, u⟫ • u).sum

def IsOrthonormalList : List H → Prop
  | [] => True
  | u :: l => ‖u‖ = 1 ∧ (∀ v ∈ l, ⟪u, v⟫ = 0) ∧ IsOrthonormalList l

def gramSchmidtList : List H → List H
  | [] => []
  | v :: l =>
    let b := gramSchmidtList l
    let r := v - orthoListProj b v
    if ‖r‖ = 0 then b else (‖r‖⁻¹ • r) :: b

variable {l : List H} {u x : H}

private theorem orthoListProj_cons (u : H) (l : List H) (x : H) :
    orthoListProj (u :: l) x = ⟪x, u⟫ • u + orthoListProj l x := by
  simp [orthoListProj]

private theorem ortho_proj (h : ∀ v ∈ l, ⟪u, v⟫ = 0) (x : H) :
    ⟪u, orthoListProj l x⟫ = 0 := by
  induction l with
  | nil => simp [orthoListProj]
  | cons a l ih =>
    rw [orthoListProj_cons, inner_add_right, real_inner_smul_right, h a List.mem_cons_self,
      ih (fun v hv => h v (List.mem_cons_of_mem _ hv)), mul_zero, zero_add]

private theorem residual (h : IsOrthonormalList l) (x : H) :
    ∀ v ∈ l, ⟪x - orthoListProj l x, v⟫ = 0 := by
  induction l with
  | nil => simp
  | cons a l ih =>
    obtain ⟨ha, ho, hl⟩ := h
    intro v hv
    rw [orthoListProj_cons, inner_sub_left, inner_add_left, real_inner_smul_left]
    rcases List.mem_cons.mp hv with rfl | hv
    · rw [real_inner_self_eq_norm_sq, ha, real_inner_comm v (orthoListProj l x), ortho_proj ho]
      ring
    · have ht := ih hl v hv
      rw [inner_sub_left] at ht
      rw [ho v hv, mul_zero, zero_add, ht]

private theorem basis_ok (l : List H) :
    IsOrthonormalList (gramSchmidtList l) ∧ (gramSchmidtList l).length ≤ l.length := by
  induction l with
  | nil => exact ⟨trivial, le_rfl⟩
  | cons v l ih =>
    rw [gramSchmidtList, List.length_cons]
    split
    · exact ⟨ih.1, ih.2.trans (Nat.le_succ _)⟩
    · rename_i hn
      refine ⟨⟨?_, ?_, ih.1⟩, Nat.succ_le_succ ih.2⟩
      · rw [norm_smul, Real.norm_eq_abs, abs_of_nonneg (by positivity), inv_mul_cancel₀ hn]
      intro a ha
      rw [real_inner_smul_left, residual ih.1 v a ha, mul_zero]

private theorem basis_span (h : ∀ v ∈ gramSchmidtList l, ⟪x, v⟫ = 0) :
    ∀ v ∈ l, ⟪x, v⟫ = 0 := by
  induction l with
  | nil => simp
  | cons a l ih =>
    let b := gramSchmidtList l
    let r := a - orthoListProj b a
    have aux : (∀ v ∈ b, ⟪x, v⟫ = 0) ∧ ⟪x, r⟫ = 0 := by
      change ∀ v ∈ (if ‖r‖ = 0 then b else (‖r‖⁻¹ • r) :: b), ⟪x, v⟫ = 0 at h
      split at h
      · rename_i hz
        exact ⟨h, by rw [norm_eq_zero.mp hz, inner_zero_right]⟩
      · rename_i hn
        have he := h _ List.mem_cons_self
        rw [real_inner_smul_right] at he
        exact ⟨fun v hv => h v (List.mem_cons_of_mem _ hv),
          (mul_eq_zero.mp he).resolve_left (inv_ne_zero hn)⟩
    intro v hv
    rcases List.mem_cons.mp hv with rfl | hv
    · have he := aux.2
      unfold r at he
      rwa [inner_sub_right, ortho_proj aux.1, sub_zero] at he
    exact ih aux.1 v hv

variable {N k : ℕ}

private theorem trace_bound {l : List (Rd N)} (h : IsOrthonormalList l) :
    ∑ j : Fin N, ⟪EuclideanSpace.single j 1, orthoListProj l (EuclideanSpace.single j 1)⟫ =
      (l.length : ℝ) := by
  induction l with
  | nil => simp [orthoListProj]
  | cons a l ih =>
    obtain ⟨ha, _, hl⟩ := h
    have hsq : ∑ j : Fin N, ⟪EuclideanSpace.single j 1, a⟫ ^ 2 = 1 := by
      have he := EuclideanSpace.norm_sq_eq a
      rw [ha] at he
      simpa [EuclideanSpace.inner_single_left, Real.norm_eq_abs] using he.symm
    simp only [orthoListProj_cons, inner_add_right, real_inner_smul_right, ← sq, sum_add_distrib,
      hsq, ih hl, List.length_cons, Nat.cast_add, Nat.cast_one, add_comm]

private theorem expand (x : Rd k) :
    x = ∑ j : Fin k, x j • EuclideanSpace.single j (1 : ℝ) := by
  apply PiLp.ext
  intro j
  rw [← PiLp.proj_apply (𝕜 := ℝ), ← PiLp.proj_apply (𝕜 := ℝ), map_sum]
  simp [PiLp.proj_apply]

theorem linear_probe_superposition_sum_floor (A : Rd N →ₗ[ℝ] Rd k) (P : Rd k →ₗ[ℝ] Rd N) :
    let e := fun j : Fin N => EuclideanSpace.single j (1 : ℝ)
    (N : ℝ) - (k : ℝ) ≤ ∑ j : Fin N, ‖e j - P (A (e j))‖ ^ 2 := by
  intro e
  let l := (univ : Finset (Fin k)).toList.map fun i => P (EuclideanSpace.single i 1)
  let b := gramSchmidtList l
  obtain ⟨hb, hlen⟩ := basis_ok l
  have hc : (b.length : ℝ) ≤ k := by
    have hk : l.length = k := by simp [l]
    exact_mod_cast hlen.trans_eq hk
  have step (j : Fin N) : 1 - ⟪e j, orthoListProj b (e j)⟫ ≤ ‖e j - P (A (e j))‖ ^ 2 := by
    let p := orthoListProj b (e j)
    let r := e j - p
    have h : ∀ v ∈ b, ⟪r, v⟫ = 0 := residual hb _
    have hp : ⟪r, p⟫ = 0 := ortho_proj h _
    have ho (x : Rd k) : ⟪r, P x⟫ = 0 := by
      rw [expand x, map_sum, inner_sum]
      apply sum_eq_zero
      intro i _
      have hi : P (EuclideanSpace.single i 1) ∈ l :=
        List.mem_map.mpr ⟨i, mem_toList.mpr (mem_univ _), rfl⟩
      rw [map_smul, real_inner_smul_right, basis_span h _ hi, mul_zero]
    have hn : ‖e j‖ = 1 := by simp [e]
    have he : ‖e j - P (A (e j))‖ ^ 2 = ‖r + (p - P (A (e j)))‖ ^ 2 := by
      rw [show r + (p - P (A (e j))) = e j - P (A (e j)) from sub_add_sub_cancel _ _ _]
    rw [he, norm_add_sq_real, inner_sub_right, hp, ho]
    change 1 - ⟪e j, p⟫ ≤ ‖e j - p‖ ^ 2 + _ + _
    rw [norm_sub_sq_real, hn]
    change ⟪e j - p, p⟫ = 0 at hp
    rw [inner_sub_left, real_inner_self_eq_norm_sq] at hp
    linarith [sq_nonneg ‖p - P (A (e j))‖]
  refine le_trans ?_ (sum_le_sum (s := univ) fun j _ => step j)
  unfold e
  rw [sum_sub_distrib, trace_bound hb]
  simpa using sub_le_sub_left hc (N : ℝ)

theorem affine_probe_superposition_mse_floor (hN : 0 < N)
    (A : Rd N →ₗ[ℝ] Rd k) (P : Rd k →ₗ[ℝ] Rd N) (b : Rd N) :
    let e := fun j : Fin N => EuclideanSpace.single j (1 : ℝ)
    1 - (k : ℝ) / N ≤
      (∑ j, (‖e j - (P (A (e j)) + b)‖ ^ 2 + ‖-e j - (P (A (-e j)) + b)‖ ^ 2)) /
        (2 * N) := by
  intro e
  have hn : (0 : ℝ) < N := by exact_mod_cast hN
  apply (le_div_iff₀ (by positivity)).mpr
  calc
    _ = 2 * ((N : ℝ) - k) := by field_simp
    _ ≤ 2 * ∑ j, ‖e j - P (A (e j))‖ ^ 2 :=
      mul_le_mul_of_nonneg_left (linear_probe_superposition_sum_floor A P) (by norm_num)
    _ ≤ _ := by
      rw [mul_sum]
      apply sum_le_sum
      intro j _
      rw [map_neg, map_neg, show -e j - (-P (A (e j)) + b) =
        -(e j - P (A (e j)) + b) by abel, norm_neg, sub_add_eq_sub_sub,
        norm_sub_sq_real (e j - P (A (e j))) b, norm_add_sq_real]
      linarith [sq_nonneg ‖b‖]

theorem affine_probe_superposition_worst_case_floor (hN : 0 < N)
    (A : Rd N →ₗ[ℝ] Rd k) (P : Rd k →ₗ[ℝ] Rd N) (b : Rd N) (ε : ℝ)
    (h : ∀ j : Fin N, let u := EuclideanSpace.single j (1 : ℝ)
      ‖u - (P (A u) + b)‖ ≤ ε ∧ ‖-u - (P (A (-u)) + b)‖ ≤ ε) :
    Real.sqrt (1 - (k : ℝ) / N) ≤ ε := by
  refine Real.sqrt_le_iff.mpr ⟨(norm_nonneg _).trans (h ⟨0, hN⟩).1, ?_⟩
  refine (affine_probe_superposition_mse_floor hN A P b).trans ?_
  apply (div_le_iff₀ (by positivity)).mpr
  calc
    _ ≤ ∑ _ : Fin N, (ε ^ 2 + ε ^ 2) := sum_le_sum fun j _ =>
      add_le_add (pow_le_pow_left₀ (norm_nonneg _) (h j).1 _)
        (pow_le_pow_left₀ (norm_nonneg _) (h j).2 _)
    _ = _ := by rw [sum_const, card_univ, Fintype.card_fin, nsmul_eq_mul]; ring

theorem ce_m2_2_superposition_R2_R3_witness :
    ∃ A : Rd 3 →ₗ[ℝ] Rd 2,
      (∀ x, A x = pair (x 0 + x 2) (x 1 + x 2)) ∧
      (∃ g : Rd 2 → Rd 3, ∀ j : Fin 3, let u := EuclideanSpace.single j (1 : ℝ)
        g (A u) = u ∧ g (A (-u)) = -u) ∧
      ∀ (P : Rd 2 →ₗ[ℝ] Rd 3) (b : Rd 3) (ε : ℝ),
        (∀ j : Fin 3, let u := EuclideanSpace.single j (1 : ℝ)
          ‖u - (P (A u) + b)‖ ≤ ε ∧ ‖-u - (P (A (-u)) + b)‖ ≤ ε) →
          Real.sqrt (1 / 3) ≤ ε := by
  let A : Rd 3 →ₗ[ℝ] Rd 2 :=
    { toFun := fun x => pair (x 0 + x 2) (x 1 + x 2)
      map_add' := by
        intro x y
        apply PiLp.ext
        intro i
        fin_cases i <;> norm_num [pair] <;> ring
      map_smul' := by
        intro t x
        apply PiLp.ext
        intro i
        fin_cases i <;> simp [pair, mul_add] }
  refine ⟨A, fun _ => rfl, ?_, ?_⟩
  · let g (y : Rd 2) : Rd 3 :=
      if y 0 = 0 then EuclideanSpace.single 1 (y 1)
      else if y 1 = 0 then EuclideanSpace.single 0 (y 0)
      else EuclideanSpace.single 2 (y 0)
    refine ⟨g, ?_⟩
    intro j
    have hneg (i : Fin 3) : EuclideanSpace.single i (-1 : ℝ) =
        -EuclideanSpace.single i (1 : ℝ) := PiLp.single_neg 2 i
    fin_cases j <;> norm_num [g, A, pair, PiLp.single_apply, Fin.ext_iff, hneg]
    rfl
  intro P b ε h
  convert affine_probe_superposition_worst_case_floor (by decide) A P b ε h using 2
  norm_num

end
end QICNLeanV2.ProbingObstructions
