import QICNLean.QICNConvexProjection
import QICNLean.QICNParametricContraction
import QICNLean.QICNBaseSufficiency
import Mathlib.Analysis.InnerProductSpace.Projection.Submodule
import Mathlib.Topology.MetricSpace.HausdorffDistance

/-!
Copyright (c) 2026 QICN-FRAMEWORK. All rights reserved.

# Variational Characterization of H5 and Quantitative Non-Collapse

Mechanizes BaseCore Section 1 (subsection "Variational criteria for partial convex
intersections"):
- `basecore:theorem:thm-variational-h5-equivalence`
- `basecore:theorem:thm-variational-quantitative-noncollapse`
- `basecore:corollary:cor-partial-regime-orthogonal-forcing`
- `basecore:proposition:prop-normal-cone-collapse-control`

All general theorems operate on arbitrary complete real Hilbert spaces `H`, nonempty
closed convex sets `C ⊆ H`, and compact parameter spaces `U` with continuous forcing
`Γ : U → H`, without assuming `SubspaceDichotomy` or finite dimensionality.
-/

namespace QICNLean.VariationalH5

open Set Metric Filter

noncomputable section

section GeneralHilbert

variable {H U : Type*} [NormedAddCommGroup H] [InnerProductSpace ℝ H]

/-- The normal cone `N_C(c) = {v ∈ H | ∀ y ∈ C, ⟨v, y - c⟩ ≤ 0}` at `c`. -/
def NormalCone (C : Set H) (c : H) : Set H :=
  {v : H | ∀ y ∈ C, inner ℝ v (y - c) ≤ 0}

/-- The unprojected affine displacement `v_u(x) = (K - Id) x + Γ u = K x + Γ u - x`. -/
def displacement (K : H →L[ℝ] H) (Γ : U → H) (u : U) (x : H) : H :=
  K x - x + Γ u

theorem displacement_eq (K : H →L[ℝ] H) (Γ : U → H) (u : U) (x : H) :
    displacement K Γ u x = K x + Γ u - x := by
  unfold displacement
  abel

/-- `thm:variational-h5-equivalence` (pointwise equivalence):
for `c ∈ C`, `T_u(c) = c ↔ v_u(c) ∈ N_C(c)`. -/
theorem projectedAffineMap_fixed_iff_normalCone
    [CompleteSpace H]
    (C : Set H) (hne : C.Nonempty) (hs : IsClosed C) (hc : Convex ℝ C)
    (K : H →L[ℝ] H) (Γ : U → H) (u : U) {c : H} (hcC : c ∈ C) :
    QICNLean.projectedAffineMap C hne hs.isComplete hc K (Γ u) c = c ↔
      displacement K Γ u c ∈ NormalCone C c := by
  let z : H := K c + Γ u
  have hdisp : displacement K Γ u c = z - c := displacement_eq K Γ u c
  constructor
  · intro hfix
    rw [hdisp]
    intro y hy
    have hvar := QICNLean.convexProjection_variational hne hs.isComplete hc z y hy
    change QICNLean.convexProjection C hne hs.isComplete hc z = c at hfix
    rw [hfix] at hvar
    exact hvar
  · intro hnc
    rw [hdisp] at hnc
    have hmin_c : ‖z - c‖ = ⨅ w : C, ‖z - (w : H)‖ :=
      (norm_eq_iInf_iff_real_inner_le_zero hc hcC).mpr hnc
    have hmin_p := QICNLean.convexProjection_minimizes hne hs.isComplete hc z
    have hp_mem := QICNLean.convexProjection_mem hne hs.isComplete hc z
    exact QICNLean.convex_minimizer_unique hc hp_mem hcC hmin_p hmin_c

/-- `thm:variational-h5-equivalence` (H5 characterization):
H5 holds for any subset `N ⊆ H` if and only if `v_u(c) ∉ N_C(c)` for every
`(u, c) ∈ U × (C ∩ N)`. Constants outside `C` can never be fixed points. -/
theorem h5_iff_outside_normalCone
    [CompleteSpace H]
    (C N : Set H) (hne : C.Nonempty) (hs : IsClosed C) (hc : Convex ℝ C)
    (K : H →L[ℝ] H) (Γ : U → H) :
    (∀ u : U, ∀ c ∈ N, QICNLean.projectedAffineMap C hne hs.isComplete hc K (Γ u) c ≠ c) ↔
      (∀ u : U, ∀ c ∈ C ∩ N, displacement K Γ u c ∉ NormalCone C c) := by
  constructor
  · intro hH5 u c ⟨hcC, hcN⟩ hnc
    exact hH5 u c hcN ((projectedAffineMap_fixed_iff_normalCone C hne hs hc K Γ u hcC).mpr hnc)
  · intro hout u c hcN hfix
    have hcC : c ∈ C := by
      have hmem := QICNLean.convexProjection_mem hne hs.isComplete hc (K c + Γ u)
      change QICNLean.projectedAffineMap C hne hs.isComplete hc K (Γ u) c ∈ C at hmem
      rwa [hfix] at hmem
    exact hout u c ⟨hcC, hcN⟩
      ((projectedAffineMap_fixed_iff_normalCone C hne hs hc K Γ u hcC).mp hfix)

/-- Projection fixes every element already in `C`. -/
theorem convexProjection_eq_self_of_mem
    [CompleteSpace H]
    {C : Set H} (hne : C.Nonempty) (hs : IsClosed C) (hc : Convex ℝ C)
    {z : H} (hz : z ∈ C) :
    QICNLean.convexProjection C hne hs.isComplete hc z = z := by
  have hmin_z : ‖z - z‖ = ⨅ w : C, ‖z - (w : H)‖ := by
    refine (norm_eq_iInf_iff_real_inner_le_zero hc hz).mpr ?_
    intro y _
    simp
  exact QICNLean.convex_minimizer_unique hc
    (QICNLean.convexProjection_mem hne hs.isComplete hc z) hz
    (QICNLean.convexProjection_minimizes hne hs.isComplete hc z) hmin_z

/-- Pointwise fixed-point displacement and residual bound from any basepoint `z₀ ∈ C`. -/
theorem fixedPoint_and_residual_bound
    [CompleteSpace H]
    (C : Set H) (hne : C.Nonempty) (hs : IsClosed C) (hc : Convex ℝ C)
    (K : H →L[ℝ] H) (hK : ‖K‖ < 1) (Γ : U → H) (u : U)
    {z₀ : H} (hz₀ : z₀ ∈ C) :
    let p := QICNLean.projectedAffineFixedPoint C hne hs.isComplete hc K hK (Γ u)
    (1 - ‖K‖) * ‖p - z₀‖ ≤ ‖displacement K Γ u z₀‖ ∧
      ‖displacement K Γ u p‖ ≤ ‖displacement K Γ u z₀‖ / (1 - ‖K‖) := by
  intro p
  have hp_fix : QICNLean.projectedAffineMap C hne hs.isComplete hc K (Γ u) p = p :=
    (QICNLean.projectedAffineMap_contracting C hne hs.isComplete hc K hK (Γ u)).fixedPoint_isFixedPt
  have h1q : 0 < 1 - ‖K‖ := sub_pos.mpr hK
  -- Step 1: ‖T_u z₀ - z₀‖ ≤ ‖v_u z₀‖ since P(z₀) = z₀ and P is 1-Lipschitz
  have hstep : ‖QICNLean.projectedAffineMap C hne hs.isComplete hc K (Γ u) z₀ - z₀‖ ≤
      ‖displacement K Γ u z₀‖ := by
    have hproj := (QICNLean.convexProjection_lipschitz C hne hs.isComplete hc).dist_le_mul
      (K z₀ + Γ u) z₀
    rw [convexProjection_eq_self_of_mem hne hs hc hz₀] at hproj
    simpa only [QICNLean.projectedAffineMap, dist_eq_norm, NNReal.coe_one, one_mul,
      displacement_eq] using hproj
  -- Step 2: (1 - ‖K‖) ‖p - z₀‖ ≤ ‖T_u z₀ - z₀‖
  have hlip := ParametricContraction.closed_projected_affine_contraction C hne hs hc K hK (Γ u) p z₀
  rw [hp_fix] at hlip
  have htri : ‖p - z₀‖ ≤
      ‖p - QICNLean.projectedAffineMap C hne hs.isComplete hc K (Γ u) z₀‖ +
        ‖QICNLean.projectedAffineMap C hne hs.isComplete hc K (Γ u) z₀ - z₀‖ := by
    calc
      ‖p - z₀‖ = ‖(p - QICNLean.projectedAffineMap C hne hs.isComplete hc K (Γ u) z₀) +
          (QICNLean.projectedAffineMap C hne hs.isComplete hc K (Γ u) z₀ - z₀)‖ := by abel_nf
      _ ≤ _ := norm_add_le _ _
  have hdist : (1 - ‖K‖) * ‖p - z₀‖ ≤ ‖displacement K Γ u z₀‖ := by nlinarith
  -- Step 3: ‖v_u(p)‖ = ‖(K p + Γ u) - P(K p + Γ u)‖ ≤ ‖K p + Γ u - z₀‖ ≤ ‖K‖ ‖p - z₀‖ + ‖v_u(z₀)‖
  have hmin : ‖displacement K Γ u p‖ ≤ ‖K p + Γ u - z₀‖ := by
    rw [displacement_eq]
    have hminim := QICNLean.convexProjection_minimizes hne hs.isComplete hc (K p + Γ u)
    change ‖K p + Γ u - QICNLean.projectedAffineMap C hne hs.isComplete hc K (Γ u) p‖ =
      ⨅ w : C, ‖K p + Γ u - (w : H)‖ at hminim
    rw [hp_fix] at hminim
    rw [hminim]
    have hbb : BddBelow (Set.range (fun w : C => ‖K p + Γ u - (w : H)‖)) :=
      ⟨0, by rintro _ ⟨w, rfl⟩; exact norm_nonneg _⟩
    exact ciInf_le hbb ⟨z₀, hz₀⟩
  have hsplit : ‖K p + Γ u - z₀‖ ≤ ‖K‖ * ‖p - z₀‖ + ‖displacement K Γ u z₀‖ := by
    have heq : K p + Γ u - z₀ = K (p - z₀) + displacement K Γ u z₀ := by
      rw [map_sub, displacement_eq]
      abel
    rw [heq]
    exact (norm_add_le _ _).trans (add_le_add (K.le_opNorm (p - z₀)) le_rfl)
  have hres : ‖displacement K Γ u p‖ ≤ ‖displacement K Γ u z₀‖ / (1 - ‖K‖) := by
    rw [le_div_iff₀ h1q]
    have hmul : ‖K‖ * ((1 - ‖K‖) * ‖p - z₀‖) ≤ ‖K‖ * ‖displacement K Γ u z₀‖ :=
      mul_le_mul_of_nonneg_left hdist (norm_nonneg K)
    have hle := hmin.trans hsplit
    nlinarith
  exact ⟨hdist, hres⟩

/-- Pointwise admissible-direction distance lower bound at fixed `(u, c)`. -/
theorem admissible_direction_pointwise_bound
    [CompleteSpace H]
    (C : Set H) (hne : C.Nonempty) (hs : IsClosed C) (hc : Convex ℝ C)
    (K : H →L[ℝ] H) (hK : ‖K‖ < 1) (Γ : U → H) (u : U)
    {c y : H} {R α M : ℝ}
    (hyC : y ∈ C) (hR : ‖y - c‖ ≤ R) (hR0 : 0 ≤ R)
    (hpair : α ≤ inner ℝ (displacement K Γ u c) (y - c))
    (hM : ‖displacement K Γ u (QICNLean.projectedAffineFixedPoint C hne hs.isComplete hc K hK (Γ u))‖ ≤ M) :
    let p := QICNLean.projectedAffineFixedPoint C hne hs.isComplete hc K hK (Γ u)
    α ≤ ((1 + ‖K‖) * R + M) * ‖p - c‖ := by
  intro p
  have hp_fix : QICNLean.projectedAffineMap C hne hs.isComplete hc K (Γ u) p = p :=
    (QICNLean.projectedAffineMap_contracting C hne hs.isComplete hc K hK (Γ u)).fixedPoint_isFixedPt
  have hpC : p ∈ C := by
    have hmem := QICNLean.convexProjection_mem hne hs.isComplete hc (K p + Γ u)
    change QICNLean.projectedAffineMap C hne hs.isComplete hc K (Γ u) p ∈ C at hmem
    rwa [hp_fix] at hmem
  have hnc : displacement K Γ u p ∈ NormalCone C p :=
    (projectedAffineMap_fixed_iff_normalCone C hne hs hc K Γ u hpC).mp hp_fix
  have hterm2 : inner ℝ (displacement K Γ u p) (y - p) ≤ 0 := hnc y hyC
  have hdecomp :
      inner ℝ (displacement K Γ u c) (y - c) =
        inner ℝ (displacement K Γ u c - displacement K Γ u p) (y - c) +
          inner ℝ (displacement K Γ u p) (y - p) +
          inner ℝ (displacement K Γ u p) (p - c) := by
    have h1 : y - c = (y - p) + (p - c) := by abel
    have h2 : displacement K Γ u c =
        (displacement K Γ u c - displacement K Γ u p) + displacement K Γ u p := by abel
    have hsplit1 :
        inner ℝ (displacement K Γ u c) (y - c) =
          inner ℝ (displacement K Γ u c - displacement K Γ u p) (y - c) +
            inner ℝ (displacement K Γ u p) (y - c) := by
      conv_lhs => rw [h2]
      rw [inner_add_left]
    have hsplit2 :
        inner ℝ (displacement K Γ u p) (y - c) =
          inner ℝ (displacement K Γ u p) (y - p) + inner ℝ (displacement K Γ u p) (p - c) := by
      rw [h1, inner_add_right]
    linarith
  have hdiff_eq : displacement K Γ u c - displacement K Γ u p = (p - c) - K (p - c) := by
    rw [displacement_eq, displacement_eq, map_sub]
    abel
  have hdiff_norm : ‖displacement K Γ u c - displacement K Γ u p‖ ≤ (1 + ‖K‖) * ‖p - c‖ := by
    rw [hdiff_eq]
    calc
      ‖(p - c) - K (p - c)‖ ≤ ‖p - c‖ + ‖K (p - c)‖ := norm_sub_le _ _
      _ ≤ ‖p - c‖ + ‖K‖ * ‖p - c‖ := add_le_add le_rfl (K.le_opNorm _)
      _ = (1 + ‖K‖) * ‖p - c‖ := by ring
  have hterm1 :
      inner ℝ (displacement K Γ u c - displacement K Γ u p) (y - c) ≤
        (1 + ‖K‖) * R * ‖p - c‖ := by
    calc
      inner ℝ (displacement K Γ u c - displacement K Γ u p) (y - c)
          ≤ ‖displacement K Γ u c - displacement K Γ u p‖ * ‖y - c‖ := real_inner_le_norm _ _
      _ ≤ ((1 + ‖K‖) * ‖p - c‖) * R :=
          mul_le_mul hdiff_norm hR (norm_nonneg _)
            (mul_nonneg (by positivity) (norm_nonneg _))
      _ = (1 + ‖K‖) * R * ‖p - c‖ := by ring
  have hterm3 : inner ℝ (displacement K Γ u p) (p - c) ≤ M * ‖p - c‖ := by
    calc
      inner ℝ (displacement K Γ u p) (p - c)
          ≤ ‖displacement K Γ u p‖ * ‖p - c‖ := real_inner_le_norm _ _
      _ ≤ M * ‖p - c‖ := mul_le_mul_of_nonneg_right hM (norm_nonneg _)
  nlinarith

/-- Continuity of the residual norm `u ↦ ‖v_u(p_u)‖`. -/
theorem continuous_equilibrium_residual_norm
    [CompleteSpace H] [TopologicalSpace U]
    (C : Set H) (hne : C.Nonempty) (hs : IsClosed C) (hc : Convex ℝ C)
    (K : H →L[ℝ] H) (hK : ‖K‖ < 1) (Γ : U → H) (hΓ : Continuous Γ) :
    Continuous (fun u : U =>
      ‖displacement K Γ u
        (QICNLean.projectedAffineFixedPoint C hne hs.isComplete hc K hK (Γ u))‖) := by
  have hp_cont : Continuous (fun u : U =>
      QICNLean.projectedAffineFixedPoint C hne hs.isComplete hc K hK (Γ u)) :=
    (QICNLean.projectedAffineFixedPoint_lipschitz C hne hs.isComplete hc K hK).continuous.comp hΓ
  have hdisp_cont : Continuous (fun u : U =>
      displacement K Γ u
        (QICNLean.projectedAffineFixedPoint C hne hs.isComplete hc K hK (Γ u))) := by
    unfold displacement
    exact ((K.continuous.comp hp_cont).sub hp_cont).add hΓ
  exact hdisp_cont.norm

/-- `thm:variational-quantitative-noncollapse` (complete theorem):
under H1--H4 with nonempty compact `U` and nonempty `D = C ∩ N` (for any closed `N`),
the uniform admissible-direction test implies:
(1) H5 (`∀ u, ∀ c ∈ N, T_u c ≠ c`),
(2) explicit distance bound `Metric.infDist (f_u*) D ≥ α / ((1 + ‖K‖) R + M)` with
    `M = ⨆ u, ‖v_u(f_u*)‖`,
(3) explicit basepoint estimate `M ≤ (⨆ u, ‖v_u(z₀)‖) / (1 - ‖K‖)` for every `z₀ ∈ C`,
(4) uniform strictly positive distance `∃ δ > 0, ∀ u, δ ≤ Metric.infDist (f_u*) N`
    from the entire closed set `N`. -/
theorem variational_quantitative_noncollapse
    [CompleteSpace H] [PseudoMetricSpace U] [CompactSpace U] [Nonempty U]
    (C N : Set H) (hne : C.Nonempty) (hs : IsClosed C) (hc : Convex ℝ C)
    (hN_closed : IsClosed N) (hD_ne : (C ∩ N).Nonempty)
    (K : H →L[ℝ] H) (hK : ‖K‖ < 1) (Γ : U → H) (hΓ : Continuous Γ)
    {R α : ℝ} (hR : 0 < R) (hα : 0 < α)
    (htest : ∀ u : U, ∀ c ∈ C ∩ N,
      ∃ y ∈ C, ‖y - c‖ ≤ R ∧ α ≤ inner ℝ (displacement K Γ u c) (y - c)) :
    let p := fun u : U => QICNLean.projectedAffineFixedPoint C hne hs.isComplete hc K hK (Γ u)
    let M : ℝ := ⨆ u : U, ‖displacement K Γ u (p u)‖
    (∀ u : U, ∀ c ∈ N, QICNLean.projectedAffineMap C hne hs.isComplete hc K (Γ u) c ≠ c) ∧
    (∀ u : U, α / ((1 + ‖K‖) * R + M) ≤ Metric.infDist (p u) (C ∩ N)) ∧
    (∀ z₀ ∈ C, M ≤ (⨆ u : U, ‖displacement K Γ u z₀‖) / (1 - ‖K‖)) ∧
    (∃ δ > 0, ∀ u : U, δ ≤ Metric.infDist (p u) N) := by
  intro p M
  have h1q : 0 < 1 - ‖K‖ := sub_pos.mpr hK
  -- Boundedness of u ↦ ‖v_u(p u)‖ on compact U
  have hres_cont : Continuous (fun u : U => ‖displacement K Γ u (p u)‖) :=
    continuous_equilibrium_residual_norm C hne hs hc K hK Γ hΓ
  have hres_bdd : BddAbove (Set.range (fun u : U => ‖displacement K Γ u (p u)‖)) :=
    (isCompact_range hres_cont).bddAbove
  have hM_ge : ∀ u : U, ‖displacement K Γ u (p u)‖ ≤ M := fun u => le_ciSup hres_bdd u
  have hM_nonneg : 0 ≤ M := by
    obtain ⟨u₀⟩ := (inferInstance : Nonempty U)
    exact (norm_nonneg _).trans (hM_ge u₀)
  have hden_pos : 0 < (1 + ‖K‖) * R + M := by
    have h1 : 0 < (1 + ‖K‖) * R := mul_pos (by positivity) hR
    linarith
  -- (1) H5
  have hH5 : ∀ u : U, ∀ c ∈ N,
      QICNLean.projectedAffineMap C hne hs.isComplete hc K (Γ u) c ≠ c := by
    refine (h5_iff_outside_normalCone C N hne hs hc K Γ).mpr ?_
    intro u c hcD hnc
    obtain ⟨y, hyC, _, hpair⟩ := htest u c hcD
    have hle : inner ℝ (displacement K Γ u c) (y - c) ≤ 0 := hnc y hyC
    linarith
  -- (2) Quantitative distance bound to D = C ∩ N
  have hdist_D : ∀ u : U, α / ((1 + ‖K‖) * R + M) ≤ Metric.infDist (p u) (C ∩ N) := by
    intro u
    refine (Metric.le_infDist hD_ne).mpr ?_
    intro c hcD
    obtain ⟨y, hyC, hRy, hpair⟩ := htest u c hcD
    have hbound := admissible_direction_pointwise_bound C hne hs hc K hK Γ u
      hyC hRy hR.le hpair (hM_ge u)
    rw [div_le_iff₀ hden_pos, dist_eq_norm]
    linarith
  -- (3) Explicit basepoint bound for M
  have hbase : ∀ z₀ ∈ C, M ≤ (⨆ u : U, ‖displacement K Γ u z₀‖) / (1 - ‖K‖) := by
    intro z₀ hz₀
    have hz_cont : Continuous (fun u : U => ‖displacement K Γ u z₀‖) := by
      have : Continuous (fun u : U => displacement K Γ u z₀) := by
        unfold displacement
        exact continuous_const.add hΓ
      exact this.norm
    have hz_bdd : BddAbove (Set.range (fun u : U => ‖displacement K Γ u z₀‖)) :=
      (isCompact_range hz_cont).bddAbove
    refine ciSup_le fun u => ?_
    have hpt := (fixedPoint_and_residual_bound C hne hs hc K hK Γ u hz₀).2
    exact hpt.trans (div_le_div_of_nonneg_right (le_ciSup hz_bdd u) h1q.le)
  -- (4) Uniform strictly positive separation from closed N
  have hN_ne : N.Nonempty := hD_ne.mono Set.inter_subset_right
  have hp_cont : Continuous p :=
    (QICNLean.projectedAffineFixedPoint_lipschitz C hne hs.isComplete hc K hK).continuous.comp hΓ
  have hinf_cont : Continuous (fun u : U => Metric.infDist (p u) N) :=
    (Metric.continuous_infDist_pt N).comp hp_cont
  obtain ⟨u_min, _, hu_min⟩ := isCompact_univ.exists_isMinOn Set.univ_nonempty hinf_cont.continuousOn
  have hp_not_N : p u_min ∉ N := by
    intro hmem
    exact hH5 u_min (p u_min) hmem
      ((QICNLean.projectedAffineMap_contracting C hne hs.isComplete hc K hK (Γ u_min)).fixedPoint_isFixedPt)
  have hδ_pos : 0 < Metric.infDist (p u_min) N :=
    (hN_closed.notMem_iff_infDist_pos hN_ne).mp hp_not_N
  refine ⟨hH5, hdist_D, hbase, ⟨Metric.infDist (p u_min) N, hδ_pos, fun u => hu_min (Set.mem_univ u)⟩⟩

/-- `cor:partial-regime-orthogonal-forcing`:
if every `c ∈ C ∩ N` admits a transverse ball of radius `r₀ > 0` in `Nᗮ` inside `C`,
and `‖P_{Nᗮ}(K c + Γ u)‖ ≥ μ > 0`, then the admissible-direction test holds with
`R = r₀` and `α = r₀ * μ`, so `variational_quantitative_noncollapse` applies directly. -/
theorem partial_regime_orthogonal_forcing
    [CompleteSpace H] [PseudoMetricSpace U] [CompactSpace U] [Nonempty U]
    (C : Set H) (N : Submodule ℝ H) [CompleteSpace N]
    (hne : C.Nonempty) (hs : IsClosed C) (hc : Convex ℝ C)
    (hD_ne : (C ∩ (N : Set H)).Nonempty)
    (K : H →L[ℝ] H) (hK : ‖K‖ < 1) (Γ : U → H) (hΓ : Continuous Γ)
    {r₀ μ : ℝ} (hr₀ : 0 < r₀) (hμ : 0 < μ)
    (htube : ∀ c ∈ C ∩ (N : Set H), ∀ h : H, h ∈ Nᗮ → ‖h‖ ≤ r₀ → c + h ∈ C)
    (hforce : ∀ u : U, ∀ c ∈ C ∩ (N : Set H), μ ≤ ‖Nᗮ.starProjection (K c + Γ u)‖) :
    let p := fun u : U => QICNLean.projectedAffineFixedPoint C hne hs.isComplete hc K hK (Γ u)
    let M : ℝ := ⨆ u : U, ‖displacement K Γ u (p u)‖
    (∀ u : U, ∀ c ∈ (N : Set H), QICNLean.projectedAffineMap C hne hs.isComplete hc K (Γ u) c ≠ c) ∧
    (∀ u : U, (r₀ * μ) / ((1 + ‖K‖) * r₀ + M) ≤ Metric.infDist (p u) (C ∩ (N : Set H))) ∧
    (∀ z₀ ∈ C, M ≤ (⨆ u : U, ‖displacement K Γ u z₀‖) / (1 - ‖K‖)) ∧
    (∃ δ > 0, ∀ u : U, δ ≤ Metric.infDist (p u) (N : Set H)) := by
  have hN_closed : IsClosed (N : Set H) :=
    (completeSpace_coe_iff_isComplete.mp inferInstance).isClosed
  refine variational_quantitative_noncollapse C (N : Set H) hne hs hc hN_closed hD_ne
    K hK Γ hΓ hr₀ (mul_pos hr₀ hμ) ?_
  intro u c hcD
  let g : H := Nᗮ.starProjection (K c + Γ u)
  have hg_mem : g ∈ Nᗮ := Submodule.starProjection_apply_mem Nᗮ (K c + Γ u)
  have hg_norm_ge : μ ≤ ‖g‖ := hforce u c hcD
  have hg_pos : 0 < ‖g‖ := lt_of_lt_of_le hμ hg_norm_ge
  let h : H := (r₀ / ‖g‖) • g
  have hh_mem : h ∈ Nᗮ := Nᗮ.smul_mem (r₀ / ‖g‖) hg_mem
  have hh_norm : ‖h‖ = r₀ := by
    rw [norm_smul, Real.norm_eq_abs, abs_of_pos (div_pos hr₀ hg_pos), div_mul_cancel₀ r₀ hg_pos.ne']
  refine ⟨c + h, htube c hcD h hh_mem hh_norm.le, by simpa [add_sub_cancel_left] using hh_norm.le, ?_⟩
  rw [add_sub_cancel_left, displacement_eq]
  have hc_orth : inner ℝ c h = 0 :=
    (Submodule.mem_orthogonal N h).mp hh_mem c hcD.2
  have hproj_inner : inner ℝ (K c + Γ u) g = ‖g‖ ^ 2 := by
    have hsub : (K c + Γ u) - g ∈ Nᗮᗮ :=
      Submodule.sub_starProjection_mem_orthogonal (K := Nᗮ) (K c + Γ u)
    have horth : inner ℝ ((K c + Γ u) - g) g = 0 := by
      rw [real_inner_comm]
      exact (Submodule.mem_orthogonal Nᗮ ((K c + Γ u) - g)).mp hsub g hg_mem
    rw [inner_sub_left, sub_eq_zero] at horth
    rw [horth, real_inner_self_eq_norm_sq]
  have hpair_eq : inner ℝ (K c + Γ u - c) h = r₀ * ‖g‖ := by
    rw [inner_sub_left, hc_orth, sub_zero]
    change inner ℝ (K c + Γ u) ((r₀ / ‖g‖) • g) = r₀ * ‖g‖
    rw [inner_smul_right, hproj_inner]
    field_simp [hg_pos.ne']
  rw [hpair_eq]
  exact mul_le_mul_of_nonneg_left hg_norm_ge hr₀.le

/-- Cylinder specialization `D₀ + {h ∈ Nᗮ | ‖h‖ ≤ r₀}`:
closedness, convexity, intersection with `N` equal to `D₀`, and the transverse tube property. -/
def transverseCylinder (N : Submodule ℝ H) (D₀ : Set H) (r₀ : ℝ) : Set H :=
  {x : H | ∃ c ∈ D₀, ∃ h ∈ Nᗮ, ‖h‖ ≤ r₀ ∧ x = c + h}

theorem transverseCylinder_properties
    [CompleteSpace H]
    (N : Submodule ℝ H) [CompleteSpace N]
    (D₀ : Set H) (hD₀_sub : D₀ ⊆ (N : Set H))
    (hD₀_ne : D₀.Nonempty) (hD₀_closed : IsClosed D₀) (hD₀_conv : Convex ℝ D₀)
    {r₀ : ℝ} (hr₀ : 0 ≤ r₀) :
    let C := transverseCylinder N D₀ r₀
    C.Nonempty ∧ IsClosed C ∧ Convex ℝ C ∧
      (C ∩ (N : Set H) = D₀) ∧
      (∀ c ∈ C ∩ (N : Set H), ∀ h : H, h ∈ Nᗮ → ‖h‖ ≤ r₀ → c + h ∈ C) := by
  intro C
  -- Characterize C via orthogonal projections onto N and Nᗮ
  have hchar : ∀ x : H, x ∈ C ↔ (N.starProjection x ∈ D₀ ∧ ‖Nᗮ.starProjection x‖ ≤ r₀) := by
    intro x
    constructor
    · rintro ⟨c, hcD₀, h, hh_orth, hh_le, rfl⟩
      have hcN : c ∈ N := hD₀_sub hcD₀
      have hPN_c : N.starProjection c = c := Submodule.starProjection_eq_self_iff.mpr hcN
      have hPN_h : N.starProjection h = 0 :=
        (Submodule.starProjection_apply_eq_zero_iff N).mpr hh_orth
      have hPP_c : Nᗮ.starProjection c = 0 :=
        (Submodule.starProjection_apply_eq_zero_iff Nᗮ).mpr
          (Submodule.le_orthogonal_orthogonal N hcN)
      have hPP_h : Nᗮ.starProjection h = h := Submodule.starProjection_eq_self_iff.mpr hh_orth
      rw [map_add, hPN_c, hPN_h, add_zero, map_add, hPP_c, hPP_h, zero_add]
      exact ⟨hcD₀, hh_le⟩
    · rintro ⟨hPN, hPP⟩
      refine ⟨N.starProjection x, hPN, Nᗮ.starProjection x,
        Submodule.starProjection_apply_mem Nᗮ x, hPP, ?_⟩
      exact (Submodule.starProjection_add_starProjection_orthogonal x).symm
  have hC_ne : C.Nonempty := by
    obtain ⟨c, hc⟩ := hD₀_ne
    exact ⟨c, c, hc, 0, Nᗮ.zero_mem, by simpa using hr₀, by simp⟩
  have hC_closed : IsClosed C := by
    have heq : C = (N.starProjection ⁻¹' D₀) ∩ ((fun x => ‖Nᗮ.starProjection x‖) ⁻¹' Iic r₀) := by
      ext x
      exact hchar x
    rw [heq]
    exact (hD₀_closed.preimage N.starProjection.continuous).inter
      (isClosed_Iic.preimage (Nᗮ.starProjection.continuous.norm))
  have hC_conv : Convex ℝ C := by
    intro x hx y hy a b ha hb hab
    rw [hchar] at hx hy ⊢
    rw [map_add, map_smul, map_smul, map_add, map_smul, map_smul]
    refine ⟨hD₀_conv hx.1 hy.1 ha hb hab, ?_⟩
    calc
      ‖a • Nᗮ.starProjection x + b • Nᗮ.starProjection y‖
          ≤ ‖a • Nᗮ.starProjection x‖ + ‖b • Nᗮ.starProjection y‖ := norm_add_le _ _
      _ = a * ‖Nᗮ.starProjection x‖ + b * ‖Nᗮ.starProjection y‖ := by
          rw [norm_smul, norm_smul, Real.norm_of_nonneg ha, Real.norm_of_nonneg hb]
      _ ≤ a * r₀ + b * r₀ := add_le_add
          (mul_le_mul_of_nonneg_left hx.2 ha) (mul_le_mul_of_nonneg_left hy.2 hb)
      _ = r₀ := by nlinarith
  have hC_inter : C ∩ (N : Set H) = D₀ := by
    ext x
    constructor
    · rintro ⟨hxC, hxN⟩
      have h1 := (hchar x).mp hxC
      have hself : N.starProjection x = x := Submodule.starProjection_eq_self_iff.mpr hxN
      rw [hself] at h1
      exact h1.1
    · intro hxD₀
      exact ⟨⟨x, hxD₀, 0, Nᗮ.zero_mem, by simpa using hr₀, by simp⟩, hD₀_sub hxD₀⟩
  have hC_tube : ∀ c ∈ C ∩ (N : Set H), ∀ h : H, h ∈ Nᗮ → ‖h‖ ≤ r₀ → c + h ∈ C := by
    intro c hc h hh hh_le
    rw [hC_inter] at hc
    exact ⟨c, hc, h, hh, hh_le, rfl⟩
  exact ⟨hC_ne, hC_closed, hC_conv, hC_inter, hC_tube⟩

end GeneralHilbert

section ActiveFaceControl

abbrev R2 := EuclideanSpace ℝ (Fin 2)

/-- The unit square `[0,1]² ⊂ ℝ²`. -/
def unitSquare : Set R2 :=
  {x : R2 | x 0 ∈ Icc (0 : ℝ) 1 ∧ x 1 ∈ Icc (0 : ℝ) 1}

/-- The diagonal constant subspace `N = {(t, t) : t ∈ ℝ} ⊂ ℝ²`. -/
def diagVec : R2 := WithLp.equiv 2 (Fin 2 → ℝ) |>.symm ![1, 1]

def diagSubspace : Submodule ℝ R2 :=
  Submodule.span ℝ ({diagVec} : Set R2)

def mkR2 (a b : ℝ) : R2 := (WithLp.equiv 2 (Fin 2 → ℝ)).symm ![a, b]

@[simp] theorem mkR2_zero (a b : ℝ) : mkR2 a b 0 = a := rfl
@[simp] theorem mkR2_one (a b : ℝ) : mkR2 a b 1 = b := rfl

theorem mem_diagSubspace_iff (x : R2) : x ∈ diagSubspace ↔ x 0 = x 1 := by
  constructor
  · intro hx
    rw [diagSubspace, Submodule.mem_span_singleton] at hx
    rcases hx with ⟨t, rfl⟩
    simp [diagVec]
  · intro h
    rw [diagSubspace, Submodule.mem_span_singleton]
    refine ⟨x 0, ?_⟩
    ext i
    fin_cases i
    · simp [diagVec]
    · simp [diagVec, h]

theorem unitSquare_nonempty : unitSquare.Nonempty :=
  ⟨0, ⟨⟨le_rfl, zero_le_one⟩, ⟨le_rfl, zero_le_one⟩⟩⟩

theorem unitSquare_closed : IsClosed unitSquare := by
  have heq : unitSquare =
      ((fun x : R2 => x 0) ⁻¹' Icc 0 1) ∩ ((fun x : R2 => x 1) ⁻¹' Icc 0 1) := rfl
  rw [heq]
  exact (isClosed_Icc.preimage (EuclideanSpace.proj (0 : Fin 2)).continuous).inter
    (isClosed_Icc.preimage (EuclideanSpace.proj (1 : Fin 2)).continuous)

theorem unitSquare_convex : Convex ℝ unitSquare := by
  intro x hx y hy a b ha hb hab
  refine ⟨⟨?_, ?_⟩, ⟨?_, ?_⟩⟩
  · change 0 ≤ a * x 0 + b * y 0; nlinarith [hx.1.1, hy.1.1]
  · change a * x 0 + b * y 0 ≤ 1; nlinarith [hx.1.2, hy.1.2]
  · change 0 ≤ a * x 1 + b * y 1; nlinarith [hx.2.1, hy.2.1]
  · change a * x 1 + b * y 1 ≤ 1; nlinarith [hx.2.2, hy.2.2]

theorem unitSquare_diag_nonempty : (unitSquare ∩ (diagSubspace : Set R2)).Nonempty :=
  ⟨0, ⟨⟨le_rfl, zero_le_one⟩, ⟨le_rfl, zero_le_one⟩⟩, diagSubspace.zero_mem⟩

theorem unitSquare_diag_ssubset :
    unitSquare ∩ (diagSubspace : Set R2) ⊂ (diagSubspace : Set R2) := by
  refine Set.ssubset_iff_subset_ne.mpr ⟨Set.inter_subset_right, ?_⟩
  intro heq
  have h2 : mkR2 2 2 ∈ (diagSubspace : Set R2) := (mem_diagSubspace_iff _).mpr rfl
  rw [← heq] at h2
  have hle : (2 : ℝ) ≤ 1 := h2.1.1.2
  norm_num at hle

theorem r2_inner_formula (x y : R2) : inner ℝ x y = x 0 * y 0 + x 1 * y 1 := by
  rw [PiLp.inner_apply]
  simp [Fin.sum_univ_two, mul_comm]

theorem r2_norm_sq_formula (x : R2) : ‖x‖ ^ 2 = x 0 ^ 2 + x 1 ^ 2 := by
  rw [← real_inner_self_eq_norm_sq, r2_inner_formula]
  ring

/-- `prop:normal-cone-collapse-control` (complete active-face controls on `[0,1]²`):
1. `D = [0,1]² ∩ N` is a nonempty proper subset of `N`.
2. For `Γ₁ = (-1, 0)` and `K = 0`, the unique equilibrium is `0 ∈ D` (collapsed),
   even though the transverse projection of `Γ₁` onto `Nᗮ` is `(-1/2, 1/2) ≠ 0`.
3. For `Γ₂ = (1, 0)` and `K = 0`, the unique equilibrium is `p = (1, 0)`,
   the admissible-direction theorem with `R = 1, α = 1/2, M = 0` gives
   `Metric.infDist p D ≥ 1/2`, and the exact distance is `1 / √2`, attained at `(1/2, 1/2)`. -/
theorem normal_cone_collapse_control :
    let hne := unitSquare_nonempty
    let hs := unitSquare_closed
    let hc := unitSquare_convex
    let K : R2 →L[ℝ] R2 := 0
    have hK : ‖K‖ < 1 := by simp [K]
    let Γ₁ : Unit → R2 := fun _ => mkR2 (-1) 0
    let Γ₂ : Unit → R2 := fun _ => mkR2 1 0
    let p₁ := QICNLean.projectedAffineFixedPoint unitSquare hne hs.isComplete hc K hK (Γ₁ ())
    let p₂ := QICNLean.projectedAffineFixedPoint unitSquare hne hs.isComplete hc K hK (Γ₂ ())
    let D := unitSquare ∩ (diagSubspace : Set R2)
    D.Nonempty ∧
    D ⊂ (diagSubspace : Set R2) ∧
    (p₁ = 0 ∧ p₁ ∈ D ∧
      diagSubspaceᗮ.starProjection (Γ₁ ()) = mkR2 (-1 / 2) (1 / 2) ∧
      diagSubspaceᗮ.starProjection (Γ₁ ()) ≠ 0) ∧
    (p₂ = mkR2 1 0 ∧
      (1 / 2 : ℝ) ≤ Metric.infDist p₂ D ∧
      Metric.infDist p₂ D = 1 / Real.sqrt 2 ∧
      mkR2 (1 / 2) (1 / 2) ∈ D ∧
      dist p₂ (mkR2 (1 / 2) (1 / 2)) = 1 / Real.sqrt 2) := by
  intro hne hs hc K hK Γ₁ Γ₂ p₁ p₂ D
  have hK_zero : ∀ x : R2, K x = 0 := fun _ => rfl
  -- Part 1: Γ₁ = (-1, 0) collapses to 0 ∈ D
  have hnc1 : displacement K Γ₁ () (0 : R2) ∈ NormalCone unitSquare 0 := by
    intro y hy
    rw [displacement_eq, hK_zero, zero_add, sub_zero, sub_zero, r2_inner_formula]
    have hy0 : 0 ≤ y 0 := hy.1.1
    change (-1 : ℝ) * y 0 + 0 * y 1 ≤ 0
    linarith
  have h0_mem : (0 : R2) ∈ unitSquare := ⟨⟨le_rfl, zero_le_one⟩, ⟨le_rfl, zero_le_one⟩⟩
  have hp1_fix0 : QICNLean.projectedAffineMap unitSquare hne hs.isComplete hc K (Γ₁ ()) 0 = 0 :=
    (projectedAffineMap_fixed_iff_normalCone unitSquare hne hs hc K Γ₁ () h0_mem).mpr hnc1
  have hp1_eq : p₁ = 0 :=
    (ParametricContraction.closed_projected_affine_unique unitSquare hne hs hc K hK (Γ₁ ())).unique
      ((QICNLean.projectedAffineMap_contracting unitSquare hne hs.isComplete hc K hK (Γ₁ ())).fixedPoint_isFixedPt)
      hp1_fix0
  -- Transverse projection of (-1, 0) onto diagSubspaceᗮ is (-1/2, 1/2)
  have htrans1 : diagSubspaceᗮ.starProjection (Γ₁ ()) = mkR2 (-1 / 2) (1 / 2) := by
    have hmem_orth : mkR2 (-1 / 2) (1 / 2) ∈ diagSubspaceᗮ := by
      rw [Submodule.mem_orthogonal]
      intro w hw
      have hweq : w 0 = w 1 := (mem_diagSubspace_iff w).mp hw
      rw [r2_inner_formula]
      simp [mkR2, hweq]
      ring
    have hdiff_diag : Γ₁ () - mkR2 (-1 / 2) (1 / 2) ∈ diagSubspaceᗮᗮ := by
      refine Submodule.le_orthogonal_orthogonal diagSubspace ?_
      rw [mem_diagSubspace_iff]
      change (-1 : ℝ) - (-1 / 2) = 0 - 1 / 2
      norm_num
    have hsum : Γ₁ () = (Γ₁ () - mkR2 (-1 / 2) (1 / 2)) + mkR2 (-1 / 2) (1 / 2) := by abel
    conv_lhs => rw [hsum]
    rw [map_add,
      (Submodule.starProjection_apply_eq_zero_iff diagSubspaceᗮ).mpr hdiff_diag,
      zero_add,
      Submodule.starProjection_eq_self_iff.mpr hmem_orth]
  have htrans1_ne : diagSubspaceᗮ.starProjection (Γ₁ ()) ≠ 0 := by
    rw [htrans1]
    intro h
    have h0 := congrArg (fun v : R2 => v 0) h
    change (-1 / 2 : ℝ) = 0 at h0
    norm_num at h0
  -- Part 2: Γ₂ = (1, 0) has equilibrium p₂ = (1, 0)
  have hp2_mem : mkR2 1 0 ∈ unitSquare := ⟨⟨zero_le_one, le_rfl⟩, ⟨le_rfl, zero_le_one⟩⟩
  have hnc2 : displacement K Γ₂ () (mkR2 1 0) ∈ NormalCone unitSquare (mkR2 1 0) := by
    intro y _
    have hzero : displacement K Γ₂ () (mkR2 1 0) = 0 := by
      rw [displacement_eq, hK_zero, zero_add]
      exact sub_self _
    rw [hzero, inner_zero_left]
  have hp2_fix : QICNLean.projectedAffineMap unitSquare hne hs.isComplete hc K (Γ₂ ()) (mkR2 1 0) =
      mkR2 1 0 :=
    (projectedAffineMap_fixed_iff_normalCone unitSquare hne hs hc K Γ₂ () hp2_mem).mpr hnc2
  have hp2_eq : p₂ = mkR2 1 0 :=
    (ParametricContraction.closed_projected_affine_unique unitSquare hne hs hc K hK (Γ₂ ())).unique
      ((QICNLean.projectedAffineMap_contracting unitSquare hne hs.isComplete hc K hK (Γ₂ ())).fixedPoint_isFixedPt)
      hp2_fix
  -- Apply variational_quantitative_noncollapse with R = 1, α = 1/2 (and M = 0, q = 0)
  have hM2_zero : ‖displacement K Γ₂ () p₂‖ = 0 := by
    rw [hp2_eq, displacement_eq, hK_zero, zero_add, sub_self, norm_zero]
  have hdist_ge_half : (1 / 2 : ℝ) ≤ Metric.infDist p₂ D := by
    refine (Metric.le_infDist unitSquare_diag_nonempty).mpr ?_
    intro c hcD
    have hc_eq : c 0 = c 1 := (mem_diagSubspace_iff c).mp hcD.2
    have ht0 : 0 ≤ c 0 := hcD.1.1.1
    have ht1 : c 0 ≤ 1 := hcD.1.1.2
    have hnorm_sq : ‖mkR2 1 0 - c‖ ^ 2 = (1 - c 0) ^ 2 + (c 0) ^ 2 := by
      rw [r2_norm_sq_formula]
      change (1 - c 0) ^ 2 + (0 - c 1) ^ 2 = _
      rw [← hc_eq]
      ring
    have hR_le : ‖mkR2 1 0 - c‖ ≤ 1 := by
      nlinarith [norm_nonneg (mkR2 1 0 - c), hnorm_sq]
    have hpair_ge : (1 / 2 : ℝ) ≤ inner ℝ (displacement K Γ₂ () c) (mkR2 1 0 - c) := by
      rw [displacement_eq, hK_zero, zero_add, r2_inner_formula]
      change (1 / 2 : ℝ) ≤ (1 - c 0) * (1 - c 0) + (0 - c 1) * (0 - c 1)
      rw [← hc_eq]
      nlinarith [sq_nonneg (c 0 - 1 / 2)]
    have hpt := admissible_direction_pointwise_bound unitSquare hne hs hc K hK Γ₂ ()
      hp2_mem hR_le zero_le_one hpair_ge hM2_zero.le
    have hKnorm : ‖K‖ = 0 := by simp [K]
    rw [hKnorm] at hpt
    rw [dist_eq_norm]
    linarith
  -- Exact distance 1 / √2, attained at (1/2, 1/2)
  have hmid_mem : mkR2 (1 / 2) (1 / 2) ∈ D := by
    refine ⟨⟨⟨by norm_num, by norm_num⟩, ⟨by norm_num, by norm_num⟩⟩, ?_⟩
    exact (mem_diagSubspace_iff _).mpr rfl
  have hmid_dist : dist p₂ (mkR2 (1 / 2) (1 / 2)) = 1 / Real.sqrt 2 := by
    rw [hp2_eq, dist_eq_norm]
    have hsq : ‖mkR2 1 0 - mkR2 (1 / 2) (1 / 2)‖ ^ 2 = (1 / Real.sqrt 2) ^ 2 := by
      rw [r2_norm_sq_formula, div_pow, one_pow, Real.sq_sqrt (by norm_num : (0 : ℝ) ≤ 2)]
      change (1 - 1 / 2 : ℝ) ^ 2 + (0 - 1 / 2 : ℝ) ^ 2 = 1 / 2
      norm_num
    have hnonneg1 : 0 ≤ ‖mkR2 1 0 - mkR2 (1 / 2) (1 / 2)‖ := norm_nonneg _
    have hnonneg2 : 0 ≤ 1 / Real.sqrt 2 := by positivity
    nlinarith [sq_nonneg (‖mkR2 1 0 - mkR2 (1 / 2) (1 / 2)‖ - 1 / Real.sqrt 2)]
  have hexact_inf : Metric.infDist p₂ D = 1 / Real.sqrt 2 := by
    apply le_antisymm
    · calc
        Metric.infDist p₂ D ≤ dist p₂ (mkR2 (1 / 2) (1 / 2)) :=
          Metric.infDist_le_dist_of_mem hmid_mem
        _ = 1 / Real.sqrt 2 := hmid_dist
    · refine (Metric.le_infDist unitSquare_diag_nonempty).mpr ?_
      intro c hcD
      have hc_eq : c 0 = c 1 := (mem_diagSubspace_iff c).mp hcD.2
      rw [hp2_eq, dist_eq_norm]
      have hsq : (1 / Real.sqrt 2) ^ 2 ≤ ‖mkR2 1 0 - c‖ ^ 2 := by
        rw [r2_norm_sq_formula, div_pow, one_pow, Real.sq_sqrt (by norm_num : (0 : ℝ) ≤ 2)]
        change 1 / 2 ≤ (1 - c 0) ^ 2 + (0 - c 1) ^ 2
        rw [← hc_eq]
        nlinarith [sq_nonneg (c 0 - 1 / 2)]
      have hnonneg1 : 0 ≤ ‖mkR2 1 0 - c‖ := norm_nonneg _
      have hnonneg2 : 0 ≤ 1 / Real.sqrt 2 := by positivity
      nlinarith
  have hp1_memD : p₁ ∈ D := by
    rw [hp1_eq]
    exact ⟨h0_mem, diagSubspace.zero_mem⟩
  exact ⟨unitSquare_diag_nonempty, unitSquare_diag_ssubset,
    ⟨hp1_eq, hp1_memD, htrans1, htrans1_ne⟩,
    ⟨hp2_eq, hdist_ge_half, hexact_inf, hmid_mem, hmid_dist⟩⟩

end ActiveFaceControl

end
end QICNLean.VariationalH5
