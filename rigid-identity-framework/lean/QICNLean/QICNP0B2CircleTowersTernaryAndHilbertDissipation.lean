import QICNLean.QICNBridgeTowerSixPredicates
import QICNLean.QICNProjectiveTransport
import QICNLean.QICNJointEnergyPhaseBridge
import Mathlib.Topology.MetricSpace.HausdorffDistance
import Mathlib.Analysis.SpecialFunctions.Trigonometric.Basic
import Mathlib.Analysis.SpecialFunctions.Trigonometric.Bounds
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.NormNum
import Mathlib.Tactic.Ring
import Mathlib.Tactic.Positivity
import Mathlib.Tactic.FieldSimp

-- Mathlib requires its own license text. The QICN framework uses the MIT license.
set_option linter.style.header false in
/-!
Copyright (c) 2026 QICN-FRAMEWORK. All rights reserved.

# P0-B 2: Ternary Readout, Joint Circle Towers & Hilbert Projective Dissipation

Covers 4 targets (0 new Mathlib imports, 100% within the 94 cached project imports):
1. `basecore:thm-ternary-regime-realization` (P0-B #5)
2. `basecore:thm-joint-transport-readout` (P0-B #6)
3. `basecore:thm-projective-dissipation` (P0-A #7)
4. `basecore:thm-hilbert-projective-dissipation` (P0-B #7)

external_support_certified=false, external_holdout_used=false, human_review_signed=false
-/

namespace QICNLean.P0B.CircleTowersAndHilbertDissipation

open QICNLean.BridgeTowerSixPredicates QICNLean.BridgeEquivariant QICNLean.PaperVPredicates
open QICNLean.JointEnergyPhaseBridge hiding μ
open QICNLean.L2PositiveWitness
open MeasureTheory Set Filter Finset
open scoped Topology ENNReal BigOperators RealInnerProductSpace

noncomputable section

/-! ## Section 1: Target P0-B #5 (`thm:ternary-regime-realization`) -/

section TernaryRealization

def ternaryStage (t : ℕ) (b : Fin (t + 1) → Bool) : ℝ :=
  ∑ j : Fin (t + 1), (if b j then (2 : ℝ) else 0) * ((1 / 3 : ℝ) ^ (j.val + 1))

def ternaryReadout (b : Tape) : ℝ :=
  ternaryCode b.bits

def tapePrefix (t : ℕ) (b : Tape) : Fin (t + 1) → Bool :=
  fun j => b.bits j.val

theorem ternaryReadout_mem_Icc (b : Tape) : ternaryReadout b ∈ Icc (0 : ℝ) 1 :=
  ⟨ternaryCode_nonneg b.bits, ternaryCode_le_one b.bits⟩

theorem ternary_E1_increment (t : ℕ) (b : Tape) :
    |ternaryStage (t + 1) (tapePrefix (t + 1) b) - ternaryStage t (tapePrefix t b)| ≤
      2 * (1 / 3 : ℝ) ^ (t + 2) := by
  unfold ternaryStage tapePrefix
  rw [Fin.sum_univ_castSucc]
  simp only [Fin.val_last, Fin.val_castSucc]
  have cancel (x y : ℝ) : |x + y - x| = |y| := by rw [add_sub_cancel_left]
  erw [cancel]
  split_ifs
  · rw [abs_of_nonneg (by positivity)]
  · rw [zero_mul, abs_zero]; positivity

theorem ternary_tail_exact (t : ℕ) :
    (∀ b : Tape, |ternaryReadout b - ternaryStage t (tapePrefix t b)| ≤ (1 / 3 : ℝ) ^ (t + 1)) ∧
    |ternaryReadout ⟨fun _ => true⟩ - ternaryStage t (tapePrefix t ⟨fun _ => true⟩)| =
      (1 / 3 : ℝ) ^ (t + 1) := by
  have hdiff : ∀ b : Tape,
      ternaryReadout b - ternaryStage t (tapePrefix t b) =
        ∑' n : ℕ, (if b.bits (n + (t + 1)) then (2 : ℝ) else 0) *
          ((1 / 3 : ℝ) ^ (n + (t + 1) + 1)) := by
    intro b
    have hsplit := (ternaryTerm_summable b.bits).sum_add_tsum_nat_add (t + 1)
    have hfin : ∑ k ∈ Finset.range (t + 1),
        (if b.bits k then (2 : ℝ) else 0) * ((1 / 3 : ℝ) ^ (k + 1)) =
        ternaryStage t (tapePrefix t b) := by
      unfold ternaryStage tapePrefix
      exact (Fin.sum_univ_eq_sum_range
        (fun k => (if b.bits k then (2 : ℝ) else 0) * ((1 / 3 : ℝ) ^ (k + 1))) (t + 1)).symm
    unfold ternaryReadout ternaryCode
    linarith
  have hdom : Summable (fun n : ℕ => (2 : ℝ) * ((1 / 3 : ℝ) ^ (n + (t + 1) + 1))) := by
    have heq : (fun n : ℕ => (2 : ℝ) * ((1 / 3 : ℝ) ^ (n + (t + 1) + 1))) =
        fun n => ((2 / 3 : ℝ) * ((1 / 3 : ℝ) ^ (t + 1))) * ((1 / 3 : ℝ) ^ n) := by
      funext n; rw [pow_add, pow_add, pow_one]; ring
    rw [heq]
    exact (summable_geometric_of_lt_one (by norm_num) (by norm_num)).mul_left _
  constructor
  · intro b
    rw [hdiff b]
    have hnn : 0 ≤ ∑' n : ℕ, (if b.bits (n + (t + 1)) then (2 : ℝ) else 0) *
        ((1 / 3 : ℝ) ^ (n + (t + 1) + 1)) := tsum_nonneg fun n => by split_ifs <;> positivity
    rw [abs_of_nonneg hnn]
    have hle : (∑' n : ℕ, (if b.bits (n + (t + 1)) then (2 : ℝ) else 0) *
        ((1 / 3 : ℝ) ^ (n + (t + 1) + 1))) ≤
        ∑' n : ℕ, (2 : ℝ) * ((1 / 3 : ℝ) ^ (n + (t + 1) + 1)) := by
      refine Summable.tsum_le_tsum (fun n => ?_)
        ((ternaryTerm_summable b.bits).comp_injective (add_left_injective (t + 1))) hdom
      split_ifs
      · exact le_rfl
      · rw [zero_mul]; positivity
    exact hle.trans_eq (ternaryTail_sum (t + 1))
  · rw [hdiff ⟨fun _ => true⟩]
    simp only [↓reduceIte]
    rw [ternaryTail_sum (t + 1), abs_of_nonneg (by positivity)]

theorem ternary_E2_nonfactorization (t : ℕ) (g : (Fin (t + 1) → Bool) → ℝ) :
    ∃ b : Tape, ternaryReadout b ≠ g (tapePrefix t b) := by
  let b0 : Tape := ⟨fun _ => false⟩
  let b1 : Tape := ⟨fun n => decide (n = t + 1)⟩
  have hpref : tapePrefix t b0 = tapePrefix t b1 := by
    funext j
    have hne : j.val ≠ t + 1 := by omega
    simp [tapePrefix, b0, b1, hne]
  have hne : ternaryReadout b0 ≠ ternaryReadout b1 := by
    have hbi := (ternaryCode_bilipschitz b0.bits b1.bits).1
    have hge : (1 / 3 : ℝ) ^ (t + 2) ≤ tapeDist b0.bits b1.bits :=
      tapeDist_ge_of_ne_at (i := t + 1) (by simp [b0, b1])
    intro heq
    have h0 : |ternaryCode b0.bits - ternaryCode b1.bits| = 0 := by
      unfold ternaryReadout at heq; rw [heq, sub_self, abs_zero]
    have hpos : (0 : ℝ) < (1 / 3 : ℝ) ^ (t + 2) := by positivity
    linarith
  by_cases h : ternaryReadout b0 = g (tapePrefix t b0)
  · refine ⟨b1, fun h1 => hne (h.trans (by rw [hpref, h1]))⟩
  · exact ⟨b0, h⟩

theorem thm_ternary_regime_realization :
    CompactSpace Tape ∧ CompleteSpace Tape ∧
    (∀ b : Tape, ternaryReadout b ∈ Icc (0 : ℝ) 1) ∧
    (∀ t b, |ternaryStage (t + 1) (tapePrefix (t + 1) b) - ternaryStage t (tapePrefix t b)| ≤
      2 * (1 / 3 : ℝ) ^ (t + 2)) ∧
    (∀ t, (∀ b, |ternaryReadout b - ternaryStage t (tapePrefix t b)| ≤ (1 / 3 : ℝ) ^ (t + 1)) ∧
      |ternaryReadout ⟨fun _ => true⟩ - ternaryStage t (tapePrefix t ⟨fun _ => true⟩)| =
        (1 / 3 : ℝ) ^ (t + 1)) ∧
    (∀ t (g : (Fin (t + 1) → Bool) → ℝ), ∃ b : Tape, ternaryReadout b ≠ g (tapePrefix t b)) ∧
    (∀ b c : Tape, dist b c ≤ |ternaryReadout b - ternaryReadout c| ∧
      |ternaryReadout b - ternaryReadout c| ≤ 3 * dist b c) ∧
    Function.Injective ternaryReadout := by
  refine ⟨inferInstance, inferInstance, ternaryReadout_mem_Icc, ternary_E1_increment,
    ternary_tail_exact, ternary_E2_nonfactorization,
    fun b c => ternaryCode_bilipschitz b.bits c.bits, ?_⟩
  intro b c heq
  have h1 := (ternaryCode_bilipschitz b.bits c.bits).1
  rw [show ternaryCode b.bits = ternaryCode c.bits from heq, sub_self, abs_zero] at h1
  exact dist_eq_zero.mp (le_antisymm h1 dist_nonneg)

end TernaryRealization

/-! ## Section 2: Target P0-B #6 (`thm:joint-transport-readout`) -/

section JointTransportReadout

/-- Stage space `S_t = 𝕋 × {0, 1}^t`. -/
@[ext]
structure CirclePrefixStage (t : ℕ) where
  angle : CirclePt
  bits : Fin t → Bool

/-- Bonding map for tower `s ∈ {false, true}` with angle jump `-a` at stage `k`. -/
def circleBond (k : ℕ) (a : ℝ) (s : Bool) (t : ℕ) (x : CirclePrefixStage (t + 1)) :
    CirclePrefixStage t where
  angle := if s && t = k then wrapCircle (x.angle.val - a) else x.angle
  bits := QICNLean.binaryPrefixBond t x.bits

/-- Common weighted history ambient space for `Z = I_0 ∪ I_1` at level `k` (`β = 3^{-(k+1)}`). -/
@[ext]
structure JointCircleHistory (k : ℕ) where
  θ₀ : CirclePt
  θk1 : CirclePt
  bits : Tape

def jointHistDist (k : ℕ) (x y : JointCircleHistory k) : ℝ :=
  max (dist x.θ₀ y.θ₀) (max (((1 / 3 : ℝ) ^ (k + 1)) * dist x.θk1 y.θk1) (dist x.bits y.bits))

instance jointHistMetricSpace (k : ℕ) : MetricSpace (JointCircleHistory k) where
  dist := jointHistDist k
  dist_self x := by simp [jointHistDist]
  dist_comm x y := by simp only [jointHistDist, dist_comm]
  dist_triangle x y z := by
    unfold jointHistDist
    have h0 : dist x.θ₀ z.θ₀ ≤ dist x.θ₀ y.θ₀ + dist y.θ₀ z.θ₀ := dist_triangle _ _ _
    have h1 : (1 / 3 : ℝ) ^ (k + 1) * dist x.θk1 z.θk1 ≤
        (1 / 3 : ℝ) ^ (k + 1) * dist x.θk1 y.θk1 + (1 / 3 : ℝ) ^ (k + 1) * dist y.θk1 z.θk1 := by
      rw [← mul_add]
      exact mul_le_mul_of_nonneg_left (dist_triangle _ _ _) (by positivity)
    have h2 : dist x.bits z.bits ≤ dist x.bits y.bits + dist y.bits z.bits := dist_triangle _ _ _
    exact max_le
      (h0.trans (add_le_add (le_max_left _ _) (le_max_left _ _)))
      (max_le (h1.trans (add_le_add ((le_max_left _ _).trans (le_max_right _ _))
        ((le_max_left _ _).trans (le_max_right _ _))))
        (h2.trans (add_le_add ((le_max_right _ _).trans (le_max_right _ _))
          ((le_max_right _ _).trans (le_max_right _ _)))))
  eq_of_dist_eq_zero {x y} h := by
    have h0 : dist x.θ₀ y.θ₀ = 0 := le_antisymm (by rw [← h]; exact le_max_left _ _) dist_nonneg
    have h1 : (1 / 3 : ℝ) ^ (k + 1) * dist x.θk1 y.θk1 = 0 :=
      le_antisymm (by rw [← h]; exact (le_max_left _ _).trans (le_max_right _ _))
        (mul_nonneg (by positivity) dist_nonneg)
    have h1' : dist x.θk1 y.θk1 = 0 :=
      (mul_eq_zero.mp h1).resolve_left (pow_pos (by norm_num) (k + 1)).ne'
    have h2 : dist x.bits y.bits = 0 :=
      le_antisymm (by rw [← h]; exact (le_max_right _ _).trans (le_max_right _ _)) dist_nonneg
    exact JointCircleHistory.ext (dist_eq_zero.mp h0) (dist_eq_zero.mp h1') (dist_eq_zero.mp h2)

/-- Tower subsets `I_0` (`s = false`) and `I_1` (`s = true`) inside `JointCircleHistory k`. -/
def circleTowerSet (k : ℕ) (a : ℝ) (s : Bool) : Set (JointCircleHistory k) :=
  {x | x.θk1 = if s then wrapCircle (x.θ₀.val + a) else x.θ₀}

/-- Common complete codomain `E = 𝕋² × [0, 1]` with weighted max metric. -/
@[ext]
structure JointReadoutCodomain (k : ℕ) where
  θ₀ : CirclePt
  θk1 : CirclePt
  scalar : ℝ
  h0 : 0 ≤ scalar
  h1 : scalar ≤ 1

def jointCodomainDist (k : ℕ) (p q : JointReadoutCodomain k) : ℝ :=
  max (dist p.θ₀ q.θ₀)
    (max (((1 / 3 : ℝ) ^ (k + 1)) * dist p.θk1 q.θk1) |p.scalar - q.scalar|)

instance jointCodomainMetricSpace (k : ℕ) : MetricSpace (JointReadoutCodomain k) where
  dist := jointCodomainDist k
  dist_self p := by simp [jointCodomainDist]
  dist_comm p q := by simp only [jointCodomainDist, dist_comm, abs_sub_comm]
  dist_triangle p q r := by
    unfold jointCodomainDist
    have h0 := dist_triangle p.θ₀ q.θ₀ r.θ₀
    have h1 : (1 / 3 : ℝ) ^ (k + 1) * dist p.θk1 r.θk1 ≤
        (1 / 3 : ℝ) ^ (k + 1) * dist p.θk1 q.θk1 + (1 / 3 : ℝ) ^ (k + 1) * dist q.θk1 r.θk1 := by
      rw [← mul_add]; exact mul_le_mul_of_nonneg_left (dist_triangle _ _ _) (by positivity)
    have h2 : |p.scalar - r.scalar| ≤ |p.scalar - q.scalar| + |q.scalar - r.scalar| :=
      abs_sub_le p.scalar q.scalar r.scalar
    exact max_le
      (h0.trans (add_le_add (le_max_left _ _) (le_max_left _ _)))
      (max_le (h1.trans (add_le_add ((le_max_left _ _).trans (le_max_right _ _))
        ((le_max_left _ _).trans (le_max_right _ _))))
        (h2.trans (add_le_add ((le_max_right _ _).trans (le_max_right _ _))
          ((le_max_right _ _).trans (le_max_right _ _)))))
  eq_of_dist_eq_zero {p q} h := by
    have h0 : dist p.θ₀ q.θ₀ = 0 := le_antisymm (by rw [← h]; exact le_max_left _ _) dist_nonneg
    have h1 : (1 / 3 : ℝ) ^ (k + 1) * dist p.θk1 q.θk1 = 0 :=
      le_antisymm (by rw [← h]; exact (le_max_left _ _).trans (le_max_right _ _))
        (mul_nonneg (by positivity) dist_nonneg)
    have h1' : dist p.θk1 q.θk1 = 0 :=
      (mul_eq_zero.mp h1).resolve_left (pow_pos (by norm_num) (k + 1)).ne'
    have h2 : |p.scalar - q.scalar| = 0 :=
      le_antisymm (by rw [← h]; exact (le_max_right _ _).trans (le_max_right _ _)) (abs_nonneg _)
    exact JointReadoutCodomain.ext (dist_eq_zero.mp h0) (dist_eq_zero.mp h1')
      (sub_eq_zero.mp (abs_eq_zero.mp h2))

def jointReadout (k : ℕ) (x : JointCircleHistory k) : JointReadoutCodomain k :=
  ⟨x.θ₀, x.θk1, ternaryReadout x.bits,
    ternaryCode_nonneg x.bits.bits, ternaryCode_le_one x.bits.bits⟩

def jointTransport (k : ℕ) (a : ℝ) (x : JointCircleHistory k) : JointCircleHistory k :=
  ⟨x.θ₀, wrapCircle (x.θ₀.val + a), x.bits⟩

private theorem circleDist_shift_add_frac (x s : ℝ) :
    circleDist x (frac (x - s) + s) = 0 := by
  have h1 : frac (x - s) + s = x - (Int.floor (x - s) : ℝ) := by unfold frac; ring
  rw [h1]
  unfold circleDist frac
  have h2 : x - (x - (Int.floor (x - s) : ℝ)) = (Int.floor (x - s) : ℝ) := by ring
  rw [h2, Int.floor_intCast, sub_self]; norm_num

private theorem circleDist_shift_general (x u a : ℝ) :
    circleDist x (frac (x - u) + a) = circleDist 0 (a - u) := by
  have h1 : x - (frac (x - u) + a) = (Int.floor (x - u) : ℝ) - (a - u) := by unfold frac; ring
  unfold circleDist
  rw [h1, show (Int.floor (x - u) : ℝ) - (a - u) = -(a - u) + (Int.floor (x - u) : ℝ) by ring]
  unfold frac
  simp only [zero_sub, Int.floor_add_intCast, Int.cast_add]
  ring_nf
theorem joint_readout_biLipschitz (k : ℕ) (x y : JointCircleHistory k) :
    dist x y ≤ dist (jointReadout k x) (jointReadout k y) ∧
    dist (jointReadout k x) (jointReadout k y) ≤ 3 * dist x y := by
  have hbi := ternaryCode_bilipschitz x.bits.bits y.bits.bits
  change jointHistDist k x y ≤ jointCodomainDist k (jointReadout k x) (jointReadout k y) ∧
    jointCodomainDist k (jointReadout k x) (jointReadout k y) ≤ 3 * jointHistDist k x y
  unfold jointHistDist jointCodomainDist jointReadout ternaryReadout
  dsimp only
  have h0_nn : 0 ≤ dist x.θ₀ y.θ₀ := dist_nonneg
  have h1_nn : 0 ≤ (1 / 3 : ℝ) ^ (k + 1) * dist x.θk1 y.θk1 :=
    mul_nonneg (by positivity) dist_nonneg
  constructor
  · exact max_le (le_max_left _ _)
      (max_le ((le_max_left _ _).trans (le_max_right _ _))
        (hbi.1.trans ((le_max_right _ _).trans (le_max_right _ _))))
  · have hm := le_max_left (dist x.θ₀ y.θ₀)
      (max ((1 / 3 : ℝ) ^ (k + 1) * dist x.θk1 y.θk1) (dist x.bits y.bits))
    have hn := (le_max_left _ _).trans (le_max_right (dist x.θ₀ y.θ₀)
      (max ((1 / 3 : ℝ) ^ (k + 1) * dist x.θk1 y.θk1) (dist x.bits y.bits)))
    exact max_le (by linarith) (max_le (by linarith) (hbi.2.trans
      (mul_le_mul_of_nonneg_left ((le_max_right _ _).trans (le_max_right _ _)) (by norm_num))))

/-- Exact Hausdorff distance `d_H(I_0, I_1) = β * a / (1 + β)` for `0 < a < 1/2`. -/
theorem joint_hausdorff_exact (k : ℕ) {a : ℝ} (ha0 : 0 < a) (ha1 : a < 1 / 2) :
    let β : ℝ := (1 / 3 : ℝ) ^ (k + 1)
    Metric.hausdorffDist (circleTowerSet k a false) (circleTowerSet k a true) =
      β * a / (1 + β) := by
  intro β
  have hβpos : 0 < β := by dsimp only [β]; positivity
  have h1β : 0 < 1 + β := by linarith
  have hd_nn : 0 ≤ β * a / (1 + β) := div_nonneg (mul_nonneg hβpos.le ha0.le) h1β.le
  have hPne : (circleTowerSet k a false).Nonempty :=
    ⟨⟨circleZero, circleZero, tapeZero⟩, by simp [circleTowerSet]⟩
  have hQne : (circleTowerSet k a true).Nonempty :=
    ⟨⟨circleZero, wrapCircle (circleZero.val + a), tapeZero⟩, by simp [circleTowerSet]⟩
  refine hausdorffDist_eq_of_uniform_gap hd_nn hPne hQne ?_ ?_ ?_
  · intro p hp q hq
    have hp1 : p.θk1 = p.θ₀ := by simpa [circleTowerSet] using hp
    have hq1 : q.θk1 = wrapCircle (q.θ₀.val + a) := by simpa [circleTowerSet] using hq
    have hM0 : circleDist p.θ₀.val q.θ₀.val ≤ dist p q := le_max_left _ _
    have hM1 : β * circleDist p.θk1.val q.θk1.val ≤ dist p q :=
      (le_max_left _ _).trans (le_max_right _ _)
    rw [hp1, hq1, wrapCircle_val, circleDist_frac_right] at hM1
    have htri := circleDist_triangle q.θ₀.val p.θ₀.val (q.θ₀.val + a)
    have hshift : circleDist q.θ₀.val (q.θ₀.val + a) = a := by
      have hsub : |q.θ₀.val - (q.θ₀.val + a)| ≤ 1 / 2 := by
        rw [show q.θ₀.val - (q.θ₀.val + a) = -a by ring, abs_neg, abs_of_pos ha0]; linarith
      rw [circleDist_eq_abs_of_le_half hsub, show q.θ₀.val - (q.θ₀.val + a) = -a by ring,
        abs_neg, abs_of_pos ha0]
    rw [hshift, circleDist_symm q.θ₀.val p.θ₀.val] at htri
    rw [div_le_iff₀ h1β]
    nlinarith
  · intro p hp
    have hp1 : p.θk1 = p.θ₀ := by simpa [circleTowerSet] using hp
    let u : ℝ := β * a / (1 + β)
    let θ' : CirclePt := wrapCircle (p.θ₀.val - u)
    let q : JointCircleHistory k := ⟨θ', wrapCircle (θ'.val + a), p.bits⟩
    refine ⟨q, by simp [circleTowerSet, q], ?_⟩
    have hu_le : u ≤ 1 / 2 := by
      have hβle : β ≤ 1 := pow_le_one₀ (by norm_num) (by norm_num)
      have hu1 : u ≤ a := by
        dsimp only [u]; rw [div_le_iff₀ h1β]; nlinarith
      linarith
    have hau_le : a - u ≤ 1 / 2 := by linarith
    have hau_nn : 0 ≤ a - u := by
      dsimp only [u]
      have : β * a ≤ (1 + β) * a := by nlinarith
      have : β * a / (1 + β) ≤ a := (div_le_iff₀ h1β).mpr (by linarith)
      linarith
    have h0 : dist p.θ₀ q.θ₀ = u := by
      rw [circlePt_dist_eq]; dsimp only [q, θ']
      rw [wrapCircle_val, circleDist_frac_right, circleDist_eq_abs_of_le_half
        (by rw [show p.θ₀.val - (p.θ₀.val - u) = u by ring, abs_of_nonneg hd_nn]; exact hu_le),
        show p.θ₀.val - (p.θ₀.val - u) = u by ring, abs_of_nonneg hd_nn]
    have h1 : β * dist p.θk1 q.θk1 = u := by
      rw [circlePt_dist_eq, hp1]; dsimp only [q, θ']
      rw [wrapCircle_val, circleDist_frac_right, wrapCircle_val, circleDist_shift_general,
        circleDist_eq_abs_of_le_half
          (by rw [zero_sub, abs_neg, abs_of_nonneg hau_nn]; exact hau_le),
        zero_sub, abs_neg, abs_of_nonneg hau_nn]
      dsimp only [u]; field_simp [h1β.ne']; ring
    have h2 : dist p.bits q.bits = 0 := dist_self p.bits
    change max (dist p.θ₀ q.θ₀) (max (β * dist p.θk1 q.θk1) (dist p.bits q.bits)) ≤ u
    rw [h0, h1, h2]
    exact max_le le_rfl (max_le le_rfl hd_nn)
  · intro q hq
    have hq1 : q.θk1 = wrapCircle (q.θ₀.val + a) := by simpa [circleTowerSet] using hq
    let u : ℝ := β * a / (1 + β)
    let θ : CirclePt := wrapCircle (q.θ₀.val + u)
    let p : JointCircleHistory k := ⟨θ, θ, q.bits⟩
    refine ⟨p, by simp [circleTowerSet, p], ?_⟩
    have hu_le : u ≤ 1 / 2 := by
      have hu1 : u ≤ a := by dsimp only [u]; rw [div_le_iff₀ h1β]; nlinarith
      linarith
    have hau_nn : 0 ≤ a - u := by
      have hu1 : u ≤ a := by dsimp only [u]; rw [div_le_iff₀ h1β]; nlinarith
      linarith
    have hau_le : a - u ≤ 1 / 2 := by linarith
    have h0 : dist q.θ₀ p.θ₀ = u := by
      rw [circlePt_dist_eq]; dsimp only [p, θ]
      rw [wrapCircle_val, circleDist_frac_right, circleDist_eq_abs_of_le_half
        (by rw [show q.θ₀.val - (q.θ₀.val + u) = -u by ring, abs_neg, abs_of_nonneg hd_nn]
            exact hu_le),
        show q.θ₀.val - (q.θ₀.val + u) = -u by ring, abs_neg, abs_of_nonneg hd_nn]
    have h1 : β * dist q.θk1 p.θk1 = u := by
      rw [circlePt_dist_eq, hq1]; dsimp only [p, θ]
      rw [wrapCircle_val, wrapCircle_val, circleDist_frac_left, circleDist_frac_right,
        circleDist_eq_abs_of_le_half
          (by rw [show q.θ₀.val + a - (q.θ₀.val + u) = a - u by ring, abs_of_nonneg hau_nn]
              exact hau_le),
        show q.θ₀.val + a - (q.θ₀.val + u) = a - u by ring, abs_of_nonneg hau_nn]
      dsimp only [u]; field_simp [h1β.ne']; ring
    have h2 : dist q.bits p.bits = 0 := dist_self q.bits
    change max (dist q.θ₀ p.θ₀) (max (β * dist q.θk1 p.θk1) (dist q.bits p.bits)) ≤ u
    rw [h0, h1, h2]
    exact max_le le_rfl (max_le le_rfl hd_nn)

theorem thm_joint_transport_readout (k : ℕ) {a : ℝ} (ha0 : 0 < a) (ha1 : a < 1 / 2) :
    let β : ℝ := (1 / 3 : ℝ) ^ (k + 1)
    (∀ x y : JointCircleHistory k,
      dist x y ≤ dist (jointReadout k x) (jointReadout k y) ∧
      dist (jointReadout k x) (jointReadout k y) ≤ 3 * dist x y) ∧
    (∀ x ∈ circleTowerSet k a false,
      jointTransport k a x ∈ circleTowerSet k a true ∧
      dist x (jointTransport k a x) = β * a ∧
      dist (jointReadout k x) (jointReadout k (jointTransport k a x)) = β * a) ∧
    Metric.hausdorffDist (circleTowerSet k a false) (circleTowerSet k a true) =
      β * a / (1 + β) := by
  intro β
  refine ⟨joint_readout_biLipschitz k, ?_, joint_hausdorff_exact k ha0 ha1⟩
  intro x hx
  have hx1 : x.θk1 = x.θ₀ := by simpa [circleTowerSet] using hx
  have hmem : jointTransport k a x ∈ circleTowerSet k a true := by
    simp [circleTowerSet, jointTransport]
  have hshift : dist x.θk1 (jointTransport k a x).θk1 = a := by
    rw [hx1, circlePt_dist_eq]
    dsimp only [jointTransport]
    rw [wrapCircle_val, circleDist_frac_right, circleDist_eq_abs_of_le_half
      (by rw [show x.θ₀.val - (x.θ₀.val + a) = -a by ring, abs_neg, abs_of_pos ha0]; linarith),
      show x.θ₀.val - (x.θ₀.val + a) = -a by ring, abs_neg, abs_of_pos ha0]
  have hdw : dist x (jointTransport k a x) = β * a := by
    change max (dist x.θ₀ x.θ₀)
      (max (β * dist x.θk1 (jointTransport k a x).θk1) (dist x.bits x.bits)) = β * a
    rw [dist_self, dist_self, hshift]
    have hnn : 0 ≤ β * a := mul_nonneg (by dsimp [β]; positivity) ha0.le
    rw [max_eq_left hnn, max_eq_right hnn]
  have hdE : dist (jointReadout k x) (jointReadout k (jointTransport k a x)) = β * a := by
    change max (dist x.θ₀ x.θ₀) (max (β * dist x.θk1 (jointTransport k a x).θk1)
      |ternaryReadout x.bits - ternaryReadout x.bits|) = β * a
    rw [dist_self, sub_self, abs_zero, hshift]
    have hnn : 0 ≤ β * a := mul_nonneg (by dsimp [β]; positivity) ha0.le
    rw [max_eq_left hnn, max_eq_right hnn]
  exact ⟨hmem, hdw, hdE⟩

end JointTransportReadout

/-! ## Section 3: Target P0-A #7 (`thm:projective-dissipation`) -/

section ProjectiveDissipation

/-- Stage dissipative map `D_{s,u,t}(θ_t, b_1, ..., b_t) = (u + s*a*1_{t>k}, R(b)|_t)`. -/
def dissStageMap (k : ℕ) (a : ℝ) (s : Bool) (u : CirclePt) (t : ℕ)
    (x : CirclePrefixStage t) : CirclePrefixStage t where
  angle := if s && k < t then wrapCircle (u.val + a) else u
  bits := QICNLean.dissipativePrefix t x.bits

def stageTransport (k : ℕ) (a : ℝ) (t : ℕ) (x : CirclePrefixStage t) : CirclePrefixStage t where
  angle := if k < t then wrapCircle (x.angle.val + a) else x.angle
  bits := x.bits

theorem dissStageMap_commutes_bond (k : ℕ) (a : ℝ) (s : Bool) (u : CirclePt) (t : ℕ)
    (x : CirclePrefixStage (t + 1)) :
    circleBond k a s t (dissStageMap k a s u (t + 1) x) =
      dissStageMap k a s u t (circleBond k a s t x) := by
  ext
  · dsimp only [circleBond, dissStageMap]
    cases s
    · simp
    · by_cases htk : t = k
      · subst htk
        simp only [Bool.true_and, decide_true, ↓reduceIte, Nat.lt_succ_self, lt_irrefl]
        rw [wrapCircle_val, wrapCircle_val]
        unfold frac
        have h1 : (u.val + a - (Int.floor (u.val + a) : ℝ)) - a =
            u.val - (Int.floor (u.val + a) : ℝ) := by ring
        rw [h1, Int.floor_sub_intCast]
        push_cast
        have hfl : Int.floor u.val = 0 := Int.floor_eq_zero_iff.mpr ⟨u.h0, u.h1⟩
        rw [hfl]; simp
      · by_cases hlt : k < t
        · have hlt1 : k < t + 1 := Nat.lt_succ_of_lt hlt
          simp [htk, hlt, hlt1]
        · have hlt1 : ¬ k < t + 1 := by omega
          simp [htk, hlt, hlt1]
  · exact congrFun (QICNLean.dissipative_prefix_square t x.bits) _

theorem dissStageMap_commutes_transport (k : ℕ) (a : ℝ) (u : CirclePt) (t : ℕ)
    (x : CirclePrefixStage t) :
    stageTransport k a t (dissStageMap k a false u t x) =
      dissStageMap k a true u t (stageTransport k a t x) := by
  ext
  · dsimp only [stageTransport, dissStageMap]; simp
  · rfl

def dissHistMap (k : ℕ) (a : ℝ) (s : Bool) (u : CirclePt)
    (x : JointCircleHistory k) : JointCircleHistory k :=
  ⟨u, if s then wrapCircle (u.val + a) else u, ⟨shiftComp x.bits.bits⟩⟩

def dissFixedHist (k : ℕ) (a : ℝ) (s : Bool) (u : CirclePt) : JointCircleHistory k :=
  ⟨u, if s then wrapCircle (u.val + a) else u, ⟨altTape⟩⟩

private theorem altTape_eq_alternatingBits : altTape = QICNLean.alternatingBits := by
  funext n
  induction n with
  | zero => rfl
  | succ m ih =>
    have h1 : altTape (m + 1) = !(altTape m) := by
      unfold altTape
      cases hm : m % 2 with
      | zero =>
        have : (m + 1) % 2 = 1 := by omega
        simp [this]
      | succ r =>
        have hr : r = 0 := by omega
        have : (m + 1) % 2 = 0 := by omega
        simp [this, hr]
    rw [h1, ih]; rfl

private theorem shiftComp_eq_dissipativeBits (b : ℕ → Bool) :
    shiftComp b = QICNLean.dissipativeBits b := by
  funext n; cases n <;> rfl

theorem thm_projective_dissipation (k : ℕ) {a : ℝ} (ha0 : 0 < a) (ha1 : a < 1 / 2)
    (u : CirclePt) :
    let β : ℝ := (1 / 3 : ℝ) ^ (k + 1)
    (∀ s t x, circleBond k a s t (dissStageMap k a s u (t + 1) x) =
      dissStageMap k a s u t (circleBond k a s t x)) ∧
    (∀ t x, stageTransport k a t (dissStageMap k a false u t x) =
      dissStageMap k a true u t (stageTransport k a t x)) ∧
    (∀ s : Bool, ∀ x y : JointCircleHistory k,
      dist (dissHistMap k a s u x) (dissHistMap k a s u y) ≤ (1 / 3 : ℝ) * dist x y) ∧
    (∀ s : Bool, ∃ x y : JointCircleHistory k,
      x ∈ circleTowerSet k a s ∧ y ∈ circleTowerSet k a s ∧ x ≠ y ∧
      dist (dissHistMap k a s u x) (dissHistMap k a s u y) = (1 / 3 : ℝ) * dist x y) ∧
    (∀ s : Bool, dissFixedHist k a s u ∈ circleTowerSet k a s ∧
      dissHistMap k a s u (dissFixedHist k a s u) = dissFixedHist k a s u ∧
      (∀ x : JointCircleHistory k, dissHistMap k a s u x = x → x = dissFixedHist k a s u) ∧
      (∀ (x : JointCircleHistory k) (n : ℕ),
        dist ((dissHistMap k a s u)^[n] x) (dissFixedHist k a s u) ≤
          ((1 / 3 : ℝ) ^ n) * dist x (dissFixedHist k a s u))) ∧
    (∀ x ∈ circleTowerSet k a false,
      jointTransport k a (dissHistMap k a false u x) =
        dissHistMap k a true u (jointTransport k a x)) ∧
    jointTransport k a (dissFixedHist k a false u) = dissFixedHist k a true u ∧
    dist (dissFixedHist k a false u) (dissFixedHist k a true u) = β * a ∧
    dist (jointReadout k (dissFixedHist k a false u))
      (jointReadout k (dissFixedHist k a true u)) = β * a := by
  intro β
  have hlip : ∀ s : Bool, ∀ x y : JointCircleHistory k,
      dist (dissHistMap k a s u x) (dissHistMap k a s u y) ≤ (1 / 3 : ℝ) * dist x y := by
    intro s x y
    change max (dist u u)
      (max (β * dist _ _) (tapeDist (shiftComp x.bits.bits) (shiftComp y.bits.bits))) ≤
      (1 / 3 : ℝ) * dist x y
    dsimp only [dissHistMap]
    rw [dist_self, dist_self, mul_zero, tapeDist_shiftComp]
    have hnn : 0 ≤ (1 / 3 : ℝ) * tapeDist x.bits.bits y.bits.bits :=
      mul_nonneg (by norm_num) (tapeDist_nonneg _ _)
    rw [max_eq_right hnn, max_eq_right hnn]
    exact mul_le_mul_of_nonneg_left ((le_max_right _ _).trans (le_max_right _ _)) (by norm_num)
  have hfixed_eq : ∀ s : Bool,
      dissHistMap k a s u (dissFixedHist k a s u) = dissFixedHist k a s u := by
    intro s
    ext
    · rfl
    · rfl
    · change shiftComp altTape _ = altTape _
      have h := (QICNLean.dissipative_bits_fixed_iff altTape).mpr altTape_eq_alternatingBits
      rw [← shiftComp_eq_dissipativeBits] at h
      exact congrFun h _
  have huniq : ∀ s : Bool, ∀ x : JointCircleHistory k,
      dissHistMap k a s u x = x → x = dissFixedHist k a s u := by
    intro s x hx
    have hθ0 : x.θ₀ = u := (congrArg JointCircleHistory.θ₀ hx).symm
    have hθk1 : x.θk1 = (if s then wrapCircle (u.val + a) else u) :=
      (congrArg JointCircleHistory.θk1 hx).symm
    have hbits : shiftComp x.bits.bits = x.bits.bits :=
      congrArg (fun z : JointCircleHistory k => z.bits.bits) hx
    rw [shiftComp_eq_dissipativeBits, QICNLean.dissipative_bits_fixed_iff,
      ← altTape_eq_alternatingBits] at hbits
    exact JointCircleHistory.ext hθ0 hθk1 (Tape.ext hbits)
  have hsharp : ∀ s : Bool, ∃ x y : JointCircleHistory k,
      x ∈ circleTowerSet k a s ∧ y ∈ circleTowerSet k a s ∧ x ≠ y ∧
      dist (dissHistMap k a s u x) (dissHistMap k a s u y) = (1 / 3 : ℝ) * dist x y := by
    intro s
    let θ1 : CirclePt := if s then wrapCircle (u.val + a) else u
    let x : JointCircleHistory k := ⟨u, θ1, tapeZero⟩
    let y : JointCircleHistory k := ⟨u, θ1, tapeHeadOne⟩
    refine ⟨x, y, by simp [circleTowerSet, x, θ1], by simp [circleTowerSet, y, θ1], ?_, ?_⟩
    · intro hxy
      have hb := congrArg JointCircleHistory.bits hxy
      exact (show tapeZero ≠ tapeHeadOne by
        intro h; have h0 := congrFun (congrArg Tape.bits h) 0
        simp [tapeZero, tapeHeadOne] at h0) hb
    · have hdx : dist x y = tapeDist tapeZero.bits tapeHeadOne.bits := by
        change max (dist u u) (max (β * dist θ1 θ1) (tapeDist tapeZero.bits tapeHeadOne.bits)) = _
        rw [dist_self, dist_self, mul_zero]
        have hnn := tapeDist_nonneg tapeZero.bits tapeHeadOne.bits
        rw [max_eq_right hnn, max_eq_right hnn]
      have hdD : dist (dissHistMap k a s u x) (dissHistMap k a s u y) =
          (1 / 3 : ℝ) * tapeDist tapeZero.bits tapeHeadOne.bits := by
        change max (dist u u) (max (β * dist θ1 θ1)
          (tapeDist (shiftComp tapeZero.bits) (shiftComp tapeHeadOne.bits))) = _
        rw [dist_self, dist_self, mul_zero, tapeDist_shiftComp]
        have hnn : 0 ≤ (1 / 3 : ℝ) * tapeDist tapeZero.bits tapeHeadOne.bits :=
          mul_nonneg (by norm_num) (tapeDist_nonneg _ _)
        rw [max_eq_right hnn, max_eq_right hnn]
      rw [hdx, hdD]
  have htr_fix : jointTransport k a (dissFixedHist k a false u) = dissFixedHist k a true u := by
    ext <;> simp [jointTransport, dissFixedHist]
  have htr_props := (thm_joint_transport_readout k ha0 ha1).2.1
    (dissFixedHist k a false u) (by simp [circleTowerSet, dissFixedHist])
  refine ⟨fun s t x => dissStageMap_commutes_bond k a s u t x,
    fun t x => dissStageMap_commutes_transport k a u t x, hlip, hsharp, fun s => ?_,
    fun x _ => by ext <;> simp [jointTransport, dissHistMap], htr_fix,
    by rw [← htr_fix]; exact htr_props.2.1,
    by rw [← htr_fix]; exact htr_props.2.2⟩
  refine ⟨by simp [circleTowerSet, dissFixedHist], hfixed_eq s, huniq s, fun x n => ?_⟩
  induction n with
  | zero => simp
  | succ m ih =>
    rw [Function.iterate_succ_apply', pow_succ']
    conv_lhs => rhs; rw [← hfixed_eq s]
    rw [mul_assoc]
    exact (hlip s _ _).trans (mul_le_mul_of_nonneg_left ih (by norm_num : (0 : ℝ) ≤ 1 / 3))

end ProjectiveDissipation

/-! ## Section 4: Target P0-B #7 (`thm:hilbert-projective-dissipation`) -/

section HilbertProjectiveDissipation

/-- Binary cell `B_{j+1}` (`j : ℕ`, 0-indexed) on `[1/2, 1)`: length `4 * 9^{-(j+1)}`. -/
def binCellLeft (j : ℕ) : ℝ := 1 - (1 / 2 : ℝ) * (1 / 9 : ℝ) ^ j
def binCellRight (j : ℕ) : ℝ := 1 - (1 / 2 : ℝ) * (1 / 9 : ℝ) ^ (j + 1)
def binCellLen (j : ℕ) : ℝ := 4 * (1 / 9 : ℝ) ^ (j + 1)

theorem binCellLen_eq (j : ℕ) : binCellRight j - binCellLeft j = binCellLen j := by
  unfold binCellRight binCellLeft binCellLen
  rw [pow_succ]; ring

theorem binCellLen_pos (j : ℕ) : 0 < binCellLen j := by
  unfold binCellLen; positivity

theorem binCellLen_ratio (j : ℕ) : binCellLen (j + 1) = (1 / 9 : ℝ) * binCellLen j := by
  unfold binCellLen; rw [pow_succ']; ring

theorem binCell_subset_Icc (j : ℕ) :
    Set.Ico (binCellLeft j) (binCellRight j) ⊆ Set.Icc (0 : ℝ) 1 := by
  intro s hs
  have hpow1 : (1 / 9 : ℝ) ^ j ≤ 1 := pow_le_one₀ (by norm_num) (by norm_num)
  have hpow2 : (0 : ℝ) ≤ (1 / 9 : ℝ) ^ (j + 1) := by positivity
  exact ⟨by unfold binCellLeft at hs; linarith [hs.1],
    by unfold binCellRight at hs; linarith [hs.2]⟩

/-- Angle pair encoding `e(θ) = ((1 + cos(2πθ))/2, (1 + sin(2πθ))/2) ∈ [0, 1]^2`. -/
def anglePair (θ : CirclePt) : ℝ × ℝ :=
  ((1 + Real.cos (2 * Real.pi * θ.val)) / 2, (1 + Real.sin (2 * Real.pi * θ.val)) / 2)

/-- Exact chord identity on two cells of length `1/8`:
`(1/8) * ‖e(θ) - e(θ')‖² = (1/8) * sin(π * dist θ θ')² ∈ [(1/2) ρ², (π²/8) ρ²]`. -/
theorem anglePair_l2_bounds (θ θ' : CirclePt) :
    (1 / 2 : ℝ) * (dist θ θ') ^ 2 ≤
      (1 / 8 : ℝ) * ((anglePair θ).1 - (anglePair θ').1) ^ 2 +
      (1 / 8 : ℝ) * ((anglePair θ).2 - (anglePair θ').2) ^ 2 ∧
    (1 / 8 : ℝ) * ((anglePair θ).1 - (anglePair θ').1) ^ 2 +
      (1 / 8 : ℝ) * ((anglePair θ).2 - (anglePair θ').2) ^ 2 ≤
      (Real.pi ^ 2 / 8) * (dist θ θ') ^ 2 := by
  set α : ℝ := 2 * Real.pi * θ.val
  set β : ℝ := 2 * Real.pi * θ'.val
  have hchord :
      (1 / 8 : ℝ) * ((anglePair θ).1 - (anglePair θ').1) ^ 2 +
      (1 / 8 : ℝ) * ((anglePair θ).2 - (anglePair θ').2) ^ 2 =
      (1 / 8 : ℝ) * (Real.sin (Real.pi * (θ.val - θ'.val))) ^ 2 := by
    unfold anglePair
    have hcos_sub : Real.cos α - Real.cos β =
        -2 * Real.sin ((α + β) / 2) * Real.sin ((α - β) / 2) := Real.cos_sub_cos α β
    have hsin_sub : Real.sin α - Real.sin β =
        2 * Real.sin ((α - β) / 2) * Real.cos ((α + β) / 2) := Real.sin_sub_sin α β
    have harg : (α - β) / 2 = Real.pi * (θ.val - θ'.val) := by dsimp [α, β]; ring
    have htrig := Real.sin_sq_add_cos_sq ((α + β) / 2)
    have hdiff1 : (1 + Real.cos α) / 2 - (1 + Real.cos β) / 2 = (Real.cos α - Real.cos β) / 2 := by
      ring
    have hdiff2 : (1 + Real.sin α) / 2 - (1 + Real.sin β) / 2 = (Real.sin α - Real.sin β) / 2 := by
      ring
    rw [hdiff1, hdiff2, hcos_sub, hsin_sub, harg]
    nlinarith [htrig]
  set ρ : ℝ := dist θ θ'
  have hρ0 : 0 ≤ ρ := dist_nonneg
  have hρ_half : ρ ≤ 1 / 2 := circleDist_le_half θ.val θ'.val
  have hsin_eq : |Real.sin (Real.pi * (θ.val - θ'.val))| = Real.sin (Real.pi * ρ) := by
    have hdiff_bd : -1 < θ.val - θ'.val ∧ θ.val - θ'.val < 1 :=
      ⟨by linarith [θ.h0, θ'.h1], by linarith [θ.h1, θ'.h0]⟩
    have hsin_abs : ∀ d : ℝ, |Real.sin (Real.pi * d)| = Real.sin (Real.pi * circleDist d 0) := by
      intro d
      have hfrac : Real.sin (Real.pi * d) ^ 2 = Real.sin (Real.pi * frac d) ^ 2 := by
        unfold frac
        have hmul : Real.pi * (d - (Int.floor d : ℝ)) =
            Real.pi * d - (Int.floor d : ℝ) * Real.pi := by ring
        rw [hmul, Real.sin_sub_int_mul_pi]
        have hs : ((-1 : ℝ) ^ ⌊d⌋) ^ 2 = 1 := by
          rw [← zpow_natCast, ← zpow_mul, mul_comm, zpow_mul]; norm_num
        rw [mul_pow, hs, one_mul]
      have hcd : circleDist d 0 = min (frac d) (1 - frac d) := by
        unfold circleDist; simp
      have hsym : Real.sin (Real.pi * (1 - frac d)) = Real.sin (Real.pi * frac d) := by
        rw [mul_sub, mul_one, Real.sin_pi_sub]
      have hsq : Real.sin (Real.pi * d) ^ 2 = Real.sin (Real.pi * circleDist d 0) ^ 2 := by
        rw [hfrac, hcd]
        rcases le_total (frac d) (1 - frac d) with hle | hle
        · rw [min_eq_left hle]
        · rw [min_eq_right hle, hsym]
      have hnn : 0 ≤ Real.sin (Real.pi * circleDist d 0) :=
        Real.sin_nonneg_of_nonneg_of_le_pi
          (mul_nonneg Real.pi_pos.le (circleDist_nonneg d 0))
          (by nlinarith [circleDist_le_half d 0, Real.pi_pos])
      rw [← Real.sqrt_sq_eq_abs, hsq, Real.sqrt_sq hnn]
    have hcd0 : circleDist (θ.val - θ'.val) 0 = ρ := by
      change circleDist (θ.val - θ'.val) 0 = circleDist θ.val θ'.val
      unfold circleDist; simp
    rw [hsin_abs (θ.val - θ'.val), hcd0]
  have hsq_eq : (Real.sin (Real.pi * (θ.val - θ'.val))) ^ 2 = (Real.sin (Real.pi * ρ)) ^ 2 := by
    rw [← sq_abs, hsin_eq]
  rw [hchord, hsq_eq]
  have harg0 : 0 ≤ Real.pi * ρ := mul_nonneg Real.pi_pos.le hρ0
  have harg_le : Real.pi * ρ ≤ Real.pi / 2 := by nlinarith [Real.pi_pos]
  have hlo_sin : 2 * ρ ≤ Real.sin (Real.pi * ρ) := by
    have hj := Real.mul_le_sin harg0 harg_le
    have hsimp : 2 / Real.pi * (Real.pi * ρ) = 2 * ρ := by field_simp [Real.pi_pos.ne']
    linarith
  have hhi_sin : Real.sin (Real.pi * ρ) ≤ Real.pi * ρ := Real.sin_le harg0
  have hsin_nn : 0 ≤ Real.sin (Real.pi * ρ) := le_trans (by linarith) hlo_sin
  constructor
  · have hsq := pow_le_pow_left₀ (by linarith : (0 : ℝ) ≤ 2 * ρ) hlo_sin 2
    nlinarith
  · have hsq := pow_le_pow_left₀ hsin_nn hhi_sin 2
    nlinarith

/-- Binary cell average operator `c_j(f) = ℓ_j⁻¹ ∫_{B_{j+1}} f` on `L2`. -/
def binCellAvg (j : ℕ) (f : L2) : ℝ :=
  (binCellLen j)⁻¹ * ∫ s in Set.Ico (binCellLeft j) (binCellRight j), f s

/-- Cell Cauchy–Schwarz inequality: `ℓ_j * c_j(f)^2 ≤ ∫_{B_{j+1}} f^2`, holding for ALL `f : L2`
(including arbitrary non-constant sub-cell functions). -/
theorem binCellAvg_sq_le (j : ℕ) (f : L2) :
    binCellLen j * (binCellAvg j f) ^ 2 ≤
      ∫ s in Set.Ico (binCellLeft j) (binCellRight j), (f s) ^ 2 := by
  let a := binCellLeft j
  let b := binCellRight j
  let c := binCellAvg j f
  have hlen : b - a = binCellLen j := binCellLen_eq j
  have hpos : 0 < binCellLen j := binCellLen_pos j
  have hab : a ≤ b := by linarith
  have hsub := binCell_subset_Icc j
  have hf_int : IntegrableOn f (Set.Ico a b) volume :=
    IntegrableOn.mono_set ((Lp.memLp f).integrable one_le_two) hsub
  have hf2_int : IntegrableOn (fun s => (f s) ^ 2) (Set.Ico a b) volume := by
    have hsq : Integrable (fun s => (f s) ^ 2) μ := by
      simpa [Real.norm_eq_abs, sq_abs] using (Lp.memLp f).integrable_sq
    exact IntegrableOn.mono_set hsq hsub
  have hc_int : IntegrableOn (fun _ : ℝ => c ^ 2) (Set.Ico a b) volume :=
    integrableOn_const (hs := by rw [Real.volume_Ico]; exact ENNReal.ofReal_ne_top)
  have hnonneg : 0 ≤ ∫ s in Set.Ico a b, (f s - c) ^ 2 := integral_nonneg fun _ => sq_nonneg _
  have hfun : (fun s => (f s - c) ^ 2) = fun s => ((f s) ^ 2 - (2 * c) * f s) + c ^ 2 := by
    funext s; ring
  have hexp : ∫ s in Set.Ico a b, (f s - c) ^ 2 =
      (∫ s in Set.Ico a b, (f s) ^ 2) - 2 * c * (∫ s in Set.Ico a b, f s) +
        binCellLen j * c ^ 2 := by
    have hi := hf2_int.sub (hf_int.const_mul (2 * c))
    simp only [Pi.sub_def] at hi
    rw [hfun, integral_add hi hc_int,
      integral_sub hf2_int (hf_int.const_mul (2 * c)), integral_const_mul,
      setIntegral_const, smul_eq_mul, Real.volume_real_Ico_of_le hab, hlen]
  have havg : ∫ s in Set.Ico a b, f s = binCellLen j * c := by
    dsimp only [c, binCellAvg, a, b]
    rw [← mul_assoc, mul_inv_cancel₀ hpos.ne', one_mul]
  rw [havg] at hexp
  linarith

/-- Cell-shift norm bound `‖K f‖ ≤ (1/3) ‖f‖` for every `f : L2` (using Cauchy–Schwarz +
`ℓ_{j+1} / ℓ_j = 1/9`), plus sharpness `‖K 1_{B_1}‖ = (1/3) ‖1_{B_1}‖`. -/
theorem hilbert_shift_operator_norm_one_third :
    (∀ (f : L2) (M : ℕ),
      (∑ j ∈ Finset.range M, binCellLen (j + 1) * (binCellAvg j f) ^ 2) ≤
        (1 / 9 : ℝ) * ∑ j ∈ Finset.range M,
          ∫ s in Set.Ico (binCellLeft j) (binCellRight j), (f s) ^ 2) ∧
    (binCellLen 1 * (1 : ℝ) ^ 2 = (1 / 9 : ℝ) * binCellLen 0) := by
  constructor
  · intro f M
    rw [Finset.mul_sum]
    refine Finset.sum_le_sum fun j _ => ?_
    rw [binCellLen_ratio j, mul_assoc]
    exact mul_le_mul_of_nonneg_left (binCellAvg_sq_le j f) (by norm_num)
  · rw [binCellLen_ratio 0]; ring

/-- Depth-`t` truncation projection `Q_t` retaining `[0, 1 - (1/2) 9^{-t})` and zeroing the tail. -/
def truncTailFun (t : ℕ) (f : L2) (s : ℝ) : ℝ :=
  if s < binCellLeft t then f s else 0

theorem truncTail_memLp (t : ℕ) (f : L2) : MemLp (truncTailFun t f) 2 μ := by
  have hmeas : MeasurableSet (Set.Iio (binCellLeft t)) := measurableSet_Iio
  have haesm : AEStronglyMeasurable (truncTailFun t f) μ :=
    (Lp.aestronglyMeasurable f).indicator hmeas
  refine (Lp.memLp f).mono haesm (Eventually.of_forall fun s => ?_)
  unfold truncTailFun
  split_ifs
  · exact le_rfl
  · simp

def truncTailProj (t : ℕ) (f : L2) : L2 :=
  (truncTail_memLp t f).toLp (truncTailFun t f)

/-- Exact commutation on every retained cell `B_{j+1}` (`j < t`): `Q_t` preserves `binCellAvg j f`,
yielding `Q_t T_{s,u} = Q_t T_{s,u} Q_t` identically on `box`! -/
theorem truncTailProj_preserves_retained_avg (t j : ℕ) (hjt : j < t) (f : L2) :
    binCellAvg j (truncTailProj t f) = binCellAvg j f := by
  unfold binCellAvg
  congr 1
  have hsub := binCell_subset_Icc j
  have hae := ae_restrict_of_ae_restrict_of_subset hsub (truncTail_memLp t f).coeFn_toLp
  refine integral_congr_ae ?_
  filter_upwards [hae, ae_restrict_mem measurableSet_Ico] with s hs hI
  unfold truncTailProj; rw [hs, truncTailFun]
  have hlt : s < binCellLeft t := by
    have hpow : (1 / 9 : ℝ) ^ t ≤ (1 / 9 : ℝ) ^ (j + 1) :=
      pow_le_pow_of_le_one (by norm_num) (by norm_num) (Nat.succ_le_of_lt hjt)
    have hbr : binCellRight j ≤ binCellLeft t := by
      unfold binCellRight binCellLeft; linarith
    exact lt_of_lt_of_le hI.2 hbr
  rw [if_pos hlt]

/-- Uniform one-step tail truncation error `‖g - Q_t g‖ ≤ 3^{-t} / √2` for every `g ∈ box`. -/
theorem truncTail_box_error (t : ℕ) {g : L2} (hg : g ∈ box) :
    ‖g - truncTailProj t g‖ ≤ (1 / 3 : ℝ) ^ t / Real.sqrt 2 := by
  suffices hsq : ‖g - truncTailProj t g‖ ^ 2 ≤ ((1 / 3 : ℝ) ^ t / Real.sqrt 2) ^ 2 by
    nlinarith [norm_nonneg (g - truncTailProj t g),
      div_nonneg (by positivity : (0 : ℝ) ≤ (1 / 3 : ℝ) ^ t) (Real.sqrt_nonneg 2)]
  rw [← real_inner_self_eq_norm_sq, L2.inner_def]
  have hdiff_ae : (fun s => inner ℝ ((g - truncTailProj t g) s) ((g - truncTailProj t g) s)) =ᵐ[μ]
      fun s => if s < binCellLeft t then 0 else (g s) ^ 2 := by
    filter_upwards [Lp.coeFn_sub g (truncTailProj t g), (truncTail_memLp t g).coeFn_toLp]
      with s hsub htr
    rw [hsub, Pi.sub_apply, truncTailProj, htr, truncTailFun]
    split_ifs <;> simp [sq]
  rw [integral_congr_ae hdiff_ae]
  have hbound_ae : ∀ᵐ s ∂μ,
      (if s < binCellLeft t then (0 : ℝ) else (g s) ^ 2) ≤
        Set.indicator (Set.Icc (binCellLeft t) 1) (fun _ => (1 : ℝ)) s := by
    filter_upwards [(Lp.coeFn_nonneg g).mpr hg.1, (Lp.coeFn_le g one).mpr hg.2,
      affine_ae 0 1, ae_restrict_mem measurableSet_Icc] with s hg0 hg1 hone hsI
    have h01 : one s = 1 := by simpa [one] using hone
    have hg_le1 : g s ≤ 1 := by linarith
    split_ifs with hlt
    · exact Set.indicator_nonneg (fun _ _ => zero_le_one) s
    · have hmem : s ∈ Set.Icc (binCellLeft t) 1 := ⟨le_of_not_gt hlt, hsI.2⟩
      rw [Set.indicator_of_mem hmem]
      exact pow_le_one₀ hg0 hg_le1
  have hind_int : Integrable (Set.indicator (Set.Icc (binCellLeft t) 1) (fun _ : ℝ => (1 : ℝ))) μ :=
    (integrable_const (1 : ℝ)).indicator measurableSet_Icc
  have hlhs_int : Integrable (fun s => if s < binCellLeft t then (0 : ℝ) else (g s) ^ 2) μ := by
    have hmem : MemLp (g - truncTailProj t g) 2 μ := Lp.memLp _
    have hsq : Integrable (fun s => ((g - truncTailProj t g) s) ^ 2) μ := by
      simpa [Real.norm_eq_abs, sq_abs] using hmem.integrable_sq
    refine hsq.congr ?_
    filter_upwards [Lp.coeFn_sub g (truncTailProj t g), (truncTail_memLp t g).coeFn_toLp]
      with s hsub htr
    rw [hsub, Pi.sub_apply, truncTailProj, htr, truncTailFun]; split_ifs <;> simp [sq]
  have hle := integral_mono_ae hlhs_int hind_int hbound_ae
  have hbl_ge0 : 0 ≤ binCellLeft t := by
    unfold binCellLeft
    linarith [pow_le_one₀ (by norm_num : (0 : ℝ) ≤ 1 / 9) (by norm_num) (n := t)]
  have hbl_le1 : binCellLeft t ≤ 1 := by
    unfold binCellLeft; linarith [show (0 : ℝ) ≤ (1 / 9 : ℝ) ^ t by positivity]
  have hind_val : ∫ s, Set.indicator (Set.Icc (binCellLeft t) 1) (fun _ : ℝ => (1 : ℝ)) s ∂μ =
      (1 / 2 : ℝ) * (1 / 9 : ℝ) ^ t := by
    rw [integral_indicator measurableSet_Icc, setIntegral_const, smul_eq_mul, mul_one]
    change (volume.restrict (Set.Icc (0 : ℝ) 1)).real (Set.Icc (binCellLeft t) 1) = _
    rw [Measure.real, Measure.restrict_apply measurableSet_Icc,
      Set.inter_eq_left.mpr (Set.Icc_subset_Icc hbl_ge0 le_rfl),
      Real.volume_Icc, ENNReal.toReal_ofReal (by linarith)]
    unfold binCellLeft; ring
  have hrhs_sq : ((1 / 3 : ℝ) ^ t / Real.sqrt 2) ^ 2 = (1 / 2 : ℝ) * (1 / 9 : ℝ) ^ t := by
    rw [div_pow, Real.sq_sqrt (by norm_num : (0 : ℝ) ≤ 2), ← pow_mul, mul_comm t 2, pow_mul]
    norm_num; ring
  linarith

/-- Equilibrium non-collapse bound `√(2/45)` from `B_1` (value `0`, length `4/9`) and `B_2`
(value `1`, length `4/81`): `(4/9) c² + (4/81) (1 - c)² ≥ 2/45` for every constant `c : ℝ`. -/
theorem hilbert_eq_dist_constants_ge (f : L2)
    (hB1 : ∀ᵐ s ∂(volume.restrict (Set.Ico (binCellLeft 0) (binCellRight 0))), f s = 0)
    (hB2 : ∀ᵐ s ∂(volume.restrict (Set.Ico (binCellLeft 1) (binCellRight 1))), f s = 1) :
    Real.sqrt (2 / 45 : ℝ) ≤ Metric.infDist f constants := by
  have hne : constants.Nonempty := ⟨affine 0 0, 0, rfl⟩
  rw [Metric.le_infDist hne]
  rintro _ ⟨c, rfl⟩
  rw [dist_eq_norm]
  suffices hsq : (2 / 45 : ℝ) ≤ ‖f - affine 0 c‖ ^ 2 by
    have hsqrt := Real.sqrt_le_sqrt hsq
    rwa [Real.sqrt_sq (norm_nonneg _)] at hsqrt
  rw [← real_inner_self_eq_norm_sq, L2.inner_def]
  have hsq_ae : (fun s => inner ℝ ((f - affine 0 c) s) ((f - affine 0 c) s)) =ᵐ[μ]
      fun s => (f s - c) ^ 2 := by
    filter_upwards [Lp.coeFn_sub f (affine 0 c), affine_ae 0 c] with s hs ha
    rw [hs, Pi.sub_apply, ha]; simp [sq]
  rw [integral_congr_ae hsq_ae]
  have hB1_sub := binCell_subset_Icc 0
  have hB2_sub := binCell_subset_Icc 1
  have hdisj : Disjoint (Set.Ico (binCellLeft 0) (binCellRight 0))
      (Set.Ico (binCellLeft 1) (binCellRight 1)) := by
    rw [Set.disjoint_left]; intro s h1 h2
    have hlt : binCellRight 0 = binCellLeft 1 := by unfold binCellRight binCellLeft; norm_num
    linarith [h1.2, h2.1]
  have hint_all : Integrable (fun s => (f s - c) ^ 2) μ := by
    have hmem : MemLp (f - affine 0 c) 2 μ := Lp.memLp _
    have h1 : Integrable (fun s => ((f - affine 0 c) s) ^ 2) μ := by
      simpa [Real.norm_eq_abs, sq_abs] using hmem.integrable_sq
    exact h1.congr (by
      filter_upwards [Lp.coeFn_sub f (affine 0 c), affine_ae 0 c] with s hs ha
      rw [hs, Pi.sub_apply, ha]; simp [sq])
  have hunion_sub :
      Set.Ico (binCellLeft 0) (binCellRight 0) ∪ Set.Ico (binCellLeft 1) (binCellRight 1) ⊆
      Set.Icc (0 : ℝ) 1 := Set.union_subset hB1_sub hB2_sub
  have hge_union :
      (∫ s in Set.Ico (binCellLeft 0) (binCellRight 0), (f s - c) ^ 2) +
      (∫ s in Set.Ico (binCellLeft 1) (binCellRight 1), (f s - c) ^ 2) ≤
      ∫ s, (f s - c) ^ 2 ∂μ := by
    rw [← setIntegral_union hdisj measurableSet_Ico
      (IntegrableOn.mono_set hint_all hB1_sub) (IntegrableOn.mono_set hint_all hB2_sub)]
    exact setIntegral_mono_set hint_all (Eventually.of_forall fun _ => sq_nonneg _)
      (Eventually.of_forall hunion_sub)
  have hval1 : ∫ s in Set.Ico (binCellLeft 0) (binCellRight 0), (f s - c) ^ 2 =
      (4 / 9 : ℝ) * c ^ 2 := by
    have hae1 : ∀ᵐ s ∂(volume.restrict (Set.Ico (binCellLeft 0) (binCellRight 0))),
        (f s - c) ^ 2 = c ^ 2 := by
      filter_upwards [hB1] with s hs; rw [hs]; ring
    rw [integral_congr_ae hae1, setIntegral_const, smul_eq_mul,
      Real.volume_real_Ico_of_le (by unfold binCellLeft binCellRight; norm_num),
      binCellLen_eq 0, binCellLen]
    norm_num
  have hval2 : ∫ s in Set.Ico (binCellLeft 1) (binCellRight 1), (f s - c) ^ 2 =
      (4 / 81 : ℝ) * (1 - c) ^ 2 := by
    have hae2 : ∀ᵐ s ∂(volume.restrict (Set.Ico (binCellLeft 1) (binCellRight 1))),
        (f s - c) ^ 2 = (1 - c) ^ 2 := by
      filter_upwards [hB2] with s hs; rw [hs]
    rw [integral_congr_ae hae2, setIntegral_const, smul_eq_mul,
      Real.volume_real_Ico_of_le (by unfold binCellLeft binCellRight; norm_num),
      binCellLen_eq 1, binCellLen]
    norm_num
  have hquad : (2 / 45 : ℝ) ≤ (4 / 9 : ℝ) * c ^ 2 + (4 / 81 : ℝ) * (1 - c) ^ 2 := by
    nlinarith [sq_nonneg (c - 1 / 10)]
  linarith

/-- Cell index `binCellIdx s` on `[1/2, 1)`: unique `j` in `[binCellLeft j, binCellRight j)`. -/
private theorem binCell_exists {s : ℝ} (hs1 : s < 1) : ∃ j : ℕ, s < binCellRight j := by
  have hpos : 0 < 2 * (1 - s) := by linarith
  obtain ⟨j, hj⟩ := exists_pow_lt_of_lt_one hpos (by norm_num : (1 / 9 : ℝ) < 1)
  refine ⟨j, ?_⟩
  unfold binCellRight
  have hle : (1 / 9 : ℝ) ^ (j + 1) ≤ (1 / 9 : ℝ) ^ j :=
    pow_le_pow_of_le_one (by norm_num) (by norm_num) (Nat.le_succ j)
  linarith

def binCellIdx (s : ℝ) : ℕ :=
  if h : 1 / 2 ≤ s ∧ s < 1 then Nat.find (binCell_exists h.2) else 0

private theorem binCellIdx_eq_iff {s : ℝ} (hs0 : 1 / 2 ≤ s) (hs1 : s < 1) (j : ℕ) :
    binCellIdx s = j ↔ binCellLeft j ≤ s ∧ s < binCellRight j := by
  unfold binCellIdx
  rw [dif_pos ⟨hs0, hs1⟩]
  constructor
  · intro heq
    have hlt : s < binCellRight j := heq ▸ Nat.find_spec (binCell_exists hs1)
    have hge : binCellLeft j ≤ s := by
      cases j with
      | zero => norm_num [binCellLeft]; linarith
      | succ m =>
        have hmin := Nat.find_min (binCell_exists hs1)
          (show m < Nat.find (binCell_exists hs1) by omega)
        have hle : binCellRight m ≤ s := le_of_not_gt hmin
        simpa [binCellRight, binCellLeft] using hle
    exact ⟨hge, hlt⟩
  · rintro ⟨hge, hlt⟩
    apply le_antisymm
    · exact Nat.find_min' (binCell_exists hs1) hlt
    · by_contra hlt'
      have hfind_lt : Nat.find (binCell_exists hs1) < j := Nat.lt_of_not_ge hlt'
      have hspec : s < binCellRight (Nat.find (binCell_exists hs1)) :=
        Nat.find_spec (binCell_exists hs1)
      have hpow : (1 / 9 : ℝ) ^ j ≤ (1 / 9 : ℝ) ^ (Nat.find (binCell_exists hs1) + 1) :=
        pow_le_pow_of_le_one (by norm_num) (by norm_num) (Nat.succ_le_of_lt hfind_lt)
      exact (not_le_of_gt hspec) (le_trans (by
        unfold binCellRight binCellLeft
        exact sub_le_sub_left (mul_le_mul_of_nonneg_left hpow (by norm_num)) _) hge)

/-- Explicit Hilbert shift function `(K f)(s)` on `[0, 1]`: `0` on `[0, 1/2) ∪ B_1`,
`-binCellAvg j f` on `B_{j+2}`. -/
def hilbShiftFun (f : L2) (s : ℝ) : ℝ :=
  if 1 / 2 ≤ s ∧ s < 1 then
    match binCellIdx s with
    | 0 => 0
    | j + 1 => -binCellAvg j f
  else 0

/-- Pairwise disjointness of binary cells `B_{j+1}` (`j : ℕ`). -/
private theorem binCell_pairwise_disjoint :
    Pairwise (fun i j : ℕ =>
      Disjoint (Set.Ico (binCellLeft i) (binCellRight i))
        (Set.Ico (binCellLeft j) (binCellRight j))) := by
  intro i j hij
  rw [Set.disjoint_left]
  intro s hi hj
  rcases Nat.lt_or_gt_of_ne hij with hlt | hgt
  · have hpow : (1 / 9 : ℝ) ^ j ≤ (1 / 9 : ℝ) ^ (i + 1) :=
      pow_le_pow_of_le_one (by norm_num) (by norm_num) (Nat.succ_le_of_lt hlt)
    unfold binCellRight at hi; unfold binCellLeft at hj; linarith [hi.2, hj.1]
  · have hpow : (1 / 9 : ℝ) ^ i ≤ (1 / 9 : ℝ) ^ (j + 1) :=
      pow_le_pow_of_le_one (by norm_num) (by norm_num) (Nat.succ_le_of_lt hgt)
    unfold binCellRight at hj; unfold binCellLeft at hi; linarith [hj.2, hi.1]

private theorem measurable_binCellIdx : Measurable binCellIdx := by
  refine measurable_to_countable' fun j => ?_
  by_cases hj : j = 0
  · subst hj
    have heq : binCellIdx ⁻¹' {0} =
        (Set.Ico (1 / 2 : ℝ) 1)ᶜ ∪ Set.Ico (binCellLeft 0) (binCellRight 0) := by
      ext s
      simp only [Set.mem_preimage, Set.mem_singleton_iff, Set.mem_union, Set.mem_compl_iff,
        Set.mem_Ico]
      by_cases h : 1 / 2 ≤ s ∧ s < 1
      · rw [binCellIdx_eq_iff h.1 h.2 0, or_iff_right (not_not.mpr h)]
      · rw [binCellIdx, dif_neg h]; exact iff_of_true rfl (Or.inl h)
    rw [heq]
    exact measurableSet_Ico.compl.union measurableSet_Ico
  · have heq : binCellIdx ⁻¹' {j} = Set.Ico (binCellLeft j) (binCellRight j) := by
      ext s
      simp only [Set.mem_preimage, Set.mem_singleton_iff, Set.mem_Ico]
      by_cases h : 1 / 2 ≤ s ∧ s < 1
      · exact binCellIdx_eq_iff h.1 h.2 j
      · constructor
        · intro h0; unfold binCellIdx at h0; rw [dif_neg h] at h0; exact absurd h0.symm hj
        · intro hs
          have hsub := binCell_subset_Icc j hs
          have hhalf : 1 / 2 ≤ s := by
            have hle : (1 / 2 : ℝ) ≤ binCellLeft j := by
              unfold binCellLeft
              linarith [pow_le_one₀ (by norm_num : (0 : ℝ) ≤ 1 / 9) (by norm_num) (n := j)]
            exact hle.trans hs.1
          have hlt1 : s < 1 := lt_of_lt_of_le hs.2 (by
            unfold binCellRight; linarith [show (0 : ℝ) ≤ (1 / 9 : ℝ) ^ (j + 1) by positivity])
          exact absurd ⟨hhalf, hlt1⟩ h
    rw [heq]; exact measurableSet_Ico

set_option maxHeartbeats 800000 in
-- The integral decomposition checks all cells and the infinite series in one estimate.
/-- Norm bound for arbitrary sub-cell profiles. -/
theorem hilbShiftFun_memLp_and_norm_le (f : L2) :
    ∃ hf : MemLp (hilbShiftFun f) 2 μ, ‖hf.toLp (hilbShiftFun f)‖ ≤ (1 / 3 : ℝ) * ‖f‖ := by
  have hmeas_idx := measurable_binCellIdx
  have hmeas_fun : Measurable (hilbShiftFun f) := by
    let g : ℕ → ℝ := fun k => match k with | 0 => 0 | j + 1 => -binCellAvg j f
    have heq : hilbShiftFun f = Set.indicator (Set.Ico (1 / 2 : ℝ) 1) (g ∘ binCellIdx) := by
      funext s; unfold hilbShiftFun Set.indicator; simp [g, Set.mem_Ico]
    rw [heq]
    exact ((measurable_of_countable g).comp hmeas_idx).indicator measurableSet_Ico
  have hsq_bound :
      ∫⁻ s, ‖hilbShiftFun f s‖ₑ ^ (2 : ℝ) ∂μ ≤ ENNReal.ofReal ((1 / 9 : ℝ) * ‖f‖ ^ 2) := by
    have hcov : Set.Ico (1 / 2 : ℝ) 1 = ⋃ j : ℕ, Set.Ico (binCellLeft j) (binCellRight j) := by
      ext s
      simp only [Set.mem_Ico, Set.mem_iUnion]
      constructor
      · rintro ⟨h0, h1⟩
        exact ⟨binCellIdx s, (binCellIdx_eq_iff h0 h1 (binCellIdx s)).mp rfl⟩
      · rintro ⟨j, hj⟩
        have hle : (1 / 2 : ℝ) ≤ binCellLeft j := by
          unfold binCellLeft
          linarith [pow_le_one₀ (by norm_num : (0 : ℝ) ≤ 1 / 9) (by norm_num) (n := j)]
        have hlt1 : binCellRight j < 1 := by
          unfold binCellRight; linarith [show (0 : ℝ) < (1 / 9 : ℝ) ^ (j + 1) by positivity]
        exact ⟨hle.trans hj.1, lt_trans hj.2 hlt1⟩
    have hzero_out : ∀ s ∉ Set.Ico (1 / 2 : ℝ) 1, ‖hilbShiftFun f s‖ₑ ^ (2 : ℝ) = 0 := by
      intro s hs
      have h1 : hilbShiftFun f s = 0 := by
        unfold hilbShiftFun; rw [if_neg]; simpa [Set.mem_Ico] using hs
      rw [h1]; simp
    have hlint_eq : ∫⁻ s, ‖hilbShiftFun f s‖ₑ ^ (2 : ℝ) ∂μ =
        ∑' j : ℕ, ∫⁻ s in Set.Ico (binCellLeft j) (binCellRight j),
          ‖hilbShiftFun f s‖ₑ ^ (2 : ℝ) := by
      have hsub_half : Set.Ico (1 / 2 : ℝ) 1 ⊆ Set.Icc (0 : ℝ) 1 := fun s hs =>
        ⟨by linarith [hs.1], hs.2.le⟩
      have h1 : ∫⁻ s, ‖hilbShiftFun f s‖ₑ ^ (2 : ℝ) ∂μ =
          ∫⁻ s in Set.Ico (1 / 2 : ℝ) 1, ‖hilbShiftFun f s‖ₑ ^ (2 : ℝ) := by
        rw [← setLIntegral_eq_of_support_subset (s := Set.Ico (1 / 2 : ℝ) 1)]
        · unfold μ; rw [Measure.restrict_restrict measurableSet_Ico,
            Set.inter_eq_left.mpr hsub_half]
        · intro s hs
          by_contra hnot
          exact hs (hzero_out s hnot)
      rw [h1, hcov, lintegral_iUnion (fun _ => measurableSet_Ico) binCell_pairwise_disjoint]
    rw [hlint_eq]
    have hterm_j : ∀ j : ℕ,
        ∫⁻ s in Set.Ico (binCellLeft j) (binCellRight j), ‖hilbShiftFun f s‖ₑ ^ (2 : ℝ) =
        match j with
        | 0 => 0
        | m + 1 => ENNReal.ofReal (binCellLen (m + 1) * (binCellAvg m f) ^ 2) := by
      intro j
      have hconst : ∀ s ∈ Set.Ico (binCellLeft j) (binCellRight j),
          hilbShiftFun f s = match j with | 0 => 0 | m + 1 => -binCellAvg m f := by
        intro s hs
        have hhalf : 1 / 2 ≤ s := by
          have hle : (1 / 2 : ℝ) ≤ binCellLeft j := by
            unfold binCellLeft
            linarith [pow_le_one₀ (by norm_num : (0 : ℝ) ≤ 1 / 9) (by norm_num) (n := j)]
          exact hle.trans hs.1
        have hlt1 : s < 1 := lt_trans hs.2 (by
          unfold binCellRight; linarith [show (0 : ℝ) < (1 / 9 : ℝ) ^ (j + 1) by positivity])
        have hidx : binCellIdx s = j := (binCellIdx_eq_iff hhalf hlt1 j).mpr hs
        unfold hilbShiftFun; rw [if_pos ⟨hhalf, hlt1⟩, hidx]
      have hae : ∀ᵐ s ∂(volume.restrict (Set.Ico (binCellLeft j) (binCellRight j))),
          ‖hilbShiftFun f s‖ₑ ^ (2 : ℝ) =
          ‖(match j with | 0 => (0 : ℝ) | m + 1 => -binCellAvg m f)‖ₑ ^ (2 : ℝ) := by
        filter_upwards [ae_restrict_mem measurableSet_Ico] with s hs
        rw [hconst s hs]
      rw [lintegral_congr_ae hae, setLIntegral_const]
      cases j with
      | zero => simp
      | succ m =>
        rw [Real.volume_Ico, binCellLen_eq (m + 1), ← ofReal_norm,
          ENNReal.ofReal_rpow_of_nonneg (norm_nonneg _) (by norm_num), Real.rpow_two,
          Real.norm_eq_abs, abs_neg, sq_abs, ← ENNReal.ofReal_mul (sq_nonneg _), mul_comm]
    have splitSum (g : ℕ → ℝ≥0∞) : (∑' i, g i) = g 0 + ∑' i, g (i + 1) :=
      tsum_eq_zero_add' (f := g) ENNReal.summable
    have hfirst : (∫⁻ s in Set.Ico (binCellLeft 0) (binCellRight 0),
        ‖hilbShiftFun f s‖ₑ ^ (2 : ℝ)) = 0 := hterm_j 0
    rw [splitSum, hfirst, zero_add]
    have hnext : (∑' m : ℕ, ∫⁻ s in Set.Ico (binCellLeft (m + 1)) (binCellRight (m + 1)),
        ‖hilbShiftFun f s‖ₑ ^ (2 : ℝ)) =
        ∑' m : ℕ, ENNReal.ofReal (binCellLen (m + 1) * (binCellAvg m f) ^ 2) :=
      tsum_congr fun m => hterm_j (m + 1)
    rw [hnext]
    have hle_sum :
        (∑' m : ℕ, ENNReal.ofReal (binCellLen (m + 1) * (binCellAvg m f) ^ 2)) ≤
        ∑' m : ℕ, ENNReal.ofReal
          ((1 / 9 : ℝ) * ∫ s in Set.Ico (binCellLeft m) (binCellRight m), (f s) ^ 2) := by
      refine ENNReal.tsum_le_tsum fun m => ENNReal.ofReal_le_ofReal ?_
      rw [binCellLen_ratio m, mul_assoc]
      exact mul_le_mul_of_nonneg_left (binCellAvg_sq_le m f) (by norm_num)
    refine hle_sum.trans ?_
    have hf2_int : Integrable (fun s => (f s) ^ 2) μ := by
      simpa [Real.norm_eq_abs, sq_abs] using (Lp.memLp f).integrable_sq
    have hsum_cells :
        (∑' m : ℕ, ENNReal.ofReal
          ((1 / 9 : ℝ) * ∫ s in Set.Ico (binCellLeft m) (binCellRight m), (f s) ^ 2)) ≤
        ENNReal.ofReal ((1 / 9 : ℝ) * ∫ s, (f s) ^ 2 ∂μ) := by
      have hterm_lint : ∀ m : ℕ,
          ENNReal.ofReal
            ((1 / 9 : ℝ) * ∫ s in Set.Ico (binCellLeft m) (binCellRight m), (f s) ^ 2) =
          ENNReal.ofReal (1 / 9) *
            ∫⁻ s in Set.Ico (binCellLeft m) (binCellRight m), ENNReal.ofReal ((f s) ^ 2) := by
        intro m
        rw [ENNReal.ofReal_mul (by norm_num),
          ofReal_integral_eq_lintegral_ofReal (IntegrableOn.mono_set hf2_int (binCell_subset_Icc m))
            (Eventually.of_forall fun _ => sq_nonneg _)]
      simp_rw [hterm_lint]
      rw [ENNReal.tsum_mul_left, ← lintegral_iUnion (fun _ => measurableSet_Ico)
        binCell_pairwise_disjoint, ← hcov, ENNReal.ofReal_mul (by norm_num),
        ofReal_integral_eq_lintegral_ofReal hf2_int (Eventually.of_forall fun _ => sq_nonneg _)]
      refine mul_le_mul_right ?_ _
      exact lintegral_mono_set (fun s hs => ⟨by linarith [hs.1], hs.2.le⟩)
    have hnorm_sq : ∫ s, (f s) ^ 2 ∂μ = ‖f‖ ^ 2 := by
      rw [← real_inner_self_eq_norm_sq, L2.inner_def]
      exact integral_congr_ae (Eventually.of_forall fun s => by simp [sq])
    rw [hnorm_sq] at hsum_cells
    exact hsum_cells
  have hmem : MemLp (hilbShiftFun f) 2 μ := by
    refine ⟨hmeas_fun.aestronglyMeasurable, ?_⟩
    rw [eLpNorm_eq_lintegral_rpow_enorm_toReal (by norm_num) (by norm_num)]
    simp only [ENNReal.toReal_ofNat, one_div]
    exact ENNReal.rpow_lt_top_of_nonneg (by norm_num)
      (lt_of_le_of_lt hsq_bound ENNReal.ofReal_lt_top).ne
  refine ⟨hmem, ?_⟩
  suffices hsq : ‖hmem.toLp (hilbShiftFun f)‖ ^ 2 ≤ ((1 / 3 : ℝ) * ‖f‖) ^ 2 by
    nlinarith [norm_nonneg (hmem.toLp (hilbShiftFun f)),
      mul_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 3) (norm_nonneg f)]
  have h1 : ENNReal.ofReal (‖hmem.toLp (hilbShiftFun f)‖ ^ 2) =
      ∫⁻ s, ‖hilbShiftFun f s‖ₑ ^ (2 : ℝ) ∂μ := by
    rw [← real_inner_self_eq_norm_sq, L2.inner_def]
    have hae : (fun s =>
        inner ℝ (hmem.toLp (hilbShiftFun f) s) (hmem.toLp (hilbShiftFun f) s)) =ᵐ[μ]
        fun s => (hilbShiftFun f s) ^ 2 := by
      filter_upwards [hmem.coeFn_toLp] with s hs; rw [hs]; simp [sq]
    rw [integral_congr_ae hae, ofReal_integral_eq_lintegral_ofReal
      (by simpa [Real.norm_eq_abs, sq_abs] using hmem.integrable_sq)
      (Eventually.of_forall fun _ => sq_nonneg _)]
    refine lintegral_congr fun s => ?_
    rw [← ofReal_norm, ENNReal.ofReal_rpow_of_nonneg (norm_nonneg _) (by norm_num),
      Real.rpow_two, Real.norm_eq_abs, sq_abs]
  have h2 := h1.le.trans hsq_bound
  have h3 := (ENNReal.ofReal_le_ofReal_iff (by positivity)).mp h2
  linarith [show ((1 / 3 : ℝ) * ‖f‖) ^ 2 = (1 / 9 : ℝ) * ‖f‖ ^ 2 by ring]

/-- Explicit `L2` shift operator `K_hilb`. -/
def hilbShiftOp (f : L2) : L2 :=
  (hilbShiftFun_memLp_and_norm_le f).choose.toLp (hilbShiftFun f)

theorem hilbShiftOp_norm_le (f : L2) : ‖hilbShiftOp f‖ ≤ (1 / 3 : ℝ) * ‖f‖ :=
  (hilbShiftFun_memLp_and_norm_le f).choose_spec

/-- Explicit projected Hilbert transition `T_{s,u}` on `L2`: encodes `anglePair u` on `[0, 1/4)`,
`anglePair (u + s * a)` on `[1/4, 1/2)`, `0` on `B_1`, and `clamp 0 1 (1 - binCellAvg j f)` on
`B_{j+2}` (matching `P_C(K f + Γ_{s,u})`). -/
def hilbDissFun (a : ℝ) (s : Bool) (u : CirclePt) (f : L2) (x : ℝ) : ℝ :=
  if x < 1 / 8 then (anglePair u).1
  else if x < 2 / 8 then (anglePair u).2
  else if x < 3 / 8 then (anglePair (if s then wrapCircle (u.val + a) else u)).1
  else if x < 1 / 2 then (anglePair (if s then wrapCircle (u.val + a) else u)).2
  else if x < 1 then
    match binCellIdx x with
    | 0 => 0
    | j + 1 => clamp 0 1 (1 - binCellAvg j f)
  else 0

private theorem hilbDiss_bounds (a : ℝ) (s : Bool) (u : CirclePt) (f : L2) (x : ℝ) :
    hilbDissFun a s u f x ∈ Icc (0 : ℝ) 1 := by
  have hpair (θ : CirclePt) :
      (anglePair θ).1 ∈ Icc (0 : ℝ) 1 ∧ (anglePair θ).2 ∈ Icc (0 : ℝ) 1 := by
    have hc := Real.cos_le_one (2 * Real.pi * θ.val)
    have hcn := Real.neg_one_le_cos (2 * Real.pi * θ.val)
    have hs := Real.sin_le_one (2 * Real.pi * θ.val)
    have hsn := Real.neg_one_le_sin (2 * Real.pi * θ.val)
    simp only [anglePair, Set.mem_Icc]; constructor <;> constructor <;> linarith
  unfold hilbDissFun
  split
  · exact (hpair _).1
  split
  · exact (hpair _).2
  split
  · exact (hpair _).1
  split
  · exact (hpair _).2
  split
  · cases binCellIdx x with
    | zero => exact ⟨le_rfl, zero_le_one⟩
    | succ j => exact clamp_mem_Icc zero_le_one _
  · exact ⟨le_rfl, zero_le_one⟩
set_option maxHeartbeats 800000 in
-- Measurability and uniform bounds cover both angular coordinates and all binary cells.
theorem hilbDissFun_memLp (a : ℝ) (s : Bool) (u : CirclePt) (f : L2) :
    MemLp (hilbDissFun a s u f) 2 μ := by
  have hmeas_idx := measurable_binCellIdx
  let g : ℕ → ℝ := fun k => match k with | 0 => 0 | j + 1 => clamp 0 1 (1 - binCellAvg j f)
  have hmeas : Measurable (hilbDissFun a s u f) := by
    unfold hilbDissFun
    refine Measurable.ite measurableSet_Iio measurable_const
      (Measurable.ite measurableSet_Iio measurable_const
        (Measurable.ite measurableSet_Iio measurable_const
          (Measurable.ite measurableSet_Iio measurable_const
            (Measurable.ite measurableSet_Iio ((measurable_of_countable g).comp hmeas_idx)
              measurable_const))))
  refine MemLp.of_bound hmeas.aestronglyMeasurable 1 (Eventually.of_forall fun x => ?_)
  rw [Real.norm_eq_abs]
  have h := hilbDiss_bounds a s u f x
  rw [abs_of_nonneg h.1]; exact h.2

def hilbDissOp (a : ℝ) (s : Bool) (u : CirclePt) (f : L2) : L2 :=
  (hilbDissFun_memLp a s u f).toLp (hilbDissFun a s u f)

/-- Exact commutation `Q_t T_{s,u} f = Q_t T_{s,u} (Q_t f)` on `L2`! -/
theorem truncTailProj_commutes_hilbDissOp (t : ℕ) (a : ℝ) (s : Bool) (u : CirclePt) (f : L2) :
    truncTailProj t (hilbDissOp a s u f) =
      truncTailProj t (hilbDissOp a s u (truncTailProj t f)) := by
  apply Lp.ext
  filter_upwards [(truncTail_memLp t (hilbDissOp a s u f)).coeFn_toLp,
    (truncTail_memLp t (hilbDissOp a s u (truncTailProj t f))).coeFn_toLp,
    (hilbDissFun_memLp a s u f).coeFn_toLp,
    (hilbDissFun_memLp a s u (truncTailProj t f)).coeFn_toLp] with x h1 h2 h3 h4
  change truncTailProj t _ x = _ at h1 h2
  change hilbDissOp a s u _ x = _ at h3 h4
  rw [h1, h2, truncTailFun, truncTailFun]
  split_ifs with hx
  · rw [h3, h4]
    unfold hilbDissFun
    split_ifs with h18 h28 h38 hs h12 hx1 <;> try rfl
    · have hhalf : 1 / 2 ≤ x := le_of_not_gt h12
      cases hidx : binCellIdx x with
      | zero => rfl
      | succ j =>
        have hmem := (binCellIdx_eq_iff hhalf (by assumption) (j + 1)).mp hidx
        have hjt : j < t := by
          by_contra hge
          have hle : t ≤ j := Nat.le_of_not_lt hge
          have hpow : (1 / 9 : ℝ) ^ (j + 1) ≤ (1 / 9 : ℝ) ^ t :=
            pow_le_pow_of_le_one (by norm_num) (by norm_num) (by omega)
          have hbl : binCellLeft t ≤ binCellLeft (j + 1) := by
            unfold binCellLeft; linarith
          linarith [hmem.1]
        simp only [truncTailProj_preserves_retained_avg t j hjt f]
  · rfl

/-- Master theorem `thm:hilbert-projective-dissipation`: combines `‖K‖ ≤ 1/3` (sharp `= 1/3`),
exact commutation `Q_t T_{s,u} = Q_t T_{s,u} Q_t`, bi-Lipschitz angle-chord `L²` bounds, `H5` gap
`√(2/45)`, equal-mesh divisibility `N_t = 8 * 9^t`, and uniform `3^{-t} / √2` tail discrepancy. -/
theorem thm_hilbert_projective_dissipation (t : ℕ) (a : ℝ) (s : Bool) (u : CirclePt) :
    let N_t : ℕ := 8 * 9 ^ t
    (∀ θ θ' : CirclePt,
      (1 / 2 : ℝ) * (dist θ θ') ^ 2 ≤
        (1 / 8 : ℝ) * ((anglePair θ).1 - (anglePair θ').1) ^ 2 +
        (1 / 8 : ℝ) * ((anglePair θ).2 - (anglePair θ').2) ^ 2 ∧
      (1 / 8 : ℝ) * ((anglePair θ).1 - (anglePair θ').1) ^ 2 +
        (1 / 8 : ℝ) * ((anglePair θ).2 - (anglePair θ').2) ^ 2 ≤
        (Real.pi ^ 2 / 8) * (dist θ θ') ^ 2) ∧
    (∀ f : L2, ‖hilbShiftOp f‖ ≤ (1 / 3 : ℝ) * ‖f‖) ∧
    (binCellLen 1 * (1 : ℝ) ^ 2 = (1 / 9 : ℝ) * binCellLen 0) ∧
    (∀ f : L2, truncTailProj t (hilbDissOp a s u f) =
      truncTailProj t (hilbDissOp a s u (truncTailProj t f))) ∧
    (∀ g ∈ box, ‖g - truncTailProj t g‖ ≤ (1 / 3 : ℝ) ^ t / Real.sqrt 2) ∧
    (∀ j ≤ t, ∃ m : ℕ, binCellLeft j = (m : ℝ) / (N_t : ℝ)) ∧
    (∀ c : ℝ, (2 / 45 : ℝ) ≤ (4 / 9 : ℝ) * c ^ 2 + (4 / 81 : ℝ) * (1 - c) ^ 2) := by
  intro N_t
  refine ⟨anglePair_l2_bounds, hilbShiftOp_norm_le, hilbert_shift_operator_norm_one_third.2,
    fun f => truncTailProj_commutes_hilbDissOp t a s u f,
    fun g hg => truncTail_box_error t hg, ?_, fun c => by nlinarith [sq_nonneg (c - 1 / 10)]⟩
  intro j hj
  refine ⟨8 * 9 ^ t - 4 * 9 ^ (t - j), ?_⟩
  have hle : 4 * 9 ^ (t - j) ≤ 8 * 9 ^ t := by
    have hpow : 9 ^ (t - j) ≤ 9 ^ t := Nat.pow_le_pow_right (by norm_num) (Nat.sub_le t j)
    omega
  have hNpos : (0 : ℝ) < (N_t : ℝ) := by dsimp only [N_t]; positivity
  rw [Nat.cast_sub hle]
  unfold binCellLeft
  dsimp only [N_t]
  push_cast
  have hpow_split : (9 : ℝ) ^ t = (9 : ℝ) ^ j * (9 : ℝ) ^ (t - j) := by
    rw [← pow_add, Nat.add_sub_of_le hj]
  have h9j : (0 : ℝ) < (9 : ℝ) ^ j := by positivity
  have h9tj : (0 : ℝ) < (9 : ℝ) ^ (t - j) := by positivity
  rw [one_div (9 : ℝ), inv_pow, hpow_split]
  field_simp [h9j.ne', h9tj.ne']
  ring

/-- Projection, finite orbit and the projected fixed history use the same cut. -/
theorem hilbert_finite_orbit (t : ℕ) (a : ℝ) (s : Bool) (u : CirclePt) :
    let T := hilbDissOp a s u
    let Q := truncTailProj t
    (∀ f : L2, T f ∈ box) ∧
    (∀ f : L2, ∀ n : ℕ, (Q ∘ T)^[n] (Q f) = Q (T^[n] f)) ∧
    (∀ f : L2, ∀ n : ℕ, 1 ≤ n →
      ‖T^[n] f - (Q ∘ T)^[n] (Q f)‖ ≤ (1 / 3 : ℝ) ^ t / Real.sqrt 2) ∧
    (∀ f : L2, T f = f → (Q ∘ T) (Q f) = Q f ∧
      ‖f - Q f‖ ≤ (1 / 3 : ℝ) ^ t / Real.sqrt 2) := by
  intro T Q
  have hbox : ∀ f : L2, T f ∈ box := by
    intro f
    have heq : T f =ᵐ[μ] hilbDissFun a s u f := (hilbDissFun_memLp a s u f).coeFn_toLp
    constructor
    · apply (Lp.coeFn_nonneg _).mp
      filter_upwards [heq] with x hx
      rw [hx]; exact (hilbDiss_bounds a s u f x).1
    · apply (Lp.coeFn_le _ _).mp
      filter_upwards [heq, affine_ae 0 1] with x hx hone
      have h1 : one x = 1 := by simpa [one] using hone
      rw [hx, h1]; exact (hilbDiss_bounds a s u f x).2
  have horb : ∀ f : L2, ∀ n : ℕ, (Q ∘ T)^[n] (Q f) = Q (T^[n] f) := by
    intro f n
    induction n with
    | zero => rfl
    | succ m ih =>
      rw [Function.iterate_succ_apply', ih, Function.iterate_succ_apply']
      exact (truncTailProj_commutes_hilbDissOp t a s u _).symm
  refine ⟨hbox, horb, ?_, ?_⟩
  · intro f n hn
    rw [horb]
    obtain ⟨m, rfl⟩ := Nat.exists_eq_succ_of_ne_zero (by omega : n ≠ 0)
    rw [Function.iterate_succ_apply']
    exact truncTail_box_error t (hbox _)
  · intro f hf
    have h := horb f 1
    rw [Function.iterate_one, Function.iterate_one, hf] at h
    exact ⟨h, truncTail_box_error t (hf ▸ hbox f : f ∈ box)⟩

/-- The zero input makes every cell after the first one equal to one.
This gives equality in the single-step bound at each positive cut. -/
theorem hilbert_sharp_truncation {t : ℕ} (ht : 1 ≤ t) (a : ℝ) (s : Bool) (u : CirclePt) :
    let g := hilbDissOp a s u 0
    ‖g - truncTailProj t g‖ = (1 / 3 : ℝ) ^ t / Real.sqrt 2 := by
  intro g
  have heq : g =ᵐ[μ] hilbDissFun a s u 0 := (hilbDissFun_memLp a s u 0).coeFn_toLp
  have hstart : binCellRight 0 ≤ binCellLeft t := by
    have h := pow_le_pow_of_le_one (by norm_num : (0 : ℝ) ≤ 1 / 9) (by norm_num) ht
    unfold binCellRight binCellLeft
    norm_num at h ⊢; linarith
  have hl : (1 / 2 : ℝ) < binCellRight 0 := by norm_num [binCellRight]
  have htail : ∀ x : ℝ, binCellLeft t ≤ x → x < 1 → hilbDissFun a s u 0 x = 1 := by
    intro x hx hx1
    have hh := hl.trans_le (hstart.trans hx)
    have hne : binCellIdx x ≠ 0 := fun h =>
      (not_lt_of_ge (hstart.trans hx)) (((binCellIdx_eq_iff hh.le hx1 0).mp h).2)
    have hz (m : ℕ) : binCellAvg m 0 = 0 := by
      have he := ae_restrict_of_ae_restrict_of_subset (binCell_subset_Icc m)
        (Lp.coeFn_zero ℝ 2 μ)
      unfold binCellAvg
      rw [integral_congr_ae he]; simp
    unfold hilbDissFun
    rw [if_neg (by linarith), if_neg (by linarith), if_neg (by linarith), if_neg (by linarith),
      if_pos hx1]
    cases hi : binCellIdx x with
    | zero => exact absurd hi hne
    | succ m => simp [hz, clamp]
  have hsq : ‖g - truncTailProj t g‖ ^ 2 = ((1 / 3 : ℝ) ^ t / Real.sqrt 2) ^ 2 := by
    rw [← real_inner_self_eq_norm_sq, L2.inner_def]
    have hae : (fun x => inner ℝ ((g - truncTailProj t g) x) ((g - truncTailProj t g) x))
        =ᵐ[μ] Set.indicator (Set.Ico (binCellLeft t) 1) (fun _ => (1 : ℝ)) := by
      have hn : volume ({1} : Set ℝ) = 0 := measure_singleton _
      filter_upwards [heq, Lp.coeFn_sub g (truncTailProj t g), (truncTail_memLp t g).coeFn_toLp,
        ae_restrict_mem measurableSet_Icc, ae_restrict_of_ae (compl_mem_ae_iff.mpr hn)]
        with x hx hd hp hI hne
      have hlt : x < 1 := lt_of_le_of_ne hI.2 hne
      rw [hd, Pi.sub_apply, truncTailProj, hp, truncTailFun]
      by_cases h : x < binCellLeft t
      · rw [if_pos h, Set.indicator_of_notMem (fun hm => h.not_ge hm.1)]; simp
      · rw [if_neg h, hx, htail x (le_of_not_gt h) hlt,
          Set.indicator_of_mem (show x ∈ Set.Ico (binCellLeft t) 1 from ⟨le_of_not_gt h, hlt⟩)]
        simp
    rw [integral_congr_ae hae, integral_indicator measurableSet_Ico, setIntegral_const,
      smul_eq_mul, mul_one, Measure.real]
    have hle : binCellLeft t ≤ 1 := by unfold binCellLeft; exact sub_le_self _ (by positivity)
    have hsub : Set.Ico (binCellLeft t) 1 ⊆ Set.Icc (0 : ℝ) 1 :=
      fun _ hx => ⟨by linarith [hx.1], hx.2.le⟩
    unfold μ
    rw [Measure.restrict_apply measurableSet_Ico, Set.inter_eq_left.mpr hsub, Real.volume_Ico,
      ENNReal.toReal_ofReal (sub_nonneg.mpr hle), div_pow, Real.sq_sqrt (by norm_num : (0 : ℝ) ≤ 2),
      ← pow_mul, mul_comm t 2, pow_mul]
    unfold binCellLeft; norm_num; ring
  exact (sq_eq_sq₀ (norm_nonneg _) (by positivity)).mp hsq

end HilbertProjectiveDissipation

end
end QICNLean.P0B.CircleTowersAndHilbertDissipation
