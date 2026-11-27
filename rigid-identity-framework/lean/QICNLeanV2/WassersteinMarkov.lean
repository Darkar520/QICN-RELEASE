import Mathlib.Analysis.Convex.StdSimplex
import Mathlib.Topology.MetricSpace.Contracting
import Mathlib.Tactic.FieldSimp
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.NormNum
import Mathlib.Tactic.Ring

/-!
Copyright (c) 2026 QICN-FRAMEWORK. All rights reserved.

# Finite Markov laws in the Kantorovich–Rubinstein metric
-/

namespace QICNLeanV2.WassersteinMarkov

open Finset
open scoped NNReal

noncomputable section

variable {X : Type*} [Fintype X] [MetricSpace X]

/-- Finite probability laws on the ground space. -/
abbrev Law (X : Type*) [Fintype X] := stdSimplex ℝ X

/-- Positive lower separation and a diameter bound, available for every finite
metric ground space. They also quantify equivalence with the coordinate metric. -/
structure Ground (X : Type*) [MetricSpace X] where
  anchor : X
  separation : ℝ
  diameter : ℝ
  sep_pos : 0 < separation
  sep_le_diam : separation ≤ diameter
  separated : ∀ x y : X, x ≠ y → separation ≤ dist x y
  bounded : ∀ x y : X, dist x y ≤ diameter

def test (f : X → ℝ) : Prop := ∀ x y, |f x - f y| ≤ dist x y

def expectation (p : Law X) (f : X → ℝ) : ℝ := ∑ i, p.val i * f i

/-- Kantorovich–Rubinstein dual distance, with the additive constant
eliminated by pinning each Lipschitz test at the ground anchor. -/
def w1 (g : Ground X) (p q : Law X) : ℝ :=
  sSup {z | ∃ f : X → ℝ, f g.anchor = 0 ∧ test f ∧
    z = |expectation p f - expectation q f|}

omit [MetricSpace X] in
theorem expectation_difference (p q : Law X) (f : X → ℝ) :
    expectation p f - expectation q f = ∑ i, (p.val i - q.val i) * f i := by
  simp only [expectation, sub_mul, sum_sub_distrib]

theorem anchored_term (g : Ground X) (p q : Law X) (f : X → ℝ)
    (hzero : f g.anchor = 0) (hf : test f) :
    |expectation p f - expectation q f| ≤
      ∑ i, |p.val i - q.val i| * g.diameter := by
  rw [expectation_difference]
  refine (abs_sum_le_sum_abs _ _).trans (sum_le_sum fun i _ => ?_)
  rw [abs_mul]
  apply mul_le_mul_of_nonneg_left _ (abs_nonneg _)
  simpa [hzero] using (hf i g.anchor).trans (g.bounded i g.anchor)

theorem zero_test (g : Ground X) (p q : Law X) :
    (0 : ℝ) ∈ {z | ∃ f : X → ℝ, f g.anchor = 0 ∧ test f ∧
      z = |expectation p f - expectation q f|} := by
  exact ⟨fun _ => 0, rfl, fun _ _ => by simpa using dist_nonneg, by simp [expectation]⟩

theorem dual_bounded (g : Ground X) (p q : Law X) :
    BddAbove {z | ∃ f : X → ℝ, f g.anchor = 0 ∧ test f ∧
      z = |expectation p f - expectation q f|} :=
  ⟨_, fun _ ⟨f, hzero, hf, hz⟩ => hz ▸ anchored_term g p q f hzero hf⟩

omit [MetricSpace X] in
theorem centered_expectation (p : Law X) (f : X → ℝ) (a : ℝ) :
    expectation p (fun i => f i - a) = expectation p f - a := by
  simp only [expectation, mul_sub, sum_sub_distrib, ← sum_mul, p.property.2, one_mul]

theorem test_le_w1 (g : Ground X) (p q : Law X) (f : X → ℝ) (hf : test f) :
    |expectation p f - expectation q f| ≤ w1 g p q := by
  apply le_csSup (dual_bounded g p q)
  refine ⟨fun i => f i - f g.anchor, sub_self _, ?_, ?_⟩
  · intro i j
    convert hf i j using 2 <;> ring
  · rw [centered_expectation, centered_expectation]
    congr 1
    ring

