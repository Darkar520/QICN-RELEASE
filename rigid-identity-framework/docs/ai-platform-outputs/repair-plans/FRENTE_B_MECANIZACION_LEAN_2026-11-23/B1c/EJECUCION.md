# Frente B · Mini-oleada B1c — Cierre exacto en Lean 4.31.0 de los 2 últimos objetivos P0 del Frente A (`16/18 → 18/18` `EXACT_MATCH`)

- **Rama local**: `codex/frente-b1c-cierre-exacto-p0` (creada desde `529b0c6`, `codex/frente-d-refuerzo-cientifico`; `main` intacta en `e3ee6bf`; sin `merge` ni `git push`).
- **Fecha de cierre técnico local**: 2026-11-27.
- **Alcance estricto**: promover exclusivamente los **2 últimos resultados P0 del Frente A** que habían quedado en `FINITE_OR_PARTIAL_KERNEL` tras B1 a `EXACT_MATCH` genuino 1:1 en Lean 4.31.0 / Mathlib:
  1. `bridge:theorem:thm-sigma-equivariant-tower-realization` (`paper_bridge_operational_subjecthood/main.tex`, líneas 345–428)
  2. `paper9:theorem:thm-bridge-bidirectional-small-gain` (`paper9_phenomenal_bridge_organization/main.tex`, líneas 2180–2335)
- **Fuera de alcance**: B2/B3 general (`343` objetivos `PENDING_MATHLIB` intactos), edición de manuscritos `.tex`/PDF, `release/`, `corpus/`, `artifacts/`, `canonical_core_legacy/`, `registry/*`, Frente D o módulos Lean previos (`71/71` módulos previos bajo `lean/QICNLean/` intactos).
- **Frontera científica**: `external_support_certified = false`; `cn3_erased_history = false`; déficit histórico `H4 = -0.45`; `16` objetivos `EMPIRICAL_OR_PROTOCOL_BOUNDED` preservados intactos.

---

## 1. Totales auditados (`B1 → B1c`)

| Métrica | B1 (`ea50e33` / base `529b0c6`) | B1c (`codex/frente-b1c-cierre-exacto-p0`) | Delta |
| --- | ---: | ---: | ---: |
| Fuentes Lean 4.31.0 (incluido `QICNLean.lean`) | 72 | **75** | +3 |
| Teoremas y lemas públicos (`verify-lean.py --kernel-only`) | 799 | **925** | +126 |
| Declaraciones públicas totales (`scripts/audit-lean-public.lean`) | 1,770 | **2,406** | +636 |
| Construcciones prohibidas (`sorry`/`admit`/`axiom`/`unsafe`/`partial`/`native_decide`) | 0 | **0** | 0 |
| Axiomas auditados (ambas auditorías sobre el mismo `object_root` fresco) | `{Classical.choice, Quot.sound, propext}` | **`{Classical.choice, Quot.sound, propext}`** | 0 no estándar |
| Cobertura `EXACT_MATCH` (sobre 462 objetivos) | 39 | **41** | +2 |
| Cobertura `FINITE_OR_PARTIAL_KERNEL` | 64 | **62** | -2 |
| Cobertura `PENDING_MATHLIB` | 343 | **343** | 0 |
| Cobertura `EMPIRICAL_OR_PROTOCOL_BOUNDED` | 16 | **16** | 0 |
| Cobertura P0 del Frente A | `16/18 EXACT_MATCH` | **`18/18 EXACT_MATCH`** | +2 |
| Paridad SHA-256 fuentes Lean (copia de verificación vs repo) | `72/72` | **`75/75`** | 0 desvíos |

---

## 2. Arquitectura formal implementada (3 módulos nuevos, 0 módulos previos modificados)

