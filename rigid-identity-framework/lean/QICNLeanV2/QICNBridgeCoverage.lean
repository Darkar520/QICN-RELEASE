import QICNLeanV2.InfimumCoverage
import QICNLeanV2.ProbingObstructions

-- The Mathlib header linter requires its own Apache notice. Keep the project license.
set_option linter.style.header false in
/-!
Copyright (c) 2026 QICN-FRAMEWORK. All rights reserved.

# Panel transport for decisions, thickened fibres and positive-deformation ratios
-/
namespace QICNLeanV2.QICNBridgeCoverage
open InfimumCoverage Finset
open scoped ENNReal
noncomputable section

variable {ι X : Type*} [Fintype ι] [Nonempty ι] [PseudoMetricSpace X]
  {A : Set X} {P : Finset X} {ε : ℝ}

def affineScore (w : ι → ℝ) (b : ℝ) (x : ι → ℝ) := (∑ i, w i * x i) + b

def weightLinf (w : ι → ℝ) := univ.sup' univ_nonempty fun i => |w i|

theorem affineScore_sharp_lipschitz (w : ι → ℝ) (b : ℝ) :
    (∀ x y, |affineScore w b x - affineScore w b y| ≤
      weightLinf w * ∑ i, |x i - y i|) ∧
    ∃ x y, (∑ i, |x i - y i|) = 1 ∧ |affineScore w b x - affineScore w b y| = weightLinf w := by
  classical
  constructor
  · intro x y
    unfold affineScore weightLinf
    rw [add_sub_add_right_eq_sub, ← sum_sub_distrib, mul_sum]
    refine (abs_sum_le_sum_abs ..).trans (sum_le_sum ?_)
    intro i hi
    rw [← mul_sub, abs_mul]
    exact mul_le_mul_of_nonneg_right (le_sup' (fun i => |w i|) hi) (abs_nonneg _)
  · obtain ⟨i, _, hi⟩ := exists_mem_eq_sup' univ_nonempty fun j => |w j|
    refine ⟨fun j => if j = i then 1 else 0, fun _ => 0, ?_⟩
    simp [affineScore, weightLinf, hi, abs_ite]

theorem h4_compact_unsigned_margin_elevation (w : ι → ℝ) (b : ℝ) (v : X → ι → ℝ)
    {m r : ℝ} (hc : IsEpsCover A P ε)
    (h : ∀ p ∈ P, m ≤ |affineScore w b (v p)|)
    (hv : ∀ x ∈ A, ∀ p ∈ P, dist x p ≤ ε → ∑ i, |v x i - v p i| ≤ r) :
    ∀ x ∈ A, m - weightLinf w * r ≤ |affineScore w b (v x)| := by
  intro x hx
  obtain ⟨p, hp, hd⟩ := hc x hx
  have hw : 0 ≤ weightLinf w := by
    obtain ⟨i, _, hi⟩ := exists_mem_eq_sup' univ_nonempty fun j => |w j|
    unfold weightLinf
    rw [hi]
    exact abs_nonneg _
  have he := ((affineScore_sharp_lipschitz w b).1 (v x) (v p)).trans
    (mul_le_mul_of_nonneg_left (hv x hx p hp hd) hw)
  linarith [h p hp, abs_sub_abs_le_abs_sub (affineScore w b (v p)) (affineScore w b (v x)),
    abs_sub_comm (affineScore w b (v p)) (affineScore w b (v x))]

theorem h4_compact_decision_invariance (w : ι → ℝ) (b : ℝ) (x y : ι → ℝ)
    (gap : weightLinf w * ∑ i, |x i - y i| < |affineScore w b x|) :
    0 < affineScore w b x ↔ 0 < affineScore w b y := by
  have h := abs_lt.mp (((affineScore_sharp_lipschitz w b).1 x y).trans_lt gap)
  rcases le_total 0 (affineScore w b x) with hx | hx
  · rw [abs_of_nonneg hx] at h
    constructor <;> intro <;> linarith
  · rw [abs_of_nonpos hx] at h
    constructor <;> intro <;> linarith

theorem ce7_h3_off_panel_label_flip :
    ∃ v : ℝ → ℝ, ∃ label : ℝ → Prop,
      (∀ p ∈ ({0, 1} : Finset ℝ), label p ↔ 0 < v p) ∧
      v 0 = v (1/2) ∧ label 0 ∧ ¬ label (1/2) := by
  refine ⟨fun _ => 1, fun x => x ≠ 1/2, ?_, rfl, by norm_num, by simp⟩
  simp only [mem_insert, mem_singleton]
  rintro _ (rfl | rfl) <;> norm_num

theorem h2_compact_thickened_fiber_bound {Y Z : Type*} [PseudoMetricSpace Y]
    [PseudoMetricSpace Z] (π : X → Y) (F : X → Z) {Lπ K D : ℝ}
    (hLπ : 0 ≤ Lπ) (hK : 0 ≤ K) (hc : IsEpsCover A P ε)
    (hp : ∀ x ∈ A, ∀ p ∈ P, dist (π x) (π p) ≤ Lπ * dist x p)
    (hf : ∀ x ∈ A, ∀ p ∈ P, dist (F x) (F p) ≤ K * dist x p)
    (hd : ∀ p ∈ P, ∀ q ∈ P, dist (π p) (π q) ≤ 2 * Lπ * ε → dist (F p) (F q) ≤ D)
    {x y : X} (hx : x ∈ A) (hy : y ∈ A) (eq : π x = π y) :
    dist (F x) (F y) ≤ D + 2 * K * ε := by
  obtain ⟨p, h₁, e₁⟩ := hc x hx
  obtain ⟨q, h₂, e₂⟩ := hc y hy
  have u := (hp x hx p h₁).trans (mul_le_mul_of_nonneg_left e₁ hLπ)
  rw [eq, dist_comm] at u
  have v := (hp y hy q h₂).trans (mul_le_mul_of_nonneg_left e₂ hLπ)
  have t := hd p h₁ q h₂ (by linarith [dist_triangle (π p) (π y) (π q)])
  linarith [dist_triangle (F x) (F p) (F y), dist_triangle (F p) (F q) (F y),
    dist_comm (F q) (F y), (hf x hx p h₁).trans (mul_le_mul_of_nonneg_left e₁ hK),
    (hf y hy q h₂).trans (mul_le_mul_of_nonneg_left e₂ hK)]

theorem ce6_exact_empirical_fiber_fails :
    let π := fun x : ℝ => |x|
    Set.InjOn π ({-1, 1/2} : Set ℝ) ∧ π (-1) = π 1 ∧ dist (-1 : ℝ) 1 = 2 := by
  refine ⟨?_, by norm_num, by norm_num [Real.dist_eq]⟩
  simp only [Set.InjOn, Set.mem_insert_iff, Set.mem_singleton_iff]
  rintro _ (rfl | rfl) _ (rfl | rfl) <;> norm_num

/-- Positive witnesses only. The empty infimum is infinite. -/
def sectorMassReal (A : Set X) (cost damage : X → ℝ) : ℝ≥0∞ :=
  ⨅ x ∈ A, ⨅ (_ : 0 < damage x), ENNReal.ofReal (cost x) / ENNReal.ofReal (damage x)

def panelFractionalLower (P : Finset X) (cost damage : X → ℝ) (a b : ℝ) : ℝ≥0∞ :=
  ⨅ p ∈ P, ENNReal.ofReal (cost p - a) / ENNReal.ofReal (damage p + b)

theorem m_omega_direct_fractional_lower_bound (hc : IsEpsCover A P ε)
    {cost damage : X → ℝ} {a b : ℝ}
    (transport : ∀ x ∈ A, ∀ p ∈ P, dist x p ≤ ε →
      cost p - a ≤ cost x ∧ damage x ≤ damage p + b) :
    panelFractionalLower P cost damage a b ≤ sectorMassReal A cost damage := by
  refine le_iInf fun x => le_iInf fun hx => le_iInf fun _ => ?_
  obtain ⟨p, hp, hd⟩ := hc x hx
  obtain ⟨h₁, h₂⟩ := transport x hx p hp hd
  exact iInf_le_of_le p (iInf_le_of_le hp
    (ENNReal.div_le_div (ENNReal.ofReal_le_ofReal h₁) (ENNReal.ofReal_le_ofReal h₂)))

theorem m_omega_direct_fractional_sharp :
    let cost := fun x : ℝ => 3 - x
    let damage := fun x : ℝ => 1 + x
    panelFractionalLower {0} cost damage 1 1 = sectorMassReal (Set.Icc 0 1) cost damage ∧
    sectorMassReal (Set.Icc 0 1) cost damage = 1 := by
  intro cost damage
  have h : panelFractionalLower {0} cost damage 1 1 = 1 := by
    norm_num [panelFractionalLower, cost, damage, ENNReal.div_self]
  rw [h, eq_comm, and_self]
  apply le_antisymm
  · refine iInf_le_of_le 1 (iInf_le_of_le (by norm_num : (1 : ℝ) ∈ Set.Icc 0 1)
      (iInf_le_of_le (by norm_num [damage] : 0 < damage 1) ?_))
    norm_num [cost, damage, ENNReal.div_self]
  · rw [← h]
    apply m_omega_direct_fractional_lower_bound (ε := 1)
    · intro x hx
      exact ⟨0, by simp, by rw [Real.dist_eq, sub_zero, abs_of_nonneg hx.1]; exact hx.2⟩
    intro x hx p hp _
    rw [mem_singleton.mp hp]
    dsimp [cost, damage]
    constructor <;> linarith [hx.2]

omit [PseudoMetricSpace X] in
theorem m_omega_truncated_collar_split (A : Set X) (cost damage : X → ℝ) (t : ℝ) :
    sectorMassReal A cost damage =
      min (sectorMassReal {x ∈ A | damage x < t} cost damage)
          (sectorMassReal {x ∈ A | t ≤ damage x} cost damage) := by
  apply le_antisymm
  · apply le_min <;> refine le_iInf fun x => le_iInf fun hx => le_iInf fun h =>
      iInf_le_of_le x (iInf_le_of_le hx.1 (iInf_le_of_le h le_rfl))
  refine le_iInf fun x => le_iInf fun hx => le_iInf fun h => ?_
  rcases lt_or_ge (damage x) t with hh | hh
  · exact min_le_of_left_le (iInf_le_of_le x
      (iInf_le_of_le (show x ∈ {x ∈ A | damage x < t} from ⟨hx, hh⟩) (iInf_le_of_le h le_rfl)))
  exact min_le_of_right_le (iInf_le_of_le x
    (iInf_le_of_le (show x ∈ {x ∈ A | t ≤ damage x} from ⟨hx, hh⟩) (iInf_le_of_le h le_rfl)))

theorem ce4_m_omega_ccr_uncertifiable_from_finite_panel (P : Finset ℝ) (hP : P.Nonempty) :
    ∃ d : ℝ → ℝ, Continuous d ∧ (∀ p ∈ P, d p = 0) ∧
      sectorMassReal (↑P) (fun _ => 1) d = ∞ ∧ sectorMassReal Set.univ (fun _ => 1) d < ∞ := by
  let d := fun x => max 0 (x - P.max' hP)
  have hz : ∀ p ∈ P, d p = 0 := fun p hp => max_eq_left (sub_nonpos.mpr (le_max' P p hp))
  refine ⟨d, continuous_const.max (continuous_id.sub continuous_const), hz, ?_, ?_⟩
  · apply top_unique
    refine le_iInf fun p => le_iInf fun hp => le_iInf fun hd => ?_
    exact absurd (hz p hp) hd.ne'
  · have hh : 0 < d (P.max' hP + 1) := by norm_num [d]
    refine lt_of_le_of_lt (iInf_le_of_le _ (iInf_le_of_le (Set.mem_univ _)
      (iInf_le_of_le hh le_rfl))) ?_
    norm_num [d]

theorem ce4_m_omega_zero_collar_evasion :
    sectorMassReal (Set.Icc (0 : ℝ) 1) (fun x => x^2) id = 0 ∧
    sectorMassReal (Set.Icc (1/2 : ℝ) 1) (fun x => x^2) id ≥ ENNReal.ofReal (1/2) := by
  have ratio : ∀ x : ℝ, 0 < x → ENNReal.ofReal (x^2) / ENNReal.ofReal x = ENNReal.ofReal x := by
    intro x hx
    rw [← ENNReal.ofReal_div_of_pos hx, sq, mul_div_cancel_right₀ _ hx.ne']
  constructor
  · apply le_antisymm _ bot_le
    apply ENNReal.le_of_forall_pos_le_add
    intro ε hε _
    rw [show (⊥ : ℝ≥0∞) = 0 from rfl, zero_add]
    let x := min (ε : ℝ) 1
    have hx : 0 < x := lt_min (by exact_mod_cast hε) zero_lt_one
    refine iInf_le_of_le x (iInf_le_of_le (show x ∈ Set.Icc (0 : ℝ) 1 from
      ⟨hx.le, min_le_right _ _⟩) (iInf_le_of_le hx ?_))
    rw [id_eq, ratio x hx, ← ENNReal.ofReal_coe_nnreal]
    exact ENNReal.ofReal_le_ofReal (min_le_left _ _)
  · refine le_iInf fun x => le_iInf fun hx => le_iInf fun h => ?_
    rw [id_eq, ratio x h]
    exact ENNReal.ofReal_le_ofReal hx.1

end
end QICNLeanV2.QICNBridgeCoverage