theorem w1_nonneg (g : Ground X) (p q : Law X) : 0 ≤ w1 g p q :=
  le_csSup (dual_bounded g p q) (zero_test g p q)

theorem w1_self (g : Ground X) (p : Law X) : w1 g p p = 0 := by
  apply le_antisymm _ (w1_nonneg g p p)
  exact csSup_le ⟨0, zero_test g p p⟩ (by rintro _ ⟨f, _, _, rfl⟩; simp)

theorem w1_symm (g : Ground X) (p q : Law X) : w1 g p q = w1 g q p := by
  unfold w1
  congr 1
  ext z
  simp only [Set.mem_setOf_eq]
  simp [abs_sub_comm]

theorem w1_triangle (g : Ground X) (p q r : Law X) :
    w1 g p r ≤ w1 g p q + w1 g q r := by
  apply csSup_le ⟨0, zero_test g p r⟩
  rintro _ ⟨f, _, hf, rfl⟩
  exact (abs_sub_le _ (expectation q f) _).trans
    (add_le_add (test_le_w1 g p q f hf) (test_le_w1 g q r f hf))

theorem w1_upper (g : Ground X) (p q : Law X) :
    w1 g p q ≤ (Fintype.card X : ℝ) * g.diameter * dist p q := by
  apply csSup_le ⟨0, zero_test g p q⟩
  rintro _ ⟨f, hzero, hf, rfl⟩
  refine (anchored_term g p q f hzero hf).trans ?_
  calc
    ∑ i, |p.val i - q.val i| * g.diameter ≤ ∑ _i : X, dist p q * g.diameter := by
      apply sum_le_sum
      intro i _
      apply mul_le_mul_of_nonneg_right _ (g.sep_pos.le.trans g.sep_le_diam)
      simpa only [Subtype.dist_eq, Real.dist_eq] using (dist_le_pi_dist p.val q.val i)
    _ = (Fintype.card X : ℝ) * g.diameter * dist p q := by
      rw [sum_const, card_univ, nsmul_eq_mul]
      ring

