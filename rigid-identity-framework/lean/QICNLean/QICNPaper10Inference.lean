import QICNLean.QICNPaper4Validation
import QICNLean.QICNPaper10Adjudication

-- Keep the project MIT header convention.
set_option linter.style.header false in
/-! Finite law of independent blocks, equal-tail inversion and joint projections. -/
namespace QICNLean.Paper10

open Finset Paper4
noncomputable section

/-- Product expectation on a ternary alphabet: abstain, correct, wrong. -/
def blocks (c e : ℝ) : ℕ → (ℕ → ℕ → ℝ) → ℝ
  | 0, f => f 0 0
  | n + 1, f =>
    (1 - c) * blocks c e n f +
    c * (1 - e) * blocks c e n (fun m k => f (m+1) k) +
    c * e * blocks c e n (fun m k => f (m+1) (k+1))

def binE (n : ℕ) (p : ℝ) (f : ℕ → ℝ) := trials (List.replicate n p) f

theorem binE_step (n : ℕ) (p : ℝ) (f : ℕ → ℝ) :
    binE (n+1) p f = (1-p) * binE n p f + p * binE n p (fun j => f (j+1)) := by
  simp only [binE, List.replicate_succ, trials]

theorem binE_mixture (n : ℕ) (p a b : ℝ) (f g : ℕ → ℝ) :
    binE n p (fun j => a * f j + b * g j) = a * binE n p f + b * binE n p g := by
  simp only [binE, iid_payoff, mul_add, sum_add_distrib, mul_sum]
  congr 1 <;> apply sum_congr rfl <;> intros <;> ring

theorem conditional_law (c e : ℝ) (n : ℕ) (f : ℕ → ℕ → ℝ) :
    blocks c e n f = binE n c (fun m => binE m e (f m)) := by
  induction n generalizing f with
  | zero => rfl
  | succ n ih =>
    rw [blocks, ih, ih, ih, binE_step n c]
    simp only [binE_step _ e]
    rw [binE_mixture n c (1-e) e (fun j => binE j e (f (j+1)))
      (fun j => binE j e (fun k => f (j+1) (k+1)))]
    ring

theorem bin_total (n : ℕ) (p : ℝ) : ∑ j ∈ range (n+1), binMass p n j = 1 := by
  have h : binE n p (fun _ => 1) = 1 := by
    induction n with
    | zero => rfl
    | succ n ih => rw [binE_step, ih]; ring
  simpa [binE, iid_payoff] using h

theorem bin_nonneg {p : ℝ} (hp : p ∈ Set.Icc (0 : ℝ) 1) (n j : ℕ) :
    0 ≤ binMass p n j :=
  mul_nonneg (mul_nonneg (Nat.cast_nonneg _) (pow_nonneg hp.1 _))
    (pow_nonneg (sub_nonneg.mpr hp.2) _)

theorem marginal_coverage (c e : ℝ) (n : ℕ) (f : ℕ → ℝ) :
    blocks c e n (fun m _ => f m) = ∑ m ∈ range (n+1), binMass c n m * f m := by
  simp only [conditional_law, binE, iid_payoff, ← sum_mul, bin_total, one_mul]

/-- Coordinates are M and K. The three counts are K, M-K and n-M. -/
abbrev CountPair := Σ _ : ℕ, ℕ

def sample (n : ℕ) : Finset CountPair := (range (n+1)).sigma fun m => range (m+1)

def joint (n : ℕ) (c e : ℝ) (v : CountPair) := binMass c n v.1 * binMass e v.1 v.2

theorem multinomial (n m k : ℕ) (h : k ≤ m) (c e : ℝ) :
    joint n c e ⟨m, k⟩ = (n.choose m : ℝ) * m.choose k * (c*e)^k *
      (c*(1-e))^(m-k) * (1-c)^(n-m) := by
  simp only [joint, binMass, mul_pow]
  rw [show c^m = c^k * c^(m-k) by rw [← pow_add, Nat.add_sub_of_le h]]
  ring

theorem joint_law (n : ℕ) (c e : ℝ) (f : ℕ → ℕ → ℝ) :
    blocks c e n f = ∑ v ∈ sample n, joint n c e v * f v.1 v.2 := by
  simp only [conditional_law, binE, iid_payoff, sample, sum_sigma, joint, mul_sum, mul_assoc]

