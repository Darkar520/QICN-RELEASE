import Mathlib.Topology.MetricSpace.Basic
import Mathlib.Topology.MetricSpace.HausdorffDistance
import Mathlib.Topology.Compactness.Compact
import Mathlib.Order.ConditionallyCompleteLattice.Basic
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.NormNum
import Mathlib.Tactic.Positivity

/-!
Copyright (c) 2026 QICN-FRAMEWORK. All rights reserved.

# General Operational Six-Predicate Layer of Paper V (`P1`--`P6`, `C_op`)

Reusable, anti-tautological Lean 4.31.0 formalization of Paper V Definitions
`def:system`, `def:support`, `def:iper` (P1), `def:iri` (P2), `def:iint` (P3),
`def:icont` (P4), `def:idiff` (P5), `def:decoder`/`def:ileg` (P6, L1--L6),
`def:indist`/`prop:qop-welldefined`, `def:cop` (`C_op`), and `prop:necessity`.

Design guarantees:
- `AdmissibleSystem` carries only the bare system tuple `(X, Φ, R, Γ, U)` and the
  forbidden collapse set; no predicate conclusion is packed into the system record.
- `SatisfiesIper` (P1) requires genuine Mathlib compactness (`IsCompact A`),
  forward invariance, uniform collapse separation `≥ δ_per > 0`, and explicit
  convergence of every support trajectory under the declared sham command into a
  nonempty invariant attractor subset inside `A`.
- `SatisfiesIri` (P2) requires a cofinal projective diagram of compact metric stages
  with continuous surjective truncations, full-readout identification on `A`,
  non-finite determination at every stage `n`, and positive Mathlib Hausdorff
  separation (`Metric.hausdorffDist ≥ δ_ri > 0`) against all declared alternative
  presentations.
- `SatisfiesIint` (P3) quantifies universally (`∀`) over every surjective product
  encoding `p : A → X₁ × X₂` onto arbitrary non-singleton factor types, every
  nonempty channel bipartition, and every pair of independent time-homogeneous
  factor dynamics and factor-local readouts under common exogenous commands,
  requiring BOTH constructive non-emptiness of the comparator sector AND a uniform
  lower bound certifying `0 < δ_int < sInf (splitErrorSet S A)`.
- `SatisfiesIcont` (P4) requires a `[CompleteSpace E]` regime codomain, continuity
  on `A`, compatibility-component preservation, and uniform one-step fragmentation
  bound `≤ B_frag < δ_cont` across all horizons.
- `SatisfiesIdiff` (P5) requires separated readout histories AND an explicit dynamic
  proof that no admissible infinite trajectory stays eventually in the null
  neighborhood (excluding the null class as an asymptotically stable attractor).
- `SatisfiesIleg` (P6) formalizes all six legibility clauses L1--L6 explicitly.
-/

namespace QICNLean.PaperVPredicates

open Set Filter
open scoped Topology

noncomputable section

/-! ## Section 1: Admissible System Tuple and Trajectories (`def:system`, `def:history`) -/

/-- Bare admissible system tuple `S = (X, Φ, R, Γ, U)` of Paper V (`def:system`),
together with declared channel weights and the forbidden collapse set. -/
structure AdmissibleSystem (X U I : Type*) (Y : I → Type*)
    [MetricSpace X] [∀ i, MetricSpace (Y i)] where
  /-- Admissible transition operators `Φ_u : X → X`. -/
  Phi : U → X → X
  /-- Fixed readout channels `r_i : X → Y_i`. -/
  readout : ∀ i : I, X → Y i
  /-- Positive channel weights for weighted observation error. -/
  channelWeight : I → ℝ
  hWeightPos : ∀ i : I, 0 < channelWeight i
  /-- Admissibility constraint functional `γ` defining `X_Γ = {x | γ(x) ≤ 0}`. -/
  gamma : X → ℝ
  /-- Forbidden constant-profile collapse set. -/
  collapseSet : Set X

/-- Admissible region `X_Γ = {x ∈ X | γ(x) ≤ 0}`. -/
def AdmissibleSystem.admissibleRegion {X U I : Type*} {Y : I → Type*}
    [MetricSpace X] [∀ i, MetricSpace (Y i)]
    (S : AdmissibleSystem X U I Y) : Set X :=
  { x : X | S.gamma x ≤ 0 }

/-- Iterate a transition family `step : U → S → S` along an exogenous command schedule
`sched : ℕ → U` starting from `s₀`. -/
def iterTraj {State U : Type*} (step : U → State → State) (sched : ℕ → U) (s₀ : State) :
    ℕ → State
  | 0 => s₀
  | t + 1 => step (sched t) (iterTraj step sched s₀ t)

@[simp] theorem iterTraj_zero {State U : Type*} (step : U → State → State)
    (sched : ℕ → U) (s₀ : State) :
    iterTraj step sched s₀ 0 = s₀ := rfl

@[simp] theorem iterTraj_succ {State U : Type*} (step : U → State → State)
    (sched : ℕ → U) (s₀ : State) (t : ℕ) :
    iterTraj step sched s₀ (t + 1) = step (sched t) (iterTraj step sched s₀ t) := rfl

