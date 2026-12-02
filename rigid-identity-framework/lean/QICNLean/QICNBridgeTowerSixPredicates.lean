import QICNLean.QICNPaperVPredicates
import QICNLean.QICNBridgeEquivariant
import QICNLean.QICNHilbertCompactSpectrum
import Mathlib.Topology.Compactness.Compact
import Mathlib.Topology.MetricSpace.Basic
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.NormNum
import Mathlib.Tactic.Ring
import Mathlib.Tactic.Positivity
import Mathlib.Tactic.FieldSimp

/-!
Copyright (c) 2026 QICN-FRAMEWORK. All rights reserved.

# Complete Six-Predicate Realization of the Asymmetric Hilbert--Prefix Tower (Bridge / Paper V)

Closes `bridge:theorem:thm-sigma-equivariant-tower-realization` (`EXACT_MATCH` 1:1) by
instantiating the concrete infinite-dimensional Hilbert space `H = ℓ²(ℕ) ⊕ ℓ²(ℕ)` (realized
as `L2Seq (EuclideanSpace ℝ (Fin 2))`), compact box `Q`, forcing vector `w` (`‖w‖ = √(2/3)`),
exact continuous linear functional `ℓ(z) = (3/2) ⟨w, z⟩` (`‖ℓ‖ = √(3/2) < 2`, `|ℓ(z)| ≤ 1`
on `Q`), index-dependent asymmetric operator `T_b` (`r_L = 1/4 + σ/64`, `r_R = 1/4 - σ/64`),
and exogenous control `v ∈ Q`, proving all six Paper V operational predicates (`P1`--`P6`,
`C_op`) on the asymmetric epoch plant alongside the `d ≥ 7` writable tower and `d ≥ 9`
asymmetric prefix contraction (`L ≤ 1/2`, `ε_eq = 0`, `ε_Σ ≤ 3^{-d}`, fragmentation `≤ 5/4`).
-/

namespace QICNLean.BridgeTowerSixPredicates

open MeasureTheory Set Filter
open scoped Topology ENNReal RealInnerProductSpace
open QICNLean.PaperVPredicates
open QICNLean.BridgeEquivariant
open QICNLean.HilbertCompactSpectrum

noncomputable section

/-! ## Section 1: Concrete Compact Metric Factors `CirclePt` (`𝕋`) and `Tape` (`{0,1}^ℕ`) -/

/-- Unit circle `𝕋 = ℝ / ℤ` realized canonically on `[0, 1)` with `circleDist`. -/
@[ext]
structure CirclePt where
  val : ℝ
  h0 : 0 ≤ val
  h1 : val < 1

/-- Canonical wrap map `ℝ → CirclePt`. -/
def wrapCircle (x : ℝ) : CirclePt :=
  ⟨frac x, frac_nonneg x, frac_lt_one x⟩

theorem wrapCircle_val (x : ℝ) : (wrapCircle x).val = frac x := rfl

theorem circleDist_frac_left (x y : ℝ) : circleDist (frac x) y = circleDist x y := by
  unfold circleDist frac
  have hsub : (x - (Int.floor x : ℝ)) - y = (x - y) - (Int.floor x : ℝ) := by ring
  rw [hsub, Int.floor_sub_intCast]
  push_cast
  ring_nf

theorem circleDist_frac_right (x y : ℝ) : circleDist x (frac y) = circleDist x y := by
  rw [circleDist_symm, circleDist_frac_left, circleDist_symm]

theorem circleDist_eq_zero_iff_of_Ico {x y : ℝ}
    (hx0 : 0 ≤ x) (hx1 : x < 1) (hy0 : 0 ≤ y) (hy1 : y < 1) :
    circleDist x y = 0 ↔ x = y := by
  constructor
  · intro h0
    unfold circleDist at h0
    rcases min_eq_iff.mp h0 with ⟨hf0, _⟩ | ⟨hf1, _⟩
    · unfold frac at hf0
      have hdiff : x - y = (Int.floor (x - y) : ℝ) := by linarith
      have hlt1 : x - y < 1 := by linarith
      have hgt : -1 < x - y := by linarith
      have hk_lt : (Int.floor (x - y) : ℝ) < 1 := by linarith
      have hk_gt : (-1 : ℝ) < (Int.floor (x - y) : ℝ) := by linarith
      have hk1 : Int.floor (x - y) < 1 := by exact_mod_cast hk_lt
      have hk2 : -1 < Int.floor (x - y) := by exact_mod_cast hk_gt
      have hk0 : Int.floor (x - y) = 0 := by omega
      rw [hk0] at hdiff
      simp at hdiff
      linarith
    · have hlt := frac_lt_one (x - y)
      linarith
  · rintro rfl
    unfold circleDist
    have hfz : frac (x - x) = 0 := by
      rw [sub_self]
      exact frac_eq_self le_rfl zero_lt_one
    rw [hfz]
    norm_num

instance : MetricSpace CirclePt where
  dist a b := circleDist a.val b.val
  dist_self a := (circleDist_eq_zero_iff_of_Ico a.h0 a.h1 a.h0 a.h1).mpr rfl
  dist_comm a b := circleDist_symm a.val b.val
  dist_triangle a b c := circleDist_triangle a.val b.val c.val
  eq_of_dist_eq_zero {a b} h := by
    ext
    exact (circleDist_eq_zero_iff_of_Ico a.h0 a.h1 b.h0 b.h1).mp h

theorem circlePt_dist_eq (a b : CirclePt) : dist a b = circleDist a.val b.val := rfl

def circleZero : CirclePt := ⟨0, le_rfl, zero_lt_one⟩
def circleHalf : CirclePt := ⟨1 / 2, by norm_num, by norm_num⟩

instance : Nonempty CirclePt := ⟨circleZero⟩

instance : Nontrivial CirclePt := by
  refine ⟨⟨circleZero, circleHalf, fun h => ?_⟩⟩
  have hv := congrArg CirclePt.val h
  norm_num [circleZero, circleHalf] at hv

/-- `wrapCircle` is 1-Lipschitz from `ℝ` to `CirclePt`. -/
theorem continuous_wrapCircle : Continuous wrapCircle := by
  rw [Metric.continuous_iff]
  intro x ε hε
  refine ⟨ε, hε, fun y hy => ?_⟩
  rw [circlePt_dist_eq, wrapCircle_val, wrapCircle_val, circleDist_frac_left, circleDist_frac_right]
  have h1 : circleDist y x ≤ |y - x| := circleDist_le_abs y x
  rw [Real.dist_eq] at hy
  linarith

/-- `CirclePt` is compact as the continuous image of `[0, 1]`. -/
instance : CompactSpace CirclePt := by
  have hImg : Set.univ = wrapCircle '' Set.Icc (0 : ℝ) 1 := by
    ext a
    simp only [Set.mem_univ, Set.mem_image, true_iff]
    refine ⟨a.val, ⟨a.h0, a.h1.le⟩, ?_⟩
    ext
    exact frac_eq_self a.h0 a.h1
  refine ⟨?_⟩
  rw [hImg]
  exact isCompact_Icc.image continuous_wrapCircle

/-- Binary Cantor space `B = {0,1}^ℕ` with the first-disagreement ultrametric `tapeDist`. -/
@[ext]
structure Tape where
  bits : ℕ → Bool

instance : MetricSpace Tape where
  dist a b := tapeDist a.bits b.bits
  dist_self a := tapeDist_self a.bits
  dist_comm a b := tapeDist_symm a.bits b.bits
  dist_triangle a b c := by
    have hu := tapeDist_ultrametric a.bits b.bits c.bits
    have h1 := tapeDist_nonneg a.bits b.bits
    have h2 := tapeDist_nonneg b.bits c.bits
    exact hu.trans (max_le (by linarith) (by linarith))
  eq_of_dist_eq_zero {a b} h := by
    ext n
    exact congrFun ((tapeDist_eq_zero_iff a.bits b.bits).mp h) n

theorem tape_dist_eq (a b : Tape) : dist a b = tapeDist a.bits b.bits := rfl

def tapeZero : Tape := ⟨fun _ => false⟩
def tapeHeadOne : Tape := ⟨fun n => decide (n = 0)⟩

instance : Nonempty Tape := ⟨tapeZero⟩

instance : Nontrivial Tape := by
  refine ⟨⟨tapeZero, tapeHeadOne, fun h => ?_⟩⟩
  have hb := congrFun (congrArg Tape.bits h) 0
  simp [tapeZero, tapeHeadOne] at hb

