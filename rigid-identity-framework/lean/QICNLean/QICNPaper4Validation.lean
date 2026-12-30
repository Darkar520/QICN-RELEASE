import Mathlib.MeasureTheory.Integral.Prod
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.NormNum
import Mathlib.Tactic.Ring

-- Follow the QICN header convention instead of asserting Mathlib Apache licensing.
set_option linter.style.header false in
/-! Paper IV. Protocol gates, independent Bernoulli trials and randomized decisions. -/
namespace QICNLean.Paper4

inductive Defect where
  | tamper | seed | alias | clock | selection | sensor

inductive Verdict where
  | accept | reject | quarantine

def required : Defect → Verdict → Prop
  | .seed, v => v = .reject ∨ v = .quarantine
  | _, v => v = .reject

/-- Each evaluator is indexed by one frozen manifest and scenario family.
The clean replay has no injected defect. -/
def specific (evaluate : Option Defect → Verdict) : Prop :=
  evaluate none = .accept ∧ ∀ d, required d (evaluate (some d))

theorem evaluator_specificity (evaluate : Option Defect → Verdict) (h : specific evaluate) :
    evaluate none = .accept ∧ ∀ d, evaluate (some d) ≠ .accept := by
  refine ⟨h.1, fun d => ?_⟩
  have hd := h.2 d
  cases d <;> simp only [required] at hd <;> grind

theorem quarantine_counterexample :
    ∃ evaluate, specific evaluate ∧ evaluate (some .seed) ≠ .reject := by
  refine ⟨fun | none => .accept | some .seed => .quarantine | _ => .reject,
    ⟨rfl, ?_⟩, by intro h; cases h⟩
  intro d
  cases d <;> simp [required]

theorem integrity_first (checks support : Bool) (h : checks = false) :
    checks.toNat * support.toNat = 0 := by simp [h]

def escalate (eligible directional significant effect : Prop) : Prop :=
  eligible ∧ directional ∧ significant ∧ effect

theorem policy_off (eligible directional significant effect : Prop)
    (failure : ¬ (directional ∧ significant ∧ effect)) :
    ¬ escalate eligible directional significant effect := fun h => failure h.2

/-- Product-law expectation of a payoff on the total win count.
Condition on the first Bernoulli trial, summing out all remaining trials. -/
def trials : List ℝ → (ℕ → ℝ) → ℝ
  | [], f => f 0
  | p :: ps, f => (1-p) * trials ps f + p * trials ps (fun j => f (j+1))

theorem trials_mono (ps : List ℝ) (hp : ∀ p ∈ ps, 0 ≤ p ∧ p ≤ 1)
    (f g : ℕ → ℝ) (h : ∀ j, f j ≤ g j) : trials ps f ≤ trials ps g := by
  induction ps generalizing f g with
  | nil => exact h 0
  | cons p ps ih =>
    obtain ⟨⟨lo, hi⟩, ht⟩ := List.forall_mem_cons.mp hp
    exact add_le_add (mul_le_mul_of_nonneg_left (ih ht f g h) (sub_nonneg.mpr hi))
      (mul_le_mul_of_nonneg_left (ih ht _ _ (fun j => h (j+1))) lo)

theorem sign_domination (ps : List ℝ) (hp : ∀ p ∈ ps, 0 ≤ p ∧ p ≤ 1 / 2)
    (f : ℕ → ℝ) (hf : Monotone f) :
    trials ps f ≤ trials (List.replicate ps.length (1 / 2)) f := by
  induction ps generalizing f with
  | nil => exact le_rfl
  | cons p ps ih =>
    obtain ⟨⟨_, hi⟩, ht⟩ := List.forall_mem_cons.mp hp
    have hm := trials_mono ps (fun a ha => ⟨(ht a ha).1, by linarith [(ht a ha).2]⟩)
      f (fun j => f (j+1)) (fun j => hf (Nat.le_succ j))
    have step := ih ht (fun j => f (j+1)) (fun _ _ h => hf (Nat.succ_le_succ h))
    rw [List.length_cons, List.replicate_succ, trials, trials]
    nlinarith [ih ht f hf, mul_nonneg (sub_nonneg.mpr hi) (sub_nonneg.mpr hm)]

