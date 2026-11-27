# Reporte de Resultados Ciegos — Paso 4A-3: F-16 Aircraft Ground Vibration Test (GVT)

- **Campaign ID**: `PASO_4A_3_F16_GVT_2026-11-27`
- **Estado de ejecución**: Evaluación ciega única completada sin ajustes post-hoc (`runtime = 432.73 s`, verificación SHA-256 `5/5` aprobada sobre `FREEZE_MANIFEST_4A_3.json`, `sha256 = b81fed5a7398e853655dfa2c197d57ed7873f816d0d7d91090a2365443576b41`).
- **Controles negativos previos al descegado**: **`4/4 PASS`** (`NEGATIVE_CONTROLS_4A_3.json`, cero acceso a `*_Validation.csv`):
  - `NC-1_SYNTHETIC_PURE_LINEAR_CONTROL`: **PASS** (`mean_delta = +0.00069`, `p = 0.4688`; sin falso positivo no lineal).
  - `NC-2_EQUAL_REPLICA_CONTROL`: **PASS** (`max_abs_diff = 0.0`).
  - `NC-3_INPUT_TIME_REVERSED_SHAM`: **PASS** (`variance_ratio` cae de `0.8621` a `-1.1626`).
  - `NC-4_TAMPER_DIGEST_CONTROL`: **PASS** (mutación de 1 byte rechazada con error SHA-256; manifiesto limpio `5/5`).
- **Límites epistémicos y gobernanza (inmutables)**:
  - `external_support_certified = false`, `cn3_cable_cut_sham = NOT_EXERCISED_IN_4A`.
  - Veredictos crudos del canon `v1.0.0` inalterados (`v26 = INTERNAL_DIAGNOSTIC_PASS_SYNTHETIC_ONLY`, `v27/v28/v30 = BLOCKED_MULTIPLE_GATES`, `v31 = BLOCKED_FOUNDATION_FIRST_GATES`, `cn3_erased_history = false`, `H4 = -0.45`, `16` objetivos `EMPIRICAL_OR_PROTOCOL_BOUNDED`).

## 1. Contracción, ruido empírico y transición física por nivel de fuerza (`n = 6` experimentos oficiales `*_Validation.csv`)

- **Ruido físico empírico de no repetibilidad (`*_train` `FullMSine` períodos `2..8`)**: `0.74%` (`L1`), `0.43%` (`L3`), `5.54%` (`L5`, traqueteo por holgura), `4.80%` (`L7`) → media \(\bar{\hat{\varepsilon}}_{\mathrm{NRMSE}} = 2.88\%\) (umbral \(2\bar{\hat{\varepsilon}} = 5.76\%\)).
- **Contracción de Lyapunov discreta (planta lineal acoplada `nx = 12`)**: \(\rho(A) = 0.99920 < 1\), \(q_P = 0.9999998 < 1\), residuo relativo \(3.23 \times 10^{-17}\) (estabilidad `100%` incluso en barridos senoidales libres de `108,477` muestras = `271 s`).

| Modelo | NRMSE global (%) | `FullMSine L2` (`24.6 N`) | `FullMSine L4` (`61.4 N`) | `FullMSine L6` (`85.7 N`) | `SineSw L2` (`13.4 N`) | `SineSw L4` (`38.7 N`) | `SineSw L6` (`60.0 N`) | `variance_ratio` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| **`QICN_BIDIR_LURE`** | **`36.46%`** | **`37.43%`** | **`36.14%`** | **`36.82%`** | **`37.86%`** | **`31.38%`** | **`39.13%`** | **`0.8596`** |
| `EQUAL_REPLICA` | `36.46%` | `37.43%` | `36.14%` | `36.82%` | `37.86%` | `31.38%` | `39.13%` | `0.8596` |
| `RIVAL_LINEAR_BALANCED` | `48.52%` | `53.37%` | `40.60%` | `45.08%` | `53.70%` | `42.12%` | `56.23%` | `0.7627` |
| `RIVAL_LINEAR_POOLED` | `48.72%` | `62.93%` | `43.30%` | `40.63%` | `61.50%` | `38.37%` | `45.62%` | `0.7922` |
| `RIVAL_LINEAR_LOW_FORCE` (`L1`) | `70.47%` | `68.30%` | `69.87%` | `73.71%` | `67.58%` | `66.32%` | `77.04%` | `0.4170` |
| `RIVAL_ARX_MIMO` (`16,16`) | `73.32%` | `79.58%` | `69.98%` | `68.86%` | `82.04%` | `70.83%` | `68.66%` | `0.4429` |
| `FACTORIZED_INDEPENDENT_SENSORS`* | `394.50%` | `443.15%` | `253.41%` | `201.45%` | `779.67%` | `406.81%` | `282.52%` | `-12.7550` |
| `NULL_MEAN` | `100.00%` | `100.00%` | `100.00%` | `100.00%` | `100.00%` | `100.00%` | `100.00%` | `0.0000` |

