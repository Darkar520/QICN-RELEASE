import QICNLean.QICNPaper3C3AndObstructions
import QICNLean.QICNP1BaseCoreNullAndSymbolicWitnesses

/-! Paper III. Conditional calibrated readouts on the profinite and symbolic
families. Coordinate change and whole-object Hausdorff deformation are distinct.
BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false
-/
namespace QICNLean.Paper3
open Set Filter
open scoped Topology
noncomputable section
variable {Z E : Type*} [MetricSpace Z] [MetricSpace E]
open scoped Classical ENNReal

theorem anchored {a b : E} (n : E) {C ε : ℝ} (hc : 0 < C) (he : 0 < ε)
    (lower : C*ε ≤ dist a b) :
    0 < C*ε ∧ (a = n → b ≠ n ∧ C*ε ≤ dist b n) ∧ (b = n → a ≠ n ∧ C*ε ≤ dist a n) := by
  have p := mul_pos hc he
  refine ⟨p,?_,?_⟩
  · rintro rfl
    rw [dist_comm] at lower
    exact ⟨dist_pos.mp (p.trans_le lower),lower⟩
  · rintro rfl
    exact ⟨dist_pos.mp (p.trans_le lower),lower⟩

def weighted {J : Type*} (w : J → ℝ) (D : Set J) := ∑' j, D.indicator w j

theorem finite_changes {J : Type*} (w : J → ℝ) (D : Set J)
    (nn : ∀ i, 0 ≤ w i) (summable : Summable w) :
    Summable (D.indicator w) ∧ weighted w D ≤ ∑' j, w j ∧
    ENNReal.ofReal (weighted w D) < ∞ := by
  have h := summable.indicator D
  refine ⟨h, h.tsum_le_tsum ?_ summable, ENNReal.ofReal_lt_top⟩
  intro j
  by_cases hj : j ∈ D
  · simp [hj]
  · simp [hj, nn]

def stateMass {X Ω : Type*} (distance : X → X → ℝ) (move : Ω → X → X) (x : X)
    (cost : Ω → ℝ≥0∞) :=
  ⨅ (u : Ω) (_ : 0 < distance x (move u x)), cost u / ENNReal.ofReal (distance x (move u x))

