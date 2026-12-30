import QICNLean.QICNP0B1WeightedHistoryAndTopology
import QICNLean.QICNP0B2CircleTowersTernaryAndHilbertDissipation
import QICNLean.QICNObservationBudget
import QICNLean.QICNM5ExactMatchBridge
import QICNLean.QICNProjectiveTransport
import QICNLean.QICNInverseLimitTopology
import Mathlib.Topology.MetricSpace.Basic
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.NormNum
import Mathlib.Tactic.Ring
import Mathlib.Tactic.Positivity
import Mathlib.Tactic.FieldSimp

-- Mathlib requires its own license text. The QICN framework uses the MIT license.
set_option linter.style.header false in
/-!
Copyright (c) 2026 QICN-FRAMEWORK. All rights reserved.

# P0-D 1: Finite-Budget Approximation Barriers, Prefix Embedding & Forward Obstructions

Covers 8 P0 targets (1 P0-C + 7 P0-D, 0 new Mathlib imports, within the 94 cached imports):
1. `basecore:theorem:approximation-barrier-l213` (sharp `2^{-(B+1)}` minimax + weighted SUP)
2. `paper1:theorem:complexity-lower-bound-for-ccr-simulation-l1502` (`B ≥ t` + `2^{-(B+1)}`)
3. `paper1:corollary:impossibility-of-perfect-simulation-l1510` (no fixed `B` + ternary real)
4. `basecore:proposition:thm-noprogressive` (no canonical prefix recovery under NFD)
5. `paper1:proposition:prop-necessity` (surjective prefix tower, closed compact homeomorphism)
6. `paper1:theorem:thm-noprogressive` (forward sections cannot exhaust ramified limit)
7. `paper1:theorem:thm-nosemigroup` (compatible forward semigroups cannot exhaust limit)
8. `paper1:proposition:non-optionality-of-aleph-l1036` (nearest-point selection control)

external_support_certified=false, external_holdout_used=false, human_review_signed=false
-/

namespace QICNLean.P0D.BudgetPrefixAndForwardObstructions

open QICNLean.WeightedSupMetric QICNLean.M5ExactMatchBridge
open QICNLean.P0B.WeightedHistoryAndTopology QICNLean.P0B.CircleTowersAndHilbertDissipation
open Filter Set Finset
open scoped Topology ENNReal BigOperators NNReal

noncomputable section
universe u v

/-! ## Section 1: Binary Prefix Tower, Weighted SUP & Sharp `2^{-(B+1)}` Minimax Barrier -/

section ApproximationBarriers

/-- Discrete `{0, 1}` metric wrapper on `Fin t → Bool` for the binary prefix tower. -/
@[ext]
structure BinPrefixStage (t : ℕ) where
  bits : Fin t → Bool
  deriving DecidableEq

def binPrefixStageDist {t : ℕ} (a b : BinPrefixStage t) : ℝ :=
  if a = b then 0 else 1

instance binPrefixStageMetricSpace (t : ℕ) : MetricSpace (BinPrefixStage t) where
  dist := binPrefixStageDist
  dist_self a := by simp [binPrefixStageDist]
  dist_comm a b := by
    unfold binPrefixStageDist
    by_cases h : a = b
    · simp [h]
    · have h' : b ≠ a := Ne.symm h; simp [h, h']
  dist_triangle a b c := by
    unfold binPrefixStageDist
    split_ifs <;> simp_all
  eq_of_dist_eq_zero {a b} h := by
    by_contra hne
    simp [binPrefixStageDist, hne] at h

/-- First-disagreement prefix distance `2^{-(m+1)}` at first differing 0-based bit `m`. -/
def binPrefixDist (x y : ℕ → Bool) : ℝ := by
  classical
  exact if h : ∃ k : ℕ, x k ≠ y k then (1 / 2 : ℝ) ^ (Nat.find h + 1) else 0

theorem binPrefixDist_nonneg (x y : ℕ → Bool) : 0 ≤ binPrefixDist x y := by
  unfold binPrefixDist
  split_ifs <;> positivity

theorem binPrefixDist_ge_of_ne_at {x y : ℕ → Bool} {k : ℕ} (hk : x k ≠ y k) :
    (1 / 2 : ℝ) ^ (k + 1) ≤ binPrefixDist x y := by
  have hex : ∃ m : ℕ, x m ≠ y m := ⟨k, hk⟩
  unfold binPrefixDist
  rw [dif_pos hex]
  have hle : Nat.find hex ≤ k := Nat.find_min' hex hk
  exact pow_le_pow_of_le_one (by norm_num) (by norm_num) (Nat.succ_le_succ hle)