## 2. Veredictos prerregistrados (\(\alpha_{\text{fam}} = 0.05\), puente Node Refuerzo D)

| Contraste | \(\alpha_k\) | \(\bar{\Delta}\) (NRMSE) | Bloques ganados | Clopper-Pearson IC | \(p\) exacto (`2^6`) | Veredicto crudo | Nota metodológica |
| --- | ---: | ---: | ---: | --- | ---: | --- | --- |
| **`H2a_nonlinear_vs_linear_pooled`** | `0.017` | **`+12.26%`** | **`6/6`** | `[0.452, 1.000]` | **`0.015625`** | `SUPPORTS_WITHIN_BENCHMARK_SCOPE_EXACT_SIGN_HOEFFDING_UNDERPOWERED` | **Limpio (igual planta acoplada `nx=12`)** |
| **`H2b_nonlinear_vs_linear_balanced`** | `0.017` | **`+12.06%`** | **`6/6`** | `[0.452, 1.000]` | **`0.015625`** | `SUPPORTS_WITHIN_BENCHMARK_SCOPE_EXACT_SIGN_HOEFFDING_UNDERPOWERED` | **Limpio (igual planta acoplada `nx=12`)** |
| `H1_coupled_sensors_vs_independent_siso`* | `0.016` | `+358.04%` | `6/6` | `[0.447, 1.000]` | `0.015625` | `SUPPORTS_WITHIN_BENCHMARK_SCOPE_EXACT_SIGN_HOEFFDING_UNDERPOWERED` | **⚠️ Confundido por sobre-ganancia SISO `nx=4` (`VR = -12.76`)** |

## 3. Interpretación científica honesta y advertencia sobre `H1`

1. **Generalización no lineal robusta fuera de forma de onda (`H2a` y `H2b`, evidencia limpia)**: Entrenado **únicamente** en multisenoidales estacionarias (`FullMSine L1, L3, L5, L7`), el mismo motor `QICN_BIDIR_LURE` de `paso4a_core.py` (sin cambiar una sola ecuación respecto a CubeSpec FSM) se mantiene entre `31.38%` y `39.13%` NRMSE en todos los niveles (`13.4 N` a `85.7 N`) y generaliza **zero-shot** a barridos senoidales no estacionarios de `108,477` muestras (`36.12%` frente a `48.49%` `LIN_POOLED`, `50.68%` `LIN_BALANCED`, `70.31%` `LIN_LOW_FORCE` y `73.84%` `ARX`). Ambos contrastes no lineales superan a las mejores plantas lineales acopladas de igual orden (`nx = 12`) en **`6/6`** experimentos oficiales (\(p = 1/64 = 0.015625 \le 0.017\), ventaja \(> 2\times\) el umbral de ruido \(2\bar{\hat{\varepsilon}} = 5.76\%\)).
2. **Transición física lineal \(\to\) holgura/fricción**: `RIVAL_LINEAR_LOW_FORCE` (calibrado en `12.4 N`) degrada progresivamente de `67.6%–68.3%` en `L2` hasta `73.7%–77.0%` en `L6`, reflejando el colapso de `90.16%` en la FRF de `5–10 Hz` por amortiguamiento y fricción en la unión riel-T de la carga alar.
3. **Advertencia honesta sobre `H1` (`*`)**: Aunque `H1_coupled_sensors_vs_independent_siso` aprobó numéricamente las reglas prerregistradas (`6/6`), el modelo `FACTORIZED_INDEPENDENT_SENSORS` alcanzó `variance_ratio = -12.76` (oscilación acotada de alta ganancia por sub-ordenamiento `nx = 4` por sensor al cerrar el lazo Lur'e en modo SISO). **Por rigor científico, NO se reclama `H1` de F-16 como evidencia limpia de no factorización**; la evidencia empírica sólida de 4A-3 reside en `H2a` y `H2b` (donde las plantas lineales rivales tienen exactamente el mismo orden acoplado `nx = 12` y `VR = 0.76–0.79`).

## 4. Artefactos de trazabilidad

- [Prerregistro Etapa 0](PRERREGISTRO_4A_3_F16_GVT.md)
- [Manifiesto SHA-256 congelado](FREEZE_MANIFEST_4A_3.json)
- [Controles negativos 4/4](NEGATIVE_CONTROLS_4A_3.json)
- [Resultados completos JSON](RESULTADOS_4A_3_F16_GVT.json)
- [Inferencia puente Node](INFERENCE_NODE_4A_3.json)
