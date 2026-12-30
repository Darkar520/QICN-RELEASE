import QICNLean.QICNBridgeTowerSixPredicates
import Mathlib.Topology.MetricSpace.Contracting
import Mathlib.Topology.Order.IntermediateValue

-- The Mathlib header linter requires its own Apache notice. Keep the project license.
set_option linter.style.header false in
/-!
Copyright (c) 2026 QICN-FRAMEWORK. All rights reserved.

# Autonomous and control-conditioned self-models on declared supports
-/
namespace QICNLean.Sigma1Emergence
open Set Filter BridgeEquivariant BridgeTowerSixPredicates PaperVPredicates
open scoped Topology ENNReal
noncomputable section

variable {X Y M : Type*} [MetricSpace X] [MetricSpace Y] [MetricSpace M]
  {U P : Type*} {Φ : U → X → X} {ε L δ : ℝ}

@[ext]
structure Sigma1Weak (X : Type*) [MetricSpace X] (ε : ℝ) where
  f : X → X
  measurable : @Measurable X X (borel X) (borel X) f
  recon : ∀ x, dist (f x) x ≤ ε

@[ext]
structure Sigma1Strong (X : Type*) [MetricSpace X] (ε L : ℝ) extends Sigma1Weak X ε where
  nonneg : 0 ≤ L
  strict : L < 1
  lip : ∀ x y, dist (f x) (f y) ≤ L * dist x y

@[ext]
structure Sigma1ApproxComm (Φ : U → X → X) (ε L δ : ℝ) extends Sigma1Strong X ε L where
  defect : ∀ u x, dist (f (Φ u x)) (Φ u (f x)) ≤ δ

@[ext]
structure Sigma1Comm (Φ : U → X → X) (ε L : ℝ) extends Sigma1Strong X ε L where
  comm : ∀ u x, f (Φ u x) = Φ u (f x)

def Sigma1Comm.toApprox (s : Sigma1Comm Φ ε L) (hd : 0 ≤ δ) :
    Sigma1ApproxComm Φ ε L δ :=
  ⟨s.toSigma1Strong, fun u x => by rw [s.comm, dist_self]; exact hd⟩

def ControlConditionedModel.toSigma1Weak (m : BridgeEquivariant.ControlConditionedModel X M P U)
    (hm : @Measurable X X (borel X) (borel X) (m.ρ ∘ m.enc)) : Sigma1Weak X m.epsRec :=
  ⟨_, hm, m.hRecon⟩

theorem Sigma1Strong.contractingWith (s : Sigma1Strong X ε L) :
    ContractingWith ⟨L, s.nonneg⟩ s.f :=
  ⟨s.strict, LipschitzWith.of_dist_le_mul s.lip⟩

theorem sigma_comm_common_fixed_point [Nonempty X] [CompleteSpace X] (s : Sigma1Comm Φ ε L) :
    ∃ p, s.f p = p ∧ (∀ y, s.f y = y → y = p) ∧ ∀ u, Φ u p = p := by
  have h := s.contractingWith
  let p := h.fixedPoint s.f
  have hp : s.f p = p := h.fixedPoint_isFixedPt
  exact ⟨p, hp, fun _ => h.fixedPoint_unique, fun u =>
    h.fixedPoint_unique (show s.f (Φ u p) = Φ u p by rw [s.comm, hp])⟩

theorem sigma_strong_pair_bound (s : Sigma1Strong X ε L) (x y : X) :
    (1 - L) * dist x y ≤ 2 * ε := by
  linarith [dist_triangle x (s.f x) y, dist_comm x (s.f x), dist_triangle (s.f x) (s.f y) y,
    s.lip x y, s.recon x, s.recon y]