theorem binPrefixDist_le_of_prefix_eq {x y : ℕ → Bool} {B : ℕ} (h : ∀ k < B, x k = y k) :
    binPrefixDist x y ≤ (1 / 2 : ℝ) ^ (B + 1) := by
  unfold binPrefixDist
  split_ifs with hex
  · have hge : B ≤ Nat.find hex := by
      by_contra hlt
      exact Nat.find_spec hex (h (Nat.find hex) (Nat.lt_of_not_ge hlt))
    exact pow_le_pow_of_le_one (by norm_num) (by norm_num) (Nat.succ_le_succ hge)
  · positivity

/-- Embed `x : ℕ → Bool` into the weighted binary prefix carrier (`w_t = 2^{-t}`). -/
def toBinCarrier (x : ℕ → Bool) : Carrier dyadicWeights BinPrefixStage :=
  ⟨fun _ => ⟨fun i => x i.val⟩⟩

/-- Exact identification: the all-stage weighted SUP distance `rho` on the binary prefix tower
equals `ENNReal.ofReal (binPrefixDist x y)` for every pair of infinite binary histories. -/
theorem binPrefixDist_eq_weighted_sup (x y : ℕ → Bool) :
    rho (toBinCarrier x) (toBinCarrier y) = ENNReal.ofReal (binPrefixDist x y) := by
  have hed : ∀ t : ℕ, edist ((toBinCarrier x).coord t) ((toBinCarrier y).coord t) =
      if (∀ i : Fin t, x i.val = y i.val) then 0 else 1 := fun t => by
    rw [edist_dist]
    change ENNReal.ofReal (binPrefixStageDist _ _) = _
    unfold binPrefixStageDist
    have hiff : (toBinCarrier x).coord t = (toBinCarrier y).coord t ↔
        ∀ i : Fin t, x i.val = y i.val := by
      constructor
      · intro h i; exact congrFun (congrArg BinPrefixStage.bits h) i
      · intro h; ext i; exact h i
    by_cases h : ∀ i : Fin t, x i.val = y i.val
    · rw [if_pos (hiff.mpr h), if_pos h]; simp
    · rw [if_neg (fun he => h (hiff.mp he)), if_neg h]; simp
  by_cases hex : ∃ k : ℕ, x k ≠ y k
  · set m := Nat.find hex
    have hm_ne : x m ≠ y m := Nat.find_spec hex
    have hm_min : ∀ k < m, x k = y k := fun k hk => by
      by_contra hne; exact Nat.find_min hex hk hne
    have hval : binPrefixDist x y = (1 / 2 : ℝ) ^ (m + 1) := by
      unfold binPrefixDist; rw [dif_pos hex]
    rw [hval]
    have hpow_eq : ENNReal.ofReal ((1 / 2 : ℝ) ^ (m + 1)) =
        (dyadicWeights.value (m + 1) : ℝ≥0∞) := by
      simp [dyadicWeights, ENNReal.ofReal_pow]
    rw [hpow_eq]
    apply le_antisymm
    · refine iSup_le fun t => ?_
      rw [hed t]
      by_cases ht : t ≤ m
      · have hall : ∀ i : Fin t, x i.val = y i.val := fun i => hm_min i.val (by omega)
        rw [if_pos hall, mul_zero]; exact bot_le
      · have hge : m + 1 ≤ t := by omega
        split_ifs
        · rw [mul_zero]; exact bot_le
        · rw [mul_one]
          change ((1 / 2 : NNReal) ^ t : ℝ≥0∞) ≤ ((1 / 2 : NNReal) ^ (m + 1) : ℝ≥0∞)
          have hpow : (1 / 2 : NNReal) ^ t ≤ (1 / 2 : NNReal) ^ (m + 1) :=
            pow_le_pow_of_le_one (by norm_num) (by norm_num) hge
          exact_mod_cast hpow
    · have hnot : ¬ ∀ i : Fin (m + 1), x i.val = y i.val := fun hall =>
        hm_ne (hall ⟨m, Nat.lt_succ_self m⟩)
      have hcoord := coordinate_le_rho (toBinCarrier x) (toBinCarrier y) (m + 1)
      rw [hed (m + 1), if_neg hnot, mul_one] at hcoord
      exact hcoord
  · have heq : ∀ k : ℕ, x k = y k := fun k => by
      by_contra hne; exact hex ⟨k, hne⟩
    have hval : binPrefixDist x y = 0 := by unfold binPrefixDist; rw [dif_neg hex]
    rw [hval, ENNReal.ofReal_zero]
    apply le_antisymm _ bot_le
    refine iSup_le fun t => ?_
    rw [hed t, if_pos (show ∀ i : Fin t, x i.val = y i.val from fun i => heq i.val), mul_zero]
    exact le_rfl

