import QICNLean.QICNP0D1BudgetPrefixAndForwardObstructions
import QICNLean.QICNP0A2IrreducibleObservationAndBridgeIdentity
import QICNLean.QICNP0B3WedgeMetricSectorAndResistanceFamily
import QICNLean.QICNP0C2AtomicityCantorWedgeAndInfo

-- Released under the MIT license.
set_option linter.style.header false in
/-!
Copyright (c) 2026 QICN-FRAMEWORK. All rights reserved.

# Paper 1. Controlled systems, rigidity, causality and conditional entropy

A total transition law determines all its unrestricted runs. With a separately declared
family, conjugacy of the law alone need not preserve the existence of a moving run.
The example uses every initial state and every input stream on both sides. Each family
includes every run allowed by its specified controls. Time and state domains are explicit.

BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER
external_support_certified=false · external_holdout_used=false · human_review_signed=false
-/

namespace QICNLean.P1.Paper1SystemsAndInformation

abbrev Family (X E : Type) := (ℕ → X) → (ℕ → E) → Prop

variable {X E Y D : Type}

def follows (F : X → E → X) (x : ℕ → X) (u : ℕ → E) : Prop :=
  ∀ n, x (n + 1) = F (x n) (u n)

def legal (F : X → E → X) (H : Family X E) : Prop :=
  ∀ x u, H x u → follows F x u

def realizes (H : Family X E) : Prop :=
  (∀ a : X, ∃ x u, H x u ∧ x 0 = a) ∧ (∀ u : ℕ → E, ∃ x, H x u)

/-- States take values in the admissible state type at every natural time. -/
def R0 (F : X → E → X) (H : Family X E) : Prop :=
  Nonempty X ∧ legal F H ∧ (∃ e x y, F x e ≠ F y e) ∧
    ∃ x u, H x u ∧ ∃ i j, x i ≠ x j

def familyOf (F : X → E → X) (allowed : X → E → Prop) : Family X E :=
  fun x u => follows F x u ∧ ∀ n, allowed (x n) (u n)

/-- The first bit selects a fixed input. The other input toggles the second bit. -/
abbrev State := Option (Bool × Bool)

def step : State → Bool → State
  | none, _ => none
  | some (a, b), e => some (a, if e = a then b else !b)

def quiet : State → Bool → Prop
  | none, _ => True
  | some (a, _), e => e = a

def freeRuns := familyOf step (fun _ _ => True)
def quietRuns := familyOf step quiet

theorem admissible_step_fixed {s : State} {e : Bool} (h : quiet s e) : step s e = s := by
  rcases s with _ | ⟨a, b⟩
  · rfl
  · change e = a at h
    simp [step, h]

theorem quiet_realizes : realizes quietRuns := by
  constructor
  · intro s
    obtain ⟨e, he⟩ : ∃ e, quiet s e := by
      rcases s with _ | ⟨a, b⟩
      · exact ⟨false, trivial⟩
      · exact ⟨a, rfl⟩
    exact ⟨fun _ => s, fun _ => e, ⟨fun _ => (admissible_step_fixed he).symm, fun _ => he⟩, rfl⟩
  · exact fun _ => ⟨fun _ => none, fun _ => rfl, fun _ => trivial⟩

theorem quiet_subset {x : ℕ → State} {u : ℕ → Bool} (h : quietRuns x u) :
    freeRuns x u :=
  ⟨h.1, fun _ => trivial⟩

theorem free_realizes : realizes freeRuns := by
  constructor
  · intro s
    obtain ⟨x, u, hx, hs⟩ := quiet_realizes.1 s
    exact ⟨x, u, quiet_subset hx, hs⟩
  · intro u
    obtain ⟨x, hx⟩ := quiet_realizes.2 u
    exact ⟨x, quiet_subset hx⟩

/-- The nonfactorization witness uses two admissible pairs even under the restriction. -/
theorem common_witness :
    ∃ e s t, quiet s e ∧ quiet t e ∧ step s e ≠ step t e :=
  ⟨false, some (false, false), some (false, true), rfl, rfl, by decide⟩

def cycle : ℕ → State
  | 0 => some (false, false)
  | n + 1 => step (cycle n) true

