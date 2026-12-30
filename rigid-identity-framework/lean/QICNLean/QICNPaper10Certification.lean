import QICNLean.QICNPaper10Inference

-- Keep the project MIT header convention.
set_option linter.style.header false in
/-! Simultaneous coverage and error control for an arbitrary joint sampling and audit law. -/
namespace QICNLean.Paper10

open MeasureTheory Finset Paper4
noncomputable section

variable {Ω : Type*} [MeasurableSpace Ω] (μ : Measure Ω) [IsProbabilityMeasure μ]

/-- Finite pushforward law. No independence between audit and held-out counts is imposed. -/
def CountLaw {ι : Type*} (X : Ω → ι) (s : Finset ι) (w : ι → ℝ) : Prop :=
  (∀ ω, X ω ∈ s) ∧ ∀ t ⊆ s, μ.real {ω | X ω ∈ t} = ∑ i ∈ t, w i

/-- None means abstention. A covered block records whether it was wrong. -/
def blockMass (c e : ℝ) : Option Bool → ℝ
  | none => 1 - c
  | some false => c * (1 - e)
  | some true => c * e

/-- Each block factors against every event on the remaining observations.
Taking the sure event gives its marginal. No count law is assumed. -/
def IIDBlocks (c e : ℝ) : List (Ω → Option Bool) → Prop
  | [] => True
  | x :: xs => IIDBlocks c e xs ∧
      ∀ (a : Option Bool) (P : List (Option Bool) → Prop),
        let event := {ω | x ω = a ∧ P (xs.map (fun y => y ω))}
        MeasurableSet event ∧ μ.real event =
          blockMass c e a * μ.real {ω | P (xs.map (fun y => y ω))}

def tally : List (Option Bool) → CountPair
  | [] => ⟨0, 0⟩
  | none :: xs => tally xs
  | some false :: xs => ⟨(tally xs).1 + 1, (tally xs).2⟩
  | some true :: xs => ⟨(tally xs).1 + 1, (tally xs).2 + 1⟩

theorem tally_bounds (xs : List (Option Bool)) :
    (tally xs).1 ≤ xs.length ∧ (tally xs).2 ≤ (tally xs).1 := by
  induction xs with
  | nil => simp [tally]
  | cons a xs ih =>
    match a with
    | none | some false | some true => simp only [tally, List.length_cons]; omega

def observed (xs : List (Ω → Option Bool)) (ω : Ω) :=
  tally (xs.map (fun x => x ω))

theorem iid_event {c e : ℝ} (xs : List (Ω → Option Bool)) (iid : IIDBlocks μ c e xs)
    (P : ℕ → ℕ → Prop) [∀ m k, Decidable (P m k)] :
    μ.real {ω | P (observed xs ω).1 (observed xs ω).2} =
      blocks c e xs.length (fun m k => if P m k then 1 else 0) := by
  induction xs generalizing P with
  | nil =>
    by_cases h : P 0 0 <;> simp [observed, tally, blocks, h]
  | cons x xs ih =>
    rw [IIDBlocks] at iid
    let B := fun a => {ω | x ω = a ∧ P (observed (x :: xs) ω).1 (observed (x :: xs) ω).2}
    have part : {ω | P (observed (x :: xs) ω).1 (observed (x :: xs) ω).2} =
        B none ∪ B (some false) ∪ B (some true) := by
      ext ω
      match h : x ω with
      | none | some false | some true => simp [B, h]
    have fac (a : Option Bool) : MeasurableSet (B a) ∧ μ.real (B a) =
        blockMass c e a * μ.real {ω |
          let v := tally (a :: xs.map (fun y => y ω))
          P v.1 v.2} := by
      have eq : B a = {ω | x ω = a ∧
          P (tally (a :: xs.map (fun y => y ω))).1 (tally (a :: xs.map (fun y => y ω))).2} := by
        ext ω
        by_cases h : x ω = a <;> simp [B, observed, h]
      rw [eq]
      exact iid.2 a (fun l => P (tally (a :: l)).1 (tally (a :: l)).2)
    have dis (a b : Option Bool) (h : a ≠ b) : Disjoint (B a) (B b) :=
      Set.disjoint_left.mpr fun _ ha hb => h (ha.1.symm.trans hb.1)
    rw [part, measureReal_union (Disjoint.union_left (dis _ _ (by decide : none ≠ some true))
      (dis _ _ (by decide : some false ≠ some true))) (fac _).1,
      measureReal_union (dis _ _ (by decide : none ≠ some false)) (fac _).1,
      (fac none).2, (fac (some false)).2, (fac (some true)).2, List.length_cons, blocks]
    simp only [blockMass, tally, observed] at *
    rw [ih iid.1 P, ih iid.1 (fun m k => P (m+1) k), ih iid.1 (fun m k => P (m+1) (k+1))]