| Bloque / Módulo Lean | Líneas | Teoremas / lemas públicos | Objetivo cubierto y alcance formal |
| --- | ---: | ---: | --- |
| **M1** · `QICNLean/QICNPaperVPredicates.lean` | 598 | 16 | Infraestructura canónica y reutilizable de los **6 predicados operacionales de Paper V** (`P1`–`P6`, `C_op`): `AdmissibleSystem`, `iterTraj`, `readoutHistory`, `SatisfiesIper` (P1), `ProjectiveStageTower` + `SatisfiesIri` (P2) + lema de distancia de Hausdorff `hausdorffDist_eq_of_uniform_gap`, `SplitProductComparator` + `splitErrorSet` + `splitErrorInf` (`sInf`) + `SatisfiesIint` (P3) + `contradiction_of_both_factors_determine`, `SatisfiesIcont` (P4), `SatisfiesIdiff` (P5) + `not_eventually_in_nullNbhd_of_one_step_exit`, `SatisfiesIleg` (P6, L1–L6) + `OpIndist` + `opIndist_equivalence`, `SatisfiesCop` y `cop_necessity_all_six`. |
| **M2** · `QICNLean/QICNBridgeTowerSixPredicates.lean` | 2,558 | 80 | Cierre 1:1 de `bridge:theorem:thm-sigma-equivariant-tower-realization` (`sigma_equivariant_tower_realization_complete`): instancia concreta del espacio de Hilbert infinito-dimensional `Hilb2 = ℓ²(ℕ) ⊕ ℓ²(ℕ)`, caja compacta `hilbBox` (`isCompact_hilbBox`), funcional lineal continuo `ellFun` con norma exacta `‖ellFun‖ = √(3/2) < 2`, operador dependiente de índice `asymHilbOp (b 8)` (`17/64` vs `15/64`), inmersión de perfil 5D con separación de colapso `> 1/16`, equivariancia exacta (`ε_eq = 0`, `ε_Σ ≤ 3^{-d}`) y contracción por fibra `L ≤ 1/2` para `d ≥ 9`, atractor sham explícito `asymShamFixed`, prueba universal (`∀`) de `1/384 ≤ e_* ≤ 3/128` (`δ_int = 1/512`), verificación completa de `P1`–`P6` (`C_op`) y enlace conjunto con la torre escribible (`d ≥ 7`). |
| **M3** · `QICNLean/QICNBridgeBidirectionalComplete.lean` | 2,913 | 30 | Cierre 1:1 de `paper9:theorem:thm-bridge-bidirectional-small-gain` (`bridge_bidirectional_small_gain_complete`): instancia concreta de las ecuaciones cuárticas bidireccionales de puertos (`L_0 = (I+J)/2`, `Q, R ∈ {I, Q_+}`, `α = 1/8, β = h = 1/4, χ = κ = η = 1/8, ζ = 1/128`) sobre `A_bi = A × [-1, 1]^4` y `X_bi = X × [-2, 2]^4`; prueba directa desde las ecuaciones estructurales de invarianza del soporte (`497/512 < 1`, `3/4 < 1`, `|z_2^self'| < 1/4`) y totalidad ambiente (`115/64 < 2`), cota Lipschitz de puertos `≤ 105/128` bajo perturbaciones de entrada, matriz acoplada `M_bi = [[1/2, 4 ε_fb], [2 η_θ, 105/128]]` (`Q = 109/128 < 7/8`) y cota iterada concreta `D_n ≤ Q^n D_0 + ∑ Q^{n-1-j} δ_j`, ínfimo universal `e_* ≥ 1/39366` (con `e_* ≤ 1/2`, `δ_int = 1/78732 < e_*`) sobre los 7 canales **con ambas ganancias activas** (`0 ≤ ε_fb ≤ 1/128`, `0 ≤ η_θ ≤ 1/64`: Caso 1 cancelación de retorno por contraste signado `D_{0,±1,0}`; Caso 2 lavado en 6 pasos con deriva `η_θ` acotada `≤ 1/160`), y verificación completa de `P1`–`P6` (`C_op`) en `A_bi` con salto de régimen `≤ 2/3 < 3/4` y convergencia exponencial al atractor sham con ganancias activas. |

---

## 3. Regla de Superación Documentada (4 puntos por mejora arquitectónica/matemática)

### Mejora 1 (M1) — Predicados operacionales de Paper V (`P1`–`P6`) completamente genéricos, sin tautologías y con `sInf` constructivo
1. **Qué se mejoró respecto a la línea base**: En lugar de instanciar predicados ad-hoc específicos a un solo sistema, `QICNPaperVPredicates.lean` define `AdmissibleSystem`, `ProjectiveStageTower`, `SplitProductComparator` y los seis predicados (`P1`–`P6`, `C_op`) de forma paramétrica sobre espacios métricos y familias indexadas arbitrarias de canales, junto con teoremas estructurales reutilizables (`hausdorffDist_eq_of_uniform_gap`, `SatisfiesIint.deltaInt_lt_eStar`, `SplitProductComparator.contradiction_of_both_factors_determine`, `not_eventually_in_nullNbhd_of_one_step_exit`, `opIndist_equivalence` y `cop_necessity_all_six`).
2. **Por qué es superior**: Evita duplicación de código entre Bridge (M2), Paper IX (M3) y futuros módulos B2/B3 de Paper V; garantiza no-vacuidad real del sector de comparadores (`splitErrorSet.Nonempty`) para que `sInf` en `ℝ` no degenere a `0`; y demuestra explícitamente las propiedades estructurales (`prop:qop-welldefined`, necesidad de los 6 predicados, contradicción de esquina) como teoremas verificados por el kernel.
3. **Invariantes preservados**: Ningún archivo previo fue modificado; la interfaz respeta al pie de la letra `def:iper`, `def:iri`, `def:iint`, `def:icont`, `def:idiff`, `def:ileg` y `def:cop` de Paper V sin asumir ninguna conclusión como axioma.
4. **Riesgo residual o límite**: `QICNPaperVPredicates.lean` formaliza la arquitectura matemática de los 6 predicados; no promueve automáticamente teoremas adicionales de Paper V fuera del alcance estricto de los 2 objetivos P0 de B1c.