/-- Continuity of `Tape.mk` from the compact Tychonoff space `ℕ → Bool` into `(Tape, tapeDist)`. -/
theorem continuous_tapeMk : Continuous Tape.mk := by
  rw [continuous_iff_continuousAt]
  intro b
  rw [Metric.continuousAt_iff']
  intro ε hε
  obtain ⟨m, hm⟩ : ∃ m : ℕ, (1 / 3 : ℝ) ^ m < ε :=
    exists_pow_lt_of_lt_one hε (by norm_num : (1 / 3 : ℝ) < 1)
  have hOpen : IsOpen { b' : ℕ → Bool | ∀ k < m, b' k = b k } := by
    have hEq : { b' : ℕ → Bool | ∀ k < m, b' k = b k } =
        ⋂ k : Fin m, (fun f : ℕ → Bool => f k.val) ⁻¹' {b k.val} := by
      ext b'
      simp only [Set.mem_setOf_eq, Set.mem_iInter, Set.mem_preimage, Set.mem_singleton_iff]
      constructor
      · intro h k; exact h k.val k.isLt
      · intro h k hk; exact h ⟨k, hk⟩
    rw [hEq]
    refine isOpen_iInter_of_finite fun k => ?_
    exact isOpen_discrete _ |>.preimage (continuous_apply k.val)
  have hMem : b ∈ { b' : ℕ → Bool | ∀ k < m, b' k = b k } := fun _ _ => rfl
  refine Filter.mem_of_superset (hOpen.mem_nhds hMem) ?_
  intro b' hb'
  dsimp only [Set.mem_setOf_eq]
  rw [tape_dist_eq]
  classical
  unfold tapeDist
  by_cases hex : ∃ n, b' n ≠ b n
  · rw [dif_pos hex]
    have hge : m ≤ Nat.find hex := by
      by_contra hlt
      exact Nat.find_spec hex (hb' (Nat.find hex) (by omega))
    have hpow : (1 / 3 : ℝ) ^ (Nat.find hex + 1) ≤ (1 / 3 : ℝ) ^ m :=
      pow_le_pow_of_le_one (by norm_num) (by norm_num) (by omega)
    linarith
  · rw [dif_neg hex]
    exact hε

/-- `Tape` is compact by Tychonoff's theorem on `ℕ → Bool`. -/
instance : CompactSpace Tape := by
  have hImg : (Set.univ : Set Tape) = Set.range Tape.mk := by
    ext t
    simp only [Set.mem_univ, Set.mem_range, true_iff]
    exact ⟨t.bits, rfl⟩
  refine ⟨?_⟩
  rw [hImg]
  exact isCompact_range continuous_tapeMk

/-- Binary class/bit wrapper carrying the discrete `{0, 1}` metric without clashing with
Mathlib's default `TopologicalSpace Bool` instance. -/
@[ext]
structure ClassBit where
  bit : Bool
  deriving DecidableEq

def classBitDist (a b : ClassBit) : ℝ := if a = b then 0 else 1

instance : MetricSpace ClassBit where
  dist := classBitDist
  dist_self a := by simp [classBitDist]
  dist_comm a b := by
    unfold classBitDist
    by_cases h : a = b
    · simp [h]
    · have h' : b ≠ a := Ne.symm h; simp [h, h']
  dist_triangle a b c := by
    rcases a with ⟨a⟩; rcases b with ⟨b⟩; rcases c with ⟨c⟩
    cases a <;> cases b <;> cases c <;> simp [classBitDist]
  eq_of_dist_eq_zero {a b} h := by
    by_contra hne
    simp [classBitDist, hne] at h

instance : Finite ClassBit :=
  Finite.of_injective ClassBit.bit fun _ _ h => ClassBit.ext h

instance : CompactSpace ClassBit := inferInstance

/-- Clean ternary code intervals determined by head bit `b 0`:
- `b 0 = false → 0 ≤ ternaryCode b ≤ 1/3`
- `b 0 = true  → 2/3 ≤ ternaryCode b ≤ 1`. -/
theorem ternaryCode_nonneg (b : ℕ → Bool) : 0 ≤ ternaryCode b :=
  tsum_nonneg fun n => by split_ifs <;> positivity

theorem ternaryCode_le_one (b : ℕ → Bool) : ternaryCode b ≤ 1 := by
  have hdom : Summable (fun n : ℕ => (2 : ℝ) * (1 / 3 : ℝ) ^ (n + 1)) := by
    have : (fun n : ℕ => (2 : ℝ) * (1 / 3 : ℝ) ^ (n + 1)) =
        (fun n : ℕ => (2 / 3 : ℝ) * (1 / 3 : ℝ) ^ n) := by
      funext n; rw [pow_succ']; ring
    rw [this]
    exact (summable_geometric_of_lt_one (by norm_num) (by norm_num)).mul_left _
  have hle : ternaryCode b ≤ ∑' n : ℕ, (2 : ℝ) * (1 / 3 : ℝ) ^ (n + 1) := by
    refine Summable.tsum_le_tsum (fun n => ?_) (ternaryTerm_summable b) hdom
    split_ifs
    · exact le_rfl
    · rw [zero_mul]; positivity
  have hsum : (∑' n : ℕ, (2 : ℝ) * (1 / 3 : ℝ) ^ (n + 1)) = 1 := by
    simpa using ternaryTail_sum 0
  linarith

theorem ternaryCode_head_intervals (b : ℕ → Bool) :
    (b 0 = false → ternaryCode b ≤ 1 / 3) ∧
    (b 0 = true → 2 / 3 ≤ ternaryCode b) := by
  have hsplit := (ternaryTerm_summable b).sum_add_tsum_nat_add 1
  rw [Finset.sum_range_one] at hsplit
  have htail_le :
      (∑' n : ℕ, (if b (n + 1) then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (n + 1 + 1)) ≤ 1 / 3 := by
    have hdom : Summable (fun n : ℕ => (2 : ℝ) * (1 / 3 : ℝ) ^ (n + 1 + 1)) := by
      have : (fun n : ℕ => (2 : ℝ) * (1 / 3 : ℝ) ^ (n + 1 + 1)) =
          (fun n : ℕ => (2 / 9 : ℝ) * (1 / 3 : ℝ) ^ n) := by
        funext n; rw [pow_add, pow_add, pow_one]; ring
      rw [this]
      exact (summable_geometric_of_lt_one (by norm_num) (by norm_num)).mul_left _
    have h1 :
        (∑' n : ℕ, (if b (n + 1) then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (n + 1 + 1)) ≤
        ∑' n : ℕ, (2 : ℝ) * (1 / 3 : ℝ) ^ (n + 1 + 1) := by
      refine Summable.tsum_le_tsum (fun n => ?_)
        ((ternaryTerm_summable b).comp_injective (add_left_injective 1)) hdom
      split_ifs
      · exact le_rfl
      · rw [zero_mul]; positivity
    have h2 : (∑' n : ℕ, (2 : ℝ) * (1 / 3 : ℝ) ^ (n + 1 + 1)) = 1 / 3 := by
      simpa using ternaryTail_sum 1
    linarith
  have htail_nonneg :
      0 ≤ ∑' n : ℕ, (if b (n + 1) then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (n + 1 + 1) :=
    tsum_nonneg fun n => by split_ifs <;> positivity
  constructor
  · intro h0
    unfold ternaryCode
    rw [← hsplit, h0]
    simp only [Bool.false_eq_true, ↓reduceIte, zero_mul, zero_add]
    exact htail_le
  · intro h1
    unfold ternaryCode
    rw [← hsplit, h1]
    simp only [↓reduceIte]
    have hlead : (2 : ℝ) * (1 / 3 : ℝ) ^ (0 + 1) = 2 / 3 := by norm_num
    linarith

/-! ## Section 2: Concrete Hilbert Space `H = ℓ²(ℕ) ⊕ ℓ²(ℕ)`, Compact Box `Q`, `w`, `ℓ`, `T_b` -/

abbrev PairR := EuclideanSpace ℝ (Fin 2)
abbrev Hilb2 := L2Seq PairR

/-- Decay radii `a_n = 2^{-(n+1)}` (`1`-based `a_j = 2^{-j}`). -/
def boxRadius (n : ℕ) : ℝ := (1 / 2 : ℝ) ^ (n + 1)

theorem boxRadius_pos (n : ℕ) : 0 < boxRadius n := by
  unfold boxRadius; positivity

theorem boxRadius_sq_summable : Summable (fun n : ℕ => (boxRadius n) ^ 2) := by
  have heq : (fun n : ℕ => (boxRadius n) ^ 2) = fun n => (1 / 4 : ℝ) * (1 / 4 : ℝ) ^ n := by
    funext n
    unfold boxRadius
    rw [← pow_mul, mul_comm (n + 1) 2, pow_mul, pow_succ']
    norm_num
  rw [heq]
  exact (summable_geometric_of_lt_one (by norm_num) (by norm_num)).mul_left _

theorem boxRadius_sq_tsum : (∑' n : ℕ, (boxRadius n) ^ 2) = 1 / 3 := by
  have heq : (fun n : ℕ => (boxRadius n) ^ 2) = fun n => (1 / 4 : ℝ) * (1 / 4 : ℝ) ^ n := by
    funext n
    unfold boxRadius
    rw [← pow_mul, mul_comm (n + 1) 2, pow_mul, pow_succ']
    norm_num
  rw [heq, tsum_mul_left, tsum_geometric_of_lt_one (by norm_num) (by norm_num)]
  norm_num

theorem boxRadius_tail_sum (m : ℕ) :
    (∑' n : ℕ, 2 * (boxRadius (n + m)) ^ 2) = (2 / 3 : ℝ) * (1 / 4 : ℝ) ^ m := by
  have heq : (fun n : ℕ => 2 * (boxRadius (n + m)) ^ 2) =
      fun n => ((1 / 2 : ℝ) * (1 / 4 : ℝ) ^ m) * (1 / 4 : ℝ) ^ n := by
    funext n
    unfold boxRadius
    have hpow : ((1 / 2 : ℝ) ^ (n + m + 1)) ^ 2 = (1 / 4 : ℝ) ^ (n + m + 1) := by
      rw [← pow_mul, mul_comm (n + m + 1) 2, pow_mul]; norm_num
    rw [hpow, pow_add, pow_add, pow_one]
    ring
  rw [heq, tsum_mul_left, tsum_geometric_of_lt_one (by norm_num) (by norm_num)]
  ring

theorem pairR_norm_sq (v : PairR) : ‖v‖ ^ 2 = (v 0) ^ 2 + (v 1) ^ 2 := by
  rw [EuclideanSpace.norm_sq_eq, Fin.sum_univ_two]
  simp [Real.norm_eq_abs, sq_abs]

theorem pairR_inner (u v : PairR) : inner ℝ u v = u 0 * v 0 + u 1 * v 1 := by
  rw [EuclideanSpace.inner_eq_star_dotProduct]
  simp [dotProduct, Fin.sum_univ_two, mul_comm]

/-- Construct a `PairR` vector from `(x, y) : ℝ × ℝ`. -/
def mkPairR (x y : ℝ) : PairR :=
  WithLp.toLp 2 ![x, y]

@[simp] theorem mkPairR_zero (x y : ℝ) : mkPairR x y 0 = x := rfl
@[simp] theorem mkPairR_one (x y : ℝ) : mkPairR x y 1 = y := rfl

/-- Compact Hilbert box `Q = {z ∈ H : ∀ n, |z_n^L| ≤ a_n ∧ |z_n^R| ≤ a_n}`. -/
def hilbBox : Set Hilb2 :=
  { z : Hilb2 | ∀ n : ℕ, |z n 0| ≤ boxRadius n ∧ |z n 1| ≤ boxRadius n }

/-- Construct an element of `Hilb2` from any coordinate sequence bounded by `M * boxRadius n`. -/
theorem bounded_seq_memLp (f : ℕ → ℝ × ℝ) {M : ℝ} (_hM : 0 ≤ M)
    (hf : ∀ n : ℕ, |(f n).1| ≤ M * boxRadius n ∧ |(f n).2| ≤ M * boxRadius n) :
    MemLp (fun n : ℕ => mkPairR (f n).1 (f n).2) 2 countμ := by
  refine ⟨aesm_count _, ?_⟩
  rw [eLpNorm_eq_lintegral_rpow_enorm_toReal (by norm_num) (by norm_num)]
  simp only [ENNReal.toReal_ofNat, one_div]
  rw [lintegral_count]
  have hterm : ∀ n : ℕ, ‖mkPairR (f n).1 (f n).2‖ₑ ^ (2 : ℝ) ≤
      ENNReal.ofReal (2 * M ^ 2 * (boxRadius n) ^ 2) := by
    intro n
    rw [← ofReal_norm, ENNReal.ofReal_rpow_of_nonneg (norm_nonneg _) (by norm_num), Real.rpow_two]
    apply ENNReal.ofReal_le_ofReal
    rw [pairR_norm_sq, mkPairR_zero, mkPairR_one]
    have h1 : (f n).1 ^ 2 ≤ (M * boxRadius n) ^ 2 := by
      rw [← sq_abs (f n).1]
      exact pow_le_pow_left₀ (abs_nonneg _) (hf n).1 2
    have h2 : (f n).2 ^ 2 ≤ (M * boxRadius n) ^ 2 := by
      rw [← sq_abs (f n).2]
      exact pow_le_pow_left₀ (abs_nonneg _) (hf n).2 2
    linarith [show 2 * (M * boxRadius n) ^ 2 = 2 * M ^ 2 * (boxRadius n) ^ 2 by ring]
  have hsum_le : (∑' n : ℕ, ‖mkPairR (f n).1 (f n).2‖ₑ ^ (2 : ℝ)) ≤
      ∑' n : ℕ, ENNReal.ofReal (2 * M ^ 2 * (boxRadius n) ^ 2) :=
    ENNReal.tsum_le_tsum hterm
  have hdom_summable : Summable (fun n : ℕ => 2 * M ^ 2 * (boxRadius n) ^ 2) :=
    boxRadius_sq_summable.mul_left _
  have hdom_lt : (∑' n : ℕ, ENNReal.ofReal (2 * M ^ 2 * (boxRadius n) ^ 2)) < ⊤ := by
    rw [← ENNReal.ofReal_tsum_of_nonneg (fun n => by positivity) hdom_summable]
    exact ENNReal.ofReal_lt_top
  have hlt : (∑' n : ℕ, ‖mkPairR (f n).1 (f n).2‖ₑ ^ (2 : ℝ)) < ⊤ := lt_of_le_of_lt hsum_le hdom_lt
  exact ENNReal.rpow_lt_top_of_nonneg (by norm_num) hlt.ne

def mkHilbOfBound (f : ℕ → ℝ × ℝ) {M : ℝ} (hM : 0 ≤ M)
    (hf : ∀ n : ℕ, |(f n).1| ≤ M * boxRadius n ∧ |(f n).2| ≤ M * boxRadius n) : Hilb2 :=
  (bounded_seq_memLp f hM hf).toLp (fun n => mkPairR (f n).1 (f n).2)

theorem mkHilbOfBound_apply (f : ℕ → ℝ × ℝ) {M : ℝ} (hM : 0 ≤ M)
    (hf : ∀ n : ℕ, |(f n).1| ≤ M * boxRadius n ∧ |(f n).2| ≤ M * boxRadius n) (n : ℕ) :
    (mkHilbOfBound f hM hf) n = mkPairR (f n).1 (f n).2 := by
  have hae := (bounded_seq_memLp f hM hf).coeFn_toLp
  rw [ae_count_eq_iff] at hae
  exact hae n

def mkHilbBox (f : ℕ → ℝ × ℝ)
    (hf : ∀ n : ℕ, |(f n).1| ≤ boxRadius n ∧ |(f n).2| ≤ boxRadius n) : Hilb2 :=
  mkHilbOfBound f zero_le_one (fun n => by simpa [one_mul] using hf n)

theorem mkHilbBox_apply (f : ℕ → ℝ × ℝ)
    (hf : ∀ n : ℕ, |(f n).1| ≤ boxRadius n ∧ |(f n).2| ≤ boxRadius n) (n : ℕ) :
    (mkHilbBox f hf) n = mkPairR (f n).1 (f n).2 :=
  mkHilbOfBound_apply f zero_le_one (fun k => by simpa [one_mul] using hf k) n

theorem mkHilbBox_mem (f : ℕ → ℝ × ℝ)
    (hf : ∀ n : ℕ, |(f n).1| ≤ boxRadius n ∧ |(f n).2| ≤ boxRadius n) :
    mkHilbBox f hf ∈ hilbBox := by
  intro n
  rw [mkHilbBox_apply]
  exact hf n

theorem hilbBox_zero_mem : (0 : Hilb2) ∈ hilbBox := by
  intro n
  have h0 : (0 : Hilb2) n = 0 := by
    have hae := Lp.coeFn_zero PairR 2 countμ
    rw [ae_count_eq_iff] at hae
    exact hae n
  rw [h0]
  simp only [PiLp.zero_apply, abs_zero]
  exact ⟨(boxRadius_pos n).le, (boxRadius_pos n).le⟩

/-- Forcing vector `w = (a, a) ∈ Q` with `‖w‖ = √(2/3) < 7/8`. -/
def wVec : Hilb2 :=
  mkHilbBox (fun n => (boxRadius n, boxRadius n))
    (fun n => ⟨by rw [abs_of_pos (boxRadius_pos n)], by rw [abs_of_pos (boxRadius_pos n)]⟩)

theorem wVec_apply (n : ℕ) : wVec n = mkPairR (boxRadius n) (boxRadius n) :=
  mkHilbBox_apply _ _ n

theorem wVec_mem_hilbBox : wVec ∈ hilbBox := mkHilbBox_mem _ _

theorem norm_wVec_sq : ‖wVec‖ ^ 2 = 2 / 3 := by
  rw [(norm_sq_eq_tsum wVec).2]
  have hterm : (fun n : ℕ => ‖wVec n‖ ^ 2) = fun n => 2 * (boxRadius n) ^ 2 := by
    funext n
    rw [wVec_apply, pairR_norm_sq, mkPairR_zero, mkPairR_one]
    ring
  rw [hterm, tsum_mul_left, boxRadius_sq_tsum]
  norm_num

theorem norm_wVec : ‖wVec‖ = Real.sqrt (2 / 3) := by
  rw [← Real.sqrt_sq (norm_nonneg wVec), norm_wVec_sq]

theorem norm_wVec_lt : ‖wVec‖ < 7 / 8 := by
  rw [norm_wVec]
  have hsq : (2 / 3 : ℝ) < (7 / 8 : ℝ) ^ 2 := by norm_num
  calc
    Real.sqrt (2 / 3) < Real.sqrt ((7 / 8 : ℝ) ^ 2) := Real.sqrt_lt_sqrt (by norm_num) hsq
    _ = 7 / 8 := Real.sqrt_sq (by norm_num)

theorem norm_le_wVec_of_mem_hilbBox {z : Hilb2} (hz : z ∈ hilbBox) : ‖z‖ ≤ ‖wVec‖ := by
  suffices hsq : ‖z‖ ^ 2 ≤ ‖wVec‖ ^ 2 by
    nlinarith [norm_nonneg z, norm_nonneg wVec]
  obtain ⟨hsz, hzq⟩ := norm_sq_eq_tsum z
  obtain ⟨hsw, hwq⟩ := norm_sq_eq_tsum wVec
  rw [hzq, hwq]
  refine Summable.tsum_le_tsum (fun n => ?_) hsz hsw
  rw [pairR_norm_sq, wVec_apply, pairR_norm_sq, mkPairR_zero, mkPairR_one]
  have h0 : (z n 0) ^ 2 ≤ (boxRadius n) ^ 2 := by
    rw [← sq_abs (z n 0)]
    exact pow_le_pow_left₀ (abs_nonneg _) (hz n).1 2
  have h1 : (z n 1) ^ 2 ≤ (boxRadius n) ^ 2 := by
    rw [← sq_abs (z n 1)]
    exact pow_le_pow_left₀ (abs_nonneg _) (hz n).2 2
  linarith

/-- Exact continuous linear functional `ℓ(z) = (3/2) ⟨w, z⟩ = (3/2) ∑_{n≥0} a_n (z_n^L + z_n^R)`. -/
def ellFun : Hilb2 →L[ℝ] ℝ :=
  (3 / 2 : ℝ) • innerSL ℝ wVec

theorem ellFun_norm : ‖ellFun‖ = Real.sqrt (3 / 2) := by
  unfold ellFun
  rw [norm_smul, Real.norm_eq_abs, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 3 / 2),
    innerSL_apply_norm, norm_wVec]
  have hsq : (3 / 2 : ℝ) * Real.sqrt (2 / 3) = Real.sqrt (3 / 2) := by
    have h1 : 0 ≤ (3 / 2 : ℝ) * Real.sqrt (2 / 3) := by positivity
    have h2 : 0 ≤ Real.sqrt (3 / 2) := Real.sqrt_nonneg _
    have hsq_eq : ((3 / 2 : ℝ) * Real.sqrt (2 / 3)) ^ 2 = (Real.sqrt (3 / 2)) ^ 2 := by
      rw [mul_pow, Real.sq_sqrt (by norm_num), Real.sq_sqrt (by norm_num)]
      norm_num
    nlinarith
  exact hsq

theorem ellFun_norm_lt_two : ‖ellFun‖ < 2 := by
  rw [ellFun_norm]
  have hsq : (3 / 2 : ℝ) < (2 : ℝ) ^ 2 := by norm_num
  calc
    Real.sqrt (3 / 2) < Real.sqrt ((2 : ℝ) ^ 2) := Real.sqrt_lt_sqrt (by norm_num) hsq
    _ = 2 := Real.sqrt_sq (by norm_num)

theorem ellFun_apply_tsum (z : Hilb2) :
    ellFun z = (3 / 2 : ℝ) * ∑' n : ℕ, boxRadius n * (z n 0 + z n 1) := by
  change (3 / 2 : ℝ) * inner ℝ wVec z = _
  rw [L2.inner_def]
  have hInt : Integrable (fun n : ℕ => inner ℝ (wVec n) (z n)) countμ :=
    L2.integrable_inner wVec z
  rw [integral_countable hInt]
  congr 1
  refine tsum_congr fun n => ?_
  have hcnt : countμ.real {n} = 1 := by
    simp [Measure.real, countμ]
  rw [hcnt, one_smul, wVec_apply, pairR_inner, mkPairR_zero, mkPairR_one]
  ring

theorem abs_ellFun_le_one {z : Hilb2} (hz : z ∈ hilbBox) : |ellFun z| ≤ 1 := by
  rw [ellFun_apply_tsum, abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 3 / 2)]
  have hdom : Summable (fun n : ℕ => 2 * (boxRadius n) ^ 2) := boxRadius_sq_summable.mul_left 2
  have hterm : ∀ n : ℕ, |boxRadius n * (z n 0 + z n 1)| ≤ 2 * (boxRadius n) ^ 2 := by
    intro n
    rw [abs_mul, abs_of_pos (boxRadius_pos n)]
    have hadd : |z n 0 + z n 1| ≤ 2 * boxRadius n :=
      (abs_add_le _ _).trans (by linarith [(hz n).1, (hz n).2])
    have hmul := mul_le_mul_of_nonneg_left hadd (boxRadius_pos n).le
    linarith [show boxRadius n * (2 * boxRadius n) = 2 * (boxRadius n) ^ 2 by ring]
  have habs_s : Summable (fun n : ℕ => |boxRadius n * (z n 0 + z n 1)|) :=
    Summable.of_nonneg_of_le (fun _ => abs_nonneg _) hterm hdom
  have hnorm_s : Summable (fun n : ℕ => ‖boxRadius n * (z n 0 + z n 1)‖) := by
    simpa only [Real.norm_eq_abs] using habs_s
  have h1 : |∑' n : ℕ, boxRadius n * (z n 0 + z n 1)| ≤
      ∑' n : ℕ, |boxRadius n * (z n 0 + z n 1)| := by
    simpa only [Real.norm_eq_abs] using norm_tsum_le_tsum_norm hnorm_s
  have h2 : (∑' n : ℕ, |boxRadius n * (z n 0 + z n 1)|) ≤ ∑' n : ℕ, 2 * (boxRadius n) ^ 2 :=
    Summable.tsum_le_tsum hterm habs_s hdom
  have h3 : (∑' n : ℕ, 2 * (boxRadius n) ^ 2) = 2 / 3 := by
    rw [tsum_mul_left, boxRadius_sq_tsum]; norm_num
  linarith

/-- Tychonoff product cube parametrizing `hilbBox` continuously. -/
abbrev BoxCoord (n : ℕ) := Set.Icc (-(boxRadius n)) (boxRadius n)
abbrev BoxCube := ∀ n : ℕ, BoxCoord n × BoxCoord n

def cubeToHilb (c : BoxCube) : Hilb2 :=
  mkHilbBox (fun n => ((c n).1.1, (c n).2.1))
    (fun n => ⟨abs_le.mpr (c n).1.2, abs_le.mpr (c n).2.2⟩)

theorem range_cubeToHilb : Set.range cubeToHilb = hilbBox := by
  ext z
  constructor
  · rintro ⟨c, rfl⟩
    exact mkHilbBox_mem _ _
  · intro hz
    refine ⟨fun n => (⟨z n 0, abs_le.mp (hz n).1⟩, ⟨z n 1, abs_le.mp (hz n).2⟩), ?_⟩
    apply Lp.ext
    rw [ae_count_eq_iff]
    intro n
    rw [cubeToHilb, mkHilbBox, mkHilbOfBound_apply]
    ext i
    fin_cases i <;> simp [mkPairR]

/-- Continuity of `cubeToHilb : BoxCube → Hilb2` via the uniform squared tail bound
`∑_{k≥0} 8 a_{k+m}^2 = (8/3) 4^{-m} → 0`. -/
theorem continuous_cubeToHilb : Continuous cubeToHilb := by
  rw [continuous_iff_continuousAt]
  intro c
  rw [Metric.continuousAt_iff']
  intro ε hε
  obtain ⟨m, hm⟩ : ∃ m : ℕ, (8 / 3 : ℝ) * (1 / 4 : ℝ) ^ m < ε ^ 2 / 2 := by
    have hpos : 0 < (3 / 16 : ℝ) * ε ^ 2 := by positivity
    obtain ⟨m, hm⟩ := exists_pow_lt_of_lt_one hpos (by norm_num : (1 / 4 : ℝ) < 1)
    exact ⟨m, by linarith⟩
  let prefSq : BoxCube → ℝ := fun c' =>
    ∑ n ∈ Finset.range m, (((c' n).1.1 - (c n).1.1) ^ 2 + ((c' n).2.1 - (c n).2.1) ^ 2)
  have hPrefCont : Continuous prefSq := by
    refine continuous_finsetSum _ fun n _ => ?_
    have h1 : Continuous (fun c' : BoxCube => (c' n).1.1) :=
      continuous_subtype_val.comp (continuous_fst.comp (continuous_apply n))
    have h2 : Continuous (fun c' : BoxCube => (c' n).2.1) :=
      continuous_subtype_val.comp (continuous_snd.comp (continuous_apply n))
    exact ((h1.sub continuous_const).pow 2).add ((h2.sub continuous_const).pow 2)
  have hPrefZero : prefSq c = 0 := by simp [prefSq]
  have hNhds : { c' : BoxCube | prefSq c' < ε ^ 2 / 2 } ∈ 𝓝 c := by
    have hOpen : IsOpen { c' : BoxCube | prefSq c' < ε ^ 2 / 2 } :=
      isOpen_lt hPrefCont continuous_const
    exact hOpen.mem_nhds (by simp [hPrefZero, sq_pos_of_pos hε])
  refine Filter.mem_of_superset hNhds fun c' hc' => ?_
  dsimp only [Set.mem_setOf_eq]
  rw [dist_eq_norm]
  suffices hsq : ‖cubeToHilb c' - cubeToHilb c‖ ^ 2 < ε ^ 2 by
    nlinarith [norm_nonneg (cubeToHilb c' - cubeToHilb c), hε]
  obtain ⟨hs, htsum⟩ := norm_sq_eq_tsum (cubeToHilb c' - cubeToHilb c)
  rw [htsum, ← hs.sum_add_tsum_nat_add m]
  have hterm : ∀ n : ℕ, ‖(cubeToHilb c' - cubeToHilb c) n‖ ^ 2 =
      ((c' n).1.1 - (c n).1.1) ^ 2 + ((c' n).2.1 - (c n).2.1) ^ 2 := by
    intro n
    have hsub := Lp.coeFn_sub (cubeToHilb c') (cubeToHilb c)
    rw [ae_count_eq_iff] at hsub
    rw [hsub n, Pi.sub_apply, pairR_norm_sq, PiLp.sub_apply, PiLp.sub_apply]
    simp [cubeToHilb, mkHilbBox, mkHilbOfBound_apply]
  have hpref_eq : ∑ n ∈ Finset.range m, ‖(cubeToHilb c' - cubeToHilb c) n‖ ^ 2 = prefSq c' :=
    Finset.sum_congr rfl fun n _ => hterm n
  have htail_le :
      (∑' k : ℕ, ‖(cubeToHilb c' - cubeToHilb c) (k + m)‖ ^ 2) ≤
        (8 / 3 : ℝ) * (1 / 4 : ℝ) ^ m := by
    have hdom : Summable (fun k : ℕ => 4 * (2 * (boxRadius (k + m)) ^ 2)) :=
      ((boxRadius_sq_summable.comp_injective (add_left_injective m)).mul_left 2).mul_left 4
    have hle : (∑' k : ℕ, ‖(cubeToHilb c' - cubeToHilb c) (k + m)‖ ^ 2) ≤
        ∑' k : ℕ, 4 * (2 * (boxRadius (k + m)) ^ 2) := by
      refine Summable.tsum_le_tsum (fun k => ?_)
        (hs.comp_injective (add_left_injective m)) hdom
      rw [hterm (k + m)]
      have h1 : |(c' (k + m)).1.1 - (c (k + m)).1.1| ≤ 2 * boxRadius (k + m) := by
        have ha := abs_le.mpr (c' (k + m)).1.2
        have hb := abs_le.mpr (c (k + m)).1.2
        exact (abs_sub _ _).trans (by linarith)
      have h2 : |(c' (k + m)).2.1 - (c (k + m)).2.1| ≤ 2 * boxRadius (k + m) := by
        have ha := abs_le.mpr (c' (k + m)).2.2
        have hb := abs_le.mpr (c (k + m)).2.2
        exact (abs_sub _ _).trans (by linarith)
      have hs1 : ((c' (k + m)).1.1 - (c (k + m)).1.1) ^ 2 ≤ (2 * boxRadius (k + m)) ^ 2 := by
        rw [← sq_abs]; exact pow_le_pow_left₀ (abs_nonneg _) h1 2
      have hs2 : ((c' (k + m)).2.1 - (c (k + m)).2.1) ^ 2 ≤ (2 * boxRadius (k + m)) ^ 2 := by
        rw [← sq_abs]; exact pow_le_pow_left₀ (abs_nonneg _) h2 2
      linarith
    have hsum_eq : (∑' k : ℕ, 4 * (2 * (boxRadius (k + m)) ^ 2)) =
        (8 / 3 : ℝ) * (1 / 4 : ℝ) ^ m := by
      rw [tsum_mul_left, boxRadius_tail_sum m]; ring
    linarith
  rw [hpref_eq]
  have hc'_lt : prefSq c' < ε ^ 2 / 2 := hc'
  linarith

/-- Genuine Mathlib compactness of the infinite-dimensional Hilbert box `Q`. -/
theorem isCompact_hilbBox : IsCompact hilbBox := by
  rw [← range_cubeToHilb]
  exact isCompact_range continuous_cubeToHilb

/-- Asymmetric port retention rates `r_L(b8) = 1/4 + σ/64`, `r_R(b8) = 1/4 - σ/64`
with `σ = 2 b_9 - 1` (`b8 = true` ↔ `σ = 1`). -/
def rateL (b8 : Bool) : ℝ := if b8 then 17 / 64 else 15 / 64
def rateR (b8 : Bool) : ℝ := if b8 then 15 / 64 else 17 / 64

/-- Diagonal `2×2` operator `(x, y) ↦ (rL * x, rR * y)` on `PairR`. -/
def diagPairCLM (rL rR : ℝ) : PairR →L[ℝ] PairR :=
  LinearMap.mkContinuous
    { toFun := fun v => mkPairR (rL * v 0) (rR * v 1)
      map_add' := fun u v => by
        ext i; fin_cases i <;> simp [mkPairR, mul_add]
      map_smul' := fun c v => by
        ext i; fin_cases i <;> (simp [mkPairR]; ring) }
    (max |rL| |rR|)
    (fun v => by
      change ‖mkPairR (rL * v 0) (rR * v 1)‖ ≤ max |rL| |rR| * ‖v‖
      have hM0 : 0 ≤ max |rL| |rR| := (abs_nonneg rL).trans (le_max_left _ _)
      suffices hsq : ‖mkPairR (rL * v 0) (rR * v 1)‖ ^ 2 ≤ (max |rL| |rR| * ‖v‖) ^ 2 by
        nlinarith [norm_nonneg (mkPairR (rL * v 0) (rR * v 1)), mul_nonneg hM0 (norm_nonneg v)]
      rw [pairR_norm_sq, mkPairR_zero, mkPairR_one, mul_pow, mul_pow, mul_pow, pairR_norm_sq]
      have hL : rL ^ 2 ≤ (max |rL| |rR|) ^ 2 := by
        rw [← sq_abs rL]; exact pow_le_pow_left₀ (abs_nonneg _) (le_max_left _ _) 2
      have hR : rR ^ 2 ≤ (max |rL| |rR|) ^ 2 := by
        rw [← sq_abs rR]; exact pow_le_pow_left₀ (abs_nonneg _) (le_max_right _ _) 2
      have h1 : rL ^ 2 * (v 0) ^ 2 ≤ (max |rL| |rR|) ^ 2 * (v 0) ^ 2 :=
        mul_le_mul_of_nonneg_right hL (sq_nonneg _)
      have h2 : rR ^ 2 * (v 1) ^ 2 ≤ (max |rL| |rR|) ^ 2 * (v 1) ^ 2 :=
        mul_le_mul_of_nonneg_right hR (sq_nonneg _)
      linarith)

theorem diagPairCLM_norm_le (rL rR : ℝ) : ‖diagPairCLM rL rR‖ ≤ max |rL| |rR| :=
  LinearMap.mkContinuous_norm_le _ ((abs_nonneg rL).trans (le_max_left _ _)) _

/-- Index-dependent asymmetric retention operator `T_b : Hilb2 →L[ℝ] Hilb2`
with `‖T_b‖ ≤ 17 / 64`. -/
def asymHilbOp (b8 : Bool) : Hilb2 →L[ℝ] Hilb2 :=
  blockDiagOp (𝕜 := ℝ) (fun _ => diagPairCLM (rateL b8) (rateR b8)) (17 / 64) (by norm_num)
    (fun _ => (diagPairCLM_norm_le _ _).trans (by cases b8 <;> simp [rateL, rateR] <;> norm_num))

theorem asymHilbOp_norm_le (b8 : Bool) : ‖asymHilbOp b8‖ ≤ 17 / 64 :=
  blockDiagOp_norm_le _ _ _ _

theorem asymHilbOp_apply (b8 : Bool) (z : Hilb2) (n : ℕ) :
    (asymHilbOp b8 z) n = mkPairR (rateL b8 * z n 0) (rateR b8 * z n 1) :=
  blockDiagOp_apply _ _ _ _ z n

/-- Concrete Hilbert step `z' = T_b z + (1/4) • v + ((1/32) cos(2πθ)) • w` preserves `Q`
with coordinate bound `≤ (35 / 64) a_n < a_n`. -/
def asymHilbStep (b8 : Bool) (θ : ℝ) (v z : Hilb2) : Hilb2 :=
  asymHilbOp b8 z + (1 / 4 : ℝ) • v + ((1 / 32 : ℝ) * Real.cos (2 * Real.pi * θ)) • wVec

theorem asymHilbStep_apply (b8 : Bool) (θ : ℝ) (v z : Hilb2) (n : ℕ) :
    (asymHilbStep b8 θ v z) n 0 =
      rateL b8 * z n 0 + (1 / 4 : ℝ) * v n 0 +
        (1 / 32 : ℝ) * Real.cos (2 * Real.pi * θ) * boxRadius n ∧
    (asymHilbStep b8 θ v z) n 1 =
      rateR b8 * z n 1 + (1 / 4 : ℝ) * v n 1 +
        (1 / 32 : ℝ) * Real.cos (2 * Real.pi * θ) * boxRadius n := by
  unfold asymHilbStep
  have hadd1 := Lp.coeFn_add (asymHilbOp b8 z + (1 / 4 : ℝ) • v)
    (((1 / 32 : ℝ) * Real.cos (2 * Real.pi * θ)) • wVec)
  have hadd2 := Lp.coeFn_add (asymHilbOp b8 z) ((1 / 4 : ℝ) • v)
  have hsm1 := Lp.coeFn_smul (1 / 4 : ℝ) v
  have hsm2 := Lp.coeFn_smul ((1 / 32 : ℝ) * Real.cos (2 * Real.pi * θ)) wVec
  rw [ae_count_eq_iff] at hadd1 hadd2 hsm1 hsm2
  have hEq : (asymHilbOp b8 z + (1 / 4 : ℝ) • v +
      ((1 / 32 : ℝ) * Real.cos (2 * Real.pi * θ)) • wVec) n =
      (asymHilbOp b8 z) n + (1 / 4 : ℝ) • (v n) +
        ((1 / 32 : ℝ) * Real.cos (2 * Real.pi * θ)) • (wVec n) := by
    rw [hadd1 n, Pi.add_apply, hadd2 n, Pi.add_apply, hsm1 n, Pi.smul_apply, hsm2 n, Pi.smul_apply]
  rw [hEq, asymHilbOp_apply, wVec_apply]
  constructor <;> simp [mkPairR]

theorem asymHilbStep_coord_bound (b8 : Bool) (θ : ℝ) {v z : Hilb2}
    (hv : v ∈ hilbBox) (hz : z ∈ hilbBox) (n : ℕ) :
    |(asymHilbStep b8 θ v z) n 0| ≤ (35 / 64 : ℝ) * boxRadius n ∧
    |(asymHilbStep b8 θ v z) n 1| ≤ (35 / 64 : ℝ) * boxRadius n := by
  obtain ⟨h0, h1⟩ := asymHilbStep_apply b8 θ v z n
  have hrL : |rateL b8| ≤ 17 / 64 := by cases b8 <;> simp [rateL] <;> norm_num
  have hrR : |rateR b8| ≤ 17 / 64 := by cases b8 <;> simp [rateR] <;> norm_num
  have hcos : |Real.cos (2 * Real.pi * θ)| ≤ 1 := Real.abs_cos_le_one _
  have ha : 0 ≤ boxRadius n := (boxRadius_pos n).le
  constructor
  · rw [h0]
    have t1 : |rateL b8 * z n 0| ≤ (17 / 64 : ℝ) * boxRadius n := by
      rw [abs_mul]; exact mul_le_mul hrL (hz n).1 (abs_nonneg _) (by norm_num)
    have t2 : |(1 / 4 : ℝ) * v n 0| ≤ (1 / 4 : ℝ) * boxRadius n := by
      rw [abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 4)]
      exact mul_le_mul_of_nonneg_left (hv n).1 (by norm_num)
    have t3 : |(1 / 32 : ℝ) * Real.cos (2 * Real.pi * θ) * boxRadius n| ≤
        (1 / 32 : ℝ) * boxRadius n := by
      rw [abs_mul, abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 32), abs_of_nonneg ha]
      nlinarith
    have htri : |rateL b8 * z n 0 + (1 / 4 : ℝ) * v n 0 +
        (1 / 32 : ℝ) * Real.cos (2 * Real.pi * θ) * boxRadius n| ≤
        |rateL b8 * z n 0| + |(1 / 4 : ℝ) * v n 0| +
        |(1 / 32 : ℝ) * Real.cos (2 * Real.pi * θ) * boxRadius n| :=
      (abs_add_le _ _).trans (add_le_add (abs_add_le _ _) le_rfl)
    linarith
  · rw [h1]
    have t1 : |rateR b8 * z n 1| ≤ (17 / 64 : ℝ) * boxRadius n := by
      rw [abs_mul]; exact mul_le_mul hrR (hz n).2 (abs_nonneg _) (by norm_num)
    have t2 : |(1 / 4 : ℝ) * v n 1| ≤ (1 / 4 : ℝ) * boxRadius n := by
      rw [abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 4)]
      exact mul_le_mul_of_nonneg_left (hv n).2 (by norm_num)
    have t3 : |(1 / 32 : ℝ) * Real.cos (2 * Real.pi * θ) * boxRadius n| ≤
        (1 / 32 : ℝ) * boxRadius n := by
      rw [abs_mul, abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 32), abs_of_nonneg ha]
      nlinarith
    have htri : |rateR b8 * z n 1 + (1 / 4 : ℝ) * v n 1 +
        (1 / 32 : ℝ) * Real.cos (2 * Real.pi * θ) * boxRadius n| ≤
        |rateR b8 * z n 1| + |(1 / 4 : ℝ) * v n 1| +
        |(1 / 32 : ℝ) * Real.cos (2 * Real.pi * θ) * boxRadius n| :=
      (abs_add_le _ _).trans (add_le_add (abs_add_le _ _) le_rfl)
    linarith

theorem asymHilbStep_mem_hilbBox {b8 : Bool} {θ : ℝ} {v z : Hilb2}
    (hv : v ∈ hilbBox) (hz : z ∈ hilbBox) :
    asymHilbStep b8 θ v z ∈ hilbBox := by
  intro n
  obtain ⟨h0, h1⟩ := asymHilbStep_coord_bound b8 θ hv hz n
  have ha := (boxRadius_pos n).le
  exact ⟨by linarith, by linarith⟩

/-! ## Section 3: Intrinsic Core Space, 5-Coordinate Profile Embedding, and Non-Collapse `> 1/16` -/

/-- Intrinsic core state `(θ, b, z)` of the asymmetric Hilbert--prefix plant with
unit cross-index separation on bit 8 (`b_9`). -/
@[ext]
structure AsymCoreState where
  θ : CirclePt
  b : Tape
  z : Hilb2

/-- Unit cross-index separation term (`0` if `b_9 = b'_9`, `1` otherwise). -/
def indexSep (b b' : Tape) : ℝ :=
  if b.bits 8 = b'.bits 8 then 0 else 1

theorem indexSep_nonneg (b b' : Tape) : 0 ≤ indexSep b b' := by
  unfold indexSep; split_ifs <;> norm_num

theorem indexSep_self (b : Tape) : indexSep b b = 0 := by simp [indexSep]

theorem indexSep_symm (b b' : Tape) : indexSep b b' = indexSep b' b := by
  unfold indexSep
  by_cases h : b.bits 8 = b'.bits 8
  · simp [h]
  · have h' : b'.bits 8 ≠ b.bits 8 := fun heq => h heq.symm
    simp [h, h']

theorem indexSep_triangle (a b c : Tape) : indexSep a c ≤ indexSep a b + indexSep b c := by
  unfold indexSep
  by_cases hac : a.bits 8 = c.bits 8
  · simp only [hac, ↓reduceIte]; split_ifs <;> norm_num
  · simp only [hac, ↓reduceIte]
    by_cases hab : a.bits 8 = b.bits 8
    · have hbc : b.bits 8 ≠ c.bits 8 := fun h => hac (hab.trans h)
      simp [hab, hbc]
    · simp only [hab, ↓reduceIte]; split_ifs <;> norm_num

/-- Intrinsic core metric `d_core = max(d_T, d_B, ‖Δz‖, 1_{b_9 ≠ b'_9})`. -/
def coreDist (x y : AsymCoreState) : ℝ :=
  max (dist x.θ y.θ) (max (dist x.b y.b) (max ‖x.z - y.z‖ (indexSep x.b y.b)))

instance : MetricSpace AsymCoreState where
  dist := coreDist
  dist_self x := by simp [coreDist, indexSep_self]
  dist_comm x y := by simp [coreDist, dist_comm, norm_sub_rev, indexSep_symm]
  dist_triangle x y z := by
    unfold coreDist
    have hθ := dist_triangle x.θ y.θ z.θ
    have hb := dist_triangle x.b y.b z.b
    have hz : ‖x.z - z.z‖ ≤ ‖x.z - y.z‖ + ‖y.z - z.z‖ := by
      simpa [dist_eq_norm] using dist_triangle x.z y.z z.z
    have hi := indexSep_triangle x.b y.b z.b
    apply max_le
    · exact hθ.trans (add_le_add (le_max_left _ _) (le_max_left _ _))
    · apply max_le
      · exact hb.trans (add_le_add ((le_max_left _ _).trans (le_max_right _ _))
          ((le_max_left _ _).trans (le_max_right _ _)))
      · apply max_le
        · exact hz.trans (add_le_add
            (((le_max_left _ _).trans (le_max_right _ _)).trans (le_max_right _ _))
            (((le_max_left _ _).trans (le_max_right _ _)).trans (le_max_right _ _)))
        · exact hi.trans (add_le_add
            (((le_max_right _ _).trans (le_max_right _ _)).trans (le_max_right _ _))
            (((le_max_right _ _).trans (le_max_right _ _)).trans (le_max_right _ _)))
  eq_of_dist_eq_zero {x y} h := by
    have hθ0 : dist x.θ y.θ ≤ 0 := h ▸ le_max_left _ _
    have hb0 : dist x.b y.b ≤ 0 := h ▸ (le_max_left _ _).trans (le_max_right _ _)
    have hz0 : ‖x.z - y.z‖ ≤ 0 :=
      h ▸ ((le_max_left _ _).trans (le_max_right _ _)).trans (le_max_right _ _)
    have hθ : x.θ = y.θ := eq_of_dist_eq_zero (le_antisymm hθ0 dist_nonneg)
    have hb : x.b = y.b := eq_of_dist_eq_zero (le_antisymm hb0 dist_nonneg)
    have hz : x.z = y.z := sub_eq_zero.mp (norm_eq_zero.mp (le_antisymm hz0 (norm_nonneg _)))
    ext1 <;> assumption

theorem coreDist_eq (x y : AsymCoreState) : dist x y = coreDist x y := rfl

/-- The compact core support `A_core = 𝕋 × B × Q` inside `AsymCoreState`. -/
def coreSupport : Set AsymCoreState := { x : AsymCoreState | x.z ∈ hilbBox }

/-- Continuity of `((θ, b), c) ↦ ⟨θ, b, cubeToHilb c⟩` into `(AsymCoreState, coreDist)`. -/
theorem continuous_mkCoreFromCube :
    Continuous (fun p : CirclePt × Tape × BoxCube =>
      AsymCoreState.mk p.1 p.2.1 (cubeToHilb p.2.2)) := by
  rw [continuous_iff_continuousAt]
  intro p
  rw [Metric.continuousAt_iff']
  intro ε hε
  have hContθ : Continuous (fun q : CirclePt × Tape × BoxCube => q.1) := continuous_fst
  have hContb : Continuous (fun q : CirclePt × Tape × BoxCube => q.2.1) :=
    continuous_fst.comp continuous_snd
  have hContz : Continuous (fun q : CirclePt × Tape × BoxCube => cubeToHilb q.2.2) :=
    continuous_cubeToHilb.comp (continuous_snd.comp continuous_snd)
  have h1 : ∀ᶠ q in 𝓝 p, dist q.1 p.1 < ε :=
    (Metric.continuousAt_iff'.mp hContθ.continuousAt) ε hε
  have h2 : ∀ᶠ q in 𝓝 p, dist q.2.1 p.2.1 < min ε ((1 / 3 : ℝ) ^ 9) :=
    (Metric.continuousAt_iff'.mp hContb.continuousAt) (min ε ((1 / 3 : ℝ) ^ 9))
      (lt_min hε (by positivity))
  have h3 : ∀ᶠ q in 𝓝 p, dist (cubeToHilb q.2.2) (cubeToHilb p.2.2) < ε :=
    (Metric.continuousAt_iff'.mp hContz.continuousAt) ε hε
  filter_upwards [h1, h2, h3] with q hq1 hq2 hq3
  rw [coreDist_eq]
  unfold coreDist
  have hb_lt : dist q.2.1 p.2.1 < ε := lt_of_lt_of_le hq2 (min_le_left _ _)
  have hb_bit8 : q.2.1.bits 8 = p.2.1.bits 8 := by
    by_contra hne
    have hge := tapeDist_ge_of_ne_at (b := q.2.1.bits) (b' := p.2.1.bits) (i := 8) hne
    have hlt := lt_of_lt_of_le hq2 (min_le_right _ _)
    rw [tape_dist_eq] at hlt
    linarith
  have hidx : indexSep q.2.1 p.2.1 = 0 := by simp [indexSep, hb_bit8]
  rw [hidx]
  rw [dist_eq_norm] at hq3
  exact max_lt hq1 (max_lt hb_lt (max_lt hq3 hε))

/-- Genuine compactness of `coreSupport` in `(AsymCoreState, coreDist)`. -/
theorem isCompact_coreSupport : IsCompact coreSupport := by
  have hEq : coreSupport = Set.range (fun p : CirclePt × Tape × BoxCube =>
      AsymCoreState.mk p.1 p.2.1 (cubeToHilb p.2.2)) := by
    ext x
    constructor
    · intro hx
      have hx' : x.z ∈ Set.range cubeToHilb := by rwa [range_cubeToHilb]
      rcases hx' with ⟨c, hc⟩
      exact ⟨(x.θ, x.b, c), by ext1 <;> simp [hc]⟩
    · rintro ⟨⟨θ, b, c⟩, rfl⟩
      exact mkHilbBox_mem (fun n => ((c n).1.1, (c n).2.1))
        (fun n => ⟨abs_le.mpr (c n).1.2, abs_le.mpr (c n).2.2⟩)
  rw [hEq]
  exact isCompact_range continuous_mkCoreFromCube

/-- Paper V 5-coordinate profile embedding:
`(1/2 + cos(2πθ)/2, 1/2 + sin(2πθ)/2, 1/2 + cos(2πθ)/2, 1/2 + sin(2πθ)/2, b₁)`. -/
def profile5 (θ : CirclePt) (b : Tape) : EuclideanSpace ℝ (Fin 5) :=
  let c := (1 / 2 : ℝ) + Real.cos (2 * Real.pi * θ.val) / 2
  let s := (1 / 2 : ℝ) + Real.sin (2 * Real.pi * θ.val) / 2
  let b1 : ℝ := if b.bits 0 then 1 else 0
  WithLp.toLp 2 ![c, s, c, s, b1]

theorem continuous_profile5 : Continuous (fun x : AsymCoreState => profile5 x.θ x.b) := by
  rw [continuous_iff_continuousAt]
  intro x
  rw [Metric.continuousAt_iff]
  intro ε hε
  refine ⟨min (ε / 16) (1 / 6), lt_min (by positivity) (by norm_num), fun y hy => ?_⟩
  rw [coreDist_eq] at hy
  have hθ : circleDist y.θ.val x.θ.val < ε / 16 :=
    lt_of_le_of_lt (le_max_left _ _) (lt_of_lt_of_le hy (min_le_left _ _))
  have hb : tapeDist y.b.bits x.b.bits < 1 / 6 :=
    lt_of_le_of_lt ((le_max_left _ _).trans (le_max_right _ _)) (lt_of_lt_of_le hy (min_le_right _ _))
  have hb0 : y.b.bits 0 = x.b.bits 0 := by
    by_contra hne
    have hge := tapeDist_ge_of_ne_at (b := y.b.bits) (b' := x.b.bits) (i := 0) hne
    norm_num at hge
    linarith
  have hcos : |Real.cos (2 * Real.pi * y.θ.val) - Real.cos (2 * Real.pi * x.θ.val)| ≤
      8 * circleDist y.θ.val x.θ.val := cos_circleDist_lipschitz y.θ.val x.θ.val
  have hsin : |Real.sin (2 * Real.pi * y.θ.val) - Real.sin (2 * Real.pi * x.θ.val)| ≤
      8 * circleDist y.θ.val x.θ.val := by
    have hex : ∃ k : ℤ, circleDist y.θ.val x.θ.val = |y.θ.val - x.θ.val - (k : ℝ)| := by
      unfold circleDist
      by_cases h : frac (y.θ.val - x.θ.val) ≤ 1 - frac (y.θ.val - x.θ.val)
      · refine ⟨Int.floor (y.θ.val - x.θ.val), ?_⟩
        rw [min_eq_left h]
        exact (abs_of_nonneg (frac_nonneg _)).symm
      · refine ⟨Int.floor (y.θ.val - x.θ.val) + 1, ?_⟩
        rw [min_eq_right (le_of_not_ge h)]
        have hneg : y.θ.val - x.θ.val - ((Int.floor (y.θ.val - x.θ.val) + 1 : ℤ) : ℝ) ≤ 0 := by
          push_cast; linarith [Int.lt_floor_add_one (y.θ.val - x.θ.val)]
        rw [abs_of_nonpos hneg]; unfold frac; push_cast; ring
    rcases hex with ⟨k, hk⟩
    have hper : Real.sin (2 * Real.pi * y.θ.val) =
        Real.sin (2 * Real.pi * (y.θ.val - (k : ℝ))) := by
      have heq : 2 * Real.pi * y.θ.val =
          2 * Real.pi * (y.θ.val - (k : ℝ)) + (k : ℤ) * (2 * Real.pi) := by ring
      rw [heq, Real.sin_add_int_mul_two_pi]
    have hlip : |Real.sin (2 * Real.pi * (y.θ.val - (k : ℝ))) - Real.sin (2 * Real.pi * x.θ.val)| ≤
        |2 * Real.pi * (y.θ.val - (k : ℝ)) - 2 * Real.pi * x.θ.val| := by
      simpa [Real.dist_eq] using Real.lipschitzWith_sin.dist_le_mul _ _
    have h2pi : 2 * Real.pi ≤ 8 := by linarith [Real.pi_le_four]
    have hfac : |2 * Real.pi * (y.θ.val - (k : ℝ)) - 2 * Real.pi * x.θ.val| =
        (2 * Real.pi) * |y.θ.val - x.θ.val - (k : ℝ)| := by
      rw [show 2 * Real.pi * (y.θ.val - (k : ℝ)) - 2 * Real.pi * x.θ.val =
          (2 * Real.pi) * (y.θ.val - x.θ.val - (k : ℝ)) by ring, abs_mul,
        abs_of_pos (by positivity)]
    rw [hper, hk]
    rw [hfac] at hlip
    have hmul := mul_le_mul_of_nonneg_right h2pi (abs_nonneg (y.θ.val - x.θ.val - (k : ℝ)))
    linarith
  rw [dist_eq_norm]
  suffices hsq : ‖profile5 y.θ y.b - profile5 x.θ x.b‖ ^ 2 < ε ^ 2 by
    nlinarith [norm_nonneg (profile5 y.θ y.b - profile5 x.θ x.b), hε]
  rw [EuclideanSpace.norm_sq_eq, Fin.sum_univ_five]
  simp only [PiLp.sub_apply, Real.norm_eq_abs, sq_abs, profile5, hb0, Matrix.cons_val_zero,
    Matrix.cons_val_one, Matrix.cons_val, sub_self, zero_pow two_ne_zero, add_zero]
  set dc := (Real.cos (2 * Real.pi * y.θ.val) - Real.cos (2 * Real.pi * x.θ.val)) / 2
  set ds := (Real.sin (2 * Real.pi * y.θ.val) - Real.sin (2 * Real.pi * x.θ.val)) / 2
  have hdc : |dc| < ε / 4 := by
    dsimp [dc]; rw [abs_div, abs_of_pos (by norm_num : (0 : ℝ) < 2)]; linarith
  have hds : |ds| < ε / 4 := by
    dsimp [ds]; rw [abs_div, abs_of_pos (by norm_num : (0 : ℝ) < 2)]; linarith
  have hsqc : dc ^ 2 < (ε / 4) ^ 2 := by
    rw [← sq_abs dc]; exact pow_lt_pow_left₀ hdc (abs_nonneg _) two_ne_zero
  have hsqs : ds ^ 2 < (ε / 4) ^ 2 := by
    rw [← sq_abs ds]; exact pow_lt_pow_left₀ hds (abs_nonneg _) two_ne_zero
  have hval :
      ((1 / 2 + Real.cos (2 * Real.pi * y.θ.val) / 2) -
        (1 / 2 + Real.cos (2 * Real.pi * x.θ.val) / 2)) ^ 2 +
      ((1 / 2 + Real.sin (2 * Real.pi * y.θ.val) / 2) -
        (1 / 2 + Real.sin (2 * Real.pi * x.θ.val) / 2)) ^ 2 +
      ((1 / 2 + Real.cos (2 * Real.pi * y.θ.val) / 2) -
        (1 / 2 + Real.cos (2 * Real.pi * x.θ.val) / 2)) ^ 2 +
      ((1 / 2 + Real.sin (2 * Real.pi * y.θ.val) / 2) -
        (1 / 2 + Real.sin (2 * Real.pi * x.θ.val) / 2)) ^ 2 =
      2 * dc ^ 2 + 2 * ds ^ 2 := by dsimp [dc, ds]; ring
  rw [hval]
  nlinarith

/-- Exact Euclidean non-collapse lower bound (`> 1/16`, via `(√2 - 1)/(2√3) > 1/16`):
for every `(θ, b)` and every constant-profile vector `v` whose coordinates `0, 1, 4` agree,
`‖profile5 θ b - v‖ > 1/16`. -/
theorem profile5_collapse_lower_bound (θ : CirclePt) (b : Tape)
    (v : EuclideanSpace ℝ (Fin 5)) (hv01 : v 0 = v 1) (hv04 : v 0 = v 4) :
    (1 / 16 : ℝ) < ‖profile5 θ b - v‖ := by
  set c := v 0
  set α := 2 * Real.pi * θ.val
  set x1 := (1 / 2 : ℝ) + Real.cos α / 2
  set x2 := (1 / 2 : ℝ) + Real.sin α / 2
  set x5 : ℝ := if b.bits 0 then 1 else 0
  have hnorm_ge : (x1 - c) ^ 2 + (x2 - c) ^ 2 + (x5 - c) ^ 2 ≤ ‖profile5 θ b - v‖ ^ 2 := by
    rw [EuclideanSpace.norm_sq_eq, Fin.sum_univ_five]
    simp only [PiLp.sub_apply, Real.norm_eq_abs, sq_abs, profile5, ← hv01, ← hv04]
    have h2 := sq_nonneg (x1 - v 2)
    have h3 := sq_nonneg (x2 - v 3)
    change (x1 - c) ^ 2 + (x2 - c) ^ 2 + (x5 - c) ^ 2 ≤
      (x1 - c) ^ 2 + (x2 - c) ^ 2 + (x1 - v 2) ^ 2 + (x2 - v 3) ^ 2 + (x5 - c) ^ 2
    linarith
  have hAlg : 3 * ((x1 - c) ^ 2 + (x2 - c) ^ 2 + (x5 - c) ^ 2) =
      (x1 + x2 + x5 - 3 * c) ^ 2 + (x1 - x2) ^ 2 + (x1 - x5) ^ 2 + (x2 - x5) ^ 2 := by ring
  have hSumSq : (Real.cos α + Real.sin α) ^ 2 ≤ 2 := by
    have htrig := Real.cos_sq_add_sin_sq α
    nlinarith [sq_nonneg (Real.cos α - Real.sin α)]
  have hAbsCS : |Real.cos α + Real.sin α| ≤ Real.sqrt 2 := by
    rw [← Real.sqrt_sq_eq_abs]
    exact Real.sqrt_le_sqrt hSumSq
  have hCS_lo : -Real.sqrt 2 ≤ Real.cos α + Real.sin α := (abs_le.mp hAbsCS).1
  have hCS_hi : Real.cos α + Real.sin α ≤ Real.sqrt 2 := (abs_le.mp hAbsCS).2
  have hPair : (3 - 2 * Real.sqrt 2) / 4 ≤ (x1 - x5) ^ 2 + (x2 - x5) ^ 2 := by
    have htrig := Real.cos_sq_add_sin_sq α
    cases hb0 : b.bits 0
    · have hx5 : x5 = 0 := by simp [x5, hb0]
      rw [hx5]
      have hid : (x1 - 0) ^ 2 + (x2 - 0) ^ 2 =
          (2 + (Real.cos α ^ 2 + Real.sin α ^ 2) + 2 * (Real.cos α + Real.sin α)) / 4 := by
        dsimp [x1, x2]; ring
      rw [hid, htrig]
      linarith
    · have hx5 : x5 = 1 := by simp [x5, hb0]
      rw [hx5]
      have hid : (x1 - 1) ^ 2 + (x2 - 1) ^ 2 =
          (2 + (Real.cos α ^ 2 + Real.sin α ^ 2) - 2 * (Real.cos α + Real.sin α)) / 4 := by
        dsimp [x1, x2]; ring
      rw [hid, htrig]
      linarith
  have hSqrt2_lt : 128 * Real.sqrt 2 < 189 := by
    have hsq : (128 * Real.sqrt 2) ^ 2 < (189 : ℝ) ^ 2 := by
      rw [mul_pow, Real.sq_sqrt (by norm_num)]
      norm_num
    nlinarith [Real.sqrt_nonneg 2]
  have hDistSq : (1 / 16 : ℝ) ^ 2 < ‖profile5 θ b - v‖ ^ 2 := by
    have h1 := sq_nonneg (x1 + x2 + x5 - 3 * c)
    have h2 := sq_nonneg (x1 - x2)
    linarith
  nlinarith [norm_nonneg (profile5 θ b - v)]

/-- Ambient state space `EuclideanSpace ℝ (Fin 5) × AsymCoreState` (with max metric)
embedding both the compact support `A` and the constant-profile collapse set. -/
abbrev AsymAmbient := EuclideanSpace ℝ (Fin 5) × AsymCoreState

def embedCore (x : AsymCoreState) : AsymAmbient :=
  (profile5 x.θ x.b, x)

theorem continuous_embedCore : Continuous embedCore :=
  continuous_profile5.prodMk continuous_id

def asymSupport : Set AsymAmbient := embedCore '' coreSupport

theorem mem_asymSupport_iff (s : AsymAmbient) :
    s ∈ asymSupport ↔ s.1 = profile5 s.2.θ s.2.b ∧ s.2.z ∈ hilbBox := by
  constructor
  · rintro ⟨x, hx, rfl⟩
    exact ⟨rfl, hx⟩
  · rintro ⟨h1, h2⟩
    refine ⟨s.2, h2, ?_⟩
    exact Prod.ext h1.symm rfl

theorem isCompact_asymSupport : IsCompact asymSupport :=
  isCompact_coreSupport.image continuous_embedCore

def asymCollapseSet : Set AsymAmbient :=
  { s : AsymAmbient | s.1 0 = s.1 1 ∧ s.1 0 = s.1 4 }

/-! ## Section 4: Concrete Asymmetric Epoch Plant (`d ≥ 9`), Exact Equivariance, and `L ≤ 1/2` -/

/-- Full asymmetric epoch command: basic `D_{u,q,v}` (`v ∈ Q`), optional pre-step head flip `W`,
and optional scripted write `sw` through bit 9 (0-indexed sites `3..8`). -/
structure AsymFullCmd where
  u : CirclePt
  q : ℤ
  hq : q = -1 ∨ q = 0 ∨ q = 1
  v : Hilb2
  hv : v ∈ hilbBox
  doFlip : Bool
  sw : Option (Fin 6 × Bool)

/-- Basic sham command `D_{0,0,0}` (no head flip, no switch write). -/
def asymShamCmd : AsymFullCmd :=
  ⟨circleZero, 0, Or.inr (Or.inl rfl), 0, hilbBox_zero_mem, false, none⟩

/-- Target head-flip epoch command (`W` followed by `D_{0,0,0}`). -/
def asymFlipCmd : AsymFullCmd :=
  ⟨circleZero, 0, Or.inr (Or.inl rfl), 0, hilbBox_zero_mem, true, none⟩

/-- Basic signed phase probe command `D_{0,q,0}` (`q ∈ {-1, 1}`). -/
def asymProbeCmd (q : ℤ) (hq : q = -1 ∨ q = 0 ∨ q = 1) : AsymFullCmd :=
  ⟨circleZero, q, hq, 0, hilbBox_zero_mem, false, none⟩

/-- Concrete asymmetric epoch transition on `AsymCoreState`. -/
def asymCoreStep (c : AsymFullCmd) (x : AsymCoreState) : AsymCoreState :=
  let bPre : ℕ → Bool := if c.doFlip then headFlip x.b.bits else x.b.bits
  let b1 : ℝ := if bPre 0 then 1 else 0
  { θ := wrapCircle (c.u.val + (c.q : ℝ) * (1 / 32 : ℝ) * (b1 + ellFun x.z / 4))
    b := ⟨asymScriptWrite c.sw (asymShift bPre)⟩
    z := asymHilbStep (bPre 8) x.θ.val c.v x.z }

/-- Ambient transition extending `asymCoreStep` via `embedCore`. -/
def asymAmbientStep (c : AsymFullCmd) (s : AsymAmbient) : AsymAmbient :=
  embedCore (asymCoreStep c s.2)

theorem asymCoreStep_mem_support (c : AsymFullCmd) {x : AsymCoreState} (hx : x ∈ coreSupport) :
    asymCoreStep c x ∈ coreSupport :=
  asymHilbStep_mem_hilbBox c.hv hx

theorem asymAmbientStep_mem_support (c : AsymFullCmd) {s : AsymAmbient} (hs : s ∈ asymSupport) :
    asymAmbientStep c s ∈ asymSupport := by
  rw [mem_asymSupport_iff] at hs ⊢
  exact ⟨rfl, asymCoreStep_mem_support c hs.2⟩

/-- Prefix truncation `T_d` on `AsymCoreState`: retains full `(θ, z)` and truncates tape at `d`. -/
def asymCoreTrunc (d : ℕ) (x : AsymCoreState) : AsymCoreState :=
  ⟨x.θ, ⟨truncTape d x.b.bits⟩, x.z⟩

/-- Exact reconstruction error bound `ε_Σ ≤ 3^{-d}` for `d ≥ 9` on `AsymCoreState`. -/
theorem asymCoreTrunc_dist_le {d : ℕ} (hd : 9 ≤ d) (x : AsymCoreState) :
    dist (asymCoreTrunc d x) x ≤ (1 / 3 : ℝ) ^ d := by
  rw [coreDist_eq]
  unfold coreDist asymCoreTrunc
  have hθ : dist x.θ x.θ = 0 := dist_self _
  have hz : ‖x.z - x.z‖ = 0 := by simp
  have hb8 : truncTape d x.b.bits 8 = x.b.bits 8 := by simp [truncTape, show 8 < d by omega]
  have hi : indexSep ⟨truncTape d x.b.bits⟩ x.b = 0 := by simp [indexSep, hb8]
  have ht : dist (Tape.mk (truncTape d x.b.bits)) x.b ≤ (1 / 3 : ℝ) ^ d := by
    rw [tape_dist_eq]
    classical
    unfold tapeDist
    by_cases hex : ∃ n, truncTape d x.b.bits n ≠ x.b.bits n
    · rw [dif_pos hex]
      have hge : d ≤ Nat.find hex := by
        by_contra hlt
        have hspec := Nat.find_spec hex
        have hnd : Nat.find hex < d := by omega
        rw [truncTape, if_pos hnd] at hspec
        exact hspec rfl
      exact pow_le_pow_of_le_one (by norm_num) (by norm_num) (by omega)
    · rw [dif_neg hex]; positivity
  rw [hθ, hz, hi]
  exact max_le (by positivity) (max_le ht (max_le (by positivity) (by positivity)))

/-- Exact equivariance `T_d (Φ_c (T_d x)) = T_d (Φ_c x)` (`ε_eq = 0`) for every `d ≥ 9` on
the concrete asymmetric Hilbert--prefix epoch plant. -/
theorem asymCore_exact_equivariance {d : ℕ} (hd : 9 ≤ d) (c : AsymFullCmd) (x : AsymCoreState) :
    asymCoreTrunc d (asymCoreStep c (asymCoreTrunc d x)) = asymCoreTrunc d (asymCoreStep c x) := by
  have hb0 : truncTape d x.b.bits 0 = x.b.bits 0 := by simp [truncTape, show 0 < d by omega]
  have hb8 : truncTape d x.b.bits 8 = x.b.bits 8 := by simp [truncTape, show 8 < d by omega]
  have hPre0 :
      (if c.doFlip then headFlip (truncTape d x.b.bits) else truncTape d x.b.bits) 0 =
        (if c.doFlip then headFlip x.b.bits else x.b.bits) 0 := by
    cases c.doFlip <;> simp [headFlip, hb0]
  have hPre8 :
      (if c.doFlip then headFlip (truncTape d x.b.bits) else truncTape d x.b.bits) 8 =
        (if c.doFlip then headFlip x.b.bits else x.b.bits) 8 := by
    cases c.doFlip <;> simp [headFlip, hb8]
  have htape := asym_tape_exact_equivariance hd c.doFlip c.sw x.b.bits
  ext1
  · simp [asymCoreTrunc, asymCoreStep, hPre0]
  · ext n
    exact congrFun htape n
  · simp [asymCoreTrunc, asymCoreStep, hPre8]

/-- Strict fibre contraction `L ≤ 1/2` on common 9-bit input prefixes for the concrete
asymmetric epoch plant (with true `‖ℓ‖ = √(3/2) < 2`, index-dependent `T_b`, and arbitrary
exogenous `v ∈ Q`). -/
theorem asymCore_fibre_contraction (c : AsymFullCmd) (x y : AsymCoreState)
    (hpref : ∀ k : ℕ, k < 9 → x.b.bits k = y.b.bits k) :
    (∀ k : ℕ, k < 9 → (asymCoreStep c x).b.bits k = (asymCoreStep c y).b.bits k) ∧
    dist (asymCoreStep c x) (asymCoreStep c y) ≤ (1 / 2 : ℝ) * dist x y := by
  set D := dist x y
  have hD_θ : circleDist x.θ.val y.θ.val ≤ D := le_max_left _ _
  have hD_b : tapeDist x.b.bits y.b.bits ≤ D := (le_max_left _ _).trans (le_max_right _ _)
  have hD_z : ‖x.z - y.z‖ ≤ D :=
    ((le_max_left _ _).trans (le_max_right _ _)).trans (le_max_right _ _)
  have hD0 : 0 ≤ D := dist_nonneg
  have hPreEq : ∀ k : ℕ, k < 9 →
      (if c.doFlip then headFlip x.b.bits else x.b.bits) k =
        (if c.doFlip then headFlip y.b.bits else y.b.bits) k := by
    intro k hk
    cases c.doFlip
    · exact hpref k hk
    · by_cases hk0 : k = 0
      · subst hk0; simp [headFlip, hpref 0 (by omega)]
      · simp [headFlip, Function.update_of_ne hk0, hpref k hk]
  have hPre0 := hPreEq 0 (by omega)
  have hPre8 := hPreEq 8 (by omega)
  have hShift := asymShift_common_prefix_contraction hPreEq
  have hKeep : ∀ k : ℕ, k < 9 → (asymCoreStep c x).b.bits k = (asymCoreStep c y).b.bits k := by
    intro k hk
    dsimp [asymCoreStep]
    cases c.sw with
    | none => exact hShift.1 k hk
    | some jv =>
      rcases jv with ⟨j, v⟩
      by_cases hkj : k = j.val + 3
      · simp [asymScriptWrite, hkj]
      · simp [asymScriptWrite, Function.update_of_ne hkj, hShift.1 k hk]
  refine ⟨hKeep, ?_⟩
  rw [coreDist_eq]
  unfold coreDist
  -- (1) Phase row ≤ (λ ‖ℓ‖ / 4) D < (1/64) D ≤ (1/2) D
  have hph : dist (asymCoreStep c x).θ (asymCoreStep c y).θ ≤ (1 / 2 : ℝ) * D := by
    rw [circlePt_dist_eq]
    dsimp only [asymCoreStep]
    rw [wrapCircle_val, wrapCircle_val, circleDist_frac_left, circleDist_frac_right, hPre0]
    refine (circleDist_le_abs _ _).trans ?_
    set b1 : ℝ := if (if c.doFlip then headFlip y.b.bits else y.b.bits) 0 then 1 else 0
    have hdiff :
        (c.u.val + (c.q : ℝ) * (1 / 32 : ℝ) * (b1 + ellFun x.z / 4)) -
          (c.u.val + (c.q : ℝ) * (1 / 32 : ℝ) * (b1 + ellFun y.z / 4)) =
        (c.q : ℝ) * (1 / 128 : ℝ) * ellFun (x.z - y.z) := by
      rw [map_sub]; ring
    rw [hdiff, abs_mul, abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 128)]
    have hq_abs : |(c.q : ℝ)| ≤ 1 := by rcases c.hq with h | h | h <;> rw [h] <;> norm_num
    have hℓ_le : |ellFun (x.z - y.z)| ≤ 2 * D := by
      calc
        |ellFun (x.z - y.z)| = ‖ellFun (x.z - y.z)‖ := (Real.norm_eq_abs _).symm
        _ ≤ ‖ellFun‖ * ‖x.z - y.z‖ := ellFun.le_opNorm _
        _ ≤ 2 * D := mul_le_mul ellFun_norm_lt_two.le hD_z (norm_nonneg _) (by norm_num)
    have h1 : |(c.q : ℝ)| * (1 / 128 : ℝ) ≤ 1 / 128 := by linarith
    have h2 : |(c.q : ℝ)| * (1 / 128 : ℝ) * |ellFun (x.z - y.z)| ≤ (1 / 128 : ℝ) * (2 * D) :=
      mul_le_mul h1 hℓ_le (abs_nonneg _) (by norm_num)
    linarith
  -- (2) Tape row ≤ (1/3) D ≤ (1/2) D
  have htp : dist (asymCoreStep c x).b (asymCoreStep c y).b ≤ (1 / 2 : ℝ) * D := by
    rw [tape_dist_eq]
    have hsw_le : ∀ b₁ b₂ : ℕ → Bool,
        tapeDist (asymScriptWrite c.sw b₁) (asymScriptWrite c.sw b₂) ≤ tapeDist b₁ b₂ := by
      intro b₁ b₂
      cases c.sw with
      | none => exact le_rfl
      | some jv =>
        rcases jv with ⟨j, v⟩
        classical
        by_cases h : ∃ n, asymScriptWrite (some (j, v)) b₁ n ≠
            asymScriptWrite (some (j, v)) b₂ n
        · set k := Nat.find h
          have hk : asymScriptWrite (some (j, v)) b₁ k ≠ asymScriptWrite (some (j, v)) b₂ k :=
            Nat.find_spec h
          have hne_idx : k ≠ j.val + 3 := by
            intro heq; rw [heq] at hk; simp [asymScriptWrite] at hk
          have hbb' : b₁ k ≠ b₂ k := by simpa [asymScriptWrite, Function.update_of_ne hne_idx] using hk
          have hex : ∃ n, b₁ n ≠ b₂ n := ⟨k, hbb'⟩
          have hle : Nat.find hex ≤ k := Nat.find_min' hex hbb'
          simp only [tapeDist, dif_pos h, dif_pos hex]
          exact pow_le_pow_of_le_one (by norm_num) (by norm_num) (Nat.add_le_add_right hle 1)
        · rw [tapeDist, dif_neg h]; exact tapeDist_nonneg _ _
    have hflip_eq :
        tapeDist (if c.doFlip then headFlip x.b.bits else x.b.bits)
          (if c.doFlip then headFlip y.b.bits else y.b.bits) = tapeDist x.b.bits y.b.bits := by
      cases c.doFlip
      · rfl
      · simp only [↓reduceIte]
        have hiff : ∀ n, headFlip x.b.bits n ≠ headFlip y.b.bits n ↔ x.b.bits n ≠ y.b.bits n := by
          intro n
          by_cases hn0 : n = 0
          · subst hn0; simp [headFlip]
          · simp [headFlip, Function.update_of_ne hn0]
        classical
        unfold tapeDist
        by_cases h : ∃ n, x.b.bits n ≠ y.b.bits n
        · have h' : ∃ n, headFlip x.b.bits n ≠ headFlip y.b.bits n := by
            rcases h with ⟨n, hn⟩; exact ⟨n, (hiff n).mpr hn⟩
          rw [dif_pos h', dif_pos h]
          congr 2
          exact le_antisymm
            (Nat.find_min' h' ((hiff _).mpr (Nat.find_spec h)))
            (Nat.find_min' h ((hiff _).mp (Nat.find_spec h')))
        · have h' : ¬ ∃ n, headFlip x.b.bits n ≠ headFlip y.b.bits n := fun ⟨n, hn⟩ =>
            h ⟨n, (hiff n).mp hn⟩
          rw [dif_neg h', dif_neg h]
    calc
      tapeDist (asymCoreStep c x).b.bits (asymCoreStep c y).b.bits
          ≤ tapeDist (asymShift (if c.doFlip then headFlip x.b.bits else x.b.bits))
              (asymShift (if c.doFlip then headFlip y.b.bits else y.b.bits)) := hsw_le _ _
      _ ≤ (1 / 3 : ℝ) * tapeDist (if c.doFlip then headFlip x.b.bits else x.b.bits)
              (if c.doFlip then headFlip y.b.bits else y.b.bits) := hShift.2
      _ = (1 / 3 : ℝ) * tapeDist x.b.bits y.b.bits := by rw [hflip_eq]
      _ ≤ (1 / 3 : ℝ) * D := mul_le_mul_of_nonneg_left hD_b (by norm_num)
      _ ≤ (1 / 2 : ℝ) * D := by linarith
  -- (3) Hilbert row ≤ (17/64 + ‖w‖/4) D ≤ (1/2) D
  have hz : ‖(asymCoreStep c x).z - (asymCoreStep c y).z‖ ≤ (1 / 2 : ℝ) * D := by
    dsimp only [asymCoreStep, asymHilbStep]
    rw [hPre8]
    set b8 := (if c.doFlip then headFlip y.b.bits else y.b.bits) 8
    have hdiff :
        (asymHilbOp b8 x.z + (1 / 4 : ℝ) • c.v +
            ((1 / 32 : ℝ) * Real.cos (2 * Real.pi * x.θ.val)) • wVec) -
          (asymHilbOp b8 y.z + (1 / 4 : ℝ) • c.v +
            ((1 / 32 : ℝ) * Real.cos (2 * Real.pi * y.θ.val)) • wVec) =
        asymHilbOp b8 (x.z - y.z) +
          ((1 / 32 : ℝ) * (Real.cos (2 * Real.pi * x.θ.val) -
            Real.cos (2 * Real.pi * y.θ.val))) • wVec := by
      rw [map_sub]; module
    rw [hdiff]
    have htri := norm_add_le (asymHilbOp b8 (x.z - y.z))
      (((1 / 32 : ℝ) * (Real.cos (2 * Real.pi * x.θ.val) -
        Real.cos (2 * Real.pi * y.θ.val))) • wVec)
    have hOp : ‖asymHilbOp b8 (x.z - y.z)‖ ≤ (17 / 64 : ℝ) * D := by
      calc
        ‖asymHilbOp b8 (x.z - y.z)‖ ≤ ‖asymHilbOp b8‖ * ‖x.z - y.z‖ :=
          (asymHilbOp b8).le_opNorm _
        _ ≤ (17 / 64 : ℝ) * D := mul_le_mul (asymHilbOp_norm_le b8) hD_z (norm_nonneg _) (by norm_num)
    have hCos : ‖((1 / 32 : ℝ) * (Real.cos (2 * Real.pi * x.θ.val) -
        Real.cos (2 * Real.pi * y.θ.val))) • wVec‖ ≤ (‖wVec‖ / 4) * D := by
      rw [norm_smul, Real.norm_eq_abs, abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 32)]
      have hc : |Real.cos (2 * Real.pi * x.θ.val) - Real.cos (2 * Real.pi * y.θ.val)| ≤ 8 * D :=
        (cos_circleDist_lipschitz x.θ.val y.θ.val).trans (by linarith)
      have hmul := mul_le_mul_of_nonneg_right hc (norm_nonneg wVec)
      nlinarith
    have hwlt := norm_wVec_lt
    nlinarith
  -- (4) Index separation is 0 since bit 8 agrees
  have hi : indexSep (asymCoreStep c x).b (asymCoreStep c y).b = 0 := by
    simp [indexSep, hKeep 8 (by omega)]
  rw [hi]
  exact max_le hph (max_le htp (max_le hz (by linarith)))

/-- Truncated prefix step `Ψ_c = T_d ∘ Φ_c` preserves fibre contraction `L ≤ 1/2` for `d ≥ 9`. -/
theorem asymCore_truncated_fibre_contraction {d : ℕ} (hd : 9 ≤ d) (c : AsymFullCmd)
    (x y : AsymCoreState) (hpref : ∀ k : ℕ, k < 9 → x.b.bits k = y.b.bits k) :
    dist (asymCoreTrunc d (asymCoreStep c x)) (asymCoreTrunc d (asymCoreStep c y)) ≤
      (1 / 2 : ℝ) * dist x y := by
  have hStep := asymCore_fibre_contraction c x y hpref
  have htr_le : ∀ u v : AsymCoreState, dist (asymCoreTrunc d u) (asymCoreTrunc d v) ≤ dist u v := by
    intro u v
    rw [coreDist_eq, coreDist_eq]
    unfold coreDist asymCoreTrunc
    have hb8u : truncTape d u.b.bits 8 = u.b.bits 8 := by simp [truncTape, show 8 < d by omega]
    have hb8v : truncTape d v.b.bits 8 = v.b.bits 8 := by simp [truncTape, show 8 < d by omega]
    have hi : indexSep ⟨truncTape d u.b.bits⟩ ⟨truncTape d v.b.bits⟩ = indexSep u.b v.b := by
      simp [indexSep, hb8u, hb8v]
    rw [hi]
    exact max_le (le_max_left _ _)
      (max_le ((tapeDist_trunc_le d u.b.bits v.b.bits).trans ((le_max_left _ _).trans (le_max_right _ _)))
        (max_le (((le_max_left _ _).trans (le_max_right _ _)).trans (le_max_right _ _))
          (((le_max_right _ _).trans (le_max_right _ _)).trans (le_max_right _ _))))
  exact (htr_le _ _).trans hStep.2

/-! ## Section 5: Explicit Sham Fixed-Point Attractor and `AdmissibleSystem` Definition -/

/-- Explicit fixed-point tape under `asymShift` on the fibre determined by `(b 0, b 3..b 8)`. -/
def asymShamTape (b : ℕ → Bool) (n : ℕ) : Bool :=
  if n = 0 then b 0
  else if n = 1 then false
  else if n = 2 then true
  else if n ≤ 8 then b n
  else if (n - 8) % 2 = 1 then !(b 8) else b 8

theorem asymShift_asymShamTape (b : ℕ → Bool) :
    asymShift (asymShamTape b) = asymShamTape b := by
  funext n
  unfold asymShift
  by_cases h0 : n = 0
  · subst h0; simp [asymShamTape]
  · by_cases h1 : n = 1
    · subst h1; simp [asymShamTape]
    · by_cases h2 : n = 2
      · subst h2; simp [asymShamTape]
      · by_cases h8 : n ≤ 8
        · simp [h0, h1, h2, h8, asymShamTape]
        · simp only [h0, h1, h2, h8, ↓reduceIte]
          by_cases h9 : n = 9
          · subst h9; simp [asymShamTape]
          · have hge10 : 10 ≤ n := by omega
            have hnm1_gt8 : ¬ n - 1 ≤ 8 := by omega
            have hnm1_0 : n - 1 ≠ 0 := by omega
            have hnm1_1 : n - 1 ≠ 1 := by omega
            have hnm1_2 : n - 1 ≠ 2 := by omega
            simp only [asymShamTape, hnm1_0, hnm1_1, hnm1_2, hnm1_gt8, h0, h1, h2, h8, ↓reduceIte]
            by_cases hodd : (n - 8) % 2 = 1
            · have hprev : ¬ (n - 1 - 8) % 2 = 1 := by omega
              simp [hodd, hprev]
            · have hprev : (n - 1 - 8) % 2 = 1 := by omega
              simp [hodd, hprev]

/-- Explicit fixed-point Hilbert vector `z̄(b8)` for basic sham `D_{0,0,0}`:
`z̄_n^L = a_n / (32 (1 - r_L))`, `z̄_n^R = a_n / (32 (1 - r_R))`. -/
def asymShamHilb (b8 : Bool) : Hilb2 :=
  mkHilbBox
    (fun n => (boxRadius n / (32 * (1 - rateL b8)), boxRadius n / (32 * (1 - rateR b8))))
    (fun n => by
      have ha : 0 < boxRadius n := boxRadius_pos n
      cases b8
      · simp only [rateL, rateR, Bool.false_eq_true, ↓reduceIte]
        constructor
        · rw [abs_of_pos (by positivity)]; linarith [show boxRadius n / (32 * (1 - 15 / 64 : ℝ)) = (2 / 49 : ℝ) * boxRadius n by ring]
        · rw [abs_of_pos (by positivity)]; linarith [show boxRadius n / (32 * (1 - 17 / 64 : ℝ)) = (2 / 47 : ℝ) * boxRadius n by ring]
      · simp only [rateL, rateR, ↓reduceIte]
        constructor
        · rw [abs_of_pos (by positivity)]; linarith [show boxRadius n / (32 * (1 - 17 / 64 : ℝ)) = (2 / 47 : ℝ) * boxRadius n by ring]
        · rw [abs_of_pos (by positivity)]; linarith [show boxRadius n / (32 * (1 - 15 / 64 : ℝ)) = (2 / 49 : ℝ) * boxRadius n by ring])

theorem asymShamHilb_mem (b8 : Bool) : asymShamHilb b8 ∈ hilbBox := mkHilbBox_mem _ _

theorem asymShamHilb_fixed (b8 : Bool) :
    asymHilbStep b8 0 0 (asymShamHilb b8) = asymShamHilb b8 := by
  apply Lp.ext
  rw [ae_count_eq_iff]
  intro n
  have h0_zero : (0 : Hilb2) n = 0 := by
    have hae := Lp.coeFn_zero PairR 2 countμ
    rw [ae_count_eq_iff] at hae; exact hae n
  obtain ⟨h0, h1⟩ := asymHilbStep_apply b8 0 0 (asymShamHilb b8) n
  have hval : (asymShamHilb b8) n =
      mkPairR (boxRadius n / (32 * (1 - rateL b8))) (boxRadius n / (32 * (1 - rateR b8))) :=
    mkHilbBox_apply _ _ n
  ext i
  fin_cases i
  · change (asymHilbStep b8 0 0 (asymShamHilb b8)) n 0 = (asymShamHilb b8) n 0
    rw [h0, hval, h0_zero]
    simp only [mkPairR_zero, PiLp.zero_apply, mul_zero, add_zero, Real.cos_zero, mul_one]
    cases b8 <;> simp [rateL] <;> ring
  · change (asymHilbStep b8 0 0 (asymShamHilb b8)) n 1 = (asymShamHilb b8) n 1
    rw [h1, hval, h0_zero]
    simp only [mkPairR_one, PiLp.zero_apply, mul_zero, add_zero, Real.cos_zero, mul_one]
    cases b8 <;> simp [rateR] <;> ring

/-- Explicit sham fixed point on the fibre of `x`. -/
def asymShamFixed (x : AsymCoreState) : AsymCoreState :=
  ⟨circleZero, ⟨asymShamTape x.b.bits⟩, asymShamHilb (x.b.bits 8)⟩

theorem asymShamFixed_mem (x : AsymCoreState) : asymShamFixed x ∈ coreSupport :=
  asymShamHilb_mem _

theorem asymShamFixed_isFixed (x : AsymCoreState) :
    asymCoreStep asymShamCmd (asymShamFixed x) = asymShamFixed x := by
  have hb8 : asymShamTape x.b.bits 8 = x.b.bits 8 := by simp [asymShamTape]
  ext1
  · ext
    simp [asymCoreStep, asymShamCmd, asymShamFixed, wrapCircle, circleZero, frac_eq_self]
  · ext n
    simp [asymCoreStep, asymShamCmd, asymShamFixed, asymScriptWrite, asymShift_asymShamTape]
  · simp [asymCoreStep, asymShamCmd, asymShamFixed, circleZero, hb8, asymShamHilb_fixed]

/-- After 2 steps of `asymShamCmd`, every state agrees with `asymShamFixed x` on bits `0..8`. -/
theorem asymSham_two_steps_prefix (x : AsymCoreState) :
    ∀ k : ℕ, k < 9 →
      ((asymCoreStep asymShamCmd)^[2] x).b.bits k = (asymShamFixed x).b.bits k := by
  intro k hk
  simp only [Function.iterate_succ, Function.iterate_zero, Function.comp_apply, id_eq,
    asymCoreStep, asymShamCmd, asymScriptWrite, asymShamFixed, Bool.false_eq_true, ↓reduceIte]
  unfold asymShift asymShamTape
  interval_cases k <;> simp

/-- Exponential convergence of every core state to its explicit sham fixed point. -/
theorem asymSham_tendsto_fixed (x : AsymCoreState) :
    Tendsto (fun n : ℕ => (asymCoreStep asymShamCmd)^[n] x) atTop (𝓝 (asymShamFixed x)) := by
  set a := asymShamFixed x
  have haFix : ∀ m : ℕ, (asymCoreStep asymShamCmd)^[m] a = a := by
    intro m
    induction m with
    | zero => rfl
    | succ k ih => rw [Function.iterate_succ_apply', ih, asymShamFixed_isFixed]
  have hStepBound : ∀ k : ℕ,
      (∀ j < 9, ((asymCoreStep asymShamCmd)^[k + 2] x).b.bits j = a.b.bits j) ∧
      dist ((asymCoreStep asymShamCmd)^[k + 2] x) a ≤
        (1 / 2 : ℝ) ^ k * dist ((asymCoreStep asymShamCmd)^[2] x) a := by
    intro k
    induction k with
    | zero =>
      simp only [zero_add, pow_zero, one_mul]
      exact ⟨asymSham_two_steps_prefix x, le_rfl⟩
    | succ m ih =>
      have hStep := asymCore_fibre_contraction asymShamCmd
        ((asymCoreStep asymShamCmd)^[m + 2] x) a ih.1
      rw [asymShamFixed_isFixed] at hStep
      refine ⟨?_, ?_⟩
      · intro j hj
        have heq : m + 1 + 2 = (m + 2) + 1 := by omega
        rw [heq, Function.iterate_succ_apply']
        exact hStep.1 j hj
      · have heq : m + 1 + 2 = (m + 2) + 1 := by omega
        rw [heq, Function.iterate_succ_apply']
        calc
          dist (asymCoreStep asymShamCmd ((asymCoreStep asymShamCmd)^[m + 2] x)) a
              ≤ (1 / 2 : ℝ) * dist ((asymCoreStep asymShamCmd)^[m + 2] x) a := hStep.2
          _ ≤ (1 / 2 : ℝ) * ((1 / 2 : ℝ) ^ m * dist ((asymCoreStep asymShamCmd)^[2] x) a) :=
            mul_le_mul_of_nonneg_left ih.2 (by norm_num)
          _ = (1 / 2 : ℝ) ^ (m + 1) * dist ((asymCoreStep asymShamCmd)^[2] x) a := by
            rw [pow_succ']; ring
  rw [Metric.tendsto_atTop]
  intro ε hε
  set d2 := dist ((asymCoreStep asymShamCmd)^[2] x) a
  have hTend : Tendsto (fun k : ℕ => (1 / 2 : ℝ) ^ k * d2) atTop (𝓝 (0 * d2)) :=
    (tendsto_pow_atTop_nhds_zero_of_lt_one (by norm_num) (by norm_num)).mul_const d2
  rw [zero_mul, Metric.tendsto_atTop] at hTend
  obtain ⟨K, hK⟩ := hTend ε hε
  refine ⟨K + 2, fun n hn => ?_⟩
  have hnm : n = (n - 2) + 2 := by omega
  rw [hnm]
  have h1 := (hStepBound (n - 2)).2
  have h2 := hK (n - 2) (by omega)
  rw [Real.dist_eq, sub_zero, abs_of_nonneg (mul_nonneg (by positivity) dist_nonneg)] at h2
  linarith

/-- Readout codomain family for the 3 fixed channels `{r₀, r₁, c}` of Paper V. -/
def AsymReadoutType : Fin 3 → Type
  | ⟨0, _⟩ => CirclePt
  | ⟨1, _⟩ => CirclePt
  | ⟨2, _⟩ => ℝ × Hilb2

instance (i : Fin 3) : MetricSpace (AsymReadoutType i) :=
  match i with
  | ⟨0, _⟩ => inferInstanceAs (MetricSpace CirclePt)
  | ⟨1, _⟩ => inferInstanceAs (MetricSpace CirclePt)
  | ⟨2, _⟩ => inferInstanceAs (MetricSpace (ℝ × Hilb2))

def asymReadout (i : Fin 3) (s : AsymAmbient) : AsymReadoutType i :=
  match i with
  | ⟨0, _⟩ => s.2.θ
  | ⟨1, _⟩ => s.2.θ
  | ⟨2, _⟩ => (ternaryCode s.2.b.bits, (1 / 16 : ℝ) • s.2.z)

def asymChannelWeight : Fin 3 → ℝ
  | ⟨0, _⟩ => 1
  | ⟨1, _⟩ => 1 / 3
  | ⟨2, _⟩ => 1

/-- Paper V `AdmissibleSystem` for the concrete asymmetric Hilbert--prefix epoch plant. -/
def asymEpochSystem : AdmissibleSystem AsymAmbient AsymFullCmd (Fin 3) AsymReadoutType where
  Phi := asymAmbientStep
  readout := asymReadout
  channelWeight := asymChannelWeight
  hWeightPos := fun i => by fin_cases i <;> simp [asymChannelWeight]
  gamma := fun s => Metric.infDist s asymSupport
  collapseSet := asymCollapseSet

/-! ## Section 6: Verification of All Six Predicates (`P1`--`P6`) on `asymEpochSystem` -/

/-- P1 (`I_per`) on the asymmetric epoch plant with persistence margin `1 / 16`. -/
theorem asymEpoch_satisfies_iper :
    SatisfiesIper asymEpochSystem asymSupport (1 / 16) where
  hDeltaPos := by norm_num
  hNonempty := ⟨embedCore ⟨circleZero, tapeZero, 0⟩, ⟨⟨circleZero, tapeZero, 0⟩, hilbBox_zero_mem, rfl⟩⟩
  hCompact := isCompact_asymSupport
  hAdmissible := fun s hs => by
    change Metric.infDist s asymSupport ≤ 0
    rw [Metric.infDist_zero_of_mem hs]
  hForwardInvariant := fun c s hs => asymAmbientStep_mem_support c hs
  hCollapseSeparation := fun s hs c hc => by
    rw [mem_asymSupport_iff] at hs
    have h1 := profile5_collapse_lower_bound s.2.θ s.2.b c.1 hc.1 hc.2
    rw [← hs.1] at h1
    have hle : dist s.1 c.1 ≤ dist s c := le_max_left _ _
    rw [dist_eq_norm] at hle
    linarith
  hAttractor := by
    let Attr : Set AsymAmbient := embedCore '' Set.range asymShamFixed
    refine ⟨Attr, asymShamCmd, ?_, ?_, ?_, ?_⟩
    · exact ⟨embedCore (asymShamFixed ⟨circleZero, tapeZero, 0⟩),
        ⟨_, ⟨⟨circleZero, tapeZero, 0⟩, rfl⟩, rfl⟩⟩
    · rintro s ⟨_, ⟨x, rfl⟩, rfl⟩
      exact ⟨asymShamFixed x, asymShamFixed_mem x, rfl⟩
    · rintro s ⟨_, ⟨x, rfl⟩, rfl⟩
      simp only [asymEpochSystem, asymAmbientStep, embedCore, asymShamFixed_isFixed]
    · intro s hs
      rw [mem_asymSupport_iff] at hs
      refine ⟨embedCore (asymShamFixed s.2), ⟨_, ⟨s.2, rfl⟩, rfl⟩, ?_⟩
      have hIter : ∀ n : ℕ, 1 ≤ n →
          (asymEpochSystem.Phi asymShamCmd)^[n] s =
            embedCore ((asymCoreStep asymShamCmd)^[n] s.2) := by
        intro n hn
        induction n with
        | zero => omega
        | succ k ih =>
          cases k with
          | zero => rfl
          | succ m =>
            rw [Function.iterate_succ_apply', ih (by omega)]
            change embedCore (asymCoreStep asymShamCmd ((asymCoreStep asymShamCmd)^[m + 1] s.2)) = _
            rw [← Function.iterate_succ_apply' (asymCoreStep asymShamCmd) (m + 1) s.2]
      have hTend := continuous_embedCore.continuousAt.tendsto.comp (asymSham_tendsto_fixed s.2)
      refine hTend.congr' ?_
      filter_upwards [eventually_ge_atTop 1] with n hn
      exact (hIter n hn).symm

/-- Concrete finite stage `n`: `CirclePt × (Fin n → ClassBit) × (Fin n → StageBoxPair)`. -/
abbrev StageBoxPair (j : ℕ) := Set.Icc (-(boxRadius j)) (boxRadius j) ×
  Set.Icc (-(boxRadius j)) (boxRadius j)
abbrev AsymCompactStage (n : ℕ) :=
  CirclePt × (Fin n → ClassBit) × (∀ j : Fin n, StageBoxPair j.val)

def asymStageProj (n : ℕ) (x : asymSupport) : AsymCompactStage n :=
  have hz : x.1.2.z ∈ hilbBox := ((mem_asymSupport_iff x.1).mp x.2).2
  (x.1.2.θ,
   fun j => ⟨x.1.2.b.bits j.val⟩,
   fun j => (⟨x.1.2.z j.val 0, abs_le.mp (hz j.val).1⟩,
             ⟨x.1.2.z j.val 1, abs_le.mp (hz j.val).2⟩))

def asymStageBond {m n : ℕ} (h : m ≤ n) (s : AsymCompactStage n) : AsymCompactStage m :=
  (s.1,
   fun j => s.2.1 ⟨j.val, lt_of_lt_of_le j.isLt h⟩,
   fun j => s.2.2 ⟨j.val, lt_of_lt_of_le j.isLt h⟩)

/-- Weighted identity presentation history space `(r_0, r_1, b, z)` with `β = 1/3` on `r_1`. -/
@[ext]
structure AsymIdHist where
  r0 : CirclePt
  r1 : CirclePt
  b : Tape
  z : Hilb2

def asymIdHistDist (p q : AsymIdHist) : ℝ :=
  max (dist p.r0 q.r0) (max ((1 / 3 : ℝ) * dist p.r1 q.r1) (max (dist p.b q.b) ‖p.z - q.z‖))

instance : MetricSpace AsymIdHist where
  dist := asymIdHistDist
  dist_self p := by simp [asymIdHistDist]
  dist_comm p q := by simp [asymIdHistDist, dist_comm, norm_sub_rev]
  dist_triangle p q r := by
    unfold asymIdHistDist
    have h0 := dist_triangle p.r0 q.r0 r.r0
    have h1 : (1 / 3 : ℝ) * dist p.r1 r.r1 ≤ (1 / 3 : ℝ) * dist p.r1 q.r1 + (1 / 3 : ℝ) * dist q.r1 r.r1 := by
      have := mul_le_mul_of_nonneg_left (dist_triangle p.r1 q.r1 r.r1) (by norm_num : (0 : ℝ) ≤ 1 / 3)
      linarith
    have hb := dist_triangle p.b q.b r.b
    have hz : ‖p.z - r.z‖ ≤ ‖p.z - q.z‖ + ‖q.z - r.z‖ := by
      simpa [dist_eq_norm] using dist_triangle p.z q.z r.z
    apply max_le
    · exact h0.trans (add_le_add (le_max_left _ _) (le_max_left _ _))
    · apply max_le
      · exact h1.trans (add_le_add ((le_max_left _ _).trans (le_max_right _ _))
          ((le_max_left _ _).trans (le_max_right _ _)))
      · apply max_le
        · exact hb.trans (add_le_add
            (((le_max_left _ _).trans (le_max_right _ _)).trans (le_max_right _ _))
            (((le_max_left _ _).trans (le_max_right _ _)).trans (le_max_right _ _)))
        · exact hz.trans (add_le_add
            (((le_max_right _ _).trans (le_max_right _ _)).trans (le_max_right _ _))
            (((le_max_right _ _).trans (le_max_right _ _)).trans (le_max_right _ _)))
  eq_of_dist_eq_zero {p q} h := by
    have h0 : dist p.r0 q.r0 ≤ 0 := h ▸ le_max_left _ _
    have h1 : (1 / 3 : ℝ) * dist p.r1 q.r1 ≤ 0 := h ▸ (le_max_left _ _).trans (le_max_right _ _)
    have hb : dist p.b q.b ≤ 0 :=
      h ▸ ((le_max_left _ _).trans (le_max_right _ _)).trans (le_max_right _ _)
    have hz : ‖p.z - q.z‖ ≤ 0 :=
      h ▸ ((le_max_right _ _).trans (le_max_right _ _)).trans (le_max_right _ _)
    ext1
    · exact eq_of_dist_eq_zero (le_antisymm h0 dist_nonneg)
    · exact eq_of_dist_eq_zero (le_antisymm (by linarith) dist_nonneg)
    · exact eq_of_dist_eq_zero (le_antisymm hb dist_nonneg)
    · exact sub_eq_zero.mp (norm_eq_zero.mp (le_antisymm hz (norm_nonneg _)))

def idPresentationTarget : Set AsymIdHist :=
  { p : AsymIdHist | p.r1 = p.r0 ∧ p.z ∈ hilbBox }

def idPresentationJump : Set AsymIdHist :=
  { p : AsymIdHist | p.r1 = wrapCircle (p.r0.val + 1 / 4) ∧ p.z ∈ hilbBox }

private theorem asymIdHist_dist_eq (p q : AsymIdHist) :
    dist p q = asymIdHistDist p q := rfl

private theorem idPresentationGapLower (p : AsymIdHist) (hp : p ∈ idPresentationTarget)
    (q : AsymIdHist) (hq : q ∈ idPresentationJump) : (1 / 16 : ℝ) ≤ dist p q := by
  have hM0 : circleDist p.r0.val q.r0.val ≤ asymIdHistDist p q := le_max_left _ _
  have hM1 : (1 / 3 : ℝ) * circleDist p.r1.val q.r1.val ≤ asymIdHistDist p q :=
    (le_max_left _ _).trans (le_max_right _ _)
  rw [hp.1, hq.1, wrapCircle_val, circleDist_frac_right] at hM1
  have htri : circleDist q.r0.val (q.r0.val + 1 / 4) ≤
      circleDist q.r0.val p.r0.val + circleDist p.r0.val (q.r0.val + 1 / 4) :=
    circleDist_triangle _ _ _
  have hqtr : circleDist q.r0.val (q.r0.val + 1 / 4) = 1 / 4 := by
    rw [circleDist_eq_abs_of_le_half (by norm_num)]
    norm_num
  rw [hqtr, circleDist_symm q.r0.val p.r0.val] at htri
  rw [asymIdHist_dist_eq]
  linarith

private theorem idPresentationGapFromTarget (p : AsymIdHist) (hp : p ∈ idPresentationTarget) :
    ∃ q ∈ idPresentationJump, dist p q ≤ 1 / 16 := by
  let θ' := wrapCircle (p.r0.val - 1 / 16)
  let q : AsymIdHist := ⟨θ', wrapCircle (θ'.val + 1 / 4), p.b, p.z⟩
  refine ⟨q, ⟨rfl, hp.2⟩, ?_⟩
  rw [asymIdHist_dist_eq]
  unfold asymIdHistDist
  have h0 : dist p.r0 q.r0 = 1 / 16 := by
    rw [circlePt_dist_eq]
    dsimp [q, θ']
    rw [wrapCircle_val, circleDist_frac_right, circleDist_eq_abs_of_le_half (by norm_num)]
    norm_num
  have h1 : (1 / 3 : ℝ) * dist p.r1 q.r1 = 1 / 16 := by
    rw [circlePt_dist_eq, hp.1]
    dsimp [q, θ']
    rw [wrapCircle_val, circleDist_frac_right, wrapCircle_val]
    have hsh : circleDist p.r0.val (frac (p.r0.val - 1 / 16) + 1 / 4) =
        circleDist p.r0.val (p.r0.val - 1 / 16 + 1 / 4) := by
      unfold circleDist frac
      have hsub : p.r0.val - (p.r0.val - 1 / 16 - (Int.floor (p.r0.val - 1 / 16) : ℝ) + 1 / 4) =
          (p.r0.val - (p.r0.val - 1 / 16 + 1 / 4)) + (Int.floor (p.r0.val - 1 / 16) : ℝ) := by
        ring
      rw [hsub, Int.floor_add_intCast]; push_cast; ring_nf
    have hsub1 : p.r0.val - (p.r0.val - 1 / 16 + 1 / 4) = -(3 / 16 : ℝ) := by ring
    rw [hsh, circleDist_eq_abs_of_le_half (by rw [hsub1]; norm_num), hsub1]
    norm_num
  have hb : dist p.b q.b = 0 := dist_self _
  have hz : ‖p.z - q.z‖ = 0 := by simp [q]
  rw [h0, h1, hb, hz]
  norm_num

private theorem idPresentationGapFromJump (q : AsymIdHist) (hq : q ∈ idPresentationJump) :
    ∃ p ∈ idPresentationTarget, dist q p ≤ 1 / 16 := by
  let θ := wrapCircle (q.r0.val + 1 / 16)
  let p : AsymIdHist := ⟨θ, θ, q.b, q.z⟩
  refine ⟨p, ⟨rfl, hq.2⟩, ?_⟩
  rw [asymIdHist_dist_eq]
  unfold asymIdHistDist
  have h0 : dist q.r0 p.r0 = 1 / 16 := by
    rw [circlePt_dist_eq]
    dsimp [p, θ]
    rw [wrapCircle_val, circleDist_frac_right, circleDist_eq_abs_of_le_half (by norm_num)]
    norm_num
  have h1 : (1 / 3 : ℝ) * dist q.r1 p.r1 = 1 / 16 := by
    rw [circlePt_dist_eq, hq.1]
    dsimp [p, θ]
    rw [wrapCircle_val, wrapCircle_val, circleDist_frac_left, circleDist_frac_right,
      circleDist_eq_abs_of_le_half (by norm_num)]
    norm_num
  have hb : dist q.b p.b = 0 := dist_self _
  have hz : ‖q.z - p.z‖ = 0 := by simp [p]
  rw [h0, h1, hb, hz]
  norm_num

/-- Exact Mathlib Hausdorff distance `1/16` between the two angular identity presentations
`I_0` and `I_{1/4}` with weight `β = 1/3`. -/
theorem hausdorffDist_idPresentations :
    Metric.hausdorffDist idPresentationTarget idPresentationJump = 1 / 16 := by
  have hPne : idPresentationTarget.Nonempty :=
    ⟨⟨circleZero, circleZero, tapeZero, 0⟩, rfl, hilbBox_zero_mem⟩
  have hQne : idPresentationJump.Nonempty :=
    ⟨⟨circleZero, wrapCircle (circleZero.val + 1 / 4), tapeZero, 0⟩, rfl, hilbBox_zero_mem⟩
  exact hausdorffDist_eq_of_uniform_gap (by norm_num) hPne hQne
    idPresentationGapLower idPresentationGapFromTarget idPresentationGapFromJump

/-- P2 (`I_ri`) on the asymmetric epoch plant with exact rigidity gap `1 / 16`. -/
theorem asymEpoch_satisfies_iri :
    SatisfiesIri asymEpochSystem asymSupport (1 / 16) where
  hDeltaPos := by norm_num
  hTower := by
    refine ⟨AsymCompactStage, fun _ => inferInstance, ?_, ?_, ?_⟩
    · refine
      { instCompact := fun n => inferInstance
        proj := asymStageProj
        hProjCont := fun n => by
          have h1 : Continuous (fun x : asymSupport => x.1.2.θ) := by
            rw [continuous_iff_continuousAt]
            intro x
            rw [Metric.continuousAt_iff]
            intro ε hε
            exact ⟨ε, hε, fun y hy => lt_of_le_of_lt (le_max_left _ _)
              (lt_of_le_of_lt (le_max_right _ _) hy)⟩
          have h2 : Continuous (fun x : asymSupport => fun j : Fin n => ClassBit.mk (x.1.2.b.bits j.val)) := by
            refine continuous_pi fun j => ?_
            rw [continuous_iff_continuousAt]
            intro x
            rw [Metric.continuousAt_iff]
            intro ε hε
            refine ⟨(1 / 3 : ℝ) ^ (j.val + 1), by positivity, fun y hy => ?_⟩
            have hb : tapeDist y.1.2.b.bits x.1.2.b.bits < (1 / 3 : ℝ) ^ (j.val + 1) :=
              lt_of_le_of_lt ((le_max_left _ _).trans (le_max_right _ _))
                (lt_of_le_of_lt (le_max_right _ _) hy)
            have heq : y.1.2.b.bits j.val = x.1.2.b.bits j.val := by
              by_contra hne
              have hge := tapeDist_ge_of_ne_at (b := y.1.2.b.bits) (b' := x.1.2.b.bits)
                (i := j.val) hne
              linarith
            simp [heq, hε]
          have h3 : Continuous (fun x : asymSupport =>
              fun j : Fin n =>
                ((⟨x.1.2.z j.val 0, abs_le.mp (((mem_asymSupport_iff x.1).mp x.2).2 j.val).1⟩,
                  ⟨x.1.2.z j.val 1, abs_le.mp (((mem_asymSupport_iff x.1).mp x.2).2 j.val).2⟩) :
                  StageBoxPair j.val)) := by
            refine continuous_pi fun j => Continuous.prodMk ?_ ?_
            · refine Continuous.subtype_mk ?_ _
              rw [continuous_iff_continuousAt]
              intro x
              rw [Metric.continuousAt_iff]
              intro ε hε
              refine ⟨ε, hε, fun y hy => ?_⟩
              have hz : ‖y.1.2.z - x.1.2.z‖ < ε :=
                lt_of_le_of_lt (((le_max_left _ _).trans (le_max_right _ _)).trans (le_max_right _ _))
                  (lt_of_le_of_lt (le_max_right _ _) hy)
              have hsub := Lp.coeFn_sub y.1.2.z x.1.2.z
              rw [ae_count_eq_iff] at hsub
              have hcoord : |y.1.2.z j.val 0 - x.1.2.z j.val 0| ≤ ‖y.1.2.z - x.1.2.z‖ := by
                have hsq := (norm_sq_eq_tsum (y.1.2.z - x.1.2.z)).2
                have hle1 : ‖(y.1.2.z - x.1.2.z) j.val‖ ^ 2 ≤ ‖y.1.2.z - x.1.2.z‖ ^ 2 := by
                  rw [hsq]
                  exact Summable.le_tsum (norm_sq_eq_tsum _).1 j.val (fun _ _ => sq_nonneg _)
                rw [hsub j.val, Pi.sub_apply, pairR_norm_sq, PiLp.sub_apply, PiLp.sub_apply] at hle1
                nlinarith [sq_nonneg (y.1.2.z j.val 1 - x.1.2.z j.val 1),
                  sq_abs (y.1.2.z j.val 0 - x.1.2.z j.val 0),
                  abs_nonneg (y.1.2.z j.val 0 - x.1.2.z j.val 0), norm_nonneg (y.1.2.z - x.1.2.z)]
              rw [Real.dist_eq]
              linarith
            · refine Continuous.subtype_mk ?_ _
              rw [continuous_iff_continuousAt]
              intro x
              rw [Metric.continuousAt_iff]
              intro ε hε
              refine ⟨ε, hε, fun y hy => ?_⟩
              have hz : ‖y.1.2.z - x.1.2.z‖ < ε :=
                lt_of_le_of_lt (((le_max_left _ _).trans (le_max_right _ _)).trans (le_max_right _ _))
                  (lt_of_le_of_lt (le_max_right _ _) hy)
              have hsub := Lp.coeFn_sub y.1.2.z x.1.2.z
              rw [ae_count_eq_iff] at hsub
              have hcoord : |y.1.2.z j.val 1 - x.1.2.z j.val 1| ≤ ‖y.1.2.z - x.1.2.z‖ := by
                have hsq := (norm_sq_eq_tsum (y.1.2.z - x.1.2.z)).2
                have hle1 : ‖(y.1.2.z - x.1.2.z) j.val‖ ^ 2 ≤ ‖y.1.2.z - x.1.2.z‖ ^ 2 := by
                  rw [hsq]
                  exact Summable.le_tsum (norm_sq_eq_tsum _).1 j.val (fun _ _ => sq_nonneg _)
                rw [hsub j.val, Pi.sub_apply, pairR_norm_sq, PiLp.sub_apply, PiLp.sub_apply] at hle1
                nlinarith [sq_nonneg (y.1.2.z j.val 0 - x.1.2.z j.val 0),
                  sq_abs (y.1.2.z j.val 1 - x.1.2.z j.val 1),
                  abs_nonneg (y.1.2.z j.val 1 - x.1.2.z j.val 1), norm_nonneg (y.1.2.z - x.1.2.z)]
              rw [Real.dist_eq]
              linarith
          exact h1.prodMk (h2.prodMk h3)
        hProjSurj := fun n s => by
          let bFull : ℕ → Bool := fun k => if hk : k < n then (s.2.1 ⟨k, hk⟩).bit else false
          let fFull : ℕ → ℝ × ℝ :=
            fun k => if hk : k < n then ((s.2.2 ⟨k, hk⟩).1.1, (s.2.2 ⟨k, hk⟩).2.1) else (0, 0)
          have hfFull : ∀ k : ℕ, |(fFull k).1| ≤ boxRadius k ∧ |(fFull k).2| ≤ boxRadius k := by
            intro k
            dsimp [fFull]
            by_cases hk : k < n
            · simp only [hk, ↓reduceDIte]
              exact ⟨abs_le.mpr (s.2.2 ⟨k, hk⟩).1.2, abs_le.mpr (s.2.2 ⟨k, hk⟩).2.2⟩
            · simp only [hk, ↓reduceDIte, abs_zero]
              exact ⟨(boxRadius_pos k).le, (boxRadius_pos k).le⟩
          let zFull : Hilb2 := mkHilbBox fFull hfFull
          let xCore : AsymCoreState := ⟨s.1, ⟨bFull⟩, zFull⟩
          refine ⟨⟨embedCore xCore, ⟨xCore, mkHilbBox_mem fFull hfFull, rfl⟩⟩, ?_⟩
          refine Prod.ext rfl (Prod.ext ?_ ?_)
          · funext j; simp [asymStageProj, embedCore, xCore, bFull]
          · funext j
            ext
            · simp [asymStageProj, embedCore, xCore, zFull, mkHilbBox_apply, fFull]
            · simp [asymStageProj, embedCore, xCore, zFull, mkHilbBox_apply, fFull]
        bond := asymStageBond
        hBondCont := fun {m n} h => by
          refine continuous_fst.prodMk ?_
          refine (continuous_pi fun j =>
            (continuous_apply (⟨j.val, lt_of_lt_of_le j.isLt h⟩ : Fin n)).comp
            (continuous_fst.comp continuous_snd)).prodMk ?_
          exact continuous_pi fun j =>
            (continuous_apply (⟨j.val, lt_of_lt_of_le j.isLt h⟩ : Fin n)).comp
            (continuous_snd.comp continuous_snd)
        hBondSurj := fun {m n} h s => by
          refine ⟨(s.1,
            fun j => if hj : j.val < m then s.2.1 ⟨j.val, hj⟩ else ClassBit.mk false,
            fun j => if hj : j.val < m then s.2.2 ⟨j.val, hj⟩
              else (⟨0, by constructor <;> linarith [boxRadius_pos j.val]⟩,
                    ⟨0, by constructor <;> linarith [boxRadius_pos j.val]⟩)), ?_⟩
          refine Prod.ext rfl (Prod.ext ?_ ?_)
          · funext j; simp [asymStageBond]
          · funext j; simp [asymStageBond]
        hBondSelf := fun n s => rfl
        hBondComp := fun _ _ _ => rfl
        hBondProj := fun _ _ => rfl }
    · intro x y hAll
      have hx := (mem_asymSupport_iff x.1).mp x.2
      have hy := (mem_asymSupport_iff y.1).mp y.2
      have hθ : x.1.2.θ = y.1.2.θ := congrArg Prod.fst (hAll 0)
      have hb : x.1.2.b = y.1.2.b := by
        ext k
        have hk := congrFun (congrArg (fun p => p.2.1) (hAll (k + 1))) ⟨k, Nat.lt_succ_self k⟩
        exact congrArg ClassBit.bit hk
      have hz : x.1.2.z = y.1.2.z := by
        apply Lp.ext
        rw [ae_count_eq_iff]
        intro k
        have hk := congrFun (congrArg (fun p => p.2.2) (hAll (k + 1))) ⟨k, Nat.lt_succ_self k⟩
        ext i
        fin_cases i
        · exact congrArg (fun p => p.1.1) hk
        · exact congrArg (fun p => p.2.1) hk
      apply Subtype.ext
      apply Prod.ext
      · rw [hx.1, hy.1, hθ, hb]
      · ext1 <;> assumption
    · intro n
      let b0 : Tape := ⟨fun _ => false⟩
      let b1 : Tape := ⟨fun k => decide (k = n)⟩
      let x : asymSupport := ⟨embedCore ⟨circleZero, b0, 0⟩, ⟨_, hilbBox_zero_mem, rfl⟩⟩
      let y : asymSupport := ⟨embedCore ⟨circleZero, b1, 0⟩, ⟨_, hilbBox_zero_mem, rfl⟩⟩
      refine ⟨x, y, ?_, ⟨2, by omega⟩, ?_⟩
      · refine Prod.ext rfl (Prod.ext ?_ rfl)
        funext j
        have hjne : j.val ≠ n := ne_of_lt j.isLt
        simp [asymStageProj, x, y, embedCore, b0, b1, hjne]
      · intro heq
        have hcode : ternaryCode b0.bits = ternaryCode b1.bits := congrArg Prod.fst heq
        have hbi := (ternaryCode_bilipschitz b0.bits b1.bits).1
        rw [hcode, sub_self, abs_zero] at hbi
        have hge := tapeDist_ge_of_ne_at (b := b0.bits) (b' := b1.bits) (i := n) (by simp [b0, b1])
        have hpos : (0 : ℝ) < (1 / 3 : ℝ) ^ (n + 1) := by positivity
        linarith
  hReadoutIdentifies := fun x hx y hy hAll => by
    rw [mem_asymSupport_iff] at hx hy
    have hθ : x.2.θ = y.2.θ := hAll ⟨0, by omega⟩
    have hc := hAll ⟨2, by omega⟩
    have hcode : ternaryCode x.2.b.bits = ternaryCode y.2.b.bits := congrArg Prod.fst hc
    have hbi := (ternaryCode_bilipschitz x.2.b.bits y.2.b.bits).1
    rw [hcode, sub_self, abs_zero] at hbi
    have hb : x.2.b = y.2.b := by
      ext n
      exact congrFun ((tapeDist_eq_zero_iff _ _).mp (le_antisymm hbi (tapeDist_nonneg _ _))) n
    have hzsm : (1 / 16 : ℝ) • x.2.z = (1 / 16 : ℝ) • y.2.z := congrArg Prod.snd hc
    have hz : x.2.z = y.2.z := smul_right_injective Hilb2 (by norm_num : (1 / 16 : ℝ) ≠ 0) hzsm
    apply Prod.ext
    · rw [hx.1, hy.1, hθ, hb]
    · ext1 <;> assumption
  hPresentationGap := by
    refine ⟨AsymIdHist, inferInstance, Unit, ⟨()⟩, idPresentationTarget,
      fun _ => idPresentationJump,
      ⟨⟨circleZero, circleZero, tapeZero, 0⟩, rfl, hilbBox_zero_mem⟩,
      fun _ => ⟨⟨circleZero, wrapCircle (circleZero.val + 1 / 4), tapeZero, 0⟩, rfl, hilbBox_zero_mem⟩,
      fun _ => by rw [hausdorffDist_idPresentations]⟩

/-- Universal split-product lower bound (`∀ X₁ X₂ [Nontrivial] comp, 1/384 ≤ comp.err`)
for the concrete asymmetric Hilbert--prefix epoch plant. -/
theorem asymEpoch_split_lower_bound {X₁ X₂ : Type*} [Nontrivial X₁] [Nontrivial X₂]
    (comp : SplitProductComparator asymEpochSystem asymSupport X₁ X₂) :
    (1 / 384 : ℝ) ≤ comp.err := by
  by_contra hlt
  push Not at hlt
  -- Helper: any two states with opposite head bit have ternary code separation ≥ 1/3
  have hHeadCodeSep : ∀ a b : asymSupport, a.1.2.b.bits 0 ≠ b.1.2.b.bits 0 →
      (1 / 3 : ℝ) ≤ dist (asymEpochSystem.readout ⟨2, by omega⟩ a.1)
                         (asymEpochSystem.readout ⟨2, by omega⟩ b.1) := by
    intro a b hne
    have hge := tapeDist_ge_of_ne_at (b := a.1.2.b.bits) (b' := b.1.2.b.bits) (i := 0) hne
    have hbi := (ternaryCode_bilipschitz a.1.2.b.bits b.1.2.b.bits).1
    have hle_max : |ternaryCode a.1.2.b.bits - ternaryCode b.1.2.b.bits| ≤
        dist (asymEpochSystem.readout ⟨2, by omega⟩ a.1)
             (asymEpochSystem.readout ⟨2, by omega⟩ b.1) := by
      change |ternaryCode a.1.2.b.bits - ternaryCode b.1.2.b.bits| ≤
        dist (ternaryCode a.1.2.b.bits, (1 / 16 : ℝ) • a.1.2.z)
             (ternaryCode b.1.2.b.bits, (1 / 16 : ℝ) • b.1.2.z)
      rw [Prod.dist_eq, Real.dist_eq]
      exact le_max_left _ _
    norm_num at hge
    linarith
  -- Helper: under D_{0,1,0}, opposite head bits separate next phase by ≥ 1/64
  let cmdProbe := asymProbeCmd 1 (Or.inr (Or.inr rfl))
  have hHeadPhaseSep : ∀ a b : asymSupport, a.1.2.b.bits 0 ≠ b.1.2.b.bits 0 →
      (1 / 64 : ℝ) ≤ dist (asymCoreStep cmdProbe a.1.2).θ (asymCoreStep cmdProbe b.1.2).θ := by
    intro a b hne
    have ha_z : a.1.2.z ∈ hilbBox := ((mem_asymSupport_iff a.1).mp a.2).2
    have hb_z : b.1.2.z ∈ hilbBox := ((mem_asymSupport_iff b.1).mp b.2).2
    have hℓa := abs_le.mp (abs_ellFun_le_one ha_z)
    have hℓb := abs_le.mp (abs_ellFun_le_one hb_z)
    rw [circlePt_dist_eq]
    dsimp [asymCoreStep, cmdProbe, asymProbeCmd, circleZero]
    rw [wrapCircle_val, wrapCircle_val, circleDist_frac_left, circleDist_frac_right]
    by_cases ha0 : a.1.2.b.bits 0 = true <;> by_cases hb0 : b.1.2.b.bits 0 = true
    · exact absurd (ha0.trans hb0.symm) hne
    · simp only [ha0, hb0, Bool.false_eq_true, ↓reduceIte, Int.cast_one]
      have hsub_lo : (1 / 64 : ℝ) ≤
          (0 + 1 * (1 / 32 : ℝ) * (1 + ellFun a.1.2.z / 4)) -
          (0 + 1 * (1 / 32 : ℝ) * (0 + ellFun b.1.2.z / 4)) := by linarith
      have hsub_hi :
          (0 + 1 * (1 / 32 : ℝ) * (1 + ellFun a.1.2.z / 4)) -
          (0 + 1 * (1 / 32 : ℝ) * (0 + ellFun b.1.2.z / 4)) ≤ 3 / 64 := by linarith
      have habs : |(0 + 1 * (1 / 32 : ℝ) * (1 + ellFun a.1.2.z / 4)) -
          (0 + 1 * (1 / 32 : ℝ) * (0 + ellFun b.1.2.z / 4))| ≤ 1 / 2 :=
        abs_le.mpr ⟨by linarith, by linarith⟩
      rw [circleDist_eq_abs_of_le_half habs, abs_of_nonneg (by linarith)]
      linarith
    · simp only [ha0, hb0, Bool.false_eq_true, ↓reduceIte, Int.cast_one]
      have hsub_lo : -(3 / 64 : ℝ) ≤
          (0 + 1 * (1 / 32 : ℝ) * (0 + ellFun a.1.2.z / 4)) -
          (0 + 1 * (1 / 32 : ℝ) * (1 + ellFun b.1.2.z / 4)) := by linarith
      have hsub_hi :
          (0 + 1 * (1 / 32 : ℝ) * (0 + ellFun a.1.2.z / 4)) -
          (0 + 1 * (1 / 32 : ℝ) * (1 + ellFun b.1.2.z / 4)) ≤ -(1 / 64 : ℝ) := by linarith
      have habs : |(0 + 1 * (1 / 32 : ℝ) * (0 + ellFun a.1.2.z / 4)) -
          (0 + 1 * (1 / 32 : ℝ) * (1 + ellFun b.1.2.z / 4))| ≤ 1 / 2 :=
        abs_le.mpr ⟨by linarith, by linarith⟩
      rw [circleDist_eq_abs_of_le_half habs, abs_of_nonpos (by linarith)]
      linarith
    · have haF : a.1.2.b.bits 0 = false := Bool.eq_false_iff.mpr ha0
      have hbF : b.1.2.b.bits 0 = false := Bool.eq_false_iff.mpr hb0
      exact absurd (haF.trans hbF.symm) hne
  let x0 : asymSupport := ⟨embedCore ⟨circleZero, tapeZero, 0⟩, ⟨_, hilbBox_zero_mem, rfl⟩⟩
  let x1 : asymSupport := ⟨embedCore ⟨circleZero, tapeHeadOne, 0⟩, ⟨_, hilbBox_zero_mem, rfl⟩⟩
  cases hSideC : comp.side ⟨2, by omega⟩
  · -- Code channel is on factor 1 (`false`), so some phase channel `j ∈ {0, 1}` is on factor 2 (`true`)
    obtain ⟨j, hj⟩ := comp.hNonemptyRight
    have hj_phase : j = ⟨0, by omega⟩ ∨ j = ⟨1, by omega⟩ := by
      rcases j with ⟨jv, hjv⟩
      interval_cases jv
      · exact Or.inl rfl
      · exact Or.inr rfl
      · exfalso; rw [hSideC] at hj; exact Bool.false_ne_true hj
    have hDet1 : ∀ a b : asymSupport, comp.p₁ a = comp.p₁ b → a.1.2.b.bits 0 = b.1.2.b.bits 0 := by
      intro a b hEq
      by_contra hne
      have hsep := hHeadCodeSep a b hne
      have hfib := comp.fibre_dist_left hEq (fun _ => asymShamCmd) 0 ⟨2, by omega⟩ hSideC
      simp only [iterTraj_zero, asymEpochSystem, asymChannelWeight, one_mul] at hfib
      change (1 / 3 : ℝ) ≤ dist (asymReadout ⟨2, by omega⟩ a.1) (asymReadout ⟨2, by omega⟩ b.1) at hsep
      linarith
    have hDet2 : ∀ a b : asymSupport, comp.p₂ a = comp.p₂ b → a.1.2.b.bits 0 = b.1.2.b.bits 0 := by
      intro a b hEq
      by_contra hne
      have hsep : (1 / 64 : ℝ) ≤ circleDist (asymCoreStep cmdProbe a.1.2).θ.val
          (asymCoreStep cmdProbe b.1.2).θ.val := hHeadPhaseSep a b hne
      have hfib := comp.fibre_dist_right hEq (fun _ => cmdProbe) 1 j hj
      rcases hj_phase with rfl | rfl
      · have hfib' : dist (asymCoreStep cmdProbe a.1.2).θ (asymCoreStep cmdProbe b.1.2).θ ≤
            2 * comp.err := by
          simp only [iterTraj_succ, iterTraj_zero, asymEpochSystem, asymAmbientStep, asymReadout,
            asymChannelWeight, embedCore, one_mul] at hfib
          exact hfib
        rw [circlePt_dist_eq] at hfib'
        linarith
      · have hfib' : (1 / 3 : ℝ) * dist (asymCoreStep cmdProbe a.1.2).θ
            (asymCoreStep cmdProbe b.1.2).θ ≤ 2 * comp.err := by
          simp only [iterTraj_succ, iterTraj_zero, asymEpochSystem, asymAmbientStep, asymReadout,
            asymChannelWeight, embedCore] at hfib
          exact hfib
        rw [circlePt_dist_eq] at hfib'
        linarith
    exact comp.contradiction_of_both_factors_determine (fun a => a.1.2.b.bits 0) x0 x1
      rfl rfl hDet1 hDet2
  · -- Code channel is on factor 2 (`true`), so some phase channel `j ∈ {0, 1}` is on factor 1 (`false`)
    obtain ⟨j, hj⟩ := comp.hNonemptyLeft
    have hj_phase : j = ⟨0, by omega⟩ ∨ j = ⟨1, by omega⟩ := by
      rcases j with ⟨jv, hjv⟩
      interval_cases jv
      · exact Or.inl rfl
      · exact Or.inr rfl
      · exfalso; rw [hSideC] at hj; exact Bool.false_ne_true hj.symm
    have hDet2 : ∀ a b : asymSupport, comp.p₂ a = comp.p₂ b → a.1.2.b.bits 0 = b.1.2.b.bits 0 := by
      intro a b hEq
      by_contra hne
      have hsep := hHeadCodeSep a b hne
      have hfib := comp.fibre_dist_right hEq (fun _ => asymShamCmd) 0 ⟨2, by omega⟩ hSideC
      simp only [iterTraj_zero, asymEpochSystem, asymChannelWeight, one_mul] at hfib
      change (1 / 3 : ℝ) ≤ dist (asymReadout ⟨2, by omega⟩ a.1) (asymReadout ⟨2, by omega⟩ b.1) at hsep
      linarith
    have hDet1 : ∀ a b : asymSupport, comp.p₁ a = comp.p₁ b → a.1.2.b.bits 0 = b.1.2.b.bits 0 := by
      intro a b hEq
      by_contra hne
      have hsep : (1 / 64 : ℝ) ≤ circleDist (asymCoreStep cmdProbe a.1.2).θ.val
          (asymCoreStep cmdProbe b.1.2).θ.val := hHeadPhaseSep a b hne
      have hfib := comp.fibre_dist_left hEq (fun _ => cmdProbe) 1 j hj
      rcases hj_phase with rfl | rfl
      · have hfib' : dist (asymCoreStep cmdProbe a.1.2).θ (asymCoreStep cmdProbe b.1.2).θ ≤
            2 * comp.err := by
          simp only [iterTraj_succ, iterTraj_zero, asymEpochSystem, asymAmbientStep, asymReadout,
            asymChannelWeight, embedCore, one_mul] at hfib
          exact hfib
        rw [circlePt_dist_eq] at hfib'
        linarith
      · have hfib' : (1 / 3 : ℝ) * dist (asymCoreStep cmdProbe a.1.2).θ
            (asymCoreStep cmdProbe b.1.2).θ ≤ 2 * comp.err := by
          simp only [iterTraj_succ, iterTraj_zero, asymEpochSystem, asymAmbientStep, asymReadout,
            asymChannelWeight, embedCore] at hfib
          exact hfib
        rw [circlePt_dist_eq] at hfib'
        linarith
    exact comp.contradiction_of_both_factors_determine (fun a => a.1.2.b.bits 0) x0 x1
      rfl rfl hDet1 hDet2

instance : Nontrivial (Tape × { z : Hilb2 // z ∈ hilbBox }) :=
  ⟨⟨(tapeZero, ⟨0, hilbBox_zero_mem⟩), (tapeHeadOne, ⟨0, hilbBox_zero_mem⟩), fun h => by
    have h1 := congrArg Prod.fst h
    have h0 := congrFun (congrArg Tape.bits h1) 0
    simp [tapeZero, tapeHeadOne] at h0⟩⟩

/-- Constructive native split comparator `𝕋 × (B × Q)` proving sector non-emptiness and
`e_* ≤ 3 / 128` on `asymEpochSystem`. -/
def asymNativeComparator :
    SplitProductComparator asymEpochSystem asymSupport CirclePt (Tape × { z : Hilb2 // z ∈ hilbBox }) where
  p₁ := fun x => x.1.2.θ
  p₂ := fun x => (x.1.2.b, ⟨x.1.2.z, ((mem_asymSupport_iff x.1).mp x.2).2⟩)
  hSurj := by
    rintro ⟨θ, b, z, hz⟩
    refine ⟨⟨embedCore ⟨θ, b, z⟩, ⟨⟨θ, b, z⟩, hz, rfl⟩⟩, rfl⟩
  side := fun i =>
    match i with
    | ⟨0, _⟩ => false
    | ⟨1, _⟩ => false
    | ⟨2, _⟩ => true
  hNonemptyLeft := ⟨⟨0, by omega⟩, rfl⟩
  hNonemptyRight := ⟨⟨2, by omega⟩, rfl⟩
  step₁ := fun c _ => wrapCircle (c.u.val + (c.q : ℝ) * (1 / 64 : ℝ))
  step₂ := fun c bz =>
    let bPre := if c.doFlip then headFlip bz.1.bits else bz.1.bits
    (⟨asymScriptWrite c.sw (asymShift bPre)⟩,
     ⟨asymHilbStep (bPre 8) 0 c.v bz.2.1, asymHilbStep_mem_hilbBox c.hv bz.2.2⟩)
  out₁ := fun i hi θ =>
    match i, hi with
    | ⟨0, _⟩, _ => θ
    | ⟨1, _⟩, _ => θ
    | ⟨2, _⟩, hi => nomatch hi
  out₂ := fun i hi bz =>
    match i, hi with
    | ⟨0, _⟩, hi => nomatch hi
    | ⟨1, _⟩, hi => nomatch hi
    | ⟨2, _⟩, _ => (ternaryCode bz.1.bits, (1 / 16 : ℝ) • bz.2.1)
  err := 3 / 128
  hErrNonneg := by norm_num
  hReproducesLeft := fun x sched t i hi => by
    have hi_phase : i = ⟨0, by omega⟩ ∨ i = ⟨1, by omega⟩ := by
      rcases i with ⟨iv, hiv⟩
      interval_cases iv
      · exact Or.inl rfl
      · exact Or.inr rfl
      · exact nomatch hi
    have hPhaseErr : dist (iterTraj asymEpochSystem.Phi sched x.1 t).2.θ
        (iterTraj (fun (c : AsymFullCmd) (_ : CirclePt) =>
          wrapCircle (c.u.val + (c.q : ℝ) * (1 / 64 : ℝ))) sched x.1.2.θ t) ≤ 3 / 128 := by
      cases t with
      | zero => rw [iterTraj_zero, iterTraj_zero, dist_self]; norm_num
      | succ k =>
        rw [iterTraj_succ, iterTraj_succ, circlePt_dist_eq]
        have hkMem : iterTraj asymEpochSystem.Phi sched x.1 k ∈ asymSupport :=
          iterTraj_mem_of_invariant asymEpochSystem.Phi asymAmbientStep_mem_support sched x.2 k
        have hkZ : (iterTraj asymEpochSystem.Phi sched x.1 k).2.z ∈ hilbBox :=
          ((mem_asymSupport_iff _).mp hkMem).2
        have hℓ := abs_ellFun_le_one hkZ
        set c := sched k
        set s := iterTraj asymEpochSystem.Phi sched x.1 k
        have hq : |(c.q : ℝ)| ≤ 1 := by rcases c.hq with h | h | h <;> rw [h] <;> norm_num
        change circleDist (asymCoreStep c s.2).θ.val
          (wrapCircle (c.u.val + (c.q : ℝ) * (1 / 64 : ℝ))).val ≤ 3 / 128
        dsimp only [asymCoreStep]
        rw [wrapCircle_val, wrapCircle_val, circleDist_frac_left, circleDist_frac_right]
        refine (circleDist_le_abs _ _).trans ?_
        set b1 : ℝ := if (if c.doFlip then headFlip s.2.b.bits else s.2.b.bits) 0 then 1 else 0
        have hb1 : |b1 - 1 / 2| = 1 / 2 := by dsimp [b1]; split_ifs <;> norm_num
        have hdiff :
            (c.u.val + (c.q : ℝ) * (1 / 32 : ℝ) * (b1 + ellFun s.2.z / 4)) -
              (c.u.val + (c.q : ℝ) * (1 / 64 : ℝ)) =
            (c.q : ℝ) * (1 / 32 : ℝ) * ((b1 - 1 / 2) + ellFun s.2.z / 4) := by ring
        rw [hdiff, abs_mul, abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 32)]
        have hinner : |(b1 - 1 / 2) + ellFun s.2.z / 4| ≤ 3 / 4 := by
          have htri := abs_add_le (b1 - 1 / 2) (ellFun s.2.z / 4)
          have hdiv : |ellFun s.2.z / 4| ≤ 1 / 4 := by
            rw [abs_div, abs_of_pos (by norm_num : (0 : ℝ) < 4)]; linarith
          linarith
        have h1 : |(c.q : ℝ)| * (1 / 32 : ℝ) ≤ 1 / 32 := by linarith
        have h2 := mul_le_mul h1 hinner (abs_nonneg _) (by norm_num)
        linarith
    rcases hi_phase with rfl | rfl
    · simp only [asymEpochSystem, asymChannelWeight, asymReadout, one_mul]
      exact hPhaseErr
    · simp only [asymEpochSystem, asymChannelWeight, asymReadout]
      have hPhaseErr' : dist (iterTraj asymAmbientStep sched x.1 t).2.θ
          (iterTraj (fun (c : AsymFullCmd) (_ : CirclePt) =>
            wrapCircle (c.u.val + (c.q : ℝ) * (1 / 64 : ℝ))) sched x.1.2.θ t) ≤ 3 / 128 := hPhaseErr
      have h0 : 0 ≤ dist (iterTraj asymAmbientStep sched x.1 t).2.θ
          (iterTraj (fun (c : AsymFullCmd) (_ : CirclePt) =>
            wrapCircle (c.u.val + (c.q : ℝ) * (1 / 64 : ℝ))) sched x.1.2.θ t) := dist_nonneg
      change (1 / 3 : ℝ) * dist (iterTraj asymAmbientStep sched x.1 t).2.θ
          (iterTraj (fun (c : AsymFullCmd) (_ : CirclePt) =>
            wrapCircle (c.u.val + (c.q : ℝ) * (1 / 64 : ℝ))) sched x.1.2.θ t) ≤ 3 / 128
      linarith
  hReproducesRight := fun x sched t i hi => by
    have hi2 : i = ⟨2, by omega⟩ := by
      rcases i with ⟨iv, hiv⟩
      interval_cases iv
      · exact nomatch hi
      · exact nomatch hi
      · rfl
    subst hi2
    let step2 : AsymFullCmd → Tape × { z : Hilb2 // z ∈ hilbBox } →
        Tape × { z : Hilb2 // z ∈ hilbBox } :=
      fun c bz =>
        let bPre := if c.doFlip then headFlip bz.1.bits else bz.1.bits
        (⟨asymScriptWrite c.sw (asymShift bPre)⟩,
         ⟨asymHilbStep (bPre 8) 0 c.v bz.2.1, asymHilbStep_mem_hilbBox c.hv bz.2.2⟩)
    let bz0 : Tape × { z : Hilb2 // z ∈ hilbBox } :=
      (x.1.2.b, ⟨x.1.2.z, ((mem_asymSupport_iff x.1).mp x.2).2⟩)
    have hInv : ∀ k : ℕ,
        (iterTraj asymEpochSystem.Phi sched x.1 k).2.b = (iterTraj step2 sched bz0 k).1 ∧
        ‖(iterTraj asymEpochSystem.Phi sched x.1 k).2.z -
          (iterTraj step2 sched bz0 k).2.1‖ ≤ 1 / 8 := by
      intro k
      induction k with
      | zero => simp [bz0]
      | succ m ih =>
        rw [iterTraj_succ, iterTraj_succ]
        set c := sched m
        set s := iterTraj asymEpochSystem.Phi sched x.1 m
        set bz := iterTraj step2 sched bz0 m
        have hbeq : s.2.b = bz.1 := ih.1
        refine ⟨?_, ?_⟩
        · change (asymCoreStep c s.2).b = (step2 c bz).1
          dsimp only [asymCoreStep, step2]
          rw [hbeq]
        · change ‖(asymCoreStep c s.2).z - (step2 c bz).2.1‖ ≤ 1 / 8
          dsimp only [asymCoreStep, step2, asymHilbStep]
          rw [hbeq]
          set b8 := (if c.doFlip then headFlip bz.1.bits else bz.1.bits) 8
          have hdiff :
              (asymHilbOp b8 s.2.z + (1 / 4 : ℝ) • c.v +
                  ((1 / 32 : ℝ) * Real.cos (2 * Real.pi * s.2.θ.val)) • wVec) -
                (asymHilbOp b8 bz.2.1 + (1 / 4 : ℝ) • c.v +
                  ((1 / 32 : ℝ) * Real.cos (2 * Real.pi * 0)) • wVec) =
              asymHilbOp b8 (s.2.z - bz.2.1) +
                ((1 / 32 : ℝ) * (Real.cos (2 * Real.pi * s.2.θ.val) - 1)) • wVec := by
            rw [map_sub, mul_zero, Real.cos_zero]; module
          rw [hdiff]
          have htri := norm_add_le (asymHilbOp b8 (s.2.z - bz.2.1))
            (((1 / 32 : ℝ) * (Real.cos (2 * Real.pi * s.2.θ.val) - 1)) • wVec)
          have h1 : ‖asymHilbOp b8 (s.2.z - bz.2.1)‖ ≤ (17 / 64 : ℝ) * (1 / 8 : ℝ) := by
            calc
              ‖asymHilbOp b8 (s.2.z - bz.2.1)‖ ≤ ‖asymHilbOp b8‖ * ‖s.2.z - bz.2.1‖ :=
                (asymHilbOp b8).le_opNorm _
              _ ≤ (17 / 64 : ℝ) * (1 / 8 : ℝ) :=
                mul_le_mul (asymHilbOp_norm_le b8) ih.2 (norm_nonneg _) (by norm_num)
          have hcos2 : |Real.cos (2 * Real.pi * s.2.θ.val) - 1| ≤ 2 := by
            have := abs_le.mp (Real.abs_cos_le_one (2 * Real.pi * s.2.θ.val))
            exact abs_le.mpr ⟨by linarith, by linarith⟩
          have h2 : ‖((1 / 32 : ℝ) * (Real.cos (2 * Real.pi * s.2.θ.val) - 1)) • wVec‖ ≤
              (1 / 16 : ℝ) * (7 / 8 : ℝ) := by
            rw [norm_smul, Real.norm_eq_abs, abs_mul,
              abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 32)]
            have hw := norm_wVec_lt.le
            have hmul := mul_le_mul hcos2 hw (norm_nonneg wVec) (by norm_num)
            linarith
          linarith
    obtain ⟨hb_eq, hz_le⟩ := hInv t
    simp only [asymEpochSystem] at hb_eq hz_le
    simp only [asymEpochSystem, asymChannelWeight, asymReadout, one_mul]
    change dist (ternaryCode (iterTraj asymAmbientStep sched x.1 t).2.b.bits,
        (1 / 16 : ℝ) • (iterTraj asymAmbientStep sched x.1 t).2.z)
      (ternaryCode (iterTraj step2 sched bz0 t).1.bits,
        (1 / 16 : ℝ) • (iterTraj step2 sched bz0 t).2.1) ≤ 3 / 128
    have hb_dist : dist (ternaryCode (iterTraj asymAmbientStep sched x.1 t).2.b.bits)
        (ternaryCode (iterTraj step2 sched bz0 t).1.bits) = 0 := by
      rw [hb_eq, dist_self]
    have hz_dist : dist ((1 / 16 : ℝ) • (iterTraj asymAmbientStep sched x.1 t).2.z)
        ((1 / 16 : ℝ) • (iterTraj step2 sched bz0 t).2.1) ≤ 1 / 128 := by
      rw [dist_eq_norm, ← smul_sub, norm_smul, Real.norm_eq_abs,
        abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 16)]
      linarith
    rw [Prod.dist_eq]
    exact max_le (by linarith) (by linarith)

/-- P3 (`I_int`) on the asymmetric epoch plant: `1/384 ≤ e_* ≤ 3/128` and `δ_int = 1/512`. -/
theorem asymEpoch_satisfies_iint :
    SatisfiesIint asymEpochSystem asymSupport (1 / 512) ∧
    (1 / 384 : ℝ) ≤ splitErrorInf asymEpochSystem asymSupport ∧
    splitErrorInf asymEpochSystem asymSupport ≤ 3 / 128 := by
  have hMem : (3 / 128 : ℝ) ∈ splitErrorSet asymEpochSystem asymSupport :=
    ⟨CirclePt, Tape × { z : Hilb2 // z ∈ hilbBox }, inferInstance,
     ⟨⟨(tapeZero, ⟨0, hilbBox_zero_mem⟩), (tapeHeadOne, ⟨0, hilbBox_zero_mem⟩), fun h => by
        have h1 := congrArg Prod.fst h
        have h0 := congrFun (congrArg Tape.bits h1) 0
        simp [tapeZero, tapeHeadOne] at h0⟩⟩,
     asymNativeComparator, rfl⟩
  have hIint : SatisfiesIint asymEpochSystem asymSupport (1 / 512) :=
    { hDeltaPos := by norm_num
      hSectorNonempty := ⟨3 / 128, hMem⟩
      hUniversalBound := ⟨1 / 384, by norm_num, fun X₁ X₂ _ _ comp =>
        asymEpoch_split_lower_bound comp⟩ }
  have hBdd : BddBelow (splitErrorSet asymEpochSystem asymSupport) :=
    (hIint.deltaInt_lt_eStar).1
  have hLo : (1 / 384 : ℝ) ≤ splitErrorInf asymEpochSystem asymSupport := by
    refine le_csInf ⟨3 / 128, hMem⟩ ?_
    rintro e ⟨X₁, X₂, h1, h2, comp, rfl⟩
    exact @asymEpoch_split_lower_bound X₁ X₂ h1 h2 comp
  have hHi : splitErrorInf asymEpochSystem asymSupport ≤ 3 / 128 :=
    csInf_le hBdd hMem
  exact ⟨hIint, hLo, hHi⟩

/-- P4 (`I_cont`) on the asymmetric epoch plant with fragmentation bound `≤ 5/4` per epoch
in the original regime metric `(c_B, z / 16) ∈ ℝ × Hilb2`. -/
theorem asymEpoch_satisfies_icont :
    SatisfiesIcont asymEpochSystem asymSupport (3 / 2) := by
  refine ⟨by norm_num, ?_⟩
  let Pi : AsymAmbient → ℝ × Hilb2 := fun s => (ternaryCode s.2.b.bits, (1 / 16 : ℝ) • s.2.z)
  refine ⟨ℝ × Hilb2, inferInstance, inferInstance, Unit, Pi, fun _ => (), 5 / 4,
    by norm_num, by norm_num, ?_, ?_, fun _ _ _ => rfl⟩
  · -- Continuity of Pi on asymSupport
    refine Continuous.continuousOn ?_
    have h1 : Continuous (fun s : AsymAmbient => ternaryCode s.2.b.bits) := by
      rw [continuous_iff_continuousAt]
      intro s
      rw [Metric.continuousAt_iff]
      intro ε hε
      refine ⟨ε / 3, by positivity, fun t ht => ?_⟩
      have htb : tapeDist t.2.b.bits s.2.b.bits < ε / 3 :=
        lt_of_le_of_lt ((le_max_left _ _).trans (le_max_right _ _))
          (lt_of_le_of_lt (le_max_right _ _) ht)
      have hbi := (ternaryCode_bilipschitz t.2.b.bits s.2.b.bits).2
      rw [Real.dist_eq]
      linarith
    have h2 : Continuous (fun s : AsymAmbient => (1 / 16 : ℝ) • s.2.z) := by
      rw [continuous_iff_continuousAt]
      intro s
      rw [Metric.continuousAt_iff]
      intro ε hε
      refine ⟨16 * ε, by positivity, fun t ht => ?_⟩
      have htz : ‖t.2.z - s.2.z‖ < 16 * ε :=
        lt_of_le_of_lt (((le_max_left _ _).trans (le_max_right _ _)).trans (le_max_right _ _))
          (lt_of_le_of_lt (le_max_right _ _) ht)
      rw [dist_eq_norm, ← smul_sub, norm_smul, Real.norm_eq_abs,
        abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 16)]
      linarith
    exact h1.prodMk h2
  · -- One-step fragmentation bound ≤ 5/4 per epoch
    intro s hs c
    have hz : s.2.z ∈ hilbBox := ((mem_asymSupport_iff s).mp hs).2
    have hz' : (asymCoreStep c s.2).z ∈ hilbBox := asymCoreStep_mem_support c hz
    have hc1 : |ternaryCode s.2.b.bits - ternaryCode (asymCoreStep c s.2).b.bits| ≤ 1 := by
      have h0a := ternaryCode_nonneg s.2.b.bits
      have h1a := ternaryCode_le_one s.2.b.bits
      have h0b := ternaryCode_nonneg (asymCoreStep c s.2).b.bits
      have h1b := ternaryCode_le_one (asymCoreStep c s.2).b.bits
      exact abs_le.mpr ⟨by linarith, by linarith⟩
    have hz_jump : ‖(1 / 16 : ℝ) • s.2.z - (1 / 16 : ℝ) • (asymCoreStep c s.2).z‖ ≤ 2 * ‖wVec‖ / 16 := by
      rw [← smul_sub, norm_smul, Real.norm_eq_abs, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 16)]
      have htri : ‖s.2.z - (asymCoreStep c s.2).z‖ ≤ ‖s.2.z‖ + ‖(asymCoreStep c s.2).z‖ :=
        norm_sub_le _ _
      have h1 := norm_le_wVec_of_mem_hilbBox hz
      have h2 := norm_le_wVec_of_mem_hilbBox hz'
      linarith
    have hwlt := norm_wVec_lt
    show max (dist (ternaryCode s.2.b.bits) (ternaryCode (asymCoreStep c s.2).b.bits))
      (dist ((1 / 16 : ℝ) • s.2.z) ((1 / 16 : ℝ) • (asymCoreStep c s.2).z)) ≤ 5 / 4
    rw [Real.dist_eq, dist_eq_norm]
    exact max_le (by linarith) (by linarith)

/-- P5 (`I_diff`) on the asymmetric epoch plant: separation `≥ 1/3` and dynamic non-attraction
of the null neighborhood `c_B < 1/27` via `asym_epoch_null_exit`. -/
theorem asymEpoch_satisfies_idiff :
    SatisfiesIdiff asymEpochSystem asymSupport (1 / 3) where
  hDeltaPos := by norm_num
  hSeparated := by
    let x := embedCore ⟨circleZero, tapeZero, 0⟩
    let y := embedCore ⟨circleZero, tapeHeadOne, 0⟩
    refine ⟨x, y, ⟨_, hilbBox_zero_mem, rfl⟩, ⟨_, hilbBox_zero_mem, rfl⟩,
      fun _ => asymShamCmd, 0, 0, le_rfl, ⟨2, by omega⟩, ?_⟩
    simp only [readoutHistory, iterTraj_zero, asymEpochSystem, asymChannelWeight, asymReadout,
      one_mul, x, y, embedCore]
    have hge := tapeDist_ge_of_ne_at (b := tapeZero.bits) (b' := tapeHeadOne.bits) (i := 0)
      (by simp [tapeZero, tapeHeadOne])
    have hbi := (ternaryCode_bilipschitz tapeZero.bits tapeHeadOne.bits).1
    have hle : |ternaryCode tapeZero.bits - ternaryCode tapeHeadOne.bits| ≤
        dist (ternaryCode tapeZero.bits, (1 / 16 : ℝ) • (0 : Hilb2))
             (ternaryCode tapeHeadOne.bits, (1 / 16 : ℝ) • (0 : Hilb2)) := by
      rw [Prod.dist_eq, Real.dist_eq]
      exact le_max_left _ _
    norm_num at hge
    change (1 / 3 : ℝ) ≤ dist (ternaryCode tapeZero.bits, (1 / 16 : ℝ) • (0 : Hilb2))
      (ternaryCode tapeHeadOne.bits, (1 / 16 : ℝ) • (0 : Hilb2))
    linarith
  hNullNonAttractor := by
    let nullSet : Set AsymAmbient := { s | ternaryCode s.2.b.bits = 0 }
    let nullNbhd : Set AsymAmbient := { s | ternaryCode s.2.b.bits < 1 / 27 }
    refine ⟨nullSet, nullNbhd, fun s hs => by change ternaryCode s.2.b.bits < 1 / 27; linarith [show ternaryCode s.2.b.bits = 0 from hs], ?_⟩
    intro s hs sched
    refine not_eventually_in_nullNbhd_of_one_step_exit asymEpochSystem.Phi
      asymAmbientStep_mem_support ?_ hs sched
    intro y _ hynull c hnext
    have hexit := asym_epoch_null_exit y.2.b.bits hynull c.doFlip c.sw
    change ternaryCode (asymScriptWrite c.sw (asymShift (if c.doFlip then headFlip y.2.b.bits else y.2.b.bits))) < 1 / 27 at hnext
    linarith

/-- Threshold `1/2` binary decoder recovers `b 0` on every tape cleanly and robustly up to
noise radius `1/16`. -/
def headThresholdDecode (v : ℝ) : Bool := decide (1 / 2 ≤ v)

theorem headThresholdDecode_clean (b : ℕ → Bool) :
    headThresholdDecode (ternaryCode b) = b 0 := by
  obtain ⟨hF, hT⟩ := ternaryCode_head_intervals b
  cases hb0 : b 0
  · have hle := hF hb0
    simp [headThresholdDecode]
    linarith
  · have hge := hT hb0
    simp [headThresholdDecode]
    linarith

theorem headThresholdDecode_noise_robust (b : ℕ → Bool) {yObs : ℝ}
    (hNoise : |yObs - ternaryCode b| ≤ 1 / 16) :
    headThresholdDecode yObs = headThresholdDecode (ternaryCode b) := by
  rw [headThresholdDecode_clean]
  obtain ⟨hF, hT⟩ := ternaryCode_head_intervals b
  have hbounds := abs_le.mp hNoise
  cases hb0 : b 0
  · have hle := hF hb0
    simp [headThresholdDecode]
    linarith
  · have hge := hT hb0
    simp [headThresholdDecode]
    linarith

/-- P6 (`I_leg`, L1--L6) on the asymmetric epoch plant: threshold `1/2`, separation `1/3`,
noise radius `1/16`, persistence under sham for all `T ≥ 1`, target inversion (`p_miss = 0`),
sham stability (`p_fp = 0`), and lossless 1-bit compression (`B = 1`, `d_comp = 0`). -/
theorem asymEpoch_satisfies_ileg :
    SatisfiesIleg asymEpochSystem asymSupport := by
  refine ⟨⟨ClassBit, inferInstance, ⟨2, by omega⟩, Prod.fst, fun v => ⟨headThresholdDecode v⟩,
    1 / 3, 1 / 16, 0, 0, 0, 1, 1,
    (fun s : ℕ → AsymFullCmd => ∀ t : ℕ, (s t).doFlip = false),
    asymSupport, asymSupport,
    (fun t : ℕ => if t = 0 then asymFlipCmd else asymShamCmd),
    (fun _ : ℕ => asymShamCmd),
    1, 1,
    (fun c : ClassBit => if c.bit then ⟨1, by omega⟩ else ⟨0, by omega⟩),
    (fun k : Fin (2 ^ 1) => ⟨decide (k.val = 1)⟩),
    ?_⟩⟩
  have hShamHead : ∀ (s : AsymAmbient) (sched : ℕ → AsymFullCmd),
      (∀ t, (sched t).doFlip = false) → ∀ t : ℕ,
      (iterTraj asymEpochSystem.Phi sched s t).2.b.bits 0 = s.2.b.bits 0 := by
    intro s sched hSh t
    induction t with
    | zero => rfl
    | succ k ih =>
      rw [iterTraj_succ]
      change asymScriptWrite (sched k).sw
        (asymShift (if (sched k).doFlip then headFlip (iterTraj asymEpochSystem.Phi sched s k).2.b.bits
          else (iterTraj asymEpochSystem.Phi sched s k).2.b.bits)) 0 = s.2.b.bits 0
      rw [hSh k]
      cases hsw : (sched k).sw with
      | none => simp [asymScriptWrite, asymShift, ih]
      | some jv =>
        rcases jv with ⟨j, v⟩
        simp [asymScriptWrite, asymShift, ih]
  refine ⟨by norm_num, by norm_num, le_rfl, le_rfl, by norm_num, le_rfl, by norm_num, le_rfl,
    ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · -- Non-triviality
    refine ⟨embedCore ⟨circleZero, tapeZero, 0⟩, ⟨_, hilbBox_zero_mem, rfl⟩,
      embedCore ⟨circleZero, tapeHeadOne, 0⟩, ⟨_, hilbBox_zero_mem, rfl⟩, ?_⟩
    simp [asymEpochSystem, asymReadout, embedCore, headThresholdDecode_clean, tapeZero, tapeHeadOne]
  · -- (L1) Separability ≥ 1/3
    intro x _ y _ hne
    simp only [asymEpochSystem, asymReadout, headThresholdDecode_clean] at hne ⊢
    have hne' : x.2.b.bits 0 ≠ y.2.b.bits 0 := fun h => hne (congrArg ClassBit.mk h)
    obtain ⟨hFx, hTx⟩ := ternaryCode_head_intervals x.2.b.bits
    obtain ⟨hFy, hTy⟩ := ternaryCode_head_intervals y.2.b.bits
    cases hx0 : x.2.b.bits 0 <;> cases hy0 : y.2.b.bits 0
    · exact absurd (hx0.trans hy0.symm) hne'
    · have h1 := hFx hx0; have h2 := hTy hy0
      rw [abs_of_nonpos (by linarith)]; linarith
    · have h1 := hTx hx0; have h2 := hFy hy0
      rw [abs_of_nonneg (by linarith)]; linarith
    · exact absurd (hx0.trans hy0.symm) hne'
  · -- (L2) Noise robustness r = 1/16
    intro x _ yObs hNoise
    exact congrArg ClassBit.mk (headThresholdDecode_noise_robust x.2.b.bits hNoise)
  · -- (L3) Sham family nonempty
    exact ⟨fun _ => asymShamCmd, fun _ => rfl⟩
  · -- (L3) Persistence window for all T ≥ 1 and t ≤ T
    intro x _ sched hSh _ _ t _
    simp only [asymEpochSystem, asymReadout, headThresholdDecode_clean]
    exact congrArg ClassBit.mk (hShamHead x sched hSh t)
  · -- (L4) Target population nonempty, subset, tTarget ≥ 1, exact flip (p_miss = 0)
    exact ⟨embedCore ⟨circleZero, tapeZero, 0⟩, ⟨_, hilbBox_zero_mem, rfl⟩⟩
  · exact Set.Subset.rfl
  · exact le_rfl
  · intro x _
    simp only [iterTraj_succ, iterTraj_zero, ↓reduceIte, asymEpochSystem, asymAmbientStep,
      embedCore, asymCoreStep, asymFlipCmd, asymScriptWrite, asymReadout, headThresholdDecode_clean,
      asymShift, headFlip]
    intro h
    have hb := congrArg ClassBit.bit h
    simp at hb
  · -- (L5) Sham population nonempty, subset, IsSham, tSham ≥ 1, zero false shifts (p_fp = 0)
    exact ⟨embedCore ⟨circleZero, tapeZero, 0⟩, ⟨_, hilbBox_zero_mem, rfl⟩⟩
  · exact Set.Subset.rfl
  · exact fun _ => rfl
  · exact le_rfl
  · intro x _
    simp only [asymEpochSystem, asymReadout, headThresholdDecode_clean]
    exact congrArg ClassBit.mk (hShamHead x (fun _ => asymShamCmd) (fun _ => rfl) 1)
  · -- (L6) Lossless 1-bit compression (B = 1, d_comp = 0)
    intro c
    rcases c with ⟨b⟩
    cases b <;> simp [dist_self]

/-- Unified `C_op` certificate on the concrete asymmetric Hilbert--prefix epoch plant. -/
theorem asymEpoch_satisfies_cop :
    SatisfiesCop asymEpochSystem asymSupport
      ⟨1 / 16, 1 / 16, 1 / 512, 3 / 2, 1 / 3⟩ :=
  ⟨asymEpoch_satisfies_iper,
   asymEpoch_satisfies_iri,
   asymEpoch_satisfies_iint.1,
   asymEpoch_satisfies_icont,
   asymEpoch_satisfies_idiff,
   asymEpoch_satisfies_ileg⟩

/-! ## Section 7: Unified Master Theorem (`bridge:theorem:thm-sigma-equivariant-tower-realization`) -/

/-- Complete 1:1 mechanization of `bridge:theorem:thm-sigma-equivariant-tower-realization`
(`paper_bridge_operational_subjecthood/main.tex`, lines 345--428):
1. Writable phase--code--memory tower (`d ≥ 7`): exact equivariance `ε_eq = 0`,
   reconstruction bound `ε_Σ ≤ 3^{-d}`, branch contraction `L ≤ 9/16`, projective
   compatibility across depths, and unique exact projective limit.
2. Concrete asymmetric Hilbert--prefix epoch plant (`d ≥ 9`): retains the entire
   infinite-dimensional Hilbert state `z ∈ ℓ²(ℕ) ⊕ ℓ²(ℕ)` and truncates only tape,
   satisfies `ε_eq = 0`, `ε_Σ ≤ 3^{-d}`, and fibre contraction `L ≤ 1/2` on every common
   9-bit input prefix.
3. Full six Paper V operational predicates (`P1`--`P6`, `C_op`) on the same asymmetric
   epoch plant, including `1/384 ≤ e_* ≤ 3/128` (`δ_int = 1/512`), exact Hausdorff gap
   `1/16`, and epoch fragmentation bound `≤ 5/4` in the original regime metric. -/
theorem sigma_equivariant_tower_realization_complete :
    -- Part 1: Writable phase--code--memory tower (d ≥ 7)
    (∀ (d : ℕ), 7 ≤ d → ∀ (c : WritableCmd) (x : WritableState),
      writableTrunc d (writableStep c (writableTrunc d x)) = writableTrunc d (writableStep c x) ∧
      |ternaryCode (truncTape d x.tape) - ternaryCode x.tape| ≤ (1 / 3 : ℝ) ^ d) ∧
    (∀ (d : ℕ), 7 ≤ d → ∀ (c : WritableCmd) (x y : WritableState), x.prof = y.prof →
      writableBranchDist (writableTrunc d (writableStep c x))
        (writableTrunc d (writableStep c y)) ≤ (9 / 16 : ℝ) * writableBranchDist x y) ∧
    (∀ (d d' : ℕ), 7 ≤ d → d ≤ d' → ∀ (c : WritableCmd) (x : WritableState),
      writableTrunc d (writableTrunc d' (writableStep c x)) =
        writableTrunc d (writableStep c (writableTrunc d x))) ∧
    (∀ (fam : ∀ d : ℕ, 7 ≤ d → WritableState),
      (∀ d (hd : 7 ≤ d), writableTrunc d (fam d hd) = fam d hd) →
      (∀ d d' (hd : 7 ≤ d) (hdd' : d ≤ d'),
        writableTrunc d (fam d' (hd.trans hdd')) = fam d hd) →
      ∃! xInf : WritableState,
        (∀ d (hd : 7 ≤ d), writableTrunc d xInf = fam d hd) ∧
        (∀ c d (hd : 7 ≤ d),
          writableTrunc d (writableStep c xInf) = writableTrunc d (writableStep c (fam d hd)))) ∧
    -- Part 2: Concrete asymmetric Hilbert--prefix epoch plant (d ≥ 9)
    (∀ (d : ℕ), 9 ≤ d → ∀ (c : AsymFullCmd) (x : AsymCoreState),
      asymCoreTrunc d (asymCoreStep c (asymCoreTrunc d x)) = asymCoreTrunc d (asymCoreStep c x) ∧
      dist (asymCoreTrunc d x) x ≤ (1 / 3 : ℝ) ^ d ∧
      |ternaryCode (truncTape d x.b.bits) - ternaryCode x.b.bits| ≤ (1 / 3 : ℝ) ^ d) ∧
    (∀ (d : ℕ), 9 ≤ d → ∀ (c : AsymFullCmd) (x y : AsymCoreState),
      (∀ k : ℕ, k < 9 → x.b.bits k = y.b.bits k) →
      dist (asymCoreTrunc d (asymCoreStep c x)) (asymCoreTrunc d (asymCoreStep c y)) ≤
        (1 / 2 : ℝ) * dist x y) ∧
    -- Part 3: Full Paper V six-predicate certificate C_op with fragmentation ≤ 5/4 per epoch
    SatisfiesCop asymEpochSystem asymSupport ⟨1 / 16, 1 / 16, 1 / 512, 3 / 2, 1 / 3⟩ ∧
    ((1 / 384 : ℝ) ≤ splitErrorInf asymEpochSystem asymSupport ∧
      splitErrorInf asymEpochSystem asymSupport ≤ 3 / 128) ∧
    (∀ s ∈ asymSupport, ∀ c : AsymFullCmd,
      dist ((ternaryCode s.2.b.bits, (1 / 16 : ℝ) • s.2.z) : ℝ × Hilb2)
           ((ternaryCode (asymCoreStep c s.2).b.bits,
             (1 / 16 : ℝ) • (asymCoreStep c s.2).z) : ℝ × Hilb2) ≤ 5 / 4) := by
  refine ⟨
    fun d hd c x => ⟨writable_exact_equivariance hd c x, ternaryCode_trunc_diff d x.tape⟩,
    fun d hd c x y hp => writable_branch_contraction hd c x y hp,
    fun d d' hd hdd' c x => writable_projective_compatibility hd hdd' c x,
    fun fam hs hc => writable_projective_limit_unique fam hs hc,
    fun d hd c x => ⟨asymCore_exact_equivariance hd c x, asymCoreTrunc_dist_le hd x,
      ternaryCode_trunc_diff d x.b.bits⟩,
    fun d hd c x y hp => asymCore_truncated_fibre_contraction hd c x y hp,
    asymEpoch_satisfies_cop,
    ⟨asymEpoch_satisfies_iint.2.1, asymEpoch_satisfies_iint.2.2⟩,
    ?_⟩
  intro s hs c
  have hz : s.2.z ∈ hilbBox := ((mem_asymSupport_iff s).mp hs).2
  have hz' : (asymCoreStep c s.2).z ∈ hilbBox := asymCoreStep_mem_support c hz
  have hc1 : |ternaryCode s.2.b.bits - ternaryCode (asymCoreStep c s.2).b.bits| ≤ 1 := by
    have h0a := ternaryCode_nonneg s.2.b.bits
    have h1a := ternaryCode_le_one s.2.b.bits
    have h0b := ternaryCode_nonneg (asymCoreStep c s.2).b.bits
    have h1b := ternaryCode_le_one (asymCoreStep c s.2).b.bits
    exact abs_le.mpr ⟨by linarith, by linarith⟩
  have hz_jump : ‖(1 / 16 : ℝ) • s.2.z - (1 / 16 : ℝ) • (asymCoreStep c s.2).z‖ ≤ 2 * ‖wVec‖ / 16 := by
    rw [← smul_sub, norm_smul, Real.norm_eq_abs, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 16)]
    have htri := norm_sub_le s.2.z (asymCoreStep c s.2).z
    have h1 := norm_le_wVec_of_mem_hilbBox hz
    have h2 := norm_le_wVec_of_mem_hilbBox hz'
    linarith
  have hwlt := norm_wVec_lt
  show max (dist (ternaryCode s.2.b.bits) (ternaryCode (asymCoreStep c s.2).b.bits))
    (dist ((1 / 16 : ℝ) • s.2.z) ((1 / 16 : ℝ) • (asymCoreStep c s.2).z)) ≤ 5 / 4
  rw [Real.dist_eq, dist_eq_norm]
  exact max_le (by linarith) (by linarith)

end
end QICNLean.BridgeTowerSixPredicates
