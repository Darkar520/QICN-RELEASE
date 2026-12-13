import QICNLeanV2.LureSmallGain
import Mathlib.Algebra.Order.BigOperators.Group.Finset
import Mathlib.Analysis.SpecificLimits.Basic
import Mathlib.Tactic.FieldSimp
import Mathlib.Tactic.LinearCombination
import Mathlib.Tactic.Positivity
import Mathlib.Topology.Order.IntermediateValue
import Mathlib.Topology.Order.Lattice

/-!
# Discrete storage and collocated midpoint interconnection of bilateral stops
-/

open scoped BigOperators

namespace QICNLeanV2.StopPassivity

open QICNLeanV2.LureSmallGain (clamp clamp_monotone)

def stopStep (r m d : ℝ) : ℝ := clamp (-r) r (m + d)

noncomputable def storage (s : ℝ) : ℝ := s ^ 2 / 2

private theorem clamp_mem {r : ℝ} (hr : 0 ≤ r) (x : ℝ) :
    -r ≤ clamp (-r) r x ∧ clamp (-r) r x ≤ r :=
  ⟨le_min (by linarith) (le_max_left _ _), min_le_left _ _⟩

theorem clamp_variational {r x v : ℝ} (hr : 0 ≤ r) (hl : -r ≤ v) (hu : v ≤ r) :
    0 ≤ (clamp (-r) r x - x) * (v - clamp (-r) r x) := by
  unfold clamp
  by_cases low : x ≤ -r
  · rw [max_eq_left low, min_eq_right (show -r ≤ r by linarith)]
    exact mul_nonneg (sub_nonneg.mpr low) (sub_nonneg.mpr hl)
  rw [max_eq_right (le_of_not_ge low)]
  by_cases high : r ≤ x
  · rw [min_eq_left high]
    exact mul_nonneg_of_nonpos_of_nonpos (sub_nonpos.mpr high) (sub_nonpos.mpr hu)
  simp [min_eq_right (le_of_not_ge high)]

theorem stop_motion {r m d : ℝ} (hr : 0 ≤ r) (hl : -r ≤ m) (hu : m ≤ r) :
    (stopStep r m d - m) ^ 2 ≤ (stopStep r m d - m) * d ∧
    0 ≤ (stopStep r m d - m) ^ 2 := by
  have hv := clamp_variational (x := m + d) hr hl hu
  dsimp [stopStep]
  exact ⟨by nlinarith, sq_nonneg _⟩

theorem stop_storage {r m d : ℝ} (hr : 0 ≤ r) :
    storage (stopStep r m d) - storage m + storage (stopStep r m d - m)
      ≤ stopStep r m d * d := by
  have hv := clamp_variational (x := m + d) (v := 0) hr (by linarith) hr
  dsimp [storage, stopStep]
  nlinarith

theorem stop_incremental_storage {r m n d e : ℝ} (hr : 0 ≤ r) :
    storage (stopStep r m d - stopStep r n e) - storage (m - n) +
      storage ((stopStep r m d - stopStep r n e) - (m - n))
      ≤ (stopStep r m d - stopStep r n e) * (d - e) := by
  rcases clamp_mem hr (m+d) with ⟨lm,um⟩
  rcases clamp_mem hr (n+e) with ⟨ln,un⟩
  have a := clamp_variational (x := m+d) hr ln un
  have b := clamp_variational (x := n+e) hr lm um
  dsimp [storage, stopStep]
  nlinarith [add_nonneg a b]

def bankPort {ι : Type*} (I : Finset ι) (α m : ι → ℝ) : ℝ := ∑ i ∈ I, α i * m i

noncomputable def bankEnergy {ι : Type*} (I : Finset ι) (α m : ι → ℝ) : ℝ :=
  ∑ i ∈ I, α i * storage (m i)

theorem bank_storage {ι : Type*} (I : Finset ι) (α r m : ι → ℝ) (d : ℝ)
    (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i ∈ I, 0 ≤ r i) :
    let n i := stopStep (r i) (m i) d
    bankEnergy I α n - bankEnergy I α m + bankEnergy I α (fun i => n i - m i)
      ≤ bankPort I α n * d := by
  dsimp only
  have h := Finset.sum_le_sum (s := I) (fun i hi =>
    mul_le_mul_of_nonneg_left (stop_storage (m := m i) (d := d) (hr i hi)) (ha i hi))
  simpa only [bankEnergy, bankPort, mul_add, mul_sub, mul_assoc, Finset.sum_add_distrib,
    Finset.sum_sub_distrib, Finset.sum_mul] using h

theorem bank_incremental_storage {ι : Type*} (I : Finset ι) (α r m n : ι → ℝ)
    (d e : ℝ) (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i ∈ I, 0 ≤ r i) :
    let p i := stopStep (r i) (m i) d - stopStep (r i) (n i) e
    let q i := m i - n i
    bankEnergy I α p - bankEnergy I α q + bankEnergy I α (fun i => p i - q i)
      ≤ bankPort I α p * (d-e) := by
  let p i := stopStep (r i) (m i) d - stopStep (r i) (n i) e
  let q i := m i - n i
  change bankEnergy I α p - bankEnergy I α q + bankEnergy I α (fun i => p i - q i)
    ≤ bankPort I α p * (d-e)
  have hleft : bankEnergy I α p - bankEnergy I α q + bankEnergy I α (fun i => p i - q i) =
      ∑ i ∈ I, α i * (storage (p i) - storage (q i) + storage (p i - q i)) := by
    simp only [bankEnergy, mul_add, mul_sub, Finset.sum_add_distrib, Finset.sum_sub_distrib]
  rw [hleft, bankPort, Finset.sum_mul]
  simp only [mul_assoc]
  exact Finset.sum_le_sum (s := I) (fun i hi =>
    mul_le_mul_of_nonneg_left
      (stop_incremental_storage (m := m i) (n := n i) (d := d) (e := e) (hr i hi)) (ha i hi))

noncomputable def oscillatorEnergy (k x v : ℝ) : ℝ := (v ^ 2 + k * x ^ 2) / 2

theorem midpoint_balance {k D x X v V f q : ℝ}
    (hx : X - x = (v + V)/2)
    (hv : V - v = f - k*(x+X)/2 - D*(X-x) - q) :
    oscillatorEnergy k X V - oscillatorEnergy k x v = (f-q)*(X-x)-D*(X-x)^2 := by
  unfold oscillatorEnergy
  linear_combination (X-x) * hv - (V-v) * hx

theorem passive_closed_step {ι : Type*} (I : Finset ι) (α r m : ι → ℝ)
    {k D x X v V f : ℝ}
    (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i ∈ I, 0 ≤ r i)
    (hx : X-x = (v+V)/2)
    (hv : V-v = f-k*(x+X)/2-D*(X-x) -
      bankPort I α (fun i => stopStep (r i) (m i) (X-x))) :
    let n i := stopStep (r i) (m i) (X-x)
    (oscillatorEnergy k X V + bankEnergy I α n) -
      (oscillatorEnergy k x v + bankEnergy I α m)
      ≤ f*(X-x)-D*(X-x)^2-bankEnergy I α (fun i => n i - m i) := by
  dsimp only
  linarith [midpoint_balance hx hv, bank_storage I α r m (X-x) ha hr]