theorem iid_count_law {c e : ℝ} (xs : List (Ω → Option Bool)) (iid : IIDBlocks μ c e xs) :
    CountLaw μ (observed xs) (sample xs.length) (joint xs.length c e) := by
  constructor
  · intro ω
    have h := tally_bounds (xs.map (fun x => x ω))
    rw [List.length_map] at h
    exact mem_sigma.mpr ⟨mem_range.mpr (Nat.lt_succ_of_le h.1),
      mem_range.mpr (Nat.lt_succ_of_le h.2)⟩
  · intro t ht
    have h := iid_event μ xs iid (fun m k => (⟨m,k⟩ : CountPair) ∈ t)
    rw [joint_law] at h
    simpa only [Sigma.eta, mul_ite, mul_one, mul_zero, ← sum_filter,
      filter_mem_eq_inter, inter_eq_right.mpr ht] using h

omit [IsProbabilityMeasure μ] in
theorem count_event {ι : Type*} {X : Ω → ι} {s : Finset ι} {w : ι → ℝ}
    (law : CountLaw μ X s w) (P : ι → Prop) [DecidablePred P] :
    μ.real {ω | P (X ω)} = ∑ i ∈ s.filter P, w i := by
  rw [← law.2 _ (filter_subset P s)]
  simp [law.1]

/-- The audit controls the penalty as long as its flag rate dominates the
actual leak probability. Both the half and the full penalty are monotone. -/
def penalty (clean : Bool) (p : ℝ) := if clean then p / 2 else p

theorem audit_cap {n : ℕ} {d p δ : ℝ} (clean : Bool)
    (hd : d ∈ Set.Icc (0 : ℝ) 1) (hδ : 0 ≤ δ) (dom : p ≤ d)
    (flags : Ω → ℕ) (law : CountLaw μ flags (range (n + 1)) (binMass d n))
    (l u : ℕ → ℝ) (hi : ∀ k ≤ n, ExactInterval n k δ (l k) (u k)) :
    μ.real {ω | penalty clean (u (flags ω)) < penalty clean p} ≤ δ := by
  have h : {ω | penalty clean (u (flags ω)) < penalty clean p} ⊆
      {ω | d < l (flags ω) ∨ u (flags ω) < d} := by
    intro ω hw
    right
    change penalty clean _ < penalty clean _ at hw
    unfold penalty at hw
    split at hw <;> linarith
  apply (measureReal_mono h).trans
  rw [count_event μ law (fun k => d < l k ∨ u k < d)]
  exact exact_failure n l u hδ hd hi

theorem certification_union {γ c p r η α δ : ℝ}
    (hg : 1 / 2 ≤ γ) (hm : 0 < η) (null : bound γ c p ≤ r)
    (cu ru pu : Ω → ℝ) (cert : Set Ω)
    (test : ∀ ω ∈ cert, ru ω ≤ bound γ (cu ω) (pu ω) - η)
    (jointError : μ.real {ω | cu ω < c ∨ ru ω < r} ≤ α)
    (auditError : μ.real {ω | pu ω < p} ≤ δ) :
    μ.real cert ≤ α + δ := by
  have h : cert ⊆ {ω | cu ω < c ∨ ru ω < r} ∪ {ω | pu ω < p} := by
    intro ω hw
    have nope := detectability hg hm null (test ω hw)
    simp only [Set.mem_union, Set.mem_setOf_eq]
    by_contra! bad
    exact nope ⟨bad.1.1, bad.2, bad.1.2⟩
  exact (measureReal_mono h).trans
    ((measureReal_union_le _ _).trans (add_le_add jointError auditError))

