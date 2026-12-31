import QICNLean.QICNPaper2MinimaxAndTernary

/-! Paper II. Identification of the two circle-prefix inverse limits and
the exact weighted distance in their common ambient history space.
BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false
-/
namespace QICNLean.Paper2
open P0D.RegimeNullAndWitnessClosure P0B.CircleTowersAndHilbertDissipation
open P1.BaseCoreReadoutsAndStability BridgeTowerSixPredicates Set Filter
open scoped Topology ENNReal
noncomputable section
open P1.BaseCoreFiniteCodesAndBridge hiding Word
open BridgeEquivariant
namespace Joint
variable {k : ℕ} {a : ℝ} {s : Bool}

abbrev Tower (k : ℕ) (a : ℝ) (s : Bool) :=
  ProjectiveHistories (S := CirclePrefixStage) (circleBond k a s)

def liftHistory (x : circleTowerSet k a s) : Tower k a s :=
  ⟨fun t => atStage t x.val, coherent x⟩

def recorded (x : Tower k a s) : Tape :=
  ⟨fun n => (x.val (n+1)).bits (Fin.last n)⟩

theorem recorded_prefix (x : Tower k a s) (t : ℕ) :
    prefixBits t (recorded x) = (x.val t).bits := by
  induction t with
  | zero => funext j; exact Fin.elim0 j
  | succ t ih =>
    funext j
    refine Fin.lastCases ?_ (fun i => ?_) j
    · rfl
    · exact (congrFun ih i).trans
        (congrFun (congrArg CirclePrefixStage.bits (x.property t)) i).symm

theorem phase (x : Tower k a s) (t : ℕ) :
    (x.val t).angle = if s && k < t then wrapCircle ((x.val 0).angle.val + a)
      else (x.val 0).angle := by
  induction t with
  | zero => simp
  | succ t ih =>
    have h := congrArg CirclePrefixStage.angle (x.property t)
    simp only [circleBond] at h
    cases s
    · simpa using (h.trans ih)
    · by_cases ht : t = k
      · subst t
        simp at h ih ⊢
        rw [← ih, ← h]
        simpa [sub_eq_add_neg] using (cancel (x.val (k+1)).angle (-a)).symm
      · have same : (k < t+1) = (k < t) := propext (by omega)
        simpa [ht,same] using h.trans ih

def representation (k : ℕ) (a : ℝ) (s : Bool) : circleTowerSet k a s ≃ Tower k a s where
  toFun := liftHistory
  invFun := fun x => put s k a (x.val 0).angle (recorded x)
  left_inv := by
    intro x
    change put s k a (if k < 0 then x.val.θk1 else x.val.θ₀) x.val.bits = x
    rw [if_neg (by omega)]
    exact recover x
  right_inv := by
    intro x
    apply Subtype.ext
    funext t
    refine CirclePrefixStage.ext ?_ (recorded_prefix x t)
    change (if k < t then (if s then _ else _) else _) = _
    rw [phase x t]
    cases s <;> simp [put]

def stageDist {t : ℕ} (u v : CirclePrefixStage t) :=
  max (dist u.angle v.angle) (if u.bits = v.bits then (0 : ℝ) else 1)