theorem joint_total (n : ℕ) (c e : ℝ) : ∑ v ∈ sample n, joint n c e v = 1 := by
  simpa only [joint_law, mul_one, bin_total] using marginal_coverage c e n (fun _ => 1)

/-- Inclusive tails for equal-tail exact confidence intervals. -/
def lowerTail (n k : ℕ) (p : ℝ) :=
  rank (range (n+1)) (binMass p n) (fun j => j) k

def upperTail (n k : ℕ) (p : ℝ) :=
  rank (range (n+1)) (binMass p n) (fun j => -(j : ℝ)) k

theorem tail_forms (n k : ℕ) (p : ℝ) :
    lowerTail n k p = binE n p (fun j => if j ≤ k then 1 else 0) ∧
    upperTail n k p = binE n p (fun j => if k ≤ j then 1 else 0) := by
  simp [lowerTail, upperTail, rank, binE, iid_payoff, sum_filter]

theorem binE_endpoints (n : ℕ) (f : ℕ → ℝ) : binE n 0 f = f 0 ∧ binE n 1 f = f n := by
  induction n generalizing f with
  | zero => exact ⟨rfl, rfl⟩
  | succ n ih => simp [binE_step, (ih f).1, (ih (fun j => f (j+1))).2]

theorem binE_mono {p q : ℝ} (hp : 0 ≤ p) (hpq : p ≤ q) (hq : q ≤ 1)
    (n : ℕ) (f : ℕ → ℝ) (hf : Monotone f) : binE n p f ≤ binE n q f := by
  induction n generalizing f with
  | zero => exact le_rfl
  | succ n ih =>
    have step := ih (fun j => f (j+1)) (fun _ _ h => hf (Nat.succ_le_succ h))
    have hh : binE n p f ≤ binE n p (fun j => f (j+1)) := by
      apply trials_mono _ _ _ _ (fun j => hf (Nat.le_succ j))
      intro x hx
      have hx' := (List.mem_replicate.mp hx).2
      subst x
      exact ⟨hp, hpq.trans hq⟩
    rw [binE_step, binE_step]
    nlinarith [mul_nonneg (sub_nonneg.mpr hpq) (sub_nonneg.mpr hh),
      mul_nonneg (sub_nonneg.mpr hq) (sub_nonneg.mpr (ih f hf)),
      mul_nonneg (hp.trans hpq) (sub_nonneg.mpr step)]

theorem tail_mono {p q : ℝ} (hp : 0 ≤ p) (hpq : p ≤ q) (hq : q ≤ 1) (n k : ℕ) :
    upperTail n k p ≤ upperTail n k q ∧ lowerTail n k q ≤ lowerTail n k p := by
  rw [(tail_forms n k p).2, (tail_forms n k q).2, (tail_forms n k p).1, (tail_forms n k q).1]
  constructor
  · apply binE_mono hp hpq hq
    intro i j hij
    dsimp only
    split_ifs <;> first | omega | norm_num
  · have h := binE_mono hp hpq hq n (fun j => -(if j ≤ k then (1 : ℝ) else 0)) (by
      intro i j hij
      dsimp only
      split_ifs <;> first | omega | norm_num)
    simpa [binE, iid_payoff, mul_neg, sum_neg_distrib] using h

theorem tail_continuous (n k : ℕ) :
    Continuous (upperTail n k) ∧ Continuous (lowerTail n k) := by
  constructor <;> (first | unfold upperTail rank | unfold lowerTail rank) <;>
    apply continuous_finsetSum <;>
    intro j _ <;> unfold binMass <;> fun_prop

/-- Specification by the manuscript's endpoint equations. -/
def ExactInterval (n k : ℕ) (α l u : ℝ) : Prop :=
  l ∈ Set.Icc (0 : ℝ) 1 ∧ u ∈ Set.Icc (0 : ℝ) 1 ∧
  (if k = 0 then l = 0 else upperTail n k l = α / 2) ∧
  (if k = n then u = 1 else lowerTail n k u = α / 2)

