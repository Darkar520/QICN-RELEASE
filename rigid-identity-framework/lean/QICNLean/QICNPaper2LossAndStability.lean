import QICNLean.QICNPaper2AssignmentAndContinuity

/-! Paper II. Extended loss for arbitrary finite-cost sectors. The stability
result separately treats the compact, real-valued case.
BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false
-/
namespace QICNLean.Paper2
open P0D.RegimeNullAndWitnessClosure P0B.CircleTowersAndHilbertDissipation
open P1.BaseCoreReadoutsAndStability BridgeTowerSixPredicates Set Filter
open scoped Topology ENNReal
noncomputable section

variable {I Z E U : Type*} [MetricSpace Z] [MetricSpace E]

/-- An intervention is indexed by a member of the declared finite-cost sector. -/
abbrev Allowed (price : U → ℝ≥0∞) := {u // price u < ∞}

def damage (x : I → Z) (h : U → I → Z) (F : Z → E) (u : U) :=
  ⨆ i, edist (F (x i)) (F (h u i))

def capacity (x : I → Z) (h : U → I → Z) (F : Z → E) :=
  ⨆ u, damage x h F u

def protection (r : ℝ) (R : ℝ≥0∞) := if R = ∞ then 0 else score r R.toReal

omit [MetricSpace Z] in
theorem possible (x : I → Z) (h : U → I → Z) (F : Z → E) :
    0 < capacity x h F ↔ fragmentable x h F := by
  simp only [capacity, damage, lt_iSup_iff, fragmentable, edist_pos, dist_pos]

theorem positive_loss {x : I → Z} {h : U → I → Z} {F : Z → E}
    (branch : positiveBranch x h F) : 0 < capacity x h F :=
  (possible x h F).mpr (deformable_branch branch)

omit [MetricSpace Z] in
theorem zero_loss {x : I → Z} {h : U → I → Z} (F : Z → E)
    (fixed : ∀ u i, h u i = x i) :
    (∀ u, damage x h F u = 0) ∧ capacity x h F = 0 := by
  simp [damage, capacity, fixed]

theorem protection_iff {r : ℝ} (hr : 0 < r) (R : ℝ≥0∞) :
    0 ≤ protection r R ∧ protection r R ≤ 1 ∧
    (protection r R = 1 ↔ R = 0) ∧ (protection r R < 1 ↔ 0 < R) := by
  by_cases ht : R = ∞
  · simp [ht, protection]
  have nn := ENNReal.toReal_nonneg (a := R)
  have hp : 0 < r + R.toReal := by positivity
  have hz : R.toReal = 0 ↔ R = 0 := by simp [ENNReal.toReal_eq_zero_iff, ht]
  have hpos : 0 < R.toReal ↔ 0 < R := by simp [ENNReal.toReal_pos_iff, lt_top_iff_ne_top, ht]
  rw [protection, if_neg ht, score, div_le_iff₀ hp, div_lt_iff₀ hp, div_eq_iff hp.ne', one_mul]
  exact ⟨by positivity, by linarith, by rw [← hz]; constructor <;> intro <;> linarith,
    by rw [← hpos]; constructor <;> intro <;> linarith⟩

theorem asymmetry {x : I → Z} {h : U → I → Z} {F : Z → E}
    (M : ℝ≥0∞) {r : ℝ} (hr : 0 < r)
    (finite : M < ∞ → positiveBranch x h F)
    (infinite : M = ∞ → ∀ u i, h u i = x i) :
    (M < ∞ → 0 < capacity x h F ∧ protection r (capacity x h F) < 1) ∧
    (M = ∞ → capacity x h F = 0 ∧ protection r (capacity x h F) = 1) := by
  obtain ⟨_,_,eq,lt⟩ := protection_iff hr (capacity x h F)
  exact ⟨fun hm => ⟨positive_loss (finite hm), lt.mpr (positive_loss (finite hm))⟩,
    fun hm => ⟨(zero_loss F (infinite hm)).2, eq.mpr (zero_loss F (infinite hm)).2⟩⟩

theorem quotient_convention {X : Type*} [PseudoMetricSpace X] (x y : X) :
    dist (SeparationQuotient.mk x) (SeparationQuotient.mk y) = dist x y ∧
    (SeparationQuotient.mk x = SeparationQuotient.mk y ↔ dist x y = 0) :=
  ⟨rfl, dist_eq_zero.symm⟩

section Compact
variable [CompactSpace Z] {X : Set Z} [CompactSpace X] [Nonempty X]
    {Θ : Type*} [TopologicalSpace Θ] [CompactSpace Θ] [Nonempty Θ]

def base (p : Θ × X) : Z := p.2.val

theorem compact_stability (F G : Z → E) (h k : Θ × X → Z)
    (hf : Continuous F) (hh : Continuous h)
    {η ζ r C : ℝ} (hr : 0 < r)
    (lower : ∀ i, C * dist (base i) (h i) ≤ dist (F (base i)) (F (h i)))
    (approximation : ∀ z, dist (F z) (G z) ≤ η)
    (transport : ∀ i, dist (h i) (k i) ≤ ζ) :
    let Δ := peak (displacement base h)
    let R := loss F base h
    let R' := loss G base k
    IsGreatest (range (displacement base h)) Δ ∧
    IsGreatest (range (displacement (F ∘ base) (F ∘ h))) R ∧
    Tendsto (modulus F) (𝓝[≥] 0) (𝓝 0) ∧
    C * Δ ≤ R ∧ R ≤ modulus F Δ ∧
    BddAbove (range (displacement (G ∘ base) (G ∘ k))) ∧
    |R-R'| ≤ 2*η + modulus F ζ ∧
    |score r R - score r R'| ≤ (2*η + modulus F ζ)/r ∧
    ∀ δ : ℝ, (∃ i, δ ≤ dist (base i) (h i)) → 0 ≤ C →
      C*δ ≤ R ∧ (2*η + modulus F ζ < C*δ → 0 < R') := by
  letI : Nonempty Z := ⟨(Classical.choice (inferInstance : Nonempty X)).val⟩
  have hx : Continuous (base : Θ × X → Z) := continuous_subtype_val.comp continuous_snd
  obtain ⟨d,m,l,u⟩ := loss_extrema hx hh hf lower
  obtain ⟨bd,err,scoreErr,pos⟩ :=
    thm_readout_loss_stability hx hh hf G k hr approximation transport
  exact ⟨d,m,modulus_limit hf,l,u,bd,err,scoreErr,
    fun δ ⟨i,hi⟩ => pos C δ ⟨i,hi,lower i⟩⟩

end Compact
end
end QICNLean.Paper2