theorem weighted_metric (x y : JointCircleHistory k) :
    IsLeast {r : ℝ | ∀ t : ℕ,
      (1/3 : ℝ)^t * stageDist (atStage t x) (atStage t y) ≤ r} (dist x y) := by
  have le0 : dist x.θ₀ y.θ₀ ≤ dist x y := le_max_left _ _
  have le1 : (1/3 : ℝ)^(k+1) * dist x.θk1 y.θk1 ≤ dist x y :=
    (le_max_left _ _).trans (le_max_right _ _)
  have leBits : dist x.bits y.bits ≤ dist x y :=
    (le_max_right _ _).trans (le_max_right _ _)
  constructor
  · intro t
    unfold stageDist
    rw [mul_max_of_nonneg _ _ (by positivity), max_le_iff]
    constructor
    · by_cases ht : k < t
      · simp only [atStage,if_pos ht]
        exact (mul_le_mul_of_nonneg_right (pow_le_pow_of_le_one (by norm_num)
          (by norm_num) ht) dist_nonneg).trans le1
      · simp only [atStage,if_neg ht]
        exact (mul_le_of_le_one_left dist_nonneg
          (pow_le_one₀ (by norm_num) (by norm_num))).trans le0
    · split
      · rw [mul_zero]; exact dist_nonneg
      · rename_i ne
        obtain ⟨j,hj⟩ := Function.ne_iff.mp ne
        rw [mul_one]
        exact (pow_le_pow_of_le_one (by norm_num) (by norm_num) j.isLt).trans
          ((tapeDist_ge_of_ne_at (i := j.val) hj).trans leBits)
  · intro r hr
    have angle (t : ℕ) : (1/3 : ℝ)^t *
        dist (atStage t x).angle (atStage t y).angle ≤ r :=
      (mul_le_mul_of_nonneg_left (le_max_left _ _) (by positivity)).trans (hr t)
    have h₀ : dist x.θ₀ y.θ₀ ≤ r := by simpa [atStage] using angle 0
    refine max_le h₀ (max_le (by simpa [atStage] using angle (k+1)) ?_)
    rw [tape_dist_eq,tapeDist]
    split
    · rename_i h
      have ne : (atStage (Nat.find h + 1) x).bits ≠ (atStage (Nat.find h + 1) y).bits :=
        fun eq => Nat.find_spec h (congrFun eq (Fin.last _))
      have le := hr (Nat.find h + 1)
      rw [stageDist, if_neg ne] at le
      exact (mul_le_mul_of_nonneg_left (le_max_right _ _) (by positivity)).trans le
        |> fun e => by simpa using e
    · exact dist_nonneg.trans h₀

theorem codomain_complete (k : ℕ) : CompleteSpace (JointReadoutCodomain k) := by
  let f : CirclePt × CirclePt × Icc (0 : ℝ) 1 → JointReadoutCodomain k :=
    fun p => ⟨p.1,p.2.1,p.2.2.val,p.2.2.property.1,p.2.2.property.2⟩
  have lip : LipschitzWith 1 f := by
    apply LipschitzWith.of_dist_le_mul
    intro p q
    simp only [NNReal.coe_one,one_mul,Prod.dist_eq]
    change jointCodomainDist k _ _ ≤ _
    unfold jointCodomainDist
    exact max_le_max le_rfl (max_le_max
      (mul_le_of_le_one_left dist_nonneg (pow_le_one₀ (by norm_num) (by norm_num))) le_rfl)
  have onto : Function.Surjective f := fun x =>
    ⟨(x.θ₀,x.θk1,⟨x.scalar,x.h0,x.h1⟩),rfl⟩
  letI : CompactSpace (JointReadoutCodomain k) :=
    ⟨by rw [← range_eq_univ.mpr onto]; exact isCompact_range lip.continuous⟩
  infer_instance

theorem tail_control (x : circleTowerSet k a s) (t : ℕ) :
    dist (jointReadout k x.val) (stageRead k a s t (atStage t x.val)) ≤ (1/3 : ℝ)^t := by
  rw [stage_formula]
  change jointCodomainDist k _ _ ≤ _
  simp only [jointCodomainDist,jointReadout,dist_self,mul_zero,max_le_iff]
  refine ⟨by positivity,by positivity,?_⟩
  have h := abs_le.mp (midpoint_error t x.val.bits)
  unfold width at h
  rw [abs_le]
  constructor <;> linarith [show 0 ≤ (1/3 : ℝ)^t by positivity]

theorem projection_cost (k : ℕ) {a : ℝ} (ha : 0 < a) (half : a < 1/2) (u : CirclePt) :
    (1/3 : ℝ)^k * dist (wrapCircle (u.val-a)) u = (1/3 : ℝ)^k * a := by
  have h : |u.val-a-u.val| = a := by rw [sub_right_comm,sub_self,zero_sub,abs_neg,abs_of_pos ha]
  rw [circlePt_dist_eq,wrapCircle_val,circleDist_frac_left,
    circleDist_eq_abs_of_le_half (h.le.trans half.le),h]

