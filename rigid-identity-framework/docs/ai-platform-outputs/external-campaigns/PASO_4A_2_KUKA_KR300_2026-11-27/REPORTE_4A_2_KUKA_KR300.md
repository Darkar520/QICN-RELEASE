# Reporte de Resultados Ciegos — Paso 4A-2: Robot Industrial KUKA KR300 R2500 ultra SE

- **Campaign ID**: `PASO_4A_2_KUKA_KR300_2026-11-27`
- **Estado de ejecución**: Evaluación ciega única completada sin ajustes post-hoc (`runtime = 33.59 s`, verificación SHA-256 `7/7` aprobada sobre `FREEZE_MANIFEST_4A_2.json`, `sha256 = b9a509eb7fb551f975911067974ae6bc432e88dbff73cb204cfdabcb96070ffd`).
- **Controles negativos previos al descegado**: **`4/4 PASS`** (`NEGATIVE_CONTROLS_4A_2.json`, cero acceso a las `17` trayectorias ciegas):
  - `NC-1_SYNTHETIC_DECOUPLED_CONTROL`: **PASS** (`mean_delta = -0.00027`, `p = 1.0000`).
  - `NC-2_EQUAL_REPLICA_CONTROL`: **PASS** (`max_abs_diff = 0.0 Nm`).
  - `NC-3_INPUT_PERMUTED_SHAM`: **PASS** (`variance_ratio` cae de `0.8774` a `-0.6380`).
  - `NC-4_TAMPER_DIGEST_CONTROL`: **PASS** (mutación de 1 byte rechazada con error SHA-256; manifiesto limpio `7/7` verificado).
- **Límites epistémicos y gobernanza (inmutables)**:
  - `external_support_certified = false`, `cn3_cable_cut_sham = NOT_EXERCISED_IN_4A`.
  - Veredictos crudos del canon `v1.0.0` sin cambios (`v26 = INTERNAL_DIAGNOSTIC_PASS_SYNTHETIC_ONLY`, `v27/v28/v30 = BLOCKED_MULTIPLE_GATES`, `v31 = BLOCKED_FOUNDATION_FIRST_GATES`, `cn3_erased_history = false`, `H4 = -0.45`, `16` objetivos `EMPIRICAL_OR_PROTOCOL_BOUNDED`).
  - **Frontera física documentada para `v2.0`**: la dinámica directa en lazo abierto (`torques -> ángulos`) del manipulador es un doble integrador con polos en \(|z| = 1\), fuera del dominio estrictamente contractivo \(q < 1\) de BaseCore; esta campaña evalúa la dinámica inversa acoplada (donde el modelo certifica \(q_{\mathrm{cert}} = 0.85 < 1\) y proyecciones convexas Prandtl-Ishlinskii 1-Lipschitz).

## 1. Ruido empírico de repetibilidad y desempeño ciego (`n = 17` trayectorias independientes = `34` corridas)

- **Ruido físico de repetibilidad en `t >= 20` (estimado exclusivamente de las `18` parejas de entrenamiento)**: `[2.07%, 3.71%, 7.07%, 4.44%, 5.75%, 5.02%]` → media \(\bar{\hat{\varepsilon}}_{\mathrm{NRMSE}} = 4.68\%\) (umbral \(2\bar{\hat{\varepsilon}} = 9.35\%\)).

| Modelo | RMSE global `n=17` (Nm) | NRMSE global `n=17` (%) | NRMSE test oficial `n=3` (%) | NRMSE por articulación `[J1..J6]` (%) | `variance_ratio` |
| --- | ---: | ---: | ---: | --- | ---: |
| **`QICN_NESTED_COUPLED`** | **`0.738`** | **`35.21%`** | **`35.40%`** | `[26.4, 43.6, 34.1, 36.2, 37.4, 33.6]` | **`0.8687`** |
| `EQUAL_REPLICA` | `0.738` | `35.21%` | `35.40%` | `[26.4, 43.6, 34.1, 36.2, 37.4, 33.6]` | `0.8687` |
| `FACTORIZED_BASE_WRIST` (`{0,1,2}\|{3,4,5}`) | `0.771` | `37.08%` | `36.80%` | `[26.0, 44.4, 35.9, 35.8, 46.9, 33.5]` | `0.8587` |
| `FACTORIZED_EVEN_ODD` (`{0,2,4}\|{1,3,5}`) | `1.032` | `48.30%` | `47.59%` | `[26.5, 72.4, 46.4, 59.9, 51.2, 33.4]` | `0.7167` |
| `FACTORIZED_DIAGONAL` (`{0}\|...\|{5}`) | `1.043` | `49.04%` | `48.04%` | `[26.5, 71.4, 47.5, 58.7, 56.7, 33.4]` | `0.7151` |
| `RIVAL_LINEAR_COUPLED` | `1.130` | `56.41%` | `58.05%` | `[39.8, 56.3, 53.8, 68.9, 67.9, 51.7]` | `0.7258` |
| `RIVAL_ARX_MIMO` (`na=6, nb=6`) | `1.152` | `57.36%` | `58.10%` | `[43.2, 61.3, 51.4, 68.9, 65.6, 53.8]` | `0.7117` |
| `NULL_MEAN` | — | `100.91%` | `100.56%` | — | `0.0000` |

