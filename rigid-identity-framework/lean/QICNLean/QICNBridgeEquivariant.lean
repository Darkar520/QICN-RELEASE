import Mathlib.Topology.MetricSpace.Basic
import Mathlib.Topology.Algebra.InfiniteSum.Real
import Mathlib.Data.Finset.Sort
import Mathlib.Analysis.SpecialFunctions.Trigonometric.Basic
import Mathlib.Analysis.SpecialFunctions.Trigonometric.Bounds
import Mathlib.Analysis.Normed.Operator.Basic
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.NormNum
import Mathlib.Tactic.Ring
import Mathlib.Tactic.Positivity
import Mathlib.Tactic.FieldSimp

/-!
Copyright (c) 2026 QICN-FRAMEWORK. All rights reserved.

# Control-Conditioned Equivariant Self-Model Contract (Bridge Σ1_eq)

Mechanizes the Bridge chapter Section "Control-Conditioned Equivariance":
- `bridge:theorem:thm-sigma-equivariant-tracking`
- `bridge:theorem:thm-sigma-equivariant-tower-realization`
- `bridge:proposition:prop-sigma-equivariant-memory-control`

Design improvements over baseline:
- `sigma_equivariant_tracking` works on arbitrary metric spaces without requiring
  compactness for the tracking inequality and yields the exact geometric error sum
  `L^n e₀ + ε_eq (1 - L^n) / (1 - L)` and state reconstruction bound `ε_Σ + L_ρ e_n`.
- The circle covering obstruction `circle_covering_floor` uses an elementary sorted-gap
  pigeonhole proof on `ℝ / ℤ`, requiring no measurability or continuity hypotheses on
  the encoder/decoder and holding for every finite `k ≥ 1`.
-/

namespace QICNLean.BridgeEquivariant

open Set Filter

noncomputable section

/-! ## Section 1: Abstract Control-Conditioned Model and Tracking Bound -/

