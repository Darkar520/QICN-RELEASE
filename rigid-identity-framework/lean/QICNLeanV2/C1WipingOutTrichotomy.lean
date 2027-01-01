import QICNLeanV2.ConvexWipingOutGeometry

set_option linter.style.header false in
/-!
BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER ·
external_support_certified=false · external_holdout_used=false · human_review_signed=false
-/

namespace QICNLeanV2.C1WipingOutTrichotomy

open Metric Set
open scoped RealInnerProductSpace Pointwise
open QICNLeanV2.MultivariableStopPassivity QICNLeanV2.ConvexWipingOutGeometry
noncomputable section

section Hilbert

variable {H : Type*} [NormedAddCommGroup H] [InnerProductSpace ℝ H]
variable {K : Set H}

/-- Smoothness propagates orthogonality even to the two ends of a face. -/
theorem face_normal (hs : Smooth K) {p q n v : H} (hq : q ∈ K)
    (hn : n ∈ normalCone K p) (hne : n ≠ 0) (hv : ⟪n, v⟫ = 0)
    {t : ℝ} (ht : q - p = t • v) (w : H) (hw : w ∈ normalCone K q) : ⟪w, v⟫ = 0 := by
  have h : n ∈ normalCone K q := by
    intro y hy
    rw [← sub_sub_sub_cancel_right y q p, inner_sub_right, ht, real_inner_smul_right, hv,
      mul_zero, sub_zero]
    exact hn _ hy
  obtain ⟨u, hu⟩ := hs _ hq
  obtain ⟨a, _, ha⟩ := hu n h
  obtain ⟨b, _, hb⟩ := hu w hw
  rw [ha, real_inner_smul_left] at hv
  rw [hb, real_inner_smul_left, (mul_eq_zero.mp hv).resolve_left
    (fun e => hne (by rw [ha, e, zero_smul])), mul_zero]

variable [CompleteSpace H]

