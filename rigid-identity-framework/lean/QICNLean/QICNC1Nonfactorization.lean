import QICNLean.QICNRotationSpectral
import Mathlib.Analysis.Calculus.FDeriv.Comp
import Mathlib.Analysis.Calculus.FDeriv.Prod
import Mathlib.Analysis.InnerProductSpace.PiL2
import Mathlib.Analysis.SpecialFunctions.Trigonometric.Basic

/-!
Copyright (c) 2026 QICN-FRAMEWORK. All rights reserved.

# Differential Obstruction to Local C1 Product Factorization

Mechanizes BaseCore Section 6 (section "Differential Obstruction to Independent Products"):
- `basecore:theorem:thm-c1-irreducible-nonfactorization`
- `basecore:proposition:prop-c1-jacobian-family-controls`

Design improvements over finite-dimensional-only statements:
- `common_jacobian_no_local_product` proves the differential obstruction on arbitrary real
  normed vector spaces `E, E₁, E₂` (with `Nontrivial E₁` and `Nontrivial E₂`), requiring
  only Fréchet differentiability at `x*` and `p = H⁻¹(x*)` and local chart conjugacy on
  a product of open sets `Ω₁ × Ω₂`, without assuming finite dimensionality or global `C¹`.
- `two_control_family_irreducible` uses explicit Lagrange-factor operator products
  `∏_{j ≠ k} (λ_k - λ_j)⁻¹ (A₀ - λ_j I)` to prove that every `A₀`-invariant subspace is
  spanned by coordinate basis vectors in every finite dimension `d ≥ 2`.
-/

namespace QICNLean.C1Nonfactorization

open Filter Topology ContinuousLinearMap Set

noncomputable section

section DifferentialObstruction

variable {U E E₁ E₂ : Type*}
  [NormedAddCommGroup E] [NormedSpace ℝ E]
  [NormedAddCommGroup E₁] [NormedSpace ℝ E₁]
  [NormedAddCommGroup E₂] [NormedSpace ℝ E₂]

/-- A family of continuous linear operators has no common nonzero proper real invariant
subspace. -/
def NoCommonProperInvariantSubspace (A : U → E →L[ℝ] E) : Prop :=
  ∀ W : Submodule ℝ E, (∀ u : U, ∀ x ∈ W, A u x ∈ W) → W = ⊥ ∨ W = ⊤

