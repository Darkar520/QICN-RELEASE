import QICNLean.QICNPaper2InverseSystem
import QICNLean.QICNP1BaseCoreFiniteCodesAndBridge

/-! Paper II. Full-history decoders, fixed prefix budgets and the common
circle-prefix towers. All indices count bits from zero.
BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false
-/
namespace QICNLean.Paper2
open P0D.RegimeNullAndWitnessClosure P0B.CircleTowersAndHilbertDissipation
open P1.BaseCoreReadoutsAndStability BridgeTowerSixPredicates Set Filter
open scoped Topology ENNReal
noncomputable section
open P1.BaseCoreFiniteCodesAndBridge hiding Word
open BridgeEquivariant

theorem minimax (t : ℕ) :
    IsLeast (range (risk (tapePrefix t))) (1 / (2 * 3 ^ (t+1))) ∧
    risk (tapePrefix t) (fun w => ternaryStage t w + 1 / (2 * 3 ^ (t+1))) =
      1 / (2 * 3 ^ (t+1)) := by
  obtain ⟨exactRisk,_⟩ := thm_finite_cut_minimax t
  refine ⟨⟨⟨_,exactRisk⟩, ?_⟩, exactRisk⟩
  rintro _ ⟨g,rfl⟩
  exact (prop_ternary_arbitrary_code (t+1)).2 ⟨_,g,rfl⟩

theorem arbitrary_budget (B : ℕ) :
    (∀ (K : Type*) [Fintype K], Fintype.card K ≤ 2 ^ B →
      ∀ (c : Tape → K) (g : K → ℝ), 1 / (2 * 3 ^ B) ≤ risk c g) ∧
    risk (prefixBits B) (fun w => leftEnd B w + width B / 2) = 1 / (2 * 3 ^ B) := by
  refine ⟨?_,optimal_prefix B⟩
  intro K inst size c g
  rw [show (1 : ℝ) / (2 * 3 ^ B) = width B / 2 by
    rw [width, div_pow, one_pow]; ring]
  exact risk_lower B size c g

namespace Joint
variable {k : ℕ} {a : ℝ} {s : Bool}

def atStage (t : ℕ) (x : JointCircleHistory k) : CirclePrefixStage t :=
  ⟨if k < t then x.θk1 else x.θ₀, prefixBits t x.bits⟩

theorem cancel (u : CirclePt) (a : ℝ) : wrapCircle ((wrapCircle (u.val + a)).val - a) = u := by
  ext
  rw [wrapCircle_val, wrapCircle_val]
  unfold frac
  rw [show u.val + a - (⌊u.val + a⌋ : ℝ) - a = u.val - (⌊u.val + a⌋ : ℝ) by ring,
    Int.floor_sub_intCast, Int.floor_eq_zero_iff.mpr ⟨u.h0,u.h1⟩]
  push_cast
  ring

theorem rotate (u v : CirclePt) (a : ℝ) :
    dist (wrapCircle (u.val+a)) (wrapCircle (v.val+a)) = dist u v := by
  rw [circlePt_dist_eq, wrapCircle_val, wrapCircle_val, circleDist_frac_left,
    circleDist_frac_right, circlePt_dist_eq]
  simp only [circleDist, add_sub_add_right_eq_sub]

theorem coherent (x : circleTowerSet k a s) (t : ℕ) :
    circleBond k a s t (atStage (t+1) x.val) = atStage t x.val := by
  have hx := x.property
  simp only [circleTowerSet, mem_setOf_eq] at hx
  refine CirclePrefixStage.ext ?_ rfl
  by_cases ht : t = k
  · subst t
    cases s <;> simp [circleBond, atStage, hx, cancel]
  · have h : (k < t+1) = (k < t) := propext (by omega)
    simp [circleBond, atStage, ht, h]

def put (s : Bool) (k : ℕ) (a : ℝ) (u : CirclePt) (b : Tape) : circleTowerSet k a s :=
  ⟨⟨u,if s then wrapCircle (u.val+a) else u,b⟩,rfl⟩

theorem put_dist (s : Bool) (k : ℕ) (a : ℝ) (u v : CirclePt) (b c : Tape) :
    dist (put s k a u b) (put s k a v c) = max (dist u v) (dist b c) := by
  have h : (1/3 : ℝ)^(k+1) * dist u v ≤ dist u v :=
    mul_le_of_le_one_left dist_nonneg (pow_le_one₀ (by norm_num) (by norm_num))
  change jointHistDist k _ _ = _
  cases s <;> simp only [jointHistDist, put, Bool.false_eq_true, if_false, if_true, rotate] <;>
    rw [← max_assoc, max_eq_left h]