/-- Only the scalar section has to be compact. The ambient space may be infinite dimensional. -/
theorem smooth_image_not_collinear (h : Body K) (hs : Smooth K)
    (hb : Bornology.IsBounded K) (hi : (interior K).Nonempty)
    (S : Submodule ℝ H) (hd : 2 ≤ Module.finrank ℝ S) (d a v : H) :
    ¬ ∀ m ∈ K, project h (m + d) ∈ line a v := by
  intro hall
  obtain ⟨x, hx⟩ := hi
  have avoid (B : Set H) (hc : TwoCuts B)
      (act : ∀ m ∈ K, m + d ≠ project h (m + d) → project h (m + d) ∈ B) : False := by
    obtain ⟨L, _, hL⟩ := pull_line h hs hc d a v act
    obtain ⟨m, hm, _, he⟩ := avoid_lines S hd L isOpen_interior x hx
    exact he (hL m (interior_subset hm) (hall m (interior_subset hm)))
  let f := fun t : ℝ => a + t • v
  have rep (m) (hm : m ∈ K) : ∃ t, project h (m + d) = f t := by
    obtain ⟨t, ht⟩ := Submodule.mem_span_singleton.mp (hall m hm)
    exact ⟨t, by unfold f; rw [ht]; abel⟩
  have hv : v ≠ 0 := by
    intro e
    apply avoid {a} (fun _ _ => ⟨a, a, fun _ _ ha => Or.inl ha⟩)
    intro m hm _
    obtain ⟨t, ht⟩ := rep m hm
    simp [ht, f, e]
  let J := f ⁻¹' K
  obtain ⟨R, hR⟩ := hb.subset_ball a
  have hj : IsCompact J := by
    apply (isCompact_Icc (a := -(R / ‖v‖)) (b := R / ‖v‖)).of_isClosed_subset
      (h.2.1.preimage (continuous_const.add (continuous_id.smul continuous_const)))
    intro t ht
    have hh := mem_ball.mp (hR (show f t ∈ K from ht))
    rw [dist_eq_norm, show f t - a = t • v by simp [f], norm_smul, Real.norm_eq_abs] at hh
    exact abs_le.mp ((le_div_iff₀ (norm_pos_iff.mpr hv)).mpr hh.le)
  have ne : J.Nonempty := by
    obtain ⟨t, ht⟩ := rep x (interior_subset hx)
    exact ⟨t, show f t ∈ K from ht ▸ (project_spec h (x + d)).1⟩
  obtain ⟨l, hl, hmin⟩ := hj.exists_isMinOn ne continuous_id.continuousOn
  obtain ⟨u, hu, hmax⟩ := hj.exists_isMaxOn ne continuous_id.continuousOn
  have active : ∃ m ∈ K, m + d ≠ project h (m + d) ∧
      project h (m + d) ∉ ({f l, f u} : Set H) := by
    by_contra he
    apply avoid {f l, f u} (fun _ _ => ⟨f l, f u, fun _ _ hz => hz⟩)
    exact fun m hm hn => not_not.mp (fun e => he ⟨m, hm, hn, e⟩)
  obtain ⟨m, hm, hn, he⟩ := active
  obtain ⟨t, ht⟩ := rep m hm
  rw [ht, mem_insert_iff, mem_singleton_iff] at he
  have htJ : t ∈ J := show f t ∈ K from ht ▸ (project_spec h (m + d)).1
  have hlt : l < t := lt_of_le_of_ne (hmin htJ) (fun e => he (.inl (congrArg f e.symm)))
  have htu : t < u := lt_of_le_of_ne (hmax htJ) (fun e => he (.inr (congrArg f e)))
  let n := m + d - f t
  have nn : n ≠ 0 := sub_ne_zero.mpr (by rwa [← ht])
  have normal : n ∈ normalCone K (f t) := (project_eq h htJ).mp ht
  have diff (i j) : f i - f j = (i - j) • v := by simp [f, sub_smul]
  have perp : ⟪n, v⟫ = 0 := by
    have hl' := normal (f l) hl
    have hu' := normal (f u) hu
    rw [diff, real_inner_smul_right] at hl' hu'
    exact le_antisymm (nonpos_of_mul_nonpos_right hu' (sub_pos.mpr htu))
      (nonneg_of_mul_nonpos_right hl' (sub_neg.mpr hlt))
  have orth (i) (hi' : i ∈ J) := face_normal hs (show f i ∈ K from hi')
    normal nn perp (diff i t)
  have bound (y) (hy : y ∈ K) (i) :
      ∃ j ∈ J, ⟪v, y - f i⟫ + ⟪v, d⟫ = (j - i) * ‖v‖ ^ 2 := by
    obtain ⟨j, hj⟩ := rep y hy
    have hj' : j ∈ J := show f j ∈ K from hj ▸ (project_spec h (y + d)).1
    have ho := orth j hj' _ ((project_eq h hj').mp hj)
    rw [real_inner_comm, inner_sub_right, inner_add_right] at ho
    have eq := congrArg (fun z => ⟪v, z⟫) (diff j i)
    change ⟪v, f j - f i⟫ = ⟪v, (j - i) • v⟫ at eq
    rw [inner_sub_right, real_inner_smul_right, real_inner_self_eq_norm_sq] at eq
    exact ⟨j, hj', by rw [inner_sub_right]; linarith⟩
  have hp := sq_pos_of_ne_zero (norm_ne_zero_iff.mpr hv)
  rcases le_total 0 ⟪v, d⟫ with e | e
  · have hv' : v ∈ normalCone K (f u) := by
      intro y hy
      obtain ⟨j, hj, eq⟩ := bound y hy u
      have le : j ≤ u := hmax hj
      linarith [mul_nonpos_of_nonpos_of_nonneg (sub_nonpos.mpr le) hp.le]
    exact hp.ne' ((real_inner_self_eq_norm_sq v).symm.trans (orth u hu _ hv'))
  have hv' : -v ∈ normalCone K (f l) := by
    intro y hy
    obtain ⟨j, hj, eq⟩ := bound y hy l
    have le : l ≤ j := hmin hj
    rw [inner_neg_left]
    linarith [mul_nonneg (sub_nonneg.mpr le) hp.le]
  have hh := orth l hl _ hv'
  rw [inner_neg_left, real_inner_self_eq_norm_sq] at hh
  linarith