theorem closed_unforced_lyapunov {ι : Type*} (I : Finset ι) (α r m : ι → ℝ)
    {k D x X v V : ℝ} (hD : 0 ≤ D)
    (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i ∈ I, 0 ≤ r i)
    (hx : X-x = (v+V)/2)
    (hv : V-v = 0-k*(x+X)/2-D*(X-x) -
      bankPort I α (fun i => stopStep (r i) (m i) (X-x))) :
    oscillatorEnergy k X V + bankEnergy I α (fun i => stopStep (r i) (m i) (X-x))
      ≤ oscillatorEnergy k x v + bankEnergy I α m := by
  have noiseFree := passive_closed_step I α r m ha hr hx hv
  have hmem : 0 ≤ bankEnergy I α (fun i => stopStep (r i) (m i) (X-x)-m i) := by
    unfold bankEnergy
    exact Finset.sum_nonneg (fun i hi =>
      mul_nonneg (ha i hi) (div_nonneg (sq_nonneg _) (by norm_num)))
  have damp : 0 ≤ D*(X-x)^2 := mul_nonneg hD (sq_nonneg _)
  linarith

theorem passive_closed_incremental {ι : Type*} (I : Finset ι) (α r m n : ι → ℝ)
    {k D x X v V f y Y w W g : ℝ}
    (ha : ∀ i ∈ I, 0 ≤ α i) (hr : ∀ i ∈ I, 0 ≤ r i)
    (hx : X-x = (v+V)/2) (hy : Y-y = (w+W)/2)
    (hv : V-v = f-k*(x+X)/2-D*(X-x) -
      bankPort I α (fun i => stopStep (r i) (m i) (X-x)))
    (hw : W-w = g-k*(y+Y)/2-D*(Y-y) -
      bankPort I α (fun i => stopStep (r i) (n i) (Y-y))) :
    let p i := stopStep (r i) (m i) (X-x) - stopStep (r i) (n i) (Y-y)
    let q i := m i - n i
    (oscillatorEnergy k (X-Y) (V-W) + bankEnergy I α p) -
      (oscillatorEnergy k (x-y) (v-w) + bankEnergy I α q)
      ≤ (f-g)*((X-x)-(Y-y))-D*((X-x)-(Y-y))^2-bankEnergy I α (fun i => p i - q i) := by
  dsimp only
  have hport : bankPort I α (fun i => stopStep (r i) (m i) (X-x) - stopStep (r i) (n i) (Y-y))
      = bankPort I α (fun i => stopStep (r i) (m i) (X-x)) -
        bankPort I α (fun i => stopStep (r i) (n i) (Y-y)) := by
    simp only [bankPort, mul_sub, Finset.sum_sub_distrib]
  have he := midpoint_balance (x := x-y) (X := X-Y) (v := v-w) (V := V-W)
    (k := k) (D := D) (f := f-g)
    (q := bankPort I α (fun i => stopStep (r i) (m i) (X-x) - stopStep (r i) (n i) (Y-y)))
    (by linarith) (by rw [hport]; linear_combination hv - hw)
  rw [show (X-Y)-(x-y) = (X-x)-(Y-y) by ring] at he
  linarith [bank_incremental_storage I α r m n (X-x) (Y-y) ha hr]

theorem passive_blocks {ι : Type*} (I : Finset ι) (old next supply loss : ι → ℝ)
    (h : ∀ i ∈ I, next i - old i ≤ supply i - loss i) :
    (∑ i ∈ I, next i) - (∑ i ∈ I, old i) ≤ (∑ i ∈ I, supply i) - (∑ i ∈ I, loss i) := by
  simpa only [Finset.sum_sub_distrib] using Finset.sum_le_sum (s := I) h

def portEquation {ι : Type*} (I : Finset ι) (a : ℝ) (α r m : ι → ℝ) (d : ℝ) : ℝ :=
  a*d + bankPort I α (fun i => stopStep (r i) (m i) d)

theorem port_strong_monotonicity {ι : Type*} (I : Finset ι) (a : ℝ) (α r m : ι → ℝ)
    {d e : ℝ} (h : d ≤ e) (ha : ∀ i ∈ I, 0 ≤ α i) :
    a*(e-d) ≤ portEquation I a α r m e - portEquation I a α r m d := by
  have hp : bankPort I α (fun i => stopStep (r i) (m i) d) ≤
      bankPort I α (fun i => stopStep (r i) (m i) e) :=
    Finset.sum_le_sum (fun i hi => mul_le_mul_of_nonneg_left
      (clamp_monotone le_rfl le_rfl (by linarith only [h])) (ha i hi))
  unfold portEquation
  nlinarith

theorem port_unique {ι : Type*} (I : Finset ι) {a : ℝ} (α r m : ι → ℝ)
    (ha : 0 < a) (hw : ∀ i ∈ I, 0 ≤ α i) {d e : ℝ}
    (h : portEquation I a α r m d = portEquation I a α r m e) : d = e := by
  rcases lt_trichotomy d e with lt|eq|gt
  · have hpos := mul_pos ha (sub_pos.mpr lt)
    linarith [port_strong_monotonicity I a α r m lt.le hw]
  · exact eq
  · have hpos := mul_pos ha (sub_pos.mpr gt)
    linarith [port_strong_monotonicity I a α r m gt.le hw]

theorem port_exists {ι : Type*} (I : Finset ι) {a : ℝ} (α r m : ι → ℝ)
    (ha : 0 < a) (hw : ∀ i ∈ I, 0 ≤ α i) (b : ℝ) :
    ∃ d : ℝ, portEquation I a α r m d = b := by
  classical
  have hs (J : Finset ι) : Continuous (fun d : ℝ => bankPort J α (fun i => stopStep (r i) (m i) d)) := by
    unfold bankPort
    induction J using Finset.induction_on with
    | empty => simpa only [Finset.sum_empty] using
        (continuous_const : Continuous (fun _ : ℝ => (0 : ℝ)))
    | @insert i I hi ih =>
      simp only [Finset.sum_insert hi]
      have hc : Continuous (fun d : ℝ => stopStep (r i) (m i) d) := by
        unfold stopStep clamp
        exact continuous_const.min (continuous_const.max (continuous_const.add continuous_id))
      exact (continuous_const.mul hc).add ih
  have hc : Continuous (portEquation I a α r m) := (continuous_const.mul continuous_id).add (hs I)
  let p := portEquation I a α r m 0
  let t := (|b-p|+1)/a
  have htt : 0 < t := div_pos (by positivity) ha
  have ht : a*t = |b-p|+1 := by
    dsimp [t]
    field_simp
  have hl := port_strong_monotonicity I a α r m (show -t ≤ 0 by linarith) hw
  have hu := port_strong_monotonicity I a α r m (show 0 ≤ t from htt.le) hw
  change a*(0 - -t) ≤ p - portEquation I a α r m (-t) at hl
  change a*(t - 0) ≤ portEquation I a α r m t - p at hu
  have hb : b ∈ Set.Icc (portEquation I a α r m (-t)) (portEquation I a α r m t) :=
    ⟨by linarith [neg_abs_le (b-p)], by linarith [le_abs_self (b-p)]⟩
  obtain ⟨d, _, hd⟩ := (intermediate_value_Icc (show -t ≤ t by linarith) hc.continuousOn) hb
  exact ⟨d,hd⟩