/-- Explicit bijection `(Fin B → Bool) ≃ Fin (2 ^ B)` by binary base-2 recursion. -/
def bitsToFin : (B : ℕ) → (Fin B → Bool) → Fin (2 ^ B)
  | 0, _ => ⟨0, by decide⟩
  | B + 1, v =>
    let rest := bitsToFin B (fun i => v i.castSucc)
    ⟨2 * rest.val + (if v (Fin.last B) then 1 else 0), by
      have h := rest.isLt
      rw [pow_succ]; split_ifs <;> omega⟩

def finToBits : (B : ℕ) → Fin (2 ^ B) → (Fin B → Bool)
  | 0, _ => Fin.elim0
  | B + 1, n => fun i =>
    if h : i.val < B then
      finToBits B ⟨n.val / 2, by
        exact Nat.div_lt_of_lt_mul (by simpa [pow_succ, Nat.mul_comm] using n.isLt)⟩ ⟨i.val, h⟩
    else decide (n.val % 2 = 1)

theorem finToBits_bitsToFin : ∀ (B : ℕ) (v : Fin B → Bool), finToBits B (bitsToFin B v) = v
  | 0, v => funext fun i => Fin.elim0 i
  | B + 1, v => by
    funext i
    dsimp only [finToBits, bitsToFin]
    by_cases h : i.val < B
    · rw [dif_pos h]
      have hdiv : (2 * (bitsToFin B (fun j => v j.castSucc)).val +
          (if v (Fin.last B) then 1 else 0)) / 2 =
          (bitsToFin B (fun j => v j.castSucc)).val := by split_ifs <;> omega
      have hfin : ∀ hlt, (⟨(2 * (bitsToFin B (fun j => v j.castSucc)).val +
          (if v (Fin.last B) then 1 else 0)) / 2, hlt⟩ : Fin (2 ^ B)) =
          bitsToFin B (fun j => v j.castSucc) := fun _ => Fin.ext hdiv
      rw [hfin, finToBits_bitsToFin B (fun j => v j.castSucc)]
      rfl
    · rw [dif_neg h]
      have hlast : i = Fin.last B :=
        Fin.ext (Nat.le_antisymm (Nat.le_of_lt_succ i.isLt) (Nat.le_of_not_gt h))
      subst hlast
      have lastBit (q : ℕ) (b : Bool) :
          decide ((2 * q + (if b then 1 else 0)) % 2 = 1) = b := by
        cases b <;> simp
      exact lastBit (bitsToFin B (fun j => v j.castSucc)).val (v (Fin.last B))

theorem bitsToFin_finToBits : ∀ (B : ℕ) (n : Fin (2 ^ B)), bitsToFin B (finToBits B n) = n
  | 0, n => Fin.ext (by have := n.isLt; omega)
  | B + 1, n => by
    have hlt : n.val / 2 < 2 ^ B :=
      Nat.div_lt_of_lt_mul (by simpa [pow_succ, Nat.mul_comm] using n.isLt)
    have hfun : (fun j : Fin B => finToBits (B + 1) n j.castSucc) =
        finToBits B ⟨n.val / 2, hlt⟩ := by
      funext j
      simp only [finToBits, Fin.val_castSucc, dif_pos j.isLt]
    have hend : finToBits (B + 1) n (Fin.last B) = decide (n.val % 2 = 1) := by
      simp only [finToBits, Fin.val_last, lt_irrefl, ↓reduceDIte]
    apply Fin.ext
    rw [bitsToFin]
    dsimp only
    rw [hfun, bitsToFin_finToBits, hend]
    simp only [decide_eq_true_eq]
    split <;> omega

