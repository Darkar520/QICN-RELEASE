import QICNLeanV2.PassiveOpacityAndHomotopy
import QICNLeanV2.ProbingObstructions
import QICNLeanV2.GlobalIdentifiabilityAndZonotopes
import QICNLeanV2.WipingOutAndSynchronization
import Mathlib.Analysis.InnerProductSpace.Projection.Submodule

set_option linter.style.header false in
/-!
BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER ·
external_support_certified=false · external_holdout_used=false · human_review_signed=false
-/

namespace QICNLeanV2.InvasivenessDualityAndNonlinearProbing

open Finset
open scoped RealInnerProductSpace
open QICNLeanV2.MultivariableStopPassivity QICNLeanV2.PassiveOpacityAndHomotopy
open QICNLeanV2.ProbingObstructions QICNLeanV2.GlobalIdentifiabilityAndZonotopes
open QICNLeanV2.StopPassivity QICNLeanV2.WipingOutAndSynchronization
noncomputable section

section Energy

variable {ι H : Type*} [Fintype ι] [NormedAddCommGroup H] [InnerProductSpace ℝ H]
variable {α r p q u : ι → ℝ} {c : ι → H} {M K D : Op H} {x v f : ℕ → H}
variable {m : ℕ → ι → ℝ} {T : ℕ} {ρ γ G : ℝ}

