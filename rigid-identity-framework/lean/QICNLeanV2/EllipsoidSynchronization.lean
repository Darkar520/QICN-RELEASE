import QICNLeanV2.ConvexWipingOutGeometry

set_option linter.style.header false in
/-!
BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER ·
external_support_certified=false · external_holdout_used=false · human_review_signed=false
-/

namespace QICNLeanV2.EllipsoidSynchronization
open Metric Set
open scoped RealInnerProductSpace
open QICNLeanV2.MultivariableStopPassivity QICNLeanV2.WipingOutAndSynchronization
open QICNLeanV2.ConvexWipingOutGeometry
noncomputable section

variable {H : Type*} [NormedAddCommGroup H] [InnerProductSpace ℝ H]
variable {Q : Op H} {a b r R L : ℝ} {p q n : H}

def ellipsoid (Q : Op H) (r : ℝ) := {z | ⟪z, Q z⟫ ≤ r ^ 2}

/-- Spectral bounds in operator form. -/
def Spectral (Q : Op H) (a b : ℝ) :=
  0 < a ∧ 0 < b ∧ IsSymmetricOp Q ∧ LowerBound Q a ∧ ∀ x, ‖Q x‖ ≤ b * ‖x‖

private theorem interior_of_lt (h : ⟪p, Q p⟫ < r ^ 2) : p ∈ interior (ellipsoid Q r) :=
  interior_maximal (s := ellipsoid Q r) (t := {z | ⟪z, Q z⟫ < r ^ 2})
    (fun z he => show ⟪z, Q z⟫ ≤ r ^ 2 from he.le)
    (isOpen_lt (continuous_id.inner Q.continuous) continuous_const) h

theorem ellipsoid_strict (hs : Spectral Q a b) (r : ℝ) : StrictConvex ℝ (ellipsoid Q r) := by
  intro x hx y hy hxy u v hu hv huv
  apply interior_of_lt
  have he : ⟪u • x + v • y, Q (u • x + v • y)⟫ =
      u * ⟪x, Q x⟫ + v * ⟪y, Q y⟫ - u * v * ⟪x - y, Q (x - y)⟫ := by
    simp only [map_add, map_sub, map_smul, inner_add_left, inner_add_right, inner_sub_left,
      inner_sub_right, real_inner_smul_left, real_inner_smul_right]
    linear_combination (u * ⟪x, Q x⟫ + v * ⟪y, Q y⟫) * huv
  have hn := norm_pos_iff.mpr (sub_ne_zero.mpr hxy)
  have ha := hs.1
  have hp : 0 < ⟪x - y, Q (x - y)⟫ :=
    lt_of_lt_of_le (by positivity) (hs.2.2.2.1 (x - y))
  rw [he]
  apply lt_of_lt_of_le (sub_lt_self _ (mul_pos (mul_pos hu hv) hp))
  change ⟪x, Q x⟫ ≤ r ^ 2 at hx
  change ⟪y, Q y⟫ ≤ r ^ 2 at hy
  simpa [← add_mul, huv] using add_le_add (mul_le_mul_of_nonneg_left hx hu.le)
    (mul_le_mul_of_nonneg_left hy hv.le)

def ellipsoidBody (hs : Spectral Q a b) (r : ℝ) : Body (ellipsoid Q r) :=
  ⟨⟨0, by simp [ellipsoid, sq_nonneg]⟩, isClosed_le (continuous_id.inner Q.continuous)
    continuous_const, (ellipsoid_strict hs r).convex⟩

private theorem expand_quad (hs : Spectral Q a b) (x y : H) :
    ⟪x + y, Q (x + y)⟫ = ⟪x, Q x⟫ + 2 * ⟪Q x, y⟫ + ⟪y, Q y⟫ := by
  rw [map_add, inner_add_left, inner_add_right, inner_add_right, hs.2.2.1 x y,
    real_inner_comm y (Q x)]
  ring

private theorem max_level (hp : p ∈ ellipsoid Q r) (hn : n ∈ normalCone (ellipsoid Q r) p)
    (hz : n ≠ 0) : ⟪p, Q p⟫ = r ^ 2 :=
  le_antisymm hp (le_of_not_gt fun h => (normal_boundary hp hn hz).2 (interior_of_lt h))

