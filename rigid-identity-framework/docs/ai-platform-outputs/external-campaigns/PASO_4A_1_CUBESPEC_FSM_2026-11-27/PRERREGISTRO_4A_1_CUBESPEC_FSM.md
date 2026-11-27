# Prerregistro Etapa 0 — Paso 4A-1: CubeSpec Fine Steering Mirror (FSM)

- **Campaign ID**: `PASO_4A_1_CUBESPEC_FSM_2026-11-27`
- **Estado previo al descegado**: `BLIND_FROZEN_PRE_EVALUATION` (el split oficial `*_test` **no ha sido inspeccionado ni utilizado** para calibrar orden, regularización, características ni umbrales).
- **Límite epistémico obligatorio**: `external_support_certified = false`. Ningún resultado de este benchmark constituye certificación externa independiente ni modifica los veredictos crudos del repositorio `v1.0.0` (`v26`: `INTERNAL_DIAGNOSTIC_PASS_SYNTHETIC_ONLY`; `v27`/`v28`/`v30`: `BLOCKED_MULTIPLE_GATES`; `v31`: `BLOCKED_FOUNDATION_FIRST_GATES`; `cn3_erased_history = false`; `H4 = -0.45`; 16 objetivos `EMPIRICAL_OR_PROTOCOL_BOUNDED`).
- **Alcance de `CN-3` / sham físico**: `NOT_EXERCISED_IN_4A` (dataset público pasivo de lazo abierto/físico; no incluye intervención activa de corte de cable ni réplica física en vivo).

## 1. Fuente física y procedencia sellada

- **Plataforma física**: Espejo de dirección fina (Fine Steering Mirror, FSM) piezoeléctrico de 3 actuadores y 3 sensores ópticos no colocalizados del satélite CubeSpec (KU Leuven / Merijn Floren).
- **Repositorio de terceros**: `https://github.com/merijnfloren/fsm-benchmark-data`
- **Commit de procedencia**: `9389f33c0ee83d549c8c3a82fcb330ca706ab9e0`
- **Archivo sellado**: `fsm-benchmark-data/data/combined_data.npz` (`19,532,226` bytes)
- **SHA-256 del archivo**: `bdf6004da1342a8746e51580a57b5ddb8ac400ac5caa48368719c33cbb0ef505`
- **Protocolo oficial del benchmark**:
  - Frecuencia de muestreo: `fs = 6400 Hz`, longitud `N = 8192`, ventana inicial permitida `n_init = 100`.
  - Tres niveles de excitación multisenoidal ortogonal: `100 mV`, `200 mV`, `300 mV`.
  - Entrenamiento: `R = 6` realizaciones × `P = 2` períodos estacionarios por nivel (`36` trayectorias).
  - Prueba ciega oficial: `R_test = 3` realizaciones independientes × `P = 2` períodos por nivel → **`n = 9` bloques externos independientes** (los 2 períodos dentro de cada realización se promedian en un único puntaje escalar de bloque para prohibir la pseudorreplicación).
  - Simulación libre estrictamente causal sobre `t = 100..8191` utilizando únicamente `u_test` y `y_test[:100]`.

## 2. Calibración física estricta en `*_train` (antes del congelamiento)

- **Ruido instrumental empírico \(\hat{\varepsilon}\)** estimado únicamente desde la repetibilidad entre los `P = 2` períodos de `*_train`, \(\Delta y / \sqrt{2}\):
  - `100 mV`: `0.0448 µm` (`3.31%` NRMSE medio)
  - `200 mV`: `0.0281 µm` (`1.04%` NRMSE medio)
  - `300 mV`: `0.0310 µm` (`0.77%` NRMSE medio)
  - Piso medio normalizado de instrumento: \(\bar{\hat{\varepsilon}}_{\mathrm{NRMSE}} \approx 0.0171\) (`1.71%`; calculado exactamente desde `*_train` por el ejecutor congelado).
