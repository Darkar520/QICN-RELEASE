import QICNLean.QICNP1BaseCoreReadoutsAndStability

/-! Paper II. The entire inverse system, its product subspace and the two
different perturbation tests for E2.
BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false
-/
namespace QICNLean.Paper2
open P0D.RegimeNullAndWitnessClosure P0B.CircleTowersAndHilbertDissipation
open BridgeTowerSixPredicates BridgeEquivariant Set Filter
open scoped Topology
noncomputable section

section General
variable {S : ℕ → Type*} {E : Type*} [MetricSpace E]
  {p : (n : ℕ) → S (n+1) → S n} {φ : (n : ℕ) → S n → E}

theorem exact_collapse (F : ProjectiveHistories p → E)
    (lim : ∀ x, Tendsto (fun n => φ n (x.val n)) atTop (𝓝 (F x)))
    (exactStep : ∀ (x : ProjectiveHistories p) n,
      φ (n+1) (x.val (n+1)) = φ n (x.val n)) :
    F = φ 0 ∘ (fun x => x.val 0) ∧ ¬ SatisfiesE2 p F := by
  obtain ⟨eq, ne⟩ := (prop_exact_e1_obstruction p φ exactStep).2 F lim
  exact ⟨funext eq, ne⟩

theorem constant_control (p : (n : ℕ) → S (n+1) → S n) (e : E) :
    SatisfiesE1 p (fun _ _ => e) (fun _ => 0) ∧
    (∀ _ : ProjectiveHistories p, Tendsto (fun _ : ℕ => e) atTop (𝓝 e)) ∧
    ¬ SatisfiesE2 p (fun _ => e) := by
  have h := thm_e2_necessary p e
  exact ⟨h.1, h.2.1, h.2.2.1⟩

omit [MetricSpace E] in
theorem fixed_comparison {Z U : Type*} [MetricSpace Z] (F : Z → E)
    (x : ProjectiveHistories p → Z) (h : U → ProjectiveHistories p → Z)
    (fixed : ∀ u i, dist (x i) (h u i) = 0) :
    ∀ u i, F (h u i) = F (x i) :=
  fun u i => congrArg F (dist_eq_zero.mp (fixed u i)).symm

theorem setwise_control :
    Bool.not '' univ = univ ∧ ∀ x : Bool, id (!x) ≠ id x := by
  exact prop_transport_control.{0}.1

end General

/-- A quantitative separation certificate and the simultaneous exclusion
of *all* finite cuts. Boundedness of the range is not needed. -/
theorem multiscale {I B : Type*} [MetricSpace I] [NormedAddCommGroup B]
    {S : ℕ → Type*} (p : (n : ℕ) → I → S n)
    (fibres : ∀ n, ¬ Function.Injective (p n)) (F G : I → B)
    {c L : ℝ} (_hc : 0 < c) (small : L < c)
    (lower : ∀ x y, c * dist x y ≤ ‖F x - F y‖)
    (lip : ∀ x y, ‖(G x - F x) - (G y - F y)‖ ≤ L * dist x y) :
    (∀ x y, (c-L) * dist x y ≤ ‖G x - G y‖) ∧
    ∀ n (g : S n → B), ∃ x, G x ≠ g (p n x) := by
  have sep (x y : I) : (c-L) * dist x y ≤ ‖G x - G y‖ := by
    have h := norm_sub_norm_le (F x - F y) (G x - G y)
    rw [show F x - F y - (G x - G y) = -((G x - F x) - (G y - F y)) by abel,
        norm_neg] at h
    linarith [lower x y, lip x y]
  refine ⟨sep, fun n g => ?_⟩
  by_contra! eq
  apply fibres n
  intro x y h
  by_contra ne
  have pos := mul_pos (sub_pos.mpr small) (dist_pos.mpr ne)
  have bound := sep x y
  rw [eq x, eq y, h, sub_self, norm_zero] at bound
  exact pos.not_ge bound

abbrev Word (n : ℕ) := Fin (n+1) → Bool
def dropBit (n : ℕ) (w : Word (n+1)) : Word n := fun j => w j.castSucc
abbrev Binary := ProjectiveHistories (S := Word) dropBit

local instance : TopologicalSpace Binary := TopologicalSpace.induced
  (fun x : Binary => x.val) inferInstance

def history (b : Tape) : Binary := ⟨fun n => tapePrefix n b, fun _ => rfl⟩
def tape (x : Binary) : Tape := ⟨fun n => x.val n (Fin.last n)⟩

theorem all_cuts (x : Binary) (n : ℕ) : tapePrefix n (tape x) = x.val n := by
  induction n with
  | zero =>
    funext j
    have hj : j = Fin.last 0 := by omega
    subst j
    rfl
  | succ n ih =>
    funext j
    refine Fin.lastCases ?_ (fun i => ?_) j
    · rfl
    · exact (congrFun ih i).trans (congrFun (x.property n) i).symm