theorem free_R0 : R0 step freeRuns := by
  obtain ⟨e, s, t, _, _, h⟩ := common_witness
  exact ⟨⟨none⟩, fun _ _ hx => hx.1, ⟨e, s, t, h⟩,
    cycle, fun _ => true, ⟨fun _ => rfl, fun _ => trivial⟩, 0, 1, by decide⟩

theorem quiet_constant {x : ℕ → State} {u : ℕ → Bool} (hx : quietRuns x u) (n : ℕ) :
    x n = x 0 := by
  induction n with
  | zero => rfl
  | succ n ih => exact (hx.1 n).trans ((admissible_step_fixed (hx.2 n)).trans ih)

theorem quiet_not_R0 : ¬ R0 step quietRuns := by
  rintro ⟨_, _, _, x, u, hx, i, j, hne⟩
  exact hne ((quiet_constant hx i).trans (quiet_constant hx j).symm)

/-- Negation of the implication from the displayed hypotheses alone for declared families. -/
theorem prop_a0_closed_law_only_refuted :
    ¬ ∀ (F G : State → Bool → State) (H K : Family State Bool)
      (h : State ≃ State) (v : Bool ≃ Bool),
      legal F H → legal G K → realizes H → realizes K →
      (∀ s e, G (h s) (v e) = h (F s e)) → (R0 F H ↔ R0 G K) := by
  intro universal
  exact quiet_not_R0 ((universal step step freeRuns quietRuns (Equiv.refl _) (Equiv.refl _)
    (fun _ _ hx => hx.1) (fun _ _ hx => hx.1) free_realizes quiet_realizes
    (fun _ _ => rfl)).mp free_R0)

/-- Positive control. The declared families are carried along by the bijections. -/
theorem R0_transport {F : X → E → X} {G : Y → D → Y} {H : Family X E} {K : Family Y D}
    (h : X ≃ Y) (v : E ≃ D) (law : ∀ s e, G (h s) (v e) = h (F s e))
    (runs : ∀ x u, H x u ↔ K (h ∘ x) (v ∘ u)) : R0 F H ↔ R0 G K := by
  have invLaw (s : Y) (e : D) : F (h.symm s) (v.symm e) = h.symm (G s e) := by
    apply h.injective
    rw [← law, h.apply_symm_apply, h.apply_symm_apply, v.apply_symm_apply]
  have back (x : ℕ → Y) (u : ℕ → D) : H (h.symm ∘ x) (v.symm ∘ u) ↔ K x u := by
    rw [runs]
    simp [Function.comp_def]
  constructor
  · rintro ⟨⟨s⟩, hF, ⟨e, a, b, hab⟩, x, u, hx, i, j, hij⟩
    refine ⟨⟨h s⟩, ?_, ⟨v e, h a, h b, ?_⟩, h ∘ x, v ∘ u, (runs x u).mp hx,
      i, j, h.injective.ne hij⟩
    · intro y w hy n
      apply h.symm.injective
      rw [← invLaw]
      exact hF _ _ ((back y w).mpr hy) n
    · rw [law, law]
      exact h.injective.ne hab
  · rintro ⟨⟨s⟩, hG, ⟨e, a, b, hab⟩, y, w, hy, i, j, hij⟩
    refine ⟨⟨h.symm s⟩, ?_, ⟨v.symm e, h.symm a, h.symm b, ?_⟩,
      h.symm ∘ y, v.symm ∘ w, (back y w).mpr hy, i, j, h.symm.injective.ne hij⟩
    · intro x u hx n
      apply h.injective
      rw [← law]
      exact hG _ _ ((runs x u).mp hx) n
    · rw [invLaw, invLaw]
      exact h.symm.injective.ne hab

/-- If the family is every solution, transport follows from the equation alone. -/
theorem R0_unrestricted {F : X → E → X} {G : Y → D → Y}
    (h : X ≃ Y) (v : E ≃ D) (law : ∀ s e, G (h s) (v e) = h (F s e)) :
    R0 F (follows F) ↔ R0 G (follows G) := by
  apply R0_transport h v law
  intro x u
  simp only [follows, Function.comp_apply, law, EmbeddingLike.apply_eq_iff_eq]

