# Síntesis Empírica Cruzada — Paso 4A (Tres Sistemas Físicos Acoplados de Terceros)

- **Fecha**: `2026-11-27`
- **Rama de trabajo aislada**: `exp/paso-4a-external-benchmarks` (sobre `main` consolidado `ad1e793`; cero modificaciones a `release/`, `corpus/`, `artifacts/`, `canonical_core_legacy/`, `*.tex`, `*.pdf`, `*.lean`, `registry/` ni scripts `v1.x`).
- **Estatus epistémico global (inmutable)**:
  - `external_support_certified = false` en las tres campañas.
  - `cn3_cable_cut_sham = NOT_EXERCISED_IN_4A` (benchmarks físicos pasivos de terceros, sin intervención física activa de corte de cable ni réplica viva).
  - Veredictos crudos del canon `v1.0.0` inalterados: `v26 = INTERNAL_DIAGNOSTIC_PASS_SYNTHETIC_ONLY`, `v27/v28/v30 = BLOCKED_MULTIPLE_GATES`, `v31 = BLOCKED_FOUNDATION_FIRST_GATES`, `cn3_erased_history = false`, `H4 = -0.45`, `16` objetivos `EMPIRICAL_OR_PROTOCOL_BOUNDED`.

## 1. Tabla maestra comparativa (evaluaciones ciegas únicas tras sellado SHA-256)

| Campaña | Sistema físico de terceros | Bloques ciegos independientes (`n`) | Controles negativos previos | QICN (NRMSE / `VR`) | Mejor rival lineal acoplado (NRMSE / `VR`) | Mejor rival factorizado limpio (NRMSE / `VR`) | Rival ARX MIMO (NRMSE / `VR`) | Ruido físico empírico \(\bar{\hat{\varepsilon}}\) |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| **4A-1** | **CubeSpec FSM** (espejo piezoeléctrico `3×3`, `6400 Hz`, KU Leuven) | `9` (`3×3`, `P=2` promediado) | `4/4 PASS` | **`9.90%`** / `0.9941` (`0.2204 µm`) | `13.54%` (`BAL`) / `14.77%` (`POOL`) | `66.48%` (`BIPART_0`, `VR=0.564`) | `71.65%` / `0.4914` | `1.70%` (`train P=2`) |
| **4A-2** | **KUKA KR300 R2500 ultra SE** (robot industrial `6-DOF`, dinámica inversa, RPTU) | `17` (`14` archivo + `3` test oficial, `P=2`) | `4/4 PASS` | **`35.21%`** / `0.8687` (`0.738 Nm`) | `56.41%` / `0.7258` | `37.08%` (`BASE\|WRIST`, `VR=0.859`) / `48.30%` (`EVEN\|ODD`, `VR=0.717`) | `57.36%` / `0.7117` | `4.68%` (`18` parejas `train`) |
| **4A-3** | **F-16 Aircraft GVT** (aeronave real `1->3` acelerómetros, `400 Hz`, `4TU`) | `6` (`3` FullMSine + `3` SineSw `108k`) | `4/4 PASS` | **`36.46%`** / `0.8596` | `48.52%` (`BAL`) / `48.72%` (`POOL`) | *`394.5%` SISO `nx=4` confundido* (`VR=-12.76`)* | `73.32%` / `0.4429` | `2.88%` (`train` períodos `2..8`) |

## 2. Mapa consolidado de veredictos prerregistrados (puente Node Refuerzo D, \(\alpha_{\text{fam}} = 0.05\) por campaña)

