import QICNLeanV2.EmpiricalBernstein
import Mathlib.Topology.MetricSpace.HausdorffDistance
import Mathlib.Analysis.SpecialFunctions.Pow.Real
import Mathlib.Data.Finset.Lattice.Fold
import Mathlib.Algebra.BigOperators.Fin
import Mathlib.Tactic.FinCases
import Mathlib.Tactic.NormNum
import Mathlib.Tactic.Positivity

-- The Mathlib header linter requires its own Apache notice. Keep the project license.
set_option linter.style.header false in
/-!
Copyright (c) 2026 QICN-FRAMEWORK. All rights reserved.

# From simultaneous panel bounds to a support infimum
Sampling formulas below are conditional on the indicated mass and independence model.
-/
namespace QICNLeanV2.InfimumCoverage
open Finset
noncomputable section

variable {X : Type*} [PseudoMetricSpace X] {A : Set X} {P : Finset X}
  {ε η L : ℝ} {f g : X → ℝ} {ω : ℝ → ℝ}

def IsEpsCover (A : Set X) (P : Finset X) (ε : ℝ) : Prop :=
  ∀ x ∈ A, ∃ p ∈ P, dist x p ≤ ε

def HasLowerModulus (A : Set X) (f : X → ℝ) (ω : ℝ → ℝ) : Prop :=
  MonotoneOn ω (Set.Ici 0) ∧ ∀ x ∈ A, ∀ y ∈ A, f y - f x ≤ ω (dist x y)

omit [PseudoMetricSpace X] in
def panelMin (P : Finset X) (hP : P.Nonempty) (g : X → ℝ) : ℝ := P.inf' hP g

def shubertPiyavskiiLower (P : Finset X) (hP : P.Nonempty) (g : X → ℝ)
    (ω : ℝ → ℝ) (x : X) : ℝ := P.sup' hP (fun p => g p - ω (dist x p))

theorem hasLowerModulus_of_lipschitz (hL : 0 ≤ L)
    (h : ∀ x ∈ A, ∀ y ∈ A, |f x - f y| ≤ L * dist x y) :
    HasLowerModulus A f (L * ·) :=
  ⟨fun _ _ _ _ hxy => mul_le_mul_of_nonneg_left hxy hL, fun x hx y hy =>
    (neg_le_abs (f x - f y) |>.trans (h x hx y hy)) |>.trans' (by linarith)⟩

theorem shubert_piyavskii_pointwise_lower (hP : P.Nonempty) (sub : ↑P ⊆ A)
    (hm : HasLowerModulus A f ω) (hg : ∀ p ∈ P, g p ≤ f p) {x : X} (hx : x ∈ A) :
    shubertPiyavskiiLower P hP g ω x ≤ f x := by
  apply Finset.sup'_le
  intro p hp
  linarith [hm.2 x hx p (sub hp), hg p hp]

