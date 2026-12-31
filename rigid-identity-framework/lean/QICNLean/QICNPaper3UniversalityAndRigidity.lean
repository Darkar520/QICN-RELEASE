import QICNLean.QICNPaper3ClosureAndMinimality
import QICNLean.QICNPaper3ProfiniteAndSymbolic

/-! Paper III. Image factorization and pullback along separately certified
comparison maps. The conclusions below quantify over arbitrary models.
BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false
-/
namespace QICNLean.Paper3
open Set Filter
open scoped Topology
noncomputable section
variable {Z E : Type*} [MetricSpace Z] [MetricSpace E]
open P1.BaseCoreNullAndSymbolicWitnesses P0B.WedgeAndSectorResistance
open scoped ENNReal

theorem universal {F : Type*} (f : Z → E) {C : ℝ}
    (hc : 0 < C) (lower : ∀ x y, C * dist x y ≤ dist (f x) (f y)) (g : Z → F) :
    Function.Injective f ∧ ∃! u : range f → F, ∀ x, u (rangeFactorization f x) = g x := by
  refine ⟨?_,thm_null_categorical_universality f hc lower g⟩
  intro x y h
  by_contra ne
  have b := lower x y
  rw [h,dist_self] at b
  exact (mul_pos hc (dist_pos.mpr ne)).not_ge b

theorem no_unique_extension :
    let f := fun _ : Unit => (0 : ℝ)
    (∀ x y, 1 * dist x y ≤ dist (f x) (f y)) ∧
    ∃ u v : ℝ → ℝ, Continuous u ∧ Continuous v ∧ u ≠ v ∧ u ∘ f = v ∘ f := by
  intro f
  refine ⟨by simp [f], id, fun _ => 0, continuous_id, continuous_const, ?_,rfl⟩
  exact fun h => one_ne_zero (congrFun h 1)

theorem inheritance {X Y Ω Γ : Type*} [MetricSpace X] [MetricSpace Y]
    (a : X → Z) (f : Z → E) (b : E → Y)
    (W : Set (Z × Z)) {ca C cb : ℝ} (ha : 0 < ca) (d : detects f W C) (hb : 0 < cb)
    (la : ∀ x y, ca * dist x y ≤ dist (a x) (a y))
    (lb : ∀ x y, cb * dist x y ≤ dist (b x) (b y))
    (S : InterventionSector Z Ω) (T : InterventionSector X Γ) :
    detects (b ∘ f ∘ a) {p | (a p.1,a p.2) ∈ W} (ca * cb * C) ∧
    ((∀ u, T.cost u < ∞ → isPositiveWitness T u →
      ∃ v, S.cost v < ∞ ∧ isPositiveWitness S v) →
      sectorMass S = ∞ → sectorMass T = ∞) := by
  have h := thm_rigidity_inheritance a f b {p | (a p.1,a p.2) ∈ W}
    ha d.1 hb (fun _ _ => la _ _) (fun p hp => d.2 (a p.1,a p.2) hp)
    (fun _ _ => lb _ _)
  exact ⟨⟨h.1,h.2.1⟩,resistance_pullback S T⟩

theorem alternatives {X Y F Ω Γ : Type*} [MetricSpace X] [MetricSpace Y]
    (f : Z → E) (n : E) (g : Z → F) (x y : Z) {C ε : ℝ}
    (a : X → Z) (b : E → Y) (W : Set (Z × Z)) {ca cb : ℝ}
    (S : InterventionSector Z Ω) (T : InterventionSector X Γ) (N : ℕ) :
    (0 < C → 0 < ε → dist x y = ε → C * ε ≤ dist (f x) (f y) →
      ¬ (f x = n ∧ f y = n) ∧
        (f x = n → C*ε ≤ dist (f y) n) ∧ (f y = n → C*ε ≤ dist (f x) n)) ∧
    (0 < C → (∀ i j, C * dist i j ≤ dist (f i) (f j)) →
      ∃! u : range f → F, ∀ z, u (rangeFactorization f z) = g z) ∧
    prefixError N = 1 / (2 * 3 ^ (N+1)) ∧
    (0 < ca → detects f W C → 0 < cb →
      (∀ i j, ca * dist i j ≤ dist (a i) (a j)) →
      (∀ i j, cb * dist i j ≤ dist (b i) (b j)) →
      detects (b ∘ f ∘ a) {p | (a p.1,a p.2) ∈ W} (ca * cb * C)) ∧
    ((∀ u, T.cost u < ∞ → isPositiveWitness T u →
      ∃ v, S.cost v < ∞ ∧ isPositiveWitness S v) →
      sectorMass S = ∞ → sectorMass T = ∞) := by
  refine ⟨?_,fun hc h => (universal f hc h g).2, (simulation N).1,
    fun ha hf hb la lb => (inheritance a f b W ha hf hb la lb S T).1,
    resistance_pullback S T⟩
  intro hc he _ h
  have k := anchored n hc he h
  exact ⟨(separation hc he h n).1,fun l => (k.2.1 l).2,fun r => (k.2.2 r).2⟩

end
end QICNLean.Paper3