theorem smooth_no_two_step_wiping_out (h : Body K) (hs : Smooth K)
    (hb : Bornology.IsBounded K) (hi : (interior K).Nonempty)
    (S : Submodule ℝ H) (hd : 2 ≤ Module.finrank ℝ S) (d e : H) :
    ∃ m ∈ K, ∃ n ∈ K, project h (project h (m + d) + e) ≠
      project h (project h (n + d) + e) := by
  obtain ⟨x, hx⟩ := h.1
  let z := project h (project h (x + d) + e)
  have hz : z ∈ K := (project_spec h _).1
  obtain ⟨v, hv⟩ := hs z hz
  obtain ⟨m, hm, he⟩ := not_forall₂.mp
    (smooth_image_not_collinear h hs hb hi S hd d (z - e) v)
  refine ⟨m, hm, x, hx, fun eq => he ?_⟩
  obtain ⟨t, _, ht⟩ := hv _ ((project_eq h hz).mp eq)
  exact Submodule.mem_span_singleton.mpr ⟨t, ht.symm.trans (by abel)⟩

theorem smooth_no_one_step_wiping_out (h : Body K) (hs : Smooth K)
    (hb : Bornology.IsBounded K) (hi : (interior K).Nonempty)
    (S : Submodule ℝ H) (hd : 2 ≤ Module.finrank ℝ S) (d : H) :
    ∃ m ∈ K, ∃ n ∈ K, project h (m + d) ≠ project h (n + d) := by
  obtain ⟨m, hm, n, hn, he⟩ := smooth_no_two_step_wiping_out h hs hb hi S hd d 0
  exact ⟨m, hm, n, hn, fun eq => he (by rw [eq])⟩

end Hilbert

section Stadium

variable {L r : ℝ}

def stadiumL (L r : ℝ) := {p : Plane | ∃ t : ℝ, |t| ≤ L ∧ p ∈ closedBall (pair t 0) r}

private theorem dot (x y : Plane) : ⟪x, y⟫ = x 0 * y 0 + x 1 * y 1 := by
  simp [PiLp.inner_apply, Fin.sum_univ_two, mul_comm]

private theorem square (x : Plane) : ‖x‖ ^ 2 = x 0 ^ 2 + x 1 ^ 2 := by
  rw [← real_inner_self_eq_norm_sq, dot]
  ring

private theorem region (L r : ℝ) :
    IsCompact (stadiumL L r) ∧ Convex ℝ (stadiumL L r) := by
  let A := (fun t : ℝ => pair t 0) '' Icc (-L) L
  have eq : stadiumL L r = A + closedBall (0 : Plane) r := by
    ext z
    constructor
    · rintro ⟨t, ht, hz⟩
      refine ⟨_, ⟨t, abs_le.mp ht, rfl⟩, z - pair t 0, ?_, by simp⟩
      simpa [mem_closedBall, dist_eq_norm] using hz
    rintro ⟨_, ⟨t, ht, rfl⟩, y, hy, rfl⟩
    exact ⟨t, abs_le.mpr ht, by simpa [mem_closedBall, dist_eq_norm] using hy⟩
  have ha : IsCompact A := by
    apply isCompact_Icc.image
    rw [show (fun t : ℝ => pair t 0) = fun t : ℝ => t • pair 1 0 by
      ext t i; fin_cases i <;> simp [pair]]
    exact continuous_id.smul continuous_const
  have hc : Convex ℝ A := by
    rintro _ ⟨t, ht, rfl⟩ _ ⟨s, hs, rfl⟩ a b ha hb hab
    refine ⟨_, convex_Icc _ _ ht hs ha hb hab, ?_⟩
    ext i
    fin_cases i <;> simp [pair]
  rw [eq]
  exact ⟨ha.add (isCompact_closedBall _ _), hc.add (convex_closedBall _ _)⟩

