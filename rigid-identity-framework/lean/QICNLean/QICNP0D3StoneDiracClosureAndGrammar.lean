import QICNLean.QICNP0B1WeightedHistoryAndTopology
import QICNLean.QICNP0B3WedgeMetricSectorAndResistanceFamily
import QICNLean.QICNPaperVPredicates
import QICNLean.QICNInverseLimitTopology
import QICNLean.QICNWeightedSupMetric
import Mathlib.Topology.MetricSpace.HausdorffDistance
import Mathlib.Order.ConditionallyCompleteLattice.Basic
import Mathlib.Algebra.BigOperators.Ring.Finset
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.NormNum
import Mathlib.Tactic.Ring
import Mathlib.Tactic.Positivity
import Mathlib.Tactic.FieldSimp

-- Mathlib requires its own license text. The QICN framework uses the MIT license.
set_option linter.style.header false in
/-!
Copyright (c) 2026 QICN-FRAMEWORK. All rights reserved.

# P0-D 3: Stone & Law Limits, Dirac Embedding, Canonical Closure & Grammar Transport

Covers 4 P0 targets (1 P0-C + 3 P0-D, 0 new Mathlib imports, within the 94 cached imports):
1. `paper1:theorem:thm-stone-classification` (point limit Stone/metrizable/clopen basis;
   law limit compact/metrizable/convex/path-connected and non-Stone when nontrivial)
2. `paper1:corollary:cor-obs-morphism` (Dirac homeomorphic embedding onto a closed subspace)
3. `paper1:lem-canonical-closure` (composition of audited sector transports & readouts)
4. `basecore:proposition:prop-grammar-transport-prediction` (exact bidirectional `SatisfiesCop`
   transport across P1--P6 + approximate certified-radius ball persistence)

external_support_certified=false, external_holdout_used=false, human_review_signed=false
-/

namespace QICNLean.P0D.StoneDiracClosureAndGrammar

open QICNLean.WeightedSupMetric QICNLean.WeightedSupCompleteness QICNLean.M5ExactMatchBridge
open QICNLean.P0B.WeightedHistoryAndTopology QICNLean.P0B.WedgeAndSectorResistance
open QICNLean.PaperVPredicates
open Filter Set Finset
open scoped Topology ENNReal BigOperators NNReal

noncomputable section
universe u v

/-! ## Section 1: Targets `paper1:thm-stone-classification` & `paper1:cor-obs-morphism` -/

section StoneAndDirac

/-- Discrete `{0, 1}` metric wrapper on a finite discrete stage type avoiding instance clashes. -/
@[ext]
structure DiscreteFinStage (α : Type u) where
  val : α

def discreteFinDist {α : Type u} [DecidableEq α] (a b : DiscreteFinStage α) : ℝ :=
  if a.val = b.val then 0 else 1

instance discreteFinMetricSpace {α : Type u} [DecidableEq α] :
    MetricSpace (DiscreteFinStage α) where
  dist := discreteFinDist
  dist_self a := by simp [discreteFinDist]
  dist_comm a b := by
    unfold discreteFinDist
    by_cases h : a.val = b.val
    · simp [h]
    · have h' : b.val ≠ a.val := Ne.symm h; simp [h, h']
  dist_triangle a b c := by
    unfold discreteFinDist
    split_ifs <;> simp_all
  eq_of_dist_eq_zero {a b} h := by
    by_contra hne
    have hnv : a.val ≠ b.val := fun hv => hne (DiscreteFinStage.ext hv)
    simp [discreteFinDist, hnv] at h

/-- Open ball of radius `1/2` in `DiscreteFinStage α` is the singleton `{a}`. -/
theorem discreteFinStage_ball_half {α : Type u} [DecidableEq α] (a : DiscreteFinStage α) :
    Metric.ball a (1 / 2 : ℝ) = {a} := by
  ext b
  simp only [Metric.mem_ball, Set.mem_singleton_iff]
  constructor
  · intro hlt
    by_contra hne
    have hnv : b.val ≠ a.val := fun hv => hne (DiscreteFinStage.ext hv)
    change discreteFinDist b a < 1 / 2 at hlt
    simp [discreteFinDist, hnv] at hlt
    linarith
  · rintro rfl
    rw [dist_self]
    norm_num

/-- The `{0, 1}` metric on `DiscreteFinStage α` induces the discrete topology. -/
theorem discreteFinStage_discreteTopology (α : Type u) [DecidableEq α] :
    DiscreteTopology (DiscreteFinStage α) := by
  rw [discreteTopology_iff_isOpen_singleton]
  intro a
  rw [← discreteFinStage_ball_half a]
  exact Metric.isOpen_ball

/-- Homeomorphism between a discrete space `α` and its `{0, 1}` metric wrapper. -/
def discreteFinHomeomorph (α : Type u) [DecidableEq α] [TopologicalSpace α] [DiscreteTopology α] :
    α ≃ₜ DiscreteFinStage α where
  toFun := DiscreteFinStage.mk
  invFun := DiscreteFinStage.val
  left_inv _ := rfl
  right_inv _ := rfl
  continuous_toFun := continuous_of_discreteTopology
  continuous_invFun := by
    haveI : DiscreteTopology (DiscreteFinStage α) := discreteFinStage_discreteTopology α
    exact continuous_of_discreteTopology

