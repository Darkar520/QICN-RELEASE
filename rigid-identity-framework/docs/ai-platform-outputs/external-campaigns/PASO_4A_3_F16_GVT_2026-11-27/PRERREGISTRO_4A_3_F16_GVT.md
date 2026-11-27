# Prerregistro Etapa 0 — Paso 4A-3: F-16 Aircraft Ground Vibration Test (GVT)

- **Campaign ID**: `PASO_4A_3_F16_GVT_2026-11-27`
- **Estado previo al descegado**: `BLIND_FROZEN_PRE_EVALUATION` (ninguno de los 6 archivos oficiales `*_Validation.csv` ha sido abierto ni utilizado en calibración).
- **Límite epistémico obligatorio**: `external_support_certified = false`, `cn3_cable_cut_sham = NOT_EXERCISED_IN_4A`, veredictos crudos del canon `v1.0.0` inalterados (`v26`: `INTERNAL_DIAGNOSTIC_PASS_SYNTHETIC_ONLY`; `v27/v28/v30`: `BLOCKED_MULTIPLE_GATES`; `v31`: `BLOCKED_FOUNDATION_FIRST_GATES`; `cn3_erased_history = false`; `H4 = -0.45`; `16` objetivos `EMPIRICAL_OR_PROTOCOL_BOUNDED`).

## 1. Fuente física y transición de régimen no lineal

- **Plataforma física**: Aeronave F-16 a escala real (base militar de Saffraanberg, Bélgica; Noël & Schoukens 2017; `4TU.ResearchData` DOI `10.4121/12954911`). Un excitador (shaker) bajo el ala derecha aplica fuerza \(u(t)\) (`N`) y `3` acelerómetros registran `[a1, a2, a3]` a través de la unión riel-T de carga alar (holgura y fricción estructural) a `fs = 400 Hz`, con ventana inicial `n_init = 50`.
- **Archivo sellado**: `f16-gvt/F16GVT_Files.zip` (`148,455,295` bytes, SHA-256 `2278429b1f15f15448e6f101d395a5587d58ac23d32052fd42f8b33a894c0afa`).
- **Observación física estrictamente en entrenamiento (`FullMSine_Level{1,3,5,7}.csv`)**:
  - Caída masiva de amplitud resonante en el modo principal de `7.32 Hz` (`|G| = 0.396` en `12.4 N` \(\to\) `0.120` en `97.7 N`, amortiguamiento no lineal \(3.3\times\)) y ablandamiento de frecuencia (`7.32 -> 7.23 Hz`, `9.18 -> 9.03 Hz`), con diferencia relativa de FRF de **`90.16%`** en la banda `5–10 Hz`.
  - No repetibilidad física entre períodos estacionarios (`2..8`): salta de `0.43%–0.74%` en `L1/L3` a **`4.80%–5.54%`** en `L5/L7` (traqueteo físico subarmónico por holgura; media \(\bar{\hat{\varepsilon}}_{\mathrm{NRMSE}} = 2.88\%\), umbral \(2\bar{\hat{\varepsilon}} = 5.76\%\)).

## 2. Protocolo ciego y reutilización exacta del motor QICN (`paso4a_core.py`)

- **Entrenamiento**: exclusivamente `FullMSine_Level{1,3,5,7}.csv` (`28` períodos estacionarios de `8,192` muestras).
- **Evaluación ciega oficial (`n = 6` experimentos físicos independientes)**:
  - `FullMSine_Level{2,4,6}_Validation.csv` (`3` niveles de fuerza de bajo-medio a alto, evaluados sobre períodos `2..8` promediados en `1` bloque por experimento).
  - `SineSw_Level{2,4,6}_Validation.csv` (`3` barridos senoidales no estacionarios de `108,477` muestras = `271 s` de simulación libre continua, forma de onda nunca vista en entrenamiento!).
- **Modelos congelados**:
  1. **`QICN_BIDIR_LURE`**: exactamente el mismo motor `paso4a_core.py` de CubeSpec FSM (`q = 30`, `nx = 12`, planta contractiva por subespacio de McKelvey con certificación de Lyapunov discreta + puerto bidireccional Lur'e causal con proyecciones convexas Prandtl-Ishlinskii `radii_y = [0.15, 0.45, 1.0, 2.0]` y envolvente vibracional contractiva `gamma_env = 0.01`, `lam_rel = 0.01`).
  2. **`EQUAL_REPLICA`**: duplicado determinista (`R = 0`).
  3. **`RIVAL_LINEAR_POOLED`**: idéntica planta lineal contractiva `nx = 12` (`K_fb = 0`, BLA ponderada por energía).
  4. **`RIVAL_LINEAR_BALANCED`**: idéntica planta lineal contractiva `nx = 12` (`K_fb = 0`, BLA balanceada por nivel de fuerza).
  5. **`RIVAL_LINEAR_LOW_FORCE`**: idéntica planta lineal contractiva entrenada solo en el régimen lineal bajo (`Level 1`, `12.4 N`, diagnóstico de ruptura lineal \(\to\) no lineal).
  6. **`FACTORIZED_INDEPENDENT_SENSORS`** (`{a1}|{a2}|{a3}`): 3 subsistemas SISO `QICN_BIDIR_LURE` independientes (`nx = 4` cada uno \(\Rightarrow\) misma dimensión total `nx = 12`, cortando la realimentación cruzada ala \(\leftrightarrow\) carga útil).
  7. **`RIVAL_ARX_MIMO`** (`na = 16, nb = 16, lam_rel = 1e-4`) y **`NULL_MEAN`**.

## 3. Hipótesis prerregistradas y presupuesto familiar \(\alpha = 0.05\)

Con `n = 6` experimentos independientes, la prueba exacta de inversión de signos tiene \(2^6 = 64\) configuraciones (\(p_{\min} = 1/64 = 0.015625\)). Cada presupuesto \(\alpha_k > 1/64\):

| Contraste | Definición de \(\Delta(b)\) (NRMSE) | \(\alpha_k\) | Estadístico |
| --- | --- | ---: | --- |
| `H2a_nonlinear_vs_linear_pooled` | \(\mathcal{L}(\text{LIN\_POOLED}, b) - \mathcal{L}(\text{QICN}, b)\) | `0.017` | Sign-flip exacto (`2^6`) + puente Node |
| `H2b_nonlinear_vs_linear_balanced` | \(\mathcal{L}(\text{LIN\_BALANCED}, b) - \mathcal{L}(\text{QICN}, b)\) | `0.017` | Sign-flip exacto (`2^6`) + puente Node |
| `H1_coupled_sensors_vs_independent_siso` | \(\mathcal{L}(\text{SISO\_INDEP}, b) - \mathcal{L}(\text{QICN}, b)\) | `0.016` | Sign-flip exacto (`2^6`) + puente Node |

- **Controles negativos obligatorios (`4/4` previos al descegado)**: `NC-1` planta lineal sintética pura (sin falso positivo no lineal), `NC-2` réplica exacta en entrenamiento, `NC-3` sham de entrada invertida en tiempo, `NC-4` rechazo de alteración de 1 byte del manifiesto SHA-256.
