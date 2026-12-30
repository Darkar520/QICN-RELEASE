import QICNLean.QICNP0A1DiscreteBridgeAndCoupled
import QICNLean.QICNP0A2IrreducibleObservationAndBridgeIdentity
import QICNLean.QICNP0D1BudgetPrefixAndForwardObstructions

-- Released under the MIT license.
set_option linter.style.header false in
/-!
Copyright (c) 2026 QICN-FRAMEWORK. All rights reserved.

# BaseCore. Finite codes, response separation and the discrete bridge

BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER
external_support_certified=false · external_holdout_used=false · human_review_signed=false
-/

namespace QICNLean.P1.BaseCoreFiniteCodesAndBridge

noncomputable section

open QICNLean.P0A.FoundationsAndBridge QICNLean.BridgeTowerSixPredicates
open QICNLean.P0B.CircleTowersAndHilbertDissipation QICNLean.BridgeEquivariant
open QICNLean.P0D.BudgetPrefixAndForwardObstructions
open QICNLean.JointEnergyPhaseBridge hiding μ
open QICNLean.L2PositiveWitness
open MeasureTheory Set

theorem cell_average_error {N : ℕ} (hN : 0 < N) {a : ℝ → ℝ} {L : ℝ} (hL : 0 ≤ L)
    (lip : ∀ s ∈ Icc (0 : ℝ) 1, ∀ t ∈ Icc (0 : ℝ) 1, |a s - a t| ≤ L * |s - t|)
    (v : L2) (ha : v =ᵐ[μ] a) :
    ‖liftN hN (projN hN v) - v‖ ≤ L / (Real.sqrt 12 * (N : ℝ)) :=
  P0A.DiscreteBridge.lem_cell_average_error hN hL lip v ha

section Queries

variable {X J : Type*} {Y : J → Type*} (F : ∀ j, X → Y j)

theorem thm_non_simulability [∀ j, MetricSpace (Y j)] (B : ℕ)
    (encode : X → Fin (2 ^ B)) (g : ∀ j, Fin (2 ^ B) → Y j) (η : ℝ)
    (fidelity : ∀ x j, dist (g j (encode x)) (F j x) ≤ η) (A : Finset X)
    (sep : ∀ x ∈ A, ∀ y ∈ A, x ≠ y → ∃ j, 2 * η < dist (F j x) (F j y)) :
    A.card ≤ 2 ^ B := by
  suffices A.card ≤ (Finset.univ : Finset (Fin (2 ^ B))).card by simpa using this
  apply Finset.card_le_card_of_injOn encode (fun _ _ => Finset.mem_univ _)
  intro x hx y hy eq
  by_contra ne
  obtain ⟨j, hj⟩ := sep x hx y hy ne
  have h := fidelity x j
  rw [eq, dist_comm] at h
  linarith [dist_triangle (F j x) (g j (encode y)) (F j y), fidelity y j]

def responses (x : X) (j : J) := F j x

theorem response_class (x y : X) : responses F x = responses F y ↔ ∀ j, F j x = F j y :=
  ⟨congrFun, funext⟩

/-- The range is a concrete model of the response quotient, including infinite domains. -/
theorem exact_code_iff [Nonempty X] (B : ℕ) :
    (∃ (c : X → Fin (2 ^ B)) (g : ∀ j, Fin (2 ^ B) → Y j), ∀ x j, g j (c x) = F j x) ↔
      Nonempty (range (responses F) ↪ Fin (2 ^ B)) := by
  classical
  constructor
  · rintro ⟨c, g, hg⟩
    let pick (r : range (responses F)) := Classical.choose r.property
    have hp (r : range (responses F)) : responses F (pick r) = r.val :=
      Classical.choose_spec r.property
    refine ⟨⟨c ∘ pick, ?_⟩⟩
    intro a b eq
    apply Subtype.ext
    rw [← hp a, ← hp b, response_class]
    intro j
    exact (hg _ j).symm.trans ((congrArg (g j) eq).trans (hg _ j))
  · rintro ⟨e⟩
    haveI : Nonempty (range (responses F)) :=
      ⟨Set.rangeFactorization (responses F) (Classical.arbitrary X)⟩
    refine ⟨fun x => e (Set.rangeFactorization (responses F) x),
      fun j k => (Function.invFun e k).val j, fun x j => ?_⟩
    dsimp only
    rw [Function.leftInverse_invFun e.injective]
    rfl