theorem ce_v3_injective_bank_passive_identifiable (ha : ∀ i, 0 < α i)
    (hc : LinearIndependent ℝ c)
    (he : coupledBankPort univ α c p = coupledBankPort univ α c q) : p = q := by
  have hz : ∑ i, (α i * (p i - q i)) • c i = 0 := by
    simp only [mul_sub, sub_smul, sum_sub_distrib]
    exact sub_eq_zero.mpr he
  funext i
  exact sub_eq_zero.mp ((mul_eq_zero.mp ((linearIndependent_iff'.mp hc) _ _ hz i
    (mem_univ i))).resolve_left (ha i).ne')

omit [Fintype ι] in
/-- A conservative minimum, also valid for zero axes. -/
theorem positive_tube [Finite ι] (w s : ι → ℝ) (hw : ∀ i, 0 ≤ w i) (hs : ∀ i, 0 < s i) :
    ∃ ρ > 0, ∀ i, w i * ρ < s i := by
  classical
  letI := Fintype.ofFinite ι
  by_cases h : (univ : Finset ι).Nonempty
  · obtain ⟨j, _, hj⟩ := exists_min_image univ (fun i => s i / (1 + w i)) h
    have hd (i) : 0 < 1 + w i := by linarith [hw i]
    have hp := div_pos (hs j) (hd j)
    refine ⟨_, hp, fun i => ?_⟩
    have h' := (le_div_iff₀ (hd i)).mp (hj i (mem_univ _))
    linarith
  exact ⟨1, one_pos, fun i => (h ⟨i, mem_univ _⟩).elim⟩

def slackRadius (r p : ι → ℝ) (c : ι → H) (h : (univ : Finset ι).Nonempty) :=
  univ.inf' h fun i => (r i - |p i|) / (2 * (1 + ‖c i‖))

omit [InnerProductSpace ℝ H] in
theorem slackRadius_spec (h : (univ : Finset ι).Nonempty) (hr : ∀ i, |p i| < r i)
    (c : ι → H) : 0 < slackRadius r p c h ∧
      ∀ i, ‖c i‖ * slackRadius r p c h < r i - |p i| := by
  have hpos : 0 < slackRadius r p c h :=
    (lt_inf'_iff _).mpr fun i _ => div_pos (sub_pos.mpr (hr i)) (by positivity)
  refine ⟨hpos, fun i => ?_⟩
  have hi : slackRadius r p c h ≤ (r i - |p i|) / (2 * (1 + ‖c i‖)) :=
    inf'_le _ (mem_univ i)
  have hb := (le_div_iff₀ (by positivity : 0 < 2 * (1 + ‖c i‖))).mp hi
  nlinarith [mul_nonneg (norm_nonneg (c i)) hpos.le]

def shifted (p u : ι → ℝ) (t : ℝ) (i : ι) := p i + t * u i

theorem affine_fiber (hk : coupledBankPort univ α c u = 0) (p : ι → ℝ) (t : ℝ) :
    coupledBankPort univ α c (shifted p u t) = coupledBankPort univ α c p := by
  unfold coupledBankPort at *
  simp only [shifted, mul_add, add_smul, sum_add_distrib]
  have h : ∑ i, (α i * (t * u i)) • c i = t • ∑ i, (α i * u i) • c i := by
    rw [smul_sum]
    exact sum_congr rfl fun i _ => by rw [smul_smul, mul_left_comm]
  rw [h, hk, smul_zero, add_zero]

private theorem energy_split (ha : ∀ i, 0 < α i) (hu : u ≠ 0) (p : ι → ℝ)
    {t : ℝ} (ht : 0 < t) :
    bankEnergy univ α p < bankEnergy univ α (shifted p u t) ∨
    bankEnergy univ α p < bankEnergy univ α (shifted p u (-t)) := by
  have h : 0 < ∑ i, α i * (t * u i) ^ 2 := by
    obtain ⟨i, hi⟩ := Function.ne_iff.mp hu
    exact sum_pos' (fun i _ => mul_nonneg (ha i).le (sq_nonneg _))
      ⟨i, mem_univ _, mul_pos (ha i) (sq_pos_of_ne_zero (mul_ne_zero ht.ne' hi))⟩
  have eq : bankEnergy univ α (shifted p u t) + bankEnergy univ α (shifted p u (-t)) -
      (bankEnergy univ α p + bankEnergy univ α p) = ∑ i, α i * (t * u i) ^ 2 := by
    unfold bankEnergy storage shifted
    rw [← sum_add_distrib, ← sum_add_distrib, ← sum_sub_distrib]
    exact sum_congr rfl fun i _ => by ring
  by_contra! h'
  linarith

omit [InnerProductSpace ℝ H] in
private theorem prefix_l2 (f : ℕ → H) {t : ℕ} (ht : t ≤ T) : l2 f t ≤ l2 f T :=
  Real.sqrt_le_sqrt (sum_le_sum_of_subset_of_nonneg (range_mono ht) fun _ _ _ => sq_nonneg _)

def PlantGain (K : Op H) (γ : ℝ) (T : ℕ) (G : ℝ) :=
  (∃ κ > 0, LowerBound K κ ∧ G = Real.sqrt (2 * κ * γ)) ∨
    (K = 0 ∧ 0 < T ∧ G = γ / Real.sqrt T)

theorem displacement_certificate (hs : IsSymmetricOp M) (hK : IsSymmetricOp K)
    (hm : LowerBound M 0) (hd : LowerBound D γ) (hg : 0 < γ) (ha : ∀ i, 0 < α i)
    (hr : ∀ i, |m 0 i| < r i) (traj : mimoTraj univ M K D α r c x v m f)
    (hv : v 0 = 0) (he : K (x 0) + coupledBankPort univ α c (m 0) = 0)
    (gain : PlantGain K γ T G) :
    0 < G ∧ ∀ t ≤ T, ‖x t - x 0‖ ≤ l2 f T / G := by
  have ha' : ∀ i ∈ univ, 0 ≤ α i := fun i _ => (ha i).le
  have hr' : ∀ i, |m 0 i| ≤ r i := fun i => (hr i).le
  rcases gain with ⟨κ, hk, hk', rfl⟩ | ⟨rfl, ht, rfl⟩
  · refine ⟨by positivity, fun t h => ?_⟩
    exact (mimo_relative_displacement_bound_stiff hs hK hm hk' hd hk hg ha' hr' traj hv he t).trans
      (div_le_div_of_nonneg_right (prefix_l2 f h) (by positivity))
  simp only [zero_apply, zero_add] at he
  refine ⟨by positivity, fun t h => ?_⟩
  apply (mimo_relative_displacement_bound_integrator hs hm hd hg ha' hr' traj hv he t).trans
  rw [div_div_eq_mul_div, mul_comm (l2 f T)]
  exact div_le_div_of_nonneg_right (mul_le_mul
    (Real.sqrt_le_sqrt (Nat.cast_le.mpr h)) (prefix_l2 f h)
      (Real.sqrt_nonneg _) (Real.sqrt_nonneg _)) hg.le

omit [Fintype ι] in
private theorem strictly_elastic {z : ℕ → ι → ℝ}
    (hz : ∀ t, z (t + 1) = coupledBankNext r (z t) c (delta x t))
    (tube : ∀ t ≤ T, ∀ i, |z 0 i + ⟪c i, x t - x 0⟫| < r i) (t : ℕ) (ht : t ≤ T) :
    ∀ i, |z t i| < r i := by
  have eq (j : ℕ) (hj : j ≤ T) (i : ι) : z j i = z 0 i + ⟪c i, x j - x 0⟫ := by
    induction j with
    | zero => simp
    | succ j ih =>
      have hh := abs_lt.mp (tube (j + 1) hj i)
      rw [hz, coupledBankNext, coupledStopStep, stopStep, ih (Nat.le_of_succ_le hj), delta,
        add_assoc, ← inner_add_right, show x j - x 0 + (x (j + 1) - x j) =
          x (j + 1) - x 0 by abel, LureSmallGain.clamp,
        max_eq_right hh.1.le, min_eq_right hh.2.le]
  intro i
  rw [eq t ht]
  exact tube t ht i

theorem universal_invasiveness_identifiability_duality
    (hs : IsSymmetricOp M) (hK : IsSymmetricOp K) (hm : LowerBound M 0)
    (hd : LowerBound D γ) (hg : 0 < γ) (ha : ∀ i, 0 < α i) (hr : ∀ i, |m 0 i| < r i)
    (traj : mimoTraj univ M K D α r c x v m f) (hv : v 0 = 0)
    (he : K (x 0) + coupledBankPort univ α c (m 0) = 0)
    (hu : u ≠ 0) (hk : coupledBankPort univ α c u = 0)
    (gain : PlantGain K γ T G) (hρ : 0 < ρ) (slack : ∀ i, ‖c i‖ * ρ < r i - |m 0 i|) :
    0 < (G * ρ) ^ 2 ∧ ((∑ t ∈ range T, ‖f t‖ ^ 2) < (G * ρ) ^ 2 →
      (∀ t ≤ T, ∀ i, |m t i| < r i) ∧
      ∃ ε > 0, (∀ a : ℝ, |a| ≤ ε →
        let z := bankRollout r c (shifted (m 0) u a) x
        (∀ t < T, mimoStep univ M K D α r c (x t) (v t) (z t) (f t)
          (x (t + 1)) (v (t + 1)) (z (t + 1))) ∧
        ∀ t ≤ T, coupledBankPort univ α c (m t) = coupledBankPort univ α c (z t) ∧
          ∀ i, |z t i| < r i ∧ z t i - m t i = a * u i) ∧
        ∃ a : ℝ, |a| = ε ∧ shifted (m 0) u a ≠ m 0 ∧
          bankEnergy univ α (m 0) < bankEnergy univ α (shifted (m 0) u a)) := by
  classical
  obtain ⟨hG, bound⟩ := displacement_certificate hs hK hm hd hg ha hr traj hv he gain
  refine ⟨by positivity, fun budget => ?_⟩
  have hdisp (t) (ht : t ≤ T) : ‖x t - x 0‖ ≤ ρ := by
    apply (bound t ht).trans
    rw [div_le_iff₀ hG, mul_comm]
    exact Real.sqrt_le_iff.mpr ⟨mul_nonneg hG.le hρ.le, budget.le⟩
  obtain ⟨ε, heps, hsmall⟩ := positive_tube (fun i => |u i|)
    (fun i => r i - |m 0 i| - ‖c i‖ * ρ) (fun _ => abs_nonneg _)
    (fun i => sub_pos.mpr (slack i))
  have inner (t) (ht : t ≤ T) (i) : |⟪c i, x t - x 0⟫| ≤ ‖c i‖ * ρ :=
    (abs_real_inner_le_norm _ _).trans (mul_le_mul_of_nonneg_left (hdisp t ht) (norm_nonneg _))
  have tube (t) (ht : t ≤ T) (i) : |m 0 i + ⟪c i, x t - x 0⟫| < r i :=
    (abs_add_le _ _).trans_lt (by linarith [inner t ht i, slack i])
  refine ⟨strictly_elastic (fun j => (traj j).2.2) tube, ε, heps, ?_, ?_⟩
  · intro a ha' z
    have tube' (t) (ht : t ≤ T) (i) : |z 0 i + ⟪c i, x t - x 0⟫| < r i := by
      change |m 0 i + a * u i + _| < _
      apply (abs_add_le _ _).trans_lt
      have h := abs_add_le (m 0 i) (a * u i)
      rw [abs_mul] at h
      linarith [inner t ht i, hsmall i, mul_le_mul_of_nonneg_right ha' (abs_nonneg (u i))]
    have hi := elastic_fiber_trajectory_invariance (T := T) traj
      (affine_fiber hk (m 0) a).symm (fun t ht i _ => ⟨(tube t ht i).le, (tube' t ht i).le⟩)
    refine ⟨hi.1, fun t ht => ⟨(hi.2 t ht).1, fun i => ⟨?_, ?_⟩⟩⟩
    · exact strictly_elastic (z := z) (fun _ => rfl) tube' t ht i
    have hd' : m t i - z t i = m 0 i - (m 0 i + a * u i) := (hi.2 t ht).2.1 i (mem_univ _)
    linarith
  obtain ⟨a, hab, he'⟩ : ∃ a, |a| = ε ∧ bankEnergy univ α (m 0) <
      bankEnergy univ α (shifted (m 0) u a) := by
    rcases energy_split ha hu (m 0) heps with h | h
    · exact ⟨ε, abs_of_pos heps, h⟩
    exact ⟨-ε, by rw [abs_neg, abs_of_pos heps], h⟩
  exact ⟨a, hab, fun h => (ne_of_lt he') (by rw [h]), he'⟩

end Energy

section Recovery
variable {ι κ H : Type*} [NormedAddCommGroup H] [InnerProductSpace ℝ H]

/-- Exact force cost of prescribing one displacement at the implicit port. -/
theorem realize_kick (I : Finset ι) (M K D : Op H) (α r : ι → ℝ) (c : ι → H)
    (x v : H) (m : ι → ℝ) (w : H) :
    let z := coupledBankNext r m c w
    let V := (2 : ℝ) • w - v
    let F := M (V - v) + K (mid x (x + w)) + D w + coupledBankPort I α c z
    mimoStep I M K D α r c x v m F (x + w) V z := by
  intro z V F
  rw [mimoStep, add_sub_cancel_left]
  refine ⟨?_, by unfold F; abel, rfl⟩
  rw [mid, show v + V = (2 : ℝ) • w by unfold V; abel, smul_smul,
    show (1 / 2 : ℝ) * 2 = 1 by norm_num, one_smul]

theorem saturated_reset (r p : ι → ℝ) (c : ι → H) (w : H)
    (hp : ∀ i, |p i| ≤ r i) (hw : ∀ i, 2 * r i ≤ |⟪c i, w⟫|) :
    coupledBankNext r p c w = fun i => if 0 ≤ ⟪c i, w⟫ then r i else -r i := by
  funext i
  have h := scalar_stop_single_step_wiping_out ((abs_nonneg _).trans (hp i))
    (hp i) (d := ⟪c i, w⟫)
  split
  · rename_i he
    exact h.1 (by simpa [abs_of_nonneg he] using hw i)
  rename_i he
  have h' := hw i
  rw [abs_of_neg (lt_of_not_ge he)] at h'
  exact h.2 (by linarith)

def response (I : Finset ι) (α r p : ι → ℝ) (c : ι → H) (w v : H) :=
  let y := fun d => coupledBankPort I α c
    (coupledBankNext r (coupledBankNext r p c d) c ((-2 : ℝ) • v))
  (-(1 / 2 : ℝ)) • (y w + y (-w))

theorem reversal_identifies_canonical_weights (I : Finset ι) (J : Finset κ)
    (α r p : ι → ℝ) (c : ι → H) (β s q : κ → ℝ) (b : κ → H) (w : H)
    (hr : ∀ i ∈ I, 0 < r i) (hs : ∀ i ∈ J, 0 < s i)
    (hc : ∀ i ∈ I, c i ≠ 0) (hb : ∀ i ∈ J, b i ≠ 0)
    (hp : ∀ i ∈ I, |p i| ≤ r i) (hq : ∀ i ∈ J, |q i| ≤ s i)
    (hw : ∀ i ∈ I, 2 * r i ≤ |⟪c i, w⟫|) (hw' : ∀ i ∈ J, 2 * s i ≤ |⟪b i, w⟫|) :
    (∀ v, response I α r p c w v = response J β s q b w v) ↔
      ∀ u : H, ‖u‖ = 1 → ∀ τ : ℝ, 0 < τ →
        canonicalWeight I α r c u τ = canonicalWeight J β s b u τ := by
  rw [← coupledBank_global_identifiability_iff I α r c J β s b hr hc hs hb]
  apply forall_congr'
  intro v
  have h1 : response I α r p c w v = zeroMemoryLoading I α r c v :=
    bank_reversal_recovers_loading I α r c (fun i hi => (hr i hi).le) p hp w v hw
  have h2 : response J β s q b w v = zeroMemoryLoading J β s b v :=
    bank_reversal_recovers_loading J β s b (fun i hi => (hs i hi).le) q hq w v hw'
  rw [h1, h2]

theorem ce_norm_alone_insufficient (L : ℝ) (hl : 2 ≤ L) :
    2 ≤ ‖pair L 0‖ ∧ ‖pair 0 1‖ = 1 ∧
    coupledStopStep 1 0 (pair 0 1) (pair L 0) ≠
    coupledStopStep 1 (1 / 2) (pair 0 1) (pair L 0) := by
  have h := PiLp.norm_apply_le (pair L 0) 0
  refine ⟨le_trans hl ((le_abs_self L).trans h), ?_, ?_⟩
  · have he : ‖pair 0 1‖ ^ 2 = 1 := by
      norm_num [EuclideanSpace.norm_sq_eq, Fin.sum_univ_two, pair]
    nlinarith [norm_nonneg (pair 0 1)]
  norm_num [coupledStopStep, stopStep, LureSmallGain.clamp, PiLp.inner_apply,
    Fin.sum_univ_two, pair, max_def, min_def]

theorem ce_reset_destroys_initial :
    (0 : ℝ) ≠ 1 / 2 ∧ stopStep 1 0 2 = stopStep 1 (1 / 2) 2 := by
  norm_num [stopStep, LureSmallGain.clamp, min_def, max_def]

end Recovery

section Risk
variable {X Y Z : Type*} [PseudoMetricSpace Z] {π : X → Y} {F : X → Z}

theorem minimax_fiber_ediam (g : Y → Z) (b : Y) {ε : ℝ}
    (h : ∀ x, π x = b → dist (F x) (g b) ≤ ε) :
    Metric.ediam (F '' {x | π x = b}) ≤ ENNReal.ofReal (2 * ε) := by
  apply Metric.ediam_le
  rintro _ ⟨x, hx, rfl⟩ _ ⟨y, hy, rfl⟩
  rw [edist_dist]
  exact ENNReal.ofReal_le_ofReal (by
    linarith [dist_triangle_right (F x) (F y) (g b), h x hx, h y hy])

theorem positive_conditional_variance {E : Type*} [NormedAddCommGroup E]
    [InnerProductSpace ℝ E] [DecidableEq Y] (S : Finset X) (w : X → ℝ) (hw : ∀ i ∈ S, 0 ≤ w i)
    (π : X → Y) (F : X → E) (g : Y → E) {i j : X} (hi : i ∈ S) (hj : j ∈ S)
    (wi : 0 < w i) (wj : 0 < w j) (h : π i = π j) (hne : F i ≠ F j) :
    let V := ∑ x ∈ S, w x * ‖F x - condExp S w π F (π x)‖ ^ 2
    0 < V ∧ V ≤ ∑ x ∈ S, w x * ‖F x - g (π x)‖ ^ 2 := by
  refine ⟨sum_pos' (fun x hx => mul_nonneg (hw x hx) (sq_nonneg _)) ?_,
    hilbert_l2_bayes_probing_lower_bound hw π F g⟩
  by_cases he : F i = condExp S w π F (π i)
  · rw [h] at he
    exact ⟨j, hj, mul_pos wj (sq_pos_of_ne_zero (norm_ne_zero_iff.mpr
      (sub_ne_zero.mpr fun e => hne (he.trans e.symm))))⟩
  exact ⟨i, hi, mul_pos wi (sq_pos_of_ne_zero (norm_ne_zero_iff.mpr (sub_ne_zero.mpr he)))⟩

theorem lipschitz_probe_tradeoff_and_blowup [PseudoMetricSpace Y] (g : Y → Z)
    {x y : X} {δ σ L : ℝ} (hd : 0 < δ) (near : dist (π x) (π y) ≤ δ)
    (sep : σ ≤ dist (F x) (F y)) (hl : 0 ≤ L)
    (lip : ∀ a b, dist (g a) (g b) ≤ L * dist a b) :
    let e := max (dist (F x) (g (π x))) (dist (F y) (g (π y)))
    (σ - L * δ) / 2 ≤ e ∧ ∀ ε, e < ε → ε < σ / 2 → (σ - 2 * ε) / δ < L := by
  intro e
  have h : (σ - L * δ) / 2 ≤ e := near_fiber_lipschitz_probe_lower near sep g hl lip
    (le_max_left _ _) (le_max_right _ _)
  exact ⟨h, fun ε he _ => (div_lt_iff₀ hd).mpr (by linarith)⟩

def relu {n : ℕ} (x : Rd n) : Rd n := WithLp.toLp 2 fun i => max 0 (x i)

theorem relu_nonexpansive {n : ℕ} (x y : Rd n) : ‖relu x - relu y‖ ≤ ‖x - y‖ := by
  apply le_of_sq_le_sq _ (norm_nonneg _)
  rw [EuclideanSpace.norm_sq_eq, EuclideanSpace.norm_sq_eq]
  apply sum_le_sum
  intro i _
  change ‖max (0 : ℝ) (x i) - max 0 (y i)‖ ^ 2 ≤ ‖x i - y i‖ ^ 2
  rw [Real.norm_eq_abs, Real.norm_eq_abs, sq_abs, sq_abs]
  rcases le_total 0 (x i) with h | h <;> rcases le_total 0 (y i) with k | k <;>
    simp only [max_eq_left, max_eq_right, h, k] <;> nlinarith

theorem relu_layer_product {n m : ℕ} (A : Rd n →L[ℝ] Rd m) (b : Rd m)
    (g : Rd m → Z) {L : ℝ} (hl : 0 ≤ L) (lip : ∀ x y, dist (g x) (g y) ≤ L * dist x y)
    (x y : Rd n) :
    dist (g (relu (A x + b))) (g (relu (A y + b))) ≤ (L * ‖A‖) * dist x y := by
  apply (lip _ _).trans
  rw [dist_eq_norm, dist_eq_norm, mul_assoc]
  apply mul_le_mul_of_nonneg_left _ hl
  apply (relu_nonexpansive _ _).trans
  rw [add_sub_add_right_eq_sub, ← map_sub]
  exact A.le_opNorm _

end Risk

section Sparse
variable {M k s : ℕ}

def decode (W : Fin M → Rd k) (z : Fin M → ℝ) := ∑ i, z i • W i

def supportSpace (W : Fin M → Rd k) (S : Finset (Fin M)) :=
  Submodule.span ℝ (W '' (S : Set (Fin M)))

def sparse (s : ℕ) (z : Fin M → ℝ) := (univ.filter fun i => z i ≠ 0).card ≤ s

theorem sparse_union (W : Fin M → Rd k) (hs : s ≤ M) :
    let A := powersetCard s (univ : Finset (Fin M))
    A.card = M.choose s ∧
    (∀ S ∈ A, Module.finrank ℝ (supportSpace W S) ≤ s) ∧
    ∀ z, sparse s z → ∃ S ∈ A, decode W z ∈ supportSpace W S := by
  classical
  intro A
  refine ⟨by simp [A], ?_, ?_⟩
  · intro S hS
    have h : supportSpace W S = Submodule.span ℝ (↑(S.image W) : Set (Rd k)) := by
      rw [coe_image]; rfl
    rw [h]
    apply (finrank_span_le_card _).trans
    simpa [(mem_powersetCard.mp hS).2] using
      (card_image_le (s := S) (f := W))
  intro z hz
  obtain ⟨S, hsub, hsize⟩ := exists_superset_card_eq hz (by simpa using hs)
  refine ⟨S, mem_powersetCard.mpr ⟨subset_univ _, hsize⟩, ?_⟩
  apply Submodule.sum_mem
  intro i hi
  by_cases he : z i = 0
  · simp [he]
  exact Submodule.smul_mem _ _ (Submodule.subset_span ⟨i, hsub (mem_filter.mpr ⟨hi, he⟩), rfl⟩)

private theorem signed_unit (V : Submodule ℝ (Rd k)) (hV : Module.finrank ℝ V < k)
    (x : Rd k) : ∃ u ∈ Vᗮ, ‖u‖ = 1 ∧ 0 ≤ ⟪x, u⟫ := by
  have h : Vᗮ ≠ ⊥ := by
    intro he
    rw [Submodule.orthogonal_eq_bot_iff.mp he, finrank_top, finrank_euclideanSpace_fin] at hV
    exact lt_irrefl _ hV
  obtain ⟨v, hv, hn⟩ := Submodule.exists_mem_ne_zero_of_ne_bot h
  let u := ‖v‖⁻¹ • v
  have hu : u ∈ Vᗮ := Vᗮ.smul_mem _ hv
  have he : ‖u‖ = 1 := by
    rw [show u = _ from rfl, norm_smul_of_nonneg (by positivity),
      inv_mul_cancel₀ (norm_ne_zero_iff.mpr hn)]
  rcases le_total 0 ⟪x, u⟫ with h' | h'
  · exact ⟨u, hu, he, h'⟩
  exact ⟨-u, Vᗮ.neg_mem hu, by rw [norm_neg, he], by rw [inner_neg_right]; linarith⟩

/-- Doubling protects old distances. A signed unit normal separates the next space. -/
private theorem separate_spaces {ι : Type*} (A : Finset ι) (V : ι → Submodule ℝ (Rd k))
    (hv : ∀ i ∈ A, Module.finrank ℝ (V i) < k) :
    ∃ x : Rd k, ‖x‖ ≤ (3 : ℝ) ^ A.card ∧ ∀ i ∈ A, ∀ y ∈ V i, 1 ≤ ‖x - y‖ := by
  classical
  induction A using Finset.induction_on with
  | empty => exact ⟨0, by simp, by simp⟩
  | @insert i A hi ih =>
    obtain ⟨x, hx, h⟩ := ih (fun j hj => hv j (mem_insert_of_mem hj))
    obtain ⟨u, hu, he, hs⟩ := signed_unit (V i) (hv i (mem_insert_self _ _)) x
    refine ⟨(2 : ℝ) • x + u, ?_, ?_⟩
    · rw [card_insert_of_notMem hi, pow_succ]
      apply (norm_add_le _ _).trans
      rw [norm_smul_of_nonneg (by norm_num : (0 : ℝ) ≤ 2), he]
      linarith [one_le_pow₀ (by norm_num : (1 : ℝ) ≤ 3) (n := A.card)]
    intro j hj y hy
    rcases mem_insert.mp hj with rfl | hj
    · have hz := (Submodule.mem_orthogonal _ _).mp hu y hy
      have hb := real_inner_le_norm ((2 : ℝ) • x + u - y) u
      rw [inner_sub_left, inner_add_left, real_inner_smul_left, real_inner_self_eq_norm_sq,
        hz, he] at hb
      linarith
    have hb := h j hj _ ((V j).smul_mem ((2 : ℝ)⁻¹) hy)
    have hn := norm_sub_norm_le ((2 : ℝ) • (x - (2 : ℝ)⁻¹ • y)) (-u)
    rw [norm_smul_of_nonneg (by norm_num : (0 : ℝ) ≤ 2), norm_neg, he, smul_sub,
      smul_inv_smul₀ (by norm_num : (2 : ℝ) ≠ 0), sub_neg_eq_add, sub_add_eq_add_sub] at hn
    linarith

theorem sae_sparse_amortization_lower_bound (W : Fin M → Rd k) (hs : s ≤ M) (hk : s < k) :
    0 < (3 ^ M.choose s : ℝ)⁻¹ ∧ ∃ x : Rd k, ‖x‖ = 1 ∧
      ∀ z, sparse s z → (3 ^ M.choose s : ℝ)⁻¹ ≤ ‖x - decode W z‖ := by
  obtain ⟨hc, hd, hmem⟩ := sparse_union W hs
  obtain ⟨x, hx, h⟩ := separate_spaces (powersetCard s univ) (supportSpace W)
    (fun i hi => (hd i hi).trans_lt hk)
  rw [hc] at hx
  obtain ⟨S, hS, _⟩ := hmem 0 (by simp [sparse])
  have hp : 0 < ‖x‖ := by
    simpa only [sub_zero] using one_pos.trans_le (h S hS _ (Submodule.zero_mem _))
  refine ⟨by positivity, ‖x‖⁻¹ • x, ?_, ?_⟩
  · rw [norm_smul_of_nonneg (by positivity), inv_mul_cancel₀ hp.ne']
  intro z hz
  obtain ⟨T, hT, ht⟩ := hmem z hz
  have hb := h T hT _ ((supportSpace W T).smul_mem ‖x‖ ht)
  apply (one_div_le_one_div_of_le hp hx |>.trans' (le_of_eq (one_div _).symm)).trans
  rw [one_div]
  have eq : ‖x‖⁻¹ • x - decode W z = ‖x‖⁻¹ • (x - ‖x‖ • decode W z) := by
    rw [smul_sub, inv_smul_smul₀ hp.ne']
  rw [eq, norm_smul_of_nonneg (by positivity)]
  simpa only [mul_one] using mul_le_mul_of_nonneg_left hb (inv_pos.mpr hp).le

theorem sae_dictionary_gauge_nonidentifiability :
    let a := fun _ : Bool => (1 : ℝ)
    let b := fun i : Bool => if i then (3 : ℝ) / 2 else 1 / 2
    let z := fun d : ℝ => coupledBankNext a 0 a d
    (∀ d : ℝ, gram univ a a d = gram univ b a d) ∧
    (∀ d : ℝ, |d| ≤ 1 → coupledBankPort univ a a (z d) = 2 * d ∧
      coupledBankPort univ b a (z d) = 2 * d) ∧
    (∀ y : ℝ, 0 ≤ y →
      (coupledBankPort univ a a (fun _ => max 0 (y / 2)) - y) ^ 2 = 0 ∧
      (coupledBankPort univ b a (fun _ => max 0 (y / 2)) - y) ^ 2 = 0) ∧
    coupledBankPort (univ.erase true) a a (z (1 / 2)) -
      coupledBankPort (univ.erase true) b a (z (1 / 2)) = 1 / 4 := by
  intro a b z
  have eq (d : ℝ) (hd : |d| ≤ 1) (i : Bool) : z d i = d := by
    simp [z, coupledBankNext, coupledStopStep, a, stopStep, LureSmallGain.clamp,
      max_eq_right (abs_le.mp hd).1, min_eq_right (abs_le.mp hd).2]
  refine ⟨fun d => ?_, fun d hd => ?_, fun y hy => ?_, ?_⟩
  · simp [gram, coupledBankPort, a, b]
    ring
  · simp [coupledBankPort, eq d hd, a, b]
    ring
  · rw [max_eq_right (by linarith : 0 ≤ y / 2)]
    simp [coupledBankPort, a, b]
    constructor <;> ring
  norm_num [coupledBankPort, a, b, eq (1 / 2) (by norm_num), Fintype.univ_bool]

end Sparse

theorem paired_bayes_floor {H Y : Type*} [NormedAddCommGroup H] [InnerProductSpace ℝ H]
    (p q : H) (y : Y) (g : Y → H) :
    ‖p - q‖ ^ 2 / 4 ≤ (‖p - g y‖ ^ 2 + ‖q - g y‖ ^ 2) / 2 := by
  have h := sq_nonneg ‖(p - g y) + (q - g y)‖
  rw [norm_add_sq_real] at h
  have h' := norm_sub_sq_real (p - g y) (q - g y)
  rw [sub_sub_sub_cancel_right] at h'
  linarith

theorem ce_constant_probe : ∃ F : Bool → ℝ, ∃ g : Unit → ℝ,
    ∀ i, ‖F i - g ()‖ ^ 2 = 0 := ⟨fun _ => 0, fun _ => 0, by simp⟩

theorem ce_zero_weights (p q : Bool → ℝ) :
    bankEnergy univ 0 p = bankEnergy univ 0 q := by simp [bankEnergy]

/-- Starting at speed 9/2 gives a step of length 2 at zero forcing with two stops. -/
theorem ce_free_initial_velocity :
    let I : Op ℝ := ContinuousLinearMap.id ℝ ℝ
    let u := fun _ : Bool => (1 : ℝ)
    mimoStep univ I I I u u u 0 (9 / 2) 0 0 2 (-1 / 2) u ∧
    ∀ i, |u i| = 1 := by
  norm_num [mimoStep, mid, coupledBankPort, coupledBankNext, coupledStopStep, stopStep,
    LureSmallGain.clamp, max_def, min_def, funext_iff]

end

end QICNLeanV2.InvasivenessDualityAndNonlinearProbing