/-- `thm:c1-irreducible-nonfactorization` (general normed-space form):
If `(F_u)_{u ∈ U}` fix a common point `x*`, have Fréchet derivatives `A_u = DF_u(x*)` with
no common nonzero proper real invariant subspace, then there is no local chart `(H, Hinv)`
between a product of open sets `Ω₁ × Ω₂` (`Nontrivial E₁, E₂`) and an open set `V ∋ x*`
with derivatives at `p = Hinv x*` and `x*` conjugating every `F_u` to a product
`G₁ u × G₂ u` on `Ω₁ × Ω₂`. -/
theorem common_jacobian_no_local_product
    [Nontrivial E₁] [Nontrivial E₂]
    (F : U → E → E) (A : U → E →L[ℝ] E) (xStar : E)
    (hFix : ∀ u : U, F u xStar = xStar)
    (hFDeriv : ∀ u : U, HasFDerivAt (F u) (A u) xStar)
    (hIrred : NoCommonProperInvariantSubspace A)
    (Ω₁ : Set E₁) (Ω₂ : Set E₂) (V : Set E)
    (hΩ₁ : IsOpen Ω₁) (hΩ₂ : IsOpen Ω₂) (hV : IsOpen V)
    (H : E₁ × E₂ → E) (Hinv : E → E₁ × E₂) (p : E₁ × E₂)
    (S : E₁ × E₂ →L[ℝ] E) (Sinv : E →L[ℝ] E₁ × E₂)
    (hp₁ : p.1 ∈ Ω₁) (hp₂ : p.2 ∈ Ω₂) (hxV : xStar ∈ V)
    (hHp : H p = xStar) (hHinvx : Hinv xStar = p)
    (hLeftInv : ∀ q ∈ Ω₁ ×ˢ Ω₂, Hinv (H q) = q)
    (hRightInv : ∀ x ∈ V, H (Hinv x) = x)
    (hHDeriv : HasFDerivAt H S p)
    (hHinvDeriv : HasFDerivAt Hinv Sinv xStar)
    (G₁ : U → E₁ → E₁) (G₂ : U → E₂ → E₂)
    (hG_maps : ∀ u : U, ∀ q ∈ Ω₁ ×ˢ Ω₂, G₁ u q.1 ∈ Ω₁ ∧ G₂ u q.2 ∈ Ω₂)
    (hConj : ∀ u : U, ∀ q ∈ Ω₁ ×ˢ Ω₂, H (G₁ u q.1, G₂ u q.2) = F u (H q)) :
    False := by
  -- Step 1: Sinv ∘ S = id and S ∘ Sinv = id via chain rule on open neighborhoods
  have hΩ_nhds : Ω₁ ×ˢ Ω₂ ∈ 𝓝 p := (hΩ₁.prod hΩ₂).mem_nhds ⟨hp₁, hp₂⟩
  have hV_nhds : V ∈ 𝓝 xStar := hV.mem_nhds hxV
  have hCompLeft : HasFDerivAt (Hinv ∘ H) (Sinv.comp S) p := by
    have hHinv' : HasFDerivAt Hinv Sinv (H p) := by rwa [hHp]
    exact hHinv'.comp p hHDeriv
  have hIdLeft : HasFDerivAt (Hinv ∘ H) (ContinuousLinearMap.id ℝ (E₁ × E₂)) p :=
    (hasFDerivAt_id p).congr_of_eventuallyEq (Filter.mem_of_superset hΩ_nhds hLeftInv)
  have hSinvS : Sinv.comp S = ContinuousLinearMap.id ℝ (E₁ × E₂) :=
    hCompLeft.unique hIdLeft
  have hCompRight : HasFDerivAt (H ∘ Hinv) (S.comp Sinv) xStar := by
    have hH' : HasFDerivAt H S (Hinv xStar) := by rwa [hHinvx]
    exact hH'.comp xStar hHinvDeriv
  have hIdRight : HasFDerivAt (H ∘ Hinv) (ContinuousLinearMap.id ℝ E) xStar :=
    (hasFDerivAt_id xStar).congr_of_eventuallyEq (Filter.mem_of_superset hV_nhds hRightInv)
  have hSSinv : S.comp Sinv = ContinuousLinearMap.id ℝ E :=
    hCompRight.unique hIdRight
  have hSinvS_apply : ∀ q : E₁ × E₂, Sinv (S q) = q := fun q => by
    simpa using congrArg (fun L => L q) hSinvS
  have hSSinv_apply : ∀ x : E, S (Sinv x) = x := fun x => by
    simpa using congrArg (fun L => L x) hSSinv
  -- Step 2: Transport the first factor tangent space E₁ × {0} via S
  let inlMap : E₁ →L[ℝ] E₁ × E₂ := ContinuousLinearMap.inl ℝ E₁ E₂
  let sndMap : E₁ × E₂ →L[ℝ] E₂ := ContinuousLinearMap.snd ℝ E₁ E₂
  let W : Submodule ℝ E := Submodule.map (S.comp inlMap).toLinearMap ⊤
  have hW_ne_bot : W ≠ ⊥ := by
    obtain ⟨v, hv⟩ := exists_ne (0 : E₁)
    intro hbot
    have hmem : S (v, 0) ∈ W := ⟨v, trivial, rfl⟩
    rw [hbot, Submodule.mem_bot] at hmem
    have h0 := congrArg Sinv hmem
    rw [hSinvS_apply, map_zero] at h0
    exact hv (congrArg Prod.fst h0)
  have hW_ne_top : W ≠ ⊤ := by
    obtain ⟨w, hw⟩ := exists_ne (0 : E₂)
    intro htop
    have hmem : S (0, w) ∈ W := by rw [htop]; trivial
    rcases hmem with ⟨v, _, hv⟩
    have h0 := congrArg Sinv hv
    change Sinv (S (v, 0)) = Sinv (S (0, w)) at h0
    rw [hSinvS_apply, hSinvS_apply] at h0
    exact hw (congrArg Prod.snd h0).symm
  -- Step 3: Differentiate the slice t ↦ snd(Hinv(F_u(H(t, p.2)))) = G₂ u p.2 at p.1
  have hW_inv : ∀ u : U, ∀ x ∈ W, A u x ∈ W := by
    intro u x hx
    rcases hx with ⟨v, _, rfl⟩
    let slice : E₁ → E₁ × E₂ := fun t => (t, p.2)
    have hSliceDeriv : HasFDerivAt slice inlMap p.1 := by
      simpa [slice, inlMap, ContinuousLinearMap.inl] using
        (hasFDerivAt_id p.1).prodMk (hasFDerivAt_const p.2 p.1)
    have hHSlice : HasFDerivAt (H ∘ slice) (S.comp inlMap) p.1 := by
      have hH' : HasFDerivAt H S (slice p.1) := by simpa [slice] using hHDeriv
      exact hH'.comp p.1 hSliceDeriv
    have hFHSlice : HasFDerivAt (F u ∘ (H ∘ slice)) ((A u).comp (S.comp inlMap)) p.1 := by
      have hF' : HasFDerivAt (F u) (A u) ((H ∘ slice) p.1) := by
        simpa [slice, hHp] using hFDeriv u
      exact hF'.comp p.1 hHSlice
    have hConjSlice :
        HasFDerivAt (Hinv ∘ (F u ∘ (H ∘ slice)))
          (Sinv.comp ((A u).comp (S.comp inlMap))) p.1 := by
      have hHinv' : HasFDerivAt Hinv Sinv ((F u ∘ (H ∘ slice)) p.1) := by
        simpa [slice, hHp, hFix u] using hHinvDeriv
      exact hHinv'.comp p.1 hFHSlice
    have hSndSlice :
        HasFDerivAt (fun t : E₁ => (Hinv (F u (H (t, p.2)))).2)
          (sndMap.comp (Sinv.comp ((A u).comp (S.comp inlMap)))) p.1 :=
      (sndMap.hasFDerivAt).comp p.1 hConjSlice
    have hEvConst :
        (fun t : E₁ => (Hinv (F u (H (t, p.2)))).2) =ᶠ[𝓝 p.1] (fun _ : E₁ => G₂ u p.2) := by
      filter_upwards [hΩ₁.mem_nhds hp₁] with t ht
      have hmem : (t, p.2) ∈ Ω₁ ×ˢ Ω₂ := ⟨ht, hp₂⟩
      have hGmem : (G₁ u t, G₂ u p.2) ∈ Ω₁ ×ˢ Ω₂ := hG_maps u (t, p.2) hmem
      have hceq := hConj u (t, p.2) hmem
      have hinv := congrArg Hinv hceq
      rw [hLeftInv _ hGmem] at hinv
      exact (congrArg Prod.snd hinv).symm
    have hZeroDeriv :
        HasFDerivAt (fun t : E₁ => (Hinv (F u (H (t, p.2)))).2)
          (0 : E₁ →L[ℝ] E₂) p.1 :=
      (hasFDerivAt_const (G₂ u p.2) p.1).congr_of_eventuallyEq hEvConst
    have hDerZero : sndMap.comp (Sinv.comp ((A u).comp (S.comp inlMap))) = 0 :=
      hSndSlice.unique hZeroDeriv
    have hsnd0 : (Sinv (A u (S (v, 0)))).2 = 0 := by
      simpa [sndMap, inlMap] using congrArg (fun L => L v) hDerZero
    refine ⟨(Sinv (A u (S (v, 0)))).1, trivial, ?_⟩
    have hpair : ((Sinv (A u (S (v, 0)))).1, (0 : E₂)) = Sinv (A u (S (v, 0))) := by
      apply Prod.ext
      · rfl
      · exact hsnd0.symm
    change S ((Sinv (A u (S (v, 0)))).1, 0) = A u (S (v, 0))
    rw [hpair, hSSinv_apply]
  rcases hIrred W hW_inv with hbot | htop
  · exact hW_ne_bot hbot
  · exact hW_ne_top htop