end Queries

section Binary

open Polynomial

abbrev Bit := ZMod 2
abbrev Pair := Fin 2 → Bit

private theorem binary_field : IsField Bit := by
  refine ⟨⟨0, 1, by decide⟩, mul_comm, ?_⟩
  exact fun {a} ha => ⟨a, (by decide : ∀ x : Bit, x ≠ 0 → x * x = 1) a ha⟩

local instance : Field Bit := binary_field.toField

def coupled : Matrix (Fin 2) (Fin 2) Bit := !![0, 1; 1, 1]

theorem coupled_coordinates (x : Pair) :
    matEnd coupled x 0 = x 1 ∧ matEnd coupled x 1 = x 0 + x 1 := by
  simp [matEnd, Matrix.mulVec, dotProduct, Fin.sum_univ_two, coupled]

private theorem port_form (l : Pair →ₗ[Bit] Bit) (x : Pair) :
    l x = x 0 * l ![1, 0] + x 1 * l ![0, 1] := by
  have e : x = x 0 • (![1, 0] : Pair) + x 1 • (![0, 1] : Pair) := by
    ext i
    fin_cases i <;> simp
  exact (congrArg l e).trans (by rw [map_add, map_smul, map_smul]; rfl)

theorem two_readings : UniversallyObservable coupled := by
  intro l ne x y eq
  have hl : l ![1, 0] ≠ 0 ∨ l ![0, 1] ≠ 0 := by
    by_contra! h
    apply ne
    apply LinearMap.ext
    intro z
    rw [port_form, h.1, h.2]
    simp
  have h0 : l x = l y := by simpa using congrFun eq 0
  have h1 : l (matEnd coupled x) = l (matEnd coupled y) := by simpa using congrFun eq 1
  rw [port_form, port_form l y] at h0
  rw [port_form, port_form l (matEnd coupled y), (coupled_coordinates x).1,
    (coupled_coordinates x).2, (coupled_coordinates y).1, (coupled_coordinates y).2] at h1
  have sep : ∀ a b c d r s : Bit, r ≠ 0 ∨ s ≠ 0 →
      a * r + b * s = c * r + d * s →
      b * r + (a + b) * s = d * r + (c + d) * s → a = c ∧ b = d := by decide
  obtain ⟨ha, hb⟩ := sep _ _ _ _ _ _ hl h0 h1
  funext i
  fin_cases i
  · exact ha
  · exact hb

theorem prop_basecore_irreducible_control :
    minpoly Bit (matEnd coupled) = X ^ 2 + X + 1 ∧
    Irreducible (X ^ 2 + X + 1 : Bit[X]) ∧ UniversallyObservable coupled := by
  have irr := universal_observability_implies_charpoly_irreducible (by decide) coupled two_readings
  have annih : aeval (matEnd coupled) coupled.charpoly = 0 := by
    rw [aeval_matEnd_eq, Matrix.aeval_self_charpoly]
    exact Matrix.mulVecLin_zero
  have hm := minpoly.eq_of_irreducible_of_monic irr annih coupled.charpoly_monic
  have eq : coupled.charpoly = X ^ 2 + X + 1 := by
    rw [Matrix.charpoly_fin_two, show coupled.trace = -1 by decide,
      show coupled.det = 1 by rw [Matrix.det_fin_two]; decide, map_neg, map_one]
    ring
  exact ⟨hm.symm.trans eq, eq ▸ irr, two_readings⟩

theorem independent_product (U : Type*) (word : List U) (x : Pair) :
    let split := fun z : Pair => (z 0, z 1)
    Function.Bijective split ∧
    split (word.foldl (fun z _ => (1 : Module.End Bit Pair) z) x) =
      (word.foldl (fun z _ => z) (x 0), word.foldl (fun z _ => z) (x 1)) ∧
    (∀ i : Fin 2, ∀ j : Fin 2, ((1 : Module.End Bit Pair) ^ i.val) x j = x j) := by
  intro split
  refine ⟨⟨?_, ?_⟩, ?_, by simp⟩
  · intro y z h
    funext i
    fin_cases i
    · exact congrArg Prod.fst h
    · exact congrArg Prod.snd h
  · exact fun y => ⟨![y.1, y.2], Prod.ext rfl rfl⟩
  · induction word with
    | nil => rfl
    | cons _ _ ih => exact ih

