# B0 · Integración, diagnóstico y cierre técnico local (Lean 4.31.0)

## 1. Apertura inicial y detención preservada
El usuario aprobó el Frente A en `44160ad` y autorizó la oleada B0 sobre la rama local `codex/frente-b0-integracion-lean`. Se portaron las 15 fuentes activas y las 8 fuentes pendientes (`Etapa3B-Cont`) de `5fd9d01` al paquete local (`65` fuentes incluyendo `QICNLean.lean`), se adaptó el inventario a abreviaturas en espacios de nombres anidados, se amplió la comprobación de cinco construcciones prohibidas y se preparó `scripts/audit-lean-public.lean`.

En el primer intento, `verify:release` falló en `verify:v25` con código `4294963202` (`0xFFFFF002`) y Lean 4.31.0 en Windows falló al leer `Lean/Compiler/NameMangling.olean`. Esa detención quedó preservada intacta en [VERIFICACION_PARCIAL.json](VERIFICACION_PARCIAL.json).

## 2. Diagnóstico de causa raíz y reanudación (RESUMPTION)
- **Causa raíz en Windows**: la unidad `C:` disponía únicamente de `~212 MiB` libres, fijando `C:\pagefile.sys` en un techo de `4702 MiB` y dejando `~3.3 GiB` de memoria virtual libre en Windows. Al elaborar `QICNLean.QICNHilbertInstance`, `lean.exe` en Windows comprometió `~3.2 GiB` de memoria virtual privada (llevando `VirtFree` a `4.2 MiB`), disparando `0xC0000005` / fallos de lectura `.olean` y el fallo `0xFFFFF002` de Node cuando `TEMP`/`TMP` apuntaban a `C:`. Asimismo, se comprobó que `E:/QICN-LEAN/v4.31.0-desktop/packages` contenía las `55/55` importaciones directas de Mathlib (`0` faltantes).
- **Resolución de puertas no-Lean**: al redirigir `TEMP`/`TMP` a `E:` y ejecutar en la copia aislada byte a byte en `E:`, las puertas no-Lean aprobaron íntegramente (`root 3/3`, `verify:release 6/6`, `validate-corpus`, `validate-macros`, `verify-prose-sync`, `verify-lean-coverage`, `lint:nonclaims`, `audit:semantic-inflation`, `verify-math-regressions 38/38`).
- **Resolución de elaboración fresca Lean 4.31.0**: se utilizó la distribución Linux fijada `lean-4.31.0-linux` (commit exacto `68218e876d2a38b1985b8590fff244a83c321783`) dentro de WSL2 sobre una imagen nativa `ext4` alojada en `E:` (cero escrituras en `C:`), montando los artefactos `.olean*`/`.ir` y enlaces a los `9` repositorios `.git` originales de `E:/QICN-LEAN/v4.31.0-desktop/packages` para verificar todas las revisiones fijadas de `lake-manifest.json`.
- **Corrección puntual de compilación en módulo `Etapa3B-Cont`**: durante la elaboración fresca de los 65 módulos, `QICNLean/QICNStateSpectralBounds.lean` (uno de los 8 módulos pendientes nunca elaborados antes) carecía de `import QICNLean.QICNTypedSpectrum` y presentaba un desajuste de coerción escalar `ℝ`/`ℂ` en `source_radius_norm_correspondence`. Se añadió el `import` faltante y el ajuste explícito (`simpa [TypedSpectrum.meanProjection]` y `← algebraMap_smul ℝ ((1 + 2 * u)⁻¹)`), sin introducir `sorry`, `admit`, `axiom`, `unsafe` ni `partial`.

## 3. Resultados auditados de B0
- **Elaboración fresca serial (`scripts/verify-lean.py --kernel-only`)**: **65/65** módulos (`64` fuentes bajo `lean/QICNLean/` + `lean/QICNLean.lean`), **570** teoremas y lemas públicos auditados con `#print axioms`, `0` construcciones prohibidas, axiomas exclusivamente en `["Classical.choice", "Quot.sound", "propext"]`.
- **Auditoría de todas las declaraciones públicas (`scripts/audit-lean-public.lean`)** sobre el mismo `object_root` fresco: **1,059/1,059** declaraciones públicas (incluyendo definiciones e instancias) auditadas, `0` axiomas fuera de `["Classical.choice", "Quot.sound", "propext"]`, `0` errores. Recibo completo en [RESUMPTION/LEAN_REPRODUCTION.json](RESUMPTION/LEAN_REPRODUCTION.json).
- **Revisión semántica 1:1 de cobertura (`COVERAGE_MATRIX_419`)**: sobre los `462` objetivos activos (`952` IDs FCR intactos, `383` macros), se actualizaron conservadoramente `16` filas ([COVERAGE_DIFF.json](COVERAGE_DIFF.json)):
  - `EXACT_MATCH`: `14 -> 23` (`+9`: `prop-h5-not-derived`, `the-embedding-is-isometric-l130`, `norm-of-the-lifted-contraction-l178`, `typed-contraction-on-the-computable-witness-l195`, `unique-fixed-point-in-the-typed-witness-l213`, `the-anti-collapse-witness-set-avoids-constants-l259`, `separate-witness-for-h5-l282`, `thm-spectrum`, `thm-relaxation`).
  - `FINITE_OR_PARTIAL_KERNEL`: `61 -> 62` (`+4` promovidas desde `PENDING_MATHLIB`: `the-typed-projection-is-non-expansive-l157`, `prop-q3verify`, `paper1:thm-completeness`, `paper3:metric-completeness-rigid-identity-l150`; `-3` promovidas a `EXACT_MATCH`; `3` actualizadas con nuevos testigos en `prop-weighted-history` y `thm-compact-polish-consistency`).
  - `PENDING_MATHLIB`: `371 -> 361` (`-10`).
  - `EMPIRICAL_OR_PROTOCOL_BOUNDED`: `16` (sin cambios).
- **Conservación SHA-256**: los **82/82** archivos congelados (`release/`, `corpus/`, `artifacts/`, `canonical_core_legacy/`) coinciden exactamente con [CONSERVACION.json](CONSERVACION.json).
- **Puertas finales y veredictos crudos del adjudicador** ([RESUMPTION/VERIFICACION_FINAL.json](RESUMPTION/VERIFICACION_FINAL.json)):
  - Verificadores de raíz: `3/3` PASS.
  - `npm run verify:release` en copia aislada (`E:`): `6/6` PASS.
  - Regresiones matemáticas (`verify-math-regressions.py`): `38/38` PASS.
  - Veredictos crudos verbatim: v26 `INTERNAL_DIAGNOSTIC_PASS_SYNTHETIC_ONLY`, v27/v28/v30 `BLOCKED_MULTIPLE_GATES`, v31 `BLOCKED_FOUNDATION_FIRST_GATES`.
  - Fronteras científicas preservadas: `cn3_erased_history=false`, `external_support_certified=false`. **B1 queda fuera de esta autorización.**
