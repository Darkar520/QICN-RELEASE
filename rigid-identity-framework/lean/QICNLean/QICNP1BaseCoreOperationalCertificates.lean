import QICNLean.QICNP0D3StoneDiracClosureAndGrammar
import QICNLean.QICNP1BaseCoreFiniteCodesAndBridge

-- Released under the MIT license.
set_option linter.style.header false in
/-!
Copyright (c) 2026 QICN-FRAMEWORK. All rights reserved.

# BaseCore. Common supports, decoder certification and falsification

BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER
external_support_certified=false · external_holdout_used=false · human_review_signed=false
-/

namespace QICNLean.P1.BaseCoreOperationalCertificates

noncomputable section

open QICNLean.PaperVPredicates Set Filter
open scoped Topology

abbrev Index := Fin 6

/-- The candidate packages a support, the margin vector and the stored witnesses. -/
def valid {S A : Type*} (P : S → A → Index → Prop) (s : S) (a : A) := ∀ i, P s a i

def member {S A : Type*} (P : S → A → Index → Prop) (s : S) := ∃ a, valid P s a

def reduced {S A : Type*} (P : S → A → Index → Prop) (J : Set Index) (s : S) :=
  ∃ a, ∀ i ∈ J, P s a i

section Logic
variable {S A : Type*} (P : S → A → Index → Prop) (s : S)

theorem prop_invariant_necessity {i : Index} (fail : ∀ a, ¬ P s a i) : ¬ member P s :=
  fun ⟨a, h⟩ => fail a (h i)

theorem prop_ablation_prediction (transport : A → A) (a : A) (t : S)
    (failed : ∃ i, ¬ P t (transport a) i) : ¬ valid P t (transport a) := by
  obtain ⟨i, hi⟩ := failed
  exact fun h => hi (h i)

theorem replacement_control :
    ∃ (Q : Bool → Bool → Index → Prop) (a : Bool),
      valid Q false a ∧ ¬ valid Q true a ∧ member Q true := by
  let Q := fun s a (i : Index) => s = false ∨ a = true ∨ i ≠ 4
  exact ⟨Q, false, fun _ => Or.inl rfl, fun h => (by decide : ¬ Q true false 4) (h 4),
    true, fun _ => Or.inr (Or.inl rfl)⟩

def flag (s : S) : ℕ := by
  classical
  exact if member P s then 1 else 0

def certifiedPartition (s : S) (defined : A → Prop) := ∃ a, valid P s a ∧ defined a

theorem prop_complexity_only_negative_control (defined : A → Prop) (bad : ∀ a, ∃ i, ¬ P s a i) :
    flag P s = 0 ∧ ¬ member P s ∧ ¬ certifiedPartition P s defined := by
  have fail : ¬ member P s := by
    rintro ⟨a, ha⟩
    obtain ⟨i, hi⟩ := bad a
    exact hi (ha i)
  exact ⟨if_neg fail, fail, fun ⟨a, ha, _⟩ => fail ⟨a, ha⟩⟩

theorem thm_rupture (i : Index) (a : A) :
    ((∀ b, ¬ P s b i) → ¬ member P s) ∧ (¬ P s a i → ¬ valid P s a) ∧
    (¬ P s a i → member P s → ∃ b, b ≠ a ∧ valid P s b) := by
  refine ⟨prop_invariant_necessity P s, fun fail h => fail (h i), ?_⟩
  rintro fail ⟨b, hb⟩
  exact ⟨b, fun eq => fail (eq ▸ hb i), hb⟩

def singleRupture (i : Index) :=
  (∀ a, ¬ P s a i) ∧ ∃ a, ∀ j, j ≠ i → P s a j

theorem single_rupture_false_positive (i : Index) (w : singleRupture P s i) :
    reduced P {i}ᶜ s ∧ ¬ member P s :=
  ⟨w.2, prop_invariant_necessity P s w.1⟩

