import QICNLean.QICNP0B3WedgeMetricSectorAndResistanceFamily
import QICNLean.QICNEpistemicAtomicity
import QICNLean.QICNEpistemicWedgeStability
import QICNLean.QICNBridgeTowerSixPredicates
import QICNLean.QICNM5ExactMatchBridge
import Mathlib.Topology.MetricSpace.HausdorffDistance
import Mathlib.Analysis.SpecialFunctions.Log.Basic
import Mathlib.MeasureTheory.Integral.Bochner.Basic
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

# P0-C 2: Product Clamp Certificates, Cantor Obstruction, Wedge Controls & Info Isolation

Covers 6 P0-C targets (0 new Mathlib imports, 100% within the 94 cached project imports):
1. `paper1:proposition:prop-product-clamp-certificate` (max-metric clamp gap `d_0/2` + square `1`)
2. `paper1:lem-cantor-product-obstruction` (XOR flip `M_Ω = ∞`, parity `≃ₜ`, clamp failure)
3. `paper1:proposition:prop-wedge-cartesian-gap` (diameter-free `R/2` + exact `(Q/2)×(Q/2)` gap)
4. `paper1:theorem:thm-wedge-bilipschitz-gap` (`δ_W` gap + `δ_W/2` perturbation stability)
5. `paper1:proposition:prop-wedge-degenerate-controls` (isometric shift `T_n`, `F_n` and `G_n`)
6. `paper1:theorem:thm-info-isolation` (injectivity iff left-inverse on image + `I(P;X) = H(P)`)

external_support_certified=false, external_holdout_used=false, human_review_signed=false
-/

namespace QICNLean.P0C.AtomicityCantorWedgeAndInfo

open QICNLean.P0B.WedgeAndSectorResistance QICNLean.EpistemicAtomicity
open QICNLean.EpistemicWedgeStability QICNLean.BridgeTowerSixPredicates
open QICNLean.HilbertCompactSpectrum QICNLean.M5ExactMatchBridge
open MeasureTheory Set Filter Finset
open scoped Topology ENNReal BigOperators NNReal

noncomputable section
universe u v

/-! ## Section 1: Target `paper1:proposition:prop-product-clamp-certificate` -/

section ProductClampCertificate

/-- Exact extended Hausdorff distance in the maximum metric on `A × B` between `Set.univ`
and a clamped slice `Set.univ ×ˢ {b₀}` equals `⨆ b : B, edist b b₀`, and is at least
`Metric.ediam (Set.univ : Set B) / 2`. -/
theorem clamp_slice_hausdorffEDist_eq {A B : Type u} [EMetricSpace A] [EMetricSpace B]
    [Nonempty A] (b₀ : B) :
    Metric.hausdorffEDist (Set.univ : Set (A × B)) (Set.univ ×ˢ ({b₀} : Set B)) =
      ⨆ b : B, edist b b₀ ∧
    Metric.ediam (Set.univ : Set B) / 2 ≤
      Metric.hausdorffEDist (Set.univ : Set (A × B)) (Set.univ ×ˢ ({b₀} : Set B)) := by
  have hinf : ∀ p : A × B,
      Metric.infEDist p (Set.univ ×ˢ ({b₀} : Set B)) = edist p.2 b₀ := by
    intro p
    apply le_antisymm
    · refine (Metric.infEDist_le_edist_of_mem (x := p)
        (show (p.1, b₀) ∈ Set.univ ×ˢ ({b₀} : Set B) from ⟨trivial, rfl⟩)).trans ?_
      change max (edist p.1 p.1) (edist p.2 b₀) ≤ edist p.2 b₀
      rw [edist_self, max_eq_right zero_le]
    · rw [Metric.le_infEDist]
      rintro q ⟨_, hq⟩
      rw [Set.mem_singleton_iff] at hq
      subst hq
      exact le_max_right (edist p.1 q.1) (edist p.2 q.2)
  have hhd : Metric.hausdorffEDist (Set.univ : Set (A × B)) (Set.univ ×ˢ ({b₀} : Set B)) =
      ⨆ b : B, edist b b₀ := by
    rw [Metric.hausdorffEDist_def]
    have hR : (⨆ q ∈ (Set.univ ×ˢ ({b₀} : Set B) : Set (A × B)),
        Metric.infEDist q (Set.univ : Set (A × B))) = 0 := by
      apply le_antisymm _ bot_le
      refine iSup₂_le fun q _ => ?_
      exact (Metric.infEDist_le_edist_of_mem (Set.mem_univ q)).trans (by simp)
    have hL : (⨆ p ∈ (Set.univ : Set (A × B)),
        Metric.infEDist p (Set.univ ×ˢ ({b₀} : Set B))) = ⨆ b : B, edist b b₀ := by
      apply le_antisymm
      · refine iSup₂_le fun p _ => ?_
        rw [hinf p]
        exact le_iSup (fun b : B => edist b b₀) p.2
      · refine iSup_le fun b => ?_
        let a₀ : A := Classical.choice inferInstance
        have h1 := le_iSup₂
          (f := fun p (_ : p ∈ (Set.univ : Set (A × B))) =>
            Metric.infEDist p (Set.univ ×ˢ ({b₀} : Set B))) (a₀, b) trivial
        rwa [hinf (a₀, b)] at h1
    rw [hL, hR, max_eq_left zero_le]
  refine ⟨hhd, ?_⟩
  rw [hhd]
  have hdiam_le : Metric.ediam (Set.univ : Set B) ≤ 2 * ⨆ b : B, edist b b₀ := by
    refine Metric.ediam_le fun b₁ _ b₂ _ => ?_
    have htri : edist b₁ b₂ ≤ edist b₁ b₀ + edist b₂ b₀ := by
      rw [edist_comm b₂ b₀]; exact edist_triangle b₁ b₀ b₂
    have h1 : edist b₁ b₀ ≤ ⨆ b : B, edist b b₀ := le_iSup (fun b => edist b b₀) b₁
    have h2 : edist b₂ b₀ ≤ ⨆ b : B, edist b b₀ := le_iSup (fun b => edist b b₀) b₂
    calc edist b₁ b₂ ≤ edist b₁ b₀ + edist b₂ b₀ := htri
      _ ≤ (⨆ b : B, edist b b₀) + (⨆ b : B, edist b b₀) := add_le_add h1 h2
      _ = 2 * ⨆ b : B, edist b b₀ := by rw [two_mul]
  rw [ENNReal.div_le_iff_le_mul (Or.inl (by norm_num)) (Or.inl (by norm_num))]
  simpa [mul_comm] using hdiam_le

