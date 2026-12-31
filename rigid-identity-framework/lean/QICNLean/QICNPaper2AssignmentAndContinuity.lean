import QICNLean.QICNPaper2InverseSystem

/-! Paper II. Assignment on the full tower and continuity in the product subspace.
BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false
-/
namespace QICNLean.Paper2
open P0D.RegimeNullAndWitnessClosure P0B.CircleTowersAndHilbertDissipation
open P1.BaseCoreReadoutsAndStability BridgeTowerSixPredicates Set Filter
open scoped Topology ENNReal
noncomputable section

variable {S : ℕ → Type*} {p : (n : ℕ) → S (n+1) → S n}
    {E : Type*} [MetricSpace E] {φ : (n : ℕ) → S n → E} {a : ℕ → ℝ}

omit [MetricSpace E] in
theorem singleton [Subsingleton E] (F : ProjectiveHistories p → E) (e : E) :
    F = (fun _ => e) ∧ ¬ SatisfiesE2 p F :=
  ⟨funext (thm_e0_necessary F e).1, (thm_e0_necessary F e).2⟩

theorem dependencies (F : ProjectiveHistories p → E) (x : ProjectiveHistories p) :
    (SatisfiesE2 p F → Nontrivial E) ∧
    (∃ ψ : (n : ℕ) → S n → E, ∃ G : ProjectiveHistories p → E,
      SatisfiesE1 p ψ (fun _ => 0) ∧
      (∀ y, Tendsto (fun n => ψ n (y.val n)) atTop (𝓝 (G y))) ∧ ¬ SatisfiesE2 p G) ∧
    Nontrivial ℝ ∧ SatisfiesE1 (S := Word) dropBit ternaryStage budget ∧
    (∀ y : Binary, Tendsto (fun n => ternaryStage n (y.val n)) atTop
      (𝓝 (ternaryReadout (tape y)))) ∧
    SatisfiesE2 (S := Word) dropBit (ternaryReadout ∘ tape) :=
  ⟨(thm_minimality F x).1, ⟨_, _, constant_control p (F x)⟩, inferInstance,
   binary_realization.1, binary_realization.2.1, binary_realization.2.2.1⟩

theorem incomplete_control :
    SatisfiesE1 (S := Word) dropBit (fun n _ => dying n) (fun n => (1/2 : ℝ)^n) ∧
    CauchySeq dying ∧ (¬ ∃ q, Tendsto dying atTop (𝓝 q)) ∧
    ∀ q : Ioi (0 : ℝ), Tendsto (fun _ : ℕ => q) atTop (𝓝 q) :=
  ⟨⟨fun n => by positivity, prop_complete_necessary.1,
     fun _ => prop_complete_necessary.2.1⟩, prop_complete_necessary.2.2⟩

def tail (a : ℕ → ℝ) (n : ℕ) := ∑' k, a (n+k)

theorem uniform_limit [CompleteSpace E] (e1 : SatisfiesE1 p φ a) :
    ∃! F : ProjectiveHistories p → E,
      TendstoUniformly (fun n x => φ n (x.val n)) F atTop ∧
      ∀ x n, dist (F x) (φ n (x.val n)) ≤ tail a n := by
  obtain ⟨F, ⟨lim, err⟩, unique⟩ := prop_unique_phi e1
  refine ⟨F, ⟨?_, err⟩, fun G h => unique G ⟨fun x => h.1.tendsto_at x, h.2⟩⟩
  apply Metric.tendstoUniformly_iff.mpr
  intro ε he
  filter_upwards [(e1_approximation e1 lim).2.1.eventually (gt_mem_nhds he)] with n hn
  exact fun x => (err x n).trans_lt hn

section Product
variable [∀ n, TopologicalSpace (S n)]
local instance (p : (n : ℕ) → S (n+1) → S n) : TopologicalSpace (ProjectiveHistories p) :=
  TopologicalSpace.induced (fun x => x.val) inferInstance

theorem projection_continuous (n : ℕ) :
    Continuous (fun x : ProjectiveHistories p => x.val n) :=
  (continuous_apply n).comp continuous_induced_dom