def binaryEquiv : Tape ≃ Binary where
  toFun := history
  invFun := tape
  left_inv := fun _ => rfl
  right_inv := fun x => Subtype.ext (funext (all_cuts x))

theorem bits_continuous : Continuous Tape.bits := by
  let e : (ℕ → Bool) ≃ Tape := ⟨Tape.mk, Tape.bits, fun _ => rfl, fun _ => rfl⟩
  exact (e.toHomeomorphOfContinuousClosed continuous_tapeMk
    (continuous_tapeMk.isClosedMap)).symm.continuous

theorem cut_continuous (n : ℕ) : Continuous (tapePrefix n) :=
  continuous_pi fun i => (continuous_apply i.val).comp bits_continuous

def binaryHomeomorph : Tape ≃ₜ Binary where
  toEquiv := binaryEquiv
  continuous_toFun := continuous_induced_rng.mpr (continuous_pi cut_continuous)
  continuous_invFun := by
    have h : Continuous (fun x : Binary => x.val) := continuous_induced_dom
    exact continuous_tapeMk.comp (continuous_pi fun n =>
      (continuous_apply (Fin.last n)).comp ((continuous_apply n).comp h))

def budget (n : ℕ) : ℝ := 2 * (1/3 : ℝ)^(n+2)
def approx (n : ℕ) (b : Tape) := ternaryStage n (tapePrefix n b)

theorem limit_ternary (b : Tape) :
    Tendsto (fun n => approx n b) atTop (𝓝 (ternaryReadout b)) := by
  apply tendsto_iff_dist_tendsto_zero.mpr
  have ht := tendsto_pow_atTop_nhds_zero_of_lt_one (by norm_num : (0 : ℝ) ≤ 1/3)
    (by norm_num)
  refine squeeze_zero (fun _ => dist_nonneg) (fun t => ?_) (ht.comp (tendsto_add_atTop_nat 1))
  rw [dist_comm, Real.dist_eq]
  exact (ternary_tail_exact t).1 b

