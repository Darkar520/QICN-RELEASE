import QICNLean.QICNStateSpectralBounds
import QICNLean.QICNGoldenMeanParameter
import QICNLean.QICNCompactInverseLimit
import QICNLean.QICNWeightedSupCompleteness

/-! Constant-disk dynamics, canonical cuts and completeness in the weighted SUP metric. -/
namespace QICNLean.M5ExactMatchBridge

noncomputable section
universe u v

section Disk
open TypedBanachWitness GoldenMeanDomain GoldenMeanParameter

theorem projection_nonexpansive (f g : B) : ‖projection f - projection g‖ ≤ ‖f - g‖ := by
  rw [projection, projection, ← map_sub j, j_norm]
  refine (BaseSufficiency.radialDisk_nonexpansive _ _).trans ?_
  rw [← map_sub average]
  exact (average.le_opNorm _).trans (mul_le_of_le_one_left (norm_nonneg _) average_norm_le)

theorem projection_lipschitz : LipschitzWith 1 projection := by
  apply LipschitzWith.of_dist_le_mul
  intro f g
  simpa [dist_eq_norm] using projection_nonexpansive f g

theorem projection_mem_constantDisk (f : B) :
    projection f ∈ j '' Metric.closedBall (0 : E) 1 :=
  ⟨_, BaseSufficiency.radialDisk_mem (average f), rfl⟩

theorem transition_mem_constantDisk (u : ℝ) (f : B) :
    transition u f ∈ j '' Metric.closedBall (0 : E) 1 :=
  projection_mem_constantDisk _

theorem admissible_isClosed : IsClosed {x : ℕ → Bool | admissible x} := by
  have h : {x : ℕ → Bool | admissible x} =
      ⋂ n : ℕ, ({x | x n = false} ∪ {x | x (n + 1) = false}) := by
    ext x
    simp only [Set.mem_iInter, Set.mem_setOf_eq, Set.mem_union, admissible]
    apply forall_congr'
    intro n
    cases x n <;> simp
  rw [h]
  exact isClosed_iInter fun n => (isClosed_eq (continuous_apply n) continuous_const).union
    (isClosed_eq (continuous_apply (n + 1)) continuous_const)

theorem admissible_isCompact : IsCompact {x : ℕ → Bool | admissible x} :=
  admissible_isClosed.isCompact

variable {r : ℝ}