- **Observación física en `*_train` (`R = 0..2`)**:
  - Energía de acoplamiento MIMO fuera de diagonal en la FRF: `63.82%` (canal 0: `92.23%`, canal 1: `65.92%`, canal 2: `34.18%`).
  - Ablandamiento resonante dependiente de amplitud (`100 mV -> 300 mV`): corrimiento monótono de `-3.9 Hz` a `-11.0 Hz` en los picos principales (`639.8 -> 635.9 Hz`, `812.5 -> 807.0 Hz`, `999.2 -> 988.3 Hz`, `2285.2 -> 2274.2 Hz`), consistente con histéresis piezoeléctrica y rigidez no lineal en lazo cerrado mecánico.

## 3. Modelo QICN y rivales justos congelados

Todos los modelos se ajustan **exclusivamente** sobre las 36 trayectorias de `*_train` y se evalúan una sola vez en rollout causal libre sobre los `n = 9` bloques de `*_test`:

1. **`QICN_BIDIR_LURE` (modelo principal)**:
   - Planta lineal MIMO acoplada en espacio de estados mediante identificación por subespacio en frecuencia de McKelvey (`q = 50`, `nx = 36`, BLA ponderada por energía de señal), con certificación explícita de contracción estricta de Lyapunov discreta \(q_P = \|P^{1/2} A P^{-1/2}\|_2 < 1\) (BaseCore `thm:contraction`).
   - Puerto de realimentación no lineal bidireccional estrictamente causal (Paper IX `thm:bridge-bidirectional-small-gain`) alimentado con `y_hat[t-1]` para `t > 100`: combina operadores stop de Prandtl-Ishlinskii por proyección métrica convexa 1-Lipschitz \(s_{c,k}[t] = P_{[-r_k, r_k]}(s_{c,k}[t-1] + \Delta \tilde{y}_c[t])\) con radios normalizados `radii_y = [0.15, 0.45, 1.0, 2.0]` (BaseCore `thm:projection`, `lem:nonexp`), envolvente causal contractiva de energía vibracional (\(\gamma = 0.02\), cota convexa `[0, 9]`) para ablandamiento viscoelástico y amortiguamiento no lineal, más término Duffing saturado. Ajuste único por regresión ridge convexa adimensional (`lam_rel = 0.003`, `90` parámetros de realimentación frente a `~873,936` muestras residuales).
2. **`EQUAL_REPLICA`**: duplicado determinista a igual presupuesto de `QICN_BIDIR_LURE` (verifica \(R = 0\) exacto).
3. **`RIVAL_LINEAR_POOLED`**: exactamente la misma planta acoplada de subespacio de orden `36` (`K_fb = 0`, sin realimentación no lineal).
4. **`RIVAL_LINEAR_BALANCED`**: exactamente la misma planta acoplada de subespacio de orden `36` ajustada con igual peso normalizado (`1/u_rms`) por nivel de amplitud (`K_fb = 0`).
5. **`RIVAL_ARX_MIMO`**: modelo ARX MIMO acoplado estándar (`na = 24`, `nb = 24`, `lam_rel = 1e-4`), desplegado en simulación libre desde `y[:100]`.
6. **`FACTORIZED_BIPARTITION_{0,1,2}` y `FACTORIZED_DIAGONAL`** (ablación justa de igual arquitectura y igual dimensión total de estados `nx = 36`):
   - Particiones no triviales `{0}|{1,2}`, `{1}|{0,2}`, `{2}|{0,1}` (subespacio de orden `12` + `24 = 36` estados) y diagonal `{0}|{1}|{2}` (`12+12+12 = 36` estados). Cada bloque incluye exactamente el mismo puerto `QICN_BIDIR_LURE` (`lam_rel = 0.003`), eliminando **únicamente** el acoplamiento cruzado entre particiones.
7. **`NULL_MEAN`**: media constante por canal estimada en `*_train` (referencia para `variance_ratio >= 0.10`).

## 4. Hipótesis prerregistradas, presupuesto \(\alpha = 0.05\) y criterios de decisión