/-- Conditional affine branch of the monotone breakpoint equation. -/
theorem port_closed_form {ι : Type*} (I : Finset ι) (α slack : ι → ℝ)
    (active : ι → Bool) {a b d : ℝ} (ha : 0 < a) (hw : ∀ i ∈ I, 0 ≤ α i)
    (hact : ∀ i ∈ I, if active i then slack i ≤ d else d ≤ slack i)
    (h : a*d + ∑ i ∈ I, α i * min (slack i) d = b) :
    d = (b - ∑ i ∈ I, if active i then α i * slack i else 0) /
      (a + ∑ i ∈ I, if active i then 0 else α i) := by
  have hsum : (∑ i ∈ I, α i * min (slack i) d) =
      (∑ i ∈ I, if active i then α i * slack i else 0) +
      (∑ i ∈ I, if active i then 0 else α i)*d := by
    rw [Finset.sum_mul, ← Finset.sum_add_distrib]
    apply Finset.sum_congr rfl
    intro i hi
    have test := hact i hi
    cases hc : active i
    · have hd : d ≤ slack i := by simpa [hc] using test
      simp [min_eq_right hd]
    · have hd : slack i ≤ d := by simpa [hc] using test
      simp [min_eq_left hd]
  have hden : 0 < a + ∑ i ∈ I, if active i then 0 else α i := by
    apply add_pos_of_pos_of_nonneg ha
    exact Finset.sum_nonneg (fun i hi => by split <;> simp [hw i hi])
  apply (eq_div_iff hden.ne').mpr
  rw [hsum] at h
  nlinarith

/-! ### Signed reduction and exact finite breakpoint solver

All arithmetic here is over the reals. A knot is a pair (slack, weight).
Lists keep multiplicities, even for zero weights and coincident slacks.
-/

theorem stopStep_odd {r : ℝ} (hr : 0 ≤ r) (m d : ℝ) :
    stopStep r (-m) (-d) = -stopStep r m d := by
  unfold stopStep clamp
  by_cases l : m + d ≤ -r
  · rw [max_eq_left l, min_eq_right (by linarith : -r ≤ r),
      min_eq_left ((show r ≤ -m + -d by linarith).trans (le_max_right _ _))]
    ring
  rw [max_eq_right (by linarith : -r ≤ m + d)]
  by_cases h : r ≤ m + d
  · rw [min_eq_left h, max_eq_left (by linarith : -m + -d ≤ -r),
      min_eq_right (by linarith : -r ≤ r)]
  rw [min_eq_right (by linarith : m + d ≤ r), max_eq_right (by linarith : -r ≤ -m + -d),
    min_eq_right (by linarith : -m + -d ≤ r)]
  ring

theorem stopStep_of_nonneg {r m d : ℝ} (hm : |m| ≤ r) (hd : 0 ≤ d) :
    stopStep r m d = m + min (r - m) d := by
  unfold stopStep clamp
  rw [max_eq_right (show -r ≤ m + d by linarith [(abs_le.mp hm).1])]
  rcases le_total (r-m) d with h|h
  · rw [min_eq_left h, min_eq_left (by linarith : r ≤ m + d)]
    ring
  · rw [min_eq_right h, min_eq_right (by linarith : m + d ≤ r)]

theorem stopStep_signed {r m s x : ℝ} (hm : |m| ≤ r) (hs : s = 1 ∨ s = -1) (hx : 0 ≤ x) :
    0 ≤ r - s*m ∧ stopStep r m (s*x) = m + s * min (r - s*m) x := by
  rcases abs_le.mp hm with ⟨l,u⟩
  rcases hs with rfl|rfl
  · simp only [one_mul]
    exact ⟨sub_nonneg.mpr u, stopStep_of_nonneg hm hx⟩
  · have hn := stopStep_of_nonneg (m := -m) (by rwa [abs_neg] : |-m| ≤ r) hx
    rw [show stopStep r (-m) x = -stopStep r m (-x) by
      simpa only [neg_neg] using stopStep_odd ((abs_nonneg m).trans hm) m (-x)] at hn
    simp only [neg_one_mul]
    exact ⟨by linarith, by linarith⟩

section Port
variable {ι : Type*} (I : Finset ι) {a : ℝ} (α r m : ι → ℝ)

theorem port_zero (hm : ∀ i ∈ I, |m i| ≤ r i) :
    portEquation I a α r m 0 = bankPort I α m := by
  simp only [portEquation, mul_zero, zero_add, bankPort]
  apply Finset.sum_congr rfl
  intro i hi
  rw [stopStep_of_nonneg (hm i hi) le_rfl, min_eq_right (sub_nonneg.mpr (abs_le.mp (hm i hi)).2),
    add_zero]

theorem port_sign (ha : 0 < a) (hw : ∀ i ∈ I, 0 ≤ α i) (hm : ∀ i ∈ I, |m i| ≤ r i)
    {b d : ℝ} (hd : portEquation I a α r m d = b) :
    (d = 0 ↔ b - bankPort I α m = 0) ∧ (0 < d ↔ 0 < b - bankPort I α m) ∧
    (d < 0 ↔ b - bankPort I α m < 0) := by
  have strict : StrictMono (portEquation I a α r m) := by
    intro x y h
    exact sub_pos.mp ((mul_pos ha (sub_pos.mpr h)).trans_le
      (port_strong_monotonicity I a α r m h.le hw))
  rw [← hd, ← port_zero I (a := a) α r m hm, sub_eq_zero, sub_pos, sub_neg]
  exact ⟨strict.injective.eq_iff.symm, strict.lt_iff_lt.symm, strict.lt_iff_lt.symm⟩

theorem port_signed (a s x : ℝ) (hm : ∀ i ∈ I, |m i| ≤ r i)
    (hs : s = 1 ∨ s = -1) (hx : 0 ≤ x) :
    portEquation I a α r m (s*x) = bankPort I α m +
      s * (a*x + ∑ i ∈ I, α i * min (r i - s*m i) x) := by
  have h : bankPort I α (fun i => stopStep (r i) (m i) (s*x)) =
      bankPort I α m + s * ∑ i ∈ I, α i * min (r i - s*m i) x := by
    unfold bankPort
    rw [Finset.mul_sum, ← Finset.sum_add_distrib]
    apply Finset.sum_congr rfl
    intro i hi
    dsimp only
    rw [(stopStep_signed (hm i hi) hs hx).2]
    ring
  rw [portEquation, h]
  ring

end Port

def knotWeight (ps : List (ℝ × ℝ)) : ℝ := (ps.map Prod.snd).sum

def knotPaid (ps : List (ℝ × ℝ)) : ℝ := (ps.map fun p => p.2 * p.1).sum

def knotLoad (ps : List (ℝ × ℝ)) (x : ℝ) : ℝ := (ps.map fun p => p.2 * min p.1 x).sum

private theorem weight_nonneg {ps : List (ℝ × ℝ)} (hw : ∀ p ∈ ps, 0 ≤ p.2) :
    0 ≤ knotWeight ps := by
  induction ps with
  | nil => simp [knotWeight]
  | cons p ps ih =>
    simp only [knotWeight, List.map_cons, List.sum_cons]
    exact add_nonneg (hw p (by simp)) (ih fun q hq => hw q (List.mem_cons_of_mem _ hq))

private theorem load_mono {ps : List (ℝ × ℝ)} (hw : ∀ p ∈ ps, 0 ≤ p.2) :
    Monotone (knotLoad ps) := by
  intro x y h
  induction ps with
  | nil => simp [knotLoad]
  | cons p ps ih =>
    simp only [knotLoad, List.map_cons, List.sum_cons]
    exact add_le_add (mul_le_mul_of_nonneg_left (min_le_min le_rfl h) (hw p (by simp)))
      (ih fun q hq => hw q (List.mem_cons_of_mem _ hq))

/-- The prefix sum and the unsaturated tail at a cut, allowing equality on either side. -/
theorem knotLoad_split (left right : List (ℝ × ℝ)) (x : ℝ)
    (hl : ∀ p ∈ left, p.1 ≤ x) (hr : ∀ p ∈ right, x ≤ p.1) :
    knotLoad (left ++ right) x = knotPaid left + knotWeight right * x := by
  have h₁ : knotLoad left x = knotPaid left := by
    unfold knotLoad knotPaid
    congr 1
    exact List.map_congr_left fun p hp => by rw [min_eq_left (hl p hp)]
  have h₂ : knotLoad right x = knotWeight right * x := by
    induction right with
    | nil => simp [knotLoad, knotWeight]
    | cons p ps ih =>
      have h := ih fun q hq => hr q (List.mem_cons_of_mem _ hq)
      simp only [knotLoad, knotWeight, List.map_cons, List.sum_cons,
        min_eq_right (hr p (by simp)), add_mul] at *
      exact congrArg (p.2 * x + ·) h
  rw [← h₁, ← h₂]
  simp [knotLoad]

/-- Scan the maximal supported prefix. The two accumulators are the remaining
weight and the target minus the prefix load. The non-strict test consumes
every tie, including a tie of zero weight. -/
noncomputable def knotCut (a : ℝ) : List (ℝ × ℝ) → ℝ → ℝ → ℕ
  | [], _, _ => 0
  | p :: ps, w, u =>
    if (a+w)*p.1 ≤ u then knotCut a ps (w-p.2) (u-p.2*p.1) + 1 else 0

noncomputable def branchValue (a μ : ℝ) (ps : List (ℝ × ℝ)) (k : ℕ) : ℝ :=
  (μ - knotPaid (ps.take k)) / (a + knotWeight (ps.drop k))

/-- An inductive lower bound at the previous knot proves that the computed
quotient lands in its own branch. No root or active set is assumed. -/
theorem knotCut_spec {a : ℝ} (ha : 0 < a) (ps : List (ℝ × ℝ))
    (hs : ps.Pairwise fun p q => p.1 ≤ q.1) (hw : ∀ p ∈ ps, 0 ≤ p.2)
    (μ z : ℝ) (hz : ∀ p ∈ ps, z ≤ p.1) (hb : (a + knotWeight ps) * z ≤ μ) :
    let k := knotCut a ps (knotWeight ps) μ
    let x := branchValue a μ ps k
    k ≤ ps.length ∧ z ≤ x ∧ (∀ p ∈ ps.take k, p.1 ≤ x) ∧ (∀ p ∈ ps.drop k, x < p.1) := by
  induction ps generalizing μ z with
  | nil =>
    have bound : z ≤ μ / a := (le_div_iff₀ ha).mpr (by simpa [knotWeight, mul_comm] using hb)
    simpa [branchValue, knotCut, knotPaid, knotWeight] using bound
  | cons p ps ih =>
    obtain ⟨hfirst,htail⟩ := List.pairwise_cons.mp hs
    have hzp := hz p (by simp)
    have hw' : ∀ q ∈ ps, 0 ≤ q.2 := fun q hq => hw q (List.mem_cons_of_mem _ hq)
    have w : knotWeight (p::ps) = p.2 + knotWeight ps := by
      simp [knotWeight]
    dsimp only
    rw [knotCut]
    split
    next hit =>
      have bound : (a + knotWeight ps)*p.1 ≤ μ - p.2*p.1 := by
        rw [w] at hit
        linarith
      obtain ⟨hk,hx,hl,hr⟩ := ih htail hw' (μ - p.2*p.1) p.1 hfirst bound
      rw [show knotWeight (p::ps) - p.2 = knotWeight ps by rw [w]; ring]
      let k := knotCut a ps (knotWeight ps) (μ - p.2*p.1)
      have step : branchValue a μ (p::ps) (k+1) = branchValue a (μ-p.2*p.1) ps k := by
        simp only [branchValue, List.take_succ_cons, List.drop_succ_cons, knotPaid,
          List.map_cons, List.sum_cons, sub_add_eq_sub_sub]
      rw [step, List.take_succ_cons, List.drop_succ_cons]
      refine ⟨Nat.succ_le_succ hk, hzp.trans hx, ?_, hr⟩
      intro q hq
      rcases List.mem_cons.mp hq with rfl|h
      · exact hx
      · exact hl q h
    next miss =>
      have hp := add_pos_of_pos_of_nonneg ha (weight_nonneg hw)
      have upper : μ / (a + knotWeight (p::ps)) < p.1 :=
        (div_lt_iff₀ hp).mpr (by linarith)
      have lower : z ≤ μ / (a + knotWeight (p::ps)) :=
        (le_div_iff₀ hp).mpr (by linarith)
      have step : branchValue a μ (p::ps) 0 = μ / (a + knotWeight (p::ps)) := by
        simp [branchValue, knotPaid]
      rw [step, List.drop_zero]
      refine ⟨Nat.zero_le _, lower, by simp, ?_⟩
      intro q hq
      rcases List.mem_cons.mp hq with rfl|h
      · exact upper
      · exact upper.trans_le (hfirst q h)

/-- The branch selected on an already ordered list of pairs. -/
noncomputable def sortedSolve (a μ : ℝ) (ps : List (ℝ × ℝ)) : ℝ :=
  branchValue a μ ps (knotCut a ps (knotWeight ps) μ)

theorem sortedSolve_spec {a μ : ℝ} (ha : 0 < a) (hu : 0 ≤ μ) (ps : List (ℝ × ℝ))
    (hs : ps.Pairwise fun p q => p.1 ≤ q.1) (ht : ∀ p ∈ ps, 0 ≤ p.1)
    (hw : ∀ p ∈ ps, 0 ≤ p.2) :
    0 ≤ sortedSolve a μ ps ∧ a * sortedSolve a μ ps + knotLoad ps (sortedSolve a μ ps) = μ := by
  let k := knotCut a ps (knotWeight ps) μ
  let x := sortedSolve a μ ps
  obtain ⟨_,hx,hl,hr⟩ := knotCut_spec ha ps hs hw μ 0 ht (by simpa using hu)
  have splitLoad : knotLoad ps x = knotPaid (ps.take k) + knotWeight (ps.drop k) * x := by
    have h := knotLoad_split (ps.take k) (ps.drop k) x hl (fun p hp => (hr p hp).le)
    rwa [List.take_append_drop] at h
  have den := add_pos_of_pos_of_nonneg ha (weight_nonneg (ps := ps.drop k)
    fun p hp => hw p (List.mem_of_mem_drop hp))
  have eq : x * (a + knotWeight (ps.drop k)) = μ - knotPaid (ps.take k) :=
    (eq_div_iff den.ne').mp rfl
  refine ⟨hx, ?_⟩
  change a*x + knotLoad ps x = μ
  rw [splitLoad]
  linarith

private theorem knot_strict {a : ℝ} (ha : 0 < a) {ps : List (ℝ × ℝ)}
    (hw : ∀ p ∈ ps, 0 ≤ p.2) :
    StrictMono (fun x => a*x + knotLoad ps x) := by
  intro x y h
  exact add_lt_add_of_lt_of_le (mul_lt_mul_of_pos_left h ha) (load_mono hw h.le)

/-- The inclusive threshold at every knot is equivalent to membership in the
saturated regime, even when several weights share that knot. -/
theorem knotCut_threshold {a μ : ℝ} (ha : 0 < a) (hu : 0 ≤ μ) (ps : List (ℝ × ℝ))
    (hs : ps.Pairwise fun p q => p.1 ≤ q.1) (ht : ∀ p ∈ ps, 0 ≤ p.1)
    (hw : ∀ p ∈ ps, 0 ≤ p.2) :
    let k := knotCut a ps (knotWeight ps) μ
    k ≤ ps.length ∧
    (∀ p ∈ ps.take k, a*p.1 + knotLoad ps p.1 ≤ μ) ∧
    (∀ p ∈ ps.drop k, μ < a*p.1 + knotLoad ps p.1) := by
  obtain ⟨hk,_,hl,hr⟩ := knotCut_spec ha ps hs hw μ 0 ht (by simpa using hu)
  have h := (sortedSolve_spec ha hu ps hs ht hw).2
  have strict := knot_strict ha hw
  exact ⟨hk, fun p hp => (strict.monotone (hl p hp)).trans_eq h,
    fun p hp => h.symm.trans_lt (strict (hr p hp))⟩

/-- The array test at zero-based index i uses both cumulative sums through i.
Its supported one-based indices are exactly 1 through the computed cut.
Taking the maximum with default 0 therefore recovers that cut. -/
theorem knotCut_cumulative {a μ : ℝ} (ha : 0 < a) (hu : 0 ≤ μ) (ps : List (ℝ × ℝ))
    (hs : ps.Pairwise fun p q => p.1 ≤ q.1) (ht : ∀ p ∈ ps, 0 ≤ p.1)
    (hw : ∀ p ∈ ps, 0 ≤ p.2) (i : ℕ) (hi : i < ps.length) :
    a * ps[i].1 + knotPaid (ps.take (i+1)) +
      ps[i].1 * (knotWeight ps - knotWeight (ps.take (i+1))) ≤ μ ↔
      i+1 ≤ knotCut a ps (knotWeight ps) μ := by
  have head : ∀ p ∈ ps.take (i+1), p.1 ≤ ps[i].1 := by
    intro p hp
    obtain ⟨j,hj,rfl⟩ := List.mem_take_iff_getElem.mp hp
    obtain ⟨hj',hj''⟩ := lt_min_iff.mp hj
    rcases (Nat.le_of_lt_succ hj').eq_or_lt with rfl|lt
    · exact le_rfl
    · exact List.pairwise_iff_getElem.mp hs j i hj'' hi lt
  have tail : ∀ p ∈ ps.drop (i+1), ps[i].1 ≤ p.1 := by
    intro p hp
    obtain ⟨j,hj,rfl⟩ := List.mem_drop_iff_getElem.mp hp
    exact List.pairwise_iff_getElem.mp hs i (i+1+j) hi (by omega) (by omega)
  have load := knotLoad_split _ _ _ head tail
  rw [List.take_append_drop] at load
  have weight : knotWeight (ps.take (i+1)) + knotWeight (ps.drop (i+1)) = knotWeight ps := by
    rw [knotWeight, knotWeight, ← List.sum_append, ← List.map_append, List.take_append_drop]
    rfl
  have test : a * ps[i].1 + knotPaid (ps.take (i+1)) +
      ps[i].1 * (knotWeight ps - knotWeight (ps.take (i+1))) =
      a * ps[i].1 + knotLoad ps ps[i].1 := by
    rw [load, ← weight]
    ring
  rw [test]
  obtain ⟨_,hl,hr⟩ := knotCut_threshold ha hu ps hs ht hw
  let k := knotCut a ps (knotWeight ps) μ
  by_cases h : i+1 ≤ k
  · exact iff_of_true (hl _ (List.mem_take_iff_getElem.mpr ⟨i, lt_min h hi, rfl⟩)) h
  · have mem : ps[i] ∈ ps.drop k := List.mem_drop_iff_getElem.mpr
      ⟨i-k, by omega, by simp [Nat.add_sub_of_le (show k ≤ i by omega)]⟩
    exact iff_of_false (not_le.mpr (hr _ mem)) h

noncomputable def sortPairs (ps : List (ℝ × ℝ)) : List (ℝ × ℝ) :=
  ps.mergeSort fun p q => decide (p.1 ≤ q.1)

theorem sortPairs_spec (ps : List (ℝ × ℝ)) :
    (sortPairs ps).Perm ps ∧ (sortPairs ps).Pairwise (fun p q => p.1 ≤ q.1) := by
  let cmp := fun p q : ℝ × ℝ => decide (p.1 ≤ q.1)
  have trans : ∀ p q t, cmp p q → cmp q t → cmp p t := by
    simp only [cmp, decide_eq_true_eq]
    exact fun _ _ _ => le_trans
  have total : ∀ p q, (cmp p q || cmp q p) = true := by
    simp only [cmp, Bool.or_eq_true, decide_eq_true_eq]
    exact fun _ _ => le_total _ _
  exact ⟨List.mergeSort_perm ps cmp,
    (List.pairwise_mergeSort trans total ps).imp fun h => of_decide_eq_true h⟩

noncomputable def solveKnots (a μ : ℝ) (ps : List (ℝ × ℝ)) : ℝ :=
  sortedSolve a μ (sortPairs ps)

private theorem knotLoad_perm {ps qs : List (ℝ × ℝ)} (perm : qs.Perm ps) (x : ℝ) :
    knotLoad qs x = knotLoad ps x :=
  (perm.map (fun p : ℝ × ℝ => p.2 * min p.1 x)).sum_eq

theorem solveKnots_spec {a μ : ℝ} (ha : 0 < a) (hu : 0 ≤ μ) (ps : List (ℝ × ℝ))
    (ht : ∀ p ∈ ps, 0 ≤ p.1) (hw : ∀ p ∈ ps, 0 ≤ p.2) :
    0 ≤ solveKnots a μ ps ∧ a * solveKnots a μ ps + knotLoad ps (solveKnots a μ ps) = μ := by
  obtain ⟨perm,hs⟩ := sortPairs_spec ps
  obtain ⟨hx,he⟩ := sortedSolve_spec ha hu _ hs
    (fun p hp => ht p (perm.mem_iff.mp hp)) (fun p hp => hw p (perm.mem_iff.mp hp))
  rw [knotLoad_perm perm] at he
  exact ⟨hx, he⟩

/-- Any implementation returning a sorted permutation gives the same value.
No stable ordering of the pairs at a tie is needed. -/
theorem sortedSolve_perm {a μ : ℝ} (ha : 0 < a) (hu : 0 ≤ μ)
    {ps qs : List (ℝ × ℝ)} (perm : qs.Perm ps) (hs : qs.Pairwise fun p q => p.1 ≤ q.1)
    (ht : ∀ p ∈ ps, 0 ≤ p.1) (hw : ∀ p ∈ ps, 0 ≤ p.2) :
    sortedSolve a μ qs = solveKnots a μ ps := by
  have he := (sortedSolve_spec ha hu qs hs (fun p hp => ht p (perm.mem_iff.mp hp))
    (fun p hp => hw p (perm.mem_iff.mp hp))).2
  rw [knotLoad_perm perm] at he
  exact (knot_strict ha hw).injective (he.trans (solveKnots_spec ha hu ps ht hw).2.symm)

theorem solveKnots_perm {a μ : ℝ} (ha : 0 < a) (hu : 0 ≤ μ)
    {ps qs : List (ℝ × ℝ)} (perm : qs.Perm ps)
    (ht : ∀ p ∈ ps, 0 ≤ p.1) (hw : ∀ p ∈ ps, 0 ≤ p.2) :
    solveKnots a μ qs = solveKnots a μ ps :=
  sortedSolve_perm ha hu ((sortPairs_spec qs).1.trans perm) (sortPairs_spec qs).2 ht hw

noncomputable def portSign (u : ℝ) : ℝ := if u < 0 then -1 else 1

private theorem direction_spec (u : ℝ) :
    (portSign u = 1 ∨ portSign u = -1) ∧ 0 ≤ portSign u * u ∧
    portSign u * (portSign u * u) = u := by
  by_cases h : u < 0
  · simp [portSign, h, h.le]
  · simp [portSign, h, le_of_not_gt h]

section Proximal
variable {ι : Type*} (I : Finset ι) (a : ℝ) (α r m : ι → ℝ)

/-- Pair each slack with its own weight before sorting. -/
noncomputable def portPairs (s : ℝ) : List (ℝ × ℝ) :=
  I.toList.map fun i => (r i - s*m i, α i)

noncomputable def proximal (b : ℝ) : ℝ :=
  let u := b - bankPort I α m
  let s := portSign u
  s * solveKnots a (s*u) (portPairs I α r m s)

private theorem port_magnitude (b : ℝ) (ha : 0 < a) (hw : ∀ i ∈ I, 0 ≤ α i)
    (hm : ∀ i ∈ I, |m i| ≤ r i) :
    let u := b - bankPort I α m
    let s := portSign u
    let x := solveKnots a (s*u) (portPairs I α r m s)
    0 ≤ x ∧ a*x + ∑ i ∈ I, α i * min (r i - s*m i) x = s*u := by
  let u := b - bankPort I α m
  let s := portSign u
  let ps := portPairs I α r m s
  let x := solveKnots a (s*u) ps
  obtain ⟨hs,hu,_⟩ := direction_spec u
  have pair : ∀ p ∈ ps, 0 ≤ p.1 ∧ 0 ≤ p.2 := by
    intro p hp
    obtain ⟨i,hi,rfl⟩ := List.mem_map.mp hp
    have hi' := Finset.mem_toList.mp hi
    exact ⟨(stopStep_signed (hm i hi') hs (le_refl (0:ℝ))).1, hw i hi'⟩
  have eq : knotLoad ps x = ∑ i ∈ I, α i * min (r i - s*m i) x := by
    unfold knotLoad
    dsimp only [ps, portPairs]
    rw [List.map_map, Finset.sum_map_toList]
    rfl
  obtain ⟨hx,he⟩ := solveKnots_spec ha hu ps (fun p hp => (pair p hp).1)
    (fun p hp => (pair p hp).2)
  change 0 ≤ x ∧ a*x + ∑ i ∈ I, α i * min (r i - s*m i) x = s*u
  rw [← eq]
  exact ⟨hx,he⟩

theorem proximal_equation (b : ℝ) (ha : 0 < a) (hw : ∀ i ∈ I, 0 ≤ α i)
    (hm : ∀ i ∈ I, |m i| ≤ r i) :
    portEquation I a α r m (proximal I a α r m b) = b := by
  let u := b - bankPort I α m
  obtain ⟨hs,_,hu⟩ := direction_spec u
  obtain ⟨hx,he⟩ := port_magnitude I a α r m b ha hw hm
  unfold proximal
  dsimp only
  rw [port_signed I α r m a _ _ hm hs hx, he, hu]
  dsimp [u]
  ring

theorem proximal_unique (b : ℝ) (ha : 0 < a) (hw : ∀ i ∈ I, 0 ≤ α i)
    (hm : ∀ i ∈ I, |m i| ≤ r i) (d : ℝ) :
    portEquation I a α r m d = b ↔ d = proximal I a α r m b := by
  have he := proximal_equation I a α r m b ha hw hm
  exact ⟨fun h => port_unique I α r m ha hw (h.trans he.symm), fun h => h.symm ▸ he⟩

theorem proximal_closed_form (b : ℝ) (ha : 0 < a) (hw : ∀ i ∈ I, 0 ≤ α i)
    (hm : ∀ i ∈ I, |m i| ≤ r i) :
    let u := b - bankPort I α m
    let s := portSign u
    let t i := r i - s*m i
    let d := proximal I a α r m b
    d = s * ((s*u - ∑ i ∈ I, if t i ≤ |d| then α i * t i else 0) /
      (a + ∑ i ∈ I, if t i ≤ |d| then 0 else α i)) := by
  let u := b - bankPort I α m
  let s := portSign u
  let t i := r i - s*m i
  let x := solveKnots a (s*u) (portPairs I α r m s)
  obtain ⟨hx,he⟩ := port_magnitude I a α r m b ha hw hm
  have hdx : |proximal I a α r m b| = x := by
    change |s*x| = x
    have hs : |s| = 1 := by
      rcases (show s = 1 ∨ s = -1 from (direction_spec u).1) with h|h <;> simp [h]
    rw [abs_mul, hs, one_mul, abs_of_nonneg hx]
  dsimp only
  rw [hdx]
  have form := port_closed_form I α t (fun i => decide (t i ≤ x)) (d := x) ha hw
    (fun i _ => by simp only [decide_eq_true_eq]; split <;> linarith) he
  exact congrArg (s * ·) (by simpa only [decide_eq_true_eq] using form :
    x = (s*u - ∑ i ∈ I, if t i ≤ x then α i * t i else 0) /
      (a + ∑ i ∈ I, if t i ≤ x then 0 else α i))

/-- Strong monotonicity gives inverse stability with the memory held fixed. -/
theorem port_inverse_bound (hw : ∀ i ∈ I, 0 ≤ α i) (d e : ℝ) :
    a * |d-e| ≤ |portEquation I a α r m d - portEquation I a α r m e| := by
  rcases le_total e d with h|h
  · rw [abs_of_nonneg (sub_nonneg.mpr h)]
    exact (port_strong_monotonicity I a α r m h hw).trans (le_abs_self _)
  · rw [abs_sub_comm d e, abs_sub_comm (portEquation I a α r m d),
      abs_of_nonneg (sub_nonneg.mpr h)]
    exact (port_strong_monotonicity I a α r m h hw).trans (le_abs_self _)

theorem proximal_lipschitz (ha : 0 < a) (hw : ∀ i ∈ I, 0 ≤ α i)
    (hm : ∀ i ∈ I, |m i| ≤ r i) (b c : ℝ) :
    |proximal I a α r m b - proximal I a α r m c| ≤ |b-c| / a := by
  apply (le_div_iff₀ ha).mpr
  rw [mul_comm]
  have h := port_inverse_bound I a α r m hw (proximal I a α r m b) (proximal I a α r m c)
  rwa [proximal_equation I a α r m b ha hw hm, proximal_equation I a α r m c ha hw hm] at h

theorem proximal_stability (ha : 0 < a) (hw : ∀ i ∈ I, 0 ≤ α i)
    (hm : ∀ i ∈ I, |m i| ≤ r i) (n : ι → ℝ) (hn : ∀ i ∈ I, |n i| ≤ r i) (b c : ℝ) :
    |proximal I a α r m b - proximal I a α r n c| ≤
      (|b-c| + ∑ i ∈ I, α i * |m i - n i|) / a := by
  let d := proximal I a α r m b
  let e := proximal I a α r n c
  have mem : |portEquation I a α r n e - portEquation I a α r m e| ≤
      ∑ i ∈ I, α i * |m i - n i| := by
    unfold portEquation bankPort
    rw [add_sub_add_left_eq_sub, ← Finset.sum_sub_distrib]
    apply (Finset.abs_sum_le_sum_abs _ _).trans
    apply Finset.sum_le_sum
    intro i hi
    rw [← mul_sub, abs_mul, abs_of_nonneg (hw i hi)]
    apply mul_le_mul_of_nonneg_left _ (hw i hi)
    simpa only [stopStep, add_sub_add_right_eq_sub, abs_sub_comm (n i) (m i)] using
      LureSmallGain.stop_projection_nonexpansive (r i) (n i + e) (m i + e)
  apply (le_div_iff₀ ha).mpr
  rw [mul_comm]
  apply (port_inverse_bound I a α r m hw d e).trans
  apply (abs_sub_le _ (portEquation I a α r n e) _).trans
  apply add_le_add _ mem
  rw [show portEquation I a α r m d = b from proximal_equation I a α r m b ha hw hm,
      show portEquation I a α r n e = c from proximal_equation I a α r n c ha hw hn]

/-- The state update used by the collocated midpoint transition. -/
theorem proximal_midpoint_passivity (k D x v f : ℝ) (ha : 0 < 2 + D + k / 2)
    (hw : ∀ i ∈ I, 0 ≤ α i) (hm : ∀ i ∈ I, |m i| ≤ r i) :
    let d := proximal I (2 + D + k / 2) α r m (2*v-k*x+f)
    let n i := stopStep (r i) (m i) d
    (oscillatorEnergy k (x+d) (2*d-v) + bankEnergy I α n) -
      (oscillatorEnergy k x v + bankEnergy I α m)
      ≤ f*d-D*d^2-bankEnergy I α (fun i => n i - m i) := by
  let d := proximal I (2 + D + k / 2) α r m (2*v-k*x+f)
  have h : portEquation I (2 + D + k / 2) α r m d = 2*v-k*x+f :=
    proximal_equation I _ α r m _ ha hw hm
  unfold portEquation at h
  have step := passive_closed_step I α r m (k := k) (D := D) (x := x) (X := x+d)
    (v := v) (V := 2*d-v) (f := f) hw (fun i hi => (abs_nonneg _).trans (hm i hi))
    (by ring) (by rw [add_sub_cancel_left]; linarith)
  simpa only [add_sub_cancel_left] using step

end Proximal

noncomputable def quarterTurn (ρ : ℝ) (x : ℝ × ℝ) : ℝ × ℝ :=
  ((1-ρ^2)/2*x.1+(1+ρ^2)/4*x.2, -(1+ρ^2)*x.1-(1-ρ^2)/2*x.2)

theorem quarter_turn_positive_damping {ρ : ℝ} (hρ : 0 < ρ) (h1 : ρ < 1) :
    0 < 4*(1-ρ^2)/(1+ρ^2) := by
  have h : 0 < (1-ρ)*(1+ρ) := mul_pos (sub_pos.mpr h1) (by positivity)
  exact div_pos (by nlinarith) (by positivity)

theorem quarter_turn_midpoint (ρ x v f : ℝ) :
    let D := 4*(1-ρ^2)/(1+ρ^2)
    let d := (2*v-4*x+f)/(4+D)
    (x+d, 2*d-v) =
      ((quarterTurn ρ (x,v)).1 + (1+ρ^2)/8*f, (quarterTurn ρ (x,v)).2 + (1+ρ^2)/4*f) := by
  dsimp [quarterTurn]
  have h : 1+ρ^2 ≠ 0 := by positivity
  have hh : 4+4*(1-ρ^2)/(1+ρ^2) = 8/(1+ρ^2) := by
    field_simp
    ring
  rw [hh]
  apply Prod.ext <;> dsimp <;> field_simp <;> ring

theorem quarter_turn_square (ρ : ℝ) (x : ℝ × ℝ) :
    quarterTurn ρ (quarterTurn ρ x) = (-ρ^2*x.1,-ρ^2*x.2) := by
  apply Prod.ext <;> simp [quarterTurn] <;> ring

noncomputable def quarterResponse (ρ : ℝ) : ℕ → ℝ × ℝ
  | 0 => ((1+ρ^2)/8,(1+ρ^2)/4)
  | n+1 => quarterTurn ρ (quarterResponse ρ n)

theorem quarter_turn_next_impulse (ρ : ℝ) :
    (quarterResponse ρ 1).1 = (1+ρ^2)/8 := by
  simp [quarterResponse, quarterTurn]
  ring

theorem quarter_turn_impulse (ρ : ℝ) (n : ℕ) :
    (quarterResponse ρ (2*n)).1 = (-ρ^2)^n*((1+ρ^2)/8) := by
  induction n with
  | zero => simp [quarterResponse]
  | succ n ih =>
    rw [show 2*(n+1) = 2*n+1+1 by omega]
    change (quarterTurn ρ (quarterTurn ρ (quarterResponse ρ (2*n)))).1 = _
    rw [quarter_turn_square]
    simp only [ih, pow_succ]
    ring

theorem quarter_turn_odd_impulse (ρ : ℝ) (n : ℕ) :
    (quarterResponse ρ (2*n+1)).1 = (-ρ^2)^n*((1+ρ^2)/8) := by
  induction n with
  | zero => simpa only [Nat.mul_zero, Nat.zero_add, pow_zero, one_mul] using
      quarter_turn_next_impulse ρ
  | succ n ih =>
    rw [show 2*(n+1)+1 = (2*n+1)+1+1 by omega]
    change (quarterTurn ρ (quarterTurn ρ (quarterResponse ρ (2*n+1)))).1 = _
    rw [quarter_turn_square]
    simp only [ih, pow_succ]
    ring

noncomputable def phaseBlindLower (ρ : ℝ) : ℝ := (1+ρ^2)/(8*(1-ρ^2))

theorem quarter_turn_even_impulse_sum {ρ : ℝ} (hρ : 0 < ρ) (h1 : ρ < 1) :
    HasSum (fun n : ℕ => |(quarterResponse ρ (2*n)).1|) (phaseBlindLower ρ) := by
  have hρ2 : ρ^2 < 1 := by
    nlinarith [mul_pos (sub_pos.mpr h1) (show 0 < 1+ρ by linarith)]
  have hc : 0 ≤ (1+ρ^2)/8 := by positivity
  have hterm : (fun n : ℕ => |(quarterResponse ρ (2*n)).1|) =
      (fun n => (ρ^2)^n * ((1+ρ^2)/8)) := by
    funext n
    rw [quarter_turn_impulse, abs_mul, abs_pow, abs_neg, abs_of_nonneg (sq_nonneg ρ),
      abs_of_nonneg hc]
  have hvalue : phaseBlindLower ρ = (1-ρ^2)⁻¹ * ((1+ρ^2)/8) := by
    unfold phaseBlindLower
    field_simp [ne_of_gt (sub_pos.mpr hρ2)]
  rw [hterm, hvalue]
  exact (hasSum_geometric_of_lt_one (sq_nonneg ρ) hρ2).mul_right ((1+ρ^2)/8)

theorem quarter_turn_paired_impulse_sum {ρ : ℝ} (hρ : 0 < ρ) (h1 : ρ < 1) :
    HasSum (fun n : ℕ => |(quarterResponse ρ (2*n)).1| + |(quarterResponse ρ (2*n+1)).1|)
      (2*phaseBlindLower ρ) := by
  have h := quarter_turn_even_impulse_sum hρ h1
  have hodd (n : ℕ) : (quarterResponse ρ (2*n+1)).1 = (quarterResponse ρ (2*n)).1 := by
    rw [quarter_turn_odd_impulse, quarter_turn_impulse]
  have hsum : phaseBlindLower ρ + phaseBlindLower ρ = 2*phaseBlindLower ρ := by ring
  simpa only [hodd, hsum] using h.add h

theorem small_gain_weight_linear {ρ α : ℝ} (hρ : 0 < ρ) (h1 : ρ < 1)
    (ha : 0 ≤ α) (hsmall : (2*phaseBlindLower ρ)*(2*α) < 1) :
    α < 4*(1-ρ) := by
  have hden : 0 < 8*(1-ρ^2) := by
    nlinarith [mul_pos (sub_pos.mpr h1) (show 0 < 1+ρ by linarith)]
  unfold phaseBlindLower at hsmall
  have hg : 2*((1+ρ^2)/(8*(1-ρ^2)))*(2*α) = ((1+ρ^2)*(4*α))/(8*(1-ρ^2)) := by
    ring
  rw [hg] at hsmall
  have hprod := (div_lt_iff₀ hden).mp hsmall
  nlinarith [mul_nonneg ha (sq_nonneg ρ), sq_nonneg (1-ρ)]

theorem gain_separation (α M : ℝ) (ha : 0 < α) (hM : 0 < M) :
    ∃ q : ℝ, 0 < q ∧ q < 1 ∧
      ∀ ρ : ℝ, q < ρ → ρ < 1 → M < phaseBlindLower ρ * (2*α) := by
  let c : ℝ := min (1/2) (α/(16*(M+1)))
  have hMp : 0 < 16*(M+1) := by positivity
  have hc : 0 < c := lt_min (by norm_num) (div_pos ha hMp)
  have hc' : c ≤ 1/2 := min_le_left _ _
  refine ⟨1-c, by linarith, by linarith, ?_⟩
  intro ρ hρ hp
  have hr : 0 < ρ := by linarith
  have hden : 0 < 8*(1-ρ^2) := by nlinarith [mul_pos (sub_pos.mpr hp) (show 0 < 1+ρ by positivity)]
  have hclose : 1-ρ < α/(16*(M+1)) := (show 1-ρ < c by linarith).trans_le (min_le_right _ _)
  have hbound := (lt_div_iff₀ hMp).mp hclose
  have hwidth : 1-ρ^2 ≤ 2*(1-ρ) := by nlinarith [sq_nonneg (1-ρ)]
  have h0 := mul_le_mul_of_nonneg_left hwidth (show 0 ≤ 8*M by positivity)
  have h1 : 0 ≤ 16*(1-ρ) := by linarith
  have h2 := mul_nonneg ha.le (sq_nonneg ρ)
  unfold phaseBlindLower
  rw [div_mul_eq_mul_div]
  apply (lt_div_iff₀ hden).mpr
  nlinarith

theorem negative_weight_counterexample :
    (-1 : ℝ)*stopStep 1 1 1*1 <
      (-1 : ℝ)*(storage (stopStep 1 1 1)-storage 1+storage (stopStep 1 1 1-1)) := by
  norm_num [stopStep, clamp, storage]

theorem positive_feedback_counterexample :
    let s := stopStep 1 0 (1/2)
    (1/2 : ℝ) - 0 = (0+1)/2 ∧
    (1 : ℝ) - 0 = -(2*(0+1/2)/2) + 3*s ∧
    oscillatorEnergy 2 0 0 + 3*storage 0 < oscillatorEnergy 2 (1/2) 1 + 3*storage s := by
  norm_num [stopStep, clamp, storage, oscillatorEnergy]

theorem wiping_out_up {r m d : ℝ} (_hr : 0 ≤ r) (hm : -r ≤ m) (hd : 2*r ≤ d) :
    stopStep r m d = r := by
  unfold stopStep clamp
  exact min_eq_left ((show r ≤ m+d by linarith).trans (le_max_right _ _))

theorem wiping_out_down {r m d : ℝ} (hr : 0 ≤ r) (hm : m ≤ r) (hd : d ≤ -2*r) :
    stopStep r m d = -r := by
  unfold stopStep clamp
  rw [max_eq_left (show m+d ≤ -r by linarith), min_eq_right (show -r ≤ r by linarith)]

theorem remanent_equilibrium :
    (-1/2 : ℝ) ≠ 0 ∧ stopStep 1 (1/2) 0 = 1/2 ∧ -(2*((-1/2 : ℝ)+(-1/2))/2)-2*(1/2) = 0 := by
  norm_num [stopStep, clamp]

end QICNLeanV2.StopPassivity