### Mejora 2 (M2) — Planta asimétrica de Hilbert con norma verdadera `‖ℓ‖ = √(3/2) < 2`, operador `T_b` dependiente de índice y entrada exógena `v ∈ Q` arbitraria
1. **Qué se mejoró respecto a la línea base**: El registro abstracto `QICNBridgeEquivariant.AsymPlant` introducido en B1 (conservado congelado e intacto) imponía `‖ℓ‖ ≤ 1`, operador `A` fijo y término `v` fijo. En el manuscrito de Paper V/Bridge, el funcional real es `ℓ(z) = (3/2) ∑_{j≥1} 2^{-j}(z_j^L + z_j^R) = (3/2)⟨w, z⟩`, cuya norma operatoria exacta es `‖ℓ‖ = √(3/2) ≈ 1.2247 > 1` (con `|ℓ(z)| ≤ 1` sobre la caja `Q`), el operador `T_b` intercambia tasas `17/64` y `15/64` según el bit de índice `b_8`, y el forzamiento exógeno `v ∈ Q` varía con el comando. `QICNBridgeTowerSixPredicates.lean` construye esta planta exacta sobre `Hilb2 = ℓ²(ℕ) ⊕ ℓ²(ℕ)` (probando `‖ellFun‖ = √(3/2) < 2`, `|ellFun z| ≤ 1` en `Q`, compacidad de `Q` vía `cubeToHilb`, y contracción por fibra `L ≤ 1/2` usando `λ‖ℓ‖/4 = √(3/2)/128 < 1/64 < 1/2`) sin alterar el archivo congelado de B1. Además, utiliza `structure ClassBit` con métrica discreta propia para evitar cualquier diamante de instancias topológicas sobre `Bool`.
2. **Por qué es superior**: Elimina cualquier discrepancia entre la norma del funcional en el manuscrito (`√(3/2)`) y la mecanización en Lean, cubre la dependencia real del operador `T_b` en el índice y el forzamiento `v ∈ Q` completo, y demuestra la compacidad de `Q` y la convergencia del atractor sham directamente en la topología de norma `ℓ²`.
3. **Invariantes preservados**: Conservación SHA-256 `100%` de `QICNBridgeEquivariant.lean` y todos los demás `70` módulos previos; los 6 predicados `P1`–`P6` se demuestran exactamente sobre la misma planta que realiza la torre equivariante (`d ≥ 9`).
4. **Riesgo residual o límite**: Las cotas numéricas (`1/384 ≤ e_* ≤ 3/128`, `δ_int = 1/512`, salto `≤ 5/4`) están certificadas para el sector declarado de Paper V/Bridge; no implican validación empírica externa (`external_support_certified = false`).

