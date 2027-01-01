import QICNLeanV2.InvasivenessDualityAndNonlinearProbing
import QICNLeanV2.WipingOutAndSynchronization
import QICNLeanV2.GlobalIdentifiabilityAndZonotopes

set_option linter.style.header false in
/-!
BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER ·
external_support_certified=false · external_holdout_used=false · human_review_signed=false
-/

namespace QICNLeanV2.DestructiveReadoutAndAmortization

open Set
open scoped RealInnerProductSpace
open QICNLeanV2.MultivariableStopPassivity QICNLeanV2.StopPassivity
open QICNLeanV2.WipingOutAndSynchronization QICNLeanV2.ProbingObstructions
open QICNLeanV2.InvasivenessDualityAndNonlinearProbing
noncomputable section

section Readout

variable {r l M σ ε : ℝ} {x : ℕ → ℝ} {T : ℕ}

def Excursion (x : ℕ → ℝ) (T : ℕ) (l M : ℝ) :=
  (∃ s ≤ T, x s - x 0 = l) ∧ (∃ u ≤ T, x u - x 0 = M) ∧
    ∀ t ≤ T, l ≤ x t - x 0 ∧ x t - x 0 ≤ M

theorem excursion_exists (x : ℕ → ℝ) (T : ℕ) : ∃ l M, Excursion x T l M := by
  have ne : (Finset.range (T + 1)).Nonempty := ⟨0, by simp⟩
  obtain ⟨s, hs, hl⟩ := Finset.exists_min_image _ x ne
  obtain ⟨u, hu, hh⟩ := Finset.exists_max_image _ x ne
  refine ⟨_, _, ⟨s, Nat.le_of_lt_succ (Finset.mem_range.mp hs), rfl⟩,
    ⟨u, Nat.le_of_lt_succ (Finset.mem_range.mp hu), rfl⟩, fun t ht => ?_⟩
  have h := Finset.mem_range.mpr (Nat.lt_succ_of_le ht)
  exact ⟨sub_le_sub (hl t h) le_rfl, sub_le_sub (hh t h) le_rfl⟩

def increments (r : ℝ) (x : ℕ → ℝ) (m : ℝ) (t : ℕ) := stopRollout r m x t - m

def invisible (r l M : ℝ) := Icc (-r - l) (r - M)

def width (r l M : ℝ) := max 0 (2 * r - (M - l))

def erased (r : ℝ) (x : ℕ → ℝ) (T : ℕ) :=
  2 * r - (stopRollout r r x T - stopRollout r (-r) x T)

theorem invisible_iff (hr : 0 ≤ r) (h : Excursion x T l M) (m : ℝ) :
    m ∈ invisible r l M ↔ |m| ≤ r ∧ ∀ t ≤ T, increments r x m t = x t - x 0 := by
  obtain ⟨⟨s, hs, es⟩, ⟨u, hu, eu⟩, bounds⟩ := h
  constructor
  · rintro ⟨ha, hb⟩
    refine ⟨abs_le.mpr (by constructor <;> linarith [bounds 0 (Nat.zero_le _)]), ?_⟩
    intro t ht
    unfold increments
    induction t with
    | zero => simp [stopRollout]
    | succ t ih =>
      have prev := ih (Nat.le_of_succ_le ht)
      have hn := bounds (t + 1) ht
      rw [stopRollout, stopStep, LureSmallGain.clamp,
        max_eq_right (by linarith), min_eq_right (by linarith)]
      linarith
  rintro ⟨hm, he⟩
  unfold increments at he
  constructor
  · linarith [he s hs, abs_le.mp (stopRollout_abs_le hr hm x s)]
  · linarith [he u hu, abs_le.mp (stopRollout_abs_le hr hm x u)]

private theorem range_bound (hr : 0 ≤ r) (h : Excursion x T l M)
    {p q : ℝ} (hp : |p| ≤ r) (hq : |q| ≤ r) :
    |stopRollout r p x T - stopRollout r q x T| ≤ width r l M := by
  obtain ⟨⟨s, hs, es⟩, ⟨u, hu, eu⟩, bounds⟩ := h
  have e : x u - x s = M - l := by linarith
  unfold width
  rw [← e]
  exact scalar_stop_surviving_diameter_bound hr hp hq x hs hu rfl rfl
    (fun t ht => by constructor <;> linarith [bounds t ht])

private theorem witnesses (hr : 0 ≤ r) (h : Excursion x T l M) :
    ∃ a b, |a| ≤ r ∧ |b| ≤ r ∧ b - a = width r l M ∧
      ∀ t ≤ T, stopRollout r b x t - stopRollout r a x t = width r l M := by
  rcases le_total (2 * r) (M - l) with he | he
  · exact ⟨0, 0, by simpa, by simpa, by simp [width, sub_nonpos.mpr he],
      fun _ _ => by simp [width, sub_nonpos.mpr he]⟩
  have hl := (invisible_iff hr h (-r - l)).mp ⟨le_rfl, by linarith⟩
  have hu := (invisible_iff hr h (r - M)).mp ⟨by linarith, le_rfl⟩
  rw [width, max_eq_right (sub_nonneg.mpr he)]
  refine ⟨_, _, hl.1, hu.1, by ring, fun t ht => ?_⟩
  have e := (hu.2 t ht).trans (hl.2 t ht).symm
  unfold increments at e
  linarith

