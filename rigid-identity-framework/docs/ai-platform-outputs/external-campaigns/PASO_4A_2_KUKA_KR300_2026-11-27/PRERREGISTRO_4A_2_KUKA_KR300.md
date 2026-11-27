# Prerregistro Etapa 0 — Paso 4A-2: Robot Industrial KUKA KR300 R2500 ultra SE

- **Campaign ID**: `PASO_4A_2_KUKA_KR300_2026-11-27`
- **Estado previo al descegado**: `BLIND_FROZEN_PRE_EVALUATION` (ni las `14` parejas reservadas del archivo ni las `3` parejas oficiales `u_test/y_test` han sido inspeccionadas o usadas para calibración).
- **Límite epistémico obligatorio**: `external_support_certified = false`, `cn3_cable_cut_sham = NOT_EXERCISED_IN_4A`, veredictos crudos del canon `v1.0.0` inalterados (`v26`: `INTERNAL_DIAGNOSTIC_PASS_SYNTHETIC_ONLY`; `v27/v28/v30`: `BLOCKED_MULTIPLE_GATES`; `v31`: `BLOCKED_FOUNDATION_FIRST_GATES`; `cn3_erased_history = false`; `H4 = -0.45`; `16` objetivos `EMPIRICAL_OR_PROTOCOL_BOUNDED`).

## 1. Fuente física y alcance del dominio contractivo BaseCore

- **Plataforma física**: Robot industrial KUKA KR300 R2500 ultra SE de 6 grados de libertad (`1,120 kg`, alcance `2,500 mm`, carga nominal `300 kg`, RPTU Kaiserslautern, Weigand et al.).
- **Archivo fuente**: `Robot_Identification_Benchmark_Without_Raw_Data.rar` (`12,717,003` bytes, SHA-256 `909523da90cc341257059faa6dd1fa18ffc64245df3191ea0014da0fb3c19bca`) → archivo interno `inverse_identification_without_raw_data.mat` (`fs = 10 Hz`, `K = 606` muestras por corrida, `n_init = 20`).
- **Delimitación física explícita (`v1.x` vs `v2.0`)**:
  - La dinámica **directa en lazo abierto** (`torques -> ángulos`) de un manipulador rígido es un **doble integrador** con polos en \(|z| = 1\) (fuera del dominio estrictamente contractivo \(q < 1\) de BaseCore; se documenta como frontera real para `v2.0`).
  - La dinámica **inversa** (`[q, dq, ddq]` en `deg, deg/s, deg/s^2` \(\mapsto\) `torques` de motor `tau_1..6` en `Nm`) es una aplicación estrictamente contractiva con memoria de holgura/histéresis en reductores y acoplamiento físico de Euler-Lagrange (\(M(q)\ddot{q} + C(q,\dot{q})\dot{q} + g(q) + f_{\mathrm{fric/backlash}}\)).

## 2. Partición ciega de alta potencia estadística (`n = 17` trayectorias independientes)

El archivo contiene `32` trayectorias físicas completas emparejadas en `train` (`2` repeticiones por trayectoria, correlación angular `> 0.995`) más `3` trayectorias emparejadas en `u_test/y_test` (`3,636` muestras = `6` corridas):
- **Conjunto de entrenamiento y diseño (18 parejas = 36 corridas, índices `0..35`)**:
  - Calibración interna realizada únicamente en parejas `0..11 -> 12..17`.
  - Ajuste final de todos los modelos congelados sobre las `18` parejas (`36` corridas).
  - **Ruido físico de repetibilidad empírico \(\hat{\varepsilon}\)** estimado únicamente de las `18` parejas de entrenamiento (\(\Delta\tau/\sqrt{2}\)): `[2.77%, 4.80%, 10.83%, 7.53%, 8.14%, 8.74%]` → media \(\bar{\hat{\varepsilon}}_{\mathrm{NRMSE}} = 7.14\%\) (deriva térmica/fricción real del robot).
- **Conjunto ciego de evaluación (`n = 17` bloques externos independientes = `34` corridas físicas)**:
  - `14` parejas nunca tocadas del archivo (`36..61, 63..64`) + `3` parejas oficiales de `u_test/y_test`.
  - Las `2` repeticiones físicas de cada trayectoria se promedian en **un único puntaje de bloque** (cero pseudorreplicación). Se reportan tanto el total `n = 17` como el subconjunto oficial `n = 3` por separado.