/-- Control-conditioned equivariance contract `Σ1_eq(ε_Σ, ε_eq, L)` on metric spaces `X, M`. -/
structure ControlConditionedModel (X M P C : Type*) [MetricSpace X] [MetricSpace M] where
  Φ : C → X → X
  pX : X → P
  barΦ : C → P → P
  hBranchX : ∀ c x, pX (Φ c x) = barΦ c (pX x)
  pM : M → P
  enc : X → M
  ρ : M → X
  Ψ : C → M → M
  hBranchEnc : ∀ x, pM (enc x) = pX x
  hBranchρ : ∀ m, pX (ρ m) = pM m
  hBranchΨ : ∀ c m, pM (Ψ c m) = barΦ c (pM m)
  epsRec : ℝ
  epsEq : ℝ
  L : ℝ
  Lρ : ℝ
  hEpsRec : 0 ≤ epsRec
  hEpsEq : 0 ≤ epsEq
  hL0 : 0 ≤ L
  hL1 : L < 1
  hLρ : 0 ≤ Lρ
  hRecon : ∀ x, dist (ρ (enc x)) x ≤ epsRec
  hEquiv : ∀ c x, dist (enc (Φ c x)) (Ψ c (enc x)) ≤ epsEq
  hLipρ : ∀ m m', dist (ρ m) (ρ m') ≤ Lρ * dist m m'
  hBranchLip : ∀ c m m', pM m = pM m' → dist (Ψ c m) (Ψ c m') ≤ L * dist m m'

/-- Iterating a command schedule `sched : ℕ → C` on states. -/
def iterSchedule {S C : Type*} (step : C → S → S) (sched : ℕ → C) (s₀ : S) : ℕ → S
  | 0 => s₀
  | n + 1 => step (sched n) (iterSchedule step sched s₀ n)

/-- Branch alignment is preserved along every finite command schedule. -/
theorem branch_preserved {X M P C : Type*} [MetricSpace X] [MetricSpace M]
    (mdl : ControlConditionedModel X M P C) (sched : ℕ → C) (x₀ : X) (m₀ : M)
    (h0 : mdl.pM m₀ = mdl.pM (mdl.enc x₀)) (n : ℕ) :
    mdl.pM (iterSchedule mdl.Ψ sched m₀ n) =
      mdl.pM (mdl.enc (iterSchedule mdl.Φ sched x₀ n)) := by
  induction n with
  | zero => exact h0
  | succ k ih =>
    simp only [iterSchedule, mdl.hBranchΨ, mdl.hBranchEnc, mdl.hBranchX]
    rw [ih, mdl.hBranchEnc]

/-- One-step tracking contraction recursion `e_{k+1} ≤ L e_k + ε_eq`. -/
theorem tracking_one_step {X M P C : Type*} [MetricSpace X] [MetricSpace M]
    (mdl : ControlConditionedModel X M P C) (sched : ℕ → C) (x₀ : X) (m₀ : M)
    (h0 : mdl.pM m₀ = mdl.pM (mdl.enc x₀)) (k : ℕ) :
    dist (iterSchedule mdl.Ψ sched m₀ (k + 1)) (mdl.enc (iterSchedule mdl.Φ sched x₀ (k + 1))) ≤
      mdl.L * dist (iterSchedule mdl.Ψ sched m₀ k) (mdl.enc (iterSchedule mdl.Φ sched x₀ k)) +
        mdl.epsEq := by
  let xk := iterSchedule mdl.Φ sched x₀ k
  let mk := iterSchedule mdl.Ψ sched m₀ k
  have hbr : mdl.pM mk = mdl.pM (mdl.enc xk) := branch_preserved mdl sched x₀ m₀ h0 k
  calc
    dist (mdl.Ψ (sched k) mk) (mdl.enc (mdl.Φ (sched k) xk))
        ≤ dist (mdl.Ψ (sched k) mk) (mdl.Ψ (sched k) (mdl.enc xk)) +
            dist (mdl.Ψ (sched k) (mdl.enc xk)) (mdl.enc (mdl.Φ (sched k) xk)) :=
          dist_triangle _ _ _
    _ ≤ mdl.L * dist mk (mdl.enc xk) + mdl.epsEq := by
          apply add_le_add (mdl.hBranchLip (sched k) mk (mdl.enc xk) hbr)
          rw [dist_comm]
          exact mdl.hEquiv (sched k) xk

/-- `bridge:theorem:thm-sigma-equivariant-tracking` (complete theorem):
under `Σ1_eq(ε_Σ, ε_eq, L)`, for every initial pair `(x₀, m₀)` on the same branch,
every command schedule `sched`, and every horizon `n : ℕ`:
  `e_n ≤ L^n e₀ + ε_eq (1 - L^n) / (1 - L)`
and
  `d_X(ρ m_n, x_n) ≤ ε_Σ + L_ρ e_n`. -/
theorem sigma_equivariant_tracking {X M P C : Type*} [MetricSpace X] [MetricSpace M]
    (mdl : ControlConditionedModel X M P C) (sched : ℕ → C) (x₀ : X) (m₀ : M)
    (h0 : mdl.pM m₀ = mdl.pM (mdl.enc x₀)) (n : ℕ) :
    let xn := iterSchedule mdl.Φ sched x₀ n
    let mn := iterSchedule mdl.Ψ sched m₀ n
    dist mn (mdl.enc xn) ≤
        mdl.L ^ n * dist m₀ (mdl.enc x₀) + mdl.epsEq * ((1 - mdl.L ^ n) / (1 - mdl.L)) ∧
      dist (mdl.ρ mn) xn ≤ mdl.epsRec + mdl.Lρ * dist mn (mdl.enc xn) := by
  have h1L : 0 < 1 - mdl.L := sub_pos.mpr mdl.hL1
  have htrack : ∀ k : ℕ,
      dist (iterSchedule mdl.Ψ sched m₀ k) (mdl.enc (iterSchedule mdl.Φ sched x₀ k)) ≤
        mdl.L ^ k * dist m₀ (mdl.enc x₀) + mdl.epsEq * ((1 - mdl.L ^ k) / (1 - mdl.L)) := by
    intro k
    induction k with
    | zero => simp [iterSchedule]
    | succ m ih =>
      have hstep := tracking_one_step mdl sched x₀ m₀ h0 m
      have hmul := mul_le_mul_of_nonneg_left ih mdl.hL0
      have hident :
          mdl.L * (mdl.L ^ m * dist m₀ (mdl.enc x₀) +
              mdl.epsEq * ((1 - mdl.L ^ m) / (1 - mdl.L))) + mdl.epsEq =
            mdl.L ^ (m + 1) * dist m₀ (mdl.enc x₀) +
              mdl.epsEq * ((1 - mdl.L ^ (m + 1)) / (1 - mdl.L)) := by
        have hne : (1 - mdl.L) ≠ 0 := h1L.ne'
        field_simp [hne]
        ring
      linarith
  have hrecon :
      dist (mdl.ρ (iterSchedule mdl.Ψ sched m₀ n)) (iterSchedule mdl.Φ sched x₀ n) ≤
        mdl.epsRec + mdl.Lρ * dist (iterSchedule mdl.Ψ sched m₀ n)
          (mdl.enc (iterSchedule mdl.Φ sched x₀ n)) := by
    calc
      dist (mdl.ρ (iterSchedule mdl.Ψ sched m₀ n)) (iterSchedule mdl.Φ sched x₀ n)
          ≤ dist (mdl.ρ (iterSchedule mdl.Ψ sched m₀ n))
              (mdl.ρ (mdl.enc (iterSchedule mdl.Φ sched x₀ n))) +
            dist (mdl.ρ (mdl.enc (iterSchedule mdl.Φ sched x₀ n)))
              (iterSchedule mdl.Φ sched x₀ n) := dist_triangle _ _ _
      _ ≤ mdl.Lρ * dist (iterSchedule mdl.Ψ sched m₀ n)
              (mdl.enc (iterSchedule mdl.Φ sched x₀ n)) + mdl.epsRec :=
            add_le_add (mdl.hLipρ _ _) (mdl.hRecon _)
      _ = mdl.epsRec + mdl.Lρ * dist (iterSchedule mdl.Ψ sched m₀ n)
              (mdl.enc (iterSchedule mdl.Φ sched x₀ n)) := add_comm _ _
  exact ⟨htrack n, hrecon⟩

/-- Exact equivariance specialization (`ε_eq = 0`). -/
theorem sigma_equivariant_tracking_exact {X M P C : Type*} [MetricSpace X] [MetricSpace M]
    (mdl : ControlConditionedModel X M P C) (hExact : mdl.epsEq = 0)
    (sched : ℕ → C) (x₀ : X) (m₀ : M)
    (h0 : mdl.pM m₀ = mdl.pM (mdl.enc x₀)) (n : ℕ) :
    dist (iterSchedule mdl.Ψ sched m₀ n) (mdl.enc (iterSchedule mdl.Φ sched x₀ n)) ≤
      mdl.L ^ n * dist m₀ (mdl.enc x₀) := by
  have h := (sigma_equivariant_tracking mdl sched x₀ m₀ h0 n).1
  simpa [hExact] using h

/-! ## Section 2: Circle Distance mod 1 and Finite-Memory Covering Obstruction -/

/-- Fractional part in `[0, 1)`. -/
def frac (x : ℝ) : ℝ := x - (Int.floor x : ℝ)

theorem frac_nonneg (x : ℝ) : 0 ≤ frac x :=
  sub_nonneg.mpr (Int.floor_le x)

theorem frac_lt_one (x : ℝ) : frac x < 1 := by
  unfold frac
  linarith [Int.lt_floor_add_one x]

theorem frac_eq_self {x : ℝ} (h0 : 0 ≤ x) (h1 : x < 1) : frac x = x := by
  have hf : Int.floor x = 0 := Int.floor_eq_zero_iff.mpr ⟨h0, h1⟩
  simp [frac, hf]

/-- Circle distance `d_T(x, y) = min(frac(x - y), 1 - frac(x - y)) ∈ [0, 1/2]` on `ℝ / ℤ`. -/
def circleDist (x y : ℝ) : ℝ :=
  min (frac (x - y)) (1 - frac (x - y))

theorem circleDist_nonneg (x y : ℝ) : 0 ≤ circleDist x y := by
  unfold circleDist
  exact le_min (frac_nonneg _) (by linarith [frac_lt_one (x - y)])

theorem circleDist_le_half (x y : ℝ) : circleDist x y ≤ 1 / 2 := by
  unfold circleDist
  by_cases h : frac (x - y) ≤ 1 / 2
  · exact (min_le_left _ _).trans h
  · exact (min_le_right _ _).trans (by linarith)

theorem circleDist_le_abs (x y : ℝ) : circleDist x y ≤ |x - y| := by
  unfold circleDist frac
  set k : ℤ := Int.floor (x - y)
  have hk1 : (k : ℝ) ≤ x - y := Int.floor_le (x - y)
  have hk2 : x - y < (k : ℝ) + 1 := Int.lt_floor_add_one (x - y)
  by_cases hpos : 0 ≤ x - y
  · rw [abs_of_nonneg hpos]
    have hk0 : (0 : ℝ) ≤ k := by
      have : (0 : ℤ) ≤ k := Int.floor_nonneg.mpr hpos
      exact_mod_cast this
    exact (min_le_left _ _).trans (by linarith)
  · rw [abs_of_neg (lt_of_not_ge hpos)]
    have hk_le : (k : ℝ) ≤ -1 := by
      have : k ≤ -1 := by
        have hlt : k < 0 := Int.floor_lt.mpr (by simpa using lt_of_not_ge hpos)
        omega
      exact_mod_cast this
    exact (min_le_right _ _).trans (by linarith)

theorem circleDist_eq_abs_of_le_half {x y : ℝ} (h : |x - y| ≤ 1 / 2) :
    circleDist x y = |x - y| := by
  have h1 : -(1 / 2 : ℝ) ≤ x - y := (abs_le.mp h).1
  have h2 : x - y ≤ 1 / 2 := (abs_le.mp h).2
  unfold circleDist
  by_cases hpos : 0 ≤ x - y
  · have hf : frac (x - y) = x - y := frac_eq_self hpos (by linarith)
    rw [hf, abs_of_nonneg hpos]
    exact min_eq_left (by linarith)
  · have hneg : x - y < 0 := lt_of_not_ge hpos
    have hfl : Int.floor (x - y) = -1 := by
      rw [Int.floor_eq_iff]
      norm_num
      constructor <;> linarith
    have hf : frac (x - y) = (x - y) + 1 := by
      unfold frac
      rw [hfl]
      push_cast
      ring
    rw [hf, abs_of_neg hneg]
    have hsub : 1 - (x - y + 1) = -(x - y) := by ring
    rw [hsub]
    exact min_eq_right (by linarith)

theorem circleDist_symm (x y : ℝ) : circleDist x y = circleDist y x := by
  unfold circleDist
  by_cases hint : ∃ k : ℤ, x - y = k
  · rcases hint with ⟨k, hk⟩
    have h1 : frac (x - y) = 0 := by simp [frac, hk]
    have h2 : frac (y - x) = 0 := by
      have hyx : y - x = ((-k : ℤ) : ℝ) := by push_cast; linarith
      simp [frac, hyx]
    rw [h1, h2]
  · have hnot : ∀ k : ℤ, x - y ≠ k := fun k hk => hint ⟨k, hk⟩
    have hfl : Int.floor (y - x) = -Int.floor (x - y) - 1 := by
      rw [Int.floor_eq_iff]
      have h1 : (Int.floor (x - y) : ℝ) < x - y :=
        lt_of_le_of_ne (Int.floor_le _) (Ne.symm (hnot _))
      have h2 : x - y < (Int.floor (x - y) : ℝ) + 1 := Int.lt_floor_add_one _
      push_cast
      constructor <;> linarith
    have hsum : frac (y - x) = 1 - frac (x - y) := by
      unfold frac
      rw [hfl]
      push_cast
      ring
    rw [hsum, sub_sub_cancel, min_comm]

theorem circleDist_triangle (x y z : ℝ) : circleDist x z ≤ circleDist x y + circleDist y z := by
  have hex : ∀ a b : ℝ, ∃ k : ℤ, circleDist a b = |a - b - k| := by
    intro a b
    unfold circleDist
    by_cases h : frac (a - b) ≤ 1 - frac (a - b)
    · refine ⟨Int.floor (a - b), ?_⟩
      rw [min_eq_left h]
      exact (abs_of_nonneg (frac_nonneg (a - b))).symm
    · refine ⟨Int.floor (a - b) + 1, ?_⟩
      rw [min_eq_right (le_of_not_ge h)]
      have hneg : a - b - ((Int.floor (a - b) + 1 : ℤ) : ℝ) ≤ 0 := by
        push_cast
        linarith [Int.lt_floor_add_one (a - b)]
      rw [abs_of_nonpos hneg]
      unfold frac
      push_cast
      ring
  obtain ⟨k₁, hk₁⟩ := hex x y
  obtain ⟨k₂, hk₂⟩ := hex y z
  have hle : circleDist x z ≤ |x - z - ((k₁ + k₂ : ℤ) : ℝ)| := by
    have hcd : circleDist x z = circleDist (x - ((k₁ + k₂ : ℤ) : ℝ)) z := by
      unfold circleDist frac
      have hsub : x - ((k₁ + k₂ : ℤ) : ℝ) - z = (x - z) - ((k₁ + k₂ : ℤ) : ℝ) := by ring
      rw [hsub, Int.floor_sub_intCast]
      push_cast
      ring_nf
    rw [hcd]
    simpa [sub_right_comm] using circleDist_le_abs (x - ((k₁ + k₂ : ℤ) : ℝ)) z
  have htri : |x - z - ((k₁ + k₂ : ℤ) : ℝ)| ≤ |x - y - (k₁ : ℝ)| + |y - z - (k₂ : ℝ)| := by
    have heq : x - z - ((k₁ + k₂ : ℤ) : ℝ) = (x - y - (k₁ : ℝ)) + (y - z - (k₂ : ℝ)) := by
      push_cast; ring
    rw [heq]
    exact abs_add_le _ _
  linarith

theorem circleDist_ge_of_gap {a b t : ℝ} (ha0 : 0 ≤ a) (hb1 : b < 1) (hab : a ≤ b)
    (ht : t = (a + b) / 2) {c : ℝ} (hc0 : 0 ≤ c) (hc1 : c < 1)
    (houtside : c ≤ a ∨ b ≤ c) :
    (b - a) / 2 ≤ circleDist t c := by
  unfold circleDist
  by_cases htc : c ≤ t
  · have h0 : 0 ≤ t - c := sub_nonneg.mpr htc
    have h1 : t - c < 1 := by linarith
    rw [frac_eq_self h0 h1]
    apply le_min
    · rcases houtside with hca | hbc <;> linarith
    · linarith
  · have hneg : t - c < 0 := sub_neg.mpr (lt_of_not_ge htc)
    have hgt : -1 < t - c := by linarith
    have hfl : Int.floor (t - c) = -1 := by
      rw [Int.floor_eq_iff]
      norm_num
      constructor <;> linarith
    have hf : frac (t - c) = (t - c) + 1 := by
      unfold frac; rw [hfl]; push_cast; ring
    rw [hf]
    apply le_min
    · linarith
    · rcases houtside with hca | hbc <;> linarith

/-- Elementary sorted-gap pigeonhole lemma on `[0, 1)`:
any nonempty finite set `S` of size `m ≥ 1` leaves a point `θ* ∈ [0, 1)` at circle
distance at least `1 / (2 m)` from every point of `S`. -/
theorem circle_covering_floor_finset (S : Finset ℝ) (hSne : S.Nonempty) :
    ∃ θ : ℝ, 0 ≤ θ ∧ θ < 1 ∧ ∀ c ∈ S, 1 / (2 * (S.card : ℝ)) ≤ circleDist θ c := by
  -- Map S into [0, 1) via frac and sort
  let T : Finset ℝ := S.image frac
  have hTne : T.Nonempty := hSne.image frac
  have hTcard_le : T.card ≤ S.card := Finset.card_image_le
  have hTcard_pos : 0 < T.card := Finset.Nonempty.card_pos hTne
  let L : List ℝ := T.sort (· ≤ ·)
  have hLlen : L.length = T.card := Finset.length_sort (· ≤ ·)
  have hLsorted : L.Pairwise (· ≤ ·) := Finset.pairwise_sort T (· ≤ ·)
  let m : ℕ := T.card
  let pts : Fin m → ℝ := fun i => L[i.val]'(by omega)
  have hpts_mem : ∀ i : Fin m, pts i ∈ T := by
    intro i
    have hm : L[i.val]'(by omega) ∈ L := List.getElem_mem _
    exact (Finset.mem_sort (· ≤ ·)).mp hm
  have hpts_bounds : ∀ i : Fin m, 0 ≤ pts i ∧ pts i < 1 := by
    intro i
    rcases Finset.mem_image.mp (hpts_mem i) with ⟨s, _, hs⟩
    rw [← hs]
    exact ⟨frac_nonneg s, frac_lt_one s⟩
  have hpts_mono : Monotone pts := by
    intro i j hij
    rcases eq_or_lt_of_le hij with rfl | hlt
    · exact le_rfl
    · exact List.pairwise_iff_getElem.mp hLsorted i.val j.val (by omega) (by omega) hlt
  -- Define the m cyclic gaps g_i summing to 1
  let gap : Fin m → ℝ := fun i =>
    if h : i.val + 1 < m then pts ⟨i.val + 1, h⟩ - pts i
    else 1 + pts ⟨0, hTcard_pos⟩ - pts i
  have hgap_sum : ∑ i : Fin m, gap i = 1 := by
    have htel : ∀ k : ℕ, (hk : k ≤ m) →
        ∑ i ∈ Finset.univ.filter (fun j : Fin m => j.val < k),
          (if h : i.val + 1 < m then pts ⟨i.val + 1, h⟩ - pts i
           else 1 + pts ⟨0, hTcard_pos⟩ - pts i) =
        if hk0 : k = 0 then 0
        else if hkm : k < m then pts ⟨k, hkm⟩ - pts ⟨0, hTcard_pos⟩
        else 1 := by
      intro k
      induction k with
      | zero =>
        intro _
        simp
      | succ n ih =>
        intro hnm
        have hn_lt : n < m := by omega
        let idx : Fin m := ⟨n, hn_lt⟩
        have hfilt :
            Finset.univ.filter (fun j : Fin m => j.val < n + 1) =
              insert idx (Finset.univ.filter (fun j : Fin m => j.val < n)) := by
          ext j
          simp only [Finset.mem_filter, Finset.mem_univ, true_and, Finset.mem_insert,
            Fin.ext_iff, idx]
          omega
        have hnotmem : idx ∉ Finset.univ.filter (fun j : Fin m => j.val < n) := by
          simp [idx]
        rw [hfilt, Finset.sum_insert hnotmem, ih (by omega)]
        by_cases hn0 : n = 0
        · subst hn0
          by_cases hm1 : 1 < m
          · simp [idx, hm1]
          · simp [idx, hm1]
        · have hnm_lt : n < m := hn_lt
          simp only [hn0, ↓reduceDIte, hnm_lt, Nat.succ_ne_zero]
          by_cases hsucc : n + 1 < m
          · simp only [idx, hsucc, ↓reduceDIte]
            ring
          · simp only [idx, hsucc, ↓reduceDIte]
            ring
    have hfull := htel m le_rfl
    have huniv : Finset.univ.filter (fun j : Fin m => j.val < m) = Finset.univ := by
      ext j; simp
    rw [huniv] at hfull
    have hm0 : m ≠ 0 := hTcard_pos.ne'
    simpa [gap, hm0] using hfull
  -- Pigeonhole: at least one gap is ≥ 1 / m
  have hex_gap : ∃ i : Fin m, 1 / (m : ℝ) ≤ gap i := by
    by_contra h
    push Not at h
    have hsum_lt : ∑ i : Fin m, gap i < ∑ _i : Fin m, (1 / (m : ℝ)) :=
      Finset.sum_lt_sum_of_nonempty
        ⟨⟨0, hTcard_pos⟩, Finset.mem_univ _⟩ (fun i _ => h i)
    have hrhs : ∑ _i : Fin m, (1 / (m : ℝ)) = 1 := by
      simp only [Finset.sum_const, Finset.card_univ, Fintype.card_fin, nsmul_eq_mul]
      have hm_ne : (m : ℝ) ≠ 0 := Nat.cast_ne_zero.mpr hTcard_pos.ne'
      field_simp [hm_ne]
    linarith [hgap_sum, hsum_lt, hrhs]
  rcases hex_gap with ⟨i, hgi⟩
  have h1S_le : 1 / (2 * (S.card : ℝ)) ≤ gap i / 2 := by
    have hm_le_S : (m : ℝ) ≤ (S.card : ℝ) := by exact_mod_cast hTcard_le
    have hm_pos : (0 : ℝ) < m := Nat.cast_pos.mpr hTcard_pos
    have hS_pos : (0 : ℝ) < S.card := lt_of_lt_of_le hm_pos hm_le_S
    have hinv : 1 / (S.card : ℝ) ≤ 1 / (m : ℝ) := one_div_le_one_div_of_le hm_pos hm_le_S
    linarith [show 1 / (2 * (S.card : ℝ)) = (1 / (S.card : ℝ)) / 2 by ring]
  -- Helper: circleDist invariant under replacing c by frac c
  have hcd_frac : ∀ a c : ℝ, circleDist a c = circleDist a (frac c) := by
    intro a c
    unfold circleDist frac
    have hsub : a - (c - (Int.floor c : ℝ)) = (a - c) + (Int.floor c : ℝ) := by ring
    rw [hsub, Int.floor_add_intCast]
    push_cast
    ring_nf
  -- Case split: interior gap vs wrap-around gap
  by_cases hi : i.val + 1 < m
  · let a := pts i
    let b := pts ⟨i.val + 1, hi⟩
    let θ := (a + b) / 2
    have hab : a ≤ b := hpts_mono (Fin.mk_le_mk.mpr (Nat.le_succ i.val))
    have hgap_eq : gap i = b - a := by simp [gap, hi, a, b]
    have ha0 : 0 ≤ a := (hpts_bounds i).1
    have hb1 : b < 1 := (hpts_bounds ⟨i.val + 1, hi⟩).2
    refine ⟨θ, by dsimp [θ]; linarith, by dsimp [θ]; linarith, ?_⟩
    intro c hcS
    rw [hcd_frac θ c]
    have hfcT : frac c ∈ T := Finset.mem_image_of_mem frac hcS
    have hfcL : frac c ∈ L := (Finset.mem_sort (· ≤ ·)).mpr hfcT
    obtain ⟨j, hj_lt, hj_eq⟩ := List.mem_iff_getElem.mp hfcL
    have hj_pts : pts ⟨j, by omega⟩ = frac c := hj_eq
    have houtside : frac c ≤ a ∨ b ≤ frac c := by
      rw [← hj_pts]
      by_cases hji : j ≤ i.val
      · left; exact hpts_mono (Fin.mk_le_mk.mpr hji)
      · right; exact hpts_mono (Fin.mk_le_mk.mpr (by omega))
    have hdist := circleDist_ge_of_gap ha0 hb1 hab rfl (frac_nonneg c) (frac_lt_one c) houtside
    rw [hgap_eq] at h1S_le
    linarith
  · -- Wrap-around gap from pts i to 1 + pts 0
    have hi_last : i.val + 1 = m := by omega
    let a := pts i
    let b0 := pts ⟨0, hTcard_pos⟩
    have hgap_eq : gap i = 1 + b0 - a := by simp [gap, hi, a, b0]
    let θraw := (a + (1 + b0)) / 2
    let θ := frac θraw
    have ha0 : 0 ≤ a := (hpts_bounds i).1
    have ha1 : a < 1 := (hpts_bounds i).2
    have hb00 : 0 ≤ b0 := (hpts_bounds ⟨0, hTcard_pos⟩).1
    have hb01 : b0 < 1 := (hpts_bounds ⟨0, hTcard_pos⟩).2
    have hb0_le_a : b0 ≤ a := hpts_mono (Fin.mk_le_mk.mpr (Nat.zero_le _))
    refine ⟨θ, frac_nonneg _, frac_lt_one _, ?_⟩
    intro c hcS
    rw [hcd_frac θ c]
    have hfcT : frac c ∈ T := Finset.mem_image_of_mem frac hcS
    have hfcL : frac c ∈ L := (Finset.mem_sort (· ≤ ·)).mpr hfcT
    obtain ⟨j, hj_lt, hj_eq⟩ := List.mem_iff_getElem.mp hfcL
    have hj_pts : pts ⟨j, by omega⟩ = frac c := hj_eq
    have h_in_range : b0 ≤ frac c ∧ frac c ≤ a := by
      rw [← hj_pts]
      exact ⟨hpts_mono (Fin.mk_le_mk.mpr (Nat.zero_le _)),
        hpts_mono (Fin.mk_le_mk.mpr (by omega))⟩
    -- Note circleDist (frac θraw) (frac c) = circleDist θraw (frac c)
    have hcd_raw : circleDist θ (frac c) = circleDist θraw (frac c) := by
      rw [circleDist_symm, circleDist_symm θraw]
      exact (hcd_frac (frac c) θraw).symm
    rw [hcd_raw]
    -- Check θraw - frac c ∈ [(1 + b0 - a)/2, 1 - (1 + b0 - a)/2] or shifted by 1
    have hdiff_lo : (1 + b0 - a) / 2 ≤ θraw - frac c := by dsimp [θraw]; linarith [h_in_range.2]
    have hdiff_hi : θraw - frac c ≤ 1 - (1 + b0 - a) / 2 := by dsimp [θraw]; linarith [h_in_range.1]
    have hnonneg_d : 0 ≤ θraw - frac c := by linarith [h_in_range.2]
    have hlt1_d : θraw - frac c < 1 := by
      have hg_pos : 0 < 1 + b0 - a := by linarith
      linarith
    have hcd_val : circleDist θraw (frac c) = min (θraw - frac c) (1 - (θraw - frac c)) := by
      unfold circleDist
      rw [frac_eq_self hnonneg_d hlt1_d]
    rw [hcd_val]
    have hge : (1 + b0 - a) / 2 ≤ min (θraw - frac c) (1 - (θraw - frac c)) :=
      le_min hdiff_lo (by linarith)
    rw [hgap_eq] at h1S_le
    linarith

/-- `prop:sigma-equivariant-memory-control` (Part 1: finite-memory circle covering floor):
Any model with at most `k ≥ 1` internal states on a support containing a full phase circle
in any metric dominating `circleDist` has reconstruction error `ε_Σ ≥ 1 / (2 k)`. -/
theorem finite_memory_circle_obstruction {M : Type*} [Fintype M] [Nonempty M]
    (k : ℕ) (hk : Fintype.card M ≤ k) (_hk_pos : 1 ≤ k)
    (encode : ℝ → M) (reconstructPhase : M → ℝ) (epsRec : ℝ)
    (hBound : ∀ θ : ℝ, 0 ≤ θ → θ < 1 → circleDist (reconstructPhase (encode θ)) θ ≤ epsRec) :
    1 / (2 * (k : ℝ)) ≤ epsRec := by
  let S : Finset ℝ := Finset.univ.image reconstructPhase
  have hSne : S.Nonempty := Finset.univ_nonempty.image reconstructPhase
  have hScard_le : S.card ≤ k :=
    (Finset.card_image_le).trans (by simpa [Finset.card_univ] using hk)
  obtain ⟨θ, hθ0, hθ1, hθ⟩ := circle_covering_floor_finset S hSne
  have hmem : reconstructPhase (encode θ) ∈ S := Finset.mem_image_of_mem _ (Finset.mem_univ _)
  have h1 : 1 / (2 * (S.card : ℝ)) ≤ circleDist θ (reconstructPhase (encode θ)) := hθ _ hmem
  rw [circleDist_symm] at h1
  have h2 := hBound θ hθ0 hθ1
  have hS_pos : (0 : ℝ) < S.card := Nat.cast_pos.mpr (Finset.Nonempty.card_pos hSne)
  have hS_le_k : (S.card : ℝ) ≤ (k : ℝ) := by exact_mod_cast hScard_le
  have hmon : 1 / (2 * (k : ℝ)) ≤ 1 / (2 * (S.card : ℝ)) :=
    one_div_le_one_div_of_le (by positivity) (by linarith)
  linarith

/-! ## Section 3: Writable Phase-Code-Memory Tower (`d ≥ 7`) and Cut Obstruction -/

/-- Reference alternating tape `b★ = (0, 1, 0, 1, ...)` (0-indexed: `n ↦ decide (n % 2 = 1)`). -/
def altTape (n : ℕ) : Bool := decide (n % 2 = 1)

/-- Native shift-complement `R`: `(Rb)_0 = false`, `(Rb)_{n+1} = !(b n)`. -/
def shiftComp (b : ℕ → Bool) : ℕ → Bool
  | 0 => false
  | n + 1 => !(b n)

/-- Optional single-bit write `E_w` at 0-indexed site `j ∈ {2,3,4,5,6}` (1-based `J = {3..7}`). -/
def applyWrite (w : Option (Fin 5 × Bool)) (b : ℕ → Bool) : ℕ → Bool :=
  match w with
  | none => b
  | some (j, v) => Function.update b (j.val + 2) v

/-- Prefix truncation `truncTape d b` retains bits `0..d-1` and fills `≥ d` with `altTape`. -/
def truncTape (d : ℕ) (b : ℕ → Bool) (n : ℕ) : Bool :=
  if n < d then b n else altTape n

/-- Scalar ternary code `c(b) = ∑_{n=0}^∞ (if b n then 2 else 0) * 3^{-(n+1)}`. -/
def ternaryCode (b : ℕ → Bool) : ℝ :=
  ∑' n : ℕ, (if b n then (2 : ℝ) else 0) * ((1 / 3 : ℝ) ^ (n + 1))

theorem ternaryTerm_summable (b : ℕ → Bool) :
    Summable (fun n : ℕ => (if b n then (2 : ℝ) else 0) * ((1 / 3 : ℝ) ^ (n + 1))) := by
  have hgeom : Summable (fun n : ℕ => (2 / 3 : ℝ) * ((1 / 3 : ℝ) ^ n)) :=
    (summable_geometric_of_lt_one (by norm_num) (by norm_num)).mul_left (2 / 3)
  refine Summable.of_nonneg_of_le (fun n => by split_ifs <;> positivity) (fun n => ?_) hgeom
  split_ifs
  · rw [pow_succ']; linarith
  · rw [zero_mul]; positivity

theorem ternaryTail_sum (d : ℕ) :
    (∑' n : ℕ, (2 : ℝ) * ((1 / 3 : ℝ) ^ (n + d + 1))) = (1 / 3 : ℝ) ^ d := by
  have hterm :
      (fun n : ℕ => (2 : ℝ) * ((1 / 3 : ℝ) ^ (n + d + 1))) =
      (fun n : ℕ => ((2 / 3 : ℝ) * ((1 / 3 : ℝ) ^ d)) * ((1 / 3 : ℝ) ^ n)) := by
    funext n
    rw [pow_add, pow_add, pow_one]
    ring
  rw [hterm, tsum_mul_left, tsum_geometric_of_lt_one (by norm_num) (by norm_num)]
  ring

/-- Truncating a tape after `d` bits changes its ternary code by at most `3^{-d}`. -/
theorem ternaryCode_trunc_diff (d : ℕ) (b : ℕ → Bool) :
    |ternaryCode (truncTape d b) - ternaryCode b| ≤ (1 / 3 : ℝ) ^ d := by
  unfold ternaryCode
  rw [← (ternaryTerm_summable (truncTape d b)).tsum_sub (ternaryTerm_summable b)]
  have hdiff_summable :
      Summable (fun n : ℕ =>
        (if truncTape d b n then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (n + 1) -
        (if b n then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (n + 1)) :=
    (ternaryTerm_summable _).sub (ternaryTerm_summable _)
  have habs_summable :
      Summable (fun n : ℕ =>
        |(if truncTape d b n then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (n + 1) -
          (if b n then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (n + 1)|) :=
    hdiff_summable.abs
  have hnorm_s :
      Summable (fun n : ℕ =>
        ‖(if truncTape d b n then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (n + 1) -
          (if b n then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (n + 1)‖) := by
    simpa only [Real.norm_eq_abs] using habs_summable
  have h1 : |∑' n : ℕ, ((if truncTape d b n then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (n + 1) -
      (if b n then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (n + 1))| ≤
      ∑' n : ℕ, |(if truncTape d b n then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (n + 1) -
        (if b n then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (n + 1)| := by
    simpa only [Real.norm_eq_abs] using norm_tsum_le_tsum_norm hnorm_s
  have hsplit := habs_summable.sum_add_tsum_nat_add d
  have hpref : ∑ n ∈ Finset.range d,
      |(if truncTape d b n then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (n + 1) -
        (if b n then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (n + 1)| = 0 := by
    refine Finset.sum_eq_zero fun n hn => ?_
    have hnd : n < d := Finset.mem_range.mp hn
    simp [truncTape, hnd]
  rw [hpref, zero_add] at hsplit
  have htail_le :
      (∑' n : ℕ,
        |(if truncTape d b (n + d) then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (n + d + 1) -
          (if b (n + d) then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (n + d + 1)|) ≤
      ∑' n : ℕ, (2 : ℝ) * (1 / 3 : ℝ) ^ (n + d + 1) := by
    have hdom : Summable (fun n : ℕ => (2 : ℝ) * (1 / 3 : ℝ) ^ (n + d + 1)) := by
      have : (fun n : ℕ => (2 : ℝ) * (1 / 3 : ℝ) ^ (n + d + 1)) =
          (fun n : ℕ => ((2 / 3 : ℝ) * (1 / 3 : ℝ) ^ d) * (1 / 3 : ℝ) ^ n) := by
        funext n; rw [pow_add, pow_add, pow_one]; ring
      rw [this]
      exact (summable_geometric_of_lt_one (by norm_num) (by norm_num)).mul_left _
    refine Summable.tsum_le_tsum (fun n => ?_)
      (habs_summable.comp_injective (add_left_injective d)) hdom
    split_ifs <;> simp <;> positivity
  linarith [h1, hsplit, htail_le, ternaryTail_sum d]

open Classical in
/-- First-disagreement ultrametric `d_B(b, b') = 3^{-(k+1)}` for least `k` with `b k ≠ b' k`. -/
def tapeDist (b b' : ℕ → Bool) : ℝ :=
  if h : ∃ n : ℕ, b n ≠ b' n then (1 / 3 : ℝ) ^ (Nat.find h + 1) else 0

theorem tapeDist_nonneg (b b' : ℕ → Bool) : 0 ≤ tapeDist b b' := by
  classical
  unfold tapeDist
  split_ifs <;> positivity

theorem tapeDist_self (b : ℕ → Bool) : tapeDist b b = 0 := by
  classical
  simp [tapeDist]

theorem tapeDist_symm (b b' : ℕ → Bool) : tapeDist b b' = tapeDist b' b := by
  classical
  unfold tapeDist
  by_cases h : ∃ n : ℕ, b n ≠ b' n
  · have h' : ∃ n : ℕ, b' n ≠ b n := by rcases h with ⟨n, hn⟩; exact ⟨n, hn.symm⟩
    rw [dif_pos h, dif_pos h']
    congr 2
    exact le_antisymm (Nat.find_min' h (Nat.find_spec h').symm)
      (Nat.find_min' h' (Nat.find_spec h).symm)
  · have h' : ¬ ∃ n : ℕ, b' n ≠ b n := fun ⟨n, hn⟩ => h ⟨n, hn.symm⟩
    rw [dif_neg h, dif_neg h']

theorem tapeDist_eq_zero_iff (b b' : ℕ → Bool) : tapeDist b b' = 0 ↔ b = b' := by
  classical
  unfold tapeDist
  constructor
  · intro h0
    by_cases h : ∃ n : ℕ, b n ≠ b' n
    · rw [dif_pos h] at h0
      have hpos : (0 : ℝ) < (1 / 3 : ℝ) ^ (Nat.find h + 1) := by positivity
      linarith
    · funext n
      by_contra hne
      exact h ⟨n, hne⟩
  · rintro rfl
    simp

theorem tapeDist_ultrametric (a b c : ℕ → Bool) :
    tapeDist a c ≤ max (tapeDist a b) (tapeDist b c) := by
  classical
  by_cases hac : a = c
  · subst hac; rw [tapeDist_self]; exact le_max_of_le_left (tapeDist_nonneg _ _)
  · have hex : ∃ n : ℕ, a n ≠ c n := by
      by_contra h; apply hac; funext n; by_contra hne; exact h ⟨n, hne⟩
    let k := Nat.find hex
    have hk : a k ≠ c k := Nat.find_spec hex
    have hmin : ∀ m < k, a m = c m := fun m hm => by
      by_contra hne; exact Nat.find_min hex hm hne
    have hdisj : a k ≠ b k ∨ b k ≠ c k := by
      by_contra h
      push Not at h
      exact hk (h.1.trans h.2)
    rcases hdisj with hab | hbc
    · apply le_max_of_le_left
      have hexab : ∃ n, a n ≠ b n := ⟨k, hab⟩
      have hle : Nat.find hexab ≤ k := Nat.find_min' hexab hab
      simp only [tapeDist, dif_pos hex, dif_pos hexab]
      exact pow_le_pow_of_le_one (by norm_num) (by norm_num) (Nat.add_le_add_right hle 1)
    · apply le_max_of_le_right
      have hexbc : ∃ n, b n ≠ c n := ⟨k, hbc⟩
      have hle : Nat.find hexbc ≤ k := Nat.find_min' hexbc hbc
      simp only [tapeDist, dif_pos hex, dif_pos hexbc]
      exact pow_le_pow_of_le_one (by norm_num) (by norm_num) (Nat.add_le_add_right hle 1)

/-- Bilipschitz equivalence between `tapeDist` and the scalar ternary code:
`d_B(b, b') ≤ |c(b) - c(b')| ≤ 3 * d_B(b, b')`. -/
theorem ternaryCode_bilipschitz (b b' : ℕ → Bool) :
    tapeDist b b' ≤ |ternaryCode b - ternaryCode b'| ∧
      |ternaryCode b - ternaryCode b'| ≤ 3 * tapeDist b b' := by
  classical
  by_cases h : ∃ n : ℕ, b n ≠ b' n
  · set k := Nat.find h
    have hk_ne : b k ≠ b' k := Nat.find_spec h
    have hk_min : ∀ m < k, b m = b' m := fun m hm => by
      by_contra hne; exact Nat.find_min h hm hne
    have hdiff_sum :
        Summable (fun n : ℕ =>
          (if b n then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (n + 1) -
          (if b' n then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (n + 1)) :=
      (ternaryTerm_summable b).sub (ternaryTerm_summable b')
    have hcode_sub :
        ternaryCode b - ternaryCode b' =
          ((if b k then (2 : ℝ) else 0) - (if b' k then (2 : ℝ) else 0)) * (1 / 3 : ℝ) ^ (k + 1) +
          ∑' n : ℕ, ((if b (n + (k + 1)) then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (n + (k + 1) + 1) -
            (if b' (n + (k + 1)) then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (n + (k + 1) + 1)) := by
      unfold ternaryCode
      rw [← (ternaryTerm_summable b).tsum_sub (ternaryTerm_summable b')]
      rw [← hdiff_sum.sum_add_tsum_nat_add (k + 1), Finset.sum_range_succ]
      have hpref : ∑ m ∈ Finset.range k,
          ((if b m then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (m + 1) -
            (if b' m then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (m + 1)) = 0 := by
        refine Finset.sum_eq_zero fun m hm => ?_
        rw [hk_min m (Finset.mem_range.mp hm), sub_self]
      rw [hpref, zero_add]
      congr 1
      ring
    set lead := ((if b k then (2 : ℝ) else 0) - (if b' k then (2 : ℝ) else 0)) *
      (1 / 3 : ℝ) ^ (k + 1)
    set tail := ∑' n : ℕ, ((if b (n + (k + 1)) then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (n + (k + 1) + 1) -
      (if b' (n + (k + 1)) then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (n + (k + 1) + 1))
    have hlead_abs : |lead| = 2 * (1 / 3 : ℝ) ^ (k + 1) := by
      dsimp [lead]
      cases hb : b k <;> cases hb' : b' k
      · exact absurd (hb.trans hb'.symm) hk_ne
      · simp
      · simp [abs_mul]
      · exact absurd (hb.trans hb'.symm) hk_ne
    have htail_abs : |tail| ≤ (1 / 3 : ℝ) ^ (k + 1) := by
      have habs_s : Summable (fun n : ℕ =>
          |(if b (n + (k + 1)) then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (n + (k + 1) + 1) -
            (if b' (n + (k + 1)) then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (n + (k + 1) + 1)|) :=
        (hdiff_sum.comp_injective (add_left_injective (k + 1))).abs
      have hnorm_s : Summable (fun n : ℕ =>
          ‖(if b (n + (k + 1)) then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (n + (k + 1) + 1) -
            (if b' (n + (k + 1)) then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (n + (k + 1) + 1)‖) := by
        simpa only [Real.norm_eq_abs] using habs_s
      have h1 : |tail| ≤ ∑' n : ℕ,
          |(if b (n + (k + 1)) then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (n + (k + 1) + 1) -
            (if b' (n + (k + 1)) then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (n + (k + 1) + 1)| := by
        simpa only [Real.norm_eq_abs] using norm_tsum_le_tsum_norm hnorm_s
      have hdom : Summable (fun n : ℕ => (2 : ℝ) * (1 / 3 : ℝ) ^ (n + (k + 1) + 1)) := by
        have : (fun n : ℕ => (2 : ℝ) * (1 / 3 : ℝ) ^ (n + (k + 1) + 1)) =
            (fun n : ℕ => ((2 / 3 : ℝ) * (1 / 3 : ℝ) ^ (k + 1)) * (1 / 3 : ℝ) ^ n) := by
          funext n; rw [pow_add, pow_add, pow_one]; ring
        rw [this]
        exact (summable_geometric_of_lt_one (by norm_num) (by norm_num)).mul_left _
      have h2 : (∑' n : ℕ,
          |(if b (n + (k + 1)) then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (n + (k + 1) + 1) -
            (if b' (n + (k + 1)) then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (n + (k + 1) + 1)|) ≤
          ∑' n : ℕ, (2 : ℝ) * (1 / 3 : ℝ) ^ (n + (k + 1) + 1) := by
        refine Summable.tsum_le_tsum (fun n => ?_) habs_s hdom
        split_ifs <;> simp <;> positivity
      linarith [h1, h2, ternaryTail_sum (k + 1)]
    have htd : tapeDist b b' = (1 / 3 : ℝ) ^ (k + 1) := by
      simp only [tapeDist, dif_pos h, k]
    rw [hcode_sub, htd]
    have hlow : |lead| - |tail| ≤ |lead + tail| := by
      have := abs_sub_abs_le_abs_sub lead (-tail)
      simpa [sub_neg_eq_add, abs_neg] using this
    have hhi : |lead + tail| ≤ |lead| + |tail| := abs_add_le lead tail
    constructor <;> linarith
  · have hEq : b = b' := by
      funext n; by_contra hne; exact h ⟨n, hne⟩
    subst hEq
    simp [tapeDist_self]

/-- If two tapes differ at index `i`, then `tapeDist b b' ≥ 3^{-(i+1)}`. -/
theorem tapeDist_ge_of_ne_at {b b' : ℕ → Bool} {i : ℕ} (hi : b i ≠ b' i) :
    (1 / 3 : ℝ) ^ (i + 1) ≤ tapeDist b b' := by
  classical
  have hex : ∃ n, b n ≠ b' n := ⟨i, hi⟩
  have hle : Nat.find hex ≤ i := Nat.find_min' hex hi
  simp only [tapeDist, dif_pos hex]
  exact pow_le_pow_of_le_one (by norm_num) (by norm_num) (Nat.add_le_add_right hle 1)

/-- `shiftComp` contracts `tapeDist` by exactly `1 / 3`. -/
theorem tapeDist_shiftComp (b b' : ℕ → Bool) :
    tapeDist (shiftComp b) (shiftComp b') = (1 / 3 : ℝ) * tapeDist b b' := by
  classical
  by_cases h : ∃ n, b n ≠ b' n
  · have h' : ∃ n, shiftComp b n ≠ shiftComp b' n := by
      rcases h with ⟨n, hn⟩
      refine ⟨n + 1, ?_⟩
      simp [shiftComp, hn]
    have hfind : Nat.find h' = Nat.find h + 1 := by
      apply le_antisymm
      · apply Nat.find_min' h'
        simpa [shiftComp] using Nat.find_spec h
      · have hspec := Nat.find_spec h'
        cases hn : Nat.find h' with
        | zero =>
          rw [hn] at hspec
          simp [shiftComp] at hspec
        | succ m =>
          rw [hn] at hspec
          have hm : b m ≠ b' m := by simpa [shiftComp] using hspec
          have := Nat.find_min' h hm
          omega
    simp only [tapeDist, dif_pos h, dif_pos h', hfind]
    rw [pow_succ']
  · have h' : ¬ ∃ n, shiftComp b n ≠ shiftComp b' n := by
      rintro ⟨n, hn⟩
      cases n with
      | zero => simp [shiftComp] at hn
      | succ m => exact h ⟨m, by simpa [shiftComp] using hn⟩
    simp [tapeDist, dif_neg h, dif_neg h']

/-- Applying the same write `E_w` or truncation `truncTape d` is non-expansive on `tapeDist`. -/
theorem tapeDist_applyWrite_le (w : Option (Fin 5 × Bool)) (b b' : ℕ → Bool) :
    tapeDist (applyWrite w b) (applyWrite w b') ≤ tapeDist b b' := by
  classical
  cases w with
  | none => exact le_rfl
  | some jv =>
    rcases jv with ⟨j, v⟩
    by_cases h : ∃ n, applyWrite (some (j, v)) b n ≠ applyWrite (some (j, v)) b' n
    · set k := Nat.find h
      have hk : applyWrite (some (j, v)) b k ≠ applyWrite (some (j, v)) b' k := Nat.find_spec h
      have hne_idx : k ≠ j.val + 2 := by
        intro heq
        rw [heq] at hk
        simp [applyWrite] at hk
      have hbb' : b k ≠ b' k := by
        simpa [applyWrite, Function.update_of_ne hne_idx] using hk
      have hex : ∃ n, b n ≠ b' n := ⟨k, hbb'⟩
      have hle : Nat.find hex ≤ k := Nat.find_min' hex hbb'
      simp only [tapeDist, dif_pos h, dif_pos hex]
      exact pow_le_pow_of_le_one (by norm_num) (by norm_num) (Nat.add_le_add_right hle 1)
    · rw [tapeDist, dif_neg h]
      exact tapeDist_nonneg _ _

theorem tapeDist_trunc_le (d : ℕ) (b b' : ℕ → Bool) :
    tapeDist (truncTape d b) (truncTape d b') ≤ tapeDist b b' := by
  classical
  by_cases h : ∃ n, truncTape d b n ≠ truncTape d b' n
  · set k := Nat.find h
    have hk : truncTape d b k ≠ truncTape d b' k := Nat.find_spec h
    have hkd : k < d := by
      by_contra hge
      simp [truncTape, hge] at hk
    have hbb' : b k ≠ b' k := by simpa [truncTape, hkd] using hk
    have hex : ∃ n, b n ≠ b' n := ⟨k, hbb'⟩
    have hle : Nat.find hex ≤ k := Nat.find_min' hex hbb'
    simp only [tapeDist, dif_pos h, dif_pos hex]
    exact pow_le_pow_of_le_one (by norm_num) (by norm_num) (Nat.add_le_add_right hle 1)
  · rw [tapeDist, dif_neg h]
    exact tapeDist_nonneg _ _

/-- Writable phase-code-memory tower state `(p, θ, b, m)` of Paper V / Bridge. -/
structure WritableState where
  prof : Fin 7
  phase : ℝ
  tape : ℕ → Bool
  mem : ℝ

/-- Writable tower command `(u, q, w, h)` with `q ∈ {-1, 0, 1}` (encoded by `Int` with `|q| ≤ 1`),
optional write `w` in `J = {3..7}`, and optional role probe `h` when `q = 0`. -/
structure WritableCmd where
  u : ℝ
  q : ℤ
  hq : q = -1 ∨ q = 0 ∨ q = 1
  w : Option (Fin 5 × Bool)
  probe : Option (Fin 5 × Fin 2)
  hprobe : q ≠ 0 → probe = none

/-- Role probe feedback `G_h(p, b)` with `δ = 1 / (16 * 3^7)`. -/
def probeFeedback (probe : Option (Fin 5 × Fin 2)) (p : Fin 7) (b : ℕ → Bool) : ℝ :=
  match probe with
  | none => 0
  | some (i, ℓ) =>
    let targetProf : Fin 7 := if ℓ = 0 then 0 else 1
    if p = targetProf ∧ b (i.val + 2) = altTape (i.val + 2) then 1 / (16 * (3 : ℝ) ^ 7) else 0

/-- Full writable tower transition `Φ_c` from Paper V Sec. "A Writable Prefix on the Common Support". -/
def writableStep (c : WritableCmd) (x : WritableState) : WritableState :=
  let b1 : ℝ := if x.tape 0 then 1 else 0
  let sgn : ℝ := if c.q = -1 then -1 else 1
  { prof := x.prof
    phase := frac (c.u + (c.q : ℝ) * (1 / 12 : ℝ) * b1 +
      (if c.q = 0 then (1 / 8 : ℝ) * x.mem else 0) +
      probeFeedback c.probe x.prof x.tape)
    tape := applyWrite c.w (shiftComp x.tape)
    mem := (1 / 2 : ℝ) * sgn * x.mem + (1 / 12 : ℝ) * (c.q : ℝ) * b1 }

/-- Prefix truncation `T_d` retaining `(prof, phase, mem)` and bits `0..d-1`. -/
def writableTrunc (d : ℕ) (x : WritableState) : WritableState :=
  { prof := x.prof, phase := x.phase, tape := truncTape d x.tape, mem := x.mem }

theorem truncTape_idemp (d : ℕ) (b : ℕ → Bool) :
    truncTape d (truncTape d b) = truncTape d b := by
  funext n
  unfold truncTape
  split_ifs <;> rfl

theorem truncTape_comp {d d' : ℕ} (h : d ≤ d') (b : ℕ → Bool) :
    truncTape d (truncTape d' b) = truncTape d b := by
  funext n
  unfold truncTape
  by_cases hnd : n < d
  · have hnd' : n < d' := lt_of_lt_of_le hnd h
    simp [hnd, hnd']
  · simp [hnd]

/-- Key prefix commutation identity (`d ≥ 7`): `T_d (Φ_c (T_d x)) = T_d (Φ_c x)`. -/
theorem writable_exact_equivariance {d : ℕ} (hd : 7 ≤ d) (c : WritableCmd) (x : WritableState) :
    writableTrunc d (writableStep c (writableTrunc d x)) = writableTrunc d (writableStep c x) := by
  have h0 : truncTape d x.tape 0 = x.tape 0 := by simp [truncTape, show 0 < d by omega]
  have hprobe_eq : probeFeedback c.probe x.prof (truncTape d x.tape) =
      probeFeedback c.probe x.prof x.tape := by
    cases c.probe with
    | none => rfl
    | some il =>
      rcases il with ⟨i, ℓ⟩
      have hi : i.val + 2 < d := by omega
      simp [probeFeedback, truncTape, hi]
  have htape_eq : truncTape d (applyWrite c.w (shiftComp (truncTape d x.tape))) =
      truncTape d (applyWrite c.w (shiftComp x.tape)) := by
    funext n
    by_cases hnd : n < d
    · simp only [truncTape, hnd, ↓reduceIte]
      cases c.w with
      | none =>
        cases n with
        | zero => rfl
        | succ m =>
          have hmd : m < d := by omega
          simp [applyWrite, shiftComp, truncTape, hmd]
      | some jv =>
        rcases jv with ⟨j, v⟩
        by_cases hnj : n = j.val + 2
        · simp [applyWrite, hnj]
        · simp only [applyWrite, Function.update_of_ne hnj]
          cases n with
          | zero => rfl
          | succ m =>
            have hmd : m < d := by omega
            simp [shiftComp, truncTape, hmd]
    · simp [truncTape, hnd]
  simp only [writableTrunc, writableStep, h0, hprobe_eq]
  congr 1

/-- Projective compatibility across depths `7 ≤ d ≤ d'`:
`T_d ∘ Ψ_{d', c} = Ψ_{d, c} ∘ T_d`. -/
theorem writable_projective_compatibility {d d' : ℕ} (hd : 7 ≤ d) (hdd' : d ≤ d')
    (c : WritableCmd) (x : WritableState) :
    writableTrunc d (writableTrunc d' (writableStep c x)) =
      writableTrunc d (writableStep c (writableTrunc d x)) := by
  have hcomp : writableTrunc d (writableTrunc d' (writableStep c x)) =
      writableTrunc d (writableStep c x) := by
    simp [writableTrunc, truncTape_comp hdd']
  rw [hcomp]
  exact (writable_exact_equivariance hd c x).symm

/-- Exact projective limit of compatible writable prefix models (`d ≥ 7`):
every compatible family `(x_d)_{d ≥ 7}` uniquely determines a full tower state `x_∞`
with `T_d(x_∞) = x_d` for every `d ≥ 7`, and `x_∞` intertwines every command `c`. -/
theorem writable_projective_limit_unique
    (fam : ∀ d : ℕ, 7 ≤ d → WritableState)
    (hself : ∀ d (hd : 7 ≤ d), writableTrunc d (fam d hd) = fam d hd)
    (hcompat : ∀ d d' (hd : 7 ≤ d) (hdd' : d ≤ d'),
      writableTrunc d (fam d' (hd.trans hdd')) = fam d hd) :
    ∃! xInf : WritableState,
      (∀ d (hd : 7 ≤ d), writableTrunc d xInf = fam d hd) ∧
      (∀ c d (hd : 7 ≤ d),
        writableTrunc d (writableStep c xInf) = writableTrunc d (writableStep c (fam d hd))) := by
  let x7 := fam 7 le_rfl
  let xInf : WritableState :=
    { prof := x7.prof
      phase := x7.phase
      tape := fun n => (fam (max 7 (n + 1)) (le_max_left 7 (n + 1))).tape n
      mem := x7.mem }
  have hproj : ∀ d (hd : 7 ≤ d), writableTrunc d xInf = fam d hd := by
    intro d hd
    have h7d := hcompat 7 d le_rfl hd
    have hprof : x7.prof = (fam d hd).prof := by
      have := congrArg WritableState.prof h7d; simpa [writableTrunc] using this.symm
    have hphase : x7.phase = (fam d hd).phase := by
      have := congrArg WritableState.phase h7d; simpa [writableTrunc] using this.symm
    have hmem : x7.mem = (fam d hd).mem := by
      have := congrArg WritableState.mem h7d; simpa [writableTrunc] using this.symm
    have htape : truncTape d xInf.tape = (fam d hd).tape := by
      funext n
      by_cases hnd : n < d
      · simp only [truncTape, hnd, ↓reduceIte, xInf]
        have hle : max 7 (n + 1) ≤ d := max_le hd (Nat.succ_le_of_lt hnd)
        have hcomp := hcompat (max 7 (n + 1)) d (le_max_left _ _) hle
        have hbit := congrFun (congrArg WritableState.tape hcomp) n
        have hnlt : n < max 7 (n + 1) := lt_of_lt_of_le (Nat.lt_succ_self n) (le_max_right _ _)
        simpa [writableTrunc, truncTape, hnlt] using hbit.symm
      · have hbit := congrFun (congrArg WritableState.tape (hself d hd)) n
        simpa [writableTrunc, truncTape, hnd] using hbit
    cases hd_st : fam d hd with
    | mk pf ph tp mm =>
      simp only [writableTrunc, xInf]
      simp only [hd_st] at hprof hphase hmem htape
      congr 1
  refine ⟨xInf, ⟨hproj, fun c d hd => ?_⟩, ?_⟩
  · rw [← hproj d hd, writable_exact_equivariance hd c xInf]
  · rintro y ⟨hy, _⟩
    have hy7 := hy 7 le_rfl
    have hprof : y.prof = xInf.prof := by
      have := congrArg WritableState.prof hy7; simpa [writableTrunc, xInf] using this
    have hphase : y.phase = xInf.phase := by
      have := congrArg WritableState.phase hy7; simpa [writableTrunc, xInf] using this
    have hmem : y.mem = xInf.mem := by
      have := congrArg WritableState.mem hy7; simpa [writableTrunc, xInf] using this
    have htape : y.tape = xInf.tape := by
      funext n
      have hyn := hy (max 7 (n + 1)) (le_max_left _ _)
      have hbit := congrFun (congrArg WritableState.tape hyn) n
      have hnlt : n < max 7 (n + 1) := lt_of_lt_of_le (Nat.lt_succ_self n) (le_max_right _ _)
      simpa [writableTrunc, truncTape, hnlt, xInf] using hbit
    cases y with
    | mk yp yph yt ym =>
      dsimp only at hprof hphase hmem htape
      rw [hprof, hphase, hmem, htape]

/-- Model distance on a common profile branch: `max(d_T(θ, θ'), max(d_B(b, b'), |m - m'| / 4))`. -/
def writableBranchDist (x y : WritableState) : ℝ :=
  max (circleDist x.phase y.phase) (max (tapeDist x.tape y.tape) (|x.mem - y.mem| / 4))

/-- Branch contraction factor `L ≤ 9/16` for every writable command `c` and `d ≥ 7`
on every common-profile branch (`x.prof = y.prof`). -/
theorem writable_branch_contraction {d : ℕ} (_hd : 7 ≤ d) (c : WritableCmd)
    (x y : WritableState) (hprof : x.prof = y.prof) :
    writableBranchDist (writableTrunc d (writableStep c x))
      (writableTrunc d (writableStep c y)) ≤ (9 / 16 : ℝ) * writableBranchDist x y := by
  set D := writableBranchDist x y
  have hD_phase : circleDist x.phase y.phase ≤ D := le_max_left _ _
  have hD_tape : tapeDist x.tape y.tape ≤ D := (le_max_left _ _).trans (le_max_right _ _)
  have hD_mem : |x.mem - y.mem| / 4 ≤ D := (le_max_right _ _).trans (le_max_right _ _)
  have hD0 : 0 ≤ D := (circleDist_nonneg _ _).trans hD_phase
  -- Bit 0 difference bound: |b1(x) - b1(y)| ≤ 3 * tapeDist ≤ 3 * D
  let b1x : ℝ := if x.tape 0 then 1 else 0
  let b1y : ℝ := if y.tape 0 then 1 else 0
  have hb1 : |b1x - b1y| ≤ 3 * D := by
    by_cases h0 : x.tape 0 = y.tape 0
    · simp [b1x, b1y, h0]; linarith
    · have ht := tapeDist_ge_of_ne_at (b := x.tape) (b' := y.tape) (i := 0) h0
      have hb1_le1 : |b1x - b1y| ≤ 1 := by
        dsimp [b1x, b1y]; split_ifs <;> norm_num
      norm_num at ht
      linarith
  -- Probe difference bound: |G_h(x) - G_h(y)| ≤ (1/16) * D
  have hprobe_diff :
      |probeFeedback c.probe x.prof x.tape - probeFeedback c.probe y.prof y.tape| ≤
        (1 / 16 : ℝ) * D := by
    rw [hprof]
    cases c.probe with
    | none => simp [probeFeedback]; linarith
    | some il =>
      rcases il with ⟨i, ℓ⟩
      by_cases hbi : x.tape (i.val + 2) = y.tape (i.val + 2)
      · simp [probeFeedback, hbi]; linarith
      · have ht := tapeDist_ge_of_ne_at (b := x.tape) (b' := y.tape) (i := i.val + 2) hbi
        have hpow_le : (1 / 3 : ℝ) ^ 7 ≤ (1 / 3 : ℝ) ^ (i.val + 2 + 1) :=
          pow_le_pow_of_le_one (by norm_num) (by norm_num) (by omega)
        have hD_ge : (1 / 3 : ℝ) ^ 7 ≤ D := (hpow_le.trans ht).trans hD_tape
        have hval_le :
            |probeFeedback (some (i, ℓ)) y.prof x.tape -
              probeFeedback (some (i, ℓ)) y.prof y.tape| ≤ 1 / (16 * (3 : ℝ) ^ 7) := by
          dsimp only [probeFeedback]
          split_ifs <;> norm_num
        have hmul : (1 / 16 : ℝ) * ((1 / 3 : ℝ) ^ 7) = 1 / (16 * (3 : ℝ) ^ 7) := by ring
        linarith
  -- Helper: circleDist (frac a) (frac b) ≤ |a - b|
  have hcd_frac_le : ∀ a b : ℝ, circleDist (frac a) (frac b) ≤ |a - b| := by
    intro a b
    have heq : circleDist (frac a) (frac b) = circleDist a b := by
      unfold circleDist frac
      have hsub : (a - (Int.floor a : ℝ)) - (b - (Int.floor b : ℝ)) =
          (a - b) + ((Int.floor b - Int.floor a : ℤ) : ℝ) := by push_cast; ring
      rw [hsub, Int.floor_add_intCast]
      push_cast
      ring_nf
    rw [heq]
    exact circleDist_le_abs a b
  -- (1) Phase bound ≤ (9/16) * D
  have hphase_bound :
      circleDist (writableStep c x).phase (writableStep c y).phase ≤ (9 / 16 : ℝ) * D := by
    refine (hcd_frac_le _ _).trans ?_
    rcases c.hq with hqm | hq0 | hqp
    · -- q = -1: probe = none, |-(1/12)(b1x - b1y)| ≤ (3/12) D = (1/4) D ≤ (9/16) D
      have hpnone : c.probe = none := c.hprobe (by omega)
      simp only [hqm, hpnone, probeFeedback, Int.cast_neg, Int.cast_one,
        show (-1 : ℤ) ≠ 0 by decide, ↓reduceIte, add_zero]
      have hsimp :
          (c.u + -1 * (1 / 12 : ℝ) * b1x) - (c.u + -1 * (1 / 12 : ℝ) * b1y) =
            -(1 / 12 : ℝ) * (b1x - b1y) := by ring
      rw [hsimp, abs_mul, abs_neg, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 12)]
      linarith
    · -- q = 0: |(1/8)(m_x - m_y) + (G_h(x) - G_h(y))| ≤ (1/2) D + (1/16) D = (9/16) D
      simp only [hq0, Int.cast_zero, zero_mul, add_zero, ↓reduceIte]
      have hsimp :
          (c.u + (1 / 8 : ℝ) * x.mem + probeFeedback c.probe x.prof x.tape) -
            (c.u + (1 / 8 : ℝ) * y.mem + probeFeedback c.probe y.prof y.tape) =
          (1 / 8 : ℝ) * (x.mem - y.mem) +
            (probeFeedback c.probe x.prof x.tape - probeFeedback c.probe y.prof y.tape) := by ring
      rw [hsimp]
      calc
        |(1 / 8 : ℝ) * (x.mem - y.mem) +
            (probeFeedback c.probe x.prof x.tape - probeFeedback c.probe y.prof y.tape)|
            ≤ |(1 / 8 : ℝ) * (x.mem - y.mem)| +
              |probeFeedback c.probe x.prof x.tape - probeFeedback c.probe y.prof y.tape| :=
          abs_add_le _ _
        _ = (1 / 2 : ℝ) * (|x.mem - y.mem| / 4) +
              |probeFeedback c.probe x.prof x.tape - probeFeedback c.probe y.prof y.tape| := by
          rw [abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 8)]; ring
        _ ≤ (1 / 2 : ℝ) * D + (1 / 16 : ℝ) * D := add_le_add (by linarith) hprobe_diff
        _ = (9 / 16 : ℝ) * D := by ring
    · -- q = 1: probe = none, |(1/12)(b1x - b1y)| ≤ (3/12) D ≤ (9/16) D
      have hpnone : c.probe = none := c.hprobe (by omega)
      simp only [hqp, hpnone, probeFeedback, Int.cast_one,
        show (1 : ℤ) ≠ 0 by decide, ↓reduceIte, add_zero]
      have hsimp :
          (c.u + 1 * (1 / 12 : ℝ) * b1x) - (c.u + 1 * (1 / 12 : ℝ) * b1y) =
            (1 / 12 : ℝ) * (b1x - b1y) := by ring
      rw [hsimp, abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 12)]
      linarith
  -- (2) Tape bound ≤ (1/3) D ≤ (9/16) D
  have htape_bound :
      tapeDist (truncTape d (writableStep c x).tape) (truncTape d (writableStep c y).tape) ≤
        (9 / 16 : ℝ) * D := by
    calc
      tapeDist (truncTape d (applyWrite c.w (shiftComp x.tape)))
          (truncTape d (applyWrite c.w (shiftComp y.tape)))
          ≤ tapeDist (applyWrite c.w (shiftComp x.tape))
              (applyWrite c.w (shiftComp y.tape)) := tapeDist_trunc_le d _ _
      _ ≤ tapeDist (shiftComp x.tape) (shiftComp y.tape) := tapeDist_applyWrite_le c.w _ _
      _ = (1 / 3 : ℝ) * tapeDist x.tape y.tape := tapeDist_shiftComp x.tape y.tape
      _ ≤ (1 / 3 : ℝ) * D := mul_le_mul_of_nonneg_left hD_tape (by norm_num)
      _ ≤ (9 / 16 : ℝ) * D := by linarith
  -- (3) Memory bound |m' - m''|/4 ≤ (1/2 + 3/(4*12)) D = (9/16) D
  have hmem_bound :
      |(writableStep c x).mem - (writableStep c y).mem| / 4 ≤ (9 / 16 : ℝ) * D := by
    let sgn : ℝ := if c.q = -1 then -1 else 1
    have hsgn : |sgn| = 1 := by dsimp [sgn]; split_ifs <;> norm_num
    have hq_abs : |(c.q : ℝ)| ≤ 1 := by rcases c.hq with h | h | h <;> rw [h] <;> norm_num
    have hdiff :
        (writableStep c x).mem - (writableStep c y).mem =
          (1 / 2 : ℝ) * sgn * (x.mem - y.mem) + (1 / 12 : ℝ) * (c.q : ℝ) * (b1x - b1y) := by
      dsimp [writableStep, b1x, b1y, sgn]; ring
    rw [hdiff]
    have h1 : |(1 / 2 : ℝ) * sgn * (x.mem - y.mem)| = (1 / 2 : ℝ) * |x.mem - y.mem| := by
      rw [abs_mul, abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 2), hsgn, mul_one]
    have h2 : |(1 / 12 : ℝ) * (c.q : ℝ) * (b1x - b1y)| ≤ (1 / 12 : ℝ) * (3 * D) := by
      rw [abs_mul, abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 12)]
      have hq1 : |(c.q : ℝ)| * |b1x - b1y| ≤ 1 * (3 * D) :=
        mul_le_mul hq_abs hb1 (abs_nonneg _) zero_le_one
      linarith
    have htri := abs_add_le ((1 / 2 : ℝ) * sgn * (x.mem - y.mem))
      ((1 / 12 : ℝ) * (c.q : ℝ) * (b1x - b1y))
    linarith
  exact max_le hphase_bound (max_le htape_bound hmem_bound)

/-- `prop:sigma-equivariant-memory-control` (Part 2: cut obstruction for an omitted probe bit):
For any probe site `i ∈ {0..4}` (1-based `3..7`) and role profile `ℓ ∈ {0, 1}`, there exist
two preparations identical everywhere except bit `i + 2` whose next phases under probe
`h = (i, ℓ)` differ in circle distance by `1 / (16 * 3^7)`, forcing any cut/model omitting
bit `i + 2` (in any metric dominating `circleDist`) to incur equivariance defect at least
`1 / (32 * 3^7)`. -/
theorem omitted_probe_bit_defect_floor (i : Fin 5) (ℓ : Fin 2)
    (predPhase : ℝ) :
    let prof : Fin 7 := if ℓ = 0 then 0 else 1
    let x₀ : WritableState := ⟨prof, 0, altTape, 0⟩
    let x₁ : WritableState := ⟨prof, 0, Function.update altTape (i.val + 2) (!(altTape (i.val + 2))), 0⟩
    let c : WritableCmd := ⟨0, 0, Or.inr (Or.inl rfl), none, some (i, ℓ), fun h => absurd rfl h⟩
    (∀ n : ℕ, n ≠ i.val + 2 → x₀.tape n = x₁.tape n) ∧
    circleDist (writableStep c x₀).phase (writableStep c x₁).phase = 1 / (16 * (3 : ℝ) ^ 7) ∧
    1 / (32 * (3 : ℝ) ^ 7) ≤
      max (circleDist (writableStep c x₀).phase predPhase)
          (circleDist (writableStep c x₁).phase predPhase) := by
  intro prof x₀ x₁ c
  have hagree : ∀ n : ℕ, n ≠ i.val + 2 → x₀.tape n = x₁.tape n := by
    intro n hn
    simp [x₀, x₁, Function.update_of_ne hn]
  have hpf0 : probeFeedback c.probe x₀.prof x₀.tape = 1 / (16 * (3 : ℝ) ^ 7) := by
    simp [c, x₀, prof, probeFeedback]
  have hpf1 : probeFeedback c.probe x₁.prof x₁.tape = 0 := by
    simp [c, x₁, prof, probeFeedback]
  have hph0 : (writableStep c x₀).phase = 1 / (16 * (3 : ℝ) ^ 7) := by
    simp only [writableStep, hpf0, c, x₀, Int.cast_zero, zero_mul, mul_zero, add_zero, zero_add, ↓reduceIte]
    exact frac_eq_self (by positivity) (by norm_num)
  have hph1 : (writableStep c x₁).phase = 0 := by
    simp only [writableStep, hpf1, c, x₁, Int.cast_zero, zero_mul, mul_zero, add_zero, ↓reduceIte]
    exact frac_eq_self le_rfl zero_lt_one
  have hsep : circleDist (writableStep c x₀).phase (writableStep c x₁).phase =
      1 / (16 * (3 : ℝ) ^ 7) := by
    rw [hph0, hph1]
    rw [circleDist_eq_abs_of_le_half]
    · simp only [sub_zero]; exact abs_of_pos (by positivity)
    · simp only [sub_zero]; rw [abs_of_pos (by positivity)]; norm_num
  have htri : circleDist (writableStep c x₀).phase (writableStep c x₁).phase ≤
      circleDist (writableStep c x₀).phase predPhase +
        circleDist (writableStep c x₁).phase predPhase := by
    rw [circleDist_symm (writableStep c x₁).phase predPhase]
    exact circleDist_triangle _ predPhase _
  have hmax : 1 / (32 * (3 : ℝ) ^ 7) ≤
      max (circleDist (writableStep c x₀).phase predPhase)
          (circleDist (writableStep c x₁).phase predPhase) := by
    have h1 := le_max_left (circleDist (writableStep c x₀).phase predPhase)
      (circleDist (writableStep c x₁).phase predPhase)
    have h2 := le_max_right (circleDist (writableStep c x₀).phase predPhase)
      (circleDist (writableStep c x₁).phase predPhase)
    linarith
  exact ⟨hagree, hsep, hmax⟩

/-! ## Section 4: Asymmetric Hilbert-Prefix Plant (`d ≥ 9`) Epoch Realization -/

/-- Asymmetric tape update `R` of Paper V Def. `def:asymmetric-native-plant` (0-indexed:
bit 0 = head `b₁`, bits 3..7 = switches `b₄..b₈`, bit 8 = index `b₉`, bits `≥ 9` = tail). -/
def asymShift (b : ℕ → Bool) (n : ℕ) : Bool :=
  if n = 0 then b 0
  else if n = 1 then false
  else if n = 2 then !(b 1)
  else if n ≤ 8 then b n
  else !(b (n - 1))

/-- Head flip `W`: flips bit 0 (`b₁`). -/
def headFlip (b : ℕ → Bool) : ℕ → Bool :=
  Function.update b 0 (!(b 0))

/-- Optional scripted write through bit 9 (`0..8`, 0-indexed sites `3..8`, i.e. 1-based `4..9`). -/
def asymScriptWrite (sw : Option (Fin 6 × Bool)) (b : ℕ → Bool) : ℕ → Bool :=
  match sw with
  | none => b
  | some (j, v) => Function.update b (j.val + 3) v

/-- On common 9-bit prefixes (`∀ k < 9, b k = b' k`), `asymShift` contracts `tapeDist` by `1/3`
and preserves agreement on the first 9 bits. -/
theorem asymShift_common_prefix_contraction {b b' : ℕ → Bool}
    (hpref : ∀ k : ℕ, k < 9 → b k = b' k) :
    (∀ k : ℕ, k < 9 → asymShift b k = asymShift b' k) ∧
      tapeDist (asymShift b) (asymShift b') ≤ (1 / 3 : ℝ) * tapeDist b b' := by
  classical
  have hkeep : ∀ k : ℕ, k < 9 → asymShift b k = asymShift b' k := by
    intro k hk
    unfold asymShift
    split_ifs with h0 h1 h2 h8
    · exact hpref 0 (by omega)
    · rfl
    · exact congrArg Bool.not (hpref 1 (by omega))
    · exact hpref k hk
    · omega
  refine ⟨hkeep, ?_⟩
  by_cases hex : ∃ n, asymShift b n ≠ asymShift b' n
  · set k := Nat.find hex
    have hk : asymShift b k ≠ asymShift b' k := Nat.find_spec hex
    have hk9 : 9 ≤ k := by
      by_contra hlt
      exact hk (hkeep k (by omega))
    have hbm : b (k - 1) ≠ b' (k - 1) := by
      have h0 : k ≠ 0 := by omega
      have h1 : k ≠ 1 := by omega
      have h2 : k ≠ 2 := by omega
      have h8 : ¬ k ≤ 8 := by omega
      simpa [asymShift, h0, h1, h2, h8] using hk
    have hex0 : ∃ n, b n ≠ b' n := ⟨k - 1, hbm⟩
    have hle : Nat.find hex0 ≤ k - 1 := Nat.find_min' hex0 hbm
    have hadd : Nat.find hex0 + 1 ≤ k := by omega
    simp only [tapeDist, dif_pos hex, dif_pos hex0]
    rw [← pow_succ']
    exact pow_le_pow_of_le_one (by norm_num) (by norm_num) (Nat.add_le_add_right hadd 1)
  · rw [tapeDist, dif_neg hex]
    exact mul_nonneg (by norm_num) (tapeDist_nonneg _ _)

/-- Exact prefix commutation (`d ≥ 9`) for the asymmetric tape update `asymScriptWrite ∘ asymShift`
with optional pre-step `headFlip`. -/
theorem asym_tape_exact_equivariance {d : ℕ} (hd : 9 ≤ d)
    (doFlip : Bool) (sw : Option (Fin 6 × Bool)) (b : ℕ → Bool) :
    let step := fun t => asymScriptWrite sw (asymShift (if doFlip then headFlip t else t))
    truncTape d (step (truncTape d b)) = truncTape d (step b) := by
  intro step
  have htr : ∀ m : ℕ, m < d → truncTape d b m = b m := fun m hm => by simp [truncTape, hm]
  have hpre : ∀ m : ℕ, m < d →
      (if doFlip then headFlip (truncTape d b) else truncTape d b) m =
        (if doFlip then headFlip b else b) m := by
    intro m hm
    cases doFlip
    · exact htr m hm
    · by_cases hm0 : m = 0
      · subst hm0; simp [headFlip, htr 0 (by omega)]
      · simp [headFlip, Function.update_of_ne hm0, htr m hm]
  funext n
  by_cases hnd : n < d
  · simp only [truncTape, hnd, ↓reduceIte, step]
    have hshift :
        asymShift (if doFlip then headFlip (truncTape d b) else truncTape d b) n =
          asymShift (if doFlip then headFlip b else b) n := by
      set t₁ := if doFlip then headFlip (truncTape d b) else truncTape d b
      set t₂ := if doFlip then headFlip b else b
      unfold asymShift
      split_ifs with h0 h1 h2 h8
      · exact hpre 0 (by omega)
      · rfl
      · exact congrArg Bool.not (hpre 1 (by omega))
      · exact hpre n hnd
      · exact congrArg Bool.not (hpre (n - 1) (by omega))
    cases sw with
    | none => simpa [asymScriptWrite] using hshift
    | some jv =>
      rcases jv with ⟨j, v⟩
      by_cases hnj : n = j.val + 3
      · simp [asymScriptWrite, hnj]
      · simpa [asymScriptWrite, Function.update_of_ne hnj] using hshift
  · simp [truncTape, hnd]

/-- Exact Lipschitz bound `|cos(2πθ₁) - cos(2πθ₂)| ≤ 8 * circleDist θ₁ θ₂`. -/
theorem cos_circleDist_lipschitz (θ₁ θ₂ : ℝ) :
    |Real.cos (2 * Real.pi * θ₁) - Real.cos (2 * Real.pi * θ₂)| ≤
      8 * circleDist θ₁ θ₂ := by
  have hex : ∃ k : ℤ, circleDist θ₁ θ₂ = |θ₁ - θ₂ - (k : ℝ)| := by
    unfold circleDist
    by_cases h : frac (θ₁ - θ₂) ≤ 1 - frac (θ₁ - θ₂)
    · refine ⟨Int.floor (θ₁ - θ₂), ?_⟩
      rw [min_eq_left h]
      exact (abs_of_nonneg (frac_nonneg (θ₁ - θ₂))).symm
    · refine ⟨Int.floor (θ₁ - θ₂) + 1, ?_⟩
      rw [min_eq_right (le_of_not_ge h)]
      have hneg : θ₁ - θ₂ - ((Int.floor (θ₁ - θ₂) + 1 : ℤ) : ℝ) ≤ 0 := by
        push_cast; linarith [Int.lt_floor_add_one (θ₁ - θ₂)]
      rw [abs_of_nonpos hneg]
      unfold frac; push_cast; ring
  rcases hex with ⟨k, hk⟩
  have hper : Real.cos (2 * Real.pi * θ₁) = Real.cos (2 * Real.pi * (θ₁ - (k : ℝ))) := by
    have heq : 2 * Real.pi * θ₁ = 2 * Real.pi * (θ₁ - (k : ℝ)) + (k : ℤ) * (2 * Real.pi) := by ring
    rw [heq, Real.cos_add_int_mul_two_pi]
  have hcos_lip :
      |Real.cos (2 * Real.pi * (θ₁ - (k : ℝ))) - Real.cos (2 * Real.pi * θ₂)| ≤
        |2 * Real.pi * (θ₁ - (k : ℝ)) - 2 * Real.pi * θ₂| := by
    simpa [Real.dist_eq] using Real.lipschitzWith_cos.dist_le_mul
      (2 * Real.pi * (θ₁ - (k : ℝ))) (2 * Real.pi * θ₂)
  have h2pi_le : 2 * Real.pi ≤ 8 := by linarith [Real.pi_le_four]
  have habs_eq : |2 * Real.pi * (θ₁ - (k : ℝ)) - 2 * Real.pi * θ₂| =
      (2 * Real.pi) * |θ₁ - θ₂ - (k : ℝ)| := by
    have hfac : 2 * Real.pi * (θ₁ - (k : ℝ)) - 2 * Real.pi * θ₂ =
        (2 * Real.pi) * (θ₁ - θ₂ - (k : ℝ)) := by ring
    rw [hfac, abs_mul, abs_of_pos (by positivity)]
  rw [hper, hk]
  rw [habs_eq] at hcos_lip
  have hmul := mul_le_mul_of_nonneg_right h2pi_le (abs_nonneg (θ₁ - θ₂ - (k : ℝ)))
  linarith

/-- Asymmetric Hilbert--prefix plant parameters on an arbitrary real normed space `H`:
operator `A` with `‖A‖ ≤ 17/64`, linear functional `ℓ` with `‖ℓ‖ ≤ 1`,
and forcing vector `w` with `‖w‖ = √(2/3)`. -/
structure AsymPlant (H : Type*) [SeminormedAddCommGroup H] [NormedSpace ℝ H] where
  A : H →L[ℝ] H
  ℓ : H →L[ℝ] ℝ
  w : H
  hA : ‖A‖ ≤ 17 / 64
  hℓ : ‖ℓ‖ ≤ 1
  hw : ‖w‖ = Real.sqrt (2 / 3)

/-- State `(θ, b, z)` of the asymmetric Hilbert--prefix plant retaining the full Hilbert state `z`. -/
structure AsymState (H : Type*) where
  phase : ℝ
  tape : ℕ → Bool
  z : H

/-- Epoch command `(u, q, doFlip, sw)` with `q ∈ {-1, 0, 1}`, optional pre-step head flip,
and optional scripted write `sw` on 0-indexed sites `3..8` (1-based `4..9`). -/
structure AsymEpochCmd where
  u : ℝ
  q : ℤ
  hq : q = -1 ∨ q = 0 ∨ q = 1
  doFlip : Bool
  sw : Option (Fin 6 × Bool)

/-- Full epoch transition on `AsymState H`: optional head flip followed by basic D-step
(with `λ = 1/32` and `cos(2πθ)/32` Hilbert drive) and scripted write `sw`. -/
def asymEpochStep {H : Type*} [SeminormedAddCommGroup H] [NormedSpace ℝ H]
    (P : AsymPlant H) (c : AsymEpochCmd) (x : AsymState H) : AsymState H :=
  let bPre := if c.doFlip then headFlip x.tape else x.tape
  let b1 : ℝ := if bPre 0 then 1 else 0
  { phase := frac (c.u + (c.q : ℝ) * (1 / 32 : ℝ) * (b1 + P.ℓ x.z / 4))
    tape := asymScriptWrite c.sw (asymShift bPre)
    z := P.A x.z + (((1 / 32 : ℝ) * Real.cos (2 * Real.pi * x.phase) +
      (1 / 16 : ℝ) * (if bPre 0 then 1 else -1)) • P.w) }

/-- Prefix truncation `T_d` on `AsymState H`: retains full `(phase, z)` and truncates only `tape`. -/
def asymTrunc {H : Type*} (d : ℕ) (x : AsymState H) : AsymState H :=
  { phase := x.phase, tape := truncTape d x.tape, z := x.z }

/-- Fibre distance on `AsymState H`: `max(d_T(θ, θ'), max(d_B(b, b'), ‖z - z'‖))`. -/
def asymFibreDist {H : Type*} [SeminormedAddCommGroup H] (x y : AsymState H) : ℝ :=
  max (circleDist x.phase y.phase) (max (tapeDist x.tape y.tape) ‖x.z - y.z‖)

/-- Exact equivariance (`ε_eq = 0`, `d ≥ 9`) on the full asymmetric Hilbert--prefix epoch plant. -/
theorem asym_epoch_exact_equivariance {H : Type*} [SeminormedAddCommGroup H] [NormedSpace ℝ H]
    (P : AsymPlant H) {d : ℕ} (hd : 9 ≤ d) (c : AsymEpochCmd) (x : AsymState H) :
    asymTrunc d (asymEpochStep P c (asymTrunc d x)) = asymTrunc d (asymEpochStep P c x) := by
  have hb0 : truncTape d x.tape 0 = x.tape 0 := by simp [truncTape, show 0 < d by omega]
  have hbPre0 :
      (if c.doFlip then headFlip (truncTape d x.tape) else truncTape d x.tape) 0 =
        (if c.doFlip then headFlip x.tape else x.tape) 0 := by
    cases c.doFlip <;> simp [headFlip, hb0]
  have htape := asym_tape_exact_equivariance hd c.doFlip c.sw x.tape
  simp only [asymTrunc, asymEpochStep, hbPre0]
  congr 1

/-- Strict fibre contraction `L ≤ 1/2` (`d ≥ 9`) on every common 9-bit prefix fibre
of the asymmetric Hilbert--prefix epoch plant. -/
theorem asym_epoch_fibre_contraction {H : Type*} [SeminormedAddCommGroup H] [NormedSpace ℝ H]
    (P : AsymPlant H) {d : ℕ} (_hd : 9 ≤ d) (c : AsymEpochCmd) (x y : AsymState H)
    (hpref : ∀ k : ℕ, k < 9 → x.tape k = y.tape k) :
    asymFibreDist (asymTrunc d (asymEpochStep P c x)) (asymTrunc d (asymEpochStep P c y)) ≤
      (1 / 2 : ℝ) * asymFibreDist x y := by
  classical
  set D := asymFibreDist x y
  have hD_ph : circleDist x.phase y.phase ≤ D := le_max_left _ _
  have hD_tp : tapeDist x.tape y.tape ≤ D := (le_max_left _ _).trans (le_max_right _ _)
  have hD_z : ‖x.z - y.z‖ ≤ D := (le_max_right _ _).trans (le_max_right _ _)
  have hD0 : 0 ≤ D := (circleDist_nonneg _ _).trans hD_ph
  have hPreEq : ∀ k : ℕ, k < 9 →
      (if c.doFlip then headFlip x.tape else x.tape) k =
        (if c.doFlip then headFlip y.tape else y.tape) k := by
    intro k hk
    cases c.doFlip
    · exact hpref k hk
    · by_cases hk0 : k = 0
      · subst hk0; simp [headFlip, hpref 0 (by omega)]
      · simp [headFlip, Function.update_of_ne hk0, hpref k hk]
  have hPre0 :
      (if c.doFlip then headFlip x.tape else x.tape) 0 =
        (if c.doFlip then headFlip y.tape else y.tape) 0 := hPreEq 0 (by omega)
  have hcd_frac_le : ∀ a b : ℝ, circleDist (frac a) (frac b) ≤ |a - b| := by
    intro a b
    have heq : circleDist (frac a) (frac b) = circleDist a b := by
      unfold circleDist frac
      have hsub : (a - (Int.floor a : ℝ)) - (b - (Int.floor b : ℝ)) =
          (a - b) + ((Int.floor b - Int.floor a : ℤ) : ℝ) := by push_cast; ring
      rw [hsub, Int.floor_add_intCast]
      push_cast; ring_nf
    rw [heq]; exact circleDist_le_abs a b
  -- (1) Phase contraction ≤ (1/128) D ≤ (1/2) D
  have hph : circleDist (asymEpochStep P c x).phase (asymEpochStep P c y).phase ≤
      (1 / 2 : ℝ) * D := by
    refine (hcd_frac_le _ _).trans ?_
    simp only [hPre0]
    have hq_abs : |(c.q : ℝ)| ≤ 1 := by rcases c.hq with h | h | h <;> rw [h] <;> norm_num
    set b1 : ℝ := if (if c.doFlip then headFlip y.tape else y.tape) 0 then 1 else 0
    have hdiff :
        (c.u + (c.q : ℝ) * (1 / 32 : ℝ) * (b1 + P.ℓ x.z / 4)) -
          (c.u + (c.q : ℝ) * (1 / 32 : ℝ) * (b1 + P.ℓ y.z / 4)) =
        (c.q : ℝ) * (1 / 128 : ℝ) * (P.ℓ (x.z - y.z)) := by
      rw [map_sub]; ring
    rw [hdiff, abs_mul, abs_mul, abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 128)]
    have hℓ_le : |P.ℓ (x.z - y.z)| ≤ D := by
      calc
        |P.ℓ (x.z - y.z)| = ‖P.ℓ (x.z - y.z)‖ := (Real.norm_eq_abs _).symm
        _ ≤ ‖P.ℓ‖ * ‖x.z - y.z‖ := P.ℓ.le_opNorm _
        _ ≤ 1 * D := mul_le_mul P.hℓ hD_z (norm_nonneg _) zero_le_one
        _ = D := one_mul D
    have hmul : |(c.q : ℝ)| * (1 / 128 : ℝ) * |P.ℓ (x.z - y.z)| ≤ 1 * (1 / 128 : ℝ) * D := by
      have h1 : |(c.q : ℝ)| * (1 / 128 : ℝ) ≤ 1 * (1 / 128 : ℝ) := by linarith
      exact mul_le_mul h1 hℓ_le (abs_nonneg _) (by norm_num)
    linarith
  -- (2) Tape contraction ≤ (1/3) D ≤ (1/2) D
  have htp : tapeDist (truncTape d (asymEpochStep P c x).tape)
      (truncTape d (asymEpochStep P c y).tape) ≤ (1 / 2 : ℝ) * D := by
    have hsw_le : ∀ b₁ b₂ : ℕ → Bool,
        tapeDist (asymScriptWrite c.sw b₁) (asymScriptWrite c.sw b₂) ≤ tapeDist b₁ b₂ := by
      intro b₁ b₂
      cases c.sw with
      | none => exact le_rfl
      | some jv =>
        rcases jv with ⟨j, v⟩
        by_cases h : ∃ n, asymScriptWrite (some (j, v)) b₁ n ≠
            asymScriptWrite (some (j, v)) b₂ n
        · set k := Nat.find h
          have hk : asymScriptWrite (some (j, v)) b₁ k ≠
              asymScriptWrite (some (j, v)) b₂ k := Nat.find_spec h
          have hne_idx : k ≠ j.val + 3 := by
            intro heq; rw [heq] at hk; simp [asymScriptWrite] at hk
          have hbb' : b₁ k ≠ b₂ k := by
            simpa [asymScriptWrite, Function.update_of_ne hne_idx] using hk
          have hex : ∃ n, b₁ n ≠ b₂ n := ⟨k, hbb'⟩
          have hle : Nat.find hex ≤ k := Nat.find_min' hex hbb'
          simp only [tapeDist, dif_pos h, dif_pos hex]
          exact pow_le_pow_of_le_one (by norm_num) (by norm_num) (Nat.add_le_add_right hle 1)
        · rw [tapeDist, dif_neg h]; exact tapeDist_nonneg _ _
    have hflip_eq :
        tapeDist (if c.doFlip then headFlip x.tape else x.tape)
          (if c.doFlip then headFlip y.tape else y.tape) = tapeDist x.tape y.tape := by
      cases c.doFlip
      · rfl
      · simp only [↓reduceIte]
        have hiff : ∀ n, headFlip x.tape n ≠ headFlip y.tape n ↔ x.tape n ≠ y.tape n := by
          intro n
          by_cases hn0 : n = 0
          · subst hn0; simp [headFlip]
          · simp [headFlip, Function.update_of_ne hn0]
        unfold tapeDist
        by_cases h : ∃ n, x.tape n ≠ y.tape n
        · have h' : ∃ n, headFlip x.tape n ≠ headFlip y.tape n := by
            rcases h with ⟨n, hn⟩; exact ⟨n, (hiff n).mpr hn⟩
          rw [dif_pos h', dif_pos h]
          congr 2
          exact le_antisymm
            (Nat.find_min' h' ((hiff _).mpr (Nat.find_spec h)))
            (Nat.find_min' h ((hiff _).mp (Nat.find_spec h')))
        · have h' : ¬ ∃ n, headFlip x.tape n ≠ headFlip y.tape n := fun ⟨n, hn⟩ =>
            h ⟨n, (hiff n).mp hn⟩
          rw [dif_neg h', dif_neg h]
    calc
      tapeDist (truncTape d (asymEpochStep P c x).tape)
          (truncTape d (asymEpochStep P c y).tape)
          ≤ tapeDist (asymEpochStep P c x).tape (asymEpochStep P c y).tape :=
            tapeDist_trunc_le d _ _
      _ ≤ tapeDist (asymShift (if c.doFlip then headFlip x.tape else x.tape))
            (asymShift (if c.doFlip then headFlip y.tape else y.tape)) := hsw_le _ _
      _ ≤ (1 / 3 : ℝ) * tapeDist (if c.doFlip then headFlip x.tape else x.tape)
            (if c.doFlip then headFlip y.tape else y.tape) :=
            (asymShift_common_prefix_contraction hPreEq).2
      _ = (1 / 3 : ℝ) * tapeDist x.tape y.tape := by rw [hflip_eq]
      _ ≤ (1 / 3 : ℝ) * D := mul_le_mul_of_nonneg_left hD_tp (by norm_num)
      _ ≤ (1 / 2 : ℝ) * D := by linarith
  -- (3) Hilbert state contraction ≤ (17/64 + ‖w‖/4) D ≤ (1/2) D
  have hz : ‖(asymEpochStep P c x).z - (asymEpochStep P c y).z‖ ≤ (1 / 2 : ℝ) * D := by
    simp only [asymEpochStep, hPre0]
    set sgn : ℝ := if (if c.doFlip then headFlip y.tape else y.tape) 0 then 1 else -1
    have hdiff :
        (P.A x.z + ((1 / 32 : ℝ) * Real.cos (2 * Real.pi * x.phase) + (1 / 16 : ℝ) * sgn) • P.w) -
          (P.A y.z + ((1 / 32 : ℝ) * Real.cos (2 * Real.pi * y.phase) + (1 / 16 : ℝ) * sgn) • P.w) =
        P.A (x.z - y.z) +
          ((1 / 32 : ℝ) * (Real.cos (2 * Real.pi * x.phase) -
            Real.cos (2 * Real.pi * y.phase))) • P.w := by
      rw [map_sub]
      module
    rw [hdiff]
    have htri := norm_add_le (P.A (x.z - y.z))
      (((1 / 32 : ℝ) * (Real.cos (2 * Real.pi * x.phase) -
        Real.cos (2 * Real.pi * y.phase))) • P.w)
    have hA_le : ‖P.A (x.z - y.z)‖ ≤ (17 / 64 : ℝ) * D := by
      calc
        ‖P.A (x.z - y.z)‖ ≤ ‖P.A‖ * ‖x.z - y.z‖ := P.A.le_opNorm _
        _ ≤ (17 / 64 : ℝ) * D := mul_le_mul P.hA hD_z (norm_nonneg _) (by norm_num)
    have hcos_le :
        ‖((1 / 32 : ℝ) * (Real.cos (2 * Real.pi * x.phase) -
          Real.cos (2 * Real.pi * y.phase))) • P.w‖ ≤ (Real.sqrt (2 / 3) / 4) * D := by
      rw [norm_smul, Real.norm_eq_abs, abs_mul,
        abs_of_nonneg (by norm_num : (0 : ℝ) ≤ 1 / 32), P.hw]
      have hc := cos_circleDist_lipschitz x.phase y.phase
      have hcD : |Real.cos (2 * Real.pi * x.phase) - Real.cos (2 * Real.pi * y.phase)| ≤ 8 * D :=
        hc.trans (by linarith)
      have hsq0 : 0 ≤ Real.sqrt (2 / 3) := Real.sqrt_nonneg _
      have hmul := mul_le_mul_of_nonneg_right hcD hsq0
      nlinarith
    have hw_lt : Real.sqrt (2 / 3) < 7 / 8 := by
      have hsq : (2 / 3 : ℝ) < (7 / 8 : ℝ) ^ 2 := by norm_num
      calc
        Real.sqrt (2 / 3) < Real.sqrt ((7 / 8 : ℝ) ^ 2) := Real.sqrt_lt_sqrt (by norm_num) hsq
        _ = 7 / 8 := Real.sqrt_sq (by norm_num)
    nlinarith
  exact max_le hph (max_le htp hz)

/-- Null-neighborhood exit on the asymmetric epoch plant:
if `ternaryCode b < 1/27`, then `b 0 = false` and `b 1 = false`, so with `doFlip = true`
bit 0 becomes `true` (`ternaryCode ≥ 2/3 ≥ 1/27`) and with `doFlip = false` bit 2 becomes
`!(b 1) = true` (`ternaryCode ≥ 2/27 ≥ 1/27`); in both cases the epoch exits `c_B < 1/27`. -/
theorem asym_epoch_null_exit (b : ℕ → Bool) (hnull : ternaryCode b < 1 / 27)
    (doFlip : Bool) (sw : Option (Fin 6 × Bool)) :
    let bNext := asymScriptWrite sw (asymShift (if doFlip then headFlip b else b))
    (1 / 27 : ℝ) ≤ ternaryCode bNext := by
  intro bNext
  have hterm_le : ∀ (t : ℕ → Bool) (k : ℕ),
      (if t k then (2 : ℝ) else 0) * (1 / 3 : ℝ) ^ (k + 1) ≤ ternaryCode t := by
    intro t k
    unfold ternaryCode
    exact Summable.le_tsum (ternaryTerm_summable t) k (fun n _ => by split_ifs <;> positivity)
  have hb0 : b 0 = false := by
    by_contra h
    have ht : b 0 = true := by cases hb : b 0 <;> simp_all
    have hle := hterm_le b 0
    simp [ht] at hle
    linarith
  have hb1 : b 1 = false := by
    by_contra h
    have ht : b 1 = true := by cases hb : b 1 <;> simp_all
    have hle := hterm_le b 1
    simp [ht] at hle
    linarith
  have hsw_pres : ∀ (t : ℕ → Bool) (k : ℕ), k < 3 → asymScriptWrite sw t k = t k := by
    intro t k hk
    cases sw with
    | none => rfl
    | some jv =>
      rcases jv with ⟨j, v⟩
      have hne : k ≠ j.val + 3 := by omega
      exact Function.update_of_ne hne v t
  cases doFlip
  · -- doFlip = false: bit 2 of bNext is !(b 1) = true ⇒ ternaryCode bNext ≥ 2/27 ≥ 1/27
    have hb2 : bNext 2 = true := by
      dsimp [bNext]
      rw [hsw_pres _ 2 (by omega)]
      simp [asymShift, hb1]
    have hle := hterm_le bNext 2
    simp [hb2] at hle
    linarith
  · -- doFlip = true: bit 0 of bNext is !(b 0) = true ⇒ ternaryCode bNext ≥ 2/3 ≥ 1/27
    have hb0' : bNext 0 = true := by
      dsimp [bNext]
      rw [hsw_pres _ 0 (by omega)]
      simp [asymShift, headFlip, hb0]
    have hle := hterm_le bNext 0
    simp [hb0'] at hle
    linarith

/-- Numeric contraction and fragmentation bounds for the asymmetric epoch plant
(`thm:sigma-equivariant-tower-realization`, Part 2):
- `‖w‖ = √(2/3) < 7/8`
- Hilbert row gain `17/64 + ‖w‖ / 4 < 1/2`
- Phase row gain `(1/32) * (1/4) = 1/128 < 1/2`
- Tape tail gain `1/3 < 1/2`
- Epoch fragmentation bound: `codeJump ≤ 1`, normalized Hilbert jump `≤ 2 ‖w‖ / 16 < 1/4`,
  total `1 + 2 ‖w‖ / 16 ≤ 5/4`. -/
theorem asymmetric_epoch_contraction_and_fragmentation_bounds :
    let wNorm := Real.sqrt (2 / 3)
    wNorm < 7 / 8 ∧
    (17 / 64 : ℝ) + wNorm / 4 < 1 / 2 ∧
    (1 / 32 : ℝ) * (1 / 4 : ℝ) < 1 / 2 ∧
    (1 / 3 : ℝ) < 1 / 2 ∧
    (1 : ℝ) + 2 * wNorm / 16 ≤ 5 / 4 := by
  have hw_lt : Real.sqrt (2 / 3) < 7 / 8 := by
    have hsq : (2 / 3 : ℝ) < (7 / 8 : ℝ) ^ 2 := by norm_num
    calc
      Real.sqrt (2 / 3) < Real.sqrt ((7 / 8 : ℝ) ^ 2) := Real.sqrt_lt_sqrt (by norm_num) hsq
      _ = 7 / 8 := Real.sqrt_sq (by norm_num)
  refine ⟨hw_lt, by linarith, by norm_num, by norm_num, by linarith⟩

end
end QICNLean.BridgeEquivariant