open QICNLean.P0A.FoundationsAndBridge QICNLean.P0B.WedgeAndSectorResistance
open QICNLean.M5ExactMatchBridge Set Filter
open scoped ENNReal Topology

noncomputable section
universe u v

theorem necessity_of_retroinduction {S : ℕ → Type u} (p : (n : ℕ) → S (n + 1) → S n)
    (nondeg : ∀ t, ¬ Function.Bijective (eval p t))
    (f : (n : ℕ) → S n → S (n + 1)) (sectionLaw : ∀ n s, p n (f n s) = s) :
    ∃ x : ProjectiveHistories p, ¬ ∀ n, x.val (n + 1) = f n (x.val n) := by
  apply P0D.BudgetPrefixAndForwardObstructions.thm_paper1_noprogressive p _ f sectionLaw
  intro inj
  apply nondeg 0
  refine ⟨inj, fun s => ?_⟩
  let x : (n : ℕ) → S n := Nat.rec (motive := S) s f
  exact ⟨⟨x, fun n => sectionLaw n (x n)⟩, rfl⟩

section Channels

variable {H : Type u} {Z : Type v} [EMetricSpace Z]
    (C : ConnectedOperatingChannel H Z) (ccr : channelSectorMass C = ⊤)
include ccr

theorem thm_uniqueness (x y : H) :
    Metric.hausdorffEDist (C.assign x) (C.assign y) = 0 ∧
    closure (C.assign x) = closure (C.assign y) := by
  have h := (lem_bridge_identity_channel_unique C ccr x y).1
  exact ⟨h, Metric.hausdorffEDist_zero_iff_closure_eq_closure.mp h⟩

theorem cor_nodup (x y : H) :
    ¬ 0 < Metric.hausdorffEDist (C.assign x) (C.assign y) :=
  (thm_uniqueness C ccr x y).1.not_gt

theorem cor_identity_forcing [Nonempty H] (hc : ∀ x, IsClosed (C.assign x)) :
    ∃! A : Set Z, ∀ x, C.assign x = A := by
  obtain ⟨y⟩ := ‹Nonempty H›
  exact ⟨C.assign y, fun x => (lem_bridge_identity_channel_unique C ccr x y).2 (hc x) (hc y),
    fun _ ha => (ha y).symm⟩

theorem conditional_attraction {I : Type*} [MetricSpace I] [CompleteSpace I] [Nonempty I]
    (T : I → I) {q : NNReal} (ht : ContractingWith q T) :
    ∃! a, T a = a ∧ ∀ x, Tendsto (fun n : ℕ => T^[n] x) atTop (𝓝 a) :=
  (lem_bridge_identity_contraction_attraction C ccr T ht).1

end Channels

theorem prop_cardinality {J Z : Type u} [EMetricSpace Z] {H : J → Type v}
    (C : ∀ j, ConnectedOperatingChannel (H j) Z)
    (ccr : ∀ j, channelSectorMass (C j) = ⊤) (realized : ∀ j, Nonempty (H j)) :
    ∃ f : J → Set Z, (∀ j x, f j = closure ((C j).assign x)) ∧
      Cardinal.mk (range f) ≤ Cardinal.mk J ∧
      (Function.Injective f ↔ ∀ i j, i ≠ j → ∀ x y,
        closure ((C i).assign x) ≠ closure ((C j).assign y)) := by
  let pick := fun j => Classical.choice (realized j)
  let f := fun j => closure ((C j).assign (pick j))
  have he (j) (x : H j) : f j = closure ((C j).assign x) :=
    (thm_uniqueness (C j) (ccr j) _ x).2
  refine ⟨f, he, Cardinal.mk_range_le, ?_⟩
  constructor
  · intro inj i j h x y
    rw [← he i x, ← he j y]
    exact inj.ne h
  · intro diff i j eq
    by_contra ne
    exact diff i j ne (pick i) (pick j) eq

section Resistance
variable {Z : Type u} [EMetricSpace Z] {Ω : Type v} (S : InterventionSector Z Ω)

/-- The perturbation size is the declared weighted cost in the common sector. -/
def rigidityDegree : ℝ≥0∞ :=
  sSup {r | ∀ d, S.cost d < r → deltaH S d = 0}