theorem binary_realization :
    SatisfiesE1 (S := Word) dropBit ternaryStage budget ∧
    (∀ x : Binary, Tendsto (fun n => ternaryStage n (x.val n)) atTop
      (𝓝 (ternaryReadout (tape x)))) ∧
    SatisfiesE2 (S := Word) dropBit (ternaryReadout ∘ tape) ∧
    (∀ n, ∑' k, budget (n+k) = (1/3 : ℝ)^(n+1)) := by
  refine ⟨⟨fun n => by unfold budget; positivity, ?_, ?_⟩, ?_, ?_, ?_⟩
  · change Summable (fun n : ℕ => 2 * (1/3 : ℝ)^(n+2))
    simp only [pow_add]
    exact ((summable_geometric_of_lt_one (by norm_num) (by norm_num)).mul_right _).mul_left _
  · intro x t
    rw [← all_cuts x (t+1), ← all_cuts x t, Real.dist_eq]
    exact ternary_E1_increment t (tape x)
  · intro x
    simp_rw [← all_cuts x]
    exact limit_ternary (tape x)
  · intro t f
    obtain ⟨b, h⟩ := ternary_E2_nonfactorization t f
    exact ⟨history b, h⟩
  · intro n
    convert ternaryTail_sum (n+1) using 1
    apply tsum_congr
    intro k
    unfold budget
    rw [show n+k+2 = k+(n+1)+1 by omega]

theorem stage_interval (n : ℕ) (w : Word n) : ternaryStage n w ∈ Icc (0 : ℝ) 1 := by
  let b : Tape := ⟨fun i => if h : i < n+1 then w ⟨i,h⟩ else false⟩
  have hw : tapePrefix n b = w := by funext i; simp [tapePrefix, b, i.isLt]
  constructor
  · unfold ternaryStage
    exact Finset.sum_nonneg fun i _ => by split <;> positivity
  · have h := (ternaryReadout_mem_Icc b).2
    have le : ternaryStage n w ≤ ternaryReadout b := by
      rw [← hw]
      unfold ternaryStage tapePrefix ternaryReadout ternaryCode
      rw [Fin.sum_univ_eq_sum_range (fun i => (if b.bits i then (2 : ℝ) else 0) *
        ((1/3 : ℝ)^(i+1))) (n+1)]
      exact (ternaryTerm_summable b.bits).sum_le_tsum _ (fun i _ => by split <;> positivity)
    exact le.trans h

theorem approx_continuous (n : ℕ) : Continuous (approx n) :=
  (continuous_of_discreteTopology (f := ternaryStage n)).comp (cut_continuous n)

theorem uniform_error (n : ℕ) :
    IsGreatest (range fun b => |ternaryReadout b - approx n b|) ((1/3 : ℝ)^(n+1)) := by
  refine ⟨⟨_, (ternary_tail_exact n).2⟩, ?_⟩
  rintro _ ⟨x,rfl⟩
  exact (ternary_tail_exact n).1 x

/-- Uniform distance to the continuous interval-valued finite-cut readings. -/
theorem uniform_obstruction :
    IsGLB {r : ℝ | ∃ g : Tape → ℝ, Continuous g ∧ (∀ x, g x ∈ Icc (0 : ℝ) 1) ∧
      (∃ (n : ℕ) (d : Word n → ℝ), g = d ∘ tapePrefix n) ∧
      r = sSup (range fun b => |ternaryReadout b - g b|)} 0 := by
  constructor
  · rintro _ ⟨g, _, mem, _, rfl⟩
    have bdd : BddAbove (range fun b => |ternaryReadout b - g b|) := by
      refine ⟨1, ?_⟩
      rintro _ ⟨b,rfl⟩
      obtain ⟨h₁,h₂⟩ := mem b
      obtain ⟨h₃,h₄⟩ := ternaryReadout_mem_Icc b
      rw [abs_le]; constructor <;> linarith
    exact (abs_nonneg _).trans (le_csSup bdd (mem_range_self tapeZero))
  · intro r hr
    by_contra! h
    obtain ⟨n,hn⟩ := exists_pow_lt_of_lt_one h (by norm_num : (1/3 : ℝ) < 1)
    have small := (pow_le_pow_of_le_one (by norm_num : (0 : ℝ) ≤ 1/3)
      (by norm_num) (Nat.le_succ n)).trans_lt hn
    exact small.not_ge (hr ⟨approx n, approx_continuous n,
      fun x => stage_interval n _, ⟨n, ternaryStage n, rfl⟩, (uniform_error n).csSup_eq.symm⟩)

theorem protected_family {e : ℝ} (he : 0 ≤ e) (he' : e ≤ 1/6) :
    let G := fun b => (1-e) * ternaryReadout b
    (∀ b, G b ∈ Icc (0 : ℝ) 1) ∧ G tapeZero = ternaryReadout tapeZero ∧
    1/2 ≤ 1-3*e ∧ ∀ b c, (1-3*e) * dist b c ≤ |G b - G c| := by
  intro G
  refine ⟨?_, ?_, by linarith, ?_⟩
  · intro b
    obtain ⟨l,u⟩ := ternaryReadout_mem_Icc b
    exact ⟨mul_nonneg (by linarith) l, mul_le_one₀ (by linarith) l u⟩
  · simp [G, ternaryReadout, tapeZero, ternaryCode]
  · intro b c
    dsimp [G]
    rw [← mul_sub, abs_mul, abs_of_nonneg (show 0 ≤ 1-e by linarith)]
    exact mul_le_mul (by linarith) (ternaryCode_bilipschitz b.bits c.bits).1
      dist_nonneg (by linarith)

theorem residual_lip (n : ℕ) (L : ℝ)
    (bound : ∀ x y, |(ternaryReadout x - approx n x) - (ternaryReadout y - approx n y)|
      ≤ L * dist x y) : 2 ≤ L := by
  let x : Tape := ⟨fun _ => true⟩
  let y : Tape := ⟨fun j => decide (j < n+1)⟩
  have pre : tapePrefix n x = tapePrefix n y := by
    funext i
    simp [tapePrefix, x, y, i.isLt]
  have eq : ternaryReadout y = approx n y := by
    unfold ternaryReadout ternaryCode approx ternaryStage tapePrefix
    rw [← (ternaryTerm_summable y.bits).sum_add_tsum_nat_add (n+1)]
    have hz (j : ℕ) : y.bits (j+(n+1)) = false := by simp [y]; omega
    simp only [hz, Bool.false_eq_true, if_false, zero_mul, tsum_zero, add_zero]
    exact Fin.sum_univ_eq_sum_range
      (fun i => (if y.bits i then (2 : ℝ) else 0) * (1/3 : ℝ)^(i+1)) (n+1) |>.symm
  have h := bound x y
  rw [eq, sub_self, sub_zero, show |ternaryReadout x - approx n x| =
    (1/3 : ℝ)^(n+1) from (ternary_tail_exact n).2] at h
  have ne : ∃ j, x.bits j ≠ y.bits j := ⟨n+1, by simp [x,y]⟩
  have first : Nat.find ne = n+1 := by
    refine le_antisymm (Nat.find_min' ne (by simp [x,y])) ?_
    by_contra! lt
    exact Nat.find_spec ne (congrFun pre ⟨_, lt⟩)
  rw [tape_dist_eq, tapeDist, dif_pos ne, first, pow_succ _ (n+1)] at h
  have pos : 0 < (1/3 : ℝ)^(n+1) := by positivity
  apply le_of_mul_le_mul_right _ pos
  nlinarith

end
end QICNLean.Paper2
