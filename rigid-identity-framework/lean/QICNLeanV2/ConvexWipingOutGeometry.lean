import QICNLeanV2.WipingOutAndSynchronization

set_option linter.style.header false in
/-!
BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER ·
external_support_certified=false · external_holdout_used=false · human_review_signed=false
-/

namespace QICNLeanV2.ConvexWipingOutGeometry

open Metric Set
open scoped RealInnerProductSpace Topology Pointwise
open QICNLeanV2.MultivariableStopPassivity
noncomputable section

variable {H : Type*} [NormedAddCommGroup H] [InnerProductSpace ℝ H]
variable {K : Set H} {p x : H}

def normalCone (K : Set H) (p : H) : Set H := {v | ∀ y ∈ K, ⟪v, y - p⟫ ≤ 0}

def Body (K : Set H) := K.Nonempty ∧ IsClosed K ∧ Convex ℝ K

variable [CompleteSpace H]

def project (h : Body K) := vecConvexProj K h.1 h.2.1 h.2.2

def convexStopRollout (h : Body K) (m : H) (d : ℕ → H) : ℕ → H
  | 0 => m
  | t + 1 => project h (convexStopRollout h m d t + d t)

theorem project_spec (h : Body K) (z : H) :
    project h z ∈ K ∧ z - project h z ∈ normalCone K (project h z) :=
  vecConvexProj_spec h.1 h.2.1 h.2.2 z

theorem project_eq (h : Body K) (hp : p ∈ K) :
    project h x = p ↔ x - p ∈ normalCone K p := by
  constructor
  · intro he
    simpa only [he] using (project_spec h x).2
  intro hn
  have h₁ := hn _ (project_spec h x).1
  have h₂ := (project_spec h x).2 _ hp
  rw [← neg_sub p (project h x), inner_neg_right] at h₁
  have hd : ⟪(x - project h x) - (x - p), p - project h x⟫ ≤ 0 := by
    rw [inner_sub_left]
    linarith
  rw [sub_sub_sub_cancel_left, real_inner_self_eq_norm_sq] at hd
  exact (sub_eq_zero.mp (norm_eq_zero.mp (by nlinarith : ‖p - project h x‖ = 0))).symm

