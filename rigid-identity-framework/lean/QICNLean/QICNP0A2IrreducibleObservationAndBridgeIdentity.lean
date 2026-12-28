import QICNLean.QICNIrreducibleObservation
import QICNLean.QICNWeightedSupCompleteness
import QICNLean.QICNM5ExactMatchBridge
import Mathlib.LinearAlgebra.Matrix.Charpoly.Coeff
import Mathlib.LinearAlgebra.Quotient.Basic
import Mathlib.Topology.MetricSpace.Contracting
import Mathlib.Topology.MetricSpace.HausdorffDistance
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.NormNum
import Mathlib.Tactic.Ring
import Mathlib.Tactic.Positivity

-- Mathlib requires its own license text. The QICN framework uses the MIT license.
set_option linter.style.header false in
/-!
Copyright (c) 2026 QICN-FRAMEWORK. All rights reserved.

# P0-A 2: Irreducible Observation Converse & Structural Bridge Identity

Covers 2 P0-A targets (0 new Mathlib imports, 100% within the 94 cached project imports):
1. `basecore:thm-basecore-irreducible-observation` (forward + `1/(p-1)` metric + converse)
2. `paper1:lem-bridge-identity` (chain-derived CCR uniqueness + prefix tail + contraction)

external_support_certified=false, external_holdout_used=false, human_review_signed=false
-/

namespace QICNLean.P0A.FoundationsAndBridge

open Polynomial Filter QICNLean.WeightedSupMetric QICNLean.M5ExactMatchBridge
open scoped BigOperators Topology ENNReal

noncomputable section

/-! ## Section 1: Target P0-A #10 (`thm:basecore-irreducible-observation`) -/

section IrreducibleObservation

variable {K : Type*} [Field K] {d : ℕ}

abbrev matEnd (A : Matrix (Fin d) (Fin d) K) : Module.End K (Fin d → K) := A.mulVecLin

def UniversallyObservable (A : Matrix (Fin d) (Fin d) K) : Prop :=
  ∀ ell : (Fin d → K) →ₗ[K] K, ell ≠ 0 →
    Function.Injective (fun x (i : Fin d) => ell (((matEnd A) ^ (i : ℕ)) x))

/-- Algebra bridge relating polynomial evaluation at `matEnd A` and `Matrix.mulVecLin`. -/
theorem aeval_matEnd_eq (A : Matrix (Fin d) (Fin d) K) (p : K[X]) :
    aeval (matEnd A) p = (aeval A p).mulVecLin := by
  induction p using Polynomial.induction_on' with
  | add p q hp hq =>
    rw [map_add, map_add, Matrix.mulVecLin_add, hp, hq]
  | monomial n a =>
    rw [aeval_monomial, aeval_monomial, Algebra.algebraMap_eq_smul_one,
      Algebra.algebraMap_eq_smul_one]
    have hpow : ∀ k : ℕ, (matEnd A) ^ k = (A ^ k).mulVecLin := by
      intro k
      induction k with
      | zero =>
        rw [pow_zero, pow_zero]
        exact Matrix.mulVecLin_one.symm
      | succ m ih =>
        rw [pow_succ, pow_succ, ih, Matrix.mulVecLin_mul]
        rfl
    rw [smul_mul_assoc, one_mul, smul_mul_assoc, one_mul, hpow n]
    apply LinearMap.ext
    intro v
    exact (Matrix.smul_mulVec a (A ^ n) v).symm