/-- Explicit Euclidean `ℝ^d` specialization of `thm:c1-irreducible-nonfactorization`
for any positive-dimension split `d₁ > 0`, `d₂ > 0`. -/
theorem euclidean_common_jacobian_no_local_product
    {d d₁ d₂ : ℕ} [NeZero d₁] [NeZero d₂]
    (F : U → EuclideanSpace ℝ (Fin d) → EuclideanSpace ℝ (Fin d))
    (A : U → EuclideanSpace ℝ (Fin d) →L[ℝ] EuclideanSpace ℝ (Fin d))
    (xStar : EuclideanSpace ℝ (Fin d))
    (hFix : ∀ u : U, F u xStar = xStar)
    (hFDeriv : ∀ u : U, HasFDerivAt (F u) (A u) xStar)
    (hIrred : NoCommonProperInvariantSubspace A)
    (Ω₁ : Set (EuclideanSpace ℝ (Fin d₁))) (Ω₂ : Set (EuclideanSpace ℝ (Fin d₂)))
    (V : Set (EuclideanSpace ℝ (Fin d)))
    (hΩ₁ : IsOpen Ω₁) (hΩ₂ : IsOpen Ω₂) (hV : IsOpen V)
    (H : EuclideanSpace ℝ (Fin d₁) × EuclideanSpace ℝ (Fin d₂) → EuclideanSpace ℝ (Fin d))
    (Hinv : EuclideanSpace ℝ (Fin d) → EuclideanSpace ℝ (Fin d₁) × EuclideanSpace ℝ (Fin d₂))
    (p : EuclideanSpace ℝ (Fin d₁) × EuclideanSpace ℝ (Fin d₂))
    (S : EuclideanSpace ℝ (Fin d₁) × EuclideanSpace ℝ (Fin d₂) →L[ℝ] EuclideanSpace ℝ (Fin d))
    (Sinv : EuclideanSpace ℝ (Fin d) →L[ℝ] EuclideanSpace ℝ (Fin d₁) × EuclideanSpace ℝ (Fin d₂))
    (hp₁ : p.1 ∈ Ω₁) (hp₂ : p.2 ∈ Ω₂) (hxV : xStar ∈ V)
    (hHp : H p = xStar) (hHinvx : Hinv xStar = p)
    (hLeftInv : ∀ q ∈ Ω₁ ×ˢ Ω₂, Hinv (H q) = q)
    (hRightInv : ∀ x ∈ V, H (Hinv x) = x)
    (hHDeriv : HasFDerivAt H S p)
    (hHinvDeriv : HasFDerivAt Hinv Sinv xStar)
    (G₁ : U → EuclideanSpace ℝ (Fin d₁) → EuclideanSpace ℝ (Fin d₁))
    (G₂ : U → EuclideanSpace ℝ (Fin d₂) → EuclideanSpace ℝ (Fin d₂))
    (hG_maps : ∀ u : U, ∀ q ∈ Ω₁ ×ˢ Ω₂, G₁ u q.1 ∈ Ω₁ ∧ G₂ u q.2 ∈ Ω₂)
    (hConj : ∀ u : U, ∀ q ∈ Ω₁ ×ˢ Ω₂, H (G₁ u q.1, G₂ u q.2) = F u (H q)) :
    False := by
  haveI : Nontrivial (EuclideanSpace ℝ (Fin d₁)) := by
    refine ⟨⟨EuclideanSpace.single (0 : Fin d₁) 1, 0, ?_⟩⟩
    intro h
    have h0 := congrArg (fun v : EuclideanSpace ℝ (Fin d₁) => v 0) h
    simp at h0
  haveI : Nontrivial (EuclideanSpace ℝ (Fin d₂)) := by
    refine ⟨⟨EuclideanSpace.single (0 : Fin d₂) 1, 0, ?_⟩⟩
    intro h
    have h0 := congrArg (fun v : EuclideanSpace ℝ (Fin d₂) => v 0) h
    simp at h0
  exact common_jacobian_no_local_product F A xStar hFix hFDeriv hIrred
    Ω₁ Ω₂ V hΩ₁ hΩ₂ hV H Hinv p S Sinv hp₁ hp₂ hxV hHp hHinvx
    hLeftInv hRightInv hHDeriv hHinvDeriv G₁ G₂ hG_maps hConj

end DifferentialObstruction

section PlanarRotation

abbrev R2 := EuclideanSpace ℝ (Fin 2)

/-- Linear equivalence between `EuclideanSpace ℝ (Fin 2)` and `ℂ` as real vector spaces. -/
def r2ToComplexLinear : R2 ≃ₗ[ℝ] ℂ where
  toFun x := ⟨x 0, x 1⟩
  invFun z := (WithLp.equiv 2 (Fin 2 → ℝ)).symm ![z.re, z.im]
  map_add' x y := by apply Complex.ext <;> rfl
  map_smul' r x := by apply Complex.ext <;> simp
  left_inv x := by
    ext i
    fin_cases i <;> rfl
  right_inv z := by apply Complex.ext <;> rfl