/-- Exact `B`-bit lower bound: every `2^B`-state encoder/decoder on `{0, 1}^ℕ` incurs worst-case
`binPrefixDist` error at least `2^{-(B+1)}`. -/
theorem binary_prefix_code_lower_bound (B : ℕ)
    (c : (ℕ → Bool) → Fin (2 ^ B)) (g : Fin (2 ^ B) → (ℕ → Bool)) :
    ∃ x : ℕ → Bool, (1 / 2 : ℝ) ^ (B + 1) ≤ binPrefixDist x (g (c x)) := by
  let pad : Fin (2 ^ (B + 1)) → (ℕ → Bool) := fun m j =>
    if h : j < B + 1 then finToBits (B + 1) m ⟨j, h⟩ else false
  have hlarge : 2 ^ B < 2 ^ (B + 1) := Nat.pow_lt_pow_right (by norm_num) (Nat.lt_succ_self B)
  obtain ⟨i, j, hij, hcode⟩ := QICNLean.code_collision_of_binary_budget hlarge (fun m => c (pad m))
  have hdiff_bits : finToBits (B + 1) i ≠ finToBits (B + 1) j := fun heq =>
    hij (by rw [← bitsToFin_finToBits (B + 1) i, ← bitsToFin_finToBits (B + 1) j, heq])
  have hex_k : ∃ k : Fin (B + 1), finToBits (B + 1) i k ≠ finToBits (B + 1) j k := by
    by_contra hall; push Not at hall; exact hdiff_bits (funext hall)
  obtain ⟨k, hk⟩ := hex_k
  let z := g (c (pad i))
  have hpi : pad i k.val = finToBits (B + 1) i k := by unfold pad; rw [dif_pos k.isLt]
  have hpj : pad j k.val = finToBits (B + 1) j k := by unfold pad; rw [dif_pos k.isLt]
  have hpow_ge : (1 / 2 : ℝ) ^ (B + 1) ≤ (1 / 2 : ℝ) ^ (k.val + 1) :=
    pow_le_pow_of_le_one (by norm_num) (by norm_num) (Nat.succ_le_of_lt k.isLt)
  by_cases hzi : pad i k.val = z k.val
  · refine ⟨pad j, hpow_ge.trans (binPrefixDist_ge_of_ne_at (k := k.val) ?_)⟩
    rw [← hcode]
    intro hzj
    exact hk (hpi.symm.trans (hzi.trans (hzj.symm.trans hpj)))
  · exact ⟨pad i, hpow_ge.trans (binPrefixDist_ge_of_ne_at (k := k.val) hzi)⟩

/-- Optimal `B`-bit prefix encoder + zero-padding decoder attaining `2^{-(B+1)}` exactly. -/
theorem binary_prefix_code_upper_bound (B : ℕ) :
    let c : (ℕ → Bool) → Fin (2 ^ B) := fun x => bitsToFin B (fun i => x i.val)
    let g : Fin (2 ^ B) → (ℕ → Bool) := fun code j =>
      if h : j < B then finToBits B code ⟨j, h⟩ else false
    (∀ x : ℕ → Bool, binPrefixDist x (g (c x)) ≤ (1 / 2 : ℝ) ^ (B + 1)) ∧
    binPrefixDist (fun _ => true) (g (c (fun _ => true))) = (1 / 2 : ℝ) ^ (B + 1) := by
  intro c g
  have hupper : ∀ x : ℕ → Bool, binPrefixDist x (g (c x)) ≤ (1 / 2 : ℝ) ^ (B + 1) := by
    intro x
    refine binPrefixDist_le_of_prefix_eq fun k hk => ?_
    dsimp only [c, g]
    rw [dif_pos hk, finToBits_bitsToFin]
  refine ⟨hupper, le_antisymm (hupper _) ?_⟩
  refine binPrefixDist_ge_of_ne_at (k := B) ?_
  simp [g]

/-- Exact horizon-`t` binary prefix recovery with a `B`-bit code holds iff `t ≤ B`. -/
theorem binary_horizon_exact_recovery_iff (B t : ℕ) :
    (∃ (c : (ℕ → Bool) → Fin (2 ^ B)) (g : Fin (2 ^ B) → (Fin t → Bool)),
      ∀ (x : ℕ → Bool) (i : Fin t), g (c x) i = x i.val) ↔ t ≤ B := by
  constructor
  · rintro ⟨c, g, hrec⟩
    by_contra hlt
    have hBt : B < t := Nat.lt_of_not_ge hlt
    have hlarge : 2 ^ B < 2 ^ t := Nat.pow_lt_pow_right (by norm_num) hBt
    let pad : Fin (2 ^ t) → (ℕ → Bool) := fun m j =>
      if h : j < t then finToBits t m ⟨j, h⟩ else false
    obtain ⟨i, j, hij, hcode⟩ :=
      QICNLean.code_collision_of_binary_budget hlarge (fun m => c (pad m))
    apply hij
    rw [← bitsToFin_finToBits t i, ← bitsToFin_finToBits t j]
    congr 1
    funext k
    have hi := hrec (pad i) k
    have hj := hrec (pad j) k
    rw [hcode] at hi
    have hEq : pad i k.val = pad j k.val := hi.symm.trans hj
    simpa [pad, k.isLt] using hEq
  · intro htB
    let c : (ℕ → Bool) → Fin (2 ^ B) := fun x => bitsToFin B (fun i => x i.val)
    let g : Fin (2 ^ B) → (Fin t → Bool) := fun code i =>
      finToBits B code ⟨i.val, Nat.lt_of_lt_of_le i.isLt htB⟩
    refine ⟨c, g, fun x i => ?_⟩
    dsimp only [c, g]
    rw [finToBits_bitsToFin]

