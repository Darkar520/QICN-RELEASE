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