theorem surviving_diameter (hr : 0 ≤ r) (h : Excursion x T l M) :
    stopRollout r r x T - stopRollout r (-r) x T = width r l M ∧
    Metric.ediam ((fun m => stopRollout r m x T) '' Icc (-r) r) =
      ENNReal.ofReal (width r l M) ∧ erased r x T = min (2 * r) (M - l) := by
  obtain ⟨a, b, ha, hb, _, diff⟩ := witnesses hr h
  have hi := range_bound hr h (abs_of_nonneg hr).le
    (show |-r| ≤ r by rw [abs_neg, abs_of_nonneg hr])
  have eq : stopRollout r r x T - stopRollout r (-r) x T = width r l M := by
    apply le_antisymm ((le_abs_self _).trans hi)
    rw [← diff T le_rfl]
    exact sub_le_sub (stopRollout_mono (r := r) (abs_le.mp hb).2 x T)
      (stopRollout_mono (r := r) (abs_le.mp ha).1 x T)
  refine ⟨eq, le_antisymm ?_ ?_, ?_⟩
  · apply Metric.ediam_le
    rintro _ ⟨p, hp, rfl⟩ _ ⟨q, hq, rfl⟩
    rw [edist_dist, Real.dist_eq]
    exact ENNReal.ofReal_le_ofReal (range_bound hr h (abs_le.mpr hp) (abs_le.mpr hq))
  · apply le_trans _ (Metric.edist_le_ediam_of_mem
      (s := (fun m => stopRollout r m x T) '' Icc (-r) r)
      (x := stopRollout r b x T) (y := stopRollout r a x T) ⟨b, abs_le.mp hb, rfl⟩
      ⟨a, abs_le.mp ha, rfl⟩)
    rw [edist_dist, Real.dist_eq, diff T le_rfl]
    exact ENNReal.ofReal_le_ofReal (le_abs_self _)
  rw [erased, eq, width]
  rcases le_total (2 * r) (M - l) with he | he
  · rw [min_eq_left he, max_eq_left (sub_nonpos.mpr he), sub_zero]
  rw [min_eq_right he, max_eq_right (sub_nonneg.mpr he), sub_sub_cancel]

theorem invisible_ediam (hr : 0 ≤ r) (h : Excursion x T l M) :
    Metric.ediam (invisible r l M) =
      Metric.ediam ((fun m => stopRollout r m x T) '' Icc (-r) r) := by
  rw [(surviving_diameter hr h).2.1, invisible, Real.ediam_Icc, width,
    show r - M - (-r - l) = 2 * r - (M - l) by ring]
  rcases le_total (2 * r) (M - l) with e | e
  · rw [max_eq_left (sub_nonpos.mpr e), ENNReal.ofReal_of_nonpos (sub_nonpos.mpr e),
      ENNReal.ofReal_zero]
  rw [max_eq_right (sub_nonneg.mpr e)]

/-- Both extreme states collide with neighbours, yet the lost width is only one. -/
theorem ce_v4_union_diameter :
    let x : ℕ → ℝ := fun t => if t = 0 then 0 else if t = 1 then -1/2 else 1/2
    erased 1 x 2 = 1 ∧ stopRollout 1 (-1) x 2 = stopRollout 1 (-1/2) x 2 ∧
      stopRollout 1 1 x 2 = stopRollout 1 (1/2) x 2 ∧ (1 : ℝ) - (-1) = 2 := by
  norm_num [erased, stopRollout, stopStep, LureSmallGain.clamp, min_def, max_def]

/-- Equality at one time persists for all common future inputs. -/
theorem irreversible {a b : ℝ} (he : stopRollout r a x T = stopRollout r b x T)
    (t : ℕ) (ht : T ≤ t) : stopRollout r a x t = stopRollout r b x t := by
  induction t, ht using Nat.le_induction with
  | base => exact he
  | succ t _ ih => rw [stopRollout, stopRollout, ih]

