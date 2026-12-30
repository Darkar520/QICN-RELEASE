import QICNLean.QICNP0D2RegimeNullAndWitnessClosure
import QICNLean.QICNP0B2CircleTowersTernaryAndHilbertDissipation

-- Released under the MIT license.
set_option linter.style.header false in
/-!
Copyright (c) 2026 QICN-FRAMEWORK. All rights reserved.

# BaseCore. Limits, quantitative readout stability and audited interventions

BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER
external_support_certified=false · external_holdout_used=false · human_review_signed=false
-/

namespace QICNLean.P1.BaseCoreReadoutsAndStability

noncomputable section

open QICNLean.P0D.RegimeNullAndWitnessClosure QICNLean.BridgeTowerSixPredicates
open QICNLean.P0B.CircleTowersAndHilbertDissipation Set Filter
open scoped Topology ENNReal

section E1

variable {S : ℕ → Type*} {E : Type*} [MetricSpace E] {p : (n : ℕ) → S (n + 1) → S n}
    {φ : (t : ℕ) → S t → E} {a : ℕ → ℝ}

theorem prop_unique_phi [CompleteSpace E] (e1 : SatisfiesE1 p φ a) :
    ∃! f : ProjectiveHistories p → E,
      (∀ x, Tendsto (fun t => φ t (x.val t)) atTop (𝓝 (f x))) ∧
      (∀ x n, dist (f x) (φ n (x.val n)) ≤ ∑' k : ℕ, a (n + k)) :=
  e1_limit_exists_unique e1

omit [MetricSpace E] in
theorem thm_e0_necessary [Subsingleton E] (f : ProjectiveHistories p → E) (e : E) :
    (∀ x, f x = e) ∧ ¬ SatisfiesE2 p f :=
  ⟨fun _ => Subsingleton.elim _ _, fun h => by
    obtain ⟨_, ne⟩ := h 0 (fun _ => e)
    exact ne (Subsingleton.elim _ _)⟩

theorem thm_minimality (f : ProjectiveHistories p → E) (x : ProjectiveHistories p) :
    (SatisfiesE2 p f → Nontrivial E) ∧
    (SatisfiesE1 p (fun _ _ => f x) (fun _ => 0) ∧
      ¬ SatisfiesE2 p (fun _ => f x)) ∧
    (Nontrivial ℝ ∧ Summable (fun t : ℕ => 2 * (1 / 3 : ℝ) ^ (t + 2)) ∧
      (∀ t b, |ternaryStage (t + 1) (tapePrefix (t + 1) b) - ternaryStage t (tapePrefix t b)| ≤
        2 * (1 / 3 : ℝ) ^ (t + 2)) ∧
      (∀ b, Tendsto (fun t => ternaryStage t (tapePrefix t b)) atTop (𝓝 (ternaryReadout b))) ∧
      ∀ t (g : (Fin (t + 1) → Bool) → ℝ), ∃ b, ternaryReadout b ≠ g (tapePrefix t b)) := by
  have h := thm_e2_necessary p (f x)
  refine ⟨?_, ⟨h.1, h.2.2.1⟩, inferInstance, ?_, ternary_E1_increment, ?_, h.2.2.2⟩
  · intro e2
    obtain ⟨y, ne⟩ := e2 0 (fun _ => f x)
    exact ⟨_, _, ne⟩
  · simp only [pow_add]
    exact ((summable_geometric_of_lt_one (by norm_num) (by norm_num)).mul_right _).mul_left _
  · intro b
    apply tendsto_iff_dist_tendsto_zero.mpr
    have ht := tendsto_pow_atTop_nhds_zero_of_lt_one (by norm_num : (0 : ℝ) ≤ 1 / 3)
      (by norm_num)
    refine squeeze_zero (fun _ => dist_nonneg) (fun t => ?_) (ht.comp (tendsto_add_atTop_nat 1))
    rw [dist_comm, Real.dist_eq]
    exact (ternary_tail_exact t).1 b

/-- The scalar label is a separate coordinate over the same domain and readout family. -/
def assignmentClass (p : (n : ℕ) → S (n + 1) → S n) (φ : (t : ℕ) → S t → E) :
    Set (ℝ≥0∞ × (ProjectiveHistories p → E)) :=
  univ ×ˢ {f | Nontrivial E ∧ (∃ a, SatisfiesE1 p φ a) ∧
    (∀ x, Tendsto (fun t => φ t (x.val t)) atTop (𝓝 (f x))) ∧ SatisfiesE2 p f}

theorem mass_label_independence (M N : ℝ≥0∞) :
    {f | (M, f) ∈ assignmentClass p φ} = {f | (N, f) ∈ assignmentClass p φ} := by
  ext
  simp [assignmentClass]

end E1

section Modulus

variable {Z E : Type*} [MetricSpace Z] [MetricSpace E]

def variation (f : Z → E) (r : ℝ) :=
  (fun p : Z × Z => dist (f p.1) (f p.2)) '' {p | dist p.1 p.2 ≤ r}

def modulus (f : Z → E) (r : ℝ) := sSup (variation f r)

variable [CompactSpace Z] [Nonempty Z] {f : Z → E} (hf : Continuous f)
include hf

theorem modulus_max {r : ℝ} (hr : 0 ≤ r) : IsGreatest (variation f r) (modulus f r) := by
  let D := {p : Z × Z | dist p.1 p.2 ≤ r}
  have cd : IsCompact D := (isClosed_le (continuous_fst.dist continuous_snd)
    continuous_const).isCompact
  obtain ⟨x⟩ := ‹Nonempty Z›
  have ne : D.Nonempty := ⟨(x, x), (dist_self x).le.trans hr⟩
  obtain ⟨p, hp, h⟩ := cd.exists_isMaxOn ne
    ((hf.comp continuous_fst).dist (hf.comp continuous_snd)).continuousOn
  have hg : IsGreatest (variation f r) (dist (f p.1) (f p.2)) :=
    ⟨⟨p, hp, rfl⟩, by rintro _ ⟨q, hq, rfl⟩; exact h hq⟩
  rwa [modulus, hg.csSup_eq]

theorem modulus_bound {r : ℝ} {x y : Z} (h : dist x y ≤ r) :
    dist (f x) (f y) ≤ modulus f r :=
  (modulus_max hf (dist_nonneg.trans h)).2 ⟨(x, y), h, rfl⟩

theorem modulus_mono : MonotoneOn (modulus f) (Ici 0) := by
  intro r hr s _ le
  obtain ⟨p, hp, eq⟩ := (modulus_max hf hr).1
  rw [← eq]
  exact modulus_bound hf (le_trans hp le)

theorem modulus_limit : Tendsto (modulus f) (𝓝[≥] 0) (𝓝 0) := by
  apply Metric.tendsto_nhds.mpr
  intro ε he
  obtain ⟨δ, hd, h⟩ := Metric.uniformContinuous_iff.mp
    (CompactSpace.uniformContinuous_of_continuous hf) ε he
  filter_upwards [self_mem_nhdsWithin, mem_nhdsWithin_of_mem_nhds (gt_mem_nhds hd)]
    with r hr hδ
  obtain ⟨p, hp, eq⟩ := (modulus_max hf hr).1
  rw [← eq, Real.dist_eq, sub_zero, abs_of_nonneg dist_nonneg]
  exact h (lt_of_le_of_lt hp hδ)

end Modulus

section Approximation
variable {Z E : Type*} [MetricSpace Z] [MetricSpace E]
    {f : Z → E} {g : ℕ → Z → E} {a : ℕ → ℝ}

structure Approximation (f : Z → E) (g : ℕ → Z → E) (a : ℕ → ℝ) : Prop where
  nn : ∀ n, 0 ≤ a n
  small : Tendsto a atTop (𝓝 0)
  error : ∀ x n, dist (f x) (g n x) ≤ a n

theorem e1_approximation {S : ℕ → Type*} {p : (n : ℕ) → S (n + 1) → S n}
    {φ : (t : ℕ) → S t → E} {F : ProjectiveHistories p → E}
    (e1 : SatisfiesE1 p φ a) (lim : ∀ x, Tendsto (fun n => φ n (x.val n)) atTop (𝓝 (F x)))
    [CompleteSpace E] :
    (∀ n, 0 ≤ ∑' k, a (n + k)) ∧ Tendsto (fun n => ∑' k, a (n + k)) atTop (𝓝 0) ∧
    ∀ x n, dist (F x) (φ n (x.val n)) ≤ ∑' k, a (n + k) := by
  obtain ⟨G, ⟨hG, err⟩, _⟩ := prop_unique_phi e1
  have eq : F = G := funext fun x => tendsto_nhds_unique (lim x) (hG x)
  subst F
  refine ⟨fun _ => tsum_nonneg fun _ => e1.1 _, ?_, err⟩
  simpa only [Nat.add_comm] using tendsto_sum_nat_add a

variable (h : Approximation f g a)
include h

omit [MetricSpace Z] in
theorem prop_metric_compat (n : ℕ) (x y : Z) :
    dist (f x) (f y) ≤ 2 * a n + dist (g n x) (g n y) := by
  have t := dist_triangle4 (f x) (g n x) (g n y) (f y)
  rw [dist_comm (g n y)] at t
  linarith [h.error x n, h.error y n]

theorem finite_readouts_continuous (hg : ∀ n, Continuous (g n)) : Continuous f := by
  apply Metric.continuous_iff.mpr
  intro x ε he
  obtain ⟨n, hn⟩ := (h.small.eventually (gt_mem_nhds (show 0 < ε / 4 by positivity))).exists
  obtain ⟨δ, hd, hgδ⟩ := Metric.continuous_iff.mp (hg n) x (ε / 2) (by positivity)
  exact ⟨δ, hd, fun y hy => by linarith [prop_metric_compat h n y x, hgδ y hy]⟩

theorem common_lipschitz (L : ℝ) (hg : ∀ n x y, dist (g n x) (g n y) ≤ L * dist x y)
    (x y : Z) : dist (f x) (f y) ≤ L * dist x y := by
  have ht := (h.small.const_mul 2).add_const (L * dist x y)
  rw [mul_zero, zero_add] at ht
  exact ge_of_tendsto ht (Eventually.of_forall fun n =>
    (prop_metric_compat h n x y).trans (add_le_add_right (hg n x y) _))

def limitModulus (g : ℕ → Z → E) (a : ℕ → ℝ) (r : ℝ) :=
  sInf (range fun n => 2 * a n + modulus (g n) r)

theorem limit_modulus_control [CompactSpace Z] [Nonempty Z] (hg : ∀ n, Continuous (g n)) :
    MonotoneOn (limitModulus g a) (Ici 0) ∧ Tendsto (limitModulus g a) (𝓝[≥] 0) (𝓝 0) ∧
    ∀ x y r, dist x y ≤ r → dist (f x) (f y) ≤ limitModulus g a r := by
  have upper (x y : Z) (r : ℝ) (hr : dist x y ≤ r) :
      dist (f x) (f y) ≤ limitModulus g a r := by
    apply le_csInf (range_nonempty _)
    rintro _ ⟨n, rfl⟩
    exact (prop_metric_compat h n x y).trans
      (add_le_add_right (modulus_bound (hg n) hr) _)
  obtain ⟨x⟩ := ‹Nonempty Z›
  have nn (r : ℝ) (hr : 0 ≤ r) : 0 ≤ limitModulus g a r :=
    (dist_self (f x)).symm.le.trans (upper x x r ((dist_self x).le.trans hr))
  have le (n : ℕ) (r : ℝ) (hr : 0 ≤ r) :
      limitModulus g a r ≤ 2 * a n + modulus (g n) r := by
    refine csInf_le ⟨0, ?_⟩ (mem_range_self n)
    rintro _ ⟨m, rfl⟩
    have z := modulus_bound (hg m) ((dist_self x).le.trans hr)
    linarith [dist_nonneg (x := g m x) (y := g m x), h.nn m]
  refine ⟨?_, Metric.tendsto_nhds.mpr ?_, upper⟩
  · intro r hr s hs hle
    apply le_csInf (range_nonempty _)
    rintro _ ⟨n, rfl⟩
    exact (le n r hr).trans (add_le_add_right (modulus_mono (hg n) hr hs hle) _)
  · intro ε he
    obtain ⟨n, hn⟩ := (h.small.eventually (gt_mem_nhds (show 0 < ε / 4 by positivity))).exists
    filter_upwards [self_mem_nhdsWithin, (modulus_limit (hg n)).eventually
      (gt_mem_nhds (show 0 < ε / 2 by positivity))] with r hr small
    rw [Real.dist_eq, sub_zero, abs_of_nonneg (nn r hr)]
    linarith [le n r hr]

end Approximation

section Stability

/- The comparison index can be the compact product of controls and supported states.
The baseline coordinate is then the inclusion of the second projection. -/
variable {D Z E : Type*} [TopologicalSpace D] [CompactSpace D] [Nonempty D]
    [MetricSpace Z] [CompactSpace Z] [Nonempty Z] [MetricSpace E]

def peak {I : Type*} (L : I → ℝ) := sSup (range L)

theorem peak_exists {L : D → ℝ} (h : Continuous L) : IsGreatest (range L) (peak L) := by
  obtain ⟨p, _, hp⟩ := isCompact_univ.exists_isMaxOn univ_nonempty h.continuousOn
  have hg : IsGreatest (range L) (L p) :=
    ⟨mem_range_self p, by rintro _ ⟨x, rfl⟩; exact hp (mem_univ x)⟩
  rwa [peak, hg.csSup_eq]

variable {x h : D → Z} {F : Z → E} (hx : Continuous x) (hh : Continuous h)
    (hf : Continuous F)

def displacement {I : Type*} {Y : Type*} [MetricSpace Y] (x h : I → Y) (i : I) :=
  dist (x i) (h i)

def loss {I : Type*} (F : Z → E) (x h : I → Z) := peak (displacement (F ∘ x) (F ∘ h))

def score (r R : ℝ) := r / (r + R)

theorem score_estimate {r R S A : ℝ} (hr : 0 < r) (hR : 0 ≤ R) (hS : 0 ≤ S)
    (le : |R - S| ≤ A) : |score r R - score r S| ≤ A / r := by
  have ha := (abs_nonneg _).trans le
  have eq : score r R - score r S = r * (S - R) / ((r + R) * (r + S)) := by
    unfold score
    field_simp
    ring
  rw [eq, abs_div, abs_mul, abs_of_pos hr, abs_of_pos (by positivity : 0 < (r + R) * (r + S)),
    abs_sub_comm, div_le_div_iff₀ (by positivity) hr]
  have hb : r * r ≤ (r + R) * (r + S) := by nlinarith
  nlinarith only [mul_le_mul_of_nonneg_left le (sq_nonneg r), mul_le_mul_of_nonneg_left hb ha]

include hx hh hf

theorem loss_extrema {C : ℝ} (lower : ∀ i, C * dist (x i) (h i) ≤ dist (F (x i)) (F (h i))) :
    IsGreatest (range (displacement x h)) (peak (displacement x h)) ∧
    IsGreatest (range (displacement (F ∘ x) (F ∘ h))) (loss F x h) ∧
    C * peak (displacement x h) ≤ loss F x h ∧
    loss F x h ≤ modulus F (peak (displacement x h)) := by
  have hd := peak_exists (hx.dist hh)
  have hl := peak_exists ((hf.comp hx).dist (hf.comp hh))
  refine ⟨hd, hl, ?_, ?_⟩
  · obtain ⟨i, hi⟩ := hd.1
    exact (congrArg (C * ·) hi.symm).le.trans
      ((lower i).trans (hl.2 (mem_range_self i)))
  · obtain ⟨i, hi⟩ := hl.1
    exact hi.symm.le.trans (modulus_bound hf (hd.2 (mem_range_self i)))

theorem thm_readout_loss_stability (G : Z → E) (k : D → Z) {η ζ r : ℝ} (hr : 0 < r)
    (approx : ∀ z, dist (F z) (G z) ≤ η) (transport : ∀ i, dist (h i) (k i) ≤ ζ) :
    BddAbove (range (displacement (G ∘ x) (G ∘ k))) ∧
    |loss F x h - loss G x k| ≤ 2 * η + modulus F ζ ∧
    |score r (loss F x h) - score r (loss G x k)| ≤ (2 * η + modulus F ζ) / r ∧
    ∀ C δ : ℝ, (∃ i, δ ≤ dist (x i) (h i) ∧
      C * dist (x i) (h i) ≤ dist (F (x i)) (F (h i))) →
      0 ≤ C → C * δ ≤ loss F x h ∧ (2 * η + modulus F ζ < C * δ → 0 < loss G x k) := by
  let a := displacement (F ∘ x) (F ∘ h)
  let b := displacement (G ∘ x) (G ∘ k)
  let e := 2 * η + modulus F ζ
  have maxA : IsGreatest (range a) (loss F x h) := peak_exists ((hf.comp hx).dist (hf.comp hh))
  have diff (i : D) : a i ≤ b i + e ∧ b i ≤ a i + e := by
    have h₁ := approx (x i)
    have h₂ := (dist_triangle (F (h i)) (F (k i)) (G (k i))).trans
      (add_le_add (modulus_bound hf (transport i)) (approx _))
    have t := dist_triangle4 (F (x i)) (G (x i)) (G (k i)) (F (h i))
    have u := dist_triangle4 (G (x i)) (F (x i)) (F (h i)) (G (k i))
    rw [dist_comm (G (k i))] at t
    rw [dist_comm (G (x i)) (F (x i))] at u
    simp only [a, b, e, displacement, Function.comp_apply]
    constructor <;> linarith
  have ub : ∀ y ∈ range b, y ≤ loss F x h + e := by
    rintro _ ⟨i, rfl⟩
    exact (diff i).2.trans (add_le_add_left (maxA.2 (mem_range_self i)) _)
  have bd : BddAbove (range b) := ⟨_, ub⟩
  obtain ⟨p, hp⟩ := maxA.1
  have bound : |loss F x h - loss G x k| ≤ e := by
    have topB : loss G x k ≤ loss F x h + e := csSup_le (range_nonempty _) ub
    have atP : b p ≤ loss G x k := le_csSup bd (mem_range_self p)
    rw [abs_le]
    constructor <;> linarith [(diff p).1]
  have na : 0 ≤ loss F x h := hp ▸ (show 0 ≤ a p from dist_nonneg)
  have nb : 0 ≤ loss G x k := (show 0 ≤ b p from dist_nonneg).trans
    (le_csSup bd (mem_range_self p))
  refine ⟨bd, bound, score_estimate hr na nb bound, ?_⟩
  rintro C δ ⟨i, hd, low⟩ hc
  have hw : C * δ ≤ loss F x h := (mul_le_mul_of_nonneg_left hd hc).trans
    (low.trans (maxA.2 (mem_range_self i)))
  exact ⟨hw, fun err => by linarith [(le_abs_self _).trans bound, show e < C * δ from err]⟩

end Stability

section Branches

variable {I Z E U : Type*} [MetricSpace I] [MetricSpace Z] [MetricSpace E]
    (x : I → Z) (h : U → I → Z) (F : Z → E)

def fragmentable := ∃ u i, 0 < dist (F (x i)) (F (h u i))

def positiveBranch : Prop := (∃ u i, 0 < dist (x i) (h u i)) ∧
  ∃ C : ℝ, 0 < C ∧ ∀ z w, C * dist z w ≤ dist (F z) (F w)

def invariant := ∀ u i, F (h u i) = F (x i)

variable {x h F}

omit [MetricSpace I] in
theorem thm_fragmentation {u : U} {i : I} {C : ℝ}
    (pos : 0 < dist (x i) (h u i)) (hc : 0 < C)
    (lower : ∀ z w, C * dist z w ≤ dist (F z) (F w)) :
    (0 < C * dist (x i) (h u i) ∧ C * dist (x i) (h u i) ≤ dist (F (x i)) (F (h u i))) ∧
    fragmentable x h F :=
  ⟨⟨mul_pos hc pos, lower _ _⟩, u, i, (mul_pos hc pos).trans_le (lower _ _)⟩

omit [MetricSpace I] in
theorem deformable_branch (b : positiveBranch x h F) : fragmentable x h F := by
  obtain ⟨⟨u, i, pos⟩, C, hc, lower⟩ := b
  exact (thm_fragmentation pos hc lower).2

omit [MetricSpace I] [MetricSpace E] in
theorem ccr_invariance (F : Z → E) (zero : ∀ u i, dist (x i) (h u i) = 0) :
    invariant x h F :=
  fun u i => congrArg F (dist_eq_zero.mp (zero u i)).symm

omit [MetricSpace Z] in
theorem thm_forced_continuity {g : ℕ → I → E} {a : ℕ → ℝ}
    (approx : Approximation (F ∘ x) g a) (hg : ∀ n, Continuous (g n)) :
    Continuous (F ∘ x) ∧ (∀ k : U → I → Z, (∀ u i, k u i = x i) → invariant x k F) :=
  ⟨finite_readouts_continuous approx hg, fun _ eq u i => congrArg F (eq u i)⟩

theorem rigid_branch {g : ℕ → I → E} {a : ℕ → ℝ}
    (approx : Approximation (F ∘ x) g a) (hg : ∀ n, Continuous (g n))
    (zero : ∀ u i, dist (x i) (h u i) = 0) :
    Continuous (F ∘ x) ∧ invariant x h F :=
  ⟨finite_readouts_continuous approx hg, ccr_invariance F zero⟩

theorem thm_dichotomy (M : ℝ≥0∞) {g : ℕ → I → E} {a : ℕ → ℝ}
    (approx : Approximation (F ∘ x) g a) (fin : M < ∞ → positiveBranch x h F)
    (inf : M = ∞ → (∀ n, Continuous (g n)) ∧ ∀ u i, dist (x i) (h u i) = 0) :
    (M < ∞ ∧ M ≠ ∞ ∧ fragmentable x h F) ∨
      (M = ∞ ∧ ¬ M < ∞ ∧ Continuous (F ∘ x) ∧ invariant x h F) := by
  rcases lt_or_eq_of_le (le_top : M ≤ ∞) with hM | hM
  · exact Or.inl ⟨hM, hM.ne, deformable_branch (fin hM)⟩
  · exact Or.inr ⟨hM, hM.not_lt, rigid_branch approx (inf hM).1 (inf hM).2⟩

theorem continuous_fragmentable :
    Continuous (id : ℝ → ℝ) ∧ fragmentable id (fun _ : Unit => fun x : ℝ => x + 1) id := by
  refine ⟨continuous_id, (), 0, ?_⟩
  norm_num [Real.dist_eq]

end Branches

def dying (n : ℕ) : Set.Ioi (0 : ℝ) := ⟨(1 / 2 : ℝ) ^ n, by apply mem_Ioi.mpr; positivity⟩

theorem prop_complete_necessary :
    Summable (fun n : ℕ => (1 / 2 : ℝ) ^ n) ∧
    (∀ n, dist (dying (n + 1)) (dying n) ≤ (1 / 2 : ℝ) ^ n) ∧
    CauchySeq dying ∧ (¬ ∃ q, Tendsto dying atTop (𝓝 q)) ∧
    (∀ q : Set.Ioi (0 : ℝ), Tendsto (fun _ : ℕ => q) atTop (𝓝 q)) := by
  have ht : Tendsto (fun n : ℕ => (dying n).val) atTop (𝓝 (0 : ℝ)) :=
    tendsto_pow_atTop_nhds_zero_of_lt_one (by norm_num) (by norm_num)
  refine ⟨summable_geometric_of_lt_one (by norm_num) (by norm_num), ?_,
    ?_, ?_, fun _ => tendsto_const_nhds⟩
  · intro n
    change dist ((1 / 2 : ℝ) ^ (n + 1)) ((1 / 2 : ℝ) ^ n) ≤ _
    rw [Real.dist_eq, pow_succ, abs_le]
    have hp : 0 < (1 / 2 : ℝ) ^ n := by positivity
    constructor <;> linarith
  · rw [Metric.cauchySeq_iff]
    have h := Metric.cauchySeq_iff.mp ht.cauchySeq
    exact h
  · rintro ⟨q, hq⟩
    exact q.property.ne (tendsto_nhds_unique ht
      (continuous_subtype_val.continuousAt.tendsto.comp hq))

theorem thm_h3_necessary {X Y : Type*} [TopologicalSpace X] [TopologicalSpace Y] (g : X → Y) :
    (Continuous g ↔ ∀ U, IsOpen U → IsOpen (g ⁻¹' U)) ∧
    ∃ f k : ℝ → ℝ, Continuous f ∧ Continuous k ∧ Function.Injective f ∧ Function.Injective k ∧
      dist (f 0) (f 1) ≠ dist (k 0) (k 1) ∧ score 1 (dist (f 0) (f 1)) ≠
        score 1 (dist (k 0) (k 1)) := by
  refine ⟨continuous_def, id, fun x => 2 * x, continuous_id, continuous_const.mul continuous_id,
    Function.injective_id, fun _ _ he => mul_left_cancel₀ (by norm_num : (2 : ℝ) ≠ 0) he, ?_⟩
  norm_num [Real.dist_eq, score]

/-- The cut records a scalar and the first t+1 bits. Only the identity acts on this domain. -/
abbrev Domain := Icc (0 : ℝ) 1 × Tape

def jump (r : Icc (0 : ℝ) 1) : ℝ := if 0 < r.val then 1 / 2 else 0

def discontinuousLimit (x : Domain) := jump x.1 + ternaryReadout x.2 / 2

def stage (t : ℕ) (s : Icc (0 : ℝ) 1 × (Fin (t + 1) → Bool)) :=
  jump s.1 + ternaryStage t s.2 / 2

def cut (t : ℕ) (x : Domain) := (x.1, tapePrefix t x.2)

theorem prop_readout_continuity_control :
    Summable (fun n : ℕ => (1 / 3 : ℝ) ^ (n + 2)) ∧
    (∀ x n, |stage (n + 1) (cut (n + 1) x) - stage n (cut n x)| ≤ (1 / 3 : ℝ) ^ (n + 2)) ∧
    (∀ x, Tendsto (fun n => stage n (cut n x)) atTop (𝓝 (discontinuousLimit x))) ∧
    (∀ t (g : Icc (0 : ℝ) 1 × (Fin (t + 1) → Bool) → ℝ),
      ∃ x, discontinuousLimit x ≠ g (cut t x)) ∧
    id '' (univ : Set Domain) = univ ∧ ¬ Continuous discontinuousLimit := by
  have ht := tendsto_pow_atTop_nhds_zero_of_lt_one (by norm_num : (0 : ℝ) ≤ 1 / 3)
    (by norm_num)
  let z : Icc (0 : ℝ) 1 := ⟨0, le_rfl, zero_le_one⟩
  refine ⟨?_, ?_, ?_, ?_, Set.image_id _, ?_⟩
  · simp only [pow_add]
    exact (summable_geometric_of_lt_one (by norm_num) (by norm_num)).mul_right _
  · intro x n
    have h := abs_le.mp (ternary_E1_increment n x.2)
    simp only [stage, cut, abs_le]
    constructor <;> linarith
  · intro x
    apply tendsto_iff_dist_tendsto_zero.mpr
    refine squeeze_zero (fun _ => dist_nonneg) (fun t => ?_) (ht.comp (tendsto_add_atTop_nat 1))
    have h := abs_le.mp ((ternary_tail_exact t).1 x.2)
    simp only [Real.dist_eq, stage, cut, discontinuousLimit, Function.comp_apply, abs_le]
    constructor <;> linarith
  · intro t g
    obtain ⟨b, hb⟩ := ternary_E2_nonfactorization t (fun w => 2 * (g (z, w) - jump z))
    refine ⟨(z, b), fun he => hb ?_⟩
    simp only [discontinuousLimit, cut] at he
    linarith
  · intro hc
    obtain ⟨δ, hδ, h⟩ := Metric.continuous_iff.mp hc (z, tapeZero) (1 / 2) (by norm_num)
    let s : Icc (0 : ℝ) 1 :=
      ⟨min 1 (δ / 2), le_min zero_le_one (by positivity), min_le_left _ _⟩
    have hs : 0 < s.val := lt_min zero_lt_one (by positivity)
    have hd : dist (s, tapeZero) (z, tapeZero) < δ := by
      rw [Prod.dist_eq, dist_self]
      change max (dist s.val 0) 0 < δ
      rw [Real.dist_eq, sub_zero, abs_of_pos hs]
      exact max_lt ((min_le_right _ _).trans_lt (by linarith)) hδ
    have bad := h (s, tapeZero) hd
    simp only [discontinuousLimit, jump, if_pos hs, show z.val = (0 : ℝ) by rfl,
      lt_self_iff_false, if_false, Real.dist_eq] at bad
    linarith [(abs_lt.mp bad).2]

/-- Varying a parameter can preserve it exactly even when the state derivative is zero. -/
theorem parameter_family_control :
    (∀ u : ℝ, ∃! x, (fun _ : ℝ => u) x = x) ∧ Function.Injective (id : ℝ → ℝ) ∧
    (∀ u : ℝ, HasDerivAt (fun _ : ℝ => u) 0 u) ∧
    ∀ {V : Type*} [NormedAddCommGroup V] [NormedSpace ℝ V]
      (A : V →L[ℝ] V), ‖A‖ < 1 → ∀ v, A v = v → v = 0 := by
  refine ⟨fun u => ⟨u, rfl, fun _ h => h.symm⟩, Function.injective_id,
    fun u => hasDerivAt_const u u, ?_⟩
  intro V _ _ A ha v hv
  by_contra ne
  have le := A.le_opNorm v
  rw [hv] at le
  exact le.not_gt (mul_lt_of_lt_one_left (norm_pos_iff.mpr ne) ha)

end

end QICNLean.P1.BaseCoreReadoutsAndStability
