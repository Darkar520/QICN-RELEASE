import Mathlib.Analysis.SpecificLimits.Basic
import Mathlib.Tactic.Linarith

/-! Paper III. Detected pairs, recorded margins and deterministic noise radii.
BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false
-/
namespace QICNLean.Paper3
open Set Filter
open scoped Topology
noncomputable section
variable {Z E : Type*} [MetricSpace Z] [MetricSpace E]

def detects (F : Z → E) (W : Set (Z × Z)) (C : ℝ) :=
  0 < C ∧ ∀ p ∈ W, C * dist p.1 p.2 ≤ dist (F p.1) (F p.2)

def nullFibre (F : Z → E) (e : E) := {x | F x = e}

theorem c3_interval :
    Continuous (id : Icc (0 : ℝ) 1 → Icc (0 : ℝ) 1) ∧
    detects (id : Icc (0 : ℝ) 1 → Icc (0 : ℝ) 1) univ 1 :=
  ⟨continuous_id, zero_lt_one, fun p _ => by simp⟩

omit [MetricSpace Z] in
theorem bridge (F : Z → E) (z : Z) (e : E) (hz : dist (F z) e = 0) :
    F z = e := dist_eq_zero.mp hz

variable {F : Z → E} {x y : Z} {C ε : ℝ} {W : Set (Z × Z)}

omit [MetricSpace Z] in
theorem separation (pos : 0 < C) (gap : 0 < ε)
    (lower : C * ε ≤ dist (F x) (F y)) (e : E) :
    ¬ (F x = e ∧ F y = e) ∧ C * ε / 2 ≤ max (dist (F x) e) (dist (F y) e) := by
  have p := mul_pos pos gap
  have h := dist_triangle_right (F x) (F y) e
  constructor
  · rintro ⟨h₀,h₁⟩
    rw [h₀,h₁,dist_self] at lower
    exact p.not_ge lower
  · rcases le_total (dist (F x) e) (dist (F y) e) with h'|h'
    · rw [max_eq_right h']; linarith
    · rw [max_eq_left h']; linarith

theorem exclusion (d : detects F W C) (pair : (x,y) ∈ W)
    (gap : 0 < dist x y) (e : E) :
    ¬ (x ∈ nullFibre F e ∧ y ∈ nullFibre F e) :=
  (separation d.1 gap (d.2 (x,y) pair) e).1

theorem diameter_obstruction (d : detects F W C) (pair : (x,y) ∈ W)
    (gap : 0 < dist x y) (e : E) (A : Set Z) (hx : x ∈ A) (hy : y ∈ A) :
    ¬ A ⊆ nullFibre F e :=
  fun h => exclusion d pair gap e ⟨h hx,h hy⟩

theorem quotient_obstruction {Q : Type*} (q : Z → Q) (g : Q → E)
    (factor : F = g ∘ q) (collision : q x = q y) (gap : 0 < dist x y) :
    ¬ ∃ c : ℝ, 0 < c ∧ c * dist x y ≤ dist (F x) (F y) := by
  rintro ⟨c,hc,h⟩
  simp only [factor, Function.comp_apply, collision, dist_self] at h
  exact (mul_pos hc gap).not_ge h

theorem ledger_minimum {m : ℕ} (hm : 1 ≤ m) (p : Fin m → Z × Z)
    (coeff : Fin m → ℝ) (pos : ∀ i, 0 < coeff i)
    (gaps : ∀ i, 0 < dist (p i).1 (p i).2)
    (bounds : ∀ i, coeff i * dist (p i).1 (p i).2 ≤ dist (F (p i).1) (F (p i).2)) :
    ∃ i, IsLeast (range coeff) (coeff i) ∧ detects F (range p) (coeff i) := by
  obtain ⟨i,_,hi⟩ := Finset.exists_min_image Finset.univ coeff
    ⟨⟨0,hm⟩, Finset.mem_univ _⟩
  refine ⟨i, ⟨mem_range_self _, ?_⟩, pos i, ?_⟩
  · rintro _ ⟨j,rfl⟩
    exact hi j (Finset.mem_univ j)
  · rintro _ ⟨j,rfl⟩
    exact (mul_le_mul_of_nonneg_right (hi j (Finset.mem_univ j))
      (gaps j).le).trans (bounds j)

theorem persistence {m ρ : ℝ} {u v u' v' : E} (_hm : 0 < m) (cert : m ≤ dist u v)
    (change : |dist u v - dist u' v'| ≤ ρ) (strict : ρ < m) :
    0 < dist u' v' := by
  linarith [(abs_le.mp change).2]

theorem noise_margin {a b u v : E} {m η₀ η₁ : ℝ}
    (trueGap : m ≤ dist a b) (left : dist a u ≤ η₀) (right : dist b v ≤ η₁) :
    m - η₀ - η₁ ≤ dist u v ∧ (η₀ + η₁ < m → 0 < dist u v) ∧
    ∀ (e : E) (r₀ r₁ : ℝ), η₀ + η₁ + r₀ + r₁ < m →
      ¬ (dist u e ≤ r₀ ∧ dist v e ≤ r₁) := by
  have h := dist_triangle4 a u v b
  rw [dist_comm v b] at h
  refine ⟨by linarith, fun _ => by linarith, ?_⟩
  rintro e r₀ r₁ h' ⟨hu,hv⟩
  linarith [dist_triangle_right u v e]

theorem equal_radii {a b u v : E} {m η : ℝ} (e : E)
    (trueGap : m ≤ dist a b) (left : dist a u ≤ η) (right : dist b v ≤ η)
    (budget : 4 * η < m) : ¬ (dist u e ≤ η ∧ dist v e ≤ η) :=
  (noise_margin trueGap left right).2.2 e η η (by linarith)

theorem sharp_boundary :
    dist (-2 : ℝ) 2 = 4 ∧ dist (-2 : ℝ) (-1) ≤ 1 ∧ dist (2 : ℝ) 1 ≤ 1 ∧
    dist (-1 : ℝ) 0 ≤ 1 ∧ dist (1 : ℝ) 0 ≤ 1 := by norm_num [Real.dist_eq]

/-- An evidence record maps into a typed comparison. The frozen choice
function takes only the upstream record as input, with no verdict parameter. -/
structure Witness (Z E : Type*) where
  first : Z
  second : Z
  readout : Z → E
  anchor : E
  coefficient : ℝ
  distance : ℝ

theorem certificate_sufficiency {J : Type*} (freeze : J → Witness Z E)
    (j : J) (typed : J → Set (Z × Z))
    (provenance : ((freeze j).first, (freeze j).second) ∈ typed j)
    (before decision : ℕ) (prior : before < decision)
    (gap : 0 < (freeze j).distance)
    (measured : dist (freeze j).first (freeze j).second = (freeze j).distance)
    (bound : detects (freeze j).readout (typed j) (freeze j).coefficient) :
    before < decision ∧ ¬ ((freeze j).readout (freeze j).first = (freeze j).anchor ∧
      (freeze j).readout (freeze j).second = (freeze j).anchor) :=
  ⟨prior, exclusion bound provenance (measured.symm ▸ gap) (freeze j).anchor⟩

end
end QICNLean.Paper3