/-- Target `basecore:theorem:approximation-barrier-l213`: weighted SUP prefix metric equals
`2^{-(m+1)}`, sharp minimax error over `2^B`-state codes is `2^{-(B+1)}`, and exact horizon-`t`
recovery requires `B ≥ t`. -/
theorem thm_approximation_barrier (B : ℕ) :
    (∀ x y : ℕ → Bool,
      rho (toBinCarrier x) (toBinCarrier y) = ENNReal.ofReal (binPrefixDist x y)) ∧
    (∀ (c : (ℕ → Bool) → Fin (2 ^ B)) (g : Fin (2 ^ B) → (ℕ → Bool)),
      ∃ x : ℕ → Bool, (1 / 2 : ℝ) ^ (B + 1) ≤ binPrefixDist x (g (c x))) ∧
    (∃ (c : (ℕ → Bool) → Fin (2 ^ B)) (g : Fin (2 ^ B) → (ℕ → Bool)),
      (∀ x, binPrefixDist x (g (c x)) ≤ (1 / 2 : ℝ) ^ (B + 1)) ∧
      binPrefixDist (fun _ => true) (g (c (fun _ => true))) = (1 / 2 : ℝ) ^ (B + 1)) ∧
    (∀ t : ℕ, (∃ (c : (ℕ → Bool) → Fin (2 ^ B)) (g : Fin (2 ^ B) → (Fin t → Bool)),
      ∀ x i, g (c x) i = x i.val) ↔ t ≤ B) :=
  ⟨binPrefixDist_eq_weighted_sup, binary_prefix_code_lower_bound B,
   ⟨fun x => bitsToFin B (fun i => x i.val),
    fun code j => if h : j < B then finToBits B code ⟨j, h⟩ else false,
    binary_prefix_code_upper_bound B⟩, binary_horizon_exact_recovery_iff B⟩

/-- Target `paper1:theorem:complexity-lower-bound-for-ccr-simulation-l1502`: exact horizon-`t`
prefix recovery requires `B ≥ t`, and optimal uniform error in the prefix metric is `2^{-(B+1)}`. -/
theorem thm_complexity_lower_bound_ccr (B t : ℕ) :
    ((∃ (c : (ℕ → Bool) → Fin (2 ^ B)) (g : Fin (2 ^ B) → (Fin t → Bool)),
      ∀ x i, g (c x) i = x i.val) ↔ t ≤ B) ∧
    (∀ (c : (ℕ → Bool) → Fin (2 ^ B)) (g : Fin (2 ^ B) → (ℕ → Bool)),
      ∃ x : ℕ → Bool, (1 / 2 : ℝ) ^ (B + 1) ≤ binPrefixDist x (g (c x))) ∧
    (∃ (c : (ℕ → Bool) → Fin (2 ^ B)) (g : Fin (2 ^ B) → (ℕ → Bool)),
      ∀ x, binPrefixDist x (g (c x)) ≤ (1 / 2 : ℝ) ^ (B + 1)) :=
  ⟨binary_horizon_exact_recovery_iff B t, binary_prefix_code_lower_bound B,
   ⟨fun x => bitsToFin B (fun i => x i.val),
    fun code j => if h : j < B then finToBits B code ⟨j, h⟩ else false,
    (binary_prefix_code_upper_bound B).1⟩⟩

/-- Target `paper1:corollary:impossibility-of-perfect-simulation-l1510`: no fixed finite `B`-bit
encoder recovers all finite binary prefixes, contrasted with exact real ternary injectivity. -/
theorem cor_impossibility_of_perfect_simulation :
    (∀ B : ℕ, ¬ ∃ (c : (ℕ → Bool) → Fin (2 ^ B)) (g : ∀ t : ℕ, Fin (2 ^ B) → (Fin t → Bool)),
      ∀ (t : ℕ) (x : ℕ → Bool) (i : Fin t), g t (c x) i = x i.val) ∧
    Function.Injective (fun b : ℕ → Bool => ternaryReadout ⟨b⟩) := by
  refine ⟨fun B h => ?_, fun a b hab => ?_⟩
  · rcases h with ⟨c, g, hrec⟩
    have hle : B + 1 ≤ B :=
      (binary_horizon_exact_recovery_iff B (B + 1)).mp ⟨c, g (B + 1), hrec (B + 1)⟩
    omega
  · exact congrArg QICNLean.BridgeTowerSixPredicates.Tape.bits
      (thm_ternary_regime_realization.2.2.2.2.2.2.2 hab)

end ApproximationBarriers

/-! ## Section 2: Targets `basecore:thm-noprogressive` & `paper1:prop-necessity` -/

section PrefixRepresentationAndNFD

