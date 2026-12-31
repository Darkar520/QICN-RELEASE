import QICNLean.QICNPaper3C3AndObstructions
import QICNLean.QICNPaper4BaseCoreBridge
import QICNLean.QICNPaper2MinimaxAndTernary

/-! Paper III. Separate the cardinal bound, prefix budget and least gain.
BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false
-/
namespace QICNLean.Paper3
open Set Filter
open scoped Topology
noncomputable section
variable {Z E : Type*} [MetricSpace Z] [MetricSpace E]
open PaperVPredicates Paper4.Bridge

section Budget
variable {A Q : Type*} [Fintype A] [Fintype Q] {δ : ℝ}

def worst (f g : A → E) := sSup (range fun x => dist (f x) (g x))

theorem proxy_budget (f proxy : A → E) (q : A → Q) (g : Q → E)
    (size : Fintype.card Q < Fintype.card A)
    (sep : ∀ x y, x ≠ y → δ ≤ dist (f x) (f y)) {η : ℝ}
    (close : ∀ x, dist (f x) (proxy x) ≤ η) :
    δ/2 - η ≤ worst proxy (g ∘ q) := by
  obtain ⟨x,y,ne,eq⟩ := Fintype.exists_ne_map_eq_of_card_lt q size
  have err (a : A) : dist (proxy a) (g (q a)) ≤ worst proxy (g ∘ q) :=
    le_csSup (finite_range (fun b => dist (proxy b) ((g ∘ q) b))).bddAbove (mem_range_self a)
  have h := (noise_margin (sep x y ne) (close x) (close y)).1
  have ex := err x
  rw [eq] at ex
  linarith [dist_triangle_right (proxy x) (proxy y) (g (q y)),err y]

theorem finite_budget (f : A → E) (q : A → Q) (g : Q → E)
    (size : Fintype.card Q < Fintype.card A)
    (pos : 0 < δ) (sep : ∀ x y, x ≠ y → δ ≤ dist (f x) (f y)) :
    0 < δ/2 ∧ δ/2 ≤ worst f (g ∘ q) := by
  refine ⟨by positivity, ?_⟩
  simpa using proxy_budget f f q g size sep (η := 0) (fun _ => (dist_self _).le)

/-- The target on the test set is the actual certified label after a common
schedule. Admitted rival encoders observe only the declared information. -/
theorem certified_budget {X U I L Info : Type} {Y : I → Type}
    [MetricSpace X] [∀ i, MetricSpace (Y i)] [MetricSpace L]
    {S : AdmissibleSystem X U I Y} {support : Set X}
    (c : Certificate S support L) (test : A ↪ support)
    (schedule : ℕ → U) (time : ℕ) (info : support → Info)
    (grammar : Set ((Info → Q) × (Q → L))) (cost : (Info → Q) × (Q → L) → ℝ)
    (cap : ℝ) (size : Fintype.card Q < Fintype.card A)
    (pos : 0 < δ)
    (sep : ∀ x y, x ≠ y →
      δ ≤ dist (c.decoder.label (iterTraj S.Phi schedule (test x).val time))
        (c.decoder.label (iterTraj S.Phi schedule (test y).val time))) :
    SatisfiesCop S support c.margins ∧
    (∀ x, iterTraj S.Phi schedule (test x).val time ∈ support) ∧
    ∀ rival ∈ grammar, cost rival ≤ cap →
      δ/2 ≤ worst (fun x => c.decoder.label (iterTraj S.Phi schedule (test x).val time))
        (rival.2 ∘ (rival.1 ∘ info ∘ test)) := by
  refine ⟨c.conjunctive, fun x =>
    iterTraj_mem_of_invariant _ c.persistence.hForwardInvariant _ (test x).property _, ?_⟩
  intro rival _ _
  exact (finite_budget _ _ _ size pos sep).2

omit [Fintype A] in
theorem dimension_control (f : A → ℝ) [Nonempty A] :
    worst f (id ∘ f) = 0 := by simp [worst]

end Budget

section Gain
variable {V W : Type*} [NormedAddCommGroup V] [InnerProductSpace ℝ V]
    [FiniteDimensional ℝ V] [Nontrivial V]
    [NormedAddCommGroup W] [InnerProductSpace ℝ W]

def leastGain (T : V →ₗ[ℝ] W) := sInf ((fun v => ‖T v‖) '' Metric.sphere 0 1)