theorem shubert_piyavskii_dominates_uniform_net (hP : P.Nonempty)
    (hc : IsEpsCover A P ε) (hm : MonotoneOn ω (Set.Ici 0)) {x : X} (hx : x ∈ A) :
    panelMin P hP g - ω ε ≤ shubertPiyavskiiLower P hP g ω x := by
  obtain ⟨p, hp, hd⟩ := hc x hx
  exact (sub_le_sub (Finset.inf'_le g hp)
    (hm dist_nonneg (dist_nonneg.trans
      hd) hd)).trans (Finset.le_sup' (fun p => g p - ω (dist x p)) hp)

theorem bddBelow_of_eps_cover (hP : P.Nonempty) (sub : ↑P ⊆ A)
    (hc : IsEpsCover A P ε) (hm : HasLowerModulus A f ω) : BddBelow (f '' A) := by
  refine ⟨panelMin P hP f - ω ε, ?_⟩
  rintro _ ⟨x, hx, rfl⟩
  exact (shubert_piyavskii_dominates_uniform_net hP hc hm.1 hx).trans
    (shubert_piyavskii_pointwise_lower hP sub hm (fun _ _ => le_rfl) hx)

theorem deterministic_infimum_coverage_modulus (hP : P.Nonempty) (sub : ↑P ⊆ A)
    (hc : IsEpsCover A P ε) (hm : HasLowerModulus A f ω) (hg : ∀ p ∈ P, g p - η ≤ f p) :
    panelMin P hP g - η - ω ε ≤ sInf (f '' A) := by
  obtain ⟨z, hz⟩ := hP
  refine le_csInf ⟨f z, z, sub hz, rfl⟩ ?_
  rintro _ ⟨x, hx, rfl⟩
  obtain ⟨p, hp, hd⟩ := hc x hx
  unfold panelMin
  linarith [Finset.inf'_le g hp, hg p hp, hm.2 x hx p (sub hp),
    hm.1 dist_nonneg (dist_nonneg.trans hd) hd]

theorem deterministic_infimum_coverage_lipschitz (hP : P.Nonempty) (sub : ↑P ⊆ A)
    (hc : IsEpsCover A P ε) (hL : 0 ≤ L)
    (hl : ∀ x ∈ A, ∀ y ∈ A, |f x - f y| ≤ L * dist x y)
    (hg : ∀ p ∈ P, g p - η ≤ f p) :
    panelMin P hP g - η - L * ε ≤ sInf (f '' A) :=
  deterministic_infimum_coverage_modulus hP sub hc (hasLowerModulus_of_lipschitz hL hl) hg

def fCone (P : Finset ℝ) (c L x : ℝ) := c - L * Metric.infDist x (P : Set ℝ)

def fHat (c η : ℝ) (_ : ℝ) := c + η

theorem cone_coverage {P : Finset ℝ} (hP : P.Nonempty) (c η : ℝ) (hL : 0 ≤ L)
    (hc : IsEpsCover (Set.Icc 0 1) P ε) :
    panelMin P hP (fHat c η) - η - L * ε ≤ sInf (fCone P c L '' Set.Icc 0 1) := by
  unfold panelMin fHat
  rw [Finset.inf'_const]
  apply le_csInf ((Set.nonempty_Icc.mpr (by norm_num)).image _)
  rintro _ ⟨x, hx, rfl⟩
  obtain ⟨p, hp, hd⟩ := hc x hx
  have hi := (Metric.infDist_le_dist_of_mem (s := (P : Set ℝ)) hp).trans hd
  unfold fCone
  linarith [mul_le_mul_of_nonneg_left hi hL]

theorem level1_cone_sharpness {P : Finset ℝ} (hP : P.Nonempty) (c η : ℝ) (hL : 0 ≤ L)
    (hc : IsEpsCover (Set.Icc 0 1) P ε)
    (hatt : ∃ xStar ∈ Set.Icc (0 : ℝ) 1, Metric.infDist xStar (P : Set ℝ) = ε) :
    sInf (fCone P c L '' Set.Icc 0 1) = panelMin P hP (fHat c η) - η - L * ε := by
  obtain ⟨x, hx, hd⟩ := hatt
  refine le_antisymm ?_ (cone_coverage hP c η hL hc)
  have hb : BddBelow (fCone P c L '' Set.Icc 0 1) := by
    refine ⟨c - L * ε, ?_⟩
    rintro _ ⟨y, hy, rfl⟩
    obtain ⟨p, hp, h⟩ := hc y hy
    exact sub_le_sub_left (mul_le_mul_of_nonneg_left
      ((Metric.infDist_le_dist_of_mem hp).trans h) hL) _
  refine (csInf_le hb (Set.mem_image_of_mem _ hx)).trans ?_
  unfold fCone panelMin fHat
  rw [hd, Finset.inf'_const]
  linarith

theorem level1_cone_oversized_radius_strict_ineq :
    let P : Finset ℝ := {1/2}
    IsEpsCover (Set.Icc 0 1) P (3/4) ∧
    sInf (fCone P 1 1 '' Set.Icc 0 1) = 1/2 ∧
    panelMin P (singleton_nonempty _) (fHat 1 (1/8)) - 1/8 - 1 * (3/4) = 1/4 ∧
    1/4 < (1/2 : ℝ) := by
  have hc : IsEpsCover (Set.Icc (0 : ℝ) 1) {1/2} (1/2) := by
    intro x hx
    refine ⟨_, mem_singleton_self _, ?_⟩
    rw [Real.dist_eq, abs_le]
    constructor <;> linarith [hx.1, hx.2]
  have eq := level1_cone_sharpness (singleton_nonempty _) 1 (1/8) (L := 1) (by norm_num) hc
    ⟨0, by norm_num, by norm_num [Metric.infDist_singleton, Real.dist_eq]⟩
  refine ⟨fun x hx => ?_, ?_⟩
  · obtain ⟨p, hp, hd⟩ := hc x hx
    exact ⟨p, hp, by linarith⟩
  · norm_num [eq, panelMin, fHat]

def sensCoeff : Fin 6 → ℝ := ![1, 4, 2, 2, 4, 2]
def sharpSensCoeff : Fin 6 → ℝ := ![1, 4, 2, 2, 4, 1]

def clip (x : ℝ) := max 0 (min 1 x)

def signedMin (lo hi cut : ℝ) := min (hi - cut) (cut - lo)

/-- lo and hi are the maximum low and minimum high. The other signed minima
range over subsets of the rows contributing to the overall minimum. -/
theorem scoreLegibility_eq_min (lo hi cut q noise a b c : ℝ) (hn : 0 < noise)
    (ha : signedMin lo hi cut ≤ a) (hb : signedMin lo hi cut ≤ b)
    (hc : signedMin lo hi cut ≤ c) :
    let m := signedMin lo hi cut
    let L2 := clip (m - noise)
    let L6 := clip (signedMin lo hi q)
    min (min (clip (hi - lo)) L2) (min (clip a) (min (clip b) (min (clip c) L6))) =
      min L2 L6 := by
  have mono : Monotone clip := fun _ _ h => max_le_max le_rfl (min_le_min le_rfl h)
  set m := signedMin lo hi cut
  have sep : 2 * m ≤ hi - lo := by
    unfold m signedMin
    linarith [min_le_left (hi - cut) (cut - lo), min_le_right (hi - cut) (cut - lo)]
  have hs : clip (m - noise) ≤ clip (hi - lo) := by
    by_cases h : m ≤ 0
    · unfold clip
      rw [max_eq_left ((min_le_right _ _).trans (by linarith : m - noise ≤ 0))]
      exact le_max_left _ _
    exact mono (by linarith)
  dsimp only
  rw [min_eq_right hs]
  exact le_antisymm (min_le_min le_rfl ((min_le_right _ _).trans
    ((min_le_right _ _).trans (min_le_right _ _))))
    (le_min (min_le_left _ _) (le_min ((min_le_left _ _).trans (mono (by linarith)))
    (le_min ((min_le_left _ _).trans (mono (by linarith)))
      (min_le_min (mono (by linarith)) le_rfl))))

private theorem minBound {a b c d r : ℝ} (h : |a - c| ≤ r) (k : |b - d| ≤ r) :
    |min a b - min c d| ≤ r := (abs_min_sub_min_le_max ..).trans (max_le h k)

private theorem clipBound {a b r : ℝ} (h : |a - b| ≤ r) : |clip a - clip b| ≤ r := by
  have z := (abs_nonneg _).trans h
  exact (abs_max_sub_max_le_max ..).trans
    (max_le (by simpa using z) (minBound (by simpa using z) h))

private theorem signedBound {a b c d r : ℝ} (t : ℝ) (h : |a - c| ≤ r) (k : |b - d| ≤ r) :
    |signedMin a b t - signedMin c d t| ≤ r := by
  apply minBound
  · simpa using k
  · simpa [abs_sub_comm] using h

/-- Scalar sufficient statistics in order: persistence clearance, other/own distances,
maximum jump, trace distance, minimum null exit, rival/model losses, low/high extrema.
The design and structural flags are frozen. -/
def scores (x : Fin 10 → ℝ) (step cut q noise : ℝ) : Fin 6 → ℝ :=
  ![x 0, clip (x 1 - x 2), clip (step - x 3), min (x 4) (x 5), clip (x 6 - x 7),
    min (clip (signedMin (x 8) (x 9) cut - noise)) (clip (signedMin (x 8) (x 9) q))]

def instrumentBound (x y : Fin 10 → ℝ) (r : ℝ) : Prop :=
  ∀ i, |x i - y i| ≤ (![1,2,2,2,2,1,2,2,1,1] : Fin 10 → ℝ) i * r

/-- Supremum and infimum aggregation preserve pointwise error, including
the nested extrema in box clearance, trace distance and the matched windows. -/
theorem extrema_error {ι : Type*} {S : Finset ι} (hs : S.Nonempty)
    {u v : ι → ℝ} {r : ℝ} (h : ∀ i ∈ S, |u i - v i| ≤ r) :
    |S.sup' hs u - S.sup' hs v| ≤ r ∧ |S.inf' hs u - S.inf' hs v| ≤ r := by
  rw [abs_sub_le_iff, abs_sub_le_iff]
  constructor
  · constructor <;> rw [sub_le_iff_le_add] <;> apply sup'_le <;> intro i hi <;>
      linarith [(abs_le.mp (h i hi)).1, (abs_le.mp (h i hi)).2, le_sup' u hi, le_sup' v hi]
  · constructor <;> rw [sub_le_comm] <;> apply le_inf' <;> intro i hi <;>
      linarith [(abs_le.mp (h i hi)).1, (abs_le.mp (h i hi)).2, inf'_le u hi, inf'_le v hi]

theorem pair_error {a b c d r : ℝ} (h : |a - c| ≤ r) (k : |b - d| ≤ r) :
    |(a - b) - (c - d)| ≤ 2 * r := by
  rw [abs_le] at *
  constructor <;> linarith

theorem operational_sensitivity {x y : Fin 10 → ℝ} {r : ℝ} (h : instrumentBound x y r)
    (s t q n : ℝ) (i : Fin 6) :
    |scores x s t q n i - scores y s t q n i| ≤ sharpSensCoeff i * r ∧
    sharpSensCoeff i * r ≤ sensCoeff i * r := by
  have h0 := h 0
  have h1 := h 1
  have h2 := h 2
  have h3 := h 3
  have h4 := h 4
  have h5 := h 5
  have h6 := h 6
  have h7 := h 7
  have h8 := h 8
  have h9 := h 9
  simp only [Matrix.cons_val, one_mul] at h0 h1 h2 h3 h4 h5 h6 h7 h8 h9
  have hr := (abs_nonneg _).trans h0
  fin_cases i <;> norm_num [scores, sharpSensCoeff, sensCoeff, Matrix.cons_val]
  · exact h0
  · exact clipBound ((pair_error h1 h2).trans (by linarith))
  · apply clipBound
    simpa [abs_sub_comm] using h3
  · exact minBound h4 (by linarith)
  · exact clipBound ((pair_error h6 h7).trans (by linarith))
  · refine ⟨minBound (clipBound ?_) (clipBound (signedBound q h8 h9)), by linarith⟩
    simpa using signedBound t h8 h9

/-- A common radius 1/32. A centre moving right separates the left rival
and approaches the right match, realizing opposite changes of 2r. -/
theorem sharp_sensitivity_attained :
    ∃ x y : Fin 10 → ℝ, instrumentBound x y (1/32) ∧
      ∀ i, |scores x 1 (1/2) (1/2) (1/16) i - scores y 1 (1/2) (1/2) (1/16) i| =
        sharpSensCoeff i * (1/32) := by
  refine ⟨![1/4,1/4,1/4,1/4,1/4,1/2,1/4,1/4,1/4,3/4],
    ![9/32,5/16,3/16,5/16,5/16,1/2,5/16,3/16,7/32,25/32], ?_, ?_⟩
  all_goals intro i; fin_cases i <;> simp only [scores, sharpSensCoeff, Matrix.cons_val,
    Matrix.cons_val_zero] <;>
    norm_num [signedMin, clip, min_def, max_def]

theorem legibility_clause_sharp :
    clip (25/32 - 7/32) - clip (3/4 - 1/4) = 2 * (1/32) ∧
    let leg := fun a b => min (clip (signedMin a b (1/2) - 1/16)) (clip (signedMin a b (1/2)))
    leg (7/32) (25/32) - leg (1/4) (3/4) = 1/32 := by
  norm_num [signedMin, clip, min_def, max_def]

/-- Pointwise level suffices for an intersection-union test at any fixed false component. -/
theorem iu_one_sided_reduction {Ω ι : Type*} (μ : Set Ω → ℝ) (mono : Monotone μ)
    (reject : ι → Set Ω) (i : ι) {α : ℝ} (level : μ (reject i) ≤ α) :
    μ (⋂ j, reject j) ≤ α := (mono (Set.iInter_subset _ i)).trans level

theorem simultaneous_panel_family_budget {ι : Type*} (S : Finset ι) (hs : S.Nonempty)
    (risk : ι → ℝ) (α : ℝ) (h : ∀ i ∈ S, risk i ≤ α / S.card) :
    ∑ i ∈ S, risk i ≤ α := by
  have hn : (S.card : ℝ) ≠ 0 := by exact_mod_cast (card_pos.mpr hs).ne'
  refine (sum_le_sum h).trans ?_
  rw [sum_const, nsmul_eq_mul, mul_div_cancel₀ _ hn]

theorem paper4_panel_falsation_headroom {ωε Dhat Dbar e eta g tz tn : ℝ}
    (hω : 0 ≤ ωε) (herr : |Dhat - Dbar| ≤ 2 * L * e)
    (halt : Dbar ≤ eta - g + tz + ωε) (hgap : tn + tz + 4 * L * e + ωε < g) :
    Dhat < eta - tn - 2 * L * e := by
  have hsafe : tn + tz + 4 * L * e + max 0 ωε < g := by rwa [max_eq_right hω]
  linarith only [hsafe, le_max_right 0 ωε, halt, (abs_le.mp herr).2]

theorem one_sub_pow_le_exp {p : ℝ} (hp : p ≤ 1) (n : ℕ) :
    (1 - p)^n ≤ Real.exp (n * (-p)) := by
  rw [Real.exp_nat_mul]
  exact pow_le_pow_left₀ (by linarith) (by linarith [Real.add_one_le_exp (-p)]) _

theorem one_sub_pow_ge_exp {p : ℝ} (hp : p < 1) (n : ℕ) :
    Real.exp (n * (-(p / (1 - p)))) ≤ (1 - p)^n := by
  rw [Real.exp_nat_mul, Real.exp_neg, inv_eq_one_div]
  apply pow_le_pow_left₀ (by positivity)
  rw [div_le_iff₀ (Real.exp_pos _)]
  have h : 0 < 1 - p := by linarith
  have hh := mul_le_mul_of_nonneg_left (Real.add_one_le_exp (p / (1 - p))) h.le
  rw [mul_add, mul_div_cancel₀ _ h.ne'] at hh
  linarith

theorem random_target_ball_sample_size {p δ : ℝ} {n : ℕ} (hp : p ≤ 1) (hd : 0 < δ)
    (hn : -Real.log δ ≤ n * p) : (1 - p)^n ≤ δ :=
  (one_sub_pow_le_exp hp n).trans ((Real.exp_le_exp.mpr
    (by linarith : (n : ℝ) * -p ≤ Real.log δ)).trans_eq (Real.exp_log hd))

theorem random_uniform_cover_theta_split {Q : Finset X} (θ : ℝ)
    (net : IsEpsCover A Q (θ * ε)) (hit : IsEpsCover (↑Q : Set X) P ((1 - θ) * ε)) :
    IsEpsCover A P ε := by
  intro x hx
  obtain ⟨q, hq, h⟩ := net x hx
  obtain ⟨p, hp, k⟩ := hit q hq
  exact ⟨p, hp, by linarith [dist_triangle x q p]⟩

theorem random_uniform_cover_sample_size {p δ N : ℝ} {n : ℕ}
    (hp : p ≤ 1) (hd : 0 < δ) (hN : 0 < N) (hn : Real.log N - Real.log δ ≤ n * p) :
    N * (1 - p)^n ≤ δ := by
  rw [mul_comm, ← le_div_iff₀ hN]
  apply random_target_ball_sample_size hp (by positivity)
  rw [Real.log_div hd.ne' hN.ne']
  linarith

theorem curse_of_dimensionality_sample_lower {r δ : ℝ} {d n : ℕ}
    (hp : r ^ d < 1) (hr : 0 < r) (h : (1 - r ^ d) ^ n ≤ δ) :
    (1 - r^d) * (-Real.log δ) / r^d ≤ n := by
  have he := (one_sub_pow_ge_exp hp n).trans h
  have ht := Real.log_le_log (Real.exp_pos _) he
  rw [Real.log_exp, mul_neg, ← mul_div_assoc, ← neg_div] at ht
  rw [div_le_iff₀ (by positivity : 0 < r^d)]
  have hh := (div_le_iff₀ (by linarith : 0 < 1 - r^d)).mp ht
  linarith

/-- With N panel sites and B/N replicates, balance N^(-1/d) against (N/B)^(1/k). -/
private theorem balance {B d k : ℝ} (hb : 0 < B) (hd : 0 < d) (hk : 0 < k) :
    (B ^ (d / (d+k))) ^ (-(1/d)) = (B ^ (d / (d+k)) / B) ^ (1/k) := by
  rw [← Real.rpow_sub_one hb.ne', ← Real.rpow_mul hb.le, ← Real.rpow_mul hb.le]
  congr 1
  field_simp
  ring

theorem hoeffding_budget_rate_exponent {B d : ℝ} (hb : 0 < B) (hd : 0 < d) :
    (B ^ (d / (d+2))) ^ (-(1/d)) = (B ^ (d / (d+2)) / B) ^ (1/2 : ℝ) :=
  balance hb hd (by norm_num)

theorem eb_low_variance_rate_exponent {B d : ℝ} (hb : 0 < B) (hd : 0 < d) :
    (B ^ (d / (d+1))) ^ (-(1/d)) = B ^ (d / (d+1)) / B := by
  simpa using balance hb hd (k := 1) (by norm_num)

theorem hilbBox_tail {K M : ℕ} (h : K ≤ M) :
    ∑ j ∈ Ico K M, ((1/2 : ℝ)^(j+1))^2 ≤ (1/4 : ℝ)^K / 3 := by
  suffices ∑ j ∈ Ico K M, ((1/2 : ℝ)^(j+1))^2 + (1/4 : ℝ)^M / 3 =
      (1/4 : ℝ)^K / 3 by linarith [show 0 ≤ (1/4 : ℝ)^M by positivity]
  induction M, h using Nat.le_induction with
  | base => simp
  | succ M h ih =>
    rw [sum_Ico_succ_top h, ← pow_mul, mul_comm (M+1), pow_mul]
    norm_num
    rw [pow_succ]
    linarith

theorem hilbBox_truncation_cover_bound {K M : ℕ} (hk : 1 ≤ K) (h : K ≤ M)
    (x y : ℕ → ℝ) (head : ∀ j < K, |x j - y j| ≤ ε / Real.sqrt (2 * K))
    (tail : ∀ j ≥ K, y j = 0) (box : ∀ j, |x j| ≤ (1 / 2 : ℝ) ^ (j + 1))
    (cut : (1 / 4 : ℝ) ^ K / 3 ≤ ε ^ 2 / 2) :
    ∑ j ∈ range M, (x j - y j)^2 ≤ ε^2 := by
  have hp : (0 : ℝ) < K := by exact_mod_cast hk
  rw [← sum_range_add_sum_Ico _ h]
  have hh : ∑ j ∈ range K, (x j - y j)^2 ≤ ε^2 / 2 := by
    refine (sum_le_sum (s := range K) (fun j hj =>
      sq_le_sq.mpr ((head j (mem_range.mp hj)).trans (le_abs_self _)))).trans ?_
    rw [sum_const, card_range, nsmul_eq_mul, div_pow, Real.sq_sqrt (by positivity)]
    exact le_of_eq (by field_simp)
  have ht : ∑ j ∈ Ico K M, (x j - y j)^2 ≤ ε^2 / 2 := by
    refine le_trans (sum_le_sum ?_) ((hilbBox_tail h).trans cut)
    intro j hj
    rw [tail j (mem_Ico.mp hj).1, sub_zero]
    exact sq_le_sq.mpr ((box j).trans (le_abs_self _))
  linarith

/-- A continuous well of arbitrary width. Smooth wells are tested separately in NumPy. -/
theorem ce1_no_modulus_evasion (P : Finset ℝ) (z w : ℝ) (hw : 0 < w)
    (hz : z ∈ Set.Icc (0 : ℝ) 1) (gap : ∀ p ∈ P, w ≤ |p - z|) :
    ∃ u : ℝ → ℝ, Continuous u ∧ (∀ p ∈ P, u p = 1) ∧ ∃ x ∈ Set.Icc 0 1, u x = 0 := by
  refine ⟨fun x => min 1 (|x - z| / w),
    continuous_const.min ((continuous_id.sub continuous_const).abs.div_const _),
    fun p hp => min_eq_left ((le_div_iff₀ hw).mpr (by simpa using gap p hp)),
    z, hz, by simp⟩

theorem ce2_no_cover_radius_evasion :
    ¬ IsEpsCover (Set.Icc (0 : ℝ) 1) {0} (1/2) ∧
    (∀ p ∈ ({0} : Finset ℝ), 1 - p = 1) ∧ 1 - (1 : ℝ) < 1 - 1/2 := by
  refine ⟨fun h => ?_, by simp, by norm_num⟩
  obtain ⟨p, hp, hd⟩ := h 1 (by norm_num)
  rw [mem_singleton.mp hp, Real.dist_eq] at hd
  norm_num at hd

theorem ce3_mean_vs_infimum_gap (N : ℕ) (hn : 2 ≤ N) :
    ∃ (u : Fin N → ℝ) (h : (univ : Finset (Fin N)).Nonempty),
      panelMin univ h u = 0 ∧ (∑ i, u i) / N = 1 - 1 / N := by
  let z : Fin N := ⟨0, by omega⟩
  let u := fun i : Fin N => if i = z then (0 : ℝ) else 1
  refine ⟨u, ⟨⟨0, by omega⟩, Finset.mem_univ _⟩, le_antisymm ?_ ?_, ?_⟩
  · exact (inf'_le u (mem_univ z)).trans (by simp [u])
  · exact le_inf' _ _ (by intro i _; unfold u; split <;> norm_num)
  · have hu : u = fun i => 1 - if i = z then (1 : ℝ) else 0 := by
      funext i
      by_cases h : i = z <;> simp [u, h]
    have hp : (0 : ℝ) < N := by exact_mod_cast (by omega : 0 < N)
    rw [hu, sum_sub_distrib]
    simp
    field_simp

theorem ce5_uncorrected_union_explosion {α : ℝ} (ha : 0 < α) (hb : α < 1) :
    α < 1 - (1 - α)^2 := by nlinarith

end
end QICNLeanV2.InfimumCoverage
