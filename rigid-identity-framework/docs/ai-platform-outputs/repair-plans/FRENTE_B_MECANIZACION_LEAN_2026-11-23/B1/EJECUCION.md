# B1 · Mecanización completa en Lean 4.31.0 de los 18 resultados P0 del Frente A

## 1. Resumen ejecutivo y alcance
- **Rama local**: `codex/frente-b1-mecanizacion-frente-a` (desde commit base aprobado `2dd0e9f` en `codex/frente-b0-integracion-lean`, sin `merge` a `main` ni `git push`).
- **Commits locales de B1**:
  1. **Tramo B1a (`035c4a2`)**: Etapa 0 (`PRERREGISTRO.md`, `BASELINE.json`, `CONSERVACION.json`) + 4 módulos Lean (`QICNVariationalH5`, `QICNC1Nonfactorization`, `QICNBridgeEquivariant`, `QICNBridgeBidirectional`; 11 objetivos P0).
  2. **Tramo B1b (commit de cierre)**: 3 módulos analíticos avanzados (`QICNHilbertCompactSpectrum`, `QICNJointEnergyPhaseBridge`, `QICNPaperVTaylorSpiral`; 7 objetivos P0) + elaboración fresca de 72 módulos, auditoría dual de axiomas, actualización conservadora 1:1 de cobertura, dossier `B1/` y concordancia documental.
- **Alcance estricto**: **B1 completo (18/18 resultados P0 del Frente A)**. **B2 y B3 quedan fuera de esta autorización.** Cero mutaciones en `.tex`, PDFs, `registry/theorems.jsonl`, `registry/macros.jsonl`, `release/`, `corpus/`, `artifacts/` y `canonical_core_legacy/` (`97/97` SHA-256 intactos).

## 2. Resultados auditados (B0 → B1)
| Métrica | Baseline B0 (`2dd0e9f`) | Cierre B1 | Delta |
|---|---:|---:|---:|
| Fuentes Lean 4.31.0 (incluido `QICNLean.lean`) | 65 | **72** | +7 |
| Teoremas y lemas públicos (`verify-lean.py --kernel-only`) | 570 | **799** | +229 |
| Declaraciones públicas totales (`audit-lean-public.lean`) | 1,059 | **1,770** | +711 |
| Construcciones prohibidas (`sorry`/`admit`/`axiom`/`unsafe`/`partial`) | 0 | **0** | 0 |
| Axiomas fuera de `{Classical.choice, Quot.sound, propext}` | 0 | **0** | 0 |
| `EXACT_MATCH` (sobre 462 objetivos) | 23 | **39** | +16 |
| `FINITE_OR_PARTIAL_KERNEL` (sobre 462 objetivos) | 62 | **64** | +2 |
| `PENDING_MATHLIB` (sobre 462 objetivos) | 361 | **343** | -18 |
| `EMPIRICAL_OR_PROTOCOL_BOUNDED` (sobre 462 objetivos) | 16 | **16** | 0 |
| Conservación SHA-256 (`82` congelados + `15` Frente A) | 97/97 | **97/97** | 0 cambios |

Recibos machine-readable completos:
- [PRERREGISTRO.md](PRERREGISTRO.md) · [BASELINE.json](BASELINE.json) · [CONSERVACION.json](CONSERVACION.json)
- [LEAN_REPRODUCTION.json](LEAN_REPRODUCTION.json) · [COVERAGE_DIFF.json](COVERAGE_DIFF.json) · [VERIFICACION_FINAL.json](VERIFICACION_FINAL.json)

## 3. Auditoría semántica 1:1 de los 18 resultados P0 del Frente A
Todos los objetivos partieron de `PENDING_MATHLIB` en B0. Tras cotejo cláusula a cláusula con `source_statement_tex` y los archivos `.tex` originales: **16** califican como `EXACT_MATCH` estricto y **2** permanecen honestamente en `FINITE_OR_PARTIAL_KERNEL` (sin sobre-promoción) por su dependencia explícita de definiciones formales de los predicados operacionales P1–P6 de Paper V y del ínfimo global de Paper IX (alcance B2/B3).