theorem spectral (T : V →ₗ[ℝ] W) (inj : Function.Injective T) :
    IsLeast ((fun v => ‖T v‖) '' Metric.sphere 0 1) (leastGain T) ∧
    0 < leastGain T ∧ ∀ x y, leastGain T * ‖x-y‖ ≤ ‖T (x-y)‖ := by
  have unit (v : V) (hv : v ≠ 0) : ‖v‖⁻¹ • v ∈ Metric.sphere (0 : V) 1 := by
    rw [Metric.mem_sphere, dist_zero_right, norm_smul, Real.norm_eq_abs, abs_of_nonneg
      (by positivity), inv_mul_cancel₀ (norm_ne_zero_iff.mpr hv)]
  obtain ⟨z,hz⟩ := exists_ne (0 : V)
  obtain ⟨v,hv,hmin⟩ := (isCompact_sphere (0 : V) 1).exists_isMinOn
    ⟨_,unit z hz⟩ T.continuous_of_finiteDimensional.norm.continuousOn
  have least : IsLeast ((fun u => ‖T u‖) '' Metric.sphere 0 1) ‖T v‖ := by
    refine ⟨⟨v,hv,rfl⟩, ?_⟩
    rintro _ ⟨u,hu,rfl⟩
    exact hmin hu
  rw [show leastGain T = ‖T v‖ from least.csInf_eq]
  refine ⟨least, norm_pos_iff.mpr ?_, ?_⟩
  · intro h
    have eq := inj (h.trans (map_zero T).symm)
    simp [eq] at hv
  · intro x y
    by_cases h : x-y = 0
    · simp [h]
    have b : ‖T v‖ ≤ ‖T (‖x-y‖⁻¹ • (x-y))‖ := hmin (unit _ h)
    rw [map_smul, norm_smul, Real.norm_eq_abs, abs_of_nonneg (by positivity),
      inv_mul_eq_div] at b
    exact (le_div_iff₀ (norm_pos_iff.mpr h)).mp b

end Gain

open P1.BaseCoreFiniteCodesAndBridge P0B.CircleTowersAndHilbertDissipation

def prefixError (N : ℕ) := sInf (range (risk (tapePrefix N)))

theorem simulation (N : ℕ) :
    prefixError N = 1 / (2 * 3 ^ (N+1)) ∧ 0 < prefixError N ∧
    Tendsto prefixError atTop (𝓝 0) := by
  have eq (i : ℕ) : prefixError i = 1 / (2 * 3 ^ (i+1)) :=
    (Paper2.minimax i).1.csInf_eq
  refine ⟨eq N, by rw [eq]; positivity, ?_⟩
  have h := (tendsto_pow_atTop_nhds_zero_of_lt_one
    (by norm_num : (0 : ℝ) ≤ 1/3) (by norm_num)).comp (tendsto_add_atTop_nat 1)
  have h' := h.div_const (2 : ℝ)
  rw [zero_div] at h'
  apply h'.congr'
  filter_upwards with i
  simp only [Function.comp_apply, eq, div_pow, one_pow]
  ring

theorem necessary_budget (N : ℕ) (g : Paper2.Word N → ℝ) (ε : ℝ)
    (h : risk (tapePrefix N) g ≤ ε) : 1 / (2 * 3 ^ (N+1)) ≤ ε :=
  ((Paper2.minimax N).1.2 (mem_range_self g)).trans h

theorem diverging_budget {ι : Type*} {l : Filter ι} (ε : ι → ℝ)
    (N : ι → ℕ) (g : ∀ i, Paper2.Word (N i) → ℝ)
    (small : Tendsto ε l (𝓝 0))
    (bound : ∀ i, risk (tapePrefix (N i)) (g i) ≤ ε i) : Tendsto N l atTop := by
  apply tendsto_atTop.2
  intro n
  filter_upwards [small.eventually (gt_mem_nhds (simulation n).2.1)] with i hi
  by_contra! bad
  rw [(simulation n).1] at hi
  apply hi.not_ge
  refine le_trans ?_ (necessary_budget (N i) (g i) _ (bound i))
  exact one_div_le_one_div_of_le (by positivity)
    (mul_le_mul_of_nonneg_left (pow_le_pow_right₀ (by norm_num) (by omega)) (by norm_num))

end
end QICNLean.Paper3
