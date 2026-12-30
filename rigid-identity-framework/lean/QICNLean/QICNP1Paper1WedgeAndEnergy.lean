import QICNLean.QICNP0B3WedgeMetricSectorAndResistanceFamily

-- Released under the MIT license.
set_option linter.style.header false in
/-!
Copyright (c) 2026 QICN-FRAMEWORK. All rights reserved.

# Paper 1. Exact contraction sectors, sharp energies and a strict enlargement control.

The final maps act on W. Motion takes place in the common Hilbert ambient space.
The extra map takes the entire wedge to its left tip. It respects every finite cut.
All commands pay the same completed linear unlock before their unit-time motion.
The obstruction concerns the infimum over a larger admitted sector.

BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER
external_support_certified=false · external_holdout_used=false · human_review_signed=false
-/

namespace QICNLean.P1.Paper1WedgeAndEnergy

open QICNLean.P0B.WedgeAndSectorResistance QICNLean.BridgeTowerSixPredicates
open QICNLean.HilbertCompactSpectrum MeasureTheory Set
open scoped ENNReal

noncomputable section

abbrev Knob := Set.Icc (0 : ℝ) 1
abbrev Command := Option (Knob × Knob)

def shrink (a b : Knob) : Hilb2 →L[ℝ] Hilb2 :=
  blockDiagOp (𝕜 := ℝ) (fun _ => diagPairCLM (1 - a) (1 - b)) 1 zero_le_one
    (fun _ => (diagPairCLM_norm_le _ _).trans (by
      rw [abs_of_nonneg (sub_nonneg.mpr a.property.2),
        abs_of_nonneg (sub_nonneg.mpr b.property.2)]
      exact max_le (sub_le_self _ a.property.1) (sub_le_self _ b.property.1)))

def endpoint : Command → Hilb2 → Hilb2
  | some (a, b) => shrink a b
  | none => fun _ => armTip 0

theorem shrink_coordinates (a b : Knob) (x : Hilb2) (n : ℕ) :
    endpoint (some (a, b)) x n =
      mkPairR ((1 - a.val) * x n 0) ((1 - b.val) * x n 1) :=
  blockDiagOp_apply _ _ _ _ x n

def cut (m : ℕ) (x : Hilb2) : Fin m → PairR := fun i => x i.val

def finiteMap (m : ℕ) : Command → (Fin m → PairR) → Fin m → PairR
  | some (a, b) => fun z i => mkPairR ((1 - a.val) * z i 0) ((1 - b.val) * z i 1)
  | none => fun _ => cut m (armTip 0)

theorem compatible (m : ℕ) (c : Command) (x : Hilb2) :
    cut m (endpoint c x) = finiteMap m c (cut m x) := by
  rcases c with _ | ⟨a, b⟩
  · rfl
  · exact funext fun i => shrink_coordinates a b x i.val

theorem endpoint_continuous (c : Command) : Continuous (endpoint c) := by
  rcases c with _ | ⟨a, b⟩
  · exact continuous_const
  · exact (shrink a b).continuous

private theorem contracted {x r : ℝ} (a : Knob) (hx : x ∈ Icc 0 r) :
    (1 - a.val) * x ∈ Icc 0 r :=
  ⟨mul_nonneg (sub_nonneg.mpr a.property.2) hx.1,
    (mul_le_of_le_one_left hx.1 (sub_le_self 1 a.property.1)).trans hx.2⟩

theorem endpoint_mem (c : Command) {x : Hilb2} (hx : x ∈ hilbertWedge) :
    endpoint c x ∈ hilbertWedge := by
  rcases c with _ | ⟨a, b⟩
  · exact Or.inl (armTip_mem 0)
  rcases hx with h | h
  · left
    intro n
    have hz : x n 1 = 0 := (h n).2
    rw [shrink_coordinates]
    exact ⟨contracted a (h n).1, show (1 - b.val) * x n 1 = 0 by rw [hz, mul_zero]⟩
  · right
    intro n
    have hz : x n 0 = 0 := (h n).2
    rw [shrink_coordinates]
    exact ⟨contracted b (h n).1, show (1 - a.val) * x n 0 = 0 by rw [hz, mul_zero]⟩

def support (c : Command) := endpoint c '' hilbertWedge

theorem support_compact (c : Command) : IsCompact (support c) :=
  hilbertWedge_isCompact.image (endpoint_continuous c)

theorem support_nonempty (c : Command) : (support c).Nonempty :=
  ⟨endpoint c 0, 0, hilbertWedge_zero_mem, rfl⟩

/-- The first unit interval charges a scalar unlock. Its plant coordinate stays fixed. -/
def preparation (x : Hilb2) (t : ℝ) : ℝ × Hilb2 := (t, x)

def motion (c : Command) (x : Hilb2) (t : ℝ) : Hilb2 := x + t • (endpoint c x - x)

theorem ordered_stages (c : Command) (x : Hilb2) :
    preparation x 0 = (0, x) ∧ (∀ t, (preparation x t).2 = x) ∧
    preparation x 1 = (1, motion c x 0) ∧ motion c x 1 = endpoint c x := by
  simp [preparation, motion]

