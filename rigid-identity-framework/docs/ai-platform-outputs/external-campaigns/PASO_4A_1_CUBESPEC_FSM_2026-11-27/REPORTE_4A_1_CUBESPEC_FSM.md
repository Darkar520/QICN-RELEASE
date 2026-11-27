# Reporte de Resultados Ciegos — Paso 4A-1: CubeSpec Fine Steering Mirror (FSM)

- **Campaign ID**: `PASO_4A_1_CUBESPEC_FSM_2026-11-27`
- **Estado de ejecución**: Evaluación ciega única completada sin modificaciones post-hoc (`runtime = 79.86 s`, verificación SHA-256 `6/6` aprobada sobre `FREEZE_MANIFEST_4A_1.json`, `sha256 = 7173f441f3c6cfbe30bfe0a398d65b71876172ee82f4e1e5ca9515d4ce520b82`).
- **Controles negativos previos al descegado**: **`4/4 PASS`** (`NEGATIVE_CONTROLS_4A_1.json`, cero acceso a `*_test`):
  - `NC-1_SYNTHETIC_DECOUPLED_CONTROL`: **PASS** (`mean_delta = -0.00201` NRMSE, `p = 0.9883`; cero falso positivo en planta desacoplada).
  - `NC-2_EQUAL_REPLICA_CONTROL`: **PASS** (`max_abs_diff = 0.0 m`).
  - `NC-3_INPUT_PERMUTED_SHAM`: **PASS** (`variance_ratio` cae de `0.9942` a `-1.1346`).
  - `NC-4_TAMPER_DIGEST_CONTROL`: **PASS** (mutación de 1 carácter rechazada con error duro de SHA-256).
- **Límites epistémicos y gobernanza (inmutables)**:
  - `external_support_certified = false`
  - `cn3_cable_cut_sham = NOT_EXERCISED_IN_4A`
  - Veredictos crudos del canon `v1.0.0` sin cambio: `v26 = INTERNAL_DIAGNOSTIC_PASS_SYNTHETIC_ONLY`, `v27/v28/v30 = BLOCKED_MULTIPLE_GATES`, `v31 = BLOCKED_FOUNDATION_FIRST_GATES`, `cn3_erased_history = false`, `H4 = -0.45`, `16` objetivos `EMPIRICAL_OR_PROTOCOL_BOUNDED`.

## 1. Certificados de contracción y piso de ruido empírico

- **Ruido instrumental empírico (`*_train` `P = 2`, sin acceso a `*_test`)**:
  - `100 mV`: `0.0445 µm` (`3.31%` NRMSE)
  - `200 mV`: `0.0279 µm` (`1.04%` NRMSE)
  - `300 mV`: `0.0309 µm` (`0.77%` NRMSE)
  - Media normalizada: \(\bar{\hat{\varepsilon}}_{\mathrm{NRMSE}} = 0.01704\) (`1.70%`, umbral \(2\bar{\hat{\varepsilon}} = 3.41\%\)).
- **Contracción estricta de Lyapunov discreta (BaseCore)**:
  - Planta lineal acoplada `QICN_BIDIR_LURE` (`nx = 36`): \(\rho(A) = 0.99335 < 1\), \(q_P = \|P^{1/2} A P^{-1/2}\|_2 = 0.99814 < 1\), residuo relativo de Lyapunov \(8.62 \times 10^{-16}\).
  - Todas las corridas (`10/10` modelos, `18` trazas de prueba de `8,192` pasos libres) fueron 100% estables (`rollout_stability = true`).

## 2. Desempeño ciego en el split oficial `*_test` (`n = 9` bloques externos independientes)

| Modelo | RMSE global (µm) | NRMSE global (%) | `100 mV` (µm / %) | `200 mV` (µm / %) | `300 mV` (µm / %) | `variance_ratio` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| **`QICN_BIDIR_LURE`** | **`0.2204`** | **`9.90%`** | `0.2241` / `16.52%` | `0.1918` / `7.09%` | `0.2453` / `6.09%` | **`0.9941`** |
| `EQUAL_REPLICA` | `0.2204` | `9.90%` | `0.2241` / `16.52%` | `0.1918` / `7.09%` | `0.2453` / `6.09%` | `0.9941` |
| `RIVAL_LINEAR_POOLED` | `0.3128` | `14.77%` | `0.3677` / `27.12%` | `0.2505` / `9.25%` | `0.3202` / `7.94%` | `0.9877` |
| `RIVAL_LINEAR_BALANCED` | `0.3552` | `13.54%` | `0.2496` / `18.41%` | `0.1611` / `5.96%` | `0.6549` / `16.24%` | `0.9788` |
| `FACTORIZED_BIPARTITION_0` (`{0}\|{1,2}`) | `1.7419` | `66.48%` | `0.9029` / `68.03%` | `1.7328` / `65.55%` | `2.5900` / `65.86%` | `0.5640` |
| `FACTORIZED_BIPARTITION_1` (`{1}\|{0,2}`) | `1.8241` | `67.87%` | `0.9418` / `69.42%` | `1.8190` / `67.11%` | `2.7116` / `67.10%` | `0.5328` |
| `FACTORIZED_BIPARTITION_2` (`{2}\|{0,1}`) | `2.0575` | `76.69%` | `1.0379` / `76.94%` | `2.0765` / `77.08%` | `3.0579` / `76.04%` | `0.4167` |
| `FACTORIZED_DIAGONAL` (`{0}\|{1}\|{2}`) | `2.2579` | `84.20%` | `1.1298` / `83.97%` | `2.2580` / `84.04%` | `3.3857` / `84.60%` | `0.3011` |
| `RIVAL_ARX_MIMO` (`na=24, nb=24`) | `1.9264` | `71.65%` | `0.9747` / `72.05%` | `1.9396` / `71.77%` | `2.8648` / `71.12%` | `0.4914` |
| `NULL_MEAN` | `2.6958` | `100.00%` | — | — | — | `0.0000` |