theorem rigidity_top_iff : rigidityDegree S = ∞ ↔ sectorMass S = ∞ := by
  constructor
  · intro h
    by_contra ne
    obtain ⟨d, hd, hp⟩ := (sectorMass_lt_top_iff S).mp (lt_top_iff_ne_top.mpr ne)
    have hb : rigidityDegree S ≤ S.cost d := by
      apply sSup_le
      intro r hr
      exact le_of_not_gt fun lt => hp.1.ne' (hr d lt)
    exact hd.not_ge (h ▸ hb)
  · intro h
    apply top_unique
    apply le_sSup
    intro d hd
    by_contra ne
    have hl := (sectorMass_lt_top_iff S).mpr
      ⟨d, hd, pos_iff_ne_zero.mpr ne, S.inComponent d⟩
    exact hl.ne h

theorem thm_stratification {J : Type*} (C : J → InterventionSector Z Ω) :
    let A := {j | rigidityDegree (C j) = 0}
    let B := {j | 0 < rigidityDegree (C j) ∧ rigidityDegree (C j) < ∞}
    let D := {j | sectorMass (C j) = ∞}
    A ∪ B ∪ D = univ ∧ Disjoint A B ∧ Disjoint A D ∧ Disjoint B D := by
  dsimp only
  simp only [← rigidity_top_iff]
  refine ⟨eq_univ_of_forall fun j => ?_, Set.disjoint_left.mpr ?_,
    Set.disjoint_left.mpr ?_, Set.disjoint_left.mpr ?_⟩
  · rcases eq_or_ne (rigidityDegree (C j)) 0 with h | h
    · exact Or.inl (Or.inl h)
    rcases eq_or_ne (rigidityDegree (C j)) ∞ with ht | ht
    · exact Or.inr ht
    · exact Or.inl (Or.inr ⟨pos_iff_ne_zero.mpr h, lt_top_iff_ne_top.mpr ht⟩)
  · exact fun _ h k => k.1.ne' h
  · exact fun _ h k => ENNReal.zero_ne_top (Eq.trans (Eq.symm h) k)
  · exact fun _ h k => h.2.ne k

structure AtomCertificate (P : Type*) where
  A : P → Type u
  B : P → Type u
  [mA : ∀ p, MetricSpace (A p)]
  [mB : ∀ p, MetricSpace (B p)]
  [cA : ∀ p, CompactSpace (A p)]
  [cB : ∀ p, CompactSpace (B p)]
  [nA : ∀ p, Nontrivial (A p)]
  [nB : ∀ p, Nontrivial (B p)]
  chart : ∀ p, S.baseline ≃ₜ A p × B p
  anchor : ∀ p, B p
  clamp : P → Ω
  image : ∀ p, S.deformed (clamp p) =
    {z | ∃ x : S.baseline, x.val = z ∧ (chart p x).2 = anchor p}
  finite : ∀ p, S.cost (clamp p) < ∞
  gap : ℝ≥0∞
  positive : 0 < gap
  separation : ∀ p, gap ≤ deltaH S (clamp p)

theorem cor_indivisible {P : Type*} (a : AtomCertificate S P) :
    (sectorMass S = ∞ → IsEmpty P) ∧
    (∀ K < ∞, (∀ p, S.cost (a.clamp p) ≤ K) → K / a.gap < sectorMass S → IsEmpty P) := by
  have hp (p : P) : isPositiveWitness S (a.clamp p) :=
    ⟨a.positive.trans_le (a.separation p), S.inComponent _⟩
  constructor
  · exact fun h => ⟨fun p =>
      ((sectorMass_lt_top_iff S).mpr ⟨_, a.finite p, hp p⟩).ne h⟩
  · intro K _ cost strict
    refine ⟨fun p => strict.not_ge ?_⟩
    exact iInf_le_of_le (a.clamp p) (iInf_le_of_le (hp p)
      (ENNReal.div_le_div (cost p) (a.separation p)))

end Resistance

section Information
open QICNLean.P0C.AtomicityCantorWedgeAndInfo

variable {A B C : Type*} [Fintype A] [Fintype B] [Fintype C]

/-- A row stores the joint masses at one value of the conditioning variable. -/
def rowMass (p : A → ℝ) := ∑ i, p i