| Campaña | Contraste | \(\bar{\Delta}\) (NRMSE) | Bloques ganados | \(p\) exacto (sign-flip) | Veredicto crudo Node | Lectura científica honesta |
| --- | --- | ---: | ---: | ---: | --- | --- |
| 4A-1 FSM | `H1_I_int_vs_best_bipartition` | **`+56.51%`** | **`9/9`** | `0.001953` | `SUPPORTS_..._EXACT_SIGN_HOEFFDING_UNDERPOWERED` | **Evidencia física fuerte de no factorización** (igual arquitectura `nx=36`, `VR` cae `0.994 -> 0.564`). |
| 4A-1 FSM | `H2a_nonlinear_vs_linear_pooled` | **`+4.87%`** | **`9/9`** | `0.001953` | `SUPPORTS_..._EXACT_SIGN_HOEFFDING_UNDERPOWERED` | **Limpio**: realimentación Lur'e + PI reduce el RMSE global en `-29.5%` (`0.2204` vs `0.3128 µm`). |
| 4A-1 FSM | `H2b_nonlinear_vs_linear_balanced` | `+3.63%` | `6/9` | `0.037109` | `INCONCLUSIVE_UNDERPOWERED_OR_NOISE_BOUNDED` | **Matiz real**: QICN gana en extremos (`100 mV`, `300 mV`: `6.09%` vs `16.24%`), cede en el punto medio (`200 mV`: `7.09%` vs `5.96%`). |
| 4A-2 KUKA | `H1a_I_int_vs_BASE_WRIST` | `+1.87%` | **`17/17`** | `7.63e-06` | `INCONCLUSIVE_UNDERPOWERED_OR_NOISE_BOUNDED` | **Matiz real**: señal unánime (`17/17`) concentrada en muñeca `J5` (`+9.50%`, \(d=1.55\)), bajo el piso global `2\hat{\varepsilon}=9.35%`. |
| 4A-2 KUKA | `H1b_I_int_vs_CHAIN_CUTS_MIN` | **`+12.95%`** | **`17/17`** | `7.63e-06` | `SUPPORTS_..._EXACT_SIGN_HOEFFDING_UNDERPOWERED` | **Evidencia física fuerte** de acoplamiento de cadena cinemática hombro-codo-muñeca. |
| 4A-2 KUKA | `H2_nonlinear_vs_linear_coupled` | **`+21.20%`** | **`17/17`** | `7.63e-06` | `SUPPORTS_..._EXACT_SIGN_HOEFFDING_UNDERPOWERED` | **Evidencia física fuerte**: Euler-Lagrange + PI supera a lineal y ARX (`56.4%`, `57.4%`) por `> 21%`. |
| 4A-3 F-16 | `H2a_nonlinear_vs_linear_pooled` | **`+12.26%`** | **`6/6`** | `0.015625` | `SUPPORTS_..._EXACT_SIGN_HOEFFDING_UNDERPOWERED` | **Limpio (igual planta `nx=12`)**: generalización *zero-shot* de multisenoidal a barrido senoidal de `108k` pasos. |
| 4A-3 F-16 | `H2b_nonlinear_vs_linear_balanced` | **`+12.06%`** | **`6/6`** | `0.015625` | `SUPPORTS_..._EXACT_SIGN_HOEFFDING_UNDERPOWERED` | **Limpio (igual planta `nx=12`)**: mantiene `31.4%–39.1%` en todo el barrido de fuerza (`13.4–85.7 N`). |
| 4A-3 F-16 | `H1_coupled_sensors_vs_independent_siso`* | `+358.04%` | `6/6` | `0.015625` | `SUPPORTS_..._EXACT_SIGN_HOEFFDING_UNDERPOWERED` | **⚠️ Descartado como evidencia de `H1`**: el rival SISO `nx=4` entró en sobre-ganancia acotada (`VR=-12.76`). |

## 3. Qué se demostró realmente, qué límites aparecieron y qué informa para Paso 4B / `v2.0`

### A. Qué se corroboró empíricamente (en hardware físico real de terceros)
1. **Un mismo núcleo matemático QICN (`BaseCore` + `Paper IX`) funciona en hardware heterogéneo real**: la combinación de planta lineal estrictamente contractiva certificada por Lyapunov (\(q_P < 1\)) con realimentación bidireccional cerrada equipada con proyecciones métricas convexas 1-Lipschitz de Prandtl-Ishlinskii (`paso4a_core.py`) superó a las mejores plantas lineales acopladas de igual orden y al rival `ARX MIMO` en las tres plataformas físicas: espejo espacial piezoeléctrico (`6400 Hz`), manipulador industrial de `1,120 kg` (`10 Hz`) y aeronave F-16 a escala real (`400 Hz`, generalizando *zero-shot* a `271 s` de barridos senoidales libres).
2. **La no factorización (`Paper V`, `I_int`) es medible y cuantificable sin falsos positivos**: `12/12` controles negativos (`4/4` por plataforma) pasaron antes del descegado, incluyendo plantas sintéticas desacopladas/lineales (`NC-1`) donde el pipeline arrojó ventajas nulas o negativas (`-0.0020`, `-0.0003`, `+0.0007`), mientras que en hardware acoplado real detectó pérdidas reales masivas (`+56.51%` en FSM, `+12.95%` en cortes de cadena de KUKA, `+9.50%` en muñeca `J5` de KUKA).

