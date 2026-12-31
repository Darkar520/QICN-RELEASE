import QICNLean.QICNPaper3SpectralAndBudget
import QICNLean.QICNP1BaseCoreNullAndSymbolicWitnesses

/-! Paper III. Relative minima, anchoring and transfer of measured separation.
BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false
-/
namespace QICNLean.Paper3
open Set Filter
open scoped Topology
noncomputable section
variable {Z E : Type*} [MetricSpace Z] [MetricSpace E]
open P0D.RegimeNullAndWitnessClosure P1.BaseCoreNullAndSymbolicWitnesses

theorem continuous_limit {D : Type*} [TopologicalSpace D] [CompleteSpace E]
    (f : ℕ → D → E) (cont : ∀ n, Continuous (f n))
    (a : ℕ → ℝ) (summable : Summable a)
    (step : ∀ n z, dist (f (n+1) z) (f n z) ≤ a n) :
    ∃ F : D → E, Continuous F ∧ TendstoUniformly f F atTop ∧
      ∀ n z, dist (f n z) (F z) ≤ ∑' k, a (n+k) := by
  have h (z : D) (n : ℕ) : dist (f n z) (f (n+1) z) ≤ a n := by
    rw [dist_comm]; exact step n z
  have existsLimit (z : D) : ∃ e, Tendsto (fun n => f n z) atTop (𝓝 e) :=
    cauchySeq_tendsto_of_complete (cauchySeq_of_dist_le_of_summable a (h z) summable)
  choose F lim using existsLimit
  have error (n : ℕ) (z : D) : dist (f n z) (F z) ≤ ∑' k, a (n+k) :=
    dist_le_tsum_of_dist_le_of_tendsto a (h z) summable (lim z) n
  have unif : TendstoUniformly f F atTop := by
    apply Metric.tendstoUniformly_iff.mpr
    intro ε he
    have small : Tendsto (fun n => ∑' k, a (n+k)) atTop (𝓝 0) := by
      simpa only [Nat.add_comm] using tendsto_sum_nat_add a
    filter_upwards [small.eventually (gt_mem_nhds he)] with n hn z
    rw [dist_comm]
    exact (error n z).trans_lt hn
  exact ⟨F, unif.continuous (Eventually.of_forall cont).frequently, unif, error⟩

omit [MetricSpace Z] in
theorem robust_approximation (F f : Z → E) (x y : Z) (u v n : E) {A ν C ε : ℝ}
    (tail : ∀ z, dist (f z) (F z) ≤ A)
    (left : dist u (f x) ≤ ν) (right : dist v (f y) ≤ ν)
    (sep : C*ε ≤ dist (F x) (F y)) :
    let η := A + ν
    C*ε - 2*η ≤ dist u v ∧
    C*ε/2 - η ≤ max (dist u n) (dist v n) ∧
    (η < C*ε/4 → C*ε/2 < dist u v ∧ C*ε/4 < max (dist u n) (dist v n)) ∧
    (F x = n → C*ε - η ≤ dist v n) ∧ (F y = n → C*ε - η ≤ dist u n) := by
  intro η
  have hu : dist (F x) u ≤ η := by
    rw [dist_comm]; unfold η; linarith [dist_triangle u (f x) (F x),tail x]
  have hv : dist (F y) v ≤ η := by
    rw [dist_comm]; unfold η; linarith [dist_triangle v (f y) (F y),tail y]
  have h := (noise_margin sep hu hv).1
  have b := dist_triangle_right u v n
  have l := le_max_left (dist u n) (dist v n)
  have r := le_max_right (dist u n) (dist v n)
  refine ⟨by linarith, by linarith, fun _ => ⟨by linarith,by linarith⟩, ?_, ?_⟩
  · rintro rfl
    rw [dist_comm v]
    linarith [dist_triangle_right (F x) (F y) v]
  · rintro rfl
    rw [dist_comm u]
    linarith [dist_triangle_right (F x) (F y) u]

theorem diamond :
    let a := ((1,0) : ℕ × ℕ)
    let b := ((0,1) : ℕ × ℕ)
    IsGLB ({a,b} : Set (ℕ × ℕ)) (0,0) ∧
    (0,0) ∉ ({a,b} : Set (ℕ × ℕ)) ∧ 0 < dist a b ∧ ¬ a ≤ b ∧ ¬ b ≤ a := by
  intro a b
  have eq : ((0,0) : ℕ × ℕ) = a ⊓ b := rfl
  refine ⟨eq.symm ▸ isGLB_pair, by simp [a,b], dist_pos.mpr (by simp [a,b]), ?_, ?_⟩
  · exact fun h => Nat.not_succ_le_zero 0 h.1
  · exact fun h => Nat.not_succ_le_zero 0 h.2

theorem relative_intensity [PartialOrder E] (n : E) (bottom : ∀ u, n ≤ u)
    (A : Set E) (e : E) (pos : e ≠ n) (minimal : ∀ z ∈ A, ¬ z < e) :
    relLowerGap (A ∪ {n}) e = dist e n ∧ 0 < dist e n := by
  have eq : {r : ℝ | ∃ f ∈ A ∪ {n}, f < e ∧ r = dist e f} = {dist e n} := by
    ext r
    constructor
    · rintro ⟨f,hf,lt,rfl⟩
      rcases hf with h|h
      · exact False.elim (minimal f h lt)
      · rw [show f = n from h]; exact mem_singleton _
    · rintro (rfl : r = dist e n)
      exact ⟨n,Or.inr rfl,lt_of_le_of_ne (bottom e) pos.symm,rfl⟩
  exact ⟨by rw [relLowerGap,eq,csInf_singleton],dist_pos.mpr pos⟩

universe u
theorem closure {D R : Type u} [MetricSpace D] [MetricSpace R] [PartialOrder R]
    (F : D → R) (n : R) (bottom : ∀ e, n ≤ e) {C ε : ℝ} (hc : 0 < C) (he : 0 < ε)
    (x y : D) (gap : dist x y = ε) (bound : C * ε ≤ dist (F x) (F y)) :
    let A := ({F x,F y} : Set R) \ {n}
    A.Nonempty ∧ C * ε / 2 ≤ max (dist (F x) n) (dist (F y) n) ∧
    (∃ m ∈ A, ∀ z ∈ A, ¬ z < m) ∧
    (F x ≤ F y ∨ F y ≤ F x → ∃! m, IsLeast A m) ∧
    (F x = n → A = {F y} ∧ C*ε ≤ relLowerGap (A ∪ {n}) (F y) ∧ C*ε ≤ dist (F y) n) ∧
    (F y = n → A = {F x} ∧ C*ε ≤ relLowerGap (A ∪ {n}) (F x) ∧ C*ε ≤ dist (F x) n) := by
  intro A
  have low : ∀ p ∈ ({(x,y)} : Set (D × D)), C * dist p.1 p.2 ≤ dist (F p.1) (F p.2) := by
    rintro p (rfl : p = (x,y)); simpa [gap] using bound
  have h := thm_forced_phenomenological_closure _ F n hc he low (mem_singleton _) gap bottom
  have m := thm_minimal_positive_regime _ F n hc he low (mem_singleton _) gap bottom
  have anchored (e : R) (ha : A = {e}) (b : C*ε ≤ dist e n) :
      A = {e} ∧ C*ε ≤ relLowerGap (A ∪ {n}) e ∧ C*ε ≤ dist e n := by
    have pos := dist_pos.mp ((mul_pos hc he).trans_le b)
    have rel := relative_intensity n bottom A e pos (by simp [ha])
    exact ⟨ha,rel.1.symm ▸ b,b⟩
  exact ⟨m.1,(separation hc he bound n).2,m.2.1,m.2.2,
    fun hx => anchored _ (h.2.2.2.1 hx).1 (h.2.2.2.1 hx).2,
    fun hy => anchored _ (h.2.2.2.2 hy).1 (h.2.2.2.2 hy).2⟩

end
end QICNLean.Paper3