### Mejora 3 (M3) — Derivación directa desde las ecuaciones cuárticas de puertos con cota lineal más afilada (`1/2 < 5/8`) y cota Lipschitz `89/128 ≤ 105/128` + prueba universal con ambas ganancias activas
1. **Qué se mejoró respecto a la línea base**: En lugar de asumir las cotas de `prop:bridge-prefix-coupling-safety` como hipótesis, `QICNBridgeBidirectionalComplete.lean` define explícitamente las ecuaciones polinomiales cuárticas (`L_0 = (I+J)/2`, `Q, R ∈ {I, Q_+}`, `evalForce`, `nominalPortStep`, `biPortStep`, `hilbPortFeedback` con `singleBlock 1`) y demuestra desde primeros principios:
   - expansión exacta de suma de filas de la parte lineal `(1/8)I - (1/8)L_0 R` y `(1/4)I + (1/8)L_0 R` para ambos proyectores `R ∈ {I, Q_+}`, obteniendo cota lineal exacta `1/2` (más afilada que el `5/8` del manuscrito) y cota total de Lipschitz de puertos `89/128 ≤ 105/128` sin axiomas ni hipótesis añadidas;
   - extracción modular del lema algebraico `evalOn_nl_diff_le` para la diferencia cuadrática-cuártica `≤ (25/128) r`, manteniendo el presupuesto de heartbeats muy por debajo del límite por defecto;
   - prueba universal (`∀`) de `e_* ≥ 1/39366` y verificación completa de `C_op` (incluida la atracción exponencial hacia el punto fijo sham `(asymShamFixed x, zeroPort)` mediante la desigualdad concreta `D_n ≤ (109/128)^n D_0`) válida para **todo par de ganancias activas** `0 ≤ ε_fb ≤ 1/128`, `0 ≤ η_θ ≤ 1/64`, sin restringir a ganancia nula.
2. **Por qué es superior**: Cierra integralmente `prop:bridge-prefix-coupling-safety` + `thm:bridge-bidirectional-small-gain` en el mismo modelo concreto sin huecos de interfaz, y prueba que `δ_int = 1/78732 < 1/39366 ≤ e_* ≤ 1/2` sobrevive con retorno bidireccional simultáneo estrictamente positivo (`ε_fb > 0, η_θ > 0`).
3. **Invariantes preservados**: Conservación SHA-256 `100%` de `QICNBridgeBidirectional.lean` (B1), de todos los manuscritos `.tex`/PDF, de `registry/*` y de todo el Frente D.
4. **Riesgo residual o límite**: El cierre en Lean certifica la deducción matemática interna del teorema sobre la planta declarada `A_bi`; los requisitos empíricos/instrumentales del puente permanecen en los `16` objetivos `EMPIRICAL_OR_PROTOCOL_BOUNDED` y en la frontera `external_support_certified = false`.

---

## 4. Reproducción Lean 4.31.0 (corrida limpia e ininterrumpida de 75 módulos) y auditoría dual

- **Entorno**: WSL2 Ubuntu Linux sobre imagen nativa `ext4` alojada en `E:` (`/mnt/e/QICN-PRESERVACION/tmp-b0/lean_ext4.img`, cero escrituras en `C:`), `lean-4.31.0-linux` (`commit 68218e876d2a38b1985b8590fff244a83c321783`), `9/9` pines `lake-manifest.json` verificados contra `/mnt/qicn_lean_ext4/packages`, `.cache` completamente vacío y sin `.lake`.
- **`object_root` fresco único**: `/mnt/qicn_lean_ext4/work_b1c/.cache/qicn-lean/kernel-objects-nu_nhhup`.
- **`verify-lean.py --kernel-only`**: `passed = true`, `source_modules = 75`, `public_theorems_audited = 925`, `axioms = ["Classical.choice", "Quot.sound", "propext"]`, `external_support_certified = false` (`4,119.52 s` totales).
- **`scripts/audit-lean-public.lean` (sobre el mismo `object_root` fresco)**: `exit = 0`, `public_declarations_enumerated = 2,406`, `public_declarations_reports = 2,406` (`100%`), `axioms = ["Classical.choice", "Quot.sound", "propext"]`, `disallowed_axioms = []`.
- **Paridad SHA-256 de fuentes Lean**: `75/75` idénticas entre la copia de compilación y el repositorio.
- Recibo estructurado completo: [`LEAN_REPRODUCTION.json`](LEAN_REPRODUCTION.json).

---

## 5. Verificación completa en copia aislada (`E:`), conservación SHA-256 y veredictos crudos