theorem thm_invariant_basis_minimality (U : Set S)
    (w : ∀ i, ∃ t ∈ U, singleRupture P t i) (J : Set Index) (strict : J ⊂ univ) :
    ∃ t ∈ U, reduced P J t ∧ ¬ member P t := by
  obtain ⟨i, _, hi⟩ := Set.not_subset.mp strict.2
  obtain ⟨t, ht, h⟩ := w i
  obtain ⟨a, ha⟩ := h.2
  exact ⟨t, ht, ⟨a, fun j hj => ha j (fun eq => hi (eq ▸ hj))⟩,
    prop_invariant_necessity P t h.1⟩

theorem prop_continuity_nonnull_relevance
    (separation : A → Set ℝ) (stable : A → Prop)
    (diff : ∀ a, P s a 4 → (∃ d ∈ separation a, 0 < d) ∧ ¬ stable a) :
    ((∀ a, ¬ P s a 3) ∨ (∀ a, ¬ P s a 4) → ¬ member P s) ∧
    (∀ a, (∀ d ∈ separation a, d = 0) ∨ stable a → ¬ P s a 4) ∧
    (∀ d margin : ℝ, 0 < d → d < margin → ¬ margin ≤ d ∧ ∃ m, 0 < m ∧ m ≤ d) := by
  refine ⟨fun h => h.elim (prop_invariant_necessity P s) (prop_invariant_necessity P s),
    ?_, fun d _ pos lt => ⟨lt.not_ge, d, pos, le_rfl⟩⟩
  intro a bad ha
  obtain ⟨⟨d, hd, pos⟩, no⟩ := diff a ha
  exact bad.elim (fun z => pos.ne' (z d hd)) no

theorem shrinking_margin_control :
    (∀ n : ℕ, 0 < (1 / 2 : ℝ) ^ n) ∧
    Tendsto (fun n : ℕ => (1 / 2 : ℝ) ^ n) atTop (𝓝 0) :=
  ⟨fun _ => by positivity, tendsto_pow_atTop_nhds_zero_of_lt_one (by norm_num) (by norm_num)⟩

end Logic

/- The six positions specialize to the existing controlled system, support and margins. -/
section Concrete
variable {X U I : Type*} {Y : I → Type*} [MetricSpace X] [∀ i, MetricSpace (Y i)]
    (S : AdmissibleSystem X U I Y)

def predicates (c : Set X × MarginVector) : Index → Prop :=
  ![SatisfiesIper S c.1 c.2.deltaPer, SatisfiesIri S c.1 c.2.deltaRi,
    SatisfiesIint S c.1 c.2.deltaInt, SatisfiesIcont S c.1 c.2.deltaCont,
    SatisfiesIdiff S c.1 c.2.deltaDiff, SatisfiesIleg S c.1]

theorem common_support (A : Set X) (m : MarginVector) :
    valid predicates S (A, m) ↔ SatisfiesCop S A m := by
  constructor
  · exact fun h => ⟨h 0, h 1, h 2, h 3, h 4, h 5⟩
  · intro h i
    fin_cases i
    · exact h.p1_iper
    · exact h.p2_iri
    · exact h.p3_iint
    · exact h.p4_icont
    · exact h.p5_idiff
    · exact h.p6_ileg

end Concrete

section Decoder
variable {A J C R : Type*} (label : J → A → C) (cell : J → A → R)
    (matchCell : J → R → R → Prop)

/-- An index combines an admitted decoder, time horizon and intervention schedule. -/
def indist (x y : A) :=
  ∀ j, label j x = label j y ∧ matchCell j (cell j x) (cell j y)

theorem prop_qop_welldefined (closed : ∀ j, Equivalence (matchCell j)) :
    Equivalence (indist label cell matchCell) := by
  refine ⟨fun _ j => ⟨rfl, (closed j).refl _⟩, ?_, ?_⟩
  · exact fun h j => ⟨(h j).1.symm, (closed j).symm (h j).2⟩
  · exact fun h k j => ⟨(h j).1.trans (k j).1, (closed j).trans (h j).2 (k j).2⟩

theorem certified_criterion_membership {S : Type*} {T : Type*}
    (P : S → T → Index → Prop) (s : S) (a : T) (margin : Index → ℝ)
    (evidence : ∀ i, 0 < margin i → P s a i) (positive : ∀ i, 0 < margin i)
    (closed : ∀ j, Equivalence (matchCell j)) :
    member P s ∧ certifiedPartition P s (fun _ => Equivalence (indist label cell matchCell)) :=
  ⟨⟨a, fun i => evidence i (positive i)⟩, a, fun i => evidence i (positive i),
    prop_qop_welldefined label cell matchCell closed⟩

end Decoder

theorem prop_integrity_first {K : Type*} (checks : K → Prop) [Decidable (∀ k, checks k)]
    (p α : ℝ) (support : Prop) [Decidable support] (bad : ∃ k, ¬ checks k) :
    let pass := if ∀ k, checks k then (1 : ℕ) else 0
    pass * (if p ≤ α then 1 else 0) = 0 ∧ pass * (if support then 1 else 0) = 0 := by
  obtain ⟨k, hk⟩ := bad
  simp [show ¬ ∀ i, checks i from fun h => hk (h k)]

/- Two clean signals ±1, sign decoder, deterministic sham and single intervention.
   true switches the target but compresses both classes to false. -/
def sampleLabel (x : ℝ) : Prop := 0 ≤ x

def trials (switched : Bool) : Index → Prop :=
  ![(2 : ℝ) ≤ |1 - (-1)|,
    ∀ x : ℝ, (x = -1 ∨ x = 1) → ∀ y : ℝ, |y - x| ≤ 1 / 2 → (sampleLabel y ↔ sampleLabel x),
    ∀ x : ℝ, ∀ t : ℕ, sampleLabel (x + t * 0) ↔ sampleLabel x,
    (if switched then (1 : ℝ) else -1) ≥ 0,
    ¬ sampleLabel (-1),
    ∀ c : Bool, (if switched then false else c) = c]

theorem prop_legibility (i : Index) :
    ∃ b, trials b i ∧ ¬ ∀ j, trials b j := by
  have bad : ¬ ∀ j, trials false j := by
    intro h
    have h4 : (-1 : ℝ) ≥ 0 := h 3
    norm_num at h4
  by_cases h : i = 3
  · subst i
    refine ⟨true, show (1 : ℝ) ≥ 0 by norm_num, ?_⟩
    intro all
    exact Bool.false_ne_true (all 5 true)
  refine ⟨false, ?_, bad⟩
  fin_cases i
  · change (2 : ℝ) ≤ |1 - (-1)|
    norm_num
  · intro x hx y hy
    unfold sampleLabel
    rcases abs_le.mp hy with ⟨l, u⟩
    rcases hx with rfl | rfl <;> constructor <;> intro h' <;> linarith
  · intro x t
    simp
  · exact False.elim (h rfl)
  · change ¬ (0 ≤ (-1 : ℝ))
    norm_num
  · exact fun _ => rfl

theorem prop_legibility_dependence {T : Type*} (clauses : T → Index → Prop) (a : T) :
    ((∃ i, ¬ clauses a i) → ¬ ∀ i, clauses a i) ∧
    ((¬ ∃ b, ∀ i, clauses b i) ↔ ∀ b, ∃ i, ¬ clauses b i) := by
  simp only [not_exists, not_forall]
  exact ⟨id, trivial⟩

theorem code_cardinality {C : Type*} [MetricSpace C] (A : Finset C) (B : ℕ)
    (encode : C → Fin (2 ^ B)) (decode : Fin (2 ^ B) → C) (σ : ℝ)
    (sep : ∀ x ∈ A, ∀ y ∈ A, x ≠ y → σ ≤ dist x y)
    (fine : ∀ x ∈ A, dist (decode (encode x)) x < σ / 2) : A.card ≤ 2 ^ B := by
  suffices A.card ≤ (Finset.univ : Finset (Fin (2 ^ B))).card by simpa using this
  apply Finset.card_le_card_of_injOn encode (fun _ _ => Finset.mem_univ _)
  intro x hx y hy eq
  by_contra ne
  have h := fine x hx
  rw [eq, dist_comm] at h
  linarith [dist_triangle x (decode (encode y)) y, sep x hx y hy ne, fine y hy]

section Margins

variable {Z : Type*} [MetricSpace Z] (f : Index → Z → ℝ) (k : Index → ℝ)
    (m : Z → ℝ) (L : ℝ)

theorem minimum_lipschitz (minima : ∀ z, IsLeast (range fun i => f i z) (m z))
    (maximal : IsGreatest (range k) L)
    (lip : ∀ i x y, |f i x - f i y| ≤ k i * dist x y) (x y : Z) :
    |m x - m y| ≤ L * dist x y := by
  have aux (a b : Z) : m a - m b ≤ L * dist a b := by
    obtain ⟨i, hi⟩ := (minima b).1
    calc
      _ ≤ f i a - f i b := sub_le_sub ((minima a).2 ⟨i, rfl⟩) hi.le
      _ ≤ _ := (le_abs_self _).trans ((lip i a b).trans
        (mul_le_mul_of_nonneg_right (maximal.2 ⟨i, rfl⟩) dist_nonneg))
  have h := aux y x
  rw [dist_comm] at h
  exact abs_le.mpr ⟨by linarith, aux x y⟩

theorem prop_threshold_sensitive_boundary (minima : ∀ z, IsLeast (range fun i => f i z) (m z))
    (maximal : IsGreatest (range k) L) (pos : ∀ i, 0 ≤ k i)
    (lip : ∀ i x y, |f i x - f i y| ≤ k i * dist x y) (x y : Z) (r : ℝ) (h : dist x y ≤ r) :
    (L * r < m x → ∀ i, 0 < f i y) ∧ (m x < -(L * r) → ¬ ∀ i, 0 < f i y) := by
  have lb := (pos 0).trans (maximal.2 ⟨0, rfl⟩)
  have est := (minimum_lipschitz f k m L minima maximal lip x y).trans
    (mul_le_mul_of_nonneg_left h lb)
  obtain ⟨lo, hi⟩ := abs_le.mp est
  constructor
  · intro pass i
    exact lt_of_lt_of_le (by linarith : 0 < m y) ((minima y).2 ⟨i, rfl⟩)
  · intro fail hy
    obtain ⟨i, hi'⟩ := (minima y).1
    linarith [hy i]

theorem threshold_band (score : ℝ → ℝ) (x x₀ y s η r : ℝ)
    (hs : 0 < s) (hl : 0 ≤ L) (root : score x₀ = 0)
    (slope : s * |x - x₀| ≤ |score x - score x₀|)
    (lip : |score x - score y| ≤ L * |x - y|) (d : |x - y| ≤ r)
    (ambiguous : |score y| ≤ η) : |x - x₀| ≤ (η + L * r) / s := by
  rw [root, sub_zero] at slope
  rw [le_div_iff₀ hs, mul_comm]
  linarith [lip.trans (mul_le_mul_of_nonneg_left d hl), abs_sub_abs_le_abs_sub (score x) (score y)]

theorem flat_control (width : ℝ) :
    ∃ x : ℝ, width < |x - 0| ∧ |(fun _ : ℝ => (0 : ℝ)) x| ≤ 0 := by
  exact ⟨width + 1, by rw [sub_zero]; exact (lt_add_one _).trans_le (le_abs_self _),
    by norm_num⟩

end Margins

end

end QICNLean.P1.BaseCoreOperationalCertificates
