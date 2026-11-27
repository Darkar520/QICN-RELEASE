import QICNLean.QICNPaperVPredicates
import QICNLean.QICNBridgeTowerSixPredicates
import QICNLean.QICNBridgeBidirectional
import Mathlib.Topology.Compactness.Compact
import Mathlib.Topology.MetricSpace.Basic
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.NormNum
import Mathlib.Tactic.Ring
import Mathlib.Tactic.Positivity

/-!
Copyright (c) 2026 QICN-FRAMEWORK. All rights reserved.

# Complete Bidirectional Core--Port Small-Gain & Global Operational Certificate (Paper IX)

Closes `paper9:theorem:thm-bridge-bidirectional-small-gain` (`EXACT_MATCH` 1:1) by
defining the concrete bidirectional indexed quartic port plant (`def:bridge-bidirectional-plant`,
`def:bridge-indexed-quartic-plant`, `prop:bridge-prefix-coupling-safety`) on
`A_bi = A × [-1, 1]^4` and `X_bi = X × [-2, 2]^4` with exact constants
(`α = 1/8, β = h = 1/4, χ = 1/8, κ = 1/8, ζ = 1/128, η = 1/8`, `L_0 = (I + J)/2`,
`Q, R ∈ {I, Q_+}`), and proving directly from the structural equations:
1. Exact support invariance (`497/512 < 1`, `3/4 < 1`, `|z_2^self'| < 1/4`) and ambient
   totality (`115/64 < 2`).
2. Exact port Lipschitz bound `≤ 105/128` on common `(b_8, σ)` fibres, coupled small-gain
   matrix `M_bi = [[1/2, 4 ε_fb], [2 η_θ, 105/128]]` (`Q = 109/128 < 7/8`), and concrete
   iterated perturbation inequality `D_n ≤ Q^n D_0 + ∑_{j=0}^{n-1} Q^{n-1-j} δ_j`.
3. Genuine universal (`∀`) global split-product infimum `e_* ≥ 1/39366 > 1/78732 = δ_int`
   over all 7 fixed channels WITH active feedback gains (`0 ≤ ε_fb ≤ 1/128`,
   `0 ≤ η_θ ≤ 1/64`), including constructive sector non-emptiness.
4. Complete verification of all six Paper V operational predicates (`P1`--`P6`, `C_op`) on
   `A_bi` with step bound `≤ 2/3` and active-gain sham attractor convergence.
-/

namespace QICNLean.BridgeBidirectionalComplete

open Set Filter MeasureTheory
open scoped Topology
open QICNLean.PaperVPredicates
open QICNLean.BridgeEquivariant
open QICNLean.BridgeBidirectional
open QICNLean.HilbertCompactSpectrum
open QICNLean.BridgeTowerSixPredicates

noncomputable section

/-! ## Section 1: Metric Space, Compact Port Cube `[-1, 1]^4`, and Ambient Cube `[-2, 2]^4` -/

theorem portDist_self (p : PortState) : portDist p p = 0 := by
  simp [portDist]

theorem portDist_symm (p q : PortState) : portDist p q = portDist q p := by
  unfold portDist
  rw [abs_sub_comm p.b₁ q.b₁, abs_sub_comm p.b₂ q.b₂,
    abs_sub_comm p.w₁ q.w₁, abs_sub_comm p.w₂ q.w₂]

theorem portDist_triangle (p q r : PortState) : portDist p r ≤ portDist p q + portDist q r := by
  unfold portDist
  have hb1 : |p.b₁ - r.b₁| ≤ |p.b₁ - q.b₁| + |q.b₁ - r.b₁| := abs_sub_le _ _ _
  have hb2 : |p.b₂ - r.b₂| ≤ |p.b₂ - q.b₂| + |q.b₂ - r.b₂| := abs_sub_le _ _ _
  have hw1 : |p.w₁ - r.w₁| ≤ |p.w₁ - q.w₁| + |q.w₁ - r.w₁| := abs_sub_le _ _ _
  have hw2 : |p.w₂ - r.w₂| ≤ |p.w₂ - q.w₂| + |q.w₂ - r.w₂| := abs_sub_le _ _ _
  have hm :
      max (max |p.b₁ - r.b₁| |p.b₂ - r.b₂|) (max |p.w₁ - r.w₁| |p.w₂ - r.w₂|) ≤
      max (max |p.b₁ - q.b₁| |p.b₂ - q.b₂|) (max |p.w₁ - q.w₁| |p.w₂ - q.w₂|) +
      max (max |q.b₁ - r.b₁| |q.b₂ - r.b₂|) (max |q.w₁ - r.w₁| |q.w₂ - r.w₂|) := by
    apply max_le
    · apply max_le
      · exact hb1.trans (add_le_add ((le_max_left _ _).trans (le_max_left _ _))
          ((le_max_left _ _).trans (le_max_left _ _)))
      · exact hb2.trans (add_le_add ((le_max_right _ _).trans (le_max_left _ _))
          ((le_max_right _ _).trans (le_max_left _ _)))
    · apply max_le
      · exact hw1.trans (add_le_add ((le_max_left _ _).trans (le_max_right _ _))
          ((le_max_left _ _).trans (le_max_right _ _)))
      · exact hw2.trans (add_le_add ((le_max_right _ _).trans (le_max_right _ _))
          ((le_max_right _ _).trans (le_max_right _ _)))
  linarith

theorem portDist_eq_zero_iff (p q : PortState) : portDist p q = 0 ↔ p = q := by
  constructor
  · intro h0
    unfold portDist at h0
    have hm0 : max (max |p.b₁ - q.b₁| |p.b₂ - q.b₂|) (max |p.w₁ - q.w₁| |p.w₂ - q.w₂|) = 0 := by
      linarith
    have hb1 : |p.b₁ - q.b₁| ≤ 0 := hm0 ▸ (le_max_left _ _).trans (le_max_left _ _)
    have hb2 : |p.b₂ - q.b₂| ≤ 0 := hm0 ▸ (le_max_right _ _).trans (le_max_left _ _)
    have hw1 : |p.w₁ - q.w₁| ≤ 0 := hm0 ▸ (le_max_left _ _).trans (le_max_right _ _)
    have hw2 : |p.w₂ - q.w₂| ≤ 0 := hm0 ▸ (le_max_right _ _).trans (le_max_right _ _)
    cases p; cases q
    dsimp only at hb1 hb2 hw1 hw2
    congr 1
    · exact sub_eq_zero.mp (abs_nonpos_iff.mp hb1)
    · exact sub_eq_zero.mp (abs_nonpos_iff.mp hb2)
    · exact sub_eq_zero.mp (abs_nonpos_iff.mp hw1)
    · exact sub_eq_zero.mp (abs_nonpos_iff.mp hw2)
  · rintro rfl; exact portDist_self _

instance : MetricSpace PortState where
  dist := portDist
  dist_self := portDist_self
  dist_comm := portDist_symm
  dist_triangle := portDist_triangle
  eq_of_dist_eq_zero h := (portDist_eq_zero_iff _ _).mp h

theorem portState_dist_eq (p q : PortState) : dist p q = portDist p q := rfl

theorem portDist_b1_le (p q : PortState) : |p.b₁ - q.b₁| ≤ 4 * portDist p q := by
  unfold portDist
  have h1 := le_max_left |p.b₁ - q.b₁| |p.b₂ - q.b₂|
  have h2 := le_max_left (max |p.b₁ - q.b₁| |p.b₂ - q.b₂|) (max |p.w₁ - q.w₁| |p.w₂ - q.w₂|)
  linarith

theorem portDist_b2_le (p q : PortState) : |p.b₂ - q.b₂| ≤ 4 * portDist p q := by
  unfold portDist
  have h1 := le_max_right |p.b₁ - q.b₁| |p.b₂ - q.b₂|
  have h2 := le_max_left (max |p.b₁ - q.b₁| |p.b₂ - q.b₂|) (max |p.w₁ - q.w₁| |p.w₂ - q.w₂|)
  linarith

theorem portDist_w1_le (p q : PortState) : |p.w₁ - q.w₁| ≤ 4 * portDist p q := by
  unfold portDist
  have h1 := le_max_left |p.w₁ - q.w₁| |p.w₂ - q.w₂|
  have h2 := le_max_right (max |p.b₁ - q.b₁| |p.b₂ - q.b₂|) (max |p.w₁ - q.w₁| |p.w₂ - q.w₂|)
  linarith

theorem portDist_w2_le (p q : PortState) : |p.w₂ - q.w₂| ≤ 4 * portDist p q := by
  unfold portDist
  have h1 := le_max_right |p.w₁ - q.w₁| |p.w₂ - q.w₂|
  have h2 := le_max_right (max |p.b₁ - q.b₁| |p.b₂ - q.b₂|) (max |p.w₁ - q.w₁| |p.w₂ - q.w₂|)
  linarith

/-- Zero port state `(0, 0, 0, 0)`. -/
def zeroPort : PortState := ⟨0, 0, 0, 0⟩

/-- Invariant port cube `[-1, 1]^4` and ambient port cube `[-2, 2]^4`. -/
def portCube : Set PortState :=
  { p : PortState | |p.b₁| ≤ 1 ∧ |p.b₂| ≤ 1 ∧ |p.w₁| ≤ 1 ∧ |p.w₂| ≤ 1 }

def portAmbientCube : Set PortState :=
  { p : PortState | |p.b₁| ≤ 2 ∧ |p.b₂| ≤ 2 ∧ |p.w₁| ≤ 2 ∧ |p.w₂| ≤ 2 }

theorem zeroPort_mem_portCube : zeroPort ∈ portCube := by
  simp [portCube, zeroPort]

theorem portCube_subset_ambient : portCube ⊆ portAmbientCube := fun _ ⟨h1, h2, h3, h4⟩ =>
  ⟨by linarith, by linarith, by linarith, by linarith⟩

/-- Continuous parametrization of `PortState` from `ℝ⁴`, giving completeness and compactness
of `portCube`. -/
def tupleToPort (t : (ℝ × ℝ) × (ℝ × ℝ)) : PortState :=
  ⟨t.1.1, t.1.2, t.2.1, t.2.2⟩

theorem continuous_tupleToPort : Continuous tupleToPort := by
  rw [continuous_iff_continuousAt]
  intro t
  rw [Metric.continuousAt_iff]
  intro ε hε
  refine ⟨4 * ε, by positivity, fun s hs => ?_⟩
  have h1 : |s.1.1 - t.1.1| < 4 * ε := by
    have := ((le_max_left _ _).trans (le_max_left _ _) : dist s.1.1 t.1.1 ≤ dist s t)
    rw [Real.dist_eq] at this; linarith
  have h2 : |s.1.2 - t.1.2| < 4 * ε := by
    have := ((le_max_right _ _).trans (le_max_left _ _) : dist s.1.2 t.1.2 ≤ dist s t)
    rw [Real.dist_eq] at this; linarith
  have h3 : |s.2.1 - t.2.1| < 4 * ε := by
    have := ((le_max_left _ _).trans (le_max_right _ _) : dist s.2.1 t.2.1 ≤ dist s t)
    rw [Real.dist_eq] at this; linarith
  have h4 : |s.2.2 - t.2.2| < 4 * ε := by
    have := ((le_max_right _ _).trans (le_max_right _ _) : dist s.2.2 t.2.2 ≤ dist s t)
    rw [Real.dist_eq] at this; linarith
  rw [portState_dist_eq]
  unfold portDist tupleToPort
  have hm : max (max |s.1.1 - t.1.1| |s.1.2 - t.1.2|) (max |s.2.1 - t.2.1| |s.2.2 - t.2.2|) < 4 * ε :=
    max_lt (max_lt h1 h2) (max_lt h3 h4)
  linarith

theorem isCompact_portCube : IsCompact portCube := by
  let S : Set ((ℝ × ℝ) × (ℝ × ℝ)) :=
    (Set.Icc (-1 : ℝ) 1 ×ˢ Set.Icc (-1 : ℝ) 1) ×ˢ (Set.Icc (-1 : ℝ) 1 ×ˢ Set.Icc (-1 : ℝ) 1)
  have hScomp : IsCompact S := (isCompact_Icc.prod isCompact_Icc).prod (isCompact_Icc.prod isCompact_Icc)
  have hImg : portCube = tupleToPort '' S := by
    ext p
    constructor
    · rintro ⟨h1, h2, h3, h4⟩
      refine ⟨((p.b₁, p.b₂), (p.w₁, p.w₂)), ⟨⟨abs_le.mp h1, abs_le.mp h2⟩, ⟨abs_le.mp h3, abs_le.mp h4⟩⟩, ?_⟩
      cases p; rfl
    · rintro ⟨⟨⟨b1, b2⟩, ⟨w1, w2⟩⟩, ⟨⟨h1, h2⟩, ⟨h3, h4⟩⟩, rfl⟩
      exact ⟨abs_le.mpr h1, abs_le.mpr h2, abs_le.mpr h3, abs_le.mpr h4⟩
  rw [hImg]
  exact hScomp.image continuous_tupleToPort

instance : CompactSpace { p : PortState // p ∈ portCube } :=
  isCompact_iff_compactSpace.mp isCompact_portCube

instance : Nontrivial { p : PortState // p ∈ portCube } :=
  ⟨⟨⟨zeroPort, zeroPort_mem_portCube⟩,
    ⟨⟨1, 0, 0, 0⟩, by simp [portCube]⟩,
    fun h => by
      have hb := congrArg (fun q : { p : PortState // p ∈ portCube } => q.1.b₁) h
      norm_num [zeroPort] at hb⟩⟩

/-- Complete metric equivalence between `PortState` and `(ℝ × ℝ) × (ℝ × ℝ)` gives
`CompleteSpace PortState` (used for P4 complete regime codomain). -/
instance : CompleteSpace PortState :=
  Metric.complete_of_cauchySeq_tendsto fun u hu => by
    have hComp : ∀ (proj : PortState → ℝ),
        (∀ p q, |proj p - proj q| ≤ 4 * dist p q) →
        ∃ l : ℝ, Tendsto (fun n => proj (u n)) atTop (𝓝 l) := by
      intro proj hLip
      have hCau : CauchySeq (fun n => proj (u n)) := by
        rw [Metric.cauchySeq_iff] at hu ⊢
        intro ε hε
        obtain ⟨N, hN⟩ := hu (ε / 4) (by positivity)
        refine ⟨N, fun m hm n hn => ?_⟩
        rw [Real.dist_eq]
        have h1 := hLip (u m) (u n)
        have h2 := hN m hm n hn
        linarith
      exact cauchySeq_tendsto_of_complete hCau
    obtain ⟨lb1, hb1⟩ := hComp PortState.b₁ fun p q => portDist_b1_le p q
    obtain ⟨lb2, hb2⟩ := hComp PortState.b₂ fun p q => portDist_b2_le p q
    obtain ⟨lw1, hw1⟩ := hComp PortState.w₁ fun p q => portDist_w1_le p q
    obtain ⟨lw2, hw2⟩ := hComp PortState.w₂ fun p q => portDist_w2_le p q
    refine ⟨⟨lb1, lb2, lw1, lw2⟩, ?_⟩
    have hProd : Tendsto (fun n => (((u n).b₁, (u n).b₂), ((u n).w₁, (u n).w₂)))
        atTop (𝓝 ((lb1, lb2), (lw1, lw2))) :=
      (hb1.prodMk_nhds hb2).prodMk_nhds (hw1.prodMk_nhds hw2)
    have hCont := continuous_tupleToPort.continuousAt.tendsto.comp hProd
    exact hCont.congr fun n => by dsimp only [Function.comp, tupleToPort]

/-! ## Section 2: Concrete Bidirectional Plant Equations (`def:bridge-bidirectional-plant`) -/

/-- Projection operator `I` (`sel = false`) or `Q_+ = (1/2)[[1,1],[1,1]]` (`sel = true`). -/
def applyProj (sel : Bool) (x y : ℝ) : ℝ × ℝ :=
  if sel then ((x + y) / 2, (x + y) / 2) else (x, y)

/-- Basic bidirectional D-step command combining the core D-step with the indexed quartic
port settings (`evalOn`, `Qsel`, `Rsel`, `uSel`, `|g| ≤ 1`, `ab, d ∈ [-1/4, 1/4]^2`). -/
structure BiDCmd where
  u : CirclePt
  q : ℤ
  hq : q = -1 ∨ q = 0 ∨ q = 1
  v : Hilb2
  hv : v ∈ hilbBox
  sw : Option (Fin 6 × Bool)
  evalOn : Bool
  Qsel : Bool
  Rsel : Bool
  uSel : Bool
  g : ℝ
  hg : |g| ≤ 1
  ab₁ : ℝ
  ab₂ : ℝ
  hab₁ : |ab₁| ≤ 1 / 4
  hab₂ : |ab₂| ≤ 1 / 4
  d₁ : ℝ
  d₂ : ℝ
  hd₁ : |d₁| ≤ 1 / 4
  hd₂ : |d₂| ≤ 1 / 4

/-- Full command alphabet of the bidirectional plant: active-gain D-steps (`dStep`) and
native standalone head-flip (`headFlip`, Paper IX lines 2204--2205). -/
inductive BiCmd where
  | dStep (c : BiDCmd)
  | headFlip

/-- Basic sham D-command (`D_{0,0,0}`, evaluation off, `Q = I`, `g = 1`, zero port inputs). -/
def biShamDCmd : BiDCmd :=
  ⟨circleZero, 0, Or.inr (Or.inl rfl), 0, hilbBox_zero_mem, none,
   false, false, false, false, 1, by norm_num,
   0, 0, by norm_num, by norm_num, 0, 0, by norm_num, by norm_num⟩

/-- Signed core phase probe D-command `D_{0, q, 0}` (`q ∈ {-1, 1}`, evaluation off, zero ports). -/
def biProbeDCmd (q : ℤ) (hq : q = -1 ∨ q = 0 ∨ q = 1) : BiDCmd :=
  ⟨circleZero, q, hq, 0, hilbBox_zero_mem, none,
   false, false, false, false, 1, by norm_num,
   0, 0, by norm_num, by norm_num, 0, 0, by norm_num, by norm_num⟩

/-- Opposite-port pulse D-command for Case 2 washout protocol (`evalOn = false`, `Q = I`, `g = 1`). -/
def biPulseDCmd (ab₁ ab₂ d₁ d₂ : ℝ)
    (hab₁ : |ab₁| ≤ 1 / 4) (hab₂ : |ab₂| ≤ 1 / 4)
    (hd₁ : |d₁| ≤ 1 / 4) (hd₂ : |d₂| ≤ 1 / 4) : BiDCmd :=
  ⟨circleZero, 0, Or.inr (Or.inl rfl), 0, hilbBox_zero_mem, none,
   false, false, false, false, 1, by norm_num,
   ab₁, ab₂, hab₁, hab₂, d₁, d₂, hd₁, hd₂⟩

/-- Evaluative quartic force `f_η(e, b)` of `def:bridge-indexed-quartic-plant` and
`prop:bridge-prefix-coupling-safety` (`χ = 1/8, κ = 1/8, ζ = 1/128, η = 1/8`, `r_d = 2 b_8 - 1`). -/
def evalForce (c : BiDCmd) (b7 : Bool) (e₁ e₂ : ℝ) : ℝ × ℝ :=
  if c.evalOn then
    let re := applyProj c.Rsel e₁ e₂
    let rd : ℝ := if b7 then 1 else -1
    let nl : ℝ := (1 / 8 : ℝ) * re.1 * re.2 +
      (1 / 128 : ℝ) * (1 + (1 / 8 : ℝ) * rd) * re.1 ^ 2 * re.2 ^ 2
    ((1 / 8 : ℝ) * ((re.1 - re.2) / 2 + if c.uSel then 0 else nl),
     (1 / 8 : ℝ) * ((re.1 + re.2) / 2 + if c.uSel then nl else 0))
  else (0, 0)

/-- Nominal port update `(b'_port, w')` before the bidirectional phase-sensing arrow `η_θ sin(2πθ)`. -/
def nominalPortStep (c : BiDCmd) (b7 b8 : Bool) (p : PortState) : PortState :=
  let σ : ℝ := if b8 then 1 else -1
  let qw := applyProj c.Qsel p.w₁ p.w₂
  let e₁ := σ * qw.1 - p.b₁
  let e₂ := σ * qw.2 - p.b₂
  let f := evalForce c b7 e₁ e₂
  let wNext := applyProj c.Qsel
    ((1 / 8 : ℝ) * p.w₁ + (1 / 4 : ℝ) * c.g * σ * p.b₁ + c.d₁)
    ((1 / 8 : ℝ) * p.w₂ + (1 / 4 : ℝ) * c.g * σ * p.b₂ + c.d₂)
  ⟨(1 / 8 : ℝ) * p.b₁ + (1 / 4 : ℝ) * σ * qw.1 + f.1 + c.ab₁,
   (1 / 8 : ℝ) * p.b₂ + (1 / 4 : ℝ) * σ * qw.2 + f.2 + c.ab₂,
   wNext.1, wNext.2⟩

/-- Bidirectional port update adding `+ η_θ sin(2πθ) e₁` to body coordinate `b₁`. -/
def biPortStep (ηθ : ℝ) (c : BiDCmd) (θ : CirclePt) (b7 b8 : Bool) (p : PortState) : PortState :=
  let nom := nominalPortStep c b7 b8 p
  ⟨nom.b₁ + ηθ * Real.sin (2 * Real.pi * θ.val), nom.b₂, nom.w₁, nom.w₂⟩

/-- Self-coordinate Hilbert feedback vector `singleBlock 1 (ε_fb a_2 b_1^port / 4)` in port `L`
(`b8 = true`) or `R` (`b8 = false`), with `a_2 = boxRadius 1 = 1/4`. -/
def hilbPortFeedback (εfb : ℝ) (b8 : Bool) (b1Port : ℝ) : Hilb2 :=
  let amt : ℝ := εfb * (1 / 4 : ℝ) * b1Port / 4
  singleBlock 1 (if b8 then mkPairR amt 0 else mkPairR 0 amt)

/-- Concrete bidirectional core D-step (`def:bridge-bidirectional-plant`):
- `θ' = θ_D + ε_fb σ w_1 (mod 1)`
- `b' = asymScriptWrite sw (asymShift b)`
- `z' = z_D + hilbPortFeedback ε_fb b_8 b_1^port`. -/
def biCoreDStep (εfb : ℝ) (c : BiDCmd) (x : AsymCoreState) (p : PortState) : AsymCoreState :=
  let σ : ℝ := if x.b.bits 8 then 1 else -1
  let b1 : ℝ := if x.b.bits 0 then 1 else 0
  { θ := wrapCircle (c.u.val + (c.q : ℝ) * (1 / 32 : ℝ) * (b1 + ellFun x.z / 4) +
      εfb * σ * p.w₁)
    b := ⟨asymScriptWrite c.sw (asymShift x.b.bits)⟩
    z := asymHilbStep (x.b.bits 8) x.θ.val c.v x.z + hilbPortFeedback εfb (x.b.bits 8) p.b₁ }

/-- Full core-port state `BiCoreState = AsymCoreState × PortState` and ambient state
`BiAmbient = AsymAmbient × PortState`. -/
abbrev BiCoreState := AsymCoreState × PortState
abbrev BiAmbient := AsymAmbient × PortState

def biSupport : Set BiAmbient := asymSupport ×ˢ portCube
def biCollapseSet : Set BiAmbient := { s : BiAmbient | s.1 ∈ asymCollapseSet }

theorem isCompact_biSupport : IsCompact biSupport :=
  isCompact_asymSupport.prod isCompact_portCube

/-- Complete bidirectional transition on `BiCoreState` for `BiCmd`. -/
def biCoreStep (εfb ηθ : ℝ) : BiCmd → BiCoreState → BiCoreState
  | BiCmd.dStep c, (x, p) =>
    (biCoreDStep εfb c x p, biPortStep ηθ c x.θ (x.b.bits 7) (x.b.bits 8) p)
  | BiCmd.headFlip, (x, p) =>
    (⟨x.θ, ⟨headFlip x.b.bits⟩, x.z⟩, p)

/-- Complete bidirectional transition on `BiAmbient` extending `biCoreStep` via `embedCore`. -/
def biAmbientStep (εfb ηθ : ℝ) (cmd : BiCmd) (s : BiAmbient) : BiAmbient :=
  let next := biCoreStep εfb ηθ cmd (s.1.2, s.2)
  (embedCore next.1, next.2)

/-! ## Section 3: Direct Proof of Support Invariance (`497/512 < 1`, `3/4 < 1`, `115/64 < 2`)
and Exact Port Lipschitz Constant `≤ 105/128` (`prop:bridge-prefix-coupling-safety`) -/

private lemma applyProj_abs_le (sel : Bool) {x y r : ℝ} (hx : |x| ≤ r) (hy : |y| ≤ r) :
    |(applyProj sel x y).1| ≤ r ∧ |(applyProj sel x y).2| ≤ r := by
  cases sel
  · exact ⟨hx, hy⟩
  · have havg : |(x + y) / 2| ≤ r := by
      rw [abs_div, abs_of_pos (by norm_num : (0 : ℝ) < 2)]
      linarith [abs_add_le x y]
    exact ⟨havg, havg⟩

private lemma applyProj_sub (sel : Bool) (x y x' y' : ℝ) :
    (applyProj sel x y).1 - (applyProj sel x' y').1 = (applyProj sel (x - x') (y - y')).1 ∧
    (applyProj sel x y).2 - (applyProj sel x' y').2 = (applyProj sel (x - x') (y - y')).2 := by
  cases sel <;> constructor <;> simp [applyProj] <;> ring

/-- Direct linear body bound for `(1/8) b + (1/4) σ Q w + (1/8) L_0 R (σ Q w - b)`:
for ANY `b₁, b₂, sw₁, sw₂` bounded in magnitude by `r ≥ 0` and ANY `Rsel : Bool`,
both linear body coordinates have magnitude at most `(1 / 2) * r`. -/
private lemma body_linear_bound (Rsel : Bool) (b₁ b₂ sw₁ sw₂ r : ℝ) (hr : 0 ≤ r)
    (hb₁ : |b₁| ≤ r) (hb₂ : |b₂| ≤ r) (hw₁ : |sw₁| ≤ r) (hw₂ : |sw₂| ≤ r) :
    let re := applyProj Rsel (sw₁ - b₁) (sw₂ - b₂)
    |(1 / 8 : ℝ) * b₁ + (1 / 4 : ℝ) * sw₁ + (1 / 8 : ℝ) * ((re.1 - re.2) / 2)| ≤ (1 / 2 : ℝ) * r ∧
    |(1 / 8 : ℝ) * b₂ + (1 / 4 : ℝ) * sw₂ + (1 / 8 : ℝ) * ((re.1 + re.2) / 2)| ≤ (1 / 2 : ℝ) * r := by
  intro re
  cases Rsel
  · -- R = I: row1 = (1/16)(b₁ + b₂) + (5/16) sw₁ - (1/16) sw₂ (L1 norm = 1/2)
    --        row2 = (-1/16) b₁ + (1/16) b₂ + (1/16) sw₁ + (5/16) sw₂ (L1 norm = 1/2)
    have h1 : (1 / 8 : ℝ) * b₁ + (1 / 4 : ℝ) * sw₁ + (1 / 8 : ℝ) * (((sw₁ - b₁) - (sw₂ - b₂)) / 2) =
        (1 / 16 : ℝ) * b₁ + (1 / 16 : ℝ) * b₂ + (5 / 16 : ℝ) * sw₁ + (-(1 / 16 : ℝ)) * sw₂ := by ring
    have h2 : (1 / 8 : ℝ) * b₂ + (1 / 4 : ℝ) * sw₂ + (1 / 8 : ℝ) * (((sw₁ - b₁) + (sw₂ - b₂)) / 2) =
        (-(1 / 16 : ℝ)) * b₁ + (1 / 16 : ℝ) * b₂ + (1 / 16 : ℝ) * sw₁ + (5 / 16 : ℝ) * sw₂ := by ring
    dsimp [re, applyProj]
    rw [h1, h2]
    constructor
    · have ht1 := abs_add_le ((1 / 16 : ℝ) * b₁ + (1 / 16 : ℝ) * b₂ + (5 / 16 : ℝ) * sw₁)
        ((-(1 / 16 : ℝ)) * sw₂)
      have ht2 := abs_add_le ((1 / 16 : ℝ) * b₁ + (1 / 16 : ℝ) * b₂) ((5 / 16 : ℝ) * sw₁)
      have ht3 := abs_add_le ((1 / 16 : ℝ) * b₁) ((1 / 16 : ℝ) * b₂)
      simp only [abs_mul, abs_neg, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 16),
        abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 5 / 16)] at ht1 ht2 ht3
      linarith
    · have ht1 := abs_add_le ((-(1 / 16 : ℝ)) * b₁ + (1 / 16 : ℝ) * b₂ + (1 / 16 : ℝ) * sw₁)
        ((5 / 16 : ℝ) * sw₂)
      have ht2 := abs_add_le ((-(1 / 16 : ℝ)) * b₁ + (1 / 16 : ℝ) * b₂) ((1 / 16 : ℝ) * sw₁)
      have ht3 := abs_add_le ((-(1 / 16 : ℝ)) * b₁) ((1 / 16 : ℝ) * b₂)
      simp only [abs_mul, abs_neg, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 16),
        abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 5 / 16)] at ht1 ht2 ht3
      linarith
  · -- R = Q_+: re.1 = re.2 = ((sw₁ + sw₂) - (b₁ + b₂)) / 2
    --          row1 = (1/8) b₁ + (1/4) sw₁ (L1 = 3/8 ≤ 1/2)
    --          row2 = (-1/16) b₁ + (1/16) b₂ + (1/16) sw₁ + (5/16) sw₂ (L1 = 1/2)
    have h1 : (1 / 8 : ℝ) * b₁ + (1 / 4 : ℝ) * sw₁ +
        (1 / 8 : ℝ) * (((sw₁ - b₁ + (sw₂ - b₂)) / 2 - (sw₁ - b₁ + (sw₂ - b₂)) / 2) / 2) =
        (1 / 8 : ℝ) * b₁ + (1 / 4 : ℝ) * sw₁ := by ring
    have h2 : (1 / 8 : ℝ) * b₂ + (1 / 4 : ℝ) * sw₂ +
        (1 / 8 : ℝ) * (((sw₁ - b₁ + (sw₂ - b₂)) / 2 + (sw₁ - b₁ + (sw₂ - b₂)) / 2) / 2) =
        (-(1 / 16 : ℝ)) * b₁ + (1 / 16 : ℝ) * b₂ + (1 / 16 : ℝ) * sw₁ + (5 / 16 : ℝ) * sw₂ := by ring
    dsimp [re, applyProj]
    rw [h1, h2]
    constructor
    · have ht := abs_add_le ((1 / 8 : ℝ) * b₁) ((1 / 4 : ℝ) * sw₁)
      simp only [abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 8),
        abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 4)] at ht
      linarith
    · have ht1 := abs_add_le ((-(1 / 16 : ℝ)) * b₁ + (1 / 16 : ℝ) * b₂ + (1 / 16 : ℝ) * sw₁)
        ((5 / 16 : ℝ) * sw₂)
      have ht2 := abs_add_le ((-(1 / 16 : ℝ)) * b₁ + (1 / 16 : ℝ) * b₂) ((1 / 16 : ℝ) * sw₁)
      have ht3 := abs_add_le ((-(1 / 16 : ℝ)) * b₁) ((1 / 16 : ℝ) * b₂)
      simp only [abs_mul, abs_neg, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 16),
        abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 5 / 16)] at ht1 ht2 ht3
      linarith

