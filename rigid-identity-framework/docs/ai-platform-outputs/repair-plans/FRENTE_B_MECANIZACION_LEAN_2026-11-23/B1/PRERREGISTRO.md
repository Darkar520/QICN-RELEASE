# Prerregistro — Frente B · Oleada B1 (Mecanización Lean 4.31.0 de los 18 resultados P0 del Frente A)

## 1. Alcance y fronteras
- **Rama local**: `codex/frente-b1-mecanizacion-frente-a` desde `2dd0e9f` (`codex/frente-b0-integracion-lean`).
- **Autorización**: exclusivamente **B1** (los 18 resultados nuevos P0 introducidos por el Frente A). **B2 y B3 quedan fuera de esta autorización.**
- **Restricciones estrictas**:
  - **Prohibido** modificar cualquier manuscrito `.tex`, PDF, `registry/theorems.jsonl`, `registry/macros.jsonl`, `release/`, `corpus/`, `artifacts/` o `canonical_core_legacy/` (protegidos por SHA-256 en `CONSERVACION.json`: `82` congelados + `15` archivos fuente/registro/PDF del Frente A).
  - **Prohibido** `git push`, `git push --force` y `merge` a `main`.
  - Si al formalizar se detecta un error matemático real o ambigüedad insalvable en un enunciado `.tex`, NO se altera el `.tex` ni se falsifica el teorema en Lean: se documenta el hallazgo con evidencia exacta y la fila queda en `FINITE_OR_PARTIAL_KERNEL` o `PENDING_MATHLIB`.
  - Un namespace principal por archivo Lean (solo `abbrev` permitidos en namespaces anidados), cero `sorry`/`admit`/`axiom`/`unsafe`/`partial`, y todas las declaraciones públicas (teoremas, lemas, definiciones e instancias) restringidas a `{Classical.choice, Quot.sound, propext}`.

## 2. Descomposición ordenada (`B1a -> B1b`) y los 18 objetivos P0

### Tramo B1a (11 objetivos P0)
- **Bloque 1 — BaseCore Sec. 1 (H5 variacional y régimen parcial convexo, 4 objetivos)**:
  1. `basecore:theorem:thm-variational-h5-equivalence`
  2. `basecore:theorem:thm-variational-quantitative-noncollapse`
  3. `basecore:corollary:cor-partial-regime-orthogonal-forcing`
  4. `basecore:proposition:prop-normal-cone-collapse-control`
- **Bloque 2 — BaseCore Sec. 6 (Obstrucción $C^1$ intrínseca sin ejes fijos, 2 objetivos)**:
  5. `basecore:theorem:thm-c1-irreducible-nonfactorization`
  6. `basecore:proposition:prop-c1-jacobian-family-controls`
- **Bloque 3 — Bridge (Automodelo operacional equivariante $\Sigma1_{\mathrm{eq}}$, 3 objetivos)**:
  7. `bridge:theorem:thm-sigma-equivariant-tracking`
  8. `bridge:theorem:thm-sigma-equivariant-tower-realization`
  9. `bridge:proposition:prop-sigma-equivariant-memory-control`
- **Bloque 4 — Paper IX (Retorno bidireccional cuerpo–mundo $\leftrightarrow$ núcleo, 2 objetivos)**:
  10. `paper9:theorem:thm-bridge-bidirectional-small-gain`
  11. `paper9:proposition:prop-bridge-bidirectional-nonepiphenomenal`

### Tramo B1b (7 objetivos P0)
- **Bloque 5 — BaseCore Sec. 2 (Operador espectral compacto infinito-dimensional en Hilbert, 2 objetivos)**:
  12. `basecore:theorem:thm-hilbert-compact-spectrum`
  13. `basecore:proposition:prop-hilbert-compact-spectrum-controls`
- **Bloque 6 — BaseCore Sec. 11 (Puente conjunto acoplado $(x, e, \phi)$ y consistencia de malla, 3 objetivos)**:
  14. `basecore:theorem:thm-joint-energy-phase-bridge`
  15. `basecore:proposition:prop-joint-energy-phase-rational-sector`
  16. `basecore:proposition:prop-joint-energy-phase-controls`
- **Bloque 7 — Paper V (Margen de reproducción con cota de Taylor y control espiral bi-Lipschitz, 2 objetivos)**:
  17. `paper5:theorem:thm-bilipschitz-rotation-iint-margin`
  18. `paper5:proposition:prop-bilipschitz-rotation-spiral-control`

## 3. Criterios de clasificación semántica, controles negativos y parada
- **Criterio de `EXACT_MATCH`**: solo cuando **todas** las cláusulas, cuantificadores, dominios, normas y controles negativos del enunciado `.tex` están demostrados 1:1 en Lean sin proxies ni hipótesis circulares que asuman la tesis.
- **Criterio de `FINITE_OR_PARTIAL_KERNEL`**: cuando existe un núcleo matemático no trivial probado en Lean pero resta alguna cláusula o dominio general del enunciado `.tex`; toda obligación restante se declara explícitamente en `remaining_obligations`.
- **Controles negativos obligatorios en cada bloque**:
  - Bloque 1: cara activa en $[0,1]^2$ donde $\Gamma(0)=(-1,0)$ tiene componente transversal no nula pero colapsa al origen (`prop-normal-cone-collapse-control`).
  - Bloque 2: cada generador $A_0, A_1$ tiene subespacios invariantes propios por separado y omitir $A_1$ admite producto de coordenadas exacto (`prop-c1-jacobian-family-controls`).
  - Bloque 3: obstrucción de recubrimiento en círculo $1/(2k)$ con $k$ estados y defecto $1/(32\cdot 3^7)$ por sitio omitido (`prop-sigma-equivariant-memory-control`).
  - Bloque 4: ablación exacta con $\varepsilon_{\mathrm{fb}} = 0$ anulando el efecto en fase en todo tiempo (`prop-bridge-bidirectional-nonepiphenomenal`).
  - Bloque 5: ablación de rango 1 (`K_mean`) con espectro $\{0,q\}$ y aniquilación en un paso de todos los modos no constantes (`prop-hilbert-compact-spectrum-controls`).
  - Bloque 6: obstrucción de consistencia uniforme con $\gamma_e = 1/4$, no-contractividad con $\gamma_e = 1$, y fase saturada donde $\rho(M_{\text{unclipped}}) > 1$ pero el sistema clipeado contrae (`prop-joint-energy-phase-controls`).
  - Bloque 7: contraejemplo espiral bi-Lipschitz exacto y aproximaciones suaves con distorsión bi-Lipschitz uniforme y error arbitrariamente pequeño, más caso $\sin\theta = 0$ (`prop-bilipschitz-rotation-spiral-control`).
- **Reglas de parada**:
  - Cualquier fallo en elaboración fresca Lean 4.31.0, en auditoría de axiomas, en verificadores de raíz `3/3`, en `verify:release` `6/6` (copia aislada `E:`), en `verify-math-regressions` `38/38` o en conservación SHA-256 detiene el cierre y se documenta sin atajos.
  - `cn3_erased_history=false` y `external_support_certified=false` se preservan intactos.
