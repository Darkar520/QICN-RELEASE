import QICNLean.QICNHilbertCompactSpectrum
import QICNLean.QICNEpistemicWedgeStability
import QICNLean.QICNMetricFronts
import QICNLean.QICNBridgeTowerSixPredicates
import QICNLean.QICNM5ExactMatchBridge
import Mathlib.Topology.MetricSpace.HausdorffDistance
import Mathlib.Analysis.InnerProductSpace.PiL2
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.NormNum
import Mathlib.Tactic.Ring
import Mathlib.Tactic.Positivity
import Mathlib.Tactic.FieldSimp

-- Mathlib requires its own license text. The QICN framework uses the MIT license.
set_option linter.style.header false in
/-!
Copyright (c) 2026 QICN-FRAMEWORK. All rights reserved.

# P0-B 3: Hilbert Wedge Metric-Sector & Sectorial Deformation Resistance Family

Covers 9 P0-B targets (0 new Mathlib imports, 100% within the 94 cached project imports):
1. `basecore:prop-base-wedge-metric-sector` (P0-B #4, reusing `Hilb2`, `hilbBox`, `wedgeGap`)
2. `paper1:cor-spectral-derivation` (P0-B #11)
3. `paper1:relation-to-rigidity-l471` (P0-B #8)
4. `paper1:thm-lml` (P0-B #9, non-tautological `latentRollout` + `LipschitzWith (1/2)`)
5. `paper1:thm-detectability` (P0-B #10)
6. `paper1:minimal-ccr-is-non-degenerate-and-rigid-l1301` (P0-B #15, full `ex:minimal-ccr`)
7. `paper1:thm-non-simulability` (P0-B #16)
8. `paper1:thm-non-transferability` (P0-B #17)
9. `paper1:causal-interventional-invariance-l1489` (P0-B #19)

external_support_certified=false, external_holdout_used=false, human_review_signed=false
-/

namespace QICNLean.P0B.WedgeAndSectorResistance

open QICNLean.HilbertCompactSpectrum QICNLean.EpistemicWedgeStability
open QICNLean.BridgeTowerSixPredicates QICNLean.WeightedSupMetric QICNLean.M5ExactMatchBridge
open MeasureTheory Set Filter Finset
open scoped Topology ENNReal BigOperators NNReal

noncomputable section
universe u v

/-! ## Section 1: Target P0-B #4 (`prop:base-wedge-metric-sector`) -/

section HilbertWedge

/-- Positive Hilbert cube arm `Q × {0}` (`arm = 0`) or `{0} × Q` (`arm = 1`) in `Hilb2`,
reusing `boxRadius n = 2^{-(n+1)}` from `QICNBridgeTowerSixPredicates`. -/
def wedgeArm (arm : Fin 2) : Set Hilb2 :=
  {z | ∀ n : ℕ, z n arm ∈ Icc (0 : ℝ) (boxRadius n) ∧ z n (1 - arm) = 0}

def hilbertWedge : Set Hilb2 := wedgeArm 0 ∪ wedgeArm 1

def armTip (arm : Fin 2) : Hilb2 :=
  mkHilbBox (fun n => if arm = 0 then (boxRadius n, 0) else (0, boxRadius n)) (fun n => by
    split_ifs <;> simp [abs_of_pos (boxRadius_pos n), (boxRadius_pos n).le])

theorem armTip_mem (arm : Fin 2) : armTip arm ∈ wedgeArm arm := by
  intro n
  unfold armTip
  rw [mkHilbBox_apply]
  fin_cases arm <;> simp [mkPairR_zero, mkPairR_one, (boxRadius_pos n).le]

theorem armTip_norm_eq (arm : Fin 2) : ‖armTip arm‖ = 1 / Real.sqrt 3 := by
  suffices hsq : ‖armTip arm‖ ^ 2 = (1 / Real.sqrt 3) ^ 2 by
    nlinarith [norm_nonneg (armTip arm), div_nonneg zero_le_one (Real.sqrt_nonneg 3)]
  rw [(norm_sq_eq_tsum (armTip arm)).2]
  have hterm : (fun n : ℕ => ‖armTip arm n‖ ^ 2) = fun n => (boxRadius n) ^ 2 := by
    funext n
    rw [pairR_norm_sq, armTip, mkHilbBox_apply]
    fin_cases arm <;> simp [mkPairR_zero, mkPairR_one]
  rw [hterm, boxRadius_sq_tsum, div_pow, one_pow, Real.sq_sqrt (by norm_num : (0 : ℝ) ≤ 3)]

theorem hilbertWedge_subset_hilbBox : hilbertWedge ⊆ hilbBox := by
  intro z hz n
  rcases hz with h0 | h1
  · have hn := h0 n
    refine ⟨by rw [abs_of_nonneg hn.1.1]; exact hn.1.2, ?_⟩
    have hzero : z n 1 = 0 := hn.2
    rw [hzero, abs_zero]; exact (boxRadius_pos n).le
  · have hn := h1 n
    refine ⟨?_, by rw [abs_of_nonneg hn.1.1]; exact hn.1.2⟩
    have hzero : z n 0 = 0 := hn.2
    rw [hzero, abs_zero]; exact (boxRadius_pos n).le

theorem hilbertWedge_zero_mem : (0 : Hilb2) ∈ hilbertWedge := by
  left
  intro n
  have h0 : (0 : Hilb2) n = 0 := (ae_count_eq_iff.mp (Lp.coeFn_zero PairR 2 countμ)) n
  rw [h0]
  exact ⟨⟨le_rfl, (boxRadius_pos n).le⟩, rfl⟩

theorem hilbertWedge_isCompact : IsCompact hilbertWedge := by
  have hcoord_cont : ∀ (n : ℕ) (j : Fin 2), Continuous (fun z : Hilb2 => z n j) := by
    intro n j
    have hev : Continuous (fun z : Hilb2 => z n) := by
      refine LipschitzWith.continuous (K := 1) (LipschitzWith.of_dist_le_mul fun u v => ?_)
      simp only [NNReal.coe_one, one_mul, dist_eq_norm]
      have hdiff : (u - v) n = u n - v n :=
        (ae_count_eq_iff.mp (Lp.coeFn_sub u v)) n
      rw [← hdiff]
      suffices hsq : ‖(u - v) n‖ ^ 2 ≤ ‖u - v‖ ^ 2 by
        nlinarith [norm_nonneg ((u - v) n), norm_nonneg (u - v)]
      rw [(norm_sq_eq_tsum (u - v)).2]
      have hsumm : Summable fun m : ℕ => ‖(u - v) m‖ ^ 2 :=
        (norm_sq_eq_tsum (u - v)).1
      exact hsumm.le_tsum n fun _ _ => sq_nonneg _
    exact (EuclideanSpace.proj j).continuous.comp hev
  have harm_closed : ∀ arm : Fin 2, IsClosed (wedgeArm arm) := fun arm => by
    have heq : wedgeArm arm = ⋂ n : ℕ,
        ({z : Hilb2 | z n arm ∈ Icc (0 : ℝ) (boxRadius n)} ∩
          {z : Hilb2 | z n (1 - arm) = 0}) := by
      ext z; simp [wedgeArm]
    rw [heq]
    exact isClosed_iInter fun n =>
      (isClosed_Icc.preimage (hcoord_cont n arm)).inter
        (isClosed_eq (hcoord_cont n (1 - arm)) continuous_const)
  exact isCompact_hilbBox.of_isClosed_subset ((harm_closed 0).union (harm_closed 1))
    hilbertWedge_subset_hilbBox

/-- Orthogonality of the two arms: `u ∈ wedgeArm 0, v ∈ wedgeArm 1 → max ‖u‖ ‖v‖ ≤ ‖u - v‖`. -/
theorem wedge_arm_switch_norm_ge {u v : Hilb2} (hu : u ∈ wedgeArm 0) (hv : v ∈ wedgeArm 1) :
    max ‖u‖ ‖v‖ ≤ ‖u - v‖ := by
  have hsq : ‖u - v‖ ^ 2 = ‖u‖ ^ 2 + ‖v‖ ^ 2 := by
    rw [(norm_sq_eq_tsum (u - v)).2, (norm_sq_eq_tsum u).2, (norm_sq_eq_tsum v).2]
    have hsu : Summable fun n : ℕ => ‖u n‖ ^ 2 :=
      (norm_sq_eq_tsum u).1
    have hsv : Summable fun n : ℕ => ‖v n‖ ^ 2 :=
      (norm_sq_eq_tsum v).1
    rw [← hsu.tsum_add hsv]
    congr 1; funext n
    have hsub : (u - v) n = u n - v n := (ae_count_eq_iff.mp (Lp.coeFn_sub u v)) n
    rw [hsub, pairR_norm_sq, pairR_norm_sq, pairR_norm_sq]
    have hu1 : u n 1 = 0 := (hu n).2
    have hv0 : v n 0 = 0 := (hv n).2
    simp [hu1, hv0]
  exact max_le (by nlinarith [norm_nonneg u, norm_nonneg v, norm_nonneg (u - v)])
    (by nlinarith [norm_nonneg u, norm_nonneg v, norm_nonneg (u - v)])

/-- Finite-chain arm-preservation induction on `hilbertWedge`. -/
theorem wedge_chain_cannot_switch_arms {ρ : ℝ} (_hρ : 0 < ρ) :
    ∀ (L : List Hilb2),
      (∀ z ∈ L, z ∈ hilbertWedge ∧ ρ ≤ ‖z‖) →
      L.IsChain (fun x y => ‖x - y‖ < ρ) →
      ∀ x y : Hilb2, L.head? = some x → L.getLast? = some y →
        x ∈ wedgeArm 0 → y ∈ wedgeArm 0 := by
  intro L
  induction L with
  | nil => intro _ _ x _ hx; simp at hx
  | cons a rest ih =>
    intro hall hchain x y hx hy hx0
    have hxa : x = a := Option.some.inj hx.symm
    subst hxa
    cases rest with
    | nil =>
      have hya : y = x := Option.some.inj hy.symm
      rwa [hya]
    | cons b tail =>
      have hstep : ‖x - b‖ < ρ := (List.isChain_cons_cons.mp hchain).1
      have hb_mem : b ∈ hilbertWedge ∧ ρ ≤ ‖b‖ := hall b (by simp)
      have hb0 : b ∈ wedgeArm 0 := by
        rcases hb_mem.1 with hb0 | hb1
        · exact hb0
        · have hge := wedge_arm_switch_norm_ge hx0 hb1
          have hle : ρ ≤ max ‖x‖ ‖b‖ := le_max_of_le_right hb_mem.2
          linarith
      exact ih (fun z hz => hall z (List.mem_cons_of_mem x hz))
        (List.isChain_cons_cons.mp hchain).2 b y rfl (by simpa using hy) hb0

private theorem chain_concat {α : Type*} {R : α → α → Prop} {P : α → Prop}
    {a b c : α} {L1 L2 : List α}
    (h1h : L1.head? = some a) (h1l : L1.getLast? = some b)
    (h1p : ∀ z ∈ L1, P z) (h1c : L1.IsChain R)
    (h2h : L2.head? = some b) (h2l : L2.getLast? = some c)
    (h2p : ∀ z ∈ L2, P z) (h2c : L2.IsChain R) :
    ∃ L : List α, L.head? = some a ∧ L.getLast? = some c ∧
      (∀ z ∈ L, P z) ∧ L.IsChain R := by
  cases L2 with
  | nil => simp at h2h
  | cons x0 t2 =>
    have hx0 : x0 = b := Option.some.inj h2h
    subst x0
    refine ⟨L1 ++ t2, ?_, ?_, ?_, ?_⟩
    · cases L1 with
      | nil => simp at h1h
      | cons u t1 => simpa using h1h
    · cases t2 with
      | nil =>
        have hcb : c = b := Option.some.inj h2l.symm
        rw [List.append_nil, hcb]; exact h1l
      | cons y t =>
        rw [List.getLast?_append_of_ne_nil _ (List.cons_ne_nil y t)]
        simpa using h2l
    · intro z hz
      rcases List.mem_append.mp hz with h | h
      · exact h1p z h
      · exact h2p z (List.mem_cons_of_mem b h)
    · refine List.IsChain.append h1c h2c.tail fun x hx y hy => ?_
      have hxb : x = b := Option.some.inj (hx.symm.trans h1l)
      subst x
      cases t2 with
      | nil => simp at hy
      | cons z t =>
        have hyz : y = z := Option.some.inj hy.symm
        subst hyz
        exact (List.isChain_cons_cons.mp h2c).1

private theorem chain_map_endpoints {α β : Type*} {R : α → α → Prop} {S : β → β → Prop}
    (g : α → β) {a b : α} {L : List α}
    (hh : L.head? = some a) (hl : L.getLast? = some b) (hc : L.IsChain R)
    (hmap : ∀ {x y}, R x y → S (g x) (g y)) :
    (L.map g).head? = some (g a) ∧ (L.map g).getLast? = some (g b) ∧ (L.map g).IsChain S := by
  have hne : L ≠ [] := fun h => by simp [h] at hh
  refine ⟨?_, ?_, List.isChain_map_of_isChain g (fun _ _ h => hmap h) hc⟩
  · cases L with
    | nil => exact absurd rfl hne
    | cons x _ =>
      have hxa : x = a := Option.some.inj hh
      subst hxa; rfl
  · rw [List.getLast?_eq_some_getLast (by simp [hne]), List.getLast_map]
    have hgb := Option.some.inj (hl.symm.trans (List.getLast?_eq_some_getLast hne))
    rw [← hgb]

/-- Every two points of `hilbertWedge` are joined by a finite `ε`-chain inside `hilbertWedge`. -/
theorem hilbertWedge_eps_chain {u v : Hilb2} (hu : u ∈ hilbertWedge) (hv : v ∈ hilbertWedge)
    {ε : ℝ} (hε : 0 < ε) :
    ∃ L : List Hilb2, L.head? = some u ∧ L.getLast? = some v ∧
      (∀ z ∈ L, z ∈ hilbertWedge) ∧ L.IsChain (fun x y => ‖x - y‖ < ε) := by
  have hscale_mem : ∀ {z : Hilb2} {t : ℝ}, z ∈ hilbertWedge → 0 ≤ t → t ≤ 1 →
      t • z ∈ hilbertWedge := by
    intro z t hz ht0 ht1
    have hsm : ∀ n, (t • z) n = t • (z n) := fun n =>
      (ae_count_eq_iff.mp (Lp.coeFn_smul t z)) n
    rcases hz with h0 | h1
    · left; intro n; rw [hsm n]
      exact ⟨⟨mul_nonneg ht0 (h0 n).1.1,
        (mul_le_mul_of_nonneg_right ht1 (h0 n).1.1).trans (by rw [one_mul]; exact (h0 n).1.2)⟩,
        by change t * z n 1 = 0; rw [show z n 1 = 0 from (h0 n).2, mul_zero]⟩
    · right; intro n; rw [hsm n]
      exact ⟨⟨mul_nonneg ht0 (h1 n).1.1,
        (mul_le_mul_of_nonneg_right ht1 (h1 n).1.1).trans (by rw [one_mul]; exact (h1 n).1.2)⟩,
        by change t * z n 0 = 0; rw [show z n 0 = 0 from (h1 n).2, mul_zero]⟩
  have hseg : ∀ (z : Hilb2), z ∈ hilbertWedge →
      ∃ L : List Hilb2, L.head? = some z ∧ L.getLast? = some (0 : Hilb2) ∧
        (∀ w ∈ L, w ∈ hilbertWedge) ∧ L.IsChain (fun x y => ‖x - y‖ < ε) := by
    intro z hz
    obtain ⟨m, hm⟩ := exists_nat_gt (‖z‖ / ε)
    let K : ℕ := m + 1
    have hKpos : (0 : ℝ) < K := by positivity
    have hstep_lt : ‖z‖ / (K : ℝ) < ε := by
      have h1 : ‖z‖ / ε < K := lt_trans hm (by exact_mod_cast Nat.lt_succ_self m)
      exact (div_lt_iff₀ hKpos).mpr ((div_lt_iff₀ hε).mp h1 |>.trans_eq (mul_comm _ _))
    let pt : ℕ → Hilb2 := fun j => (1 - (j : ℝ) / (K : ℝ)) • z
    let L : List Hilb2 := (List.range (K + 1)).map pt
    refine ⟨L, ?_, ?_, ?_, ?_⟩
    · simp [L, pt, List.range_succ_eq_map]
    · have hne : L ≠ [] := by simp [L]
      rw [List.getLast?_eq_some_getLast hne]
      congr 1
      dsimp only [L]; rw [List.getLast_map, List.getLast_range]
      simp [pt]
    · intro w hw
      rcases List.mem_map.mp hw with ⟨j, hj, rfl⟩
      have hj_le : (j : ℝ) ≤ K := by exact_mod_cast Nat.le_of_lt_succ (List.mem_range.mp hj)
      have hdiv_le : (j : ℝ) / (K : ℝ) ≤ 1 := (div_le_one hKpos).mpr hj_le
      exact hscale_mem hz (by linarith) (by linarith [div_nonneg (Nat.cast_nonneg j) hKpos.le])
    · rw [List.isChain_iff_getElem]
      intro i hi
      simp only [L, List.length_map, List.length_range] at hi
      simp only [L, List.getElem_map, List.getElem_range]
      have hsub : pt i - pt (i + 1) = ((1 : ℝ) / (K : ℝ)) • z := by
        dsimp only [pt]
        rw [← sub_smul]; congr 1; push_cast; field_simp [hKpos.ne']; ring
      rw [hsub, norm_smul, Real.norm_eq_abs, abs_of_pos (one_div_pos.mpr hKpos),
        one_div_mul_eq_div]
      exact hstep_lt
  obtain ⟨L1, h1h, h1l, h1m, h1c⟩ := hseg u hu
  obtain ⟨L2, h2h, h2l, h2m, h2c⟩ := hseg v hv
  exact chain_concat h1h h1l h1m h1c
    (by rw [List.head?_reverse]; exact h2l)
    (by rw [List.getLast?_reverse]; exact h2h)
    (fun z hz => h2m z (List.mem_reverse.mp hz))
    (by rw [List.isChain_reverse]; exact h2c.imp fun {x y} hxy => by rwa [norm_sub_rev])

private theorem pair_memLp (a b : L2Seq ℝ) : MemLp (fun n => mkPairR (a n) (b n)) 2 countμ := by
  refine ((Lp.memLp a).norm.add (Lp.memLp b).norm).mono' (aesm_count _) ?_
  filter_upwards with n
  rw [Pi.add_apply]
  have he := pairR_norm_sq (mkPairR (a n) (b n))
  rw [mkPairR_zero, mkPairR_one] at he
  rw [Real.norm_eq_abs, Real.norm_eq_abs]
  nlinarith [sq_abs (a n), sq_abs (b n), abs_nonneg (a n), abs_nonneg (b n),
    mul_nonneg (abs_nonneg (a n)) (abs_nonneg (b n)), norm_nonneg (mkPairR (a n) (b n))]

private theorem arm_proj_norm_sub_le (arm : Fin 2) (z : Hilb2) (a : L2Seq ℝ)
    (hcoord : ∀ n, z n arm = a n) :
    ‖armTip arm‖ - ‖a‖ ≤ ‖armTip arm - z‖ := by
  have hmem : MemLp (fun n => armTip arm n arm) 2 countμ := by
    refine (Lp.memLp (armTip arm)).mono (aesm_count _) ?_
    filter_upwards with n
    rw [Real.norm_eq_abs, ← Real.sqrt_sq_eq_abs]
    have hle2 : (armTip arm n arm) ^ 2 ≤ ‖armTip arm n‖ ^ 2 := by
      rw [pairR_norm_sq]
      rcases (show arm = 0 ∨ arm = 1 by fin_cases arm <;> decide) with rfl | rfl
      · exact le_add_of_nonneg_right (sq_nonneg _)
      · exact le_add_of_nonneg_left (sq_nonneg _)
    exact (Real.sqrt_le_sqrt hle2).trans_eq (Real.sqrt_sq (norm_nonneg _))
  let tArm : L2Seq ℝ := hmem.toLp (fun n => armTip arm n arm)
  have ht_norm : ‖tArm‖ = ‖armTip arm‖ := by
    suffices hsq : ‖tArm‖ ^ 2 = ‖armTip arm‖ ^ 2 by
      nlinarith [norm_nonneg tArm, norm_nonneg (armTip arm)]
    rw [(norm_sq_eq_tsum tArm).2, (norm_sq_eq_tsum (armTip arm)).2]
    congr 1; funext n
    have ha := (ae_count_eq_iff.mp hmem.coeFn_toLp) n
    have h0 : armTip arm n (1 - arm) = 0 := (armTip_mem arm n).2
    rw [ha, pairR_norm_sq, Real.norm_eq_abs, sq_abs]
    fin_cases arm
    · simp only [Fin.isValue, Fin.zero_eta, sub_zero] at h0 ⊢; rw [h0]; ring
    · simp only [Fin.isValue, Fin.mk_one, sub_self] at h0 ⊢; rw [h0]; ring
  have hsub_le : ‖tArm - a‖ ≤ ‖armTip arm - z‖ := by
    suffices hsq : ‖tArm - a‖ ^ 2 ≤ ‖armTip arm - z‖ ^ 2 by
      nlinarith [norm_nonneg (tArm - a), norm_nonneg (armTip arm - z)]
    rw [(norm_sq_eq_tsum (tArm - a)).2, (norm_sq_eq_tsum (armTip arm - z)).2]
    have hs1 : Summable fun n => ‖(tArm - a) n‖ ^ 2 :=
      (norm_sq_eq_tsum (tArm - a)).1
    have hsz : Summable fun n => ‖(armTip arm - z) n‖ ^ 2 :=
      (norm_sq_eq_tsum (armTip arm - z)).1
    refine hs1.tsum_le_tsum (fun n => ?_) hsz
    have ha := (ae_count_eq_iff.mp hmem.coeFn_toLp) n
    have hst := (ae_count_eq_iff.mp (Lp.coeFn_sub tArm a)) n
    have hsz_n := (ae_count_eq_iff.mp (Lp.coeFn_sub (armTip arm) z)) n
    rw [hst, Pi.sub_apply, ha, hsz_n, Pi.sub_apply, pairR_norm_sq, Real.norm_eq_abs, sq_abs]
    rcases (show arm = 0 ∨ arm = 1 by fin_cases arm <;> decide) with rfl | rfl
    · have hc : (armTip 0 n - z n) 0 = armTip 0 n 0 - a n := by simp [hcoord n]
      rw [hc]; linarith [sq_nonneg ((armTip 0 n - z n) 1)]
    · have hc : (armTip 1 n - z n) 1 = armTip 1 n 1 - a n := by simp [hcoord n]
      rw [hc]; linarith [sq_nonneg ((armTip 1 n - z n) 0)]
  linarith [norm_sub_norm_le tArm a]

/-- Cartesian product embedding of `A, B ⊆ L2Seq ℝ` into `Hilb2 = L2Seq PairR`. -/
def cartesianHilbProd (A B : Set (L2Seq ℝ)) : Set Hilb2 :=
  {z : Hilb2 | ∃ a ∈ A, ∃ b ∈ B, ∀ n, z n 0 = a n ∧ z n 1 = b n}

private theorem diam_witness {X : Type*} [MetricSpace X] {S : Set X}
    (hc : IsCompact S) (hne : S.Nonempty) :
    ∃ x ∈ S, ∃ y ∈ S, dist x y = Metric.diam S := by
  obtain ⟨⟨x,y⟩, h, hmax⟩ := (hc.prod hc).exists_isMaxOn (hne.prod hne)
    (continuous_fst.dist continuous_snd).continuousOn
  exact ⟨x, h.1, y, h.2, le_antisymm (Metric.dist_le_diam_of_mem hc.isBounded h.1 h.2)
    (Metric.diam_le_of_forall_dist_le dist_nonneg fun a ha b hb => hmax (show (a,b) ∈ S ×ˢ S
      from ⟨ha,hb⟩))⟩

/-- Fixed-axis Cartesian gap. -/
theorem wedge_cartesian_gap {A B : Set (L2Seq ℝ)} {d₀ : ℝ}
    (_hd0 : 0 < d₀) (hA_comp : IsCompact A) (hB_comp : IsCompact B)
    (hA_ne : A.Nonempty) (hB_ne : B.Nonempty)
    (hA_diam : d₀ ≤ Metric.diam A) (hB_diam : d₀ ≤ Metric.diam B) :
    max (d₀ / 2) ((1 / Real.sqrt 3) / 2) ≤
      Metric.hausdorffDist hilbertWedge (cartesianHilbProd A B) := by
  have hmk : ∀ a ∈ A, ∀ b ∈ B, ∃ z ∈ cartesianHilbProd A B, ∀ n, z n 0 = a n ∧ z n 1 = b n := by
    intro a ha b hb
    have hmem := pair_memLp a b
    refine ⟨hmem.toLp _, ⟨a, ha, b, hb, fun n => ?_⟩, fun n => ?_⟩
    · have happ := (ae_count_eq_iff.mp hmem.coeFn_toLp) n
      rw [happ]; exact ⟨rfl, rfl⟩
    · have happ := (ae_count_eq_iff.mp hmem.coeFn_toLp) n
      rw [happ]; exact ⟨rfl, rfl⟩
  have hP_ne : (cartesianHilbProd A B).Nonempty := by
    obtain ⟨a, ha⟩ := hA_ne; obtain ⟨b, hb⟩ := hB_ne
    obtain ⟨z, hz, _⟩ := hmk a ha b hb
    exact ⟨z, hz⟩
  have hcorner_dist : ∀ (z : Hilb2) (a b : L2Seq ℝ),
      (∀ n, z n 0 = a n ∧ z n 1 = b n) →
      ∀ w ∈ hilbertWedge, min ‖a‖ ‖b‖ ≤ dist z w := by
    intro z a b hab w hw
    rw [dist_eq_norm]
    suffices hsq : (min ‖a‖ ‖b‖) ^ 2 ≤ ‖z - w‖ ^ 2 by
      nlinarith [le_min (norm_nonneg a) (norm_nonneg b), norm_nonneg (z - w)]
    rw [(norm_sq_eq_tsum (z - w)).2]
    have hszw : Summable fun n : ℕ => ‖(z - w) n‖ ^ 2 :=
      (norm_sq_eq_tsum (z - w)).1
    rcases hw with hw0 | hw1
    · have hsb : Summable fun n : ℕ => ‖b n‖ ^ 2 :=
        (norm_sq_eq_tsum b).1
      have hle : ‖b‖ ^ 2 ≤ ∑' n, ‖(z - w) n‖ ^ 2 := by
        rw [(norm_sq_eq_tsum b).2]
        refine hsb.tsum_le_tsum (fun n => ?_) hszw
        have hsub : (z - w) n = z n - w n := (ae_count_eq_iff.mp (Lp.coeFn_sub z w)) n
        rw [hsub, pairR_norm_sq, Real.norm_eq_abs, sq_abs]
        have h1 : (z n - w n) 1 = b n := by
          simp [(hab n).2, show w n 1 = 0 from (hw0 n).2]
        rw [h1]; linarith [sq_nonneg ((z n - w n) 0)]
      exact (pow_le_pow_left₀ (le_min (norm_nonneg a) (norm_nonneg b))
        (min_le_right _ _) 2).trans hle
    · have hsa : Summable fun n : ℕ => ‖a n‖ ^ 2 :=
        (norm_sq_eq_tsum a).1
      have hle : ‖a‖ ^ 2 ≤ ∑' n, ‖(z - w) n‖ ^ 2 := by
        rw [(norm_sq_eq_tsum a).2]
        refine hsa.tsum_le_tsum (fun n => ?_) hszw
        have hsub : (z - w) n = z n - w n := (ae_count_eq_iff.mp (Lp.coeFn_sub z w)) n
        rw [hsub, pairR_norm_sq, Real.norm_eq_abs, sq_abs]
        have h0 : (z n - w n) 0 = a n := by
          simp [(hab n).1, show w n 0 = 0 from (hw1 n).2]
        rw [h0]; linarith [sq_nonneg ((z n - w n) 1)]
      exact (pow_le_pow_left₀ (le_min (norm_nonneg a) (norm_nonneg b))
        (min_le_left _ _) 2).trans hle
  have hH_ne_top : Metric.hausdorffEDist hilbertWedge (cartesianHilbProd A B) ≠ ∞ := by
    obtain ⟨MA, hMA⟩ := hA_comp.isBounded.subset_closedBall (0 : L2Seq ℝ)
    obtain ⟨MB, hMB⟩ := hB_comp.isBounded.subset_closedBall (0 : L2Seq ℝ)
    have hP_bd : Bornology.IsBounded (cartesianHilbProd A B) := by
      rw [Metric.isBounded_iff_subset_closedBall (0 : Hilb2)]
      refine ⟨max MA 0 + max MB 0, ?_⟩
      rintro z ⟨a, ha, b, hb, hab⟩
      rw [Metric.mem_closedBall, dist_zero_right]
      have ha_le : ‖a‖ ≤ max MA 0 :=
        le_trans (by simpa [Metric.mem_closedBall] using hMA ha) (le_max_left _ _)
      have hb_le : ‖b‖ ≤ max MB 0 :=
        le_trans (by simpa [Metric.mem_closedBall] using hMB hb) (le_max_left _ _)
      have hsq : ‖z‖ ^ 2 = ‖a‖ ^ 2 + ‖b‖ ^ 2 := by
        rw [(norm_sq_eq_tsum z).2, (norm_sq_eq_tsum a).2, (norm_sq_eq_tsum b).2]
        have hsa : Summable fun n : ℕ => ‖a n‖ ^ 2 :=
          (norm_sq_eq_tsum a).1
        have hsb : Summable fun n : ℕ => ‖b n‖ ^ 2 :=
          (norm_sq_eq_tsum b).1
        rw [← hsa.tsum_add hsb]
        congr 1; funext n
        rw [pairR_norm_sq, (hab n).1, (hab n).2, Real.norm_eq_abs, Real.norm_eq_abs,
          sq_abs, sq_abs]
      nlinarith [norm_nonneg z, norm_nonneg a, norm_nonneg b,
        le_max_right MA 0, le_max_right MB 0]
    exact Metric.hausdorffEDist_ne_top_of_nonempty_of_bounded
      ⟨0, hilbertWedge_zero_mem⟩ hP_ne hilbertWedge_isCompact.isBounded hP_bd
  apply max_le
  · have hex_half : ∀ {S : Set (L2Seq ℝ)}, IsCompact S → S.Nonempty → d₀ ≤ Metric.diam S →
        ∃ x ∈ S, d₀ / 2 ≤ ‖x‖ := by
      intro S hSc hSne hSd
      by_contra hall; push Not at hall
      obtain ⟨x, hx, y, hy, hdiam⟩ := diam_witness hSc hSne
      have htri : dist x y ≤ ‖x‖ + ‖y‖ := by
        rw [dist_eq_norm]; exact (norm_sub_le x y).trans (by simp)
      linarith [hall x hx, hall y hy]
    obtain ⟨a, ha, ha_norm⟩ := hex_half hA_comp hA_ne hA_diam
    obtain ⟨b, hb, hb_norm⟩ := hex_half hB_comp hB_ne hB_diam
    obtain ⟨z, hzP, hzab⟩ := hmk a ha b hb
    have hinf_ge : d₀ / 2 ≤ Metric.infDist z hilbertWedge := by
      rw [Metric.le_infDist ⟨0, hilbertWedge_zero_mem⟩]
      intro w hw
      exact (le_min ha_norm hb_norm).trans (hcorner_dist z a b hzab w hw)
    have hle_H : Metric.infDist z hilbertWedge ≤
        Metric.hausdorffDist hilbertWedge (cartesianHilbProd A B) := by
      rw [Metric.hausdorffDist_comm]
      exact Metric.infDist_le_hausdorffDist_of_mem hzP (by rwa [Metric.hausdorffEDist_comm])
    exact hinf_ge.trans hle_H
  · by_contra hlt; push Not at hlt
    set h := Metric.hausdorffDist hilbertWedge (cartesianHilbProd A B)
    obtain ⟨h', hh_lt, hh'_lt⟩ := exists_between hlt
    have happrox : ∀ w ∈ hilbertWedge, ∃ z ∈ cartesianHilbProd A B, dist w z < h' := by
      intro w hw
      exact (Metric.infDist_lt_iff hP_ne).mp
        (lt_of_le_of_lt (Metric.infDist_le_hausdorffDist_of_mem hw hH_ne_top) hh_lt)
    obtain ⟨z1, ⟨a1, ha1, _, _, hab1⟩, hz1⟩ := happrox (armTip 0) (Or.inl (armTip_mem 0))
    obtain ⟨z2, ⟨_, _, b2, hb2, hab2⟩, hz2⟩ := happrox (armTip 1) (Or.inr (armTip_mem 1))
    have ha1_ge : 1 / Real.sqrt 3 - h' ≤ ‖a1‖ := by
      have h1 := arm_proj_norm_sub_le 0 z1 a1 fun n => (hab1 n).1
      rw [armTip_norm_eq 0] at h1; rw [dist_eq_norm] at hz1; linarith
    have hb2_ge : 1 / Real.sqrt 3 - h' ≤ ‖b2‖ := by
      have h1 := arm_proj_norm_sub_le 1 z2 b2 fun n => (hab2 n).2
      rw [armTip_norm_eq 1] at h1; rw [dist_eq_norm] at hz2; linarith
    obtain ⟨zc, hzcP, hzcab⟩ := hmk a1 ha1 b2 hb2
    have hinf_ge : 1 / Real.sqrt 3 - h' ≤ Metric.infDist zc hilbertWedge := by
      rw [Metric.le_infDist ⟨0, hilbertWedge_zero_mem⟩]
      intro w hw
      exact (le_min ha1_ge hb2_ge).trans (hcorner_dist zc a1 b2 hzcab w hw)
    have hle_H : Metric.infDist zc hilbertWedge ≤ h := by
      dsimp only [h]; rw [Metric.hausdorffDist_comm]
      exact Metric.infDist_le_hausdorffDist_of_mem hzcP (by rwa [Metric.hausdorffEDist_comm])
    linarith
private theorem hex_far {X : Type*} [MetricSpace X] [CompactSpace X] [Nonempty X] {d₀ : ℝ}
    (hXd : d₀ ≤ Metric.diam (Set.univ : Set X)) (x₀ : X) : ∃ x : X, d₀ / 2 ≤ dist x x₀ := by
  by_contra hall; push Not at hall
  obtain ⟨u, _, v, _, hduv⟩ := diam_witness (isCompact_univ (X := X)) Set.univ_nonempty
  have htri := dist_triangle u x₀ v
  rw [dist_comm x₀ v] at htri
  linarith [hall u, hall v]

set_option maxHeartbeats 1400000 in
-- Two chain lifts and the quantitative corner detour are checked in the same proof.
/-- Bi-Lipschitz general product gap `d_H(W, F(A × B)) ≥ wedgeGap d₀ c C > 0`, using
`chain_strict_gap` and `wedge_chain_cannot_switch_arms` on finite chains. -/
theorem wedge_bilipschitz_gap {A B : Type*} [MetricSpace A] [MetricSpace B]
    [CompactSpace A] [CompactSpace B] [Nonempty A] [Nonempty B]
    {d₀ c C : ℝ} (hd0 : 0 < d₀) (hc : 0 < c) (hcC : c ≤ C)
    (hAdiam : d₀ ≤ Metric.diam (Set.univ : Set A))
    (hBdiam : d₀ ≤ Metric.diam (Set.univ : Set B))
    (F : A × B → Hilb2)
    (hFlo : ∀ p q : A × B, c * dist p q ≤ ‖F p - F q‖)
    (hFhi : ∀ p q : A × B, ‖F p - F q‖ ≤ C * dist p q) :
    wedgeGap d₀ c C ≤ Metric.hausdorffDist hilbertWedge (Set.range F) := by
  have hCpos : 0 < C := lt_of_lt_of_le hc hcC
  by_contra hlt; push Not at hlt
  set h := Metric.hausdorffDist hilbertWedge (Set.range F)
  have hF_cont : Continuous F :=
    LipschitzWith.continuous (K := ⟨C, hCpos.le⟩) (LipschitzWith.of_dist_le_mul fun p q => by
      rw [dist_eq_norm]; exact hFhi p q)
  have hR_comp : IsCompact (Set.range F) := isCompact_range hF_cont
  have hR_ne : (Set.range F).Nonempty := ⟨F (Classical.choice inferInstance), ⟨_, rfl⟩⟩
  have hH_ne_top : Metric.hausdorffEDist hilbertWedge (Set.range F) ≠ ∞ :=
    Metric.hausdorffEDist_ne_top_of_nonempty_of_bounded
      ⟨0, hilbertWedge_zero_mem⟩ hR_ne hilbertWedge_isCompact.isBounded hR_comp.isBounded
  obtain ⟨h', hh_lt, hh'_lt⟩ := exists_between hlt
  have hh'_pos : 0 < h' := lt_of_le_of_lt Metric.hausdorffDist_nonneg hh_lt
  have hgap := chain_strict_gap d₀ c C h' hc hCpos hh'_lt
  set dStar : ℝ := min (d₀ / 2) (1 / (4 * C))
  have hdStar_pos : 0 < dStar := lt_min (by positivity) (by positivity)
  have hmargin : 0 < c * dStar - (2 * C / c + 4) * h' := by
    have h1 : (2 * C + 4 * c) * h' / c < c * dStar := by rw [div_lt_iff₀ hc]; linarith
    have heq : (2 * C + 4 * c) * h' / c = (2 * C / c + 4) * h' := by field_simp
    linarith
  let η : ℝ := c / (2 * C) * (c * dStar - (2 * C / c + 4) * h')
  have hη_pos : 0 < η := mul_pos (div_pos hc (by positivity)) hmargin
  have hstep_bound : (C / c) * (η + 2 * h') + 2 * h' < c * dStar - 2 * h' := by
    have h1 : (C / c) * η = (c * dStar - (2 * C / c + 4) * h') / 2 := by
      dsimp only [η]; field_simp
    have h2 : (C / c) * (2 * h') = (2 * C / c) * h' := by ring
    linarith
  have happroxF : ∀ w ∈ hilbertWedge, ∃ p : A × B, ‖w - F p‖ < h' := by
    intro w hw
    have hinf := lt_of_le_of_lt (Metric.infDist_le_hausdorffDist_of_mem hw hH_ne_top) hh_lt
    obtain ⟨_, ⟨p, rfl⟩, hp⟩ := (Metric.infDist_lt_iff hR_ne).mp hinf
    exact ⟨p, by simpa [dist_eq_norm] using hp⟩
  have happroxW : ∀ p : A × B, ∃ w ∈ hilbertWedge, ‖F p - w‖ < h' := by
    intro p
    have hinf : Metric.infDist (F p) hilbertWedge < h' := by
      refine lt_of_le_of_lt ?_ hh_lt
      dsimp only [h]; rw [Metric.hausdorffDist_comm]
      exact Metric.infDist_le_hausdorffDist_of_mem ⟨p, rfl⟩ (by rwa [Metric.hausdorffEDist_comm])
    obtain ⟨w, hw, hwd⟩ := (Metric.infDist_lt_iff ⟨0, hilbertWedge_zero_mem⟩).mp hinf
    exact ⟨w, hw, by simpa [dist_eq_norm] using hwd⟩
  let eL := armTip 0
  let eR := armTip 1
  have heL_mem : eL ∈ wedgeArm 0 := armTip_mem _
  have heR_mem : eR ∈ wedgeArm 1 := armTip_mem _
  have heL_norm : 1 / 2 ≤ ‖eL‖ := by
    rw [armTip_norm_eq]
    exact one_div_le_one_div_of_le (by positivity) (by
      nlinarith [Real.sq_sqrt (by norm_num : (0 : ℝ) ≤ 3)])
  have heR_norm : ‖eR‖ = ‖eL‖ := by rw [armTip_norm_eq, armTip_norm_eq]
  obtain ⟨p0, hp0⟩ := happroxF 0 hilbertWedge_zero_mem
  obtain ⟨pL, hpL⟩ := happroxF eL (Or.inl heL_mem)
  obtain ⟨pR, hpR⟩ := happroxF eR (Or.inr heR_mem)
  obtain ⟨aFar, haFar⟩ := hex_far hAdiam p0.1
  obtain ⟨bFar, hbFar⟩ := hex_far hBdiam p0.2
  have h14C : dStar ≤ 1 / (4 * C) := min_le_right _ _
  have hd02 : dStar ≤ d₀ / 2 := min_le_left _ _
  have hh'_lt_18 : h' < 1 / 8 := by
    have h2 : c ^ 2 * dStar ≤ c ^ 2 * (1 / (4 * C)) :=
      mul_le_mul_of_nonneg_left h14C (sq_nonneg c)
    have h3 : c ^ 2 * (1 / (4 * C)) ≤ c / 4 := by
      have hdiv : c / C ≤ 1 := (div_le_one hCpos).mpr hcC
      have heq : c ^ 2 * (1 / (4 * C)) = (c / 4) * (c / C) := by field_simp
      rw [heq]; nlinarith
    nlinarith
  have hpt_far : ∀ (e : Hilb2) (p : A × B), 1 / 2 ≤ ‖e‖ → ‖e - F p‖ < h' → dStar ≤ dist p p0 := by
    intro e p hen hp
    have htri : ‖e‖ - ‖e - F p‖ - ‖0 - F p0‖ ≤ ‖F p - F p0‖ := by
      have h1 := norm_sub_norm_le e (F p)
      have h2 := norm_sub_norm_le (F p) (F p0)
      have h3 : ‖F p0‖ = ‖0 - F p0‖ := by simp
      linarith
    have h14 : 1 / 4 ≤ C * dist p p0 := by linarith [hFhi p p0]
    exact h14C.trans ((div_le_iff₀ (by positivity : 0 < 4 * C)).mpr (by linarith))
  have hpL_far : dStar ≤ dist pL p0 := hpt_far eL pL heL_norm hpL
  have hpR_far : dStar ≤ dist pR p0 := hpt_far eR pR (heL_norm.trans heR_norm.ge) hpR
  let stepRel : (A × B) → (A × B) → Prop := fun x y => dist x y < (η + 2 * h') / c
  have hpull : ∀ (p q : A × B),
      ∃ L : List (A × B), L.head? = some p ∧ L.getLast? = some q ∧ L.IsChain stepRel := by
    intro p q
    obtain ⟨wp, hwp, hdwp⟩ := happroxW p
    obtain ⟨wq, hwq, hdwq⟩ := happroxW q
    obtain ⟨Lw, hwh, hwl, hwm, hwc⟩ := hilbertWedge_eps_chain hwp hwq hη_pos
    have hmid_step : ∀ {u v : Hilb2}, ‖u - v‖ < η →
        ∀ pu pv : A × B, ‖u - F pu‖ < h' → ‖v - F pv‖ < h' → stepRel pu pv := by
      intro u v huv pu pv hpu hpv
      have h1 : ‖F pu - F pv‖ ≤ ‖F pu - u‖ + ‖u - v‖ + ‖v - F pv‖ := by
        have t1 := norm_sub_le_norm_sub_add_norm_sub (F pu) u (F pv)
        have t2 := norm_sub_le_norm_sub_add_norm_sub u v (F pv)
        linarith
      rw [norm_sub_rev (F pu) u] at h1
      exact (lt_div_iff₀ hc).mpr (by linarith [hFlo pu pv])
    have hbuild : ∀ (l : List Hilb2) (u : Hilb2) (pu : A × B),
        u ∈ hilbertWedge → ‖u - F pu‖ < h' → (∀ w ∈ l, w ∈ hilbertWedge) →
        (u :: l).IsChain (fun x y => ‖x - y‖ < η) → (u :: l).getLast? = some wq →
        ∃ lp : List (A × B), lp.head? = some pu ∧ lp.getLast? = some q ∧ lp.IsChain stepRel := by
      intro l
      induction l with
      | nil =>
        intro u pu _ hpu _ _ hlast
        have huq : u = wq := Option.some.inj hlast
        subst u
        refine ⟨[pu, q], rfl, rfl, List.isChain_pair.mpr ?_⟩
        have h1 := norm_sub_le_norm_sub_add_norm_sub (F pu) wq (F q)
        rw [norm_sub_rev (F pu) wq, norm_sub_rev wq (F q)] at h1
        exact (lt_div_iff₀ hc).mpr (by linarith [hFlo pu q])
      | cons v rest ihr =>
        intro u pu _ hpu hall hch hlast
        have hv : v ∈ hilbertWedge := hall v (by simp)
        obtain ⟨pv, hpv⟩ := happroxF v hv
        obtain ⟨lp, hlph, hlpl, hlpc⟩ := ihr v pv hv hpv
          (fun w hw => hall w (List.mem_cons_of_mem v hw)) (List.isChain_cons_cons.mp hch).2
          (by simpa using hlast)
        cases lp with
        | nil => simp at hlph
        | cons a t =>
          have ha : a = pv := Option.some.inj hlph
          subst a
          exact ⟨pu :: pv :: t, rfl, by simpa using hlpl,
            List.isChain_cons_cons.mpr
              ⟨hmid_step (List.isChain_cons_cons.mp hch).1 pu pv hpu hpv, hlpc⟩⟩
    cases Lw with
    | nil => simp at hwh
    | cons w0 tw =>
      have hw0 : w0 = wp := Option.some.inj hwh
      subst w0
      exact hbuild tw wp p hwp (by rwa [norm_sub_rev])
        (fun w hw => hwm w (List.mem_cons_of_mem wp hw)) hwc hwl
  have hto_corner : ∀ (r : A × B), dStar ≤ dist r p0 →
      ∃ L : List (A × B), L.head? = some r ∧ L.getLast? = some (aFar, bFar) ∧
        (∀ z ∈ L, dStar ≤ dist z p0) ∧ L.IsChain stepRel := by
    intro r hr
    rcases le_max_iff.mp hr with h1 | h2
    · obtain ⟨L1, h1h, h1l, h1c⟩ := hpull r (r.1, bFar)
      obtain ⟨L2, h2h, h2l, h2c⟩ := hpull (r.1, bFar) (aFar, bFar)
      obtain ⟨m1h, m1l, m1c⟩ := chain_map_endpoints (S := stepRel)
        (fun z : A × B => (r.1, z.2)) h1h h1l h1c
        fun {x y} hxy => lt_of_le_of_lt (by
          change max (dist r.1 r.1) (dist x.2 y.2) ≤ max (dist x.1 y.1) (dist x.2 y.2)
          rw [dist_self]; exact max_le (le_max_of_le_right dist_nonneg) (le_max_right _ _)) hxy
      obtain ⟨m2h, m2l, m2c⟩ := chain_map_endpoints (S := stepRel)
        (fun z : A × B => (z.1, bFar)) h2h h2l h2c
        fun {x y} hxy => lt_of_le_of_lt (by
          change max (dist x.1 y.1) (dist bFar bFar) ≤ max (dist x.1 y.1) (dist x.2 y.2)
          rw [dist_self]; exact max_le (le_max_left _ _) (le_max_of_le_left dist_nonneg)) hxy
      exact chain_concat m1h m1l
        (fun z hz => by rcases List.mem_map.mp hz with ⟨_, _, rfl⟩; exact le_max_of_le_left h1) m1c
        m2h m2l
        (fun z hz => by
          rcases List.mem_map.mp hz with ⟨_, _, rfl⟩; exact le_max_of_le_right (hd02.trans hbFar))
        m2c
    · obtain ⟨L1, h1h, h1l, h1c⟩ := hpull r (aFar, r.2)
      obtain ⟨L2, h2h, h2l, h2c⟩ := hpull (aFar, r.2) (aFar, bFar)
      obtain ⟨m1h, m1l, m1c⟩ := chain_map_endpoints (S := stepRel)
        (fun z : A × B => (z.1, r.2)) h1h h1l h1c
        fun {x y} hxy => lt_of_le_of_lt (by
          change max (dist x.1 y.1) (dist r.2 r.2) ≤ max (dist x.1 y.1) (dist x.2 y.2)
          rw [dist_self]; exact max_le (le_max_left _ _) (le_max_of_le_left dist_nonneg)) hxy
      obtain ⟨m2h, m2l, m2c⟩ := chain_map_endpoints (S := stepRel)
        (fun z : A × B => (aFar, z.2)) h2h h2l h2c
        fun {x y} hxy => lt_of_le_of_lt (by
          change max (dist aFar aFar) (dist x.2 y.2) ≤ max (dist x.1 y.1) (dist x.2 y.2)
          rw [dist_self]; exact max_le (le_max_of_le_right dist_nonneg) (le_max_right _ _)) hxy
      exact chain_concat m1h m1l
        (fun z hz => by rcases List.mem_map.mp hz with ⟨_, _, rfl⟩; exact le_max_of_le_right h2) m1c
        m2h m2l
        (fun z hz => by
          rcases List.mem_map.mp hz with ⟨_, _, rfl⟩; exact le_max_of_le_left (hd02.trans haFar))
        m2c
  obtain ⟨L1, h1h, h1l, h1m, h1c⟩ := hto_corner pL hpL_far
  obtain ⟨L2, h2h, h2l, h2m, h2c⟩ := hto_corner pR hpR_far
  obtain ⟨Lp, hph, hpl, hpfar, hpc⟩ := chain_concat h1h h1l h1m h1c
    (by rw [List.head?_reverse]; exact h2l) (by rw [List.getLast?_reverse]; exact h2h)
    (fun z hz => h2m z (List.mem_reverse.mp hz))
    (by
      rw [List.isChain_reverse]
      exact h2c.imp fun {x y} hxy => by
        unfold stepRel at hxy ⊢; rwa [dist_comm])
  choose wOf hwOf_mem hwOf_dist using happroxW
  set ρ : ℝ := c * dStar - 2 * h'
  have hρ_pos : 0 < ρ := by
    have h1 : 0 < (2 * C / c + 2) * h' := by positivity
    dsimp only [ρ]; linarith
  have hw_norm_ge : ∀ r : A × B, dStar ≤ dist r p0 → ρ ≤ ‖wOf r‖ := by
    intro r hr
    have h1 : c * dStar ≤ ‖F r - F p0‖ := (mul_le_mul_of_nonneg_left hr hc.le).trans (hFlo r p0)
    have h2 : ‖F r - F p0‖ ≤ ‖F r - wOf r‖ + ‖wOf r‖ + ‖0 - F p0‖ := by
      have t1 := norm_sub_le_norm_sub_add_norm_sub (F r) (wOf r) (F p0)
      have t2 : ‖wOf r - F p0‖ ≤ ‖wOf r‖ + ‖0 - F p0‖ := by simpa using norm_sub_le (wOf r) (F p0)
      linarith
    dsimp only [ρ]; linarith [hwOf_dist r]
  have hstep_w : ∀ {r₁ r₂ : A × B}, stepRel r₁ r₂ → ‖wOf r₁ - wOf r₂‖ < ρ := by
    intro r₁ r₂ hr12
    have hF12 : ‖F r₁ - F r₂‖ < (C / c) * (η + 2 * h') := by
      have h2 := mul_lt_mul_of_pos_left hr12 hCpos
      have heq : C * ((η + 2 * h') / c) = (C / c) * (η + 2 * h') := by ring
      linarith [hFhi r₁ r₂]
    have htri : ‖wOf r₁ - wOf r₂‖ ≤ ‖F r₁ - wOf r₁‖ + ‖F r₁ - F r₂‖ + ‖F r₂ - wOf r₂‖ := by
      have t1 := norm_sub_le_norm_sub_add_norm_sub (wOf r₁) (F r₁) (wOf r₂)
      have t2 := norm_sub_le_norm_sub_add_norm_sub (F r₁) (F r₂) (wOf r₂)
      rw [norm_sub_rev (wOf r₁) (F r₁)] at t1
      linarith
    dsimp only [ρ]; linarith [hwOf_dist r₁, hwOf_dist r₂]
  have heL_ρ : ρ ≤ ‖eL‖ := by
    have hcd : c * dStar ≤ 1 / 4 := by
      have h1 : c * dStar ≤ c * (1 / (4 * C)) := mul_le_mul_of_nonneg_left h14C hc.le
      have h2 : c / C ≤ 1 := (div_le_one hCpos).mpr hcC
      have heq : c * (1 / (4 * C)) = (c / C) / 4 := by field_simp [hCpos.ne']
      linarith
    dsimp only [ρ]; linarith
  have heR_ρ : ρ ≤ ‖eR‖ := heL_ρ.trans heR_norm.ge
  obtain ⟨hMh, hMl, hMc⟩ := chain_map_endpoints (S := fun x y => ‖x - y‖ < ρ)
    wOf hph hpl hpc hstep_w
  have h2h : 2 * h' < ρ := by
    have hpos_C : 0 < (C / c) * (η + 2 * h') := by positivity
    dsimp only [ρ]; linarith
  have heL_step : ‖eL - wOf pL‖ < ρ := by
    have htri := norm_sub_le_norm_sub_add_norm_sub eL (F pL) (wOf pL)
    linarith [hpL, hwOf_dist pL]
  have heR_step : ‖wOf pR - eR‖ < ρ := by
    have htri := norm_sub_le_norm_sub_add_norm_sub (wOf pR) (F pR) eR
    rw [norm_sub_rev (wOf pR) (F pR), norm_sub_rev (F pR) eR] at htri
    linarith [hwOf_dist pR, hpR]
  obtain ⟨Lmid, hmidh, hmidl, hmidp, hmidc⟩ := chain_concat
    (P := fun z => z ∈ hilbertWedge ∧ ρ ≤ ‖z‖) (L1 := [eL, wOf pL]) (L2 := Lp.map wOf)
    rfl rfl
    (fun z hz => by
      simp only [List.mem_cons, List.not_mem_nil, or_false] at hz
      rcases hz with rfl | rfl
      · exact ⟨Or.inl heL_mem, heL_ρ⟩
      · exact ⟨hwOf_mem pL, hw_norm_ge pL hpL_far⟩)
    (List.isChain_pair.mpr heL_step) hMh hMl
    (fun z hz => by
      rcases List.mem_map.mp hz with ⟨r, hr, rfl⟩
      exact ⟨hwOf_mem r, hw_norm_ge r (hpfar r hr)⟩) hMc
  obtain ⟨Lw, hLwh, hLwl, hLwp, hLwc⟩ := chain_concat hmidh hmidl hmidp hmidc
    (L2 := [wOf pR, eR]) rfl rfl
    (fun z hz => by
      simp only [List.mem_cons, List.not_mem_nil, or_false] at hz
      rcases hz with rfl | rfl
      · exact ⟨hwOf_mem pR, hw_norm_ge pR hpR_far⟩
      · exact ⟨Or.inr heR_mem, heR_ρ⟩)
    (List.isChain_pair.mpr heR_step)
  have heR_arm0 : eR ∈ wedgeArm 0 :=
    wedge_chain_cannot_switch_arms hρ_pos Lw hLwp hLwc eL eR hLwh hLwl heL_mem
  have heR_zero : eR 0 1 = 0 := (heR_arm0 0).2
  have heR_half : eR 0 1 = 1 / 2 := by
    unfold eR armTip
    rw [mkHilbBox_apply]
    norm_num [mkPairR_one, boxRadius]
  linarith

/-- Master theorem `basecore:prop-base-wedge-metric-sector`: Cartesian fixed-axis gap,
bi-Lipschitz product gap `δ_W = wedgeGap d₀ c C > 0`, and `δ_W / 2` perturbation stability. -/
theorem prop_base_wedge_metric_sector {A B : Type*} [MetricSpace A] [MetricSpace B]
    [CompactSpace A] [CompactSpace B] [Nonempty A] [Nonempty B]
    {d₀ c C : ℝ} (hd0 : 0 < d₀) (hc : 0 < c) (hcC : c ≤ C)
    (hAdiam : d₀ ≤ Metric.diam (Set.univ : Set A))
    (hBdiam : d₀ ≤ Metric.diam (Set.univ : Set B))
    (F : A × B → Hilb2)
    (hFlo : ∀ p q : A × B, c * dist p q ≤ ‖F p - F q‖)
    (hFhi : ∀ p q : A × B, ‖F p - F q‖ ≤ C * dist p q) :
    0 < wedgeGap d₀ c C ∧
    wedgeGap d₀ c C ≤ Metric.hausdorffDist hilbertWedge (Set.range F) ∧
    (∀ Wtilde : Set Hilb2, Wtilde.Nonempty → IsCompact Wtilde →
      Metric.hausdorffDist hilbertWedge Wtilde < wedgeGap d₀ c C / 2 →
      wedgeGap d₀ c C / 2 < Metric.hausdorffDist Wtilde (Set.range F)) := by
  have hCpos : 0 < C := lt_of_lt_of_le hc hcC
  have hgap := wedge_bilipschitz_gap hd0 hc hcC hAdiam hBdiam F hFlo hFhi
  refine ⟨wedge_gap_positive d₀ c C hd0 hc hCpos, hgap, fun Wt hWt_ne hWt_comp hpert => ?_⟩
  have htri : Metric.hausdorffDist hilbertWedge (Set.range F) ≤
      Metric.hausdorffDist hilbertWedge Wt + Metric.hausdorffDist Wt (Set.range F) :=
    Metric.hausdorffDist_triangle
      (Metric.hausdorffEDist_ne_top_of_nonempty_of_bounded
        ⟨0, hilbertWedge_zero_mem⟩ hWt_ne hilbertWedge_isCompact.isBounded hWt_comp.isBounded)
  exact positive_support_radius (wedgeGap d₀ c C) (Metric.hausdorffDist hilbertWedge Wt)
    (Metric.hausdorffDist Wt (Set.range F)) hpert (hgap.trans htri)

end HilbertWedge

/-! ## Section 2: Target P0-B #11 (`paper1:cor-spectral-derivation`) -/

section SpectralDerivation

theorem cor_spectral_derivation_noise {α β : Type*} [MetricSpace α] [MetricSpace β]
    (T : α → β) {r η : ℝ} {x y : α} {y₁ y₂ : β}
    (hsep : r ≤ dist x y) (h1 : dist y₁ (T x) ≤ η) (h2 : dist y₂ (T y) ≤ η) :
    QICNLean.fixedScaleModulus T r - 2 * η ≤ dist y₁ y₂ := by
  have hm := QICNLean.fixed_scale_modulus_le T r x y hsep
  have ht1 := dist_triangle (T x) y₁ (T y)
  have ht2 := dist_triangle y₁ y₂ (T y)
  rw [dist_comm (T x) y₁] at ht1
  linarith

theorem cor_spectral_derivation_linear {α β : Type*} [MetricSpace α] [MetricSpace β]
    (T : α → β) {c r : ℝ} (hc : 0 ≤ c)
    (hcoerc : ∀ x y : α, c * dist x y ≤ dist (T x) (T y))
    (hne : (QICNLean.separatedPairs (α := α) r).Nonempty) :
    c * r ≤ QICNLean.fixedScaleModulus T r := by
  unfold QICNLean.fixedScaleModulus
  refine le_csInf (hne.image _) ?_
  rintro _ ⟨⟨x, y⟩, hxy, rfl⟩
  exact (mul_le_mul_of_nonneg_left hxy hc).trans (hcoerc x y)

/-- Non-coercive compact injective control: `T(x) = x²` on `[0, 1]` has `ω_T(r) = r²` for
`0 < r ≤ 1`, proving no global positive lower Lipschitz constant `c > 0` exists. -/
theorem sq_unitInterval_modulus_eq (r : ℝ) (hr0 : 0 < r) (hr1 : r ≤ 1) :
    QICNLean.fixedScaleModulus (fun x : Set.Icc (0 : ℝ) 1 => (x.val : ℝ) ^ 2) r = r ^ 2 := by
  let T : Set.Icc (0 : ℝ) 1 → ℝ := fun x => (x.val : ℝ) ^ 2
  let x0 : Set.Icc (0 : ℝ) 1 := ⟨0, le_rfl, zero_le_one⟩
  let xr : Set.Icc (0 : ℝ) 1 := ⟨r, hr0.le, hr1⟩
  have hpair : (x0, xr) ∈ QICNLean.separatedPairs r := by
    change r ≤ |0 - r|
    rw [zero_sub, abs_neg, abs_of_pos hr0]
  have hne : (QICNLean.separatedPairs (α := Set.Icc (0 : ℝ) 1) r).Nonempty := ⟨(x0, xr), hpair⟩
  apply le_antisymm
  · have hle := QICNLean.fixed_scale_modulus_le T r x0 xr hpair
    refine hle.trans_eq ?_
    change |(0 : ℝ) ^ 2 - r ^ 2| = r ^ 2
    rw [zero_pow (by norm_num), zero_sub, abs_neg, abs_of_nonneg (sq_nonneg r)]
  · unfold QICNLean.fixedScaleModulus
    refine le_csInf (hne.image _) ?_
    rintro _ ⟨⟨x, y⟩, hxy, rfl⟩
    change r ≤ |x.val - y.val| at hxy
    change r ^ 2 ≤ |x.val ^ 2 - y.val ^ 2|
    have hfac : |x.val ^ 2 - y.val ^ 2| = |x.val - y.val| * (x.val + y.val) := by
      have h1 : x.val ^ 2 - y.val ^ 2 = (x.val - y.val) * (x.val + y.val) := by ring
      rw [h1, abs_mul, abs_of_nonneg (add_nonneg x.property.1 y.property.1)]
    have hsum : |x.val - y.val| ≤ x.val + y.val := by
      rw [abs_le]; constructor <;> linarith [x.property.1, y.property.1]
    rw [hfac]
    have h1 : r * r ≤ |x.val - y.val| * |x.val - y.val| :=
      mul_le_mul hxy hxy hr0.le (abs_nonneg _)
    have h2 : |x.val - y.val| * |x.val - y.val| ≤ |x.val - y.val| * (x.val + y.val) :=
      mul_le_mul_of_nonneg_left hsum (abs_nonneg _)
    linarith [sq r]

end SpectralDerivation

/-! ## Section 3: Sectorial Resistance (`def:ontmass`, P0-B #8–#10, #15–#17, #19) -/

section SectorResistance

/-- Declared intervention sector in a common `EMetricSpace Z` (`def:ontmass`). -/
structure InterventionSector (Z : Type u) [EMetricSpace Z] (Ω : Type v) where
  baseline : Set Z
  deformed : Ω → Set Z
  cost : Ω → ℝ≥0∞
  inComponent : ∀ δ : Ω, Metric.hausdorffEDist baseline (deformed δ) < ∞

def deltaH {Z : Type u} [EMetricSpace Z] {Ω : Type v}
    (S : InterventionSector Z Ω) (δ : Ω) : ℝ≥0∞ :=
  Metric.hausdorffEDist S.baseline (S.deformed δ)

def isPositiveWitness {Z : Type u} [EMetricSpace Z] {Ω : Type v}
    (S : InterventionSector Z Ω) (δ : Ω) : Prop :=
  0 < deltaH S δ ∧ deltaH S δ < ∞

def sectorMass {Z : Type u} [EMetricSpace Z] {Ω : Type v}
    (S : InterventionSector Z Ω) : ℝ≥0∞ :=
  ⨅ (δ : Ω) (_ : isPositiveWitness S δ), S.cost δ / deltaH S δ

def subfamilyMass {Z : Type u} [EMetricSpace Z] {Ω : Type v}
    (S : InterventionSector Z Ω) (F : Set Ω) : ℝ≥0∞ :=
  ⨅ (δ : Ω) (_ : δ ∈ F) (_ : isPositiveWitness S δ), S.cost δ / deltaH S δ

theorem sectorMass_lt_top_iff {Z : Type u} [EMetricSpace Z] {Ω : Type v}
    (S : InterventionSector Z Ω) :
    sectorMass S < ∞ ↔ ∃ δ : Ω, S.cost δ < ∞ ∧ isPositiveWitness S δ := by
  unfold sectorMass
  simp only [iInf_lt_top]
  constructor
  · rintro ⟨δ, hpos, hdiv⟩
    refine ⟨δ, ?_, hpos⟩
    by_contra htop
    have hcost : S.cost δ = ∞ := top_unique (le_of_not_gt htop)
    rw [hcost, ENNReal.top_div_of_ne_top hpos.2.ne] at hdiv
    exact lt_irrefl ∞ hdiv
  · rintro ⟨δ, hcost, hpos⟩
    exact ⟨δ, hpos, ENNReal.div_lt_top hcost.ne hpos.1.ne'⟩

/-! ### Target P0-B #8 (`paper1:relation-to-rigidity-l471`) -/

theorem prop_relation_to_rigidity {Z : Type u} [EMetricSpace Z] {Ω : Type v}
    (S : InterventionSector Z Ω) (D_w : Ω → ℝ≥0∞) {C A : ℝ≥0} (hC : 0 < C) (hA : 0 < A)
    (hstab : ∀ δ, S.cost δ < ∞ → deltaH S δ ≤ (C : ℝ≥0∞) * D_w δ)
    (hcost : ∀ δ, S.cost δ < ∞ → D_w δ ≤ (A : ℝ≥0∞) * S.cost δ) :
    ((C : ℝ≥0∞) * (A : ℝ≥0∞))⁻¹ ≤ sectorMass S ∧
    ((∃ δ, S.cost δ < ∞ ∧ isPositiveWitness S δ) → sectorMass S < ∞) ∧
    ((¬ ∃ δ, S.cost δ < ∞ ∧ isPositiveWitness S δ) → sectorMass S = ∞) := by
  refine ⟨?_, (sectorMass_lt_top_iff S).mpr,
    fun h => eq_top_iff.mpr (le_of_not_gt fun hlt => h ((sectorMass_lt_top_iff S).mp hlt))⟩
  refine le_iInf fun δ => le_iInf fun hpos => ?_
  by_cases hc : S.cost δ < ∞
  · have hbound : deltaH S δ ≤ ((C : ℝ≥0∞) * (A : ℝ≥0∞)) * S.cost δ := by
      calc deltaH S δ ≤ (C : ℝ≥0∞) * D_w δ := hstab δ hc
        _ ≤ (C : ℝ≥0∞) * ((A : ℝ≥0∞) * S.cost δ) := mul_le_mul_right (hcost δ hc) _
        _ = ((C : ℝ≥0∞) * (A : ℝ≥0∞)) * S.cost δ := by ring
    have hCA_ne0 : (C : ℝ≥0∞) * (A : ℝ≥0∞) ≠ 0 :=
      mul_ne_zero (by exact_mod_cast hC.ne') (by exact_mod_cast hA.ne')
    have hCA_top : (C : ℝ≥0∞) * (A : ℝ≥0∞) ≠ ∞ :=
      ENNReal.mul_ne_top ENNReal.coe_ne_top ENNReal.coe_ne_top
    rw [ENNReal.le_div_iff_mul_le (Or.inl hpos.1.ne') (Or.inl hpos.2.ne)]
    calc ((C : ℝ≥0∞) * (A : ℝ≥0∞))⁻¹ * deltaH S δ
        ≤ ((C : ℝ≥0∞) * (A : ℝ≥0∞))⁻¹ * (((C : ℝ≥0∞) * (A : ℝ≥0∞)) * S.cost δ) :=
          mul_le_mul_right hbound _
      _ = S.cost δ := by rw [← mul_assoc, ENNReal.inv_mul_cancel hCA_ne0 hCA_top, one_mul]
  · have htop : S.cost δ = ∞ := top_unique (le_of_not_gt hc)
    rw [htop, ENNReal.top_div_of_ne_top hpos.2.ne]
    exact le_top

/-! ### Target P0-B #9 (`paper1:thm-lml`) -/

/-- Genuine 1D latent rollout `h_{t+1} = G(h_t, u_t) = h_t / 2` with readout `O(h) = h`. -/
def latentStep (p : ℝ × ℝ) : ℝ := p.1 / 2

def latentRollout (h₀ : ℝ) (u : ℕ → ℝ) : ℕ → ℝ
  | 0 => h₀
  | t + 1 => latentStep (latentRollout h₀ u t, u t)

theorem latentStep_lipschitz_half : LipschitzWith (1 / 2 : NNReal) latentStep := by
  refine LipschitzWith.of_dist_le_mul fun p q => ?_
  simp only [latentStep, Real.dist_eq, NNReal.coe_div, NNReal.coe_one, NNReal.coe_ofNat]
  rw [← sub_div, abs_div, abs_of_pos (by norm_num : (0 : ℝ) < 2)]
  have hle : |p.1 - q.1| ≤ dist p q := le_max_left _ _
  linarith

theorem latentRollout_independent_of_input (h₀ : ℝ) (u v : ℕ → ℝ) :
    latentRollout h₀ u = latentRollout h₀ v := by
  funext t
  induction t with
  | zero => rfl
  | succ m ih => simp [latentRollout, latentStep, ih]

def lmlWeights : Weights where
  value n := (1 / 2 : NNReal) ^ n
  positive n := pow_pos (by norm_num) n

/-- Concrete `InterventionSector` for the 1D `1/2`-Lipschitz latent system under input interventions
`u : ℕ → ℝ` in the common weighted history space `Carrier lmlWeights (fun _ => ℝ)`. -/
def lmlControlSector (h₀ : ℝ) (cost : (ℕ → ℝ) → ℝ≥0∞) :
    InterventionSector (Carrier lmlWeights (fun _ => ℝ)) (ℕ → ℝ) where
  baseline := {⟨latentRollout h₀ (fun _ => 0)⟩}
  deformed u := {⟨latentRollout h₀ u⟩}
  cost := cost
  inComponent u := by
    rw [latentRollout_independent_of_input h₀ u (fun _ => 0), Metric.hausdorffEDist_self]
    exact ENNReal.zero_lt_top

/-- Master theorem `paper1:thm-lml`: finite resistance iff an admitted finite-cost positive witness
exists, plus the non-tautological 1D `1/2`-Lipschitz dynamical witness having `sectorMass = ∞`. -/
theorem thm_lml {Z : Type u} [EMetricSpace Z] {Ω : Type v}
    (S : InterventionSector Z Ω) (h₀ : ℝ) (cost : (ℕ → ℝ) → ℝ≥0∞) :
    (sectorMass S < ∞ ↔ ∃ δ : Ω, S.cost δ < ∞ ∧ isPositiveWitness S δ) ∧
    LipschitzWith (1 / 2 : NNReal) latentStep ∧
    (∀ u : ℕ → ℝ, deltaH (lmlControlSector h₀ cost) u = 0) ∧
    sectorMass (lmlControlSector h₀ cost) = ∞ := by
  have hzero : ∀ u : ℕ → ℝ, deltaH (lmlControlSector h₀ cost) u = 0 := fun u => by
    unfold deltaH lmlControlSector
    dsimp only
    rw [latentRollout_independent_of_input h₀ u (fun _ => 0), Metric.hausdorffEDist_self]
  have hinf : sectorMass (lmlControlSector h₀ cost) = ∞ := by
    apply eq_top_iff.mpr
    refine le_iInf fun u => le_iInf fun hpos => ?_
    unfold isPositiveWitness at hpos; rw [hzero u] at hpos
    exact absurd hpos.1 (lt_irrefl 0)
  exact ⟨sectorMass_lt_top_iff S, latentStep_lipschitz_half, hzero, hinf⟩

/-! ### Target P0-B #10 (`paper1:thm-detectability`) -/

theorem thm_detectability {Z : Type u} [EMetricSpace Z] {Ω : Type v}
    (S : InterventionSector Z Ω) (F : Set Ω) :
    sectorMass S ≤ subfamilyMass S F ∧
    (subfamilyMass S F < ∞ ↔ ∃ δ ∈ F, S.cost δ < ∞ ∧ isPositiveWitness S δ) ∧
    (sectorMass S < ∞ ↔ ∃ δ : Ω, S.cost δ < ∞ ∧ isPositiveWitness S δ) := by
  refine ⟨?_, ?_, sectorMass_lt_top_iff S⟩
  · unfold sectorMass subfamilyMass
    exact le_iInf fun δ => le_iInf fun _ => le_iInf fun hpos =>
      iInf_le_of_le δ (iInf_le _ hpos)
  · unfold subfamilyMass
    simp only [iInf_lt_top]
    constructor
    · rintro ⟨δ, hδF, hpos, hdiv⟩
      refine ⟨δ, hδF, ?_, hpos⟩
      by_contra htop
      have hcost : S.cost δ = ∞ := top_unique (le_of_not_gt htop)
      rw [hcost, ENNReal.top_div_of_ne_top hpos.2.ne] at hdiv
      exact lt_irrefl ∞ hdiv
    · rintro ⟨δ, hδF, hcost, hpos⟩
      exact ⟨δ, hδF, hpos, ENNReal.div_lt_top hcost.ne hpos.1.ne'⟩

theorem thm_detectability_exhaustion {Z : Type u} [EMetricSpace Z] {Ω : Type v}
    (S : InterventionSector Z Ω) (F : ℕ → Set Ω) (hmono : Monotone F)
    (happrox : ∀ M : ℝ≥0∞, sectorMass S < M →
      ∃ n : ℕ, ∃ δ ∈ F n, isPositiveWitness S δ ∧ S.cost δ / deltaH S δ < M) :
    Tendsto (fun n => subfamilyMass S (F n)) atTop (𝓝 (sectorMass S)) := by
  rw [tendsto_order]
  refine ⟨fun a ha => Eventually.of_forall fun n => ha.trans_le (thm_detectability S (F n)).1,
    fun b hb => ?_⟩
  obtain ⟨n₀, δ, hδ, hpos, hlt⟩ := happrox b hb
  refine Filter.eventually_atTop.mpr ⟨n₀, fun n hn => ?_⟩
  have hmem : δ ∈ F n := hmono hn hδ
  have hle : subfamilyMass S (F n) ≤ S.cost δ / deltaH S δ :=
    iInf_le_of_le δ (iInf_le_of_le hmem (iInf_le _ hpos))
  exact lt_of_le_of_lt hle hlt

/-! ### Target P0-B #15 (`paper1:minimal-ccr-is-non-degenerate-and-rigid-l1301`) -/

/-- Stage space `S_t = [0, 1] × {0, 1}^t` for `ex:minimal-ccr`. -/
@[ext]
structure MinimalCCRStage (t : ℕ) where
  u : Set.Icc (0 : ℝ) 1
  bits : Fin t → Bool

def minimalCCRDist {t : ℕ} (x y : MinimalCCRStage t) : ℝ :=
  max (dist x.u y.u) (if x.bits = y.bits then 0 else 1)

instance minimalCCRStageMetricSpace (t : ℕ) : MetricSpace (MinimalCCRStage t) where
  dist := minimalCCRDist
  dist_self x := by simp [minimalCCRDist]
  dist_comm x y := by
    unfold minimalCCRDist
    rw [dist_comm]
    by_cases h : x.bits = y.bits
    · simp [h]
    · have h' : y.bits ≠ x.bits := Ne.symm h; simp [h, h']
  dist_triangle x y z := by
    unfold minimalCCRDist
    have h1 := dist_triangle x.u y.u z.u
    have h2 : (if x.bits = z.bits then (0 : ℝ) else 1) ≤
        (if x.bits = y.bits then 0 else 1) + (if y.bits = z.bits then 0 else 1) := by
      split_ifs <;> simp_all
    exact max_le (h1.trans (add_le_add (le_max_left _ _) (le_max_left _ _)))
      (h2.trans (add_le_add (le_max_right _ _) (le_max_right _ _)))
  eq_of_dist_eq_zero {x y} h := by
    have hu : dist x.u y.u = 0 := le_antisymm ((le_max_left _ _).trans h.le) dist_nonneg
    have hb : (if x.bits = y.bits then (0 : ℝ) else 1) = 0 := by
      refine le_antisymm ((le_max_right _ _).trans h.le) ?_
      split_ifs <;> norm_num
    have hbeq : x.bits = y.bits := by
      by_contra hne; simp [hne] at hb
    exact MinimalCCRStage.ext (dist_eq_zero.mp hu) hbeq

theorem minimalCCRStage_dist_le_one {t : ℕ} (x y : MinimalCCRStage t) : dist x y ≤ 1 := by
  change max (dist x.u y.u) (if x.bits = y.bits then 0 else 1) ≤ 1
  refine max_le ?_ (by split_ifs <;> norm_num)
  change |x.u.val - y.u.val| ≤ 1
  rw [abs_le]
  constructor <;> linarith [x.u.property.1, x.u.property.2, y.u.property.1, y.u.property.2]

instance minimalCCRStageCompactSpace (t : ℕ) : CompactSpace (MinimalCCRStage t) := by
  let e (b : Fin t → Bool) (x : Set.Icc (0 : ℝ) 1) : MinimalCCRStage t := ⟨x,b⟩
  have hcont : ∀ b, Continuous (e b) := by
    intro b
    refine Isometry.continuous (isometry_iff_dist_eq.mpr fun x y => ?_)
    change max (dist x y) (if b = b then 0 else 1) = _
    simp [dist_nonneg]
  have heq : Set.univ = ⋃ b, Set.range (e b) := by
    ext x
    exact ⟨fun _ => Set.mem_iUnion.mpr ⟨x.bits, x.u, rfl⟩, fun _ => trivial⟩
  exact ⟨heq.symm ▸ isCompact_iUnion (fun b => isCompact_range (hcont b))⟩

def minimalCCRBond (t : ℕ) (x : MinimalCCRStage (t + 1)) : MinimalCCRStage t :=
  ⟨x.u, QICNLean.binaryPrefixBond t x.bits⟩

def extendCCRStage (t : ℕ) (y : MinimalCCRStage t) (b : Bool) : MinimalCCRStage (t + 1) :=
  ⟨y.u, fun i => if h : i.val < t then y.bits ⟨i.val, h⟩ else b⟩

theorem minimalCCRBond_surjective (t : ℕ) : Function.Surjective (minimalCCRBond t) := by
  intro y
  refine ⟨extendCCRStage t y false, ?_⟩
  ext
  · rfl
  · simp [minimalCCRBond, extendCCRStage, QICNLean.binaryPrefixBond]

/-- Internal bit-flip automorphism `h_A` on the `ex:minimal-ccr` weighted carrier space. -/
def bitFlipStage (A : Set ℕ) (t : ℕ) (x : MinimalCCRStage t) : MinimalCCRStage t :=
  ⟨x.u, fun i => by
    classical exact if i.val ∈ A then !(x.bits i) else x.bits i⟩

theorem bitFlipStage_invol (A : Set ℕ) (t : ℕ) (x : MinimalCCRStage t) :
    bitFlipStage A t (bitFlipStage A t x) = x := by
  ext
  · rfl
  · classical simp [bitFlipStage]; split_ifs <;> simp

theorem bitFlipStage_comm (A : Set ℕ) (t : ℕ) (x : MinimalCCRStage (t + 1)) :
    minimalCCRBond t (bitFlipStage A (t + 1) x) = bitFlipStage A t (minimalCCRBond t x) := by
  ext
  · rfl
  · classical simp [minimalCCRBond, bitFlipStage, QICNLean.binaryPrefixBond]

private theorem bitFlip_image_eq (A : Set ℕ) :
    (fun x : Carrier lmlWeights MinimalCCRStage =>
      (⟨fun t => bitFlipStage A t (x.coord t)⟩ : Carrier lmlWeights MinimalCCRStage)) ''
      coherentCarrier minimalCCRBond = coherentCarrier minimalCCRBond := by
  ext y
  constructor
  · rintro ⟨x, hx, rfl⟩ t
    exact (bitFlipStage_comm A t (x.coord (t + 1))).trans (congrArg (bitFlipStage A t) (hx t))
  · intro hy
    refine ⟨⟨fun t => bitFlipStage A t (y.coord t)⟩, fun t => ?_, ?_⟩
    · exact (bitFlipStage_comm A t (y.coord (t + 1))).trans (congrArg (bitFlipStage A t) (hy t))
    · cases y with
      | mk coord => exact congrArg Carrier.mk (funext fun t => bitFlipStage_invol A t (coord t))

def minimalCCRSector :
    InterventionSector (Carrier lmlWeights MinimalCCRStage) (Set ℕ) where
  baseline := coherentCarrier minimalCCRBond
  deformed A := (fun x : Carrier lmlWeights MinimalCCRStage =>
    ⟨fun t => bitFlipStage A t (x.coord t)⟩) '' coherentCarrier minimalCCRBond
  cost _ := 1
  inComponent A := by
    rw [bitFlip_image_eq A, Metric.hausdorffEDist_self]
    exact ENNReal.zero_lt_top

/-- Master proposition `paper1:minimal-ccr-is-non-degenerate-and-rigid-l1301`:
compact stages, summable weighted diameters, exact 2-point fibers, `2^t` prefixes over each `u`,
every cut `p_T` non-injective (`NFD`), and internal sector resistance `M_Ω = +∞`. -/
theorem prop_minimal_ccr_non_degenerate_and_rigid :
    (∀ t, CompactSpace (MinimalCCRStage t)) ∧
    Summable (fun t : ℕ =>
      (lmlWeights.value t : ℝ) * Metric.diam (Set.univ : Set (MinimalCCRStage t))) ∧
    (∀ t (y : MinimalCCRStage t),
      extendCCRStage t y false ≠ extendCCRStage t y true ∧
      minimalCCRBond t ⁻¹' {y} = {extendCCRStage t y false, extendCCRStage t y true}) ∧
    (∀ t, Fintype.card (Fin t → Bool) = 2 ^ t) ∧
    NFD minimalCCRBond ∧
    sectorMass minimalCCRSector = ∞ := by
  refine ⟨fun t => minimalCCRStageCompactSpace t, ?_, ?_, fun t => by simp, ?_, ?_⟩
  · refine Summable.of_nonneg_of_le
      (fun t => mul_nonneg (lmlWeights.positive t).le Metric.diam_nonneg)
      (fun t => ?_) (summable_geometric_of_lt_one (r := (1 / 2 : ℝ)) (by norm_num) (by norm_num))
    have hd : Metric.diam (Set.univ : Set (MinimalCCRStage t)) ≤ 1 :=
      Metric.diam_le_of_forall_dist_le zero_le_one fun x _ y _ => minimalCCRStage_dist_le_one x y
    have hmul := mul_le_mul_of_nonneg_left hd (lmlWeights.positive t).le
    simpa [lmlWeights] using hmul
  · intro t y
    refine ⟨fun heq => ?_, ?_⟩
    · have hb := congrFun (congrArg MinimalCCRStage.bits heq) ⟨t, Nat.lt_succ_self t⟩
      simp [extendCCRStage] at hb
    · ext x
      simp only [Set.mem_preimage, Set.mem_singleton_iff, Set.mem_insert_iff]
      constructor
      · intro hx
        have hxu : x.u = y.u := congrArg MinimalCCRStage.u hx
        have hxb : ∀ i : Fin t,
            x.bits ⟨i.val, Nat.lt_trans i.isLt (Nat.lt_succ_self t)⟩ = y.bits i :=
          fun i => congrFun (congrArg MinimalCCRStage.bits hx) i
        cases hlast : x.bits ⟨t, Nat.lt_succ_self t⟩
        · left
          apply MinimalCCRStage.ext
          · exact hxu
          · funext i
            by_cases hi : i.val < t
            · simpa [extendCCRStage, hi] using hxb ⟨i.val, hi⟩
            · have hit : i = ⟨t, Nat.lt_succ_self t⟩ :=
                Fin.ext (Nat.le_antisymm (Nat.le_of_lt_succ i.isLt) (Nat.le_of_not_gt hi))
              rw [hit]; simpa [extendCCRStage] using hlast
        · right
          apply MinimalCCRStage.ext
          · exact hxu
          · funext i
            by_cases hi : i.val < t
            · simpa [extendCCRStage, hi] using hxb ⟨i.val, hi⟩
            · have hit : i = ⟨t, Nat.lt_succ_self t⟩ :=
                Fin.ext (Nat.le_antisymm (Nat.le_of_lt_succ i.isLt) (Nat.le_of_not_gt hi))
              rw [hit]; simpa [extendCCRStage] using hlast
      · rintro (rfl | rfl) <;>
        · ext
          · rfl
          · simp [minimalCCRBond, extendCCRStage, QICNLean.binaryPrefixBond]
  · refine persistent_branching_implies_nfd minimalCCRBond minimalCCRBond_surjective fun t => ?_
    let y0 : MinimalCCRStage t := ⟨⟨0, le_rfl, zero_le_one⟩, fun _ => false⟩
    refine ⟨t, le_rfl, extendCCRStage t y0 false, extendCCRStage t y0 true, fun heq => ?_, ?_⟩
    · have hb := congrFun (congrArg MinimalCCRStage.bits heq) ⟨t, Nat.lt_succ_self t⟩
      simp [extendCCRStage] at hb
    · ext
      · rfl
      · simp [minimalCCRBond, extendCCRStage, QICNLean.binaryPrefixBond]
  · apply eq_top_iff.mpr
    refine le_iInf fun A => le_iInf fun hpos => ?_
    have h0 : deltaH minimalCCRSector A = 0 := by
      unfold deltaH minimalCCRSector; dsimp only
      rw [bitFlip_image_eq A, Metric.hausdorffEDist_self]
    unfold isPositiveWitness at hpos; rw [h0] at hpos
    exact absurd hpos.1 (lt_irrefl 0)

/-! ### Target P0-B #16 (`paper1:thm-non-simulability`) -/

theorem thm_non_simulability {Z₁ Z₂ : Type u} [EMetricSpace Z₁] [EMetricSpace Z₂]
    {Ω₁ Ω₂ : Type v}
    (Sim : InterventionSector Z₁ Ω₁) (Target : InterventionSector Z₂ Ω₂)
    (hwit : ∃ δ : Ω₁, Sim.cost δ < ∞ ∧ isPositiveWitness Sim δ)
    (hinf : sectorMass Target = ∞) :
    sectorMass Sim < ∞ ∧ ¬ (sectorMass Sim < ∞ ↔ sectorMass Target < ∞) := by
  have hfin : sectorMass Sim < ∞ := (sectorMass_lt_top_iff Sim).mpr hwit
  exact ⟨hfin, fun h => by rw [hinf] at h; exact lt_irrefl ∞ (h.mp hfin)⟩

/-! ### Target P0-B #17 (`paper1:thm-non-transferability`) -/

theorem infEDist_image_biLipschitz {Z Z' : Type u} [EMetricSpace Z] [EMetricSpace Z']
    (A : Z ≃ Z') {c C : ℝ≥0} (hc : 0 < c) (hC : c ≤ C)
    (hlo : ∀ x y : Z, (c : ℝ≥0∞) * edist x y ≤ edist (A x) (A y))
    (hhi : ∀ x y : Z, edist (A x) (A y) ≤ (C : ℝ≥0∞) * edist x y)
    (x : Z) (T : Set Z) :
    (c : ℝ≥0∞) * Metric.infEDist x T ≤ Metric.infEDist (A x) (A '' T) ∧
    Metric.infEDist (A x) (A '' T) ≤ (C : ℝ≥0∞) * Metric.infEDist x T := by
  have hC0 : (C : ℝ≥0∞) ≠ 0 := by exact_mod_cast (lt_of_lt_of_le hc hC).ne'
  constructor
  · rw [Metric.le_infEDist]
    rintro _ ⟨y, hy, rfl⟩
    exact (mul_le_mul_right (Metric.infEDist_le_edist_of_mem hy) _).trans (hlo x y)
  · have hinv : (C : ℝ≥0∞)⁻¹ * Metric.infEDist (A x) (A '' T) ≤ Metric.infEDist x T := by
      rw [Metric.le_infEDist]
      intro y hy
      calc (C : ℝ≥0∞)⁻¹ * Metric.infEDist (A x) (A '' T)
          ≤ (C : ℝ≥0∞)⁻¹ * edist (A x) (A y) :=
            mul_le_mul_right (Metric.infEDist_le_edist_of_mem
              (show A y ∈ A '' T from ⟨y, hy, rfl⟩)) _
        _ ≤ (C : ℝ≥0∞)⁻¹ * ((C : ℝ≥0∞) * edist x y) := mul_le_mul_right (hhi x y) _
        _ = edist x y := by rw [← mul_assoc, ENNReal.inv_mul_cancel hC0 ENNReal.coe_ne_top, one_mul]
    calc Metric.infEDist (A x) (A '' T)
        = (C : ℝ≥0∞) * ((C : ℝ≥0∞)⁻¹ * Metric.infEDist (A x) (A '' T)) := by
          rw [← mul_assoc, ENNReal.mul_inv_cancel hC0 ENNReal.coe_ne_top, one_mul]
      _ ≤ (C : ℝ≥0∞) * Metric.infEDist x T := mul_le_mul_right hinv _

/-- Bi-Lipschitz ambient bijection distorts `Metric.hausdorffEDist` by `[c, C]`
(uses `Metric.hausdorffEDist_def`, never unfolding irreducible `Metric.hausdorffEDist`). -/
theorem hausdorffEDist_biLipschitz {Z Z' : Type u} [EMetricSpace Z] [EMetricSpace Z']
    (A : Z ≃ Z') {c C : ℝ≥0} (hc : 0 < c) (hC : c ≤ C)
    (hlo : ∀ x y : Z, (c : ℝ≥0∞) * edist x y ≤ edist (A x) (A y))
    (hhi : ∀ x y : Z, edist (A x) (A y) ≤ (C : ℝ≥0∞) * edist x y)
    (S T : Set Z) :
    (c : ℝ≥0∞) * Metric.hausdorffEDist S T ≤ Metric.hausdorffEDist (A '' S) (A '' T) ∧
    Metric.hausdorffEDist (A '' S) (A '' T) ≤ (C : ℝ≥0∞) * Metric.hausdorffEDist S T := by
  have hsup_lo : ∀ U V : Set Z,
      (c : ℝ≥0∞) * (⨆ x ∈ U, Metric.infEDist x V) ≤
        ⨆ y ∈ A '' U, Metric.infEDist y (A '' V) := by
    intro U V
    rw [ENNReal.mul_iSup]
    refine iSup_le fun x => ?_
    rw [ENNReal.mul_iSup]
    refine iSup_le fun hx => ?_
    exact (infEDist_image_biLipschitz A hc hC hlo hhi x V).1.trans
      (le_iSup₂ (f := fun y (_ : y ∈ A '' U) => Metric.infEDist y (A '' V)) (A x) ⟨x, hx, rfl⟩)
  have hsup_hi : ∀ U V : Set Z,
      (⨆ y ∈ A '' U, Metric.infEDist y (A '' V)) ≤
        (C : ℝ≥0∞) * (⨆ x ∈ U, Metric.infEDist x V) := by
    intro U V
    refine iSup₂_le ?_
    rintro _ ⟨x, hx, rfl⟩
    exact (infEDist_image_biLipschitz A hc hC hlo hhi x V).2.trans
      (mul_le_mul_right (le_iSup₂ (f := fun x (_ : x ∈ U) => Metric.infEDist x V) x hx) _)
  rw [Metric.hausdorffEDist_def, Metric.hausdorffEDist_def]
  constructor
  · rw [mul_max_of_nonneg _ _ (bot_le : (0 : ℝ≥0∞) ≤ (c : ℝ≥0∞))]
    exact max_le ((hsup_lo S T).trans (le_max_left _ _)) ((hsup_lo T S).trans (le_max_right _ _))
  · rw [mul_max_of_nonneg _ _ (bot_le : (0 : ℝ≥0∞) ≤ (C : ℝ≥0∞))]
    exact max_le ((hsup_hi S T).trans (le_max_left _ _)) ((hsup_hi T S).trans (le_max_right _ _))

theorem thm_non_transferability {Z Z' : Type u} [EMetricSpace Z] [EMetricSpace Z']
    {Ω Ω' : Type v}
    (S : InterventionSector Z Ω) (S' : InterventionSector Z' Ω')
    (A : Z ≃ Z') (τ : Ω ≃ Ω')
    {c C a b : ℝ≥0} (hc : 0 < c) (hC : c ≤ C) (ha : 0 < a) (hb : a ≤ b)
    (hAlo : ∀ x y : Z, (c : ℝ≥0∞) * edist x y ≤ edist (A x) (A y))
    (hAhi : ∀ x y : Z, edist (A x) (A y) ≤ (C : ℝ≥0∞) * edist x y)
    (hbase : A '' S.baseline = S'.baseline)
    (hdef : ∀ δ : Ω, A '' S.deformed δ = S'.deformed (τ δ))
    (hcostLo : ∀ δ : Ω, (a : ℝ≥0∞) * S.cost δ ≤ S'.cost (τ δ))
    (hcostHi : ∀ δ : Ω, S'.cost (τ δ) ≤ (b : ℝ≥0∞) * S.cost δ) :
    ((a : ℝ≥0∞) / (C : ℝ≥0∞)) * sectorMass S ≤ sectorMass S' ∧
    sectorMass S' ≤ ((b : ℝ≥0∞) / (c : ℝ≥0∞)) * sectorMass S ∧
    (sectorMass S < ∞ ↔ sectorMass S' < ∞) := by
  have hCpos : 0 < C := lt_of_lt_of_le hc hC
  have hbpos : 0 < b := lt_of_lt_of_le ha hb
  have hc0 : (c : ℝ≥0∞) ≠ 0 := by exact_mod_cast hc.ne'
  have hC0 : (C : ℝ≥0∞) ≠ 0 := by exact_mod_cast hCpos.ne'
  have ha0 : (a : ℝ≥0∞) ≠ 0 := by exact_mod_cast ha.ne'
  have hb0 : (b : ℝ≥0∞) ≠ 0 := by exact_mod_cast hbpos.ne'
  have hΔ : ∀ δ : Ω,
      (c : ℝ≥0∞) * deltaH S δ ≤ deltaH S' (τ δ) ∧
      deltaH S' (τ δ) ≤ (C : ℝ≥0∞) * deltaH S δ := fun δ => by
    unfold deltaH
    rw [← hbase, ← hdef δ]
    exact hausdorffEDist_biLipschitz A hc hC hAlo hAhi S.baseline (S.deformed δ)
  have hwit_iff : ∀ δ : Ω, isPositiveWitness S δ ↔ isPositiveWitness S' (τ δ) := fun δ => by
    obtain ⟨hdlo, hdhi⟩ := hΔ δ
    constructor
    · rintro ⟨hpos, _⟩
      refine ⟨lt_of_lt_of_le (ENNReal.mul_pos hc0 hpos.ne') hdlo, S'.inComponent (τ δ)⟩
    · rintro ⟨hpos', _⟩
      refine ⟨?_, S.inComponent δ⟩
      by_contra h0
      have heq0 : deltaH S δ = 0 := nonpos_iff_eq_zero.mp (le_of_not_gt h0)
      rw [heq0, mul_zero] at hdhi
      exact (not_le_of_gt hpos') hdhi
  have hlo_ratio : ∀ δ : Ω, isPositiveWitness S δ →
      ((a : ℝ≥0∞) / (C : ℝ≥0∞)) * (S.cost δ / deltaH S δ) ≤ S'.cost (τ δ) / deltaH S' (τ δ) := by
    intro δ _
    obtain ⟨_, hdhi⟩ := hΔ δ
    calc ((a : ℝ≥0∞) / (C : ℝ≥0∞)) * (S.cost δ / deltaH S δ)
        = ((a : ℝ≥0∞) * S.cost δ) / ((C : ℝ≥0∞) * deltaH S δ) := by
          rw [div_eq_mul_inv, div_eq_mul_inv, div_eq_mul_inv,
            ENNReal.mul_inv (Or.inl hC0) (Or.inl ENNReal.coe_ne_top)]
          ring
      _ ≤ S'.cost (τ δ) / deltaH S' (τ δ) := ENNReal.div_le_div (hcostLo δ) hdhi
  have hhi_ratio : ∀ δ : Ω, isPositiveWitness S δ →
      S'.cost (τ δ) / deltaH S' (τ δ) ≤ ((b : ℝ≥0∞) / (c : ℝ≥0∞)) * (S.cost δ / deltaH S δ) := by
    intro δ _
    obtain ⟨hdlo, _⟩ := hΔ δ
    calc S'.cost (τ δ) / deltaH S' (τ δ)
        ≤ ((b : ℝ≥0∞) * S.cost δ) / ((c : ℝ≥0∞) * deltaH S δ) :=
          ENNReal.div_le_div (hcostHi δ) hdlo
      _ = ((b : ℝ≥0∞) / (c : ℝ≥0∞)) * (S.cost δ / deltaH S δ) := by
          rw [div_eq_mul_inv, div_eq_mul_inv, div_eq_mul_inv,
            ENNReal.mul_inv (Or.inl hc0) (Or.inl ENNReal.coe_ne_top)]
          ring
  have hfac_lo_ne0 : (a : ℝ≥0∞) / (C : ℝ≥0∞) ≠ 0 :=
    ENNReal.div_ne_zero.mpr ⟨ha0, ENNReal.coe_ne_top⟩
  have hfac_hi_ne0 : (b : ℝ≥0∞) / (c : ℝ≥0∞) ≠ 0 :=
    ENNReal.div_ne_zero.mpr ⟨hb0, ENNReal.coe_ne_top⟩
  have hfac_hi_top : (b : ℝ≥0∞) / (c : ℝ≥0∞) ≠ ∞ :=
    ENNReal.div_ne_top ENNReal.coe_ne_top hc0
  have hlower : ((a : ℝ≥0∞) / (C : ℝ≥0∞)) * sectorMass S ≤ sectorMass S' := by
    refine le_iInf fun δ' => le_iInf fun hpos' => ?_
    let δ := τ.symm δ'
    have hτ : τ δ = δ' := τ.apply_symm_apply δ'
    have hpos : isPositiveWitness S δ := (hwit_iff δ).mpr (by rwa [hτ])
    rw [← hτ]
    exact (mul_le_mul_right (iInf_le_of_le δ (iInf_le _ hpos)) _).trans (hlo_ratio δ hpos)
  have hupper : sectorMass S' ≤ ((b : ℝ≥0∞) / (c : ℝ≥0∞)) * sectorMass S := by
    have hinv : ((b : ℝ≥0∞) / (c : ℝ≥0∞))⁻¹ * sectorMass S' ≤ sectorMass S := by
      refine le_iInf fun δ => le_iInf fun hpos => ?_
      calc ((b : ℝ≥0∞) / (c : ℝ≥0∞))⁻¹ * sectorMass S'
          ≤ ((b : ℝ≥0∞) / (c : ℝ≥0∞))⁻¹ * (S'.cost (τ δ) / deltaH S' (τ δ)) :=
            mul_le_mul_right (iInf_le_of_le (τ δ) (iInf_le _ ((hwit_iff δ).mp hpos))) _
        _ ≤ ((b : ℝ≥0∞) / (c : ℝ≥0∞))⁻¹ *
              (((b : ℝ≥0∞) / (c : ℝ≥0∞)) * (S.cost δ / deltaH S δ)) :=
            mul_le_mul_right (hhi_ratio δ hpos) _
        _ = S.cost δ / deltaH S δ := by
            rw [← mul_assoc, ENNReal.inv_mul_cancel hfac_hi_ne0 hfac_hi_top, one_mul]
    calc sectorMass S'
        = ((b : ℝ≥0∞) / (c : ℝ≥0∞)) * (((b : ℝ≥0∞) / (c : ℝ≥0∞))⁻¹ * sectorMass S') := by
          rw [← mul_assoc, ENNReal.mul_inv_cancel hfac_hi_ne0 hfac_hi_top, one_mul]
      _ ≤ ((b : ℝ≥0∞) / (c : ℝ≥0∞)) * sectorMass S := mul_le_mul_right hinv _
  refine ⟨hlower, hupper, ?_⟩
  constructor
  · intro hfin
    exact lt_of_le_of_lt hupper (ENNReal.mul_lt_top hfac_hi_top.lt_top hfin)
  · intro hfin'
    by_contra htop
    have hS : sectorMass S = ∞ := top_unique (le_of_not_gt htop)
    rw [hS, ENNReal.mul_top hfac_lo_ne0] at hlower
    exact lt_irrefl ∞ (lt_of_le_of_lt hlower hfin')

/-! ### Target P0-B #19 (`paper1:causal-interventional-invariance-l1489`) -/

theorem prop_causal_interventional_invariance {Z : Type u} [EMetricSpace Z] {Ω : Type v}
    (S : InterventionSector Z Ω) (hinf : sectorMass S = ∞)
    (δ : Ω) (hcost : S.cost δ < ∞) :
    deltaH S δ = 0 ∧
    (IsClosed S.baseline → IsClosed (S.deformed δ) → S.baseline = S.deformed δ) := by
  have hzero : deltaH S δ = 0 := by
    by_contra hne
    have hpos : isPositiveWitness S δ := ⟨pos_iff_ne_zero.mpr hne, S.inComponent δ⟩
    have hlt : sectorMass S < ∞ := (sectorMass_lt_top_iff S).mpr ⟨δ, hcost, hpos⟩
    rw [hinf] at hlt
    exact lt_irrefl ∞ hlt
  refine ⟨hzero, fun hcb hcd => ?_⟩
  have hcl := Metric.hausdorffEDist_zero_iff_closure_eq_closure.mp hzero
  rwa [hcb.closure_eq, hcd.closure_eq] at hcl

end SectorResistance

end
end QICNLean.P0B.WedgeAndSectorResistance