## 3. Veredictos prerregistrados (\(\alpha_{\text{fam}} = 0.05\), puente Node Refuerzo D)

| Contraste | \(\alpha_k\) | \(\bar{\Delta}\) (NRMSE) | Bloques ganados | Clopper-Pearson IC | \(p\) exacto (sign-flip) | Hoeffding neto de \(2\hat{\varepsilon}\) | Veredicto crudo |
| --- | ---: | ---: | ---: | --- | ---: | ---: | --- |
| **`H1_I_int_vs_best_bipartition`** | `0.020` | **`+56.51%`** | **`9/9`** | `[0.599, 1.000]` | **`0.001953`** | `[-0.481, 1.000]` | `SUPPORTS_WITHIN_BENCHMARK_SCOPE_EXACT_SIGN_HOEFFDING_UNDERPOWERED` |
| **`H2a_nonlinear_vs_linear_pooled`** | `0.015` | **`+4.87%`** | **`9/9`** | `[0.581, 1.000]` | **`0.001953`** | `[-1.000, 1.000]` | `SUPPORTS_WITHIN_BENCHMARK_SCOPE_EXACT_SIGN_HOEFFDING_UNDERPOWERED` |
| **`H2b_nonlinear_vs_linear_balanced`** | `0.015` | `+3.63%` | `6/9` | `[0.237, 0.952]` | `0.037109` | `[-1.000, 1.000]` | `INCONCLUSIVE_UNDERPOWERED_OR_NOISE_BOUNDED` |

## 4. Interpretación científica honesta

1. **No factorización física (`H1`, Paper V `I_int`)**: Fuerte y unánime (`9/9` bloques, ventaja mínima `+50.52%` y media `+56.51%` NRMSE contra la mejor de las tres biparticiones de igual arquitectura y igual dimensión de estado `nx = 36`). El espejo piezoeléctrico acoplado mecánicamente no es factorizable en subsistemas independientes.
2. **Realimentación no lineal bidireccional (`H2a` vs `H2b`, Paper IX)**:
   - Contra la mejor planta lineal acoplada por MSE global (`RIVAL_LINEAR_POOLED`), `QICN_BIDIR_LURE` reduce el error en **`9/9`** bloques (`0.2204 µm` vs `0.3128 µm`, `-29.5%` RMSE; \(p = 1/512\)), demostrando que la realimentación cerrada con proyecciones convexas Prandtl-Ishlinskii y ablandamiento viscoelástico captura el corrimiento resonante con la amplitud sin etiquetas de nivel.
   - Contra el rival lineal balanceado por nivel (`RIVAL_LINEAR_BALANCED`), `QICN_BIDIR_LURE` gana claramente en los extremos (`100 mV`: `16.52%` vs `18.41%`; `300 mV`: `6.09%` vs `16.24%`, reduciendo el error a menos de la mitad), pero pierde ligeramente en el nivel intermedio (`200 mV`: `7.09%` vs `5.96%`), donde la linealización media se centra de forma natural. Por tanto, `H2b` queda honestamente como **`INCONCLUSIVE_UNDERPOWERED_OR_NOISE_BOUNDED`** (`6/9` bloques, \(p = 0.0371 > 0.015\)).
3. **Limitación estructural del tamaño muestral**: Con `n = 9` bloques oficiales, la cota no asintótica de Hoeffding tiene radio `> 1.0`, por lo que ningún contraste con `n = 9` puede despejar Hoeffding; esto motiva pasar de inmediato a **4A-2 (KUKA KR300)** y **4A-3 (F-16 GVT)**.

## 5. Artefactos de trazabilidad

- [Prerregistro Etapa 0](PRERREGISTRO_4A_1_CUBESPEC_FSM.md)
- [Manifiesto SHA-256 congelado](FREEZE_MANIFEST_4A_1.json)
- [Controles negativos 4/4](NEGATIVE_CONTROLS_4A_1.json)
- [Resultados completos JSON](RESULTADOS_4A_1_CUBESPEC_FSM.json)
- [Inferencia puente Node](INFERENCE_NODE_4A_1.json)