private theorem geometric_tail (hr : 0 ≤ r) (hr' : r < 1) (x : ℕ → Bool) (N : ℕ) :
    let s := ∑ k ∈ Finset.range N, if x k then r ^ (k + 1) else 0
    s ≤ encoding r x ∧ encoding r x ≤ s + r ^ (N + 1) / (1 - r) := by
  let f (k : ℕ) : ℝ := if x k then r ^ (k + 1) else 0
  have h0 (k : ℕ) : 0 ≤ f k := by unfold f; split <;> positivity
  have hle (k : ℕ) : f k ≤ r ^ (k + 1) := by unfold f; split <;> simp [pow_nonneg hr]
  have hg := summable_geometric_of_lt_one hr hr'
  have hs : Summable f := Summable.of_nonneg_of_le h0 hle
    (by simpa only [pow_succ] using hg.mul_right r)
  have hb : (∑' k, f (k + N)) ≤ r ^ (N + 1) / (1 - r) := by
    calc
      _ ≤ ∑' k : ℕ, r ^ k * r ^ (N + 1) :=
        ((summable_nat_add_iff N).mpr hs).tsum_le_tsum
          (fun k => by simpa only [← pow_add, Nat.add_assoc] using hle (k + N))
          (hg.mul_right _)
      _ = _ := by rw [tsum_mul_right, tsum_geometric_of_lt_one hr hr', div_eq_mul_inv, mul_comm]
  change (∑ k ∈ Finset.range N, f k) ≤ ∑' k, f k ∧
    (∑' k, f k) ≤ (∑ k ∈ Finset.range N, f k) + _
  rw [← hs.sum_add_tsum_nat_add N]
  exact ⟨le_add_of_nonneg_right (tsum_nonneg fun _ => h0 _), add_le_add_right hb _⟩

theorem encoding_dist_le_of_prefix_eq (hr : 0 ≤ r) (hr' : r < 1)
    {x y : ℕ → Bool} {N : ℕ} (h : ∀ k < N, x k = y k) :
    dist (encoding r x) (encoding r y) ≤ r ^ (N + 1) / (1 - r) := by
  have hx := geometric_tail hr hr' x N
  have hy := geometric_tail hr hr' y N
  have he : (∑ k ∈ Finset.range N, if x k then r ^ (k + 1) else 0) =
      ∑ k ∈ Finset.range N, if y k then r ^ (k + 1) else 0 :=
    Finset.sum_congr rfl fun k hk => by rw [h k (Finset.mem_range.mp hk)]
  rw [Real.dist_eq, abs_le]
  constructor <;> linarith [hx.1, hx.2, hy.1, hy.2]

theorem encoding_continuous (hr : 0 ≤ r) (hr' : r < 1) : Continuous (encoding r) := by
  refine continuous_tsum (f := fun k (x : ℕ → Bool) => if x k then r ^ (k + 1) else 0)
    (u := fun k => r ^ (k + 1)) (fun k => ?_) ?_ ?_
  · exact (continuous_of_discreteTopology (f := fun b : Bool => if b then r ^ (k + 1) else 0)).comp
      (continuous_apply k)
  · simpa only [pow_succ] using (summable_geometric_of_lt_one hr hr').mul_right r
  · intro k x
    split <;> simp [Real.norm_eq_abs, abs_of_nonneg hr, pow_nonneg hr]

theorem parameterSet_isCompact : IsCompact parameterSet :=
  admissible_isCompact.image (encoding_continuous ratio_positive.le ratio_lt_one)

theorem equilibrium_continuous : Continuous equilibrium :=
  j.continuous.comp (((continuous_const.mul continuous_id).min continuous_const).smul continuous_const)

theorem equilibrium_image_isCompact : IsCompact (equilibrium '' parameterSet) :=
  parameterSet_isCompact.image equilibrium_continuous

theorem prop_q3verify_complete :
    (∀ z : E, average (j z) = z) ∧ ‖average‖ ≤ 1 ∧
    (∀ f : B, projection f ∈ j '' Metric.closedBall (0 : E) 1) ∧
    (∀ u : ℝ, ∀ f : B, transition u f ∈ j '' Metric.closedBall (0 : E) 1) ∧
    parameterSet.Nonempty ∧ IsCompact parameterSet ∧ IsCompact (equilibrium '' parameterSet) ∧
    (∀ u ∈ parameterSet, transition u (equilibrium u) = equilibrium u ∧
      ∃! f : B, transition u f = f) ∧
    ‖liftedK‖ = 1 / 2 ∧ ∀ u : ℝ, ContractingWith (1 / 2) (transition u) :=
  ⟨average_j, average_norm_le, projection_mem_constantDisk, transition_mem_constantDisk,
    ⟨_, half_mem_parameter_set⟩, parameterSet_isCompact, equilibrium_image_isCompact,
    fun u hu => ⟨equilibrium_fixed u (parameter_mem_interval u hu).1,
      unique_equilibrium u (parameter_mem_interval u hu).1⟩,
    StateSpectralBounds.liftedK_norm, transition_contracting⟩

end Disk

section Tower
variable {S : ℕ → Type u} (p : (n : ℕ) → S (n + 1) → S n)

def eval (t : ℕ) (x : ProjectiveHistories p) := x.val t

def prefixEval (t : ℕ) (x : ProjectiveHistories p) : (k : Fin (t + 1)) → S k :=
  fun k => eval p k x

def NFD := ∀ t, ¬ Function.Injective (eval p t)

theorem eq_le_of_eq_stage {x y : ProjectiveHistories p} {n k : ℕ}
    (h : eval p n x = eval p n y) (hk : k ≤ n) : eval p k x = eval p k y := by
  induction hk using Nat.decreasingInduction with
  | self => exact h
  | of_succ k _ ih =>
    exact (x.property k).symm.trans ((congrArg (p k) ih).trans (y.property k))

theorem nfd_obstructs_all_decoders (h : NFD p) (t : ℕ) :
    ¬ Function.Injective (eval p t) ∧
    (∀ {Y : Type v} (g : S t → Y), ¬ Function.Injective (g ∘ eval p t)) ∧
    (¬ ∃ D : S t → ProjectiveHistories p, Function.LeftInverse D (eval p t)) ∧
    ¬ Function.Injective (prefixEval p t) := by
  refine ⟨h t, fun g hg => h t (fun _ _ e => hg (congrArg g e)), ?_, ?_⟩
  · rintro ⟨D, hD⟩
    exact h t hD.injective
  · intro hp
    exact h t fun _ _ he => hp (funext fun k => eq_le_of_eq_stage p he (Nat.le_of_lt_succ k.isLt))

/-- A point on either branch supplies all nonemptiness needed for the lift. -/
theorem late_branch_obstructs_cut (hs : ∀ n, Function.Surjective (p n))
    {t n : ℕ} (ht : t ≤ n) {a b : S (n + 1)} (hne : a ≠ b) (he : p n a = p n b) :
    (∃ x y : ProjectiveHistories p, x ≠ y ∧ eval p (n + 1) x = a ∧
      eval p (n + 1) y = b ∧ ∀ k ≤ n, eval p k x = eval p k y) ∧
    ¬ Function.Injective (eval p t) ∧
    ∀ {Y : Type v} (g : S t → Y), ¬ Function.Injective (g ∘ eval p t) := by
  have hzero : Nonempty (S 0) := by
    have aux : ∀ k ≤ n + 1, Nonempty (S k) := by
      intro k hk
      induction hk using Nat.decreasingInduction with
      | self => exact ⟨a⟩
      | of_succ k _ ih => exact ih.map (p k)
    exact aux 0 (Nat.zero_le _)
  haveI : ∀ k, Nonempty (S k) := by
    intro k
    induction k with
    | zero => exact hzero
    | succ k ih => exact ih.map (Function.surjInv (hs k))
  obtain ⟨x, hx⟩ := CompactInverseLimit.canonical_projection_surjective p hs (n + 1) a
  obtain ⟨y, hy⟩ := CompactInverseLimit.canonical_projection_surjective p hs (n + 1) b
  have hxy : x ≠ y := fun h => hne (hx.symm.trans ((congrArg (eval p (n + 1)) h).trans hy))
  have hn : eval p n x = eval p n y := by
    change x.val n = y.val n
    rw [← x.property n, ← y.property n]
    exact (congrArg (p n) hx).trans (he.trans (congrArg (p n) hy.symm))
  have hcut := eq_le_of_eq_stage p hn ht
  exact ⟨⟨x, y, hxy, hx, hy, fun _ => eq_le_of_eq_stage p hn⟩, fun hi => hxy (hi hcut),
    fun g hi => hxy (hi (congrArg g hcut))⟩

theorem persistent_branching_implies_nfd (hs : ∀ n, Function.Surjective (p n))
    (hb : ∀ t, ∃ n ≥ t, ∃ a b : S (n + 1), a ≠ b ∧ p n a = p n b) : NFD p := by
  intro t
  obtain ⟨n, ht, a, b, hab, he⟩ := hb t
  exact (late_branch_obstructs_cut.{u, 0} p hs ht hab he).2.1

theorem fiber_probing_error_lower_bound {Y : Type v} [MetricSpace Y] {t : ℕ}
    {x y : ProjectiveHistories p} (he : eval p t x = eval p t y)
    (F : ProjectiveHistories p → Y) {σ ε : ℝ} (hσ : σ ≤ dist (F x) (F y))
    (g : S t → Y) (hg : ∀ z, dist (F z) (g (eval p t z)) ≤ ε) : σ / 2 ≤ ε := by
  have h := hg y
  rw [← he, dist_comm] at h
  linarith [hg x, dist_triangle (F x) (g (eval p t x)) (F y)]

end Tower

section Completeness
open WeightedSupMetric WeightedSupCompleteness
open scoped ENNReal
variable {w : Weights} {S : ℕ → Type u} (p : (n : ℕ) → S (n + 1) → S n)

def coherentCarrier : Set (Carrier w S) :=
  {x | ∀ n, p n (x.coord (n + 1)) = x.coord n}

section Extended
variable [∀ n, EMetricSpace (S n)]

theorem coherentCarrier_isClosed (hp : ∀ n, Continuous (p n)) :
    IsClosed (coherentCarrier (w := w) p) := by
  simp only [coherentCarrier, Set.setOf_forall]
  exact isClosed_iInter fun n => isClosed_eq
    ((hp n).comp (coordinate_lipschitz (n + 1)).continuous) (coordinate_lipschitz n).continuous

variable [∀ n, CompleteSpace (S n)]

theorem coherentCarrier_complete (hp : ∀ n, Continuous (p n)) :
    CompleteSpace (coherentCarrier (w := w) p) :=
  (coherentCarrier_isClosed p hp).isComplete.completeSpace_coe

theorem coherent_sector_complete (hp : ∀ n, Continuous (p n)) (b : Carrier w S) :
    CompleteSpace {x : Carrier w S // x ∈ coherentCarrier p ∧ edist x b < ∞} :=
  ((coherentCarrier_isClosed p hp).inter (sector_closed b)).isComplete.completeSpace_coe

end Extended

variable [∀ n, MetricSpace (S n)]

/-- The finite distance condition converts the inherited uniformity to the
real SUP distance without changing its Cauchy filters. -/
private theorem complete_sup_metric (A : Set (Carrier w S)) (hc : CompleteSpace A)
    (hf : ∀ x y : A, edist x.val y.val ≠ ∞) :
    ∃ _ : MetricSpace A, CompleteSpace A ∧ ∀ x y : A,
      dist x y = ⨆ n, (w.value n : ℝ) * dist (x.val.coord n) (y.val.coord n) := by
  letI : MetricSpace A := EMetricSpace.toMetricSpace hf
  refine ⟨inferInstance, hc, fun x y => ?_⟩
  rw [dist_edist]
  change (rho x.val y.val).toReal = _
  unfold rho
  rw [ENNReal.toReal_iSup]
  · congr 1
    funext n
    simp [ENNReal.toReal_mul, edist_dist]
  · intro n htop
    exact hf x y (top_unique (htop ▸ coordinate_le_rho x.val y.val n))

variable [∀ n, CompleteSpace (S n)]

theorem coherent_sector_metric_complete (hp : ∀ n, Continuous (p n)) (b : Carrier w S) :
    let A := {x : Carrier w S | x ∈ coherentCarrier p ∧ edist x b < ∞}
    ∃ _ : MetricSpace A, CompleteSpace A ∧ ∀ x y : A,
      dist x y = ⨆ n, (w.value n : ℝ) * dist (x.val.coord n) (y.val.coord n) :=
  complete_sup_metric _ (coherent_sector_complete p hp b)
    fun x y => sector_pair_finite b ⟨_, x.property.2⟩ ⟨_, y.property.2⟩

theorem coherent_full_metric_complete (hp : ∀ n, Continuous (p n))
    (hf : ∀ x y : Carrier w S, edist x y ≠ ∞) :
    let A := coherentCarrier (w := w) p
    ∃ _ : MetricSpace A, CompleteSpace A ∧ ∀ x y : A,
      dist x y = ⨆ n, (w.value n : ℝ) * dist (x.val.coord n) (y.val.coord n) :=
  complete_sup_metric _ (coherentCarrier_complete p hp) fun x y => hf x.val y.val

theorem coherent_normalized_complete (hp : ∀ n, Continuous (p n))
    (hw : Summable fun n => (w.value n : ℝ)) (hd : ∀ n (x y : S n), dist x y ≤ 1) :
    let A := coherentCarrier (w := w) p
    ∃ _ : MetricSpace A, CompleteSpace A ∧ ∀ x y : A,
      dist x y = ⨆ n, (w.value n : ℝ) * dist (x.val.coord n) (y.val.coord n) := by
  apply coherent_full_metric_complete p hp
  intro x y
  apply ne_of_lt
  refine lt_of_le_of_lt ?_ (ENNReal.ofReal_lt_top (r := ∑' n, (w.value n : ℝ)))
  rw [edist_eq_rho]
  refine iSup_le fun n => ?_
  have h := ENNReal.ofReal_le_ofReal (hd n (x.coord n) (y.coord n))
  rw [← edist_dist, ENNReal.ofReal_one] at h
  refine (mul_le_of_le_one_right' h).trans ?_
  rw [← ENNReal.ofReal_coe_nnreal]
  exact ENNReal.ofReal_le_ofReal (hw.le_tsum n (fun _ _ => by positivity))

end Completeness
end
end QICNLean.M5ExactMatchBridge