theorem joint_e1 (k : ℕ) (a : ℝ) (s : Bool) :
    SatisfiesE1 (S := CirclePrefixStage) (circleBond k a s) (stageRead k a s)
      (fun t => 2 * (1/3 : ℝ)^(t+1)) ∧
    (∀ t : ℕ, ∑' j : ℕ, 2 * (1/3 : ℝ)^(t+j+1) = (1/3 : ℝ)^t) ∧
    (∀ x : Tower k a s, Tendsto (fun t => stageRead k a s t (x.val t)) atTop
      (𝓝 (jointReadout k ((representation k a s).symm x).val))) ∧
    SatisfiesE2 (S := CirclePrefixStage) (circleBond k a s)
      (fun x => jointReadout k ((representation k a s).symm x).val) := by
  refine ⟨⟨fun t => by positivity, ?_, ?_⟩, ?_, ?_, ?_⟩
  · simp only [pow_add]
    exact ((summable_geometric_of_lt_one (by norm_num) (by norm_num)).mul_right _).mul_left _
  · intro x t
    obtain ⟨z,rfl⟩ := (representation k a s).surjective x
    exact increment t z
  · intro t
    simpa only [Nat.add_comm t] using ternaryTail_sum t
  · intro x
    obtain ⟨z,rfl⟩ := (representation k a s).surjective x
    rw [Equiv.symm_apply_apply]
    apply tendsto_iff_dist_tendsto_zero.mpr
    refine squeeze_zero (fun _ => dist_nonneg) (fun t => ?_)
      (tendsto_pow_atTop_nhds_zero_of_lt_one (by norm_num : (0 : ℝ) ≤ 1/3) (by norm_num))
    rw [dist_comm]
    exact tail_control z t
  · intro t g
    obtain ⟨x,hx⟩ := nonfactor k a s t g
    refine ⟨representation k a s x, ?_⟩
    dsimp only
    rw [Equiv.symm_apply_apply]
    exact hx

theorem joint_e0 (k : ℕ) : Nontrivial (JointReadoutCodomain k) := by
  have h := (joint_e1 k 0 false).2.2.2
  let v := jointReadout k (put false k 0 circleZero tapeZero).val
  obtain ⟨x,hx⟩ := h 0 (fun _ => v)
  exact ⟨_,_,hx⟩

theorem defect (k : ℕ) {a : ℝ} (ha : 0 < a) (half : a < 1/2) :
    IsGreatest (range fun t => (1/3 : ℝ)^t *
      sSup (range fun z : CirclePrefixStage (t+1) =>
        stageDist (circleBond k a true t z) (circleBond k a false t z)))
      ((1/3 : ℝ)^k*a) := by
  have eq (t : ℕ) (z : CirclePrefixStage (t+1)) :
      stageDist (circleBond k a true t z) (circleBond k a false t z) =
        if t = k then a else 0 := by
    by_cases ht : t = k
    · have h := projection_cost 0 ha half z.angle
      simp only [pow_zero, one_mul] at h
      simp [stageDist,circleBond,ht,h,ha.le]
    · simp [stageDist,circleBond,ht]
  haveI (t : ℕ) : Nonempty (CirclePrefixStage t) := ⟨⟨circleZero,fun _ => false⟩⟩
  simp only [eq, range_const, csSup_singleton]
  refine ⟨⟨k,by simp⟩, ?_⟩
  rintro _ ⟨t,rfl⟩
  by_cases ht : t = k
  · simp [ht]
  · simp [ht,ha.le]


theorem interval_ternary :
    let read := fun t w => (⟨ternaryStage t w, stage_interval t w⟩ : Icc (0 : ℝ) 1)
    let F := fun x : Binary =>
      (⟨ternaryReadout (tape x), ternaryReadout_mem_Icc (tape x)⟩ : Icc (0 : ℝ) 1)
    SatisfiesE1 (S := Word) dropBit read budget ∧
    (∀ x, Tendsto (fun n => read n (x.val n)) atTop (𝓝 (F x))) ∧
    SatisfiesE2 (S := Word) dropBit F ∧ Function.Injective F := by
  intro read F
  refine ⟨⟨binary_realization.1.1,binary_realization.1.2.1,binary_realization.1.2.2⟩,
    ?_, ?_, ?_⟩
  · intro x
    exact tendsto_subtype_rng.mpr (binary_realization.2.1 x)
  · intro t g
    obtain ⟨x,ne⟩ := binary_realization.2.2.1 t (fun w => (g w).val)
    exact ⟨x,fun h => ne (congrArg Subtype.val h)⟩
  · intro x y eq
    exact binaryEquiv.symm.injective
      (thm_ternary_regime_realization.2.2.2.2.2.2.2 (congrArg Subtype.val eq))


end Joint
end
end QICNLean.Paper2