theorem shift_control (w : ℤ → ℝ) (pos : ∀ j, 0 < w j) (summable : Summable w) :
    let d := fun x y : ℤ → Bool => weighted w {j | x j ≠ y j}
    let flip := P1.BaseCoreNullAndSymbolicWitnesses.flip (ι := ℤ)
    CompactSpace (ℤ → Bool) ∧
    (∀ x : ℤ → Bool, {j | x j ≠ flip x j} = univ ∧ 0 < d x (flip x)) ∧
    (∀ x, stateMass d (fun _ : Unit => flip) x (fun _ => ENNReal.ofReal (∑' j, w j)) < ∞) ∧
    flip '' univ = univ := by
  intro d flip
  have support (x : ℤ → Bool) : {j | x j ≠ flip x j} = univ := by
    ext j
    simp [flip, P1.BaseCoreNullAndSymbolicWitnesses.flip]
  have move (x : ℤ → Bool) : 0 < d x (flip x) := by
    simp only [d,weighted,support,indicator_univ]
    exact summable.tsum_pos (fun j => (pos j).le) 0 (pos 0)
  refine ⟨inferInstance, fun x => ⟨support x,move x⟩, ?_, ?_⟩
  · intro x
    exact lt_of_le_of_lt (iInf_le_of_le () (iInf_le _ (move x)))
      (ENNReal.div_lt_top ENNReal.ofReal_lt_top.ne (ENNReal.ofReal_pos.mpr (move x)).ne')
  · exact image_univ.trans (range_eq_univ.mpr
      P1.BaseCoreNullAndSymbolicWitnesses.flip_involutive.surjective)

section Series
variable {J D : Type*}

def seriesRead (w : J → ℝ) (v : J → D → Icc (0 : ℝ) 1) (f : ℝ → E) (x : D) :=
  f (∑' i, w i * (v i x).val)

theorem series_exists (w : J → ℝ) (nn : ∀ j, 0 ≤ w j) (sum : Summable w)
    (v : J → D → Icc (0 : ℝ) 1) (x : D) :
    Summable (fun i => w i * (v i x).val) :=
  Summable.of_nonneg_of_le (fun i => mul_nonneg (nn _) (v i x).property.1)
    (fun i => mul_le_of_le_one_right (nn _) (v i x).property.2) sum

def calibrated (distD : D → D → ℝ) (F : D → E) (W : Set (D × D)) (C : ℝ) :=
  0 < C ∧ ∀ p ∈ W, C * distD p.1 p.2 ≤ dist (F p.1) (F p.2)

theorem calibrated_pair {d : D → D → ℝ} {F : D → E} {W : Set (D × D)} {C ε : ℝ}
    (cert : calibrated d F W C) {x y : D} (pair : (x,y) ∈ W)
    (gap : d x y = ε) (pos : 0 < ε) :
    C*ε ≤ dist (F x) (F y) ∧ ∀ n : E,
    (F x = n → F y ≠ n ∧ C*ε ≤ dist (F y) n) ∧
    (F y = n → F x ≠ n ∧ C*ε ≤ dist (F x) n) := by
  have h : C*ε ≤ dist (F x) (F y) := gap ▸ cert.2 (x,y) pair
  exact ⟨h,fun n => (anchored n cert.1 pos h).2⟩

end Series

def profDist {G : ℕ → Type*} {p : (n : ℕ) → G (n+1) → G n}
    (α : ℕ → ℝ) (x y : ProjectiveHistories p) :=
  weighted α {n | x.val n ≠ y.val n}

theorem profinite {G : ℕ → Type*} [∀ i, Finite (G i)] [∀ i, Group (G i)]
    (p : (n : ℕ) → G (n+1) →* G n) (α β : ℕ → ℝ)
    (v : (n : ℕ) → G n → Icc (0 : ℝ) 1) (f : ℝ → E)
    (nn : ∀ i, 0 ≤ β i) (sum : Summable β)
    (W : Set (ProjectiveHistories (fun n => p n) × ProjectiveHistories (fun n => p n)))
    {C ε : ℝ} (x y : ProjectiveHistories (fun n => p n)) (pair : (x,y) ∈ W)
    (gap : profDist α x y = ε) (pos : 0 < ε) :
    let V := fun n (z : ProjectiveHistories (fun n => p n)) => v n (z.val n)
    let F := seriesRead β V f
    calibrated (profDist α) F W C →
    (∀ z, Summable (fun i => β i * (V i z).val)) ∧ C*ε ≤ dist (F x) (F y) ∧
    ∀ n, (F x = n → F y ≠ n ∧ C*ε ≤ dist (F y) n) ∧
      (F y = n → F x ≠ n ∧ C*ε ≤ dist (F x) n) := by
  intro V F cert
  exact ⟨series_exists _ nn sum V, calibrated_pair cert pair gap pos⟩

abbrev Shift {K : Type*} (adj : K → K → Prop) :=
  {x : ℤ → K // ∀ j, adj (x j) (x (j+1))}

def bowen {K : Type*} {adj : K → K → Prop} (γ : ℕ → ℝ) (x y : Shift adj) :=
  weighted (fun j : ℤ => γ j.natAbs) {j | x.val j ≠ y.val j}

theorem symbolic {K : Type*} [Finite K] (adj : K → K → Prop) (γ : ℕ → ℝ)
    (δ : ℤ → ℝ) (v : ℤ → K → Icc (0 : ℝ) 1) (g : ℝ → E)
    (nn : ∀ i, 0 ≤ δ i) (sum : Summable δ)
    (W : Set (Shift adj × Shift adj)) {C ε : ℝ} (x y : Shift adj) (pair : (x,y) ∈ W)
    (gap : bowen γ x y = ε) (pos : 0 < ε) :
    let V := fun j (z : Shift adj) => v j (z.val j)
    let F := seriesRead δ V g
    calibrated (bowen γ) F W C →
    (∀ z, Summable (fun i => δ i * (V i z).val)) ∧ C*ε ≤ dist (F x) (F y) ∧
    ∀ n, (F x = n → F y ≠ n ∧ C*ε ≤ dist (F y) n) ∧
      (F y = n → F x ≠ n ∧ C*ε ≤ dist (F x) n) := by
  intro V F cert
  exact ⟨series_exists _ nn sum V, calibrated_pair cert pair gap pos⟩

end
end QICNLean.Paper3