def rowEntropy (p : A → ℝ) := ∑ i, -(p i * Real.log (p i / rowMass p))

def marginal (p : B → A → ℝ) (i : A) := ∑ b, p b i

def condEntropy (p : B → A → ℝ) := ∑ b, rowEntropy (p b)

def isolation (p : B → A → ℝ) := condEntropy p / discreteEntropy (marginal p)

def coarse [DecidableEq C] (p : B → A → ℝ) (g : B → C) (c : C) (i : A) :=
  ∑ b ∈ Finset.univ with g b = c, p b i

private theorem row_le {p : A → ℝ} (hp : ∀ i, 0 ≤ p i) (i : A) : p i ≤ rowMass p :=
  Finset.single_le_sum (fun j _ => hp j) (Finset.mem_univ i)

private theorem cross_term {p m q : ℝ} (hp : 0 ≤ p) (hm : p ≤ m) (hq : 0 ≤ q)
    (hs : 0 < p → 0 < q) :
    -(p * Real.log (p / m)) + p - m * q ≤ -(p * Real.log q) := by
  rcases hp.eq_or_lt with eq | pos
  · subst p
    simpa using mul_nonneg hm hq
  have mp := pos.trans_le hm
  have qp := hs pos
  have le := mul_le_mul_of_nonneg_left (Real.log_le_sub_one_of_pos
    (div_pos qp (div_pos pos mp))) pos.le
  rw [Real.log_div qp.ne' (div_pos pos mp).ne',
    show p * (q / (p / m) - 1) = m * q - p by field_simp] at le
  linarith

theorem row_cross_entropy {p q : A → ℝ} (hp : ∀ i, 0 ≤ p i) (hq : ∀ i, 0 ≤ q i)
    (hn : ∑ i, q i ≤ 1) (hs : ∀ i, 0 < p i → 0 < q i) :
    rowEntropy p ≤ ∑ i, -(p i * Real.log (q i)) := by
  have h := Finset.sum_le_sum (s := Finset.univ) fun i _ =>
    cross_term (hp i) (row_le hp i) (hq i) (hs i)
  rw [Finset.sum_sub_distrib, Finset.sum_add_distrib, ← Finset.mul_sum] at h
  have hm : 0 ≤ rowMass p := Finset.sum_nonneg fun i _ => hp i
  change rowEntropy p + rowMass p - rowMass p * (∑ i, q i) ≤ _ at h
  linarith [mul_le_of_le_one_right hm hn]