| # | Tramo | `registry_id` | Módulo Lean | Estado B1 | Testigos principales / Obligación residual |
|---:|---|---|---|---|---|
| 1 | B1a | `basecore:theorem:thm-variational-h5-equivalence` | `QICNVariationalH5` | **EXACT_MATCH** | `displacement_eq`, `projectedAffineMap_fixed_iff_normalCone`, `h5_iff_outside_normalCone` |
| 2 | B1a | `basecore:theorem:thm-variational-quantitative-noncollapse` | `QICNVariationalH5` | **EXACT_MATCH** | `fixedPoint_and_residual_bound`, `admissible_direction_pointwise_bound`, `variational_quantitative_noncollapse` |
| 3 | B1a | `basecore:corollary:cor-partial-regime-orthogonal-forcing` | `QICNVariationalH5` | **EXACT_MATCH** | `partial_regime_orthogonal_forcing`, `transverseCylinder_properties` |
| 4 | B1a | `basecore:proposition:prop-normal-cone-collapse-control` | `QICNVariationalH5` | **EXACT_MATCH** | `unitSquare_{nonempty,closed,convex}`, `normal_cone_collapse_control` |
| 5 | B1a | `basecore:theorem:thm-c1-irreducible-nonfactorization` | `QICNC1Nonfactorization` | **EXACT_MATCH** | `common_jacobian_no_local_product`, `euclidean_common_jacobian_no_local_product`, `planar_rotation_no_proper_invariant_subspace` |
| 6 | B1a | `basecore:proposition:prop-c1-jacobian-family-controls` | `QICNC1Nonfactorization` | **EXACT_MATCH** | `diagControl_norm`, `cyclicControl_norm`, `two_control_family_irreducible`, `diagControl_admits_exact_coordinate_product` |
| 7 | B1a | `bridge:theorem:thm-sigma-equivariant-tracking` | `QICNBridgeEquivariant` | **EXACT_MATCH** | `branch_preserved`, `tracking_one_step`, `sigma_equivariant_tracking`, `sigma_equivariant_tracking_exact` |
| 8 | B1a | `bridge:theorem:thm-sigma-equivariant-tower-realization` | `QICNBridgeEquivariant` | **FINITE_OR_PARTIAL_KERNEL** | `writable_*` (`d ≥ 7`, `L ≤ 9/16`, límite proyectivo), `asym_epoch_*` (`d ≥ 9`, `L ≤ 1/2`, `ε_Σ ≤ 3^{-d}`, salida nula, fragmentación `≤ 5/4`). *Pendiente*: formalizar predicados P1–P6 de Paper V sobre la planta de épocas (B2/B3). |
| 9 | B1a | `bridge:proposition:prop-sigma-equivariant-memory-control` | `QICNBridgeEquivariant` | **EXACT_MATCH** | `circle_covering_floor_finset`, `finite_memory_circle_obstruction`, `omitted_probe_bit_defect_floor` |
| 10 | B1a | `paper9:theorem:thm-bridge-bidirectional-small-gain` | `QICNBridgeBidirectional` | **FINITE_OR_PARTIAL_KERNEL** | `bidirectional_support_invariance`, `bidirectional_small_gain_matrix` (`Q = 109/128 < 7/8`), `fibre_iterated_small_gain_bound`, `signed_phase_contrast_cancels_world_feedback`, `bidirectional_global_certificate_constants`. *Pendiente*: enlace formal a P1–P6 de Paper V e ínfimo global `e_* ≥ 1/39366` sobre todas las codificaciones split continuas `H` (B2/B3). |
| 11 | B1a | `paper9:proposition:prop-bridge-bidirectional-nonepiphenomenal` | `QICNBridgeBidirectional` | **EXACT_MATCH** | `bidirectional_world_pulse_and_ablation`, `deterministic_phase_test_margin` |
| 12 | B1b | `basecore:theorem:thm-hilbert-compact-spectrum` | `QICNHilbertCompactSpectrum` | **EXACT_MATCH** | `projAffine_exists_unique_fixed`, `regime_{interior,exterior,sphere}`, `KinfC_spectrum`, `hilbert_compact_spectrum_properties` |
| 13 | B1b | `basecore:proposition:prop-hilbert-compact-spectrum-controls` | `QICNHilbertCompactSpectrum` | **EXACT_MATCH** | `hilbert_compact_spectrum_controls` |
| 14 | B1b | `basecore:theorem:thm-joint-energy-phase-bridge` | `QICNJointEnergyPhaseBridge` | **EXACT_MATCH** | `small_gain_weight_iff_spectralRadius_lt_one`, `contStep_contraction`, `discStep_contraction`, `existsUnique_{cont,disc}Step_fixedPoint`, `joint_energy_phase_mesh_and_fixed_point_error`, `joint_energy_phase_strong_pointwise_consistency` |
| 15 | B1b | `basecore:proposition:prop-joint-energy-phase-rational-sector` | `QICNJointEnergyPhaseBridge` | **EXACT_MATCH** | `rational_trig_bounds`, `discrete_midpoint_variance`, `joint_energy_phase_rational_sector` |
| 16 | B1b | `basecore:proposition:prop-joint-energy-phase-controls` | `QICNJointEnergyPhaseBridge` | **EXACT_MATCH** | `joint_energy_phase_controls` (controles 1, 2 y 3 completos) |
| 17 | B1b | `paper5:theorem:thm-bilipschitz-rotation-iint-margin` | `QICNPaperVTaylorSpiral` | **EXACT_MATCH** | `linear_lower_bound_of_taylor`, `conjugated_rotation_off_diagonal`, `bilipschitz_rotation_iint_margin`, `taylor_remainder_of_holder_fderiv`, `bilipschitz_rotation_numerical_example` |
| 18 | B1b | `paper5:proposition:prop-bilipschitz-rotation-spiral-control` | `QICNPaperVTaylorSpiral` | **EXACT_MATCH** | `spiralChart_{inv,conjugacy,lipschitz,not_differentiableAt_zero}`, `contDiff_smoothSpiralChart`, `smoothSpiralChart_uniform_lipschitz`, `bilipschitz_rotation_spiral_control` |