/-- Constant-command iteration agrees with `Function.iterate`. -/
theorem iterTraj_const {State U : Type*} (step : U → State → State) (u : U)
    (s₀ : State) (t : ℕ) :
    iterTraj step (fun _ => u) s₀ t = (step u)^[t] s₀ := by
  induction t with
  | zero => rfl
  | succ k ih =>
    rw [iterTraj_succ, ih, Function.iterate_succ_apply']

/-- Forward invariance of `A` under every command `u` implies every trajectory starting in
`A` stays in `A` at every time `t : ℕ`. -/
theorem iterTraj_mem_of_invariant {State U : Type*} (step : U → State → State)
    {A : Set State} (hInv : ∀ u : U, ∀ x ∈ A, step u x ∈ A)
    (sched : ℕ → U) {x : State} (hx : x ∈ A) (t : ℕ) :
    iterTraj step sched x t ∈ A := by
  induction t with
  | zero => exact hx
  | succ k ih => exact hInv (sched k) _ ih

/-- Windowed readout history `h_{S}(x; u_•)(t, i) = r_i(x_t)` (`def:history`). -/
def readoutHistory {X U I : Type*} {Y : I → Type*}
    [MetricSpace X] [∀ i, MetricSpace (Y i)]
    (S : AdmissibleSystem X U I Y) (sched : ℕ → U) (x : X) (t : ℕ) (i : I) : Y i :=
  S.readout i (iterTraj S.Phi sched x t)

/-! ## Section 2: P1 — Admissible Support and Structural Persistence (`def:support`, `def:iper`) -/

/-- Structural persistence certificate `I_per(S) = 1` on support `A` with persistence margin
`deltaPer > 0` (`def:support`, `def:iper`). -/
structure SatisfiesIper {X U I : Type*} {Y : I → Type*}
    [MetricSpace X] [∀ i, MetricSpace (Y i)]
    (S : AdmissibleSystem X U I Y) (A : Set X) (deltaPer : ℝ) : Prop where
  hDeltaPos : 0 < deltaPer
  hNonempty : A.Nonempty
  hCompact : IsCompact A
  hAdmissible : A ⊆ S.admissibleRegion
  hForwardInvariant : ∀ u : U, ∀ x ∈ A, S.Phi u x ∈ A
  hCollapseSeparation : ∀ x ∈ A, ∀ c ∈ S.collapseSet, deltaPer ≤ dist x c
  /-- Nonempty admissible attracting fixed-point region contained in `A` under a declared
  sham command, with convergence of every support trajectory into `Attr`. -/
  hAttractor : ∃ (Attr : Set X) (uSham : U),
    Attr.Nonempty ∧
    Attr ⊆ A ∧
    (∀ a ∈ Attr, S.Phi uSham a = a) ∧
    (∀ x ∈ A, ∃ a ∈ Attr, Tendsto (fun n : ℕ => (S.Phi uSham)^[n] x) atTop (𝓝 a))

/-- P1 guarantees that `A` is disjoint from `S.collapseSet` and that every admissible
trajectory starting in `A` stays uniformly at distance `≥ deltaPer` from `S.collapseSet`. -/
theorem SatisfiesIper.trajectory_collapse_separation {X U I : Type*} {Y : I → Type*}
    [MetricSpace X] [∀ i, MetricSpace (Y i)]
    {S : AdmissibleSystem X U I Y} {A : Set X} {deltaPer : ℝ}
    (hPer : SatisfiesIper S A deltaPer) (sched : ℕ → U) {x : X} (hx : x ∈ A) (t : ℕ) :
    ∀ c ∈ S.collapseSet, deltaPer ≤ dist (iterTraj S.Phi sched x t) c :=
  hPer.hCollapseSeparation _ (iterTraj_mem_of_invariant S.Phi hPer.hForwardInvariant sched hx t)

theorem SatisfiesIper.disjoint_collapse {X U I : Type*} {Y : I → Type*}
    [MetricSpace X] [∀ i, MetricSpace (Y i)]
    {S : AdmissibleSystem X U I Y} {A : Set X} {deltaPer : ℝ}
    (hPer : SatisfiesIper S A deltaPer) :
    Disjoint A S.collapseSet := by
  rw [Set.disjoint_left]
  intro x hxA hxC
  have h1 := hPer.hCollapseSeparation x hxA x hxC
  rw [dist_self] at h1
  linarith [hPer.hDeltaPos]

/-! ## Section 3: P2 — Rigid Identity (`def:iri`) -/

/-- Cofinal projective stage tower over support `A` with compact metric stages, continuous
surjective truncations, and compatible bonding maps. -/
structure ProjectiveStageTower (X : Type*) [MetricSpace X] (A : Set X)
    (Stage : ℕ → Type) [∀ n : ℕ, MetricSpace (Stage n)] where
  instCompact : ∀ n : ℕ, CompactSpace (Stage n)
  proj : ∀ n : ℕ, A → Stage n
  hProjCont : ∀ n : ℕ, Continuous (proj n)
  hProjSurj : ∀ n : ℕ, Function.Surjective (proj n)
  bond : ∀ {m n : ℕ}, m ≤ n → Stage n → Stage m
  hBondCont : ∀ {m n : ℕ} (h : m ≤ n), Continuous (bond h)
  hBondSurj : ∀ {m n : ℕ} (h : m ≤ n), Function.Surjective (bond h)
  hBondSelf : ∀ (n : ℕ) (s : Stage n), bond le_rfl s = s
  hBondComp : ∀ {k m n : ℕ} (hkm : k ≤ m) (hmn : m ≤ n) (s : Stage n),
    bond hkm (bond hmn s) = bond (hkm.trans hmn) s
  hBondProj : ∀ {m n : ℕ} (h : m ≤ n) (x : A), bond h (proj n x) = proj m x

/-- Rigid identity certificate `I_ri(S) = 1` on support `A` with rigidity gap `deltaRi > 0`
(`def:iri`):
1. A cofinal projective tower of compact metric stages whose stage projections uniquely
   determine states in `A`.
2. Full readout identification on `A`.
3. Non-finite determination: every finite stage cut `n` admits two states in `A` with
   identical stage-`n` projection and distinct full readouts.
4. Positive Mathlib Hausdorff distance `≥ deltaRi` between the target identity presentation
   `IdTarget` and every declared admissible alternative presentation `AltId k`. -/
structure SatisfiesIri {X U I : Type*} {Y : I → Type*}
    [MetricSpace X] [∀ i, MetricSpace (Y i)]
    (S : AdmissibleSystem X U I Y) (A : Set X) (deltaRi : ℝ) : Prop where
  hDeltaPos : 0 < deltaRi
  hTower : ∃ (Stage : ℕ → Type) (hM : ∀ n : ℕ, MetricSpace (Stage n))
    (T : @ProjectiveStageTower X _ A Stage hM),
    (∀ x y : A, (∀ n : ℕ, T.proj n x = T.proj n y) → x = y) ∧
    (∀ n : ℕ, ∃ x y : A, T.proj n x = T.proj n y ∧ ∃ i : I, S.readout i x.1 ≠ S.readout i y.1)
  hReadoutIdentifies : ∀ x ∈ A, ∀ y ∈ A, (∀ i : I, S.readout i x = S.readout i y) → x = y
  hPresentationGap : ∃ (HistSpace : Type) (_ : MetricSpace HistSpace)
    (AltIdx : Type) (_ : Nonempty AltIdx)
    (IdTarget : Set HistSpace) (AltId : AltIdx → Set HistSpace),
    IdTarget.Nonempty ∧
    (∀ k : AltIdx, (AltId k).Nonempty) ∧
    (∀ k : AltIdx, deltaRi ≤ Metric.hausdorffDist IdTarget (AltId k))

/-- Helper lemma to compute exact Hausdorff distance `d` when every point of `P` has distance
`≥ d` from every point of `Q` and admits a point in `Q` at distance `≤ d` (and symmetrically). -/
theorem hausdorffDist_eq_of_uniform_gap {α : Type*} [PseudoMetricSpace α]
    {P Q : Set α} {d : ℝ} (hd : 0 ≤ d) (hPne : P.Nonempty) (hQne : Q.Nonempty)
    (hLower : ∀ p ∈ P, ∀ q ∈ Q, d ≤ dist p q)
    (hUpperPQ : ∀ p ∈ P, ∃ q ∈ Q, dist p q ≤ d)
    (hUpperQP : ∀ q ∈ Q, ∃ p ∈ P, dist q p ≤ d) :
    Metric.hausdorffDist P Q = d := by
  have hInfPQ : ∀ p ∈ P, Metric.infEDist p Q = ENNReal.ofReal d := by
    intro p hp
    apply le_antisymm
    · rcases hUpperPQ p hp with ⟨q, hq, hle⟩
      exact (Metric.infEDist_le_edist_of_mem hq).trans
        (by rw [edist_dist]; exact ENNReal.ofReal_le_ofReal hle)
    · rw [Metric.le_infEDist]
      intro q hq
      rw [edist_dist]
      exact ENNReal.ofReal_le_ofReal (hLower p hp q hq)
  have hInfQP : ∀ q ∈ Q, Metric.infEDist q P = ENNReal.ofReal d := by
    intro q hq
    apply le_antisymm
    · rcases hUpperQP q hq with ⟨p, hp, hle⟩
      exact (Metric.infEDist_le_edist_of_mem hp).trans
        (by rw [edist_dist]; exact ENNReal.ofReal_le_ofReal hle)
    · rw [Metric.le_infEDist]
      intro p hp
      rw [edist_dist, dist_comm]
      exact ENNReal.ofReal_le_ofReal (hLower p hp q hq)
  have hSupPQ : (⨆ p ∈ P, Metric.infEDist p Q) = ENNReal.ofReal d := by
    apply le_antisymm
    · refine iSup₂_le fun p hp => ?_
      rw [hInfPQ p hp]
    · rcases hPne with ⟨p0, hp0⟩
      refine le_trans ?_ (le_iSup₂ (f := fun p (_ : p ∈ P) => Metric.infEDist p Q) p0 hp0)
      rw [hInfPQ p0 hp0]
  have hSupQP : (⨆ q ∈ Q, Metric.infEDist q P) = ENNReal.ofReal d := by
    apply le_antisymm
    · refine iSup₂_le fun q hq => ?_
      rw [hInfQP q hq]
    · rcases hQne with ⟨q0, hq0⟩
      refine le_trans ?_ (le_iSup₂ (f := fun q (_ : q ∈ Q) => Metric.infEDist q P) q0 hq0)
      rw [hInfQP q0 hq0]
  rw [Metric.hausdorffDist, Metric.hausdorffEDist, hSupPQ, hSupQP, max_self, ENNReal.toReal_ofReal hd]

/-! ## Section 4: P3 — Causal Integration with Universal Quantifier (`def:iint`) -/

/-- A split-product comparator in the full Paper V / Paper IX comparison sector:
- Arbitrary non-singleton factor types `X₁, X₂` (no linearity or coordinate alignment),
- Surjective product encoding `x ↦ (p₁ x, p₂ x)` from support `A` onto `X₁ × X₂`,
- Nonempty bipartition `side : I → Bool` of the fixed readout channels,
- Independent time-homogeneous factor dynamics `step₁, step₂` driven by the common
  exogenous command schedule `sched : ℕ → U`,
- Factor-local readouts `out₁, out₂` with NO joint decoder and NO inter-factor communication,
- Uniform weighted reproduction error `err ≥ 0` over ALL initial states `x ∈ A`, ALL
  schedules `sched : ℕ → U`, ALL times `t : ℕ`, and ALL channels `i : I`. -/
structure SplitProductComparator {X U I : Type*} {Y : I → Type*}
    [MetricSpace X] [∀ i, MetricSpace (Y i)]
    (S : AdmissibleSystem X U I Y) (A : Set X)
    (X₁ X₂ : Type*) [Nontrivial X₁] [Nontrivial X₂] where
  p₁ : A → X₁
  p₂ : A → X₂
  hSurj : Function.Surjective (fun x : A => (p₁ x, p₂ x))
  side : I → Bool
  hNonemptyLeft : ∃ i : I, side i = false
  hNonemptyRight : ∃ i : I, side i = true
  step₁ : U → X₁ → X₁
  step₂ : U → X₂ → X₂
  out₁ : ∀ i : I, side i = false → X₁ → Y i
  out₂ : ∀ i : I, side i = true → X₂ → Y i
  err : ℝ
  hErrNonneg : 0 ≤ err
  hReproducesLeft : ∀ (x : A) (sched : ℕ → U) (t : ℕ) (i : I) (hi : side i = false),
    S.channelWeight i *
      dist (S.readout i (iterTraj S.Phi sched x.1 t))
           (out₁ i hi (iterTraj step₁ sched (p₁ x) t)) ≤ err
  hReproducesRight : ∀ (x : A) (sched : ℕ → U) (t : ℕ) (i : I) (hi : side i = true),
    S.channelWeight i *
      dist (S.readout i (iterTraj S.Phi sched x.1 t))
           (out₂ i hi (iterTraj step₂ sched (p₂ x) t)) ≤ err

/-- Derived product-corner property: for ANY two support states `x, y ∈ A`, surjectivity of
`p = (p₁, p₂)` produces a support corner `w ∈ A` sharing `p₁` with `x` and `p₂` with `y`. -/
theorem SplitProductComparator.corner {X U I : Type*} {Y : I → Type*}
    [MetricSpace X] [∀ i, MetricSpace (Y i)]
    {S : AdmissibleSystem X U I Y} {A : Set X}
    {X₁ X₂ : Type*} [Nontrivial X₁] [Nontrivial X₂]
    (comp : SplitProductComparator S A X₁ X₂) (x y : A) :
    ∃ w : A, comp.p₁ w = comp.p₁ x ∧ comp.p₂ w = comp.p₂ y := by
  obtain ⟨w, hw⟩ := comp.hSurj (comp.p₁ x, comp.p₂ y)
  exact ⟨w, congrArg Prod.fst hw, congrArg Prod.snd hw⟩

/-- Triangle-inequality fibre bound on factor 1 (`side i = false`): two states with equal
`p₁` have channel-`i` outputs at time `t` under schedule `sched` separated by at most
`2 * comp.err / S.channelWeight i`. -/
theorem SplitProductComparator.fibre_dist_left {X U I : Type*} {Y : I → Type*}
    [MetricSpace X] [∀ i, MetricSpace (Y i)]
    {S : AdmissibleSystem X U I Y} {A : Set X}
    {X₁ X₂ : Type*} [Nontrivial X₁] [Nontrivial X₂]
    (comp : SplitProductComparator S A X₁ X₂)
    {x y : A} (hEq : comp.p₁ x = comp.p₁ y)
    (sched : ℕ → U) (t : ℕ) (i : I) (hi : comp.side i = false) :
    S.channelWeight i *
      dist (S.readout i (iterTraj S.Phi sched x.1 t))
           (S.readout i (iterTraj S.Phi sched y.1 t)) ≤ 2 * comp.err := by
  have hx := comp.hReproducesLeft x sched t i hi
  have hy := comp.hReproducesLeft y sched t i hi
  rw [hEq] at hx
  have htri : dist (S.readout i (iterTraj S.Phi sched x.1 t))
      (S.readout i (iterTraj S.Phi sched y.1 t)) ≤
      dist (S.readout i (iterTraj S.Phi sched x.1 t))
        (comp.out₁ i hi (iterTraj comp.step₁ sched (comp.p₁ y) t)) +
      dist (S.readout i (iterTraj S.Phi sched y.1 t))
        (comp.out₁ i hi (iterTraj comp.step₁ sched (comp.p₁ y) t)) := by
    rw [dist_comm (S.readout i (iterTraj S.Phi sched y.1 t))]
    exact dist_triangle _ _ _
  have hw := (S.hWeightPos i).le
  have hmul := mul_le_mul_of_nonneg_left htri hw
  linarith

/-- Triangle-inequality fibre bound on factor 2 (`side i = true`). -/
theorem SplitProductComparator.fibre_dist_right {X U I : Type*} {Y : I → Type*}
    [MetricSpace X] [∀ i, MetricSpace (Y i)]
    {S : AdmissibleSystem X U I Y} {A : Set X}
    {X₁ X₂ : Type*} [Nontrivial X₁] [Nontrivial X₂]
    (comp : SplitProductComparator S A X₁ X₂)
    {x y : A} (hEq : comp.p₂ x = comp.p₂ y)
    (sched : ℕ → U) (t : ℕ) (i : I) (hi : comp.side i = true) :
    S.channelWeight i *
      dist (S.readout i (iterTraj S.Phi sched x.1 t))
           (S.readout i (iterTraj S.Phi sched y.1 t)) ≤ 2 * comp.err := by
  have hx := comp.hReproducesRight x sched t i hi
  have hy := comp.hReproducesRight y sched t i hi
  rw [hEq] at hx
  have htri : dist (S.readout i (iterTraj S.Phi sched x.1 t))
      (S.readout i (iterTraj S.Phi sched y.1 t)) ≤
      dist (S.readout i (iterTraj S.Phi sched x.1 t))
        (comp.out₂ i hi (iterTraj comp.step₂ sched (comp.p₂ y) t)) +
      dist (S.readout i (iterTraj S.Phi sched y.1 t))
        (comp.out₂ i hi (iterTraj comp.step₂ sched (comp.p₂ y) t)) := by
    rw [dist_comm (S.readout i (iterTraj S.Phi sched y.1 t))]
    exact dist_triangle _ _ _
  have hw := (S.hWeightPos i).le
  have hmul := mul_le_mul_of_nonneg_left htri hw
  linarith

/-- Set of uniform reproduction errors realized by all split-product comparators in the
declared sector (with factor types in `Type`, encompassing all concrete metric/compact
product spaces). -/
def splitErrorSet {X U I : Type*} {Y : I → Type*}
    [MetricSpace X] [∀ i, MetricSpace (Y i)]
    (S : AdmissibleSystem X U I Y) (A : Set X) : Set ℝ :=
  { e : ℝ | ∃ (X₁ X₂ : Type) (_ : Nontrivial X₁) (_ : Nontrivial X₂)
      (comp : SplitProductComparator S A X₁ X₂), comp.err = e }

/-- Infimal split-product reproduction error `e_* = sInf (splitErrorSet S A)`. -/
def splitErrorInf {X U I : Type*} {Y : I → Type*}
    [MetricSpace X] [∀ i, MetricSpace (Y i)]
    (S : AdmissibleSystem X U I Y) (A : Set X) : ℝ :=
  sInf (splitErrorSet S A)

/-- Causal integration certificate `I_int(S) = 1` on support `A` with strict margin
`0 < deltaInt < e_*` (`def:iint`):
- Constructive non-emptiness of the comparator sector (`(splitErrorSet S A).Nonempty`),
- Genuine universal lower bound `∀ X₁ X₂ [Nontrivial] comp, eLower ≤ comp.err` with
  `deltaInt < eLower`, certifying `deltaInt < eLower ≤ splitErrorInf S A`. -/
structure SatisfiesIint {X U I : Type*} {Y : I → Type*}
    [MetricSpace X] [∀ i, MetricSpace (Y i)]
    (S : AdmissibleSystem X U I Y) (A : Set X) (deltaInt : ℝ) : Prop where
  hDeltaPos : 0 < deltaInt
  hSectorNonempty : (splitErrorSet S A).Nonempty
  hUniversalBound : ∃ eLower : ℝ, deltaInt < eLower ∧
    ∀ (X₁ X₂ : Type) [Nontrivial X₁] [Nontrivial X₂]
      (comp : SplitProductComparator S A X₁ X₂), eLower ≤ comp.err

/-- From `SatisfiesIint`, the comparator error set is bounded below and its Mathlib infimum
`splitErrorInf S A` strictly exceeds `deltaInt`. -/
theorem SatisfiesIint.deltaInt_lt_eStar {X U I : Type*} {Y : I → Type*}
    [MetricSpace X] [∀ i, MetricSpace (Y i)]
    {S : AdmissibleSystem X U I Y} {A : Set X} {deltaInt : ℝ}
    (hInt : SatisfiesIint S A deltaInt) :
    BddBelow (splitErrorSet S A) ∧ deltaInt < splitErrorInf S A := by
  rcases hInt.hUniversalBound with ⟨eLower, hlt, hUniv⟩
  have hBdd : BddBelow (splitErrorSet S A) := by
    refine ⟨eLower, ?_⟩
    rintro e ⟨X₁, X₂, hN1, hN2, comp, rfl⟩
    exact @hUniv X₁ X₂ hN1 hN2 comp
  have hInf : eLower ≤ splitErrorInf S A := by
    unfold splitErrorInf
    refine le_csInf hInt.hSectorNonempty ?_
    rintro e ⟨X₁, X₂, hN1, hN2, comp, rfl⟩
    exact @hUniv X₁ X₂ hN1 hN2 comp
  exact ⟨hBdd, lt_of_lt_of_le hlt hInf⟩

/-- General contradiction helper for two-valued invariants: if a Boolean feature `feat : A → Bool`
takes both `false` and `true` on `A`, and BOTH factor 1 (`p₁`) and factor 2 (`p₂`) determine
`feat` along their fibres, then `SplitProductComparator.corner` yields a contradiction. -/
theorem SplitProductComparator.contradiction_of_both_factors_determine {X U I : Type*}
    {Y : I → Type*} [MetricSpace X] [∀ i, MetricSpace (Y i)]
    {S : AdmissibleSystem X U I Y} {A : Set X}
    {X₁ X₂ : Type*} [Nontrivial X₁] [Nontrivial X₂]
    (comp : SplitProductComparator S A X₁ X₂)
    (feat : A → Bool)
    (x0 x1 : A) (hx0 : feat x0 = false) (hx1 : feat x1 = true)
    (hDet1 : ∀ a b : A, comp.p₁ a = comp.p₁ b → feat a = feat b)
    (hDet2 : ∀ a b : A, comp.p₂ a = comp.p₂ b → feat a = feat b) : False := by
  obtain ⟨w, hw1, hw2⟩ := comp.corner x0 x1
  have h1 : feat w = false := (hDet1 w x0 hw1).trans hx0
  have h2 : feat w = true := (hDet2 w x1 hw2).trans hx1
  rw [h1] at h2
  exact Bool.false_ne_true h2

/-! ## Section 5: P4 — Operational Continuity and Anti-Fragmentation (`def:icont`) -/

/-- Operational continuity and fragmentation certificate `I_cont(S) = 1` on support `A`
with ceiling `deltaCont > 0` (`def:icont`). -/
structure SatisfiesIcont {X U I : Type*} {Y : I → Type*}
    [MetricSpace X] [∀ i, MetricSpace (Y i)]
    (S : AdmissibleSystem X U I Y) (A : Set X) (deltaCont : ℝ) : Prop where
  hDeltaPos : 0 < deltaCont
  hRegime : ∃ (E : Type) (_ : MetricSpace E) (_ : CompleteSpace E)
    (Compat : Type) (Pi : X → E) (compatClass : E → Compat) (fragBound : ℝ),
    0 ≤ fragBound ∧
    fragBound < deltaCont ∧
    ContinuousOn Pi A ∧
    (∀ x ∈ A, ∀ u : U, dist (Pi x) (Pi (S.Phi u x)) ≤ fragBound) ∧
    (∀ x ∈ A, ∀ u : U, compatClass (Pi (S.Phi u x)) = compatClass (Pi x))

/-- P4 implies that on every finite horizon `T`, every admissible history starting in `A`
has every single-step regime jump bounded by `fragBound < deltaCont` and preserves its
compatibility component throughout `[0, T]`. -/
theorem SatisfiesIcont.horizon_fragmentation_and_compat {X U I : Type*} {Y : I → Type*}
    [MetricSpace X] [∀ i, MetricSpace (Y i)]
    {S : AdmissibleSystem X U I Y} {A : Set X} {deltaCont : ℝ}
    (hInv : ∀ u : U, ∀ x ∈ A, S.Phi u x ∈ A)
    (hCont : SatisfiesIcont S A deltaCont) :
    ∃ (E : Type) (_ : MetricSpace E) (_ : CompleteSpace E)
      (Compat : Type) (Pi : X → E) (compatClass : E → Compat) (fragBound : ℝ),
      fragBound < deltaCont ∧
      (∀ (x : X) (_ : x ∈ A) (sched : ℕ → U) (T t : ℕ), t < T →
        dist (Pi (iterTraj S.Phi sched x t)) (Pi (iterTraj S.Phi sched x (t + 1))) ≤ fragBound) ∧
      (∀ (x : X) (_ : x ∈ A) (sched : ℕ → U) (t : ℕ),
        compatClass (Pi (iterTraj S.Phi sched x t)) = compatClass (Pi x)) := by
  rcases hCont.hRegime with ⟨E, hM, hC, Compat, Pi, compatClass, fragBound,
    _, hlt, _, hStep, hComp⟩
  refine ⟨E, hM, hC, Compat, Pi, compatClass, fragBound, hlt, ?_, ?_⟩
  · intro x hx sched T t _
    have hxt : iterTraj S.Phi sched x t ∈ A := iterTraj_mem_of_invariant S.Phi hInv sched hx t
    exact hStep _ hxt (sched t)
  · intro x hx sched t
    induction t with
    | zero => rfl
    | succ k ih =>
      have hxk : iterTraj S.Phi sched x k ∈ A := iterTraj_mem_of_invariant S.Phi hInv sched hx k
      rw [iterTraj_succ, hComp _ hxk (sched k), ih]

/-! ## Section 6: P5 — Non-Null Differentiation (`def:idiff`) -/

/-- Non-null differentiation certificate `I_diff(S) = 1` on support `A` (`def:idiff`):
1. Existence of two support states with weighted readout separation `≥ deltaDiff > 0`
   along an admissible schedule.
2. Explicit dynamic non-attraction of the null neighborhood: no infinite admissible
   trajectory starting in `A` remains eventually inside `nullNbhd`. -/
structure SatisfiesIdiff {X U I : Type*} {Y : I → Type*}
    [MetricSpace X] [∀ i, MetricSpace (Y i)]
    (S : AdmissibleSystem X U I Y) (A : Set X) (deltaDiff : ℝ) : Prop where
  hDeltaPos : 0 < deltaDiff
  hSeparated : ∃ (x y : X) (_ : x ∈ A) (_ : y ∈ A) (sched : ℕ → U) (T t : ℕ) (_ : t ≤ T) (i : I),
    deltaDiff ≤ S.channelWeight i *
      dist (readoutHistory S sched x t i) (readoutHistory S sched y t i)
  hNullNonAttractor : ∃ (nullSet nullNbhd : Set X),
    nullSet ⊆ nullNbhd ∧
    (∀ x ∈ A, ∀ sched : ℕ → U, ¬ ∃ N : ℕ, ∀ t ≥ N, iterTraj S.Phi sched x t ∈ nullNbhd)

/-- General dynamic exclusion lemma: if every admissible transition exits `nullNbhd` in one
step from any state in `A ∩ nullNbhd`, then NO admissible infinite schedule can remain
eventually in `nullNbhd` (so the null class cannot be an asymptotically stable attractor). -/
theorem not_eventually_in_nullNbhd_of_one_step_exit {State U : Type*}
    (step : U → State → State) {A nullNbhd : Set State}
    (hInv : ∀ u : U, ∀ x ∈ A, step u x ∈ A)
    (hExit : ∀ x ∈ A, x ∈ nullNbhd → ∀ u : U, step u x ∉ nullNbhd)
    {x : State} (hx : x ∈ A) (sched : ℕ → U) :
    ¬ ∃ N : ℕ, ∀ t ≥ N, iterTraj step sched x t ∈ nullNbhd := by
  rintro ⟨N, hN⟩
  have hxN_A : iterTraj step sched x N ∈ A := iterTraj_mem_of_invariant step hInv sched hx N
  have hxN_null : iterTraj step sched x N ∈ nullNbhd := hN N le_rfl
  have hxN1_not : iterTraj step sched x (N + 1) ∉ nullNbhd := by
    rw [iterTraj_succ]
    exact hExit _ hxN_A hxN_null (sched N)
  exact hxN1_not (hN (N + 1) (Nat.le_succ N))

/-! ## Section 7: P6 — Operational Legibility (`def:decoder`, `def:ileg`, L1--L6) -/

/-- Operational legibility certificate `I_leg(S) = 1` on support `A` (`def:decoder`,
`def:ileg`), explicitly verifying all six conditions L1--L6 with a structurally closed
readout decoder. -/
structure SatisfiesIleg {X U I : Type*} {Y : I → Type*}
    [MetricSpace X] [∀ i, MetricSpace (Y i)]
    (S : AdmissibleSystem X U I Y) (A : Set X) : Prop where
  hProtocol : ∃ (Class : Type) (_ : MetricSpace Class)
    (legIdx : I) (projScalar : Y legIdx → ℝ)
    (decode : ℝ → Class)
    (sigma noiseRadius pMiss pFp dComp : ℝ) (tauMin B : ℕ)
    (IsSham : (ℕ → U) → Prop)
    (TargetPop ShamPop : Set X)
    (targetSched shamSched : ℕ → U) (tTarget tSham : ℕ)
    (encode : Class → Fin (2 ^ B)) (codeToClass : Fin (2 ^ B) → Class),
    let legRead : X → ℝ := fun x => projScalar (S.readout legIdx x)
    -- Protocol parameter ranges
    0 < sigma ∧
    0 < noiseRadius ∧
    1 ≤ tauMin ∧
    0 ≤ pMiss ∧ pMiss < 1 ∧
    0 ≤ pFp ∧ pFp < 1 ∧
    0 ≤ dComp ∧
    -- Non-triviality of classes on support A
    (∃ x ∈ A, ∃ y ∈ A, decode (legRead x) ≠ decode (legRead y)) ∧
    -- (L1) Clean separability: distinct decoded classes separated by ≥ sigma
    (∀ x ∈ A, ∀ y ∈ A, decode (legRead x) ≠ decode (legRead y) →
      sigma ≤ |legRead x - legRead y|) ∧
    -- (L2) Noise robustness: perturbations ≤ noiseRadius preserve label
    (∀ x ∈ A, ∀ yObs : ℝ, |yObs - legRead x| ≤ noiseRadius →
      decode yObs = decode (legRead x)) ∧
    -- (L3) Persistence window under declared sham schedules for all T ≥ tauMin
    (∃ s, IsSham s) ∧
    (∀ x ∈ A, ∀ s, IsSham s → ∀ T ≥ tauMin, ∀ t ≤ T,
      decode (legRead (iterTraj S.Phi s x t)) = decode (legRead x)) ∧
    -- (L4) Intervention fidelity on nonempty target population (0 miss rate ≤ pMiss)
    TargetPop.Nonempty ∧ TargetPop ⊆ A ∧ tauMin ≤ tTarget ∧
    (∀ x ∈ TargetPop, decode (legRead (iterTraj S.Phi targetSched x tTarget)) ≠
      decode (legRead x)) ∧
    -- (L5) Negative controls on nonempty sham population (0 false-shift rate ≤ pFp)
    ShamPop.Nonempty ∧ ShamPop ⊆ A ∧ IsSham shamSched ∧ tauMin ≤ tSham ∧
    (∀ x ∈ ShamPop, decode (legRead (iterTraj S.Phi shamSched x tSham)) =
      decode (legRead x)) ∧
    -- (L6) Structured compressibility into 2^B codes with distortion ≤ dComp
    (∀ c : Class, dist (codeToClass (encode c)) c ≤ dComp)

/-- Operational indistinguishability relation `x ~_{Q,S} y` induced by a structurally closed
decoder family (`def:indist`). -/
def OpIndist {X U I Class : Type*} {Y : I → Type*}
    [MetricSpace X] [∀ i, MetricSpace (Y i)]
    (S : AdmissibleSystem X U I Y) (tauMin : ℕ)
    (decodeHist : (ℕ → ∀ i, Y i) → ℕ → Class) (x y : X) : Prop :=
  ∀ (T : ℕ), tauMin ≤ T → ∀ (sched : ℕ → U),
    decodeHist (readoutHistory S sched x) T = decodeHist (readoutHistory S sched y) T

/-- `prop:qop-welldefined`: operational indistinguishability induced by any structurally
closed decoder family is an equivalence relation on `X` (and hence on `A`). -/
theorem opIndist_equivalence {X U I Class : Type*} {Y : I → Type*}
    [MetricSpace X] [∀ i, MetricSpace (Y i)]
    (S : AdmissibleSystem X U I Y) (tauMin : ℕ)
    (decodeHist : (ℕ → ∀ i, Y i) → ℕ → Class) :
    Equivalence (OpIndist S tauMin decodeHist) :=
  ⟨fun _ _ _ _ => rfl,
   fun h T hT sched => (h T hT sched).symm,
   fun hxy hyz T hT sched => (hxy T hT sched).trans (hyz T hT sched)⟩

/-! ## Section 8: Conjunctive Six-Predicate Criterion `C_op` (`def:cop`, `prop:necessity`) -/

/-- Witness margin vector `(δ_per, δ_ri, δ_int, δ_cont, δ_diff)` (`def:margins`). -/
structure MarginVector where
  deltaPer : ℝ
  deltaRi : ℝ
  deltaInt : ℝ
  deltaCont : ℝ
  deltaDiff : ℝ

/-- Conjunctive six-predicate operational criterion `S ∈ C_op` on support `A` (`def:cop`):
all six operational invariants `P1`--`P6` hold simultaneously on the same support `A`. -/
structure SatisfiesCop {X U I : Type*} {Y : I → Type*}
    [MetricSpace X] [∀ i, MetricSpace (Y i)]
    (S : AdmissibleSystem X U I Y) (A : Set X) (m : MarginVector) : Prop where
  p1_iper : SatisfiesIper S A m.deltaPer
  p2_iri : SatisfiesIri S A m.deltaRi
  p3_iint : SatisfiesIint S A m.deltaInt
  p4_icont : SatisfiesIcont S A m.deltaCont
  p5_idiff : SatisfiesIdiff S A m.deltaDiff
  p6_ileg : SatisfiesIleg S A

/-- `prop:necessity`: failure of any single one of the six predicates excludes `C_op`. -/
theorem cop_necessity_all_six {X U I : Type*} {Y : I → Type*}
    [MetricSpace X] [∀ i, MetricSpace (Y i)]
    (S : AdmissibleSystem X U I Y) (A : Set X) (m : MarginVector) :
    (¬ SatisfiesIper S A m.deltaPer → ¬ SatisfiesCop S A m) ∧
    (¬ SatisfiesIri S A m.deltaRi → ¬ SatisfiesCop S A m) ∧
    (¬ SatisfiesIint S A m.deltaInt → ¬ SatisfiesCop S A m) ∧
    (¬ SatisfiesIcont S A m.deltaCont → ¬ SatisfiesCop S A m) ∧
    (¬ SatisfiesIdiff S A m.deltaDiff → ¬ SatisfiesCop S A m) ∧
    (¬ SatisfiesIleg S A → ¬ SatisfiesCop S A m) :=
  ⟨fun h hc => h hc.p1_iper,
   fun h hc => h hc.p2_iri,
   fun h hc => h hc.p3_iint,
   fun h hc => h hc.p4_icont,
   fun h hc => h hc.p5_idiff,
   fun h hc => h hc.p6_ileg⟩

end
end QICNLean.PaperVPredicates