Todas las puertas no-Lean se ejecutaron en la copia aislada `E:\QICN-PRESERVACION\2026-11-27-frente-b1c\candidate` (excluyendo `.git`, `.lake`, `.cache`, `node_modules`, `__pycache__`), con `TEMP`/`TMP`/`npm_config_cache` en `E:\QICN-PRESERVACION\tmp-b1c\` y `QICN_GOVERNANCE_BLINDED=true`:

| Puerta | Resultado (`exit`) | Resumen verificado |
| --- | --- | --- |
| `node scripts/verify-canonical-integrity.cjs` | `0` (PASS) | `zip_sha256_match=true`, `manifest_sha256_match=true`, `25` PDFs canónicos, `17` claims |
| `node scripts/verify-claim-registry.cjs` | `0` (PASS) | `17` entradas, `17` IDs únicos, `0` fallos |
| `node scripts/verify-canonical-release.cjs` | `0` (PASS) | Bundle canónico validado, `0` fallos |
| `npm run verify:lean:coverage` | `0` (PASS) | `462` objetivos: `41 EXACT_MATCH`, `62 FINITE_OR_PARTIAL_KERNEL`, `343 PENDING_MATHLIB`, `16 EMPIRICAL_OR_PROTOCOL_BOUNDED`; `925` declaraciones públicas |
| `npm run verify:corpus-registry` | `0` (PASS) | `952` entradas formales, `383` macros, `0` bloqueadores, `0` advertencias |
| `npm run verify:macro-registry` | `0` (PASS) | `383` macros (`40` canónicos), `0` bloqueadores |
| `npm run verify:prediction-registry` | `0` (PASS) | `14` predicciones validadas, `0` errores |
| `npm run verify:preregistration-coverage` | `0` (PASS) | `14/14` protocolos prospectivos con 8/8 secciones |
| `npm run lint:nonclaims` | `0` (PASS) | `0` violaciones |
| `npm run audit:semantic-inflation` | `0` (PASS) | `v40 PASS` (`329` archivos) |
| `npm run verify:math` | `0` (PASS) | `38/38` scripts matemáticos en PASS |
| `npm run verify:prose` | `0` (PASS) | `0` errores |
| `npm run test:front-d` | `0` (PASS) | `10/10` pruebas del Frente D en PASS |
| `npm run verify:campaign-schema` | `0` (PASS) | `2` esquemas, `5` mutaciones rechazadas |
| `npm run verify:release` | `0` (PASS) | `V35 all legacy verification: PASS; passed=6/6` |

### Conservación SHA-256 (contra `B1c/CONSERVACION.json`)
- **Áreas congeladas (`release/`, `corpus/`, `artifacts/`, `canonical_core_legacy/`)**: **`82/82` intactos** (`0` cambios).
- **Manuscritos `.tex`, PDFs y `registry/*`**: **`78/78` intactos** (`0` cambios).
- **Archivos del Frente D (`scripts/lib/*`, `scripts/external-session-zero-adjudicator-*`, `docs/protocols/*`, `docs/measurement_specs/*`, `docs/preregistrations/*`)**: **`82/82` intactos** (`0` cambios).
- **Fuentes Lean previas (`lean/QICNLean/*.lean`)**: **`71/71` módulos previos intactos** (`0` cambios); únicamente `rigid-identity-framework/lean/QICNLean.lean` recibió las 3 líneas `import` de B1c.

### Veredictos crudos del adjudicador e invariantes científicos preservados (verbatim)
- `v26`: `INTERNAL_DIAGNOSTIC_PASS_SYNTHETIC_ONLY` (`external_support_certified = false`)
- `v27`: `BLOCKED_MULTIPLE_GATES` (`external_support_certified = false`)
- `v28`: `BLOCKED_MULTIPLE_GATES` (`external_support_certified = false`)
- `v30`: `BLOCKED_MULTIPLE_GATES` (`external_support_certified = false`)
- `v31`: `BLOCKED_FOUNDATION_FIRST_GATES` (`external_support_certified = false`)
- `cn3_erased_history = false` · déficit histórico `H4 = -0.45` · `16` objetivos `EMPIRICAL_OR_PROTOCOL_BOUNDED` intactos · `external_support_certified = false`.

Recibos estructurados: [`COVERAGE_DIFF.json`](COVERAGE_DIFF.json) · [`VERIFICACION_FINAL.json`](VERIFICACION_FINAL.json).

---

## 6. Deuda restante y siguiente paso

- **Cierre P0 del Frente A completado al 100% (`18/18` `EXACT_MATCH`)**.
- **Deuda formal restante (fuera de B1c)**: `62` objetivos en `FINITE_OR_PARTIAL_KERNEL` y `343` en `PENDING_MATHLIB` corresponden a futuras oleadas B2/B3 del corpus histórico.
- **Deuda científica externa**: los `16` objetivos `EMPIRICAL_OR_PROTOCOL_BOUNDED`, la calibración instrumental independiente y la validación externa humana permanecen fuera del alcance del kernel Lean (`external_support_certified = false`).
- **Recordatorio de sincronización de bóveda viva (`QICN-SYSTEM`)**: al consolidar el `HEAD` teórico definitivo, ejecutar en `QICN-SYSTEM` el protocolo obligatorio `npm run sync:knowledge-vault && npm run verify:knowledge-vault`.