open Finset

def binMass (p : ℝ) (n j : ℕ) : ℝ := (n.choose j : ℝ) * p^j * (1-p)^(n-j)

theorem iid_payoff (p : ℝ) (n : ℕ) (f : ℕ → ℝ) :
    trials (List.replicate n p) f = ∑ j ∈ range (n+1), binMass p n j * f j := by
  induction n generalizing f with
  | zero => simp [trials, binMass]
  | succ n ih =>
    rw [List.replicate_succ, trials, ih, ih, mul_sum, mul_sum, sum_range_succ' _ (n+1)]
    rw [sum_range_succ' (fun j => (1-p) * (binMass p n j * f j)) n]
    rw [sum_range_succ (fun j => p * (binMass p n j * f (j+1))) n]
    rw [sum_range_succ (fun j => binMass p (n+1) (j+1) * f (j+1)) n]
    have middle : ∀ j ∈ range n, (1-p) * (binMass p n (j+1) * f (j+1)) +
        p * (binMass p n j * f (j+1)) = binMass p (n+1) (j+1) * f (j+1) := by
      intro j hj
      have lt := mem_range.mp hj
      unfold binMass
      rw [Nat.choose_succ_succ, Nat.cast_add, Nat.succ_sub_succ_eq_sub,
        show n-j = n-(j+1)+1 by omega, pow_succ, pow_succ]
      ring
    rw [← sum_congr (s₁ := range n) rfl middle, sum_add_distrib]
    simp only [binMass, Nat.choose_zero_right, Nat.choose_self, Nat.cast_one, Nat.sub_zero,
      Nat.sub_self, pow_zero, pow_succ]
    ring

def tail (n k : ℕ) (p : ℝ) : ℝ :=
  ∑ j ∈ range (n+1), binMass p n j * (if k ≤ j then 1 else 0)

theorem sign_test (ps : List ℝ) (hp : ∀ p ∈ ps, 0 ≤ p ∧ p ≤ 1 / 2) (k : ℕ) :
    trials ps (fun j => if k ≤ j then 1 else 0) ≤ tail ps.length k (1 / 2) := by
  unfold tail
  rw [← iid_payoff (1 / 2) ps.length (fun j => if k ≤ j then 1 else 0)]
  apply sign_domination ps hp
  intro i j hij
  dsimp only
  split_ifs <;> first | omega | norm_num

theorem power (n k : ℕ) (p : ℝ) :
    trials (List.replicate n p) (fun j => if k ≤ j then 1 else 0) = tail n k p :=
  iid_payoff p n _

set_option maxHeartbeats 2000000 in
-- Expand three twenty-trial sums with exact rational coefficients.
theorem threshold_twenty :
    tail 20 15 (1 / 2) = 5425 / 262144 ∧ (5425:ℝ)/262144 < 1 / 20 ∧
    4 / 5 < tail 20 15 (4 / 5) ∧ 1 / 20 < tail 20 14 (1 / 2) := by
  norm_num [tail, binMass, sum_range_succ, Nat.choose]

theorem inflation :
    tail 5 5 (1 / 2) = 1 / 32 ∧ tail 5 5 1 = 1 ∧
    trials (List.replicate 3 (1 / 2)) (fun j => if 10 ≤ 4*j then 1 else 0) = 1 / 8 ∧
    tail 12 10 (1 / 2) = 79 / 4096 ∧
    (∀ j ≤ 3, 1 / 20 < tail 3 j (1 / 2)) ∧
    1 - (1 - tail 5 5 (1 / 2))^2 = 63 / 1024 := by
  norm_num [tail, binMass, sum_range_succ, Nat.choose, iid_payoff]
  intro j hj
  have h : j = 0 ∨ j = 1 ∨ j = 2 ∨ j = 3 := by omega
  rcases h with rfl | rfl | rfl | rfl <;> norm_num

open MeasureTheory

/-- Append an independent seed of the same law to both observation laws. -/
theorem randomized_nonidentifiability {X Y Z U : Type*} [MeasurableSpace X]
    [MeasurableSpace Y] [MeasurableSpace Z] [MeasurableSpace U]
    (μ : Measure X) (ν : Measure Y) (seed : Measure U)
    (x : X → Z) (y : Y → Z) (laws : μ.map x = ν.map y)
    (reject : Z × U → Bool) :
    ((μ.map x).prod seed).map reject = ((ν.map y).prod seed).map reject := by
  rw [laws]

variable {Ω : Type*} [MeasurableSpace Ω] (μ : Measure Ω) [IsProbabilityMeasure μ]

/-- Applies also to any probability tilt supported on the original score range. -/
theorem variance_cap (D : Ω → ℝ) (h : ∀ ω, |D ω| ≤ 1)
    (hi : Integrable (fun ω => D ω ^ 2) μ) :
    (∫ ω, D ω ^ 2 ∂μ) - (∫ ω, D ω ∂μ)^2 ≤ 1 := by
  have bound : (fun ω => D ω ^ 2) ≤ (fun _ => (1 : ℝ)) := by
    intro ω
    obtain ⟨lo, up⟩ := abs_le.mp (h ω)
    dsimp
    nlinarith
  have e := integral_mono hi (integrable_const (1 : ℝ)) bound
  simp only [integral_const, probReal_univ, one_smul] at e
  exact (sub_le_self _ (sq_nonneg _)).trans e

/-- No independence of the exceptional events is used. -/
theorem exceptional_events (bad tail cal mismatch : Set Ω) (α β p : ℝ)
    (ht : μ.real tail ≤ α) (hc : μ.real cal ≤ β) (hp : μ.real mismatch ≤ p)
    (h : bad ⊆ tail ∪ cal ∪ mismatch) : μ.real bad ≤ α + β + p := by
  apply (measureReal_mono h).trans
  apply (measureReal_union_le _ _).trans
  exact add_le_add ((measureReal_union_le _ _).trans (add_le_add ht hc)) hp

/-- The per-coordinate probability estimate is an input, not a proof of Hoeffding. -/
theorem falsation {m : ℕ} (hm : 0 < m) (ideal recorded : Ω → Fin m → ℝ)
    (η mean : Fin m → ℝ) (t L e α β p : ℝ) (reject cal mismatch : Set Ω)
    (pred : ∀ k, η k ≤ mean k)
    (tail : ∀ k, μ.real {ω | ideal ω k < mean k - t} ≤ α / m)
    (hc : μ.real cal ≤ β) (hp : μ.real mismatch ≤ p)
    (error : ∀ ω ∉ cal, ∀ k, ideal ω k ≤ recorded ω k + 2 * L * e)
    (agree : ∀ ω ∉ mismatch, ω ∈ reject ↔ ∃ k, recorded ω k < η k - t - 2 * L * e) :
    μ.real reject ≤ min 1 (α + β + p) := by
  let events := fun k => {ω | ideal ω k < mean k - t}
  have ht : μ.real (⋃ k, events k) ≤ α := by
    apply (measureReal_iUnion_fintype_le events).trans
    apply (sum_le_sum (s := univ) (fun k _ => tail k)).trans
    have pos : (m : ℝ) ≠ 0 := by exact_mod_cast hm.ne'
    simp [mul_div_cancel₀ _ pos]
  refine le_min measureReal_le_one (exceptional_events μ reject _ cal mismatch α β p ht hc hp ?_)
  intro ω hw
  by_cases h : ω ∈ mismatch
  · exact Or.inr h
  by_cases c : ω ∈ cal
  · exact Or.inl (Or.inr c)
  obtain ⟨k, hk⟩ := (agree ω h).mp hw
  exact Or.inl (Or.inl (Set.mem_iUnion.mpr ⟨k, show ideal ω k < mean k - t by
    linarith [pred k, error ω c k]⟩))

theorem alternative_power (ideal recorded : Ω → ℝ) (η mean t z g L e ζ β p : ℝ)
    (reject cal mismatch : Set Ω) (meas : MeasurableSet reject)
    (alt : mean ≤ η - g) (gap : t + z + 4 * L * e < g)
    (tail : μ.real {ω | mean + z < ideal ω} ≤ ζ)
    (hc : μ.real cal ≤ β) (hp : μ.real mismatch ≤ p)
    (error : ∀ ω ∉ cal, recorded ω ≤ ideal ω + 2 * L * e)
    (agree : ∀ ω ∉ mismatch, recorded ω < η - t - 2 * L * e → ω ∈ reject) :
    max 0 (1 - ζ - β - p) ≤ μ.real reject := by
  have h : rejectᶜ ⊆ {ω | mean + z < ideal ω} ∪ cal ∪ mismatch := by
    intro ω hw
    by_cases d : ω ∈ mismatch
    · exact Or.inr d
    by_cases c : ω ∈ cal
    · exact Or.inl (Or.inr c)
    refine Or.inl (Or.inl (show mean + z < ideal ω from ?_))
    have hh := mt (agree ω d) hw
    linarith [error ω c]
  have b := exceptional_events μ _ _ _ _ ζ β p tail hc hp h
  rw [measureReal_compl meas, probReal_univ] at b
  exact max_le measureReal_nonneg (by linarith)

/-- A single fair bit reused in all twenty slots has fair marginals and
violates the claimed size if the independence premise is removed. -/
theorem shared_bit :
    tail 20 15 (1 / 2) <
      trials [1 / 2] (fun j => if 15 ≤ 20 * j then 1 else 0) := by
  rw [threshold_twenty.1]
  norm_num [trials]

/-- Equal fair marginals for history and seed cannot replace independence. -/
theorem seed_dependence :
    trials [1 / 2] (fun x => trials [1 / 2] (fun u => if x = u then 1 else 0)) = 1 / 2 ∧
    trials [1 / 2] (fun x => if x = x then 1 else 0) = 1 := by
  norm_num [trials]

/-- Paper X, block intervals. Independent coverage flags with probabilities
zero and one have mean coverage one half, but their sum is not binomial. -/
theorem heterogeneous_coverage :
    trials [0, 1] (fun j => if j = 1 then 1 else 0) = 1 ∧
    binMass (1 / 2) 2 1 = 1 / 2 := by
  norm_num [trials, binMass, Nat.choose]

section Multiplicity
variable {Ω : Type*} [MeasurableSpace Ω] (μ : Measure Ω) [IsProbabilityMeasure μ]
  {K : ℕ} (E : Fin K → Set Ω) {p : ℝ}

/-- Independence on binary cylinders, including the all-fail cylinder. -/
theorem independent_test_union (meas : ∀ i, MeasurableSet (E i))
    (size : ∀ i, μ.real (E i) = p)
    (indep : ∀ F : Fin K → Set Ω, (∀ i, F i = E i ∨ F i = (E i)ᶜ) →
      μ.real (⋂ i, F i) = ∏ i, μ.real (F i)) :
    μ.real (⋃ i, E i) = 1 - (1 - p)^K := by
  have h := indep (fun i => (E i)ᶜ) (fun _ => Or.inr rfl)
  rw [← Set.compl_iUnion, measureReal_compl (MeasurableSet.iUnion meas), probReal_univ] at h
  have q : ∀ i, μ.real (E i)ᶜ = 1 - p := fun i => by
    rw [measureReal_compl (meas i), probReal_univ, size]
  simp only [q, prod_const, card_univ, Fintype.card_fin] at h
  linarith

omit [IsProbabilityMeasure μ] in
theorem test_union_bound (size : ∀ i, μ.real (E i) ≤ p) :
    μ.real (⋃ i, E i) ≤ K * p := by
  apply (measureReal_iUnion_fintype_le E).trans
  simpa using sum_le_sum (s := univ) (fun i _ => size i)

/-- Selecting among at least two independent tests strictly inflates interior size. -/
theorem strict_inflation (hK : 2 ≤ K) (hp : 0 < p) (hp' : p < 1) :
    p < 1 - (1 - p)^K := by
  have h : (1 - p)^K ≤ (1 - p)^2 :=
    pow_le_pow_of_le_one (by linarith) (by linarith) hK
  nlinarith

end Multiplicity

end QICNLean.Paper4