### B. Límites físicos y estadísticos genuinos descubiertos (imprescindibles para honestidad científica y para `v2.0`)
1. **Frontera no contractiva de `BaseCore v1.x` (\(q < 1\))**:
   - En **KUKA KR300**, la dinámica *directa* en lazo abierto (`torques -> ángulos`) es un doble integrador marginalmente inestable (\(|z| = 1\)), fuera del dominio de contracción global estricta \(q < 1\).
   - En **F-16 GVT**, al subir la excitación de `36.9 N` a `73.6–97.7 N`, la no repetibilidad entre períodos salta \(10\times\) (`0.43% -> 5.54%`) por traqueteo/subarmónicos físicos en la holgura de la carga alar (régimen multiestable/no contractivo), y el lazo cerrado SISO sub-ordenado (`nx=4`) puede amplificar sin violar \(\rho(A_{\text{lin}}) < 1\).
   - **Implicación directa para Paso 5 (`v2.0`)**: motiva exactamente la generalización teórica y en Lean más allá de contracción global estricta \(q < 1\) hacia estabilidad entrada-estado / medidas invariantes de Wasserstein / ciclos límite y certificación de pequeña ganancia no lineal cerrada.
2. **Potencia de la cota no asintótica de Hoeffding en muestras físicas finitas**: con `n = 6`, `9` y `17` experimentos independientes en rango `[-1, 1]`, los radios de Hoeffding (`1.26`, `1.01`, `0.74`) exceden cualquier efecto físico realista, mientras que las pruebas exactas de inversión de signos alcanzaron \(p = 1.95 \times 10^{-3}\) (`n=9`), \(p = 7.63 \times 10^{-6}\) (`n=17`) y \(p = 1.56 \times 10^{-2}\) (`n=6`). Para despejar Hoeffding no asintótico en `[-1, 1]` con efectos de `~0.15–0.25` se requieren campañas con `n >= 200` bloques independientes o cotas empíricas de Bernstein sensibles a la varianza.
3. **Intervenciones causales activas (`CN-3` / sham físico) siguen pendientes**: ningún dataset pasivo público ejercita borrado activo de historia ni corte físico de cable con control sham emparejado; eso pertenece al **Paso 4B** (hardware en banco propio o colaboración experimental independiente con atestación externa real).

## 4. Verificación de integridad y no regresión del repositorio

- `node scripts/verify-canonical-integrity.cjs`: **PASS**
- `node scripts/verify-claim-registry.cjs`: **PASS**
- `node scripts/verify-canonical-release.cjs`: **PASS**
- `npm run verify:v1:node`: **PASS** (`9/9`, incluye `test:front-d` `10/10`, `test:hygiene`, `verify:hygiene` `0` errores en `159` archivos portables, cero rutas locales)
- `verify-math-regressions.py`: **PASS** (`38/38`)
- `verify-lean-coverage.py`: **PASS** (`462` objetivos: `41/62/343/16`, `925` declaraciones públicas)
- `verify-prose-sync.py`: **PASS** (`0` errores)

## 5. Índices de expedientes de Paso 4A

- **4A-1 CubeSpec FSM**: [Prerregistro](PASO_4A_1_CUBESPEC_FSM_2026-11-27/PRERREGISTRO_4A_1_CUBESPEC_FSM.md) · [Manifiesto](PASO_4A_1_CUBESPEC_FSM_2026-11-27/FREEZE_MANIFEST_4A_1.json) · [Reporte](PASO_4A_1_CUBESPEC_FSM_2026-11-27/REPORTE_4A_1_CUBESPEC_FSM.md)
- **4A-2 KUKA KR300**: [Prerregistro](PASO_4A_2_KUKA_KR300_2026-11-27/PRERREGISTRO_4A_2_KUKA_KR300.md) · [Manifiesto](PASO_4A_2_KUKA_KR300_2026-11-27/FREEZE_MANIFEST_4A_2.json) · [Reporte](PASO_4A_2_KUKA_KR300_2026-11-27/REPORTE_4A_2_KUKA_KR300.md)
- **4A-3 F-16 GVT**: [Prerregistro](PASO_4A_3_F16_GVT_2026-11-27/PRERREGISTRO_4A_3_F16_GVT.md) · [Manifiesto](PASO_4A_3_F16_GVT_2026-11-27/FREEZE_MANIFEST_4A_3.json) · [Reporte](PASO_4A_3_F16_GVT_2026-11-27/REPORTE_4A_3_F16_GVT.md)