Sea \(\mathcal{L}(M, b)\) el `NRMSE` adimensional medio del bloque externo independiente \(b \in \{1,\dots,9\}\) (promediado sobre `P = 2` períodos y 3 canales). Para cada contraste, la ventaja pareada es \(\Delta(b) = \mathcal{L}(\text{rival}, b) - \mathcal{L}(\text{QICN}, b)\).

| Contraste | Definición de \(\Delta(b)\) | Presupuesto \(\alpha_k\) | Estadístico primario | Cota secundaria (Node Refuerzo D) |
| --- | --- | ---: | --- | --- |
| `H1_I_int_vs_best_bipartition` | \(\min_{\Pi \in \{\Pi_0,\Pi_1,\Pi_2\}} \mathcal{L}(\Pi, b) - \mathcal{L}(\text{QICN}, b)\) | `0.020` | Prueba exacta unilateral de inversión de signos (\(2^9 = 512\)) | `independentBlockInterval` (Hoeffding) + Clopper-Pearson |
| `H2a_nonlinear_vs_linear_pooled` | \(\mathcal{L}(\text{LIN\_POOLED}, b) - \mathcal{L}(\text{QICN}, b)\) | `0.015` | Prueba exacta unilateral de inversión de signos (\(2^9 = 512\)) | `independentBlockInterval` (Hoeffding) + Clopper-Pearson |
| `H2b_nonlinear_vs_linear_balanced` | \(\mathcal{L}(\text{LIN\_BALANCED}, b) - \mathcal{L}(\text{QICN}, b)\) | `0.015` | Prueba exacta unilateral de inversión de signos (\(2^9 = 512\)) | `independentBlockInterval` (Hoeffding) + Clopper-Pearson |

- **Suma familiar verificada**: `0.020 + 0.015 + 0.015 = 0.050`.
- **Nota honesta de potencia previa al descegado**: Con `n = 9` bloques en rango `[-1, 1]`, la cota de Hoeffding no asintótica tiene radio \(\approx 1.01\), por lo que solo efectos extremos superan Hoeffding con `n = 9`; la prueba exacta de inversión de signos (\(p_{\min} = 1/512 = 0.001953 < 0.015\)) tiene potencia exacta con `n = 9`. Ambos estadísticos se reportan textualmente sin omisiones.
- **Reglas de decisión (por contraste)**:
  - **Falsificado en alcance del benchmark (`FALSIFIED_IN_BENCHMARK_SCOPE`)**: \(\bar{\Delta} \le 0\).
  - **Soporte dentro del alcance del benchmark (`SUPPORTS_WITHIN_BENCHMARK_SCOPE_*`)**: \(p_{\mathrm{sign}} \le \alpha_k\), \(\bar{\Delta} > 2 \bar{\hat{\varepsilon}}_{\mathrm{NRMSE}}\), y ventaja positiva en al menos `7/9` bloques (distinguiendo explícitamente si además el límite inferior de Hoeffding neto de \(2\hat{\varepsilon}\) supera cero).
  - **Inconcluso (`INCONCLUSIVE_UNDERPOWERED_OR_NOISE_BOUNDED`)**: \(\bar{\Delta} > 0\) sin cumplir simultáneamente significancia exacta, piso de ruido \(2\hat{\varepsilon}\) y mayoría de bloques.

## 5. Controles negativos obligatorios previos al descegado

Antes de ejecutar la única corrida ciega sobre `*_test`, deben aprobarse `4/4` controles negativos en `test_paso4a_negative_controls.py`:
1. `NC-1_SYNTHETIC_DECOUPLED_CONTROL`: planta sintética de 3 osciladores no lineales desacoplados \(\Rightarrow\) sin falso positivo en `H1`.
2. `NC-2_EQUAL_REPLICA_CONTROL`: réplica idéntica en `*_train` \(\Rightarrow\) diferencia máxima `0.0`.
3. `NC-3_INPUT_PERMUTED_SHAM`: permutación cruzada de entradas en `*_train` \(\Rightarrow\) colapso de `variance_ratio <= 0.10`.
4. `NC-4_TAMPER_DIGEST_CONTROL`: mutación de 1 byte en copia temporal del manifiesto congelado \(\Rightarrow\) rechazo duro (`ValueError`).