/-- Direct proof of `prop:bridge-prefix-coupling-safety` amplitude bounds on both the
invariant port cube `[-1, 1]^4` (`489/512`, `3/4`) and ambient cube `[-2, 2]^4` (`57/32`). -/
theorem nominalPortStep_bounds (c : BiDCmd) (b7 b8 : Bool) (p : PortState) :
    (p ∈ portCube →
      |(nominalPortStep c b7 b8 p).b₁| ≤ 489 / 512 ∧
      |(nominalPortStep c b7 b8 p).b₂| ≤ 489 / 512 ∧
      |(nominalPortStep c b7 b8 p).w₁| ≤ 3 / 4 ∧
      |(nominalPortStep c b7 b8 p).w₂| ≤ 3 / 4) ∧
    (p ∈ portAmbientCube →
      |(nominalPortStep c b7 b8 p).b₁| ≤ 57 / 32 ∧
      |(nominalPortStep c b7 b8 p).b₂| ≤ 57 / 32) := by
  have hσ_abs : |(if b8 then (1 : ℝ) else -1)| = 1 := by cases b8 <;> norm_num
  have hrd_le : |1 + (1 / 8 : ℝ) * (if b7 then (1 : ℝ) else -1)| ≤ 9 / 8 := by
    cases b7 <;> norm_num
  have hCommon : ∀ (R : ℝ), 0 ≤ R →
      |p.b₁| ≤ R → |p.b₂| ≤ R → |p.w₁| ≤ R → |p.w₂| ≤ R →
      |(nominalPortStep c b7 b8 p).b₁| ≤ (1 / 2 : ℝ) * R + (1 / 16 : ℝ) * R ^ 2 +
        (9 / 512 : ℝ) * R ^ 4 + 1 / 4 ∧
      |(nominalPortStep c b7 b8 p).b₂| ≤ (1 / 2 : ℝ) * R + (1 / 16 : ℝ) * R ^ 2 +
        (9 / 512 : ℝ) * R ^ 4 + 1 / 4 ∧
      |(nominalPortStep c b7 b8 p).w₁| ≤ (3 / 8 : ℝ) * R + 1 / 4 ∧
      |(nominalPortStep c b7 b8 p).w₂| ≤ (3 / 8 : ℝ) * R + 1 / 4 := by
    intro R hR hb1 hb2 hw1 hw2
    set σ : ℝ := if b8 then 1 else -1
    have hqw := applyProj_abs_le c.Qsel hw1 hw2
    have hsw1 : |σ * (applyProj c.Qsel p.w₁ p.w₂).1| ≤ R := by
      rw [abs_mul, hσ_abs, one_mul]; exact hqw.1
    have hsw2 : |σ * (applyProj c.Qsel p.w₁ p.w₂).2| ≤ R := by
      rw [abs_mul, hσ_abs, one_mul]; exact hqw.2
    have he1 : |σ * (applyProj c.Qsel p.w₁ p.w₂).1 - p.b₁| ≤ 2 * R :=
      (abs_sub _ _).trans (by linarith)
    have he2 : |σ * (applyProj c.Qsel p.w₁ p.w₂).2 - p.b₂| ≤ 2 * R :=
      (abs_sub _ _).trans (by linarith)
    have hre := applyProj_abs_le c.Rsel he1 he2
    -- World bound ≤ (3/8) R + 1/4
    have hw_raw1 : |(1 / 8 : ℝ) * p.w₁ + (1 / 4 : ℝ) * c.g * σ * p.b₁ + c.d₁| ≤
        (3 / 8 : ℝ) * R + 1 / 4 := by
      have ht1 := abs_add_le ((1 / 8 : ℝ) * p.w₁ + (1 / 4 : ℝ) * c.g * σ * p.b₁) c.d₁
      have ht2 := abs_add_le ((1 / 8 : ℝ) * p.w₁) ((1 / 4 : ℝ) * c.g * σ * p.b₁)
      have t1 : |(1 / 8 : ℝ) * p.w₁| ≤ (1 / 8 : ℝ) * R := by
        rw [abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 8)]; linarith
      have t2 : |(1 / 4 : ℝ) * c.g * σ * p.b₁| ≤ (1 / 4 : ℝ) * R := by
        rw [abs_mul, abs_mul, abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 4), hσ_abs, mul_one]
        have hg1 : |c.g| * |p.b₁| ≤ 1 * R := mul_le_mul c.hg hb1 (abs_nonneg _) zero_le_one
        linarith
      linarith [c.hd₁]
    have hw_raw2 : |(1 / 8 : ℝ) * p.w₂ + (1 / 4 : ℝ) * c.g * σ * p.b₂ + c.d₂| ≤
        (3 / 8 : ℝ) * R + 1 / 4 := by
      have ht1 := abs_add_le ((1 / 8 : ℝ) * p.w₂ + (1 / 4 : ℝ) * c.g * σ * p.b₂) c.d₂
      have ht2 := abs_add_le ((1 / 8 : ℝ) * p.w₂) ((1 / 4 : ℝ) * c.g * σ * p.b₂)
      have t1 : |(1 / 8 : ℝ) * p.w₂| ≤ (1 / 8 : ℝ) * R := by
        rw [abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 8)]; linarith
      have t2 : |(1 / 4 : ℝ) * c.g * σ * p.b₂| ≤ (1 / 4 : ℝ) * R := by
        rw [abs_mul, abs_mul, abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 4), hσ_abs, mul_one]
        have hg1 : |c.g| * |p.b₂| ≤ 1 * R := mul_le_mul c.hg hb2 (abs_nonneg _) zero_le_one
        linarith
      linarith [c.hd₂]
    have hwB := applyProj_abs_le c.Qsel hw_raw1 hw_raw2
    -- Body bound
    cases heval : c.evalOn
    · have hb_off1 : |(1 / 8 : ℝ) * p.b₁ + (1 / 4 : ℝ) * σ * (applyProj c.Qsel p.w₁ p.w₂).1 + 0 + c.ab₁| ≤
          (1 / 2 : ℝ) * R + (1 / 16 : ℝ) * R ^ 2 + (9 / 512 : ℝ) * R ^ 4 + 1 / 4 := by
        rw [add_zero]
        have ht1 := abs_add_le ((1 / 8 : ℝ) * p.b₁ + (1 / 4 : ℝ) * σ * (applyProj c.Qsel p.w₁ p.w₂).1) c.ab₁
        have ht2 := abs_add_le ((1 / 8 : ℝ) * p.b₁) ((1 / 4 : ℝ) * σ * (applyProj c.Qsel p.w₁ p.w₂).1)
        have t1 : |(1 / 8 : ℝ) * p.b₁| ≤ (1 / 8 : ℝ) * R := by
          rw [abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 8)]; linarith
        have t2 : |(1 / 4 : ℝ) * σ * (applyProj c.Qsel p.w₁ p.w₂).1| ≤ (1 / 4 : ℝ) * R := by
          rw [mul_assoc, abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 4)]; linarith
        have hsq : 0 ≤ (1 / 16 : ℝ) * R ^ 2 := by positivity
        have hq4 : 0 ≤ (9 / 512 : ℝ) * R ^ 4 := by positivity
        linarith [c.hab₁]
      have hb_off2 : |(1 / 8 : ℝ) * p.b₂ + (1 / 4 : ℝ) * σ * (applyProj c.Qsel p.w₁ p.w₂).2 + 0 + c.ab₂| ≤
          (1 / 2 : ℝ) * R + (1 / 16 : ℝ) * R ^ 2 + (9 / 512 : ℝ) * R ^ 4 + 1 / 4 := by
        rw [add_zero]
        have ht1 := abs_add_le ((1 / 8 : ℝ) * p.b₂ + (1 / 4 : ℝ) * σ * (applyProj c.Qsel p.w₁ p.w₂).2) c.ab₂
        have ht2 := abs_add_le ((1 / 8 : ℝ) * p.b₂) ((1 / 4 : ℝ) * σ * (applyProj c.Qsel p.w₁ p.w₂).2)
        have t1 : |(1 / 8 : ℝ) * p.b₂| ≤ (1 / 8 : ℝ) * R := by
          rw [abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 8)]; linarith
        have t2 : |(1 / 4 : ℝ) * σ * (applyProj c.Qsel p.w₁ p.w₂).2| ≤ (1 / 4 : ℝ) * R := by
          rw [mul_assoc, abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 4)]; linarith
        have hsq : 0 ≤ (1 / 16 : ℝ) * R ^ 2 := by positivity
        have hq4 : 0 ≤ (9 / 512 : ℝ) * R ^ 4 := by positivity
        linarith [c.hab₂]
      exact ⟨by simpa [nominalPortStep, evalForce, heval, σ] using hb_off1,
             by simpa [nominalPortStep, evalForce, heval, σ] using hb_off2,
             hwB.1, hwB.2⟩
    · set re := applyProj c.Rsel (σ * (applyProj c.Qsel p.w₁ p.w₂).1 - p.b₁)
        (σ * (applyProj c.Qsel p.w₁ p.w₂).2 - p.b₂)
      set rd : ℝ := if b7 then 1 else -1
      set nl : ℝ := (1 / 8 : ℝ) * re.1 * re.2 +
        (1 / 128 : ℝ) * (1 + (1 / 8 : ℝ) * rd) * re.1 ^ 2 * re.2 ^ 2
      have hlin := body_linear_bound c.Rsel p.b₁ p.b₂
        (σ * (applyProj c.Qsel p.w₁ p.w₂).1) (σ * (applyProj c.Qsel p.w₁ p.w₂).2)
        R hR hb1 hb2 hsw1 hsw2
      have hprod : |re.1 * re.2| ≤ 4 * R ^ 2 := by
        rw [abs_mul]
        have hmul := mul_le_mul hre.1 hre.2 (abs_nonneg _) (by linarith)
        nlinarith
      have hprod4 : |re.1 ^ 2 * re.2 ^ 2| ≤ 16 * R ^ 4 := by
        have heq : re.1 ^ 2 * re.2 ^ 2 = (re.1 * re.2) ^ 2 := by ring
        rw [heq, abs_pow]
        have hsq := pow_le_pow_left₀ (abs_nonneg _) hprod 2
        nlinarith
      have hnl : |(1 / 8 : ℝ) * nl| ≤ (1 / 16 : ℝ) * R ^ 2 + (9 / 512 : ℝ) * R ^ 4 := by
        rw [abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 8)]
        dsimp only [nl]
        have htri := abs_add_le ((1 / 8 : ℝ) * re.1 * re.2)
          ((1 / 128 : ℝ) * (1 + (1 / 8 : ℝ) * rd) * re.1 ^ 2 * re.2 ^ 2)
        have h1 : |(1 / 8 : ℝ) * re.1 * re.2| ≤ (1 / 2 : ℝ) * R ^ 2 := by
          rw [mul_assoc, abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 8)]; linarith
        have h2 : |(1 / 128 : ℝ) * (1 + (1 / 8 : ℝ) * rd) * re.1 ^ 2 * re.2 ^ 2| ≤
            (9 / 64 : ℝ) * R ^ 4 := by
          rw [show (1 / 128 : ℝ) * (1 + (1 / 8 : ℝ) * rd) * re.1 ^ 2 * re.2 ^ 2 =
            (1 / 128 : ℝ) * ((1 + (1 / 8 : ℝ) * rd) * (re.1 ^ 2 * re.2 ^ 2)) by ring,
            abs_mul, abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 128)]
          have hm := mul_le_mul hrd_le hprod4 (abs_nonneg _) (by norm_num)
          linarith
        linarith
      have hsq0 : 0 ≤ (1 / 16 : ℝ) * R ^ 2 := by positivity
      have hq40 : 0 ≤ (9 / 512 : ℝ) * R ^ 4 := by positivity
      have hb_on1 : |(nominalPortStep c b7 b8 p).b₁| ≤
          (1 / 2 : ℝ) * R + (1 / 16 : ℝ) * R ^ 2 + (9 / 512 : ℝ) * R ^ 4 + 1 / 4 := by
        dsimp only [nominalPortStep, evalForce]
        rw [if_pos heval]
        cases hu : c.uSel
        · simp only [Bool.false_eq_true, ↓reduceIte]
          have hrew : (1 / 8 : ℝ) * p.b₁ + (1 / 4 : ℝ) * σ * (applyProj c.Qsel p.w₁ p.w₂).1 +
              (1 / 8 : ℝ) * ((re.1 - re.2) / 2 + nl) + c.ab₁ =
              ((1 / 8 : ℝ) * p.b₁ + (1 / 4 : ℝ) * (σ * (applyProj c.Qsel p.w₁ p.w₂).1) +
                (1 / 8 : ℝ) * ((re.1 - re.2) / 2)) + (1 / 8 : ℝ) * nl + c.ab₁ := by ring
          change |(1 / 8 : ℝ) * p.b₁ + (1 / 4 : ℝ) * σ * (applyProj c.Qsel p.w₁ p.w₂).1 +
              (1 / 8 : ℝ) * ((re.1 - re.2) / 2 + nl) + c.ab₁| ≤ _
          rw [hrew]
          have ht1 := abs_add_le (((1 / 8 : ℝ) * p.b₁ + (1 / 4 : ℝ) * (σ * (applyProj c.Qsel p.w₁ p.w₂).1) +
            (1 / 8 : ℝ) * ((re.1 - re.2) / 2)) + (1 / 8 : ℝ) * nl) c.ab₁
          have ht2 := abs_add_le ((1 / 8 : ℝ) * p.b₁ + (1 / 4 : ℝ) * (σ * (applyProj c.Qsel p.w₁ p.w₂).1) +
            (1 / 8 : ℝ) * ((re.1 - re.2) / 2)) ((1 / 8 : ℝ) * nl)
          linarith [hlin.1, hnl, c.hab₁]
        · simp only [↓reduceIte, add_zero]
          have hrew : (1 / 8 : ℝ) * p.b₁ + (1 / 4 : ℝ) * σ * (applyProj c.Qsel p.w₁ p.w₂).1 +
              (1 / 8 : ℝ) * ((re.1 - re.2) / 2) + c.ab₁ =
              ((1 / 8 : ℝ) * p.b₁ + (1 / 4 : ℝ) * (σ * (applyProj c.Qsel p.w₁ p.w₂).1) +
                (1 / 8 : ℝ) * ((re.1 - re.2) / 2)) + c.ab₁ := by ring
          change |(1 / 8 : ℝ) * p.b₁ + (1 / 4 : ℝ) * σ * (applyProj c.Qsel p.w₁ p.w₂).1 +
              (1 / 8 : ℝ) * ((re.1 - re.2) / 2) + c.ab₁| ≤ _
          rw [hrew]
          have htri := abs_add_le ((1 / 8 : ℝ) * p.b₁ + (1 / 4 : ℝ) * (σ * (applyProj c.Qsel p.w₁ p.w₂).1) +
            (1 / 8 : ℝ) * ((re.1 - re.2) / 2)) c.ab₁
          linarith [hlin.1, c.hab₁]
      have hb_on2 : |(nominalPortStep c b7 b8 p).b₂| ≤
          (1 / 2 : ℝ) * R + (1 / 16 : ℝ) * R ^ 2 + (9 / 512 : ℝ) * R ^ 4 + 1 / 4 := by
        dsimp only [nominalPortStep, evalForce]
        rw [if_pos heval]
        cases hu : c.uSel
        · simp only [Bool.false_eq_true, ↓reduceIte, add_zero]
          have hrew : (1 / 8 : ℝ) * p.b₂ + (1 / 4 : ℝ) * σ * (applyProj c.Qsel p.w₁ p.w₂).2 +
              (1 / 8 : ℝ) * ((re.1 + re.2) / 2) + c.ab₂ =
              ((1 / 8 : ℝ) * p.b₂ + (1 / 4 : ℝ) * (σ * (applyProj c.Qsel p.w₁ p.w₂).2) +
                (1 / 8 : ℝ) * ((re.1 + re.2) / 2)) + c.ab₂ := by ring
          change |(1 / 8 : ℝ) * p.b₂ + (1 / 4 : ℝ) * σ * (applyProj c.Qsel p.w₁ p.w₂).2 +
              (1 / 8 : ℝ) * ((re.1 + re.2) / 2) + c.ab₂| ≤ _
          rw [hrew]
          have htri := abs_add_le ((1 / 8 : ℝ) * p.b₂ + (1 / 4 : ℝ) * (σ * (applyProj c.Qsel p.w₁ p.w₂).2) +
            (1 / 8 : ℝ) * ((re.1 + re.2) / 2)) c.ab₂
          linarith [hlin.2, c.hab₂]
        · simp only [↓reduceIte]
          have hrew : (1 / 8 : ℝ) * p.b₂ + (1 / 4 : ℝ) * σ * (applyProj c.Qsel p.w₁ p.w₂).2 +
              (1 / 8 : ℝ) * ((re.1 + re.2) / 2 + nl) + c.ab₂ =
              ((1 / 8 : ℝ) * p.b₂ + (1 / 4 : ℝ) * (σ * (applyProj c.Qsel p.w₁ p.w₂).2) +
                (1 / 8 : ℝ) * ((re.1 + re.2) / 2)) + (1 / 8 : ℝ) * nl + c.ab₂ := by ring
          change |(1 / 8 : ℝ) * p.b₂ + (1 / 4 : ℝ) * σ * (applyProj c.Qsel p.w₁ p.w₂).2 +
              (1 / 8 : ℝ) * ((re.1 + re.2) / 2 + nl) + c.ab₂| ≤ _
          rw [hrew]
          have ht1 := abs_add_le (((1 / 8 : ℝ) * p.b₂ + (1 / 4 : ℝ) * (σ * (applyProj c.Qsel p.w₁ p.w₂).2) +
            (1 / 8 : ℝ) * ((re.1 + re.2) / 2)) + (1 / 8 : ℝ) * nl) c.ab₂
          have ht2 := abs_add_le ((1 / 8 : ℝ) * p.b₂ + (1 / 4 : ℝ) * (σ * (applyProj c.Qsel p.w₁ p.w₂).2) +
            (1 / 8 : ℝ) * ((re.1 + re.2) / 2)) ((1 / 8 : ℝ) * nl)
          linarith [hlin.2, hnl, c.hab₂]
      exact ⟨hb_on1, hb_on2, hwB.1, hwB.2⟩
  constructor
  · rintro ⟨h1, h2, h3, h4⟩
    obtain ⟨b1, b2, w1, w2⟩ := hCommon 1 zero_le_one h1 h2 h3 h4
    exact ⟨by linarith, by linarith, by linarith, by linarith⟩
  · rintro ⟨h1, h2, h3, h4⟩
    obtain ⟨b1, b2, _, _⟩ := hCommon 2 (by norm_num) h1 h2 h3 h4
    exact ⟨by linarith, by linarith⟩

/-- Concrete support invariance (`497/512 < 1`, `3/4 < 1`, `|z_2^self'| < 1/4`) and ambient
totality (`115/64 < 2`) proved directly from the bidirectional structural equations. -/
theorem biStep_support_invariance_and_totality
    {εfb ηθ : ℝ} (hε0 : 0 ≤ εfb) (hε : εfb ≤ 1 / 128)
    (hη0 : 0 ≤ ηθ) (hη : ηθ ≤ 1 / 64)
    (c : BiDCmd) (x : AsymCoreState) (p : PortState)
    (hx : x ∈ coreSupport) :
    (p ∈ portCube →
      |(biPortStep ηθ c x.θ (x.b.bits 7) (x.b.bits 8) p).b₁| ≤ 497 / 512 ∧
      |(biPortStep ηθ c x.θ (x.b.bits 7) (x.b.bits 8) p).b₂| ≤ 497 / 512 ∧
      |(biPortStep ηθ c x.θ (x.b.bits 7) (x.b.bits 8) p).w₁| ≤ 3 / 4 ∧
      |(biPortStep ηθ c x.θ (x.b.bits 7) (x.b.bits 8) p).w₂| ≤ 3 / 4 ∧
      biPortStep ηθ c x.θ (x.b.bits 7) (x.b.bits 8) p ∈ portCube) ∧
    (p ∈ portAmbientCube →
      |(biPortStep ηθ c x.θ (x.b.bits 7) (x.b.bits 8) p).b₁| ≤ 115 / 64 ∧
      |(biPortStep ηθ c x.θ (x.b.bits 7) (x.b.bits 8) p).b₂| ≤ 115 / 64 ∧
      biCoreDStep εfb c x p ∈ coreSupport) := by
  obtain ⟨hInvP, hAmbP⟩ := nominalPortStep_bounds c (x.b.bits 7) (x.b.bits 8) p
  have hsin : |ηθ * Real.sin (2 * Real.pi * x.θ.val)| ≤ 1 / 64 := by
    rw [abs_mul, abs_of_nonneg hη0]
    calc
      ηθ * |Real.sin (2 * Real.pi * x.θ.val)| ≤ ηθ * 1 :=
        mul_le_mul_of_nonneg_left (Real.abs_sin_le_one _) hη0
      _ = ηθ := mul_one _
      _ ≤ 1 / 64 := hη
  constructor
  · intro hp
    obtain ⟨hb1, hb2, hw1, hw2⟩ := hInvP hp
    have hnb1 : |(biPortStep ηθ c x.θ (x.b.bits 7) (x.b.bits 8) p).b₁| ≤ 497 / 512 :=
      (abs_add_le _ _).trans (by linarith)
    have hnb2 : |(biPortStep ηθ c x.θ (x.b.bits 7) (x.b.bits 8) p).b₂| ≤ 497 / 512 := by
      change |(nominalPortStep c (x.b.bits 7) (x.b.bits 8) p).b₂| ≤ 497 / 512; linarith
    refine ⟨hnb1, hnb2, hw1, hw2, by linarith, by linarith,
      by change |(nominalPortStep c (x.b.bits 7) (x.b.bits 8) p).w₁| ≤ 1; linarith,
      by change |(nominalPortStep c (x.b.bits 7) (x.b.bits 8) p).w₂| ≤ 1; linarith⟩
  · intro hpAmb
    obtain ⟨hb1, hb2⟩ := hAmbP hpAmb
    have hnb1 : |(biPortStep ηθ c x.θ (x.b.bits 7) (x.b.bits 8) p).b₁| ≤ 115 / 64 :=
      (abs_add_le _ _).trans (by linarith)
    have hnb2 : |(biPortStep ηθ c x.θ (x.b.bits 7) (x.b.bits 8) p).b₂| ≤ 115 / 64 := by
      change |(nominalPortStep c (x.b.bits 7) (x.b.bits 8) p).b₂| ≤ 115 / 64; linarith
    refine ⟨hnb1, hnb2, ?_⟩
    -- Prove biCoreDStep εfb c x p ∈ coreSupport (hilbBox) even on portAmbientCube
    intro n
    have hadd := Lp.coeFn_add (asymHilbStep (x.b.bits 8) x.θ.val c.v x.z)
      (hilbPortFeedback εfb (x.b.bits 8) p.b₁)
    rw [ae_count_eq_iff] at hadd
    have hnom := asymHilbStep_coord_bound (x.b.bits 8) x.θ.val c.hv hx n
    have hfb_apply := singleBlock_apply 1
      (if x.b.bits 8 then mkPairR (εfb * (1 / 4 : ℝ) * p.b₁ / 4) 0
       else mkPairR 0 (εfb * (1 / 4 : ℝ) * p.b₁ / 4)) n
    by_cases hn1 : n = 1
    · subst hn1
      have ha1 : boxRadius 1 = 1 / 4 := by unfold boxRadius; norm_num
      have hamt : |εfb * (1 / 4 : ℝ) * p.b₁ / 4| ≤ εfb * (1 / 4 : ℝ) / 2 := by
        rw [show εfb * (1 / 4 : ℝ) * p.b₁ / 4 = (εfb * (1 / 4 : ℝ) / 4) * p.b₁ by ring,
          abs_mul, abs_of_nonneg (by positivity)]
        nlinarith [hpAmb.1]
      dsimp only [biCoreDStep]
      rw [hadd 1, Pi.add_apply]
      change |(asymHilbStep (x.b.bits 8) x.θ.val c.v x.z) 1 0 +
          (hilbPortFeedback εfb (x.b.bits 8) p.b₁) 1 0| ≤ boxRadius 1 ∧
        |(asymHilbStep (x.b.bits 8) x.θ.val c.v x.z) 1 1 +
          (hilbPortFeedback εfb (x.b.bits 8) p.b₁) 1 1| ≤ boxRadius 1
      unfold hilbPortFeedback
      rw [hfb_apply, if_pos rfl]
      cases hb8 : x.b.bits 8
      · rw [hb8] at hnom
        simp only [Bool.false_eq_true, ↓reduceIte, mkPairR_zero, mkPairR_one, add_zero]
        exact ⟨by linarith [hnom.1, boxRadius_pos 1],
          (abs_add_le _ _).trans (by rw [ha1] at hnom ⊢; linarith [hnom.2, hamt, hε])⟩
      · rw [hb8] at hnom
        simp only [↓reduceIte, mkPairR_zero, mkPairR_one, add_zero]
        exact ⟨(abs_add_le _ _).trans (by rw [ha1] at hnom ⊢; linarith [hnom.1, hamt, hε]),
          by linarith [hnom.2, boxRadius_pos 1]⟩
    · dsimp only [biCoreDStep]
      rw [hadd n, Pi.add_apply]
      change |(asymHilbStep (x.b.bits 8) x.θ.val c.v x.z) n 0 +
          (hilbPortFeedback εfb (x.b.bits 8) p.b₁) n 0| ≤ boxRadius n ∧
        |(asymHilbStep (x.b.bits 8) x.θ.val c.v x.z) n 1 +
          (hilbPortFeedback εfb (x.b.bits 8) p.b₁) n 1| ≤ boxRadius n
      unfold hilbPortFeedback
      rw [hfb_apply, if_neg hn1]
      simp only [PiLp.zero_apply, add_zero]
      exact ⟨by linarith [hnom.1, boxRadius_pos n], by linarith [hnom.2, boxRadius_pos n]⟩

theorem biAmbientStep_mem_support
    {εfb ηθ : ℝ} (hε0 : 0 ≤ εfb) (hε : εfb ≤ 1 / 128)
    (hη0 : 0 ≤ ηθ) (hη : ηθ ≤ 1 / 64)
    (cmd : BiCmd) {s : BiAmbient} (hs : s ∈ biSupport) :
    biAmbientStep εfb ηθ cmd s ∈ biSupport := by
  rcases hs with ⟨hs1, hs2⟩
  rw [mem_asymSupport_iff] at hs1
  cases cmd with
  | dStep c =>
    obtain ⟨hP, hC⟩ := biStep_support_invariance_and_totality hε0 hε hη0 hη c s.1.2 s.2 hs1.2
    refine ⟨?_, (hP hs2).2.2.2.2⟩
    rw [mem_asymSupport_iff]
    exact ⟨rfl, (hC (portCube_subset_ambient hs2)).2.2⟩
  | headFlip =>
    refine ⟨?_, hs2⟩
    rw [mem_asymSupport_iff]
    exact ⟨rfl, hs1.2⟩

/-- Algebraic Lipschitz bound for the quadratic + quartic evaluative nonlinearity on `[-2, 2]^2`:
`|(1/8)(nl(r₁, r₂) - nl(q₁, q₂))| ≤ (25/128) r`. -/
private lemma evalOn_nl_diff_le {r1 r2 q1 q2 rd r : ℝ}
    (hr1 : |r1| ≤ 2) (hr2 : |r2| ≤ 2) (hq1 : |q1| ≤ 2) (hq2 : |q2| ≤ 2)
    (hd1 : |r1 - q1| ≤ 2 * r) (hd2 : |r2 - q2| ≤ 2 * r)
    (hrd : |1 + (1 / 8 : ℝ) * rd| ≤ 9 / 8) (hr0 : 0 ≤ r) :
    |(1 / 8 : ℝ) * (((1 / 8 : ℝ) * r1 * r2 +
        (1 / 128 : ℝ) * (1 + (1 / 8 : ℝ) * rd) * r1 ^ 2 * r2 ^ 2) -
      ((1 / 8 : ℝ) * q1 * q2 +
        (1 / 128 : ℝ) * (1 + (1 / 8 : ℝ) * rd) * q1 ^ 2 * q2 ^ 2))| ≤
      (25 / 128 : ℝ) * r := by
  have hquad : |r1 * r2 - q1 * q2| ≤ 8 * r := by
    rw [show r1 * r2 - q1 * q2 = r1 * (r2 - q2) + (r1 - q1) * q2 by ring]
    have h1 : |r1 * (r2 - q2)| ≤ 4 * r := by
      rw [abs_mul]; exact (mul_le_mul hr1 hd2 (abs_nonneg _) (by norm_num)).trans (by linarith)
    have h2 : |(r1 - q1) * q2| ≤ 4 * r := by
      rw [abs_mul]; exact (mul_le_mul hd1 hq2 (abs_nonneg _) (by linarith)).trans (by linarith)
    exact (abs_add_le _ _).trans (by linarith)
  have hquart : |r1 ^ 2 * r2 ^ 2 - q1 ^ 2 * q2 ^ 2| ≤ 64 * r := by
    rw [show r1 ^ 2 * r2 ^ 2 - q1 ^ 2 * q2 ^ 2 =
      (r1 * r2 - q1 * q2) * (r1 * r2 + q1 * q2) by ring, abs_mul]
    have hp_prod : |r1 * r2| ≤ 4 := by
      rw [abs_mul]; exact (mul_le_mul hr1 hr2 (abs_nonneg _) (by norm_num)).trans (by norm_num)
    have hq_prod : |q1 * q2| ≤ 4 := by
      rw [abs_mul]; exact (mul_le_mul hq1 hq2 (abs_nonneg _) (by norm_num)).trans (by norm_num)
    have hsum : |r1 * r2 + q1 * q2| ≤ 8 := (abs_add_le _ _).trans (by linarith)
    exact (mul_le_mul hquad hsum (abs_nonneg _) (by linarith)).trans (by linarith)
  rw [abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 8)]
  have hrew : ((1 / 8 : ℝ) * r1 * r2 +
        (1 / 128 : ℝ) * (1 + (1 / 8 : ℝ) * rd) * r1 ^ 2 * r2 ^ 2) -
      ((1 / 8 : ℝ) * q1 * q2 +
        (1 / 128 : ℝ) * (1 + (1 / 8 : ℝ) * rd) * q1 ^ 2 * q2 ^ 2) =
      (1 / 8 : ℝ) * (r1 * r2 - q1 * q2) +
      (1 / 128 : ℝ) * (1 + (1 / 8 : ℝ) * rd) * (r1 ^ 2 * r2 ^ 2 - q1 ^ 2 * q2 ^ 2) := by ring
  rw [hrew]
  have h1 : |(1 / 8 : ℝ) * (r1 * r2 - q1 * q2)| ≤ r := by
    rw [abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 8)]; linarith only [hquad]
  have h2 : |(1 / 128 : ℝ) * (1 + (1 / 8 : ℝ) * rd) *
      (r1 ^ 2 * r2 ^ 2 - q1 ^ 2 * q2 ^ 2)| ≤ (9 / 16 : ℝ) * r := by
    rw [mul_assoc, abs_mul, abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 128)]
    have hm := mul_le_mul hrd hquart (abs_nonneg _) (by norm_num)
    linarith only [hm]
  have htri := abs_add_le ((1 / 8 : ℝ) * (r1 * r2 - q1 * q2))
    ((1 / 128 : ℝ) * (1 + (1 / 8 : ℝ) * rd) * (r1 ^ 2 * r2 ^ 2 - q1 ^ 2 * q2 ^ 2))
  linarith only [h1, h2, htri]