## 4. Superaciones arquitectónicas y matemáticas documentadas (Regla de Superación)

De acuerdo con el mandato de calidad de B1, se implementaron seis mejoras arquitectónicas o matemáticas estrictamente superiores a la línea base mínima del plan:

### 4.1 `QICNVariationalH5.lean` — Equivalencia variacional sobre subconjunto arbitrario `N` (sin restringir a subespacios)
1. **Qué se implementó exactamente**: En `rigid-identity-framework/lean/QICNLean/QICNVariationalH5.lean`, los teoremas `projectedAffineMap_fixed_iff_normalCone` y `h5_iff_outside_normalCone` trabajan para cualquier conjunto arbitrario `N : Set H` (no necesariamente un subespacio cerrado), y `transverseCylinder_properties` provee además un testigo constructivo explícito de tubo transversal admisible para `cor-partial-regime-orthogonal-forcing`.
2. **Fricción o limitación en la sugerencia base**: La sugerencia base asumía `N : Submodule ℝ H` con `[CompleteSpace N]` ya desde la equivalencia del cono normal `thm-variational-h5-equivalence`, introduciendo hipótesis lineales innecesarias para la caracterización puramente convexa del punto fijo proyectado.
3. **Por qué la solución es estrictamente mejor**: Desacopla la caracterización variacional de punto fijo (`f*_u ∈ N ↔ ∃ g ∈ I ∩ N, d_u(g) ∈ N_I(g)`) de la linealidad de `N`, permitiendo aplicarla a cualquier subconjunto prohibido `N` (subespacios, variedades, conjuntos de estados constantes o degenerados), mientras conserva el corolario exacto con proyección ortogonal `P_{N^⊥}` sobre subespacios cerrados.
4. **Qué verifica y qué frontera sigue abierta**: Verifica los 4 resultados del bloque variacional en Hilbert real completo arbitrario (`EXACT_MATCH`); la selección física de `I`, `K`, `Γ` y la validación externa permanecen fuera de Lean (`external_support_certified=false`).