theorem no_proper_nonzero_invariant_subspace (A : Matrix (Fin d) (Fin d) K)
    (hobs : UniversallyObservable A)
    (W : Submodule K (Fin d → K)) (hW0 : W ≠ ⊥) (hWtop : W ≠ ⊤)
    (hinv : ∀ w ∈ W, matEnd A w ∈ W) : False := by
  classical
  have hex_out : ∃ u : Fin d → K, u ∉ W := by
    by_contra hall
    push Not at hall
    exact hWtop (top_unique fun u _ => hall u)
  obtain ⟨u, hu⟩ := hex_out
  let Q := (Fin d → K) ⧸ W
  have hqu : W.mkQ u ≠ 0 := by
    intro h0
    exact hu ((Submodule.Quotient.mk_eq_zero W).mp h0)
  let b := Module.Basis.ofVectorSpace K Q
  have hex_j : ∃ j, b.repr (W.mkQ u) j ≠ 0 := by
    by_contra hall
    push Not at hall
    have hrepr : b.repr (W.mkQ u) = 0 := by
      ext j; exact hall j
    exact hqu (b.repr.injective (by simpa using hrepr))
  obtain ⟨j, hj⟩ := hex_j
  let ell : (Fin d → K) →ₗ[K] K := (b.coord j).comp W.mkQ
  have hell : ell ≠ 0 := by
    intro h0
    have hu0 : ell u = 0 := by rw [h0]; rfl
    exact hj hu0
  have hell_W : ∀ w ∈ W, ell w = 0 := by
    intro w hw
    have hw0 : W.mkQ w = 0 := (Submodule.Quotient.mk_eq_zero W).mpr hw
    simp [ell, hw0]
  have hex_v : ∃ v ∈ W, v ≠ 0 := by
    by_contra hall
    push Not at hall
    exact hW0 (bot_unique fun x hx => by simp [hall x hx])
  obtain ⟨v, hvW, hv0⟩ := hex_v
  have hpowW : ∀ k : ℕ, ((matEnd A) ^ k) v ∈ W := by
    intro k
    induction k with
    | zero => simpa using hvW
    | succ m ih =>
      rw [pow_succ', Module.End.mul_apply]
      exact hinv _ ih
  have hobs_eq :
      (fun i : Fin d => ell (((matEnd A) ^ (i : ℕ)) v)) =
      (fun i : Fin d => ell (((matEnd A) ^ (i : ℕ)) 0)) := by
    funext i
    rw [map_zero, map_zero]
    exact hell_W _ (hpowW i.val)
  exact hv0 (hobs ell hell hobs_eq)

theorem aeval_apply_ne_zero_of_natDegree_lt (A : Matrix (Fin d) (Fin d) K)
    (hobs : UniversallyObservable A)
    (q : K[X]) (hq : q ≠ 0) (hdeg : q.natDegree < d)
    (v : Fin d → K) (hv : v ≠ 0) :
    aeval (matEnd A) q v ≠ 0 := by
  classical
  intro hqv
  set k := q.natDegree
  by_cases hk0 : k = 0
  · have hqC : q = C (q.coeff 0) := Polynomial.eq_C_of_natDegree_eq_zero hk0
    have hc0 : q.coeff 0 ≠ 0 := by
      intro hc
      rw [hc, map_zero] at hqC
      exact hq hqC
    rw [hqC, aeval_C, Algebra.algebraMap_eq_smul_one] at hqv
    have hsm : q.coeff 0 • v = 0 := by simpa using hqv
    exact hv ((smul_eq_zero.mp hsm).resolve_left hc0)
  · have hkpos : 0 < k := Nat.pos_of_ne_zero hk0
    let gen : Fin k → (Fin d → K) := fun i => ((matEnd A) ^ (i : ℕ)) v
    let W : Submodule K (Fin d → K) := Submodule.span K (Set.range gen)
    have hvW : v ∈ W := by
      have h0 : gen ⟨0, hkpos⟩ = v := by simp [gen]
      rw [← h0]
      exact Submodule.subset_span ⟨⟨0, hkpos⟩, rfl⟩
    have hW0 : W ≠ ⊥ := by
      intro hbot
      rw [hbot] at hvW
      exact hv (by simpa using hvW)
    have hfinW : Module.finrank K W ≤ k := by
      exact (finrank_range_le_card (R := K) gen).trans (Fintype.card_fin k).le
    have hWtop : W ≠ ⊤ := by
      intro htop
      have hfin_top : Module.finrank K W = d := by
        rw [htop, finrank_top, Module.finrank_fin_fun]
      omega
    have hlead : q.coeff k ≠ 0 := by
      simpa [k] using Polynomial.leadingCoeff_ne_zero.mpr hq
    have hpowk : ((matEnd A) ^ k) v ∈ W := by
      have hsum : q = ∑ i ∈ Finset.range (k + 1), C (q.coeff i) * X ^ i :=
        Polynomial.as_sum_range_C_mul_X_pow q
      have heval : aeval (matEnd A) q v =
          ∑ i ∈ Finset.range (k + 1), q.coeff i • ((matEnd A) ^ i) v := by
        conv_lhs => rw [hsum]
        rw [map_sum, LinearMap.sum_apply]
        refine Finset.sum_congr rfl fun i _ => ?_
        rw [map_mul, aeval_C, map_pow, aeval_X, Algebra.algebraMap_eq_smul_one,
          smul_mul_assoc, one_mul, LinearMap.smul_apply]
      rw [heval, Finset.sum_range_succ] at hqv
      have htail :
          (∑ i ∈ Finset.range k, q.coeff i • ((matEnd A) ^ i) v) ∈ W := by
        refine Submodule.sum_mem W fun i hi => ?_
        have hik : i < k := Finset.mem_range.mp hi
        exact Submodule.smul_mem W (q.coeff i) (Submodule.subset_span ⟨⟨i, hik⟩, rfl⟩)
      have hneg : q.coeff k • ((matEnd A) ^ k) v ∈ W := by
        have heq : q.coeff k • ((matEnd A) ^ k) v =
            -(∑ i ∈ Finset.range k, q.coeff i • ((matEnd A) ^ i) v) :=
          eq_neg_of_add_eq_zero_right hqv
        rw [heq]
        exact Submodule.neg_mem W htail
      have hinv_sm := Submodule.smul_mem W (q.coeff k)⁻¹ hneg
      rwa [smul_smul, inv_mul_cancel₀ hlead, one_smul] at hinv_sm
    have hinv : ∀ w ∈ W, matEnd A w ∈ W := by
      intro w hw
      refine Submodule.span_induction (p := fun z _ => matEnd A z ∈ W) ?_ (by simp) ?_ ?_ hw
      · rintro _ ⟨i, rfl⟩
        have hstep : matEnd A (gen i) = ((matEnd A) ^ (i.val + 1)) v := by
          dsimp only [gen]; rw [pow_succ', Module.End.mul_apply]
        rw [hstep]
        by_cases hlt : i.val + 1 < k
        · exact Submodule.subset_span ⟨⟨i.val + 1, hlt⟩, rfl⟩
        · have heq : i.val + 1 = k := by omega
          rwa [heq]
      · intro a b _ _ ha hb
        rw [map_add]; exact Submodule.add_mem W ha hb
      · intro c a _ ha
        rw [map_smul]; exact Submodule.smul_mem W c ha
    exact no_proper_nonzero_invariant_subspace A hobs W hW0 hWtop hinv

theorem universal_observability_implies_charpoly_irreducible
    (hd : 0 < d) (A : Matrix (Fin d) (Fin d) K)
    (hobs : UniversallyObservable A) :
    Irreducible A.charpoly := by
  have hmon : A.charpoly.Monic := Matrix.charpoly_monic A
  have hdeg : A.charpoly.natDegree = d := by
    rw [Matrix.charpoly_natDegree_eq_dim]; simp
  have hne0 : A.charpoly ≠ 0 := hmon.ne_zero
  rw [irreducible_iff]
  refine ⟨?_, ?_⟩
  · intro hu
    have hd0 : A.charpoly.natDegree = 0 := Polynomial.natDegree_eq_zero_of_isUnit hu
    omega
  · intro f g hfg
    by_contra hneither
    push Not at hneither
    have hf0 : f ≠ 0 := fun h => hne0 (by simp [hfg, h])
    have hg0 : g ≠ 0 := fun h => hne0 (by simp [hfg, h])
    have hfd_pos : 0 < f.natDegree := by
      by_contra h0
      have hfeq : f.natDegree = 0 := by omega
      have hfu : IsUnit f := by
        rw [Polynomial.eq_C_of_natDegree_eq_zero hfeq]
        have hc : f.coeff 0 ≠ 0 := fun hc =>
          hf0 (by rw [Polynomial.eq_C_of_natDegree_eq_zero hfeq, hc, map_zero])
        exact isUnit_C.mpr (isUnit_iff_ne_zero.mpr hc)
      exact hneither.1 hfu
    have hgd_pos : 0 < g.natDegree := by
      by_contra h0
      have hgeq : g.natDegree = 0 := by omega
      have hgu : IsUnit g := by
        rw [Polynomial.eq_C_of_natDegree_eq_zero hgeq]
        have hc : g.coeff 0 ≠ 0 := fun hc =>
          hg0 (by rw [Polynomial.eq_C_of_natDegree_eq_zero hgeq, hc, map_zero])
        exact isUnit_C.mpr (isUnit_iff_ne_zero.mpr hc)
      exact hneither.2 hgu
    have hsum_deg : f.natDegree + g.natDegree = d := by
      rw [← Polynomial.natDegree_mul hf0 hg0, ← hfg, hdeg]
    have hfd_lt : f.natDegree < d := by omega
    have hgd_lt : g.natDegree < d := by omega
    let v : Fin d → K := Pi.single ⟨0, hd⟩ (1 : K)
    have hv : v ≠ 0 := by
      intro h0
      have h1 : v ⟨0, hd⟩ = (1 : K) := by simp [v]
      rw [h0] at h1
      exact one_ne_zero h1.symm
    have hw : aeval (matEnd A) g v ≠ 0 :=
      aeval_apply_ne_zero_of_natDegree_lt A hobs g hg0 hgd_lt v hv
    have hfw : aeval (matEnd A) f (aeval (matEnd A) g v) ≠ 0 :=
      aeval_apply_ne_zero_of_natDegree_lt A hobs f hf0 hfd_lt _ hw
    have hch : aeval (matEnd A) A.charpoly = 0 := by
      rw [aeval_matEnd_eq, Matrix.aeval_self_charpoly A]
      ext; simp
    have hzero : aeval (matEnd A) f (aeval (matEnd A) g v) = 0 := by
      have hmul : aeval (matEnd A) (f * g) v =
          aeval (matEnd A) f (aeval (matEnd A) g v) := by
        rw [map_mul, Module.End.mul_apply]
      rw [← hmul, ← hfg, hch]
      rfl
    exact hfw hzero

/-- Integer-representative symbol encoding `ι(a) = (rep a).val / (p - 1) ∈ [0, 1]`. -/
def repSymbol {p : ℕ} (rep : K ≃ Fin p) (a : K) : ℝ :=
  ((rep a).val : ℝ) / ((p : ℝ) - 1)

omit [Field K] in
theorem repSymbol_mem_Icc {p : ℕ} (hp : 2 ≤ p) (rep : K ≃ Fin p) (a : K) :
    repSymbol rep a ∈ Set.Icc (0 : ℝ) 1 := by
  have hden : (0 : ℝ) < (p : ℝ) - 1 := by
    have : (2 : ℝ) ≤ (p : ℝ) := by exact_mod_cast hp
    linarith
  have hle : ((rep a).val : ℝ) ≤ (p : ℝ) - 1 := by
    have h1 : (rep a).val + 1 ≤ p := (rep a).isLt
    have h2 : ((rep a).val : ℝ) + 1 ≤ (p : ℝ) := by exact_mod_cast h1
    linarith
  exact ⟨div_nonneg (Nat.cast_nonneg _) hden.le, (div_le_one hden).mpr hle⟩

omit [Field K] in
theorem repSymbol_sep {p : ℕ} (hp : 2 ≤ p) (rep : K ≃ Fin p) {a b : K} (hab : a ≠ b) :
    1 / ((p : ℝ) - 1) ≤ |repSymbol rep a - repSymbol rep b| := by
  have hden : (0 : ℝ) < (p : ℝ) - 1 := by
    have : (2 : ℝ) ≤ (p : ℝ) := by exact_mod_cast hp
    linarith
  have hne : (rep a).val ≠ (rep b).val := fun h => hab (rep.injective (Fin.ext h))
  have h1 : (1 : ℝ) ≤ |((rep a).val : ℝ) - ((rep b).val : ℝ)| := by
    rcases Nat.lt_or_gt_of_ne hne with hlt | hgt
    · have h2 : ((rep a).val : ℝ) + 1 ≤ ((rep b).val : ℝ) := by exact_mod_cast hlt
      rw [abs_of_neg (by linarith)]; linarith
    · have h2 : ((rep b).val : ℝ) + 1 ≤ ((rep a).val : ℝ) := by exact_mod_cast hgt
      rw [abs_of_pos (by linarith)]; linarith
  unfold repSymbol
  rw [← sub_div, abs_div, abs_of_pos hden]
  exact div_le_div_of_nonneg_right h1 hden.le

/-- Complete theorem `thm:basecore-irreducible-observation`:
forward injectivity + explicit max-norm distance `≥ 1/(p-1)` via `dist_le_pi_dist` +
response-preserving quotient injectivity + full converse to `Irreducible A.charpoly`. -/
theorem thm_basecore_irreducible_observation
    {p : ℕ} (hp : 2 ≤ p) (hd : 2 ≤ d) (rep : K ≃ Fin p)
    (A : Matrix (Fin d) (Fin d) K) :
    (Irreducible (minpoly K (matEnd A)) →
      (minpoly K (matEnd A)).natDegree = d →
      (∀ ell : (Fin d → K) →ₗ[K] K, ell ≠ 0 →
        let obs : (Fin d → K) → Fin d → K := fun x i => ell (((matEnd A) ^ (i : ℕ)) x)
        let enc : (Fin d → K) → Fin d → ℝ := fun x i => repSymbol rep (obs x i)
        Function.Injective obs ∧
        (∀ x y, x ≠ y → 1 / ((p : ℝ) - 1) ≤ dist (enc x) (enc y)) ∧
        (∀ {Q : Type*} (q : (Fin d → K) → Q) (desc : Q → Fin d → K),
          (∀ x, desc (q x) = obs x) → Function.Injective q))) ∧
    (UniversallyObservable A → Irreducible A.charpoly) := by
  refine ⟨?_, universal_observability_implies_charpoly_irreducible (by omega) A⟩
  intro hirr hdeg ell hell obs enc
  have hfin : (minpoly K (matEnd A)).natDegree = Module.finrank K (Fin d → K) := by
    rw [hdeg, Module.finrank_fin_fun]
  have hinj_min := QICNLean.IrreducibleObservation.irreducible_observation_injective
    (matEnd A) ell hell hirr hfin
  have hinj : Function.Injective obs := by
    intro x y hxy
    apply hinj_min
    funext j
    have hcast := congrFun hxy (j.cast hdeg)
    simpa [obs] using hcast
  refine ⟨hinj, ?_, fun q desc hdesc =>
    QICNLean.HybridBoundary.faithful_quotient_injective q obs desc hinj hdesc⟩
  intro x y hxy
  have hne_obs : obs x ≠ obs y := fun h => hxy (hinj h)
  have hex : ∃ i : Fin d, obs x i ≠ obs y i := by
    by_contra hall
    push Not at hall
    exact hne_obs (funext hall)
  obtain ⟨i, hi⟩ := hex
  calc 1 / ((p : ℝ) - 1)
      ≤ |repSymbol rep (obs x i) - repSymbol rep (obs y i)| := repSymbol_sep hp rep hi
    _ = dist (enc x i) (enc y i) := (Real.dist_eq _ _).symm
    _ ≤ dist (enc x) (enc y) := dist_le_pi_dist (enc x) (enc y) i

end IrreducibleObservation

/-! ## Section 2: Target P0-A #8 (`paper1:lem-bridge-identity`) -/

section BridgeIdentity

/-- Reflexive-transitive closure representing finite chains of elementary perturbations. -/
inductive StepChain {H : Type*} (step : H → H → Prop) : H → H → Prop
  | refl (h : H) : StepChain step h h
  | tail {h₁ h₂ h₃ : H} : StepChain step h₁ h₂ → step h₂ h₃ → StepChain step h₁ h₃

/-- Connected operating channel with elementary finite-cost steps in comparison space `Z`. -/
structure ConnectedOperatingChannel (H Z : Type*) [EMetricSpace Z] where
  assign : H → Set Z
  step : H → H → Prop
  stepCost : H → H → ℝ≥0∞
  stepCost_lt_top : ∀ h₁ h₂, step h₁ h₂ → stepCost h₁ h₂ < ⊤
  inComponent : ∀ h₁ h₂, step h₁ h₂ → Metric.hausdorffEDist (assign h₁) (assign h₂) < ⊤
  connected : ∀ h₁ h₂, StepChain step h₁ h₂

/-- Sectorial resistance mass `M_Ω` over elementary channel perturbations. -/
def channelSectorMass {H Z : Type*} [EMetricSpace Z]
    (C : ConnectedOperatingChannel H Z) : ℝ≥0∞ :=
  ⨅ (h₁ : H) (h₂ : H) (_ : C.step h₁ h₂)
    (_ : 0 < Metric.hausdorffEDist (C.assign h₁) (C.assign h₂)),
    C.stepCost h₁ h₂ / Metric.hausdorffEDist (C.assign h₁) (C.assign h₂)

/-- CCR (`channelSectorMass C = ⊤`) forces every elementary finite-cost step to have zero
Hausdorff deformation. -/
theorem ccr_elementary_step_zero {H Z : Type*} [EMetricSpace Z]
    (C : ConnectedOperatingChannel H Z) (hccr : channelSectorMass C = ⊤)
    {h₁ h₂ : H} (hstep : C.step h₁ h₂) :
    Metric.hausdorffEDist (C.assign h₁) (C.assign h₂) = 0 := by
  by_contra hne
  have hpos : 0 < Metric.hausdorffEDist (C.assign h₁) (C.assign h₂) := pos_iff_ne_zero.mpr hne
  have hle : channelSectorMass C ≤
      C.stepCost h₁ h₂ / Metric.hausdorffEDist (C.assign h₁) (C.assign h₂) :=
    iInf_le_of_le h₁ (iInf_le_of_le h₂ (iInf_le_of_le hstep (iInf_le _ hpos)))
  have hlt : C.stepCost h₁ h₂ / Metric.hausdorffEDist (C.assign h₁) (C.assign h₂) < ⊤ :=
    ENNReal.div_lt_top (C.stepCost_lt_top h₁ h₂ hstep).ne hpos.ne'
  rw [hccr] at hle
  exact lt_irrefl ⊤ (lt_of_le_of_lt hle hlt)

/-- Clause (1): Chain induction + triangle inequality derives uniqueness up to zero Hausdorff
deformation (and set equality for closed supports) from `channelSectorMass C = ⊤`. -/
theorem lem_bridge_identity_channel_unique {H Z : Type*} [EMetricSpace Z]
    (C : ConnectedOperatingChannel H Z) (hccr : channelSectorMass C = ⊤) (h₁ h₂ : H) :
    Metric.hausdorffEDist (C.assign h₁) (C.assign h₂) = 0 ∧
    (IsClosed (C.assign h₁) → IsClosed (C.assign h₂) → C.assign h₁ = C.assign h₂) := by
  have hchain : ∀ {a b : H}, StepChain C.step a b →
      Metric.hausdorffEDist (C.assign a) (C.assign b) = 0 := by
    intro a b hc
    induction hc with
    | refl => exact Metric.hausdorffEDist_self
    | @tail h₂ h₃ _ hstep ih =>
      have hstep0 := ccr_elementary_step_zero C hccr hstep
      have htri : Metric.hausdorffEDist (C.assign a) (C.assign h₃) ≤
          Metric.hausdorffEDist (C.assign a) (C.assign h₂) +
          Metric.hausdorffEDist (C.assign h₂) (C.assign h₃) :=
        Metric.hausdorffEDist_triangle
      exact le_antisymm (by rw [ih, hstep0, add_zero] at htri; exact htri) (bot_le)
  have h0 := hchain (C.connected h₁ h₂)
  refine ⟨h0, fun hc1 hc2 => ?_⟩
  have hcl := Metric.hausdorffEDist_zero_iff_closure_eq_closure.mp h0
  rwa [hc1.closure_eq, hc2.closure_eq] at hcl

/-- Clause (2a): Prefix reconstruction tail bound in `ℝ≥0∞` using `Metric.ediam`. -/
theorem lem_bridge_identity_prefix_reconstruction {w : Weights} {S : ℕ → Type*}
    [∀ n, EMetricSpace (S n)] (p : (n : ℕ) → S (n + 1) → S n)
    (x : Carrier w S) (_hx : x ∈ coherentCarrier p)
    (N : ℕ) (xN : Carrier w S) (_hxN : xN ∈ coherentCarrier p)
    (hagree : ∀ t ≤ N, xN.coord t = x.coord t) :
    edist xN x ≤
      ⨆ (t : ℕ) (_ : N < t), (w.value t : ℝ≥0∞) * Metric.ediam (Set.univ : Set (S t)) := by
  rw [edist_eq_rho]
  refine iSup_le fun t => ?_
  by_cases ht : t ≤ N
  · rw [hagree t ht, edist_self, mul_zero]; exact bot_le
  · have hlt : N < t := Nat.lt_of_not_ge ht
    refine le_trans ?_ (le_iSup₂ (f := fun (t : ℕ) (_ : N < t) =>
      (w.value t : ℝ≥0∞) * Metric.ediam (Set.univ : Set (S t))) t hlt)
    exact mul_le_mul_right (Metric.edist_le_ediam_of_mem (Set.mem_univ _) (Set.mem_univ _)) _

/-- Clause (2b): Vanishing weighted diameter tail forces prefix completions to converge. -/
theorem lem_bridge_identity_prefix_tendsto {w : Weights} {S : ℕ → Type*}
    [∀ n, EMetricSpace (S n)] (p : (n : ℕ) → S (n + 1) → S n)
    (htail : Tendsto (fun t => (w.value t : ℝ≥0∞) * Metric.ediam (Set.univ : Set (S t)))
      atTop (𝓝 0))
    (x : Carrier w S) (hx : x ∈ coherentCarrier p)
    (xSeq : ℕ → Carrier w S) (hxSeq : ∀ N, xSeq N ∈ coherentCarrier p)
    (hagree : ∀ N, ∀ t ≤ N, (xSeq N).coord t = x.coord t) :
    Tendsto xSeq atTop (𝓝 x) := by
  rw [EMetric.tendsto_atTop]
  intro ε hε
  obtain ⟨δ, hδ0, hδε⟩ := exists_between hε
  have hev := htail.eventually (gt_mem_nhds hδ0)
  obtain ⟨N₀, hN₀⟩ := Filter.eventually_atTop.mp hev
  refine ⟨N₀, fun N hN => ?_⟩
  have h1 := lem_bridge_identity_prefix_reconstruction p x hx N (xSeq N) (hxSeq N) (hagree N)
  have h2 : (⨆ (t : ℕ) (_ : N < t),
      (w.value t : ℝ≥0∞) * Metric.ediam (Set.univ : Set (S t))) ≤ δ := by
    refine iSup₂_le fun t ht => ?_
    exact (hN₀ t (by omega)).le
  exact (h1.trans h2).trans_lt hδε

/-- Clause (3a): Additional contraction yields a unique attracting fixed point; membership in the
same connected CCR channel `C` identifies that fixed candidate with the channel assignment. -/
theorem lem_bridge_identity_contraction_attraction
    {H IdObj Z : Type*} [MetricSpace IdObj] [CompleteSpace IdObj] [Nonempty IdObj]
    [EMetricSpace Z] (C : ConnectedOperatingChannel H Z) (hccr : channelSectorMass C = ⊤)
    (T : IdObj → IdObj) {q : NNReal} (hT : ContractingWith q T) :
    (∃! aStar : IdObj, T aStar = aStar ∧
      ∀ a₀ : IdObj, Tendsto (fun n : ℕ => T^[n] a₀) atTop (𝓝 aStar)) ∧
    (∀ (supp : IdObj → Set Z) (aStar : IdObj) (h₀ : H),
      T aStar = aStar →
      supp aStar = C.assign h₀ →
      ∀ h : H, Metric.hausdorffEDist (supp aStar) (C.assign h) = 0 ∧
        (IsClosed (supp aStar) → IsClosed (C.assign h) → supp aStar = C.assign h)) := by
  refine ⟨?_, ?_⟩
  · refine ⟨hT.fixedPoint T,
      ⟨hT.fixedPoint_isFixedPt, fun a₀ => hT.tendsto_iterate_fixedPoint a₀⟩, ?_⟩
    intro y ⟨hy, _⟩
    exact hT.fixedPoint_unique hy
  · intro supp aStar h₀ _ hmem h
    rw [hmem]
    exact lem_bridge_identity_channel_unique C hccr h₀ h

/-- Clause (3b) negative control: a contraction `T(x) = x / 2` on `ℝ` has unique attracting fixed
point `0`, while a disjoint CCR channel assigned `{1}` sits at Hausdorff distance `1 ≠ 0`,
confirming that membership in the same comparison channel is indispensable for identification. -/
theorem lem_bridge_identity_disjoint_channel_control :
    let T : ℝ → ℝ := fun x => x / 2
    let C : ConnectedOperatingChannel Unit ℝ :=
      { assign := fun _ => ({(1 : ℝ)} : Set ℝ)
        step := fun _ _ => True
        stepCost := fun _ _ => 0
        stepCost_lt_top := fun _ _ _ => ENNReal.zero_lt_top
        inComponent := fun _ _ _ => by rw [Metric.hausdorffEDist_self]; exact ENNReal.zero_lt_top
        connected := fun a b => by cases a; cases b; exact StepChain.refl () }
    ContractingWith (1 / 2 : NNReal) T ∧
    T 0 = 0 ∧
    channelSectorMass C = ⊤ ∧
    Metric.hausdorffEDist ({(0 : ℝ)} : Set ℝ) (C.assign ()) = 1 ∧
    Metric.hausdorffEDist ({(0 : ℝ)} : Set ℝ) (C.assign ()) ≠ 0 := by
  intro T C
  have hcontr : ContractingWith (1 / 2 : NNReal) T := by
    refine ⟨by norm_num, LipschitzWith.of_dist_le_mul fun x y => ?_⟩
    simp only [T, Real.dist_eq, NNReal.coe_div, NNReal.coe_one, NNReal.coe_ofNat]
    rw [← sub_div, abs_div, abs_of_pos (by norm_num : (0 : ℝ) < 2)]
    linarith
  have hccr : channelSectorMass C = ⊤ := by
    unfold channelSectorMass
    refine eq_top_iff.mpr
      (le_iInf fun a => le_iInf fun b => le_iInf fun _ => le_iInf fun hpos => ?_)
    have h0 : Metric.hausdorffEDist (C.assign a) (C.assign b) = 0 := by
      cases a; cases b; exact Metric.hausdorffEDist_self
    rw [h0] at hpos
    exact absurd hpos (lt_irrefl 0)
  have hhd : Metric.hausdorffEDist ({(0 : ℝ)} : Set ℝ) (C.assign ()) = 1 := by
    change Metric.hausdorffEDist ({(0 : ℝ)} : Set ℝ) ({(1 : ℝ)} : Set ℝ) = 1
    rw [Metric.hausdorffEDist_singleton]
    simp [edist_dist, Real.dist_eq]
  refine ⟨hcontr, by norm_num [T], hccr, hhd, by rw [hhd]; exact one_ne_zero⟩

end BridgeIdentity

end
end QICNLean.P0A.FoundationsAndBridge