theorem ellipsoid_normal (hs : Spectral Q a b) (hr : 0 < r) (hp : p ∈ ellipsoid Q r)
    (hn : n ∈ normalCone (ellipsoid Q r) p) : ∃ t : ℝ, 0 ≤ t ∧ n = t • Q p := by
  by_cases hz : n = 0
  · exact ⟨0, le_rfl, by simp [hz]⟩
  have hb := hs.2.1
  have hq := max_level hp hn hz
  have h0 : 0 < ‖Q p‖ := norm_pos_iff.mpr (by
    intro h
    rw [h, inner_zero_right] at hq
    nlinarith)
  have h1 := norm_pos_iff.mpr hz
  let k := ‖Q p‖ / ‖n‖
  let u := k • n
  let v := u - Q p
  have hk : 0 < k := div_pos h0 h1
  have hu : ‖u‖ = ‖Q p‖ := by
    rw [show u = k • n from rfl, norm_smul, Real.norm_eq_abs, abs_of_pos hk]
    exact div_mul_cancel₀ _ h1.ne'
  have hv : 2 * ⟪Q p, v⟫ + ‖v‖ ^ 2 = 0 := by
    have h := norm_add_sq_real (Q p) v
    rw [show Q p + v = u by unfold v; abel, hu] at h
    linarith
  have hy : p + b⁻¹ • v ∈ ellipsoid Q r := by
    change ⟪_, Q _⟫ ≤ r ^ 2
    rw [expand_quad hs, hq, map_smul, real_inner_smul_right, real_inner_smul_left,
      real_inner_smul_right]
    have h2 := (real_inner_le_norm v (Q v)).trans
      (mul_le_mul_of_nonneg_left (hs.2.2.2.2 v) (norm_nonneg _))
    have h3 : 2 * ⟪Q p, v⟫ * b + ⟪v, Q v⟫ ≤ 0 := by nlinarith
    field_simp
    linarith
  have h4 := hn _ hy
  rw [add_sub_cancel_left, real_inner_smul_right] at h4
  have h5 : ⟪u, v⟫ ≤ 0 := by
    rw [show u = k • n from rfl, real_inner_smul_left]
    exact mul_nonpos_of_nonneg_of_nonpos hk.le (nonpos_of_mul_nonpos_right h4 (inv_pos.mpr hb))
  have h6 : ⟪v, v⟫ = ⟪u, v⟫ - ⟪Q p, v⟫ := inner_sub_left _ _ _
  rw [real_inner_self_eq_norm_sq] at h6
  have he : u = Q p := sub_eq_zero.mp (norm_eq_zero.mp (by nlinarith : ‖v‖ = 0))
  exact ⟨k⁻¹, (inv_pos.mpr hk).le, by rw [← he]; exact (inv_smul_smul₀ hk.ne' n).symm⟩

variable [CompleteSpace H]

theorem ellipsoid_no_finite_time_wiping_out (hs : Spectral Q a b) (hr : 0 < r)
    (S : Submodule ℝ H) (hd : 2 ≤ Module.finrank ℝ S) (d : ℕ → H) (T : ℕ) :
    ∃ m ∈ ellipsoid Q r, ∃ n ∈ ellipsoid Q r,
      convexStopRollout (ellipsoidBody hs r) m d T ≠
      convexStopRollout (ellipsoidBody hs r) n d T := by
  have hi : (0 : H) ∈ interior (ellipsoid Q r) := interior_of_lt (by simpa using sq_pos_of_pos hr)
  obtain ⟨ε, he, hb⟩ := Metric.mem_nhds_iff.mp (mem_interior_iff_mem_nhds.mp hi)
  exact smooth_strictly_convex_no_finite_time_wiping_out (ellipsoidBody hs r)
    (fun z hz => ⟨Q z, fun _ hn => ellipsoid_normal hs hr hz hn⟩)
    (strict_two_cuts (ellipsoidBody hs r).2.1 (ellipsoid_strict hs r)) S hd he 0
    (fun _ hy _ => hb hy) d T

theorem ball_no_finite_time_wiping_out (hr : 0 < r) (S : Submodule ℝ H)
    (hd : 2 ≤ Module.finrank ℝ S) (d : ℕ → H) (T : ℕ) :
    ∃ m n : H, ‖m‖ ≤ r ∧ ‖n‖ ≤ r ∧ ballRollout r m d T ≠ ballRollout r n d T := by
  let Q : Op H := ContinuousLinearMap.id ℝ H
  have hs : Spectral Q 1 1 := by
    refine ⟨one_pos, one_pos, fun _ _ => rfl, fun z => ?_, fun z => ?_⟩ <;>
      simp [Q]
  have mem (z : H) : z ∈ ellipsoid Q r ↔ ‖z‖ ≤ r := by
    simp only [ellipsoid, Q, mem_setOf_eq, ContinuousLinearMap.id_apply,
      real_inner_self_eq_norm_sq]
    exact ⟨fun h => le_of_sq_le_sq h hr.le, fun h => pow_le_pow_left₀ (norm_nonneg _) h 2⟩
  have eq (m : H) (t : ℕ) :
      convexStopRollout (ellipsoidBody hs r) m d t = ballRollout r m d t := by
    induction t with
    | zero => rfl
    | succ t ih =>
      rw [convexStopRollout, ballRollout, ih, ballStopStep]
      exact (project_eq _ ((mem _).mpr (ballProj_mem hr.le _))).mpr
        (fun y hy => ballProj_variational hr.le _ y ((mem _).mp hy))
  obtain ⟨m, hm, n, hn, he⟩ := ellipsoid_no_finite_time_wiping_out hs hr S hd d T
  rw [eq, eq] at he
  exact ⟨m, n, (mem _).mp hm, (mem _).mp hn, he⟩

omit [CompleteSpace H] in
private theorem radius_bound (hs : Spectral Q a b) (hR : 0 < R) (he : r ^ 2 ≤ a * R ^ 2)
    (hp : p ∈ ellipsoid Q r) : ‖p‖ ≤ R :=
  le_of_sq_le_sq (le_of_mul_le_mul_left ((hs.2.2.2.1 p).trans (le_trans hp he)) hs.1) hR.le

private theorem normal_decay (hs : Spectral Q a b) (hr : 0 < r) (hR : 0 < R)
    (he : r ^ 2 ≤ a * R ^ 2) (hL : 2 * R < L) {d : H} (hd : L ≤ ‖d‖)
    (hp : p ∈ ellipsoid Q r) (hq : q ∈ ellipsoid Q r) :
    let z := project (ellipsoidBody hs r) (p + d)
    a * ((L - 2 * R) / (b * R)) * ‖q - z‖ ^ 2 ≤ -2 * ⟪p + d - z, q - z⟫ := by
  intro z
  have hz : z ∈ ellipsoid Q r := (project_spec (ellipsoidBody hs r) (p + d)).1
  have hn : p + d - z ∈ normalCone (ellipsoid Q r) z :=
    (project_spec (ellipsoidBody hs r) (p + d)).2
  have ha := hs.1
  have hb := hs.2.1
  have hlen : L - 2 * R ≤ ‖p + d - z‖ := by
    have h := norm_sub_norm_le (p + d) z
    have h' := norm_sub_norm_le d (-p)
    rw [sub_neg_eq_add, norm_neg, add_comm] at h'
    linarith [radius_bound hs hR he hp, radius_bound hs hR he hz]
  have hnz := norm_pos_iff.mp ((sub_pos.mpr hL).trans_le hlen)
  have hl := max_level hz hn hnz
  obtain ⟨t, ht, ht'⟩ := ellipsoid_normal hs hr hz hn
  have hmin : (L - 2 * R) / (b * R) ≤ t := by
    rw [ht', norm_smul, Real.norm_eq_abs, abs_of_nonneg ht] at hlen
    exact (div_le_iff₀ (by positivity)).mpr (hlen.trans
      (mul_le_mul_of_nonneg_left ((hs.2.2.2.2 z).trans
        (mul_le_mul_of_nonneg_left (radius_bound hs hR he hz) hb.le)) ht))
  have hq' := expand_quad hs z (q - z)
  rw [add_sub_cancel, hl] at hq'
  change ⟪q, Q q⟫ ≤ r ^ 2 at hq
  have haux : a * ‖q - z‖ ^ 2 ≤ -2 * ⟪Q z, q - z⟫ := by
    linarith [hs.2.2.2.1 (q - z)]
  rw [ht', real_inner_smul_left]
  linarith only [mul_le_mul_of_nonneg_left haux ht,
    mul_le_mul_of_nonneg_right hmin (mul_nonneg ha.le (sq_nonneg ‖q - z‖))]

theorem ellipsoid_stop_exponential_synchronization (hs : Spectral Q a b) (hr : 0 < r)
    (hR : 0 < R) (he : r ^ 2 ≤ a * R ^ 2) (hL : 2 * R < L)
    (hp : p ∈ ellipsoid Q r) (hq : q ∈ ellipsoid Q r)
    (d : ℕ → H) (T : ℕ) (hd : ∀ t < T, L ≤ ‖d t‖) :
    let c := (1 + a * ((L - 2 * R) / (b * R)))⁻¹
    0 < c ∧ c < 1 ∧
    ‖convexStopRollout (ellipsoidBody hs r) p d T -
      convexStopRollout (ellipsoidBody hs r) q d T‖ ≤ c ^ T * ‖p - q‖ := by
  intro c
  have ha := hs.1
  have hb := hs.2.1
  let k := a * ((L - 2 * R) / (b * R))
  have hk : 0 < k := mul_pos ha (div_pos (sub_pos.mpr hL) (mul_pos hb hR))
  have hk' : 1 < 1 + k := by linarith
  have hc : 0 < c := inv_pos.mpr (one_pos.trans hk')
  refine ⟨hc, inv_lt_one_of_one_lt₀ hk', ?_⟩
  let B := ellipsoidBody hs r
  have mem {x : H} (hx : x ∈ ellipsoid Q r) (t : ℕ) :
      convexStopRollout B x d t ∈ ellipsoid Q r := by
    cases t with
    | zero => exact hx
    | succ t => exact (project_spec B _).1
  induction T with
  | zero => simp [convexStopRollout]
  | succ t ih =>
    have ih' := ih (fun i hi => hd i (Nat.lt_succ_of_lt hi))
    let x := convexStopRollout B p d t
    let y := convexStopRollout B q d t
    let u := project B (x + d t)
    let v := project B (y + d t)
    have step : ‖u - v‖ ≤ c * ‖x - y‖ := by
      by_cases h : u = v
      · rw [h, sub_self, norm_zero]
        exact mul_nonneg hc.le (norm_nonneg _)
      have h1 : k * ‖v - u‖ ^ 2 ≤ -2 * ⟪x + d t - u, v - u⟫ :=
        normal_decay hs hr hR he hL (hd t (by omega)) (mem hp t) (project_spec B _).1
      have h2 : k * ‖u - v‖ ^ 2 ≤ -2 * ⟪y + d t - v, u - v⟫ :=
        normal_decay hs hr hR he hL (hd t (by omega)) (mem hq t) (project_spec B _).1
      rw [← neg_sub u v, norm_neg, inner_neg_right] at h1
      have h3 : ⟪x + d t - u, u - v⟫ - ⟪y + d t - v, u - v⟫ =
          ⟪x - y, u - v⟫ - ‖u - v‖ ^ 2 := by
        rw [← inner_sub_left, show x + d t - u - (y + d t - v) = x - y - (u - v) by abel,
          inner_sub_left, real_inner_self_eq_norm_sq]
      change ‖u - v‖ ≤ (1 + k)⁻¹ * ‖x - y‖
      rw [le_inv_mul_iff₀ (by positivity)]
      apply le_of_mul_le_mul_right _ (norm_pos_iff.mpr (sub_ne_zero.mpr h))
      linarith only [h1, h2, h3, real_inner_le_norm (x - y) (u - v)]
    rw [pow_succ', mul_assoc]
    exact step.trans (mul_le_mul_of_nonneg_left ih' hc.le)

end

end QICNLeanV2.EllipsoidSynchronization