/-- Finite probability simplex `Prob(α) = {μ : α → ℝ | ∀ a, 0 ≤ μ a ∧ ∑ a, μ a = 1}`
carrying the subspace metric inherited from `α → ℝ`. -/
abbrev ProbSimplex (α : Type u) [Fintype α] :=
  {μ : α → ℝ // (∀ a, 0 ≤ μ a) ∧ ∑ a : α, μ a = 1}

theorem probSimplex_val_le_one {α : Type u} [Fintype α] (μ : ProbSimplex α) (a : α) :
    μ.val a ≤ 1 := by
  have h1 : μ.val a ≤ ∑ b : α, μ.val b :=
    Finset.single_le_sum (fun b _ => μ.property.1 b) (Finset.mem_univ a)
  linarith [μ.property.2]

theorem probSimplex_dist_le_one {α : Type u} [Fintype α] (μ ν : ProbSimplex α) :
    dist μ ν ≤ 1 := by
  change dist μ.val ν.val ≤ 1
  rw [dist_pi_le_iff zero_le_one]
  intro a
  rw [Real.dist_eq, abs_le]
  have hμ0 := μ.property.1 a
  have hμ1 := probSimplex_val_le_one μ a
  have hν0 := ν.property.1 a
  have hν1 := probSimplex_val_le_one ν a
  exact ⟨by linarith, by linarith⟩

theorem probSimplex_isCompact (α : Type u) [Fintype α] :
    IsCompact {μ : α → ℝ | (∀ a, 0 ≤ μ a) ∧ ∑ a : α, μ a = 1} := by
  have hsub : {μ : α → ℝ | (∀ a, 0 ≤ μ a) ∧ ∑ a : α, μ a = 1} ⊆
      Set.univ.pi (fun _ : α => Set.Icc (0 : ℝ) 1) := by
    intro μ hμ a _
    exact ⟨hμ.1 a, probSimplex_val_le_one ⟨μ, hμ⟩ a⟩
  have hcl : IsClosed {μ : α → ℝ | (∀ a, 0 ≤ μ a) ∧ ∑ a : α, μ a = 1} := by
    have heq : {μ : α → ℝ | (∀ a, 0 ≤ μ a) ∧ ∑ a : α, μ a = 1} =
        (⋂ a : α, {μ : α → ℝ | 0 ≤ μ a}) ∩ {μ : α → ℝ | ∑ a : α, μ a = 1} := by
      ext μ; simp
    rw [heq]
    refine (isClosed_iInter fun a => isClosed_le continuous_const (continuous_apply a)).inter ?_
    exact isClosed_eq (continuous_finsetSum _ fun a _ => continuous_apply a) continuous_const
  exact (isCompact_univ_pi fun _ => isCompact_Icc).of_isClosed_subset hcl hsub

instance probSimplexCompactSpace (α : Type u) [Fintype α] : CompactSpace (ProbSimplex α) :=
  isCompact_iff_compactSpace.mp (probSimplex_isCompact α)

/-- Pushforward bonding map `f_* : Prob(α) → Prob(β)`. -/
def pushforwardBond {α β : Type u} [Fintype α] [Fintype β] [DecidableEq β]
    (f : α → β) (μ : ProbSimplex α) : ProbSimplex β :=
  ⟨fun b => ∑ a : α, if f a = b then μ.val a else 0,
   ⟨fun b => Finset.sum_nonneg fun a _ => by split_ifs <;> [exact μ.property.1 a; exact le_rfl],
    by
      rw [Finset.sum_comm]
      have hinner : ∀ a : α, (∑ b : β, if f a = b then μ.val a else 0) = μ.val a := fun a => by
        rw [Finset.sum_eq_single (f a)]
        · simp
        · intro b _ hne; simp [Ne.symm hne]
        · intro hnot; exact absurd (Finset.mem_univ (f a)) hnot
      simp only [hinner]
      exact μ.property.2⟩⟩

theorem pushforwardBond_continuous {α β : Type u} [Fintype α] [Fintype β] [DecidableEq β]
    (f : α → β) : Continuous (pushforwardBond f) := by
  refine (continuous_pi fun b => continuous_finsetSum _ fun a _ => ?_).subtype_mk _
  by_cases h : f a = b
  · simp only [h, ↓reduceIte]
    exact (continuous_apply a).comp continuous_subtype_val
  · simp only [h, ↓reduceIte]
    exact continuous_const

/-- Dirac point mass `δ_x ∈ Prob(α)`. -/
def diracSimplex {α : Type u} [Fintype α] [DecidableEq α] (x : α) : ProbSimplex α :=
  ⟨fun a => if a = x then 1 else 0,
   ⟨fun a => by dsimp only; split_ifs <;> norm_num,
    by
      rw [Finset.sum_eq_single x]
      · simp
      · intro a _ hne; simp [hne]
      · intro hnot; exact absurd (Finset.mem_univ x) hnot⟩⟩

theorem pushforwardBond_dirac {α β : Type u} [Fintype α] [Fintype β] [DecidableEq α] [DecidableEq β]
    (f : α → β) (x : α) : pushforwardBond f (diracSimplex x) = diracSimplex (f x) := by
  apply Subtype.ext; funext b
  dsimp only [pushforwardBond, diracSimplex]
  rw [Finset.sum_eq_single x]
  · simp [eq_comm]
  · intro a _ hne; simp [hne]
  · intro hnot; exact absurd (Finset.mem_univ x) hnot

theorem diracSimplex_injective {α : Type u} [Fintype α] [DecidableEq α] :
    Function.Injective (diracSimplex (α := α)) := by
  intro x y hxy
  have h1 := congrFun (congrArg Subtype.val hxy) x
  simp only [diracSimplex, ↓reduceIte] at h1
  by_contra hne
  simp [hne] at h1

/-- Coordinatewise convex mixture `(1 - t) μ + t ν` in `ProbSimplex α` for `t ∈ [0, 1]`. -/
def mixSimplex {α : Type u} [Fintype α] {t : ℝ} (ht0 : 0 ≤ t) (ht1 : t ≤ 1)
    (μ ν : ProbSimplex α) : ProbSimplex α :=
  ⟨fun a => (1 - t) * μ.val a + t * ν.val a,
   ⟨fun a => add_nonneg (mul_nonneg (by linarith) (μ.property.1 a))
      (mul_nonneg ht0 (ν.property.1 a)),
    by
      rw [Finset.sum_add_distrib, ← Finset.mul_sum, ← Finset.mul_sum,
        μ.property.2, ν.property.2]
      ring⟩⟩

theorem pushforwardBond_mix {α β : Type u} [Fintype α] [Fintype β] [DecidableEq β]
    (f : α → β) {t : ℝ} (ht0 : 0 ≤ t) (ht1 : t ≤ 1) (μ ν : ProbSimplex α) :
    pushforwardBond f (mixSimplex ht0 ht1 μ ν) =
      mixSimplex ht0 ht1 (pushforwardBond f μ) (pushforwardBond f ν) := by
  apply Subtype.ext; funext b
  dsimp only [pushforwardBond, mixSimplex]
  rw [Finset.mul_sum, Finset.mul_sum, ← Finset.sum_add_distrib]
  refine Finset.sum_congr rfl fun a _ => ?_
  split_ifs <;> ring

/-- Law inverse limit `O = lim Prob(S_n)` with pushforward bonding maps. -/
abbrev LawLimit {S : ℕ → Type u} [∀ n, Fintype (S n)] [∀ n, DecidableEq (S n)]
    (p : (n : ℕ) → S (n + 1) → S n) :=
  QICNLean.ProjectiveHistories (S := fun n => ProbSimplex (S n))
    (fun n => pushforwardBond (p n))

/-- Compatible Dirac embedding `x ↦ (δ_{x_n})_n` from `I = lim S_n` into `O = lim Prob(S_n)`. -/
def diracEmbed {S : ℕ → Type u} [∀ n, Fintype (S n)] [∀ n, DecidableEq (S n)]
    (p : (n : ℕ) → S (n + 1) → S n) (x : QICNLean.ProjectiveHistories p) : LawLimit p :=
  ⟨fun n => diracSimplex (x.val n), fun n => by
    dsimp only
    rw [pushforwardBond_dirac, x.property n]⟩

/-- Coordinatewise mixture of compatible probability laws in `LawLimit p`. -/
def mixLaw {S : ℕ → Type u} [∀ n, Fintype (S n)] [∀ n, DecidableEq (S n)]
    {p : (n : ℕ) → S (n + 1) → S n} {t : ℝ} (ht0 : 0 ≤ t) (ht1 : t ≤ 1)
    (μ ν : LawLimit p) : LawLimit p :=
  ⟨fun n => mixSimplex ht0 ht1 (μ.val n) (ν.val n), fun n => by
    dsimp only
    rw [pushforwardBond_mix]
    exact congrArg₂ (mixSimplex ht0 ht1) (μ.property n) (ν.property n)⟩

/-- No clopen set separates the endpoints of a continuous path `[0, 1] → X` (`sSup` proof). -/
private theorem no_clopen_sep_of_path {X : Type u} [TopologicalSpace X]
    {γ : ℝ → X} (hγ : Continuous γ) {C : Set X} (hopen : IsOpen C) (hcl : IsClosed C)
    (h0 : γ 0 ∈ C) (h1 : γ 1 ∉ C) : False := by
  let S : Set ℝ := Set.Icc (0 : ℝ) 1 ∩ γ ⁻¹' C
  have hS_ne : S.Nonempty := ⟨0, ⟨le_rfl, zero_le_one⟩, h0⟩
  have hS_bdd : BddAbove S := ⟨1, fun t ht => ht.1.2⟩
  have hS_cl : IsClosed S := isClosed_Icc.inter (hcl.preimage hγ)
  set t₀ : ℝ := sSup S
  have ht0_mem : t₀ ∈ S := hS_cl.csSup_mem hS_ne hS_bdd
  have ht0_lt1 : t₀ < 1 := lt_of_le_of_ne ht0_mem.1.2 fun heq => h1 (heq ▸ ht0_mem.2)
  have hpre_open : IsOpen (γ ⁻¹' C) := hopen.preimage hγ
  obtain ⟨δ, hδpos, hball⟩ := Metric.isOpen_iff.mp hpre_open t₀ ht0_mem.2
  let t₁ : ℝ := min 1 (t₀ + δ / 2)
  have ht1_gt : t₀ < t₁ := lt_min ht0_lt1 (by linarith)
  have ht1_mem_Icc : t₁ ∈ Set.Icc (0 : ℝ) 1 := ⟨le_trans ht0_mem.1.1 ht1_gt.le, min_le_left _ _⟩
  have ht1_dist : dist t₁ t₀ < δ := by
    rw [Real.dist_eq, abs_of_pos (sub_pos.mpr ht1_gt)]
    have hle : t₁ ≤ t₀ + δ / 2 := min_le_right _ _
    linarith
  have ht1_S : t₁ ∈ S := ⟨ht1_mem_Icc, hball ht1_dist⟩
  exact not_le_of_gt ht1_gt (le_csSup hS_bdd ht1_S)

/-- Target `paper1:theorem:thm-stone-classification`: for finite nonempty discrete stages and
surjective bonds, `I` is nonempty, compact, metrizable, and has a clopen cylinder basis; `O`
is nonempty, compact, metrizable, convex under coordinatewise mixing, path-connected, and NOT
a Stone space whenever `O` contains two distinct laws. -/
theorem thm_stone_classification {S : ℕ → Type u}
    [∀ n, Fintype (S n)] [∀ n, DecidableEq (S n)] [∀ n, Nonempty (S n)]
    [∀ n, TopologicalSpace (S n)] [∀ n, DiscreteTopology (S n)]
    (p : (n : ℕ) → S (n + 1) → S n) (hsurj : ∀ n, Function.Surjective (p n)) :
    -- (1) Point limit `I`: nonempty, compact, metrizable, clopen basis
    (Nonempty (QICNLean.ProjectiveHistories p) ∧
      CompactSpace (QICNLean.ProjectiveHistories p) ∧
      (∃ (MI : Type u) (_ : MetricSpace MI), Nonempty (QICNLean.ProjectiveHistories p ≃ₜ MI)) ∧
      (∀ U : Set (QICNLean.ProjectiveHistories p), IsOpen U → ∀ x ∈ U,
        ∃ C : Set (QICNLean.ProjectiveHistories p), IsOpen C ∧ IsClosed C ∧ x ∈ C ∧ C ⊆ U)) ∧
    -- (2) Law limit `O`: nonempty, compact, metrizable, convex, path-connected, non-Stone
    (Nonempty (LawLimit p) ∧
      CompactSpace (LawLimit p) ∧
      (∃ (MO : Type u) (_ : MetricSpace MO), Nonempty (LawLimit p ≃ₜ MO)) ∧
      (∀ (μ ν : LawLimit p) (t : ℝ) (ht0 : 0 ≤ t) (ht1 : t ≤ 1),
        ∃ γ : ℝ → LawLimit p, Continuous γ ∧ γ 0 = μ ∧ γ 1 = ν ∧ γ t = mixLaw ht0 ht1 μ ν) ∧
      (∀ μ ν : LawLimit p, μ ≠ ν →
        ¬ ∃ C : Set (LawLimit p), IsOpen C ∧ IsClosed C ∧ μ ∈ C ∧ ν ∉ C)) := by
  have hp_cont : ∀ n, Continuous (p n) := fun _ => continuous_of_discreteTopology
  have hI_ne : Nonempty (QICNLean.ProjectiveHistories p) :=
    QICNLean.InverseLimitTopology.inverse_limit_nonempty p hsurj
  have hI_comp : CompactSpace (QICNLean.ProjectiveHistories p) :=
    isCompact_iff_compactSpace.mp (QICNLean.InverseLimitTopology.coherent_set_compact p hp_cont)
  -- Dyadic metric model for `I`:
  let DStage : ℕ → Type u := fun n => DiscreteFinStage (S n)
  let pD : (n : ℕ) → DStage (n + 1) → DStage n := fun n z => ⟨p n z.val⟩
  have htail_I : Tendsto
      (fun n => (dyadicWeights.value n : ℝ≥0∞) * Metric.ediam (Set.univ : Set (DStage n)))
      atTop (𝓝 0) := by
    have hgeom : Tendsto (fun n : ℕ => ENNReal.ofReal ((1 / 2 : ℝ) ^ n)) atTop (𝓝 0) := by
      simpa [Function.comp_def] using (ENNReal.continuous_ofReal.tendsto 0).comp
        (tendsto_pow_atTop_nhds_zero_of_lt_one (r := (1 / 2 : ℝ)) (by norm_num) (by norm_num))
    refine tendsto_of_tendsto_of_tendsto_of_le_of_le tendsto_const_nhds hgeom
      (fun _ => bot_le) (fun n => ?_)
    have hd1 : Metric.ediam (Set.univ : Set (DStage n)) ≤ 1 :=
      Metric.ediam_le fun a _ b _ => by
        rw [edist_dist, ← ENNReal.ofReal_one]
        exact ENNReal.ofReal_le_ofReal (by
          change discreteFinDist a b ≤ 1; unfold discreteFinDist
          split_ifs <;> norm_num)
    have hw : (dyadicWeights.value n : ℝ≥0∞) = ENNReal.ofReal ((1 / 2 : ℝ) ^ n) := by
      simp [dyadicWeights, ENNReal.ofReal_pow]
    rw [hw]; exact mul_le_of_le_one_right' hd1
  have hfin_I : ∀ x y : Carrier dyadicWeights DStage, edist x y ≠ ∞ := fun x y => by
    apply ne_of_lt
    refine lt_of_le_of_lt ?_ ENNReal.one_lt_top
    rw [edist_eq_rho]
    refine iSup_le fun n => ?_
    have hd1 : edist (x.coord n) (y.coord n) ≤ 1 := by
      rw [edist_dist, ← ENNReal.ofReal_one]
      exact ENNReal.ofReal_le_ofReal (by
        change discreteFinDist _ _ ≤ 1; unfold discreteFinDist
        split_ifs <;> norm_num)
    have hw1 : (dyadicWeights.value n : ℝ≥0∞) ≤ 1 := by
      change ((1 / 2 : NNReal) ^ n : ℝ≥0∞) ≤ 1
      have hp : (1 / 2 : NNReal) ^ n ≤ 1 := pow_le_one₀ (by norm_num) (by norm_num)
      exact_mod_cast hp
    exact (mul_le_of_le_one_right' hd1).trans hw1
  let hMI_carr : MetricSpace (Carrier dyadicWeights DStage) := EMetricSpace.toMetricSpace hfin_I
  let MI := coherentCarrier (w := dyadicWeights) pD
  let hMI : MetricSpace MI := @Subtype.metricSpace _ MI hMI_carr
  let eProdI : ((n : ℕ) → S n) ≃ₜ Carrier dyadicWeights DStage :=
    (Homeomorph.piCongrRight fun n => discreteFinHomeomorph (S n)).trans
      (carrierHomeomorphPi htail_I).symm
  let eI : QICNLean.ProjectiveHistories p ≃ₜ MI :=
    { toFun := fun x => ⟨eProdI x.val, fun n => DiscreteFinStage.ext (x.property n)⟩
      invFun := fun y => ⟨eProdI.symm y.val, fun n => congrArg DiscreteFinStage.val (y.property n)⟩
      left_inv := fun x => Subtype.ext (eProdI.symm_apply_apply x.val)
      right_inv := fun y => Subtype.ext (eProdI.apply_symm_apply y.val)
      continuous_toFun := (eProdI.continuous.comp continuous_subtype_val).subtype_mk _
      continuous_invFun := (eProdI.symm.continuous.comp continuous_subtype_val).subtype_mk _ }
  -- Clopen cylinder basis of `I` via the induced metric `eI`:
  have hclopen_basis : ∀ U : Set (QICNLean.ProjectiveHistories p), IsOpen U → ∀ x ∈ U,
      ∃ C : Set (QICNLean.ProjectiveHistories p), IsOpen C ∧ IsClosed C ∧ x ∈ C ∧ C ⊆ U := by
    intro U hU x hx
    have hU' : IsOpen (eI.symm ⁻¹' U) := hU.preimage eI.symm.continuous
    have hx' : eI x ∈ eI.symm ⁻¹' U := by simpa using hx
    obtain ⟨ε, hε, hball⟩ :=
      (@Metric.isOpen_iff MI hMI.toPseudoMetricSpace (eI.symm ⁻¹' U)).mp hU' (eI x) hx'
    obtain ⟨N, hN⟩ := exists_pow_lt_of_lt_one hε (by norm_num : (1 / 2 : ℝ) < 1)
    let C : Set (QICNLean.ProjectiveHistories p) := {y | ∀ k : Fin N, y.val k.val = x.val k.val}
    have hC_eq : C = ⋂ k : Fin N, (fun y : QICNLean.ProjectiveHistories p => y.val k.val) ⁻¹'
        {x.val k.val} := by
      ext y; simp [C]
    have hC_open : IsOpen C := by
      rw [hC_eq]
      exact isOpen_iInter_of_finite fun k =>
        (isOpen_discrete _).preimage ((continuous_apply k.val).comp continuous_subtype_val)
    have hC_closed : IsClosed C := by
      rw [hC_eq]
      exact isClosed_iInter fun k =>
        isClosed_singleton.preimage ((continuous_apply k.val).comp continuous_subtype_val)
    refine ⟨C, hC_open, hC_closed, fun _ => rfl, fun y hy => ?_⟩
    have hdist_lt : @dist MI hMI.toDist (eI y) (eI x) < ε := by
      change (rho (eI y).val (eI x).val).toReal < ε
      have hrho_le : rho (eI y).val (eI x).val ≤ ENNReal.ofReal ((1 / 2 : ℝ) ^ N) := by
        refine iSup_le fun n => ?_
        by_cases hn : n < N
        · have heq : (eI y).val.coord n = (eI x).val.coord n :=
            DiscreteFinStage.ext (hy ⟨n, hn⟩)
          rw [heq, edist_self, mul_zero]; exact bot_le
        · have hge : N ≤ n := Nat.le_of_not_lt hn
          have hd1 : edist ((eI y).val.coord n) ((eI x).val.coord n) ≤ 1 := by
            rw [edist_dist, ← ENNReal.ofReal_one]
            exact ENNReal.ofReal_le_ofReal (by
              change discreteFinDist _ _ ≤ 1; unfold discreteFinDist
              split_ifs <;> norm_num)
          have hpow : (dyadicWeights.value n : ℝ≥0∞) ≤ ENNReal.ofReal ((1 / 2 : ℝ) ^ N) := by
            have h1 : (1 / 2 : NNReal) ^ n ≤ (1 / 2 : NNReal) ^ N :=
              pow_le_pow_of_le_one (by norm_num) (by norm_num) hge
            have h2 : (dyadicWeights.value n : ℝ≥0∞) ≤ ((1 / 2 : NNReal) ^ N : ℝ≥0∞) := by
              change ((1 / 2 : NNReal) ^ n : ℝ≥0∞) ≤ ((1 / 2 : NNReal) ^ N : ℝ≥0∞)
              exact_mod_cast h1
            refine h2.trans_eq ?_
            rw [← ENNReal.ofReal_coe_nnreal]
            simp only [NNReal.coe_div, NNReal.coe_one, NNReal.coe_ofNat]
            exact (ENNReal.ofReal_pow (by norm_num : (0 : ℝ) ≤ 1 / 2) N).symm
          exact (mul_le_of_le_one_right' hd1).trans hpow
      exact lt_of_le_of_lt (ENNReal.toReal_le_of_le_ofReal (by positivity) hrho_le) hN
    have hmem' : eI y ∈ eI.symm ⁻¹' U := hball hdist_lt
    simpa using hmem'
  -- Law limit `O`: nonemptiness, compactness, dyadic metrizability, convex paths, non-Stone:
  have hO_ne : Nonempty (LawLimit p) := hI_ne.map (diracEmbed p)
  have hO_comp : CompactSpace (LawLimit p) :=
    isCompact_iff_compactSpace.mp
      (QICNLean.InverseLimitTopology.coherent_set_compact
        (S := fun n => ProbSimplex (S n)) (fun n => pushforwardBond (p n))
        (fun n => pushforwardBond_continuous (p n)))
  have htail_O : Tendsto
      (fun n => (dyadicWeights.value n : ℝ≥0∞) *
        Metric.ediam (Set.univ : Set (ProbSimplex (S n)))) atTop (𝓝 0) := by
    have hgeom : Tendsto (fun n : ℕ => ENNReal.ofReal ((1 / 2 : ℝ) ^ n)) atTop (𝓝 0) := by
      simpa [Function.comp_def] using (ENNReal.continuous_ofReal.tendsto 0).comp
        (tendsto_pow_atTop_nhds_zero_of_lt_one (r := (1 / 2 : ℝ)) (by norm_num) (by norm_num))
    refine tendsto_of_tendsto_of_tendsto_of_le_of_le tendsto_const_nhds hgeom
      (fun _ => bot_le) (fun n => ?_)
    have hd1 : Metric.ediam (Set.univ : Set (ProbSimplex (S n))) ≤ 1 :=
      Metric.ediam_le fun a _ b _ => by
        rw [edist_dist, ← ENNReal.ofReal_one]
        exact ENNReal.ofReal_le_ofReal (probSimplex_dist_le_one a b)
    have hw : (dyadicWeights.value n : ℝ≥0∞) = ENNReal.ofReal ((1 / 2 : ℝ) ^ n) := by
      simp [dyadicWeights, ENNReal.ofReal_pow]
    rw [hw]; exact mul_le_of_le_one_right' hd1
  have hfin_O : ∀ x y : Carrier dyadicWeights (fun n => ProbSimplex (S n)), edist x y ≠ ∞ := by
    intro x y; apply ne_of_lt; refine lt_of_le_of_lt ?_ ENNReal.one_lt_top
    rw [edist_eq_rho]; refine iSup_le fun n => ?_
    have hd1 : edist (x.coord n) (y.coord n) ≤ 1 := by
      rw [edist_dist, ← ENNReal.ofReal_one]
      exact ENNReal.ofReal_le_ofReal (probSimplex_dist_le_one _ _)
    have hw1 : (dyadicWeights.value n : ℝ≥0∞) ≤ 1 := by
      change ((1 / 2 : NNReal) ^ n : ℝ≥0∞) ≤ 1
      have hp : (1 / 2 : NNReal) ^ n ≤ 1 := pow_le_one₀ (by norm_num) (by norm_num)
      exact_mod_cast hp
    exact (mul_le_of_le_one_right' hd1).trans hw1
  let hMO_carr : MetricSpace (Carrier dyadicWeights (fun n => ProbSimplex (S n))) :=
    EMetricSpace.toMetricSpace hfin_O
  let MO := coherentCarrier (w := dyadicWeights) (S := fun n => ProbSimplex (S n))
    (fun n => pushforwardBond (p n))
  let hMO : MetricSpace MO := @Subtype.metricSpace _ MO hMO_carr
  let eProdO := (carrierHomeomorphPi htail_O).symm
  let eO : LawLimit p ≃ₜ MO :=
    { toFun := fun μ => ⟨eProdO μ.val, μ.property⟩
      invFun := fun ν => ⟨eProdO.symm ν.val, ν.property⟩
      left_inv := fun μ => Subtype.ext (eProdO.symm_apply_apply μ.val)
      right_inv := fun ν => Subtype.ext (eProdO.apply_symm_apply ν.val)
      continuous_toFun := (eProdO.continuous.comp continuous_subtype_val).subtype_mk _
      continuous_invFun := (eProdO.symm.continuous.comp continuous_subtype_val).subtype_mk _ }
  have hpath : ∀ (μ ν : LawLimit p),
      let γ : ℝ → LawLimit p := fun r =>
        mixLaw (le_max_left 0 _) (max_le zero_le_one (min_le_left 1 r)) μ ν
      Continuous γ ∧ γ 0 = μ ∧ γ 1 = ν ∧
        ∀ (t : ℝ) (ht0 : 0 ≤ t) (ht1 : t ≤ 1), γ t = mixLaw ht0 ht1 μ ν := by
    intro μ ν γ
    have hc_cont : Continuous (fun r : ℝ => max (0 : ℝ) (min 1 r)) :=
      continuous_const.max (continuous_const.min continuous_id)
    have hγ_cont : Continuous γ := by
      refine (continuous_pi fun n => (continuous_pi fun a => ?_).subtype_mk _).subtype_mk _
      exact ((continuous_const.sub hc_cont).mul continuous_const).add (hc_cont.mul continuous_const)
    refine ⟨hγ_cont, ?_, ?_, fun t ht0 ht1 => ?_⟩
    · apply Subtype.ext; funext n; apply Subtype.ext; funext a
      simp [γ, mixLaw, mixSimplex]
    · apply Subtype.ext; funext n; apply Subtype.ext; funext a
      simp [γ, mixLaw, mixSimplex]
    · apply Subtype.ext; funext n; apply Subtype.ext; funext a
      have hclamp : max 0 (min 1 t) = t := by
        rw [min_eq_right ht1, max_eq_right ht0]
      simp [γ, mixLaw, mixSimplex, hclamp]
  refine ⟨⟨hI_ne, hI_comp, ⟨MI, hMI, ⟨eI⟩⟩, hclopen_basis⟩,
    ⟨hO_ne, hO_comp, ⟨MO, hMO, ⟨eO⟩⟩, fun μ ν t ht0 ht1 => ?_, fun μ ν _ ⟨C, ho, hc, hμ, hν⟩ => ?_⟩⟩
  · obtain ⟨hgc, hg0, hg1, hgt⟩ := hpath μ ν
    exact ⟨_, hgc, hg0, hg1, hgt t ht0 ht1⟩
  · obtain ⟨hgc, hg0, hg1, _⟩ := hpath μ ν
    apply no_clopen_sep_of_path hgc ho hc
    · exact (congrArg (fun x => x ∈ C) hg0.symm).mp hμ
    · exact (congrArg (fun x => x ∉ C) hg1.symm).mp hν

/-- Target `paper1:corollary:cor-obs-morphism`: the Dirac map `x ↦ (δ_{x_n})_n` embeds `I`
homeomorphically as a closed subspace of `O = lim Prob(S_n)`. -/
theorem cor_obs_morphism {S : ℕ → Type u}
    [∀ n, Fintype (S n)] [∀ n, DecidableEq (S n)]
    [∀ n, TopologicalSpace (S n)] [∀ n, DiscreteTopology (S n)]
    (p : (n : ℕ) → S (n + 1) → S n) :
    Continuous (diracEmbed p) ∧
    Function.Injective (diracEmbed p) ∧
    IsClosed (Set.range (diracEmbed p)) ∧
    ∃ e : QICNLean.ProjectiveHistories p ≃ₜ Set.range (diracEmbed p),
      ∀ x, (e x).val = diracEmbed p x := by
  have hp_cont : ∀ n, Continuous (p n) := fun _ => continuous_of_discreteTopology
  haveI : CompactSpace (QICNLean.ProjectiveHistories p) :=
    isCompact_iff_compactSpace.mp (QICNLean.InverseLimitTopology.coherent_set_compact p hp_cont)
  haveI : T2Space (LawLimit p) :=
    projectiveHistories_t2Space (S := fun n => ProbSimplex (S n))
      (fun n => pushforwardBond (p n))
  have hcont : Continuous (diracEmbed p) := by
    refine (continuous_pi fun n => ?_).subtype_mk _
    have hd : Continuous (diracSimplex (α := S n)) := continuous_of_discreteTopology
    have hc : Continuous (fun x : QICNLean.ProjectiveHistories p => x.val n) :=
      (continuous_apply n).comp continuous_subtype_val
    exact hd.comp hc
  have hinj : Function.Injective (diracEmbed p) := by
    intro x y hxy
    apply Subtype.ext; funext n
    exact diracSimplex_injective (congrArg (fun z : LawLimit p => z.val n) hxy)
  have hclosed : IsClosed (Set.range (diracEmbed p)) := (isCompact_range hcont).isClosed
  let f : QICNLean.ProjectiveHistories p → Set.range (diracEmbed p) :=
    fun x => ⟨diracEmbed p x, ⟨x, rfl⟩⟩
  have hf_cont : Continuous f := hcont.subtype_mk _
  have hf_bij : Function.Bijective f :=
    ⟨fun x y hxy => hinj (congrArg Subtype.val hxy), fun ⟨_, x, hx⟩ => ⟨x, Subtype.ext hx⟩⟩
  let eqv := Equiv.ofBijective f hf_bij
  exact ⟨hcont, hinj, hclosed, hf_cont.homeoOfEquivCompactToT2 (f := eqv), fun _ => rfl⟩

end StoneAndDirac

/-! ## Section 2: Target `paper1:lem-canonical-closure` -/

section CanonicalClosure

/-- Typed audited sector transport matching `thm:non-transferability` (`QICNP0B3`). -/
structure AuditedSectorTransport {Z₁ Z₂ : Type u} [EMetricSpace Z₁] [EMetricSpace Z₂]
    {Ω₁ Ω₂ : Type v} (S₁ : InterventionSector Z₁ Ω₁) (S₂ : InterventionSector Z₂ Ω₂) where
  A : Z₁ ≃ Z₂
  tau : Ω₁ ≃ Ω₂
  c : ℝ≥0
  C : ℝ≥0
  a : ℝ≥0
  b : ℝ≥0
  hc : 0 < c
  hC : c ≤ C
  ha : 0 < a
  hb : a ≤ b
  hAlo : ∀ x y : Z₁, (c : ℝ≥0∞) * edist x y ≤ edist (A x) (A y)
  hAhi : ∀ x y : Z₁, edist (A x) (A y) ≤ (C : ℝ≥0∞) * edist x y
  hbase : A '' S₁.baseline = S₂.baseline
  hdef : ∀ δ : Ω₁, A '' S₁.deformed δ = S₂.deformed (tau δ)
  hcostLo : ∀ δ : Ω₁, (a : ℝ≥0∞) * S₁.cost δ ≤ S₂.cost (tau δ)
  hcostHi : ∀ δ : Ω₁, S₂.cost (tau δ) ≤ (b : ℝ≥0∞) * S₁.cost δ

/-- Composition of two audited sector transports multiplies distortion & cost constants. -/
def composeSectorTransport {Z₁ Z₂ Z₃ : Type u}
    [EMetricSpace Z₁] [EMetricSpace Z₂] [EMetricSpace Z₃] {Ω₁ Ω₂ Ω₃ : Type v}
    {S₁ : InterventionSector Z₁ Ω₁} {S₂ : InterventionSector Z₂ Ω₂}
    {S₃ : InterventionSector Z₃ Ω₃}
    (T₁ : AuditedSectorTransport S₁ S₂) (T₂ : AuditedSectorTransport S₂ S₃) :
    AuditedSectorTransport S₁ S₃ where
  A := T₁.A.trans T₂.A
  tau := T₁.tau.trans T₂.tau
  c := T₂.c * T₁.c
  C := T₂.C * T₁.C
  a := T₂.a * T₁.a
  b := T₂.b * T₁.b
  hc := mul_pos T₂.hc T₁.hc
  hC := mul_le_mul' T₂.hC T₁.hC
  ha := mul_pos T₂.ha T₁.ha
  hb := mul_le_mul' T₂.hb T₁.hb
  hAlo := fun x y => by
    change ((T₂.c * T₁.c : ℝ≥0) : ℝ≥0∞) * edist x y ≤ edist (T₂.A (T₁.A x)) (T₂.A (T₁.A y))
    rw [ENNReal.coe_mul, mul_assoc]
    exact (mul_le_mul_right (T₁.hAlo x y) _).trans (T₂.hAlo (T₁.A x) (T₁.A y))
  hAhi := fun x y => by
    change edist (T₂.A (T₁.A x)) (T₂.A (T₁.A y)) ≤ ((T₂.C * T₁.C : ℝ≥0) : ℝ≥0∞) * edist x y
    rw [ENNReal.coe_mul, mul_assoc]
    exact (T₂.hAhi (T₁.A x) (T₁.A y)).trans (mul_le_mul_right (T₁.hAhi x y) _)
  hbase := by
    change (T₂.A ∘ T₁.A) '' S₁.baseline = S₃.baseline
    rw [Set.image_comp, T₁.hbase, T₂.hbase]
  hdef := fun δ => by
    change (T₂.A ∘ T₁.A) '' S₁.deformed δ = S₃.deformed (T₂.tau (T₁.tau δ))
    rw [Set.image_comp, T₁.hdef δ, T₂.hdef (T₁.tau δ)]
  hcostLo := fun δ => by
    change ((T₂.a * T₁.a : ℝ≥0) : ℝ≥0∞) * S₁.cost δ ≤ S₃.cost (T₂.tau (T₁.tau δ))
    rw [ENNReal.coe_mul, mul_assoc]
    exact (mul_le_mul_right (T₁.hcostLo δ) _).trans (T₂.hcostLo (T₁.tau δ))
  hcostHi := fun δ => by
    change S₃.cost (T₂.tau (T₁.tau δ)) ≤ ((T₂.b * T₁.b : ℝ≥0) : ℝ≥0∞) * S₁.cost δ
    rw [ENNReal.coe_mul, mul_assoc]
    exact (T₂.hcostHi (T₁.tau δ)).trans (mul_le_mul_right (T₁.hcostHi δ) _)

/-- Target `paper1:lem-canonical-closure`: two consecutive audited sector transports
compose to an audited sector transport obeying `thm:non-transferability` with multiplied
constants, and exact readout intertwining composes (`F₃ ∘ A₂ ∘ A₁ = F₁`). -/
theorem lem_canonical_closure {Z₁ Z₂ Z₃ : Type u}
    [EMetricSpace Z₁] [EMetricSpace Z₂] [EMetricSpace Z₃] {Ω₁ Ω₂ Ω₃ : Type v}
    {S₁ : InterventionSector Z₁ Ω₁} {S₂ : InterventionSector Z₂ Ω₂}
    {S₃ : InterventionSector Z₃ Ω₃}
    (T₁ : AuditedSectorTransport S₁ S₂) (T₂ : AuditedSectorTransport S₂ S₃) :
    let T₁₂ := composeSectorTransport T₁ T₂
    (((T₁₂.a : ℝ≥0∞) / (T₁₂.C : ℝ≥0∞)) * sectorMass S₁ ≤ sectorMass S₃ ∧
      sectorMass S₃ ≤ ((T₁₂.b : ℝ≥0∞) / (T₁₂.c : ℝ≥0∞)) * sectorMass S₁ ∧
      (sectorMass S₁ < ∞ ↔ sectorMass S₃ < ∞)) ∧
    (∀ {E : Type u} (F₁ : Z₁ → E) (F₂ : Z₂ → E) (F₃ : Z₃ → E),
      (∀ x, F₂ (T₁.A x) = F₁ x) → (∀ y, F₃ (T₂.A y) = F₂ y) →
      ∀ x, F₃ (T₁₂.A x) = F₁ x) := by
  intro T₁₂
  refine ⟨thm_non_transferability S₁ S₃ T₁₂.A T₁₂.tau T₁₂.hc T₁₂.hC T₁₂.ha T₁₂.hb
    T₁₂.hAlo T₁₂.hAhi T₁₂.hbase T₁₂.hdef T₁₂.hcostLo T₁₂.hcostHi,
    fun F₁ F₂ F₃ h12 h23 x => (h23 (T₁.A x)).trans (h12 x)⟩

end CanonicalClosure

/-! ## Section 3: Target `basecore:proposition:prop-grammar-transport-prediction` -/

section GrammarTransportPrediction

/-- Complete isometric conjugacy between two `AdmissibleSystem`s preserving all operational
certificate data (`Phi`, `readout`, `channelWeight`, `gamma`, `collapseSet`). -/
structure SystemConjugacy {X X' U U' I : Type*} {Y Y' : I → Type*}
    [MetricSpace X] [MetricSpace X'] [∀ i, MetricSpace (Y i)] [∀ i, MetricSpace (Y' i)]
    (S : AdmissibleSystem X U I Y) (S' : AdmissibleSystem X' U' I Y') where
  eX : X ≃ X'
  heX_iso : ∀ x y : X, dist (eX x) (eX y) = dist x y
  eU : U ≃ U'
  eY : ∀ i : I, Y i ≃ Y' i
  heY_iso : ∀ (i : I) (a b : Y i), dist (eY i a) (eY i b) = dist a b
  hPhi : ∀ (u : U) (x : X), eX (S.Phi u x) = S'.Phi (eU u) (eX x)
  hReadout : ∀ (i : I) (x : X), eY i (S.readout i x) = S'.readout i (eX x)
  hWeight : ∀ i : I, S'.channelWeight i = S.channelWeight i
  hGamma : ∀ x : X, S'.gamma (eX x) = S.gamma x
  hCollapse : eX '' S.collapseSet = S'.collapseSet

/-- Inverse conjugacy `S' ≃ S`. -/
def symmConjugacy {X X' U U' I : Type*} {Y Y' : I → Type*}
    [MetricSpace X] [MetricSpace X'] [∀ i, MetricSpace (Y i)] [∀ i, MetricSpace (Y' i)]
    {S : AdmissibleSystem X U I Y} {S' : AdmissibleSystem X' U' I Y'}
    (K : SystemConjugacy S S') : SystemConjugacy S' S where
  eX := K.eX.symm
  heX_iso := fun x' y' => by
    rw [← K.heX_iso (K.eX.symm x') (K.eX.symm y'), K.eX.apply_symm_apply, K.eX.apply_symm_apply]
  eU := K.eU.symm
  eY := fun i => (K.eY i).symm
  heY_iso := fun i a' b' => by
    rw [← K.heY_iso i ((K.eY i).symm a') ((K.eY i).symm b'),
      (K.eY i).apply_symm_apply, (K.eY i).apply_symm_apply]
  hPhi := fun u' x' => by
    apply K.eX.injective
    rw [K.eX.apply_symm_apply, K.hPhi, K.eU.apply_symm_apply, K.eX.apply_symm_apply]
  hReadout := fun i x' => by
    apply (K.eY i).injective
    rw [(K.eY i).apply_symm_apply, K.hReadout, K.eX.apply_symm_apply]
  hWeight := fun i => (K.hWeight i).symm
  hGamma := fun x' => by
    have h := K.hGamma (K.eX.symm x')
    rw [K.eX.apply_symm_apply] at h
    exact h.symm
  hCollapse := by
    rw [← K.hCollapse]
    ext x; simp

private theorem conjugacy_eX_cont {X X' U U' I : Type*} {Y Y' : I → Type*}
    [MetricSpace X] [MetricSpace X'] [∀ i, MetricSpace (Y i)] [∀ i, MetricSpace (Y' i)]
    {S : AdmissibleSystem X U I Y} {S' : AdmissibleSystem X' U' I Y'}
    (K : SystemConjugacy S S') : Continuous K.eX :=
  Metric.continuous_iff.mpr fun x ε hε =>
    ⟨ε, hε, fun y hy => by rw [K.heX_iso]; exact hy⟩

private theorem conjugacy_iterTraj {X X' U U' I : Type*} {Y Y' : I → Type*}
    [MetricSpace X] [MetricSpace X'] [∀ i, MetricSpace (Y i)] [∀ i, MetricSpace (Y' i)]
    {S : AdmissibleSystem X U I Y} {S' : AdmissibleSystem X' U' I Y'}
    (K : SystemConjugacy S S') (sched : ℕ → U) (x : X) (t : ℕ) :
    K.eX (iterTraj S.Phi sched x t) = iterTraj S'.Phi (K.eU ∘ sched) (K.eX x) t := by
  induction t with
  | zero => rfl
  | succ k ih =>
    rw [iterTraj_succ, iterTraj_succ, K.hPhi, ih]; rfl

private theorem conjugacy_iterate_Phi {X X' U U' I : Type*} {Y Y' : I → Type*}
    [MetricSpace X] [MetricSpace X'] [∀ i, MetricSpace (Y i)] [∀ i, MetricSpace (Y' i)]
    {S : AdmissibleSystem X U I Y} {S' : AdmissibleSystem X' U' I Y'}
    (K : SystemConjugacy S S') (u : U) (x : X) (n : ℕ) :
    K.eX ((S.Phi u)^[n] x) = (S'.Phi (K.eU u))^[n] (K.eX x) := by
  rw [← iterTraj_const, ← iterTraj_const, conjugacy_iterTraj K (fun _ => u) x n]
  rfl

/-- Forward transport of all six operational predicates `SatisfiesCop S A m` (`P1`--`P6`)
across a complete isometric `SystemConjugacy K : SystemConjugacy S S'`. -/
theorem conjugacy_transports_cop {X X' U U' I : Type*} {Y Y' : I → Type*}
    [MetricSpace X] [MetricSpace X'] [∀ i, MetricSpace (Y i)] [∀ i, MetricSpace (Y' i)]
    {S : AdmissibleSystem X U I Y} {S' : AdmissibleSystem X' U' I Y'}
    (K : SystemConjugacy S S') {A : Set X} {m : MarginVector}
    (hCop : SatisfiesCop S A m) :
    SatisfiesCop S' (K.eX '' A) m := by
  have hcontX : Continuous K.eX := conjugacy_eX_cont K
  have hcontX_inv : Continuous K.eX.symm := conjugacy_eX_cont (symmConjugacy K)
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
  · -- P1: SatisfiesIper
    rcases hCop.p1_iper with
      ⟨hpos, hne, hcomp, hadm, hinv, hcol, ⟨Attr, uSham, hAne, hAsub, hAfix, hAtend⟩⟩
    refine ⟨hpos, hne.image K.eX, hcomp.image hcontX, ?_, ?_, ?_, ?_⟩
    · rintro _ ⟨x, hx, rfl⟩
      change S'.gamma (K.eX x) ≤ 0
      rw [K.hGamma]; exact hadm hx
    · rintro u' _ ⟨x, hx, rfl⟩
      refine ⟨S.Phi (K.eU.symm u') x, hinv _ x hx, ?_⟩
      rw [K.hPhi, K.eU.apply_symm_apply]
    · rintro _ ⟨x, hx, rfl⟩ c' hc'
      rw [← K.hCollapse] at hc'
      rcases hc' with ⟨c, hc, rfl⟩
      rw [K.heX_iso]; exact hcol x hx c hc
    · refine ⟨K.eX '' Attr, K.eU uSham, hAne.image K.eX, Set.image_mono hAsub, ?_, ?_⟩
      · rintro _ ⟨a, ha, rfl⟩
        rw [← K.hPhi, hAfix a ha]
      · rintro _ ⟨x, hx, rfl⟩
        obtain ⟨a, ha, htend⟩ := hAtend x hx
        refine ⟨K.eX a, ⟨a, ha, rfl⟩, ?_⟩
        have hfun : (fun n => (S'.Phi (K.eU uSham))^[n] (K.eX x)) =
            fun n => K.eX ((S.Phi uSham)^[n] x) :=
          funext fun n => (conjugacy_iterate_Phi K uSham x n).symm
        rw [hfun]
        exact (hcontX.tendsto a).comp htend
  · -- P2: SatisfiesIri
    rcases hCop.p2_iri with ⟨hpos, ⟨Stage, hM, T, hsep, hnfd⟩, hident, hgap⟩
    let back : (K.eX '' A) → A := fun x' =>
      ⟨K.eX.symm x'.val, by
        rcases x'.property with ⟨x, hx, heq⟩
        rwa [← heq, K.eX.symm_apply_apply]⟩
    have hback_cont : Continuous back := (hcontX_inv.comp continuous_subtype_val).subtype_mk _
    have hback_bij : Function.Bijective back := by
      refine ⟨fun a b hab => ?_, fun a => ?_⟩
      · apply Subtype.ext; apply K.eX.symm.injective; exact congrArg Subtype.val hab
      · refine ⟨⟨K.eX a.val, ⟨a.val, a.property, rfl⟩⟩, Subtype.ext (K.eX.symm_apply_apply a.val)⟩
    let T' : @ProjectiveStageTower X' _ (K.eX '' A) Stage hM :=
      { instCompact := T.instCompact
        proj := fun n x' => T.proj n (back x')
        hProjCont := fun n => (T.hProjCont n).comp hback_cont
        hProjSurj := fun n => (T.hProjSurj n).comp hback_bij.2
        bond := T.bond
        hBondCont := T.hBondCont
        hBondSurj := T.hBondSurj
        hBondSelf := T.hBondSelf
        hBondComp := T.hBondComp
        hBondProj := fun h x' => T.hBondProj h (back x') }
    refine ⟨hpos, ⟨Stage, hM, T', ?_, ?_⟩, ?_, hgap⟩
    · intro x' y' hxy
      exact hback_bij.1 (hsep (back x') (back y') hxy)
    · intro n
      obtain ⟨x, y, hpxy, i, hne⟩ := hnfd n
      refine ⟨⟨K.eX x.val, ⟨x.val, x.property, rfl⟩⟩,
        ⟨K.eX y.val, ⟨y.val, y.property, rfl⟩⟩, ?_, i, ?_⟩
      · have hbx : back ⟨K.eX x.val, ⟨x.val, x.property, rfl⟩⟩ = x :=
          Subtype.ext (K.eX.symm_apply_apply x.val)
        have hby : back ⟨K.eX y.val, ⟨y.val, y.property, rfl⟩⟩ = y :=
          Subtype.ext (K.eX.symm_apply_apply y.val)
        dsimp only [T']; rw [hbx, hby]; exact hpxy
      · intro heq
        rw [← K.hReadout i x.val, ← K.hReadout i y.val] at heq
        exact hne ((K.eY i).injective heq)
    · rintro _ ⟨x, hx, rfl⟩ _ ⟨y, hy, rfl⟩ hread
      congr 1
      refine hident x hx y hy fun i => (K.eY i).injective ?_
      rw [K.hReadout i x, K.hReadout i y]; exact hread i
  · -- P3: SatisfiesIint
    rcases hCop.p3_iint with ⟨hpos, ⟨e0, X1, X2, hN1, hN2, comp0, rfl⟩, ⟨eLower, hlt, huniv⟩⟩
    -- Push `comp0` forward to show comparator sector is nonempty for `S'`:
    let back : (K.eX '' A) → A := fun x' =>
      ⟨K.eX.symm x'.val, by
        rcases x'.property with ⟨x, hx, heq⟩; rwa [← heq, K.eX.symm_apply_apply]⟩
    have hback_surj : Function.Surjective back := fun a =>
      ⟨⟨K.eX a.val, ⟨a.val, a.property, rfl⟩⟩, Subtype.ext (K.eX.symm_apply_apply a.val)⟩
    let comp0' : @SplitProductComparator X' U' I Y' _ _ S' (K.eX '' A) X1 X2 hN1 hN2 :=
      { p₁ := fun x' => comp0.p₁ (back x')
        p₂ := fun x' => comp0.p₂ (back x')
        hSurj := comp0.hSurj.comp hback_surj
        side := comp0.side
        hNonemptyLeft := comp0.hNonemptyLeft
        hNonemptyRight := comp0.hNonemptyRight
        step₁ := fun u' => comp0.step₁ (K.eU.symm u')
        step₂ := fun u' => comp0.step₂ (K.eU.symm u')
        out₁ := fun i hi x1 => K.eY i (comp0.out₁ i hi x1)
        out₂ := fun i hi x2 => K.eY i (comp0.out₂ i hi x2)
        err := comp0.err
        hErrNonneg := comp0.hErrNonneg
        hReproducesLeft := fun x' sched' t i hi => by
          have htr : iterTraj S'.Phi sched' x'.val t =
              K.eX (iterTraj S.Phi (K.eU.symm ∘ sched') (back x').val t) := by
            have h1 := conjugacy_iterTraj K (K.eU.symm ∘ sched') (back x').val t
            have hsc : K.eU ∘ (K.eU.symm ∘ sched') = sched' := by
              funext k; exact K.eU.apply_symm_apply (sched' k)
            rw [hsc, show K.eX (back x').val = x'.val from K.eX.apply_symm_apply x'.val] at h1
            exact h1.symm
          have hst : iterTraj (fun u' => comp0.step₁ (K.eU.symm u')) sched' (comp0.p₁ (back x')) t =
              iterTraj comp0.step₁ (K.eU.symm ∘ sched') (comp0.p₁ (back x')) t := by
            clear htr
            induction t with
            | zero => rfl
            | succ k ih => rw [iterTraj_succ, iterTraj_succ, ih]; rfl
          rw [K.hWeight i, htr, ← K.hReadout i, hst, K.heY_iso i]
          exact comp0.hReproducesLeft (back x') (K.eU.symm ∘ sched') t i hi
        hReproducesRight := fun x' sched' t i hi => by
          have htr : iterTraj S'.Phi sched' x'.val t =
              K.eX (iterTraj S.Phi (K.eU.symm ∘ sched') (back x').val t) := by
            have h1 := conjugacy_iterTraj K (K.eU.symm ∘ sched') (back x').val t
            have hsc : K.eU ∘ (K.eU.symm ∘ sched') = sched' := by
              funext k; exact K.eU.apply_symm_apply (sched' k)
            rw [hsc, show K.eX (back x').val = x'.val from K.eX.apply_symm_apply x'.val] at h1
            exact h1.symm
          have hst : iterTraj (fun u' => comp0.step₂ (K.eU.symm u')) sched' (comp0.p₂ (back x')) t =
              iterTraj comp0.step₂ (K.eU.symm ∘ sched') (comp0.p₂ (back x')) t := by
            clear htr
            induction t with
            | zero => rfl
            | succ k ih => rw [iterTraj_succ, iterTraj_succ, ih]; rfl
          rw [K.hWeight i, htr, ← K.hReadout i, hst, K.heY_iso i]
          exact comp0.hReproducesRight (back x') (K.eU.symm ∘ sched') t i hi }
    refine ⟨hpos, ⟨comp0.err, X1, X2, hN1, hN2, comp0', rfl⟩, ⟨eLower, hlt, ?_⟩⟩
    intro Z1 Z2 hNZ1 hNZ2 comp'
    let fwd : A → (K.eX '' A) := fun x => ⟨K.eX x.val, ⟨x.val, x.property, rfl⟩⟩
    have hfwd_surj : Function.Surjective fwd := fun ⟨x', x, hx, heq⟩ =>
      ⟨⟨x, hx⟩, Subtype.ext heq⟩
    let comp : @SplitProductComparator X U I Y _ _ S A Z1 Z2 hNZ1 hNZ2 :=
      { p₁ := fun x => comp'.p₁ (fwd x)
        p₂ := fun x => comp'.p₂ (fwd x)
        hSurj := comp'.hSurj.comp hfwd_surj
        side := comp'.side
        hNonemptyLeft := comp'.hNonemptyLeft
        hNonemptyRight := comp'.hNonemptyRight
        step₁ := fun u => comp'.step₁ (K.eU u)
        step₂ := fun u => comp'.step₂ (K.eU u)
        out₁ := fun i hi z1 => (K.eY i).symm (comp'.out₁ i hi z1)
        out₂ := fun i hi z2 => (K.eY i).symm (comp'.out₂ i hi z2)
        err := comp'.err
        hErrNonneg := comp'.hErrNonneg
        hReproducesLeft := fun x sched t i hi => by
          have hst : iterTraj (fun u => comp'.step₁ (K.eU u)) sched (comp'.p₁ (fwd x)) t =
              iterTraj comp'.step₁ (K.eU ∘ sched) (comp'.p₁ (fwd x)) t := by
            induction t with
            | zero => rfl
            | succ k ih => rw [iterTraj_succ, iterTraj_succ, ih]; rfl
          rw [← K.heY_iso i, K.hReadout i, conjugacy_iterTraj K sched x.val t,
            (K.eY i).apply_symm_apply, hst, ← K.hWeight i]
          exact comp'.hReproducesLeft (fwd x) (K.eU ∘ sched) t i hi
        hReproducesRight := fun x sched t i hi => by
          have hst : iterTraj (fun u => comp'.step₂ (K.eU u)) sched (comp'.p₂ (fwd x)) t =
              iterTraj comp'.step₂ (K.eU ∘ sched) (comp'.p₂ (fwd x)) t := by
            induction t with
            | zero => rfl
            | succ k ih => rw [iterTraj_succ, iterTraj_succ, ih]; rfl
          rw [← K.heY_iso i, K.hReadout i, conjugacy_iterTraj K sched x.val t,
            (K.eY i).apply_symm_apply, hst, ← K.hWeight i]
          exact comp'.hReproducesRight (fwd x) (K.eU ∘ sched) t i hi }
    exact @huniv Z1 Z2 hNZ1 hNZ2 comp
  · -- P4: SatisfiesIcont
    rcases hCop.p4_icont with
      ⟨hpos, ⟨E, hME, hCE, Compat, Pi, cClass, fragB, hfn, hlt, hcontP, hstep, hcomp⟩⟩
    refine ⟨hpos, ⟨E, hME, hCE, Compat, Pi ∘ K.eX.symm, cClass, fragB, hfn, hlt, ?_, ?_, ?_⟩⟩
    · exact hcontP.comp hcontX_inv.continuousOn fun x' ⟨x, hx, heq⟩ => by
        rwa [← heq, K.eX.symm_apply_apply]
    · rintro _ ⟨x, hx, rfl⟩ u'
      have harg : K.eX.symm (S'.Phi u' (K.eX x)) = S.Phi (K.eU.symm u') x := by
        apply K.eX.injective
        rw [K.eX.apply_symm_apply, K.hPhi, K.eU.apply_symm_apply]
      simp only [Function.comp_apply, K.eX.symm_apply_apply, harg]
      exact hstep x hx (K.eU.symm u')
    · rintro _ ⟨x, hx, rfl⟩ u'
      have harg : K.eX.symm (S'.Phi u' (K.eX x)) = S.Phi (K.eU.symm u') x := by
        apply K.eX.injective
        rw [K.eX.apply_symm_apply, K.hPhi, K.eU.apply_symm_apply]
      simp only [Function.comp_apply, K.eX.symm_apply_apply, harg]
      exact hcomp x hx (K.eU.symm u')
  · -- P5: SatisfiesIdiff
    rcases hCop.p5_idiff with
      ⟨hpos, ⟨x, y, hx, hy, sched, T, t, htT, i, hsep⟩, ⟨nullS, nullN, hsub, hno⟩⟩
    refine ⟨hpos, ⟨K.eX x, K.eX y, ⟨x, hx, rfl⟩, ⟨y, hy, rfl⟩, K.eU ∘ sched, T, t, htT, i, ?_⟩,
      ⟨K.eX '' nullS, K.eX '' nullN, Set.image_mono hsub, ?_⟩⟩
    · unfold readoutHistory at hsep ⊢
      rw [K.hWeight i, ← conjugacy_iterTraj K sched x t, ← conjugacy_iterTraj K sched y t,
        ← K.hReadout i, ← K.hReadout i, K.heY_iso i]
      exact hsep
    · rintro _ ⟨x0, hx0, rfl⟩ sched' ⟨N, hN⟩
      refine hno x0 hx0 (K.eU.symm ∘ sched') ⟨N, fun t ht => ?_⟩
      have hmem := hN t ht
      have htr : iterTraj S'.Phi sched' (K.eX x0) t =
          K.eX (iterTraj S.Phi (K.eU.symm ∘ sched') x0 t) := by
        have h1 := conjugacy_iterTraj K (K.eU.symm ∘ sched') x0 t
        have hsc : K.eU ∘ (K.eU.symm ∘ sched') = sched' := by
          funext k; exact K.eU.apply_symm_apply (sched' k)
        rw [hsc] at h1; exact h1.symm
      rw [htr] at hmem
      rcases hmem with ⟨z, hz, hzx⟩
      rwa [← K.eX.injective hzx]
  · -- P6: SatisfiesIleg
    rcases hCop.p6_ileg with ⟨⟨Class, hMC, legIdx, projS, decode, sig, nRad, pM, pF, dC,
      tauMin, B, IsSham, TPop, SPop, tSched, sSched, tT, tS, enc, cToC,
      h1, h2, h3, h4, h5, h6, h7, h8, h9, h10, h11, h12, h13, h14, h15, h16, h17, h18,
      h19, h20, h21, h22, h23⟩⟩
    have hleg : ∀ x : X, projS ((K.eY legIdx).symm (S'.readout legIdx (K.eX x))) =
        projS (S.readout legIdx x) := fun x => by
      rw [← K.hReadout legIdx x, (K.eY legIdx).symm_apply_apply]
    refine ⟨⟨Class, hMC, legIdx, projS ∘ (K.eY legIdx).symm, decode, sig, nRad, pM, pF, dC,
      tauMin, B, fun s' => IsSham (K.eU.symm ∘ s'), K.eX '' TPop, K.eX '' SPop,
      K.eU ∘ tSched, K.eU ∘ sSched, tT, tS, enc, cToC,
      h1, h2, h3, h4, h5, h6, h7, h8, ?_, ?_, ?_, ?_, ?_,
      h14.image K.eX, Set.image_mono h15, h16, ?_,
      h18.image K.eX, Set.image_mono h19, ?_, h21, ?_, h23⟩⟩
    · rcases h9 with ⟨x, hx, y, hy, hne⟩
      exact ⟨K.eX x, ⟨x, hx, rfl⟩, K.eX y, ⟨y, hy, rfl⟩,
        by simpa [Function.comp_apply, hleg] using hne⟩
    · rintro _ ⟨x, hx, rfl⟩ _ ⟨y, hy, rfl⟩ hne
      simpa [Function.comp_apply, hleg] using
        h10 x hx y hy (by simpa [Function.comp_apply, hleg] using hne)
    · rintro _ ⟨x, hx, rfl⟩ yObs hyObs
      simpa [Function.comp_apply, hleg] using
        h11 x hx yObs (by simpa [Function.comp_apply, hleg] using hyObs)
    · rcases h12 with ⟨s, hs⟩
      refine ⟨K.eU ∘ s, ?_⟩
      have hsc : K.eU.symm ∘ (K.eU ∘ s) = s := by funext k; exact K.eU.symm_apply_apply (s k)
      dsimp only
      rwa [hsc]
    · rintro _ ⟨x, hx, rfl⟩ s' hs' T hT t ht
      have htr : iterTraj S'.Phi s' (K.eX x) t = K.eX (iterTraj S.Phi (K.eU.symm ∘ s') x t) := by
        have h1 := conjugacy_iterTraj K (K.eU.symm ∘ s') x t
        have hsc : K.eU ∘ (K.eU.symm ∘ s') = s' := by funext k; exact K.eU.apply_symm_apply (s' k)
        rw [hsc] at h1; exact h1.symm
      simpa [Function.comp_apply, htr, hleg] using h13 x hx (K.eU.symm ∘ s') hs' T hT t ht
    · rintro _ ⟨x, hx, rfl⟩
      simpa [Function.comp_apply, ← conjugacy_iterTraj K tSched x tT, hleg] using h17 x hx
    · have hsc : K.eU.symm ∘ (K.eU ∘ sSched) = sSched := by
        funext k; exact K.eU.symm_apply_apply (sSched k)
      dsimp only
      rwa [hsc]
    · rintro _ ⟨x, hx, rfl⟩
      simpa [Function.comp_apply, ← conjugacy_iterTraj K sSched x tS, hleg] using h22 x hx

/-- Target `basecore:proposition:prop-grammar-transport-prediction`:
(1) Complete isometric conjugacy (`SystemConjugacy`) transports `SatisfiesCop` (`P1`--`P6`)
bidirectionally and makes criterion membership equivalent;
(2) Abstract certified-radius persistence clause: for any parameter metric space `Λ`, any six
certified open-ball predicates `P : Fin 6 → Λ → Prop` with radii `Δ : Fin 6 → ℝ`, and any
preserved discrete admissibility predicate `Adm : Λ → Prop`, every parameter within radius
`r < Δ i` (for all `i`) retains `Adm` and all six predicates. -/
theorem prop_grammar_transport_prediction {X X' U U' I : Type*} {Y Y' : I → Type*}
    [MetricSpace X] [MetricSpace X'] [∀ i, MetricSpace (Y i)] [∀ i, MetricSpace (Y' i)]
    {S : AdmissibleSystem X U I Y} {S' : AdmissibleSystem X' U' I Y'}
    (K : SystemConjugacy S S') (m : MarginVector) :
    (∀ A : Set X, SatisfiesCop S A m ↔ SatisfiesCop S' (K.eX '' A) m) ∧
    ((∃ A : Set X, SatisfiesCop S A m) ↔ (∃ A' : Set X', SatisfiesCop S' A' m)) ∧
    (∀ {Λ : Type*} [MetricSpace Λ] (P : Fin 6 → Λ → Prop) (Adm : Λ → Prop)
      (lam₀ : Λ) (Δ : Fin 6 → ℝ) (r : ℝ),
      (∀ i : Fin 6, ∀ lam : Λ, dist lam₀ lam < Δ i → P i lam) →
      (∀ i : Fin 6, r < Δ i) →
      ∀ lam : Λ, dist lam₀ lam ≤ r → Adm lam → Adm lam ∧ ∀ i : Fin 6, P i lam) := by
  have hiff : ∀ A : Set X, SatisfiesCop S A m ↔ SatisfiesCop S' (K.eX '' A) m := by
    intro A
    refine ⟨conjugacy_transports_cop K, fun h' => ?_⟩
    have hback := conjugacy_transports_cop (symmConjugacy K) h'
    have himg : K.eX.symm '' (K.eX '' A) = A := by
      ext x; simp
    change SatisfiesCop S (K.eX.symm '' (K.eX '' A)) m at hback
    rwa [himg] at hback
  refine ⟨hiff, ?_, ?_⟩
  · constructor
    · rintro ⟨A, hA⟩; exact ⟨K.eX '' A, (hiff A).mp hA⟩
    · rintro ⟨A', hA'⟩
      refine ⟨K.eX.symm '' A', conjugacy_transports_cop (symmConjugacy K) hA'⟩
  · intro Λ _ P Adm lam₀ Δ r hcert hr lam hdist hadm
    exact ⟨hadm, fun i => hcert i lam (lt_of_le_of_lt hdist (hr i))⟩

end GrammarTransportPrediction

end
end QICNLean.P0D.StoneDiracClosureAndGrammar