theorem w1_lower (g : Ground X) (p q : Law X) :
    g.separation * dist p q ≤ w1 g p q := by
  classical
  have point : ∀ i, g.separation * |p.val i - q.val i| ≤ w1 g p q := by
    intro i
    let f : X → ℝ := fun j => if j = i then g.separation else 0
    have hf : test f := by
      intro x y
      by_cases h : x = y
      · subst y
        simp [dist_self]
      have sep := g.separated x y h
      by_cases hx : x = i <;> by_cases hy : y = i
      · exact (h (hx.trans hy.symm)).elim
      · simpa [f, hx, hy, abs_of_pos g.sep_pos] using sep
      · simpa [f, hx, hy, abs_of_pos g.sep_pos] using sep
      · simpa [f, hx, hy] using (dist_nonneg : 0 ≤ dist x y)
    have h := test_le_w1 g p q f hf
    rw [expectation_difference] at h
    simpa [f, mul_ite, abs_mul, abs_of_pos g.sep_pos, mul_comm] using h
  apply (le_div_iff₀' g.sep_pos).mp
  change dist p.val q.val ≤ w1 g p q / g.separation
  apply (dist_pi_le_iff (div_nonneg (w1_nonneg g p q) g.sep_pos.le)).mpr
  intro i
  rw [Real.dist_eq]
  exact (le_div_iff₀' g.sep_pos).mpr (point i)

@[implicit_reducible]
def lawMetric (g : Ground X) : MetricSpace (Law X) := by
  let c : ℝ := (Fintype.card X : ℝ) * g.diameter
  have hc : 0 < c := by
    haveI : Nonempty X := ⟨g.anchor⟩
    have card : (0 : ℝ) < Fintype.card X := by exact_mod_cast Fintype.card_pos
    exact mul_pos card (g.sep_pos.trans_le g.sep_le_diam)
  refine MetricSpace.ofDistTopology (w1 g) (w1_self g) (w1_symm g) (w1_triangle g) ?_ ?_
  · intro s
    rw [Metric.isOpen_iff]
    constructor
    · intro h p hp
      obtain ⟨ε, hε, hball⟩ := h p hp
      refine ⟨g.separation * ε, mul_pos g.sep_pos hε, fun q hq => hball ?_⟩
      rw [Metric.mem_ball, dist_comm]
      exact lt_of_mul_lt_mul_left ((w1_lower g p q).trans_lt hq) g.sep_pos.le
    · intro h p hp
      obtain ⟨ε, hε, hball⟩ := h p hp
      refine ⟨ε / c, div_pos hε hc, fun q hq => hball q ?_⟩
      rw [Metric.mem_ball, dist_comm] at hq
      exact (w1_upper g p q).trans_lt ((lt_div_iff₀' hc).mp hq)
  · intro p q h
    apply dist_eq_zero.mp
    have z := (w1_lower g p q).trans (le_of_eq h)
    have pos := g.sep_pos
    apply le_antisymm _ dist_nonneg
    by_contra! positive
    exact (not_lt_of_ge z) (mul_pos pos positive)

/-- A stochastic transition matrix represented by its probability rows. -/
abbrev Kernel (X : Type*) [Fintype X] := X → Law X

def evolve (K : Kernel X) (p : Law X) : Law X := by
  refine ⟨fun j => ∑ i, p.val i * (K i).val j, fun j => ?_, ?_⟩
  · exact sum_nonneg fun i _ => mul_nonneg (p.property.1 i) ((K i).property.1 j)
  · change ∑ j, ∑ i, p.val i * (K i).val j = 1
    rw [sum_comm]
    calc
      ∑ i, ∑ j, p.val i * (K i).val j = ∑ i, p.val i := by
        apply sum_congr rfl
        intro i _
        rw [← mul_sum, (K i).property.2, mul_one]
      _ = 1 := p.property.2

omit [MetricSpace X] in
theorem expectation_evolve (K : Kernel X) (p : Law X) (f : X → ℝ) :
    expectation (evolve K p) f = expectation p (fun i => expectation (K i) f) := by
  simp only [expectation, evolve, sum_mul, mul_sum]
  rw [sum_comm]
  simp only [mul_assoc]

/-- A rowwise Dobrushin coefficient controls arbitrary probability mixtures. -/
theorem dobrushin (g : Ground X) (K : Kernel X) (q : ℝ) (hq0 : 0 ≤ q)
    (rows : ∀ i j, w1 g (K i) (K j) ≤ q * dist i j) (p p' : Law X) :
    w1 g (evolve K p) (evolve K p') ≤ q * w1 g p p' := by
  rcases hq0.eq_or_lt with hzero | hq
  · subst q
    have constant (i : X) : K i = K g.anchor := by
      have equal : w1 g (K i) (K g.anchor) = 0 :=
        le_antisymm (by simpa using rows i g.anchor) (w1_nonneg g _ _)
      exact (lawMetric g).eq_of_dist_eq_zero equal
    apply csSup_le ⟨0, zero_test g _ _⟩
    rintro _ ⟨f, _, _, rfl⟩
    rw [expectation_evolve, expectation_evolve]
    have mean (s : Law X) : expectation s (fun i => expectation (K i) f) =
        expectation (K g.anchor) f := by
      simp only [expectation, constant, ← sum_mul, s.property.2, one_mul]
    rw [mean, mean]
    simp
  apply csSup_le ⟨0, zero_test g _ _⟩
  rintro _ ⟨f, _, hf, rfl⟩
  let h : X → ℝ := fun i => expectation (K i) f / q
  have lip : test h := by
    intro i j
    simp only [h, ← sub_div, abs_div, abs_of_pos hq]
    exact (div_le_iff₀ hq).mpr
      ((test_le_w1 g _ _ f hf).trans (by simpa [mul_comm] using rows i j))
  have scaled (s : Law X) : expectation s (fun i => expectation (K i) f) =
      q * expectation s h := by
    calc
      expectation s (fun i => expectation (K i) f) = ∑ i, q * (s.val i * h i) := by
        apply sum_congr rfl
        intro i _
        change s.val i * expectation (K i) f = q * (s.val i * (expectation (K i) f / q))
        field_simp [ne_of_gt hq]
      _ = q * expectation s h := by
        change (∑ i, q * (s.val i * h i)) = q * ∑ i, s.val i * h i
        rw [mul_sum]
  rw [expectation_evolve, expectation_evolve, scaled, scaled, ← mul_sub, abs_mul, abs_of_pos hq]
  exact mul_le_mul_of_nonneg_left (test_le_w1 g p p' h lip) hq.le

theorem invariant_exists_unique (g : Ground X) (K : Kernel X) (q : ℝ≥0)
    (hq : q < 1)
    (rows : ∀ i j, w1 g (K i) (K j) ≤ (q : ℝ) * dist i j) :
    ∃! p : Law X, evolve K p = p := by
  classical
  let m := lawMetric g
  letI : MetricSpace (Law X) := m
  letI : PseudoMetricSpace (Law X) := m.toPseudoMetricSpace
  letI : EMetricSpace (Law X) := m.toEMetricSpace
  letI : UniformSpace (Law X) := m.toUniformSpace
  have compact : @CompactSpace (Law X) m.toUniformSpace.toTopologicalSpace :=
    isCompact_iff_compactSpace.mp (isCompact_stdSimplex ℝ X)
  haveI : @CompleteSpace (Law X) m.toUniformSpace := @complete_of_compact _ _ compact
  haveI : Nonempty (Law X) := ⟨⟨_, single_mem_stdSimplex ℝ g.anchor⟩⟩
  have contract : ContractingWith q (evolve K) := by
    refine ⟨hq, LipschitzWith.of_dist_le_mul fun p p' => ?_⟩
    change w1 g (evolve K p) (evolve K p') ≤ (q : ℝ) * w1 g p p'
    exact dobrushin g K q q.coe_nonneg rows p p'
  let p := contract.fixedPoint
  refine ⟨p, contract.fixedPoint_isFixedPt.eq, fun p' hp' => ?_⟩
  exact contract.fixedPoint_unique hp'

theorem row_defect_bound (g : Ground X) (K L : Kernel X) (δ : ℝ)
    (defect : ∀ i, w1 g (K i) (L i) ≤ δ) (p : Law X) :
    w1 g (evolve K p) (evolve L p) ≤ δ := by
  apply csSup_le ⟨0, zero_test g _ _⟩
  rintro _ ⟨f, _, hf, rfl⟩
  rw [expectation_evolve, expectation_evolve]
  have diff : expectation p (fun i => expectation (K i) f) -
      expectation p (fun i => expectation (L i) f) =
        ∑ i, p.val i * (expectation (K i) f - expectation (L i) f) := by
    change (∑ i, p.val i * expectation (K i) f) -
      (∑ i, p.val i * expectation (L i) f) =
        ∑ i, p.val i * (expectation (K i) f - expectation (L i) f)
    rw [← sum_sub_distrib]
    exact sum_congr rfl fun i _ => (mul_sub _ _ _).symm
  rw [diff]
  refine (abs_sum_le_sum_abs _ _).trans ?_
  calc
    ∑ i, |p.val i * (expectation (K i) f - expectation (L i) f)| ≤
        ∑ i, p.val i * δ := by
      apply sum_le_sum
      intro i _
      rw [abs_mul, abs_of_nonneg (p.property.1 i)]
      exact mul_le_mul_of_nonneg_left ((test_le_w1 g _ _ f hf).trans (defect i))
        (p.property.1 i)
    _ = δ := by rw [← sum_mul, p.property.2, one_mul]

/-- Perturbation inequality for invariant laws under two possibly distinct
kernels, with a uniform bound on the discrepancy of their rows. -/
theorem stationary_perturbation (g : Ground X) (K L : Kernel X) (q δ : ℝ)
    (hq0 : 0 ≤ q) (hq : q < 1)
    (rows : ∀ i j, w1 g (K i) (K j) ≤ q * dist i j)
    (defect : ∀ i, w1 g (K i) (L i) ≤ δ)
    (p p' : Law X) (hp : evolve K p = p) (hp' : evolve L p' = p') :
    w1 g p p' ≤ δ / (1 - q) := by
  have h := (w1_triangle g (evolve K p) (evolve K p') (evolve L p')).trans
    (add_le_add (dobrushin g K q hq0 rows p p') (row_defect_bound g K L δ defect p'))
  rw [hp, hp'] at h
  apply (le_div_iff₀ (sub_pos.mpr hq)).mpr
  linarith

end

end QICNLeanV2.WassersteinMarkov