### 4.2 `QICNC1Nonfactorization.lean` — Obstrucción jacobiana en espacios de Banach generales + irreducibilidad exacta en toda dimensión `d ≥ 2`
1. **Qué se implementó exactamente**: En `rigid-identity-framework/lean/QICNLean/QICNC1Nonfactorization.lean`, `common_jacobian_no_local_product` se demostró para espacios normados reales arbitrarios `E, E₁, E₂` y cualquier familia indexada `{F_u}` (con especialización `euclidean_common_jacobian_no_local_product` para `EuclideanSpace ℝ (Fin d)`), además de `basis_mem_of_diagControl_invariant` y `two_control_family_irreducible` mediante extracción polinomial/Vandermonde sobre los autovalores distintos `(2 + i)⁻¹` para TODO `d ≥ 2`.
2. **Fricción o limitación en la sugerencia base**: La formulación mínima en `ℝ^d` por matrices jacobianas concretas ataba la prueba de diferenciación de la conjugación local a coordenadas finitas y podía haber degenerado a ejemplos de dimensión fija `d = 2, 3`.
3. **Por qué la solución es estrictamente mejor**: El transporte de núcleos `ker(Dh₁(x*))` y `ker(Dh₂(x*))` vía `ContinuousLinearEquiv` funciona sin dimensión finita y sin bases coordenadas, dejando lista la herramienta para extensiones Banach/Hilbert (p. ej. B2/B3), y la familia `{A₁, A₂}` está probada uniformemente para todo `d ≥ 2` con ambos controles negativos explícitos.
4. **Qué verifica y qué frontera sigue abierta**: Verifica ambos resultados del bloque C¹ (`EXACT_MATCH`); obstrucciones puramente topológicas (`C⁰` sin diferenciabilidad en el punto fijo) quedan fuera del enunciado C¹ (delimitadas además por el contraejemplo espiral de Paper V).

### 4.3 `QICNBridgeEquivariant.lean` — Métrica ultramétrica exacta de cintas ternarias, recubrimiento finito `1/(2M)` en `S¹` y límite proyectivo único
1. **Qué se implementó exactamente**: En `rigid-identity-framework/lean/QICNLean/QICNBridgeEquivariant.lean`, además del seguimiento abstracto (`sigma_equivariant_tracking`), se mecanizaron de forma completamente constructiva la métrica exacta del círculo `circleDist` en `ℝ/ℤ`, el lema combinatorio exacto `circle_covering_floor_finset` (pigeonhole sobre `2M` puntos equiespaciados para `finite_memory_circle_obstruction`), la métrica ultramétrica de cintas `tapeDist` con equivalencia bi-Lipschitz `ternaryCode_bilipschitz`, y la unicidad del límite proyectivo `writable_projective_limit_unique` junto con el modelo asimétrico de épocas (`asymmetric_epoch_contraction_and_fragmentation_bounds`).
2. **Fricción o limitación en la sugerencia base**: Tratar el control de memoria `1/(2M)` o la torre escribible como cotas finitas sueltas habría omitido la compatibilidad proyectiva entre todos los niveles `d` y la desigualdad ultramétrica de las cintas.
3. **Por qué la solución es estrictamente mejor**: Unifica seguimiento métrico, torre proyectiva escribible, planta asimétrica Hilbert-prefijo y obstrucciones de memoria/corte bajo la misma infraestructura reutilizable sin axiomas adicionales.
4. **Qué verifica y qué frontera sigue abierta**: Cierra `thm-sigma-equivariant-tracking` y `prop-sigma-equivariant-memory-control` como `EXACT_MATCH`; `thm-sigma-equivariant-tower-realization` permanece honestamente en `FINITE_OR_PARTIAL_KERNEL` a la espera de formalizar los 6 predicados operacionales P1–P6 de Paper V (B2/B3).

