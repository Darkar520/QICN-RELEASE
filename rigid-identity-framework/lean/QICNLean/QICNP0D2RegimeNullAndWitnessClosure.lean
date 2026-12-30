import QICNLean.QICNP0B1WeightedHistoryAndTopology
import QICNLean.QICNP0B2CircleTowersTernaryAndHilbertDissipation
import QICNLean.QICNP0B3WedgeMetricSectorAndResistanceFamily
import QICNLean.QICNM5ExactMatchBridge
import QICNLean.QICNBridgeTowerSixPredicates
import QICNLean.QICNBridgeEquivariant
import Mathlib.Topology.MetricSpace.Cauchy
import Mathlib.Topology.Algebra.InfiniteSum.Real
import Mathlib.Topology.Algebra.InfiniteSum.NatInt
import Mathlib.Order.ConditionallyCompleteLattice.Basic
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.NormNum
import Mathlib.Tactic.Ring
import Mathlib.Tactic.Positivity
import Mathlib.Tactic.FieldSimp

-- Mathlib requires its own license text. The QICN framework uses the MIT license.
set_option linter.style.header false in
/-!
Copyright (c) 2026 QICN-FRAMEWORK. All rights reserved.

# P0-D 2: Regime Compatibility, Transport Controls, Null Exclusion & Witness Closure

Covers 9 `basecore` P0-D targets (0 new Mathlib imports, within the 94 cached imports):
1. `basecore:theorem:thm-e1-necessary` (E1 uniform Cauchy limit + alternating harmonic control)
2. `basecore:theorem:thm-e2-necessary` (E2 non-factorization independence + ternary witness)
3. `basecore:proposition:prop-exact-e1-obstruction` (exact compatibility forces `φ_0 ∘ p_0`)
4. `basecore:proposition:prop-transport-control` (setwise vs pointwise transport separation)
5. `basecore:phenomenology-inherits-rigidity-l586` (fixed-transport invariance branch)
6. `basecore:theorem:thm-phenomenological-instability` (joint null exclusion + `C ε / 2` bound)
7. `basecore:theorem:thm-universal-intensity-bound` (anchored gap `C ε` + `[0, 1]` gap control)
8. `basecore:theorem:thm-null-simulation-lower-bound` (ternary minimax `1 / (2 * 3^(N+1))`)
9. `basecore:theorem:thm-null-closure-by-non-alternatives` (closure, inheritance & circle witness)

external_support_certified=false, external_holdout_used=false, human_review_signed=false
-/

namespace QICNLean.P0D.RegimeNullAndWitnessClosure

open QICNLean.M5ExactMatchBridge QICNLean.BridgeTowerSixPredicates QICNLean.BridgeEquivariant
open QICNLean.P0B.WeightedHistoryAndTopology
open QICNLean.P0B.CircleTowersAndHilbertDissipation
open QICNLean.P0B.WedgeAndSectorResistance
open Filter Set Finset
open scoped Topology ENNReal BigOperators NNReal

noncomputable section
universe u v

/-! ## Section 1: Targets `thm-e1-necessary`, `thm-e2-necessary`, `prop-exact-e1-obstruction` -/

section RegimeAxioms

/-- Controlled asymptotic compatibility (`E1`) for stage readouts `φ_t : S_t → E`. -/
def SatisfiesE1 {S : ℕ → Type u} {E : Type v} [MetricSpace E]
    (p : (n : ℕ) → S (n + 1) → S n) (φ : (t : ℕ) → S t → E) (a : ℕ → ℝ) : Prop :=
  (∀ t, 0 ≤ a t) ∧ Summable a ∧
  ∀ (x : QICNLean.ProjectiveHistories p) (t : ℕ),
    dist (φ (t + 1) (x.val (t + 1))) (φ t (x.val t)) ≤ a t

/-- Finite-cut non-factorization (`E2`) for a limit readout `Φ : ProjectiveHistories p → E`. -/
def SatisfiesE2 {S : ℕ → Type u} {E : Type v}
    (p : (n : ℕ) → S (n + 1) → S n) (Φ : QICNLean.ProjectiveHistories p → E) : Prop :=
  ∀ (t : ℕ) (f : S t → E), ∃ x : QICNLean.ProjectiveHistories p, Φ x ≠ f (x.val t)

/-- Telescoping distance bound for E1 increments: `dist (φ m x_m) (φ n x_n) ≤ ∑_{k=n}^{m-1} a_k`. -/
private theorem e1_telescope_dist {S : ℕ → Type u} {E : Type v} [MetricSpace E]
    {p : (n : ℕ) → S (n + 1) → S n} {φ : (t : ℕ) → S t → E} {a : ℕ → ℝ}
    (hE1 : SatisfiesE1 p φ a) (x : QICNLean.ProjectiveHistories p) (n d : ℕ) :
    dist (φ (n + d) (x.val (n + d))) (φ n (x.val n)) ≤
      ∑ k ∈ Finset.range d, a (n + k) := by
  induction d with
  | zero => simp
  | succ k ih =>
    have hstep := hE1.2.2 x (n + k)
    have htri := dist_triangle (φ (n + k + 1) (x.val (n + k + 1)))
      (φ (n + k) (x.val (n + k))) (φ n (x.val n))
    rw [Finset.sum_range_succ]
    have heq : n + (k + 1) = n + k + 1 := by omega
    rw [heq]
    linarith