theorem endpoints_exist {n k : ℕ} (hk : k ≤ n) {α : ℝ} (ha : α ∈ Set.Ioo (0 : ℝ) 1) :
    ∃ l u, ExactInterval n k α l u := by
  obtain ⟨hp, hq⟩ := ha
  have left : ∃ l ∈ Set.Icc (0 : ℝ) 1, if k = 0 then l = 0 else upperTail n k l = α / 2 := by
    by_cases h : k = 0
    · exact ⟨0, ⟨le_rfl, zero_le_one⟩, by simp [h]⟩
    simp only [if_neg h]
    apply intermediate_value_Icc zero_le_one (tail_continuous n k).1.continuousOn
    rw [(tail_forms n k 0).2, (tail_forms n k 1).2, (binE_endpoints _ _).1,
      (binE_endpoints _ _).2, if_neg (by omega), if_pos hk]
    constructor <;> linarith
  have right : ∃ u ∈ Set.Icc (0 : ℝ) 1, if k = n then u = 1 else lowerTail n k u = α / 2 := by
    by_cases h : k = n
    · exact ⟨1, ⟨zero_le_one, le_rfl⟩, by simp [h]⟩
    simp only [if_neg h]
    apply intermediate_value_Icc' zero_le_one (tail_continuous n k).2.continuousOn
    rw [(tail_forms n k 0).1, (tail_forms n k 1).1, (binE_endpoints _ _).1,
      (binE_endpoints _ _).2, if_pos (Nat.zero_le _), if_neg (by omega)]
    constructor <;> linarith
  obtain ⟨l, hl, leq⟩ := left
  obtain ⟨u, hu, ueq⟩ := right
  exact ⟨l, u, hl, hu, leq, ueq⟩

theorem zero_trials (α l u : ℝ) : ExactInterval 0 0 α l u ↔ l = 0 ∧ u = 1 := by
  simp only [ExactInterval, if_true]
  constructor
  · exact fun h => h.2.2
  · rintro ⟨rfl, rfl⟩
    exact ⟨⟨le_rfl, zero_le_one⟩, ⟨zero_le_one, le_rfl⟩, rfl, rfl⟩