theorem unlock_energy (x : Hilb2) :
    (∫ t in Icc (0 : ℝ) 1, (deriv (fun u => (preparation x u).1) t) ^ 2) = 1 := by
  have hd (t : ℝ) : deriv (fun u => (preparation x u).1) t = 1 :=
    (hasDerivAt_id' t).deriv
  simp only [hd, one_pow, setIntegral_const]
  simp [Measure.real, Real.volume_Icc]

def energy (c : Command) (x : Hilb2) : ℝ :=
  ∫ t in Icc (0 : ℝ) 1, ‖deriv (motion c x) t‖ ^ 2

theorem motion_energy (c : Command) (x : Hilb2) : energy c x = dist x (endpoint c x) ^ 2 := by
  have hd (t : ℝ) : deriv (motion c x) t = endpoint c x - x := by
    have h := ((hasDerivAt_id' t).smul_const (endpoint c x - x)).const_add x
    rw [one_smul] at h
    exact h.deriv
  rw [dist_comm, dist_eq_norm]
  simp only [energy, hd, setIntegral_const]
  simp [Measure.real, Real.volume_Icc]

def worstMotion (c : Command) : ℝ≥0∞ :=
  ⨆ x ∈ hilbertWedge, ENNReal.ofReal (energy c x)

def sector (S : Set Command) (barrier : ℝ≥0∞) : InterventionSector Hilb2 S where
  baseline := hilbertWedge
  deformed c := support c.val
  cost c := barrier + worstMotion c.val
  inComponent c := lt_top_iff_ne_top.mpr
    (Metric.hausdorffEDist_ne_top_of_nonempty_of_bounded
      ⟨0, hilbertWedge_zero_mem⟩ (support_nonempty c.val)
      hilbertWedge_isCompact.isBounded (support_compact c.val).isBounded)

private theorem coordinate_range {x : Hilb2} (hx : x ∈ hilbertWedge) (n : ℕ) (j : Fin 2) :
    x n j ∈ Icc (0 : ℝ) (boxRadius n) := by
  have zero : (0 : ℝ) ∈ Icc 0 (boxRadius n) := ⟨le_rfl, (boxRadius_pos n).le⟩
  rcases hx with h | h
  · have hz : x n 1 = 0 := (h n).2
    fin_cases j
    · exact (h n).1
    · change x n 1 ∈ _
      rw [hz]
      exact zero
  · have hz : x n 0 = 0 := (h n).2
    fin_cases j
    · change x n 0 ∈ _
      rw [hz]
      exact zero
    · exact (h n).1

theorem diameter_bound {x y : Hilb2} (hx : x ∈ hilbertWedge) (hy : y ∈ hilbertWedge) :
    dist x y ≤ Real.sqrt (2 / 3) := by
  have hbox : x - y ∈ hilbBox := by
    intro n
    have hs : (x - y) n = x n - y n := (ae_count_eq_iff.mp (Lp.coeFn_sub x y)) n
    have bound (j : Fin 2) : |(x - y) n j| ≤ boxRadius n := by
      rw [hs]
      change |x n j - y n j| ≤ _
      obtain ⟨x0, xr⟩ := coordinate_range hx n j
      obtain ⟨y0, yr⟩ := coordinate_range hy n j
      exact abs_le.mpr ⟨by linarith, by linarith⟩
    exact ⟨bound 0, bound 1⟩
  rw [dist_eq_norm, ← norm_wVec]
  exact norm_le_wVec_of_mem_hilbBox hbox

theorem opposite_tips : dist (armTip 1) (armTip 0) = Real.sqrt (2 / 3) := by
  have terms (n : ℕ) : ‖(armTip 1 - armTip 0) n‖ ^ 2 = ‖wVec n‖ ^ 2 := by
    have hs := ae_count_eq_iff.mp (Lp.coeFn_sub (armTip 1) (armTip 0)) n
    rw [hs, pairR_norm_sq, wVec_apply, pairR_norm_sq]
    simp [armTip, mkHilbBox_apply, mkPairR_zero, mkPairR_one]
  rw [dist_eq_norm, ← norm_wVec]
  have hsq : ‖armTip 1 - armTip 0‖ ^ 2 = ‖wVec‖ ^ 2 := by
    rw [(norm_sq_eq_tsum _).2, (norm_sq_eq_tsum wVec).2]
    exact tsum_congr terms
  nlinarith [norm_nonneg (armTip 1 - armTip 0), norm_nonneg wVec]

theorem tip_support : support none = {armTip 0} := by
  ext y
  constructor
  · rintro ⟨x, _, rfl⟩
    rfl
  · rintro (rfl : y = armTip 0)
    exact ⟨0, hilbertWedge_zero_mem, rfl⟩

theorem tip_deformation :
    Metric.hausdorffEDist hilbertWedge (support none) = ENNReal.ofReal (Real.sqrt (2 / 3)) := by
  rw [tip_support]
  have left : armTip 0 ∈ hilbertWedge := Or.inl (armTip_mem 0)
  apply le_antisymm
  · apply Metric.hausdorffEDist_le_of_mem_edist
    · intro x hx
      refine ⟨armTip 0, rfl, ?_⟩
      rw [edist_dist]
      exact ENNReal.ofReal_le_ofReal (diameter_bound hx left)
    · rintro y (rfl : y = armTip 0)
      exact ⟨armTip 0, left, by simp⟩
  · have right : armTip 1 ∈ hilbertWedge := Or.inr (armTip_mem 1)
    have h := Metric.infEDist_le_hausdorffEDist_of_mem (t := {armTip 0}) right
    rwa [Metric.infEDist_singleton, edist_dist, opposite_tips] at h

theorem tip_motion_cost : worstMotion none = ENNReal.ofReal (2 / 3) := by
  unfold worstMotion
  apply le_antisymm
  · refine iSup_le fun x => iSup_le fun hx => ENNReal.ofReal_le_ofReal ?_
    rw [motion_energy]
    have h := diameter_bound hx (endpoint_mem none hx)
    exact (pow_le_pow_left₀ dist_nonneg h 2).trans_eq (Real.sq_sqrt (by norm_num))
  · have right : armTip 1 ∈ hilbertWedge := Or.inr (armTip_mem 1)
    refine le_iSup_of_le (armTip 1) (le_iSup_of_le right ?_)
    rw [motion_energy]
    change _ ≤ ENNReal.ofReal (dist (armTip 1) (armTip 0) ^ 2)
    rw [opposite_tips, Real.sq_sqrt (by norm_num : (0 : ℝ) ≤ 2 / 3)]

theorem tip_strict :
    (5 / 3 : ℝ) / Real.sqrt (2 / 3) < 4 / Real.sqrt 3 := by
  rw [div_lt_div_iff₀ (by positivity) (by positivity)]
  have a := Real.sq_sqrt (by norm_num : (0 : ℝ) ≤ 3)
  have b := Real.sq_sqrt (by norm_num : (0 : ℝ) ≤ 2 / 3)
  nlinarith [Real.sqrt_nonneg 3, Real.sqrt_nonneg (2 / 3)]

theorem enlarged_sector_upper :
    sectorMass (sector univ 1) ≤ ENNReal.ofReal ((5 / 3) / Real.sqrt (2 / 3)) := by
  let p : (univ : Set Command) := ⟨none, mem_univ _⟩
  have hd : deltaH (sector univ 1) p = ENNReal.ofReal (Real.sqrt (2 / 3)) :=
    tip_deformation
  have hp : isPositiveWitness (sector univ 1) p := by
    unfold isPositiveWitness
    rw [hd]
    exact ⟨ENNReal.ofReal_pos.mpr (by positivity), ENNReal.ofReal_lt_top⟩
  unfold sectorMass
  refine iInf_le_of_le p (iInf_le_of_le hp ?_)
  rw [hd, ENNReal.ofReal_div_of_pos (by positivity : 0 < Real.sqrt (2 / 3))]
  have he : (sector univ 1).cost p = ENNReal.ofReal (5 / 3) := by
    change 1 + worstMotion none = _
    rw [tip_motion_cost, show (5 / 3 : ℝ) = 1 + 2 / 3 by norm_num,
      ENNReal.ofReal_add (by norm_num) (by norm_num), ENNReal.ofReal_one]
  rw [he]

/-- The protected sector contains every listed contraction and the additional tip protocol. -/
theorem protected_equality_refuted :
    ¬ ∀ S : Set Command, (∀ a b : Knob, some (a, b) ∈ S) →
      sectorMass (sector S 1) = ENNReal.ofReal (4 / Real.sqrt 3) := by
  intro h
  have bound := enlarged_sector_upper
  rw [h univ (fun _ _ => mem_univ _)] at bound
  exact (not_le.mpr ((ENNReal.ofReal_lt_ofReal_iff (by positivity)).mpr tip_strict)) bound

theorem enlarged_sector_negative_control :
    sectorMass (sector univ 1) ≤ ENNReal.ofReal (5 / Real.sqrt 6) ∧
    (5 : ℝ) / Real.sqrt 6 < 4 / Real.sqrt 3 := by
  have eq : (5 / 3 : ℝ) / Real.sqrt (2 / 3) = 5 / Real.sqrt 6 := by
    rw [div_eq_div_iff (by positivity) (by positivity)]
    have h : Real.sqrt 6 = 3 * Real.sqrt (2 / 3) := by
      nlinarith [Real.sqrt_nonneg 6, Real.sqrt_nonneg (2 / 3),
        Real.sq_sqrt (by norm_num : (0 : ℝ) ≤ 6), Real.sq_sqrt (by norm_num : (0 : ℝ) ≤ 2 / 3)]
    rw [h]
    ring
  rw [← eq]
  exact ⟨enlarged_sector_upper, tip_strict⟩

/-- An admissible velocity integrates to the endpoint increment in unit time. -/
theorem unit_energy_lower {E : Type*} [NormedAddCommGroup E] [NormedSpace ℝ E]
    {v : ℝ → E} {z : E} (hv : IntegrableOn v (Icc (0 : ℝ) 1))
    (h₂ : IntegrableOn (fun t => ‖v t‖ ^ 2) (Icc (0 : ℝ) 1))
    (hz : ∫ t in Icc (0 : ℝ) 1, v t = z) :
    ‖z‖ ^ 2 ≤ ∫ t in Icc (0 : ℝ) 1, ‖v t‖ ^ 2 := by
  let μ := volume.restrict (Icc (0 : ℝ) 1)
  have hc : Integrable (fun _ : ℝ => ‖z‖ ^ 2) μ := integrableOn_const
    (by simp [Real.volume_Icc])
  have h₁ : Integrable v μ := hv
  have hn := norm_integral_le_integral_norm (μ := μ) v
  change (∫ t, v t ∂μ) = z at hz
  change Integrable (fun t => ‖v t‖ ^ 2) μ at h₂
  rw [hz] at hn
  have h := integral_mono (h₁.norm.const_mul (2 * ‖z‖)) (Integrable.add h₂ hc)
    (fun t => show 2 * ‖z‖ * ‖v t‖ ≤ ‖v t‖ ^ 2 + ‖z‖ ^ 2 by nlinarith [sq_nonneg (‖v t‖ - ‖z‖)])
  have hconst : ∫ _ : ℝ, ‖z‖ ^ 2 ∂μ = ‖z‖ ^ 2 := by
    simp [μ, Measure.real, Real.volume_Icc]
  simp only [Pi.add_apply, integral_add h₂ hc, integral_const_mul, hconst] at h
  change ‖z‖ ^ 2 ≤ ∫ t, ‖v t‖ ^ 2 ∂μ
  nlinarith [mul_le_mul_of_nonneg_left hn (norm_nonneg z)]

theorem unlock_minimum {v : ℝ → ℝ} (hv : IntegrableOn v (Icc (0 : ℝ) 1))
    (h₂ : IntegrableOn (fun t => ‖v t‖ ^ 2) (Icc (0 : ℝ) 1))
    (hv₁ : ∫ t in Icc (0 : ℝ) 1, v t = 1) :
    1 ≤ ∫ t in Icc (0 : ℝ) 1, ‖v t‖ ^ 2 := by
  simpa using unit_energy_lower hv h₂ hv₁

def radius : ℝ := 1 / Real.sqrt 3

theorem radius_sq : radius ^ 2 = 1 / 3 := by
  rw [radius, div_pow, one_pow, Real.sq_sqrt (by norm_num)]

theorem radius_bounds : 1 / 2 ≤ radius ∧ radius ≤ 1 := by
  have h : 0 < radius := by unfold radius; positivity
  constructor <;> nlinarith [radius_sq]

theorem radius_pos : 0 < radius := by linarith [radius_bounds.1]

theorem norm_bound {x : Hilb2} (hx : x ∈ hilbertWedge) : ‖x‖ ≤ radius := by
  have h : ‖x‖ ^ 2 ≤ radius ^ 2 := by
    rw [(norm_sq_eq_tsum x).2, radius_sq, ← boxRadius_sq_tsum]
    refine (norm_sq_eq_tsum x).1.tsum_le_tsum ?_ boxRadius_sq_summable
    intro n
    rw [pairR_norm_sq]
    rcases hx with h | h
    · rw [show x n 1 = 0 from (h n).2, zero_pow (by decide : 2 ≠ 0), add_zero]
      exact pow_le_pow_left₀ (h n).1.1 (h n).1.2 2
    · rw [show x n 0 = 0 from (h n).2, zero_pow (by decide : 2 ≠ 0), zero_add]
      exact pow_le_pow_left₀ (h n).1.1 (h n).1.2 2
  nlinarith [norm_nonneg x, radius_pos]

private theorem on_arm (a b : Knob) {x : Hilb2} (j : Fin 2) (hx : x ∈ wedgeArm j) :
    endpoint (some (a, b)) x = (1 - (if j = 0 then a.val else b.val)) • x := by
  apply Lp.ext
  rw [ae_count_eq_iff]
  intro n
  rw [shrink_coordinates, ae_count_eq_iff.mp (Lp.coeFn_smul _ x) n]
  ext k
  fin_cases j
  · have hz : x n 1 = 0 := (hx n).2
    fin_cases k <;> simp [mkPairR_zero, mkPairR_one, hz]
  · have hz : x n 0 = 0 := (hx n).2
    fin_cases k <;> simp [mkPairR_zero, mkPairR_one, hz]

def scale (a b : Knob) := max a.val b.val * radius

theorem scale_range (a b : Knob) : scale a b ∈ Icc 0 radius :=
  ⟨mul_nonneg (le_max_of_le_left a.property.1) radius_pos.le,
    mul_le_of_le_one_left radius_pos.le (max_le a.property.2 b.property.2)⟩

private theorem displacement (a b : Knob) {x : Hilb2} (hx : x ∈ hilbertWedge) :
    dist x (endpoint (some (a, b)) x) ≤ scale a b := by
  have bound (k : Knob) (hk : k.val ≤ max a.val b.val) :
      dist x ((1 - k.val) • x) ≤ scale a b := by
    rw [dist_eq_norm, show x - (1 - k.val) • x = k.val • x by
      rw [sub_smul, one_smul, sub_sub_cancel], norm_smul, Real.norm_eq_abs,
      abs_of_nonneg k.property.1]
    exact mul_le_mul hk (norm_bound hx) (norm_nonneg x) (k.property.1.trans hk)
  rcases hx with h | h
  · rw [on_arm a b 0 h]
    exact bound a (le_max_left _ _)
  · rw [on_arm a b 1 h]
    exact bound b (le_max_right _ _)

private theorem tip_same (j : Fin 2) (k : Knob) {y : Hilb2} (hy : y ∈ hilbertWedge) :
    k.val * radius ≤ dist (armTip j) ((1 - k.val) • y) := by
  rw [dist_eq_norm]
  apply le_trans _ (norm_sub_norm_le _ _)
  rw [armTip_norm_eq, norm_smul, Real.norm_eq_abs, abs_of_nonneg (sub_nonneg.mpr k.property.2)]
  change _ ≤ radius - _
  nlinarith [mul_le_mul_of_nonneg_left (norm_bound hy) (sub_nonneg.mpr k.property.2)]

private theorem scaled_arm (j : Fin 2) (k : Knob) {y : Hilb2} (hy : y ∈ wedgeArm j) :
    (1 - k.val) • y ∈ wedgeArm j := by
  intro n
  rw [ae_count_eq_iff.mp (Lp.coeFn_smul _ y) n]
  exact ⟨contracted k (hy n).1, show (1 - k.val) * y n (1 - j) = 0 by rw [(hy n).2, mul_zero]⟩

theorem extremal (a b : Knob) :
    ∃ x ∈ hilbertWedge, ∀ y ∈ hilbertWedge, scale a b ≤ dist x (endpoint (some (a, b)) y) := by
  rcases le_total b.val a.val with ha | hb
  · refine ⟨armTip 0, Or.inl (armTip_mem 0), ?_⟩
    intro y hy
    rcases hy with h | h
    · rw [on_arm a b 0 h, scale, max_eq_left ha]
      exact tip_same 0 a (Or.inl h)
    · have hle := wedge_arm_switch_norm_ge (armTip_mem 0) (scaled_arm 1 b h)
      rw [on_arm a b 1 h, dist_eq_norm]
      apply le_trans _ hle
      apply le_trans _ (le_max_left _ _)
      rw [armTip_norm_eq]
      exact (scale_range a b).2
  · refine ⟨armTip 1, Or.inr (armTip_mem 1), ?_⟩
    intro y hy
    rcases hy with h | h
    · have hle := wedge_arm_switch_norm_ge (scaled_arm 0 a h) (armTip_mem 1)
      rw [on_arm a b 0 h, dist_comm, dist_eq_norm]
      apply le_trans _ hle
      apply le_trans _ (le_max_right _ _)
      rw [armTip_norm_eq]
      exact (scale_range a b).2
    · rw [on_arm a b 1 h, scale, max_eq_right hb]
      exact tip_same 1 b (Or.inr h)

theorem contraction_deformation (a b : Knob) :
    Metric.hausdorffEDist hilbertWedge (support (some (a, b))) = ENNReal.ofReal (scale a b) := by
  apply le_antisymm
  · apply Metric.hausdorffEDist_le_of_mem_edist
    · intro x hx
      refine ⟨endpoint _ x, ⟨x, hx, rfl⟩, ?_⟩
      rw [edist_dist]
      exact ENNReal.ofReal_le_ofReal (displacement a b hx)
    · rintro _ ⟨x, hx, rfl⟩
      exact ⟨_, endpoint_mem (some (a, b)) hx, by simp⟩
  · obtain ⟨x, hx, h⟩ := extremal a b
    apply le_trans _ (Metric.infEDist_le_hausdorffEDist_of_mem hx)
    apply Metric.le_infEDist.mpr
    rintro _ ⟨y, hy, rfl⟩
    rw [edist_dist]
    exact ENNReal.ofReal_le_ofReal (h y hy)

theorem contraction_energy (a b : Knob) :
    worstMotion (some (a, b)) = ENNReal.ofReal (scale a b ^ 2) := by
  unfold worstMotion
  apply le_antisymm
  · refine iSup_le fun x => iSup_le fun hx => ENNReal.ofReal_le_ofReal ?_
    rw [motion_energy]
    exact pow_le_pow_left₀ dist_nonneg (displacement a b hx) 2
  · obtain ⟨x, hx, h⟩ := extremal a b
    refine le_iSup_of_le x (le_iSup_of_le hx (ENNReal.ofReal_le_ofReal ?_))
    rw [motion_energy]
    exact pow_le_pow_left₀ (scale_range a b).1 (h x hx) 2

theorem worst_minimum (c : Command) (v : Hilb2 → ℝ → Hilb2)
    (hv : ∀ x ∈ hilbertWedge, IntegrableOn (v x) (Icc (0 : ℝ) 1))
    (h₂ : ∀ x ∈ hilbertWedge, IntegrableOn (fun t => ‖v x t‖ ^ 2) (Icc (0 : ℝ) 1))
    (hz : ∀ x ∈ hilbertWedge, (∫ t in Icc (0 : ℝ) 1, v x t) = endpoint c x - x) :
    worstMotion c ≤ ⨆ x ∈ hilbertWedge, ENNReal.ofReal (∫ t in Icc (0 : ℝ) 1, ‖v x t‖ ^ 2) := by
  refine iSup_le fun x => iSup_le fun hx => le_iSup_of_le x (le_iSup_of_le hx ?_)
  apply ENNReal.ofReal_le_ofReal
  rw [motion_energy, dist_comm, dist_eq_norm]
  exact unit_energy_lower (hv x hx) (h₂ x hx) (hz x hx)

/-- Only contractions at their achieved minimum cost. The constant command is excluded. -/
def contractions : Set Command := Set.range (@some (Knob × Knob))

def damage := sector contractions 0
def protectedSector := sector contractions 1

def protocol (a b : Knob) : contractions := ⟨some (a, b), (a, b), rfl⟩

theorem protocol_exhaustive (p : contractions) : ∃ a b : Knob, p = protocol a b := by
  obtain ⟨p, ⟨a, b⟩, rfl⟩ := p
  exact ⟨a, b, rfl⟩

theorem protocol_delta (k : ℝ≥0∞) (a b : Knob) :
    deltaH (sector contractions k) (protocol a b) = ENNReal.ofReal (scale a b) :=
  contraction_deformation a b

theorem protocol_positive (k : ℝ≥0∞) (a b : Knob) :
    isPositiveWitness (sector contractions k) (protocol a b) ↔ 0 < scale a b := by
  rw [isPositiveWitness, protocol_delta, ENNReal.ofReal_pos]
  exact and_iff_left ENNReal.ofReal_lt_top

theorem protocol_cost (k : ℝ≥0∞) (a b : Knob) :
    (sector contractions k).cost (protocol a b) = k + ENNReal.ofReal (scale a b ^ 2) :=
  congrArg (k + ·) (contraction_energy a b)

private theorem attained_bound (k : ℝ≥0∞) (a b : Knob) (h : 0 < scale a b) :
    sectorMass (sector contractions k) ≤
      (k + ENNReal.ofReal (scale a b ^ 2)) / ENNReal.ofReal (scale a b) := by
  refine iInf_le_of_le (protocol a b) (iInf_le_of_le ((protocol_positive k a b).mpr h) ?_)
  rw [protocol_cost, protocol_delta]

theorem damage_mass : sectorMass damage = 0 := by
  by_contra h
  obtain ⟨r, _, hr, hr'⟩ := ENNReal.lt_iff_exists_real_btwn.mp (pos_iff_ne_zero.mpr h)
  let k : Knob := ⟨min r 1, le_min (ENNReal.ofReal_pos.mp hr).le zero_le_one, min_le_right _ _⟩
  have hpos : 0 < scale k k := by
    rw [scale, max_self]
    exact mul_pos (lt_min (ENNReal.ofReal_pos.mp hr) zero_lt_one) radius_pos
  have hle : scale k k ≤ r := by
    rw [scale, max_self]
    exact (mul_le_of_le_one_right k.property.1 radius_bounds.2).trans (min_le_left _ _)
  have ht := attained_bound 0 k k hpos
  rw [zero_add, ← ENNReal.ofReal_div_of_pos hpos,
    show scale k k ^ 2 / scale k k = scale k k by field_simp] at ht
  exact hr'.not_ge (ht.trans (ENNReal.ofReal_le_ofReal hle))

private theorem ratio (t : ℝ) (ht : 0 < t) :
    (1 + ENNReal.ofReal (t ^ 2)) / ENNReal.ofReal t = ENNReal.ofReal (t + 1 / t) := by
  rw [← ENNReal.ofReal_one, ← ENNReal.ofReal_add zero_le_one (sq_nonneg t),
    ← ENNReal.ofReal_div_of_pos ht]
  congr 1
  field_simp
  ring

def off : Knob := ⟨0, le_rfl, zero_le_one⟩
def full : Knob := ⟨1, zero_le_one, le_rfl⟩

theorem clamp_scale : scale off full = radius := by
  change max (0 : ℝ) 1 * radius = radius
  rw [max_eq_right zero_le_one, one_mul]

theorem protected_mass :
    sectorMass protectedSector = ENNReal.ofReal (radius + 1 / radius) := by
  apply le_antisymm
  · have h := attained_bound 1 off full (clamp_scale.symm ▸ radius_pos)
    rwa [clamp_scale, ratio radius radius_pos] at h
  · unfold protectedSector sectorMass
    refine le_iInf fun p => le_iInf fun hp => ?_
    obtain ⟨a, b, rfl⟩ := protocol_exhaustive p
    have ht := (protocol_positive 1 a b).mp hp
    rw [protocol_delta, protocol_cost, ratio _ ht]
    exact ENNReal.ofReal_le_ofReal
      (EpistemicWedgeStability.protected_ratio_minimum _ _ ht radius_pos
        (scale_range a b).2 radius_bounds.2)

theorem prop_wedge_energy_regimes :
    sectorMass damage = 0 ∧ sectorMass protectedSector = ENNReal.ofReal (4 / Real.sqrt 3) ∧
    (2 : ℝ) / 3 < 4 / Real.sqrt 3 ∧
    damage.cost (protocol off full) = ENNReal.ofReal (1 / 3) ∧
    deltaH damage (protocol off full) = ENNReal.ofReal radius ∧ 1 / 2 ≤ radius ∧
    sectorMass damage ≤ ENNReal.ofReal ((1 / 3) / (1 / 2)) ∧
    (1 / 3 : ℝ) / (1 / 2) = 2 / 3 ∧
    protectedSector.cost (protocol off full) = ENNReal.ofReal (4 / 3) ∧
    (1 : ℝ) / 3 < 4 / 3 := by
  have eq : radius + 1 / radius = 4 / Real.sqrt 3 := by
    unfold radius
    field_simp
    nlinarith [Real.sq_sqrt (by norm_num : (0 : ℝ) ≤ 3)]
  rw [protected_mass, eq, damage_mass]
  refine ⟨rfl, rfl, ?_, ?_, ?_, radius_bounds.1, bot_le, by norm_num, ?_, by norm_num⟩
  · rw [lt_div_iff₀ (by positivity)]
    nlinarith [Real.sq_sqrt (by norm_num : (0 : ℝ) ≤ 3)]
  · rw [damage, protocol_cost, clamp_scale, radius_sq, zero_add]
  · rw [damage, protocol_delta, clamp_scale]
  · rw [protectedSector, protocol_cost, clamp_scale, radius_sq,
      show (4 / 3 : ℝ) = 1 + 1 / 3 by norm_num,
      ENNReal.ofReal_add zero_le_one (by norm_num), ENNReal.ofReal_one]

theorem thm_spectral_coupling {I O : Type*} [MetricSpace I] [CompactSpace I]
    [MetricSpace O] (T : I → O) (hc : Continuous T) (hi : Function.Injective T)
    (r : ℝ) (hr : 0 < r) (ne : {p : I × I | r ≤ dist p.1 p.2}.Nonempty) :
    let A := {p : I × I | r ≤ dist p.1 p.2}
    let f := fun p : I × I => dist (T p.1) (T p.2)
    0 < sInf (f '' A) ∧ ∃ p ∈ A, f p = sInf (f '' A) := by
  intro A f
  have ca : IsCompact A :=
    (isClosed_le continuous_const (continuous_fst.dist continuous_snd)).isCompact
  have cf : Continuous f := (hc.comp continuous_fst).dist (hc.comp continuous_snd)
  obtain ⟨p, hp, h⟩ := ca.exists_isMinOn ne cf.continuousOn
  have least : IsLeast (f '' A) (f p) :=
    ⟨⟨p, hp, rfl⟩, by rintro _ ⟨z, hz, rfl⟩; exact h hz⟩
  rw [least.csInf_eq]
  exact ⟨dist_pos.mpr (hi.ne (dist_pos.mp (hr.trans_le hp))), p, hp, rfl⟩

private theorem arm_segment {x : Hilb2} (hx : x ∈ hilbertWedge) :
    ∃ s ⊆ hilbertWedge, (0 : Hilb2) ∈ s ∧ x ∈ s ∧ IsPreconnected s := by
  let f := fun t : ℝ => t • x
  refine ⟨f '' Icc 0 1, ?_, ⟨0, left_mem_Icc.mpr zero_le_one, zero_smul _ _⟩,
    ⟨1, right_mem_Icc.mpr zero_le_one, one_smul _ _⟩,
    isPreconnected_Icc.image _ (continuous_id.smul continuous_const).continuousOn⟩
  rintro _ ⟨t, ht, rfl⟩
  let k : Knob := ⟨1 - t, sub_nonneg.mpr ht.2, sub_le_self _ ht.1⟩
  have eq : f t = (1 - k.val) • x := by simp [f, k]
  rw [eq]
  exact hx.elim (fun h => Or.inl (scaled_arm 0 k h)) (fun h => Or.inr (scaled_arm 1 k h))

theorem wedge_connected : IsConnected hilbertWedge := by
  refine ⟨⟨0, hilbertWedge_zero_mem⟩, isPreconnected_of_forall_pair ?_⟩
  intro x hx y hy
  obtain ⟨s, hs, h0, h₁, cs⟩ := arm_segment hx
  obtain ⟨t, ht, ht0, h₂, ct⟩ := arm_segment hy
  exact ⟨s ∪ t, union_subset hs ht, Or.inl h₁, Or.inr h₂, cs.union 0 h0 ht0 ct⟩

def axis (n : ℕ) : Hilb2 := singleBlock n (mkPairR (boxRadius n) 0)

theorem axis_mem (n : ℕ) : axis n ∈ hilbertWedge := by
  left
  intro k
  rw [axis, singleBlock_apply]
  by_cases eq : k = n
  · subst k
    simp [mkPairR_zero, mkPairR_one, (boxRadius_pos n).le]
  · simp [eq, (boxRadius_pos k).le]

theorem axes_independent : LinearIndependent ℝ axis := by
  rw [linearIndependent_iff']
  intro s g h i hi
  have hz := ae_count_eq_iff.mp (Lp.coeFn_finsetSum s (fun j => g j • axis j)) i
  rw [h, ae_count_eq_iff.mp (Lp.coeFn_zero PairR 2 countμ) i, Finset.sum_apply] at hz
  have entry (j : ℕ) : (g j • axis j) i =
      if i = j then g j • mkPairR (boxRadius j) 0 else 0 := by
    rw [ae_count_eq_iff.mp (Lp.coeFn_smul _ _) i]
    simp [axis, singleBlock_apply, smul_ite]
  simp only [entry, Finset.sum_ite_eq, if_pos hi] at hz
  have hz' := congrArg (fun z : PairR => z 0) hz.symm
  change g i * mkPairR (boxRadius i) 0 0 = 0 at hz'
  rw [mkPairR_zero] at hz'
  exact (mul_eq_zero.mp hz').resolve_right (boxRadius_pos i).ne'

theorem infinite_affine_dimension :
    ¬ Module.Finite ℝ (affineSpan ℝ hilbertWedge).direction := by
  rw [direction_affineSpan, vectorSpan_eq_span_vsub_set_right ℝ hilbertWedge_zero_mem]
  have eq : (fun x : Hilb2 => x -ᵥ (0 : Hilb2)) = id := by
    funext x
    exact sub_zero x
  rw [eq, Set.image_id]
  intro h
  let V := Submodule.span ℝ hilbertWedge
  let b : ℕ → V := fun n => ⟨axis n, Submodule.subset_span (axis_mem n)⟩
  have lin : LinearIndependent ℝ b := LinearIndependent.of_comp V.subtype axes_independent
  exact Infinite.not_finite lin.finite

def punctured (j : Fin 2) : Set hilbertWedge :=
  {x | x.val ∈ wedgeArm j ∧ x.val ≠ 0}

private theorem other_arm {j : Fin 2} {x y : Hilb2}
    (hx : x ∈ wedgeArm j) (hy : y ∈ hilbertWedge) (d : dist y x < ‖x‖) :
    y ∈ wedgeArm j ∧ y ≠ 0 := by
  have hn : y ≠ 0 := by intro eq; simp [eq] at d
  refine ⟨?_, hn⟩
  fin_cases j
  · rcases hy with h | h
    · exact h
    · rw [dist_comm, dist_eq_norm] at d
      exact False.elim (d.not_ge ((le_max_left _ _).trans (wedge_arm_switch_norm_ge hx h)))
  · rcases hy with h | h
    · rw [dist_eq_norm] at d
      exact False.elim (d.not_ge ((le_max_right _ _).trans (wedge_arm_switch_norm_ge h hx)))
    · exact h

theorem punctured_open (j : Fin 2) : IsOpen (punctured j) := by
  refine Metric.isOpen_iff.mpr fun x hx => ⟨‖x.val‖, norm_pos_iff.mpr hx.2, ?_⟩
  exact fun y hy => other_arm hx.1 y.property (Metric.mem_ball.mp hy)

def junction : hilbertWedge := ⟨0, hilbertWedge_zero_mem⟩

theorem wedge_cut_point : ¬ IsPreconnected ({junction}ᶜ : Set hilbertWedge) := by
  have sep : Disjoint (punctured 0) (punctured 1) := by
    refine Set.disjoint_left.mpr fun x h k => ?_
    have hb := wedge_arm_switch_norm_ge h.1 k.1
    rw [sub_self, norm_zero, max_self] at hb
    exact h.2 (norm_le_zero_iff.mp hb)
  have mem (j) : ∃ x ∈ ({junction}ᶜ : Set hilbertWedge), x ∈ punctured j := by
    have hx : armTip j ∈ hilbertWedge := by
      fin_cases j
      · exact Or.inl (armTip_mem 0)
      · exact Or.inr (armTip_mem 1)
    have ne : armTip j ≠ 0 := norm_pos_iff.mp ((armTip_norm_eq j).symm ▸ radius_pos)
    exact ⟨⟨_, hx⟩, fun he => ne (congrArg Subtype.val he), armTip_mem j, ne⟩
  intro h
  obtain ⟨x, hx, h₁⟩ := mem 0
  obtain ⟨y, hy, h₂⟩ := mem 1
  have cover : ({junction}ᶜ : Set hilbertWedge) ⊆ punctured 0 ∪ punctured 1 := by
    intro z hz
    have ne : z.val ≠ 0 := fun he => hz (Subtype.ext he)
    exact z.property.elim (fun h0 => Or.inl ⟨h0, ne⟩) (fun h0 => Or.inr ⟨h0, ne⟩)
  obtain ⟨z, _, hz, hk⟩ := h _ _ (punctured_open 0) (punctured_open 1) cover
    ⟨x, hx, h₁⟩ ⟨y, hy, h₂⟩
  exact Set.disjoint_left.mp sep hz hk

/-- Each point can be connected to a common point by two complete coordinate slices. -/
theorem punctured_product {A B : Type*} [TopologicalSpace A] [TopologicalSpace B]
    [Nontrivial A] [Nontrivial B] (ha : IsPreconnected (univ : Set A))
    (hb : IsPreconnected (univ : Set B)) (p : A × B) :
    IsPreconnected ({p}ᶜ : Set (A × B)) := by
  obtain ⟨a, na⟩ := exists_ne p.1
  obtain ⟨b, nb⟩ := exists_ne p.2
  let V := fun x : A => ({x} : Set A) ×ˢ (univ : Set B)
  let H := fun y : B => (univ : Set A) ×ˢ ({y} : Set B)
  have v (x : A) : IsPreconnected (V x) := isPreconnected_singleton.prod hb
  have h (y : B) : IsPreconnected (H y) := ha.prod isPreconnected_singleton
  have sv (x : A) (ne : x ≠ p.1) : V x ⊆ {p}ᶜ := by
    rintro _ hx (rfl : _ = p)
    exact ne (Eq.symm hx.1)
  have sh (y : B) (ne : y ≠ p.2) : H y ⊆ {p}ᶜ := by
    rintro _ hy (rfl : _ = p)
    exact ne (Eq.symm hy.2)
  have reach (x : A × B) (hx : x ∈ ({p}ᶜ : Set (A × B))) :
      ∃ s ⊆ ({p}ᶜ : Set (A × B)), x ∈ s ∧ (a, b) ∈ s ∧ IsPreconnected s := by
    by_cases ne : x.1 = p.1
    · have ny : x.2 ≠ p.2 := fun eq => hx (Prod.ext ne eq)
      exact ⟨H x.2 ∪ V a, union_subset (sh x.2 ny) (sv a na), Or.inl ⟨trivial, rfl⟩,
        Or.inr ⟨rfl, trivial⟩, (h x.2).union (a, x.2) ⟨trivial, rfl⟩ ⟨rfl, trivial⟩ (v a)⟩
    · exact ⟨V x.1 ∪ H b, union_subset (sv x.1 ne) (sh b nb), Or.inl ⟨rfl, trivial⟩,
        Or.inr ⟨trivial, rfl⟩, (v x.1).union (x.1, b) ⟨rfl, trivial⟩ ⟨trivial, rfl⟩ (h b)⟩
  apply isPreconnected_of_forall_pair
  intro x hx y hy
  obtain ⟨s, hs, xs, cs, ps⟩ := reach x hx
  obtain ⟨t, ht, yt, ct, pt⟩ := reach y hy
  exact ⟨s ∪ t, union_subset hs ht, Or.inl xs, Or.inr yt, ps.union _ cs ct pt⟩

theorem no_product_homeomorphism {A B : Type*} [TopologicalSpace A] [TopologicalSpace B]
    [Nontrivial A] [Nontrivial B] : IsEmpty (hilbertWedge ≃ₜ A × B) := by
  constructor
  intro e
  haveI : PreconnectedSpace hilbertWedge := isPreconnected_iff_preconnectedSpace.mp
    wedge_connected.2
  have cp : IsPreconnected (univ : Set (A × B)) := by
    have c := e.isPreconnected_image.mpr isPreconnected_univ
    rwa [image_univ, e.surjective.range_eq] at c
  have ca := cp.image Prod.fst continuous_fst.continuousOn
  have cb := cp.image Prod.snd continuous_snd.continuousOn
  rw [image_univ, Prod.fst_surjective.range_eq] at ca
  rw [image_univ, Prod.snd_surjective.range_eq] at cb
  apply wedge_cut_point
  apply e.isPreconnected_image.mp
  rw [Set.image_compl_eq e.bijective, Set.image_singleton]
  exact punctured_product ca cb _

theorem thm_cutpoint_product_atomicity {A B : Type*} [TopologicalSpace A] [TopologicalSpace B]
    [Nontrivial A] [Nontrivial B] :
    IsCompact hilbertWedge ∧ IsConnected hilbertWedge ∧
    (¬ Module.Finite ℝ (affineSpan ℝ hilbertWedge).direction) ∧
    IsEmpty (hilbertWedge ≃ₜ A × B) :=
  ⟨hilbertWedge_isCompact, wedge_connected, infinite_affine_dimension, no_product_homeomorphism⟩

end

end QICNLean.P1.Paper1WedgeAndEnergy