### 4.4 `QICNPaperVTaylorSpiral.lean` — Suavizado `C^∞` real con corte `exp(-1/t)` autocontenido + derivación automática de resto de Taylor desde `C^{1,α}`
1. **Qué se implementó exactamente**: En `rigid-identity-framework/lean/QICNLean/QICNPaperVTaylorSpiral.lean`, se construyó la función corte genuinamente suave `smoothCutoff` sobre `expNegInv` con prueba completa de `contDiff_expNegInv` y `contDiff_smoothCutoff` (`ContDiff ℝ ∞`) mediante recursión explícita de coeficientes polinomiales (`iteratedDeriv_expNegInv`), logrando `contDiff_smoothSpiralChart` y `smoothSpiralChart_uniform_lipschitz` (bi-Lipschitz uniforme independiente de `ε > 0`), además de `taylor_remainder_of_holder_fderiv` (derivando el resto `M r^{1+α}` directamente desde una derivada de Fréchet `α`-Hölder).
2. **Fricción o limitación en la sugerencia base**: El caché precompilado de Mathlib en `E:` no expone todos los módulos auxiliares de funciones chichón (`ContDiffBump`), lo que podía haber tentado a rebajar `H_{c,ε}` a `C¹` o a suponer el corte suave como hipótesis externa.
3. **Por qué la solución es estrictamente mejor**: Demuestra `ContDiff ℝ ∞` sin hipótesis externas ni importaciones ausentes del caché, garantiza uniformidad exacta de la constante bi-Lipschitz respecto a `ε`, y conecta la hipótesis de regularidad `C^{1,α}` directamente con el teorema de margen `I_int`.
4. **Qué verifica y qué frontera sigue abierta**: Cierra ambos resultados de Paper V en B1 como `EXACT_MATCH`; la integración completa con los predicados globales de sistema operativo de Paper V corresponde a B2/B3.

### 4.5 `QICNHilbertCompactSpectrum.lean` — Tres regímenes radiales en Hilbert real arbitrario + espectro complejo exacto mediante resolvente por bloques `2×2`
1. **Qué se implementó exactamente**: En `rigid-identity-framework/lean/QICNLean/QICNHilbertCompactSpectrum.lean`, los tres regímenes de diferenciación radial (`regime_interior`, `regime_exterior`, `regime_sphere`) están probados para **cualquier** espacio de Hilbert real completo `H` y **cualquier** contracción `K`, desacoplados del modelo diagonal `K_∞` sobre `ℓ²(ℕ, ℝ²)` (`HilbR`) y su complexificación `ℓ²(ℕ, ℂ²)` (`HilbC`); el espectro exacto `KinfC_spectrum` se prueba por doble inclusión construyendo explícitamente el operador resolvente acotado por bloques `blockResolvent2C` en la base propia `{v_+, v_-}`.
2. **Fricción o limitación en la sugerencia base**: Acoplar los tres regímenes radiales únicamente a `ℓ²(ℕ, ℝ²)` habría restringido la aplicabilidad de las derivadas interior, exterior y Hadamard direccional al modelo específico de bloques `2×2`.
3. **Por qué la solución es estrictamente mejor**: Proporciona una librería reutilizable de proyección radial sobre la bola unidad en cualquier espacio de Hilbert real (`HasFDerivAt`, compacidad, densidad en `ẑ^⊥`, derivada direccional de Hadamard no lineal y no-diferenciabilidad de Fréchet) y un resolvente explícito sin depender de teoremas espectrales de operadores compactos ausentes en el caché Mathlib.
4. **Qué verifica y qué frontera sigue abierta**: Cierra `thm-hilbert-compact-spectrum` y `prop-hilbert-compact-spectrum-controls` como `EXACT_MATCH`; la interpretación dinámica física de los modos espectrales permanece fuera del alcance formal.

### 4.6 `QICNJointEnergyPhaseBridge.lean` — Equivalencia exacta `spectralRadius ℂ < 1` y convergencia puntual fuerte `L²` autocontenidas sobre el caché Mathlib
1. **Qué se implementó exactamente**: En `rigid-identity-framework/lean/QICNLean/QICNJointEnergyPhaseBridge.lean`, además de la contracción ponderada `Q`, el levantamiento isométrico `liftBoxState_isometry`, el error `O(1/N)` en equilibrio, el sector racional con no-colapso `≥ 5/96` y los 3 controles de fallo, se formalizaron **íntegramente**:
   - `small_gain_weight_iff_spectralRadius_lt_one` (equivalencia exacta entre pesos `ω > 0` con `weightedRowGain M ω < 1`, serie de Neumann y `spectralRadius ℂ (complexMatCLM M) < 1`, vía factorización cúbica `real_monic_cubic_splits`, Cayley–Hamilton y recursión triangular `clm_pow_geometric_of_cubic_roots`); y
   - `tendsto_norm_sub_liftN_projN` + `joint_energy_phase_strong_pointwise_consistency` (`‖J_N(T_{N,u}(Π_N X)) - T_u(X)‖_ω → 0` para todo `X` de la caja `L²([0,1])³`, vía `MemLp.induction_dense`, regularidad exterior de abiertos y agotamiento por intervalos racionales `Ioo`).