def stadiumLBody (hL : 0 ≤ L) (hr : 0 < r) : Body (stadiumL L r) :=
  ⟨⟨_, 0, by simpa using hL, mem_closedBall_self hr.le⟩, (region L r).1.isClosed, (region L r).2⟩

/-- A rolling ball of any fixed positive radius suffices. -/
theorem rolling_ball_smooth {H : Type*} [NormedAddCommGroup H] [InnerProductSpace ℝ H]
    {K : Set H} (hr : 0 < r)
    (roll : ∀ p ∈ K, ∃ c, p ∈ closedBall c r ∧ closedBall c r ⊆ K) : Smooth K := by
  intro p hp
  obtain ⟨c, hc, sub⟩ := roll p hp
  refine ⟨p - c, fun n hn => ⟨‖n‖ / r, by positivity, ?_⟩⟩
  by_cases hz : n = 0
  · simp [hz]
  have hn' := norm_pos_iff.mpr hz
  have hy : c + (r / ‖n‖) • n ∈ closedBall c r := by
    rw [mem_closedBall, dist_eq_norm, add_sub_cancel_left, norm_smul,
      Real.norm_eq_abs, abs_of_pos (by positivity), div_mul_cancel₀ _ hn'.ne']
  have e := hn _ (sub hy)
  rw [show c + (r / ‖n‖) • n - p = (r / ‖n‖) • n - (p - c) by abel,
    inner_sub_right, real_inner_smul_right, real_inner_self_eq_norm_sq, sq,
    ← mul_assoc, div_mul_cancel₀ _ hn'.ne'] at e
  rw [mem_closedBall, dist_eq_norm] at hc
  have eq : r • n = ‖n‖ • (p - c) := by
    apply sub_eq_zero.mp
    apply norm_eq_zero.mp
    apply le_antisymm _ (norm_nonneg _)
    apply le_of_sq_le_sq _ le_rfl
    rw [norm_sub_sq_real, real_inner_smul_left, real_inner_smul_right,
      norm_smul_of_nonneg hr.le, norm_smul_of_nonneg hn'.le, mul_pow, mul_pow]
    nlinarith only [mul_le_mul_of_nonneg_left (pow_le_pow_left₀ (norm_nonneg _) hc 2)
      (sq_nonneg ‖n‖), mul_nonpos_of_nonneg_of_nonpos (mul_pos hr hn').le e]
  rw [div_eq_inv_mul, ← smul_smul, ← eq, inv_smul_smul₀ hr.ne']

theorem stadiumL_smooth (L : ℝ) (hr : 0 < r) : Smooth (stadiumL L r) := by
  apply rolling_ball_smooth hr
  rintro p ⟨t, ht, hp⟩
  exact ⟨_, hp, fun _ h => ⟨t, ht, h⟩⟩

private theorem box {p : Plane} (hp : p ∈ stadiumL L r) :
    |p 0| ≤ L + r ∧ |p 1| ≤ r := by
  obtain ⟨t, ht, h⟩ := hp
  rw [mem_closedBall, dist_eq_norm] at h
  have hx := (PiLp.norm_apply_le (p - pair t 0) 0).trans h
  have hy := (PiLp.norm_apply_le (p - pair t 0) 1).trans h
  simp only [PiLp.sub_apply, pair, Matrix.cons_val_zero, Matrix.cons_val_one, sub_zero,
    Real.norm_eq_abs] at hx hy
  exact ⟨abs_le.mpr (by constructor <;> linarith [abs_le.mp hx, abs_le.mp ht]), hy⟩

/-- Exact cap coordinate from the supporting functional at a radial contact. -/
theorem cap_projection (hL : 0 ≤ L) (hr : 0 < r) (z : Plane)
    (hz : L ≤ z 0) (he : r ≤ ‖z - pair L 0‖) :
    project (stadiumLBody hL hr) z =
      pair L 0 + (r / ‖z - pair L 0‖) • (z - pair L 0) := by
  let u := z - pair L 0
  have hu : 0 < ‖u‖ := hr.trans_le he
  have hp : pair L 0 + (r / ‖u‖) • u ∈ stadiumL L r := by
    refine ⟨L, (abs_of_nonneg hL).le, ?_⟩
    rw [mem_closedBall, dist_eq_norm, add_sub_cancel_left, norm_smul_of_nonneg
      (div_pos hr hu).le, div_mul_cancel₀ _ hu.ne']
  apply (project_eq _ hp).mpr
  rintro y ⟨t, ht, hy⟩
  have h1 : ⟪u, pair t 0 - pair L 0⟫ ≤ 0 := by
    rw [dot]
    simp only [u, PiLp.sub_apply, pair, Matrix.cons_val_zero, Matrix.cons_val_one,
      sub_self, mul_zero, add_zero]
    exact mul_nonpos_of_nonneg_of_nonpos (sub_nonneg.mpr hz) (sub_nonpos.mpr (abs_le.mp ht).2)
  have h2 := (real_inner_le_norm u (y - pair t 0)).trans
    (mul_le_mul_of_nonneg_left (show ‖y - pair t 0‖ ≤ r by
      simpa [mem_closedBall, dist_eq_norm] using hy) hu.le)
  have h3 : ⟪u, y - (pair L 0 + (r / ‖u‖) • u)⟫ ≤ 0 := by
    rw [inner_sub_right, inner_add_right, real_inner_smul_right,
      real_inner_self_eq_norm_sq, sq, ← mul_assoc, div_mul_cancel₀ _ hu.ne']
    rw [inner_sub_right] at h1 h2
    linarith
  rw [show z - (pair L 0 + (r / ‖u‖) • u) = (1 - r / ‖u‖) • u by
    rw [sub_smul, one_smul]; unfold u; abel, real_inner_smul_left]
  exact mul_nonpos_of_nonneg_of_nonpos (sub_nonneg.mpr ((div_le_one hu).mpr he)) h3

def impulse (L r : ℝ) := 2 * L + 2 * r + r * Real.sqrt (r / L)

theorem cap_width (hL : 0 < L) (hr : 0 < r) (m : Plane) (hm : m ∈ stadiumL L r) :
    let p := project (stadiumLBody hL.le hr) (m + pair (impulse L r) 0)
    r < p 0 ∧ p 0 ≤ L + r := by
  intro p
  refine ⟨?_, (abs_le.mp (box (show p ∈ stadiumL L r from (project_spec _ _).1)).1).2⟩
  let z := m + pair (impulse L r) 0
  let u := z - pair L 0
  have hx : r + r * Real.sqrt (r / L) ≤ u 0 := by
    simp [u, z, pair, impulse]
    linarith [abs_le.mp (box hm).1]
  have hy : |u 1| ≤ r := by simpa [u, z, pair] using (box hm).2
  have hx' : r ≤ u 0 := by linarith [show 0 < r * Real.sqrt (r / L) by positivity]
  have hh : u 0 ≤ ‖u‖ := (le_abs_self _).trans (PiLp.norm_apply_le u 0)
  have hu := hr.trans_le (hx'.trans hh)
  have eq : p 0 = L + r / ‖u‖ * u 0 := by
    unfold p
    rw [cap_projection hL.le hr z (by
      change r ≤ z 0 - L at hx'; linarith) (hx'.trans hh)]
    rfl
  have hsq : r ^ 3 < L * ‖u‖ ^ 2 := by
    have small : r * Real.sqrt (r / L) < ‖u‖ := by linarith
    have e := mul_lt_mul_of_pos_left (pow_lt_pow_left₀ small (by positivity) (by decide : 2 ≠ 0)) hL
    rw [mul_pow, Real.sq_sqrt (by positivity)] at e
    rwa [show L * (r ^ 2 * (r / L)) = r ^ 3 by field_simp] at e
  have gap : (‖u‖ - u 0) * ‖u‖ ≤ r ^ 2 := by
    nlinarith [square u, sq_abs (u 1), pow_le_pow_left₀ (abs_nonneg _) hy 2,
      mul_nonneg (sub_nonneg.mpr hh) (hr.trans_le hx').le]
  rw [eq, div_mul_eq_mul_div, ← sub_lt_iff_lt_add', lt_div_iff₀ hu]
  apply lt_of_mul_lt_mul_right _ hu.le
  nlinarith only [mul_le_mul_of_nonneg_left gap hr.le, hsq]

private theorem top_mem (hr : 0 < r) {x : ℝ} (hx : |x| ≤ L) :
    pair x r ∈ stadiumL L r := by
  refine ⟨x, hx, ?_⟩
  rw [mem_closedBall, dist_eq_norm]
  apply le_of_sq_le_sq _ hr.le
  rw [square]
  simp [pair]

private theorem tip_mem (hL : 0 ≤ L) (hr : 0 < r) : pair (L + r) 0 ∈ stadiumL L r := by
  refine ⟨L, (abs_of_nonneg hL).le, ?_⟩
  rw [mem_closedBall, dist_eq_norm]
  apply le_of_sq_le_sq _ hr.le
  rw [square]
  simp [pair]

/-- A necessary cost for *any* rightward horizontal compression into width 2L.
The tip stays fixed. The point directly above the right centre witnesses the loss. -/
theorem horizontal_compression_cost (hL : 0 ≤ L) (hr : 0 < r) {d : ℝ} (hd : 0 ≤ d)
    (width : ∀ m ∈ stadiumL L r, ∀ n ∈ stadiumL L r,
      project (stadiumLBody hL hr) (m + pair d 0) 0 -
      project (stadiumLBody hL hr) (n + pair d 0) 0 ≤ 2 * L) :
    r ^ 3 ≤ 4 * L * (d ^ 2 + r ^ 2) := by
  have tip : project (stadiumLBody hL hr) (pair (L + r) 0 + pair d 0) = pair (L + r) 0 := by
    apply (project_eq _ (tip_mem hL hr)).mpr
    intro y hy
    rw [dot]
    simp only [add_sub_cancel_left, PiLp.sub_apply, pair, Matrix.cons_val_zero,
      Matrix.cons_val_one, zero_mul, add_zero]
    exact mul_nonpos_of_nonneg_of_nonpos hd (sub_nonpos.mpr (abs_le.mp (box hy).1).2)
  let z := pair L r + pair d 0
  let N := ‖z - pair L 0‖
  have eq : N ^ 2 = d ^ 2 + r ^ 2 := by unfold N; rw [square]; simp [z, pair]
  have hn : r ≤ N := by nlinarith [show 0 ≤ N from norm_nonneg _, sq_nonneg d]
  have hdn : d ≤ N := by nlinarith [sq_nonneg r]
  have hw := width _ (tip_mem hL hr) _ (top_mem hr (abs_of_nonneg hL).le)
  rw [tip, cap_projection hL hr z (by simp [z, pair, hd]) hn] at hw
  have hx : (z - pair L 0) 0 = d := by simp [z, pair]
  change L + r - (L + r / N * (z - pair L 0) 0) ≤ 2 * L at hw
  rw [hx, div_mul_eq_mul_div] at hw
  have e := (le_div_iff₀ (hr.trans_le hn)).mp (show r - 2 * L ≤ r * d / N by linarith)
  have e' := mul_le_mul_of_nonneg_right e (show 0 ≤ N + d by linarith)
  rw [← eq]
  nlinarith only [e', congrArg (fun t => r * t) eq,
    mul_le_mul_of_nonneg_left hdn (show 0 ≤ L * N by have := hr.trans_le hn; positivity)]

def protocol (L r : ℝ) : ℕ → Plane
  | 0 => pair (impulse L r) 0
  | 1 => pair (-r) (2 * r)
  | _ => pair (2 * L + r) (-r)

theorem stadiumL_three (hL : 0 < L) (hr : 0 < r) (m : Plane) (hm : m ∈ stadiumL L r) :
    convexStopRollout (stadiumLBody hL.le hr) m (protocol L r) 3 = pair (L + r) 0 := by
  let h := stadiumLBody hL.le hr
  let p := project h (m + pair (impulse L r) 0)
  have hx : r < p 0 ∧ p 0 ≤ L + r := cap_width hL hr m hm
  have hy := abs_le.mp (box (show p ∈ stadiumL L r from (project_spec h _).1)).2
  have flat : project h (p + pair (-r) (2 * r)) = pair (p 0 - r) r := by
    apply (project_eq h (top_mem hr (abs_le.mpr ⟨by linarith, by linarith⟩))).mpr
    intro y hmem
    rw [dot]
    simp only [PiLp.sub_apply, PiLp.add_apply, pair, Matrix.cons_val_zero, Matrix.cons_val_one,
      ← sub_eq_add_neg, sub_self, zero_mul, zero_add]
    exact mul_nonpos_of_nonneg_of_nonpos (by linarith) (sub_nonpos.mpr (abs_le.mp (box hmem).2).2)
  change project h (project h (p + pair (-r) (2 * r)) + pair (2 * L + r) (-r)) = _
  rw [flat]
  apply (project_eq h (tip_mem hL.le hr)).mpr
  intro y hmem
  rw [dot]
  simp only [PiLp.sub_apply, PiLp.add_apply, pair, Matrix.cons_val_zero, Matrix.cons_val_one,
    add_neg_cancel, sub_zero, zero_mul, add_zero]
  exact mul_nonpos_of_nonneg_of_nonpos (by linarith) (sub_nonpos.mpr (abs_le.mp (box hmem).1).2)

def horizon {K : Set Plane} (h : Body K) (T : ℕ) :=
  (∃ d z, ∀ m ∈ K, convexStopRollout h m d T = z) ∧
    ∀ t < T, ∀ d, ∃ m ∈ K, ∃ n ∈ K, convexStopRollout h m d t ≠ convexStopRollout h n d t

private theorem three_min {K : Set Plane} (h : Body K)
    (survive : ∀ d e, ∃ m ∈ K, ∃ n ∈ K, project h (project h (m + d) + e) ≠
      project h (project h (n + d) + e))
    (wipe : ∃ d z, ∀ m ∈ K, convexStopRollout h m d 3 = z) : horizon h 3 := by
  refine ⟨wipe, fun t ht d => ?_⟩
  obtain ⟨m, hm, n, hn, he⟩ := survive (d 0) (d 1)
  refine ⟨m, hm, n, hn, fun eq => he ?_⟩
  rcases (show t = 0 ∨ t = 1 ∨ t = 2 by omega) with rfl | rfl | rfl
  · change m = n at eq
    rw [eq]
  · change project h (m + d 0) = project h (n + d 0) at eq
    rw [eq]
  exact eq

theorem stadium_exact_horizon : horizon stadiumBody 3 := by
  apply three_min stadiumBody stadium_two_survive
  exact ⟨protocol 1 1, pair (1 + 1) 0, stadiumL_three one_pos one_pos⟩

theorem ce_v4_flat_segment_arbitrary_small_still_wipes_in_three
    (hL : 0 < L) (hr : 0 < r) : horizon (stadiumLBody hL.le hr) 3 := by
  have hi : (interior (stadiumL L r)).Nonempty := by
    refine ⟨pair 0 0, interior_maximal (t := ball (pair 0 0) r) ?_
      isOpen_ball (mem_ball_self hr)⟩
    exact fun _ hm => ⟨0, by simpa using hL.le, ball_subset_closedBall hm⟩
  exact three_min _ (smooth_no_two_step_wiping_out _ (stadiumL_smooth L hr)
    (region L r).1.isBounded hi ⊤ (by simp [finrank_top, Plane]))
      ⟨_, _, stadiumL_three hL hr⟩

theorem stadium_zero (r : ℝ) : stadiumL 0 r = closedBall (0 : Plane) r := by
  have z : pair 0 0 = 0 := by ext i; fin_cases i <;> simp [pair]
  ext p
  simp [stadiumL, z]

/-- Three witnesses, with a general exclusion at two. No exhaustiveness assumption. -/
theorem wiping_out_horizon_trichotomy_2d (hL : 0 < L) (hr : 0 < r) :
    (StrictConvex ℝ lens ∧ horizon lensBody 1) ∧
    (Smooth (stadiumL L r) ∧ horizon (stadiumLBody hL.le hr) 3) ∧
    (∀ {K : Set Plane} (h : Body K), Smooth K → Bornology.IsBounded K →
      (interior K).Nonempty → ¬ horizon h 2) ∧
    (∀ T, ¬ horizon (stadiumLBody (le_refl 0) hr) T) := by
  obtain ⟨hc, _, hw⟩ := ce_v2_lens_strictly_convex_one_step_wiping_out
  refine ⟨⟨hc, ⟨fun _ => pair 0 13, _, hw⟩, ?_⟩,
    ⟨stadiumL_smooth L hr, ce_v4_flat_segment_arbitrary_small_still_wipes_in_three hL hr⟩,
    ?_, ?_⟩
  · intro t ht d
    have hz : (0 : Plane) ∈ lens := by
      constructor <;> rw [mem_closedBall, dist_zero_left] <;>
        apply le_of_sq_le_sq _ (by norm_num) <;> rw [square] <;> norm_num [pair]
    have he : pair 0 4 ∈ lens := hw 0 hz ▸ (project_spec lensBody _).1
    have tt : t = 0 := by omega
    subst t
    refine ⟨0, hz, _, he, ?_⟩
    change (0 : Plane) ≠ pair 0 4
    intro e
    have := congrArg (fun p : Plane => p 1) e
    norm_num [pair] at this
  · rintro K h hs hb hi ⟨⟨d, z, hd⟩, _⟩
    obtain ⟨m, hm, n, hn, he⟩ := smooth_no_two_step_wiping_out h hs hb hi ⊤
      (by simp [finrank_top, Plane]) (d 0) (d 1)
    exact he ((hd m hm).trans (hd n hn).symm)
  rintro T ⟨⟨d, z, hd⟩, _⟩
  have cuts : TwoCuts (frontier (stadiumL 0 r)) := by
    rw [stadium_zero]
    exact strict_two_cuts isClosed_closedBall (strict_ball _ hr)
  obtain ⟨m, hm, n, hn, he⟩ := smooth_strictly_convex_no_finite_time_wiping_out
    (stadiumLBody (le_refl 0) hr) (stadiumL_smooth _ hr) cuts ⊤
    (by simp [finrank_top, Plane]) hr 0
    (fun y hy _ => by rw [stadium_zero]; exact ball_subset_closedBall hy) d T
  exact he ((hd m hm).trans (hd n hn).symm)

end Stadium
end
end QICNLeanV2.C1WipingOutTrichotomy