/-- Target `basecore:proposition:thm-noprogressive`: under `NFD p`, no finite canonical prefix
map `prefixEval p t` (nor any post-composition `g ∘ prefixEval p t`) determines the inverse
limit `ProjectiveHistories p`. -/
theorem prop_basecore_noprogressive {S : ℕ → Type u}
    (p : (n : ℕ) → S (n + 1) → S n) (h : NFD p) (t : ℕ) :
    ¬ Function.Injective (prefixEval p t) ∧
    (∀ {Y : Type v} (g : ((k : Fin (t + 1)) → S k) → Y),
      ¬ Function.Injective (g ∘ prefixEval p t)) ∧
    (¬ ∃ D : ((k : Fin (t + 1)) → S k) → QICNLean.ProjectiveHistories p,
      Function.LeftInverse D (prefixEval p t)) := by
  have hnot := (nfd_obstructs_all_decoders.{u, v} p h t).2.2.2
  refine ⟨hnot, fun g hg => hnot (fun _ _ he => hg (congrArg g he)),
    fun ⟨D, hD⟩ => hnot hD.injective⟩

/-- Stage space of valid length-`(n+1)` prefixes of a trajectory domain `H ⊆ X^ℕ`. -/
abbrev PrefixStage {X : Type u} (H : Set (ℕ → X)) (n : ℕ) :=
  {s : Fin (n + 1) → X // ∃ h ∈ H, ∀ k : Fin (n + 1), h k.val = s k}

/-- Prefix deletion bonding map `PrefixStage H (n + 1) → PrefixStage H n`. -/
def prefixDel {X : Type u} (H : Set (ℕ → X)) (n : ℕ)
    (s : PrefixStage H (n + 1)) : PrefixStage H n :=
  ⟨fun k => s.val k.castSucc, by
    rcases s.property with ⟨h, hh, hs⟩
    exact ⟨h, hh, fun k => hs k.castSucc⟩⟩

/-- Canonical embedding of `H` into the inverse limit of its finite prefixes. -/
def prefixEmbed {X : Type u} (H : Set (ℕ → X)) (h : H) :
    QICNLean.ProjectiveHistories (prefixDel H) :=
  ⟨fun _ => ⟨fun k => h.val k.val, ⟨h.val, h.property, fun _ => rfl⟩⟩,
   fun _ => Subtype.ext (funext fun _ => rfl)⟩

/-- Target `paper1:proposition:prop-necessity`: prefix deletion maps are surjective, `H` embeds
injectively and continuously into the nonempty inverse limit of its prefixes, and if `X` is a
compact metric space and `H` is closed then `prefixEmbed H` is a homeomorphism `H ≃ₜ lim S_n`. -/
theorem prop_necessity {X : Type u} [MetricSpace X] (H : Set (ℕ → X)) (hne : H.Nonempty) :
    (∀ n, Function.Surjective (prefixDel H n)) ∧
    Nonempty (QICNLean.ProjectiveHistories (prefixDel H)) ∧
    Function.Injective (prefixEmbed H) ∧
    Continuous (prefixEmbed H) ∧
    ([CompactSpace X] → IsClosed H →
      ∃ e : H ≃ₜ QICNLean.ProjectiveHistories (prefixDel H),
        ∀ h : H, e h = prefixEmbed H h) := by
  have hsurj : ∀ n, Function.Surjective (prefixDel H n) := by
    intro n s
    rcases s.property with ⟨h, hh, hs⟩
    refine ⟨⟨fun k => h k.val, ⟨h, hh, fun _ => rfl⟩⟩, ?_⟩
    apply Subtype.ext; funext k; exact hs k
  have hlim_ne : Nonempty (QICNLean.ProjectiveHistories (prefixDel H)) := by
    obtain ⟨h, hh⟩ := hne
    exact ⟨prefixEmbed H ⟨h, hh⟩⟩
  have hinj : Function.Injective (prefixEmbed H) := by
    intro a b hab
    apply Subtype.ext; funext n
    have h1 := congrArg (fun z : QICNLean.ProjectiveHistories (prefixDel H) =>
      (z.val n).val ⟨n, Nat.lt_succ_self n⟩) hab
    simpa [prefixEmbed] using h1
  have hcont : Continuous (prefixEmbed H) := by
    refine (continuous_pi fun n => ?_).subtype_mk _
    exact (continuous_pi fun k => (continuous_apply k.val).comp continuous_subtype_val).subtype_mk _
  refine ⟨hsurj, hlim_ne, hinj, hcont, ?_⟩
  intro hcompX hclH
  haveI : CompactSpace H := isCompact_iff_compactSpace.mp hclH.isCompact
  haveI : T2Space (QICNLean.ProjectiveHistories (prefixDel H)) :=
    projectiveHistories_t2Space (prefixDel H)
  have hbij : Function.Bijective (prefixEmbed H) := by
    refine ⟨hinj, fun y => ?_⟩
    let seq : ℕ → X := fun n => (y.val n).val ⟨n, Nat.lt_succ_self n⟩
    have hagree_y : ∀ (n : ℕ) (k : Fin (n + 1)), (y.val n).val k = seq k.val := by
      intro n
      induction n with
      | zero =>
        intro k
        have hk0 : k = ⟨0, Nat.lt_succ_self 0⟩ := Fin.ext (by omega)
        subst hk0; rfl
      | succ m ih =>
        intro k
        by_cases hk : k.val < m + 1
        · have hbond := congrFun (congrArg Subtype.val (y.property m)) ⟨k.val, hk⟩
          have heq : (y.val (m + 1)).val k = (y.val m).val ⟨k.val, hk⟩ := by
            simpa [prefixDel] using hbond
          exact heq.trans (ih ⟨k.val, hk⟩)
        · have hkm : k = ⟨m + 1, Nat.lt_succ_self (m + 1)⟩ :=
            Fin.ext (Nat.le_antisymm (Nat.le_of_lt_succ k.isLt) (Nat.le_of_not_gt hk))
          subst hkm; rfl
    have hmemH : seq ∈ H := by
      choose hSeq hhSeq hEq using fun n => (y.val n).property
      have htend : Tendsto hSeq atTop (𝓝 seq) := by
        rw [tendsto_pi_nhds]
        intro k
        refine tendsto_atTop_of_eventually_const (i₀ := k) fun n hn => ?_
        exact (hEq n ⟨k, Nat.lt_succ_of_le hn⟩).trans (hagree_y n ⟨k, Nat.lt_succ_of_le hn⟩)
      exact hclH.mem_of_tendsto htend (Eventually.of_forall hhSeq)
    refine ⟨⟨seq, hmemH⟩, Subtype.ext (funext fun n => Subtype.ext (funext fun k => ?_))⟩
    exact (hagree_y n k).symm
  let eqv : H ≃ QICNLean.ProjectiveHistories (prefixDel H) := Equiv.ofBijective _ hbij
  exact ⟨hcont.homeoOfEquivCompactToT2 (f := eqv), fun _ => rfl⟩

/-- Negative control for `prop:necessity`: the alternating 2-state domain `{0101..., 1010...}`
has injective initial evaluation `p_0`, showing prefix representability does not force NFD. -/
theorem prop_necessity_alternating_r0_control :
    let H : Set (ℕ → Bool) := {fun n => decide (n % 2 = 0), fun n => decide (n % 2 = 1)}
    Function.Injective (fun h : H => h.val 0) := by
  intro H a b hab
  change a.val 0 = b.val 0 at hab
  apply Subtype.ext
  rcases a.property with ha | ha <;> rcases b.property with hb | hb
  · rw [ha, hb]
  · exfalso; rw [ha, hb] at hab; simp at hab
  · exfalso; rw [ha, hb] at hab; simp at hab
  · rw [ha, hb]

end PrefixRepresentationAndNFD

/-! ## Section 3: Targets `paper1:thm-noprogressive`, `thm-nosemigroup` & `non-optionality` -/

section ForwardObstructionsAndAleph

/-- Target `paper1:theorem:thm-noprogressive`: if `p_0` is non-injective, no compatible
forward section family `f_t : S_t → S_{t+1}` generates all of `ProjectiveHistories p` as its
orbital histories. -/
theorem thm_paper1_noprogressive {S : ℕ → Type u}
    (p : (n : ℕ) → S (n + 1) → S n) (hnot : ¬ Function.Injective (eval p 0))
    (f : (n : ℕ) → S n → S (n + 1)) (_hsec : ∀ n s, p n (f n s) = s) :
    ∃ x : QICNLean.ProjectiveHistories p, ¬ ∀ n, x.val (n + 1) = f n (x.val n) := by
  have hex : ∃ x y : QICNLean.ProjectiveHistories p, eval p 0 x = eval p 0 y ∧ x ≠ y := by
    by_contra hall
    push Not at hall
    exact hnot fun x y hxy => hall x y hxy
  obtain ⟨x, y, h0, hne⟩ := hex
  by_contra hall
  push Not at hall
  have hx := hall x
  have hy := hall y
  apply hne
  apply Subtype.ext
  funext n
  induction n with
  | zero => exact h0
  | succ m ih => rw [hx m, hy m, ih]

/-- Target `paper1:theorem:thm-nosemigroup`: if `p_0` is non-injective, no compatible
deterministic forward propagator / semigroup family `T m n` generates all projective histories
as orbits `n ↦ T 0 n s₀`; conversely, a forward semigroup on a state space storing full
histories (`H = ProjectiveHistories p`) IS trivially compatible. -/
theorem thm_nosemigroup {S : ℕ → Type u}
    (p : (n : ℕ) → S (n + 1) → S n) (hnot : ¬ Function.Injective (eval p 0))
    (T : (m n : ℕ) → m ≤ n → S m → S n)
    (hTid : ∀ m s, T m m le_rfl s = s)
    (_hTcomp : ∀ k m n (hkm : k ≤ m) (hmn : m ≤ n) s,
      T m n hmn (T k m hkm s) = T k n (hkm.trans hmn) s)
    (_hTbond : ∀ n s₀, p n (T 0 (n + 1) (Nat.zero_le _) s₀) = T 0 n (Nat.zero_le _) s₀) :
    (∃ x : QICNLean.ProjectiveHistories p,
      ¬ ∃ s₀ : S 0, ∀ n, x.val n = T 0 n (Nat.zero_le n) s₀) ∧
    (∃ (G : ℕ → QICNLean.ProjectiveHistories p → QICNLean.ProjectiveHistories p),
      (∀ x, G 0 x = x) ∧ (∀ m n x, G m (G n x) = G (m + n) x)) := by
  refine ⟨?_, ⟨fun _ x => x, fun _ => rfl, fun _ _ _ => rfl⟩⟩
  have hex : ∃ x y : QICNLean.ProjectiveHistories p, eval p 0 x = eval p 0 y ∧ x ≠ y := by
    by_contra hall; push Not at hall; exact hnot fun x y hxy => hall x y hxy
  obtain ⟨x, y, h0, hne⟩ := hex
  by_contra hall; push Not at hall
  obtain ⟨sx, hsx⟩ := hall x
  obtain ⟨sy, hsy⟩ := hall y
  have hs_eq : sx = sy := by
    have hx0 : x.val 0 = sx := (hsx 0).trans (hTid 0 sx)
    have hy0 : y.val 0 = sy := (hsy 0).trans (hTid 0 sy)
    exact hx0.symm.trans (h0.trans hy0)
  apply hne
  apply Subtype.ext; funext n
  rw [hsx n, hsy n, hs_eq]

/-- Set of nearest compatible histories `ℵ(Ψ) = argmin_{Φ ∈ I} d(Φ, Ψ)`. -/
def alephSet {α : Type u} (I : Set α) (d : α → α → ℝ) (Ψ : α) : Set α :=
  {Φ ∈ I | ∀ Φ' ∈ I, d Φ Ψ ≤ d Φ' Ψ}

/-- Target `paper1:proposition:non-optionality-of-aleph-l1036`: every selector from `ℵ(Ψ)` returns
a compatible history in `I` when `ℵ(Ψ)` is nonempty, whereas compatibility alone allows maps
into `I` that fail nearest-point selection (witnessed on the two-history binary identity tower). -/
theorem prop_non_optionality_of_aleph {α : Type u} (I : Set α) (d : α → α → ℝ) :
    (∀ (sel : α → α) (Ψ : α), sel Ψ ∈ alephSet I d Ψ → sel Ψ ∈ I) ∧
    (let I2 : Set (ℕ → DiscreteBit) := {x | ∀ n, x (n + 1) = x n}
     let selConst : (ℕ → DiscreteBit) → (ℕ → DiscreteBit) := fun _ _ => ⟨true⟩
     let zeroHist : ℕ → DiscreteBit := fun _ => ⟨false⟩
     (∀ Ψ, selConst Ψ ∈ I2) ∧
     zeroHist ∈ I2 ∧
     weightedSumDist (1 / 2) zeroHist zeroHist = 0 ∧
     weightedSumDist (1 / 2) (selConst zeroHist) zeroHist = 2 ∧
     selConst zeroHist ∉ alephSet I2 (weightedSumDist (1 / 2)) zeroHist) := by
  refine ⟨fun _ _ h => h.1, ?_⟩
  intro I2 selConst zeroHist
  have h00 : weightedSumDist (1 / 2) zeroHist zeroHist = 0 := weightedSumDist_self _ _
  have h10 : weightedSumDist (1 / 2) (selConst zeroHist) zeroHist = 2 := by
    unfold weightedSumDist
    have hterm : (fun n : ℕ => (1 / 2 : ℝ) ^ n * dist (selConst zeroHist n) (zeroHist n)) =
        fun n => (1 / 2 : ℝ) ^ n := by
      funext n
      have hd : dist (⟨true⟩ : DiscreteBit) ⟨false⟩ = 1 := by
        change discreteBitDist ⟨true⟩ ⟨false⟩ = 1
        simp [discreteBitDist]
      simp [selConst, zeroHist, hd]
    rw [hterm, tsum_geometric_of_lt_one (by norm_num) (by norm_num)]
    norm_num
  refine ⟨fun _ _ => rfl, fun _ => rfl, h00, h10, fun hmem => ?_⟩
  have hle := hmem.2 zeroHist (fun _ => rfl)
  linarith

end ForwardObstructionsAndAleph

end
end QICNLean.P0D.BudgetPrefixAndForwardObstructions