## 2. Veredictos prerregistrados (\(\alpha_{\text{fam}} = 0.05\), puente Node Refuerzo D)

| Contraste | \(\alpha_k\) | \(\bar{\Delta}\) (NRMSE) | Bloques ganados | Clopper-Pearson IC | \(p\) exacto (`2^17`) | Hoeffding neto de \(2\hat{\varepsilon}\) | Veredicto crudo |
| --- | ---: | ---: | ---: | --- | ---: | ---: | --- |
| `H1a_I_int_vs_BASE_WRIST` | `0.015` | `+1.87%` | **`17/17`** | `[0.750, 1.000]` | **`7.63e-06`** | `[-0.833, 0.871]` | `INCONCLUSIVE_UNDERPOWERED_OR_NOISE_BOUNDED` |
| **`H1b_I_int_vs_CHAIN_CUTS_MIN`** | `0.015` | **`+12.95%`** | **`17/17`** | `[0.750, 1.000]` | **`7.63e-06`** | `[-0.723, 0.982]` | `SUPPORTS_WITHIN_BENCHMARK_SCOPE_EXACT_SIGN_HOEFFDING_UNDERPOWERED` |
| **`H2_nonlinear_vs_linear_coupled`** | `0.020` | **`+21.20%`** | **`17/17`** | `[0.763, 1.000]` | **`7.63e-06`** | `[-0.618, 1.000]` | `SUPPORTS_WITHIN_BENCHMARK_SCOPE_EXACT_SIGN_HOEFFDING_UNDERPOWERED` |

## 3. Interpretación física y científica honesta

1. **No linealidad física de Euler-Lagrange + proyecciones Prandtl-Ishlinskii (`H2`)**: Ventaja masiva y unánime (`17/17` trayectorias, \(p = 7.63 \times 10^{-6}\), `+21.20%` NRMSE contra el modelo lineal acoplado y `+22.15%` contra `ARX MIMO`, superando holgadamente el umbral de repetibilidad térmica \(2\hat{\varepsilon} = 9.35\%\)).
2. **No factorización en la cadena cinemática (`H1b`)**: Cortar los eslabones adyacentes (`EVEN|ODD` o `DIAGONAL`) degrada masivamente el hombro (`J2: 43.6% -> 72.4%`), codo (`J3: 34.1% -> 46.4%`) y muñeca (`J4: 36.2% -> 59.9%`, `J5: 37.4% -> 51.2%`), arrojando `+12.95%` NRMSE en `17/17` trayectorias (\(p = 7.63 \times 10^{-6}\), por encima de \(2\hat{\varepsilon}\)).
3. **Asimetría física Base \(\leftrightarrow\) Muñeca (`H1a`, resultado matizado y honesto)**: Aunque `QICN_NESTED_COUPLED` supera a `FACTORIZED_BASE_WRIST` en **`17/17` trayectorias** (\(p = 7.63 \times 10^{-6}\)), la ganancia media promediada sobre las 6 articulaciones (`+1.87%`) queda debajo del piso global de repetibilidad térmica (`9.35%`), por lo que el evaluador Node lo clasifica honestamente como `INCONCLUSIVE_UNDERPOWERED_OR_NOISE_BOUNDED`. El diagnóstico prerregistrado en la articulación 5 (`DIAG_JOINT4_BASE_WRIST`, cabeceo de muñeca) explica exactamente por qué: allí el acoplamiento gravitacional desde la base aporta **`+9.50%` NRMSE** (`37.4%` vs `46.9%`, `17/17` trayectorias, Cohen \(d = 1.55\)), mientras la cintura vertical (`J1`) y la brida descargada (`J6`) son físicamente casi independientes del corte base-muñeca.

## 4. Artefactos de trazabilidad

- [Prerregistro Etapa 0](PRERREGISTRO_4A_2_KUKA_KR300.md)
- [Manifiesto SHA-256 congelado](FREEZE_MANIFEST_4A_2.json)
- [Controles negativos 4/4](NEGATIVE_CONTROLS_4A_2.json)
- [Resultados completos JSON](RESULTADOS_4A_2_KUKA_KR300.json)
- [Inferencia puente Node](INFERENCE_NODE_4A_2.json)