def upperRisk (γ : ℝ) (l u : ℕ → ℝ) (b : ℕ → ℕ → ℝ) (v : CountPair) :=
  max (risk γ (l v.1) (b v.1 v.2)) (risk γ (u v.1) (b v.1 v.2))

theorem rectangle_certification {n : ℕ} {c e p γ η α β δ : ℝ}
    (hc : c ∈ Set.Icc (0 : ℝ) 1) (he : e ∈ Set.Icc (0 : ℝ) 1)
    (hg : 1 / 2 ≤ γ) (hm : 0 < η) (null : bound γ c p ≤ risk γ c e)
    (ha : 0 ≤ α) (hb : 0 ≤ β) (l u : ℕ → ℝ) (a b : ℕ → ℕ → ℝ)
    (hC : ∀ m ≤ n, ExactInterval n m α (l m) (u m))
    (hE : ∀ m ≤ n, ∀ k ≤ m, ExactInterval m k β (a m k) (b m k))
    (X : Ω → CountPair) (law : CountLaw μ X (sample n) (joint n c e))
    (pu : Ω → ℝ) (audit : μ.real {ω | pu ω < p} ≤ δ) (minimum : ℝ) :
    μ.real {ω | minimum ≤ l (X ω).1 ∧
      upperRisk γ l u b (X ω) ≤ bound γ (u (X ω).1) (pu ω) - η} ≤ α + β + δ := by
  apply certification_union μ hg hm null (fun ω => u (X ω).1)
    (fun ω => upperRisk γ l u b (X ω)) pu _ (fun _ h => h.2) _ audit
  let miss := fun v : CountPair =>
    (c < l v.1 ∨ u v.1 < c) ∨ (e < a v.1 v.2 ∨ b v.1 v.2 < e)
  have sub : {ω | u (X ω).1 < c ∨ upperRisk γ l u b (X ω) < risk γ c e} ⊆
      {ω | miss (X ω)} := by
    intro ω hw
    change miss (X ω)
    unfold miss
    by_contra! good
    have hmem := mem_sigma.mp (law.1 ω)
    have lo := (hC _ (Nat.le_of_lt_succ (mem_range.mp hmem.1))).1.1
    have h := (corners (γ := γ) lo good.1.1 good.1.2 good.2.1 good.2.2).2
    exact hw.elim (not_lt.mpr good.1.2) (not_lt.mpr h)
  apply (measureReal_mono sub).trans
  rw [count_event μ law miss, sum_filter]
  have h := rectangle_failure n hc he ha hb l u a b hC hE
  rw [joint_law] at h
  simpa only [miss, mul_ite, mul_one, mul_zero] using h

theorem projected_certification {n : ℕ} {c e p γ η α δ : ℝ}
    (hc : c ∈ Set.Icc (0 : ℝ) 1) (he : e ∈ Set.Icc (0 : ℝ) 1)
    (hg : γ ∈ Set.Icc (1 / 2 : ℝ) 1) (hm : 0 < η) (null : bound γ c p ≤ risk γ c e)
    (ha : 0 ≤ α) (X : Ω → CountPair) (law : CountLaw μ X (sample n) (joint n c e))
    (pu : Ω → ℝ) (audit : μ.real {ω | pu ω < p} ≤ δ) (minimum : ℝ) :
    let cl := fun v => sInf (Prod.fst '' region n α v)
    let cu := fun v => sSup (Prod.fst '' region n α v)
    let ru := fun v => sSup ((fun q : ℝ × ℝ => risk γ q.1 q.2) '' region n α v)
    μ.real {ω | minimum ≤ cl (X ω) ∧ ru (X ω) ≤ bound γ (cu (X ω)) (pu ω) - η} ≤ α + δ := by
  intro cl cu ru
  apply certification_union μ hg.1 hm null (fun ω => cu (X ω))
    (fun ω => ru (X ω)) pu _ (fun _ h => h.2) _ audit
  rw [count_event μ law (fun v => cu v < c ∨ ru v < risk γ c e)]
  apply joint_projection n hc he ⟨by linarith [hg.1], hg.2⟩ ha _ (filter_subset _ _)
  intro v hv good
  exact (mem_filter.mp hv).2.elim (not_lt.mpr good.1.2) (not_lt.mpr good.2.2)

