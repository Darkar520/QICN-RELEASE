import QICNLean.QICNPaper2LossAndStability

/-! Paper II. Audited comparisons parametrized by finite-cost interventions.
BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false
-/
namespace QICNLean.Paper2
open P0D.RegimeNullAndWitnessClosure P0B.CircleTowersAndHilbertDissipation
open P1.BaseCoreReadoutsAndStability BridgeTowerSixPredicates Set Filter
open scoped Topology ENNReal
noncomputable section

/-- External labels do not occur in the assignment class. Any extension by
labels can be varied at a realized value without changing the assignment.
This is non-identification, not a claim that no set function exists. -/
theorem external_labels {S : ℕ → Type*} {p : (n : ℕ) → S (n+1) → S n}
    {E L : Type*} [MetricSpace E] [Nontrivial L]
    {φ : (n : ℕ) → S n → E} {M : ℝ≥0∞} {F : ProjectiveHistories p → E}
    (assignment : (M,F) ∈ assignmentClass p φ) (x : ProjectiveHistories p) :
    ∃ f g : E → L, (M,F) ∈ assignmentClass p φ ∧ f (F x) ≠ g (F x) := by
  obtain ⟨l,r,ne⟩ := exists_pair_ne L
  exact ⟨fun _ => l, fun _ => r, assignment, ne⟩

/-- An external interpretation determined by the structural signature alone
would be invariant under every permutation of a fresh uninterpreted sort.
Such a map cannot assign even one realized value when two labels exist. -/
theorem no_intrinsic_label {E L : Type*} [Nontrivial L] (e : E) :
    ¬ ∃ f : E → L, ∀ σ : Equiv.Perm L, σ ∘ f = f := by
  classical
  rintro ⟨f,h⟩
  obtain ⟨l,ne⟩ := exists_ne (f e)
  have eq := congrFun (h (Equiv.swap (f e) l)) e
  exact ne (by simpa using eq)


theorem no_domain {S : ℕ → Type*} {p : (n : ℕ) → S (n+1) → S n}
    {E : Type*} [MetricSpace E] [Nonempty E] [IsEmpty (ProjectiveHistories p)]
    (φ : (n : ℕ) → S n → E) : assignmentClass p φ = ∅ := by
  apply eq_empty_of_forall_notMem
  rintro ⟨M,F⟩ h
  obtain ⟨x,_⟩ := h.2.2.2.2 0 (fun _ => Classical.choice (inferInstance : Nonempty E))
  exact isEmptyElim x

section Branch
variable {S : ℕ → Type*} {p : (n : ℕ) → S (n+1) → S n}
    {E Z U : Type*} [MetricSpace E] [CompleteSpace E] [MetricSpace Z]
    {φ : (n : ℕ) → S n → E} {a : ℕ → ℝ}
    {x : ProjectiveHistories p → Z} {price : U → ℝ≥0∞}
    {h : Allowed price → ProjectiveHistories p → Z} {F : Z → E}

omit [CompleteSpace E] in
theorem fragmentation (M : ℝ≥0∞) (regime : (M,F ∘ x) ∈ assignmentClass p φ)
    (u : Allowed price) (i : ProjectiveHistories p)
    (pos : 0 < dist (x i) (h u i)) {C : ℝ} (hc : 0 < C)
    (lower : ∀ z w, C * dist z w ≤ dist (F z) (F w)) :
    price u.val < ∞ ∧ SatisfiesE2 p (F ∘ x) ∧
    (0 < C * dist (x i) (h u i) ∧ C * dist (x i) (h u i) ≤ dist (F (x i)) (F (h u i))) ∧
    fragmentable x h F :=
  ⟨u.property, regime.2.2.2.2, thm_fragmentation pos hc lower⟩

omit [CompleteSpace E] in
theorem deformable (M : ℝ≥0∞) (mass : 0 < M ∧ M < ∞)
    (regime : (M,F ∘ x) ∈ assignmentClass p φ)
    (link : 0 < M ∧ M < ∞ → positiveBranch x h F) :
    ∃ u : Allowed price, ∃ i, price u.val < ∞ ∧ 0 < dist (F (x i)) (F (h u i)) := by
  obtain ⟨⟨u,i,pos⟩,C,hc,lower⟩ := link mass
  obtain ⟨fin,_,⟨l,r⟩,_⟩ := fragmentation M regime u i pos hc lower
  exact ⟨u,i,fin,l.trans_le r⟩

omit [CompleteSpace E] [MetricSpace E] [MetricSpace Z] in
theorem rigid_fixed (fixed : ∀ u i, h u i = x i) :
    invariant x h F := fun u i => congrArg F (fixed u i)

variable [MetricSpace (ProjectiveHistories p)]

theorem classification (M : ℝ≥0∞) (regime : (M,F ∘ x) ∈ assignmentClass p φ)
    (finite : M < ∞ → positiveBranch x h F)
    (infinite : M = ∞ →
      (∀ n, Continuous (fun i : ProjectiveHistories p => φ n (i.val n))) ∧
      ∀ u i, h u i = x i) :
    (M < ∞ ∧ M ≠ ∞ ∧ fragmentable x h F) ∨
      (M = ∞ ∧ ¬ M < ∞ ∧ Continuous (F ∘ x) ∧ invariant x h F) := by
  obtain ⟨a,ha⟩ := regime.2.2.1
  refine thm_dichotomy M (controlled ha regime.2.2.2.1) finite (fun hm => ?_)
  exact ⟨(infinite hm).1, fun u i => dist_eq_zero.mpr ((infinite hm).2 u i).symm⟩

omit [MetricSpace Z] in
theorem rigid_continuity (e1 : SatisfiesE1 p φ a)
    (lim : ∀ i, Tendsto (fun n => φ n (i.val n)) atTop (𝓝 (F (x i))))
    (cont : ∀ n, Continuous (fun i : ProjectiveHistories p => φ n (i.val n))) :
    Continuous (F ∘ x) ∧ ((∀ u i, h u i = x i) → invariant x h F) :=
  ⟨finite_readouts_continuous (controlled (F := F ∘ x) e1 lim) cont, rigid_fixed⟩

end Branch

/-- The ternary example is continuous, yet flipping the first bit changes
the readout. This is an intervention on histories, not a discontinuity. -/
theorem continuous_motion :
    Continuous ternaryReadout ∧
    fragmentable id (fun _ : Unit => fun b : Tape =>
      (⟨fun j => if j = 0 then !(b.bits j) else b.bits j⟩ : Tape)) ternaryReadout := by
  constructor
  · apply (LipschitzWith.of_dist_le_mul (K := 3) ?_).continuous
    intro b c
    rw [Real.dist_eq]
    simpa [ternaryReadout,tape_dist_eq] using (BridgeEquivariant.ternaryCode_bilipschitz b.bits c.bits).2
  · refine ⟨(),tapeZero,dist_pos.mpr ?_⟩
    intro eq
    have same := thm_ternary_regime_realization.2.2.2.2.2.2.2 eq
    have bad := congrFun (congrArg Tape.bits same) 0
    simp [tapeZero] at bad

end
end QICNLean.Paper2