/-- Explicit planar scaled rotation `ρ R(θ)` on `EuclideanSpace ℝ (Fin 2)`. -/
def planarRotScaleLinear (ρ θ : ℝ) : R2 →ₗ[ℝ] R2 where
  toFun x :=
    (WithLp.equiv 2 (Fin 2 → ℝ)).symm
      ![ρ * (Real.cos θ * x 0 - Real.sin θ * x 1),
        ρ * (Real.sin θ * x 0 + Real.cos θ * x 1)]
  map_add' x y := by
    ext i
    fin_cases i <;> simp <;> ring
  map_smul' r x := by
    ext i
    fin_cases i <;> simp <;> ring

def planarRotScale (ρ θ : ℝ) : R2 →L[ℝ] R2 :=
  (planarRotScaleLinear ρ θ).toContinuousLinearMap

theorem r2ToComplex_planarRotScale (ρ θ : ℝ) (x : R2) :
    r2ToComplexLinear (planarRotScale ρ θ x) =
      QICNLean.complexMulCLM ⟨ρ * Real.cos θ, ρ * Real.sin θ⟩ (r2ToComplexLinear x) := by
  apply Complex.ext
  · change ρ * (Real.cos θ * x 0 - Real.sin θ * x 1) =
      (ρ * Real.cos θ) * x 0 - (ρ * Real.sin θ) * x 1
    ring
  · change ρ * (Real.sin θ * x 0 + Real.cos θ * x 1) =
      (ρ * Real.cos θ) * x 1 + (ρ * Real.sin θ) * x 0
    ring

/-- Second clause of `thm:c1-irreducible-nonfactorization`:
for any `ρ > 0` and `sin θ ≠ 0`, the planar operator `ρ R(θ)` has no nonzero proper real
invariant subspace. -/
theorem planar_rotation_no_proper_invariant_subspace
    {ρ θ : ℝ} (hρ : 0 < ρ) (hsin : Real.sin θ ≠ 0) :
    NoCommonProperInvariantSubspace (fun _ : Unit => planarRotScale ρ θ) := by
  intro W hInv
  let c : ℂ := ⟨ρ * Real.cos θ, ρ * Real.sin θ⟩
  have hc : c.im ≠ 0 := mul_ne_zero hρ.ne' hsin
  let L : Submodule ℝ ℂ := Submodule.map r2ToComplexLinear.toLinearMap W
  have hL_inv : ∀ z ∈ L, QICNLean.complexMulCLM c z ∈ L := by
    intro z hz
    rcases hz with ⟨x, hxW, rfl⟩
    refine ⟨planarRotScale ρ θ x, hInv () x hxW, ?_⟩
    exact r2ToComplex_planarRotScale ρ θ x
  by_cases hbot : L = ⊥
  · left
    apply eq_bot_iff.mpr
    intro x hxW
    have hmem : r2ToComplexLinear x ∈ L := ⟨x, hxW, rfl⟩
    rw [hbot, Submodule.mem_bot] at hmem
    have hx0 : x = 0 := r2ToComplexLinear.injective (by simpa using hmem)
    simp [hx0]
  · by_cases htop : L = ⊤
    · right
      apply eq_top_iff.mpr
      intro x _
      have hmem : r2ToComplexLinear x ∈ L := by rw [htop]; trivial
      rcases hmem with ⟨y, hyW, hyx⟩
      have heq : y = x := r2ToComplexLinear.injective hyx
      rwa [← heq]
    · exfalso
      exact QICNLean.complex_mul_no_nontrivial_invariant_real_subspace c hc L hbot htop hL_inv

end PlanarRotation

section TwoControlFamily

abbrev Rd (d : ℕ) := EuclideanSpace ℝ (Fin d)

/-- Distinct diagonal eigenvalues `λ_i = (i + 1) / (2 d)` for `i : Fin d`. -/
def diagEigenvalue (d : ℕ) (i : Fin d) : ℝ :=
  ((i.val : ℝ) + 1) / (2 * (d : ℝ))

theorem diagEigenvalue_pos {d : ℕ} (hd : 0 < d) (i : Fin d) :
    0 < diagEigenvalue d i := by
  unfold diagEigenvalue
  positivity

theorem diagEigenvalue_le_half {d : ℕ} (hd : 0 < d) (i : Fin d) :
    diagEigenvalue d i ≤ 1 / 2 := by
  unfold diagEigenvalue
  have hd_pos : (0 : ℝ) < d := Nat.cast_pos.mpr hd
  have hi_le : (i.val : ℝ) + 1 ≤ (d : ℝ) := by
    exact_mod_cast Nat.succ_le_of_lt i.isLt
  rw [div_le_div_iff₀ (by positivity) (by norm_num)]
  linarith