/-- Direct proof of the port Lipschitz bound `≤ 105 / 128` (`prop:bridge-prefix-coupling-safety`)
on the invariant port cube `portCube` for any common `(b7, b8)` fibre and common discrete
port settings, allowing perturbed continuous inputs `(ab, d)` vs `(ab', d')`. -/
theorem nominalPortStep_lipschitz_perturbed
    (c c' : BiDCmd)
    (hDisc : c.evalOn = c'.evalOn ∧ c.Qsel = c'.Qsel ∧ c.Rsel = c'.Rsel ∧
      c.uSel = c'.uSel ∧ c.g = c'.g)
    (b7 b8 : Bool) {p q : PortState} (hp : p ∈ portCube) (hq : q ∈ portCube) :
    let δPort : ℝ := max (max |c.ab₁ - c'.ab₁| |c.ab₂ - c'.ab₂| / 4)
      (max |c.d₁ - c'.d₁| |c.d₂ - c'.d₂| / 4)
    portDist (nominalPortStep c b7 b8 p) (nominalPortStep c' b7 b8 q) ≤
      (105 / 128 : ℝ) * portDist p q + δPort := by
  intro δPort
  rcases hDisc with ⟨hEval, hQ, hR, hU, hG⟩
  set r : ℝ := 4 * portDist p q
  have hr0 : 0 ≤ r := by dsimp [r]; linarith [portDist_nonneg p q]
  have hdb1 : |p.b₁ - q.b₁| ≤ r := portDist_b1_le p q
  have hdb2 : |p.b₂ - q.b₂| ≤ r := portDist_b2_le p q
  have hdw1 : |p.w₁ - q.w₁| ≤ r := portDist_w1_le p q
  have hdw2 : |p.w₂ - q.w₂| ≤ r := portDist_w2_le p q
  set σ : ℝ := if b8 then 1 else -1
  have hσ_abs : |σ| = 1 := by dsimp [σ]; cases b8 <;> norm_num
  have hrd_le : |1 + (1 / 8 : ℝ) * (if b7 then (1 : ℝ) else -1)| ≤ 9 / 8 := by
    cases b7 <;> norm_num
  have hδ_ab1 : |c.ab₁ - c'.ab₁| ≤ 4 * δPort := by
    have h1 := le_max_left |c.ab₁ - c'.ab₁| |c.ab₂ - c'.ab₂|
    have h2 : max |c.ab₁ - c'.ab₁| |c.ab₂ - c'.ab₂| / 4 ≤ δPort := le_max_left _ _
    linarith
  have hδ_ab2 : |c.ab₂ - c'.ab₂| ≤ 4 * δPort := by
    have h1 := le_max_right |c.ab₁ - c'.ab₁| |c.ab₂ - c'.ab₂|
    have h2 : max |c.ab₁ - c'.ab₁| |c.ab₂ - c'.ab₂| / 4 ≤ δPort := le_max_left _ _
    linarith
  have hδ_d1 : |c.d₁ - c'.d₁| ≤ 4 * δPort := by
    have h1 := le_max_left |c.d₁ - c'.d₁| |c.d₂ - c'.d₂|
    have h2 : max |c.d₁ - c'.d₁| |c.d₂ - c'.d₂| / 4 ≤ δPort := le_max_right _ _
    linarith
  have hδ_d2 : |c.d₂ - c'.d₂| ≤ 4 * δPort := by
    have h1 := le_max_right |c.d₁ - c'.d₁| |c.d₂ - c'.d₂|
    have h2 : max |c.d₁ - c'.d₁| |c.d₂ - c'.d₂| / 4 ≤ δPort := le_max_right _ _
    linarith
  -- World difference ≤ (3/8) r + 4 δPort ≤ (105/128) r + 4 δPort
  have hw_raw1 : |((1 / 8 : ℝ) * p.w₁ + (1 / 4 : ℝ) * c.g * σ * p.b₁ + c.d₁) -
      ((1 / 8 : ℝ) * q.w₁ + (1 / 4 : ℝ) * c.g * σ * q.b₁ + c'.d₁)| ≤
      (3 / 8 : ℝ) * r + 4 * δPort := by
    have hrew : ((1 / 8 : ℝ) * p.w₁ + (1 / 4 : ℝ) * c.g * σ * p.b₁ + c.d₁) -
        ((1 / 8 : ℝ) * q.w₁ + (1 / 4 : ℝ) * c.g * σ * q.b₁ + c'.d₁) =
        (1 / 8 : ℝ) * (p.w₁ - q.w₁) + (1 / 4 : ℝ) * c.g * σ * (p.b₁ - q.b₁) + (c.d₁ - c'.d₁) := by
      ring
    rw [hrew]
    have ht1 := abs_add_le ((1 / 8 : ℝ) * (p.w₁ - q.w₁) + (1 / 4 : ℝ) * c.g * σ * (p.b₁ - q.b₁)) (c.d₁ - c'.d₁)
    have ht2 := abs_add_le ((1 / 8 : ℝ) * (p.w₁ - q.w₁)) ((1 / 4 : ℝ) * c.g * σ * (p.b₁ - q.b₁))
    have t1 : |(1 / 8 : ℝ) * (p.w₁ - q.w₁)| ≤ (1 / 8 : ℝ) * r := by
      rw [abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 8)]; linarith
    have t2 : |(1 / 4 : ℝ) * c.g * σ * (p.b₁ - q.b₁)| ≤ (1 / 4 : ℝ) * r := by
      rw [abs_mul, abs_mul, abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 4), hσ_abs, mul_one]
      have hm := mul_le_mul c.hg hdb1 (abs_nonneg _) zero_le_one
      linarith
    linarith
  have hw_raw2 : |((1 / 8 : ℝ) * p.w₂ + (1 / 4 : ℝ) * c.g * σ * p.b₂ + c.d₂) -
      ((1 / 8 : ℝ) * q.w₂ + (1 / 4 : ℝ) * c.g * σ * q.b₂ + c'.d₂)| ≤
      (3 / 8 : ℝ) * r + 4 * δPort := by
    have hrew : ((1 / 8 : ℝ) * p.w₂ + (1 / 4 : ℝ) * c.g * σ * p.b₂ + c.d₂) -
        ((1 / 8 : ℝ) * q.w₂ + (1 / 4 : ℝ) * c.g * σ * q.b₂ + c'.d₂) =
        (1 / 8 : ℝ) * (p.w₂ - q.w₂) + (1 / 4 : ℝ) * c.g * σ * (p.b₂ - q.b₂) + (c.d₂ - c'.d₂) := by
      ring
    rw [hrew]
    have ht1 := abs_add_le ((1 / 8 : ℝ) * (p.w₂ - q.w₂) + (1 / 4 : ℝ) * c.g * σ * (p.b₂ - q.b₂)) (c.d₂ - c'.d₂)
    have ht2 := abs_add_le ((1 / 8 : ℝ) * (p.w₂ - q.w₂)) ((1 / 4 : ℝ) * c.g * σ * (p.b₂ - q.b₂))
    have t1 : |(1 / 8 : ℝ) * (p.w₂ - q.w₂)| ≤ (1 / 8 : ℝ) * r := by
      rw [abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 8)]; linarith
    have t2 : |(1 / 4 : ℝ) * c.g * σ * (p.b₂ - q.b₂)| ≤ (1 / 4 : ℝ) * r := by
      rw [abs_mul, abs_mul, abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 4), hσ_abs, mul_one]
      have hm := mul_le_mul c.hg hdb2 (abs_nonneg _) zero_le_one
      linarith
    linarith
  have hw_sub := applyProj_sub c.Qsel
    ((1 / 8 : ℝ) * p.w₁ + (1 / 4 : ℝ) * c.g * σ * p.b₁ + c.d₁)
    ((1 / 8 : ℝ) * p.w₂ + (1 / 4 : ℝ) * c.g * σ * p.b₂ + c.d₂)
    ((1 / 8 : ℝ) * q.w₁ + (1 / 4 : ℝ) * c.g * σ * q.b₁ + c'.d₁)
    ((1 / 8 : ℝ) * q.w₂ + (1 / 4 : ℝ) * c.g * σ * q.b₂ + c'.d₂)
  have hw_diff_B := applyProj_abs_le c.Qsel hw_raw1 hw_raw2
  have hw1_le : |(nominalPortStep c b7 b8 p).w₁ - (nominalPortStep c' b7 b8 q).w₁| ≤
      (105 / 128 : ℝ) * r + 4 * δPort := by
    dsimp only [nominalPortStep]; rw [← hQ, ← hG, hw_sub.1]; linarith [hw_diff_B.1]
  have hw2_le : |(nominalPortStep c b7 b8 p).w₂ - (nominalPortStep c' b7 b8 q).w₂| ≤
      (105 / 128 : ℝ) * r + 4 * δPort := by
    dsimp only [nominalPortStep]; rw [← hQ, ← hG, hw_sub.2]; linarith [hw_diff_B.2]
  -- Discrepancy differences
  have hqwp := applyProj_abs_le c.Qsel hp.2.2.1 hp.2.2.2
  have hqwq := applyProj_abs_le c.Qsel hq.2.2.1 hq.2.2.2
  have hqw_sub := applyProj_sub c.Qsel p.w₁ p.w₂ q.w₁ q.w₂
  have hdw_proj := applyProj_abs_le c.Qsel hdw1 hdw2
  have hdsw1 : |σ * (applyProj c.Qsel p.w₁ p.w₂).1 - σ * (applyProj c.Qsel q.w₁ q.w₂).1| ≤ r := by
    rw [← mul_sub, abs_mul, hσ_abs, one_mul, hqw_sub.1]; exact hdw_proj.1
  have hdsw2 : |σ * (applyProj c.Qsel p.w₁ p.w₂).2 - σ * (applyProj c.Qsel q.w₁ q.w₂).2| ≤ r := by
    rw [← mul_sub, abs_mul, hσ_abs, one_mul, hqw_sub.2]; exact hdw_proj.2
  -- Body differences
  have hb_le :
      |(nominalPortStep c b7 b8 p).b₁ - (nominalPortStep c' b7 b8 q).b₁| ≤
        (105 / 128 : ℝ) * r + 4 * δPort ∧
      |(nominalPortStep c b7 b8 p).b₂ - (nominalPortStep c' b7 b8 q).b₂| ≤
        (105 / 128 : ℝ) * r + 4 * δPort := by
    cases heval : c.evalOn
    · have heval' : c'.evalOn = false := by rw [← hEval, heval]
      constructor
      · dsimp only [nominalPortStep, evalForce]
        rw [heval, heval', ← hQ]
        simp only [Bool.false_eq_true, ↓reduceIte]
        have hrew : ((1 / 8 : ℝ) * p.b₁ + (1 / 4 : ℝ) * σ * (applyProj c.Qsel p.w₁ p.w₂).1 + 0 + c.ab₁) -
            ((1 / 8 : ℝ) * q.b₁ + (1 / 4 : ℝ) * σ * (applyProj c.Qsel q.w₁ q.w₂).1 + 0 + c'.ab₁) =
            (1 / 8 : ℝ) * (p.b₁ - q.b₁) + (1 / 4 : ℝ) * (σ * (applyProj c.Qsel p.w₁ p.w₂).1 -
              σ * (applyProj c.Qsel q.w₁ q.w₂).1) + (c.ab₁ - c'.ab₁) := by ring
        change |((1 / 8 : ℝ) * p.b₁ + (1 / 4 : ℝ) * σ * (applyProj c.Qsel p.w₁ p.w₂).1 + 0 + c.ab₁) -
            ((1 / 8 : ℝ) * q.b₁ + (1 / 4 : ℝ) * σ * (applyProj c.Qsel q.w₁ q.w₂).1 + 0 + c'.ab₁)| ≤ _
        rw [hrew]
        have ht1 := abs_add_le ((1 / 8 : ℝ) * (p.b₁ - q.b₁) +
          (1 / 4 : ℝ) * (σ * (applyProj c.Qsel p.w₁ p.w₂).1 - σ * (applyProj c.Qsel q.w₁ q.w₂).1))
          (c.ab₁ - c'.ab₁)
        have ht2 := abs_add_le ((1 / 8 : ℝ) * (p.b₁ - q.b₁))
          ((1 / 4 : ℝ) * (σ * (applyProj c.Qsel p.w₁ p.w₂).1 - σ * (applyProj c.Qsel q.w₁ q.w₂).1))
        simp only [abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 8),
          abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 4)] at ht1 ht2
        linarith
      · dsimp only [nominalPortStep, evalForce]
        rw [heval, heval', ← hQ]
        simp only [Bool.false_eq_true, ↓reduceIte]
        have hrew : ((1 / 8 : ℝ) * p.b₂ + (1 / 4 : ℝ) * σ * (applyProj c.Qsel p.w₁ p.w₂).2 + 0 + c.ab₂) -
            ((1 / 8 : ℝ) * q.b₂ + (1 / 4 : ℝ) * σ * (applyProj c.Qsel q.w₁ q.w₂).2 + 0 + c'.ab₂) =
            (1 / 8 : ℝ) * (p.b₂ - q.b₂) + (1 / 4 : ℝ) * (σ * (applyProj c.Qsel p.w₁ p.w₂).2 -
              σ * (applyProj c.Qsel q.w₁ q.w₂).2) + (c.ab₂ - c'.ab₂) := by ring
        change |((1 / 8 : ℝ) * p.b₂ + (1 / 4 : ℝ) * σ * (applyProj c.Qsel p.w₁ p.w₂).2 + 0 + c.ab₂) -
            ((1 / 8 : ℝ) * q.b₂ + (1 / 4 : ℝ) * σ * (applyProj c.Qsel q.w₁ q.w₂).2 + 0 + c'.ab₂)| ≤ _
        rw [hrew]
        have ht1 := abs_add_le ((1 / 8 : ℝ) * (p.b₂ - q.b₂) +
          (1 / 4 : ℝ) * (σ * (applyProj c.Qsel p.w₁ p.w₂).2 - σ * (applyProj c.Qsel q.w₁ q.w₂).2))
          (c.ab₂ - c'.ab₂)
        have ht2 := abs_add_le ((1 / 8 : ℝ) * (p.b₂ - q.b₂))
          ((1 / 4 : ℝ) * (σ * (applyProj c.Qsel p.w₁ p.w₂).2 - σ * (applyProj c.Qsel q.w₁ q.w₂).2))
        simp only [abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 8),
          abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 4)] at ht1 ht2
        linarith
    · have heval' : c'.evalOn = true := by rw [← hEval, heval]
      set ep1 := σ * (applyProj c.Qsel p.w₁ p.w₂).1 - p.b₁
      set ep2 := σ * (applyProj c.Qsel p.w₁ p.w₂).2 - p.b₂
      set eq1 := σ * (applyProj c.Qsel q.w₁ q.w₂).1 - q.b₁
      set eq2 := σ * (applyProj c.Qsel q.w₁ q.w₂).2 - q.b₂
      set rep := applyProj c.Rsel ep1 ep2
      set req := applyProj c.Rsel eq1 eq2
      have hep1 : |ep1| ≤ 2 := (abs_sub _ _).trans (by rw [abs_mul, hσ_abs, one_mul]; linarith [hqwp.1, hp.1])
      have hep2 : |ep2| ≤ 2 := (abs_sub _ _).trans (by rw [abs_mul, hσ_abs, one_mul]; linarith [hqwp.2, hp.2.1])
      have heq1 : |eq1| ≤ 2 := (abs_sub _ _).trans (by rw [abs_mul, hσ_abs, one_mul]; linarith [hqwq.1, hq.1])
      have heq2 : |eq2| ≤ 2 := (abs_sub _ _).trans (by rw [abs_mul, hσ_abs, one_mul]; linarith [hqwq.2, hq.2.1])
      have hrep := applyProj_abs_le c.Rsel hep1 hep2
      have hreq := applyProj_abs_le c.Rsel heq1 heq2
      have hde1 : |ep1 - eq1| ≤ 2 * r := by
        rw [show ep1 - eq1 = (σ * (applyProj c.Qsel p.w₁ p.w₂).1 - σ * (applyProj c.Qsel q.w₁ q.w₂).1) -
          (p.b₁ - q.b₁) by dsimp [ep1, eq1]; ring]
        exact (abs_sub _ _).trans (by linarith)
      have hde2 : |ep2 - eq2| ≤ 2 * r := by
        rw [show ep2 - eq2 = (σ * (applyProj c.Qsel p.w₁ p.w₂).2 - σ * (applyProj c.Qsel q.w₁ q.w₂).2) -
          (p.b₂ - q.b₂) by dsimp [ep2, eq2]; ring]
        exact (abs_sub _ _).trans (by linarith)
      have hre_sub := applyProj_sub c.Rsel ep1 ep2 eq1 eq2
      have hdre := applyProj_abs_le c.Rsel hde1 hde2
      have hdre1 : |rep.1 - req.1| ≤ 2 * r := by rw [hre_sub.1]; exact hdre.1
      have hdre2 : |rep.2 - req.2| ≤ 2 * r := by rw [hre_sub.2]; exact hdre.2
      set rd : ℝ := if b7 then 1 else -1
      set nlp : ℝ := (1 / 8 : ℝ) * rep.1 * rep.2 +
        (1 / 128 : ℝ) * (1 + (1 / 8 : ℝ) * rd) * rep.1 ^ 2 * rep.2 ^ 2
      set nlq : ℝ := (1 / 8 : ℝ) * req.1 * req.2 +
        (1 / 128 : ℝ) * (1 + (1 / 8 : ℝ) * rd) * req.1 ^ 2 * req.2 ^ 2
      have hnl_diff : |(1 / 8 : ℝ) * (nlp - nlq)| ≤ (25 / 128 : ℝ) * r :=
        evalOn_nl_diff_le hrep.1 hrep.2 hreq.1 hreq.2 hdre1 hdre2 hrd_le hr0
      -- Linear difference bound ≤ (1/2) r
      have hlin := body_linear_bound c.Rsel (p.b₁ - q.b₁) (p.b₂ - q.b₂)
        (σ * (applyProj c.Qsel p.w₁ p.w₂).1 - σ * (applyProj c.Qsel q.w₁ q.w₂).1)
        (σ * (applyProj c.Qsel p.w₁ p.w₂).2 - σ * (applyProj c.Qsel q.w₁ q.w₂).2)
        r hr0 hdb1 hdb2 hdsw1 hdsw2
      have hde_eq1 : (σ * (applyProj c.Qsel p.w₁ p.w₂).1 - σ * (applyProj c.Qsel q.w₁ q.w₂).1) -
          (p.b₁ - q.b₁) = ep1 - eq1 := by dsimp [ep1, eq1]; ring
      have hde_eq2 : (σ * (applyProj c.Qsel p.w₁ p.w₂).2 - σ * (applyProj c.Qsel q.w₁ q.w₂).2) -
          (p.b₂ - q.b₂) = ep2 - eq2 := by dsimp [ep2, eq2]; ring
      dsimp only at hlin
      rw [hde_eq1, hde_eq2, ← hre_sub.1, ← hre_sub.2] at hlin
      constructor
      · dsimp only [nominalPortStep, evalForce]
        rw [if_pos heval, if_pos heval', ← hQ, ← hR, ← hU]
        cases hu : c.uSel
        · simp only [Bool.false_eq_true, ↓reduceIte]
          have hrew : ((1 / 8 : ℝ) * p.b₁ + (1 / 4 : ℝ) * σ * (applyProj c.Qsel p.w₁ p.w₂).1 +
                (1 / 8 : ℝ) * ((rep.1 - rep.2) / 2 + nlp) + c.ab₁) -
              ((1 / 8 : ℝ) * q.b₁ + (1 / 4 : ℝ) * σ * (applyProj c.Qsel q.w₁ q.w₂).1 +
                (1 / 8 : ℝ) * ((req.1 - req.2) / 2 + nlq) + c'.ab₁) =
              ((1 / 8 : ℝ) * (p.b₁ - q.b₁) + (1 / 4 : ℝ) *
                (σ * (applyProj c.Qsel p.w₁ p.w₂).1 - σ * (applyProj c.Qsel q.w₁ q.w₂).1) +
                (1 / 8 : ℝ) * (((rep.1 - req.1) - (rep.2 - req.2)) / 2)) +
              (1 / 8 : ℝ) * (nlp - nlq) + (c.ab₁ - c'.ab₁) := by ring
          change |((1 / 8 : ℝ) * p.b₁ + (1 / 4 : ℝ) * σ * (applyProj c.Qsel p.w₁ p.w₂).1 +
                (1 / 8 : ℝ) * ((rep.1 - rep.2) / 2 + nlp) + c.ab₁) -
              ((1 / 8 : ℝ) * q.b₁ + (1 / 4 : ℝ) * σ * (applyProj c.Qsel q.w₁ q.w₂).1 +
                (1 / 8 : ℝ) * ((req.1 - req.2) / 2 + nlq) + c'.ab₁)| ≤ _
          rw [hrew]
          have ht1 := abs_add_le (((1 / 8 : ℝ) * (p.b₁ - q.b₁) + (1 / 4 : ℝ) *
            (σ * (applyProj c.Qsel p.w₁ p.w₂).1 - σ * (applyProj c.Qsel q.w₁ q.w₂).1) +
            (1 / 8 : ℝ) * (((rep.1 - req.1) - (rep.2 - req.2)) / 2)) +
            (1 / 8 : ℝ) * (nlp - nlq)) (c.ab₁ - c'.ab₁)
          have ht2 := abs_add_le ((1 / 8 : ℝ) * (p.b₁ - q.b₁) + (1 / 4 : ℝ) *
            (σ * (applyProj c.Qsel p.w₁ p.w₂).1 - σ * (applyProj c.Qsel q.w₁ q.w₂).1) +
            (1 / 8 : ℝ) * (((rep.1 - req.1) - (rep.2 - req.2)) / 2))
            ((1 / 8 : ℝ) * (nlp - nlq))
          linarith only [ht1, ht2, hlin.1, hnl_diff, hδ_ab1, hr0]
        · simp only [↓reduceIte, add_zero]
          have hrew : ((1 / 8 : ℝ) * p.b₁ + (1 / 4 : ℝ) * σ * (applyProj c.Qsel p.w₁ p.w₂).1 +
                (1 / 8 : ℝ) * ((rep.1 - rep.2) / 2) + c.ab₁) -
              ((1 / 8 : ℝ) * q.b₁ + (1 / 4 : ℝ) * σ * (applyProj c.Qsel q.w₁ q.w₂).1 +
                (1 / 8 : ℝ) * ((req.1 - req.2) / 2) + c'.ab₁) =
              ((1 / 8 : ℝ) * (p.b₁ - q.b₁) + (1 / 4 : ℝ) *
                (σ * (applyProj c.Qsel p.w₁ p.w₂).1 - σ * (applyProj c.Qsel q.w₁ q.w₂).1) +
                (1 / 8 : ℝ) * (((rep.1 - req.1) - (rep.2 - req.2)) / 2)) + (c.ab₁ - c'.ab₁) := by ring
          change |((1 / 8 : ℝ) * p.b₁ + (1 / 4 : ℝ) * σ * (applyProj c.Qsel p.w₁ p.w₂).1 +
                (1 / 8 : ℝ) * ((rep.1 - rep.2) / 2) + c.ab₁) -
              ((1 / 8 : ℝ) * q.b₁ + (1 / 4 : ℝ) * σ * (applyProj c.Qsel q.w₁ q.w₂).1 +
                (1 / 8 : ℝ) * ((req.1 - req.2) / 2) + c'.ab₁)| ≤ _
          rw [hrew]
          have htri := abs_add_le ((1 / 8 : ℝ) * (p.b₁ - q.b₁) + (1 / 4 : ℝ) *
            (σ * (applyProj c.Qsel p.w₁ p.w₂).1 - σ * (applyProj c.Qsel q.w₁ q.w₂).1) +
            (1 / 8 : ℝ) * (((rep.1 - req.1) - (rep.2 - req.2)) / 2)) (c.ab₁ - c'.ab₁)
          linarith only [htri, hlin.1, hδ_ab1, hr0]
      · dsimp only [nominalPortStep, evalForce]
        rw [if_pos heval, if_pos heval', ← hQ, ← hR, ← hU]
        cases hu : c.uSel
        · simp only [Bool.false_eq_true, ↓reduceIte, add_zero]
          have hrew : ((1 / 8 : ℝ) * p.b₂ + (1 / 4 : ℝ) * σ * (applyProj c.Qsel p.w₁ p.w₂).2 +
                (1 / 8 : ℝ) * ((rep.1 + rep.2) / 2) + c.ab₂) -
              ((1 / 8 : ℝ) * q.b₂ + (1 / 4 : ℝ) * σ * (applyProj c.Qsel q.w₁ q.w₂).2 +
                (1 / 8 : ℝ) * ((req.1 + req.2) / 2) + c'.ab₂) =
              ((1 / 8 : ℝ) * (p.b₂ - q.b₂) + (1 / 4 : ℝ) *
                (σ * (applyProj c.Qsel p.w₁ p.w₂).2 - σ * (applyProj c.Qsel q.w₁ q.w₂).2) +
                (1 / 8 : ℝ) * (((rep.1 - req.1) + (rep.2 - req.2)) / 2)) + (c.ab₂ - c'.ab₂) := by ring
          change |((1 / 8 : ℝ) * p.b₂ + (1 / 4 : ℝ) * σ * (applyProj c.Qsel p.w₁ p.w₂).2 +
                (1 / 8 : ℝ) * ((rep.1 + rep.2) / 2) + c.ab₂) -
              ((1 / 8 : ℝ) * q.b₂ + (1 / 4 : ℝ) * σ * (applyProj c.Qsel q.w₁ q.w₂).2 +
                (1 / 8 : ℝ) * ((req.1 + req.2) / 2) + c'.ab₂)| ≤ _
          rw [hrew]
          have htri := abs_add_le ((1 / 8 : ℝ) * (p.b₂ - q.b₂) + (1 / 4 : ℝ) *
            (σ * (applyProj c.Qsel p.w₁ p.w₂).2 - σ * (applyProj c.Qsel q.w₁ q.w₂).2) +
            (1 / 8 : ℝ) * (((rep.1 - req.1) + (rep.2 - req.2)) / 2)) (c.ab₂ - c'.ab₂)
          linarith only [htri, hlin.2, hδ_ab2, hr0]
        · simp only [↓reduceIte]
          have hrew : ((1 / 8 : ℝ) * p.b₂ + (1 / 4 : ℝ) * σ * (applyProj c.Qsel p.w₁ p.w₂).2 +
                (1 / 8 : ℝ) * ((rep.1 + rep.2) / 2 + nlp) + c.ab₂) -
              ((1 / 8 : ℝ) * q.b₂ + (1 / 4 : ℝ) * σ * (applyProj c.Qsel q.w₁ q.w₂).2 +
                (1 / 8 : ℝ) * ((req.1 + req.2) / 2 + nlq) + c'.ab₂) =
              ((1 / 8 : ℝ) * (p.b₂ - q.b₂) + (1 / 4 : ℝ) *
                (σ * (applyProj c.Qsel p.w₁ p.w₂).2 - σ * (applyProj c.Qsel q.w₁ q.w₂).2) +
                (1 / 8 : ℝ) * (((rep.1 - req.1) + (rep.2 - req.2)) / 2)) +
              (1 / 8 : ℝ) * (nlp - nlq) + (c.ab₂ - c'.ab₂) := by ring
          change |((1 / 8 : ℝ) * p.b₂ + (1 / 4 : ℝ) * σ * (applyProj c.Qsel p.w₁ p.w₂).2 +
                (1 / 8 : ℝ) * ((rep.1 + rep.2) / 2 + nlp) + c.ab₂) -
              ((1 / 8 : ℝ) * q.b₂ + (1 / 4 : ℝ) * σ * (applyProj c.Qsel q.w₁ q.w₂).2 +
                (1 / 8 : ℝ) * ((req.1 + req.2) / 2 + nlq) + c'.ab₂)| ≤ _
          rw [hrew]
          have ht1 := abs_add_le (((1 / 8 : ℝ) * (p.b₂ - q.b₂) + (1 / 4 : ℝ) *
            (σ * (applyProj c.Qsel p.w₁ p.w₂).2 - σ * (applyProj c.Qsel q.w₁ q.w₂).2) +
            (1 / 8 : ℝ) * (((rep.1 - req.1) + (rep.2 - req.2)) / 2)) +
            (1 / 8 : ℝ) * (nlp - nlq)) (c.ab₂ - c'.ab₂)
          have ht2 := abs_add_le ((1 / 8 : ℝ) * (p.b₂ - q.b₂) + (1 / 4 : ℝ) *
            (σ * (applyProj c.Qsel p.w₁ p.w₂).2 - σ * (applyProj c.Qsel q.w₁ q.w₂).2) +
            (1 / 8 : ℝ) * (((rep.1 - req.1) + (rep.2 - req.2)) / 2))
            ((1 / 8 : ℝ) * (nlp - nlq))
          linarith only [ht1, ht2, hlin.2, hnl_diff, hδ_ab2, hr0]
  have hm := max_le (max_le hb_le.1 hb_le.2) (max_le hw1_le hw2_le)
  dsimp only [r] at hm
  show max (max |(nominalPortStep c b7 b8 p).b₁ - (nominalPortStep c' b7 b8 q).b₁|
      |(nominalPortStep c b7 b8 p).b₂ - (nominalPortStep c' b7 b8 q).b₂|)
    (max |(nominalPortStep c b7 b8 p).w₁ - (nominalPortStep c' b7 b8 q).w₁|
      |(nominalPortStep c b7 b8 p).w₂ - (nominalPortStep c' b7 b8 q).w₂|) / 4 ≤
    (105 / 128 : ℝ) * portDist p q + δPort
  linarith only [hm]

/-! ## Section 4: Concrete Coupled Small-Gain Matrix `M_bi` and Iterated Perturbation Bound -/

/-- Discrete-command equality predicate for two `BiDCmd`s sharing all discrete settings
(`q`, `sw`, `evalOn`, `Qsel`, `Rsel`, `uSel`, `g`) while allowing arbitrary continuous input
perturbations `(u, v, a_b, d)` vs `(ũ, ṽ, ã_b, d̃)`. -/
def SameDiscreteBiDCmd (c c' : BiDCmd) : Prop :=
  c.q = c'.q ∧ c.sw = c'.sw ∧ c.evalOn = c'.evalOn ∧
  c.Qsel = c'.Qsel ∧ c.Rsel = c'.Rsel ∧ c.uSel = c'.uSel ∧ c.g = c'.g

/-- Exact continuous input perturbation `δ(c, c')` from `thm:bridge-bidirectional-small-gain`. -/
def inputPerturb (c c' : BiDCmd) : ℝ :=
  max (dist c.u c'.u)
    (max (‖c.v - c'.v‖ / 4)
      (max (max |c.ab₁ - c'.ab₁| |c.ab₂ - c'.ab₂| / 4)
           (max |c.d₁ - c'.d₁| |c.d₂ - c'.d₂| / 4)))

/-- Concrete one-step coupled matrix inequality `M_bi = [[1/2, 4 ε_fb], [2 η_θ, 105/128]]`
derived directly from `biCoreDStep` and `biPortStep` on any common 9-bit prefix fibre. -/
theorem biCoreStep_one_step_small_gain
    {εfb ηθ : ℝ} (hε0 : 0 ≤ εfb) (hε : εfb ≤ 1 / 128)
    (hη0 : 0 ≤ ηθ) (hη : ηθ ≤ 1 / 64)
    (c c' : BiDCmd) (hDisc : SameDiscreteBiDCmd c c')
    {x y : AsymCoreState} {p q : PortState}
    (hp : p ∈ portCube) (hq : q ∈ portCube)
    (hpref : ∀ k : ℕ, k < 9 → x.b.bits k = y.b.bits k) :
    let x' := biCoreDStep εfb c x p
    let y' := biCoreDStep εfb c' y q
    let p' := biPortStep ηθ c x.θ (x.b.bits 7) (x.b.bits 8) p
    let q' := biPortStep ηθ c' y.θ (y.b.bits 7) (y.b.bits 8) q
    let δ := inputPerturb c c'
    (∀ k : ℕ, k < 9 → x'.b.bits k = y'.b.bits k) ∧
    dist x' y' ≤ (1 / 2 : ℝ) * dist x y + 4 * εfb * portDist p q + δ ∧
    portDist p' q' ≤ 2 * ηθ * dist x y + (105 / 128 : ℝ) * portDist p q + δ ∧
    max (dist x' y') (portDist p' q') ≤
      (109 / 128 : ℝ) * max (dist x y) (portDist p q) + δ := by
  intro x' y' p' q' δ
  rcases hDisc with ⟨hQcmd, hSw, hEval, hQsel, hRsel, hUsel, hG⟩
  have hShift := asymShift_common_prefix_contraction hpref
  have hKeep : ∀ k : ℕ, k < 9 → x'.b.bits k = y'.b.bits k := by
    intro k hk
    dsimp [x', y', biCoreDStep]
    rw [← hSw]
    cases c.sw with
    | none => exact hShift.1 k hk
    | some jv =>
      rcases jv with ⟨j, v⟩
      by_cases hkj : k = j.val + 3
      · simp [asymScriptWrite, hkj]
      · simp [asymScriptWrite, Function.update_of_ne hkj, hShift.1 k hk]
  have hδ0 : 0 ≤ δ := dist_nonneg.trans (le_max_left _ _)
  have hδ_u : circleDist c.u.val c'.u.val ≤ δ := le_max_left _ _
  have hδ_v : ‖c.v - c'.v‖ / 4 ≤ δ := (le_max_left _ _).trans (le_max_right _ _)
  have hδ_p : max (max |c.ab₁ - c'.ab₁| |c.ab₂ - c'.ab₂| / 4)
      (max |c.d₁ - c'.d₁| |c.d₂ - c'.d₂| / 4) ≤ δ :=
    (le_max_right _ _).trans (le_max_right _ _)
  set dC := dist x y
  set dP := portDist p q
  have hdC0 : 0 ≤ dC := dist_nonneg
  have hdP0 : 0 ≤ dP := portDist_nonneg p q
  have hC_θ : circleDist x.θ.val y.θ.val ≤ dC := le_max_left _ _
  have hC_b : tapeDist x.b.bits y.b.bits ≤ dC := (le_max_left _ _).trans (le_max_right _ _)
  have hC_z : ‖x.z - y.z‖ ≤ dC :=
    ((le_max_left _ _).trans (le_max_right _ _)).trans (le_max_right _ _)
  have hb0 : x.b.bits 0 = y.b.bits 0 := hpref 0 (by omega)
  have hb7 : x.b.bits 7 = y.b.bits 7 := hpref 7 (by omega)
  have hb8 : x.b.bits 8 = y.b.bits 8 := hpref 8 (by omega)
  -- Row 1: core distance ≤ (1/2) dC + 4 εfb dP + δ
  have hRow1 : dist x' y' ≤ (1 / 2 : ℝ) * dC + 4 * εfb * dP + δ := by
    rw [coreDist_eq]
    unfold coreDist
    -- (a) Phase bound
    have hph : dist x'.θ y'.θ ≤ (1 / 2 : ℝ) * dC + 4 * εfb * dP + δ := by
      rw [circlePt_dist_eq]
      dsimp only [x', y', biCoreDStep]
      rw [wrapCircle_val, wrapCircle_val, circleDist_frac_left, circleDist_frac_right,
        ← hQcmd, hb0, hb8]
      set b1 : ℝ := if y.b.bits 0 then 1 else 0
      set σ : ℝ := if y.b.bits 8 then 1 else -1
      have hσ : |σ| = 1 := by dsimp [σ]; cases y.b.bits 8 <;> norm_num
      have hq_abs : |(c.q : ℝ)| ≤ 1 := by rcases c.hq with h | h | h <;> rw [h] <;> norm_num
      set A := (c.q : ℝ) * (1 / 32 : ℝ) * (b1 + ellFun x.z / 4) + εfb * σ * p.w₁
      set B := (c.q : ℝ) * (1 / 32 : ℝ) * (b1 + ellFun y.z / 4) + εfb * σ * q.w₁
      rw [add_assoc c.u.val, add_assoc c'.u.val]
      change circleDist (c.u.val + A) (c'.u.val + B) ≤ (1 / 2 : ℝ) * dC + 4 * εfb * dP + δ
      have htri : circleDist (c.u.val + A) (c'.u.val + B) ≤
          circleDist (c.u.val + A) (c'.u.val + A) + circleDist (c'.u.val + A) (c'.u.val + B) :=
        circleDist_triangle _ _ _
      have hshift_u : circleDist (c.u.val + A) (c'.u.val + A) = circleDist c.u.val c'.u.val := by
        unfold circleDist frac; ring_nf
      have hAB : circleDist (c'.u.val + A) (c'.u.val + B) ≤ |A - B| := by
        have := circleDist_le_abs (c'.u.val + A) (c'.u.val + B)
        simpa [add_sub_add_left_eq_sub] using this
      have hAB_diff : A - B = (c.q : ℝ) * (1 / 128 : ℝ) * ellFun (x.z - y.z) +
          εfb * σ * (p.w₁ - q.w₁) := by
        dsimp [A, B]; rw [map_sub]; ring
      have hℓ_le : |(c.q : ℝ) * (1 / 128 : ℝ) * ellFun (x.z - y.z)| ≤ (1 / 64 : ℝ) * dC := by
        rw [abs_mul, abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 128)]
        have h1 : |ellFun (x.z - y.z)| ≤ 2 * dC := by
          calc |ellFun (x.z - y.z)| = ‖ellFun (x.z - y.z)‖ := (Real.norm_eq_abs _).symm
            _ ≤ ‖ellFun‖ * ‖x.z - y.z‖ := ellFun.le_opNorm _
            _ ≤ 2 * dC := mul_le_mul ellFun_norm_lt_two.le hC_z (norm_nonneg _) (by norm_num)
        have h2 : |(c.q : ℝ)| * (1 / 128 : ℝ) ≤ 1 / 128 := by linarith
        have h3 := mul_le_mul h2 h1 (abs_nonneg _) (by norm_num)
        linarith
      have hw1_le : |εfb * σ * (p.w₁ - q.w₁)| ≤ 4 * εfb * dP := by
        rw [abs_mul, abs_mul, abs_of_nonneg hε0, hσ, mul_one]
        have hw : |p.w₁ - q.w₁| ≤ 4 * dP := portDist_w1_le p q
        have hm := mul_le_mul_of_nonneg_left hw hε0
        linarith
      have hAB_le : |A - B| ≤ (1 / 64 : ℝ) * dC + 4 * εfb * dP := by
        rw [hAB_diff]; exact (abs_add_le _ _).trans (add_le_add hℓ_le hw1_le)
      linarith
    -- (b) Tape bound ≤ (1/3) dC
    have htp : dist x'.b y'.b ≤ (1 / 2 : ℝ) * dC + 4 * εfb * dP + δ := by
      rw [tape_dist_eq]
      dsimp only [x', y', biCoreDStep]
      rw [← hSw]
      have hsw_le : ∀ b₁ b₂ : ℕ → Bool,
          tapeDist (asymScriptWrite c.sw b₁) (asymScriptWrite c.sw b₂) ≤ tapeDist b₁ b₂ := by
        intro b₁ b₂
        cases c.sw with
        | none => exact le_rfl
        | some jv =>
          rcases jv with ⟨j, v⟩
          classical
          by_cases h : ∃ n, asymScriptWrite (some (j, v)) b₁ n ≠ asymScriptWrite (some (j, v)) b₂ n
          · set k := Nat.find h
            have hk : asymScriptWrite (some (j, v)) b₁ k ≠ asymScriptWrite (some (j, v)) b₂ k :=
              Nat.find_spec h
            have hne : k ≠ j.val + 3 := by intro heq; rw [heq] at hk; simp [asymScriptWrite] at hk
            have hbb' : b₁ k ≠ b₂ k := by simpa [asymScriptWrite, Function.update_of_ne hne] using hk
            have hex : ∃ n, b₁ n ≠ b₂ n := ⟨k, hbb'⟩
            have hle : Nat.find hex ≤ k := Nat.find_min' hex hbb'
            simp only [tapeDist, dif_pos h, dif_pos hex]
            exact pow_le_pow_of_le_one (by norm_num) (by norm_num) (Nat.add_le_add_right hle 1)
          · rw [tapeDist, dif_neg h]; exact tapeDist_nonneg _ _
      have ht1 := (hsw_le _ _).trans hShift.2
      have h4p : 0 ≤ 4 * εfb * dP := by positivity
      linarith
    -- (c) Hilbert bound ≤ (1/2) dC + (εfb / 4) dP + ‖c.v - c'.v‖/4 ≤ (1/2) dC + 4 εfb dP + δ
    have hz : ‖x'.z - y'.z‖ ≤ (1 / 2 : ℝ) * dC + 4 * εfb * dP + δ := by
      dsimp only [x', y', biCoreDStep, asymHilbStep]
      rw [hb8]
      set b8 := y.b.bits 8
      have hfb_sub : hilbPortFeedback εfb b8 p.b₁ - hilbPortFeedback εfb b8 q.b₁ =
          hilbPortFeedback εfb b8 (p.b₁ - q.b₁) := by
        apply Lp.ext
        rw [ae_count_eq_iff]
        intro n
        have hs := Lp.coeFn_sub (hilbPortFeedback εfb b8 p.b₁) (hilbPortFeedback εfb b8 q.b₁)
        rw [ae_count_eq_iff] at hs
        rw [hs n, Pi.sub_apply]
        unfold hilbPortFeedback
        rw [singleBlock_apply, singleBlock_apply, singleBlock_apply]
        by_cases hn1 : n = 1
        · subst hn1
          simp only [↓reduceIte]
          cases b8 <;> (ext i; fin_cases i <;> (simp [mkPairR]; try ring))
        · simp [hn1]
      have hdiff :
          (asymHilbOp b8 x.z + (1 / 4 : ℝ) • c.v +
              ((1 / 32 : ℝ) * Real.cos (2 * Real.pi * x.θ.val)) • wVec +
              hilbPortFeedback εfb b8 p.b₁) -
            (asymHilbOp b8 y.z + (1 / 4 : ℝ) • c'.v +
              ((1 / 32 : ℝ) * Real.cos (2 * Real.pi * y.θ.val)) • wVec +
              hilbPortFeedback εfb b8 q.b₁) =
          asymHilbOp b8 (x.z - y.z) +
            ((1 / 32 : ℝ) * (Real.cos (2 * Real.pi * x.θ.val) -
              Real.cos (2 * Real.pi * y.θ.val))) • wVec +
            (1 / 4 : ℝ) • (c.v - c'.v) +
            (hilbPortFeedback εfb b8 p.b₁ - hilbPortFeedback εfb b8 q.b₁) := by
        rw [map_sub]; module
      rw [hdiff, hfb_sub]
      have htri : ‖asymHilbOp b8 (x.z - y.z) +
          ((1 / 32 : ℝ) * (Real.cos (2 * Real.pi * x.θ.val) -
            Real.cos (2 * Real.pi * y.θ.val))) • wVec +
          (1 / 4 : ℝ) • (c.v - c'.v) +
          hilbPortFeedback εfb b8 (p.b₁ - q.b₁)‖ ≤
          ‖asymHilbOp b8 (x.z - y.z)‖ +
          ‖((1 / 32 : ℝ) * (Real.cos (2 * Real.pi * x.θ.val) -
            Real.cos (2 * Real.pi * y.θ.val))) • wVec‖ +
          ‖(1 / 4 : ℝ) • (c.v - c'.v)‖ +
          ‖hilbPortFeedback εfb b8 (p.b₁ - q.b₁)‖ :=
        (norm_add_le _ _).trans (add_le_add ((norm_add_le _ _).trans (add_le_add (norm_add_le _ _) le_rfl)) le_rfl)
      have h1 : ‖asymHilbOp b8 (x.z - y.z)‖ ≤ (17 / 64 : ℝ) * dC :=
        ((asymHilbOp b8).le_opNorm _).trans
          (mul_le_mul (asymHilbOp_norm_le b8) hC_z (norm_nonneg _) (by norm_num))
      have h2 : ‖((1 / 32 : ℝ) * (Real.cos (2 * Real.pi * x.θ.val) -
          Real.cos (2 * Real.pi * y.θ.val))) • wVec‖ ≤ (‖wVec‖ / 4) * dC := by
        rw [norm_smul, Real.norm_eq_abs, abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 32)]
        have hc : |Real.cos (2 * Real.pi * x.θ.val) - Real.cos (2 * Real.pi * y.θ.val)| ≤ 8 * dC :=
          (cos_circleDist_lipschitz x.θ.val y.θ.val).trans (by linarith)
        have hm := mul_le_mul_of_nonneg_right hc (norm_nonneg wVec)
        nlinarith
      have h3 : ‖(1 / 4 : ℝ) • (c.v - c'.v)‖ ≤ δ := by
        rw [norm_smul, Real.norm_eq_abs, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 4)]
        linarith
      have h4 : ‖hilbPortFeedback εfb b8 (p.b₁ - q.b₁)‖ ≤ 4 * εfb * dP := by
        unfold hilbPortFeedback
        rw [norm_singleBlock]
        have hnorm_pair : ∀ t : ℝ, ‖if b8 then mkPairR t 0 else mkPairR 0 t‖ = |t| := by
          intro t
          suffices hsq : ‖if b8 then mkPairR t 0 else mkPairR 0 t‖ ^ 2 = |t| ^ 2 by
            nlinarith [norm_nonneg (if b8 then mkPairR t 0 else mkPairR 0 t), abs_nonneg t]
          cases b8 <;> simp [pairR_norm_sq, sq_abs]
        rw [hnorm_pair]
        rw [show εfb * (1 / 4 : ℝ) * (p.b₁ - q.b₁) / 4 = (εfb / 16) * (p.b₁ - q.b₁) by ring,
          abs_mul, abs_of_nonneg (by positivity)]
        have hb1d : |p.b₁ - q.b₁| ≤ 4 * dP := portDist_b1_le p q
        nlinarith
      have hwlt := norm_wVec_lt
      nlinarith
    -- (d) Cross-index separation is 0
    have hi : indexSep x'.b y'.b = 0 := by simp [indexSep, hKeep 8 (by omega)]
    rw [hi]
    have hpos_rhs : 0 ≤ (1 / 2 : ℝ) * dC + 4 * εfb * dP + δ := by positivity
    exact max_le hph (max_le htp (max_le hz hpos_rhs))
  -- Row 2: port distance ≤ 2 ηθ dC + (105/128) dP + δ
  have hRow2 : portDist p' q' ≤ 2 * ηθ * dC + (105 / 128 : ℝ) * dP + δ := by
    have hNom := nominalPortStep_lipschitz_perturbed c c' ⟨hEval, hQsel, hRsel, hUsel, hG⟩
      (y.b.bits 7) (y.b.bits 8) hp hq
    have hSin := sine_circleDist_lipschitz hη0 x.θ.val y.θ.val
    dsimp only [p', q', biPortStep]
    rw [hb7, hb8]
    set np := nominalPortStep c (y.b.bits 7) (y.b.bits 8) p
    set nq := nominalPortStep c' (y.b.bits 7) (y.b.bits 8) q
    have htri : portDist ⟨np.b₁ + ηθ * Real.sin (2 * Real.pi * x.θ.val), np.b₂, np.w₁, np.w₂⟩
        ⟨nq.b₁ + ηθ * Real.sin (2 * Real.pi * y.θ.val), nq.b₂, nq.w₁, nq.w₂⟩ ≤
        portDist np nq + |ηθ * (Real.sin (2 * Real.pi * x.θ.val) -
          Real.sin (2 * Real.pi * y.θ.val))| / 4 := by
      have hb1 : |(np.b₁ + ηθ * Real.sin (2 * Real.pi * x.θ.val)) -
          (nq.b₁ + ηθ * Real.sin (2 * Real.pi * y.θ.val))| ≤
          |np.b₁ - nq.b₁| + |ηθ * (Real.sin (2 * Real.pi * x.θ.val) -
            Real.sin (2 * Real.pi * y.θ.val))| := by
        rw [show (np.b₁ + ηθ * Real.sin (2 * Real.pi * x.θ.val)) -
            (nq.b₁ + ηθ * Real.sin (2 * Real.pi * y.θ.val)) =
          (np.b₁ - nq.b₁) + ηθ * (Real.sin (2 * Real.pi * x.θ.val) -
            Real.sin (2 * Real.pi * y.θ.val)) by ring]
        exact abs_add_le _ _
      have hs0 : 0 ≤ |ηθ * (Real.sin (2 * Real.pi * x.θ.val) -
          Real.sin (2 * Real.pi * y.θ.val))| := abs_nonneg _
      have hnb1 := portDist_b1_le np nq
      have hnb2 := portDist_b2_le np nq
      have hnw1 := portDist_w1_le np nq
      have hnw2 := portDist_w2_le np nq
      show max (max |(np.b₁ + ηθ * Real.sin (2 * Real.pi * x.θ.val)) -
            (nq.b₁ + ηθ * Real.sin (2 * Real.pi * y.θ.val))| |np.b₂ - nq.b₂|)
          (max |np.w₁ - nq.w₁| |np.w₂ - nq.w₂|) / 4 ≤
        portDist np nq + |ηθ * (Real.sin (2 * Real.pi * x.θ.val) -
          Real.sin (2 * Real.pi * y.θ.val))| / 4
      have hm : max (max |(np.b₁ + ηθ * Real.sin (2 * Real.pi * x.θ.val)) -
            (nq.b₁ + ηθ * Real.sin (2 * Real.pi * y.θ.val))| |np.b₂ - nq.b₂|)
          (max |np.w₁ - nq.w₁| |np.w₂ - nq.w₂|) ≤
        4 * portDist np nq + |ηθ * (Real.sin (2 * Real.pi * x.θ.val) -
          Real.sin (2 * Real.pi * y.θ.val))| := by
        apply max_le <;> apply max_le <;> linarith
      linarith
    have hηC : 2 * ηθ * circleDist x.θ.val y.θ.val ≤ 2 * ηθ * dC :=
      mul_le_mul_of_nonneg_left hC_θ (by linarith)
    linarith
  have hJoint := fibre_one_step_small_gain hε0 hε hη0 hη hdC0 hdP0 hRow1 hRow2
  exact ⟨hKeep, hRow1, hRow2, hJoint⟩

/-- Concrete iterated small-gain perturbation bound on trajectories of the bidirectional plant:
for common discrete D-command schedules `sched, sched'` with continuous perturbations `δ_j`,
`D_n ≤ (109/128)^n D_0 + ∑_{j=0}^{n-1} (109/128)^{n-1-j} δ_j`. -/
theorem biCore_iterated_small_gain_concrete
    {εfb ηθ : ℝ} (hε0 : 0 ≤ εfb) (hε : εfb ≤ 1 / 128)
    (hη0 : 0 ≤ ηθ) (hη : ηθ ≤ 1 / 64)
    (sched sched' : ℕ → BiDCmd)
    (hDisc : ∀ t : ℕ, SameDiscreteBiDCmd (sched t) (sched' t))
    (s₀ s₀' : BiCoreState)
    (hCore0 : s₀.1 ∈ coreSupport) (hPort0 : s₀.2 ∈ portCube)
    (hCore0' : s₀'.1 ∈ coreSupport) (hPort0' : s₀'.2 ∈ portCube)
    (hpref0 : ∀ k : ℕ, k < 9 → s₀.1.b.bits k = s₀'.1.b.bits k)
    (n : ℕ) :
    let traj := iterTraj (biCoreStep εfb ηθ) (fun t => BiCmd.dStep (sched t)) s₀
    let traj' := iterTraj (biCoreStep εfb ηθ) (fun t => BiCmd.dStep (sched' t)) s₀'
    let D : ℕ → ℝ := fun t => max (dist (traj t).1 (traj' t).1) (portDist (traj t).2 (traj' t).2)
    D n ≤ (109 / 128 : ℝ) ^ n * D 0 +
      ∑ j ∈ Finset.range n, (109 / 128 : ℝ) ^ (n - 1 - j) * inputPerturb (sched j) (sched' j) := by
  intro traj traj' D
  have hState : ∀ t : ℕ,
      (traj t).1 ∈ coreSupport ∧ (traj t).2 ∈ portCube ∧
      (traj' t).1 ∈ coreSupport ∧ (traj' t).2 ∈ portCube ∧
      (∀ k : ℕ, k < 9 → (traj t).1.b.bits k = (traj' t).1.b.bits k) := by
    intro t
    induction t with
    | zero => exact ⟨hCore0, hPort0, hCore0', hPort0', hpref0⟩
    | succ m ih =>
      obtain ⟨hc1, hp1, hc2, hp2, hpr⟩ := ih
      obtain ⟨hP1, hC1⟩ := biStep_support_invariance_and_totality hε0 hε hη0 hη
        (sched m) (traj m).1 (traj m).2 hc1
      obtain ⟨hP2, hC2⟩ := biStep_support_invariance_and_totality hε0 hε hη0 hη
        (sched' m) (traj' m).1 (traj' m).2 hc2
      have hSG := biCoreStep_one_step_small_gain hε0 hε hη0 hη (sched m) (sched' m) (hDisc m)
        hp1 hp2 hpr
      exact ⟨(hC1 (portCube_subset_ambient hp1)).2.2, (hP1 hp1).2.2.2.2,
        (hC2 (portCube_subset_ambient hp2)).2.2, (hP2 hp2).2.2.2.2, hSG.1⟩
  refine fibre_iterated_small_gain_bound (by norm_num : (0 : ℝ) ≤ 109 / 128) D
    (fun t => inputPerturb (sched t) (sched' t)) ?_ n
  intro t
  obtain ⟨_, hp1, _, hp2, hpr⟩ := hState t
  exact (biCoreStep_one_step_small_gain hε0 hε hη0 hη (sched t) (sched' t) (hDisc t)
    hp1 hp2 hpr).2.2.2

/-! ## Section 5: Seven-Channel Bidirectional `AdmissibleSystem` and Universal Split Infimum
`e_* ≥ 1/39366` with Active Gains (`ε_fb`, `η_θ`) -/

/-- The 7 fixed readout channels of `def:bridge-bidirectional-plant`:
`0`: `r₀ = θ`, `1`: `r₁ = θ` (weight `1/3`), `2`: `c = (c_B(b), z/16)`,
`3..6`: normalized port coordinates `b₁/4, b₂/4, w₁/4, w₂/4`. -/
def BiReadoutType : Fin 7 → Type
  | ⟨0, _⟩ => CirclePt
  | ⟨1, _⟩ => CirclePt
  | ⟨2, _⟩ => ℝ × Hilb2
  | ⟨3, _⟩ => ℝ
  | ⟨4, _⟩ => ℝ
  | ⟨5, _⟩ => ℝ
  | ⟨6, _⟩ => ℝ

instance (i : Fin 7) : MetricSpace (BiReadoutType i) :=
  match i with
  | ⟨0, _⟩ => inferInstanceAs (MetricSpace CirclePt)
  | ⟨1, _⟩ => inferInstanceAs (MetricSpace CirclePt)
  | ⟨2, _⟩ => inferInstanceAs (MetricSpace (ℝ × Hilb2))
  | ⟨3, _⟩ => inferInstanceAs (MetricSpace ℝ)
  | ⟨4, _⟩ => inferInstanceAs (MetricSpace ℝ)
  | ⟨5, _⟩ => inferInstanceAs (MetricSpace ℝ)
  | ⟨6, _⟩ => inferInstanceAs (MetricSpace ℝ)

def biReadout (i : Fin 7) (s : BiAmbient) : BiReadoutType i :=
  match i with
  | ⟨0, _⟩ => s.1.2.θ
  | ⟨1, _⟩ => s.1.2.θ
  | ⟨2, _⟩ => (ternaryCode s.1.2.b.bits, (1 / 16 : ℝ) • s.1.2.z)
  | ⟨3, _⟩ => s.2.b₁ / 4
  | ⟨4, _⟩ => s.2.b₂ / 4
  | ⟨5, _⟩ => s.2.w₁ / 4
  | ⟨6, _⟩ => s.2.w₂ / 4

def biChannelWeight : Fin 7 → ℝ
  | ⟨0, _⟩ => 1
  | ⟨1, _⟩ => 1 / 3
  | ⟨2, _⟩ => 1
  | ⟨3, _⟩ => 1
  | ⟨4, _⟩ => 1
  | ⟨5, _⟩ => 1
  | ⟨6, _⟩ => 1

/-- Paper V / Paper IX `AdmissibleSystem` for the bidirectional plant with gains `(ε_fb, η_θ)`. -/
def biSystem (εfb ηθ : ℝ) : AdmissibleSystem BiAmbient BiCmd (Fin 7) BiReadoutType where
  Phi := biAmbientStep εfb ηθ
  readout := biReadout
  channelWeight := biChannelWeight
  hWeightPos := fun i => by rcases i with ⟨iv, hiv⟩; interval_cases iv <;> simp [biChannelWeight]
  gamma := fun s => Metric.infDist s biSupport
  collapseSet := biCollapseSet

/-- Circle-distance subadditivity for differences:
`circleDist (x₁ - y₁) (x₂ - y₂) ≤ circleDist x₁ x₂ + circleDist y₁ y₂`. -/
private lemma circleDist_sub_le (x₁ y₁ x₂ y₂ : ℝ) :
    circleDist (x₁ - y₁) (x₂ - y₂) ≤ circleDist x₁ x₂ + circleDist y₁ y₂ := by
  have hex : ∀ a b : ℝ, ∃ k : ℤ, circleDist a b = |a - b - (k : ℝ)| := by
    intro a b
    unfold circleDist
    by_cases h : frac (a - b) ≤ 1 - frac (a - b)
    · refine ⟨Int.floor (a - b), ?_⟩
      rw [min_eq_left h]; exact (abs_of_nonneg (frac_nonneg _)).symm
    · refine ⟨Int.floor (a - b) + 1, ?_⟩
      rw [min_eq_right (le_of_not_ge h)]
      have hneg : a - b - ((Int.floor (a - b) + 1 : ℤ) : ℝ) ≤ 0 := by
        push_cast; linarith [Int.lt_floor_add_one (a - b)]
      rw [abs_of_nonpos hneg]; unfold frac; push_cast; ring
  obtain ⟨k₁, hk₁⟩ := hex x₁ x₂
  obtain ⟨k₂, hk₂⟩ := hex y₁ y₂
  have hshift : circleDist (x₁ - y₁) (x₂ - y₂) =
      circleDist ((x₁ - y₁) - ((k₁ - k₂ : ℤ) : ℝ)) (x₂ - y₂) := by
    unfold circleDist frac
    have hsub : (x₁ - y₁) - ((k₁ - k₂ : ℤ) : ℝ) - (x₂ - y₂) =
        ((x₁ - y₁) - (x₂ - y₂)) - ((k₁ - k₂ : ℤ) : ℝ) := by ring
    rw [hsub, Int.floor_sub_intCast]; push_cast; ring_nf
  rw [hshift]
  refine (circleDist_le_abs _ _).trans ?_
  have hrew : ((x₁ - y₁) - ((k₁ - k₂ : ℤ) : ℝ)) - (x₂ - y₂) =
      (x₁ - x₂ - (k₁ : ℝ)) - (y₁ - y₂ - (k₂ : ℝ)) := by push_cast; ring
  rw [hrew, hk₁, hk₂]
  exact abs_sub _ _

/-- Open-loop port reference step (`η_θ = 0`, `evalOn = false`, `Q = I`, `g = 1`) for Case 2
of the global split-product certificate. -/
private def openLoopPortStep (σ ab₁ ab₂ d₁ d₂ : ℝ) (p : PortState) : PortState :=
  ⟨(1 / 8 : ℝ) * p.b₁ + (1 / 4 : ℝ) * σ * p.w₁ + ab₁,
   (1 / 8 : ℝ) * p.b₂ + (1 / 4 : ℝ) * σ * p.w₂ + ab₂,
   (1 / 8 : ℝ) * p.w₁ + (1 / 4 : ℝ) * σ * p.b₁ + d₁,
   (1 / 8 : ℝ) * p.w₂ + (1 / 4 : ℝ) * σ * p.b₂ + d₂⟩

/-- One-step open-loop contraction (`3/8`) plus active phase-sensing drift `η_θ / 4` between
an active bidirectional port trajectory and the zero-`η_θ` open-loop reference. -/
private lemma active_vs_openLoop_port_step
    {ηθ : ℝ} (hη0 : 0 ≤ ηθ) (b7 b8 : Bool) (θ : CirclePt)
    (ab₁ ab₂ d₁ d₂ : ℝ)
    (hab₁ : |ab₁| ≤ 1 / 4) (hab₂ : |ab₂| ≤ 1 / 4)
    (hd₁ : |d₁| ≤ 1 / 4) (hd₂ : |d₂| ≤ 1 / 4)
    (p pRef : PortState) :
    let σ : ℝ := if b8 then 1 else -1
    let c := biPulseDCmd ab₁ ab₂ d₁ d₂ hab₁ hab₂ hd₁ hd₂
    portDist (biPortStep ηθ c θ b7 b8 p) (openLoopPortStep σ ab₁ ab₂ d₁ d₂ pRef) ≤
      (3 / 8 : ℝ) * portDist p pRef + ηθ / 4 := by
  intro σ c
  set r : ℝ := 4 * portDist p pRef
  have hdb1 : |p.b₁ - pRef.b₁| ≤ r := portDist_b1_le p pRef
  have hdb2 : |p.b₂ - pRef.b₂| ≤ r := portDist_b2_le p pRef
  have hdw1 : |p.w₁ - pRef.w₁| ≤ r := portDist_w1_le p pRef
  have hdw2 : |p.w₂ - pRef.w₂| ≤ r := portDist_w2_le p pRef
  have hσ : |σ| = 1 := by dsimp [σ]; cases b8 <;> norm_num
  have hsin : |ηθ * Real.sin (2 * Real.pi * θ.val)| ≤ ηθ := by
    rw [abs_mul, abs_of_nonneg hη0]
    exact (mul_le_mul_of_nonneg_left (Real.abs_sin_le_one _) hη0).trans (by rw [mul_one])
  have hb1 : |(biPortStep ηθ c θ b7 b8 p).b₁ - (openLoopPortStep σ ab₁ ab₂ d₁ d₂ pRef).b₁| ≤
      (3 / 8 : ℝ) * r + ηθ := by
    dsimp [biPortStep, nominalPortStep, evalForce, c, biPulseDCmd, applyProj, openLoopPortStep, σ]
    have hrew : ((1 / 8 : ℝ) * p.b₁ + (1 / 4 : ℝ) * (if b8 then (1 : ℝ) else -1) * p.w₁ + 0 + ab₁ +
          ηθ * Real.sin (2 * Real.pi * θ.val)) -
        ((1 / 8 : ℝ) * pRef.b₁ + (1 / 4 : ℝ) * (if b8 then (1 : ℝ) else -1) * pRef.w₁ + ab₁) =
        (1 / 8 : ℝ) * (p.b₁ - pRef.b₁) + (1 / 4 : ℝ) * (if b8 then (1 : ℝ) else -1) * (p.w₁ - pRef.w₁) +
          ηθ * Real.sin (2 * Real.pi * θ.val) := by ring
    rw [hrew]
    have ht1 := abs_add_le ((1 / 8 : ℝ) * (p.b₁ - pRef.b₁) +
      (1 / 4 : ℝ) * (if b8 then (1 : ℝ) else -1) * (p.w₁ - pRef.w₁))
      (ηθ * Real.sin (2 * Real.pi * θ.val))
    have ht2 := abs_add_le ((1 / 8 : ℝ) * (p.b₁ - pRef.b₁))
      ((1 / 4 : ℝ) * (if b8 then (1 : ℝ) else -1) * (p.w₁ - pRef.w₁))
    simp only [abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 8),
      abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 4)] at ht2
    have hs1 : |(if b8 then (1 : ℝ) else -1)| = 1 := hσ
    rw [hs1, mul_one] at ht2
    linarith
  have hb2 : |(biPortStep ηθ c θ b7 b8 p).b₂ - (openLoopPortStep σ ab₁ ab₂ d₁ d₂ pRef).b₂| ≤
      (3 / 8 : ℝ) * r + ηθ := by
    dsimp [biPortStep, nominalPortStep, evalForce, c, biPulseDCmd, applyProj, openLoopPortStep, σ]
    have hrew : ((1 / 8 : ℝ) * p.b₂ + (1 / 4 : ℝ) * (if b8 then (1 : ℝ) else -1) * p.w₂ + 0 + ab₂) -
        ((1 / 8 : ℝ) * pRef.b₂ + (1 / 4 : ℝ) * (if b8 then (1 : ℝ) else -1) * pRef.w₂ + ab₂) =
        (1 / 8 : ℝ) * (p.b₂ - pRef.b₂) + (1 / 4 : ℝ) * (if b8 then (1 : ℝ) else -1) * (p.w₂ - pRef.w₂) := by
      ring
    rw [hrew]
    have htri := abs_add_le ((1 / 8 : ℝ) * (p.b₂ - pRef.b₂))
      ((1 / 4 : ℝ) * (if b8 then (1 : ℝ) else -1) * (p.w₂ - pRef.w₂))
    simp only [abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 8),
      abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 4)] at htri
    have hs1 : |(if b8 then (1 : ℝ) else -1)| = 1 := hσ
    rw [hs1, mul_one] at htri
    linarith
  have hw1 : |(biPortStep ηθ c θ b7 b8 p).w₁ - (openLoopPortStep σ ab₁ ab₂ d₁ d₂ pRef).w₁| ≤
      (3 / 8 : ℝ) * r + ηθ := by
    dsimp [biPortStep, nominalPortStep, c, biPulseDCmd, applyProj, openLoopPortStep, σ]
    have hrew : ((1 / 8 : ℝ) * p.w₁ + (1 / 4 : ℝ) * 1 * (if b8 then (1 : ℝ) else -1) * p.b₁ + d₁) -
        ((1 / 8 : ℝ) * pRef.w₁ + (1 / 4 : ℝ) * (if b8 then (1 : ℝ) else -1) * pRef.b₁ + d₁) =
        (1 / 8 : ℝ) * (p.w₁ - pRef.w₁) + (1 / 4 : ℝ) * (if b8 then (1 : ℝ) else -1) * (p.b₁ - pRef.b₁) := by
      ring
    rw [hrew]
    have htri := abs_add_le ((1 / 8 : ℝ) * (p.w₁ - pRef.w₁))
      ((1 / 4 : ℝ) * (if b8 then (1 : ℝ) else -1) * (p.b₁ - pRef.b₁))
    simp only [abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 8),
      abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 4)] at htri
    have hs1 : |(if b8 then (1 : ℝ) else -1)| = 1 := hσ
    rw [hs1, mul_one] at htri
    linarith
  have hw2 : |(biPortStep ηθ c θ b7 b8 p).w₂ - (openLoopPortStep σ ab₁ ab₂ d₁ d₂ pRef).w₂| ≤
      (3 / 8 : ℝ) * r + ηθ := by
    dsimp [biPortStep, nominalPortStep, c, biPulseDCmd, applyProj, openLoopPortStep, σ]
    have hrew : ((1 / 8 : ℝ) * p.w₂ + (1 / 4 : ℝ) * 1 * (if b8 then (1 : ℝ) else -1) * p.b₂ + d₂) -
        ((1 / 8 : ℝ) * pRef.w₂ + (1 / 4 : ℝ) * (if b8 then (1 : ℝ) else -1) * pRef.b₂ + d₂) =
        (1 / 8 : ℝ) * (p.w₂ - pRef.w₂) + (1 / 4 : ℝ) * (if b8 then (1 : ℝ) else -1) * (p.b₂ - pRef.b₂) := by
      ring
    rw [hrew]
    have htri := abs_add_le ((1 / 8 : ℝ) * (p.w₂ - pRef.w₂))
      ((1 / 4 : ℝ) * (if b8 then (1 : ℝ) else -1) * (p.b₂ - pRef.b₂))
    simp only [abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 8),
      abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 4)] at htri
    have hs1 : |(if b8 then (1 : ℝ) else -1)| = 1 := hσ
    rw [hs1, mul_one] at htri
    linarith
  have hm := max_le (max_le hb1 hb2) (max_le hw1 hw2)
  dsimp only [r] at hm
  show max (max |(biPortStep ηθ c θ b7 b8 p).b₁ - (openLoopPortStep σ ab₁ ab₂ d₁ d₂ pRef).b₁|
      |(biPortStep ηθ c θ b7 b8 p).b₂ - (openLoopPortStep σ ab₁ ab₂ d₁ d₂ pRef).b₂|)
    (max |(biPortStep ηθ c θ b7 b8 p).w₁ - (openLoopPortStep σ ab₁ ab₂ d₁ d₂ pRef).w₁|
      |(biPortStep ηθ c θ b7 b8 p).w₂ - (openLoopPortStep σ ab₁ ab₂ d₁ d₂ pRef).w₂|) / 4 ≤
    (3 / 8 : ℝ) * portDist p pRef + ηθ / 4
  linarith

/-- Six-step washout + opposite-port pulse schedule for Case 2 (pulses at step `4 → 5`,
zero inputs at `0..3` and `5`, read at `t = 6`). -/
private def washoutPulseCmd (sel : Fin 4) (t : ℕ) : BiCmd :=
  if t = 4 then
    match sel with
    | ⟨0, _⟩ => BiCmd.dStep (biPulseDCmd 0 0 (1 / 4) 0 (by norm_num) (by norm_num) (by norm_num) (by norm_num))
    | ⟨1, _⟩ => BiCmd.dStep (biPulseDCmd 0 0 0 (1 / 4) (by norm_num) (by norm_num) (by norm_num) (by norm_num))
    | ⟨2, _⟩ => BiCmd.dStep (biPulseDCmd (1 / 4) 0 0 0 (by norm_num) (by norm_num) (by norm_num) (by norm_num))
    | ⟨3, _⟩ => BiCmd.dStep (biPulseDCmd 0 (1 / 4) 0 0 (by norm_num) (by norm_num) (by norm_num) (by norm_num))
  else
    BiCmd.dStep biShamDCmd

private def washoutInputs (sel : Fin 4) (t : ℕ) : ℝ × ℝ × ℝ × ℝ :=
  if t = 4 then
    match sel with
    | ⟨0, _⟩ => (0, 0, 1 / 4, 0)
    | ⟨1, _⟩ => (0, 0, 0, 1 / 4)
    | ⟨2, _⟩ => (1 / 4, 0, 0, 0)
    | ⟨3, _⟩ => (0, 1 / 4, 0, 0)
  else (0, 0, 0, 0)

/-- Exact 6-step deviation bound from the zero-initial open-loop reference under active gains:
`portDist (traj 6).2 (ref 6) ≤ (729 / 1048576) + 1 / 160`, and exact `t = 6` reference
coordinate equals `σ / 16` (`σ / 64` normalized). -/
private theorem washout_six_step_active_bound
    {εfb ηθ : ℝ} (hη0 : 0 ≤ ηθ) (hη : ηθ ≤ 1 / 64)
    (sel : Fin 4) (s : BiAmbient) (hp : s.2 ∈ portCube) :
    let σ : ℝ := if s.1.2.b.bits 8 then 1 else -1
    let traj := iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd sel) s
    let ref : ℕ → PortState := iterTraj
      (fun (inp : ℝ × ℝ × ℝ × ℝ) p => openLoopPortStep σ inp.1 inp.2.1 inp.2.2.1 inp.2.2.2 p)
      (washoutInputs sel) zeroPort
    portDist (traj 6).2 (ref 6) ≤ (729 / 1048576 : ℝ) + 1 / 160 ∧
    (match sel with
      | ⟨0, _⟩ => (ref 6).b₁ / 4 = σ / 64
      | ⟨1, _⟩ => (ref 6).b₂ / 4 = σ / 64
      | ⟨2, _⟩ => (ref 6).w₁ / 4 = σ / 64
      | ⟨3, _⟩ => (ref 6).w₂ / 4 = σ / 64) := by
  intro σ traj ref
  -- Bit 8 is preserved along washoutPulseCmd (no switch writes, no headFlip)
  have hb8_keep : ∀ t : ℕ, (traj t).1.2.b.bits 8 = s.1.2.b.bits 8 := by
    intro t
    induction t with
    | zero => rfl
    | succ k ih =>
      rw [show traj (k + 1) = biAmbientStep εfb ηθ (washoutPulseCmd sel k) (traj k) from rfl]
      unfold washoutPulseCmd
      by_cases hk4 : k = 4
      · rw [if_pos hk4]
        rcases sel with ⟨sv, hsv⟩
        interval_cases sv <;>
          simpa [biAmbientStep, biCoreStep, biCoreDStep, embedCore, biPulseDCmd, asymScriptWrite,
            asymShift] using ih
      · rw [if_neg hk4]
        simpa [biAmbientStep, biCoreStep, biCoreDStep, embedCore, biShamDCmd, asymScriptWrite,
          asymShift] using ih
  -- One-step recurrence D(t+1) ≤ (3/8) D(t) + ηθ / 4
  have hStep : ∀ t : ℕ, portDist (traj (t + 1)).2 (ref (t + 1)) ≤
      (3 / 8 : ℝ) * portDist (traj t).2 (ref t) + ηθ / 4 := by
    intro t
    have hbit := hb8_keep t
    change portDist (biAmbientStep εfb ηθ (washoutPulseCmd sel t) (traj t)).2
      (openLoopPortStep σ (washoutInputs sel t).1 (washoutInputs sel t).2.1
        (washoutInputs sel t).2.2.1 (washoutInputs sel t).2.2.2 (ref t)) ≤ _
    unfold washoutPulseCmd washoutInputs
    by_cases ht4 : t = 4
    · rw [if_pos ht4, if_pos ht4]
      rcases sel with ⟨sv, hsv⟩
      interval_cases sv
      · simpa [biAmbientStep, biCoreStep, hbit, σ] using
          active_vs_openLoop_port_step hη0 ((traj t).1.2.b.bits 7) (s.1.2.b.bits 8) (traj t).1.2.θ
            0 0 (1 / 4) 0 (by norm_num) (by norm_num) (by norm_num) (by norm_num) (traj t).2 (ref t)
      · simpa [biAmbientStep, biCoreStep, hbit, σ] using
          active_vs_openLoop_port_step hη0 ((traj t).1.2.b.bits 7) (s.1.2.b.bits 8) (traj t).1.2.θ
            0 0 0 (1 / 4) (by norm_num) (by norm_num) (by norm_num) (by norm_num) (traj t).2 (ref t)
      · simpa [biAmbientStep, biCoreStep, hbit, σ] using
          active_vs_openLoop_port_step hη0 ((traj t).1.2.b.bits 7) (s.1.2.b.bits 8) (traj t).1.2.θ
            (1 / 4) 0 0 0 (by norm_num) (by norm_num) (by norm_num) (by norm_num) (traj t).2 (ref t)
      · simpa [biAmbientStep, biCoreStep, hbit, σ] using
          active_vs_openLoop_port_step hη0 ((traj t).1.2.b.bits 7) (s.1.2.b.bits 8) (traj t).1.2.θ
            0 (1 / 4) 0 0 (by norm_num) (by norm_num) (by norm_num) (by norm_num) (traj t).2 (ref t)
    · rw [if_neg ht4, if_neg ht4]
      simpa [biAmbientStep, biCoreStep, biShamDCmd, biPulseDCmd, hbit, σ] using
        active_vs_openLoop_port_step hη0 ((traj t).1.2.b.bits 7) (s.1.2.b.bits 8) (traj t).1.2.θ
          0 0 0 0 (by norm_num) (by norm_num) (by norm_num) (by norm_num) (traj t).2 (ref t)
  -- Initial distance portDist s.2 0 ≤ 1/4
  have hD0 : portDist (traj 0).2 (ref 0) ≤ 1 / 4 := by
    change portDist s.2 zeroPort ≤ 1 / 4
    unfold portDist zeroPort
    simp only [sub_zero]
    have hm := max_le (max_le hp.1 hp.2.1) (max_le hp.2.2.1 hp.2.2.2)
    linarith
  have hIter := fibre_iterated_small_gain_bound (by norm_num : (0 : ℝ) ≤ 3 / 8)
    (fun t => portDist (traj t).2 (ref t)) (fun _ => ηθ / 4) hStep 6
  have hSum6 : ∑ j ∈ Finset.range 6, (3 / 8 : ℝ) ^ (6 - 1 - j) * (ηθ / 4) ≤ 1 / 160 := by
    simp only [Finset.sum_range_succ, Finset.range_zero, Finset.sum_empty, zero_add]
    norm_num
    linarith
  have hDist6 : portDist (traj 6).2 (ref 6) ≤ (729 / 1048576 : ℝ) + 1 / 160 := by
    have hpow : (3 / 8 : ℝ) ^ 6 * (1 / 4 : ℝ) = 729 / 1048576 := by norm_num
    have hmul : (3 / 8 : ℝ) ^ 6 * portDist (traj 0).2 (ref 0) ≤ (3 / 8 : ℝ) ^ 6 * (1 / 4 : ℝ) :=
      mul_le_mul_of_nonneg_left hD0 (by positivity)
    linarith
  refine ⟨hDist6, ?_⟩
  rcases sel with ⟨sv, hsv⟩
  interval_cases sv
  · dsimp only [ref, iterTraj, washoutInputs, openLoopPortStep, zeroPort]; norm_num; ring
  · dsimp only [ref, iterTraj, washoutInputs, openLoopPortStep, zeroPort]; norm_num; ring
  · dsimp only [ref, iterTraj, washoutInputs, openLoopPortStep, zeroPort]; norm_num; ring
  · dsimp only [ref, iterTraj, washoutInputs, openLoopPortStep, zeroPort]; norm_num; ring

/-- Genuine universal (`∀`) global split-product lower bound `e_* ≥ 1/39366` over all 7 fixed
channels WITH ACTIVE FEEDBACK GAINS (`0 ≤ ε_fb ≤ 1/128`, `0 ≤ η_θ ≤ 1/64`). -/
theorem biSystem_split_lower_bound
    {εfb ηθ : ℝ} (_hε0 : 0 ≤ εfb) (_hε : εfb ≤ 1 / 128)
    (hη0 : 0 ≤ ηθ) (hη : ηθ ≤ 1 / 64)
    {X₁ X₂ : Type*} [Nontrivial X₁] [Nontrivial X₂]
    (comp : SplitProductComparator (biSystem εfb ηθ) biSupport X₁ X₂) :
    (1 / 39366 : ℝ) ≤ comp.err := by
  by_contra hlt
  push Not at hlt
  -- Core channel separation helpers
  have hHeadCodeSep : ∀ a b : biSupport, a.1.1.2.b.bits 0 ≠ b.1.1.2.b.bits 0 →
      (1 / 3 : ℝ) ≤ dist ((biSystem εfb ηθ).readout ⟨2, by omega⟩ a.1)
                         ((biSystem εfb ηθ).readout ⟨2, by omega⟩ b.1) := by
    intro a b hne
    have hge := tapeDist_ge_of_ne_at (b := a.1.1.2.b.bits) (b' := b.1.1.2.b.bits) (i := 0) hne
    have hbi := (ternaryCode_bilipschitz a.1.1.2.b.bits b.1.1.2.b.bits).1
    have hle : |ternaryCode a.1.1.2.b.bits - ternaryCode b.1.1.2.b.bits| ≤
        dist (ternaryCode a.1.1.2.b.bits, (1 / 16 : ℝ) • a.1.1.2.z)
             (ternaryCode b.1.1.2.b.bits, (1 / 16 : ℝ) • b.1.1.2.z) := by
      rw [Prod.dist_eq, Real.dist_eq]; exact le_max_left _ _
    norm_num at hge
    change (1 / 3 : ℝ) ≤ dist (ternaryCode a.1.1.2.b.bits, (1 / 16 : ℝ) • a.1.1.2.z)
      (ternaryCode b.1.1.2.b.bits, (1 / 16 : ℝ) • b.1.1.2.z)
    linarith
  have hIdxCodeSep : ∀ a b : biSupport, a.1.1.2.b.bits 8 ≠ b.1.1.2.b.bits 8 →
      (1 / 3 : ℝ) ^ 9 ≤ dist ((biSystem εfb ηθ).readout ⟨2, by omega⟩ a.1)
                             ((biSystem εfb ηθ).readout ⟨2, by omega⟩ b.1) := by
    intro a b hne
    have hge := tapeDist_ge_of_ne_at (b := a.1.1.2.b.bits) (b' := b.1.1.2.b.bits) (i := 8) hne
    have hbi := (ternaryCode_bilipschitz a.1.1.2.b.bits b.1.1.2.b.bits).1
    have hle : |ternaryCode a.1.1.2.b.bits - ternaryCode b.1.1.2.b.bits| ≤
        dist (ternaryCode a.1.1.2.b.bits, (1 / 16 : ℝ) • a.1.1.2.z)
             (ternaryCode b.1.1.2.b.bits, (1 / 16 : ℝ) • b.1.1.2.z) := by
      rw [Prod.dist_eq, Real.dist_eq]; exact le_max_left _ _
    change (1 / 3 : ℝ) ^ 9 ≤ dist (ternaryCode a.1.1.2.b.bits, (1 / 16 : ℝ) • a.1.1.2.z)
      (ternaryCode b.1.1.2.b.bits, (1 / 16 : ℝ) • b.1.1.2.z)
    linarith
  -- Case 1 helper: signed D_{0, ±1, 0} phase contrast cancels ε_fb σ w_1 identically
  let cmdP := BiCmd.dStep (biProbeDCmd 1 (Or.inr (Or.inr rfl)))
  let cmdM := BiCmd.dStep (biProbeDCmd (-1) (Or.inl rfl))
  have hSignedContrast : ∀ a b : biSupport, a.1.1.2.b.bits 0 ≠ b.1.1.2.b.bits 0 →
      (1 / 32 : ℝ) ≤
        circleDist (biAmbientStep εfb ηθ cmdP a.1).1.2.θ.val (biAmbientStep εfb ηθ cmdP b.1).1.2.θ.val +
        circleDist (biAmbientStep εfb ηθ cmdM a.1).1.2.θ.val (biAmbientStep εfb ηθ cmdM b.1).1.2.θ.val := by
    intro a b hne
    have haz : a.1.1.2.z ∈ hilbBox := ((mem_asymSupport_iff a.1.1).mp a.2.1).2
    have hbz : b.1.1.2.z ∈ hilbBox := ((mem_asymSupport_iff b.1.1).mp b.2.1).2
    have hℓa := abs_le.mp (abs_ellFun_le_one haz)
    have hℓb := abs_le.mp (abs_ellFun_le_one hbz)
    set ba : ℝ := if a.1.1.2.b.bits 0 then 1 else 0
    set bb : ℝ := if b.1.1.2.b.bits 0 then 1 else 0
    set σa : ℝ := if a.1.1.2.b.bits 8 then 1 else -1
    set σb : ℝ := if b.1.1.2.b.bits 8 then 1 else -1
    set θap := (0 : ℝ) + (1 : ℝ) * (1 / 32 : ℝ) * (ba + ellFun a.1.1.2.z / 4) + εfb * σa * a.1.2.w₁
    set θam := (0 : ℝ) + (-1 : ℝ) * (1 / 32 : ℝ) * (ba + ellFun a.1.1.2.z / 4) + εfb * σa * a.1.2.w₁
    set θbp := (0 : ℝ) + (1 : ℝ) * (1 / 32 : ℝ) * (bb + ellFun b.1.1.2.z / 4) + εfb * σb * b.1.2.w₁
    set θbm := (0 : ℝ) + (-1 : ℝ) * (1 / 32 : ℝ) * (bb + ellFun b.1.1.2.z / 4) + εfb * σb * b.1.2.w₁
    have hCancA := signed_phase_contrast_cancels_world_feedback 0 (1 / 32) ba (ellFun a.1.1.2.z) εfb σa a.1.2.w₁
    have hCancB := signed_phase_contrast_cancels_world_feedback 0 (1 / 32) bb (ellFun b.1.1.2.z) εfb σb b.1.2.w₁
    have hSub := circleDist_sub_le θap θam θbp θbm
    have hGap : (1 / 32 : ℝ) ≤ circleDist (θap - θam) (θbp - θbm) := by
      rw [show θap - θam = 2 * (1 / 32 : ℝ) * (ba + ellFun a.1.1.2.z / 4) from hCancA,
          show θbp - θbm = 2 * (1 / 32 : ℝ) * (bb + ellFun b.1.1.2.z / 4) from hCancB]
      by_cases ha0 : a.1.1.2.b.bits 0 = true <;> by_cases hb0 : b.1.1.2.b.bits 0 = true
      · exact absurd (ha0.trans hb0.symm) hne
      · have hba : ba = 1 := by simp [ba, ha0]
        have hbb : bb = 0 := by simp [bb, hb0]
        rw [hba, hbb]
        have hle : |2 * (1 / 32 : ℝ) * (1 + ellFun a.1.1.2.z / 4) -
            2 * (1 / 32 : ℝ) * (0 + ellFun b.1.1.2.z / 4)| ≤ 1 / 2 :=
          abs_le.mpr ⟨by linarith, by linarith⟩
        rw [circleDist_eq_abs_of_le_half hle, abs_of_nonneg (by linarith)]; linarith
      · have hba : ba = 0 := by simp [ba, ha0]
        have hbb : bb = 1 := by simp [bb, hb0]
        rw [hba, hbb]
        have hle : |2 * (1 / 32 : ℝ) * (0 + ellFun a.1.1.2.z / 4) -
            2 * (1 / 32 : ℝ) * (1 + ellFun b.1.1.2.z / 4)| ≤ 1 / 2 :=
          abs_le.mpr ⟨by linarith, by linarith⟩
        rw [circleDist_eq_abs_of_le_half hle, abs_of_nonpos (by linarith)]; linarith
      · exact absurd ((Bool.eq_false_iff.mpr ha0).trans (Bool.eq_false_iff.mpr hb0).symm) hne
    have hEqP : circleDist (biAmbientStep εfb ηθ cmdP a.1).1.2.θ.val
        (biAmbientStep εfb ηθ cmdP b.1).1.2.θ.val = circleDist θap θbp := by
      dsimp [biAmbientStep, biCoreStep, biCoreDStep, embedCore, cmdP, biProbeDCmd, circleZero]
      rw [wrapCircle_val, wrapCircle_val, circleDist_frac_left, circleDist_frac_right]
      simp [θap, θbp, ba, bb, σa, σb]
    have hEqM : circleDist (biAmbientStep εfb ηθ cmdM a.1).1.2.θ.val
        (biAmbientStep εfb ηθ cmdM b.1).1.2.θ.val = circleDist θam θbm := by
      dsimp [biAmbientStep, biCoreStep, biCoreDStep, embedCore, cmdM, biProbeDCmd, circleZero]
      rw [wrapCircle_val, wrapCircle_val, circleDist_frac_left, circleDist_frac_right]
      simp [θam, θbm, ba, bb, σa, σb]
    rw [hEqP, hEqM]
    linarith
  -- Split into Case 1 (a phase channel lies opposite the code channel) vs Case 2 (all 3 core channels together)
  by_cases hCase1 : comp.side ⟨0, by omega⟩ ≠ comp.side ⟨2, by omega⟩ ∨
      comp.side ⟨1, by omega⟩ ≠ comp.side ⟨2, by omega⟩
  · -- CASE 1: Core channels split ⇒ both factors determine head bit b_0
    let x0 : biSupport := ⟨(embedCore ⟨circleZero, tapeZero, 0⟩, zeroPort),
      ⟨⟨_, hilbBox_zero_mem, rfl⟩, zeroPort_mem_portCube⟩⟩
    let x1 : biSupport := ⟨(embedCore ⟨circleZero, tapeHeadOne, 0⟩, zeroPort),
      ⟨⟨_, hilbBox_zero_mem, rfl⟩, zeroPort_mem_portCube⟩⟩
    have hPhaseDet : ∀ (j : Fin 7), (j = ⟨0, by omega⟩ ∨ j = ⟨1, by omega⟩) →
        (comp.side j = false → ∀ a b : biSupport, comp.p₁ a = comp.p₁ b →
          a.1.1.2.b.bits 0 = b.1.1.2.b.bits 0) ∧
        (comp.side j = true → ∀ a b : biSupport, comp.p₂ a = comp.p₂ b →
          a.1.1.2.b.bits 0 = b.1.1.2.b.bits 0) := by
      intro j hj
      constructor
      · intro hjF a b hEq
        by_contra hne
        have hC := hSignedContrast a b hne
        have hP := comp.fibre_dist_left hEq (fun _ => cmdP) 1 j hjF
        have hM := comp.fibre_dist_left hEq (fun _ => cmdM) 1 j hjF
        rcases hj with rfl | rfl
        · have hP' : dist (biAmbientStep εfb ηθ cmdP a.1).1.2.θ
              (biAmbientStep εfb ηθ cmdP b.1).1.2.θ ≤ 2 * comp.err := by
            simp only [iterTraj_succ, iterTraj_zero, biSystem, biChannelWeight, biReadout, one_mul] at hP
            exact hP
          have hM' : dist (biAmbientStep εfb ηθ cmdM a.1).1.2.θ
              (biAmbientStep εfb ηθ cmdM b.1).1.2.θ ≤ 2 * comp.err := by
            simp only [iterTraj_succ, iterTraj_zero, biSystem, biChannelWeight, biReadout, one_mul] at hM
            exact hM
          rw [circlePt_dist_eq] at hP' hM'
          linarith
        · have hP' : (1 / 3 : ℝ) * dist (biAmbientStep εfb ηθ cmdP a.1).1.2.θ
              (biAmbientStep εfb ηθ cmdP b.1).1.2.θ ≤ 2 * comp.err := by
            simp only [iterTraj_succ, iterTraj_zero, biSystem, biChannelWeight, biReadout] at hP
            exact hP
          have hM' : (1 / 3 : ℝ) * dist (biAmbientStep εfb ηθ cmdM a.1).1.2.θ
              (biAmbientStep εfb ηθ cmdM b.1).1.2.θ ≤ 2 * comp.err := by
            simp only [iterTraj_succ, iterTraj_zero, biSystem, biChannelWeight, biReadout] at hM
            exact hM
          rw [circlePt_dist_eq] at hP' hM'
          have hlb := core_split_error_lower_bound (e := comp.err) (by linarith)
          linarith
      · intro hjT a b hEq
        by_contra hne
        have hC := hSignedContrast a b hne
        have hP := comp.fibre_dist_right hEq (fun _ => cmdP) 1 j hjT
        have hM := comp.fibre_dist_right hEq (fun _ => cmdM) 1 j hjT
        rcases hj with rfl | rfl
        · have hP' : dist (biAmbientStep εfb ηθ cmdP a.1).1.2.θ
              (biAmbientStep εfb ηθ cmdP b.1).1.2.θ ≤ 2 * comp.err := by
            simp only [iterTraj_succ, iterTraj_zero, biSystem, biChannelWeight, biReadout, one_mul] at hP
            exact hP
          have hM' : dist (biAmbientStep εfb ηθ cmdM a.1).1.2.θ
              (biAmbientStep εfb ηθ cmdM b.1).1.2.θ ≤ 2 * comp.err := by
            simp only [iterTraj_succ, iterTraj_zero, biSystem, biChannelWeight, biReadout, one_mul] at hM
            exact hM
          rw [circlePt_dist_eq] at hP' hM'
          linarith
        · have hP' : (1 / 3 : ℝ) * dist (biAmbientStep εfb ηθ cmdP a.1).1.2.θ
              (biAmbientStep εfb ηθ cmdP b.1).1.2.θ ≤ 2 * comp.err := by
            simp only [iterTraj_succ, iterTraj_zero, biSystem, biChannelWeight, biReadout] at hP
            exact hP
          have hM' : (1 / 3 : ℝ) * dist (biAmbientStep εfb ηθ cmdM a.1).1.2.θ
              (biAmbientStep εfb ηθ cmdM b.1).1.2.θ ≤ 2 * comp.err := by
            simp only [iterTraj_succ, iterTraj_zero, biSystem, biChannelWeight, biReadout] at hM
            exact hM
          rw [circlePt_dist_eq] at hP' hM'
          have hlb := core_split_error_lower_bound (e := comp.err) (by linarith)
          linarith
    cases hSideC : comp.side ⟨2, by omega⟩
    · have hDet1 : ∀ a b : biSupport, comp.p₁ a = comp.p₁ b → a.1.1.2.b.bits 0 = b.1.1.2.b.bits 0 := by
        intro a b hEq; by_contra hne
        have hsep := hHeadCodeSep a b hne
        have hfib := comp.fibre_dist_left hEq (fun _ => BiCmd.dStep biShamDCmd) 0 ⟨2, by omega⟩ hSideC
        simp only [iterTraj_zero, biSystem, biChannelWeight, one_mul] at hfib
        change (1 / 3 : ℝ) ≤ dist (biReadout ⟨2, by omega⟩ a.1) (biReadout ⟨2, by omega⟩ b.1) at hsep
        linarith
      have hDet2 : ∀ a b : biSupport, comp.p₂ a = comp.p₂ b → a.1.1.2.b.bits 0 = b.1.1.2.b.bits 0 := by
        rcases hCase1 with h0 | h1
        · have h0T : comp.side ⟨0, by omega⟩ = true := by
            rw [hSideC] at h0; exact Bool.eq_true_of_not_eq_false h0
          exact (hPhaseDet ⟨0, by omega⟩ (Or.inl rfl)).2 h0T
        · have h1T : comp.side ⟨1, by omega⟩ = true := by
            rw [hSideC] at h1; exact Bool.eq_true_of_not_eq_false h1
          exact (hPhaseDet ⟨1, by omega⟩ (Or.inr rfl)).2 h1T
      exact comp.contradiction_of_both_factors_determine (fun a => a.1.1.2.b.bits 0) x0 x1 rfl rfl hDet1 hDet2
    · have hDet2 : ∀ a b : biSupport, comp.p₂ a = comp.p₂ b → a.1.1.2.b.bits 0 = b.1.1.2.b.bits 0 := by
        intro a b hEq; by_contra hne
        have hsep := hHeadCodeSep a b hne
        have hfib := comp.fibre_dist_right hEq (fun _ => BiCmd.dStep biShamDCmd) 0 ⟨2, by omega⟩ hSideC
        simp only [iterTraj_zero, biSystem, biChannelWeight, one_mul] at hfib
        change (1 / 3 : ℝ) ≤ dist (biReadout ⟨2, by omega⟩ a.1) (biReadout ⟨2, by omega⟩ b.1) at hsep
        linarith
      have hDet1 : ∀ a b : biSupport, comp.p₁ a = comp.p₁ b → a.1.1.2.b.bits 0 = b.1.1.2.b.bits 0 := by
        rcases hCase1 with h0 | h1
        · have h0F : comp.side ⟨0, by omega⟩ = false := by
            rw [hSideC] at h0; exact Bool.eq_false_of_not_eq_true h0
          exact (hPhaseDet ⟨0, by omega⟩ (Or.inl rfl)).1 h0F
        · have h1F : comp.side ⟨1, by omega⟩ = false := by
            rw [hSideC] at h1; exact Bool.eq_false_of_not_eq_true h1
          exact (hPhaseDet ⟨1, by omega⟩ (Or.inr rfl)).1 h1F
      exact comp.contradiction_of_both_factors_determine (fun a => a.1.1.2.b.bits 0) x0 x1 rfl rfl hDet1 hDet2
  · -- CASE 2: All 3 core channels lie on the same side ⇒ a port channel lies on the other side;
    -- both factors must determine index bit b_8 (contradiction by corner surjectivity)
    push Not at hCase1
    let tapeIdxOne : Tape := ⟨fun n => decide (n = 8)⟩
    let y0 : biSupport := ⟨(embedCore ⟨circleZero, tapeZero, 0⟩, zeroPort),
      ⟨⟨_, hilbBox_zero_mem, rfl⟩, zeroPort_mem_portCube⟩⟩
    let y1 : biSupport := ⟨(embedCore ⟨circleZero, tapeIdxOne, 0⟩, zeroPort),
      ⟨⟨_, hilbBox_zero_mem, rfl⟩, zeroPort_mem_portCube⟩⟩
    -- Helper: any port channel k ∈ {3,4,5,6} on side `s` forces that factor to determine b_8
    have hPortSep : ∀ (sel : Fin 4) (a b : biSupport), a.1.1.2.b.bits 8 ≠ b.1.1.2.b.bits 8 →
        let chanIdx : Fin 7 := ⟨sel.val + 3, by omega⟩
        (1 / 64 : ℝ) < dist (biReadout chanIdx (iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd sel) a.1 6))
                            (biReadout chanIdx (iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd sel) b.1 6)) := by
      intro sel a b hne chanIdx
      obtain ⟨hDa, hRefa⟩ := washout_six_step_active_bound (εfb := εfb) hη0 hη sel a.1 a.2.2
      obtain ⟨hDb, hRefb⟩ := washout_six_step_active_bound (εfb := εfb) hη0 hη sel b.1 b.2.2
      have hContr : (1 / 64 : ℝ) < (1 / 32 : ℝ) - 729 / 524288 - 2 * (1 / 160 : ℝ) := by norm_num
      have hσ_diff : |((if a.1.1.2.b.bits 8 then (1 : ℝ) else -1) / 64) -
          ((if b.1.1.2.b.bits 8 then (1 : ℝ) else -1) / 64)| = 1 / 32 := by
        cases ha8 : a.1.1.2.b.bits 8 <;> cases hb8 : b.1.1.2.b.bits 8
        · exact absurd (ha8.trans hb8.symm) hne
        · norm_num
        · norm_num
        · exact absurd (ha8.trans hb8.symm) hne
      let refPt (b8 : Bool) (s : Fin 4) : PortState :=
        iterTraj (fun inp p => openLoopPortStep (if b8 then 1 else -1) inp.1 inp.2.1 inp.2.2.1 inp.2.2.2 p)
          (washoutInputs s) zeroPort 6
      rcases sel with ⟨sv, hsv⟩
      interval_cases sv
      · dsimp only [chanIdx, biReadout] at hRefa hRefb ⊢
        have hpa : |(iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨0, by omega⟩) a.1 6).2.b₁ / 4 -
            (if a.1.1.2.b.bits 8 then (1 : ℝ) else -1) / 64| ≤ (729 / 1048576 : ℝ) + 1 / 160 := by
          rw [← hRefa, ← sub_div, abs_div, abs_of_pos (by norm_num : (0 : ℝ) < 4)]
          have hle := portDist_b1_le (iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨0, by omega⟩) a.1 6).2
            (refPt (a.1.1.2.b.bits 8) ⟨0, by omega⟩)
          dsimp only [refPt] at hle
          linarith
        have hpb : |(iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨0, by omega⟩) b.1 6).2.b₁ / 4 -
            (if b.1.1.2.b.bits 8 then (1 : ℝ) else -1) / 64| ≤ (729 / 1048576 : ℝ) + 1 / 160 := by
          rw [← hRefb, ← sub_div, abs_div, abs_of_pos (by norm_num : (0 : ℝ) < 4)]
          have hle := portDist_b1_le (iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨0, by omega⟩) b.1 6).2
            (refPt (b.1.1.2.b.bits 8) ⟨0, by omega⟩)
          dsimp only [refPt] at hle
          linarith
        change (1 / 64 : ℝ) < |(iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨0, by omega⟩) a.1 6).2.b₁ / 4 -
            (iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨0, by omega⟩) b.1 6).2.b₁ / 4|
        have htri1 := abs_sub_le ((if a.1.1.2.b.bits 8 then (1 : ℝ) else -1) / 64)
          ((iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨0, by omega⟩) a.1 6).2.b₁ / 4)
          ((if b.1.1.2.b.bits 8 then (1 : ℝ) else -1) / 64)
        have htri2 := abs_sub_le
          ((iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨0, by omega⟩) a.1 6).2.b₁ / 4)
          ((iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨0, by omega⟩) b.1 6).2.b₁ / 4)
          ((if b.1.1.2.b.bits 8 then (1 : ℝ) else -1) / 64)
        rw [abs_sub_comm ((if a.1.1.2.b.bits 8 then (1 : ℝ) else -1) / 64)
          ((iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨0, by omega⟩) a.1 6).2.b₁ / 4)] at htri1
        linarith
      · dsimp only [chanIdx, biReadout] at hRefa hRefb ⊢
        have hpa : |(iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨1, by omega⟩) a.1 6).2.b₂ / 4 -
            (if a.1.1.2.b.bits 8 then (1 : ℝ) else -1) / 64| ≤ (729 / 1048576 : ℝ) + 1 / 160 := by
          rw [← hRefa, ← sub_div, abs_div, abs_of_pos (by norm_num : (0 : ℝ) < 4)]
          have hle := portDist_b2_le (iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨1, by omega⟩) a.1 6).2
            (refPt (a.1.1.2.b.bits 8) ⟨1, by omega⟩)
          dsimp only [refPt] at hle
          linarith
        have hpb : |(iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨1, by omega⟩) b.1 6).2.b₂ / 4 -
            (if b.1.1.2.b.bits 8 then (1 : ℝ) else -1) / 64| ≤ (729 / 1048576 : ℝ) + 1 / 160 := by
          rw [← hRefb, ← sub_div, abs_div, abs_of_pos (by norm_num : (0 : ℝ) < 4)]
          have hle := portDist_b2_le (iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨1, by omega⟩) b.1 6).2
            (refPt (b.1.1.2.b.bits 8) ⟨1, by omega⟩)
          dsimp only [refPt] at hle
          linarith
        change (1 / 64 : ℝ) < |(iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨1, by omega⟩) a.1 6).2.b₂ / 4 -
            (iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨1, by omega⟩) b.1 6).2.b₂ / 4|
        have htri1 := abs_sub_le ((if a.1.1.2.b.bits 8 then (1 : ℝ) else -1) / 64)
          ((iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨1, by omega⟩) a.1 6).2.b₂ / 4)
          ((if b.1.1.2.b.bits 8 then (1 : ℝ) else -1) / 64)
        have htri2 := abs_sub_le
          ((iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨1, by omega⟩) a.1 6).2.b₂ / 4)
          ((iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨1, by omega⟩) b.1 6).2.b₂ / 4)
          ((if b.1.1.2.b.bits 8 then (1 : ℝ) else -1) / 64)
        rw [abs_sub_comm ((if a.1.1.2.b.bits 8 then (1 : ℝ) else -1) / 64)
          ((iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨1, by omega⟩) a.1 6).2.b₂ / 4)] at htri1
        linarith
      · dsimp only [chanIdx, biReadout] at hRefa hRefb ⊢
        have hpa : |(iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨2, by omega⟩) a.1 6).2.w₁ / 4 -
            (if a.1.1.2.b.bits 8 then (1 : ℝ) else -1) / 64| ≤ (729 / 1048576 : ℝ) + 1 / 160 := by
          rw [← hRefa, ← sub_div, abs_div, abs_of_pos (by norm_num : (0 : ℝ) < 4)]
          have hle := portDist_w1_le (iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨2, by omega⟩) a.1 6).2
            (refPt (a.1.1.2.b.bits 8) ⟨2, by omega⟩)
          dsimp only [refPt] at hle
          linarith
        have hpb : |(iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨2, by omega⟩) b.1 6).2.w₁ / 4 -
            (if b.1.1.2.b.bits 8 then (1 : ℝ) else -1) / 64| ≤ (729 / 1048576 : ℝ) + 1 / 160 := by
          rw [← hRefb, ← sub_div, abs_div, abs_of_pos (by norm_num : (0 : ℝ) < 4)]
          have hle := portDist_w1_le (iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨2, by omega⟩) b.1 6).2
            (refPt (b.1.1.2.b.bits 8) ⟨2, by omega⟩)
          dsimp only [refPt] at hle
          linarith
        change (1 / 64 : ℝ) < |(iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨2, by omega⟩) a.1 6).2.w₁ / 4 -
            (iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨2, by omega⟩) b.1 6).2.w₁ / 4|
        have htri1 := abs_sub_le ((if a.1.1.2.b.bits 8 then (1 : ℝ) else -1) / 64)
          ((iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨2, by omega⟩) a.1 6).2.w₁ / 4)
          ((if b.1.1.2.b.bits 8 then (1 : ℝ) else -1) / 64)
        have htri2 := abs_sub_le
          ((iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨2, by omega⟩) a.1 6).2.w₁ / 4)
          ((iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨2, by omega⟩) b.1 6).2.w₁ / 4)
          ((if b.1.1.2.b.bits 8 then (1 : ℝ) else -1) / 64)
        rw [abs_sub_comm ((if a.1.1.2.b.bits 8 then (1 : ℝ) else -1) / 64)
          ((iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨2, by omega⟩) a.1 6).2.w₁ / 4)] at htri1
        linarith
      · dsimp only [chanIdx, biReadout] at hRefa hRefb ⊢
        have hpa : |(iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨3, by omega⟩) a.1 6).2.w₂ / 4 -
            (if a.1.1.2.b.bits 8 then (1 : ℝ) else -1) / 64| ≤ (729 / 1048576 : ℝ) + 1 / 160 := by
          rw [← hRefa, ← sub_div, abs_div, abs_of_pos (by norm_num : (0 : ℝ) < 4)]
          have hle := portDist_w2_le (iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨3, by omega⟩) a.1 6).2
            (refPt (a.1.1.2.b.bits 8) ⟨3, by omega⟩)
          dsimp only [refPt] at hle
          linarith
        have hpb : |(iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨3, by omega⟩) b.1 6).2.w₂ / 4 -
            (if b.1.1.2.b.bits 8 then (1 : ℝ) else -1) / 64| ≤ (729 / 1048576 : ℝ) + 1 / 160 := by
          rw [← hRefb, ← sub_div, abs_div, abs_of_pos (by norm_num : (0 : ℝ) < 4)]
          have hle := portDist_w2_le (iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨3, by omega⟩) b.1 6).2
            (refPt (b.1.1.2.b.bits 8) ⟨3, by omega⟩)
          dsimp only [refPt] at hle
          linarith
        change (1 / 64 : ℝ) < |(iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨3, by omega⟩) a.1 6).2.w₂ / 4 -
            (iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨3, by omega⟩) b.1 6).2.w₂ / 4|
        have htri1 := abs_sub_le ((if a.1.1.2.b.bits 8 then (1 : ℝ) else -1) / 64)
          ((iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨3, by omega⟩) a.1 6).2.w₂ / 4)
          ((if b.1.1.2.b.bits 8 then (1 : ℝ) else -1) / 64)
        have htri2 := abs_sub_le
          ((iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨3, by omega⟩) a.1 6).2.w₂ / 4)
          ((iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨3, by omega⟩) b.1 6).2.w₂ / 4)
          ((if b.1.1.2.b.bits 8 then (1 : ℝ) else -1) / 64)
        rw [abs_sub_comm ((if a.1.1.2.b.bits 8 then (1 : ℝ) else -1) / 64)
          ((iterTraj (biAmbientStep εfb ηθ) (washoutPulseCmd ⟨3, by omega⟩) a.1 6).2.w₂ / 4)] at htri1
        linarith
    have hPow9 : (1 / 3 : ℝ) ^ 9 = 2 / 39366 := by norm_num
    cases hSideC : comp.side ⟨2, by omega⟩
    · -- Core on factor 1 (`false`), some port channel on factor 2 (`true`)
      obtain ⟨j, hj⟩ := comp.hNonemptyRight
      have hj_port : ∃ sel : Fin 4, j = ⟨sel.val + 3, by omega⟩ := by
        rcases j with ⟨jv, hjv⟩
        interval_cases jv
        · exfalso; rw [hCase1.1, hSideC] at hj; exact Bool.false_ne_true hj
        · exfalso; rw [hCase1.2, hSideC] at hj; exact Bool.false_ne_true hj
        · exfalso; rw [hSideC] at hj; exact Bool.false_ne_true hj
        · exact ⟨⟨0, by omega⟩, rfl⟩
        · exact ⟨⟨1, by omega⟩, rfl⟩
        · exact ⟨⟨2, by omega⟩, rfl⟩
        · exact ⟨⟨3, by omega⟩, rfl⟩
      rcases hj_port with ⟨sel, rfl⟩
      have hDet1 : ∀ a b : biSupport, comp.p₁ a = comp.p₁ b → a.1.1.2.b.bits 8 = b.1.1.2.b.bits 8 := by
        intro a b hEq; by_contra hne
        have hsep := hIdxCodeSep a b hne
        have hfib := comp.fibre_dist_left hEq (fun _ => BiCmd.dStep biShamDCmd) 0 ⟨2, by omega⟩ hSideC
        simp only [iterTraj_zero, biSystem, biChannelWeight, one_mul] at hfib
        change (1 / 3 : ℝ) ^ 9 ≤ dist (biReadout ⟨2, by omega⟩ a.1) (biReadout ⟨2, by omega⟩ b.1) at hsep
        linarith
      have hDet2 : ∀ a b : biSupport, comp.p₂ a = comp.p₂ b → a.1.1.2.b.bits 8 = b.1.1.2.b.bits 8 := by
        intro a b hEq; by_contra hne
        have hsep := hPortSep sel a b hne
        have hfib := comp.fibre_dist_right hEq (washoutPulseCmd sel) 6 ⟨sel.val + 3, by omega⟩ hj
        have hw1 : biChannelWeight ⟨sel.val + 3, by omega⟩ = 1 := by
          rcases sel with ⟨sv, hsv⟩; interval_cases sv <;> rfl
        simp only [biSystem, hw1, one_mul] at hfib
        linarith
      exact comp.contradiction_of_both_factors_determine (fun a => a.1.1.2.b.bits 8) y0 y1
        rfl (by simp [y1, embedCore, tapeIdxOne]) hDet1 hDet2
    · -- Core on factor 2 (`true`), some port channel on factor 1 (`false`)
      obtain ⟨j, hj⟩ := comp.hNonemptyLeft
      have hj_port : ∃ sel : Fin 4, j = ⟨sel.val + 3, by omega⟩ := by
        rcases j with ⟨jv, hjv⟩
        interval_cases jv
        · exfalso; rw [hCase1.1, hSideC] at hj; exact Bool.false_ne_true hj.symm
        · exfalso; rw [hCase1.2, hSideC] at hj; exact Bool.false_ne_true hj.symm
        · exfalso; rw [hSideC] at hj; exact Bool.false_ne_true hj.symm
        · exact ⟨⟨0, by omega⟩, rfl⟩
        · exact ⟨⟨1, by omega⟩, rfl⟩
        · exact ⟨⟨2, by omega⟩, rfl⟩
        · exact ⟨⟨3, by omega⟩, rfl⟩
      rcases hj_port with ⟨sel, rfl⟩
      have hDet2 : ∀ a b : biSupport, comp.p₂ a = comp.p₂ b → a.1.1.2.b.bits 8 = b.1.1.2.b.bits 8 := by
        intro a b hEq; by_contra hne
        have hsep := hIdxCodeSep a b hne
        have hfib := comp.fibre_dist_right hEq (fun _ => BiCmd.dStep biShamDCmd) 0 ⟨2, by omega⟩ hSideC
        simp only [iterTraj_zero, biSystem, biChannelWeight, one_mul] at hfib
        change (1 / 3 : ℝ) ^ 9 ≤ dist (biReadout ⟨2, by omega⟩ a.1) (biReadout ⟨2, by omega⟩ b.1) at hsep
        linarith
      have hDet1 : ∀ a b : biSupport, comp.p₁ a = comp.p₁ b → a.1.1.2.b.bits 8 = b.1.1.2.b.bits 8 := by
        intro a b hEq; by_contra hne
        have hsep := hPortSep sel a b hne
        have hfib := comp.fibre_dist_left hEq (washoutPulseCmd sel) 6 ⟨sel.val + 3, by omega⟩ hj
        have hw1 : biChannelWeight ⟨sel.val + 3, by omega⟩ = 1 := by
          rcases sel with ⟨sv, hsv⟩; interval_cases sv <;> rfl
        simp only [biSystem, hw1, one_mul] at hfib
        linarith
      exact comp.contradiction_of_both_factors_determine (fun a => a.1.1.2.b.bits 8) y0 y1
        rfl (by simp [y1, embedCore, tapeIdxOne]) hDet1 hDet2

instance : Nontrivial { s : AsymAmbient // s ∈ asymSupport } :=
  ⟨⟨⟨embedCore ⟨circleZero, tapeZero, 0⟩, ⟨_, hilbBox_zero_mem, rfl⟩⟩,
    ⟨embedCore ⟨circleZero, tapeHeadOne, 0⟩, ⟨_, hilbBox_zero_mem, rfl⟩⟩,
    fun h => by
      have hb := congrFun (congrArg (fun x : { s : AsymAmbient // s ∈ asymSupport } => x.1.2.b.bits) h) 0
      simp [embedCore, tapeZero, tapeHeadOne] at hb⟩⟩

/-- Constructive native core × zero-port comparator proving sector non-emptiness and
`e_* ≤ 1 / 2` for ALL active gains `0 ≤ ε_fb ≤ 1/128`, `0 ≤ η_θ ≤ 1/64`. -/
def biNativeComparator {εfb ηθ : ℝ} (hε0 : 0 ≤ εfb) (hε : εfb ≤ 1 / 128)
    (hη0 : 0 ≤ ηθ) (hη : ηθ ≤ 1 / 64) :
    SplitProductComparator (biSystem εfb ηθ) biSupport
      { s : AsymAmbient // s ∈ asymSupport } { p : PortState // p ∈ portCube } where
  p₁ := fun x => ⟨x.1.1, x.2.1⟩
  p₂ := fun x => ⟨x.1.2, x.2.2⟩
  hSurj := by
    rintro ⟨⟨s, hs⟩, ⟨p, hp⟩⟩
    exact ⟨⟨(s, p), ⟨hs, hp⟩⟩, rfl⟩
  side := fun i =>
    match i with
    | ⟨0, _⟩ => false
    | ⟨1, _⟩ => false
    | ⟨2, _⟩ => false
    | ⟨3, _⟩ => true
    | ⟨4, _⟩ => true
    | ⟨5, _⟩ => true
    | ⟨6, _⟩ => true
  hNonemptyLeft := ⟨⟨0, by omega⟩, rfl⟩
  hNonemptyRight := ⟨⟨3, by omega⟩, rfl⟩
  step₁ := fun cmd s =>
    ⟨(biAmbientStep 0 0 cmd (s.1, zeroPort)).1,
      (biAmbientStep_mem_support le_rfl (by norm_num) le_rfl (by norm_num) cmd
        ⟨s.2, zeroPort_mem_portCube⟩).1⟩
  step₂ := fun _ _ => ⟨zeroPort, zeroPort_mem_portCube⟩
  out₁ := fun i hi s =>
    match i, hi with
    | ⟨0, _⟩, _ => s.1.2.θ
    | ⟨1, _⟩, _ => s.1.2.θ
    | ⟨2, _⟩, _ => (ternaryCode s.1.2.b.bits, (1 / 16 : ℝ) • s.1.2.z)
    | ⟨3, _⟩, hi => nomatch hi
    | ⟨4, _⟩, hi => nomatch hi
    | ⟨5, _⟩, hi => nomatch hi
    | ⟨6, _⟩, hi => nomatch hi
  out₂ := fun i hi p =>
    match i, hi with
    | ⟨0, _⟩, hi => nomatch hi
    | ⟨1, _⟩, hi => nomatch hi
    | ⟨2, _⟩, hi => nomatch hi
    | ⟨3, _⟩, _ => p.1.b₁ / 4
    | ⟨4, _⟩, _ => p.1.b₂ / 4
    | ⟨5, _⟩, _ => p.1.w₁ / 4
    | ⟨6, _⟩, _ => p.1.w₂ / 4
  err := 1 / 2
  hErrNonneg := by norm_num
  hReproducesLeft := fun x sched t i hi => by
    let step1 : BiCmd → { s : AsymAmbient // s ∈ asymSupport } → { s : AsymAmbient // s ∈ asymSupport } :=
      fun cmd s => ⟨(biAmbientStep 0 0 cmd (s.1, zeroPort)).1,
        (biAmbientStep_mem_support le_rfl (by norm_num) le_rfl (by norm_num) cmd
          ⟨s.2, zeroPort_mem_portCube⟩).1⟩
    -- Tape matches identically at all times t (tape does not depend on port state or εfb)
    have hTapeEq : ∀ k : ℕ,
        (iterTraj (biAmbientStep εfb ηθ) sched x.1 k).1.2.b =
          (iterTraj step1 sched ⟨x.1.1, x.2.1⟩ k).1.2.b := by
      intro k
      induction k with
      | zero => rfl
      | succ m ih =>
        rw [iterTraj_succ, iterTraj_succ]
        cases hcmd : sched m with
        | dStep c =>
          change (biCoreDStep εfb c (iterTraj (biAmbientStep εfb ηθ) sched x.1 m).1.2 _).b =
            (biCoreDStep 0 c (iterTraj step1 sched ⟨x.1.1, x.2.1⟩ m).1.2 zeroPort).b
          dsimp only [biCoreDStep]; rw [ih]
        | headFlip =>
          change (⟨headFlip (iterTraj (biAmbientStep εfb ηθ) sched x.1 m).1.2.b.bits⟩ : Tape) =
            ⟨headFlip (iterTraj step1 sched ⟨x.1.1, x.2.1⟩ m).1.2.b.bits⟩
          rw [ih]
    have hMemT : iterTraj (biAmbientStep εfb ηθ) sched x.1 t ∈ biSupport :=
      iterTraj_mem_of_invariant (biAmbientStep εfb ηθ)
        (biAmbientStep_mem_support hε0 hε hη0 hη) sched x.2 t
    rcases i with ⟨iv, hiv⟩
    interval_cases iv
    · change 1 * circleDist _ _ ≤ 1 / 2
      rw [one_mul]; exact circleDist_le_half _ _
    · change (1 / 3 : ℝ) * circleDist
          (iterTraj (biAmbientStep εfb ηθ) sched x.1 t).1.2.θ.val
          (iterTraj step1 sched ⟨x.1.1, x.2.1⟩ t).1.2.θ.val ≤ 1 / 2
      have hle := circleDist_le_half
        (iterTraj (biAmbientStep εfb ηθ) sched x.1 t).1.2.θ.val
        (iterTraj step1 sched ⟨x.1.1, x.2.1⟩ t).1.2.θ.val
      linarith
    · change 1 * max (dist (ternaryCode (iterTraj (biAmbientStep εfb ηθ) sched x.1 t).1.2.b.bits)
          (ternaryCode (iterTraj step1 sched ⟨x.1.1, x.2.1⟩ t).1.2.b.bits))
        (dist ((1 / 16 : ℝ) • (iterTraj (biAmbientStep εfb ηθ) sched x.1 t).1.2.z)
          ((1 / 16 : ℝ) • (iterTraj step1 sched ⟨x.1.1, x.2.1⟩ t).1.2.z)) ≤ 1 / 2
      rw [one_mul, hTapeEq t, dist_self, dist_eq_norm, ← smul_sub, norm_smul, Real.norm_eq_abs,
        abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 16)]
      have hz1 : (iterTraj (biAmbientStep εfb ηθ) sched x.1 t).1.2.z ∈ hilbBox :=
        ((mem_asymSupport_iff _).mp hMemT.1).2
      have hz2 : (iterTraj step1 sched ⟨x.1.1, x.2.1⟩ t).1.2.z ∈ hilbBox :=
        ((mem_asymSupport_iff _).mp (iterTraj step1 sched ⟨x.1.1, x.2.1⟩ t).2).2
      have htri := norm_sub_le (iterTraj (biAmbientStep εfb ηθ) sched x.1 t).1.2.z
        (iterTraj step1 sched ⟨x.1.1, x.2.1⟩ t).1.2.z
      have h1 := norm_le_wVec_of_mem_hilbBox hz1
      have h2 := norm_le_wVec_of_mem_hilbBox hz2
      have hw := norm_wVec_lt
      exact max_le (by norm_num) (by linarith)
    · exact nomatch hi
    · exact nomatch hi
    · exact nomatch hi
    · exact nomatch hi
  hReproducesRight := fun x sched t i hi => by
    have hMemT : (iterTraj (biAmbientStep εfb ηθ) sched x.1 t).2 ∈ portCube :=
      (iterTraj_mem_of_invariant (biAmbientStep εfb ηθ)
        (biAmbientStep_mem_support hε0 hε hη0 hη) sched x.2 t).2
    let step2 : BiCmd → { p : PortState // p ∈ portCube } → { p : PortState // p ∈ portCube } :=
      fun _ _ => ⟨zeroPort, zeroPort_mem_portCube⟩
    have hPredMem : (iterTraj step2 sched ⟨x.1.2, x.2.2⟩ t).1 ∈ portCube :=
      (iterTraj step2 sched ⟨x.1.2, x.2.2⟩ t).2
    rcases i with ⟨iv, hiv⟩
    interval_cases iv
    · exact nomatch hi
    · exact nomatch hi
    · exact nomatch hi
    · change 1 * |(iterTraj (biAmbientStep εfb ηθ) sched x.1 t).2.b₁ / 4 -
        (iterTraj step2 sched ⟨x.1.2, x.2.2⟩ t).1.b₁ / 4| ≤ 1 / 2
      rw [one_mul, ← sub_div, abs_div, abs_of_pos (by norm_num : (0 : ℝ) < 4)]
      have h := (abs_sub _ _).trans (add_le_add hMemT.1 hPredMem.1); linarith
    · change 1 * |(iterTraj (biAmbientStep εfb ηθ) sched x.1 t).2.b₂ / 4 -
        (iterTraj step2 sched ⟨x.1.2, x.2.2⟩ t).1.b₂ / 4| ≤ 1 / 2
      rw [one_mul, ← sub_div, abs_div, abs_of_pos (by norm_num : (0 : ℝ) < 4)]
      have h := (abs_sub _ _).trans (add_le_add hMemT.2.1 hPredMem.2.1); linarith
    · change 1 * |(iterTraj (biAmbientStep εfb ηθ) sched x.1 t).2.w₁ / 4 -
        (iterTraj step2 sched ⟨x.1.2, x.2.2⟩ t).1.w₁ / 4| ≤ 1 / 2
      rw [one_mul, ← sub_div, abs_div, abs_of_pos (by norm_num : (0 : ℝ) < 4)]
      have h := (abs_sub _ _).trans (add_le_add hMemT.2.2.1 hPredMem.2.2.1); linarith
    · change 1 * |(iterTraj (biAmbientStep εfb ηθ) sched x.1 t).2.w₂ / 4 -
        (iterTraj step2 sched ⟨x.1.2, x.2.2⟩ t).1.w₂ / 4| ≤ 1 / 2
      rw [one_mul, ← sub_div, abs_div, abs_of_pos (by norm_num : (0 : ℝ) < 4)]
      have h := (abs_sub _ _).trans (add_le_add hMemT.2.2.2 hPredMem.2.2.2); linarith

/-- P3 (`I_int`) on `biSystem εfb ηθ` for ALL active gains `0 ≤ ε_fb ≤ 1/128`, `0 ≤ η_θ ≤ 1/64`:
`1/39366 ≤ e_* ≤ 1/2` and strict certificate `δ_int = 1/78732 < e_*`. -/
theorem biSystem_satisfies_iint
    {εfb ηθ : ℝ} (hε0 : 0 ≤ εfb) (hε : εfb ≤ 1 / 128)
    (hη0 : 0 ≤ ηθ) (hη : ηθ ≤ 1 / 64) :
    SatisfiesIint (biSystem εfb ηθ) biSupport (1 / 78732) ∧
    (1 / 39366 : ℝ) ≤ splitErrorInf (biSystem εfb ηθ) biSupport ∧
    splitErrorInf (biSystem εfb ηθ) biSupport ≤ 1 / 2 := by
  have hMem : (1 / 2 : ℝ) ∈ splitErrorSet (biSystem εfb ηθ) biSupport :=
    ⟨{ s : AsymAmbient // s ∈ asymSupport }, { p : PortState // p ∈ portCube },
     inferInstance, inferInstance, biNativeComparator hε0 hε hη0 hη, rfl⟩
  have hIint : SatisfiesIint (biSystem εfb ηθ) biSupport (1 / 78732) :=
    { hDeltaPos := by norm_num
      hSectorNonempty := ⟨1 / 2, hMem⟩
      hUniversalBound := ⟨1 / 39366, by norm_num, fun X₁ X₂ _ _ comp =>
        biSystem_split_lower_bound hε0 hε hη0 hη comp⟩ }
  have hBdd := (hIint.deltaInt_lt_eStar).1
  have hLo : (1 / 39366 : ℝ) ≤ splitErrorInf (biSystem εfb ηθ) biSupport := by
    refine le_csInf ⟨1 / 2, hMem⟩ ?_
    rintro e ⟨X₁, X₂, h1, h2, comp, rfl⟩
    exact @biSystem_split_lower_bound εfb ηθ hε0 hε hη0 hη X₁ X₂ h1 h2 comp
  have hHi : splitErrorInf (biSystem εfb ηθ) biSupport ≤ 1 / 2 := csInf_le hBdd hMem
  exact ⟨hIint, hLo, hHi⟩

/-! ## Section 6: Verification of P1, P2, P4, P5, P6 (`C_op`) on the Bidirectional Plant -/

/-- Exact fixed point `(asymShamFixed x, zeroPort)` under active-gain basic sham! -/
theorem biShamFixed_isFixed (εfb ηθ : ℝ) (x : AsymCoreState) :
    biCoreStep εfb ηθ (BiCmd.dStep biShamDCmd) (asymShamFixed x, zeroPort) =
      (asymShamFixed x, zeroPort) := by
  have hfb0 : hilbPortFeedback εfb ((asymShamFixed x).b.bits 8) (0 : ℝ) = 0 := by
    apply Lp.ext
    rw [ae_count_eq_iff]
    intro n
    have hz : (0 : Hilb2) n = 0 := by
      have hae := Lp.coeFn_zero PairR 2 countμ
      rw [ae_count_eq_iff] at hae; exact hae n
    rw [hz]
    unfold hilbPortFeedback
    rw [singleBlock_apply]
    by_cases hn1 : n = 1
    · subst hn1; simp only [↓reduceIte, mul_zero, zero_div]
      cases (asymShamFixed x).b.bits 8 <;> (ext i; fin_cases i <;> simp [mkPairR])
    · simp [hn1]
  apply Prod.ext
  · have hFixCore := asymShamFixed_isFixed x
    have hb8 : (asymShamFixed x).b.bits 8 = x.b.bits 8 := by simp [asymShamFixed, asymShamTape]
    ext1
    · ext
      simp [biCoreStep, biCoreDStep, biShamDCmd, zeroPort, asymShamFixed, wrapCircle, circleZero,
        frac_eq_self]
    · ext n
      simp [biCoreStep, biCoreDStep, biShamDCmd, asymShamFixed, asymScriptWrite,
        asymShift_asymShamTape]
    · dsimp only [biCoreStep, biCoreDStep, biShamDCmd, zeroPort]
      rw [hfb0, add_zero, hb8]
      dsimp only [asymShamFixed, circleZero]
      exact asymShamHilb_fixed (x.b.bits 8)
  · simp [biCoreStep, biPortStep, nominalPortStep, evalForce, biShamDCmd, zeroPort,
      applyProj, asymShamFixed, circleZero]

/-- P1 (`I_per`) on `biSystem εfb ηθ` (with active-gain exponential sham attraction!). -/
theorem biSystem_satisfies_iper
    {εfb ηθ : ℝ} (hε0 : 0 ≤ εfb) (hε : εfb ≤ 1 / 128)
    (hη0 : 0 ≤ ηθ) (hη : ηθ ≤ 1 / 64) :
    SatisfiesIper (biSystem εfb ηθ) biSupport (1 / 16) where
  hDeltaPos := by norm_num
  hNonempty := ⟨(embedCore ⟨circleZero, tapeZero, 0⟩, zeroPort),
    ⟨⟨_, hilbBox_zero_mem, rfl⟩, zeroPort_mem_portCube⟩⟩
  hCompact := isCompact_biSupport
  hAdmissible := fun s hs => by
    change Metric.infDist s biSupport ≤ 0
    rw [Metric.infDist_zero_of_mem hs]
  hForwardInvariant := fun cmd s hs => biAmbientStep_mem_support hε0 hε hη0 hη cmd hs
  hCollapseSeparation := fun s hs c hc => by
    have h1 := profile5_collapse_lower_bound s.1.2.θ s.1.2.b c.1.1 hc.1 hc.2
    rw [← ((mem_asymSupport_iff s.1).mp hs.1).1] at h1
    have hle : dist s.1.1 c.1.1 ≤ dist s c := (le_max_left _ _).trans (le_max_left _ _)
    rw [dist_eq_norm] at hle
    linarith
  hAttractor := by
    let Attr : Set BiAmbient := { s | ∃ x : AsymCoreState, s = (embedCore (asymShamFixed x), zeroPort) }
    refine ⟨Attr, BiCmd.dStep biShamDCmd, ?_, ?_, ?_, ?_⟩
    · exact ⟨(embedCore (asymShamFixed ⟨circleZero, tapeZero, 0⟩), zeroPort),
        ⟨circleZero, tapeZero, 0⟩, rfl⟩
    · rintro s ⟨x, rfl⟩
      exact ⟨⟨asymShamFixed x, asymShamFixed_mem x, rfl⟩, zeroPort_mem_portCube⟩
    · rintro s ⟨x, rfl⟩
      change biAmbientStep εfb ηθ (BiCmd.dStep biShamDCmd)
        (embedCore (asymShamFixed x), zeroPort) = (embedCore (asymShamFixed x), zeroPort)
      unfold biAmbientStep
      rw [show (embedCore (asymShamFixed x), zeroPort).1.2 = asymShamFixed x from rfl,
        biShamFixed_isFixed εfb ηθ x]
    · intro s hs
      set aCore : AsymCoreState := asymShamFixed s.1.2
      refine ⟨(embedCore aCore, zeroPort), ⟨s.1.2, rfl⟩, ?_⟩
      -- After 2 steps of biShamDCmd, core tape agrees with aCore on bits 0..8
      set trajCore := fun n => (biCoreStep εfb ηθ (BiCmd.dStep biShamDCmd))^[n] (s.1.2, s.2)
      have hTwo : ∀ k : ℕ, k < 9 → (trajCore 2).1.b.bits k = aCore.b.bits k := by
        intro k hk
        dsimp [trajCore, Function.iterate_succ, Function.iterate_zero, biCoreStep, biCoreDStep,
          biShamDCmd, asymScriptWrite, aCore, asymShamFixed]
        unfold asymShift asymShamTape
        interval_cases k <;> simp
      have hIterEq : ∀ n : ℕ, 1 ≤ n →
          ((biSystem εfb ηθ).Phi (BiCmd.dStep biShamDCmd))^[n] s =
            (embedCore (trajCore n).1, (trajCore n).2) := by
        intro n hn
        induction n with
        | zero => omega
        | succ k ih =>
          cases k with
          | zero => rfl
          | succ m =>
            rw [Function.iterate_succ_apply', ih (by omega)]
            change (embedCore (biCoreStep εfb ηθ (BiCmd.dStep biShamDCmd) (trajCore (m + 1))).1,
              (biCoreStep εfb ηθ (BiCmd.dStep biShamDCmd) (trajCore (m + 1))).2) = _
            have hnext : biCoreStep εfb ηθ (BiCmd.dStep biShamDCmd) (trajCore (m + 1)) =
                trajCore (m + 2) :=
              (Function.iterate_succ_apply' (biCoreStep εfb ηθ (BiCmd.dStep biShamDCmd))
                (m + 1) (s.1.2, s.2)).symm
            rw [hnext]
      -- Use concrete small-gain contraction from t = 2 onward
      have hCore2 : (trajCore 2).1 ∈ coreSupport ∧ (trajCore 2).2 ∈ portCube := by
        have hMem2 : ((biSystem εfb ηθ).Phi (BiCmd.dStep biShamDCmd))^[2] s ∈ biSupport := by
          rw [← iterTraj_const]
          exact iterTraj_mem_of_invariant _ (biAmbientStep_mem_support hε0 hε hη0 hη) _ hs 2
        rw [hIterEq 2 (by omega)] at hMem2
        exact ⟨((mem_asymSupport_iff _).mp hMem2.1).2, hMem2.2⟩
      have hTendCore : Tendsto trajCore atTop (𝓝 (aCore, zeroPort)) := by
        rw [Metric.tendsto_atTop]
        intro ε hεpos
        set d2 := max (dist (trajCore 2).1 aCore) (portDist (trajCore 2).2 zeroPort)
        have hPowTend : Tendsto (fun k : ℕ => (109 / 128 : ℝ) ^ k * d2) atTop (𝓝 (0 * d2)) :=
          (tendsto_pow_atTop_nhds_zero_of_lt_one (by norm_num) (by norm_num)).mul_const d2
        rw [zero_mul, Metric.tendsto_atTop] at hPowTend
        obtain ⟨K, hK⟩ := hPowTend ε hεpos
        refine ⟨K + 2, fun n hn => ?_⟩
        set k := n - 2
        have hnk : n = k + 2 := by omega
        rw [hnk]
        have hSG := biCore_iterated_small_gain_concrete hε0 hε hη0 hη
          (fun _ => biShamDCmd) (fun _ => biShamDCmd)
          (fun _ => ⟨rfl, rfl, rfl, rfl, rfl, rfl, rfl⟩)
          (trajCore 2) (aCore, zeroPort) hCore2.1 hCore2.2
          (asymShamFixed_mem s.1.2) zeroPort_mem_portCube hTwo k
        have hPert0 : inputPerturb biShamDCmd biShamDCmd = 0 := by
          simp [inputPerturb]
        have hTr1 : iterTraj (biCoreStep εfb ηθ) (fun _ => BiCmd.dStep biShamDCmd) (trajCore 2) k =
            trajCore (k + 2) := by
          rw [iterTraj_const]
          exact (Function.iterate_add_apply (biCoreStep εfb ηθ (BiCmd.dStep biShamDCmd)) k 2
            (s.1.2, s.2)).symm
        have hTr2 : iterTraj (biCoreStep εfb ηθ) (fun _ => BiCmd.dStep biShamDCmd) (aCore, zeroPort) k =
            (aCore, zeroPort) := by
          rw [iterTraj_const]
          induction k with
          | zero => rfl
          | succ m ihm => rw [Function.iterate_succ_apply', ihm, biShamFixed_isFixed]
        simp only [hPert0, mul_zero, Finset.sum_const_zero, add_zero, hTr1, hTr2, iterTraj_zero] at hSG
        have hkK := hK k (by omega)
        rw [Real.dist_eq, sub_zero,
          abs_of_nonneg (mul_nonneg (by positivity) (dist_nonneg.trans (le_max_left _ _)))] at hkK
        change max (dist (trajCore (k + 2)).1 aCore) (portDist (trajCore (k + 2)).2 zeroPort) < ε
        linarith
      have hContMap : Continuous (fun p : BiCoreState => (embedCore p.1, p.2)) :=
        (continuous_embedCore.comp continuous_fst).prodMk continuous_snd
      have hTendAmb := hContMap.continuousAt.tendsto.comp hTendCore
      refine hTendAmb.congr' ?_
      filter_upwards [eventually_ge_atTop 1] with n hn
      exact (hIterEq n hn).symm

/-- P2 (`I_ri`) on `biSystem εfb ηθ` with exact Hausdorff gap `1/16`. -/
theorem biSystem_satisfies_iri (εfb ηθ : ℝ) :
    SatisfiesIri (biSystem εfb ηθ) biSupport (1 / 16) where
  hDeltaPos := by norm_num
  hTower := by
    let Stage : ℕ → Type := fun n => AsymCompactStage n × { p : PortState // p ∈ portCube }
    refine ⟨Stage, fun _ => inferInstance, ?_, ?_, ?_⟩
    · refine
      { instCompact := fun _ => inferInstance
        proj := fun n x => (asymStageProj n ⟨x.1.1, x.2.1⟩, ⟨x.1.2, x.2.2⟩)
        hProjCont := fun n => by
          rcases asymEpoch_satisfies_iri.hTower with ⟨_, _, _, _, _⟩
          have h1 : Continuous (fun x : biSupport => (⟨x.1.1, x.2.1⟩ : asymSupport)) :=
            Continuous.subtype_mk (continuous_fst.comp continuous_subtype_val) _
          have h2 : Continuous (fun x : biSupport => (⟨x.1.2, x.2.2⟩ : { p : PortState // p ∈ portCube })) :=
            Continuous.subtype_mk (continuous_snd.comp continuous_subtype_val) _
          have hStageCont : Continuous (asymStageProj n) := by
            have ha : Continuous (fun x : asymSupport => x.1.2.θ) := by
              rw [continuous_iff_continuousAt]; intro x; rw [Metric.continuousAt_iff]
              intro ε hε; exact ⟨ε, hε, fun y hy => lt_of_le_of_lt (le_max_left _ _) (lt_of_le_of_lt (le_max_right _ _) hy)⟩
            have hb : Continuous (fun x : asymSupport => fun j : Fin n => ClassBit.mk (x.1.2.b.bits j.val)) := by
              refine continuous_pi fun j => ?_
              rw [continuous_iff_continuousAt]; intro x; rw [Metric.continuousAt_iff]
              intro ε hε; refine ⟨(1 / 3 : ℝ) ^ (j.val + 1), by positivity, fun y hy => ?_⟩
              have hb' : tapeDist y.1.2.b.bits x.1.2.b.bits < (1 / 3 : ℝ) ^ (j.val + 1) :=
                lt_of_le_of_lt ((le_max_left _ _).trans (le_max_right _ _)) (lt_of_le_of_lt (le_max_right _ _) hy)
              have heq : y.1.2.b.bits j.val = x.1.2.b.bits j.val := by
                by_contra hne; linarith [tapeDist_ge_of_ne_at (b := y.1.2.b.bits) (b' := x.1.2.b.bits) (i := j.val) hne]
              simp [heq, hε]
            have hz : Continuous (fun x : asymSupport =>
                fun j : Fin n =>
                  ((⟨x.1.2.z j.val 0, abs_le.mp (((mem_asymSupport_iff x.1).mp x.2).2 j.val).1⟩,
                    ⟨x.1.2.z j.val 1, abs_le.mp (((mem_asymSupport_iff x.1).mp x.2).2 j.val).2⟩) :
                    StageBoxPair j.val)) := by
              refine continuous_pi fun j => Continuous.prodMk ?_ ?_
              · refine Continuous.subtype_mk ?_ _
                rw [continuous_iff_continuousAt]; intro x; rw [Metric.continuousAt_iff]
                intro ε hε; refine ⟨ε, hε, fun y hy => ?_⟩
                have hzn : ‖y.1.2.z - x.1.2.z‖ < ε :=
                  lt_of_le_of_lt (((le_max_left _ _).trans (le_max_right _ _)).trans (le_max_right _ _))
                    (lt_of_le_of_lt (le_max_right _ _) hy)
                have hsub := Lp.coeFn_sub y.1.2.z x.1.2.z; rw [ae_count_eq_iff] at hsub
                have hsq := (norm_sq_eq_tsum (y.1.2.z - x.1.2.z)).2
                have hle1 : ‖(y.1.2.z - x.1.2.z) j.val‖ ^ 2 ≤ ‖y.1.2.z - x.1.2.z‖ ^ 2 := by
                  rw [hsq]; exact Summable.le_tsum (norm_sq_eq_tsum _).1 j.val (fun _ _ => sq_nonneg _)
                rw [hsub j.val, Pi.sub_apply, pairR_norm_sq, PiLp.sub_apply, PiLp.sub_apply] at hle1
                rw [Real.dist_eq]
                nlinarith [sq_nonneg (y.1.2.z j.val 1 - x.1.2.z j.val 1),
                  sq_abs (y.1.2.z j.val 0 - x.1.2.z j.val 0),
                  abs_nonneg (y.1.2.z j.val 0 - x.1.2.z j.val 0), norm_nonneg (y.1.2.z - x.1.2.z)]
              · refine Continuous.subtype_mk ?_ _
                rw [continuous_iff_continuousAt]; intro x; rw [Metric.continuousAt_iff]
                intro ε hε; refine ⟨ε, hε, fun y hy => ?_⟩
                have hzn : ‖y.1.2.z - x.1.2.z‖ < ε :=
                  lt_of_le_of_lt (((le_max_left _ _).trans (le_max_right _ _)).trans (le_max_right _ _))
                    (lt_of_le_of_lt (le_max_right _ _) hy)
                have hsub := Lp.coeFn_sub y.1.2.z x.1.2.z; rw [ae_count_eq_iff] at hsub
                have hsq := (norm_sq_eq_tsum (y.1.2.z - x.1.2.z)).2
                have hle1 : ‖(y.1.2.z - x.1.2.z) j.val‖ ^ 2 ≤ ‖y.1.2.z - x.1.2.z‖ ^ 2 := by
                  rw [hsq]; exact Summable.le_tsum (norm_sq_eq_tsum _).1 j.val (fun _ _ => sq_nonneg _)
                rw [hsub j.val, Pi.sub_apply, pairR_norm_sq, PiLp.sub_apply, PiLp.sub_apply] at hle1
                rw [Real.dist_eq]
                nlinarith [sq_nonneg (y.1.2.z j.val 0 - x.1.2.z j.val 0),
                  sq_abs (y.1.2.z j.val 1 - x.1.2.z j.val 1),
                  abs_nonneg (y.1.2.z j.val 1 - x.1.2.z j.val 1), norm_nonneg (y.1.2.z - x.1.2.z)]
            exact ha.prodMk (hb.prodMk hz)
          exact (hStageCont.comp h1).prodMk h2
        hProjSurj := fun n ⟨s, p⟩ => by
          let bFull : ℕ → Bool := fun k => if hk : k < n then (s.2.1 ⟨k, hk⟩).bit else false
          let fFull : ℕ → ℝ × ℝ :=
            fun k => if hk : k < n then ((s.2.2 ⟨k, hk⟩).1.1, (s.2.2 ⟨k, hk⟩).2.1) else (0, 0)
          have hfFull : ∀ k : ℕ, |(fFull k).1| ≤ boxRadius k ∧ |(fFull k).2| ≤ boxRadius k := by
            intro k; dsimp [fFull]
            by_cases hk : k < n
            · simp only [hk, ↓reduceDIte]
              exact ⟨abs_le.mpr (s.2.2 ⟨k, hk⟩).1.2, abs_le.mpr (s.2.2 ⟨k, hk⟩).2.2⟩
            · simp only [hk, ↓reduceDIte, abs_zero]
              exact ⟨(boxRadius_pos k).le, (boxRadius_pos k).le⟩
          let xCore : AsymCoreState := ⟨s.1, ⟨bFull⟩, mkHilbBox fFull hfFull⟩
          refine ⟨⟨(embedCore xCore, p.1), ⟨⟨xCore, mkHilbBox_mem fFull hfFull, rfl⟩, p.2⟩⟩, ?_⟩
          refine Prod.ext (Prod.ext rfl (Prod.ext ?_ ?_)) rfl
          · funext j; simp [asymStageProj, embedCore, xCore, bFull]
          · funext j; ext <;> simp [asymStageProj, embedCore, xCore, mkHilbBox_apply, fFull]
        bond := fun h sp => (asymStageBond h sp.1, sp.2)
        hBondCont := fun {m n} h => by
          have hb1 : Continuous (asymStageBond h) :=
            continuous_fst.prodMk
              ((continuous_pi fun j =>
                (continuous_apply (⟨j.val, lt_of_lt_of_le j.isLt h⟩ : Fin n)).comp
                  (continuous_fst.comp continuous_snd)).prodMk
                (continuous_pi fun j =>
                  (continuous_apply (⟨j.val, lt_of_lt_of_le j.isLt h⟩ : Fin n)).comp
                    (continuous_snd.comp continuous_snd)))
          exact (hb1.comp continuous_fst).prodMk continuous_snd
        hBondSurj := fun {m n} h ⟨s, p⟩ => by
          refine ⟨((s.1,
            fun j => if hj : j.val < m then s.2.1 ⟨j.val, hj⟩ else ClassBit.mk false,
            fun j => if hj : j.val < m then s.2.2 ⟨j.val, hj⟩
              else (⟨0, by constructor <;> linarith [boxRadius_pos j.val]⟩,
                    ⟨0, by constructor <;> linarith [boxRadius_pos j.val]⟩)), p), ?_⟩
          refine Prod.ext (Prod.ext rfl (Prod.ext ?_ ?_)) rfl
          · funext j; simp [asymStageBond]
          · funext j; simp [asymStageBond]
        hBondSelf := fun _ _ => rfl
        hBondComp := fun _ _ _ => rfl
        hBondProj := fun _ _ => rfl }
    · intro x y hAll
      have hx := (mem_asymSupport_iff x.1.1).mp x.2.1
      have hy := (mem_asymSupport_iff y.1.1).mp y.2.1
      have hθ : x.1.1.2.θ = y.1.1.2.θ := congrArg (fun p => p.1.1) (hAll 0)
      have hb : x.1.1.2.b = y.1.1.2.b := by
        ext k
        have hk := congrFun (congrArg (fun p => p.1.2.1) (hAll (k + 1))) ⟨k, Nat.lt_succ_self k⟩
        exact congrArg ClassBit.bit hk
      have hz : x.1.1.2.z = y.1.1.2.z := by
        apply Lp.ext; rw [ae_count_eq_iff]; intro k
        have hk := congrFun (congrArg (fun p => p.1.2.2) (hAll (k + 1))) ⟨k, Nat.lt_succ_self k⟩
        ext i; fin_cases i
        · exact congrArg (fun p => p.1.1) hk
        · exact congrArg (fun p => p.2.1) hk
      have hp : x.1.2 = y.1.2 := congrArg (fun p => p.2.1) (hAll 0)
      apply Subtype.ext; apply Prod.ext
      · apply Prod.ext
        · rw [hx.1, hy.1, hθ, hb]
        · ext1 <;> assumption
      · exact hp
    · intro n
      let b0 : Tape := ⟨fun _ => false⟩
      let b1 : Tape := ⟨fun k => decide (k = n)⟩
      let x : biSupport := ⟨(embedCore ⟨circleZero, b0, 0⟩, zeroPort),
        ⟨⟨_, hilbBox_zero_mem, rfl⟩, zeroPort_mem_portCube⟩⟩
      let y : biSupport := ⟨(embedCore ⟨circleZero, b1, 0⟩, zeroPort),
        ⟨⟨_, hilbBox_zero_mem, rfl⟩, zeroPort_mem_portCube⟩⟩
      refine ⟨x, y, ?_, ⟨2, by omega⟩, ?_⟩
      · refine Prod.ext (Prod.ext rfl (Prod.ext ?_ rfl)) rfl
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
    have hx1 := (mem_asymSupport_iff x.1).mp hx.1
    have hy1 := (mem_asymSupport_iff y.1).mp hy.1
    have hθ : x.1.2.θ = y.1.2.θ := hAll ⟨0, by omega⟩
    have hc := hAll ⟨2, by omega⟩
    have hcode : ternaryCode x.1.2.b.bits = ternaryCode y.1.2.b.bits := congrArg Prod.fst hc
    have hbi := (ternaryCode_bilipschitz x.1.2.b.bits y.1.2.b.bits).1
    rw [hcode, sub_self, abs_zero] at hbi
    have hb : x.1.2.b = y.1.2.b := by
      ext n; exact congrFun ((tapeDist_eq_zero_iff _ _).mp (le_antisymm hbi (tapeDist_nonneg _ _))) n
    have hz : x.1.2.z = y.1.2.z :=
      smul_right_injective Hilb2 (by norm_num : (1 / 16 : ℝ) ≠ 0) (congrArg Prod.snd hc)
    have hb1 : x.2.b₁ = y.2.b₁ := by
      have h := hAll ⟨3, by omega⟩; change x.2.b₁ / 4 = y.2.b₁ / 4 at h; linarith
    have hb2 : x.2.b₂ = y.2.b₂ := by
      have h := hAll ⟨4, by omega⟩; change x.2.b₂ / 4 = y.2.b₂ / 4 at h; linarith
    have hw1 : x.2.w₁ = y.2.w₁ := by
      have h := hAll ⟨5, by omega⟩; change x.2.w₁ / 4 = y.2.w₁ / 4 at h; linarith
    have hw2 : x.2.w₂ = y.2.w₂ := by
      have h := hAll ⟨6, by omega⟩; change x.2.w₂ / 4 = y.2.w₂ / 4 at h; linarith
    apply Prod.ext
    · apply Prod.ext
      · rw [hx1.1, hy1.1, hθ, hb]
      · ext1 <;> assumption
    · cases hx2 : x.2; cases hy2 : y.2
      simp only [hx2, hy2] at hb1 hb2 hw1 hw2
      congr 1
  hPresentationGap := by
    let P : Set (AsymIdHist × PortState) := idPresentationTarget ×ˢ portCube
    let Q : Set (AsymIdHist × PortState) := idPresentationJump ×ˢ portCube
    have hPne : P.Nonempty := ⟨(⟨circleZero, circleZero, tapeZero, 0⟩, zeroPort),
      ⟨rfl, hilbBox_zero_mem⟩, zeroPort_mem_portCube⟩
    have hQne : Q.Nonempty := ⟨(⟨circleZero, wrapCircle (circleZero.val + 1 / 4), tapeZero, 0⟩, zeroPort),
      ⟨rfl, hilbBox_zero_mem⟩, zeroPort_mem_portCube⟩
    have hH : Metric.hausdorffDist P Q = 1 / 16 := by
      refine hausdorffDist_eq_of_uniform_gap (by norm_num) hPne hQne ?_ ?_ ?_
      · intro p hp q hq
        have h1 : (1 / 16 : ℝ) ≤ dist p.1 q.1 := by
          have hM0 : circleDist p.1.r0.val q.1.r0.val ≤ dist p.1 q.1 := le_max_left _ _
          have hM1 : (1 / 3 : ℝ) * circleDist p.1.r1.val q.1.r1.val ≤ dist p.1 q.1 :=
            (le_max_left _ _).trans (le_max_right _ _)
          rw [hp.1.1, hq.1.1, wrapCircle_val, circleDist_frac_right] at hM1
          have htri := circleDist_triangle q.1.r0.val p.1.r0.val (q.1.r0.val + 1 / 4)
          have hqtr : circleDist q.1.r0.val (q.1.r0.val + 1 / 4) = 1 / 4 := by
            rw [circleDist_eq_abs_of_le_half (by norm_num)]; norm_num
          rw [hqtr, circleDist_symm q.1.r0.val p.1.r0.val] at htri
          linarith
        exact h1.trans (le_max_left _ _)
      · intro p hp
        let θ' := wrapCircle (p.1.r0.val - 1 / 16)
        let q1 : AsymIdHist := ⟨θ', wrapCircle (θ'.val + 1 / 4), p.1.b, p.1.z⟩
        refine ⟨(q1, p.2), ⟨⟨rfl, hp.1.2⟩, hp.2⟩, ?_⟩
        rw [Prod.dist_eq, dist_self]
        refine max_le ?_ (by norm_num)
        show asymIdHistDist p.1 q1 ≤ 1 / 16
        unfold asymIdHistDist
        have h0 : dist p.1.r0 q1.r0 = 1 / 16 := by
          rw [circlePt_dist_eq]; dsimp [q1, θ']
          rw [wrapCircle_val, circleDist_frac_right, circleDist_eq_abs_of_le_half (by norm_num)]; norm_num
        have h1 : (1 / 3 : ℝ) * dist p.1.r1 q1.r1 = 1 / 16 := by
          rw [circlePt_dist_eq, hp.1.1]; dsimp [q1, θ']
          rw [wrapCircle_val, circleDist_frac_right, wrapCircle_val]
          have hsh : circleDist p.1.r0.val (frac (p.1.r0.val - 1 / 16) + 1 / 4) =
              circleDist p.1.r0.val (p.1.r0.val - 1 / 16 + 1 / 4) := by
            unfold circleDist frac
            have hsub : p.1.r0.val - (p.1.r0.val - 1 / 16 - (Int.floor (p.1.r0.val - 1 / 16) : ℝ) + 1 / 4) =
                (p.1.r0.val - (p.1.r0.val - 1 / 16 + 1 / 4)) + (Int.floor (p.1.r0.val - 1 / 16) : ℝ) := by ring
            rw [hsub, Int.floor_add_intCast]; push_cast; ring_nf
          have hsub1 : p.1.r0.val - (p.1.r0.val - 1 / 16 + 1 / 4) = -(3 / 16 : ℝ) := by ring
          rw [hsh, circleDist_eq_abs_of_le_half (by rw [hsub1]; norm_num), hsub1]; norm_num
        rw [h0, h1, dist_self, show ‖p.1.z - q1.z‖ = 0 by simp [q1]]; norm_num
      · intro q hq
        let θ := wrapCircle (q.1.r0.val + 1 / 16)
        let p1 : AsymIdHist := ⟨θ, θ, q.1.b, q.1.z⟩
        refine ⟨(p1, q.2), ⟨⟨rfl, hq.1.2⟩, hq.2⟩, ?_⟩
        rw [Prod.dist_eq, dist_self]
        refine max_le ?_ (by norm_num)
        show asymIdHistDist q.1 p1 ≤ 1 / 16
        unfold asymIdHistDist
        have h0 : dist q.1.r0 p1.r0 = 1 / 16 := by
          rw [circlePt_dist_eq]; dsimp [p1, θ]
          rw [wrapCircle_val, circleDist_frac_right, circleDist_eq_abs_of_le_half (by norm_num)]; norm_num
        have h1 : (1 / 3 : ℝ) * dist q.1.r1 p1.r1 = 1 / 16 := by
          rw [circlePt_dist_eq, hq.1.1]; dsimp [p1, θ]
          rw [wrapCircle_val, wrapCircle_val, circleDist_frac_left, circleDist_frac_right,
            circleDist_eq_abs_of_le_half (by norm_num)]; norm_num
        rw [h0, h1, dist_self, show ‖q.1.z - p1.z‖ = 0 by simp [p1]]; norm_num
    refine ⟨AsymIdHist × PortState, inferInstance, Unit, ⟨()⟩, P, fun _ => Q,
      hPne, fun _ => hQne, fun _ => by rw [hH]⟩

/-- P4 (`I_cont`) on `biSystem εfb ηθ` in the complete regime codomain
`(c_B, z / 16, (b, w) / 16)` (using `PortState` whose metric is `/ 4`, scaled by `1 / 4`
for `/ 16`) with exact step bound `≤ 2/3 < 3/4`. -/
theorem biSystem_satisfies_icont
    {εfb ηθ : ℝ} (hε0 : 0 ≤ εfb) (hε : εfb ≤ 1 / 128)
    (hη0 : 0 ≤ ηθ) (hη : ηθ ≤ 1 / 64) :
    SatisfiesIcont (biSystem εfb ηθ) biSupport (3 / 4) := by
  refine ⟨by norm_num, ?_⟩
  let Pi : BiAmbient → (ℝ × Hilb2) × PortState := fun s =>
    ((ternaryCode s.1.2.b.bits, (1 / 16 : ℝ) • s.1.2.z),
     ⟨s.2.b₁ / 4, s.2.b₂ / 4, s.2.w₁ / 4, s.2.w₂ / 4⟩)
  refine ⟨(ℝ × Hilb2) × PortState, inferInstance, inferInstance, Unit, Pi, fun _ => (), 2 / 3,
    by norm_num, by norm_num, ?_, ?_, fun _ _ _ => rfl⟩
  · refine Continuous.continuousOn ?_
    have h1 : Continuous (fun s : BiAmbient => ternaryCode s.1.2.b.bits) := by
      rw [continuous_iff_continuousAt]; intro s; rw [Metric.continuousAt_iff]
      intro ε hε; refine ⟨ε / 3, by positivity, fun t ht => ?_⟩
      have htb : tapeDist t.1.2.b.bits s.1.2.b.bits < ε / 3 :=
        lt_of_le_of_lt ((le_max_left _ _).trans (le_max_right _ _))
          (lt_of_le_of_lt (le_max_right _ _) (lt_of_le_of_lt (le_max_left _ _) ht))
      rw [Real.dist_eq]; linarith [(ternaryCode_bilipschitz t.1.2.b.bits s.1.2.b.bits).2]
    have h2 : Continuous (fun s : BiAmbient => (1 / 16 : ℝ) • s.1.2.z) := by
      rw [continuous_iff_continuousAt]; intro s; rw [Metric.continuousAt_iff]
      intro ε hε; refine ⟨16 * ε, by positivity, fun t ht => ?_⟩
      have htz : ‖t.1.2.z - s.1.2.z‖ < 16 * ε :=
        lt_of_le_of_lt (((le_max_left _ _).trans (le_max_right _ _)).trans (le_max_right _ _))
          (lt_of_le_of_lt (le_max_right _ _) (lt_of_le_of_lt (le_max_left _ _) ht))
      rw [dist_eq_norm, ← smul_sub, norm_smul, Real.norm_eq_abs,
        abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 16)]
      linarith
    have h3 : Continuous (fun s : BiAmbient =>
        (⟨s.2.b₁ / 4, s.2.b₂ / 4, s.2.w₁ / 4, s.2.w₂ / 4⟩ : PortState)) := by
      rw [continuous_iff_continuousAt]; intro s; rw [Metric.continuousAt_iff]
      intro ε hε; refine ⟨4 * ε, by positivity, fun t ht => ?_⟩
      have hp : portDist t.2 s.2 < 4 * ε := lt_of_le_of_lt (le_max_right _ _) ht
      rw [portState_dist_eq]
      have hdiv : ∀ a b : ℝ, |a / 4 - b / 4| = |a - b| / 4 := fun a b => by
        rw [← sub_div, abs_div, abs_of_pos (by norm_num : (0 : ℝ) < 4)]
      have hb1 := portDist_b1_le t.2 s.2
      have hb2 := portDist_b2_le t.2 s.2
      have hw1 := portDist_w1_le t.2 s.2
      have hw2 := portDist_w2_le t.2 s.2
      unfold portDist
      simp only [hdiv]
      have hm : max (max (|t.2.b₁ - s.2.b₁| / 4) (|t.2.b₂ - s.2.b₂| / 4))
          (max (|t.2.w₁ - s.2.w₁| / 4) (|t.2.w₂ - s.2.w₂| / 4)) ≤ portDist t.2 s.2 := by
        apply max_le <;> apply max_le <;> linarith
      linarith
    exact (h1.prodMk h2).prodMk h3
  · intro s hs cmd
    have hNext := biAmbientStep_mem_support hε0 hε hη0 hη cmd hs
    have hz1 : s.1.2.z ∈ hilbBox := ((mem_asymSupport_iff s.1).mp hs.1).2
    have hz2 : (biAmbientStep εfb ηθ cmd s).1.2.z ∈ hilbBox := ((mem_asymSupport_iff _).mp hNext.1).2
    have hzJump : dist ((1 / 16 : ℝ) • s.1.2.z) ((1 / 16 : ℝ) • (biAmbientStep εfb ηθ cmd s).1.2.z) ≤ 2 / 3 := by
      rw [dist_eq_norm, ← smul_sub, norm_smul, Real.norm_eq_abs,
        abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 16)]
      have htri := norm_sub_le s.1.2.z (biAmbientStep εfb ηθ cmd s).1.2.z
      linarith [norm_le_wVec_of_mem_hilbBox hz1, norm_le_wVec_of_mem_hilbBox hz2, norm_wVec_lt]
    have hpJump : portDist ⟨s.2.b₁ / 4, s.2.b₂ / 4, s.2.w₁ / 4, s.2.w₂ / 4⟩
        ⟨(biAmbientStep εfb ηθ cmd s).2.b₁ / 4, (biAmbientStep εfb ηθ cmd s).2.b₂ / 4,
         (biAmbientStep εfb ηθ cmd s).2.w₁ / 4, (biAmbientStep εfb ηθ cmd s).2.w₂ / 4⟩ ≤ 2 / 3 := by
      unfold portDist
      have hp1 := hs.2; have hp2 := hNext.2
      have h1 : |s.2.b₁ / 4 - (biAmbientStep εfb ηθ cmd s).2.b₁ / 4| ≤ 1 / 2 := by
        rw [← sub_div, abs_div, abs_of_pos (by norm_num : (0 : ℝ) < 4)]
        linarith [(abs_sub _ _).trans (add_le_add hp1.1 hp2.1)]
      have h2 : |s.2.b₂ / 4 - (biAmbientStep εfb ηθ cmd s).2.b₂ / 4| ≤ 1 / 2 := by
        rw [← sub_div, abs_div, abs_of_pos (by norm_num : (0 : ℝ) < 4)]
        linarith [(abs_sub _ _).trans (add_le_add hp1.2.1 hp2.2.1)]
      have h3 : |s.2.w₁ / 4 - (biAmbientStep εfb ηθ cmd s).2.w₁ / 4| ≤ 1 / 2 := by
        rw [← sub_div, abs_div, abs_of_pos (by norm_num : (0 : ℝ) < 4)]
        linarith [(abs_sub _ _).trans (add_le_add hp1.2.2.1 hp2.2.2.1)]
      have h4 : |s.2.w₂ / 4 - (biAmbientStep εfb ηθ cmd s).2.w₂ / 4| ≤ 1 / 2 := by
        rw [← sub_div, abs_div, abs_of_pos (by norm_num : (0 : ℝ) < 4)]
        linarith [(abs_sub _ _).trans (add_le_add hp1.2.2.2 hp2.2.2.2)]
      have hm := max_le (max_le h1 h2) (max_le h3 h4)
      linarith
    have hcJump : |ternaryCode s.1.2.b.bits - ternaryCode (biAmbientStep εfb ηθ cmd s).1.2.b.bits| ≤ 2 / 3 := by
      cases cmd with
      | dStep c =>
        -- D-step keeps bit 0, so both codes lie in [0, 1/3] or both in [2/3, 1] ⇒ jump ≤ 1/3 ≤ 2/3
        have hb0 : (biAmbientStep εfb ηθ (BiCmd.dStep c) s).1.2.b.bits 0 = s.1.2.b.bits 0 := by
          dsimp [biAmbientStep, biCoreStep, biCoreDStep, embedCore]
          cases c.sw with
          | none => simp [asymScriptWrite, asymShift]
          | some jv => rcases jv with ⟨j, v⟩; simp [asymScriptWrite, asymShift]
        obtain ⟨hF1, hT1⟩ := ternaryCode_head_intervals s.1.2.b.bits
        obtain ⟨hF2, hT2⟩ := ternaryCode_head_intervals (biAmbientStep εfb ηθ (BiCmd.dStep c) s).1.2.b.bits
        have hnn1 := ternaryCode_nonneg s.1.2.b.bits
        have hnn2 := ternaryCode_nonneg (biAmbientStep εfb ηθ (BiCmd.dStep c) s).1.2.b.bits
        have hle1 := ternaryCode_le_one s.1.2.b.bits
        have hle2 := ternaryCode_le_one (biAmbientStep εfb ηθ (BiCmd.dStep c) s).1.2.b.bits
        cases h0 : s.1.2.b.bits 0
        · rw [h0] at hb0
          have a1 := hF1 h0; have a2 := hF2 hb0
          exact abs_le.mpr ⟨by linarith, by linarith⟩
        · rw [h0] at hb0
          have a1 := hT1 h0; have a2 := hT2 hb0
          exact abs_le.mpr ⟨by linarith, by linarith⟩
      | headFlip =>
        -- Standalone headFlip changes ONLY bit 0 ⇒ exact code jump 2/3
        change |ternaryCode s.1.2.b.bits - ternaryCode (headFlip s.1.2.b.bits)| ≤ 2 / 3
        unfold ternaryCode
        rw [← (ternaryTerm_summable s.1.2.b.bits).tsum_sub (ternaryTerm_summable (headFlip s.1.2.b.bits))]
        have hsum_eq :
            (∑' n : ℕ, ((if s.1.2.b.bits n then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (n + 1) -
              (if headFlip s.1.2.b.bits n then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (n + 1))) =
            ((if s.1.2.b.bits 0 then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (0 + 1) -
              (if headFlip s.1.2.b.bits 0 then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (0 + 1)) := by
          refine tsum_eq_single 0 ?_
          intro n hn
          simp [headFlip, Function.update_of_ne hn]
        rw [hsum_eq]
        cases h0 : s.1.2.b.bits 0 <;> simp [headFlip, h0] <;> norm_num
    rw [Prod.dist_eq, Prod.dist_eq, Real.dist_eq, portState_dist_eq]
    exact max_le (max_le hcJump hzJump) hpJump

/-- P5 (`I_diff`) on `biSystem εfb ηθ`: separation `≥ 1/3` and dynamic non-attraction of
`c_B < 1/27`. -/
theorem biSystem_satisfies_idiff
    {εfb ηθ : ℝ} (hε0 : 0 ≤ εfb) (hε : εfb ≤ 1 / 128)
    (hη0 : 0 ≤ ηθ) (hη : ηθ ≤ 1 / 64) :
    SatisfiesIdiff (biSystem εfb ηθ) biSupport (1 / 3) where
  hDeltaPos := by norm_num
  hSeparated := by
    let x : BiAmbient := (embedCore ⟨circleZero, tapeZero, 0⟩, zeroPort)
    let y : BiAmbient := (embedCore ⟨circleZero, tapeHeadOne, 0⟩, zeroPort)
    refine ⟨x, y, ⟨⟨_, hilbBox_zero_mem, rfl⟩, zeroPort_mem_portCube⟩,
      ⟨⟨_, hilbBox_zero_mem, rfl⟩, zeroPort_mem_portCube⟩,
      fun _ => BiCmd.dStep biShamDCmd, 0, 0, le_rfl, ⟨2, by omega⟩, ?_⟩
    simp only [readoutHistory, iterTraj_zero, biSystem, biChannelWeight, biReadout, one_mul,
      x, y, embedCore]
    have hge := tapeDist_ge_of_ne_at (b := tapeZero.bits) (b' := tapeHeadOne.bits) (i := 0)
      (by simp [tapeZero, tapeHeadOne])
    have hbi := (ternaryCode_bilipschitz tapeZero.bits tapeHeadOne.bits).1
    have hle : |ternaryCode tapeZero.bits - ternaryCode tapeHeadOne.bits| ≤
        dist (ternaryCode tapeZero.bits, (1 / 16 : ℝ) • (0 : Hilb2))
             (ternaryCode tapeHeadOne.bits, (1 / 16 : ℝ) • (0 : Hilb2)) := by
      rw [Prod.dist_eq, Real.dist_eq]; exact le_max_left _ _
    norm_num at hge
    change (1 / 3 : ℝ) ≤ dist (ternaryCode tapeZero.bits, (1 / 16 : ℝ) • (0 : Hilb2))
      (ternaryCode tapeHeadOne.bits, (1 / 16 : ℝ) • (0 : Hilb2))
    linarith
  hNullNonAttractor := by
    let nullSet : Set BiAmbient := { s | ternaryCode s.1.2.b.bits = 0 }
    let nullNbhd : Set BiAmbient := { s | ternaryCode s.1.2.b.bits < 1 / 27 }
    refine ⟨nullSet, nullNbhd, fun s hs => by change ternaryCode s.1.2.b.bits < 1 / 27; linarith [show ternaryCode s.1.2.b.bits = 0 from hs], ?_⟩
    intro s hs sched
    refine not_eventually_in_nullNbhd_of_one_step_exit (biSystem εfb ηθ).Phi
      (biAmbientStep_mem_support hε0 hε hη0 hη) ?_ hs sched
    intro y _ hynull cmd hnext
    cases cmd with
    | dStep c =>
      have hexit := asym_epoch_null_exit y.1.2.b.bits hynull false c.sw
      simp only [Bool.false_eq_true, ↓reduceIte] at hexit
      change ternaryCode (asymScriptWrite c.sw (asymShift y.1.2.b.bits)) < 1 / 27 at hnext
      linarith
    | headFlip =>
      -- headFlip on c_B < 1/27 sets b 0 = true, giving c_B' ≥ 2/3 ≥ 1/27
      have hb0 : y.1.2.b.bits 0 = false := by
        by_contra h
        have ht : y.1.2.b.bits 0 = true := by cases hb : y.1.2.b.bits 0 <;> simp_all
        have hge := (ternaryCode_head_intervals y.1.2.b.bits).2 ht
        change ternaryCode y.1.2.b.bits < 1 / 27 at hynull
        linarith
      have hflip0 : headFlip y.1.2.b.bits 0 = true := by simp [headFlip, hb0]
      have hge := (ternaryCode_head_intervals (headFlip y.1.2.b.bits)).2 hflip0
      change ternaryCode (headFlip y.1.2.b.bits) < 1 / 27 at hnext
      linarith

/-- P6 (`I_leg`, L1--L6) on `biSystem εfb ηθ`. -/
theorem biSystem_satisfies_ileg (εfb ηθ : ℝ) :
    SatisfiesIleg (biSystem εfb ηθ) biSupport := by
  refine ⟨⟨ClassBit, inferInstance, ⟨2, by omega⟩, Prod.fst, fun v => ⟨headThresholdDecode v⟩,
    1 / 3, 1 / 16, 0, 0, 0, 1, 1,
    (fun s : ℕ → BiCmd => ∀ t : ℕ, ∃ c : BiDCmd, s t = BiCmd.dStep c),
    biSupport, biSupport,
    (fun t : ℕ => if t = 0 then BiCmd.headFlip else BiCmd.dStep biShamDCmd),
    (fun _ : ℕ => BiCmd.dStep biShamDCmd),
    1, 1,
    (fun c : ClassBit => if c.bit then ⟨1, by omega⟩ else ⟨0, by omega⟩),
    (fun k : Fin (2 ^ 1) => ⟨decide (k.val = 1)⟩),
    ?_⟩⟩
  have hShamHead : ∀ (s : BiAmbient) (sched : ℕ → BiCmd),
      (∀ t, ∃ c : BiDCmd, sched t = BiCmd.dStep c) → ∀ t : ℕ,
      (iterTraj (biSystem εfb ηθ).Phi sched s t).1.2.b.bits 0 = s.1.2.b.bits 0 := by
    intro s sched hSh t
    induction t with
    | zero => rfl
    | succ k ih =>
      rw [iterTraj_succ]
      rcases hSh k with ⟨c, hc⟩
      rw [hc]
      change asymScriptWrite c.sw (asymShift (iterTraj (biSystem εfb ηθ).Phi sched s k).1.2.b.bits) 0 =
        s.1.2.b.bits 0
      cases c.sw with
      | none => simp [asymScriptWrite, asymShift, ih]
      | some jv => rcases jv with ⟨j, v⟩; simp [asymScriptWrite, asymShift, ih]
  refine ⟨by norm_num, by norm_num, le_rfl, le_rfl, by norm_num, le_rfl, by norm_num, le_rfl,
    ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · refine ⟨(embedCore ⟨circleZero, tapeZero, 0⟩, zeroPort),
      ⟨⟨_, hilbBox_zero_mem, rfl⟩, zeroPort_mem_portCube⟩,
      (embedCore ⟨circleZero, tapeHeadOne, 0⟩, zeroPort),
      ⟨⟨_, hilbBox_zero_mem, rfl⟩, zeroPort_mem_portCube⟩, ?_⟩
    simp [biSystem, biReadout, embedCore, headThresholdDecode_clean, tapeZero, tapeHeadOne]
  · intro x _ y _ hne
    simp only [biSystem, biReadout, headThresholdDecode_clean] at hne ⊢
    have hne' : x.1.2.b.bits 0 ≠ y.1.2.b.bits 0 := fun h => hne (congrArg ClassBit.mk h)
    obtain ⟨hFx, hTx⟩ := ternaryCode_head_intervals x.1.2.b.bits
    obtain ⟨hFy, hTy⟩ := ternaryCode_head_intervals y.1.2.b.bits
    cases hx0 : x.1.2.b.bits 0 <;> cases hy0 : y.1.2.b.bits 0
    · exact absurd (hx0.trans hy0.symm) hne'
    · have h1 := hFx hx0; have h2 := hTy hy0; rw [abs_of_nonpos (by linarith)]; linarith
    · have h1 := hTx hx0; have h2 := hFy hy0; rw [abs_of_nonneg (by linarith)]; linarith
    · exact absurd (hx0.trans hy0.symm) hne'
  · intro x _ yObs hNoise
    exact congrArg ClassBit.mk (headThresholdDecode_noise_robust x.1.2.b.bits hNoise)
  · exact ⟨fun _ => BiCmd.dStep biShamDCmd, fun _ => ⟨biShamDCmd, rfl⟩⟩
  · intro x _ sched hSh _ _ t _
    simp only [biSystem, biReadout, headThresholdDecode_clean]
    exact congrArg ClassBit.mk (hShamHead x sched hSh t)
  · exact ⟨(embedCore ⟨circleZero, tapeZero, 0⟩, zeroPort),
      ⟨⟨_, hilbBox_zero_mem, rfl⟩, zeroPort_mem_portCube⟩⟩
  · exact Set.Subset.rfl
  · exact le_rfl
  · intro x _
    simp only [iterTraj_succ, iterTraj_zero, ↓reduceIte, biSystem, biAmbientStep, biCoreStep,
      embedCore, biReadout, headThresholdDecode_clean, headFlip]
    intro h
    have hb := congrArg ClassBit.bit h
    simp at hb
  · exact ⟨(embedCore ⟨circleZero, tapeZero, 0⟩, zeroPort),
      ⟨⟨_, hilbBox_zero_mem, rfl⟩, zeroPort_mem_portCube⟩⟩
  · exact Set.Subset.rfl
  · exact fun _ => ⟨biShamDCmd, rfl⟩
  · exact le_rfl
  · intro x _
    simp only [biSystem, biReadout, headThresholdDecode_clean]
    exact congrArg ClassBit.mk (hShamHead x (fun _ => BiCmd.dStep biShamDCmd) (fun _ => ⟨biShamDCmd, rfl⟩) 1)
  · intro c; rcases c with ⟨b⟩; cases b <;> simp [dist_self]

/-- Unified `C_op` certificate on the bidirectional plant for ALL `0 ≤ ε_fb ≤ 1/128`,
`0 ≤ η_θ ≤ 1/64` (including both gains active). -/
theorem biSystem_satisfies_cop
    {εfb ηθ : ℝ} (hε0 : 0 ≤ εfb) (hε : εfb ≤ 1 / 128)
    (hη0 : 0 ≤ ηθ) (hη : ηθ ≤ 1 / 64) :
    SatisfiesCop (biSystem εfb ηθ) biSupport
      ⟨1 / 16, 1 / 16, 1 / 78732, 3 / 4, 1 / 3⟩ :=
  ⟨biSystem_satisfies_iper hε0 hε hη0 hη,
   biSystem_satisfies_iri εfb ηθ,
   (biSystem_satisfies_iint hε0 hε hη0 hη).1,
   biSystem_satisfies_icont hε0 hε hη0 hη,
   biSystem_satisfies_idiff hε0 hε hη0 hη,
   biSystem_satisfies_ileg εfb ηθ⟩

/-! ## Section 7: Unified Master Theorem (`paper9:theorem:thm-bridge-bidirectional-small-gain`) -/

/-- Complete 1:1 mechanization of `paper9:theorem:thm-bridge-bidirectional-small-gain`
(`paper9_phenomenal_bridge_organization/main.tex`, lines 2180--2335):
for EVERY feedback gain pair `0 ≤ ε_fb ≤ 1/128` and `0 ≤ η_θ ≤ 1/64` (including active
strictly positive gains `ε_fb > 0, η_θ > 0`):
1. Support invariance on `A_bi = A × [-1, 1]^4` (`497/512 < 1`, `3/4 < 1`, `|z_2^self'| < 1/4`)
   and ambient totality on `X_bi = X × [-2, 2]^4` (`115/64 < 2`).
2. Full six Paper V operational predicates (`P1`--`P6`, `C_op`) on `A_bi` with step bound
   `≤ 2/3` and active-gain sham attractor convergence.
3. Genuine universal (`∀`) uniform split-product infimum `e_* ≥ 1/39366` (sector nonempty,
   `e_* ≤ 1/2`), validating the strict certificate `δ_int = 1/78732 < e_*` even when both
   feedback gains are active.
4. Exact coupled small-gain matrix `M_bi = [[1/2, 4 ε_fb], [2 η_θ, 105/128]]` with row sums
   `≤ Q = 109/128 < 7/8` and concrete iterated perturbation inequality
   `D_n ≤ Q^n D_0 + ∑_{j=0}^{n-1} Q^{n-1-j} δ_j` on trajectories with common discrete
   D-command settings and perturbed continuous inputs `(u_t, v_t, a_{b,t}, d_t)`. -/
theorem bridge_bidirectional_small_gain_complete
    {εfb ηθ : ℝ} (hε0 : 0 ≤ εfb) (hε : εfb ≤ 1 / 128)
    (hη0 : 0 ≤ ηθ) (hη : ηθ ≤ 1 / 64) :
    -- (1) Compact support invariance and ambient totality directly from structural equations
    (IsCompact biSupport ∧
      (∀ cmd : BiCmd, ∀ s ∈ biSupport, biAmbientStep εfb ηθ cmd s ∈ biSupport) ∧
      (∀ c : BiDCmd, ∀ x ∈ coreSupport, ∀ p ∈ portAmbientCube,
        |(biPortStep ηθ c x.θ (x.b.bits 7) (x.b.bits 8) p).b₁| ≤ 115 / 64 ∧
        |(biPortStep ηθ c x.θ (x.b.bits 7) (x.b.bits 8) p).b₂| ≤ 115 / 64 ∧
        biCoreDStep εfb c x p ∈ coreSupport)) ∧
    -- (2) Full six Paper V operational predicates C_op on A_bi
    SatisfiesCop (biSystem εfb ηθ) biSupport ⟨1 / 16, 1 / 16, 1 / 78732, 3 / 4, 1 / 3⟩ ∧
    -- (3) Global split-product infimum e_* ≥ 1/39366 > 1/78732 = δ_int (also with active gains)
    ((1 / 39366 : ℝ) ≤ splitErrorInf (biSystem εfb ηθ) biSupport ∧
      (1 / 78732 : ℝ) < splitErrorInf (biSystem εfb ηθ) biSupport ∧
      splitErrorInf (biSystem εfb ηθ) biSupport ≤ 1 / 2) ∧
    -- (4) Coupled matrix M_bi, row sums ≤ Q = 109/128 < 7/8, and concrete iterated bound
    ((1 / 2 : ℝ) + 4 * εfb ≤ 109 / 128 ∧
      2 * ηθ + (105 / 128 : ℝ) ≤ 109 / 128 ∧
      (109 / 128 : ℝ) < 7 / 8) ∧
    (∀ (sched sched' : ℕ → BiDCmd),
      (∀ t : ℕ, SameDiscreteBiDCmd (sched t) (sched' t)) →
      ∀ (s₀ s₀' : BiCoreState),
        s₀.1 ∈ coreSupport → s₀.2 ∈ portCube →
        s₀'.1 ∈ coreSupport → s₀'.2 ∈ portCube →
        (∀ k : ℕ, k < 9 → s₀.1.b.bits k = s₀'.1.b.bits k) →
        ∀ n : ℕ,
          let traj := iterTraj (biCoreStep εfb ηθ) (fun t => BiCmd.dStep (sched t)) s₀
          let traj' := iterTraj (biCoreStep εfb ηθ) (fun t => BiCmd.dStep (sched' t)) s₀'
          let D : ℕ → ℝ := fun t => max (dist (traj t).1 (traj' t).1) (portDist (traj t).2 (traj' t).2)
          D n ≤ (109 / 128 : ℝ) ^ n * D 0 +
            ∑ j ∈ Finset.range n,
              (109 / 128 : ℝ) ^ (n - 1 - j) * inputPerturb (sched j) (sched' j)) := by
  obtain ⟨hIint, hLo, hHi⟩ := biSystem_satisfies_iint hε0 hε hη0 hη
  obtain ⟨hr1, hr2, hQlt, _, _⟩ := bidirectional_small_gain_matrix hε0 hε hη0 hη
  refine ⟨⟨isCompact_biSupport, fun cmd s hs => biAmbientStep_mem_support hε0 hε hη0 hη cmd hs,
      fun c x hx p hp => (biStep_support_invariance_and_totality hε0 hε hη0 hη c x p hx).2 hp⟩,
    biSystem_satisfies_cop hε0 hε hη0 hη,
    ⟨hLo, lt_of_lt_of_le (by norm_num) hLo, hHi⟩,
    ⟨hr1, hr2, hQlt⟩,
    fun sched sched' hDisc s₀ s₀' hc0 hp0 hc0' hp0' hpr n =>
      biCore_iterated_small_gain_concrete hε0 hε hη0 hη sched sched' hDisc
        s₀ s₀' hc0 hp0 hc0' hp0' hpr n⟩

end
end QICNLean.BridgeBidirectionalComplete