theorem wiping_impulse (h : Body K) (hp : p ∈ K) {v : H} {ε R : ℝ}
    (he : 0 < ε) (hc : ball v ε ⊆ normalCone K p) (hb : K ⊆ ball p R) :
    ∀ m ∈ K, project h (m + (R / ε) • v) = p := by
  have hr := dist_nonneg.trans_lt (mem_ball.mp (hb hp))
  intro m hm
  have hz : v + (ε / R) • (m - p) ∈ ball v ε := by
    rw [mem_ball, dist_eq_norm, add_sub_cancel_left, norm_smul, Real.norm_eq_abs,
      abs_of_pos (div_pos he hr), ← dist_eq_norm]
    exact (mul_lt_mul_of_pos_left (mem_ball.mp (hb hm)) (div_pos he hr)).trans_eq
      (div_mul_cancel₀ _ hr.ne')
  apply (project_eq h hp).mpr
  intro y hy
  have heq : m + (R / ε) • v - p = (R / ε) • (v + (ε / R) • (m - p)) := by
    rw [smul_add, smul_smul, show R / ε * (ε / R) = 1 by field_simp, one_smul]
    abel
  rw [heq, real_inner_smul_left]
  exact mul_nonpos_of_nonneg_of_nonpos (div_pos hr he).le (hc hz y hy)

theorem one_step_wiping_out_iff_normal_cone_nonempty_interior (h : Body K)
    (hb : Bornology.IsBounded K) (hi : (interior K).Nonempty) (hp : p ∈ K) :
    (∃ d, ∀ m ∈ K, project h (m + d) = p) ↔ (interior (normalCone K p)).Nonempty := by
  constructor
  · rintro ⟨d, hd⟩
    obtain ⟨z, hz⟩ := hi
    obtain ⟨r, hr, hs⟩ := Metric.mem_nhds_iff.mp (mem_interior_iff_mem_nhds.mp hz)
    refine ⟨z + d - p, mem_interior_iff_mem_nhds.mpr (Metric.mem_nhds_iff.mpr ⟨r, hr, ?_⟩)⟩
    intro v hv
    have hm : v + p - d ∈ ball z r := by
      rw [mem_ball, dist_eq_norm] at hv ⊢
      rwa [show v + p - d - z = v - (z + d - p) by abel]
    simpa using (project_eq h hp).mp (hd _ (hs hm))
  rintro ⟨v, hv⟩
  obtain ⟨ε, he, hc⟩ := Metric.mem_nhds_iff.mp (mem_interior_iff_mem_nhds.mp hv)
  obtain ⟨R, hR⟩ := hb.subset_ball p
  exact ⟨_, wiping_impulse h hp he hc hR⟩

/-- A vertex presented by a nonredundant finite generating set. -/
theorem polytope_vertex_wipe {S : Set H} (hf : S.Finite) (hp : p ∈ S)
    (hv : p ∉ convexHull ℝ (S \ {p})) (h : Body (convexHull ℝ S)) :
    ∃ d, ∀ m ∈ convexHull ℝ S, project h (m + d) = p := by
  classical
  have hm := subset_convexHull ℝ S hp
  let T := S \ {p}
  have ft : T.Finite := hf.sdiff
  have sep : ∃ w : H, ∀ y ∈ T, ⟪w, y - p⟫ < 0 := by
    by_cases ht : T.Nonempty
    · have b : Body (convexHull ℝ T) := ⟨ht.mono (subset_convexHull ℝ T),
        (ft.isCompact_convexHull ℝ).isClosed, convex_convexHull _ _⟩
      let q := project b p
      have hn : p ≠ q := fun e => hv (show p ∈ convexHull ℝ T from e.symm ▸ (project_spec b p).1)
      refine ⟨p - q, fun y hy => ?_⟩
      have ht' : ⟪p - q, y - q⟫ ≤ 0 := (project_spec b p).2 y (subset_convexHull ℝ T hy)
      rw [show y - p = y - q - (p - q) by abel, inner_sub_right, real_inner_self_eq_norm_sq]
      exact sub_neg.mpr (ht'.trans_lt
        (sq_pos_of_ne_zero (norm_ne_zero_iff.mpr (sub_ne_zero.mpr hn))))
    exact ⟨0, fun y hy => (ht ⟨y, hy⟩).elim⟩
  obtain ⟨w, hw⟩ := sep
  let U := ⋂ y ∈ ft.toFinset, {u : H | ⟪u, y - p⟫ < 0}
  have ho : IsOpen U := isOpen_biInter_finset fun _ _ =>
    isOpen_lt (continuous_id.inner continuous_const) continuous_const
  have hu : w ∈ U := mem_iInter₂.mpr fun y hy => hw y (ft.mem_toFinset.mp hy)
  obtain ⟨ε, he, he'⟩ := Metric.isOpen_iff.mp ho w hu
  obtain ⟨R, hR⟩ := (hf.isCompact_convexHull ℝ).isBounded.subset_ball p
  refine ⟨_, wiping_impulse h hm he (v := w) ?_ hR⟩
  intro u hu' y hy
  rw [inner_sub_right, sub_nonpos]
  apply convexHull_min (s := S) _ (convex_halfSpace_le (innerₛₗ ℝ u).isLinear ⟪u, p⟫) hy
  intro z hz
  change ⟪u, z⟫ ≤ ⟪u, p⟫
  by_cases hz' : z = p
  · exact hz' ▸ le_rfl
  have ht : ⟪u, z - p⟫ < 0 := mem_iInter₂.mp (he' hu') z (ft.mem_toFinset.mpr ⟨hz, hz'⟩)
  rw [inner_sub_right, sub_neg] at ht
  exact ht.le

/-- Finite sign images give zonotopes, including coordinate boxes. -/
theorem zonotope_vertex_wipe {n : ℕ} (g : Fin n → H)
    (S : Set H) (hs : S = range (fun s : Fin n → Bool =>
      ∑ i, if s i then g i else -g i)) (hp : p ∈ S)
    (hv : p ∉ convexHull ℝ (S \ {p})) (h : Body (convexHull ℝ S)) :
    ∃ d, ∀ m ∈ convexHull ℝ S, project h (m + d) = p := by
  apply polytope_vertex_wipe _ hp hv h
  rw [hs]
  exact finite_range _

theorem one_step_exists_iff (h : Body K) (hb : Bornology.IsBounded K)
    (hi : (interior K).Nonempty) :
    (∃ d, ∃ p ∈ K, ∀ m ∈ K, project h (m + d) = p) ↔
      ∃ p ∈ K, (interior (normalCone K p)).Nonempty := by
  constructor
  · rintro ⟨d, p, hp, hd⟩
    exact ⟨p, hp, (one_step_wiping_out_iff_normal_cone_nonempty_interior h hb hi hp).mp ⟨d, hd⟩⟩
  rintro ⟨p, hp, hn⟩
  obtain ⟨d, hd⟩ := (one_step_wiping_out_iff_normal_cone_nonempty_interior h hb hi hp).mpr hn
  exact ⟨d, p, hp, hd⟩

/-- Exact directional amplitude test. The ball certificate above need not be tight. -/
theorem impulse_amplitude_iff (h : Body K) (hp : p ∈ K) (v : H) (t : ℝ) :
    (∀ m ∈ K, project h (m + t • v) = p) ↔
      ∀ m ∈ K, ∀ y ∈ K, ⟪m - p, y - p⟫ ≤ t * ⟪v, p - y⟫ := by
  simp only [project_eq h hp, normalCone, mem_setOf_eq]
  refine forall_congr' fun m => forall_congr' fun _ => forall_congr' fun y =>
    forall_congr' fun _ => ?_
  rw [add_sub_right_comm, inner_add_left, real_inner_smul_left, ← neg_sub y p,
    inner_neg_right]
  constructor <;> intro he <;> linarith

def line (a v : H) := {z | z - a ∈ Submodule.span ℝ {v}}

def TwoCuts (B : Set H) :=
  ∀ a v, ∃ b c : H, ∀ z ∈ line a v, z ∈ B → z = b ∨ z = c

def Smooth (K : Set H) :=
  ∀ z ∈ K, ∃ n : H, ∀ r ∈ normalCone K z, ∃ t : ℝ, 0 ≤ t ∧ r = t • n

def covered (L : List (H × H)) (z : H) := ∃ l ∈ L, z ∈ line l.1 l.2

omit [CompleteSpace H] in
theorem avoid_lines (S : Submodule ℝ H) (hd : 2 ≤ Module.finrank ℝ S)
    (L : List (H × H)) {U : Set H} (ho : IsOpen U) (x : H) (hx : x ∈ U) :
    ∃ y ∈ U, y - x ∈ S ∧ ¬ covered L y := by
  classical
  induction L generalizing U with
  | nil => exact ⟨x, hx, by simp, by simp [covered]⟩
  | cons l L ih =>
    obtain ⟨y, hy, hS, hL⟩ := ih ho hx
    have hopen : IsOpen {z | ¬ covered L z} := by
      have hclosed : IsClosed (⋃ l ∈ L.toFinset, line l.1 l.2) :=
        isClosed_biUnion_finset fun i _ =>
          (Submodule.closed_of_finiteDimensional (Submodule.span ℝ {i.2})).preimage
            (continuous_id.sub continuous_const)
      convert hclosed.isOpen_compl using 1
      ext z
      simp [covered]
    by_cases hl : y ∈ line l.1 l.2
    · let V := Submodule.span ℝ {l.2}
      have hs : ¬ S ≤ V := by
        intro he
        have h1 : Module.finrank ℝ V ≤ 1 := by
          simpa using (finrank_span_le_card (R := ℝ) ({l.2} : Set H))
        exact (by decide : ¬ 2 ≤ 1) (hd.trans ((Submodule.finrank_mono he).trans h1))
      obtain ⟨u, hu, hv⟩ := Set.not_subset.mp (show ¬ (S : Set H) ⊆ V from hs)
      have hn : 0 < ‖u‖ := norm_pos_iff.mpr (fun h => hv (h ▸ V.zero_mem))
      obtain ⟨r, hr, hb⟩ := Metric.isOpen_iff.mp (ho.inter hopen) y ⟨hy, hL⟩
      let t := (r / 2) / ‖u‖
      have ht : 0 < t := by unfold t; positivity
      have hz : y + t • u ∈ ball y r := by
        rw [mem_ball, dist_eq_norm, add_sub_cancel_left, norm_smul, Real.norm_eq_abs,
          abs_of_pos ht, show t * ‖u‖ = r / 2 from div_mul_cancel₀ _ hn.ne']
        linarith
      refine ⟨_, (hb hz).1, ?_, ?_⟩
      · rw [add_sub_right_comm]
        exact S.add_mem hS (S.smul_mem _ hu)
      rintro ⟨q, hq, hline⟩
      rcases List.mem_cons.mp hq with rfl | hq
      · have hsub := V.sub_mem hline hl
        rw [show y + t • u - q.1 - (y - q.1) = t • u by abel] at hsub
        exact hv ((V.smul_mem_iff ht.ne').mp hsub)
      exact (hb hz).2 ⟨q, hq, hline⟩
    refine ⟨y, hy, hS, ?_⟩
    rintro ⟨q, hq, hline⟩
    rcases List.mem_cons.mp hq with rfl | hq
    · exact hl hline
    exact hL ⟨q, hq, hline⟩

omit [CompleteSpace H] in
theorem normal_boundary (hp : p ∈ K) {r : H} (hr : r ∈ normalCone K p) (hne : r ≠ 0) :
    p ∈ frontier K := by
  refine ⟨subset_closure hp, fun hi => ?_⟩
  obtain ⟨ε, he, hb⟩ := Metric.mem_nhds_iff.mp (mem_interior_iff_mem_nhds.mp hi)
  have hn := norm_pos_iff.mpr hne
  let t := (ε / 2) / ‖r‖
  have ht : 0 < t := by unfold t; positivity
  have hz : p + t • r ∈ ball p ε := by
    rw [mem_ball, dist_eq_norm, add_sub_cancel_left, norm_smul, Real.norm_eq_abs,
      abs_of_pos ht, show t * ‖r‖ = ε / 2 from div_mul_cancel₀ _ hn.ne']
    linarith
  have h := hr _ (hb hz)
  rw [add_sub_cancel_left, real_inner_smul_right, real_inner_self_eq_norm_sq] at h
  exact (not_lt.mpr h) (by positivity)

theorem pull_line (h : Body K) (hs : Smooth K) {B U : Set H} (hc : TwoCuts B)
    (d a v : H) (active : ∀ m ∈ U, m + d ≠ project h (m + d) → project h (m + d) ∈ B) :
    ∃ L : List (H × H), L.length = 3 ∧
      ∀ m ∈ U, project h (m + d) ∈ line a v → covered L m := by
  obtain ⟨b, c, hbc⟩ := hc a v
  have aux (p : H) : ∃ n : H, ∀ m, project h (m + d) = p → m ∈ line (p - d) n := by
    by_cases hp : p ∈ K
    · obtain ⟨n, hn⟩ := hs p hp
      refine ⟨n, fun m hm => ?_⟩
      obtain ⟨t, _, ht⟩ := hn _ ((project_eq h hp).mp hm)
      exact Submodule.mem_span_singleton.mpr ⟨t, ht.symm.trans (by abel)⟩
    exact ⟨0, fun m hm => (hp (hm ▸ (project_spec h (m + d)).1)).elim⟩
  obtain ⟨u, hu⟩ := aux b
  obtain ⟨w, hw⟩ := aux c
  refine ⟨[(a - d, v), (b - d, u), (c - d, w)], rfl, fun m hm hline => ?_⟩
  by_cases he : m + d = project h (m + d)
  · rw [← he] at hline
    refine ⟨(a - d, v), List.mem_cons_self, ?_⟩
    change m - (a - d) ∈ Submodule.span ℝ {v}
    rwa [show m - (a - d) = m + d - a by abel]
  rcases hbc _ hline (active m hm he) with hb | hc'
  · exact ⟨(b - d, u), by simp, hu m hb⟩
  exact ⟨(c - d, w), by simp, hw m hc'⟩

theorem convex_fiber_lines (h : Body K) (hs : Smooth K) (hc : TwoCuts (frontier K))
    (d : ℕ → H) (T : ℕ) (z : H) :
    ∃ L : List (H × H), L.length ≤ 3 ^ T ∧
      ∀ m, convexStopRollout h m d T = z → covered L m := by
  have aux (t : ℕ) (A : List (H × H)) :
      ∃ L : List (H × H), L.length ≤ 3 ^ t * A.length ∧
        ∀ m, covered A (convexStopRollout h m d t) → covered L m := by
    induction t generalizing A with
    | zero => exact ⟨A, by simp, fun _ e => e⟩
    | succ t ih =>
      have step (B : List (H × H)) :
          ∃ C : List (H × H), C.length = 3 * B.length ∧
            ∀ m, covered B (project h (m + d t)) → covered C m := by
        induction B with
        | nil => exact ⟨[], rfl, by simp [covered]⟩
        | cons l B ih' =>
          obtain ⟨C, hC, hp⟩ := ih'
          obtain ⟨D, hD, hq⟩ := pull_line h hs hc (U := univ) (d t) l.1 l.2
            (fun m _ he => normal_boundary (project_spec h _).1 (project_spec h _).2
              (sub_ne_zero.mpr he))
          refine ⟨D ++ C, by simp [hC, hD, Nat.mul_add, Nat.add_comm], ?_⟩
          rintro m ⟨q, hq', hline⟩
          rcases List.mem_cons.mp hq' with rfl | hq'
          · obtain ⟨u, hu, e⟩ := hq m trivial hline
            exact ⟨u, List.mem_append_left _ hu, e⟩
          obtain ⟨u, hu, e⟩ := hp m ⟨q, hq', hline⟩
          exact ⟨u, List.mem_append_right _ hu, e⟩
      obtain ⟨B, hb, hp⟩ := step A
      obtain ⟨L, hl, hL⟩ := ih B
      exact ⟨L, by rwa [pow_succ, mul_assoc, ← hb], fun m e => hL m (hp _ e)⟩
  obtain ⟨L, hl, hp⟩ := aux T [(z, 0)]
  refine ⟨L, by simpa using hl, fun m hm => hp m ?_⟩
  exact ⟨_, List.mem_cons_self, by simp [hm, line]⟩

theorem smooth_strictly_convex_no_finite_time_wiping_out (h : Body K) (hs : Smooth K)
    (hc : TwoCuts (frontier K)) (S : Submodule ℝ H) (hd : 2 ≤ Module.finrank ℝ S)
    {r : ℝ} (hr : 0 < r) (x : H) (hb : ∀ y ∈ ball x r, y - x ∈ S → y ∈ K)
    (d : ℕ → H) (T : ℕ) :
    ∃ m ∈ K, ∃ n ∈ K, convexStopRollout h m d T ≠ convexStopRollout h n d T := by
  obtain ⟨L, _, hl⟩ := convex_fiber_lines h hs hc d T (convexStopRollout h x d T)
  obtain ⟨y, hy, hS, hL⟩ := avoid_lines S hd L isOpen_ball x (mem_ball_self hr)
  exact ⟨y, hb y hy hS, x, hb x (mem_ball_self hr) (by simp), fun e => hL (hl y e)⟩

omit [CompleteSpace H]
theorem strict_two_cuts {K : Set H} (hc : IsClosed K) (hs : StrictConvex ℝ K) :
    TwoCuts (frontier K) := by
  classical
  intro a v
  by_cases hv : v = 0
  · subst v
    refine ⟨a, a, fun z hz _ => Or.inl ?_⟩
    simpa [line, sub_eq_zero] using hz
  let f := fun t : ℝ => a + t • v
  have rep {z : H} (hz : z ∈ line a v) : ∃ t, z = f t := by
    obtain ⟨t, ht⟩ := Submodule.mem_span_singleton.mp hz
    exact ⟨t, by unfold f; rw [ht]; abel⟩
  have bad {s t u : ℝ} (hs' : f s ∈ frontier K) (ht : f t ∈ frontier K)
      (hu : f u ∈ frontier K) (hst : s < t) (htu : t < u) : False := by
    have hsu := hst.trans htu
    have neq : f s ≠ f u := by
      intro he
      have h0 : (s - u) • v = 0 := by
        rw [sub_smul, sub_eq_zero]
        exact add_left_cancel he
      exact hv ((smul_eq_zero.mp h0).resolve_left (sub_ne_zero.mpr hsu.ne))
    have mem {y : H} (hy : y ∈ frontier K) : y ∈ K := hc.closure_eq ▸ hy.1
    let b := (t - s) / (u - s)
    have hb : 0 < b := div_pos (by linarith) (by linarith)
    have he : b * (u - s) = t - s := div_mul_cancel₀ _ (by linarith)
    have h1 : 0 < 1 - b := sub_pos.mpr ((div_lt_one (by linarith : 0 < u - s)).mpr
      (by linarith))
    have hh := hs (mem hs') (mem hu) neq h1 hb (sub_add_cancel _ _)
    apply ht.2
    convert hh using 1
    unfold f
    rw [smul_add, smul_add, smul_smul, smul_smul, add_add_add_comm, ← add_smul,
      ← add_smul, sub_add_cancel, one_smul, show (1 - b) * s + b * u = t by linarith]
  by_cases ex : ∃ t, f t ∈ frontier K
  · obtain ⟨t, ht⟩ := ex
    by_cases ex' : ∃ u, f u ∈ frontier K ∧ t ≠ u
    · obtain ⟨u, hu, htu⟩ := ex'
      refine ⟨f t, f u, fun z hz h => ?_⟩
      obtain ⟨s, rfl⟩ := rep hz
      by_cases e : s = t
      · exact Or.inl (congrArg f e)
      by_cases e' : s = u
      · exact Or.inr (congrArg f e')
      exfalso
      rcases lt_or_gt_of_ne htu with h₁ | h₁
      · rcases lt_or_gt_of_ne e with h₂ | h₂
        · exact bad h ht hu h₂ h₁
        rcases lt_or_gt_of_ne e' with h₃ | h₃
        · exact bad ht h hu h₂ h₃
        exact bad ht hu h h₁ h₃
      rcases lt_or_gt_of_ne e' with h₂ | h₂
      · exact bad h hu ht h₂ h₁
      rcases lt_or_gt_of_ne e with h₃ | h₃
      · exact bad hu h ht h₂ h₃
      exact bad hu ht h h₁ h₃
    refine ⟨f t, f t, fun z hz h => ?_⟩
    obtain ⟨s, rfl⟩ := rep hz
    exact Or.inl (congrArg f (not_ne_iff.mp fun e => ex' ⟨s, h, Ne.symm e⟩))
  refine ⟨0, 0, fun z hz h => ?_⟩
  obtain ⟨s, rfl⟩ := rep hz
  exact (ex ⟨s, h⟩).elim

/-- An inscribed unit ball fixes the entire normal ray at the contact point. -/
theorem tangent_unit {K : Set H} {c p n : H} (h : closedBall c 1 ⊆ K)
    (hp : p ∈ closedBall c 1) (hn : n ∈ normalCone K p) :
    n = ‖n‖ • (p - c) := by
  by_cases hz : n = 0
  · simp [hz]
  have h0 := norm_pos_iff.mpr hz
  have hm : c + ‖n‖⁻¹ • n ∈ closedBall c 1 := by
    rw [mem_closedBall, dist_eq_norm, add_sub_cancel_left, norm_smul, Real.norm_eq_abs,
      abs_of_pos (inv_pos.mpr h0), inv_mul_cancel₀ h0.ne']
  have he := hn _ (h hm)
  rw [show c + ‖n‖⁻¹ • n - p = ‖n‖⁻¹ • n - (p - c) by abel, inner_sub_right,
    real_inner_smul_right, real_inner_self_eq_norm_sq, sq, ← mul_assoc,
    inv_mul_cancel₀ h0.ne', one_mul] at he
  rw [mem_closedBall, dist_eq_norm] at hp
  apply sub_eq_zero.mp
  apply norm_eq_zero.mp
  apply le_antisymm _ (norm_nonneg _)
  apply le_of_sq_le_sq _ le_rfl
  rw [norm_sub_sq_real, real_inner_smul_right, norm_smul, Real.norm_eq_abs,
    abs_of_pos h0, mul_pow]
  nlinarith only [mul_le_mul_of_nonneg_left (show ‖p - c‖ ^ 2 ≤ 1 by
    nlinarith [norm_nonneg (p - c)]) (sq_nonneg ‖n‖), mul_nonpos_of_nonneg_of_nonpos h0.le he]

theorem strict_ball (c : H) {r : ℝ} (hr : 0 < r) :
    StrictConvex ℝ (closedBall c r) := by
  intro x hx y hy hxy a b ha hb hab
  apply interior_maximal ball_subset_closedBall isOpen_ball
  rw [mem_ball, dist_eq_norm]
  rw [mem_closedBall, dist_eq_norm] at hx hy
  let u := x - c
  let v := y - c
  have eq : a • x + b • y - c = a • u + b • v := by
    unfold u v
    rw [smul_sub, smul_sub, sub_add_sub_comm, ← add_smul, hab, one_smul]
  have he : ‖a • u + b • v‖ ^ 2 =
      a * ‖u‖ ^ 2 + b * ‖v‖ ^ 2 - a * b * ‖u - v‖ ^ 2 := by
    rw [norm_add_sq_real, norm_sub_sq_real u v, norm_smul, norm_smul, Real.norm_eq_abs,
      Real.norm_eq_abs, mul_pow, mul_pow, sq_abs, sq_abs, real_inner_smul_left,
      real_inner_smul_right]
    linear_combination (a * ‖u‖ ^ 2 + b * ‖v‖ ^ 2) * hab
  have hn : 0 < ‖u - v‖ := norm_pos_iff.mpr (by simp [u, v, sub_eq_zero, hxy])
  rw [eq]
  have hbnd : a * ‖u‖ ^ 2 + b * ‖v‖ ^ 2 ≤ r ^ 2 := by
    simpa [← add_mul, hab] using add_le_add (mul_le_mul_of_nonneg_left
      (pow_le_pow_left₀ (norm_nonneg _) hx 2) ha.le)
      (mul_le_mul_of_nonneg_left (pow_le_pow_left₀ (norm_nonneg _) hy 2) hb.le)
  nlinarith only [he, hbnd, hr, show 0 < a * b * ‖u - v‖ ^ 2 by positivity]

private theorem dot2 (x y : Plane) : ⟪x, y⟫ = x 0 * y 0 + x 1 * y 1 := by
  simp [PiLp.inner_apply, Fin.sum_univ_two, mul_comm]

private theorem coords (x : Plane) : ‖x‖ ^ 2 = x 0 ^ 2 + x 1 ^ 2 := by
  rw [← real_inner_self_eq_norm_sq, dot2]
  ring

def lens := closedBall (pair (-3) 0) 5 ∩ closedBall (pair 3 0) 5

private theorem disc_mem (z : Plane) (a : ℝ) :
    z ∈ closedBall (pair a 0) 5 ↔ (z 0 - a) ^ 2 + z 1 ^ 2 ≤ 25 := by
  rw [mem_closedBall, dist_eq_norm]
  have h := coords (z - pair a 0)
  simp only [PiLp.sub_apply, show (pair a 0) 0 = a from rfl,
    show (pair a 0) 1 = 0 from rfl, sub_zero] at h
  constructor <;> intro hz <;> nlinarith [norm_nonneg (z - pair a 0)]

private theorem lens_tip : pair 0 4 ∈ lens := by
  constructor <;> rw [disc_mem] <;> norm_num [pair]

def lensBody : Body lens :=
  ⟨⟨_, lens_tip⟩, isClosed_closedBall.inter isClosed_closedBall,
    (convex_closedBall _ _).inter (convex_closedBall _ _)⟩

theorem ce_v2_lens_strictly_convex_one_step_wiping_out :
    StrictConvex ℝ lens ∧ (interior (normalCone lens (pair 0 4))).Nonempty ∧
    ∀ m ∈ lens, project lensBody (m + pair 0 13) = pair 0 4 := by
  have wipe (m : Plane) (hm : m ∈ lens) :
      project lensBody (m + pair 0 13) = pair 0 4 := by
    have h1 := (disc_mem _ _).mp hm.1
    have h2 := (disc_mem _ _).mp hm.2
    have h3 : -2 ≤ m 0 ∧ m 0 ≤ 2 := by
      constructor <;> nlinarith [sq_nonneg (m 1)]
    have h4 : -5 ≤ m 1 := by nlinarith [sq_nonneg (m 0 - 3)]
    apply (project_eq lensBody lens_tip).mpr
    intro y hy
    have h5 := (disc_mem _ _).mp hy.1
    have h6 := (disc_mem _ _).mp hy.2
    have l : 3 * y 0 + 4 * (y 1 - 4) ≤ 0 := by
      nlinarith [sq_nonneg (y 0), sq_nonneg (y 1 - 4)]
    have r : -3 * y 0 + 4 * (y 1 - 4) ≤ 0 := by
      nlinarith [sq_nonneg (y 0), sq_nonneg (y 1 - 4)]
    rw [dot2]
    simp [pair]
    linarith only [mul_nonpos_of_nonneg_of_nonpos
      (show 0 ≤ 3 * (m 1 + 9) + 4 * m 0 by linarith) l,
      mul_nonpos_of_nonneg_of_nonpos (show 0 ≤ 3 * (m 1 + 9) - 4 * m 0 by linarith) r]
  have hi : (interior lens).Nonempty := by
    unfold lens
    rw [interior_inter]
    refine ⟨0, ?_, ?_⟩ <;> apply interior_maximal ball_subset_closedBall isOpen_ball <;>
      rw [mem_ball, dist_zero_left] <;>
      apply lt_of_pow_lt_pow_left₀ 2 (by norm_num) <;> rw [coords] <;> norm_num [pair]
  exact ⟨(strict_ball _ (by norm_num)).inter (strict_ball _ (by norm_num)),
    (one_step_wiping_out_iff_normal_cone_nonempty_interior lensBody
      (isBounded_closedBall.subset inter_subset_left) hi lens_tip).mp ⟨_, wipe⟩, wipe⟩

def stadium := {p : Plane | ∃ t : ℝ, |t| ≤ 1 ∧ p ∈ closedBall (pair t 0) 1}

private theorem stadium_disc {t : ℝ} (ht : |t| ≤ 1) :
    closedBall (pair t 0) 1 ⊆ stadium := fun _ hp => ⟨t, ht, hp⟩

def stadiumBody : Body stadium := by
  let e : Plane := pair 1 0
  let A := (fun t : ℝ => t • e) '' Icc (-1 : ℝ) 1
  have eq : stadium = A + closedBall (0 : Plane) 1 := by
    have aux (t : ℝ) : t • e = pair t 0 := by
      ext i
      fin_cases i <;> simp [e, pair]
    ext z
    constructor
    · rintro ⟨t, ht, hz⟩
      refine ⟨pair t 0, ⟨t, abs_le.mp ht, aux t⟩, z - pair t 0, ?_, by simp⟩
      simpa [mem_closedBall, dist_eq_norm] using hz
    rintro ⟨_, ⟨t, ht, rfl⟩, y, hy, rfl⟩
    refine ⟨t, abs_le.mpr ht, ?_⟩
    simpa [aux, mem_closedBall, dist_eq_norm] using hy
  have hA : IsCompact A := isCompact_Icc.image (continuous_id.smul continuous_const)
  have hv : Convex ℝ A := by
    rintro _ ⟨t, ht, rfl⟩ _ ⟨u, hu, rfl⟩ a b ha hb hab
    exact ⟨_, convex_Icc _ _ ht hu ha hb hab, by simp [add_smul, smul_smul]⟩
  refine ⟨⟨pair 0 0, 0, by norm_num, mem_closedBall_self (by norm_num)⟩, ?_⟩
  rw [eq]
  exact ⟨(hA.add (isCompact_closedBall _ _)).isClosed, hv.add (convex_closedBall _ _)⟩

theorem stadium_smooth : Smooth stadium := by
  rintro p ⟨t, ht, hp⟩
  exact ⟨p - pair t 0, fun n hn => ⟨‖n‖, norm_nonneg _, tangent_unit (stadium_disc ht) hp hn⟩⟩

private theorem stadium_box {p : Plane} (hp : p ∈ stadium) :
    |p 0| ≤ 2 ∧ |p 1| ≤ 1 := by
  obtain ⟨t, ht, h⟩ := hp
  rw [mem_closedBall, dist_eq_norm] at h
  have hh (i : Fin 2) := (PiLp.norm_apply_le (p - pair t 0) i).trans h
  have hx := hh 0
  have hy := hh 1
  simp only [PiLp.sub_apply, pair, Matrix.cons_val_zero,
    Matrix.cons_val_one, sub_zero, Real.norm_eq_abs] at hx hy
  exact ⟨abs_le.mpr (by constructor <;> linarith [abs_le.mp hx, abs_le.mp ht]), hy⟩

private theorem cap_active {s : ℝ} (hs : s = 1 ∨ s = -1) (z : Plane)
    (hz : 1 < s * z 0) (hne : z ≠ project stadiumBody z) :
    project stadiumBody z ∈ frontier (closedBall (pair s 0) 1) := by
  let p := project stadiumBody z
  obtain ⟨⟨t, ht, hp⟩, hn⟩ := project_spec stadiumBody z
  have he := tangent_unit (stadium_disc ht) hp hn
  have ht' : t = s := by
    by_contra h
    have hy : p + (pair s 0 - pair t 0) ∈ stadium := by
      refine ⟨s, by rcases hs with rfl | rfl <;> norm_num, ?_⟩
      rw [mem_closedBall, dist_eq_norm, show p + (pair s 0 - pair t 0) - pair s 0 =
        p - pair t 0 by abel]
      simpa only [mem_closedBall, dist_eq_norm] using hp
    have h1 : ⟪z - p, pair s 0 - pair t 0⟫ ≤ 0 := by
      simpa only [p, add_sub_cancel_left] using hn _ hy
    have h2 := congrArg (fun y : Plane => y 0) he
    rw [dot2] at h1
    change (z - p) 0 = (‖z - p‖ • (p - pair t 0)) 0 at h2
    simp only [pair, Matrix.cons_val_zero, Matrix.cons_val_one,
      PiLp.sub_apply, sub_self, mul_zero, add_zero, PiLp.smul_apply, smul_eq_mul] at h1 h2
    have h0 := norm_pos_iff.mpr (show z - p ≠ 0 from sub_ne_zero.mpr hne)
    rcases hs with rfl | rfl
    · have h3 : t < 1 := lt_of_le_of_ne (abs_le.mp ht).2 h
      have hp' : z 0 - p 0 ≤ 0 := le_of_mul_le_mul_right (by simpa using h1) (sub_pos.mpr h3)
      linarith [mul_pos h0 (show 0 < p 0 - t by linarith)]
    · have h3 : -1 < t := lt_of_le_of_ne (abs_le.mp ht).1 (Ne.symm h)
      have hp' : 0 ≤ z 0 - p 0 := by
        apply le_of_mul_le_mul_right _ (sub_pos.mpr h3)
        linarith
      linarith [mul_neg_of_pos_of_neg h0 (show p 0 - t < 0 by linarith)]
  subst t
  exact normal_boundary hp (fun y hy => hn y (stadium_disc ht hy)) (sub_ne_zero.mpr hne)

theorem stadium_two_survive (d e : Plane) :
    ∃ m ∈ stadium, ∃ n ∈ stadium, project stadiumBody (project stadiumBody (m + d) + e) ≠
      project stadiumBody (project stadiumBody (n + d) + e) := by
  obtain ⟨s, hs, hd⟩ : ∃ s : ℝ, (s = 1 ∨ s = -1) ∧ 0 ≤ s * d 0 := by
    rcases le_total 0 (d 0) with h | h
    · exact ⟨1, Or.inl rfl, by simpa⟩
    exact ⟨-1, Or.inr rfl, by simpa⟩
  let U := ball (pair s 0) 1 ∩ {m : Plane | 1 < s * (m + d) 0}
  have hu : U ⊆ stadium := fun _ hm => ⟨s, by rcases hs with rfl | rfl <;> norm_num,
    ball_subset_closedBall hm.1⟩
  have ho : IsOpen U := isOpen_ball.inter (isOpen_lt continuous_const
    (continuous_const.mul ((PiLp.continuous_apply 2 _ 0).comp
      (continuous_id.add continuous_const))))
  let x := pair (3 * s / 2) 0
  have hx : x ∈ U := by
    constructor
    · rw [mem_ball, dist_eq_norm]
      apply lt_of_pow_lt_pow_left₀ 2 (by norm_num)
      rw [coords]
      rcases hs with rfl | rfl <;> norm_num [x, pair]
    change 1 < s * (x + d) 0
    rcases hs with rfl | rfl <;> simp [x, pair] <;> linarith
  let z := project stadiumBody (project stadiumBody (x + d) + e)
  obtain ⟨v, hv⟩ := stadium_smooth z (project_spec stadiumBody _).1
  obtain ⟨L, _, hL⟩ := pull_line stadiumBody stadium_smooth
    (strict_two_cuts isClosed_closedBall (strict_ball (pair s 0) (by norm_num : (0 : ℝ) < 1)))
    (U := U) d (z - e) v (fun m hm => cap_active hs _ hm.2)
  obtain ⟨m, hm, _, he⟩ := avoid_lines (⊤ : Submodule ℝ Plane)
    (by simp [finrank_top, Plane]) L ho x hx
  refine ⟨m, hu hm, x, hu hx, fun hw => he (hL m hm ?_)⟩
  obtain ⟨t, _, ht⟩ := hv _ ((project_eq stadiumBody
    (show z ∈ stadium from (project_spec stadiumBody _).1)).mp hw)
  exact Submodule.mem_span_singleton.mpr ⟨t, ht.symm.trans (by abel)⟩

def rectangle := {p : Plane | |p 0| ≤ 1 ∧ |p 1| ≤ 1}

theorem ce_v2_stadium_two_step_interior_collapse_vs_global_survival :
    Smooth stadium ∧ (interior rectangle).Nonempty ∧ rectangle ⊆ stadium ∧
    (∀ m ∈ rectangle, project stadiumBody
      (project stadiumBody (m + pair 0 2) + pair 3 (-1)) = pair 2 0) ∧
    (∀ d : Plane, ∃ m ∈ stadium, ∃ n ∈ stadium,
      project stadiumBody (m + d) ≠ project stadiumBody (n + d)) ∧
    ∀ d e : Plane, ∃ m ∈ stadium, ∃ n ∈ stadium,
      project stadiumBody (project stadiumBody (m + d) + e) ≠
      project stadiumBody (project stadiumBody (n + d) + e) := by
  have mem (p : Plane) (hp : p ∈ rectangle) : p ∈ stadium := by
    refine ⟨p 0, hp.1, ?_⟩
    rw [mem_closedBall, dist_eq_norm]
    apply le_of_sq_le_sq _ (by norm_num)
    rw [coords]
    simpa [pair, sq_abs] using pow_le_pow_left₀ (abs_nonneg _) hp.2 2
  refine ⟨stadium_smooth, ?_, fun _ => mem _, ?_, ?_, stadium_two_survive⟩
  · refine ⟨0, interior_maximal (t := ball 0 1) ?_ isOpen_ball (mem_ball_self one_pos)⟩
    intro z hz
    rw [mem_ball, dist_zero_right] at hz
    exact ⟨(PiLp.norm_apply_le z 0).trans hz.le, (PiLp.norm_apply_le z 1).trans hz.le⟩
  · intro m hm
    have h1 := abs_le.mp hm.1
    have h2 := abs_le.mp hm.2
    have ht : project stadiumBody (m + pair 0 2) = pair (m 0) 1 := by
      apply (project_eq stadiumBody (mem _ (by simpa [rectangle, pair] using hm.1))).mpr
      intro y hy
      have hh := (abs_le.mp (stadium_box hy).2).2
      rw [dot2]
      simp only [pair, Matrix.cons_val_zero, Matrix.cons_val_one,
        PiLp.add_apply, PiLp.sub_apply, add_zero, sub_self, zero_mul, zero_add]
      exact mul_nonpos_of_nonneg_of_nonpos (by linarith) (by linarith)
    rw [ht]
    have hp : pair 2 0 ∈ stadium := by
      refine ⟨1, by norm_num, ?_⟩
      rw [mem_closedBall, dist_eq_norm]
      apply le_of_sq_le_sq _ (by norm_num)
      rw [coords]
      norm_num [pair]
    apply (project_eq stadiumBody hp).mpr
    intro y hy
    have hh := (abs_le.mp (stadium_box hy).1).2
    rw [dot2]
    norm_num [pair]
    exact mul_nonpos_of_nonneg_of_nonpos (by linarith) (by linarith)
  intro d
  obtain ⟨m, hm, n, hn, hne⟩ := stadium_two_survive d 0
  exact ⟨m, hm, n, hn, fun h => hne (by rw [h])⟩

end

end QICNLeanV2.ConvexWipingOutGeometry