/-- Target `paper1:proposition:prop-product-clamp-certificate`: isometric product sector with
`diam(B) ≥ d₀ > 0` yields `δ_atom = d₀ / 2` for every factor clamp; if an admissible intervention
`δ : Ω` of cost `≤ K` realizes the clamp in sector `S`, then `δ` is a positive witness and
`sectorMass S ≤ K / ENNReal.ofReal (d₀ / 2)`. -/
theorem prop_product_clamp_certificate {I A B : Type u}
    [MetricSpace I] [MetricSpace A] [MetricSpace B] [Nonempty A] [CompactSpace B]
    (F : I ≃ A × B) (hFiso : ∀ x y : I, edist (F x) (F y) = edist x y)
    {d₀ : ℝ} (hd0 : 0 < d₀) (hBdiam : d₀ ≤ Metric.diam (Set.univ : Set B)) (b₀ : B) :
    ENNReal.ofReal (d₀ / 2) ≤
      Metric.hausdorffEDist (Set.univ : Set I) (F ⁻¹' (Set.univ ×ˢ ({b₀} : Set B))) ∧
    ∀ {Ω : Type v} (S : InterventionSector I Ω) (δ : Ω) (K : ℝ≥0∞),
      S.baseline = Set.univ →
      S.deformed δ = F ⁻¹' (Set.univ ×ˢ ({b₀} : Set B)) →
      S.cost δ ≤ K →
      isPositiveWitness S δ ∧ sectorMass S ≤ K / ENNReal.ofReal (d₀ / 2) := by
  have hbij := hausdorffEDist_biLipschitz F (c := 1) (C := 1) zero_lt_one le_rfl
    (fun x y => by simp [hFiso x y]) (fun x y => by simp [hFiso x y])
    (Set.univ : Set I) (F ⁻¹' (Set.univ ×ˢ ({b₀} : Set B)))
  have himg_univ : F '' (Set.univ : Set I) = Set.univ := Set.image_univ_of_surjective F.surjective
  have himg_pre : F '' (F ⁻¹' (Set.univ ×ˢ ({b₀} : Set B))) = Set.univ ×ˢ ({b₀} : Set B) :=
    Set.image_preimage_eq _ F.surjective
  rw [himg_univ, himg_pre, ENNReal.coe_one, one_mul] at hbij
  have hhd_eq : Metric.hausdorffEDist (Set.univ : Set I)
      (F ⁻¹' (Set.univ ×ˢ ({b₀} : Set B))) =
      Metric.hausdorffEDist (Set.univ : Set (A × B)) (Set.univ ×ˢ ({b₀} : Set B)) :=
    le_antisymm hbij.1 hbij.2
  have hediam_ge : ENNReal.ofReal d₀ ≤ Metric.ediam (Set.univ : Set B) := by
    have hfin : Metric.ediam (Set.univ : Set B) ≠ ∞ :=
      (isCompact_univ (X := B)).isBounded.ediam_ne_top
    have h1 := ENNReal.ofReal_le_ofReal hBdiam
    rwa [Metric.diam, ENNReal.ofReal_toReal hfin] at h1
  have hdiv : ENNReal.ofReal (d₀ / 2) ≤ Metric.ediam (Set.univ : Set B) / 2 := by
    rw [ENNReal.ofReal_div_of_pos (by norm_num : (0 : ℝ) < 2), ENNReal.ofReal_ofNat]
    exact ENNReal.div_le_div_right hediam_ge 2
  have hgap : ENNReal.ofReal (d₀ / 2) ≤
      Metric.hausdorffEDist (Set.univ : Set I) (F ⁻¹' (Set.univ ×ˢ ({b₀} : Set B))) := by
    rw [hhd_eq]
    exact hdiv.trans (clamp_slice_hausdorffEDist_eq (A := A) b₀).2
  refine ⟨hgap, fun S δ K hbase hdef hcost => ?_⟩
  have hdelta_ge : ENNReal.ofReal (d₀ / 2) ≤ deltaH S δ := by
    unfold deltaH; rw [hbase, hdef]; exact hgap
  have hpos_d0 : (0 : ℝ≥0∞) < ENNReal.ofReal (d₀ / 2) :=
    ENNReal.ofReal_pos.mpr (half_pos hd0)
  have hwit : isPositiveWitness S δ :=
    ⟨lt_of_lt_of_le hpos_d0 hdelta_ge, S.inComponent δ⟩
  refine ⟨hwit, ?_⟩
  have hle_ratio : sectorMass S ≤ S.cost δ / deltaH S δ :=
    iInf_le_of_le δ (iInf_le _ hwit)
  exact hle_ratio.trans (ENNReal.div_le_div hcost hdelta_ge)

/-- Sharp unit-square control (`paper1:prop-product-clamp-certificate`): on `[0, 1] × [0, 1]`
the coordinate clamp `(x, y) ↦ (x, 0)` of cost `1` attains `δ_atom = 1` and `M_Ω = 1 > 0`
despite `[0, 1]²` being a nontrivial product. -/
theorem unit_square_clamp_sharp :
    let U := Set.Icc (0 : ℝ) 1
    let b0 : U := ⟨0, le_rfl, zero_le_one⟩
    let clampSec : InterventionSector (U × U) Unit :=
      { baseline := Set.univ
        deformed := fun _ => Set.univ ×ˢ ({b0} : Set U)
        cost := fun _ => 1
        inComponent := fun _ => by
          rw [(clamp_slice_hausdorffEDist_eq (A := U) b0).1]
          refine lt_of_le_of_lt (iSup_le fun b => ?_) ENNReal.one_lt_top
          rw [edist_dist, ← ENNReal.ofReal_one]
          refine ENNReal.ofReal_le_ofReal ?_
          change |b.val - 0| ≤ 1
          rw [sub_zero, abs_of_nonneg b.property.1]
          exact b.property.2 }
    Metric.hausdorffEDist (Set.univ : Set (U × U)) (Set.univ ×ˢ ({b0} : Set U)) = 1 ∧
    sectorMass clampSec = 1 := by
  intro U b0 clampSec
  have hsup : (⨆ b : U, edist b b0) = 1 := by
    apply le_antisymm
    · refine iSup_le fun b => ?_
      rw [edist_dist, ← ENNReal.ofReal_one]
      refine ENNReal.ofReal_le_ofReal ?_
      change |b.val - 0| ≤ 1
      rw [sub_zero, abs_of_nonneg b.property.1]; exact b.property.2
    · let b1 : U := ⟨1, zero_le_one, le_rfl⟩
      have h1 : edist b1 b0 = 1 := by
        rw [edist_dist]; change ENNReal.ofReal |(1 : ℝ) - 0| = 1; simp
      exact h1 ▸ le_iSup (fun b : U => edist b b0) b1
  have hhd : Metric.hausdorffEDist (Set.univ : Set (U × U)) (Set.univ ×ˢ ({b0} : Set U)) = 1 :=
    (clamp_slice_hausdorffEDist_eq (A := U) b0).1.trans hsup
  refine ⟨hhd, ?_⟩
  have hwit : isPositiveWitness clampSec () := by
    unfold isPositiveWitness deltaH clampSec; dsimp only; rw [hhd]
    exact ⟨zero_lt_one, ENNReal.one_lt_top⟩
  apply le_antisymm
  · refine (iInf_le_of_le () (iInf_le _ hwit)).trans ?_
    unfold deltaH clampSec; dsimp only; rw [hhd, div_one]
  · refine le_iInf fun u => le_iInf fun _ => ?_
    cases u
    unfold deltaH clampSec; dsimp only; rw [hhd, div_one]

end ProductClampCertificate

/-! ## Section 2: Target `paper1:lem-cantor-product-obstruction` -/

section CantorProductObstruction

/-- Bitwise XOR flip on `Tape` (`T_c(b) = b ⊕ c`). -/
def cantorFlip (c b : Tape) : Tape := ⟨xorFlip c.bits b.bits⟩

/-- Declared Cantor flip cost `∑' j, 3^{-(j+1)} * c_j ≤ 1/2`. -/
def cantorFlipCost (c : Tape) : ℝ :=
  ∑' j : ℕ, if c.bits j then (1 / 3 : ℝ) ^ (j + 1) else 0

theorem cantorFlipCost_nonneg (c : Tape) : 0 ≤ cantorFlipCost c :=
  tsum_nonneg fun j => by split_ifs <;> positivity

theorem cantorFlipCost_le_half (c : Tape) : cantorFlipCost c ≤ 1 / 2 := by
  have hgeom : Summable fun j : ℕ => (1 / 3 : ℝ) ^ (j + 1) := by
    have heq : (fun j : ℕ => (1 / 3 : ℝ) ^ (j + 1)) = fun j => (1 / 3 : ℝ) * (1 / 3 : ℝ) ^ j := by
      funext j; rw [pow_succ']
    rw [heq]
    exact (summable_geometric_of_lt_one (by norm_num) (by norm_num)).mul_left _
  have hsumm : Summable fun j : ℕ => if c.bits j then (1 / 3 : ℝ) ^ (j + 1) else 0 :=
    Summable.of_nonneg_of_le (fun j => by split_ifs <;> positivity)
      (fun j => by split_ifs <;> first | exact le_rfl | positivity) hgeom
  have hle : cantorFlipCost c ≤ ∑' j : ℕ, (1 / 3 : ℝ) ^ (j + 1) :=
    hsumm.tsum_le_tsum (fun j => by split_ifs <;> first | exact le_rfl | positivity) hgeom
  have hsum_val : (∑' j : ℕ, (1 / 3 : ℝ) ^ (j + 1)) = 1 / 2 := by
    have heq : (fun j : ℕ => (1 / 3 : ℝ) ^ (j + 1)) = fun j => (1 / 3 : ℝ) * (1 / 3 : ℝ) ^ j := by
      funext j; rw [pow_succ']
    rw [heq, tsum_mul_left, tsum_geometric_of_lt_one (by norm_num) (by norm_num)]
    norm_num
  linarith

theorem cantorFlip_image_univ (c : Tape) : cantorFlip c '' Set.univ = Set.univ := by
  ext b
  simp only [Set.mem_image, Set.mem_univ, true_and, iff_true]
  refine ⟨cantorFlip c b, ?_⟩
  ext n
  exact congrFun (xor_flip_involution c.bits b.bits) n

/-- Full Cantor flip intervention sector (`baseline = Set.univ`, every `T_c` preserves it). -/
def cantorFlipSector : InterventionSector Tape Tape where
  baseline := Set.univ
  deformed c := cantorFlip c '' Set.univ
  cost c := ENNReal.ofReal (cantorFlipCost c)
  inComponent c := by
    rw [cantorFlip_image_univ c, Metric.hausdorffEDist_self]
    exact ENNReal.zero_lt_top

/-- Induced first-factor (1-based odd / 0-based even coordinate) Cantor flip sector obtained by
projecting each flip mask `c` through `paritySplit` onto the first factor and evaluating the
restricted full-tape cost on odd-position flips only. -/
def cantorOddFactorSector : InterventionSector Tape Tape where
  baseline := Set.univ
  deformed c := cantorFlip ⟨(paritySplit c.bits).1⟩ '' Set.univ
  cost c := ENNReal.ofReal (cantorFlipCost ⟨parityJoin ((paritySplit c.bits).1, fun _ => false)⟩)
  inComponent c := by
    rw [cantorFlip_image_univ _, Metric.hausdorffEDist_self]
    exact ENNReal.zero_lt_top

/-- Induced second-factor (1-based even / 0-based odd coordinate) Cantor flip sector obtained by
projecting each flip mask `c` through `paritySplit` onto the second factor and evaluating the
restricted full-tape cost on even-position flips only. -/
def cantorEvenFactorSector : InterventionSector Tape Tape where
  baseline := Set.univ
  deformed c := cantorFlip ⟨(paritySplit c.bits).2⟩ '' Set.univ
  cost c := ENNReal.ofReal (cantorFlipCost ⟨parityJoin (fun _ => false, (paritySplit c.bits).2)⟩)
  inComponent c := by
    rw [cantorFlip_image_univ _, Metric.hausdorffEDist_self]
    exact ENNReal.zero_lt_top

/-- Homeomorphism `B ≃ₜ B × B` via odd/even coordinate splitting (`paritySplit`/`parityJoin`). -/
def cantorParityHomeomorph : (ℕ → Bool) ≃ₜ (ℕ → Bool) × (ℕ → Bool) where
  toFun := paritySplit
  invFun := parityJoin
  left_inv := parity_join_split
  right_inv := parity_split_join
  continuous_toFun :=
    (continuous_pi fun n => continuous_apply (2 * n)).prodMk
      (continuous_pi fun n => continuous_apply (2 * n + 1))
  continuous_invFun := continuous_pi fun n => by
    unfold parityJoin
    split_ifs
    · exact (continuous_apply (n / 2)).comp continuous_fst
    · exact (continuous_apply (n / 2)).comp continuous_snd

/-- Target `paper1:lem-cantor-product-obstruction`: every flip costs `≤ 1/2` and preserves
the full support (`M_Ω = ∞`), `paritySplit` is a homeomorphism `B ≃ₜ B × B`, both induced
factor sectors (`cantorOddFactorSector`, `cantorEvenFactorSector`) have `M_Ω = ∞` with
flip costs `≤ 1/2`, and no admitted flip can realize a non-surjective factor clamp. -/
theorem lem_cantor_product_obstruction :
    (∀ c : Tape, cantorFlipCost c ≤ 1 / 2 ∧ cantorFlip c '' Set.univ = Set.univ) ∧
    sectorMass cantorFlipSector = ∞ ∧
    sectorMass cantorOddFactorSector = ∞ ∧
    sectorMass cantorEvenFactorSector = ∞ ∧
    (∀ c : Tape, cantorOddFactorSector.cost c ≤ ENNReal.ofReal (1 / 2) ∧
      cantorEvenFactorSector.cost c ≤ ENNReal.ofReal (1 / 2)) ∧
    Nonempty ((ℕ → Bool) ≃ₜ (ℕ → Bool) × (ℕ → Bool)) ∧
    (∀ b₀ : Tape, ∀ c : Tape,
      cantorFlip c '' Set.univ ≠
        (fun a : Tape => (⟨parityJoin (a.bits, b₀.bits)⟩ : Tape)) '' Set.univ) := by
  have hinf_of_univ : ∀ (S : InterventionSector Tape Tape),
      S.baseline = Set.univ → (∀ c : Tape, S.deformed c = Set.univ) → sectorMass S = ∞ := by
    intro S hbase hdef
    apply eq_top_iff.mpr
    refine le_iInf fun c => le_iInf fun hpos => ?_
    have h0 : deltaH S c = 0 := by
      unfold deltaH; rw [hbase, hdef c, Metric.hausdorffEDist_self]
    unfold isPositiveWitness at hpos; rw [h0] at hpos
    exact absurd hpos.1 (lt_irrefl 0)
  have hinf : sectorMass cantorFlipSector = ∞ :=
    hinf_of_univ cantorFlipSector rfl cantorFlip_image_univ
  have hinf_odd : sectorMass cantorOddFactorSector = ∞ :=
    hinf_of_univ cantorOddFactorSector rfl fun c => cantorFlip_image_univ _
  have hinf_even : sectorMass cantorEvenFactorSector = ∞ :=
    hinf_of_univ cantorEvenFactorSector rfl fun c => cantorFlip_image_univ _
  refine ⟨fun c => ⟨cantorFlipCost_le_half c, cantorFlip_image_univ c⟩,
    hinf, hinf_odd, hinf_even,
    fun c => ⟨ENNReal.ofReal_le_ofReal (cantorFlipCost_le_half _),
      ENNReal.ofReal_le_ofReal (cantorFlipCost_le_half _)⟩,
    ⟨cantorParityHomeomorph⟩, fun b₀ c heq => ?_⟩
  rw [cantorFlip_image_univ c] at heq
  let bad : Tape := ⟨parityJoin (b₀.bits, fun n => !(b₀.bits n))⟩
  have hmem : bad ∈ (Set.univ : Set Tape) := trivial
  rw [heq] at hmem
  rcases hmem with ⟨a, _, ha⟩
  have h1 := congrFun (congrArg Tape.bits ha) 1
  simp [bad, parityJoin] at h1

end CantorProductObstruction

/-! ## Section 3: Targets `prop-wedge-cartesian-gap`, `thm-wedge-bilipschitz-gap` & Controls -/

section WedgeSuitePaper1

/-- Half positive Hilbert cube `Q / 2 = {a ∈ ℓ² : 0 ≤ a_n ≤ boxRadius n / 2}`. -/
def halfPosCube : Set (L2Seq ℝ) :=
  {a | ∀ n : ℕ, a n ∈ Set.Icc (0 : ℝ) (boxRadius n / 2)}

private theorem coord_memLp_of_box {a : ℕ → ℝ} (ha : ∀ n, |a n| ≤ boxRadius n) :
    MemLp a 2 countμ := by
  let z : Hilb2 := mkHilbBox (fun n => (a n, 0)) (fun n => ⟨ha n, by simp [(boxRadius_pos n).le]⟩)
  refine (Lp.memLp z).mono (aesm_count a) (Eventually.of_forall fun n => ?_)
  have hz : z n = mkPairR (a n) 0 := mkHilbBox_apply _ _ n
  rw [hz, Real.norm_eq_abs, ← Real.sqrt_sq_eq_abs]
  have hsq : (a n) ^ 2 = ‖mkPairR (a n) 0‖ ^ 2 := by
    rw [pairR_norm_sq, mkPairR_zero, mkPairR_one]; ring
  rw [hsq, Real.sqrt_sq (norm_nonneg _)]

private theorem norm_le_half_R_of_halfPosCube {a : L2Seq ℝ} (ha : a ∈ halfPosCube) :
    ‖a‖ ≤ (1 / Real.sqrt 3) / 2 := by
  have hnn : 0 ≤ (1 / Real.sqrt 3) / 2 := by positivity
  suffices hsq : ‖a‖ ^ 2 ≤ ((1 / Real.sqrt 3) / 2) ^ 2 by
    nlinarith [norm_nonneg a]
  rw [(norm_sq_eq_tsum a).2]
  have hsa : Summable fun n : ℕ => ‖a n‖ ^ 2 := (norm_sq_eq_tsum a).1
  have hdom : Summable fun n : ℕ => (boxRadius n / 2) ^ 2 := by
    have heq : (fun n : ℕ => (boxRadius n / 2) ^ 2) = fun n => (1 / 4 : ℝ) * (boxRadius n) ^ 2 := by
      funext n; ring
    rw [heq]
    have hs : Summable fun n : ℕ => (boxRadius n) ^ 2 := by
      have h1 : (fun n : ℕ => (boxRadius n) ^ 2) = fun n => (1 / 4 : ℝ) * (1 / 4 : ℝ) ^ n := by
        funext n
        unfold boxRadius
        rw [← pow_mul, Nat.mul_comm, pow_mul, pow_succ']
        norm_num
      rw [h1]
      exact (summable_geometric_of_lt_one (by norm_num) (by norm_num)).mul_left _
    exact hs.mul_left _
  have hle : (∑' n : ℕ, ‖a n‖ ^ 2) ≤ ∑' n : ℕ, (boxRadius n / 2) ^ 2 :=
    hsa.tsum_le_tsum (fun n => by
      rw [Real.norm_eq_abs, sq_abs]
      exact pow_le_pow_left₀ (ha n).1 (ha n).2 2) hdom
  have hval : (∑' n : ℕ, (boxRadius n / 2) ^ 2) = ((1 / Real.sqrt 3) / 2) ^ 2 := by
    have heq : (fun n : ℕ => (boxRadius n / 2) ^ 2) = fun n => (1 / 4 : ℝ) * (boxRadius n) ^ 2 := by
      funext n; ring
    rw [heq, tsum_mul_left, boxRadius_sq_tsum, div_pow, div_pow, one_pow,
      Real.sq_sqrt (by norm_num : (0 : ℝ) ≤ 3)]
    ring
  linarith

private theorem hilbPair_mem_cartesianProd {A B : Set (L2Seq ℝ)} {a b : L2Seq ℝ}
    (ha : a ∈ A) (hb : b ∈ B) :
    ∃ z ∈ cartesianHilbProd A B, ∀ n, z n 0 = a n ∧ z n 1 = b n := by
  have hmem : MemLp (fun n => mkPairR (a n) (b n)) 2 countμ := by
    refine ((Lp.memLp a).norm.add (Lp.memLp b).norm).mono' (aesm_count _) ?_
    filter_upwards with n
    rw [Pi.add_apply, Real.norm_eq_abs, Real.norm_eq_abs]
    have he := pairR_norm_sq (mkPairR (a n) (b n))
    rw [mkPairR_zero, mkPairR_one] at he
    nlinarith [sq_abs (a n), sq_abs (b n), abs_nonneg (a n), abs_nonneg (b n),
      mul_nonneg (abs_nonneg (a n)) (abs_nonneg (b n)), norm_nonneg (mkPairR (a n) (b n))]
  refine ⟨hmem.toLp _, ⟨a, ha, b, hb, fun n => ?_⟩, fun n => ?_⟩
  · have happ := (ae_count_eq_iff.mp hmem.coeFn_toLp) n; rw [happ]; exact ⟨rfl, rfl⟩
  · have happ := (ae_count_eq_iff.mp hmem.coeFn_toLp) n; rw [happ]; exact ⟨rfl, rfl⟩

/-- Diameter-free Cartesian corner gap (`paper1:prop-wedge-cartesian-gap`): for ANY nonempty
bounded `A, B ⊂ ℓ²` (without any lower diameter bound!), `d_H(W, A × B) ≥ R / 2`. -/
theorem wedge_cartesian_gap_no_diam {A B : Set (L2Seq ℝ)}
    (hA_bd : Bornology.IsBounded A) (hB_bd : Bornology.IsBounded B)
    (hA_ne : A.Nonempty) (hB_ne : B.Nonempty) :
    (1 / Real.sqrt 3) / 2 ≤ Metric.hausdorffDist hilbertWedge (cartesianHilbProd A B) := by
  have hpair_mk : ∀ a ∈ A, ∀ b ∈ B,
      ∃ z ∈ cartesianHilbProd A B, ∀ n, z n 0 = a n ∧ z n 1 = b n :=
    fun _ ha _ hb => hilbPair_mem_cartesianProd ha hb
  have hP_ne : (cartesianHilbProd A B).Nonempty := by
    obtain ⟨a, ha⟩ := hA_ne; obtain ⟨b, hb⟩ := hB_ne
    obtain ⟨z, hz, _⟩ := hpair_mk a ha b hb; exact ⟨z, hz⟩
  have hH_ne_top : Metric.hausdorffEDist hilbertWedge (cartesianHilbProd A B) ≠ ∞ := by
    obtain ⟨MA, hMA⟩ := hA_bd.subset_closedBall (0 : L2Seq ℝ)
    obtain ⟨MB, hMB⟩ := hB_bd.subset_closedBall (0 : L2Seq ℝ)
    have hP_bd : Bornology.IsBounded (cartesianHilbProd A B) := by
      rw [Metric.isBounded_iff_subset_closedBall (0 : Hilb2)]
      refine ⟨max MA 0 + max MB 0, ?_⟩
      rintro z ⟨a, ha, b, hb, hab⟩
      rw [Metric.mem_closedBall, dist_zero_right]
      have ha_le : ‖a‖ ≤ max MA 0 :=
        le_trans (by simpa [Metric.mem_closedBall] using hMA ha) (le_max_left _ _)
      have hb_le : ‖b‖ ≤ max MB 0 :=
        le_trans (by simpa [Metric.mem_closedBall] using hMB hb) (le_max_left _ _)
      have hsq : ‖z‖ ^ 2 = ‖a‖ ^ 2 + ‖b‖ ^ 2 := by
        rw [(norm_sq_eq_tsum z).2, (norm_sq_eq_tsum a).2, (norm_sq_eq_tsum b).2]
        rw [← (norm_sq_eq_tsum a).1.tsum_add (norm_sq_eq_tsum b).1]
        congr 1; funext n
        rw [pairR_norm_sq, (hab n).1, (hab n).2, Real.norm_eq_abs, Real.norm_eq_abs,
          sq_abs, sq_abs]
      nlinarith [norm_nonneg z, norm_nonneg a, norm_nonneg b,
        le_max_right MA 0, le_max_right MB 0]
    exact Metric.hausdorffEDist_ne_top_of_nonempty_of_bounded
      ⟨0, hilbertWedge_zero_mem⟩ hP_ne hilbertWedge_isCompact.isBounded hP_bd
  have hcorner : ∀ (z : Hilb2) (a b : L2Seq ℝ),
      (∀ n, z n 0 = a n ∧ z n 1 = b n) → ∀ w ∈ hilbertWedge, min ‖a‖ ‖b‖ ≤ dist z w := by
    intro z a b hab w hw
    rw [dist_eq_norm]
    suffices hsq : (min ‖a‖ ‖b‖) ^ 2 ≤ ‖z - w‖ ^ 2 by
      nlinarith [le_min (norm_nonneg a) (norm_nonneg b), norm_nonneg (z - w)]
    rw [(norm_sq_eq_tsum (z - w)).2]
    rcases hw with hw0 | hw1
    · have hle : ‖b‖ ^ 2 ≤ ∑' n, ‖(z - w) n‖ ^ 2 := by
        rw [(norm_sq_eq_tsum b).2]
        refine (norm_sq_eq_tsum b).1.tsum_le_tsum (fun n => ?_) (norm_sq_eq_tsum (z - w)).1
        have hsub : (z - w) n = z n - w n := (ae_count_eq_iff.mp (Lp.coeFn_sub z w)) n
        rw [hsub, pairR_norm_sq, Real.norm_eq_abs, sq_abs]
        have h1 : (z n - w n) 1 = b n := by simp [(hab n).2, show w n 1 = 0 from (hw0 n).2]
        rw [h1]; linarith [sq_nonneg ((z n - w n) 0)]
      exact (pow_le_pow_left₀ (le_min (norm_nonneg a) (norm_nonneg b))
        (min_le_right _ _) 2).trans hle
    · have hle : ‖a‖ ^ 2 ≤ ∑' n, ‖(z - w) n‖ ^ 2 := by
        rw [(norm_sq_eq_tsum a).2]
        refine (norm_sq_eq_tsum a).1.tsum_le_tsum (fun n => ?_) (norm_sq_eq_tsum (z - w)).1
        have hsub : (z - w) n = z n - w n := (ae_count_eq_iff.mp (Lp.coeFn_sub z w)) n
        rw [hsub, pairR_norm_sq, Real.norm_eq_abs, sq_abs]
        have h0 : (z n - w n) 0 = a n := by simp [(hab n).1, show w n 0 = 0 from (hw1 n).2]
        rw [h0]; linarith [sq_nonneg ((z n - w n) 1)]
      exact (pow_le_pow_left₀ (le_min (norm_nonneg a) (norm_nonneg b))
        (min_le_left _ _) 2).trans hle
  by_contra hlt; push Not at hlt
  set h := Metric.hausdorffDist hilbertWedge (cartesianHilbProd A B)
  obtain ⟨h', hh_lt, hh'_lt⟩ := exists_between hlt
  have happrox : ∀ w ∈ hilbertWedge, ∃ z ∈ cartesianHilbProd A B, dist w z < h' := fun w hw =>
    (Metric.infDist_lt_iff hP_ne).mp
      (lt_of_le_of_lt (Metric.infDist_le_hausdorffDist_of_mem hw hH_ne_top) hh_lt)
  obtain ⟨z1, ⟨a1, ha1, _, _, hab1⟩, hz1⟩ := happrox (armTip 0) (Or.inl (armTip_mem 0))
  obtain ⟨z2, ⟨_, _, b2, hb2, hab2⟩, hz2⟩ := happrox (armTip 1) (Or.inr (armTip_mem 1))
  have ha1_ge : 1 / Real.sqrt 3 - h' ≤ ‖a1‖ := by
    have hproj_le : ‖armTip 0‖ - ‖a1‖ ≤ ‖armTip 0 - z1‖ := by
      have h1 : ∀ n, (armTip 0 n 0 - a1 n) ^ 2 ≤ ‖(armTip 0 - z1) n‖ ^ 2 := fun n => by
        have hs := (ae_count_eq_iff.mp (Lp.coeFn_sub (armTip 0) z1)) n
        rw [hs, Pi.sub_apply, pairR_norm_sq]
        have hc : (armTip 0 n - z1 n) 0 = armTip 0 n 0 - a1 n := by simp [(hab1 n).1]
        rw [hc]; linarith [sq_nonneg ((armTip 0 n - z1 n) 1)]
      have hprod_sum : Summable fun n => armTip 0 n 0 * a1 n := by
        refine Summable.of_norm_bounded
          ((norm_sq_eq_tsum (armTip 0)).1.add (norm_sq_eq_tsum a1).1) fun n => ?_
        rw [Real.norm_eq_abs, abs_mul, Real.norm_eq_abs, sq_abs]
        have h0le : (armTip 0 n 0) ^ 2 ≤ ‖armTip 0 n‖ ^ 2 := by
          rw [pairR_norm_sq]; linarith [sq_nonneg (armTip 0 n 1)]
        nlinarith [sq_nonneg (|armTip 0 n 0| - |a1 n|), sq_abs (armTip 0 n 0), sq_abs (a1 n)]
      have hle_sum : (∑' n, (armTip 0 n 0 - a1 n) ^ 2) ≤ ‖armTip 0 - z1‖ ^ 2 := by
        rw [(norm_sq_eq_tsum (armTip 0 - z1)).2]
        exact (Summable.of_nonneg_of_le (fun _ => sq_nonneg _) h1
          (norm_sq_eq_tsum (armTip 0 - z1)).1).tsum_le_tsum h1 (norm_sq_eq_tsum (armTip 0 - z1)).1
      have hexp : (fun n => (armTip 0 n 0 - a1 n) ^ 2) =
          fun n => ‖armTip 0 n‖ ^ 2 - 2 * (armTip 0 n 0 * a1 n) + ‖a1 n‖ ^ 2 := by
        funext n
        have h0z : armTip 0 n 1 = 0 := (armTip_mem 0 n).2
        rw [pairR_norm_sq, h0z, Real.norm_eq_abs, sq_abs]; ring
      rw [hexp, ((norm_sq_eq_tsum (armTip 0)).1.sub (hprod_sum.mul_left 2)).tsum_add
        (norm_sq_eq_tsum a1).1, (norm_sq_eq_tsum (armTip 0)).1.tsum_sub (hprod_sum.mul_left 2),
        tsum_mul_left, ← (norm_sq_eq_tsum (armTip 0)).2, ← (norm_sq_eq_tsum a1).2] at hle_sum
      have hcs_tsum : (∑' n, armTip 0 n 0 * a1 n) ≤ ‖armTip 0‖ * ‖a1‖ := by
        by_cases ha0 : ‖a1‖ = 0
        · have ha_eq : a1 = 0 := norm_eq_zero.mp ha0
          have hz : ∀ n, a1 n = 0 := fun n => by
            rw [ha_eq]; exact (ae_count_eq_iff.mp (Lp.coeFn_zero ℝ 2 countμ)) n
          simp [hz, ha0]
        · have ha_pos : 0 < ‖a1‖ := lt_of_le_of_ne (norm_nonneg a1) (Ne.symm ha0)
          have ht_pos : 0 < ‖armTip 0‖ := by rw [armTip_norm_eq]; positivity
          let s := ‖a1‖ / ‖armTip 0‖
          have hnn_sum : 0 ≤ ∑' n, (s * armTip 0 n 0 - a1 n) ^ 2 :=
            tsum_nonneg fun _ => sq_nonneg _
          have hexp2 : (fun n => (s * armTip 0 n 0 - a1 n) ^ 2) =
              fun n =>
                s ^ 2 * ‖armTip 0 n‖ ^ 2 - 2 * s * (armTip 0 n 0 * a1 n) + ‖a1 n‖ ^ 2 := by
            funext n
            have h0z : armTip 0 n 1 = 0 := (armTip_mem 0 n).2
            rw [pairR_norm_sq, h0z, Real.norm_eq_abs, sq_abs]; ring
          rw [hexp2, (((norm_sq_eq_tsum (armTip 0)).1.mul_left (s ^ 2)).sub
            (hprod_sum.mul_left (2 * s))).tsum_add (norm_sq_eq_tsum a1).1,
            ((norm_sq_eq_tsum (armTip 0)).1.mul_left (s ^ 2)).tsum_sub
            (hprod_sum.mul_left (2 * s)), tsum_mul_left, tsum_mul_left,
            ← (norm_sq_eq_tsum (armTip 0)).2, ← (norm_sq_eq_tsum a1).2] at hnn_sum
          have hs_id : s ^ 2 * ‖armTip 0‖ ^ 2 = ‖a1‖ ^ 2 := by
            dsimp only [s]; field_simp [ht_pos.ne']
          rw [hs_id] at hnn_sum
          have hs_pos : 0 < s := div_pos ha_pos ht_pos
          have hmul_le : 2 * s * (∑' n, armTip 0 n 0 * a1 n) ≤ 2 * ‖a1‖ ^ 2 := by linarith
          have hrhs : 2 * ‖a1‖ ^ 2 = 2 * s * (‖armTip 0‖ * ‖a1‖) := by
            dsimp only [s]; field_simp [ht_pos.ne']
          rw [hrhs] at hmul_le
          exact le_of_mul_le_mul_left hmul_le (by positivity : 0 < 2 * s)
      nlinarith [norm_nonneg (armTip 0 - z1)]
    rw [armTip_norm_eq 0] at hproj_le; rw [dist_eq_norm] at hz1; linarith
  have hb2_ge : 1 / Real.sqrt 3 - h' ≤ ‖b2‖ := by
    have hproj_le : ‖armTip 1‖ - ‖b2‖ ≤ ‖armTip 1 - z2‖ := by
      have h1 : ∀ n, (armTip 1 n 1 - b2 n) ^ 2 ≤ ‖(armTip 1 - z2) n‖ ^ 2 := fun n => by
        have hs := (ae_count_eq_iff.mp (Lp.coeFn_sub (armTip 1) z2)) n
        rw [hs, Pi.sub_apply, pairR_norm_sq]
        have hc : (armTip 1 n - z2 n) 1 = armTip 1 n 1 - b2 n := by simp [(hab2 n).2]
        rw [hc]; linarith [sq_nonneg ((armTip 1 n - z2 n) 0)]
      have hprod_sum : Summable fun n => armTip 1 n 1 * b2 n := by
        refine Summable.of_norm_bounded
          ((norm_sq_eq_tsum (armTip 1)).1.add (norm_sq_eq_tsum b2).1) fun n => ?_
        rw [Real.norm_eq_abs, abs_mul, Real.norm_eq_abs, sq_abs]
        have h1le : (armTip 1 n 1) ^ 2 ≤ ‖armTip 1 n‖ ^ 2 := by
          rw [pairR_norm_sq]; linarith [sq_nonneg (armTip 1 n 0)]
        nlinarith [sq_nonneg (|armTip 1 n 1| - |b2 n|), sq_abs (armTip 1 n 1), sq_abs (b2 n)]
      have hle_sum : (∑' n, (armTip 1 n 1 - b2 n) ^ 2) ≤ ‖armTip 1 - z2‖ ^ 2 := by
        rw [(norm_sq_eq_tsum (armTip 1 - z2)).2]
        exact (Summable.of_nonneg_of_le (fun _ => sq_nonneg _) h1
          (norm_sq_eq_tsum (armTip 1 - z2)).1).tsum_le_tsum h1 (norm_sq_eq_tsum (armTip 1 - z2)).1
      have hexp : (fun n => (armTip 1 n 1 - b2 n) ^ 2) =
          fun n => ‖armTip 1 n‖ ^ 2 - 2 * (armTip 1 n 1 * b2 n) + ‖b2 n‖ ^ 2 := by
        funext n
        have h0z : armTip 1 n 0 = 0 := (armTip_mem 1 n).2
        rw [pairR_norm_sq, h0z, Real.norm_eq_abs, sq_abs]; ring
      rw [hexp, ((norm_sq_eq_tsum (armTip 1)).1.sub (hprod_sum.mul_left 2)).tsum_add
        (norm_sq_eq_tsum b2).1, (norm_sq_eq_tsum (armTip 1)).1.tsum_sub (hprod_sum.mul_left 2),
        tsum_mul_left, ← (norm_sq_eq_tsum (armTip 1)).2, ← (norm_sq_eq_tsum b2).2] at hle_sum
      have hcs_tsum : (∑' n, armTip 1 n 1 * b2 n) ≤ ‖armTip 1‖ * ‖b2‖ := by
        by_cases hb0 : ‖b2‖ = 0
        · have hb_eq : b2 = 0 := norm_eq_zero.mp hb0
          have hz : ∀ n, b2 n = 0 := fun n => by
            rw [hb_eq]; exact (ae_count_eq_iff.mp (Lp.coeFn_zero ℝ 2 countμ)) n
          simp [hz, hb0]
        · have hb_pos : 0 < ‖b2‖ := lt_of_le_of_ne (norm_nonneg b2) (Ne.symm hb0)
          have ht_pos : 0 < ‖armTip 1‖ := by rw [armTip_norm_eq]; positivity
          let s := ‖b2‖ / ‖armTip 1‖
          have hnn_sum : 0 ≤ ∑' n, (s * armTip 1 n 1 - b2 n) ^ 2 :=
            tsum_nonneg fun _ => sq_nonneg _
          have hexp2 : (fun n => (s * armTip 1 n 1 - b2 n) ^ 2) =
              fun n => s ^ 2 * ‖armTip 1 n‖ ^ 2 - 2 * s * (armTip 1 n 1 * b2 n) + ‖b2 n‖ ^ 2 := by
            funext n
            have h0z : armTip 1 n 0 = 0 := (armTip_mem 1 n).2
            rw [pairR_norm_sq, h0z, Real.norm_eq_abs, sq_abs]; ring
          rw [hexp2, (((norm_sq_eq_tsum (armTip 1)).1.mul_left (s ^ 2)).sub
            (hprod_sum.mul_left (2 * s))).tsum_add (norm_sq_eq_tsum b2).1,
            ((norm_sq_eq_tsum (armTip 1)).1.mul_left (s ^ 2)).tsum_sub
            (hprod_sum.mul_left (2 * s)), tsum_mul_left, tsum_mul_left,
            ← (norm_sq_eq_tsum (armTip 1)).2, ← (norm_sq_eq_tsum b2).2] at hnn_sum
          have hs_id : s ^ 2 * ‖armTip 1‖ ^ 2 = ‖b2‖ ^ 2 := by
            dsimp only [s]; field_simp [ht_pos.ne']
          rw [hs_id] at hnn_sum
          have hs_pos : 0 < s := div_pos hb_pos ht_pos
          have hrhs : 2 * ‖b2‖ ^ 2 = 2 * s * (‖armTip 1‖ * ‖b2‖) := by
            dsimp only [s]; field_simp [ht_pos.ne']
          exact le_of_mul_le_mul_left (by linarith) (by positivity : 0 < 2 * s)
      nlinarith [norm_nonneg (armTip 1 - z2)]
    rw [armTip_norm_eq 1] at hproj_le; rw [dist_eq_norm] at hz2; linarith
  obtain ⟨zc, hzcP, hzcab⟩ := hpair_mk a1 ha1 b2 hb2
  have hinf_ge : 1 / Real.sqrt 3 - h' ≤ Metric.infDist zc hilbertWedge := by
    rw [Metric.le_infDist ⟨0, hilbertWedge_zero_mem⟩]
    intro w hw
    exact (le_min ha1_ge hb2_ge).trans (hcorner zc a1 b2 hzcab w hw)
  have hle_H : Metric.infDist zc hilbertWedge ≤ h := by
    dsimp only [h]; rw [Metric.hausdorffDist_comm]
    exact Metric.infDist_le_hausdorffDist_of_mem hzcP (by rwa [Metric.hausdorffEDist_comm])
  linarith

private theorem hilbertWedge_norm_le_R {w : Hilb2} (hw : w ∈ hilbertWedge) :
    ‖w‖ ≤ 1 / Real.sqrt 3 := by
  suffices hsq : ‖w‖ ^ 2 ≤ (1 / Real.sqrt 3) ^ 2 by
    nlinarith [norm_nonneg w, div_nonneg zero_le_one (Real.sqrt_nonneg 3)]
  rw [(norm_sq_eq_tsum w).2, div_pow, one_pow,
    Real.sq_sqrt (by norm_num : (0 : ℝ) ≤ 3), ← boxRadius_sq_tsum]
  have hs_box : Summable fun k : ℕ => (boxRadius k) ^ 2 := by
    have h1 : (fun k : ℕ => (boxRadius k) ^ 2) = fun k => (1 / 4 : ℝ) * (1 / 4 : ℝ) ^ k := by
      funext k
      unfold boxRadius
      rw [← pow_mul, Nat.mul_comm, pow_mul, pow_succ']
      norm_num
    rw [h1]
    exact (summable_geometric_of_lt_one (by norm_num) (by norm_num)).mul_left _
  refine (norm_sq_eq_tsum w).1.tsum_le_tsum (fun k => ?_) hs_box
  rw [pairR_norm_sq]
  rcases hw with h0 | h1
  · rw [show w k 1 = 0 from (h0 k).2, zero_pow two_ne_zero, add_zero]
    exact pow_le_pow_left₀ (h0 k).1.1 (h0 k).1.2 2
  · rw [show w k 0 = 0 from (h1 k).2, zero_pow two_ne_zero, zero_add]
    exact pow_le_pow_left₀ (h1 k).1.1 (h1 k).1.2 2

/-- Sharp attainment (`paper1:prop-wedge-cartesian-gap`): `d_H(W, (Q/2) × (Q/2)) = R / 2`. -/
theorem wedge_cartesian_gap_sharp_half_cube :
    Metric.hausdorffDist hilbertWedge (cartesianHilbProd halfPosCube halfPosCube) =
      (1 / Real.sqrt 3) / 2 := by
  have hzero_mem : (0 : L2Seq ℝ) ∈ halfPosCube := fun n => by
    have h0 : (0 : L2Seq ℝ) n = 0 := (ae_count_eq_iff.mp (Lp.coeFn_zero ℝ 2 countμ)) n
    rw [h0]; exact ⟨le_rfl, div_nonneg (boxRadius_pos n).le (by norm_num)⟩
  have hbd : Bornology.IsBounded halfPosCube := by
    rw [Metric.isBounded_iff_subset_closedBall (0 : L2Seq ℝ)]
    refine ⟨(1 / Real.sqrt 3) / 2, fun a ha => ?_⟩
    rw [Metric.mem_closedBall, dist_zero_right]
    exact norm_le_half_R_of_halfPosCube ha
  have hlower : (1 / Real.sqrt 3) / 2 ≤
      Metric.hausdorffDist hilbertWedge (cartesianHilbProd halfPosCube halfPosCube) :=
    wedge_cartesian_gap_no_diam hbd hbd ⟨0, hzero_mem⟩ ⟨0, hzero_mem⟩
  have hR2_nn : 0 ≤ (1 / Real.sqrt 3) / 2 := by positivity
  have hupper : Metric.hausdorffDist hilbertWedge (cartesianHilbProd halfPosCube halfPosCube) ≤
      (1 / Real.sqrt 3) / 2 := by
    rw [Metric.hausdorffDist]
    refine ENNReal.toReal_le_of_le_ofReal hR2_nn ?_
    rw [Metric.hausdorffEDist_def]
    refine max_le (iSup₂_le fun w hw => ?_) (iSup₂_le fun z hz => ?_)
    · -- Approximate `w ∈ W` by `(1/2) • w ∈ (Q/2) × (Q/2)` within `‖(1/2) • w‖ ≤ R / 2`!
      have hhalf_mem : ((1 / 2 : ℝ) • w) ∈ cartesianHilbProd halfPosCube halfPosCube := by
        have ha_mem : MemLp (fun n => ((1 / 2 : ℝ) • w) n 0) 2 countμ := by
          refine coord_memLp_of_box fun n => ?_
          have hsm : ((1 / 2 : ℝ) • w) n = (1 / 2 : ℝ) • (w n) :=
            (ae_count_eq_iff.mp (Lp.coeFn_smul (1 / 2 : ℝ) w)) n
          rw [hsm]; change |(1 / 2 : ℝ) * w n 0| ≤ boxRadius n
          have hbox := (hilbertWedge_subset_hilbBox hw n).1
          rw [abs_mul, abs_of_pos (by norm_num : (0 : ℝ) < 1 / 2)]
          linarith [abs_nonneg (w n 0)]
        have hb_mem : MemLp (fun n => ((1 / 2 : ℝ) • w) n 1) 2 countμ := by
          refine coord_memLp_of_box fun n => ?_
          have hsm : ((1 / 2 : ℝ) • w) n = (1 / 2 : ℝ) • (w n) :=
            (ae_count_eq_iff.mp (Lp.coeFn_smul (1 / 2 : ℝ) w)) n
          rw [hsm]; change |(1 / 2 : ℝ) * w n 1| ≤ boxRadius n
          have hbox := (hilbertWedge_subset_hilbBox hw n).2
          rw [abs_mul, abs_of_pos (by norm_num : (0 : ℝ) < 1 / 2)]
          linarith [abs_nonneg (w n 1)]
        refine ⟨ha_mem.toLp _, fun n => ?_, hb_mem.toLp _, fun n => ?_, fun n => ?_⟩
        · have happ := (ae_count_eq_iff.mp ha_mem.coeFn_toLp) n
          have hsm : ((1 / 2 : ℝ) • w) n = (1 / 2 : ℝ) • (w n) :=
            (ae_count_eq_iff.mp (Lp.coeFn_smul (1 / 2 : ℝ) w)) n
          rw [happ, hsm]; change (1 / 2 : ℝ) * w n 0 ∈ _
          rcases hw with h0 | h1
          · exact ⟨by linarith [(h0 n).1.1], by linarith [(h0 n).1.2]⟩
          · have hz0 : w n 0 = 0 := (h1 n).2
            rw [hz0, mul_zero]
            exact ⟨le_rfl, div_nonneg (boxRadius_pos n).le (by norm_num)⟩
        · have happ := (ae_count_eq_iff.mp hb_mem.coeFn_toLp) n
          have hsm : ((1 / 2 : ℝ) • w) n = (1 / 2 : ℝ) • (w n) :=
            (ae_count_eq_iff.mp (Lp.coeFn_smul (1 / 2 : ℝ) w)) n
          rw [happ, hsm]; change (1 / 2 : ℝ) * w n 1 ∈ _
          rcases hw with h0 | h1
          · have hz1 : w n 1 = 0 := (h0 n).2
            rw [hz1, mul_zero]
            exact ⟨le_rfl, div_nonneg (boxRadius_pos n).le (by norm_num)⟩
          · exact ⟨by linarith [(h1 n).1.1], by linarith [(h1 n).1.2]⟩
        · exact ⟨((ae_count_eq_iff.mp ha_mem.coeFn_toLp) n).symm,
            ((ae_count_eq_iff.mp hb_mem.coeFn_toLp) n).symm⟩
      refine (Metric.infEDist_le_edist_of_mem hhalf_mem).trans ?_
      rw [edist_dist, dist_eq_norm]
      refine ENNReal.ofReal_le_ofReal ?_
      have hsub : w - (1 / 2 : ℝ) • w = (1 / 2 : ℝ) • w := by
        calc w - (1 / 2 : ℝ) • w = (1 : ℝ) • w - (1 / 2 : ℝ) • w := by rw [one_smul]
          _ = ((1 : ℝ) - 1 / 2) • w := (sub_smul (1 : ℝ) (1 / 2 : ℝ) w).symm
          _ = (1 / 2 : ℝ) • w := by norm_num
      rw [hsub, norm_smul, Real.norm_eq_abs, abs_of_pos (by norm_num : (0 : ℝ) < 1 / 2)]
      linarith [hilbertWedge_norm_le_R hw]
    · -- Approximate `z = (a, b) ∈ (Q/2) × (Q/2)` by `(a, 0) ∈ wedgeArm 0` within `‖b‖ ≤ R / 2`!
      rcases hz with ⟨a, ha, b, hb, hab⟩
      let w0 : Hilb2 := mkHilbBox (fun n => (a n, 0)) fun n =>
        ⟨by rw [abs_of_nonneg (ha n).1]; linarith [(ha n).2, boxRadius_pos n],
         by simp [(boxRadius_pos n).le]⟩
      have hw0_mem : w0 ∈ hilbertWedge := Or.inl fun n => by
        unfold w0; rw [mkHilbBox_apply]
        change a n ∈ Icc (0 : ℝ) (boxRadius n) ∧ (0 : ℝ) = 0
        exact ⟨⟨(ha n).1, by linarith [(ha n).2, boxRadius_pos n]⟩, rfl⟩
      refine (Metric.infEDist_le_edist_of_mem hw0_mem).trans ?_
      rw [edist_dist, dist_eq_norm]
      refine ENNReal.ofReal_le_ofReal ?_
      have hnb : ‖z - w0‖ = ‖b‖ := by
        suffices hsq : ‖z - w0‖ ^ 2 = ‖b‖ ^ 2 by nlinarith [norm_nonneg (z - w0), norm_nonneg b]
        rw [(norm_sq_eq_tsum (z - w0)).2, (norm_sq_eq_tsum b).2]
        congr 1; funext n
        have hs := (ae_count_eq_iff.mp (Lp.coeFn_sub z w0)) n
        rw [hs, Pi.sub_apply, pairR_norm_sq, Real.norm_eq_abs, sq_abs]
        have h0 : (z n - w0 n) 0 = 0 := by
          unfold w0; simp [mkHilbBox_apply, mkPairR_zero, (hab n).1]
        have h1 : (z n - w0 n) 1 = b n := by
          unfold w0; simp [mkHilbBox_apply, mkPairR_one, (hab n).2]
        rw [h0, h1]; ring
      rw [hnb]
      exact norm_le_half_R_of_halfPosCube hb
  exact le_antisymm hupper hlower

/-- Target `paper1:proposition:prop-wedge-cartesian-gap`: full Cartesian corner gap with both
diameter-dependent `max(d₀/2, R/2)`, diameter-free `R/2`, and sharp `(Q/2)×(Q/2)` attainment. -/
theorem prop_wedge_cartesian_gap {A B : Set (L2Seq ℝ)} {d₀ : ℝ}
    (hd0 : 0 < d₀) (hA_comp : IsCompact A) (hB_comp : IsCompact B)
    (hA_ne : A.Nonempty) (hB_ne : B.Nonempty)
    (hA_diam : d₀ ≤ Metric.diam A) (hB_diam : d₀ ≤ Metric.diam B) :
    max (d₀ / 2) ((1 / Real.sqrt 3) / 2) ≤
      Metric.hausdorffDist hilbertWedge (cartesianHilbProd A B) ∧
    (∀ A' B' : Set (L2Seq ℝ), Bornology.IsBounded A' → Bornology.IsBounded B' →
      A'.Nonempty → B'.Nonempty →
      (1 / Real.sqrt 3) / 2 ≤ Metric.hausdorffDist hilbertWedge (cartesianHilbProd A' B')) ∧
    Metric.hausdorffDist hilbertWedge (cartesianHilbProd halfPosCube halfPosCube) =
      (1 / Real.sqrt 3) / 2 :=
  ⟨wedge_cartesian_gap hd0 hA_comp hB_comp hA_ne hB_ne hA_diam hB_diam,
   fun _ _ hAb hBb hAne hBne => wedge_cartesian_gap_no_diam hAb hBb hAne hBne,
   wedge_cartesian_gap_sharp_half_cube⟩

/-- Target `paper1:theorem:thm-wedge-bilipschitz-gap`: bounded-distortion bi-Lipschitz gap
`δ_W > 0` and `δ_W / 2` support-perturbation stability, reusing `QICNP0B3`. -/
theorem thm_wedge_bilipschitz_gap {A B : Type*} [MetricSpace A] [MetricSpace B]
    [CompactSpace A] [CompactSpace B] [Nonempty A] [Nonempty B]
    {d₀ c C : ℝ} (hd0 : 0 < d₀) (hc : 0 < c) (hcC : c ≤ C)
    (hAdiam : d₀ ≤ Metric.diam (Set.univ : Set A))
    (hBdiam : d₀ ≤ Metric.diam (Set.univ : Set B))
    (F : A × B → Hilb2)
    (hFlo : ∀ p q : A × B, c * dist p q ≤ ‖F p - F q‖)
    (hFhi : ∀ p q : A × B, ‖F p - F q‖ ≤ C * dist p q) :
    0 < wedgeGap d₀ c C ∧
    wedgeGap d₀ c C ≤ Metric.hausdorffDist hilbertWedge (Set.range F) ∧
    (∀ Wtilde : Set Hilb2, Wtilde.Nonempty → IsCompact Wtilde →
      Metric.hausdorffDist hilbertWedge Wtilde < wedgeGap d₀ c C / 2 →
      wedgeGap d₀ c C / 2 < Metric.hausdorffDist Wtilde (Set.range F)) :=
  prop_base_wedge_metric_sector hd0 hc hcC hAdiam hBdiam F hFlo hFhi

private theorem memLp_two_of_summable_norm_sq (f : ℕ → PairR)
    (hf : Summable fun k : ℕ => ‖f k‖ ^ 2) : MemLp f 2 countμ := by
  refine ⟨aesm_count f, ?_⟩
  rw [eLpNorm_eq_lintegral_rpow_enorm_toReal (by norm_num) (by norm_num)]
  simp only [ENNReal.toReal_ofNat, one_div]
  rw [lintegral_count]
  have hterm : ∀ k : ℕ, ‖f k‖ₑ ^ (2 : ℝ) = ENNReal.ofReal (‖f k‖ ^ 2) := fun k => by
    rw [← ofReal_norm, ENNReal.ofReal_rpow_of_nonneg (norm_nonneg _) (by norm_num),
      Real.rpow_two]
  simp only [hterm]
  rw [← ENNReal.ofReal_tsum_of_nonneg (fun k => sq_nonneg _) hf]
  exact ENNReal.rpow_lt_top_of_nonneg (by norm_num) ENNReal.ofReal_ne_top

/-- Isometric shift `T_n : Hilb2 → Hilb2` inserting `0` at left slot `n`, shifting `k ≥ n`
to `k + 1`, and leaving the right arm unchanged. -/
def leftShiftInsertFun (n : ℕ) (x : Hilb2) (k : ℕ) : PairR :=
  mkPairR (if k < n then x k 0 else if k = n then 0 else x (k - 1) 0) (x k 1)

private theorem leftShiftInsert_memLp (n : ℕ) (x : Hilb2) :
    MemLp (leftShiftInsertFun n x) 2 countμ := by
  have h1 : Summable fun k : ℕ => ‖leftShiftInsertFun n x k‖ ^ 2 := by
    have hsplit : ∀ k : ℕ, ‖leftShiftInsertFun n x k‖ ^ 2 =
        (if k < n then (x k 0) ^ 2 else if k = n then 0 else (x (k - 1) 0) ^ 2) +
          (x k 1) ^ 2 := fun k => by
      unfold leftShiftInsertFun; rw [pairR_norm_sq, mkPairR_zero, mkPairR_one]
      split_ifs <;> simp
    have hs_all := (norm_sq_eq_tsum x).1
    have hs0 : Summable fun k : ℕ => (x k 0) ^ 2 :=
      Summable.of_nonneg_of_le (fun _ => sq_nonneg _)
        (fun k => by rw [pairR_norm_sq]; linarith [sq_nonneg (x k 1)]) hs_all
    have hs1 : Summable fun k : ℕ => (x k 1) ^ 2 :=
      Summable.of_nonneg_of_le (fun _ => sq_nonneg _)
        (fun k => by rw [pairR_norm_sq]; linarith [sq_nonneg (x k 0)]) hs_all
    have hs_shift : Summable fun k : ℕ =>
        if k < n then (x k 0) ^ 2 else if k = n then 0 else (x (k - 1) 0) ^ 2 := by
      rw [← summable_nat_add_iff (n + 1)]
      have heq : (fun m : ℕ =>
          if m + (n + 1) < n then (x (m + (n + 1)) 0) ^ 2
          else if m + (n + 1) = n then 0 else (x (m + (n + 1) - 1) 0) ^ 2) =
          fun m => (x (m + n) 0) ^ 2 := by
        funext m
        have h1 : ¬ m + (n + 1) < n := by omega
        have h2 : m + (n + 1) ≠ n := by omega
        have h3 : m + (n + 1) - 1 = m + n := by omega
        simp [h1, h2, h3]
      rw [heq]
      exact (summable_nat_add_iff n).mpr hs0
    simpa [hsplit] using hs_shift.add hs1
  exact memLp_two_of_summable_norm_sq (leftShiftInsertFun n x) h1

def leftShiftInsert (n : ℕ) (x : Hilb2) : Hilb2 :=
  (leftShiftInsert_memLp n x).toLp (leftShiftInsertFun n x)

def leftBasisVec (n : ℕ) : Hilb2 :=
  singleBlock n (mkPairR 1 0)

theorem leftShiftInsert_ortho_norm_sq (n : ℕ) (x y : Hilb2) (b b' : ℝ) :
    ‖(leftShiftInsert n x + b • leftBasisVec n) -
      (leftShiftInsert n y + b' • leftBasisVec n)‖ ^ 2 =
      ‖x - y‖ ^ 2 + (b - b') ^ 2 := by
  let u := (leftShiftInsert n x + b • leftBasisVec n) -
    (leftShiftInsert n y + b' • leftBasisVec n)
  have hu : ∀ k : ℕ, ‖u k‖ ^ 2 =
      (if k < n then ((x - y) k 0) ^ 2
        else if k = n then (b - b') ^ 2 else ((x - y) (k - 1) 0) ^ 2) +
      ((x - y) k 1) ^ 2 := by
    intro k
    have h1 := (ae_count_eq_iff.mp (Lp.coeFn_sub
      (leftShiftInsert n x + b • leftBasisVec n) (leftShiftInsert n y + b' • leftBasisVec n))) k
    have h2 := (ae_count_eq_iff.mp (Lp.coeFn_add (leftShiftInsert n x) (b • leftBasisVec n))) k
    have h3 := (ae_count_eq_iff.mp (Lp.coeFn_add (leftShiftInsert n y) (b' • leftBasisVec n))) k
    have h4 := (ae_count_eq_iff.mp (Lp.coeFn_smul b (leftBasisVec n))) k
    have h5 := (ae_count_eq_iff.mp (Lp.coeFn_smul b' (leftBasisVec n))) k
    have hx := (ae_count_eq_iff.mp (leftShiftInsert_memLp n x).coeFn_toLp) k
    have hy := (ae_count_eq_iff.mp (leftShiftInsert_memLp n y).coeFn_toLp) k
    have hxy : (x - y) k = x k - y k := (ae_count_eq_iff.mp (Lp.coeFn_sub x y)) k
    have hxy_prev : (x - y) (k - 1) = x (k - 1) - y (k - 1) :=
      (ae_count_eq_iff.mp (Lp.coeFn_sub x y)) (k - 1)
    have he : leftBasisVec n k = if k = n then mkPairR 1 0 else 0 :=
      singleBlock_apply n (mkPairR 1 0) k
    change ‖u k‖ ^ 2 = _
    rw [show u k = (leftShiftInsert n x k + b • leftBasisVec n k) -
        (leftShiftInsert n y k + b' • leftBasisVec n k) by
      dsimp only [u]
      rw [h1, Pi.sub_apply, h2, h3, Pi.add_apply, Pi.add_apply, h4, h5]
      rfl]
    unfold leftShiftInsert
    rw [hx, hy, he, pairR_norm_sq]
    unfold leftShiftInsertFun
    by_cases hkn : k < n
    · have hne : k ≠ n := hkn.ne
      have h0 : (mkPairR (x k 0) (x k 1) - mkPairR (y k 0) (y k 1)) 0 = (x - y) k 0 := by
        rw [hxy]; simp [mkPairR_zero]
      have h1c : (mkPairR (x k 0) (x k 1) - mkPairR (y k 0) (y k 1)) 1 = (x - y) k 1 := by
        rw [hxy]; simp [mkPairR_one]
      simp [hkn, hne, h0, h1c]
    · by_cases hkeq : k = n
      · subst hkeq
        have h0 : ((mkPairR 0 (x k 1) + b • mkPairR 1 0) -
            (mkPairR 0 (y k 1) + b' • mkPairR 1 0)) 0 = b - b' := by
          simp [mkPairR_zero]
        have h1c : ((mkPairR 0 (x k 1) + b • mkPairR 1 0) -
            (mkPairR 0 (y k 1) + b' • mkPairR 1 0)) 1 = (x - y) k 1 := by
          rw [hxy]; simp [mkPairR_one]
        simp [h0, h1c]
      · have h0 : (mkPairR (x (k - 1) 0) (x k 1) - mkPairR (y (k - 1) 0) (y k 1)) 0 =
            (x - y) (k - 1) 0 := by
          rw [hxy_prev]; simp [mkPairR_zero]
        have h1c : (mkPairR (x (k - 1) 0) (x k 1) - mkPairR (y (k - 1) 0) (y k 1)) 1 =
            (x - y) k 1 := by
          rw [hxy]; simp [mkPairR_one]
        simp [hkn, hkeq, h0, h1c]
  have hs_all := (norm_sq_eq_tsum (x - y)).1
  have hs0 : Summable fun k : ℕ => ((x - y) k 0) ^ 2 :=
    Summable.of_nonneg_of_le (fun _ => sq_nonneg _)
      (fun k => by rw [pairR_norm_sq]; linarith [sq_nonneg ((x - y) k 1)]) hs_all
  have hs1 : Summable fun k : ℕ => ((x - y) k 1) ^ 2 :=
    Summable.of_nonneg_of_le (fun _ => sq_nonneg _)
      (fun k => by rw [pairR_norm_sq]; linarith [sq_nonneg ((x - y) k 0)]) hs_all
  have hs_L : Summable fun k : ℕ =>
      if k < n then ((x - y) k 0) ^ 2
      else if k = n then (b - b') ^ 2 else ((x - y) (k - 1) 0) ^ 2 := by
    rw [← summable_nat_add_iff (n + 1)]
    have heq : (fun m : ℕ =>
        if m + (n + 1) < n then ((x - y) (m + (n + 1)) 0) ^ 2
        else if m + (n + 1) = n then (b - b') ^ 2 else ((x - y) (m + (n + 1) - 1) 0) ^ 2) =
        fun m => ((x - y) (m + n) 0) ^ 2 := by
      funext m
      have h1 : ¬ m + (n + 1) < n := by omega
      have h2 : m + (n + 1) ≠ n := by omega
      have h3 : m + (n + 1) - 1 = m + n := by omega
      simp [h1, h2, h3]
    rw [heq]; exact (summable_nat_add_iff n).mpr hs0
  have hsum_L : (∑' k : ℕ, if k < n then ((x - y) k 0) ^ 2
      else if k = n then (b - b') ^ 2 else ((x - y) (k - 1) 0) ^ 2) =
      (∑' k : ℕ, ((x - y) k 0) ^ 2) + (b - b') ^ 2 := by
    rw [← hs_L.sum_add_tsum_nat_add (n + 1), ← hs0.sum_add_tsum_nat_add n]
    have hfin : (∑ k ∈ Finset.range (n + 1), if k < n then ((x - y) k 0) ^ 2
        else if k = n then (b - b') ^ 2 else ((x - y) (k - 1) 0) ^ 2) =
        (∑ k ∈ Finset.range n, ((x - y) k 0) ^ 2) + (b - b') ^ 2 := by
      rw [Finset.sum_range_succ]
      simp only [lt_irrefl, ↓reduceIte]
      congr 1
      refine Finset.sum_congr rfl fun k hk => by simp [Finset.mem_range.mp hk]
    have htail : (∑' m : ℕ, if m + (n + 1) < n then ((x - y) (m + (n + 1)) 0) ^ 2
        else if m + (n + 1) = n then (b - b') ^ 2 else ((x - y) (m + (n + 1) - 1) 0) ^ 2) =
        ∑' m : ℕ, ((x - y) (m + n) 0) ^ 2 := by
      congr 1; funext m
      have h1 : ¬ m + (n + 1) < n := by omega
      have h2 : m + (n + 1) ≠ n := by omega
      have h3 : m + (n + 1) - 1 = m + n := by omega
      simp [h1, h2, h3]
    rw [hfin, htail]; ring
  change ‖u‖ ^ 2 = _
  rw [(norm_sq_eq_tsum u).2]
  have hcongr : (∑' k, ‖u k‖ ^ 2) =
      (∑' k, if k < n then ((x - y) k 0) ^ 2
        else if k = n then (b - b') ^ 2 else ((x - y) (k - 1) 0) ^ 2) +
      ∑' k, ((x - y) k 1) ^ 2 := by
    rw [← hs_L.tsum_add hs1]; congr 1; funext k; exact hu k
  rw [hcongr, hsum_L, (norm_sq_eq_tsum (x - y)).2]
  have hxy_split : (∑' k, ‖(x - y) k‖ ^ 2) =
      (∑' k, ((x - y) k 0) ^ 2) + ∑' k, ((x - y) k 1) ^ 2 := by
    rw [← hs0.tsum_add hs1]; congr 1; funext k; exact pairR_norm_sq ((x - y) k)
  rw [hxy_split]; ring

theorem leftShiftInsert_wedge_disp (n : ℕ) {x : Hilb2} (hx : x ∈ hilbertWedge) :
    ‖leftShiftInsert n x - x‖ ≤ 3 * (1 / 2 : ℝ) ^ n := by
  have hnn : 0 ≤ 3 * (1 / 2 : ℝ) ^ n := by positivity
  suffices hsq : ‖leftShiftInsert n x - x‖ ^ 2 ≤ (3 * (1 / 2 : ℝ) ^ n) ^ 2 by
    nlinarith [norm_nonneg (leftShiftInsert n x - x)]
  rw [(norm_sq_eq_tsum (leftShiftInsert n x - x)).2]
  have hcoord : ∀ k : ℕ, ‖(leftShiftInsert n x - x) k‖ ^ 2 ≤
      if k < n then 0 else (2 * boxRadius (k - 1)) ^ 2 := by
    intro k
    have hs := (ae_count_eq_iff.mp (Lp.coeFn_sub (leftShiftInsert n x) x)) k
    have hxL := (ae_count_eq_iff.mp (leftShiftInsert_memLp n x).coeFn_toLp) k
    rw [hs, Pi.sub_apply]
    unfold leftShiftInsert
    rw [hxL, pairR_norm_sq]
    unfold leftShiftInsertFun
    by_cases hkn : k < n
    · simp [hkn, mkPairR_zero, mkPairR_one]
    · simp only [hkn, ↓reduceIte]
      have hboxk : |x k 0| ≤ boxRadius k := (hilbertWedge_subset_hilbBox hx k).1
      have hbox_le : boxRadius k ≤ boxRadius (k - 1) := by
        unfold boxRadius
        exact pow_le_pow_of_le_one (by norm_num) (by norm_num) (by omega)
      by_cases hkeq : k = n
      · have h1 : |x n 0| ≤ 2 * boxRadius (n - 1) := by
          have := (hilbertWedge_subset_hilbBox hx n).1
          have h2 : boxRadius n ≤ boxRadius (n - 1) := by
            unfold boxRadius; exact pow_le_pow_of_le_one (by norm_num) (by norm_num) (by omega)
          linarith [boxRadius_pos (n - 1)]
        simpa [hkeq, mkPairR_zero, mkPairR_one] using pow_le_pow_left₀ (abs_nonneg _) h1 2
      · have hboxp : |x (k - 1) 0| ≤ boxRadius (k - 1) :=
          (hilbertWedge_subset_hilbBox hx (k - 1)).1
        have hdiff : |x (k - 1) 0 - x k 0| ≤ 2 * boxRadius (k - 1) :=
          (abs_sub _ _).trans (by linarith)
        simpa [hkeq, mkPairR_zero, mkPairR_one] using pow_le_pow_left₀ (abs_nonneg _) hdiff 2
  have hle_g : ∀ m : ℕ, (2 * boxRadius (m + n - 1)) ^ 2 ≤
      (4 * (1 / 4 : ℝ) ^ n) * (1 / 4 : ℝ) ^ m := fun m => by
    unfold boxRadius
    have hpow : (1 / 2 : ℝ) ^ (m + n - 1 + 1) ≤ (1 / 2 : ℝ) ^ (m + n) :=
      pow_le_pow_of_le_one (by norm_num) (by norm_num) (by omega)
    have hsq1 : ((1 / 2 : ℝ) ^ (m + n - 1 + 1)) ^ 2 ≤ ((1 / 2 : ℝ) ^ (m + n)) ^ 2 :=
      pow_le_pow_left₀ (by positivity) hpow 2
    have hsq2 : ((1 / 2 : ℝ) ^ (m + n)) ^ 2 = (1 / 4 : ℝ) ^ n * (1 / 4 : ℝ) ^ m := by
      rw [pow_add, mul_pow, ← pow_mul, ← pow_mul, mul_comm m 2, mul_comm n 2, pow_mul, pow_mul]
      norm_num; ring
    nlinarith
  have hdom : Summable fun k : ℕ => if k < n then (0 : ℝ) else (2 * boxRadius (k - 1)) ^ 2 := by
    rw [← summable_nat_add_iff n]
    have heq : (fun m : ℕ => if m + n < n then (0 : ℝ) else (2 * boxRadius (m + n - 1)) ^ 2) =
        fun m => (2 * boxRadius (m + n - 1)) ^ 2 := by
      funext m
      rw [if_neg (by omega)]
    rw [heq]
    exact Summable.of_nonneg_of_le (fun _ => sq_nonneg _) hle_g
      ((summable_geometric_of_lt_one (by norm_num) (by norm_num)).mul_left _)
  have htsum_le : (∑' k, ‖(leftShiftInsert n x - x) k‖ ^ 2) ≤
      ∑' k, if k < n then (0 : ℝ) else (2 * boxRadius (k - 1)) ^ 2 :=
    (norm_sq_eq_tsum (leftShiftInsert n x - x)).1.tsum_le_tsum hcoord hdom
  rw [← hdom.sum_add_tsum_nat_add n] at htsum_le
  have hpref0 :
      (∑ k ∈ Finset.range n, if k < n then (0 : ℝ) else (2 * boxRadius (k - 1)) ^ 2) = 0 :=
    Finset.sum_eq_zero fun k hk => by simp [Finset.mem_range.mp hk]
  rw [hpref0, zero_add] at htsum_le
  have htail_le : (∑' m : ℕ, if m + n < n then (0 : ℝ) else (2 * boxRadius (m + n - 1)) ^ 2) ≤
      (4 * (1 / 4 : ℝ) ^ n) * (1 - (1 / 4 : ℝ))⁻¹ := by
    rw [← tsum_geometric_of_lt_one (by norm_num : (0 : ℝ) ≤ 1 / 4) (by norm_num),
      ← tsum_mul_left]
    refine ((summable_nat_add_iff n).mpr hdom).tsum_le_tsum (fun m => ?_)
      ((summable_geometric_of_lt_one (by norm_num) (by norm_num)).mul_left _)
    have hnot : ¬ m + n < n := by omega
    simp only [hnot, ↓reduceIte]
    exact hle_g m
  have hconst : (4 * (1 / 4 : ℝ) ^ n) * (1 - (1 / 4 : ℝ))⁻¹ ≤ (3 * (1 / 2 : ℝ) ^ n) ^ 2 := by
    have hpow4 : ((1 / 2 : ℝ) ^ n) ^ 2 = (1 / 4 : ℝ) ^ n := by
      rw [← pow_mul, mul_comm n 2, pow_mul]; norm_num
    have hinv : (1 - (1 / 4 : ℝ))⁻¹ = 4 / 3 := by norm_num
    rw [mul_pow, hpow4, hinv]
    have hpos4 : (0 : ℝ) ≤ (1 / 4 : ℝ) ^ n := by positivity
    linarith
  linarith

/-- Degenerating-factor embedding `F_n(x, b) = T_n x + b e_n^L` on `W × [0, 2^{-n}]`. -/
def wedgeDegenerateF (n : ℕ) (p : hilbertWedge × Set.Icc (0 : ℝ) ((1 / 2 : ℝ) ^ n)) : Hilb2 :=
  leftShiftInsert n p.1.val + p.2.val • leftBasisVec n

/-- Unbounded-distortion embedding `G_n(x, b) = T_n x + 2^{-n} b e_n^L` on `W × [0, 1]`. -/
def wedgeDegenerateG (n : ℕ) (p : hilbertWedge × Set.Icc (0 : ℝ) 1) : Hilb2 :=
  leftShiftInsert n p.1.val + (((1 / 2 : ℝ) ^ n) * p.2.val) • leftBasisVec n

private theorem diam_Icc_subtype {a : ℝ} (ha : 0 ≤ a) :
    Metric.diam (Set.univ : Set (Set.Icc (0 : ℝ) a)) = a := by
  have hle : ∀ x y : Set.Icc (0 : ℝ) a, dist x y ≤ a := fun x y => by
    change |x.val - y.val| ≤ a
    rw [abs_le]
    exact ⟨by linarith [x.property.1, y.property.2], by linarith [x.property.2, y.property.1]⟩
  apply le_antisymm
  · exact Metric.diam_le_of_forall_dist_le ha fun x _ y _ => hle x y
  · have hbd : Bornology.IsBounded (Set.univ : Set (Set.Icc (0 : ℝ) a)) :=
      Metric.isBounded_iff.mpr ⟨a, fun x _ y _ => hle x y⟩
    let x0 : Set.Icc (0 : ℝ) a := ⟨0, le_rfl, ha⟩
    let xa : Set.Icc (0 : ℝ) a := ⟨a, ha, le_rfl⟩
    have hd := Metric.dist_le_diam_of_mem hbd (Set.mem_univ x0) (Set.mem_univ xa)
    have heq : dist x0 xa = a := by
      change |(0 : ℝ) - a| = a
      rw [zero_sub, abs_neg, abs_of_nonneg ha]
    rwa [heq] at hd

private theorem leftBasisVec_norm_one (n : ℕ) : ‖leftBasisVec n‖ = 1 := by
  unfold leftBasisVec
  rw [norm_singleBlock]
  suffices hsq : ‖mkPairR 1 0‖ ^ 2 = 1 by nlinarith [norm_nonneg (mkPairR 1 0)]
  rw [pairR_norm_sq, mkPairR_zero, mkPairR_one]; ring

private theorem wedgeDegenerateF_hausdorff_le (n : ℕ) :
    Metric.hausdorffDist hilbertWedge (Set.range (wedgeDegenerateF n)) ≤
      4 * ((1 / 2 : ℝ) ^ n) := by
  let eps : ℝ := (1 / 2 : ℝ) ^ n
  have heps_pos : 0 < eps := by dsimp only [eps]; positivity
  rw [Metric.hausdorffDist]
  refine ENNReal.toReal_le_of_le_ofReal (by positivity) ?_
  rw [Metric.hausdorffEDist_def]
  refine max_le (iSup₂_le fun w hw => ?_) (iSup₂_le ?_)
  · let z : hilbertWedge × Icc (0 : ℝ) eps := (⟨w, hw⟩, ⟨0, le_rfl, heps_pos.le⟩)
    have hz : wedgeDegenerateF n z ∈ Set.range (wedgeDegenerateF n) := ⟨z, rfl⟩
    refine (Metric.infEDist_le_edist_of_mem (x := w) hz).trans ?_
    rw [edist_dist, dist_eq_norm]
    refine ENNReal.ofReal_le_ofReal ?_
    unfold wedgeDegenerateF
    dsimp only [z]
    rw [zero_smul, add_zero, norm_sub_rev]
    exact (leftShiftInsert_wedge_disp n hw).trans (by linarith)
  · rintro _ ⟨⟨⟨w, hw⟩, ⟨b, hb0, hb1⟩⟩, rfl⟩
    refine (Metric.infEDist_le_edist_of_mem hw).trans ?_
    rw [edist_dist, dist_eq_norm]
    refine ENNReal.ofReal_le_ofReal ?_
    unfold wedgeDegenerateF; dsimp only
    have htri : ‖leftShiftInsert n w + b • leftBasisVec n - w‖ ≤
        ‖leftShiftInsert n w - w‖ + ‖b • leftBasisVec n‖ := by
      rw [show leftShiftInsert n w + b • leftBasisVec n - w =
          (leftShiftInsert n w - w) + b • leftBasisVec n by abel]
      exact norm_add_le _ _
    rw [norm_smul, Real.norm_eq_abs, abs_of_nonneg hb0, leftBasisVec_norm_one n, mul_one] at htri
    linarith [leftShiftInsert_wedge_disp n hw]

/-- Target `paper1:proposition:prop-wedge-degenerate-controls`: embedded products arbitrarily
close to `W` (`d_H ≤ 4 * 2^{-n} → 0`) under (i) uniform `(1, √2)` bi-Lipschitz embeddings `F_n`
with factor diameter `2^{-n} → 0`, and (ii) fixed factors `W × [0, 1]` (both diameters `> 1/2`)
with lower Lipschitz constant `2^{-n} → 0`; for `n ≥ 4`, neither `Set.range F_n` nor
`Set.range G_n` is a fixed-axis Cartesian product `cartesianHilbProd A B`. -/
theorem prop_wedge_degenerate_controls (n : ℕ) :
    let eps : ℝ := (1 / 2 : ℝ) ^ n
    (∀ p q, 1 * dist p q ≤ ‖wedgeDegenerateF n p - wedgeDegenerateF n q‖ ∧
      ‖wedgeDegenerateF n p - wedgeDegenerateF n q‖ ≤ Real.sqrt 2 * dist p q) ∧
    (∀ p q, eps * dist p q ≤ ‖wedgeDegenerateG n p - wedgeDegenerateG n q‖ ∧
      ‖wedgeDegenerateG n p - wedgeDegenerateG n q‖ ≤ Real.sqrt 2 * dist p q) ∧
    Set.range (wedgeDegenerateF n) = Set.range (wedgeDegenerateG n) ∧
    Metric.hausdorffDist hilbertWedge (Set.range (wedgeDegenerateF n)) ≤ 4 * eps ∧
    Tendsto (fun k : ℕ => Metric.hausdorffDist hilbertWedge (Set.range (wedgeDegenerateF k)))
      atTop (𝓝 0) ∧
    Tendsto (fun k : ℕ => Metric.hausdorffDist hilbertWedge (Set.range (wedgeDegenerateG k)))
      atTop (𝓝 0) ∧
    (Metric.diam (Set.univ : Set (Set.Icc (0 : ℝ) eps)) = eps ∧
      Tendsto (fun k : ℕ => Metric.diam (Set.univ : Set (Set.Icc (0 : ℝ) ((1 / 2 : ℝ) ^ k))))
        atTop (𝓝 0) ∧
      Metric.diam (Set.univ : Set (Set.Icc (0 : ℝ) 1)) = 1 ∧
      1 / 2 < Metric.diam (Set.univ : Set hilbertWedge)) ∧
    (4 ≤ n →
      Metric.hausdorffDist hilbertWedge (Set.range (wedgeDegenerateF n)) <
        (1 / Real.sqrt 3) / 2 ∧
      ∀ A B : Set (L2Seq ℝ),
        Set.range (wedgeDegenerateF n) ≠ cartesianHilbProd A B ∧
        Set.range (wedgeDegenerateG n) ≠ cartesianHilbProd A B) := by
  intro eps
  have heps_pos : 0 < eps := by dsimp only [eps]; positivity
  have heps_le1 : eps ≤ 1 := pow_le_one₀ (by norm_num) (by norm_num)
  have heps_sq : eps ^ 2 ≤ 1 := by nlinarith
  have hF_bi : ∀ p q, 1 * dist p q ≤ ‖wedgeDegenerateF n p - wedgeDegenerateF n q‖ ∧
      ‖wedgeDegenerateF n p - wedgeDegenerateF n q‖ ≤ Real.sqrt 2 * dist p q := by
    intro p q
    have hsq := leftShiftInsert_ortho_norm_sq n p.1.val q.1.val p.2.val q.2.val
    change ‖wedgeDegenerateF n p - wedgeDegenerateF n q‖ ^ 2 =
      ‖p.1.val - q.1.val‖ ^ 2 + (p.2.val - q.2.val) ^ 2 at hsq
    have hmp := max_product_square ‖p.1.val - q.1.val‖ |p.2.val - q.2.val|
      (norm_nonneg _) (abs_nonneg _)
    have hdist : dist p q = max ‖p.1.val - q.1.val‖ |p.2.val - q.2.val| := by
      change max (dist p.1.val q.1.val) (dist p.2.val q.2.val) = _
      rw [dist_eq_norm, Real.dist_eq]
    rw [sq_abs] at hmp
    rw [hdist]
    constructor
    · rw [one_mul]
      nlinarith [norm_nonneg (wedgeDegenerateF n p - wedgeDegenerateF n q),
        le_max_left ‖p.1.val - q.1.val‖ |p.2.val - q.2.val|]
    · have h2 : (Real.sqrt 2 * max ‖p.1.val - q.1.val‖ |p.2.val - q.2.val|) ^ 2 =
          2 * (max ‖p.1.val - q.1.val‖ |p.2.val - q.2.val|) ^ 2 := by
        rw [mul_pow, Real.sq_sqrt (by norm_num : (0 : ℝ) ≤ 2)]
      nlinarith [norm_nonneg (wedgeDegenerateF n p - wedgeDegenerateF n q),
        mul_nonneg (Real.sqrt_nonneg 2)
          (le_trans (norm_nonneg _) (le_max_left ‖p.1.val - q.1.val‖ |p.2.val - q.2.val|))]
  have hG_bi : ∀ p q, eps * dist p q ≤ ‖wedgeDegenerateG n p - wedgeDegenerateG n q‖ ∧
      ‖wedgeDegenerateG n p - wedgeDegenerateG n q‖ ≤ Real.sqrt 2 * dist p q := by
    intro p q
    have hsq := leftShiftInsert_ortho_norm_sq n p.1.val q.1.val (eps * p.2.val) (eps * q.2.val)
    change ‖wedgeDegenerateG n p - wedgeDegenerateG n q‖ ^ 2 =
      ‖p.1.val - q.1.val‖ ^ 2 + (eps * p.2.val - eps * q.2.val) ^ 2 at hsq
    have hdist : dist p q = max ‖p.1.val - q.1.val‖ |p.2.val - q.2.val| := by
      change max (dist p.1.val q.1.val) (dist p.2.val q.2.val) = _
      rw [dist_eq_norm, Real.dist_eq]
    have hmp := max_product_square ‖p.1.val - q.1.val‖ |p.2.val - q.2.val|
      (norm_nonneg _) (abs_nonneg _)
    have heq_b : (eps * p.2.val - eps * q.2.val) ^ 2 = eps ^ 2 * |p.2.val - q.2.val| ^ 2 := by
      rw [← mul_sub, mul_pow, sq_abs]
    rw [heq_b] at hsq
    rw [hdist]
    have hmax_nn : 0 ≤ max ‖p.1.val - q.1.val‖ |p.2.val - q.2.val| :=
      le_trans (norm_nonneg _) (le_max_left _ _)
    constructor
    · have hmul : eps ^ 2 * (max ‖p.1.val - q.1.val‖ |p.2.val - q.2.val|) ^ 2 ≤
          eps ^ 2 * (‖p.1.val - q.1.val‖ ^ 2 + |p.2.val - q.2.val| ^ 2) :=
        mul_le_mul_of_nonneg_left hmp.1 (sq_nonneg eps)
      have h1 : eps ^ 2 * ‖p.1.val - q.1.val‖ ^ 2 ≤ ‖p.1.val - q.1.val‖ ^ 2 :=
        mul_le_of_le_one_left (sq_nonneg _) heps_sq
      have hlo : (eps * max ‖p.1.val - q.1.val‖ |p.2.val - q.2.val|) ^ 2 ≤
          ‖wedgeDegenerateG n p - wedgeDegenerateG n q‖ ^ 2 := by
        rw [mul_pow]; linarith
      nlinarith [mul_nonneg heps_pos.le hmax_nn,
        norm_nonneg (wedgeDegenerateG n p - wedgeDegenerateG n q)]
    · have h1 : eps ^ 2 * |p.2.val - q.2.val| ^ 2 ≤ |p.2.val - q.2.val| ^ 2 :=
        mul_le_of_le_one_left (sq_nonneg _) heps_sq
      have hhi : ‖wedgeDegenerateG n p - wedgeDegenerateG n q‖ ^ 2 ≤
          (Real.sqrt 2 * max ‖p.1.val - q.1.val‖ |p.2.val - q.2.val|) ^ 2 := by
        rw [mul_pow, Real.sq_sqrt (by norm_num : (0 : ℝ) ≤ 2)]
        linarith [hmp.2, hsq]
      nlinarith [mul_nonneg (Real.sqrt_nonneg 2) hmax_nn,
        norm_nonneg (wedgeDegenerateG n p - wedgeDegenerateG n q)]
  have hrng_all : ∀ k : ℕ, Set.range (wedgeDegenerateF k) = Set.range (wedgeDegenerateG k) := by
    intro k
    have hk_pos : (0 : ℝ) < (1 / 2 : ℝ) ^ k := by positivity
    ext z
    constructor
    · rintro ⟨⟨x, ⟨b, hb0, hb1⟩⟩, rfl⟩
      refine ⟨⟨x, ⟨b / (1 / 2 : ℝ) ^ k, div_nonneg hb0 hk_pos.le,
        (div_le_one hk_pos).mpr hb1⟩⟩, ?_⟩
      unfold wedgeDegenerateF wedgeDegenerateG; dsimp only
      rw [mul_div_cancel₀ _ hk_pos.ne']
    · rintro ⟨⟨x, ⟨b, hb0, hb1⟩⟩, rfl⟩
      refine ⟨⟨x, ⟨(1 / 2 : ℝ) ^ k * b, mul_nonneg hk_pos.le hb0,
        mul_le_of_le_one_right hk_pos.le hb1⟩⟩, rfl⟩
  have hhd : Metric.hausdorffDist hilbertWedge (Set.range (wedgeDegenerateF n)) ≤ 4 * eps :=
    wedgeDegenerateF_hausdorff_le n
  have hpow0 : Tendsto (fun k : ℕ => (1 / 2 : ℝ) ^ k) atTop (𝓝 0) :=
    tendsto_pow_atTop_nhds_zero_of_lt_one (by norm_num) (by norm_num)
  have htendF : Tendsto
      (fun k : ℕ => Metric.hausdorffDist hilbertWedge (Set.range (wedgeDegenerateF k)))
      atTop (𝓝 0) := by
    refine tendsto_of_tendsto_of_tendsto_of_le_of_le tendsto_const_nhds
      (by simpa [mul_zero] using hpow0.const_mul (4 : ℝ))
      (fun _ => Metric.hausdorffDist_nonneg) wedgeDegenerateF_hausdorff_le
  have htendG : Tendsto
      (fun k : ℕ => Metric.hausdorffDist hilbertWedge (Set.range (wedgeDegenerateG k)))
      atTop (𝓝 0) := by
    have heq : (fun k : ℕ => Metric.hausdorffDist hilbertWedge (Set.range (wedgeDegenerateG k))) =
        fun k => Metric.hausdorffDist hilbertWedge (Set.range (wedgeDegenerateF k)) := by
      funext k; rw [← hrng_all k]
    rwa [heq]
  have hdiam_eps : Metric.diam (Set.univ : Set (Set.Icc (0 : ℝ) eps)) = eps :=
    diam_Icc_subtype heps_pos.le
  have hdiam_tend : Tendsto
      (fun k : ℕ => Metric.diam (Set.univ : Set (Set.Icc (0 : ℝ) ((1 / 2 : ℝ) ^ k))))
      atTop (𝓝 0) := by
    have heq : (fun k : ℕ => Metric.diam (Set.univ : Set (Set.Icc (0 : ℝ) ((1 / 2 : ℝ) ^ k)))) =
        fun k => (1 / 2 : ℝ) ^ k := funext fun k => diam_Icc_subtype (by positivity)
    rwa [heq]
  have hdiam_one : Metric.diam (Set.univ : Set (Set.Icc (0 : ℝ) 1)) = 1 :=
    diam_Icc_subtype zero_le_one
  have hsqrt3_lt2 : Real.sqrt 3 < 2 := by
    nlinarith [Real.sq_sqrt (by norm_num : (0 : ℝ) ≤ 3), Real.sqrt_nonneg 3]
  have hdiam_W : 1 / 2 < Metric.diam (Set.univ : Set hilbertWedge) := by
    haveI : CompactSpace hilbertWedge := isCompact_iff_compactSpace.mp hilbertWedge_isCompact
    have hW_bd : Bornology.IsBounded (Set.univ : Set hilbertWedge) := isCompact_univ.isBounded
    let w0 : hilbertWedge := ⟨0, hilbertWedge_zero_mem⟩
    let w1 : hilbertWedge := ⟨armTip 0, Or.inl (armTip_mem 0)⟩
    have hd := Metric.dist_le_diam_of_mem hW_bd (Set.mem_univ w0) (Set.mem_univ w1)
    have hdist_val : dist w0 w1 = 1 / Real.sqrt 3 := by
      change dist (0 : Hilb2) (armTip 0) = 1 / Real.sqrt 3
      rw [dist_zero_left, armTip_norm_eq 0]
    rw [hdist_val] at hd
    have hlt : (1 / 2 : ℝ) < 1 / Real.sqrt 3 := by
      rw [one_div_lt_one_div (by norm_num : (0 : ℝ) < 2) (Real.sqrt_pos.mpr (by norm_num))]
      exact hsqrt3_lt2
    linarith
  refine ⟨hF_bi, hG_bi, hrng_all n, hhd, htendF, htendG,
    ⟨hdiam_eps, hdiam_tend, hdiam_one, hdiam_W⟩, fun hn4 => ?_⟩
  have heps4 : eps ≤ 1 / 16 := by
    dsimp only [eps]
    have hpow : (1 / 2 : ℝ) ^ n ≤ (1 / 2 : ℝ) ^ 4 :=
      pow_le_pow_of_le_one (by norm_num) (by norm_num) hn4
    linarith [show (1 / 2 : ℝ) ^ 4 = 1 / 16 by norm_num]
  have h14_lt : (1 / 4 : ℝ) < (1 / Real.sqrt 3) / 2 := by
    have hpos : 0 < Real.sqrt 3 := Real.sqrt_pos.mpr (by norm_num)
    rw [div_div, lt_div_iff₀ (by positivity : 0 < Real.sqrt 3 * 2)]
    linarith
  have hlt_R2 : Metric.hausdorffDist hilbertWedge (Set.range (wedgeDegenerateF n)) <
      (1 / Real.sqrt 3) / 2 := by linarith
  refine ⟨hlt_R2, fun A B => ?_⟩
  have hneF : Set.range (wedgeDegenerateF n) ≠ cartesianHilbProd A B := by
    intro hEq
    have hz0 : wedgeDegenerateF n (⟨0, hilbertWedge_zero_mem⟩, ⟨0, le_rfl, heps_pos.le⟩) ∈
        cartesianHilbProd A B := by rw [← hEq]; exact ⟨_, rfl⟩
    rcases hz0 with ⟨a0, ha0, b0, hb0, _⟩
    have hrange_bd : ∀ z ∈ Set.range (wedgeDegenerateF n), ‖z‖ ≤ 4 * eps + 1 / Real.sqrt 3 := by
      rintro _ ⟨⟨⟨w, hw⟩, ⟨b, hb0', hb1'⟩⟩, rfl⟩
      unfold wedgeDegenerateF; dsimp only
      have htri1 : ‖leftShiftInsert n w + b • leftBasisVec n‖ ≤
          ‖(leftShiftInsert n w + b • leftBasisVec n) - w‖ + ‖w‖ := by
        simpa [sub_add_cancel] using
          norm_add_le ((leftShiftInsert n w + b • leftBasisVec n) - w) w
      have htri2 : ‖leftShiftInsert n w + b • leftBasisVec n - w‖ ≤
          ‖leftShiftInsert n w - w‖ + ‖b • leftBasisVec n‖ := by
        rw [show leftShiftInsert n w + b • leftBasisVec n - w =
            (leftShiftInsert n w - w) + b • leftBasisVec n by abel]
        exact norm_add_le _ _
      rw [norm_smul, Real.norm_eq_abs, abs_of_nonneg hb0', leftBasisVec_norm_one n, mul_one]
        at htri2
      linarith [leftShiftInsert_wedge_disp n hw, hilbertWedge_norm_le_R hw]
    have hA_bd : Bornology.IsBounded A := by
      rw [Metric.isBounded_iff_subset_closedBall (0 : L2Seq ℝ)]
      refine ⟨4 * eps + 1 / Real.sqrt 3, fun a ha => ?_⟩
      rw [Metric.mem_closedBall, dist_zero_right]
      obtain ⟨z, hzP, hzab⟩ := hilbPair_mem_cartesianProd ha hb0
      have hzR : z ∈ Set.range (wedgeDegenerateF n) := hEq.symm ▸ hzP
      have ha_le_z : ‖a‖ ≤ ‖z‖ := by
        suffices hsq : ‖a‖ ^ 2 ≤ ‖z‖ ^ 2 by nlinarith [norm_nonneg a, norm_nonneg z]
        rw [(norm_sq_eq_tsum a).2, (norm_sq_eq_tsum z).2]
        refine (norm_sq_eq_tsum a).1.tsum_le_tsum (fun k => ?_) (norm_sq_eq_tsum z).1
        rw [pairR_norm_sq, (hzab k).1, Real.norm_eq_abs, sq_abs]
        linarith [sq_nonneg (z k 1)]
      exact ha_le_z.trans (hrange_bd z hzR)
    have hB_bd : Bornology.IsBounded B := by
      rw [Metric.isBounded_iff_subset_closedBall (0 : L2Seq ℝ)]
      refine ⟨4 * eps + 1 / Real.sqrt 3, fun b hb => ?_⟩
      rw [Metric.mem_closedBall, dist_zero_right]
      obtain ⟨z, hzP, hzab⟩ := hilbPair_mem_cartesianProd ha0 hb
      have hzR : z ∈ Set.range (wedgeDegenerateF n) := hEq.symm ▸ hzP
      have hb_le_z : ‖b‖ ≤ ‖z‖ := by
        suffices hsq : ‖b‖ ^ 2 ≤ ‖z‖ ^ 2 by nlinarith [norm_nonneg b, norm_nonneg z]
        rw [(norm_sq_eq_tsum b).2, (norm_sq_eq_tsum z).2]
        refine (norm_sq_eq_tsum b).1.tsum_le_tsum (fun k => ?_) (norm_sq_eq_tsum z).1
        rw [pairR_norm_sq, (hzab k).2, Real.norm_eq_abs, sq_abs]
        linarith [sq_nonneg (z k 0)]
      exact hb_le_z.trans (hrange_bd z hzR)
    have hgap := wedge_cartesian_gap_no_diam hA_bd hB_bd ⟨a0, ha0⟩ ⟨b0, hb0⟩
    rw [← hEq] at hgap
    linarith
  exact ⟨hneF, by rwa [← hrng_all n]⟩

end WedgeSuitePaper1

/-! ## Section 4: Target `paper1:theorem:thm-info-isolation` -/

section InfoIsolation

/-- Exact recovery of every history from its canonical prefix `p_t` (via a decoder defined on
`Set.range p_t`) is equivalent to injectivity of `p_t`. -/
theorem prefix_recovery_iff_injective {S : ℕ → Type u}
    (p : (n : ℕ) → S (n + 1) → S n) (t : ℕ) :
    (∃ dec : Set.range (eval p t) → QICNLean.ProjectiveHistories p,
      ∀ x, dec ⟨eval p t x, ⟨x, rfl⟩⟩ = x) ↔
    Function.Injective (eval p t) := by
  classical
  constructor
  · rintro ⟨dec, hdec⟩ x y hxy
    have hsub : (⟨eval p t x, ⟨x, rfl⟩⟩ : Set.range (eval p t)) = ⟨eval p t y, ⟨y, rfl⟩⟩ :=
      Subtype.ext hxy
    rw [← hdec x, ← hdec y, hsub]
  · intro hinj
    refine ⟨fun y => Classical.choose y.property, fun x => ?_⟩
    exact hinj (Classical.choose_spec (⟨x, rfl⟩ : ∃ z, eval p t z = eval p t x))

/-- Right-inverse control: zero-padding on the binary prefix tower is a right inverse of
`eval binaryPrefixBond t`, yet fails to recover all histories (since `eval` is non-injective). -/
theorem binary_right_inverse_not_left_inverse (t : ℕ) :
    let r : (Fin t → Bool) →
        QICNLean.ProjectiveHistories (S := fun n => Fin n → Bool) QICNLean.binaryPrefixBond :=
      fun pref => QICNLean.binaryHistory fun j => if h : j < t then pref ⟨j, h⟩ else false
    (∀ pref : Fin t → Bool,
      eval (S := fun n => Fin n → Bool) QICNLean.binaryPrefixBond t (r pref) = pref) ∧
    ¬ Function.Injective (eval (S := fun n => Fin n → Bool) QICNLean.binaryPrefixBond t) := by
  intro r
  refine ⟨fun pref => ?_, fun hinj => ?_⟩
  · funext i
    simp [r, eval, QICNLean.binaryHistory, i.isLt]
  · obtain ⟨a, b, hEq, hNe⟩ := QICNLean.binary_prefix_has_late_branch t
    exact hNe (hinj hEq)

/-- Shannon summand `-p * log p` (with `0 * log 0 = 0`). -/
def shannonTerm (p : ℝ) : ℝ := if p = 0 then 0 else -(p * Real.log p)

theorem shannonTerm_zero : shannonTerm 0 = 0 := by simp [shannonTerm]

theorem shannonTerm_one : shannonTerm 1 = 0 := by simp [shannonTerm, Real.log_one]

theorem shannonTerm_nonneg {p : ℝ} (hp0 : 0 ≤ p) (hp1 : p ≤ 1) : 0 ≤ shannonTerm p := by
  unfold shannonTerm
  split_ifs with h0
  · exact le_rfl
  · have hlog : Real.log p ≤ 0 := Real.log_nonpos hp0 hp1
    nlinarith

/-- Discrete Shannon entropy `H(μ) = ∑ i, shannonTerm (μ i)`. -/
def discreteEntropy {α : Type*} [Fintype α] (μ : α → ℝ) : ℝ :=
  ∑ a : α, shannonTerm (μ a)

theorem discreteEntropy_nonneg {α : Type*} [Fintype α] {μ : α → ℝ}
    (hnn : ∀ a, 0 ≤ μ a) (hsum : ∑ a : α, μ a = 1) : 0 ≤ discreteEntropy μ := by
  refine Finset.sum_nonneg fun a _ => shannonTerm_nonneg (hnn a) ?_
  have hle : μ a ≤ ∑ b : α, μ b :=
    Finset.single_le_sum (fun b _ => hnn b) (Finset.mem_univ a)
  linarith

/-- Joint law of `(X, f X)` on `α × β`. -/
def deterministicJoint {α β : Type*} [DecidableEq β] (μ : α → ℝ) (f : α → β) :
    α × β → ℝ :=
  fun p => if p.2 = f p.1 then μ p.1 else 0

/-- Pushforward marginal law of `P = f(X)` on `β`. -/
def pushforwardLaw {α β : Type*} [Fintype α] [DecidableEq β] (μ : α → ℝ) (f : α → β) (b : β) :
    ℝ :=
  ∑ a : α, if f a = b then μ a else 0

/-- Joint entropy of `(X, f X)` equals `H(X)` for any deterministic map `f`. -/
theorem deterministic_joint_entropy_eq {α β : Type*} [Fintype α] [Fintype β] [DecidableEq β]
    (μ : α → ℝ) (f : α → β) :
    discreteEntropy (deterministicJoint μ f) = discreteEntropy μ := by
  unfold discreteEntropy deterministicJoint
  rw [Fintype.sum_prod_type]
  refine Finset.sum_congr rfl fun a _ => ?_
  have hsingle : (∑ b : β, shannonTerm (if b = f a then μ a else 0)) = shannonTerm (μ a) := by
    rw [Finset.sum_eq_single (f a)]
    · simp
    · intro b _ hne; simp [hne, shannonTerm_zero]
    · intro hnot; exact absurd (Finset.mem_univ (f a)) hnot
  exact hsingle

/-- Target `paper1:theorem:thm-info-isolation` (finite-support probability law scope):
(1) exact prefix recovery via a decoder on `Set.range (eval p t)` holds iff `eval p t` is
injective;
(2) for any finitely supported family of projective histories `X : α → ProjectiveHistories p`
carrying a genuine probability law `μ` (`∀ a, 0 ≤ μ a` and `∑ a, μ a = 1`) and finite-valued
canonical prefix `P := fun a => eval p t (X a)` in `S t`, both the pushforward law of `P` and
the joint law of `(X, P)` are genuine probability distributions, `0 ≤ H(P)`, `H(P | X) = 0`,
and `I(P; X) = H(P)`. -/
theorem thm_info_isolation {S : ℕ → Type u} (p : (n : ℕ) → S (n + 1) → S n) (t : ℕ)
    [Fintype (S t)] [DecidableEq (S t)]
    {α : Type*} [Fintype α] (μ : α → ℝ) (hμ_nn : ∀ a, 0 ≤ μ a) (hμ_sum : ∑ a : α, μ a = 1)
    (X : α → QICNLean.ProjectiveHistories p) :
    ((∃ dec : Set.range (eval p t) → QICNLean.ProjectiveHistories p,
        ∀ x, dec ⟨eval p t x, ⟨x, rfl⟩⟩ = x) ↔ Function.Injective (eval p t)) ∧
    let P : α → S t := fun a => eval p t (X a)
    let lawP : S t → ℝ := pushforwardLaw μ P
    let lawXP : α × S t → ℝ := deterministicJoint μ P
    let H_X := discreteEntropy μ
    let H_P := discreteEntropy lawP
    let H_XP := discreteEntropy lawXP
    let H_P_given_X := H_XP - H_X
    let I_P_X := H_P - H_P_given_X
    ((∀ s, 0 ≤ lawP s) ∧ (∑ s : S t, lawP s = 1)) ∧
    ((∀ q, 0 ≤ lawXP q) ∧ (∑ q : α × S t, lawXP q = 1)) ∧
    0 ≤ H_P ∧ H_P_given_X = 0 ∧ I_P_X = H_P := by
  refine ⟨prefix_recovery_iff_injective p t, ?_⟩
  intro P lawP lawXP H_X H_P H_XP H_P_given_X I_P_X
  have hP_nn : ∀ s : S t, 0 ≤ lawP s := fun s =>
    Finset.sum_nonneg fun a _ => by split_ifs <;> [exact hμ_nn a; exact le_rfl]
  have hP_sum : ∑ s : S t, lawP s = 1 := by
    dsimp only [lawP, pushforwardLaw]
    rw [Finset.sum_comm]
    have hinner : ∀ a : α, (∑ s : S t, if P a = s then μ a else 0) = μ a := fun a => by
      rw [Finset.sum_eq_single (P a)]
      · simp
      · intro s _ hne; simp [Ne.symm hne]
      · intro hnot; exact absurd (Finset.mem_univ (P a)) hnot
    simp only [hinner]
    exact hμ_sum
  have hXP_nn : ∀ q : α × S t, 0 ≤ lawXP q := fun q => by
    dsimp only [lawXP, deterministicJoint]
    split_ifs <;> [exact hμ_nn q.1; exact le_rfl]
  have hXP_sum : ∑ q : α × S t, lawXP q = 1 := by
    dsimp only [lawXP, deterministicJoint]
    rw [Fintype.sum_prod_type]
    have hinner : ∀ a : α, (∑ s : S t, if s = P a then μ a else 0) = μ a := fun a => by
      rw [Finset.sum_eq_single (P a)]
      · simp
      · intro s _ hne; simp [hne]
      · intro hnot; exact absurd (Finset.mem_univ (P a)) hnot
    simp only [hinner]
    exact hμ_sum
  have hHP_nn : 0 ≤ H_P := discreteEntropy_nonneg hP_nn hP_sum
  have hjoint : H_XP = H_X := deterministic_joint_entropy_eq μ P
  exact ⟨⟨hP_nn, hP_sum⟩, ⟨hXP_nn, hXP_sum⟩, hHP_nn, by linarith, by linarith⟩

/-- General measurable probability-space witness for `paper1:theorem:thm-info-isolation`:
on ANY probability space `(Ω, μ)` and ANY random projective history `X : Ω → ProjectiveHistories p`
whose finite-valued canonical prefix `P ω = eval p t (X ω)` has measurable fibers in `S t`,
the induced finite prefix law `pLaw s = (μ (P ⁻¹' {s})).toReal` is a valid probability law with
`0 ≤ H(P)`, pointwise conditional entropy `H(P | X = X ω) = 0`, expected conditional entropy
`H(P | X) = ∫ ω, H(P | X = X ω) ∂μ = 0`, and `I(P; X) = H(P) - H(P | X) = H(P)`. -/
theorem thm_info_isolation_measurable {S : ℕ → Type u} (p : (n : ℕ) → S (n + 1) → S n) (t : ℕ)
    [Fintype (S t)] [DecidableEq (S t)]
    {Ω : Type*} [MeasurableSpace Ω] (μ : Measure Ω) [IsProbabilityMeasure μ]
    (X : Ω → QICNLean.ProjectiveHistories p)
    (hmeas : ∀ s : S t, MeasurableSet ((fun ω => eval p t (X ω)) ⁻¹' {s})) :
    let P : Ω → S t := fun ω => eval p t (X ω)
    let pLaw : S t → ℝ := fun s => (μ (P ⁻¹' {s})).toReal
    let condEnt : Ω → ℝ := fun ω => ∑ s : S t, shannonTerm (if P ω = s then 1 else 0)
    let H_P : ℝ := discreteEntropy pLaw
    let H_P_given_X : ℝ := ∫ ω, condEnt ω ∂μ
    let I_P_X : ℝ := H_P - H_P_given_X
    ((∀ s : S t, 0 ≤ pLaw s) ∧ (∑ s : S t, pLaw s = 1)) ∧
    0 ≤ H_P ∧ (∀ ω : Ω, condEnt ω = 0) ∧ H_P_given_X = 0 ∧ I_P_X = H_P := by
  intro P pLaw condEnt H_P H_P_given_X I_P_X
  have hp_nn : ∀ s : S t, 0 ≤ pLaw s := fun _ => ENNReal.toReal_nonneg
  have hdisj : Set.PairwiseDisjoint (↑(Finset.univ : Finset (S t))) (fun s => P ⁻¹' {s}) := by
    intro s₁ _ s₂ _ hne
    refine Set.disjoint_left.mpr fun ω h1 h2 => ?_
    exact hne ((Set.mem_singleton_iff.mp h1).symm.trans (Set.mem_singleton_iff.mp h2))
  have hunion : (⋃ s ∈ (Finset.univ : Finset (S t)), P ⁻¹' {s}) = Set.univ := by
    ext ω; simp
  have hμ_sum_e : (∑ s : S t, μ (P ⁻¹' {s})) = 1 := by
    have hbi := measure_biUnion_finset (μ := μ) hdisj (fun s _ => hmeas s)
    rw [hunion, IsProbabilityMeasure.measure_univ] at hbi
    exact hbi.symm
  have hp_sum : ∑ s : S t, pLaw s = 1 := by
    dsimp only [pLaw]
    rw [← ENNReal.toReal_sum (fun s _ => measure_ne_top μ _), hμ_sum_e, ENNReal.toReal_one]
  have hHP_nn : 0 ≤ H_P := discreteEntropy_nonneg hp_nn hp_sum
  have hcond0 : ∀ ω : Ω, condEnt ω = 0 := fun ω => by
    dsimp only [condEnt]
    refine Finset.sum_eq_zero fun s _ => ?_
    split_ifs
    · exact shannonTerm_one
    · exact shannonTerm_zero
  have hint0 : H_P_given_X = 0 := by
    dsimp only [H_P_given_X]
    have hfun : condEnt = fun _ => (0 : ℝ) := funext hcond0
    rw [hfun, integral_zero]
  exact ⟨⟨hp_nn, hp_sum⟩, hHP_nn, hcond0, hint0, by linarith⟩

end InfoIsolation

end
end QICNLean.P0C.AtomicityCantorWedgeAndInfo
