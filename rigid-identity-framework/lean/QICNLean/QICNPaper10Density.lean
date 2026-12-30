import QICNLean.QICNPaper10Adjudication
import Mathlib.MeasureTheory.Integral.Prod

-- Keep the project MIT header convention.
set_option linter.style.header false in
/-! The joint stationary Gaussian density from independent univariate densities. -/
namespace QICNLean.Paper10

open MeasureTheory Real Matrix
open scoped ENNReal
noncomputable section

theorem push_density {X Y : Type*} [MeasurableSpace X] [MeasurableSpace Y]
    (μ : Measure X) (T : X → Y) (f : Y → ℝ≥0∞) (hT : Measurable T) (hf : Measurable f) :
    (μ.withDensity (fun x => f (T x))).map T = (μ.map T).withDensity f := by
  ext s hs
  rw [Measure.map_apply hT hs, withDensity_apply _ (hT hs), withDensity_apply _ hs,
    ← lintegral_indicator hs, lintegral_map (hf.indicator hs) hT, ← lintegral_indicator (hT hs)]
  apply lintegral_congr
  intro x
  by_cases h : T x ∈ s
  · rw [Set.indicator_of_mem (show x ∈ T ⁻¹' s from h), Set.indicator_of_mem h]
  · rw [Set.indicator_of_notMem (show x ∉ T ⁻¹' s from h), Set.indicator_of_notMem h]

/-- A finite product of densities is the density of the product law. -/
theorem product_density {n : ℕ} (ν : Fin n → Measure ℝ) [∀ i, SigmaFinite (ν i)]
    (f : Fin n → ℝ → ℝ≥0∞) (hf : ∀ i, Measurable (f i))
    (law : ∀ i, ν i = volume.withDensity (f i)) :
    Measure.pi ν = volume.withDensity (fun x : Fin n → ℝ => ∏ i, f i (x i)) := by
  induction n with
  | zero =>
    have h : (fun x : Fin 0 → ℝ => ∏ i, f i (x i)) = 1 := by ext; simp
    rw [h, withDensity_one, volume_pi, Measure.pi_of_empty, Measure.pi_of_empty]
  | succ n ih =>
    let T := MeasurableEquiv.piFinSuccAbove (fun _ : Fin (n+1) => ℝ) 0
    let g := fun x : Fin n → ℝ => ∏ i, f i.succ (x i)
    have hg : Measurable g := Finset.measurable_fun_prod _
      (fun i _ => (hf i.succ).comp (measurable_pi_apply i))
    have split : (fun x : Fin (n+1) → ℝ => ∏ i, f i (x i)) =
        fun x => f 0 (T x).1 * g (T x).2 := by
      funext x
      rw [Fin.prod_univ_succ]
      rfl
    have hvol : Measure.map T volume = (volume : Measure ℝ).prod volume :=
      (measurePreserving_piFinSuccAbove (fun _ : Fin (n+1) => (volume : Measure ℝ)) 0).map_eq
    have hν : Measure.map T (Measure.pi ν) = (ν 0).prod (Measure.pi fun i : Fin n => ν i.succ) :=
      (measurePreserving_piFinSuccAbove ν 0).map_eq
    apply T.measurableEmbedding.map_injective
    rw [hν, split, push_density volume T (fun z => f 0 z.1 * g z.2) T.measurable
      (((hf 0).comp measurable_fst).mul (hg.comp measurable_snd)), hvol, law 0,
      ih (fun i => ν i.succ) (fun i => f i.succ) (fun i => hf i.succ) (fun i => law i.succ)]
    exact prod_withDensity (hf 0) hg

variable {n : ℕ}

def transform (r : ℝ) (m y : Fin (n + 1) → ℝ) := innovations n r *ᵥ (y - m)

theorem transform_volume (r : ℝ) (m : Fin (n + 1) → ℝ) :
    MeasurePreserving (transform r m) volume volume := by
  have h : MeasurePreserving (toLin' (innovations n r)) volume volume := by
    refine ⟨(toLin' (innovations n r)).continuous_of_finiteDimensional.measurable, ?_⟩
    rw [map_matrix_volume_pi_eq_smul_volume_pi (by rw [innovation_det]; norm_num)]
    simp [innovation_det]
  exact h.comp (measurePreserving_sub_right volume m)

theorem transform_embedding (r : ℝ) (m : Fin (n + 1) → ℝ) :
    MeasurableEmbedding (transform r m) := by
  apply (transform_volume r m).measurable.measurableEmbedding
  have u : IsUnit (innovations n r) := by
    rw [isUnit_iff_isUnit_det, innovation_det]
    exact isUnit_one
  intro x y h
  exact sub_left_inj.mp (mulVec_injective_of_isUnit u h)

/-- Centered Gaussian density, using the variance as the first argument. -/
def normalPDF (v x : ℝ) := (√(2 * π * v))⁻¹ * exp (-(x^2) / (2*v))

theorem exp_gaussianLog {v : ℝ} (hv : 0 < v) (x : ℝ) :
    exp (gaussianLog v x) = normalPDF v x := by
  have h : 0 < 2 * π * v := by positivity
  unfold gaussianLog normalPDF
  rw [sub_eq_add_neg, exp_add, neg_div, ← Real.log_sqrt h.le, exp_neg,
    exp_log (sqrt_pos_of_pos h), neg_div]

def varianceAt (r v : ℝ) (i : Fin (n + 1)) := if i = 0 then v / (1-r^2) else v

theorem pdf_product {r v : ℝ} (hr : |r| < 1) (hv : 0 < v) (m y : Fin (n + 1) → ℝ) :
    ENNReal.ofReal (exp (stationaryLog r v (y - m))) =
      ∏ i, ENNReal.ofReal (normalPDF (varianceAt r v i) (transform r m y i)) := by
  have h : 0 < 1 - r^2 := by
    obtain ⟨a, b⟩ := abs_lt.mp hr
    nlinarith
  have h0 : transform r m y 0 = (y - m) 0 := by
    simp [transform, mulVec, dotProduct, innovations]
  have hsum : stationaryLog r v (y - m) =
      ∑ i, gaussianLog (varianceAt r v i) (transform r m y i) := by
    rw [Fin.sum_univ_succ, h0]
    simp [varianceAt, stationaryLog, transform, innovation_row]
  rw [hsum, Real.exp_sum, ENNReal.ofReal_prod_of_nonneg (fun _ _ => (exp_pos _).le)]
  apply Finset.prod_congr rfl
  intro i _
  rw [exp_gaussianLog (show 0 < varianceAt r v i from by
    unfold varianceAt
    split <;> positivity)]

/-- Independence is stated on measurable rectangles for the n+1 innovations.
The marginal hypotheses use only the one-dimensional normal density. -/
theorem stationary_density {r v : ℝ} (hr : |r| < 1) (hv : 0 < v) (m : Fin (n + 1) → ℝ)
    (P : Measure (Fin (n + 1) → ℝ)) [IsProbabilityMeasure P]
    (indep : ∀ s : Fin (n + 1) → Set ℝ, (∀ i, MeasurableSet (s i)) →
      P {y | ∀ i, transform r m y i ∈ s i} =
        ∏ i, P {y | transform r m y i ∈ s i})
    (gaussian : ∀ i, P.map (fun y => transform r m y i) =
      volume.withDensity (fun x => ENNReal.ofReal (normalPDF (varianceAt r v i) x))) :
    P = volume.withDensity (fun y => ENNReal.ofReal (exp (
      -((n : ℝ) + 1) / 2 * log (2 * π * v) + log (1 - r^2) / 2 -
        ((y - m) ⬝ᵥ precision n r *ᵥ (y - m)) / (2 * v)))) := by
  let ν := fun i => P.map (fun y => transform r m y i)
  let f := fun (i : Fin (n + 1)) (x : ℝ) => ENNReal.ofReal (normalPDF (varianceAt r v i) x)
  have mt := (transform_volume r m).measurable
  have mi (i : Fin (n + 1)) : Measurable (fun y => transform r m y i) :=
    (measurable_pi_apply i).comp mt
  letI : ∀ i, IsProbabilityMeasure (ν i) :=
    fun i => Measure.isProbabilityMeasure_map (mi i).aemeasurable
  have hp : Measure.pi ν = P.map (transform r m) := by
    apply Measure.pi_eq
    intro s hs
    rw [Measure.map_apply mt (MeasurableSet.univ_pi hs)]
    simp only [ν, Measure.map_apply (mi _) (hs _)]
    convert indep s hs using 2
    · ext y
      simp [Set.mem_pi]
    · rfl
  have mf (i : Fin (n + 1)) : Measurable (f i) := by
    unfold f normalPDF
    fun_prop
  let F := fun x : Fin (n + 1) → ℝ => ∏ i, f i (x i)
  have mF : Measurable F := Finset.measurable_fun_prod _
    (fun i _ => (mf i).comp (measurable_pi_apply i))
  simp_rw [← stationary_likelihood hr hv, pdf_product hr hv m]
  apply (transform_embedding r m).map_injective
  rw [← hp, product_density ν f mf gaussian, push_density volume (transform r m) F mt mF,
    (transform_volume r m).map_eq]

end
end QICNLean.Paper10