end Binary

abbrev Word (B : ℕ) := Fin B → Bool

def prefixBits (B : ℕ) (x : Tape) : Word B := fun j => x.bits j.val

def leftEnd (B : ℕ) (w : Word B) :=
  ∑ j : Fin B, (if w j then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (j.val + 1)

def endpoint (B : ℕ) (w : Word B) (r : Bool) : Tape :=
  ⟨fun n => if h : n < B then w ⟨n, h⟩ else r⟩

theorem endpoint_prefix (B : ℕ) (w : Word B) (r : Bool) :
    prefixBits B (endpoint B w r) = w := by
  funext j
  simp [prefixBits, endpoint, j.isLt]

theorem ternary_split (B : ℕ) (x : Tape) :
    ternaryReadout x = leftEnd B (prefixBits B x) +
      ∑' n : ℕ, (if x.bits (n + B) then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (n + B + 1) := by
  have h := (ternaryTerm_summable x.bits).sum_add_tsum_nat_add B
  have eq : leftEnd B (prefixBits B x) = ∑ n ∈ Finset.range B,
      (if x.bits n then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (n + 1) :=
    Fin.sum_univ_eq_sum_range
      (fun n => (if x.bits n then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (n + 1)) B
  rw [eq]
  exact h.symm

def width (B : ℕ) := (1 / 3 : ℝ) ^ B

theorem endpoint_value (B : ℕ) (w : Word B) (r : Bool) :
    ternaryReadout (endpoint B w r) = leftEnd B w + if r then width B else 0 := by
  rw [ternary_split B, endpoint_prefix]
  have h (n : ℕ) : (endpoint B w r).bits (n + B) = r := by
    simp [endpoint, Nat.not_lt.mpr (Nat.le_add_left B n)]
  simp only [h]
  cases r
  · simp
  · simp only [if_true, ternaryTail_sum, width]

theorem midpoint_error (B : ℕ) (x : Tape) :
    |ternaryReadout x - (leftEnd B (prefixBits B x) + width B / 2)| ≤ width B / 2 := by
  have nn : 0 ≤ ternaryReadout x - leftEnd B (prefixBits B x) := by
    rw [ternary_split B, add_sub_cancel_left]
    exact tsum_nonneg fun _ => by split <;> positivity
  have le : ternaryReadout x - leftEnd B (prefixBits B x) ≤ width B := by
    cases B with
    | zero =>
      simpa [leftEnd, width] using (ternaryReadout_mem_Icc x).2
    | succ t => exact (le_abs_self _).trans ((ternary_tail_exact t).1 x)
  rw [abs_le]
  constructor <;> linarith

theorem endpoint_separation (B : ℕ) (p q : Word B × Bool) (ne : p ≠ q) :
    width B ≤ |ternaryReadout (endpoint B p.1 p.2) - ternaryReadout (endpoint B q.1 q.2)| := by
  rcases p with ⟨x, l⟩
  rcases q with ⟨y, r⟩
  dsimp only
  by_cases same : x = y
  · subst y
    rw [endpoint_value, endpoint_value]
    have hn : 0 ≤ width B := by unfold width; positivity
    cases l <;> cases r <;> simp_all [abs_of_nonneg hn]
  obtain ⟨i, hi⟩ := Function.ne_iff.mp same
  have diff : (endpoint B x l).bits i.val ≠ (endpoint B y r).bits i.val := by
    simpa [endpoint, i.isLt] using hi
  exact (pow_le_pow_of_le_one (by norm_num : (0 : ℝ) ≤ 1 / 3) (by norm_num)
    (Nat.succ_le_of_lt i.isLt)).trans
      ((tapeDist_ge_of_ne_at diff).trans (ternaryCode_bilipschitz _ _).1)

def risk {K : Type*} (c : Tape → K) (g : K → ℝ) :=
  sSup (range fun x => |ternaryReadout x - g (c x)|)

theorem risk_lower (B : ℕ) {K : Type*} [Fintype K] (size : Fintype.card K ≤ 2 ^ B)
    (c : Tape → K) (g : K → ℝ) : width B / 2 ≤ risk c g := by
  obtain ⟨M, bound⟩ := (Set.finite_range (fun k => |g k|)).bddAbove
  have le (x : Tape) : |ternaryReadout x - g (c x)| ≤ risk c g := by
    apply le_csSup _ (Set.mem_range_self x)
    refine ⟨1 + M, ?_⟩
    rintro _ ⟨y, rfl⟩
    exact (abs_sub _ _).trans (add_le_add (abs_le.mpr
      ⟨(by norm_num : (-1 : ℝ) ≤ 0).trans (ternaryReadout_mem_Icc y).1,
        (ternaryReadout_mem_Icc y).2⟩) (bound ⟨_, rfl⟩))
  let e := fun p : Word B × Bool => endpoint B p.1 p.2
  have lt : Fintype.card K < Fintype.card (Word B × Bool) := by
    simp only [Word, Fintype.card_prod, Fintype.card_fun, Fintype.card_bool, Fintype.card_fin]
    have pos : 0 < 2 ^ B := by positivity
    omega
  obtain ⟨p, q, ne, he⟩ := Fintype.exists_ne_map_eq_of_card_lt (c ∘ e) lt
  have h : width B ≤ |ternaryReadout (e p) - ternaryReadout (e q)| :=
    endpoint_separation B p q ne
  have hp := le (e p)
  change c (e p) = c (e q) at he
  rw [he] at hp
  have ht := abs_sub_le (ternaryReadout (e p)) (g (c (e q))) (ternaryReadout (e q))
  rw [abs_sub_comm (g _)] at ht
  linarith [le (e q)]

theorem optimal_prefix (B : ℕ) :
    risk (prefixBits B) (fun w => leftEnd B w + width B / 2) = 1 / (2 * 3 ^ B) := by
  have eq : (1 : ℝ) / (2 * 3 ^ B) = width B / 2 := by
    rw [width, div_pow, one_pow]; ring
  rw [eq]
  apply le_antisymm
  · apply csSup_le (Set.range_nonempty _)
    rintro _ ⟨x, rfl⟩
    exact midpoint_error B x
  · apply risk_lower B
    simp [Word]

theorem thm_finite_cut_minimax (t : ℕ) :
    let g := fun w => ternaryStage t w + 1 / (2 * 3 ^ (t + 1))
    risk (tapePrefix t) g = 1 / (2 * 3 ^ (t + 1)) ∧
    sInf (range (risk (tapePrefix t))) = risk (tapePrefix t) g := by
  intro g
  have eq : (1 : ℝ) / (2 * 3 ^ (t + 1)) = width (t + 1) / 2 := by
    rw [width, div_pow, one_pow]; ring
  have opt : risk (tapePrefix t) g = 1 / (2 * 3 ^ (t + 1)) := by
    unfold g
    rw [eq]
    exact (optimal_prefix (t + 1)).trans eq
  refine ⟨opt, IsLeast.csInf_eq ⟨⟨g, rfl⟩, ?_⟩⟩
  rintro _ ⟨d, rfl⟩
  rw [opt, eq]
  apply risk_lower (t + 1)
  simp

theorem prop_ternary_arbitrary_code (B : ℕ) :
    IsLeast {r | ∃ (c : Tape → Word B) (d : Word B → ℝ), risk c d = r}
      (1 / (2 * 3 ^ B)) := by
  refine ⟨⟨_, _, optimal_prefix B⟩, ?_⟩
  rintro _ ⟨c, d, rfl⟩
  have eq : (1 : ℝ) / (2 * 3 ^ B) = width B / 2 := by
    rw [width, div_pow, one_pow]; ring
  rw [eq]
  exact risk_lower B (by simp [Word]) c d

end

end QICNLean.P1.BaseCoreFiniteCodesAndBridge