theorem diagEigenvalue_injective {d : ℕ} (hd : 0 < d) :
    Function.Injective (diagEigenvalue d) := by
  intro i j hij
  unfold diagEigenvalue at hij
  have hden : (2 * (d : ℝ)) ≠ 0 := by
    have : (0 : ℝ) < d := Nat.cast_pos.mpr hd
    positivity
  have hnum : (i.val : ℝ) + 1 = (j.val : ℝ) + 1 := (div_left_inj' hden).mp hij
  have hval : (i.val : ℝ) = (j.val : ℝ) := by linarith
  exact Fin.ext (Nat.cast_injective hval)

/-- Diagonal contractive control `A₀ = diag(1, ..., d) / (2 d)` on `ℝ^d`. -/
def diagControlLinear (d : ℕ) : Rd d →ₗ[ℝ] Rd d where
  toFun x := (WithLp.equiv 2 (Fin d → ℝ)).symm (fun i => diagEigenvalue d i * x i)
  map_add' x y := by ext i; simp [mul_add]
  map_smul' r x := by ext i; simp [mul_left_comm]

def diagControl (d : ℕ) : Rd d →L[ℝ] Rd d :=
  (diagControlLinear d).toContinuousLinearMap

@[simp] theorem diagControl_apply (d : ℕ) (x : Rd d) (i : Fin d) :
    diagControl d x i = diagEigenvalue d i * x i := rfl

theorem diagControl_norm {d : ℕ} (hd : 0 < d) : ‖diagControl d‖ = 1 / 2 := by
  apply le_antisymm
  · apply ContinuousLinearMap.opNorm_le_bound _ (by norm_num)
    intro x
    have hsq : ‖diagControl d x‖ ^ 2 ≤ ((1 / 2 : ℝ) * ‖x‖) ^ 2 := by
      rw [mul_pow, EuclideanSpace.norm_sq_eq, EuclideanSpace.norm_sq_eq, Finset.mul_sum]
      refine Finset.sum_le_sum fun i _ => ?_
      rw [diagControl_apply, Real.norm_eq_abs, Real.norm_eq_abs, sq_abs, sq_abs, mul_pow]
      have hlam_pos : 0 ≤ diagEigenvalue d i := (diagEigenvalue_pos hd i).le
      have hlam_le : diagEigenvalue d i ≤ 1 / 2 := diagEigenvalue_le_half hd i
      have hlam_sq : diagEigenvalue d i ^ 2 ≤ (1 / 2 : ℝ) ^ 2 := by nlinarith
      exact mul_le_mul_of_nonneg_right hlam_sq (sq_nonneg _)
    nlinarith [norm_nonneg (diagControl d x), norm_nonneg x]
  · let lastIdx : Fin d := ⟨d - 1, Nat.sub_lt hd Nat.zero_lt_one⟩
    let e : Rd d := EuclideanSpace.single lastIdx 1
    have he_norm : ‖e‖ = 1 := by simp [e, PiLp.norm_single]
    have hlast_lam : diagEigenvalue d lastIdx = 1 / 2 := by
      unfold diagEigenvalue
      have hval : (lastIdx.val : ℝ) + 1 = (d : ℝ) := by
        have h1 : d - 1 + 1 = d := Nat.sub_add_cancel hd
        exact_mod_cast h1
      rw [hval]
      have hd_ne : (d : ℝ) ≠ 0 := Nat.cast_ne_zero.mpr hd.ne'
      field_simp [hd_ne]
    have hAe : diagControl d e = (1 / 2 : ℝ) • e := by
      ext i
      rw [diagControl_apply]
      by_cases hi : i = lastIdx
      · subst hi
        simp [e, hlast_lam]
      · simp [e, hi]
    have hle := (diagControl d).le_opNorm e
    rw [hAe, norm_smul, Real.norm_eq_abs, he_norm, mul_one] at hle
    norm_num at hle
    exact hle

/-- Cyclic permutation of coordinates `P e_j = e_{j+1}` (equivalently `(P x)_i = x_{i-1}`). -/
def cyclicShiftLinear (d : ℕ) [NeZero d] : Rd d →ₗ[ℝ] Rd d where
  toFun x := (WithLp.equiv 2 (Fin d → ℝ)).symm (fun i => x (i - 1))
  map_add' x y := by ext i; rfl
  map_smul' r x := by ext i; rfl

def cyclicShift (d : ℕ) [NeZero d] : Rd d →L[ℝ] Rd d :=
  (cyclicShiftLinear d).toContinuousLinearMap

def cyclicControl (d : ℕ) [NeZero d] : Rd d →L[ℝ] Rd d :=
  (1 / 2 : ℝ) • cyclicShift d

@[simp] theorem cyclicShift_apply (d : ℕ) [NeZero d] (x : Rd d) (i : Fin d) :
    cyclicShift d x i = x (i - 1) := rfl

@[simp] theorem cyclicControl_apply (d : ℕ) [NeZero d] (x : Rd d) (i : Fin d) :
    cyclicControl d x i = (1 / 2 : ℝ) * x (i - 1) := rfl

theorem cyclicShift_norm_eq (d : ℕ) [NeZero d] (x : Rd d) :
    ‖cyclicShift d x‖ = ‖x‖ := by
  have hsq : ‖cyclicShift d x‖ ^ 2 = ‖x‖ ^ 2 := by
    rw [EuclideanSpace.norm_sq_eq, EuclideanSpace.norm_sq_eq]
    refine Fintype.sum_equiv (Equiv.subRight (1 : Fin d)) _ _ fun i => ?_
    rfl
  nlinarith [norm_nonneg (cyclicShift d x), norm_nonneg x]

theorem cyclicControl_norm (d : ℕ) [NeZero d] : ‖cyclicControl d‖ = 1 / 2 := by
  apply le_antisymm
  · apply ContinuousLinearMap.opNorm_le_bound _ (by norm_num)
    intro x
    change ‖(1 / 2 : ℝ) • cyclicShift d x‖ ≤ (1 / 2 : ℝ) * ‖x‖
    rw [norm_smul, Real.norm_eq_abs, cyclicShift_norm_eq]
    norm_num
  · let e : Rd d := EuclideanSpace.single (0 : Fin d) 1
    have he_norm : ‖e‖ = 1 := by simp [e, PiLp.norm_single]
    have hle := (cyclicControl d).le_opNorm e
    change ‖(1 / 2 : ℝ) • cyclicShift d e‖ ≤ ‖cyclicControl d‖ * ‖e‖ at hle
    rw [norm_smul, Real.norm_eq_abs, cyclicShift_norm_eq, he_norm, mul_one] at hle
    norm_num at hle
    exact hle

theorem cyclicShift_single (d : ℕ) [NeZero d] (j : Fin d) :
    cyclicShift d (EuclideanSpace.single j (1 : ℝ)) = EuclideanSpace.single (j + 1) (1 : ℝ) := by
  ext i
  rw [cyclicShift_apply, PiLp.single_apply, PiLp.single_apply]
  have hiff : i - 1 = j ↔ i = j + 1 := sub_eq_iff_eq_add
  by_cases h : i = j + 1
  · simp [h]
  · simp [h, mt hiff.mp h]

/-- Applying a finite list of factors `(λ_k - λ_j)⁻¹ (A₀ - λ_j I)` preserves every
`A₀`-invariant subspace and multiplies coordinate `i` by `∏_{j ∈ s} (λ_k - λ_j)⁻¹ (λ_i - λ_j)`. -/
private def diagFactor (d : ℕ) (k j : Fin d) : Rd d →L[ℝ] Rd d :=
  (diagEigenvalue d k - diagEigenvalue d j)⁻¹ •
    (diagControl d - diagEigenvalue d j • ContinuousLinearMap.id ℝ (Rd d))

private theorem diagFactor_apply (d : ℕ) (k j : Fin d) (x : Rd d) (i : Fin d) :
    diagFactor d k j x i =
      (diagEigenvalue d k - diagEigenvalue d j)⁻¹ *
        (diagEigenvalue d i - diagEigenvalue d j) * x i := by
  change (diagEigenvalue d k - diagEigenvalue d j)⁻¹ *
      (diagEigenvalue d i * x i - diagEigenvalue d j * x i) = _
  ring

private theorem diagFactor_mem (d : ℕ) (k j : Fin d) (W : Submodule ℝ (Rd d))
    (hW : ∀ x ∈ W, diagControl d x ∈ W) {x : Rd d} (hx : x ∈ W) :
    diagFactor d k j x ∈ W := by
  unfold diagFactor
  exact W.smul_mem _ (W.sub_mem (hW x hx) (W.smul_mem _ hx))

/-- Explicit Lagrange coordinate projector as an iterated composition of `diagFactor`s. -/
private def applyFactorList (d : ℕ) (k : Fin d) : List (Fin d) → Rd d → Rd d
  | [], x => x
  | j :: js, x => diagFactor d k j (applyFactorList d k js x)

private theorem applyFactorList_mem (d : ℕ) (k : Fin d) (l : List (Fin d))
    (W : Submodule ℝ (Rd d)) (hW : ∀ x ∈ W, diagControl d x ∈ W)
    {x : Rd d} (hx : x ∈ W) :
    applyFactorList d k l x ∈ W := by
  induction l with
  | nil => exact hx
  | cons j js ih => exact diagFactor_mem d k j W hW ih

private theorem applyFactorList_apply_self {d : ℕ} (hd : 0 < d) (k : Fin d)
    (l : List (Fin d)) (hk : k ∉ l) (x : Rd d) :
    applyFactorList d k l x k = x k := by
  induction l with
  | nil => rfl
  | cons j js ih =>
    have hkj : k ≠ j := fun h => hk (by simp [h])
    have hkjs : k ∉ js := fun h => hk (by simp [h])
    have hne : diagEigenvalue d k - diagEigenvalue d j ≠ 0 :=
      sub_ne_zero.mpr (fun h => hkj (diagEigenvalue_injective hd h))
    change diagFactor d k j (applyFactorList d k js x) k = x k
    rw [diagFactor_apply, ih hkjs, inv_mul_cancel₀ hne, one_mul]

private theorem applyFactorList_apply_mem (d : ℕ) (k i : Fin d)
    (l : List (Fin d)) (hi : i ∈ l) (x : Rd d) :
    applyFactorList d k l x i = 0 := by
  induction l with
  | nil => cases hi
  | cons j js ih =>
    change diagFactor d k j (applyFactorList d k js x) i = 0
    rw [diagFactor_apply]
    rcases List.mem_cons.mp hi with rfl | hjs
    · simp
    · rw [ih hjs, mul_zero]

/-- Key structural lemma: every `A₀`-invariant subspace `W` contains `e_k` whenever
some `x ∈ W` has `x k ≠ 0`. -/
theorem basis_mem_of_diagControl_invariant {d : ℕ} (hd : 0 < d)
    (W : Submodule ℝ (Rd d)) (hW : ∀ x ∈ W, diagControl d x ∈ W)
    {x : Rd d} (hxW : x ∈ W) (k : Fin d) (hxk : x k ≠ 0) :
    EuclideanSpace.single k (1 : ℝ) ∈ W := by
  let l : List (Fin d) := (Finset.univ.erase k).toList
  have hk_not_mem : k ∉ l := by
    simp [l]
  let y : Rd d := applyFactorList d k l x
  have hyW : y ∈ W := applyFactorList_mem d k l W hW hxW
  have hy_eq : y = x k • EuclideanSpace.single k (1 : ℝ) := by
    ext i
    by_cases hi : i = k
    · subst hi
      simp [y, applyFactorList_apply_self hd i l hk_not_mem x]
    · have hi_mem : i ∈ l := by
        simp [l, hi]
      simp [y, applyFactorList_apply_mem d k i l hi_mem x, hi]
  have hscaled : (x k)⁻¹ • y ∈ W := W.smul_mem (x k)⁻¹ hyW
  rw [hy_eq, smul_smul, inv_mul_cancel₀ hxk, one_smul] at hscaled
  exact hscaled

/-- `prop:c1-jacobian-family-controls` (irreducibility in every dimension `d ≥ 2`):
The two-control family `(A₀, A₁)` on `ℝ^d` has no common nonzero proper real invariant
subspace. -/
theorem two_control_family_irreducible {d : ℕ} (hd : 2 ≤ d) :
    letI : NeZero d := ⟨by omega⟩
    NoCommonProperInvariantSubspace
      (fun b : Bool => if b then cyclicControl d else diagControl d) := by
  letI : NeZero d := ⟨by omega⟩
  have hd0 : 0 < d := by omega
  intro W hInv
  have hA0 : ∀ x ∈ W, diagControl d x ∈ W := fun x hx => hInv false x hx
  have hA1 : ∀ x ∈ W, cyclicControl d x ∈ W := fun x hx => hInv true x hx
  by_cases hbot : W = ⊥
  · left; exact hbot
  · right
    -- Pick a nonzero vector x ∈ W and a nonzero coordinate k
    have hex : ∃ x ∈ W, x ≠ 0 := by
      by_contra h
      apply hbot
      apply eq_bot_iff.mpr
      intro x hx
      by_contra hx0
      exact h ⟨x, hx, hx0⟩
    rcases hex with ⟨x, hxW, hx0⟩
    have hexk : ∃ k : Fin d, x k ≠ 0 := by
      by_contra h
      apply hx0
      ext k
      by_contra hxk
      exact h ⟨k, hxk⟩
    rcases hexk with ⟨k, hxk⟩
    have hk_mem : EuclideanSpace.single k (1 : ℝ) ∈ W :=
      basis_mem_of_diagControl_invariant hd0 W hA0 hxW k hxk
    -- Cyclic shift propagates e_k to every basis vector e_{k + n}
    have hshift_mem : ∀ n : ℕ, EuclideanSpace.single (k + Fin.ofNat d n) (1 : ℝ) ∈ W := by
      intro n
      induction n with
      | zero => simpa using hk_mem
      | succ m ih =>
        have hstep := hA1 _ ih
        have h2 := W.smul_mem (2 : ℝ) hstep
        have heq : (2 : ℝ) • cyclicControl d (EuclideanSpace.single (k + Fin.ofNat d m) (1 : ℝ)) =
            EuclideanSpace.single (k + Fin.ofNat d (m + 1)) (1 : ℝ) := by
          unfold cyclicControl
          rw [smul_apply, smul_smul]
          norm_num
          rw [cyclicShift_single, add_assoc]
          congr 2
          ext
          simp [Fin.val_add]
        rwa [heq] at h2
    have hall_basis : ∀ j : Fin d, EuclideanSpace.single j (1 : ℝ) ∈ W := by
      intro j
      let m : ℕ := (j - k).val
      have hm : Fin.ofNat d m = j - k := by
        ext
        simp [Fin.ofNat, m, Nat.mod_eq_of_lt (j - k).isLt]
      have h := hshift_mem m
      rw [hm, add_sub_cancel] at h
      exact h
    -- Every vector in ℝ^d is a finite linear combination of the standard basis
    apply eq_top_iff.mpr
    intro z _
    have hdecomp : z = ∑ j : Fin d, z j • EuclideanSpace.single j (1 : ℝ) := by
      ext i
      simp [Pi.single_apply]
    rw [hdecomp]
    exact W.sum_mem fun j _ => W.smul_mem (z j) (hall_basis j)

/-- Negative control 1 of `prop:c1-jacobian-family-controls`:
`A₀` alone preserves the coordinate line `span{e₀}`, which is nonzero and proper for `d ≥ 2`. -/
theorem diagControl_has_proper_invariant_line {d : ℕ} (hd : 2 ≤ d) :
    letI : NeZero d := ⟨by omega⟩
    let L : Submodule ℝ (Rd d) :=
      Submodule.span ℝ ({EuclideanSpace.single (0 : Fin d) (1 : ℝ)} : Set (Rd d))
    L ≠ ⊥ ∧ L ≠ ⊤ ∧ (∀ x ∈ L, diagControl d x ∈ L) := by
  letI : NeZero d := ⟨by omega⟩
  intro L
  have hne_bot : L ≠ ⊥ := by
    intro h
    have hmem : EuclideanSpace.single (0 : Fin d) (1 : ℝ) ∈ L :=
      Submodule.subset_span (Set.mem_singleton _)
    rw [h, Submodule.mem_bot] at hmem
    have h0 := congrArg (fun v : Rd d => v 0) hmem
    simp at h0
  have hne_top : L ≠ ⊤ := by
    intro h
    let e1 : Rd d := EuclideanSpace.single ⟨1, by omega⟩ (1 : ℝ)
    have hmem : e1 ∈ L := by rw [h]; trivial
    rw [Submodule.mem_span_singleton] at hmem
    rcases hmem with ⟨t, ht⟩
    have h1 := congrArg (fun v : Rd d => v ⟨1, by omega⟩) ht
    have h01 : (⟨1, by omega⟩ : Fin d) ≠ (0 : Fin d) := by
      intro heq
      have hv := congrArg Fin.val heq
      change (1 : ℕ) = 0 at hv
      omega
    simp [e1, h01] at h1
  have hinv : ∀ x ∈ L, diagControl d x ∈ L := by
    intro x hx
    rw [Submodule.mem_span_singleton] at hx ⊢
    rcases hx with ⟨t, rfl⟩
    refine ⟨t * diagEigenvalue d 0, ?_⟩
    ext i
    rw [map_smul]
    by_cases hi : i = 0
    · subst hi; simp [diagControl_apply]
    · simp [diagControl_apply, hi]
  exact ⟨hne_bot, hne_top, hinv⟩

/-- All-ones vector in `ℝ^d`. -/
def allOnes (d : ℕ) : Rd d := (WithLp.equiv 2 (Fin d → ℝ)).symm (fun _ => 1)

/-- Negative control 2 of `prop:c1-jacobian-family-controls`:
`A₁` alone preserves the all-ones line `span{1}`, which is nonzero and proper for `d ≥ 2`. -/
theorem cyclicControl_has_proper_invariant_line {d : ℕ} (hd : 2 ≤ d) :
    letI : NeZero d := ⟨by omega⟩
    let L : Submodule ℝ (Rd d) := Submodule.span ℝ ({allOnes d} : Set (Rd d))
    L ≠ ⊥ ∧ L ≠ ⊤ ∧ (∀ x ∈ L, cyclicControl d x ∈ L) := by
  letI : NeZero d := ⟨by omega⟩
  intro L
  have hne_bot : L ≠ ⊥ := by
    intro h
    have hmem : allOnes d ∈ L := Submodule.subset_span (Set.mem_singleton _)
    rw [h, Submodule.mem_bot] at hmem
    have h0 := congrArg (fun v : Rd d => v 0) hmem
    change (1 : ℝ) = 0 at h0
    norm_num at h0
  have hne_top : L ≠ ⊤ := by
    intro h
    have hmem : EuclideanSpace.single (0 : Fin d) (1 : ℝ) ∈ L := by rw [h]; trivial
    rw [Submodule.mem_span_singleton] at hmem
    rcases hmem with ⟨t, ht⟩
    have h0 := congrArg (fun v : Rd d => v 0) ht
    have h1 := congrArg (fun v : Rd d => v ⟨1, by omega⟩) ht
    have h01 : (⟨1, by omega⟩ : Fin d) ≠ (0 : Fin d) := by
      intro heq
      have hv := congrArg Fin.val heq
      change (1 : ℕ) = 0 at hv
      omega
    simp [allOnes, h01] at h0 h1
    linarith
  have hinv : ∀ x ∈ L, cyclicControl d x ∈ L := by
    intro x hx
    rw [Submodule.mem_span_singleton] at hx ⊢
    rcases hx with ⟨t, rfl⟩
    refine ⟨(1 / 2 : ℝ) * t, ?_⟩
    ext i
    rw [map_smul]
    simp only [PiLp.smul_apply, smul_eq_mul, cyclicControl_apply]
    change (1 / 2 * t) * 1 = t * (1 / 2 * 1)
    ring
  exact ⟨hne_bot, hne_top, hinv⟩

/-- Negative control 3 of `prop:c1-jacobian-family-controls`:
Removing the cyclic command `A₁`, the single-command system `A₀` admits an exact global
coordinate product factorization `H : (ℝ^1 × ℝ^{d-1}) ≃L[ℝ] ℝ^d` with zero error. -/
theorem diagControl_admits_exact_coordinate_product {d : ℕ} (hd : 2 ≤ d) :
    ∃ (H : (Rd 1 × Rd (d - 1)) ≃L[ℝ] Rd d)
      (G₁ : Rd 1 →L[ℝ] Rd 1) (G₂ : Rd (d - 1) →L[ℝ] Rd (d - 1)),
      ∀ q : Rd 1 × Rd (d - 1), H (G₁ q.1, G₂ q.2) = diagControl d (H q) := by
  let toFunLin : (Rd 1 × Rd (d - 1)) →ₗ[ℝ] Rd d :=
    { toFun := fun q =>
        (WithLp.equiv 2 (Fin d → ℝ)).symm fun i =>
          if h0 : i.val = 0 then q.1 ⟨0, by omega⟩ else q.2 ⟨i.val - 1, by omega⟩
      map_add' := fun q r => by
        ext i
        by_cases h0 : i.val = 0 <;> simp [h0]
      map_smul' := fun a q => by
        ext i
        by_cases h0 : i.val = 0 <;> simp [h0] }
  let invFunLin : Rd d →ₗ[ℝ] (Rd 1 × Rd (d - 1)) :=
    { toFun := fun x =>
        ((WithLp.equiv 2 (Fin 1 → ℝ)).symm fun _ => x ⟨0, by omega⟩,
         (WithLp.equiv 2 (Fin (d - 1) → ℝ)).symm fun j => x ⟨j.val + 1, by omega⟩)
      map_add' := fun x y => by
        apply Prod.ext <;> ext i <;> rfl
      map_smul' := fun a x => by
        apply Prod.ext <;> ext i <;> rfl }
  let linEquiv : (Rd 1 × Rd (d - 1)) ≃ₗ[ℝ] Rd d :=
    { toLinearMap := toFunLin
      invFun := invFunLin
      left_inv := fun q => by
        apply Prod.ext
        · ext i
          fin_cases i
          simp [invFunLin, toFunLin]
        · ext j
          simp [invFunLin, toFunLin]
      right_inv := fun x => by
        ext i
        by_cases h0 : i.val = 0
        · have hi : i = ⟨0, by omega⟩ := Fin.ext h0
          simp [invFunLin, toFunLin, hi]
        · have hi : (⟨i.val - 1 + 1, by omega⟩ : Fin d) = i := Fin.ext (by simp; omega)
          simp [invFunLin, toFunLin, h0, hi] }
  let H : (Rd 1 × Rd (d - 1)) ≃L[ℝ] Rd d :=
    { linEquiv with
      continuous_toFun := toFunLin.continuous_of_finiteDimensional
      continuous_invFun := invFunLin.continuous_of_finiteDimensional }
  let G₁ : Rd 1 →L[ℝ] Rd 1 :=
    diagEigenvalue d ⟨0, by omega⟩ • ContinuousLinearMap.id ℝ (Rd 1)
  let G₂Lin : Rd (d - 1) →ₗ[ℝ] Rd (d - 1) :=
    { toFun := fun y =>
        (WithLp.equiv 2 (Fin (d - 1) → ℝ)).symm fun j =>
          diagEigenvalue d ⟨j.val + 1, by omega⟩ * y j
      map_add' := fun x y => by ext j; simp [mul_add]
      map_smul' := fun a x => by ext j; simp [mul_left_comm] }
  let G₂ : Rd (d - 1) →L[ℝ] Rd (d - 1) := G₂Lin.toContinuousLinearMap
  refine ⟨H, G₁, G₂, ?_⟩
  intro q
  ext i
  by_cases h0 : i.val = 0
  · have hi : i = ⟨0, by omega⟩ := Fin.ext h0
    simp [H, linEquiv, toFunLin, G₁, hi]
  · have hi : (⟨i.val - 1 + 1, by omega⟩ : Fin d) = i := Fin.ext (by simp; omega)
    simp [H, linEquiv, toFunLin, G₂, G₂Lin, h0, hi]

end TwoControlFamily

end
end QICNLean.C1Nonfactorization