theorem exact_failure (n : ℕ) (l u : ℕ → ℝ) {α p : ℝ} (ha : 0 ≤ α)
    (hp : p ∈ Set.Icc (0 : ℝ) 1) (h : ∀ k ≤ n, ExactInterval n k α (l k) (u k)) :
    ∑ k ∈ (range (n+1)).filter (fun k => p < l k ∨ u k < p), binMass p n k ≤ α := by
  apply le_trans _ (equal_tail_failure (range (n+1)) (binMass p n)
    (fun j => (j : ℝ)) (bin_nonneg hp n) ha)
  apply sum_le_sum_of_subset_of_nonneg _ (fun k _ _ => bin_nonneg hp n k)
  intro k hk
  obtain ⟨hr, bad⟩ := mem_filter.mp hk
  obtain ⟨hl, hu, he, hf⟩ := h k (Nat.le_of_lt_succ (mem_range.mp hr))
  refine mem_filter.mpr ⟨hr, ?_⟩
  change lowerTail n k p ≤ α / 2 ∨ upperTail n k p ≤ α / 2
  rcases bad with lt | gt
  · split at he
    · exact False.elim ((not_lt.mpr hp.1) (lt.trans_eq he))
    · exact Or.inr ((tail_mono hp.1 lt.le hl.2 n k).1.trans_eq he)
  · split at hf
    · exact False.elim ((not_lt.mpr hp.2) (gt.trans_eq' hf))
    · exact Or.inl ((tail_mono hu.1 gt.le hp.2 n k).2.trans_eq hf)

theorem rectangle_failure (n : ℕ) {c e α β : ℝ}
    (hc : c ∈ Set.Icc (0 : ℝ) 1) (he : e ∈ Set.Icc (0 : ℝ) 1)
    (ha : 0 ≤ α) (hb : 0 ≤ β) (l u : ℕ → ℝ) (a b : ℕ → ℕ → ℝ)
    (hC : ∀ m ≤ n, ExactInterval n m α (l m) (u m))
    (hE : ∀ m ≤ n, ∀ k ≤ m, ExactInterval m k β (a m k) (b m k)) :
    blocks c e n (fun m k =>
      if (c < l m ∨ u m < c) ∨ (e < a m k ∨ b m k < e) then 1 else 0) ≤ α + β := by
  rw [conditional_law, binE, iid_payoff]
  have aux := exact_failure n l u ha hc hC
  rw [sum_filter] at aux
  calc
    _ ≤ ∑ m ∈ range (n+1), binMass c n m * ((if c < l m ∨ u m < c then 1 else 0) + β) := by
      apply sum_le_sum
      intro m hm
      apply mul_le_mul_of_nonneg_left _ (bin_nonneg hc n m)
      have h := exact_failure m (a m) (b m) hb he (hE m (Nat.le_of_lt_succ (mem_range.mp hm)))
      rw [sum_filter] at h
      by_cases hbad : c < l m ∨ u m < c
      · simp [hbad, binE, iid_payoff, bin_total, hb]
      · simpa [hbad, binE, iid_payoff] using h
    _ ≤ α + β := by
      simp only [mul_add, sum_add_distrib, ← sum_mul, bin_total, one_mul]
      simpa using aux

/-- Project the joint acceptance region along any bounded estimand. -/
def region (n : ℕ) (α : ℝ) (v : CountPair) : Set (ℝ × ℝ) :=
  {q | q.1 ∈ Set.Icc (0 : ℝ) 1 ∧ q.2 ∈ Set.Icc (0 : ℝ) 1 ∧
    α < rank (sample n) (joint n q.1 q.2) (joint n q.1 q.2) v}

def projected (Q : Set (ℝ × ℝ)) (f : ℝ × ℝ → ℝ) (x : ℝ) : Prop :=
  sInf (f '' Q) ≤ x ∧ x ≤ sSup (f '' Q)

theorem joint_projection (n : ℕ) {c e α γ : ℝ} (hc : c ∈ Set.Icc (0 : ℝ) 1)
    (he : e ∈ Set.Icc (0 : ℝ) 1) (hg : γ ∈ Set.Icc (0 : ℝ) 1) (ha : 0 ≤ α)
    (bad : Finset CountPair) (hs : bad ⊆ sample n)
    (miss : ∀ v ∈ bad, ¬ (projected (region n α v) Prod.fst c ∧
      projected (region n α v) (fun q => risk γ q.1 q.2) (risk γ c e))) :
    ∑ v ∈ bad, joint n c e v ≤ α := by
  have hw (v : CountPair) : 0 ≤ joint n c e v :=
    mul_nonneg (bin_nonneg hc _ _) (bin_nonneg he _ _)
  apply le_trans _ (superuniform (sample n) (joint n c e) (joint n c e) hw ha)
  apply sum_le_sum_of_subset_of_nonneg _ (fun v _ _ => hw v)
  intro v hv
  refine mem_filter.mpr ⟨hs hv, le_of_not_gt (fun ht => miss v hv ?_)⟩
  have mem : (c, e) ∈ region n α v := ⟨hc, he, ht⟩
  have project (f : ℝ × ℝ → ℝ) (h : ∀ q ∈ region n α v, f q ∈ Set.Icc (0 : ℝ) 1) :
      projected (region n α v) f (f (c, e)) := by
    have hsub : f '' region n α v ⊆ Set.Icc (0 : ℝ) 1 := Set.image_subset_iff.mpr h
    have hm := Set.mem_image_of_mem f mem
    exact ⟨csInf_le (bddBelow_Icc.mono hsub) hm, le_csSup (bddAbove_Icc.mono hsub) hm⟩
  refine ⟨project _ (fun _ h => h.1), project (fun q => risk γ q.1 q.2) ?_⟩
  intro q hq
  obtain ⟨⟨lo, hi⟩, ⟨a, b⟩, _⟩ := hq
  exact ⟨add_nonneg (mul_nonneg hg.1 (sub_nonneg.mpr hi)) (mul_nonneg lo a),
    by unfold risk; nlinarith [mul_nonneg (sub_nonneg.mpr hi) (sub_nonneg.mpr hg.2),
      mul_nonneg lo (sub_nonneg.mpr b)]⟩

section Orbit

variable {I G : Type*} [Fintype I] [DecidableEq G] (group : I → G) (counts : G → ℕ)

/-- The full set of admissible assignments is one orbit under permutations
preserving strata. Match the positive and negative fibers separately. -/
theorem single_orbit (x y : admissibleAssignments group counts) :
    ∃ π : Equiv.Perm I, (∀ i, group (π i) = group i) ∧ (∀ i, y.val (π i) = x.val i) := by
  classical
  let f := fun i => (group i, x.val i)
  let g := fun i => (group i, y.val i)
  have fibers (z : G × Bool) :
      Fintype.card {i // f i = z} = Fintype.card {i // g i = z} := by
    obtain ⟨a, b⟩ := z
    rw [Fintype.card_subtype, Fintype.card_subtype]
    simp only [f, g, Prod.mk.injEq]
    cases b with
    | true => exact (x.property a).trans (y.property a).symm
    | false =>
      have split (v : admissibleAssignments group counts) :=
        card_filter_add_card_filter_not (s := univ.filter fun i => group i = a)
          (fun i => v.val i = true)
      have hx := split x
      have hy := split y
      simp only [filter_filter, Bool.not_eq_true] at hx hy
      rw [x.property a] at hx
      rw [y.property a] at hy
      exact Nat.add_left_cancel (hx.trans hy.symm)
  let e := fun z => Fintype.equivOfCardEq (fibers z)
  let π := (Equiv.sigmaFiberEquiv f).symm.trans
    ((Equiv.sigmaCongrRight e).trans (Equiv.sigmaFiberEquiv g))
  have h (i : I) : g (π i) = f i := (e (f i) ⟨i, rfl⟩).property
  exact ⟨π, fun i => congrArg Prod.fst (h i), fun i => congrArg Prod.snd (h i)⟩

/-- Conditional on public records, counts and frozen guesses, invariance
under each legal permutation implies a superuniform inclusive risk rank. -/
theorem exchangeable_test [Fintype (admissibleAssignments group counts)]
    (w : admissibleAssignments group counts → ℝ) (norm : ∑ x, w x = 1)
    (invariant : ∀ x y (π : Equiv.Perm I), (∀ i, group (π i) = group i) →
      (∀ i, y.val (π i) = x.val i) → w x = w y)
    (guess : I → Option Bool) (γ : ℝ) {α : ℝ} (ha : 0 ≤ α) :
    let s := (univ : Finset (admissibleAssignments group counts))
    let score := fun x : admissibleAssignments group counts => blockRisk guess x.val γ
    ∑ x ∈ s.filter (fun i => ((s.filter fun j => score j ≤ score i).card : ℝ) / s.card ≤ α),
      w x ≤ α := by
  intro s score
  have hw (x : admissibleAssignments group counts) : w x = 1 / s.card := by
    have same (y : admissibleAssignments group counts) : w y = w x := by
      obtain ⟨π, legal, labels⟩ := single_orbit group counts y x
      exact invariant y x π legal labels
    have h : (s.card : ℝ) * w x = 1 := by
      rw [← nsmul_eq_mul, ← sum_const]
      exact (sum_congr (s₁ := s) rfl (fun y _ => (same y).symm)).trans norm
    have hn : (s.card : ℝ) ≠ 0 := left_ne_zero_of_mul_eq_one h
    exact (eq_div_iff hn).mpr ((mul_comm _ _).trans h)
  simp_rw [hw]
  rw [sum_const, nsmul_eq_mul, ← mul_div_assoc, mul_one]
  exact grouped_permutation group counts guess γ s ha

end Orbit

open MeasureTheory

/-- The rejection event in the original spaces, with the same independent seed. -/
theorem seeded_rejection {X Y Z U : Type*} [MeasurableSpace X] [MeasurableSpace Y]
    [MeasurableSpace Z] [MeasurableSpace U] (μ : Measure X) (ν : Measure Y) (seed : Measure U)
    [IsProbabilityMeasure μ] [IsProbabilityMeasure ν] [IsProbabilityMeasure seed]
    (x : X → Z) (y : Y → Z) (hx : Measurable x) (hy : Measurable y)
    (laws : μ.map x = ν.map y) (reject : Z × U → Bool) (hr : Measurable reject) :
    (μ.prod seed) {a | reject (x a.1, a.2) = true} =
    (ν.prod seed) {b | reject (y b.1, b.2) = true} := by
  have h := randomized_nonidentifiability μ ν seed x y laws reject
  have prodX := Measure.map_prod_map μ seed hx (show Measurable (id : U → U) from measurable_id)
  have prodY := Measure.map_prod_map ν seed hy (show Measurable (id : U → U) from measurable_id)
  simp only [Measure.map_id] at prodX prodY
  rw [prodX, prodY, Measure.map_map hr (hx.prodMap measurable_id),
    Measure.map_map hr (hy.prodMap measurable_id)] at h
  have eq := congrArg (fun m : Measure Bool => m {true}) h
  rw [Measure.map_apply (hr.comp (hx.prodMap measurable_id)) (measurableSet_singleton _),
    Measure.map_apply (hr.comp (hy.prodMap measurable_id)) (measurableSet_singleton _)] at eq
  exact eq

end
end QICNLean.Paper10