theorem sigma_strong_ediam_obstruction (s : Sigma1Strong X ε L) :
    Metric.ediam (univ : Set X) ≤ ENNReal.ofReal (2 * ε / (1 - L)) := by
  refine Metric.ediam_le fun x _ y _ => ?_
  rw [edist_dist]
  exact ENNReal.ofReal_le_ofReal ((le_div_iff₀' (sub_pos.mpr s.strict)).mpr
    (sigma_strong_pair_bound s x y))

/-- Every common fixed point selected by Banach has eccentricity at most ε/(1-L).
In particular the infimal eccentricity over the common fixed locus has this bound. -/
theorem sigma_comm_fixed_point_radius_bound [Nonempty X] [CompleteSpace X]
    (s : Sigma1Comm Φ ε L) :
    ∃ p, (∀ u, Φ u p = p) ∧ ∀ x, (1 - L) * dist x p ≤ ε := by
  obtain ⟨p, hp, _, h⟩ := sigma_comm_common_fixed_point s
  refine ⟨p, h, fun x => ?_⟩
  have hl := s.lip x p
  rw [hp] at hl
  linarith [dist_triangle x (s.f x) p, dist_comm x (s.f x), s.recon x]

theorem sigma_approx_comm_displacement (s : Sigma1ApproxComm Φ ε L δ)
    {p : X} (hp : s.f p = p) (u v : U) :
    let e := fun w => dist (s.f (Φ w p)) (Φ w (s.f p))
    dist (Φ u p) p ≤ e u / (1 - L) ∧ e u / (1 - L) ≤ δ / (1 - L) ∧
    (1 - L) * dist (Φ u p) (Φ v p) ≤ e u + e v ∧
    dist (Φ u p) (Φ v p) ≤ 2 * δ / (1 - L) := by
  intro e
  have h := sub_pos.mpr s.strict
  have bound (w : U) : (1 - L) * dist (Φ w p) p ≤ e w := by
    have hl := s.lip (Φ w p) p
    unfold e
    rw [hp] at hl ⊢
    linarith [dist_triangle (Φ w p) (s.f (Φ w p)) p, dist_comm (Φ w p) (s.f (Φ w p))]
  have pair := mul_le_mul_of_nonneg_left (dist_triangle (Φ u p) p (Φ v p)) h.le
  rw [dist_comm p (Φ v p)] at pair
  have hpv : (1 - L) * dist (Φ u p) (Φ v p) ≤ e u + e v := by
    linarith [bound u, bound v]
  exact ⟨(le_div_iff₀' h).mpr (bound u), div_le_div_of_nonneg_right (s.defect u p) h.le,
    hpv, (le_div_iff₀' h).mpr (hpv.trans (by
      rw [two_mul]
      exact add_le_add (s.defect u p) (s.defect v p)))⟩

abbrev UnitI := Set.Icc (0 : ℝ) 1
abbrev SymI := Set.Icc (-1 : ℝ) 1

private theorem borel_of_lip {f : X → X} (hL : 0 ≤ L)
    (h : ∀ x y, dist (f x) (f y) ≤ L * dist x y) :
    @Measurable X X (borel X) (borel X) f := by
  letI := borel X
  haveI : BorelSpace X := ⟨rfl⟩
  exact (LipschitzWith.of_dist_le_mul (K := ⟨L, hL⟩) h).continuous.measurable

def zeroCommand (_ : Unit) (_ : UnitI) : UnitI := 0

theorem sigma_strong_not_implies_comm_with_common_fixed_point :
    {x | ∀ u, zeroCommand u x = x} = {0} ∧
    Nonempty (Sigma1Strong UnitI (2/5) (1/2)) ∧ IsEmpty (Sigma1Comm zeroCommand (2/5) (1/2)) := by
  let f := fun x : UnitI => (⟨x.val / 2 + 1/4, by
    constructor <;> linarith [x.property.1, x.property.2]⟩ : UnitI)
  have h : ∀ x y, dist (f x) (f y) ≤ (1/2 : ℝ) * dist x y := by
    intro x y
    simp only [Subtype.dist_eq, Real.dist_eq, f, add_sub_add_right_eq_sub, ← sub_div, abs_div]
    norm_num
    linarith
  refine ⟨by ext x; simp [zeroCommand, eq_comm], ⟨⟨⟨f, borel_of_lip (by norm_num) h, ?_⟩,
    by norm_num, by norm_num, h⟩⟩, ⟨fun s => ?_⟩⟩
  · intro x
    simp only [Subtype.dist_eq, Real.dist_eq, f, abs_le]
    constructor <;> linarith [x.property.1, x.property.2]
  · obtain ⟨p, hp, hr⟩ := sigma_comm_fixed_point_radius_bound s
    have he : 0 = p := hp ()
    specialize hr 1
    rw [← he] at hr
    norm_num [Subtype.dist_eq, Real.dist_eq] at hr

theorem sigma_approx_comm_sharp (hL : 0 ≤ L) (h : L < 1) :
    ∃ (f : SymI → SymI) (p a b : SymI),
      f p = p ∧ (∀ x y, dist (f x) (f y) = L * dist x y) ∧
      dist (f a) a = 1 - L ∧ dist (f b) b = 1 - L ∧
      (1 - L) * dist a p = 1 - L ∧ (1 - L) * dist a b = 2 * (1 - L) := by
  let f := fun x : SymI => (⟨L * x.val, by
    constructor <;> nlinarith [x.property.1, x.property.2]⟩ : SymI)
  refine ⟨f, ⟨0, by norm_num⟩, ⟨-1, by norm_num⟩, ⟨1, by norm_num⟩,
    Subtype.ext (mul_zero L), ?_, ?_⟩
  · intro x y
    simp only [Subtype.dist_eq, Real.dist_eq, f, ← mul_sub, abs_mul, abs_of_nonneg hL]
  norm_num [Subtype.dist_eq, Real.dist_eq, f, abs_of_nonneg (sub_nonneg.mpr h.le),
    abs_of_nonpos (sub_nonpos.mpr h.le), abs_of_nonneg (by linarith : 0 ≤ -L - -1)]
  ring_nf

theorem sigma_chain_strictness :
    Nonempty (Sigma1Weak UnitI 0) ∧ (∀ l, IsEmpty (Sigma1Strong UnitI 0 l)) ∧
    Nonempty (Sigma1Strong UnitI (2/5) (1/2)) ∧
    IsEmpty (Sigma1Comm zeroCommand (2/5) (1/2)) := by
  refine ⟨⟨⟨id, @measurable_id UnitI (borel UnitI), fun _ => le_of_eq (dist_self _)⟩⟩,
    fun l => ⟨fun s => ?_⟩, sigma_strong_not_implies_comm_with_common_fixed_point.2⟩
  have ht := sigma_strong_pair_bound s 0 1
  norm_num [Subtype.dist_eq, Real.dist_eq] at ht
  linarith [s.strict]

/-- Full one-step support in the sense of dense reachable images at each state. -/
theorem l4_full_support_approx_comm_floor [Nonempty X] [CompleteSpace X]
    (s : Sigma1ApproxComm Φ ε L δ) (full : ∀ p, Dense (range fun u => Φ u p)) (x y : X) :
    (1 - L) * dist x y ≤ 2 * δ := by
  have h := s.contractingWith
  let p := h.fixedPoint s.f
  have hp : s.f p = p := h.fixedPoint_isFixedPt
  have reach (z : X) : (1 - L) * dist z p ≤ δ := by
    have closed : IsClosed {w : X | (1 - L) * dist w p ≤ δ} :=
      isClosed_le (continuous_const.mul (continuous_id.dist continuous_const)) continuous_const
    refine closure_minimal ?_ closed (full p z)
    rintro _ ⟨u, rfl⟩
    have hh := sigma_approx_comm_displacement s hp u u
    exact (le_div_iff₀' (sub_pos.mpr s.strict)).mp (hh.1.trans hh.2.1)
  have t := mul_le_mul_of_nonneg_left (dist_triangle x p y) (sub_pos.mpr s.strict).le
  rw [dist_comm p y] at t
  linarith [reach x, reach y]

theorem l4_full_support_blocks_sigma_comm [Nontrivial X] [CompleteSpace X]
    (full : ∀ p, Dense (range fun u => Φ u p)) : IsEmpty (Sigma1Comm Φ ε L) := by
  obtain ⟨x, y, h⟩ := exists_pair_ne X
  exact ⟨fun s => by
    have t := l4_full_support_approx_comm_floor (s.toApprox (le_refl 0)) full x y
    linarith [mul_pos (sub_pos.mpr s.strict) (dist_pos.mpr h)]⟩

def epochStep (c : AsymFullCmd) (s : ↥asymSupport) : ↥asymSupport :=
  ⟨asymAmbientStep c s, asymAmbientStep_mem_support c s.property⟩

def quarter : CirclePt := ⟨1/4, by norm_num, by norm_num⟩

theorem epoch_neutrals_disjoint (s : ↥asymSupport) :
    epochStep asymShamCmd s ≠ epochStep { asymShamCmd with u := quarter } s := by
  intro h
  have hh := congrArg (fun t : ↥asymSupport => t.val.2.θ.val) h
  norm_num [epochStep, asymAmbientStep, embedCore, asymCoreStep, asymShamCmd, quarter,
    circleZero, wrapCircle, frac] at hh

theorem epoch_flip_no_fixed (s : ↥asymSupport) : epochStep asymFlipCmd s ≠ s := by
  intro h
  have hh := congrArg (fun t : ↥asymSupport => t.val.2.b.bits 0) h
  simp [epochStep, asymAmbientStep, embedCore, asymCoreStep, asymFlipCmd, asymScriptWrite,
    asymShift, headFlip] at hh

theorem asymEpoch_cop_blocks_sigma1_comm :
    SatisfiesCop asymEpochSystem asymSupport ⟨1/16, 1/16, 1/512, 3/2, 1/3⟩ ∧
    IsEmpty (Sigma1Comm epochStep ε L) ∧ (∀ p, ¬ ∀ u, epochStep u p = p) := by
  letI : CompactSpace ↥asymSupport := isCompact_iff_compactSpace.mp isCompact_asymSupport
  letI : Nonempty ↥asymSupport := asymEpoch_satisfies_iper.hNonempty.to_subtype
  refine ⟨asymEpoch_satisfies_cop, ⟨fun s => ?_⟩, fun p h =>
    epoch_neutrals_disjoint p ((h _).trans (h _).symm)⟩
  obtain ⟨p, _, _, h⟩ := sigma_comm_common_fixed_point s
  exact epoch_flip_no_fixed p (h _)

class BoundedMetricSpace (X : Type*) [MetricSpace X] : Prop where
  bound : ∃ D : ℝ, 0 ≤ D ∧ ∀ x y : X, dist x y ≤ D

theorem boundedMetricSpaceOfCompact (X : Type*) [MetricSpace X] [CompactSpace X] :
    BoundedMetricSpace X := by
  obtain ⟨D, h⟩ := Metric.isBounded_iff.mp (isCompact_univ (X := X)).isBounded
  exact ⟨max 0 D, le_max_left _ _, fun _ _ =>
    (h (mem_univ _) (mem_univ _)).trans (le_max_right _ _)⟩

@[ext]
structure LipSelfMap (X : Type*) [MetricSpace X] (L : ℝ) where
  f : X → X
  lip : ∀ x y, dist (f x) (f y) ≤ L * dist x y

instance [Nonempty X] [Fact (0 ≤ L)] : Nonempty (LipSelfMap X L) := by
  obtain ⟨a⟩ := ‹Nonempty X›
  exact ⟨⟨fun _ => a, fun x y => by
    rw [dist_self]
    exact mul_nonneg (Fact.out : 0 ≤ L) dist_nonneg⟩⟩

def supDist (f g : LipSelfMap X L) := ⨆ x, dist (f.f x) (g.f x)

section UniformMetric
variable [BoundedMetricSpace X] [Nonempty X]

omit [Nonempty X] in
theorem point_le_sup (f g : LipSelfMap X L) (x : X) : dist (f.f x) (g.f x) ≤ supDist f g := by
  obtain ⟨D, _, h⟩ := BoundedMetricSpace.bound (X := X)
  exact le_ciSup (f := fun t => dist (f.f t) (g.f t)) (by
    use D
    rintro _ ⟨t, rfl⟩
    exact h _ _) x

instance : MetricSpace (LipSelfMap X L) where
  dist := supDist
  dist_self f := by simp [supDist]
  dist_comm f g := by simp only [supDist, dist_comm]
  dist_triangle f g h := ciSup_le fun x => (dist_triangle _ (g.f x) _).trans
    (add_le_add (point_le_sup f g x) (point_le_sup g h x))
  eq_of_dist_eq_zero {f g} h := by
    ext x
    exact dist_le_zero.mp ((point_le_sup f g x).trans_eq h)

instance [CompleteSpace X] : CompleteSpace (LipSelfMap X L) := by
  apply Metric.complete_of_cauchySeq_tendsto
  intro u hu
  have hc (x : X) : CauchySeq fun n => (u n).f x := by
    apply Metric.cauchySeq_iff.mpr
    intro r hr
    obtain ⟨N, h⟩ := Metric.cauchySeq_iff.mp hu r hr
    exact ⟨N, fun m hm n hn => (point_le_sup (u m) (u n) x).trans_lt (h m hm n hn)⟩
  choose f hf using fun x => cauchySeq_tendsto_of_complete (hc x)
  let g : LipSelfMap X L := ⟨f, fun x y =>
    le_of_tendsto ((hf x).dist (hf y)) (Eventually.of_forall fun n => (u n).lip x y)⟩
  refine ⟨g, Metric.tendsto_nhds.mpr fun r hr => ?_⟩
  obtain ⟨N, h⟩ := Metric.cauchySeq_iff.mp hu (r/2) (half_pos hr)
  filter_upwards [eventually_ge_atTop N] with m hm
  refine lt_of_le_of_lt (ciSup_le fun x => ?_) (half_lt_self hr)
  refine le_of_tendsto (tendsto_const_nhds.dist (hf x)) ?_
  filter_upwards [eventually_ge_atTop N] with n hn
  exact (point_le_sup (u m) (u n) x).trans (h m hm n hn).le

end UniformMetric

/-- The decoder acts on a measurement and the previous prediction at a sham state.
Calibration and sham transport defects are measured before applying the decoder. -/
structure SelfTargetedCalibrationSystem (X Y U : Type*) [MetricSpace X] [MetricSpace Y] where
  Φ : U → X → X
  act : U → Y → Y
  observe : X → Y
  sham : X → X
  decode : Y → X → X
  α : ℝ
  β : ℝ
  Lh : ℝ
  L0 : ℝ
  hα : 0 ≤ α
  hβ0 : 0 ≤ β
  hβ1 : β < 1
  hLh : 0 ≤ Lh
  hL0 : 0 ≤ L0
  hSmallGain : α * Lh + β * L0 < 1
  obsLip : ∀ x y, dist (observe x) (observe y) ≤ Lh * dist x y
  shamLip : ∀ x y, dist (sham x) (sham y) ≤ L0 * dist x y
  decLip : ∀ a b x y, dist (decode a x) (decode b y) ≤ α * dist a b + β * dist x y
  η : ℝ
  δDec : ℝ
  δCal : ℝ
  δSham : ℝ
  residual : ∀ x, dist (decode (observe x) (sham x)) x ≤ η
  dec : ∀ u a x, dist (decode (act u a) (Φ u x)) (Φ u (decode a x)) ≤ δDec
  cal : ∀ u x, dist (observe (Φ u x)) (act u (observe x)) ≤ δCal
  shift : ∀ u x, dist (sham (Φ u x)) (Φ u (sham x)) ≤ δSham

variable (sys : SelfTargetedCalibrationSystem X Y U)

def SelfTargetedCalibrationSystem.K := sys.α * sys.Lh + sys.β * sys.L0

theorem SelfTargetedCalibrationSystem.hK : 0 ≤ sys.K :=
  add_nonneg (mul_nonneg sys.hα sys.hLh) (mul_nonneg sys.hβ0 sys.hL0)

def updateOp (f : LipSelfMap X sys.K) : LipSelfMap X sys.K where
  f x := sys.decode (sys.observe x) (f.f (sys.sham x))
  lip x y := by
    have h := (f.lip (sys.sham x) (sys.sham y)).trans
      (mul_le_mul_of_nonneg_left (sys.shamLip x y) sys.hK)
    have h' : dist (f.f (sys.sham x)) (f.f (sys.sham y)) ≤ sys.L0 * dist x y := h.trans (by
      rw [← mul_assoc]
      exact mul_le_mul_of_nonneg_right (mul_le_of_le_one_left sys.hL0 sys.hSmallGain.le)
        dist_nonneg)
    refine (sys.decLip _ _ _ _).trans ((add_le_add
      (mul_le_mul_of_nonneg_left (sys.obsLip x y) sys.hα)
      (mul_le_mul_of_nonneg_left h' sys.hβ0)).trans ?_)
    rw [← mul_assoc, ← mul_assoc, ← add_mul]
    exact le_rfl

section Calibration
variable [Nonempty X] [BoundedMetricSpace X]

theorem updateOp_contracting : ContractingWith ⟨sys.β, sys.hβ0⟩ (updateOp sys) := by
  refine ⟨sys.hβ1, LipschitzWith.of_dist_le_mul fun f g => ciSup_le fun x => ?_⟩
  refine (sys.decLip (sys.observe x) (sys.observe x) (f.f (sys.sham x))
    (g.f (sys.sham x))).trans ?_
  rw [dist_self, mul_zero, zero_add]
  exact mul_le_mul_of_nonneg_left (point_le_sup f g _) sys.hβ0

private theorem uniform_gain {r β : ℝ} (hb : 0 ≤ β) (hb' : β < 1) (a b : X → X)
    (h : ∀ x, ∃ y, dist (a x) (b x) ≤ r + β * dist (a y) (b y)) (x : X) :
    dist (a x) (b x) ≤ r / (1 - β) := by
  obtain ⟨D, _, hd⟩ := BoundedMetricSpace.bound (X := X)
  let F := fun z => dist (a z) (b z)
  have hu (z) : F z ≤ iSup F := le_ciSup (by
    use D
    rintro _ ⟨y, rfl⟩
    exact hd _ _) z
  have ht : iSup F ≤ r + β * iSup F := by
    apply ciSup_le
    intro z
    obtain ⟨y, hy⟩ := h z
    exact hy.trans (by gcongr; exact hu y)
  exact (hu x).trans ((le_div_iff₀ (sub_pos.mpr hb')).mpr (by linarith))

def SelfTargetedCalibrationSystem.err := sys.η / (1 - sys.β)

def SelfTargetedCalibrationSystem.defect :=
  (sys.α * sys.δCal + sys.β * sys.K * sys.δSham + sys.δDec) / (1 - sys.β)

theorem calibrated_model (f : LipSelfMap X sys.K) (hf : updateOp sys f = f) :
    Nonempty {s : Sigma1ApproxComm sys.Φ sys.err sys.K sys.defect // s.f = f.f} := by
  have he (x) : sys.decode (sys.observe x) (f.f (sys.sham x)) = f.f x :=
    congrArg (fun g => g.f x) hf
  refine ⟨⟨⟨⟨⟨f.f, borel_of_lip sys.hK f.lip, ?_⟩, sys.hK, sys.hSmallGain, f.lip⟩,
    ?_⟩, rfl⟩⟩
  · apply uniform_gain sys.hβ0 sys.hβ1 f.f id
    intro x
    refine ⟨sys.sham x, ?_⟩
    have d := sys.decLip (sys.observe x) (sys.observe x) (f.f (sys.sham x)) (sys.sham x)
    rw [he, dist_self, mul_zero, zero_add] at d
    simp only [id_eq]
    linarith [sys.residual x, dist_triangle (f.f x) (sys.decode (sys.observe x) (sys.sham x)) x]
  · intro u
    apply uniform_gain sys.hβ0 sys.hβ1 (f.f ∘ sys.Φ u) (sys.Φ u ∘ f.f)
    intro x
    refine ⟨sys.sham x, ?_⟩
    have d := sys.decLip (sys.observe (sys.Φ u x)) (sys.act u (sys.observe x))
      (f.f (sys.sham (sys.Φ u x))) (sys.Φ u (f.f (sys.sham x)))
    rw [he] at d
    have e := sys.dec u (sys.observe x) (f.f (sys.sham x))
    rw [he] at e
    have t := (f.lip (sys.sham (sys.Φ u x)) (sys.Φ u (sys.sham x))).trans
      (mul_le_mul_of_nonneg_left (sys.shift u x) sys.hK)
    have v := dist_triangle (f.f (sys.sham (sys.Φ u x))) (f.f (sys.Φ u (sys.sham x)))
      (sys.Φ u (f.f (sys.sham x)))
    simp only [Function.comp_apply]
    linarith [mul_le_mul_of_nonneg_left (sys.cal u x) sys.hα,
      mul_le_mul_of_nonneg_left (v.trans (add_le_add_left t _)) sys.hβ0,
      dist_triangle (f.f (sys.Φ u x)) (sys.decode (sys.act u (sys.observe x))
        (sys.Φ u (f.f (sys.sham x)))) (sys.Φ u (f.f x))]

variable [CompleteSpace X]

theorem theorem_A_sigma1_emergence :
    ∃ s : Sigma1ApproxComm sys.Φ sys.err sys.K sys.defect,
      ∃ f : LipSelfMap X sys.K, s.f = f.f ∧ updateOp sys f = f ∧
      (∀ g, updateOp sys g = g → g = f) ∧ ∀ g,
        Tendsto (fun n => (updateOp sys)^[n] g) atTop (𝓝 f) ∧
        ∀ n, dist ((updateOp sys)^[n] g) f ≤
          dist g (updateOp sys g) * sys.β ^ n / (1 - sys.β) := by
  haveI : Fact (0 ≤ sys.K) := ⟨sys.hK⟩
  have h := updateOp_contracting sys
  obtain ⟨⟨s, hs⟩⟩ := calibrated_model sys _ h.fixedPoint_isFixedPt
  exact ⟨s, _, hs, h.fixedPoint_isFixedPt, fun _ => h.fixedPoint_unique,
    fun g => ⟨h.tendsto_iterate_fixedPoint g, h.apriori_dist_iterate_fixedPoint_le g⟩⟩

theorem theorem_A_exact_sigma1_comm (hd : sys.δDec = 0) (hc : sys.δCal = 0)
    (hs : sys.δSham = 0) : Nonempty (Sigma1Comm sys.Φ sys.err sys.K) := by
  obtain ⟨s, _⟩ := theorem_A_sigma1_emergence sys
  exact ⟨⟨s.toSigma1Strong, fun u x => dist_le_zero.mp (by
    simpa [SelfTargetedCalibrationSystem.defect, hd, hc, hs] using s.defect u x)⟩⟩

theorem theorem_A_exact_forces_common_fixed_point (hd : sys.δDec = 0) (hc : sys.δCal = 0)
    (hs : sys.δSham = 0) : ∃ x, ∀ u, sys.Φ u x = x := by
  obtain ⟨s⟩ := theorem_A_exact_sigma1_comm sys hd hc hs
  obtain ⟨p, _, _, h⟩ := sigma_comm_common_fixed_point s
  exact ⟨p, h⟩

end Calibration
/-- With β = 1, sham x = 0 and decoder returning its second argument,
the update is a retraction onto all constant maps despite zero spatial gain. -/
theorem theorem_A_beta_one_L0_zero_nonunique :
    letI : BoundedMetricSpace UnitI := boundedMetricSpaceOfCompact _
    let T := fun g : LipSelfMap UnitI 0 =>
      (⟨fun _ => g.f 0, by simp⟩ : LipSelfMap UnitI 0)
    (1 : ℝ) * 0 < 1 ∧ (∃ f g, T f = f ∧ T g = g ∧ f ≠ g) ∧
      ¬ ∃ k, ContractingWith k T := by
  letI : BoundedMetricSpace UnitI := boundedMetricSpaceOfCompact _
  intro T
  let f : LipSelfMap UnitI 0 := ⟨fun _ => 0, by simp⟩
  let g : LipSelfMap UnitI 0 := ⟨fun _ => 1, by simp⟩
  have h : f ≠ g := fun he => zero_ne_one (congrArg (fun z => (z.f 0).val) he)
  refine ⟨by norm_num, ⟨f, g, rfl, rfl, h⟩, ?_⟩
  rintro ⟨k, hk⟩
  letI : Nonempty (LipSelfMap UnitI 0) := ⟨f⟩
  exact h (hk.fixedPoint_unique (x := f) rfl |>.trans (hk.fixedPoint_unique (x := g) rfl).symm)

def affineCalibration : SelfTargetedCalibrationSystem SymI SymI Unit where
  Φ _ := id
  act _ := id
  observe := id
  sham := id
  decode a x := ⟨(a.val + x.val) / 4, by
    constructor <;> linarith [a.property.1, a.property.2, x.property.1, x.property.2]⟩
  α := 1/4
  β := 1/4
  Lh := 1
  L0 := 1
  hα := by norm_num
  hβ0 := by norm_num
  hβ1 := by norm_num
  hLh := by norm_num
  hL0 := by norm_num
  hSmallGain := by norm_num
  obsLip := by simp
  shamLip := by simp
  decLip := by
    intro a b x y
    simp only [Subtype.dist_eq, Real.dist_eq, abs_le]
    constructor <;> linarith [le_abs_self (a.val - b.val), le_abs_self (x.val - y.val),
      neg_le_abs (a.val - b.val), neg_le_abs (x.val - y.val)]
  η := 1/2
  δDec := 0
  δCal := 0
  δSham := 0
  residual := by
    intro x
    simp only [Subtype.dist_eq, Real.dist_eq, id_eq, abs_le]
    constructor <;> linarith [x.property.1, x.property.2]
  dec := by simp
  cal := by simp
  shift := by simp

theorem theorem_A_concrete_nonconstant_witness :
    ∃ s : Sigma1Comm affineCalibration.Φ (2/3) (1/2),
      (∀ x, (s.f x).val = x.val / 3) ∧ ∃ x y, s.f x ≠ s.f y := by
  letI : BoundedMetricSpace SymI := boundedMetricSpaceOfCompact _
  letI : Nonempty SymI := ⟨⟨0, by norm_num⟩⟩
  obtain ⟨s, f, he, hf, _⟩ := theorem_A_sigma1_emergence affineCalibration
  have eq (x : SymI) : (s.f x).val = x.val / 3 := by
    rw [he]
    have ht := congrArg (fun g => (g.f x).val) hf
    change (x.val + (f.f x).val) / 4 = (f.f x).val at ht
    linarith
  have herr : affineCalibration.err = 2/3 := by
    norm_num [SelfTargetedCalibrationSystem.err, affineCalibration]
  have hk : affineCalibration.K = 1/2 := by
    norm_num [SelfTargetedCalibrationSystem.K, affineCalibration]
  rw [← herr, ← hk]
  refine ⟨⟨s.toSigma1Strong, fun _ _ => rfl⟩, eq, ⟨-1, by norm_num⟩, ⟨1, by norm_num⟩, ?_⟩
  change s.f _ ≠ s.f _
  intro h
  have ht := congrArg Subtype.val h
  norm_num [eq] at ht

/-- Decoder closure on each encoder fibre, with a Lipschitz transition on decoded
representatives. No learned transition is presumed. -/
structure DecoderClosureSpec (X M P U : Type*) [MetricSpace X] [MetricSpace M] where
  Φ : U → X → X
  pX : X → P
  barΦ : U → P → P
  pM : M → P
  enc : X → M
  ρ : M → X
  sectionEq : ∀ m, enc (ρ m) = m
  branch : ∀ u x, pX (Φ u x) = barΦ u (pX x)
  encode : ∀ x, pM (enc x) = pX x
  epsRec : ℝ
  δcl : ℝ
  L : ℝ
  Lρ : ℝ
  bounds : 0 ≤ epsRec ∧ 0 ≤ δcl ∧ 0 ≤ L ∧ L < 1 ∧ 0 ≤ Lρ
  recon : ∀ x, dist (ρ (enc x)) x ≤ epsRec
  lip : ∀ a b, dist (ρ a) (ρ b) ≤ Lρ * dist a b
  closed : ∀ u x y, enc x = enc y → dist (enc (Φ u x)) (enc (Φ u y)) ≤ δcl
  contract : ∀ u a b, pM a = pM b →
    dist (enc (Φ u (ρ a))) (enc (Φ u (ρ b))) ≤ L * dist a b

def theorem_B_equivariant_emergence (d : DecoderClosureSpec X M P U) :
    BridgeEquivariant.ControlConditionedModel X M P U where
  Φ := d.Φ
  pX := d.pX
  barΦ := d.barΦ
  hBranchX := d.branch
  pM := d.pM
  enc := d.enc
  ρ := d.ρ
  Ψ u m := d.enc (d.Φ u (d.ρ m))
  hBranchEnc := d.encode
  hBranchρ m := by rw [← d.encode, d.sectionEq]
  hBranchΨ u m := by rw [d.encode, d.branch, ← d.encode (d.ρ m), d.sectionEq]
  epsRec := d.epsRec
  epsEq := d.δcl
  L := d.L
  Lρ := d.Lρ
  hEpsRec := d.bounds.1
  hEpsEq := d.bounds.2.1
  hL0 := d.bounds.2.2.1
  hL1 := d.bounds.2.2.2.1
  hLρ := d.bounds.2.2.2.2
  hRecon := d.recon
  hEquiv u x := d.closed u x _ (d.sectionEq _).symm
  hLipρ := d.lip
  hBranchLip := d.contract

theorem decoder_closure_equivariance_floor (m : BridgeEquivariant.ControlConditionedModel X M P U)
    (u : U) (x y : X) (h : m.enc x = m.enc y)
    (gap : δ ≤ dist (m.enc (m.Φ u x)) (m.enc (m.Φ u y))) : δ / 2 ≤ m.epsEq := by
  have he := m.hEquiv u x
  rw [h] at he
  linarith [dist_triangle (m.enc (m.Φ u x)) (m.Ψ u (m.enc y)) (m.enc (m.Φ u y)),
    dist_comm (m.Ψ u (m.enc y)) (m.enc (m.Φ u y)), m.hEquiv u y]

structure PullbackModel (X M : Type*) where
  decode : M ≃ X

abbrev pullbackMetricSpace {Z : Type*} (d : PullbackModel X Z) : MetricSpace Z :=
  MetricSpace.induced d.decode d.decode.injective inferInstance

theorem compactSpace_pullbackModel [CompactSpace X] {Z : Type*} (d : PullbackModel X Z) :
    letI := pullbackMetricSpace d
    CompactSpace Z := by
  letI := pullbackMetricSpace d
  have h : Isometry d.decode.symm := by
    apply Isometry.of_dist_eq
    intro x y
    change dist (d.decode (d.decode.symm x)) (d.decode (d.decode.symm y)) = _
    simp
  exact ⟨by simpa [d.decode.symm.surjective.range_eq] using isCompact_range h.continuous⟩

theorem discrete_l1_section_lipschitz {ι : Type*} [Fintype ι] (ρ : (ι → ℝ) → X)
    {S : Set (ι → ℝ)} {D r : ℝ} (hr : 0 < r) (hd : 0 ≤ D)
    (sep : ∀ a ∈ S, ∀ b ∈ S, a ≠ b → r ≤ ∑ i, |a i - b i|)
    (bound : ∀ a ∈ S, ∀ b ∈ S, dist (ρ a) (ρ b) ≤ D)
    (a : ι → ℝ) (ha : a ∈ S) (b : ι → ℝ) (hb : b ∈ S) :
    dist (ρ a) (ρ b) ≤ D / r * ∑ i, |a i - b i| := by
  by_cases h : a = b
  · simp [h]
  exact (bound a ha b hb).trans ((div_mul_cancel₀ D hr.ne').symm.le.trans
    (mul_le_mul_of_nonneg_left (sep a ha b hb h) (div_nonneg hd hr.le)))

theorem asymptotic_branch_separation_floor (m : BridgeEquivariant.ControlConditionedModel X M P U)
    (sched : ℕ → U) (x y : X) (branch : m.pX x = m.pX y) {Δ : ℝ}
    (sep : ∃ᶠ n in atTop, Δ ≤ dist (iterSchedule m.Φ sched x n) (iterSchedule m.Φ sched y n)) :
    Δ ≤ 2 * (m.epsRec + m.Lρ * m.epsEq / (1 - m.L)) := by
  let r := fun (z : X) (n : ℕ) => m.epsRec + m.Lρ *
    (m.L ^ n * dist (m.enc x) (m.enc z) + m.epsEq * ((1 - m.L ^ n) / (1 - m.L)))
  have lim (z : X) : Tendsto (r z) atTop (𝓝 (m.epsRec + m.Lρ * m.epsEq / (1 - m.L))) := by
    have h := tendsto_pow_atTop_nhds_zero_of_lt_one m.hL0 m.hL1
    have hh := ((h.mul_const (dist (m.enc x) (m.enc z))).add
      (((tendsto_const_nhds (x := (1 : ℝ))).sub h).div_const (1 - m.L) |>.const_mul m.epsEq))
    simpa [r, div_eq_mul_inv, mul_assoc] using (hh.const_mul m.Lρ).const_add m.epsRec
  have bound (z : X) (hz : m.pX x = m.pX z) (n : ℕ) :
      dist (m.ρ (iterSchedule m.Ψ sched (m.enc x) n)) (iterSchedule m.Φ sched z n) ≤ r z n := by
    have h := sigma_equivariant_tracking m sched z (m.enc x)
      (by rw [m.hBranchEnc, m.hBranchEnc, hz]) n
    exact h.2.trans (add_le_add le_rfl (mul_le_mul_of_nonneg_left h.1 m.hLρ))
  rw [two_mul]
  by_contra! hn
  have ev := ((lim x).add (lim y)).eventually (gt_mem_nhds hn)
  obtain ⟨n, hn, ht⟩ := (sep.and_eventually ev).exists
  exact ht.not_ge (hn.trans ((dist_triangle_left _ _ _).trans
    (add_le_add (bound x rfl n) (bound y branch n))))

theorem iint_forbids_split_self_model {I : Type*} {Z : I → Type*} [∀ i, MetricSpace (Z i)]
    {S : AdmissibleSystem X U I Z} {A : Set X} (h : SatisfiesIint S A δ)
    (M₁ M₂ : Type) [Nontrivial M₁] [Nontrivial M₂] (c : SplitProductComparator S A M₁ M₂) :
    δ < c.err := by
  obtain ⟨e, he, hall⟩ := h.hUniversalBound
  exact he.trans_le (hall M₁ M₂ c)

theorem asymEpoch_no_split {d : ℕ} (hd : 9 ≤ d) (M₁ M₂ : Type)
    [Nontrivial M₁] [Nontrivial M₂] (c : SplitProductComparator asymEpochSystem asymSupport M₁ M₂) :
    3 * (1/3 : ℝ)^d ≤ 1/6561 ∧ (1/6561 : ℝ) < 1/512 ∧ 1/512 < c.err := by
  refine ⟨?_, by norm_num, iint_forbids_split_self_model asymEpoch_satisfies_iint.1 _ _ c⟩
  have h := pow_le_pow_of_le_one (by norm_num : (0 : ℝ) ≤ 1/3) (by norm_num) hd
  linarith

/-- Exact reconstruction of the identity plant on one branch with zero update
Lipschitz budget makes the two endpoint defects sum to at least one. -/
theorem single_branch_floor (m : BridgeEquivariant.ControlConditionedModel UnitI M Unit Unit)
    (hid : ∀ x, m.Φ () x = x) (hr : m.epsRec = 0) (hl : m.L = 0) (hd : m.Lρ ≤ 1) :
    1/2 ≤ m.epsEq := by
  have recx (x) : m.ρ (m.enc x) = x := dist_le_zero.mp ((m.hRecon x).trans_eq hr)
  have hx := m.hLipρ (m.enc 0) (m.enc 1)
  rw [recx, recx] at hx
  norm_num [Subtype.dist_eq, Real.dist_eq] at hx
  have he := m.hBranchLip () (m.enc 0) (m.enc 1) (Subsingleton.elim _ _)
  rw [hl, zero_mul] at he
  have a := m.hEquiv () 0
  have b := m.hEquiv () 1
  rw [hid, dist_le_zero.mp he] at a
  rw [hid, dist_comm] at b
  linarith [dist_triangle (m.enc 0) (m.Ψ () (m.enc 1)) (m.enc 1),
    mul_le_of_le_one_left (dist_nonneg (x := m.enc 0) (y := m.enc 1)) hd]

def halfModel : BridgeEquivariant.ControlConditionedModel UnitI UnitI Unit Unit where
  Φ _ := id
  pX _ := ()
  barΦ _ := id
  hBranchX _ _ := rfl
  pM _ := ()
  enc := id
  ρ := id
  Ψ _ _ := ⟨1/2, by norm_num⟩
  hBranchEnc _ := rfl
  hBranchρ _ := rfl
  hBranchΨ _ _ := rfl
  epsRec := 0
  epsEq := 1/2
  L := 0
  Lρ := 1
  hEpsRec := le_rfl
  hEpsEq := by norm_num
  hL0 := le_rfl
  hL1 := zero_lt_one
  hLρ := zero_le_one
  hRecon := by simp
  hEquiv := by
    intro _ x
    simp only [id_eq, Subtype.dist_eq, Real.dist_eq, abs_le]
    constructor <;> linarith [x.property.1, x.property.2]
  hLipρ := by simp
  hBranchLip := by simp

def relaxEquivariance (m : BridgeEquivariant.ControlConditionedModel X M P U)
    (h : m.epsEq ≤ δ) : BridgeEquivariant.ControlConditionedModel X M P U :=
  { m with epsEq := δ, hEpsEq := m.hEpsEq.trans h, hEquiv := fun u x => (m.hEquiv u x).trans h }

/-- Independent of representatives, translation preserves circle distance. -/
private theorem rotate (x y c : ℝ) : circleDist (x + c) (y + c) = circleDist x y := by
  simp only [circleDist, add_sub_add_right_eq_sub]

private theorem small_arc {x y ε : ℝ} (h : |x - y| ≤ L) (he : ε ≤ 1 - L)
    (hc : circleDist x y < ε) : |x - y| < ε := by
  rcases le_total y x with hxy | hxy
  · rw [abs_of_nonneg (sub_nonneg.mpr hxy)] at h ⊢
    have ht := (circleDist_nonneg x y).trans_lt hc
    rw [circleDist, frac_eq_self (sub_nonneg.mpr hxy) (by linarith)] at hc
    exact (min_lt_iff.mp hc).resolve_right (by linarith)
  rw [circleDist_symm] at hc
  rw [abs_sub_comm, abs_of_nonneg (sub_nonneg.mpr hxy)] at h ⊢
  have ht := (circleDist_nonneg y x).trans_lt hc
  rw [circleDist, frac_eq_self (sub_nonneg.mpr hxy) (by linarith)] at hc
  exact (min_lt_iff.mp hc).resolve_right (by linarith)

/-- A strictly contracting phase image omits the antipode of g(0). Use that cut
to lift it into a closed subinterval of (0,1) and intersect the diagonal. -/
theorem phase_antipode (g : ℝ → ℝ) (h0 : 0 ≤ L) (h1 : L < 1)
    (lip : ∀ x y, circleDist (g x) (g y) ≤ L * circleDist x y) :
    ∃ t, circleDist (g t) t = 1/2 := by
  let a := g 0
  let f := fun x => frac (g (x + a) + (1/2 - a))
  have bound (x) : |f x - 1/2| ≤ L * (1/2) := by
    have h : |f x - 1/2| ≤ 1/2 := by
      rw [abs_le]
      constructor <;> linarith [show 0 ≤ f x from frac_nonneg _, show f x < 1 from frac_lt_one _]
    rw [← circleDist_eq_abs_of_le_half h]
    unfold f
    rw [circleDist_frac_left]
    have he : circleDist (g (x + a) + (1/2 - a)) (1/2) = circleDist (g (x + a)) a := by
      unfold circleDist
      rw [show g (x + a) + (1/2 - a) - 1/2 = g (x + a) - a by ring]
    rw [he]
    exact (lip _ 0).trans (mul_le_mul_of_nonneg_left (circleDist_le_half _ _) h0)
  have cont : Continuous f := by
    rw [Metric.continuous_iff]
    intro x ε he
    refine ⟨min ε (1 - L), lt_min he (sub_pos.mpr h1), fun y hy => ?_⟩
    rw [Real.dist_eq] at hy ⊢
    apply lt_of_lt_of_le _ (min_le_left ε (1 - L))
    apply small_arc (L := L) _ (min_le_right _ _)
    · unfold f
      rw [circleDist_frac_left, circleDist_frac_right, rotate]
      refine (lip _ _).trans_lt ?_
      rw [rotate]
      exact ((mul_le_of_le_one_left (circleDist_nonneg _ _) h1.le).trans
        (circleDist_le_abs _ _)).trans_lt hy
    rw [abs_le]
    constructor <;> linarith [(abs_le.mp (bound x)).1, (abs_le.mp (bound x)).2,
      (abs_le.mp (bound y)).1, (abs_le.mp (bound y)).2]
  have hmem : (0 : ℝ) ∈ Icc (f 1 - 1) (f 0 - 0) :=
    ⟨sub_nonpos.mpr (frac_lt_one _).le, by rw [sub_zero]; exact frac_nonneg _⟩
  obtain ⟨t, _, ht⟩ := intermediate_value_Icc' zero_le_one
    (cont.sub continuous_id).continuousOn hmem
  have hf : f t = t := sub_eq_zero.mp ht
  refine ⟨t + a, ?_⟩
  rw [← rotate _ _ (1/2 - a), ← circleDist_frac_left]
  change circleDist (f t) _ = _
  rw [hf, circleDist_eq_abs_of_le_half] <;>
    rw [show t - (t + a + (1/2 - a)) = -(1/2) by ring] <;> norm_num

/-- Parameterized by a neutral phase circle through the images of the Banach point.
The phase projection must be nonexpansive on that image and the contracted image. -/
theorem sigma_tower_defect_floor (s : Sigma1ApproxComm Φ ε L δ) {p : X} (hp : s.f p = p)
    (u : ℝ → U) (phase : X → ℝ)
    (readout : ∀ x y, circleDist (phase x) (phase y) ≤ dist x y)
    (reset : ∀ t, phase (Φ (u t) p) = frac t)
    (circle : ∀ t r, dist (Φ (u t) p) (Φ (u r) p) ≤ circleDist t r) :
    1/2 ≤ δ ∧ 1/2 ≤ ε ∧ (1 - L)/8 ≤ δ ∧ (1 - L)/2 ≤ δ := by
  obtain ⟨t, ht⟩ := phase_antipode (fun t => phase (s.f (Φ (u t) p))) s.nonneg s.strict
    (fun x y => (readout _ _).trans ((s.lip _ _).trans
      (mul_le_mul_of_nonneg_left (circle x y) s.nonneg)))
  have he := readout (s.f (Φ (u t) p)) (Φ (u t) p)
  rw [reset, circleDist_frac_right, ht] at he
  have hd := s.defect (u t) p
  rw [hp] at hd
  exact ⟨he.trans hd, he.trans (s.recon _), by linarith [s.nonneg], by linarith [s.nonneg]⟩

theorem native_pair_floor (s : Sigma1ApproxComm Φ ε L δ) {p : X} (hp : s.f p = p)
    (u v : U) (h : 1 / 4 ≤ dist (Φ u p) (Φ v p)) : (1 - L) / 8 ≤ δ := by
  have ht := (sigma_approx_comm_displacement s hp u v).2.2.2
  linarith [(le_div_iff₀ (sub_pos.mpr s.strict)).mp (h.trans ht)]

private theorem alt_next (n : ℕ) : altTape (n+1) = !(altTape n) := by
  by_cases h : n % 2 = 1
  · simp [altTape, h, show (n+1) % 2 ≠ 1 by omega]
  simp [altTape, h, show (n+1) % 2 = 1 by omega]

private theorem code_one_site (a b : ℕ → Bool) (d : ℕ) (away : ∀ n, n ≠ d → a n = b n) :
    |ternaryCode a - ternaryCode b| =
      if a d = b d then 0 else 2 * (1/3 : ℝ)^(d+1) := by
  unfold ternaryCode
  rw [← (ternaryTerm_summable a).tsum_sub (ternaryTerm_summable b),
    tsum_eq_single d (fun n hn => by rw [away n hn]; simp)]
  cases ha : a d <;> cases hb : b d <;>
    simp

/-- Native commands use the shift without optional writes or probes. At depth
d+1 the only mismatch is at zero-based site d+1. -/
theorem native_truncation_defect (d : ℕ) (b : ℕ → Bool) :
    |ternaryCode (truncTape (d+1) (shiftComp b)) -
      ternaryCode (shiftComp (truncTape (d+1) b))| =
        if b d = altTape d then 0 else 2 * (1/3 : ℝ)^(d+2) := by
  rw [code_one_site _ _ (d+1)]
  · simp [truncTape, shiftComp, alt_next, eq_comm]
  intro n hn
  cases n with
  | zero => simp [truncTape, shiftComp]
  | succ n =>
    by_cases h : n < d
    · simp [truncTape, shiftComp, h, show n < d + 1 by omega]
    simp [truncTape, shiftComp, h, show ¬ n < d + 1 by omega, alt_next]

theorem native_defect_attained (d : ℕ) :
    ∃ b, |ternaryCode (truncTape (d+1) (shiftComp b)) -
      ternaryCode (shiftComp (truncTape (d+1) b))| = 2 * (1/3 : ℝ)^(d+2) := by
  refine ⟨fun i => !(altTape i), ?_⟩
  simp [native_truncation_defect]

theorem neutral_perturbation_floor (T f step : X → X) (x : X)
    (h : ∀ z, dist (T z) (f z) ≤ ε) (lip : ∀ a b, dist (step a) (step b) ≤ dist a b / 2) :
    dist (T (step x)) (step (T x)) - 3 * ε / 2 ≤ dist (f (step x)) (step (f x)) := by
  linarith [dist_triangle (T (step x)) (f (step x)) (step (T x)),
    dist_triangle (f (step x)) (step (f x)) (step (T x)), lip (f x) (T x),
    dist_comm (f x) (T x), h x, h (step x)]

/-- Sharp uniform upper bound for the constant self-map to phase zero,
alternating tape and zero memory. Its profile is preserved by every command. -/
theorem constant_tower_sharp (p : Fin 7) (c : WritableCmd) :
    let x : WritableState := ⟨p, 0, altTape, 0⟩
    let y := writableStep c x
    y.prof = x.prof ∧ y.mem = 0 ∧ circleDist x.phase y.phase ≤ 1/2 ∧
      |ternaryCode x.tape - ternaryCode y.tape| ≤ 2/27 := by
  have hs : shiftComp altTape = altTape := by
    funext n
    cases n with
    | zero => rfl
    | succ n => exact (alt_next n).symm
  refine ⟨rfl, by simp [writableStep, show altTape 0 = false from rfl], circleDist_le_half _ _, ?_⟩
  change |ternaryCode altTape - ternaryCode (applyWrite c.w (shiftComp altTape))| ≤ _
  rw [hs]
  cases c.w with
  | none => norm_num [applyWrite]
  | some a =>
    rw [code_one_site _ _ (a.1.val + 2) (fun n hn => by simp [applyWrite, hn])]
    split
    · norm_num
    have ht := pow_le_pow_of_le_one (by norm_num : (0 : ℝ) ≤ 1/3) (by norm_num)
      (show 3 ≤ a.1.val + 2 + 1 by omega)
    linarith

theorem no_common_blocks_comm [Nonempty X] [CompleteSpace X]
    (h : ¬ ∃ x, ∀ u, Φ u x = x) : IsEmpty (Sigma1Comm Φ ε L) := by
  refine ⟨fun s => ?_⟩
  obtain ⟨x, _, _, hx⟩ := sigma_comm_common_fixed_point s
  exact h ⟨x, hx⟩

/-- Coordinates of the symmetric plant, separate from the asymmetric epoch model.
Working on all real sequences makes the exchange identities hold on every invariant box. -/
abbrev Ports := (ℕ → ℝ) × (ℕ → ℝ)
abbrev Feedback := CirclePt × (ℕ → Bool) × Ports
abbrev Command := Option (CirclePt × ℤ × Ports)

def exchange (x : Feedback) : Feedback := (x.1, x.2.1, x.2.2.swap)

def swapCmd (c : Command) : Command := c.map fun a => (a.1, a.2.1, a.2.2.swap)

def feedbackStep (c : Command) (x : Feedback) : Feedback :=
  let b := x.2.1
  let z := x.2.2
  match c with
  | none => (x.1, headFlip b, z)
  | some (u, q, v) =>
    let ell := (3/2 : ℝ) * ∑' j : ℕ, (1/2 : ℝ)^(j+1) * (z.1 j + z.2 j)
    let port := fun (a w : ℕ → ℝ) (j : ℕ) =>
      (a j + w j)/4 + (1/2 : ℝ)^(j+1) * Real.cos (2 * Real.pi * x.1.val) / 32
    (wrapCircle (u.val + (q : ℝ)/32 * ((if b 0 then 1 else 0) + ell / 4)),
      (fun n => if n = 0 then b 0 else if n = 1 then false else !(b (n-1))),
      port z.1 v.1, port z.2 v.2)

theorem exchange_step (c : Command) (x : Feedback) :
    feedbackStep (swapCmd c) (exchange x) = exchange (feedbackStep c x) := by
  cases c with
  | none => rfl
  | some c =>
    simp only [feedbackStep, exchange, swapCmd, Option.map_some, Prod.swap_prod_mk]
    simp [add_comm]
    rfl

theorem matched_exchange_zero (x : Feedback) (h : exchange x = x) (u : ℕ → Command)
    (R : (ℕ → Feedback) → ℝ) (inv : ∀ z, R (exchange ∘ z) = R z) :
    R (iterSchedule feedbackStep (swapCmd ∘ u) x) - R (iterSchedule feedbackStep u x) = 0 := by
  have he : iterSchedule feedbackStep (swapCmd ∘ u) x =
      exchange ∘ iterSchedule feedbackStep u x := by
    funext n
    induction n with
    | zero => exact h.symm
    | succ n ih =>
      simp only [iterSchedule, Function.comp_apply] at ih ⊢
      rw [ih, exchange_step]
  rw [he, inv, sub_self]

theorem feedback_neutral_obstruction (x : Feedback) :
    ¬ ∀ c, feedbackStep c x = x := by
  intro h
  have e := congrArg (fun z : Feedback => z.1.val)
    ((h (some (circleZero, 0, 0))).trans (h (some (quarter, 0, 0))).symm)
  norm_num [feedbackStep, circleZero, quarter, wrapCircle, frac] at e

theorem sigma_chain (s : Sigma1Comm Φ ε L) :
    Nonempty (Sigma1Strong X ε L) ∧ Nonempty (Sigma1Weak X ε) :=
  ⟨⟨s.toSigma1Strong⟩, ⟨s.toSigma1Weak⟩⟩

theorem common_radius [Nonempty X] [CompleteSpace X] (s : Sigma1Comm Φ ε L) :
    (⨅ p : {z // ∀ u, Φ u z = z}, ⨆ x : X, edist x p.val) ≤ ENNReal.ofReal (ε / (1 - L)) := by
  obtain ⟨p, hp, h⟩ := sigma_comm_fixed_point_radius_bound s
  refine iInf_le_of_le ⟨p, hp⟩ (iSup_le fun x => ?_)
  rw [edist_dist]
  exact ENNReal.ofReal_le_ofReal ((le_div_iff₀' (sub_pos.mpr s.strict)).mpr (h x))

theorem native_coordinates (d : ℕ) (c : WritableCmd) (hw : c.w = none)
    (hp : c.probe = none) (x : WritableState) :
    let a := writableTrunc (d+1) (writableStep c x)
    let b := writableStep c (writableTrunc (d+1) x)
    a.phase = b.phase ∧ a.mem = b.mem ∧ a.prof = b.prof ∧
    |ternaryCode a.tape - ternaryCode b.tape| =
      if x.tape d = altTape d then 0 else 2 * (1/3 : ℝ)^(d+2) := by
  simp only [writableTrunc, writableStep, hw, hp, probeFeedback, applyWrite,
    native_truncation_defect, show truncTape (d+1) x.tape 0 = x.tape 0 by simp [truncTape],
    and_self]

end
end QICNLean.Sigma1Emergence