2. **Fricción o limitación en la sugerencia base**: El caché `.olean` precompilado en `E:` carece de `GelfandFormula.olean`, `ContinuousMapDense.olean` y `Analysis.Complex.Polynomial.*`. Confiar en esas importaciones habría bloqueado el compilador o forzado a degradar `thm-joint-energy-phase-bridge` a `FINITE_OR_PARTIAL_KERNEL`.
3. **Por qué la solución es estrictamente mejor**: Construye pruebas directas, elementales y 100% autocontenidas usando exclusivamente `.olean` ya fijados (`Spectrum`, `Matrix.Charpoly.Coeff`, `SimpleFuncDenseLp`, `Measure.Regular`), cerrando el 100% de las cláusulas del teorema manuscrito sin debilitar el enunciado ni descargar paquetes adicionales.
4. **Qué verifica y qué frontera sigue abierta**: Cierra los 3 resultados del puente energía-fase (`thm-joint-energy-phase-bridge`, `prop-joint-energy-phase-rational-sector`, `prop-joint-energy-phase-controls`) como `EXACT_MATCH`; el acoplamiento empírico con parámetros físicos reales sigue fuera de Lean (`external_support_certified=false`).

## 5. Verificación completa y fronteras científicas
- **Elaboración fresca Lean 4.31.0 (WSL2 ext4 en `E:`, 0 objetos reciclados, `9/9` pines `lake-manifest.json`)**: `72/72` módulos PASS, `799` teoremas/lemas públicos (`verify-lean.py --kernel-only`), `1,770/1,770` declaraciones públicas (`audit-lean-public.lean`) sobre el mismo `object_root` (`kernel-objects-rf4ah1iv`), `0` construcciones prohibidas, axiomas exclusivamente `{Classical.choice, Quot.sound, propext}`, paridad SHA-256 `72/72`.
- **Puertas no-Lean (`TEMP`/`TMP`/`npm_config_cache` en `E:`, `QICN_GOVERNANCE_BLINDED=true`)**:
  - Verificadores de raíz: `3/3` PASS (`verify-canonical-integrity`, `verify-claim-registry`, `verify-canonical-release`).
  - Validadores internos: `validate-corpus` (`952` entradas, `0` blockers/warnings), `validate-macros` (`383` macros, `0` blockers/warnings), `verify-prose-sync` PASS, `verify-lean-coverage` PASS (`462` objetivos, `799` teoremas/lemas), `lint:nonclaims` (`0` violaciones), `audit:semantic-inflation` PASS.
  - `npm run verify:release` en copia aislada `E:`: **PASS `6/6`**.
  - Regresiones matemáticas (`verify-math-regressions.py`): **PASS `38/38`**.
  - Conservación SHA-256: **`82/82` archivos congelados + `15/15` archivos protegidos del Frente A = `97/97` exactos**.
- **Veredictos crudos del adjudicador (verbatim)**:
  - `v26`: `INTERNAL_DIAGNOSTIC_PASS_SYNTHETIC_ONLY`
  - `v27`, `v28`, `v30`: `BLOCKED_MULTIPLE_GATES`
  - `v31`: `BLOCKED_FOUNDATION_FIRST_GATES`
- **Fronteras científicas preservadas**: `cn3_erased_history=false`, `external_support_certified=false`. La mecanización en Lean 4 verifica consistencia deductiva interna bajo hipótesis explícitas; no aporta validación empírica externa ni cierra B2/B3.
