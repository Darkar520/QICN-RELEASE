import QICNLean.QICNPaper2LossAndStability

/-! Paper II, prop:damage-char. The approved interpretation uses the same
common-domain bound as thm:fragmentation. Displacement alone is tested below.
BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false
-/
namespace QICNLean.Paper2
open Filter
open scoped ENNReal
noncomputable section

/-- U indexes the declared finite-cost interventions. Z is the common domain
of comparison. The fixed branch requires no lower Lipschitz assumption. -/
theorem damage_char {I U Z E : Type*} [MetricSpace Z] [MetricSpace E]
    (x : I → Z) (h : U → I → Z) (F : Z → E) :
    ((∃ u i, 0 < dist (x i) (h u i)) →
      (∃ C : ℝ, 0 < C ∧ ∀ y z, C * dist y z ≤ dist (F y) (F z)) →
      0 < ⨆ u, damage x h F u) ∧
    ((∀ u i, h u i = x i) → ∀ u, damage x h F u = 0) := by
  refine ⟨?_, fun fixed => (zero_loss F fixed).1⟩
  rintro ⟨u, i, moved⟩ ⟨C, pos, lower⟩
  have sep := dist_pos.mp (lt_of_lt_of_le (mul_pos pos moved) (lower (x i) (h u i)))
  exact lt_of_lt_of_le (edist_pos.mpr sep)
    ((le_iSup (fun j => edist (F (x j)) (F (h u j))) i).trans (le_iSup (damage x h F) u))

namespace HiddenTag
abbrev Stage := ℕ × ℕ

def bond (n : ℕ) (s : Stage) : Stage := (s.1, min n s.2)

abbrev History := {x : ℕ → Stage // ∀ n, bond n (x (n+1)) = x n}

local instance : MetricSpace (ℕ → Stage) := TopologicalSpace.metrizableSpaceMetric _

def path (b : ℕ) (k : ℕ) : History :=
  ⟨fun n => (b, min n k), fun n => by simp [bond, ← min_assoc]⟩

def idle : History := ⟨fun n => (0, n), fun n => by simp [bond]⟩

def readAt (n : ℕ) (s : Stage) : ℝ :=
  if s.2 < n then (1/2 : ℝ)^s.2 else 0

theorem step (x : History) (n : ℕ) :
    dist (readAt n (x.val n)) (readAt (n+1) (x.val (n+1))) ≤ (1/2 : ℝ)^n := by
  rw [← x.property n]
  generalize x.val (n+1) = s
  rcases lt_trichotomy s.2 n with h | h | h
  · simp [readAt, bond, min_eq_right h.le, h, Nat.lt_succ_of_lt h, pow_nonneg]
  · simp [readAt, bond, h, Real.dist_eq, abs_of_nonneg]
  · simp [readAt, bond, min_eq_left h.le, Nat.not_lt.mpr h, pow_nonneg]

theorem e1 : Summable (fun n : ℕ => (1/2 : ℝ)^n) ∧
    ∀ n : ℕ, 0 ≤ (1/2 : ℝ)^n :=
  ⟨summable_geometric_of_lt_one (by norm_num) (by norm_num), fun _ => by positivity⟩

theorem converges (x : History) :
    ∃ a : ℝ, Tendsto (fun n => readAt n (x.val n)) atTop (nhds a) :=
  cauchySeq_tendsto_of_complete (cauchySeq_of_dist_le_of_summable _ (step x) e1.1)

def F (x : History) : ℝ := (converges x).choose

theorem e0 : (0 : ℝ) ≠ 1 := zero_ne_one

theorem path_value (b : ℕ) (k : ℕ) : F (path b k) = (1/2 : ℝ)^k := by
  apply tendsto_nhds_unique (converges (path b k)).choose_spec
  apply tendsto_const_nhds.congr'
  filter_upwards [eventually_gt_atTop k] with n hn
  simp [path, readAt, min_eq_right hn.le, hn]

theorem idle_value : F idle = 0 := by
  apply tendsto_nhds_unique (converges idle).choose_spec
  simp [idle, readAt]

theorem e2 (n : ℕ) (g : Stage → ℝ) : ¬ ∀ x : History, F x = g (x.val n) := by
  intro h
  have he : (path 0 n).val n = idle.val n := by simp [path, idle]
  have eq := (h (path 0 n)).trans ((congrArg g he).trans (h idle).symm)
  rw [path_value, idle_value] at eq
  exact (by positivity : (1/2 : ℝ)^n ≠ 0) eq

/-- Both interventions cost at most one. False is identity, true flips the tag. -/
def cost (u : Bool) : ℝ≥0∞ := if u then 1 else 0

def tag (u : Bool) : ℕ → ℕ := if u then Equiv.swap 0 1 else id

def transport (u : Bool) (x : History) : History :=
  ⟨fun n => (tag u (x.val n).1, (x.val n).2), fun n => by
    have h := x.property n
    exact congrArg (fun s : Stage => (tag u s.1, s.2)) h⟩

theorem identity_control (x : History) : transport false x = x := rfl

theorem finite_cost (u : Bool) : cost u < ⊤ := by cases u <;> simp [cost]

theorem fixed_reading (u : Bool) (x : History) : F (transport u x) = F x :=
  tendsto_nhds_unique (converges (transport u x)).choose_spec (converges x).choose_spec

/-- On the entire inverse limit the assignment satisfies E0, summable E1
and E2 at every cut. Swapping tags moves a history but preserves the limit. -/
theorem literal_counterexample :
    (0 : ℝ) ≠ 1 ∧
    Summable (fun n : ℕ => (1/2 : ℝ)^n) ∧ (∀ n : ℕ, 0 ≤ (1/2 : ℝ)^n) ∧
    (∀ x : History, ∀ n, dist (readAt n (x.val n)) (readAt (n+1) (x.val (n+1))) ≤ (1/2 : ℝ)^n) ∧
    (∀ x : History, Tendsto (fun n => readAt n (x.val n)) atTop (nhds (F x))) ∧
    (∀ n (g : Stage → ℝ), ¬ ∀ x : History, F x = g (x.val n)) ∧
    (∀ u, cost u < ⊤) ∧ (∀ x, transport false x = x) ∧
    (∃ u x, cost u < ⊤ ∧ 0 < dist x (transport u x)) ∧
    (⨆ u, damage id transport F u) = 0 := by
  refine ⟨e0, e1.1, e1.2, step, fun x => (converges x).choose_spec, e2,
    finite_cost, identity_control, ⟨true, idle, finite_cost true, dist_pos.mpr ?_⟩, ?_⟩
  · intro h
    have bad := congrArg (fun x : History => (x.val 0).1) h
    cases bad
  · simp [damage, fixed_reading]

end HiddenTag
end
end QICNLean.Paper2