theorem iid_rectangle_certification (xs : List (Ω → Option Bool)) {c e p γ η α β δ : ℝ}
    (hc : c ∈ Set.Icc (0 : ℝ) 1) (he : e ∈ Set.Icc (0 : ℝ) 1)
    (hg : 1 / 2 ≤ γ) (hm : 0 < η) (null : bound γ c p ≤ risk γ c e)
    (ha : 0 ≤ α) (hb : 0 ≤ β) (l u : ℕ → ℝ) (a b : ℕ → ℕ → ℝ)
    (hC : ∀ m ≤ xs.length, ExactInterval xs.length m α (l m) (u m))
    (hE : ∀ m ≤ xs.length, ∀ k ≤ m, ExactInterval m k β (a m k) (b m k))
    (iid : IIDBlocks μ c e xs)
    (pu : Ω → ℝ) (audit : μ.real {ω | pu ω < p} ≤ δ) (minimum : ℝ) :
    μ.real {ω | minimum ≤ l (observed xs ω).1 ∧
      upperRisk γ l u b (observed xs ω) ≤ bound γ (u (observed xs ω).1) (pu ω) - η} ≤ α + β + δ :=
  rectangle_certification μ hc he hg hm null ha hb l u a b hC hE (observed xs)
    (iid_count_law μ xs iid) pu audit minimum

theorem iid_projected_certification (xs : List (Ω → Option Bool)) {c e p γ η α δ : ℝ}
    (hc : c ∈ Set.Icc (0 : ℝ) 1) (he : e ∈ Set.Icc (0 : ℝ) 1)
    (hg : γ ∈ Set.Icc (1 / 2 : ℝ) 1) (hm : 0 < η) (null : bound γ c p ≤ risk γ c e)
    (ha : 0 ≤ α) (iid : IIDBlocks μ c e xs)
    (pu : Ω → ℝ) (audit : μ.real {ω | pu ω < p} ≤ δ) (minimum : ℝ) :
    let cl := fun v => sInf (Prod.fst '' region xs.length α v)
    let cu := fun v => sSup (Prod.fst '' region xs.length α v)
    let ru := fun v => sSup ((fun q : ℝ × ℝ => risk γ q.1 q.2) '' region xs.length α v)
    μ.real {ω | minimum ≤ cl (observed xs ω) ∧
      ru (observed xs ω) ≤ bound γ (cu (observed xs ω)) (pu ω) - η} ≤ α + δ :=
  projected_certification μ hc he hg hm null ha (observed xs)
    (iid_count_law μ xs iid) pu audit minimum

omit [IsProbabilityMeasure μ] in
theorem family_error {ι : Type*} [Fintype ι] (cert : ι → Set Ω)
    (allocation : ι → ℝ) (h : ∀ i, μ.real (cert i) ≤ allocation i) :
    μ.real (⋃ i, cert i) ≤ ∑ i, allocation i :=
  (measureReal_iUnion_fintype_le cert).trans (sum_le_sum fun i _ => h i)

/-- Node binary64 fixture at n=3, k=0 and its reflected k=3 endpoint.
The two tail probabilities exceed half the actual binary64 input alpha. -/
theorem inward_rounding :
    let u : ℝ := 6373478215492955 / 9007199254740992
    let l : ℝ := 2633721039248037 / 9007199254740992
    let α : ℝ := 3602879701896397 / 72057594037927936
    lowerTail 3 0 u > α / 2 ∧ upperTail 3 3 l > α / 2 := by
  intro u l α
  rw [(tail_forms _ _ _).1, (tail_forms _ _ _).2]
  norm_num [binE, trials, List.replicate_succ, u, l, α]

end
end QICNLean.Paper10