/-- Before total erasure, the final map is constant on both outer tails.
The equality includes the contact endpoints, even for a degenerate tail. -/
theorem collapsed_tails (hr : 0 ≤ r) (h : Excursion x T l M) (he : M - l ≤ 2 * r) :
    (∀ m ∈ Icc (-r) (-r - l), stopRollout r m x T = stopRollout r (-r - l) x T) ∧
    (∀ m ∈ Icc (r - M) r, stopRollout r m x T = stopRollout r (r - M) x T) ∧
    (-r - l - -r) + (r - (r - M)) = erased r x T := by
  have hl := (invisible_iff hr h (-r - l)).mp ⟨le_rfl, by linarith⟩
  have hu := (invisible_iff hr h (r - M)).mp ⟨by linarith, le_rfl⟩
  obtain ⟨s, hs, es⟩ := h.1
  obtain ⟨u, ht, eu⟩ := h.2.1
  refine ⟨?_, ?_, by rw [(surviving_diameter hr h).2.2, min_eq_right he]; ring⟩
  · rintro m ⟨hm, hm'⟩
    apply irreversible _ T hs
    have eq := hl.2 s hs
    unfold increments at eq
    have ha := stopRollout_abs_le hr (abs_le.mpr ⟨hm, hm'.trans (abs_le.mp hl.1).2⟩) x s
    exact le_antisymm (stopRollout_mono (r := r) hm' x s) (by linarith [abs_le.mp ha])
  rintro m ⟨hm, hm'⟩
  apply irreversible _ T ht
  have eq := hu.2 u ht
  unfold increments at eq
  have ha := stopRollout_abs_le hr (abs_le.mpr ⟨(abs_le.mp hu.1).1.trans hm, hm'⟩) x u
  exact le_antisymm (by linarith [abs_le.mp ha]) (stopRollout_mono (r := r) hm x u)

def Reads (r : ℝ) (x : ℕ → ℝ) (T : ℕ) (σ ε : ℝ) (g : (ℕ → ℝ) → ℝ) :=
  ∀ m, |m| ≤ r → ∀ y, (∀ t ≤ T, |y t - increments r x m t| ≤ σ) → |g y - m| ≤ ε

private theorem common_trace (hr : 0 ≤ r) (h : Excursion x T l M) (hs : 0 ≤ σ) :
    ∃ p q, |p| ≤ r ∧ |q| ≤ r ∧ q - p = min (2 * r) (width r l M + 2 * σ) ∧
      ∃ y : ℕ → ℝ, ∀ t ≤ T, |y t - increments r x p t| ≤ σ ∧
        |y t - increments r x q t| ≤ σ := by
  obtain ⟨a, b, ha, hb, eq, diff⟩ := witnesses hr h
  let D := min (2 * r) (width r l M + 2 * σ)
  have d1 : D ≤ 2 * r := min_le_left _ _
  have d2 : D ≤ width r l M + 2 * σ := min_le_right _ _
  have d3 : width r l M ≤ D := le_min (by linarith [abs_le.mp ha, abs_le.mp hb]) (by linarith)
  have d0 := (le_max_left _ _).trans d3
  let p := min a (r - D)
  let q := p + D
  have pa : p ≤ a := min_le_left _ _
  have pq : q - p = D := by unfold q; ring
  have bq : b ≤ q := by
    unfold q p
    rw [← min_add_add_right, sub_add_cancel]
    exact le_min (by linarith) (abs_le.mp hb).2
  refine ⟨p, q, abs_le.mpr ⟨le_min (abs_le.mp ha).1 (by linarith),
    pa.trans (abs_le.mp ha).2⟩, abs_le.mpr ⟨(abs_le.mp hb).1.trans bq,
      by linarith [show p ≤ r - D from min_le_right _ _]⟩, pq,
    fun t => (increments r x p t + increments r x q t) / 2, fun t ht => ?_⟩
  have low := sub_le_sub (stopRollout_mono (r := r) bq x t) (stopRollout_mono (r := r) pa x t)
  have high := stopRollout_nonexpansive r q p x t
  rw [pq, abs_of_nonneg d0] at high
  unfold increments
  constructor <;> rw [abs_le] <;> constructor <;> linarith [diff t ht, abs_le.mp high]

/-- Arbitrary bounded observation errors. The upper bound only needs the last increment. -/
theorem noisy_minimax_iff (hr : 0 ≤ r) (h : Excursion x T l M) (hs : 0 ≤ σ) :
    (∃ g, Reads r x T σ ε g) ↔ min r (width r l M / 2 + σ) ≤ ε := by
  constructor
  · rintro ⟨g, hg⟩
    obtain ⟨p, q, hp, hq, eq, y, hy⟩ := common_trace hr h hs
    have a := abs_le.mp (hg p hp y fun t ht => (hy t ht).1)
    have b := abs_le.mp (hg q hq y fun t ht => (hy t ht).2)
    rcases min_choice (2 * r) (width r l M + 2 * σ) with e | e
    · exact (min_le_left _ _).trans (by linarith)
    exact (min_le_right _ _).trans (by linarith)
  intro he
  rcases min_le_iff.mp he with e | e
  · exact ⟨fun _ => 0, fun m hm _ _ => by simpa using hm.trans e⟩
  refine ⟨fun y => (stopRollout r r x T + stopRollout r (-r) x T) / 2 - y T,
    fun m hm y hy => ?_⟩
  have hh := abs_le.mp (hy T le_rfl)
  unfold increments at hh
  rw [abs_le]
  constructor <;> linarith [(surviving_diameter hr h).1,
    stopRollout_mono (r := r) (abs_le.mp hm).1 x T, stopRollout_mono (r := r) (abs_le.mp hm).2 x T]

theorem read_erasure_law (hr : 0 ≤ r) (h : Excursion x T l M) (hs : 0 ≤ σ)
    {g} (hg : Reads r x T σ ε g) :
    width r l M / 2 ≤ ε ∧ 2 * r ≤ 2 * ε + erased r x T ∧
    (∀ δ, ε < δ → 2 * r - 2 * δ < erased r x T) ∧
    (ε = 0 → erased r x T = 2 * r ∧ ∀ p q, |p| ≤ r → |q| ≤ r →
      stopRollout r p x T = stopRollout r q x T) := by
  have e := (noisy_minimax_iff hr h hs).mp ⟨g, hg⟩
  have eq : erased r x T = 2 * r - width r l M := by rw [erased, (surviving_diameter hr h).1]
  have lo : width r l M / 2 ≤ ε := by
    apply le_trans _ e
    exact le_min (by unfold width; rw [div_le_iff₀ (by norm_num : (0 : ℝ) < 2)]
                     exact max_le (by linarith) (by linarith [h.2.2 0 (Nat.zero_le _)]))
      (by linarith)
  refine ⟨lo, by linarith, fun δ hδ => by linarith, fun he => ?_⟩
  have hw : 0 ≤ width r l M := le_max_left _ _
  refine ⟨by linarith, fun p q hp hq => ?_⟩
  linarith [abs_le.mp (range_bound hr h hp hq)]

theorem ce_v4_absolute_sensor_breaks_erasure (_hr : 0 ≤ r) (x : ℕ → ℝ)
    {α : ℝ} (ha : α ≠ 0) :
    erased r x 0 = 0 ∧ ∀ m : ℝ, |m| ≤ r → |α * m / α - m| = 0 := by
  exact ⟨by unfold erased; rw [stopRollout, stopRollout]; ring,
    fun m _ => by rw [mul_div_cancel_left₀ _ ha, sub_self, abs_zero]⟩

end Readout

theorem collision_hits_boundary {r a b : ℝ} {x : ℕ → ℝ} {T : ℕ} (hr : 0 ≤ r)
    (ha : |a| ≤ r) (hne : a ≠ b) (eq : stopRollout r a x T = stopRollout r b x T) :
    ∃ t ≤ T, stopRollout r a x t = stopRollout r b x t ∧ |stopRollout r a x t| = r := by
  induction T with
  | zero => exact (hne eq).elim
  | succ t ih =>
    by_cases e : stopRollout r a x t = stopRollout r b x t
    · obtain ⟨k, hk, h⟩ := ih e
      exact ⟨k, Nat.le_succ_of_le hk, h⟩
    refine ⟨_, le_rfl, eq, le_antisymm (stopRollout_abs_le hr ha _ _) ?_⟩
    by_contra! h
    have inside (m) (hm : |stopRollout r m x (t+1)| < r) :
        stopRollout r m x (t+1) = stopRollout r m x t + (x (t+1) - x t) := by
      rw [stopRollout, stopStep, LureSmallGain.clamp, abs_lt] at hm
      rw [stopRollout, stopStep, LureSmallGain.clamp]
      rcases min_choice r (max (-r) (stopRollout r m x t + (x (t+1) - x t))) with h₁ | h₁
      · exact (hm.2.ne h₁).elim
      rw [h₁]
      exact (max_choice _ _).resolve_left (fun he => hm.1.ne (h₁.trans he).symm)
    exact e (add_right_cancel ((inside a h).symm.trans (eq.trans (inside b (eq ▸ h)))))

section Bank

variable {ι H : Type*} [NormedAddCommGroup H] [InnerProductSpace ℝ H]

theorem channel_increment (r p : ι → ℝ) (c : ι → H) (x : ℕ → H) (i : ι) (t : ℕ) :
    coupledRollout r p c x t i - p i =
      increments (r i) (fun k => ⟪c i, x k⟫) (p i) t := by
  unfold increments
  congr 1
  induction t with
  | zero => rfl
  | succ t ih =>
    rw [coupledRollout, coupledBankNext, coupledStopStep, ih, stopRollout]
    congr 1
    exact inner_sub_right _ _ _

/-- Reduction from any differential port reader, including nonorthogonal dictionaries.
Noise in the ith scalar trace costs at most |αᵢ| ‖cᵢ‖ times its amplitude. -/
theorem noisy_coupled_bank_floor (I : Finset ι) (α r : ι → ℝ) (c : ι → H) (x : ℕ → H)
    (i : ι) (hi : i ∈ I) (hr : ∀ j ∈ I, 0 ≤ r j) {T : ℕ} {l M σ η ε : ℝ}
    (h : Excursion (fun t => ⟪c i, x t⟫) T l M) (hs : 0 ≤ σ) (hn : |α i| * σ * ‖c i‖ ≤ η)
    (g : (ℕ → H) → ℝ)
    (read : ∀ p, (∀ j ∈ I, |p j| ≤ r j) → ∀ y : ℕ → H, (∀ t ≤ T,
      ‖y t - coupledBankPort I α c (fun j => coupledRollout r p c x t j - p j)‖ ≤ η) →
        |g y - p i| ≤ ε) :
    min (r i) (width (r i) l M / 2 + σ) ≤ ε ∧
    2 * r i ≤ 2 * ε + erased (r i) (fun t => ⟪c i, x t⟫) T := by
  classical
  let liftTrace := fun (y : ℕ → ℝ) (t : ℕ) (j : ι) =>
    if j = i then y t else increments (r j) (fun k => ⟪c j, x k⟫) 0 t
  let G := fun y => g (fun t => coupledBankPort I α c (liftTrace y t))
  have hg : Reads (r i) (fun t => ⟪c i, x t⟫) T σ ε G := by
    intro m hm y hy
    let p := fun j => if j = i then m else 0
    have hp (j) (hj : j ∈ I) : |p j| ≤ r j := by
      by_cases e : j = i
      · simpa [p, e] using hm
      simp [p, e, hr j hj]
    have he : p i = m := if_pos rfl
    rw [← he]
    apply read p hp
    intro t ht
    simp only [coupledBankPort, channel_increment, ← Finset.sum_sub_distrib]
    rw [Finset.sum_eq_single_of_mem i hi (fun j _ e => by simp [liftTrace, p, e])]
    simp only [liftTrace, if_true, he, ← sub_smul, ← mul_sub, norm_smul, Real.norm_eq_abs,
      abs_mul]
    exact (mul_le_mul_of_nonneg_right (mul_le_mul_of_nonneg_left (hy t ht) (abs_nonneg _))
      (norm_nonneg _)).trans hn
  exact ⟨(noisy_minimax_iff (hr i hi) h hs).mp ⟨G, hg⟩, (read_erasure_law (hr i hi) h hs hg).2.1⟩

end Bank

section Sparse

/-- A continuous sparse code leaving a full support must first lose a coordinate.
At the witness every outside coordinate vanishes too. -/
theorem sparse_support_drop {X : Type*} [TopologicalSpace X] {U : Set X}
    (hc : IsPreconnected U) {a b : X} (ha : a ∈ U) (hb : b ∈ U) {N : ℕ}
    (S : Finset (Fin N)) (E : X → Fin N → ℝ) (he : ContinuousOn E U)
    (sp : ∀ t ∈ U, sparse S.card (E t)) (start : ∀ i ∈ S, E a i ≠ 0)
    (finish : ∃ i ∈ S, E b i = 0) :
    ∃ t ∈ U, (Finset.univ.filter fun i => E t i ≠ 0) ⊂ S := by
  let A := fun t => ∏ i ∈ S, (E t i) ^ 2
  let B := fun t => ∑ i ∈ Sᶜ, (E t i) ^ 2
  have ca : ContinuousOn A U := continuousOn_finsetProd _ fun i _ =>
    ((continuous_apply i).comp_continuousOn he).pow 2
  have cb : ContinuousOn B U := continuousOn_finsetSum _ fun i _ =>
    ((continuous_apply i).comp_continuousOn he).pow 2
  have full (t) (ht : t ∈ U) (all : ∀ i ∈ S, E t i ≠ 0) : B t = 0 ∧ 0 < A t := by
    have eq : S = Finset.univ.filter fun i => E t i ≠ 0 :=
      Finset.eq_of_subset_of_card_le (fun i hi => Finset.mem_filter.mpr
        ⟨Finset.mem_univ _, all i hi⟩) (sp t ht)
    refine ⟨Finset.sum_eq_zero fun i hi => ?_, Finset.prod_pos fun i hi =>
      sq_pos_of_ne_zero (all i hi)⟩
    have z : E t i = 0 := by
      by_contra ne
      exact (Finset.mem_compl.mp hi) (eq.symm ▸ Finset.mem_filter.mpr ⟨Finset.mem_univ _, ne⟩)
    rw [z, zero_pow (by decide : 2 ≠ 0)]
  have left := full a ha start
  have right : A b = 0 := by
    obtain ⟨i, hi, eq⟩ := finish
    exact Finset.prod_eq_zero_iff.mpr ⟨i, hi, by rw [eq]; norm_num⟩
  obtain ⟨t, ht, eq⟩ := hc.intermediate_value ha hb (cb.sub ca)
    (show (0 : ℝ) ∈ Icc (B a - A a) (B b - A b) from
      ⟨sub_nonpos.mpr (left.1.le.trans left.2.le), sub_nonneg.mpr
        (right.le.trans (Finset.sum_nonneg fun _ _ => sq_nonneg _))⟩)
  change B t - A t = 0 at eq
  have miss : ¬ ∀ i ∈ S, E t i ≠ 0 := by
    intro hall
    obtain ⟨h0, hp⟩ := full t ht hall
    linarith
  push Not at miss
  obtain ⟨i, hi, hz⟩ := miss
  have zero : B t = 0 := (sub_eq_zero.mp eq).trans
    (Finset.prod_eq_zero_iff.mpr ⟨i, hi, by rw [hz]; norm_num⟩)
  refine ⟨t, ht, Finset.ssubset_def.mpr ⟨?_, fun h => (Finset.mem_filter.mp (h hi)).2 hz⟩⟩
  intro j hj
  by_contra ne
  have e := (Finset.sum_eq_zero_iff_of_nonneg (fun _ _ => sq_nonneg _)).mp zero j
    (Finset.mem_compl.mpr ne)
  exact (sq_pos_of_ne_zero (Finset.mem_filter.mp hj).2).ne' e

theorem one_sparse_switch {X : Type*} [TopologicalSpace X] {U : Set X}
    (hc : IsPreconnected U) {a b : X} (ha : a ∈ U) (hb : b ∈ U) {N : ℕ}
    (E : X → Fin N → ℝ) (he : ContinuousOn E U) (sp : ∀ t ∈ U, sparse 1 (E t))
    {i : Fin N} (start : E a i ≠ 0) (finish : E b i = 0) : ∃ t ∈ U, E t = 0 := by
  obtain ⟨t, ht, h⟩ := sparse_support_drop hc ha hb {i} E he (by simpa)
    (by simpa) ⟨i, by simp, finish⟩
  have h0 := Finset.card_lt_card h
  rw [Finset.card_singleton, Nat.lt_one_iff, Finset.card_eq_zero] at h0
  refine ⟨t, ht, funext fun j => ?_⟩
  by_contra ne
  exact Finset.notMem_empty j (h0 ▸ Finset.mem_filter.mpr ⟨Finset.mem_univ _, ne⟩)

def axes : Fin 2 → Rd 2 := ![pair 1 0, pair 0 1]

def branch (b t : ℝ) := pair (b + max 0 (1 - 2*t)) (b + max 0 (2*t - 1))

theorem continuous_branch (b : ℝ) : Continuous (branch b) := by
  apply (PiLp.continuous_toLp 2 _).comp
  apply continuous_pi
  intro i
  fin_cases i
  · exact continuous_const.add (continuous_const.max
      (continuous_const.sub (continuous_const.mul continuous_id)))
  exact continuous_const.add (continuous_const.max
    ((continuous_const.mul continuous_id).sub continuous_const))

/-- Displacement 2t−1, opposite axes, both channels initially at their lower stops. -/
theorem stop_bank_branch (b : ℝ) (t : ℝ) (ht : t ∈ Icc (0 : ℝ) 1) :
    let z := coupledBankNext (fun _ : Fin 2 => 1 / 2) (fun _ => -1 / 2)
      (![-1, 1] : Fin 2 → ℝ) (2*t - 1)
    branch b t = pair (b + (z 0 + 1 / 2)) (b + (z 1 + 1 / 2)) := by
  intro z
  have clamp (u : ℝ) (hu : u ≤ 1) :
      stopStep (1 / 2) (-1 / 2) u + 1 / 2 = max 0 u := by
    unfold stopStep LureSmallGain.clamp
    rw [min_eq_right (max_le (by norm_num) (by linarith))]
    rcases le_total u 0 with h | h
    · rw [max_eq_left (by linarith), max_eq_left h]
      ring
    rw [max_eq_right (by linarith), max_eq_right h]
    ring
  have l : z 0 = stopStep (1 / 2) (-1 / 2) (1 - 2*t) := by
    simp [z, coupledBankNext, coupledStopStep]
  have r : z 1 = stopStep (1 / 2) (-1 / 2) (2*t - 1) := by
    simp [z, coupledBankNext, coupledStopStep]
  rw [l, r, clamp _ (by linarith [ht.1]), clamp _ (by linarith [ht.2])]
  rfl

private theorem sparse_pair (z : Fin 2 → ℝ) : sparse 1 z ↔ z 0 = 0 ∨ z 1 = 0 := by
  rw [sparse, Finset.card_le_one]
  constructor
  · intro h
    by_contra! he
    exact (by decide : (0 : Fin 2) ≠ 1) (h 0 (Finset.mem_filter.mpr
      ⟨Finset.mem_univ _, he.1⟩) 1 (Finset.mem_filter.mpr ⟨Finset.mem_univ _, he.2⟩))
  intro he i hi j hj
  have a := (Finset.mem_filter.mp hi).2
  have b := (Finset.mem_filter.mp hj).2
  rcases he with he | he <;> fin_cases i <;> fin_cases j <;> simp_all

private theorem error_sq (b t : ℝ) (z : Fin 2 → ℝ) :
    ‖branch b t - decode axes z‖ ^ 2 =
    (b + max 0 (1 - 2*t) - z 0) ^ 2 + (b + max 0 (2*t - 1) - z 1) ^ 2 := by
  simp [EuclideanSpace.norm_sq_eq, Fin.sum_univ_two, branch, decode, axes, pair, sq_abs]

def hardTop (x : Plane) : Fin 2 → ℝ :=
  if x 1 ≤ x 0 then ![x 0, 0] else ![0, x 1]

/-- Pointwise exact optimization is possible even with hard selection of continuous scores. -/
theorem pointwise_optimum {b : ℝ} (hb : 0 ≤ b) (t : ℝ) :
    (∀ z, sparse 1 z → b ≤ ‖branch b t - decode axes z‖) ∧
    sparse 1 (hardTop (branch b t)) ∧ ‖branch b t - decode axes (hardTop (branch b t))‖ = b := by
  constructor
  · intro z hz
    apply le_of_sq_le_sq _ (norm_nonneg _)
    rw [error_sq]
    rcases (sparse_pair z).mp hz with e | e
    · rw [e, sub_zero]
      exact (pow_le_pow_left₀ hb (le_add_of_nonneg_right (le_max_left _ _)) 2).trans
        (le_add_of_nonneg_right (sq_nonneg _))
    rw [e, sub_zero]
    exact (pow_le_pow_left₀ hb (le_add_of_nonneg_right (le_max_left _ _)) 2).trans
      (le_add_of_nonneg_left (sq_nonneg _))
  rw [sparse_pair]
  unfold hardTop
  split
  · rename_i h
    have he : 2*t - 1 ≤ 0 := by
      change b + max 0 (2*t-1) ≤ b + max 0 (1-2*t) at h
      by_contra! ht
      rw [max_eq_left (by linarith : 1-2*t ≤ 0)] at h
      linarith [le_max_right (0 : ℝ) (2*t-1)]
    refine ⟨Or.inr rfl, (sq_eq_sq₀ (norm_nonneg _) hb).mp ?_⟩
    rw [error_sq]
    simp [branch, pair, max_eq_left he]
  rename_i h
  have he : 1-2*t ≤ 0 := by
    change ¬ b + max 0 (2*t-1) ≤ b + max 0 (1-2*t) at h
    by_contra! ht
    rw [max_eq_left (by linarith : 2*t-1 ≤ 0)] at h
    linarith [le_max_left (0 : ℝ) (1-2*t)]
  refine ⟨Or.inl rfl, (sq_eq_sq₀ (norm_nonneg _) hb).mp ?_⟩
  rw [error_sq]
  simp [branch, pair, max_eq_left he]

def marginCode (x : Plane) : Fin 2 → ℝ :=
  ![max 0 (x 0 - x 1), max 0 (x 1 - x 0)]

theorem sharp_continuous_encoder (b : ℝ) :
    Continuous marginCode ∧ ∀ t, sparse 1 (marginCode (branch b t)) ∧
      ‖branch b t - decode axes (marginCode (branch b t))‖ = Real.sqrt (2*b^2) := by
  constructor
  · apply continuous_pi
    intro i
    fin_cases i
    · exact continuous_const.max ((PiLp.continuous_apply 2 _ 0).sub
        (PiLp.continuous_apply 2 _ 1))
    exact continuous_const.max ((PiLp.continuous_apply 2 _ 1).sub
      (PiLp.continuous_apply 2 _ 0))
  intro t
  rw [sparse_pair, ← sq_eq_sq₀ (norm_nonneg _) (Real.sqrt_nonneg _), error_sq,
    Real.sq_sqrt (by positivity)]
  rcases le_total (2*t) 1 with he | he
  · simp [marginCode, branch, pair, max_eq_left (sub_nonpos.mpr he),
      max_eq_right (sub_nonneg.mpr he)]
    ring
  simp [marginCode, branch, pair, max_eq_right (sub_nonneg.mpr he),
    max_eq_left (sub_nonpos.mpr he)]
  ring

/-- Endpoint activation is a consequence of good approximation, not a premise. -/
theorem sae_continuous_sparse_amortization_gap {b : ℝ} (hb : 0 < b) (hb' : b ≤ 1)
    (E : ℝ → Fin 2 → ℝ) (he : ContinuousOn E (Icc 0 1))
    (sp : ∀ t ∈ Icc (0 : ℝ) 1, sparse 1 (E t)) :
    b < Real.sqrt (2*b^2) ∧
      ∃ t ∈ Icc (0 : ℝ) 1, Real.sqrt (2*b^2) ≤ ‖branch b t - decode axes (E t)‖ := by
  have h0 : (0 : ℝ) ∈ Icc (0 : ℝ) 1 := ⟨le_rfl, zero_le_one⟩
  have h1 : (1 : ℝ) ∈ Icc (0 : ℝ) 1 := ⟨zero_le_one, le_rfl⟩
  refine ⟨by rw [Real.lt_sqrt hb.le]; nlinarith, ?_⟩
  by_cases a : E 0 0 = 0
  · refine ⟨0, h0, Real.sqrt_le_iff.mpr ⟨norm_nonneg _, ?_⟩⟩
    rw [error_sq, a]
    norm_num
    nlinarith [sq_nonneg (b - E 0 1)]
  by_cases c : E 1 0 = 0
  · obtain ⟨t, ht, hz⟩ := one_sparse_switch isPreconnected_Icc h0 h1 E he sp a c
    refine ⟨t, ht, Real.sqrt_le_iff.mpr ⟨norm_nonneg _, ?_⟩⟩
    rw [error_sq, hz, Pi.zero_apply, Pi.zero_apply, sub_zero, sub_zero]
    nlinarith [le_max_left (0 : ℝ) (1-2*t), le_max_left (0 : ℝ) (2*t-1)]
  have hz := ((sparse_pair _).mp (sp 1 h1)).resolve_left c
  refine ⟨1, h1, Real.sqrt_le_iff.mpr ⟨norm_nonneg _, ?_⟩⟩
  rw [error_sq, hz]
  norm_num
  nlinarith [sq_nonneg (b - E 1 0)]

theorem ce_v4_single_support_zero_amortization_gap :
    ∃ E : Plane →ₗ[ℝ] (Fin 2 → ℝ), Continuous E ∧
      ∀ t : ℝ, sparse 1 (E (pair t 0)) ∧ ‖pair t 0 - decode axes (E (pair t 0))‖ = 0 := by
  let E : Plane →ₗ[ℝ] (Fin 2 → ℝ) :=
    { toFun := fun x i => x i
      map_add' := fun _ _ => rfl
      map_smul' := fun _ _ => rfl }
  refine ⟨E, continuous_pi fun i => PiLp.continuous_apply 2 _ i, fun t =>
    ⟨(sparse_pair _).mpr (Or.inr rfl), ?_⟩⟩
  rw [norm_eq_zero, sub_eq_zero]
  ext i
  fin_cases i <;> simp [decode, axes, Fin.sum_univ_two, pair, E]

/-- The selector is unconstrained, including discontinuous Top-1.
A positive winning margin forces a minimum separation in input space. -/
theorem top_one_ambiguity {X : Type*} [PseudoMetricSpace X] (P : X → Fin 2 → ℝ)
    {L γ : ℝ} (lip : ∀ i x y, |P x i - P y i| ≤ L * dist x y)
    {x y : X} (left : γ ≤ P x 0 - P x 1) (right : γ ≤ P y 1 - P y 0) :
    γ ≤ L * dist x y ∧
      ∀ z, P z 0 = P z 1 → |P x 0 - P x 1| ≤ 2 * L * dist x z := by
  refine ⟨by linarith [abs_le.mp (lip 0 x y), abs_le.mp (lip 1 x y)], fun z hz => ?_⟩
  rw [abs_le]
  constructor <;> linarith [abs_le.mp (lip 0 x z), abs_le.mp (lip 1 x z)]

/-- On opposite sides of the stop kink, separation by 2δ in time means
distance √8 δ. Uniform positive margin forces divergence as δ shrinks. -/
theorem stop_kink_lipschitz_cost (P : Plane → Fin 2 → ℝ) (b : ℝ)
    {L γ δ : ℝ} (hd : 0 < δ) (hd' : δ ≤ 1 / 2)
    (lip : ∀ i x y, |P x i - P y i| ≤ L * dist x y)
    (left : γ ≤ P (branch b (1 / 2 - δ)) 0 - P (branch b (1 / 2 - δ)) 1)
    (right : γ ≤ P (branch b (1 / 2 + δ)) 1 - P (branch b (1 / 2 + δ)) 0) :
    (1 / 2 - δ ∈ Icc (0 : ℝ) 1 ∧ 1 / 2 + δ ∈ Icc (0 : ℝ) 1) ∧
      γ / (Real.sqrt 8 * δ) ≤ L := by
  refine ⟨by constructor <;> constructor <;> linarith, ?_⟩
  have h := (top_one_ambiguity P lip left right).1
  have e : dist (branch b (1 / 2 - δ)) (branch b (1 / 2 + δ)) = Real.sqrt 8 * δ := by
    rw [dist_eq_norm, ← sq_eq_sq₀ (norm_nonneg _) (by positivity), mul_pow,
      Real.sq_sqrt (by norm_num)]
    simp only [EuclideanSpace.norm_sq_eq, Fin.sum_univ_two, PiLp.sub_apply, branch, pair,
      Matrix.cons_val_zero, Matrix.cons_val_one, Real.norm_eq_abs, sq_abs,
      max_eq_left (by linarith : 2*(1 / 2 - δ)-1 ≤ 0),
      max_eq_right (by linarith : 0 ≤ 1-2*(1 / 2 - δ)),
      max_eq_right (by linarith : 0 ≤ 2*(1 / 2 + δ)-1),
      max_eq_left (by linarith : 1-2*(1 / 2 + δ) ≤ 0)]
    ring
  rw [e] at h
  exact (div_le_iff₀ (by positivity)).mpr h

/-- Relaxation to bounded off-support leakage. At a tie both coordinates are small. -/
theorem soft_switch_gap (E : ℝ → Fin 2 → ℝ) (he : ContinuousOn E (Icc 0 1))
    {b ρ : ℝ} (hr : ρ ≤ b) (off : ∀ t ∈ Icc (0 : ℝ) 1, min |E t 0| |E t 1| ≤ ρ)
    (left : E 0 1 ≤ E 0 0) (right : E 1 0 ≤ E 1 1) :
    ∃ t ∈ Icc (0 : ℝ) 1, Real.sqrt (2*(b-ρ)^2) ≤ ‖branch b t - decode axes (E t)‖ := by
  obtain ⟨t, ht, eq⟩ := intermediate_value_Icc' zero_le_one
    (((continuous_apply 0).comp_continuousOn he).sub
      ((continuous_apply 1).comp_continuousOn he))
    (show (0 : ℝ) ∈ Icc (E 1 0 - E 1 1) (E 0 0 - E 0 1) from
      ⟨sub_nonpos.mpr right, sub_nonneg.mpr left⟩)
  have e : E t 0 = E t 1 := sub_eq_zero.mp eq
  have h := off t ht
  rw [e, min_self] at h
  have hl : ∀ u : ℝ, (b-ρ)^2 ≤ (b + max 0 u - E t 1)^2 := fun u =>
    pow_le_pow_left₀ (sub_nonneg.mpr hr) (by linarith [abs_le.mp h, le_max_left 0 u]) _
  refine ⟨t, ht, Real.sqrt_le_iff.mpr ⟨norm_nonneg _, ?_⟩⟩
  rw [error_sq, e, two_mul]
  exact add_le_add (hl _) (hl _)

end Sparse
end
end QICNLeanV2.DestructiveReadoutAndAmortization