theorem recover (x : circleTowerSet k a s) : put s k a x.val.θ₀ x.val.bits = x := by
  apply Subtype.ext
  exact JointCircleHistory.ext rfl x.property.symm rfl

def rephase (s' : Bool) (x : circleTowerSet k a s) :=
  put s' k a x.val.θ₀ x.val.bits

theorem preserves (s' : Bool) (x y : circleTowerSet k a s) :
    dist (rephase s' x) (rephase s' y) = dist x y := by
  unfold rephase
  rw [put_dist, ← put_dist s k a, recover, recover]

def transport (k : ℕ) (a : ℝ) : circleTowerSet k a false ≃ₜ circleTowerSet k a true where
  toFun := rephase true
  invFun := rephase false
  left_inv := fun x => recover x
  right_inv := fun x => recover x
  continuous_toFun := (Isometry.of_dist_eq (preserves true)).continuous
  continuous_invFun := (Isometry.of_dist_eq (preserves false)).continuous

theorem coordinate_transport (x : circleTowerSet k a false) (t : ℕ) :
    (transport k a x).val = jointTransport k a x.val ∧
    atStage t (transport k a x).val = stageTransport k a t (atStage t x.val) := by
  have hx : x.val.θk1 = x.val.θ₀ := x.property
  refine ⟨rfl, CirclePrefixStage.ext ?_ rfl⟩
  change (if k < t then wrapCircle (x.val.θ₀.val+a) else x.val.θ₀) = _
  simp [stageTransport, atStage, hx]

theorem left_mem (t : ℕ) (w : Fin t → Bool) : leftEnd t w ∈ Icc (0 : ℝ) 1 := by
  have h := ternaryReadout_mem_Icc (endpoint t w false)
  simpa [endpoint_value] using h

def initial (k : ℕ) (a : ℝ) (s : Bool) (t : ℕ) (w : CirclePrefixStage t) :=
  if s && k < t then wrapCircle (w.angle.val - a) else w.angle

def stageRead (k : ℕ) (a : ℝ) (s : Bool) (t : ℕ) (w : CirclePrefixStage t) :
    JointReadoutCodomain k :=
  let u := initial k a s t w
  ⟨u, if s then wrapCircle (u.val + a) else u, leftEnd t w.bits,
    (left_mem t w.bits).1, (left_mem t w.bits).2⟩

theorem stage_formula (x : circleTowerSet k a s) (t : ℕ) :
    stageRead k a s t (atStage t x.val) =
      (⟨x.val.θ₀,x.val.θk1,leftEnd t (prefixBits t x.val.bits),
        (left_mem _ _).1,(left_mem _ _).2⟩ : JointReadoutCodomain k) := by
  have hx := x.property
  simp only [circleTowerSet,mem_setOf_eq] at hx
  have hi : initial k a s t (atStage t x.val) = x.val.θ₀ := by
    cases s <;> by_cases h : k < t <;> simp [initial, atStage, h, hx, cancel]
  exact JointReadoutCodomain.ext hi (by simp only [stageRead,hi]; exact hx.symm) rfl

theorem increment (t : ℕ) (x : circleTowerSet k a s) :
    dist (stageRead k a s (t+1) (atStage (t+1) x.val))
      (stageRead k a s t (atStage t x.val)) ≤ 2*(1/3 : ℝ)^(t+1) := by
  rw [stage_formula,stage_formula]
  change jointCodomainDist k _ _ ≤ _
  simp only [jointCodomainDist, dist_self, mul_zero, max_le_iff]
  refine ⟨by positivity,by positivity,?_⟩
  unfold leftEnd prefixBits
  rw [Fin.sum_univ_castSucc]
  simp only [Fin.val_last,Fin.val_castSucc]
  erw [add_sub_cancel_left]
  split
  · rw [abs_of_nonneg (by positivity)]
  · simp

theorem nonfactor (k : ℕ) (a : ℝ) (s : Bool) (t : ℕ)
    (g : CirclePrefixStage t → JointReadoutCodomain k) :
    ∃ x : circleTowerSet k a s, jointReadout k x.val ≠ g (atStage t x.val) := by
  let w : Fin t → Bool := fun _ => false
  let z := fun r => put s k a circleZero (endpoint t w r)
  have eq : atStage t (z false).val = atStage t (z true).val :=
    CirclePrefixStage.ext rfl ((endpoint_prefix t w false).trans (endpoint_prefix t w true).symm)
  by_contra! bad
  have h := congrArg JointReadoutCodomain.scalar
    ((bad (z false)).trans ((congrArg g eq).trans (bad (z true)).symm))
  change ternaryReadout (endpoint t w false) = ternaryReadout (endpoint t w true) at h
  simp [endpoint_value,width] at h

end Joint
end
end QICNLean.Paper2