theorem forced_continuity [CompleteSpace E] (e1 : SatisfiesE1 p φ a)
    (cont : ∀ n, Continuous (fun x : ProjectiveHistories p => φ n (x.val n)))
    {Z U : Type*} (i : ProjectiveHistories p → Z) (h : U → ProjectiveHistories p → Z)
    (readout : Z → E)
    (lim : ∀ x, Tendsto (fun n => φ n (x.val n)) atTop (𝓝 (readout (i x)))) :
    Continuous (readout ∘ i) ∧
    ((∀ u x, h u x = i x) → ∀ u x, readout (h u x) = readout (i x)) := by
  obtain ⟨F, ⟨hu,_⟩,_⟩ := uniform_limit e1
  have eq : readout ∘ i = F := funext fun x => tendsto_nhds_unique (lim x) (hu.tendsto_at x)
  exact ⟨eq.symm ▸ hu.continuous (Eventually.of_forall cont).frequently,
    fun fixed u x => congrArg readout (fixed u x)⟩

end Product

theorem controlled [CompleteSpace E] (e1 : SatisfiesE1 p φ a)
    {F : ProjectiveHistories p → E}
    (lim : ∀ x, Tendsto (fun n => φ n (x.val n)) atTop (𝓝 (F x))) :
    Approximation F (fun n x => φ n (x.val n)) (tail a) := by
  obtain ⟨hn,hs,he⟩ := e1_approximation e1 lim
  exact ⟨hn,hs,he⟩

theorem metric_control [CompleteSpace E] [MetricSpace (ProjectiveHistories p)]
    (e1 : SatisfiesE1 p φ a) {F : ProjectiveHistories p → E}
    (lim : ∀ x, Tendsto (fun n => φ n (x.val n)) atTop (𝓝 (F x))) :
    let g := fun n (x : ProjectiveHistories p) => φ n (x.val n)
    (∀ n x y, dist (F x) (F y) ≤ 2 * tail a n + dist (g n x) (g n y)) ∧
    ((∀ n, Continuous (g n)) → Continuous F) ∧
    (∀ L : ℝ, (∀ n x y, dist (g n x) (g n y) ≤ L * dist x y) →
      ∀ x y, dist (F x) (F y) ≤ L * dist x y) ∧
    (CompactSpace (ProjectiveHistories p) → Nonempty (ProjectiveHistories p) →
      (∀ n, Continuous (g n)) →
      MonotoneOn (limitModulus g (tail a)) (Ici 0) ∧
      Tendsto (limitModulus g (tail a)) (𝓝[≥] 0) (𝓝 0) ∧
      ∀ x y r, dist x y ≤ r → dist (F x) (F y) ≤ limitModulus g (tail a) r) := by
  intro g
  have h := controlled e1 lim
  exact ⟨prop_metric_compat h, finite_readouts_continuous h, common_lipschitz h,
    fun _ _ => limit_modulus_control h⟩

theorem jump_control :
    (∀ t s, stage t s ∈ Icc (0 : ℝ) 1) ∧
    (∀ x, discontinuousLimit x ∈ Icc (0 : ℝ) 1) ∧
    (∀ t (g : Icc (0 : ℝ) 1 × Word t → ℝ), ∃ x, discontinuousLimit x ≠ g (cut t x)) ∧
    id '' (univ : Set Domain) = univ ∧ ¬ Continuous discontinuousLimit := by
  have bounds (s : Icc (0 : ℝ) 1) (v : ℝ) (hv : v ∈ Icc (0 : ℝ) 1) :
      jump s + v/2 ∈ Icc (0 : ℝ) 1 := by
    obtain ⟨l,u⟩ := hv
    unfold jump
    split <;> constructor <;> linarith
  exact ⟨fun t s => bounds s.1 _ (stage_interval t s.2),
    fun x => bounds x.1 _ (ternaryReadout_mem_Icc x.2),
    prop_readout_continuity_control.2.2.2⟩

end
end QICNLean.Paper2