/-- E1 guarantees existence, uniqueness, and uniform tail error `A_n = ∑' k, a (n + k)`. -/
theorem e1_limit_exists_unique {S : ℕ → Type u} {E : Type v} [MetricSpace E] [CompleteSpace E]
    {p : (n : ℕ) → S (n + 1) → S n} {φ : (t : ℕ) → S t → E} {a : ℕ → ℝ}
    (hE1 : SatisfiesE1 p φ a) :
    ∃! Φ : QICNLean.ProjectiveHistories p → E,
      (∀ x, Tendsto (fun t => φ t (x.val t)) atTop (𝓝 (Φ x))) ∧
      (∀ x n, dist (Φ x) (φ n (x.val n)) ≤ ∑' k : ℕ, a (n + k)) := by
  have hcauchy : ∀ x : QICNLean.ProjectiveHistories p,
      CauchySeq (fun t => φ t (x.val t)) := by
    intro x
    rw [Metric.cauchySeq_iff]
    intro ε hε
    have htail0 : Tendsto (fun N => ∑' k : ℕ, a (N + k)) atTop (𝓝 0) := by
      have hsum_tend := hE1.2.1.hasSum.tendsto_sum_nat
      have hsub : Tendsto (fun N => (∑' k, a k) - ∑ k ∈ Finset.range N, a k) atTop (𝓝 0) := by
        simpa using (tendsto_const_nhds (x := ∑' k, a k)).sub hsum_tend
      have heq : (fun N => ∑' k : ℕ, a (N + k)) =
          fun N => (∑' k, a k) - ∑ k ∈ Finset.range N, a k := by
        funext N
        have hs := hE1.2.1.sum_add_tsum_nat_add N
        have hcomm : (∑' k : ℕ, a (N + k)) = ∑' k : ℕ, a (k + N) := by
          congr 1; funext k; rw [Nat.add_comm]
        rw [hcomm]; linarith
      rwa [heq]
    obtain ⟨N, hN⟩ := Metric.tendsto_atTop.mp htail0 ε hε
    refine ⟨N, fun m hm n hn => ?_⟩
    have hbd_N : ∑' k : ℕ, a (N + k) < ε := by
      have h1 := hN N le_rfl
      rw [Real.dist_eq, sub_zero, abs_of_nonneg (tsum_nonneg fun k => hE1.1 (N + k))] at h1
      exact h1
    have hshift : Summable fun k : ℕ => a (N + k) := by
      have h1 := (summable_nat_add_iff N).mpr hE1.2.1
      simpa only [Nat.add_comm] using h1
    have hdiff_le : ∀ {p1 p2 : ℕ}, N ≤ p1 → p1 ≤ p2 →
        dist (φ p2 (x.val p2)) (φ p1 (x.val p1)) ≤ ∑' k : ℕ, a (N + k) := by
      intro p1 p2 hp1 hp12
      have htel := e1_telescope_dist hE1 x p1 (p2 - p1)
      rw [show p1 + (p2 - p1) = p2 by omega] at htel
      have hshift_p1 : Summable fun k : ℕ => a (p1 + k) := by
        have h1 := (summable_nat_add_iff p1).mpr hE1.2.1
        simpa only [Nat.add_comm] using h1
      have hle1 : (∑ k ∈ Finset.range (p2 - p1), a (p1 + k)) ≤ ∑' k : ℕ, a (p1 + k) :=
        hshift_p1.sum_le_tsum _ fun k _ => hE1.1 (p1 + k)
      have hle2 : (∑' k : ℕ, a (p1 + k)) ≤ ∑' k : ℕ, a (N + k) := by
        have hsplit := hshift.sum_add_tsum_nat_add (p1 - N)
        have hnn : 0 ≤ ∑ k ∈ Finset.range (p1 - N), a (N + k) :=
          Finset.sum_nonneg fun k _ => hE1.1 (N + k)
        have htail_eq : (∑' k : ℕ, a (N + (k + (p1 - N)))) = ∑' k : ℕ, a (p1 + k) := by
          congr 1; funext k; congr 1; omega
        rw [htail_eq] at hsplit
        linarith
      exact (htel.trans hle1).trans hle2
    rcases le_total m n with hmn | hnm
    · rw [dist_comm]; exact (hdiff_le hm hmn).trans_lt hbd_N
    · exact (hdiff_le hn hnm).trans_lt hbd_N
  choose Φ hΦ using fun x => cauchySeq_tendsto_of_complete (hcauchy x)
  have htail_bd : ∀ x n, dist (Φ x) (φ n (x.val n)) ≤ ∑' k : ℕ, a (n + k) := by
    intro x n
    have hshift : Summable fun k : ℕ => a (n + k) := by
      have h1 := (summable_nat_add_iff n).mpr hE1.2.1
      simpa only [Nat.add_comm] using h1
    have htend_d : Tendsto (fun d : ℕ => dist (φ (n + d) (x.val (n + d))) (φ n (x.val n)))
        atTop (𝓝 (dist (Φ x) (φ n (x.val n)))) := by
      have hsub : Tendsto (fun d : ℕ => φ (n + d) (x.val (n + d))) atTop (𝓝 (Φ x)) :=
        (hΦ x).comp (tendsto_atTop_mono (f := fun d : ℕ => d)
          (fun d => Nat.le_add_left d n) tendsto_id)
      exact hsub.dist tendsto_const_nhds
    refine le_of_tendsto htend_d (Eventually.of_forall fun d => ?_)
    exact (e1_telescope_dist hE1 x n d).trans
      (hshift.sum_le_tsum (Finset.range d) fun k _ => hE1.1 (n + k))
  refine ⟨Φ, ⟨hΦ, htail_bd⟩, fun Ψ ⟨hΨ, _⟩ => ?_⟩
  funext x
  exact tendsto_nhds_unique (hΨ x) (hΦ x)

/-- Prefix sum of the alternating harmonic series `∑_{k=0}^{n-1} (-1)^k / (k + 1)`. -/
def altHarmonic (n : ℕ) : ℝ :=
  ∑ k ∈ Finset.range n, ((-1 : ℝ) ^ k) / ((k : ℝ) + 1)

theorem altHarmonic_converges_without_summable_majorant :
    (∃ L : ℝ, Tendsto altHarmonic atTop (𝓝 L)) ∧
    ¬ ∃ a : ℕ → ℝ, Summable a ∧ ∀ n : ℕ, |altHarmonic (n + 1) - altHarmonic n| ≤ a n := by
  let ev : ℕ → ℝ := fun m => altHarmonic (2 * m)
  let od : ℕ → ℝ := fun m => altHarmonic (2 * m + 1)
  have hev_step : ∀ m : ℕ, ev (m + 1) = ev m + (1 / ((2 * m : ℝ) + 1) - 1 / ((2 * m : ℝ) + 2)) := by
    intro m
    dsimp only [ev, altHarmonic]
    rw [show 2 * (m + 1) = 2 * m + 1 + 1 by omega, Finset.sum_range_succ, Finset.sum_range_succ]
    have hpow1 : (-1 : ℝ) ^ (2 * m) = 1 := by rw [pow_mul]; norm_num
    have hpow2 : (-1 : ℝ) ^ (2 * m + 1) = -1 := by rw [pow_succ, hpow1]; norm_num
    rw [hpow1, hpow2]; push_cast; ring
  have hod_step : ∀ m : ℕ, od (m + 1) = od m - (1 / ((2 * m : ℝ) + 2) - 1 / ((2 * m : ℝ) + 3)) := by
    intro m
    dsimp only [od, altHarmonic]
    rw [show 2 * (m + 1) + 1 = 2 * m + 1 + 1 + 1 by omega,
      Finset.sum_range_succ, Finset.sum_range_succ]
    have hpow1 : (-1 : ℝ) ^ (2 * m + 1) = -1 := by
      rw [pow_succ, pow_mul]; norm_num
    have hpow2 : (-1 : ℝ) ^ (2 * m + 1 + 1) = 1 := by rw [pow_succ, hpow1]; norm_num
    rw [hpow1, hpow2]; push_cast; ring
  have hgap : ∀ m : ℕ, od m = ev m + 1 / ((2 * m : ℝ) + 1) := by
    intro m
    dsimp only [od, ev, altHarmonic]
    rw [Finset.sum_range_succ]
    have hpow : (-1 : ℝ) ^ (2 * m) = 1 := by rw [pow_mul]; norm_num
    rw [hpow]; push_cast; ring
  have hev_mono : Monotone ev := monotone_nat_of_le_succ fun m => by
    rw [hev_step m]
    have hle : 1 / ((2 * m : ℝ) + 2) ≤ 1 / ((2 * m : ℝ) + 1) :=
      one_div_le_one_div_of_le (by positivity) (by linarith)
    linarith
  have hod_anti : Antitone od := antitone_nat_of_succ_le fun m => by
    rw [hod_step m]
    have hle : 1 / ((2 * m : ℝ) + 3) ≤ 1 / ((2 * m : ℝ) + 2) :=
      one_div_le_one_div_of_le (by positivity) (by linarith)
    linarith
  have hev_le_one : ∀ m : ℕ, ev m ≤ 1 := fun m => by
    have h1 : ev m ≤ od m := by
      rw [hgap m]; linarith [show (0 : ℝ) < 1 / ((2 * m : ℝ) + 1) by positivity]
    have h2 : od m ≤ od 0 := hod_anti (Nat.zero_le m)
    have h3 : od 0 = 1 := by simp [od, altHarmonic]
    linarith
  let L : ℝ := sSup (Set.range ev)
  have hbdd : BddAbove (Set.range ev) := ⟨1, by rintro _ ⟨m, rfl⟩; exact hev_le_one m⟩
  have hne : (Set.range ev).Nonempty := ⟨ev 0, ⟨0, rfl⟩⟩
  have hev_tend : Tendsto ev atTop (𝓝 L) := by
    rw [Metric.tendsto_atTop]
    intro ε hε
    obtain ⟨_, ⟨M, rfl⟩, hM⟩ := exists_lt_of_lt_csSup hne (sub_lt_self L hε)
    refine ⟨M, fun m hm => ?_⟩
    have hge : ev M ≤ ev m := hev_mono hm
    have hle : ev m ≤ L := le_csSup hbdd ⟨m, rfl⟩
    rw [Real.dist_eq, abs_lt]
    exact ⟨by linarith, by linarith⟩
  have hinv_zero : Tendsto (fun m : ℕ => 1 / ((2 * m : ℝ) + 1)) atTop (𝓝 0) := by
    rw [Metric.tendsto_atTop]
    intro ε hε
    obtain ⟨M, hM⟩ := exists_nat_gt (1 / ε)
    refine ⟨M, fun m hm => ?_⟩
    have hpos : (0 : ℝ) < (2 * m : ℝ) + 1 := by positivity
    rw [Real.dist_eq, sub_zero, abs_of_pos (one_div_pos.mpr hpos)]
    have hm1 : (1 / ε) < (2 * m : ℝ) + 1 := by
      have : (M : ℝ) ≤ (m : ℝ) := by exact_mod_cast hm
      linarith
    exact (div_lt_iff₀ hpos).mpr ((div_lt_iff₀ hε).mp hm1 |>.trans_eq (mul_comm _ _))
  have hod_tend : Tendsto od atTop (𝓝 L) := by
    have hfun : od = fun m => ev m + 1 / ((2 * m : ℝ) + 1) := funext hgap
    rw [hfun]
    simpa [add_zero] using hev_tend.add hinv_zero
  constructor
  · refine ⟨L, Metric.tendsto_atTop.mpr fun ε hε => ?_⟩
    obtain ⟨Ne, hNe⟩ := Metric.tendsto_atTop.mp hev_tend ε hε
    obtain ⟨No, hNo⟩ := Metric.tendsto_atTop.mp hod_tend ε hε
    refine ⟨2 * max Ne No + 1, fun n hn => ?_⟩
    have hhalf_e : Ne ≤ n / 2 := by omega
    have hhalf_o : No ≤ n / 2 := by omega
    by_cases hpar : n % 2 = 0
    · have heqn : n = 2 * (n / 2) := by omega
      rw [heqn]; exact hNe (n / 2) hhalf_e
    · have heqn : n = 2 * (n / 2) + 1 := by omega
      rw [heqn]; exact hNo (n / 2) hhalf_o
  · rintro ⟨a, ha_sum, hdom⟩
    have hharm_sum : Summable (fun n : ℕ => (1 : ℝ) / ((n : ℝ) + 1)) := by
      refine Summable.of_nonneg_of_le (fun _ => by positivity) (fun n => ?_) ha_sum
      have hstep : altHarmonic (n + 1) - altHarmonic n = ((-1 : ℝ) ^ n) / ((n : ℝ) + 1) := by
        unfold altHarmonic; rw [Finset.sum_range_succ]; ring
      have habs : |altHarmonic (n + 1) - altHarmonic n| = (1 : ℝ) / ((n : ℝ) + 1) := by
        rw [hstep, abs_div, abs_pow, abs_neg, abs_one, one_pow,
          abs_of_pos (by positivity : (0 : ℝ) < (n : ℝ) + 1)]
      rw [← habs]; exact hdom n
    apply not_summable_harmonic
    rw [← summable_nat_add_iff 1]
    have hfun : (fun n : ℕ => if n + 1 = 0 then (0 : ℝ) else (1 : ℝ) / ((n + 1 : ℕ) : ℝ)) =
        fun n : ℕ => (1 : ℝ) / ((n : ℝ) + 1) := by
      funext n; simp
    rwa [hfun]

/-- Target `basecore:theorem:thm-e1-necessary`: E1 guarantees unique limit existence with
uniform tail error, while absolute summability is NOT necessary for convergence in general. -/
theorem thm_e1_necessary {S : ℕ → Type u} {E : Type v} [MetricSpace E] [CompleteSpace E]
    (p : (n : ℕ) → S (n + 1) → S n) (φ : (t : ℕ) → S t → E) (a : ℕ → ℝ) :
    (SatisfiesE1 p φ a →
      ∃! Φ : QICNLean.ProjectiveHistories p → E,
        (∀ x, Tendsto (fun t => φ t (x.val t)) atTop (𝓝 (Φ x))) ∧
        (∀ x n, dist (Φ x) (φ n (x.val n)) ≤ ∑' k : ℕ, a (n + k))) ∧
    ((∃ L : ℝ, Tendsto altHarmonic atTop (𝓝 L)) ∧
      ¬ ∃ maj : ℕ → ℝ, Summable maj ∧ ∀ n : ℕ, |altHarmonic (n + 1) - altHarmonic n| ≤ maj n) :=
  ⟨e1_limit_exists_unique, altHarmonic_converges_without_summable_majorant⟩

/-- Target `basecore:theorem:thm-e2-necessary`: E2 excludes single-cut factorized readouts,
E0 + E1 alone do NOT imply E2 (constant family witness on any inverse limit), while the
ternary realization satisfies E0, E1, and E2 simultaneously. -/
theorem thm_e2_necessary {S : ℕ → Type u} {E : Type v} [MetricSpace E]
    (p : (n : ℕ) → S (n + 1) → S n) (e₀ : E) :
    let φConst : (t : ℕ) → S t → E := fun _ _ => e₀
    let ΦConst : QICNLean.ProjectiveHistories p → E := fun _ => e₀
    SatisfiesE1 p φConst (fun _ => 0) ∧
    (∀ x, Tendsto (fun t => φConst t (x.val t)) atTop (𝓝 (ΦConst x))) ∧
    ¬ SatisfiesE2 p ΦConst ∧
    (∀ t (g : (Fin (t + 1) → Bool) → ℝ), ∃ b : Tape, ternaryReadout b ≠ g (tapePrefix t b)) := by
  intro φConst ΦConst
  refine ⟨⟨fun _ => le_rfl, summable_zero, fun _ _ => by simp [φConst]⟩,
    fun _ => tendsto_const_nhds, fun hE2 => ?_, ternary_E2_nonfactorization⟩
  obtain ⟨x, hx⟩ := hE2 0 (fun _ => e₀)
  exact hx rfl

/-- Target `basecore:proposition:prop-exact-e1-obstruction`: exact stagewise compatibility
`φ_{t+1}(p_{t+1} x) = φ_t(p_t x)` forces every reading to equal `φ_0(p_0 x)`, hence the limit
equals `φ_0 ∘ p_0` and CANNOT satisfy E2 (including on any restricted nonempty domain `D`). -/
theorem prop_exact_e1_obstruction {S : ℕ → Type u} {E : Type v} [MetricSpace E]
    (p : (n : ℕ) → S (n + 1) → S n) (φ : (t : ℕ) → S t → E)
    (hexact : ∀ (x : QICNLean.ProjectiveHistories p) (t : ℕ),
      φ (t + 1) (x.val (t + 1)) = φ t (x.val t)) :
    (∀ (x : QICNLean.ProjectiveHistories p) (t : ℕ), φ t (x.val t) = φ 0 (x.val 0)) ∧
    (∀ (Φ : QICNLean.ProjectiveHistories p → E),
      (∀ x, Tendsto (fun t => φ t (x.val t)) atTop (𝓝 (Φ x))) →
      (∀ x, Φ x = φ 0 (x.val 0)) ∧ ¬ SatisfiesE2 p Φ) := by
  have hconst : ∀ (x : QICNLean.ProjectiveHistories p) (t : ℕ),
      φ t (x.val t) = φ 0 (x.val 0) := by
    intro x t
    induction t with
    | zero => rfl
    | succ m ih => exact (hexact x m).trans ih
  refine ⟨hconst, fun Φ hΦ => ?_⟩
  have hEq : ∀ x, Φ x = φ 0 (x.val 0) := by
    intro x
    have ht1 : Tendsto (fun t => φ t (x.val t)) atTop (𝓝 (φ 0 (x.val 0))) := by
      have hf : (fun t => φ t (x.val t)) = fun _ => φ 0 (x.val 0) := funext (hconst x)
      rw [hf]; exact tendsto_const_nhds
    exact tendsto_nhds_unique (hΦ x) ht1
  refine ⟨hEq, fun hE2 => ?_⟩
  obtain ⟨x, hx⟩ := hE2 0 (φ 0)
  exact hx (hEq x)

end RegimeAxioms

/-! ## Section 2: Targets `prop-transport-control` & `phenomenology-inherits-rigidity-l586` -/

section TransportControls

/-- Target `basecore:proposition:prop-transport-control`: preserving an identity domain as a set
does NOT guarantee equal values of a common readout on transported states (both concrete `{0,1}`
swap witness and general theorem on any nontrivial domain with injective readout). -/
theorem prop_transport_control :
    (let h : Bool → Bool := Bool.not
     let F : Bool → Bool := id
     h '' Set.univ = Set.univ ∧ ∀ x : Bool, F (h x) ≠ F x) ∧
    (∀ {Z E : Type u} [Nontrivial Z] (h : Z ≃ Z) (F : Z → E),
      Function.Injective F → (∃ x : Z, h x ≠ x) →
      h '' Set.univ = Set.univ ∧ ∃ x : Z, F (h x) ≠ F x) := by
  refine ⟨?_, ?_⟩
  · refine ⟨?_, fun x => by cases x <;> decide⟩
    ext b
    simp only [Set.mem_image, Set.mem_univ, true_and, iff_true]
    exact ⟨!b, Bool.not_not b⟩
  · intro Z E _ h F hFinj ⟨x, hx⟩
    exact ⟨Set.image_univ_of_surjective h.surjective, ⟨x, fun heq => hx (hFinj heq)⟩⟩

/-- Target `basecore:phenomenology-inherits-rigidity-l586`: an assignment restricted from
a common readout `F` under an audited intervention class satisfying the zero-displacement branch
inherits exact invariance `F (h θ x) = F x`; setwise invariance alone does not supply it. -/
theorem lem_phenomenology_inherits_rigidity {Z E Θ : Type u} [MetricSpace Z]
    (X : Set Z) (F : Z → E) (h : Θ → Z → Z)
    (hzero : ∀ θ : Θ, ∀ x ∈ X, dist x (h θ x) = 0) :
    (∀ θ : Θ, ∀ x ∈ X, F (h θ x) = F x) ∧
    (∃ (hSwap : Bool → Bool) (FId : Bool → Bool),
      hSwap '' Set.univ = Set.univ ∧ ∀ b : Bool, FId (hSwap b) ≠ FId b) := by
  refine ⟨fun θ x hx => ?_, ⟨Bool.not, id, prop_transport_control.{0}.1⟩⟩
  have heq : x = h θ x := dist_eq_zero.mp (hzero θ x hx)
  rw [← heq]

end TransportControls

/-! ## Section 3: Targets `thm-phenomenological-instability`, `thm-universal-intensity-bound`,
`thm-null-simulation-lower-bound`, and `thm-null-closure-by-non-alternatives` -/

section NullRegimeClosure

/-- Target `basecore:theorem:thm-phenomenological-instability`: for a separated witness pair
`(z₀, z₁) ∈ W` with `dist z₀ z₁ = ε > 0` and lower constant `C > 0`, joint exact nullity is
impossible, `max_i dist (Φ z_i) nullPhi ≥ C * ε / 2`, and anchoring one endpoint at `nullPhi`
forces `dist ≥ C * ε` on the other. -/
theorem thm_phenomenological_instability {Z E : Type u} [MetricSpace Z] [MetricSpace E]
    (W : Set (Z × Z)) (Φ : Z → E) (nullPhi : E) {C ε : ℝ} (hC : 0 < C) (hε : 0 < ε)
    (hlower : ∀ p ∈ W, C * dist p.1 p.2 ≤ dist (Φ p.1) (Φ p.2))
    {z₀ z₁ : Z} (hW : (z₀, z₁) ∈ W) (hdist : dist z₀ z₁ = ε) :
    ¬ (Φ z₀ = nullPhi ∧ Φ z₁ = nullPhi) ∧
    C * ε / 2 ≤ max (dist (Φ z₀) nullPhi) (dist (Φ z₁) nullPhi) ∧
    (Φ z₀ = nullPhi → C * ε ≤ dist (Φ z₁) nullPhi) ∧
    (Φ z₁ = nullPhi → C * ε ≤ dist (Φ z₀) nullPhi) := by
  have hsep : C * ε ≤ dist (Φ z₀) (Φ z₁) := by
    have h1 := hlower (z₀, z₁) hW; rwa [hdist] at h1
  have hpos : 0 < C * ε := mul_pos hC hε
  refine ⟨fun ⟨h0, h1⟩ => ?_, ?_, fun h0 => ?_, fun h1 => ?_⟩
  · rw [h0, h1, dist_self] at hsep; linarith
  · have htri : dist (Φ z₀) (Φ z₁) ≤ dist (Φ z₀) nullPhi + dist (Φ z₁) nullPhi := by
      rw [dist_comm (Φ z₁) nullPhi]; exact dist_triangle (Φ z₀) nullPhi (Φ z₁)
    have h1 : dist (Φ z₀) nullPhi ≤ max (dist (Φ z₀) nullPhi) (dist (Φ z₁) nullPhi) :=
      le_max_left _ _
    have h2 : dist (Φ z₁) nullPhi ≤ max (dist (Φ z₀) nullPhi) (dist (Φ z₁) nullPhi) :=
      le_max_right _ _
    linarith
  · rw [h0, dist_comm] at hsep; exact hsep
  · rw [h1] at hsep; exact hsep

/-- Relative lower gap `ι_{A₀}(e) = inf {dist e f | f ∈ A₀ ∧ f < e}`
(`def:structural-intensity`). -/
def relLowerGap {E : Type u} [MetricSpace E] [PartialOrder E] (A₀ : Set E) (e : E) : ℝ :=
  sInf {r : ℝ | ∃ f ∈ A₀, f < e ∧ r = dist e f}

/-- Global lower gap `ι(e) = inf {dist e f | f < e}`. -/
def globalLowerGap {E : Type u} [MetricSpace E] [PartialOrder E] (e : E) : ℝ :=
  sInf {r : ℝ | ∃ f : E, f < e ∧ r = dist e f}

/-- Target `basecore:theorem:thm-universal-intensity-bound`: under a null anchor in a metric
poset with bottom `nullPhi`, the other image `e` is the unique positive member of `A` and obeys
`relLowerGap A₀ e = dist e nullPhi ≥ C * ε > 0`; without the anchor only `C * ε / 2` follows;
and on `[0, 1]` the global gap at `1` is `0` despite relative gap `1` in `{0, 1}`. -/
theorem thm_universal_intensity_bound {Z E : Type u}
    [MetricSpace Z] [MetricSpace E] [PartialOrder E]
    (W : Set (Z × Z)) (Φ : Z → E) (nullPhi : E) (hbot : ∀ e : E, nullPhi ≤ e)
    {C ε : ℝ} (hC : 0 < C) (hε : 0 < ε)
    (hlower : ∀ p ∈ W, C * dist p.1 p.2 ≤ dist (Φ p.1) (Φ p.2))
    {z₀ z₁ : Z} (hW : (z₀, z₁) ∈ W) (hdist : dist z₀ z₁ = ε) :
    let A : Set E := {Φ z₀, Φ z₁} \ {nullPhi}
    let A₀ : Set E := A ∪ {nullPhi}
    (Φ z₀ = nullPhi →
      A = {Φ z₁} ∧
      relLowerGap A₀ (Φ z₁) = dist (Φ z₁) nullPhi ∧
      C * ε ≤ relLowerGap A₀ (Φ z₁)) ∧
    (C * ε / 2 ≤ max (dist (Φ z₀) nullPhi) (dist (Φ z₁) nullPhi)) ∧
    (let u0 : Set.Icc (0 : ℝ) 1 := ⟨0, le_rfl, zero_le_one⟩
     let u1 : Set.Icc (0 : ℝ) 1 := ⟨1, zero_le_one, le_rfl⟩
     relLowerGap ({u0, u1} : Set (Set.Icc (0 : ℝ) 1)) u1 = 1 ∧
     globalLowerGap u1 = 0) := by
  intro A A₀
  have hinst := thm_phenomenological_instability W Φ nullPhi hC hε hlower hW hdist
  refine ⟨fun h0 => ?_, hinst.2.1, ?_⟩
  · have hge : C * ε ≤ dist (Φ z₁) nullPhi := hinst.2.2.1 h0
    have hne : Φ z₁ ≠ nullPhi := fun h1 => hinst.1 ⟨h0, h1⟩
    have hA_eq : A = {Φ z₁} := by
      ext e
      simp only [A, Set.mem_sdiff, Set.mem_insert_iff, Set.mem_singleton_iff]
      constructor
      · rintro ⟨rfl | rfl, he⟩
        · exact absurd h0 he
        · rfl
      · rintro rfl; exact ⟨Or.inr rfl, hne⟩
    have hA0_eq : A₀ = {Φ z₁, nullPhi} := by
      ext e; simp [A₀, hA_eq, or_comm]
    have hset : {r : ℝ | ∃ f ∈ A₀, f < Φ z₁ ∧ r = dist (Φ z₁) f} = {dist (Φ z₁) nullPhi} := by
      ext r
      simp only [hA0_eq, Set.mem_setOf_eq, Set.mem_insert_iff, Set.mem_singleton_iff]
      constructor
      · rintro ⟨f, rfl | rfl, hlt, rfl⟩
        · exact absurd hlt (lt_irrefl _)
        · rfl
      · rintro rfl
        exact ⟨nullPhi, Or.inr rfl, lt_of_le_of_ne (hbot (Φ z₁)) hne.symm, rfl⟩
    have hgap_eq : relLowerGap A₀ (Φ z₁) = dist (Φ z₁) nullPhi := by
      unfold relLowerGap; rw [hset, csInf_singleton]
    exact ⟨hA_eq, hgap_eq, by linarith⟩
  · intro u0 u1
    have hlt01 : u0 < u1 := by change (0 : ℝ) < 1; norm_num
    have hrel_set : {r : ℝ | ∃ f ∈ ({u0, u1} : Set (Set.Icc (0 : ℝ) 1)), f < u1 ∧ r = dist u1 f} =
        {(1 : ℝ)} := by
      ext r
      simp only [Set.mem_setOf_eq, Set.mem_insert_iff, Set.mem_singleton_iff]
      constructor
      · rintro ⟨f, rfl | rfl, hlt, rfl⟩
        · change |(1 : ℝ) - 0| = 1; norm_num
        · exact absurd hlt (lt_irrefl _)
      · rintro rfl
        exact ⟨u0, Or.inl rfl, hlt01, by change (1 : ℝ) = |(1 : ℝ) - 0|; norm_num⟩
    have hrel1 : relLowerGap ({u0, u1} : Set (Set.Icc (0 : ℝ) 1)) u1 = 1 := by
      unfold relLowerGap; rw [hrel_set, csInf_singleton]
    have hglob0 : globalLowerGap u1 = 0 := by
      unfold globalLowerGap
      let S := {r : ℝ | ∃ f : Set.Icc (0 : ℝ) 1, f < u1 ∧ r = dist u1 f}
      have hSne : S.Nonempty := ⟨dist u1 u0, u0, hlt01, rfl⟩
      have hSbdd : BddBelow S := ⟨0, by rintro r ⟨f, _, rfl⟩; exact dist_nonneg⟩
      apply le_antisymm
      · refine le_of_forall_pos_le_add fun ε hε => ?_
        rw [zero_add]
        let t : ℝ := max 0 (1 - ε / 2)
        have ht0 : 0 ≤ t := le_max_left _ _
        have ht1 : t < 1 := max_lt zero_lt_one (by linarith)
        let f : Set.Icc (0 : ℝ) 1 := ⟨t, ht0, ht1.le⟩
        have hmem : dist u1 f ∈ S := ⟨f, ht1, rfl⟩
        have hle_inf : sInf S ≤ dist u1 f := csInf_le hSbdd hmem
        have hdf : dist u1 f ≤ ε := by
          change |(1 : ℝ) - t| ≤ ε
          rw [abs_of_nonneg (by linarith)]
          have h1 : 1 - ε / 2 ≤ t := le_max_right _ _
          linarith
        exact hle_inf.trans hdf
      · exact le_csInf hSne fun r ⟨f, _, hr⟩ => hr ▸ dist_nonneg
    exact ⟨hrel1, hglob0⟩

/-- Target `basecore:theorem:thm-null-simulation-lower-bound`: for
`F(b) = ∑_{j ≥ 0} 2 b_j / 3^{j+1}` and any decoder `g` observing bits `0..N`, the sharp minimax
scalar error equals `1 / (2 * 3^{N+1})`, attained by `g_*(s) = ternaryStage N s + 1/(2*3^{N+1})`,
and tends to `0` as `N → ∞`. -/
theorem thm_null_simulation_lower_bound (N : ℕ) :
    let gStar : (Fin (N + 1) → Bool) → ℝ :=
      fun s => ternaryStage N s + 1 / (2 * (3 : ℝ) ^ (N + 1))
    (∀ g : (Fin (N + 1) → Bool) → ℝ,
      ∃ b : Tape, 1 / (2 * (3 : ℝ) ^ (N + 1)) ≤ |ternaryReadout b - g (tapePrefix N b)|) ∧
    (∀ b : Tape, |ternaryReadout b - gStar (tapePrefix N b)| ≤ 1 / (2 * (3 : ℝ) ^ (N + 1))) ∧
    (|ternaryReadout tapeZero - gStar (tapePrefix N tapeZero)| = 1 / (2 * (3 : ℝ) ^ (N + 1))) ∧
    Tendsto (fun n : ℕ => 1 / (2 * (3 : ℝ) ^ (n + 1))) atTop (𝓝 0) := by
  intro gStar
  have htail_diff : ∀ b : Tape,
      0 ≤ ternaryReadout b - ternaryStage N (tapePrefix N b) ∧
      ternaryReadout b - ternaryStage N (tapePrefix N b) ≤ (1 / 3 : ℝ) ^ (N + 1) := by
    intro b
    have hsplit := (ternaryTerm_summable b.bits).sum_add_tsum_nat_add (N + 1)
    have hfin : (∑ k ∈ Finset.range (N + 1),
        (if b.bits k then (2 : ℝ) else 0) * ((1 / 3 : ℝ) ^ (k + 1))) =
        ternaryStage N (tapePrefix N b) := by
      unfold ternaryStage tapePrefix
      exact (Fin.sum_univ_eq_sum_range
        (fun k => (if b.bits k then (2 : ℝ) else 0) * ((1 / 3 : ℝ) ^ (k + 1))) (N + 1)).symm
    have hnn : 0 ≤ ternaryReadout b - ternaryStage N (tapePrefix N b) := by
      unfold ternaryReadout ternaryCode
      have htsum_nn : 0 ≤ ∑' n : ℕ, (if b.bits (n + (N + 1)) then (2 : ℝ) else 0) *
          ((1 / 3 : ℝ) ^ (n + (N + 1) + 1)) := tsum_nonneg fun _ => by split_ifs <;> positivity
      linarith
    have habs := (ternary_tail_exact N).1 b
    rw [abs_of_nonneg hnn] at habs
    exact ⟨hnn, habs⟩
  have hinv_eq : (1 / 3 : ℝ) ^ (N + 1) = 1 / (3 : ℝ) ^ (N + 1) := by
    rw [one_div_pow]
  have hhalf_eq : (1 / 3 : ℝ) ^ (N + 1) / 2 = 1 / (2 * (3 : ℝ) ^ (N + 1)) := by
    rw [hinv_eq, div_div, mul_comm]
  have hzero_val : ternaryReadout tapeZero = 0 := by
    unfold ternaryReadout ternaryCode tapeZero; simp
  have hzero_stage : ternaryStage N (tapePrefix N tapeZero) = 0 := by
    unfold ternaryStage tapePrefix tapeZero; simp
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro g
    let b0 : Tape := tapeZero
    let b1 : Tape := ⟨fun k => decide (N + 1 ≤ k)⟩
    have hpref : tapePrefix N b0 = tapePrefix N b1 := by
      funext j
      have hlt : ¬ N + 1 ≤ j.val := by omega
      simp [tapePrefix, b0, b1, tapeZero, hlt]
    have hb1_diff :
        ternaryReadout b1 - ternaryStage N (tapePrefix N b1) = (1 / 3 : ℝ) ^ (N + 1) := by
      have hsplit := (ternaryTerm_summable b1.bits).sum_add_tsum_nat_add (N + 1)
      have hfin : (∑ k ∈ Finset.range (N + 1),
          (if b1.bits k then (2 : ℝ) else 0) * ((1 / 3 : ℝ) ^ (k + 1))) =
          ternaryStage N (tapePrefix N b1) := by
        unfold ternaryStage tapePrefix
        exact (Fin.sum_univ_eq_sum_range
          (fun k => (if b1.bits k then (2 : ℝ) else 0) * ((1 / 3 : ℝ) ^ (k + 1))) (N + 1)).symm
      have htail1 : (∑' n : ℕ, (if b1.bits (n + (N + 1)) then (2 : ℝ) else 0) *
          ((1 / 3 : ℝ) ^ (n + (N + 1) + 1))) = (1 / 3 : ℝ) ^ (N + 1) := by
        have htrue : ∀ n : ℕ, b1.bits (n + (N + 1)) = true := fun n => by
          dsimp only [b1]; simp
        simp only [htrue, ↓reduceIte]
        exact ternaryTail_sum (N + 1)
      unfold ternaryReadout ternaryCode; linarith
    have hb1_val : ternaryReadout b1 = (1 / 3 : ℝ) ^ (N + 1) := by
      rw [← hpref, hzero_stage, sub_zero] at hb1_diff; exact hb1_diff
    by_cases h0 : 1 / (2 * (3 : ℝ) ^ (N + 1)) ≤ |ternaryReadout b0 - g (tapePrefix N b0)|
    · exact ⟨b0, h0⟩
    · refine ⟨b1, ?_⟩
      rw [← hpref]
      have htri : |ternaryReadout b1 - ternaryReadout b0| ≤
          |ternaryReadout b1 - g (tapePrefix N b0)| +
          |ternaryReadout b0 - g (tapePrefix N b0)| := by
        have h1 := abs_sub_le (ternaryReadout b1) (g (tapePrefix N b0)) (ternaryReadout b0)
        rw [abs_sub_comm (g (tapePrefix N b0)) (ternaryReadout b0)] at h1
        exact h1
      rw [hb1_val, hzero_val, sub_zero, abs_of_pos (by positivity)] at htri
      rw [hb1_val]
      rw [show ternaryReadout b0 = 0 from hzero_val] at h0
      linarith
  · intro b
    obtain ⟨h0, h1⟩ := htail_diff b
    dsimp only [gStar]
    rw [abs_le]
    constructor <;> linarith [hhalf_eq]
  · dsimp only [gStar]
    rw [hzero_val, hzero_stage, zero_add, zero_sub, abs_neg, abs_of_pos (by positivity)]
  · have hgeom : Tendsto (fun n : ℕ => ((1 / 6 : ℝ) * (1 / 3 : ℝ) ^ n)) atTop (𝓝 0) := by
      simpa using (tendsto_pow_atTop_nhds_zero_of_lt_one (r := (1 / 3 : ℝ))
        (by norm_num) (by norm_num)).const_mul (1 / 6 : ℝ)
    have hfun : (fun n : ℕ => 1 / (2 * (3 : ℝ) ^ (n + 1))) =
        fun n => (1 / 6 : ℝ) * (1 / 3 : ℝ) ^ n := by
      funext n; rw [pow_succ', one_div_pow]; ring
    rwa [hfun]

/-- Target `basecore:theorem:thm-null-closure-by-non-alternatives`: combines joint null
exclusion, minimal positive element of the finite witness set `A`, anchored unique positive
witness with relative gap `≥ C ε`, rigidity inheritance (`c_a * c_b * C` + infinite resistance
pullback + null anchor transport), and concrete circle-tower external null witness. -/
theorem thm_null_closure_by_non_alternatives {Z E : Type u}
    [MetricSpace Z] [MetricSpace E] [PartialOrder E]
    (W : Set (Z × Z)) (Φ : Z → E) (nullPhi : E) (hbot : ∀ e : E, nullPhi ≤ e)
    {C ε : ℝ} (hC : 0 < C) (hε : 0 < ε)
    (hlower : ∀ p ∈ W, C * dist p.1 p.2 ≤ dist (Φ p.1) (Φ p.2))
    {z₀ z₁ : Z} (hW : (z₀, z₁) ∈ W) (hdist : dist z₀ z₁ = ε) :
    let A : Set E := {Φ z₀, Φ z₁} \ {nullPhi}
    let A₀ : Set E := A ∪ {nullPhi}
    -- (1) Joint null exclusion, nonempty positive witness with minimal element, and `C ε / 2`
    (¬ (Φ z₀ = nullPhi ∧ Φ z₁ = nullPhi) ∧
      A.Nonempty ∧
      (∃ m ∈ A, ∀ y ∈ A, ¬ (y < m)) ∧
      C * ε / 2 ≤ max (dist (Φ z₀) nullPhi) (dist (Φ z₁) nullPhi)) ∧
    -- (2) Anchored unique positive witness and relative gap `≥ C ε`
    (Φ z₀ = nullPhi → A = {Φ z₁} ∧ C * ε ≤ relLowerGap A₀ (Φ z₁)) ∧
    -- (3) Rigidity inheritance under typed composition `Φ' = b ∘ Φ ∘ a`, null anchor transport,
    -- and infinite-resistance pullback (`thm:rigidity-inheritance`)
    (∀ {Z' E' : Type u} [MetricSpace Z'] [MetricSpace E']
      (a : Z' → Z) (b : E → E') (W' : Set (Z' × Z')) {ca cb : ℝ},
      0 < ca → 0 < cb →
      (∀ p ∈ W', (a p.1, a p.2) ∈ W) →
      (∀ p ∈ W', ca * dist p.1 p.2 ≤ dist (a p.1) (a p.2)) →
      (∀ p ∈ W', cb * dist (Φ (a p.1)) (Φ (a p.2)) ≤ dist (b (Φ (a p.1))) (b (Φ (a p.2)))) →
      (∀ p ∈ W', (ca * cb * C) * dist p.1 p.2 ≤ dist (b (Φ (a p.1))) (b (Φ (a p.2)))) ∧
      (∀ (nullPhi' : E'), b nullPhi = nullPhi' →
        ∀ (z₀' z₁' : Z'), (z₀', z₁') ∈ W' → Φ (a z₀') = nullPhi →
          b (Φ (a z₀')) = nullPhi' ∧
          (ca * cb * C) * dist z₀' z₁' ≤ dist (b (Φ (a z₁'))) nullPhi')) ∧
    (∀ {Z₁ Z₂ : Type u} [EMetricSpace Z₁] [EMetricSpace Z₂] {Ω₁ Ω₂ : Type v}
      (S_old : InterventionSector Z₁ Ω₁) (S_new : InterventionSector Z₂ Ω₂),
      (∀ δ₂ : Ω₂, S_new.cost δ₂ < ∞ → isPositiveWitness S_new δ₂ →
        ∃ δ₁ : Ω₁, S_old.cost δ₁ < ∞ ∧ isPositiveWitness S_old δ₁) →
      sectorMass S_old = ∞ → sectorMass S_new = ∞) ∧
    -- (4) Concrete external null witness (`ex:joint-external-null-witness`) at level `k`, `a = 1/4`
    (∀ k : ℕ,
      let β : ℝ := (1 / 3 : ℝ) ^ (k + 1)
      let x0 : JointCircleHistory k := ⟨circleZero, circleZero, tapeZero⟩
      let x1 : JointCircleHistory k := ⟨circleZero, wrapCircle (1 / 4), tapeZero⟩
      dist x0 x1 = β * (1 / 4) ∧
      dist (jointReadout k x1) (jointReadout k x0) = β * (1 / 4)) := by
  intro A A₀
  have hinst := thm_phenomenological_instability W Φ nullPhi hC hε hlower hW hdist
  have hbound := thm_universal_intensity_bound W Φ nullPhi hbot hC hε hlower hW hdist
  have hAne : A.Nonempty := by
    by_cases h0 : Φ z₀ = nullPhi
    · exact ⟨Φ z₁, ⟨Or.inr rfl, fun h1 => hinst.1 ⟨h0, h1⟩⟩⟩
    · exact ⟨Φ z₀, ⟨Or.inl rfl, h0⟩⟩
  have hmin : ∃ m ∈ A, ∀ y ∈ A, ¬ (y < m) := by
    by_cases h0 : Φ z₀ = nullPhi
    · refine ⟨Φ z₁, ⟨Or.inr rfl, fun h1 => hinst.1 ⟨h0, h1⟩⟩, ?_⟩
      rintro y ⟨rfl | rfl, hy⟩
      · exact absurd h0 hy
      · exact lt_irrefl _
    · by_cases h1 : Φ z₁ = nullPhi
      · refine ⟨Φ z₀, ⟨Or.inl rfl, h0⟩, ?_⟩
        rintro y ⟨rfl | rfl, hy⟩
        · exact lt_irrefl _
        · exact absurd h1 hy
      · by_cases hlt : Φ z₁ < Φ z₀
        · refine ⟨Φ z₁, ⟨Or.inr rfl, h1⟩, ?_⟩
          rintro y ⟨rfl | rfl, _⟩
          · exact lt_asymm hlt
          · exact lt_irrefl _
        · refine ⟨Φ z₀, ⟨Or.inl rfl, h0⟩, ?_⟩
          rintro y ⟨rfl | rfl, _⟩
          · exact lt_irrefl _
          · exact hlt
  refine ⟨⟨hinst.1, hAne, hmin, hinst.2.1⟩, fun h0 => ⟨(hbound.1 h0).1, (hbound.1 h0).2.2⟩,
    ?_, ?_, ?_⟩
  · intro Z' E' _ _ a b W' ca cb hca hcb hmap ha hb
    have hcomp : ∀ p ∈ W',
        (ca * cb * C) * dist p.1 p.2 ≤ dist (b (Φ (a p.1))) (b (Φ (a p.2))) := by
      intro p hp
      have h1 := hb p hp
      have h2 := hlower (a p.1, a p.2) (hmap p hp)
      have h3 := ha p hp
      have h4 := mul_le_mul_of_nonneg_left h2 hcb.le
      have h5 := mul_le_mul_of_nonneg_left h3 (mul_pos hcb hC).le
      have hcomb : (ca * cb * C) * dist p.1 p.2 = (cb * C) * (ca * dist p.1 p.2) := by ring
      linarith
    refine ⟨hcomp, fun nullPhi' hanchor z₀' z₁' hW' hz0' => ?_⟩
    have htr0 : b (Φ (a z₀')) = nullPhi' := by rw [hz0', hanchor]
    have hbd := hcomp (z₀', z₁') hW'
    rw [htr0, dist_comm nullPhi'] at hbd
    exact ⟨htr0, hbd⟩
  · intro Z₁ Z₂ _ _ Ω₁ Ω₂ S_old S_new hpull hold
    apply eq_top_iff.mpr
    refine le_of_not_gt fun hlt => ?_
    obtain ⟨δ₂, hc₂, hw₂⟩ := (sectorMass_lt_top_iff S_new).mp hlt
    obtain ⟨δ₁, hc₁, hw₁⟩ := hpull δ₂ hc₂ hw₂
    have hold_lt : sectorMass S_old < ∞ := (sectorMass_lt_top_iff S_old).mpr ⟨δ₁, hc₁, hw₁⟩
    rw [hold] at hold_lt
    exact lt_irrefl ∞ hold_lt
  · intro k β x0 x1
    have htr := (thm_joint_transport_readout k (a := (1 / 4 : ℝ)) (by norm_num) (by norm_num)).2.1
      x0 (by simp [circleTowerSet, x0])
    have hx1_eq : jointTransport k (1 / 4) x0 = x1 := by
      ext <;> simp [jointTransport, x0, x1, circleZero]
    rw [hx1_eq] at htr
    exact ⟨htr.2.1, by rw [dist_comm]; exact htr.2.2⟩

end NullRegimeClosure

end
end QICNLean.P0D.RegimeNullAndWitnessClosure