theorem coarsening [DecidableEq C] (p : B → A → ℝ) (g : B → C)
    (hp : ∀ b i, 0 ≤ p b i) (hX : 0 < discreteEntropy (marginal p)) :
    isolation p ≤ isolation (coarse p g) := by
  have marg : marginal (coarse p g) = marginal p := by
    funext i
    exact Finset.sum_fiberwise _ g (fun b => p b i)
  rw [isolation, isolation, marg]
  apply div_le_div_of_nonneg_right _ hX.le
  unfold condEntropy
  rw [← Finset.sum_fiberwise Finset.univ g (fun b => rowEntropy (p b))]
  refine Finset.sum_le_sum fun c _ => ?_
  let q := coarse p g c
  let t := Finset.univ.filter (fun b => g b = c)
  have nn (i : A) : 0 ≤ q i := Finset.sum_nonneg fun b _ => hp b i
  have mq : 0 ≤ rowMass q := Finset.sum_nonneg fun i _ => nn i
  have norm : ∑ i, q i / rowMass q ≤ 1 := by
    rw [← Finset.sum_div]
    change rowMass q / rowMass q ≤ 1
    rcases mq.eq_or_lt with h | h
    · rw [← h]; norm_num
    · exact (div_self h.ne').le
  calc
    _ ≤ ∑ b ∈ t, ∑ i, -(p b i * Real.log (q i / rowMass q)) := by
      refine Finset.sum_le_sum fun b hb =>
        row_cross_entropy (hp b) (fun i => div_nonneg (nn i) mq) norm ?_
      intro i hi
      have pos : 0 < q i := hi.trans_le (Finset.single_le_sum (fun a _ => hp a i) hb)
      exact div_pos pos (pos.trans_le (row_le nn i))
    _ = rowEntropy q := by
      rw [Finset.sum_comm]
      apply Finset.sum_congr rfl
      intro i _
      rw [Finset.sum_neg_distrib, ← Finset.sum_mul]
      rfl

theorem relabeling {D : Type*} [Fintype D] (p : B → A → ℝ) (e : C ≃ A) (f : D ≃ B) :
    isolation (fun d c => p (f d) (e c)) = isolation p := by
  have marginal_eq : marginal (fun d c => p (f d) (e c)) = fun c => marginal p (e c) := by
    funext c
    exact f.sum_comp (fun b => p b (e c))
  rw [isolation, isolation, marginal_eq]
  congr 1
  · unfold condEntropy
    rw [← f.sum_comp (fun b => rowEntropy (p b))]
    refine Finset.sum_congr rfl fun d _ => ?_
    have row_eq : rowMass (fun c => p (f d) (e c)) = rowMass (p (f d)) :=
      e.sum_comp (p (f d))
    unfold rowEntropy
    rw [row_eq]
    exact e.sum_comp (fun i => -(p (f d) i * Real.log (p (f d) i / rowMass (p (f d)))))
  · exact e.sum_comp (fun i => shannonTerm (marginal p i))

private theorem contribution {p m : ℝ} (hp : 0 ≤ p) (hm : p ≤ m) :
    0 ≤ -(p * Real.log (p / m)) ∧
      (-(p * Real.log (p / m)) = 0 ↔ (0 < p → m = p)) := by
  rcases hp.eq_or_lt with h | h
  · subst p; simp
  rcases hm.eq_or_lt with e | e
  · subst m; simp [div_self h.ne']
  have hn := Real.log_neg (div_pos h (h.trans e)) ((div_lt_one (h.trans e)).mpr e)
  have pos := neg_pos.mpr (mul_neg_of_pos_of_neg h hn)
  exact ⟨pos.le, fun z => False.elim (pos.ne' z), fun f => False.elim (e.ne' (f h))⟩

theorem isolation_zero [Nonempty A] (p : B → A → ℝ) (hp : ∀ b i, 0 ≤ p b i)
    (hX : 0 < discreteEntropy (marginal p)) :
    isolation p = 0 ↔ ∃ d : B → A, ∀ b i, 0 < p b i → i = d b := by
  classical
  have term (b : B) (i : A) := contribution (hp b i) (row_le (hp b) i)
  have nn (b : B) : 0 ≤ rowEntropy (p b) := Finset.sum_nonneg fun i _ => (term b i).1
  rw [isolation, div_eq_zero_iff, or_iff_left hX.ne', condEntropy,
    Finset.sum_eq_zero_iff_of_nonneg (fun b _ => nn b)]
  constructor
  · intro h
    have det (b : B) : ∃ j, ∀ i, 0 < p b i → i = j := by
      by_cases he : ∃ j, 0 < p b j
      · obtain ⟨j, hj⟩ := he
        refine ⟨j, fun i hi => ?_⟩
        have hz := (Finset.sum_eq_zero_iff_of_nonneg (s := Finset.univ)
          (fun k _ => (term b k).1)).mp (h b (Finset.mem_univ _)) i (Finset.mem_univ _)
        have heq := (term b i).2.mp hz hi
        by_contra ne
        have le : ∑ k ∈ ({i, j} : Finset A), p b k ≤ rowMass (p b) :=
          Finset.sum_le_sum_of_subset_of_nonneg (Finset.subset_univ _) (fun k _ _ => hp b k)
        rw [Finset.sum_pair ne] at le
        linarith
      · exact ⟨Classical.arbitrary A, fun i hi => False.elim (he ⟨i, hi⟩)⟩
    exact Classical.axiomOfChoice det
  · rintro ⟨d, hd⟩ b _
    apply Finset.sum_eq_zero_iff_of_nonneg (fun i _ => (term b i).1) |>.mpr
    intro i _
    apply (term b i).2.mpr
    intro hi
    apply Finset.sum_eq_single i
    · intro j _ ne
      exact (hp b j).eq_or_lt.resolve_right
        (fun hj => ne ((hd b j hj).trans (hd b i hi).symm)) |>.symm
    · simp

end Information

section Causal
open QICNLean.P0C.AtomicityCantorWedgeAndInfo MeasureTheory

theorem intervention_pushforwards {U Z V : Type*} [MeasurableSpace Z] [MeasurableSpace V]
    (μ : Measure Z) (f : U → Z → V) (hf : ∀ u, Measurable (f u)) (J : Set U) :
    (∀ u ∈ J, ∀ v ∈ J, ∀ A : Set V, MeasurableSet A →
      μ (f u ⁻¹' A) = μ (f v ⁻¹' A)) ↔
    ∀ u ∈ J, ∀ v ∈ J, μ.map (f u) = μ.map (f v) := by
  constructor
  · intro h u hu v hv
    ext A ha
    rw [Measure.map_apply (hf u) ha, Measure.map_apply (hf v) ha]
    exact h u hu v hv A ha
  · intro h u hu v hv A ha
    rw [← Measure.map_apply (hf u) ha, ← Measure.map_apply (hf v) ha, h u hu v hv]

def coin (z : Bool) : ℝ := if z then 1 / 4 else 3 / 4
def stable (_y z : Bool) := z
def switching (y z : Bool) := xor y z
def doLaw (f : Bool → Bool → Bool) (y : Bool) := pushforwardLaw coin (f y)

def observed (f : Bool → Bool → Bool) (y x : Bool) : ℝ :=
  if y then 0 else doLaw f false x

def beth (p : Bool → Bool → ℝ) : ℝ :=
  let h := discreteEntropy (marginal p)
  1 - (h - condEntropy p) / h

theorem prop_causal_rigid :
    (∀ z, 0 < coin z) ∧ (∑ z, coin z) = 1 ∧
    observed stable = observed switching ∧ 0 < discreteEntropy (marginal (observed stable)) ∧
    beth (observed stable) = 1 ∧ beth (observed switching) = 1 ∧
    (∀ u v, doLaw stable u = doLaw stable v) ∧
    doLaw switching false true = 1 / 4 ∧ doLaw switching true true = 3 / 4 ∧
    doLaw switching false ≠ doLaw switching true := by
  have obs : observed stable = observed switching := by
    funext y x
    cases y <;> cases x <;> norm_num [observed, doLaw, pushforwardLaw, Fintype.sum_bool,
      stable, switching]
  have tab : observed stable false = coin := by
    funext x
    cases x <;> norm_num [observed, doLaw, pushforwardLaw, Fintype.sum_bool, stable]
  have marg : marginal (observed stable) = coin := by
    funext x
    simp [marginal, tab, show observed stable true x = 0 by rfl]
  have norm : (∑ z, coin z) = 1 := by norm_num [coin, Fintype.sum_bool]
  have eq : condEntropy (observed stable) = discreteEntropy coin := by
    rw [condEntropy, Fintype.sum_bool, tab, rowEntropy, rowEntropy,
      show rowMass coin = 1 from norm]
    norm_num [Fintype.sum_bool, observed, coin, discreteEntropy, shannonTerm]
    exact add_comm _ _
  have hb : beth (observed stable) = 1 := by simp [beth, marg, eq]
  have d₀ : doLaw switching false true = 1 / 4 := by
    norm_num [doLaw, switching, pushforwardLaw, Fintype.sum_bool, coin]
  have d₁ : doLaw switching true true = 3 / 4 := by
    norm_num [doLaw, switching, pushforwardLaw, Fintype.sum_bool, coin]
  refine ⟨fun z => by cases z <;> norm_num [coin], norm, obs, ?_, hb, obs ▸ hb,
    fun _ _ => rfl, d₀, d₁, ?_⟩
  · rw [marg, discreteEntropy, Fintype.sum_bool]
    apply add_pos_of_pos_of_nonneg _ (shannonTerm_nonneg (by norm_num [coin]) (by norm_num [coin]))
    rw [shannonTerm, if_neg (by norm_num [coin])]
    exact neg_pos.mpr (mul_neg_of_pos_of_neg (by norm_num [coin])
      (Real.log_neg (by norm_num [coin]) (by norm_num [coin])))
  · intro he
    rw [he, d₁] at d₀
    norm_num at d₀

end Causal

end

end QICNLean.P1.Paper1SystemsAndInformation