## 3. Modelos congelados (arquitectura anidada justa)

1. **`QICN_NESTED_COUPLED`**:
   - **Etapa 1 (dinámica local por articulación)**: proyección métrica convexa 1-Lipschitz Prandtl-Ishlinskii (`radii = [0.01, 0.04, 0.12, 0.35] rad`, holgura de reductores), fricción Lipschitz `tanh`, filtros exponenciales estrictamente contractivos \(\alpha \in \{0.50, 0.85\}\) (\(q_{\mathrm{cert}} = 0.85 < 1\)) y base local Nyström RBF (`M_local = 180`, `lam_rel = 1e-3`).
   - **Etapa 2 (acoplamiento residual físico de Euler-Lagrange)**: armónicos trigonométricos de cadena cinemática \(\sin/\cos(q_i \pm q_k)\), acoplamiento inercial \(M_{ij}(q)\ddot{q}_j\), Coriolis acotado y Nyström RBF acoplado (`M_rbf = 300`, `lam_cross = 1e-2`) sobre el residuo de Etapa 1 para el conjunto completo `{0,1,2,3,4,5}`.
2. **`EQUAL_REPLICA`**: duplicado determinista (`R = 0`).
3. **`FACTORIZED_BASE_WRIST` (`{0,1,2}|{3,4,5}`)**: idéntica Etapa 1 + idéntica Etapa 2 restringida estrictamente dentro de base y dentro de muñeca (corta únicamente acoplamiento base \(\leftrightarrow\) muñeca).
4. **`FACTORIZED_EVEN_ODD` (`{0,2,4}|{1,3,5}`)**: idéntica Etapa 1 + idéntica Etapa 2 cortando eslabones adyacentes de la cadena cinemática.
5. **`FACTORIZED_DIAGONAL` (`{0}|{1}|{2}|{3}|{4}|{5}`)**: únicamente Etapa 1 (cero acoplamiento entre articulaciones).
6. **`RIVAL_LINEAR_COUPLED`**: modelo lineal MIMO acoplado con la misma memoria contractiva \(\alpha \in \{0.50, 0.85\}\) (`lam_rel = 1e-4`).
7. **`RIVAL_ARX_MIMO`**: ARX MIMO acoplado estándar (`na = 6`, `nb = 6`, `lam_rel = 1e-3`) en simulación libre desde `y[:20]`.
8. **`NULL_MEAN`**: media constante de entrenamiento por articulación.

## 4. Hipótesis prerregistradas y presupuesto familiar \(\alpha = 0.05\)

| Contraste | Definición de \(\Delta(b)\) (NRMSE por trayectoria) | \(\alpha_k\) | Prueba primaria (`2^17 = 131,072`) |
| --- | --- | ---: | --- |
| `H1a_I_int_vs_BASE_WRIST` | \(\mathcal{L}(\text{BASE|WRIST}, b) - \mathcal{L}(\text{QICN}, b)\) | `0.015` | Inversión exacta de signos + puente Node Refuerzo D |
| `H1b_I_int_vs_CHAIN_CUTS_MIN` | \(\min(\mathcal{L}(\text{EVEN|ODD}, b), \mathcal{L}(\text{DIAG}, b)) - \mathcal{L}(\text{QICN}, b)\) | `0.015` | Inversión exacta de signos + puente Node Refuerzo D |
| `H2_nonlinear_vs_linear_coupled` | \(\mathcal{L}(\text{LIN\_COUPLED}, b) - \mathcal{L}(\text{QICN}, b)\) | `0.020` | Inversión exacta de signos + puente Node Refuerzo D |

Nota honesta previa al descegado: el piso físico de repetibilidad térmica es alto (\(\bar{\hat{\varepsilon}} = 7.14\%\), \(2\bar{\hat{\varepsilon}} = 14.27\%\)); si `H1a` o `H1b` muestran ganancia sistemática (`p <= alpha`) pero menor que \(2\bar{\hat{\varepsilon}}\) en el promedio de 6 articulaciones, el puente Node los clasificará honestamente como `INCONCLUSIVE_UNDERPOWERED_OR_NOISE_BOUNDED` sin alterar las reglas.
