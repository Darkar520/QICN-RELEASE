# Veta 1 · Carga ruidosa, reversas y el integrador M3

BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false

[Prerregistro](PRERREGISTRO_ETAPA_0.md) · [M4 en Lean](../../../../lean/QICNLeanV2/NoisyM4Identifiability.lean) · [Pausas y reversas en Lean](../../../../lean/QICNLeanV2/MultiRateSeparation.lean) · [Modelos](../../../../scripts/paso4b/m3_emps_integrator_models.py) · [Experimentos](../../../../scripts/paso4b/run_veta1_experiments.py) · [Controles](../../../../scripts/paso4b/test_veta1_research.py)

## Qué significa en lenguaje claro

**Cuánto pesa cada umbral.** Al invertir la dirección del movimiento, algunos elementos dejan de desplazarse antes que otros. En un gráfico de fuerza frente a desplazamiento se ven cambios de pendiente. Para medir uno se comparan tres lecturas. Si están demasiado juntas, el ruido domina la resta. Si están demasiado separadas, se mezcla el siguiente cambio. Con la separación conocida se puede elegir el mayor paso que sigue aislando el umbral. Dos bancos distintos pueden producir exactamente el mismo registro perturbado aun consultando toda la curva de carga positiva.

**Qué revela una pausa.** Un stop ideal conserva su estado cuando el mando permanece quieto. Un rival con fuga pierde memoria durante la espera. Una sola lectura puede ocultar esa diferencia. Dos lecturas, una antes y otra después, obligan a cometer un error. Un acumulador sin fuga también pasa esta prueba. La siguiente prueba invierte el movimiento solo lo suficiente para borrar un canal y conservar otro. En dos visitas a la misma posición se obtienen fuerzas diferentes. Un modelo que dependa solo de la posición queda descartado.

**Qué se comprobó sobre EMPS.** M3 estima el movimiento sin añadir un resorte. Usa 32 observaciones iniciales y sigue por su cuenta. El balance de energía comprueba cada paso y el observador reduce la energía del error en el par ideal de planta y observador. Incluso un pequeño error persistente de velocidad puede acumular mucho error de posición. El archivo oficial no estaba montado. Se verificó el recorrido completo de carga, ajuste, inferencia y bloqueo con una adquisición artificial. No se midió el rendimiento de M3 sobre EMPS real. En un ensayo independiente con una aleación real, los stops redujeron el error frente al ajuste afín, pero ambos fallaron frente a la referencia de varianza del segmento final.

## Alcance formal y controles de borde

### A1 · Curvatura en tres lecturas

`load` proyecta la carga de M4. Para u unitario, e ortogonal y centro τ, `separated` exige en cada canal ajeno al peso objetivo

`Δ |⟨cᵢ,u⟩| ≤ abs(abs(⟨cᵢ,e+τu⟩) − rᵢ)`.

Con e=0 se obtiene la separación de los quiebres radiales activos. Un eje oblicuo que tenga un quiebre en τ contamina la sonda radial. En ese caso se usa el desplazamiento transversal de M4. `gap_formula` da la identidad sin ruido incluyendo el contacto 0<h≤min(τ,Δ). `weightEstimate` aplica (2y₀−y₋−y₊)/h. Las dos ramas de reversa se combinan por semisuma negativa, de modo que el error por muestra permanece ≤ε (`branch_noise`). `stencil_error`, `stencil_sharp` y `noisy_second_difference_recovers_canonicalWeight` dan 4ε/h y el patrón extremo (−ε,+ε,−ε). Unidades de fuerza por desplazamiento. `step_optimum` permite h=Δ si Δ≤τ. Si se exige desigualdad estricta se obtiene un ínfimo al aproximarse. Para soporte, `noisy_zonotope_support_recovers_axisYieldForce` da 2ε/h en la vecindad aislada del teorema M4, en fuerza de eje.

`reversePort`, `port_residual`, `imperfect_reversal` y `shortfall` acotan el sesgo en carga por Σ|αᵢ|‖cᵢ‖δᵢ si ambas preparaciones difieren de las saturadas en ≤δᵢ. Por componente se puede tomar la parte positiva de 2rᵢ menos la amplitud proyectada, aplicando simetría al pulso negativo. Basta saturar en proyección en todos los canales. Una norma grande en una dirección perpendicular no lo garantiza.

`loadA`, `loadB`, `weightA`, `weightB`, `uniform_collision` y `noisy_m4_minimax_lower_bound` construyen bancos escalares con pesos (0,8,0) y (6,0,4) en unidades ε/Δ a radios Δ,2Δ,3Δ. Las curvas difieren en ≤2ε para todo t≥0. La curva media es posible con ambos bancos. Cualquier estimador paga ≥4ε/Δ en uno de ellos. Esto alcanza la cota de la sonda al contacto para esa clase de información. Para las dos ramas crudas `raw_branches_lower_bound` da otro piso ε/(2Δ) sin reclamar optimalidad. `ce_v1_step_exceeds_gap_merges_thresholds` da cero al tocar y 10/3 al cruzar. `ce_v1_undersaturated_reversal_biases_loading` da −1/2 y +1/2 donde la carga ideal es cero.

### A2 · Intervenciones que separan clases

`stopRollout_stutter_invariance` y `coupled_stutter_invariance` conservan memoria y puerto para cualquier número de repeticiones. `multirate_pause_separation_vs_leaky` da error en el extremo ≥r−Bρ^K y límite r para lectura objetivo r>0, B=C‖z₀‖ y contracción por 0≤ρ<1 respecto del origen. `pause_threshold`, `firstPause` y `firstPause_spec` caracterizan el mínimo entero con Bρ^K≤r−m. Es cero si B≤r−m, uno si B>r−m y ρ=0 y, en otro caso, el techo de log((r−m)/B)/log(ρ). La prueba usa el mínimo natural, evitando redondeos. `two_time_margin` da r(1−ρ^K)/(1+ρ^K) para el máximo en ambos extremos de una salida geométrica. `ce_v1_single_rate_no_pause_matches_leaky` y `ce_v1_pause_only_evaded_by_persistent_integrator` exhiben los empates. Una homotopía suave arbitraria que no pierda memoria no satisface por definición estas restricciones.

`initialise`, `descending_steps` y `return_point` justifican saturación, división de un descenso y retorno tras una subexcursión. `graded_reversal` aplica el resultado M4 a la excursión intermedia aislada, borrando toda variación inicial del primer canal y conservando una separación posible 2t−A del segundo. El pulso inicial completo sí fija ambos canales. `down`, `nested` y `nested_gap` miden la diferencia a igual posición al regresar B=min(2s,A−2s). `static_reversal_margin` y `accumulator_reversal_margin` dan α₁B/2 incluso para un acumulador con lectura posterior arbitraria. Con 0<s<t, 2s<A<2t y pesos positivos a,b, `rpmMargin`, `rpmMargin_pos` y `selective_erasure_rpm_separation` dan

`min(a s (A−2s)/A, b (2t−A)/2) > 0`.

Se observan profundidades 0,2s,A,2t. Hasta A el stop rival tiene respuesta afín, o ya se saturó y permanece constante después. El margen probado es una cota inferior para una lectura afín de un stop, sin afirmar que sea el óptimo de todas las clases o que excluya una GRU.

## Reproducción y custodia

Desde el marco interior, con Python, NumPy y SciPy, sin JAX para estos programas.

```sh
python -B scripts/paso4b/test_veta1_research.py
python -B scripts/paso4b/run_veta1_experiments.py --dry-run
curl --fail --location 'https://zenodo.org/records/15396379/files/Fig_1-NiTi_experiment.txt?download=1' -o "$SMA_FILE"
python -B scripts/paso4b/run_veta1_experiments.py --dry-run --sma-file "$SMA_FILE"
```

Definir SMA_FILE fuera del repositorio. Para el archivo oficial usar `--emps-zip` o `QICN_EMPS_DATA_DIR` apuntando al directorio de EMPS.zip. Comando PowerShell único desde rigid-identity-framework para el montaje solicitado. Se compone la ruta desde la unidad, sin fijar un directorio personal. El contrato del envoltorio se tomó de test-phase1a-sensors.cjs. No se ejecutó el envoltorio en Linux.

```powershell
& (Join-Path (Get-PSDrive E).Root 'QICN-PRESERVACION\tools\qicn-jax.ps1') -Owner 'veta1-emps' -WorkDir (Get-Location).Path -Command ('python -B scripts\paso4b\run_veta1_experiments.py --emps-zip "' + (Join-Path (Get-PSDrive E).Root 'QICN-EXTERNAL-DATA\hysteresis-benchmarks\EMPS.zip') + '"')
```

Una ruta suministrada inválida se rechaza. El SHA-256 exigido antes de leer MAT es `f0e575c2aba2cb1e236516eefb17674b7e1e4a28de6bfcdc5b5ad68193ef9f59`. La fuente es [Janot, Gautier y Brunot](https://www.nonlinearbenchmark.org/benchmarks/emps). El estado externo es `DEFERRED_EXTERNAL_ARCHIVE_NOT_MOUNTED`. No se descargó ni redistribuyó EMPS. En [Camino 1C](../../external-campaigns/CAMINO1C_CLOSED_LOOP_STOP_2026-11-30/EJECUCION_CAMINO1C.md) se congelaron siete resultados integrados. Dos fallan VR>0.50, así que la compuerta permanece `BLOCKED_EMPS_IN_DISTRIBUTION` incluso si pasasen las nuevas filas. `NO_POSITION_INTEGRATOR_CERTIFIED` sigue vigente. No existen resultados de pulsos congelados para estas siete familias en esa campaña. El archivo artificial contiene una entrada de pulsos deliberadamente ilegible.

La ejecución de referencia usa Python 3.14.4, NumPy 2.3.5 y SciPy 1.18.1 en CPU con un hilo BLAS. El JSON con NiTi se reprodujo dos veces byte a byte con SHA-256 `883d9bb30b6e4d3835a088c2590b974c51215a7d31c37f8d09a343ab1c79cd35`. Sin NiTi, `ecaba7b42e06c8e896f60f41c32b3f3fc32bc0872f4ffcc9681fc05764794c13`. También hubo igualdad entre dos ejecuciones en Python 3.11.18, NumPy 2.2.6 y SciPy 1.15.3 con SHA-256 `8d0a61fdd248f375e58a92d2d301c640fdd503f4d29b01e375eb836f62179691`. No se exige igualdad entre entornos numéricos diferentes.

## M3 · synthetic_integrator_dry_run

Se genera una trayectoria triangular modulada de 24 841 muestras, con tres radios 0.04,0.12,0.28 y un cuarto stop estrecho de radio 0.002 como aproximación a fricción de Coulomb. Se obtiene la fuerza por dinámica inversa y se reintegra la planta con el operador proximal. La solución refleja el signo del movimiento, ordena los puntos de quiebre alcanzables y resuelve exactamente la recta activa. No hay tolerancia iterativa. Para cada paso se comprueban la ecuación, la caja y ΔE ≤ fd−Dd²−Σαᵢ(Δmᵢ)²/2. La energía es (v²+Σαᵢmᵢ²)/2. En el par ideal se comprueba además el descenso de la energía de error con resorte proporcional 0.8 y corrección de velocidad 0.7. Para datos medidos se contabiliza el trabajo de la discrepancia de medición respecto a la planta de referencia. Un defecto distinto de cero impide interpretar el balance corregido como descenso libre.

Usamos vir como entrada y qm como posición. Para pronosticar el índice i se usa el mando i−1. Ajuste [18000,21500) y validación [21500,24841), 32 muestras de prefijo y 3309 puntuadas. No se leen objetivos futuros en inferencia. El ajuste suma ecuaciones consecutivas para eliminar la velocidad inicial. Un piloto lineal restringido común estima ganancias y amortiguación. La calibración M4 agrupa recorridos monotónicos de sentidos opuestos, interpola en semidistancia y estima la semidiferencia de puertos con medianas antes de aplicar la plantilla centrada. Se usan radios 1 %, 3 % y 7 % del rango de entrenamiento, h=0.45 veces la mínima separación al origen o entre radios. Es una aproximación sobre curvas observadas, sin garantía de preparación ideal. Si faltan ramas se señala la ausencia y se impide la admisión. Doce actualizaciones proyectadas comunes con paso 0.95/‖X‖₂² desde M4 o inicio uniforme en [0,0.7]. El piloto y la calibración usan solo entrenamiento.

El predictor de tres canales cuenta 11 parámetros incluyendo radios, fuerza afín, D y dos ganancias de observador. Cota conservadora 315 operaciones en libre y 730 con auditoría de prefijo, incluida planta sombra, cero taps compartidos. Cada producto, suma, comparación o división cuenta una operación. Se cargan hasta k² comparaciones de ordenación, 58k+132 por predictor y 64+12k adicionales para la desigualdad incremental. La prueba contrafactual repite la inferencia fuera de línea. VR=1−MSE/varianza poblacional del sufijo, NRMSE=RMSE/desviación de ajuste. Error terminal y RMSE en unidades de posición. Sesgo y RMS de error de incremento en posición por muestra. El error cuadrático de ajuste pertenece a la ecuación inversa.

La inicialización M4 es determinista y su resultado se repite en las tres semillas. Su VR 0.6003254912449008 supera las tres inicializaciones aleatorias en este registro. El error terminal sigue siendo apreciable. Una sola trayectoria sintética no proporciona replicación independiente.

### Referencia histórica de Camino 1C · ventana completa, sin pulsos

| model | nrmse | vr_percent |
|---|---|---|
| LINEAR_SS | 0.119729 | 98.655 |
| QICN_stop_cl | 0.485402 | 77.897 |
| QICN_stop_ff | 0.471146 | 79.176 |
| QICN_stop_ff_matched | 0.272684 | 93.024 |
| R_gru | 1.259447 | -48.805 |
| R_leaky | 0.168769 | 97.328 |
| R_narx | 0.877917 | 27.695 |

### M3 · sufijo del ensayo artificial

| seed | mode | vr | nrmse | rmse | terminal | mean_increment | rms_increment |
|---|---|---|---|---|---|---|---|
| 101 | M4 | 0.6003254912449008 | 0.6319907532211564 | 0.728411035034482 | -1.2539312271371152 | -0.0003792665294623946 | 0.002293231560798534 |
| 101 | random | 0.557817427650579 | 0.6647499450058537 | 0.7661681646651971 | -1.3227450702411365 | -0.000400033440800876 | 0.0040094189721188705 |
| 271 | M4 | 0.6003254912449008 | 0.6319907532211564 | 0.728411035034482 | -1.2539312271371152 | -0.0003792665294623946 | 0.002293231560798534 |
| 271 | random | 0.3829316500521487 | 0.7852792735614901 | 0.9050861670532789 | -1.5539054906595229 | -0.00046873080081057036 | 0.008840165545389899 |
| 811 | M4 | 0.6003254912449008 | 0.6319907532211564 | 0.728411035034482 | -1.2539312271371152 | -0.0003792665294623946 | 0.002293231560798534 |
| 811 | random | 0.42238677650602874 | 0.759759366242624 | 0.8756727903394991 | -1.503211502739569 | -0.00045352671538937826 | 0.007783087295217288 |

### M3 · trazabilidad de ajuste

| seed | mode | reversal_legs | structured_available | init | weights | training_mse | gain | bias | damping | r |
|---|---|---|---|---|---|---|---|---|---|---|
| 101 | M4 | [22, 22] | True | [0.7977763394859095, 0.0, 0.0] | [0.8205134204151232, 0.07001479459652049, 0.15253856954235298] | 2.363927357041119e-05 | 0.9195922306449164 | -9.25880010182456e-05 | 0.1920355997735983 | [0.040000000000000036, 0.1200000000000001, 0.28000000000000025] |
| 101 | random | [22, 22] | True | [0.6604727539273877, 0.2515947233391012, 0.5493637883789839] | [0.6124783488434997, 0.0991462492975468, 0.16928262985259757] | 5.054963440227846e-05 | 0.9195922306449164 | -9.25880010182456e-05 | 0.1920355997735983 | [0.040000000000000036, 0.1200000000000001, 0.28000000000000025] |
| 271 | M4 | [22, 22] | True | [0.7977763394859095, 0.0, 0.0] | [0.8205134204151232, 0.07001479459652049, 0.15253856954235298] | 2.363927357041119e-05 | 0.9195922306449164 | -9.25880010182456e-05 | 0.1920355997735983 | [0.040000000000000036, 0.1200000000000001, 0.28000000000000025] |
| 271 | random | [22, 22] | True | [0.5473856542934538, 0.5923793500455253, 0.4218907062326312] | [0.48765995660433226, 0.41341304640515075, 0.05117025288647677] | 0.0001084793873179491 | 0.9195922306449164 | -9.25880010182456e-05 | 0.1920355997735983 | [0.040000000000000036, 0.1200000000000001, 0.28000000000000025] |
| 811 | M4 | [22, 22] | True | [0.7977763394859095, 0.0, 0.0] | [0.8205134204151232, 0.07001479459652049, 0.15253856954235298] | 2.363927357041119e-05 | 0.9195922306449164 | -9.25880010182456e-05 | 0.1920355997735983 | [0.040000000000000036, 0.1200000000000001, 0.28000000000000025] |
| 811 | random | [22, 22] | True | [0.5514259419837266, 0.4255247893506866, 0.12377973660864348] | [0.535221876672111, 0.38004894644367754, 0.058873396195610765] | 9.353275455225825e-05 | 0.9195922306449164 | -9.25880010182456e-05 | 0.1920355997735983 | [0.040000000000000036, 0.1200000000000001, 0.28000000000000025] |

### M3 · monitores de la predicción

| seed | mode | proximal_abs | passivity_excess | observer_excess | measurement_defect |
|---|---|---|---|---|---|
| 101 | M4 | 1.3877787807814457e-16 | 1.951563910473908e-18 | 6.7220534694101275e-18 | 0.22912530178928486 |
| 101 | random | 1.6653345369377348e-16 | 5.637851296924623e-18 | 6.938893903907228e-18 | 0.253255517119734 |
| 271 | M4 | 1.3877787807814457e-16 | 1.951563910473908e-18 | 6.7220534694101275e-18 | 0.22912530178928486 |
| 271 | random | 1.1102230246251565e-16 | 6.505213034913027e-19 | 8.673617379884035e-18 | 0.3480166033323622 |
| 811 | M4 | 1.3877787807814457e-16 | 1.951563910473908e-18 | 6.7220534694101275e-18 | 0.22912530178928486 |
| 811 | random | 1.5780562620526517e-16 | 1.0842021724855044e-18 | 8.673617379884035e-18 | 0.3273885443496272 |

En las 24 840 transiciones de la pareja ideal, los máximos de residuo absoluto, exceso pasivo y exceso de Lyapunov fueron [1.682681771697503e-16, -0.0001596111351585541, 1.0524384369634682e-19]. Un exceso negativo indica holgura. Tolerancia 1e−11. SHA-256 del ZIP sintético generado en memoria `4314151a1a7f839501872f6ca0ea1044f22efb758298f265dd8f8e85ebd53587`.

## Experimento 1 · internal_synthetic_controlled_experiment

Para la plantilla se usaron radios 1,2,3, pesos 6,1,4 y pulsos opuestos de magnitud 7. Dos errores uniformes independientes de amplitud ε por lectura. Se informa valor absoluto, sesgo sin ruido, adversario alternado y soporte. Los términos de margen minimax usan un par distinto, evaluado además en 401 puntos. A paso 1.5 se registra la fórmula nominal fuera de su dominio válido. Las diferencias en las últimas cifras reflejan float64. Para el sesgo por pulsos cortos se recorrieron 65 estados por 65 consultas, radio uno, más el par de lecturas a estados extremos [-0.5, 0.5].

La prueba de ajuste usa seis stops sobre dos ejes unitarios oblicuos (1,0) y (0.6,0.8), tres radios por eje y pesos (0.7,1.1,0.4,0.8,0.3,1.2). Las consultas duales aíslan un eje a la vez, con paso 0.8. Ambos ajustes usan las mismas 80 consultas ruidosas y 64 nuevas para medir RMSE por componente, doce pasos proyectados idénticos. La calibración estructurada requiere 18 lecturas combinadas adicionales que el inicio aleatorio ignora. No se equipara el coste de adquisición de la inicialización. Se computan 24 escalares y una cota de 110 operaciones para un paso de banco. M4 obtuvo menor RMSE en 12 de 12 comparaciones. Es un problema controlado con ejes y umbrales conocidos. La semilla 271 no reproduce el objetivo ni la distribución de Ruta A.

### Ruido · lecturas y pesos

| seed | eps | h | valid | bias | error | upper | worst | support_error | support_bound | midpoint_residual | minimax_floor | midpoint_risk |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 101 | 0.0 | 0.25 | True | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 |
| 101 | 0.0 | 0.5 | True | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 |
| 101 | 0.0 | 1.0 | True | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 |
| 101 | 0.0 | 1.5 | False | 3.333333333333332 | 3.333333333333332 | 0.0 | 3.333333333333332 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 |
| 101 | 0.0001 | 0.25 | True | 0.0 | 0.00012260508462702546 | 0.0016 | 0.001599999999996271 | 0.0007999999999981355 | 0.0008 | 0.00010000000000000005 | 0.0004 | 0.0004000000000000002 |
| 101 | 0.0001 | 0.5 | True | 0.0 | 9.388420173905843e-05 | 0.0008 | 0.0007999999999981355 | 0.00039999999999906777 | 0.0004 | 0.00010000000000000005 | 0.0004 | 0.0004000000000000002 |
| 101 | 0.0001 | 1.0 | True | 0.0 | 9.259800260608131e-05 | 0.0004 | 0.00039999999999906777 | 0.00019999999999953388 | 0.0002 | 0.00010000000000000005 | 0.0004 | 0.0004000000000000002 |
| 101 | 0.0001 | 1.5 | False | 3.333333333333332 | 3.3333448079112404 | 0.0002666666666666667 | 3.3336000000000006 | 0.0001333333333306541 | 0.00013333333333333334 | 0.00010000000000000005 | 0.0004 | 0.0004000000000000002 |
| 101 | 0.001 | 0.25 | True | 0.0 | 0.0032966849560693845 | 0.016 | 0.016000000000005343 | 0.008000000000002672 | 0.008 | 0.0010000000000000009 | 0.004 | 0.0040000000000000036 |
| 101 | 0.001 | 0.5 | True | 0.0 | 0.0013420587969434905 | 0.008 | 0.008000000000002672 | 0.003999999999997783 | 0.004 | 0.0010000000000000009 | 0.004 | 0.0040000000000000036 |
| 101 | 0.001 | 1.0 | True | 0.0 | 0.001058361294806076 | 0.004 | 0.004000000000001336 | 0.0020000000000024443 | 0.002 | 0.0010000000000000009 | 0.004 | 0.0040000000000000036 |
| 101 | 0.001 | 1.5 | False | 3.333333333333332 | 3.333578759004176 | 0.0026666666666666666 | 3.336000000000002 | 0.0013333333333349628 | 0.0013333333333333333 | 0.0010000000000000009 | 0.004 | 0.0040000000000000036 |
| 101 | 0.01 | 0.25 | True | 0.0 | 0.026890937820226668 | 0.16 | 0.1600000000000108 | 0.0799999999999983 | 0.08 | 0.010000000000000009 | 0.04 | 0.04000000000000006 |
| 101 | 0.01 | 0.5 | True | 0.0 | 0.021766274168442123 | 0.08 | 0.0800000000000054 | 0.03999999999999915 | 0.04 | 0.010000000000000009 | 0.04 | 0.04000000000000006 |
| 101 | 0.01 | 1.0 | True | 0.0 | 0.010532296751392778 | 0.04 | 0.0400000000000027 | 0.020000000000003126 | 0.02 | 0.010000000000000009 | 0.04 | 0.04000000000000006 |
| 101 | 0.01 | 1.5 | False | 3.333333333333332 | 3.3302776900507336 | 0.02666666666666667 | 3.360000000000003 | 0.013333333333335418 | 0.013333333333333334 | 0.010000000000000009 | 0.04 | 0.04000000000000006 |
| 271 | 0.0 | 0.25 | True | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 |
| 271 | 0.0 | 0.5 | True | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 |
| 271 | 0.0 | 1.0 | True | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 |
| 271 | 0.0 | 1.5 | False | 3.333333333333332 | 3.333333333333332 | 0.0 | 3.333333333333332 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 |
| 271 | 0.0001 | 0.25 | True | 0.0 | 0.00017921617381944088 | 0.0016 | 0.001599999999996271 | 0.0007999999999981355 | 0.0008 | 0.00010000000000000005 | 0.0004 | 0.0004000000000000002 |
| 271 | 0.0001 | 0.5 | True | 0.0 | 0.00046217402035608757 | 0.0008 | 0.0007999999999981355 | 0.00039999999999906777 | 0.0004 | 0.00010000000000000005 | 0.0004 | 0.0004000000000000002 |
| 271 | 0.0001 | 1.0 | True | 0.0 | 9.355985249470677e-05 | 0.0004 | 0.00039999999999906777 | 0.00019999999999953388 | 0.0002 | 0.00010000000000000005 | 0.0004 | 0.0004000000000000002 |
| 271 | 0.0001 | 1.5 | False | 3.333333333333332 | 3.3333149170271916 | 0.0002666666666666667 | 3.3336000000000006 | 0.0001333333333306541 | 0.00013333333333333334 | 0.00010000000000000005 | 0.0004 | 0.0004000000000000002 |
| 271 | 0.001 | 0.25 | True | 0.0 | 0.002458542077619086 | 0.016 | 0.016000000000005343 | 0.008000000000002672 | 0.008 | 0.0010000000000000009 | 0.004 | 0.0040000000000000036 |
| 271 | 0.001 | 0.5 | True | 0.0 | 0.002262967136083205 | 0.008 | 0.008000000000002672 | 0.003999999999997783 | 0.004 | 0.0010000000000000009 | 0.004 | 0.0040000000000000036 |
| 271 | 0.001 | 1.0 | True | 0.0 | 0.0003655839288541074 | 0.004 | 0.004000000000001336 | 0.0020000000000024443 | 0.002 | 0.0010000000000000009 | 0.004 | 0.0040000000000000036 |
| 271 | 0.001 | 1.5 | False | 3.333333333333332 | 3.3328891362495376 | 0.0026666666666666666 | 3.336000000000002 | 0.0013333333333349628 | 0.0013333333333333333 | 0.0010000000000000009 | 0.004 | 0.0040000000000000036 |
| 271 | 0.01 | 0.25 | True | 0.0 | 0.03294739165735905 | 0.16 | 0.1600000000000108 | 0.0799999999999983 | 0.08 | 0.010000000000000009 | 0.04 | 0.04000000000000006 |
| 271 | 0.01 | 0.5 | True | 0.0 | 0.004112500968034283 | 0.08 | 0.0800000000000054 | 0.03999999999999915 | 0.04 | 0.010000000000000009 | 0.04 | 0.04000000000000006 |
| 271 | 0.01 | 1.0 | True | 0.0 | 0.01036005846351884 | 0.04 | 0.0400000000000027 | 0.020000000000003126 | 0.02 | 0.010000000000000009 | 0.04 | 0.04000000000000006 |
| 271 | 0.01 | 1.5 | False | 3.333333333333332 | 3.3368856050103215 | 0.02666666666666667 | 3.360000000000003 | 0.013333333333335418 | 0.013333333333333334 | 0.010000000000000009 | 0.04 | 0.04000000000000006 |
| 811 | 0.0 | 0.25 | True | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 |
| 811 | 0.0 | 0.5 | True | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 |
| 811 | 0.0 | 1.0 | True | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 |
| 811 | 0.0 | 1.5 | False | 3.333333333333332 | 3.333333333333332 | 0.0 | 3.333333333333332 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 |
| 811 | 0.0001 | 0.25 | True | 0.0 | 7.619838515893207e-05 | 0.0016 | 0.001599999999996271 | 0.0007999999999981355 | 0.0008 | 0.00010000000000000005 | 0.0004 | 0.0004000000000000002 |
| 811 | 0.0001 | 0.5 | True | 0.0 | 7.162672046945318e-05 | 0.0008 | 0.0007999999999981355 | 0.00039999999999906777 | 0.0004 | 0.00010000000000000005 | 0.0004 | 0.0004000000000000002 |
| 811 | 0.0001 | 1.0 | True | 0.0 | 4.2684665160663826e-05 | 0.0004 | 0.00039999999999906777 | 0.00019999999999953388 | 0.0002 | 0.00010000000000000005 | 0.0004 | 0.0004000000000000002 |
| 811 | 0.0001 | 1.5 | False | 3.333333333333332 | 3.3333911403541165 | 0.0002666666666666667 | 3.3336000000000006 | 0.0001333333333306541 | 0.00013333333333333334 | 0.00010000000000000005 | 0.0004 | 0.0004000000000000002 |
| 811 | 0.001 | 0.25 | True | 0.0 | 0.0034125657232380036 | 0.016 | 0.016000000000005343 | 0.008000000000002672 | 0.008 | 0.0010000000000000009 | 0.004 | 0.0040000000000000036 |
| 811 | 0.001 | 0.5 | True | 0.0 | 0.0007753517558199974 | 0.008 | 0.008000000000002672 | 0.003999999999997783 | 0.004 | 0.0010000000000000009 | 0.004 | 0.0040000000000000036 |
| 811 | 0.001 | 1.0 | True | 0.0 | 0.0005361923998350449 | 0.004 | 0.004000000000001336 | 0.0020000000000024443 | 0.002 | 0.0010000000000000009 | 0.004 | 0.0040000000000000036 |
| 811 | 0.001 | 1.5 | False | 3.333333333333332 | 3.3335088627425584 | 0.0026666666666666666 | 3.336000000000002 | 0.0013333333333349628 | 0.0013333333333333333 | 0.0010000000000000009 | 0.004 | 0.0040000000000000036 |
| 811 | 0.01 | 0.25 | True | 0.0 | 0.03658808864349794 | 0.16 | 0.1600000000000108 | 0.0799999999999983 | 0.08 | 0.010000000000000009 | 0.04 | 0.04000000000000006 |
| 811 | 0.01 | 0.5 | True | 0.0 | 0.016480993839245173 | 0.08 | 0.0800000000000054 | 0.03999999999999915 | 0.04 | 0.010000000000000009 | 0.04 | 0.04000000000000006 |
| 811 | 0.01 | 1.0 | True | 0.0 | 0.012181808065257371 | 0.04 | 0.0400000000000027 | 0.020000000000003126 | 0.02 | 0.010000000000000009 | 0.04 | 0.04000000000000006 |
| 811 | 0.01 | 1.5 | False | 3.333333333333332 | 3.3392012255484254 | 0.02666666666666667 | 3.360000000000003 | 0.013333333333335418 | 0.013333333333333334 | 0.010000000000000009 | 0.04 | 0.04000000000000006 |

### Preparación y sesgo

| bound | loading_max | pulse | residual |
|---|---|---|---|
| 2.0 | 1.0 | 0.0 | 2.0 |
| 1.0 | 0.5 | 1.0 | 1.0 |
| 0.10000000000000009 | 0.050000000000000044 | 1.9 | 0.10000000000000009 |
| 0.0 | 0.0 | 2.0 | 0.0 |
| 0.0 | 0.0 | 3.0 | 0.0 |

### Ajustes M4 y aleatorios

| seed | eps | method | final_max | init_max | test_rmse |
|---|---|---|---|---|---|
| 101 | 0.0 | M4 | 3.3306690738754696e-16 | 8.326672684688674e-16 | 2.7295356073366335e-16 |
| 101 | 0.0 | random | 0.584692242762618 | 0.854850498402418 | 0.17697629746345633 |
| 101 | 0.0001 | M4 | 0.0003021149069084572 | 0.0003260619458030911 | 3.349155247092975e-05 |
| 101 | 0.0001 | random | 0.5846952406818748 | 0.854850498402418 | 0.1769776679496078 |
| 101 | 0.001 | M4 | 0.0030211490690859044 | 0.003260619458015035 | 0.0003349155247090117 |
| 101 | 0.001 | random | 0.5847222219551813 | 0.854850498402418 | 0.176990014778498 |
| 101 | 0.01 | M4 | 0.030211490690866594 | 0.03260619458016223 | 0.003349155247091074 |
| 101 | 0.01 | random | 0.5849920346882456 | 0.854850498402418 | 0.17711471500744974 |
| 271 | 0.0 | M4 | 3.3306690738754696e-16 | 8.326672684688674e-16 | 2.0550823191185976e-16 |
| 271 | 0.0 | random | 1.238233024675056 | 1.181516846233402 | 0.19742706063843982 |
| 271 | 0.0001 | M4 | 0.00013510841501340742 | 0.0003035710822429927 | 5.269898404601453e-05 |
| 271 | 0.0001 | random | 1.238227168346477 | 1.181516846233402 | 0.1974261108911429 |
| 271 | 0.001 | M4 | 0.0013510841501387372 | 0.0030357108224188245 | 0.0005269898404589242 |
| 271 | 0.001 | random | 1.2381744613892691 | 1.181516846233402 | 0.1974176395250661 |
| 271 | 0.01 | M4 | 0.013510841501390258 | 0.030357108224192686 | 0.0052698984045909175 |
| 271 | 0.01 | random | 1.237647391817188 | 1.181516846233402 | 0.19734048892532818 |
| 811 | 0.0 | M4 | 3.3306690738754696e-16 | 8.326672684688674e-16 | 2.725716411084006e-16 |
| 811 | 0.0 | random | 0.8087826706870584 | 0.864962565129419 | 0.12825147160237807 |
| 811 | 0.0001 | M4 | 0.0003102732293698285 | 0.0003771828857182524 | 5.500713431279439e-05 |
| 811 | 0.0001 | random | 0.8087813628018039 | 0.864962565129419 | 0.1282520079911395 |
| 811 | 0.001 | M4 | 0.0031027322937067225 | 0.0037718288571989 | 0.0005500713431294922 |
| 811 | 0.001 | random | 0.8087695918345127 | 0.864962565129419 | 0.12825684235572035 |
| 811 | 0.01 | M4 | 0.031027322937061785 | 0.037718288572000935 | 0.0055007134312935425 |
| 811 | 0.01 | random | 0.8086518821616023 | 0.864962565129419 | 0.12830586542218522 |

## Experimento 2 · internal_synthetic_controlled_experiment

Se entrenaron 24 modelos mediante gradiente analítico a través de toda la trayectoria con L-BFGS-B, tope de 60 iteraciones, parámetros en [−4,4] y 32 episodios por semilla de longitud 24. Todos redujeron la pérdida de entrenamiento. Estado 1 indica que 21 de los 24 ajustes alcanzaron el límite de iteraciones. No se acredita convergencia global. Cada rival recibe incrementos divididos por seis y predice el puerto dividido por su nivel saturado. Se informa error en unidades originales. LINEAR_SS tiene cuatro polos diagonales estables, R_leaky fuga fija 0.9 y excitación tanh nula en reposo, R_gru cuatro unidades y R_narx cuatro neuronas tanh con dos salidas predichas y un incremento previo. Ninguna prueba sintética de la tabla de pausas recibe prefijo observado. El campo prefix=32 documenta el techo de observaciones del protocolo M3. Los ajustes usan el mismo número de episodios, límite de pasos y techo de inferencia. Se cobran dos operaciones por término de producto interno y doce por activación.

Se evalúan un incremento de 6, dos ciclos de oscilación con incrementos de magnitud 2, el pulso de 6 con pausas 0,5,20,80 y la ruta (12,−2,−2,2,−2,−2) en incrementos. Los parámetros de ensayo están fijados en el prerregistro. El control geométrico calibrado empata sin espera, supera la mitad de la amplitud inicial a partir de K=7 y el integrador persiste. Los niveles de saturación son 2.8 y 4.3. Se ajusta además por mínimos cuadrados una lectura afín por radio en una rejilla 0.1,0.2,…,8 para la ruta anidada. Su máximo de error es ilustrativo. El piso formal de 0.5 vale para todos los radios en el caso de dos canales. El tercero permanece lineal en el descenso analizado y añade su pendiente al segundo. La cota no se impone a las redes no lineales. Los valores de RMSE, máximo y error absoluto terminal proceden de una prueba por combinación. Los rangos entre semillas miden variación del ajuste, sin validez poblacional.

### Controles de pausa

| actual | bound | calibrated | d | k | level | persistent |
|---|---|---|---|---|---|---|
| 0.0 | 0.0 | 0.0 | 2 | 0 | 2.8 | 0.0 |
| 1.1466279999999998 | 0.7209275129048279 | 1.1466279999999998 | 2 | 5 | 2.8 | 0.0 |
| 2.459585367146406 | 2.192971257987066 | 2.459585367146406 | 2 | 20 | 2.8 | 0.0 |
| 2.7993882713985205 | 2.798776810032858 | 2.7993882713985205 | 2 | 80 | 2.8 | 0.0 |
| 0.0 | 0.0 | 0.0 | 3 | 0 | 4.3 | 0.0 |
| 1.7608929999999998 | 1.1071386805324144 | 1.7608929999999996 | 3 | 5 | 4.3 | 0.0 |
| 3.7772203852605517 | 3.367777289051565 | 3.7772203852605517 | 3 | 20 | 4.3 | 0.0 |
| 4.299060559647728 | 4.298121529693318 | 4.299060559647728 | 3 | 80 | 4.3 | 0.0 |

### Reversas y lectura estática

| d | grid_best_max | static_floor | threshold_floor | trace |
|---|---|---|---|---|
| 2 | 0.8005434782608685 | 1.0 | 0.5 | [2.8, -0.4, -1.6, 1.6, -1.6, -2.8] |
| 3 | 1.006315789473685 | 1.0 | 0.5 | [4.3, 0.4999999999999999, -1.3, 2.5, -1.3, -3.0999999999999996] |

### Rivales · coste y MSE de entrenamiento

| seed | d | model | params | ops_per_step | start | final | iterations | status |
|---|---|---|---|---|---|---|---|---|
| 101 | 2 | LINEAR_SS | 12 | 87 | 0.6001080486497076 | 0.16074698469878582 | 60 | 1 |
| 101 | 2 | R_leaky | 8 | 79 | 0.5204171562159049 | 0.1758549601217385 | 60 | 1 |
| 101 | 2 | R_gru | 76 | 331 | 0.5975066201670051 | 0.012404664705900181 | 60 | 1 |
| 101 | 2 | R_narx | 24 | 99 | 0.6065085309727181 | 0.012437730401109242 | 60 | 1 |
| 271 | 2 | LINEAR_SS | 12 | 87 | 0.4914720674866169 | 0.13864917771170052 | 35 | 0 |
| 271 | 2 | R_leaky | 8 | 79 | 0.4618070417545961 | 0.1714761095580211 | 60 | 1 |
| 271 | 2 | R_gru | 76 | 331 | 0.5573155263852027 | 0.010430635371502484 | 60 | 1 |
| 271 | 2 | R_narx | 24 | 99 | 0.5851660446037401 | 0.015644125584402726 | 60 | 1 |
| 811 | 2 | LINEAR_SS | 12 | 87 | 0.6095293272189584 | 0.13006759515169833 | 60 | 1 |
| 811 | 2 | R_leaky | 8 | 79 | 0.5616131235311608 | 0.13887864857456234 | 60 | 1 |
| 811 | 2 | R_gru | 76 | 331 | 0.5655914473231868 | 0.011113592756959376 | 60 | 1 |
| 811 | 2 | R_narx | 24 | 99 | 0.5431200354510853 | 0.013984364224454315 | 60 | 1 |
| 101 | 3 | LINEAR_SS | 12 | 87 | 0.5337774106357859 | 0.11109617345437961 | 60 | 1 |
| 101 | 3 | R_leaky | 8 | 79 | 0.4505841984637067 | 0.09555470936510396 | 60 | 1 |
| 101 | 3 | R_gru | 76 | 331 | 0.5294217377479687 | 0.010159706961626973 | 60 | 1 |
| 101 | 3 | R_narx | 24 | 99 | 0.5359814540315448 | 0.012115828298815523 | 60 | 1 |
| 271 | 3 | LINEAR_SS | 12 | 87 | 0.43635404572287634 | 0.09256443484372918 | 36 | 0 |
| 271 | 3 | R_leaky | 8 | 79 | 0.39616468663389776 | 0.0913034213822093 | 25 | 0 |
| 271 | 3 | R_gru | 76 | 331 | 0.4983966464562686 | 0.006902806506413184 | 60 | 1 |
| 271 | 3 | R_narx | 24 | 99 | 0.5221256604371232 | 0.016776056926717863 | 60 | 1 |
| 811 | 3 | LINEAR_SS | 12 | 87 | 0.5413830803500934 | 0.08381725932840049 | 60 | 1 |
| 811 | 3 | R_leaky | 8 | 79 | 0.4960789766296149 | 0.07158495442723757 | 60 | 1 |
| 811 | 3 | R_gru | 76 | 331 | 0.4982243396944244 | 0.012013208992598598 | 60 | 1 |
| 811 | 3 | R_narx | 24 | 99 | 0.48120649210375593 | 0.01234581103587156 | 60 | 1 |

### Rivales · resultados crudos de prueba

| seed | d | protocol | model | rmse | maximum | terminal |
|---|---|---|---|---|---|---|
| 101 | 2 | single | LINEAR_SS | 0.8789566229825225 | 0.8789566229825225 | 0.8789566229825225 |
| 101 | 2 | single | R_leaky | 1.2132379056070475 | 1.2132379056070475 | 1.2132379056070475 |
| 101 | 2 | single | R_gru | 0.1455185392889371 | 0.1455185392889371 | 0.1455185392889371 |
| 101 | 2 | single | R_narx | 0.07500328491631825 | 0.07500328491631825 | 0.07500328491631825 |
| 101 | 2 | oscillation | LINEAR_SS | 0.9630589018933026 | 1.4640112650928585 | 1.4353478918860825 |
| 101 | 2 | oscillation | R_leaky | 1.6600617755736047 | 2.4428281479227323 | 2.341952267296489 |
| 101 | 2 | oscillation | R_gru | 0.3653054341337132 | 0.8863520347487523 | 0.5129573348303857 |
| 101 | 2 | oscillation | R_narx | 0.22650356619834675 | 0.5557228376784669 | 0.12096671207468379 |
| 101 | 2 | pause_0 | LINEAR_SS | 0.8789566229825225 | 0.8789566229825225 | 0.8789566229825225 |
| 101 | 2 | pause_0 | R_leaky | 1.2132379056070475 | 1.2132379056070475 | 1.2132379056070475 |
| 101 | 2 | pause_0 | R_gru | 0.1455185392889371 | 0.1455185392889371 | 0.1455185392889371 |
| 101 | 2 | pause_0 | R_narx | 0.07500328491631825 | 0.07500328491631825 | 0.07500328491631825 |
| 101 | 2 | pause_5 | LINEAR_SS | 1.4339108052998781 | 2.07874326570436 | 2.07874326570436 |
| 101 | 2 | pause_5 | R_leaky | 1.576571244824831 | 1.863032850881905 | 1.863032850881905 |
| 101 | 2 | pause_5 | R_gru | 0.5169114459754908 | 0.6968385459048267 | 0.6968385459048267 |
| 101 | 2 | pause_5 | R_narx | 0.5352715742020068 | 0.635858719726174 | 0.5437012837063127 |
| 101 | 2 | pause_20 | LINEAR_SS | 2.336249727853612 | 2.7177819871835087 | 2.7177819871835087 |
| 101 | 2 | pause_20 | R_leaky | 2.1668184498551906 | 2.6070867729325795 | 2.6070867729325795 |
| 101 | 2 | pause_20 | R_gru | 0.8110756401207615 | 0.9715511427728902 | 0.9715511427728902 |
| 101 | 2 | pause_20 | R_narx | 0.5185280550635001 | 0.635858719726174 | 0.5053557498965904 |
| 101 | 2 | pause_80 | LINEAR_SS | 2.627591461636332 | 2.723416695238536 | 2.723416695238536 |
| 101 | 2 | pause_80 | R_leaky | 2.628078316286099 | 2.79965333294397 | 2.79965333294397 |
| 101 | 2 | pause_80 | R_gru | 0.946092399450278 | 0.9906507951362102 | 0.9906507951362102 |
| 101 | 2 | pause_80 | R_narx | 0.5086219933671682 | 0.635858719726174 | 0.5050982273380371 |
| 101 | 2 | nested | LINEAR_SS | 2.9574887801649057 | 4.557913245965045 | 2.110134677135506 |
| 101 | 2 | nested | R_leaky | 1.0513369407410833 | 1.191789825782237 | 1.191789825782237 |
| 101 | 2 | nested | R_gru | 0.2767358155789897 | 0.452286302291776 | 0.1839829392218233 |
| 101 | 2 | nested | R_narx | 0.6524301555202371 | 1.4575701577942257 | 0.27968882700397835 |
| 271 | 2 | single | LINEAR_SS | 0.9553580711982241 | 0.9553580711982241 | 0.9553580711982241 |
| 271 | 2 | single | R_leaky | 1.3013433526636824 | 1.3013433526636824 | 1.3013433526636824 |
| 271 | 2 | single | R_gru | 0.026190608487358435 | 0.026190608487358435 | 0.026190608487358435 |
| 271 | 2 | single | R_narx | 0.3919054435257685 | 0.3919054435257685 | 0.3919054435257685 |
| 271 | 2 | oscillation | LINEAR_SS | 0.8238102031676501 | 1.2715991202115788 | 1.2365611393152331 |
| 271 | 2 | oscillation | R_leaky | 1.6745818989804422 | 2.5004720664531925 | 2.3174296328157253 |
| 271 | 2 | oscillation | R_gru | 0.28016615298696035 | 0.49440218681623915 | 0.023715105977385242 |
| 271 | 2 | oscillation | R_narx | 0.2897572922283252 | 0.5832870299771936 | 0.1420172943575433 |
| 271 | 2 | pause_0 | LINEAR_SS | 0.9553580711982241 | 0.9553580711982241 | 0.9553580711982241 |
| 271 | 2 | pause_0 | R_leaky | 1.3013433526636824 | 1.3013433526636824 | 1.3013433526636824 |
| 271 | 2 | pause_0 | R_gru | 0.026190608487358435 | 0.026190608487358435 | 0.026190608487358435 |
| 271 | 2 | pause_0 | R_narx | 0.3919054435257685 | 0.3919054435257685 | 0.3919054435257685 |
| 271 | 2 | pause_5 | LINEAR_SS | 1.5088601212926298 | 2.1409215048641377 | 2.1409215048641377 |
| 271 | 2 | pause_5 | R_leaky | 1.643097894772134 | 1.9150582363143782 | 1.9150582363143782 |
| 271 | 2 | pause_5 | R_gru | 0.6165641988487911 | 0.9541467916382167 | 0.9541467916382167 |
| 271 | 2 | pause_5 | R_narx | 0.6846594114690052 | 0.7807619880064398 | 0.7807619880064398 |
| 271 | 2 | pause_20 | LINEAR_SS | 2.332327920259739 | 2.737127832789779 | 2.737127832789779 |
| 271 | 2 | pause_20 | R_leaky | 2.1993242411258422 | 2.6177983384369314 | 2.6177983384369314 |
| 271 | 2 | pause_20 | R_gru | 1.2344747310608524 | 1.600231889088553 | 1.600231889088553 |
| 271 | 2 | pause_20 | R_narx | 0.8441643331244266 | 0.9616487883883815 | 0.9616487883883815 |
| 271 | 2 | pause_80 | LINEAR_SS | 2.681305066963007 | 2.799987490713646 | 2.799987490713646 |
| 271 | 2 | pause_80 | R_leaky | 2.636291430671698 | 2.7996725817375094 | 2.7996725817375094 |
| 271 | 2 | pause_80 | R_gru | 1.6516464518757483 | 1.8214947138664233 | 1.8214947138664233 |
| 271 | 2 | pause_80 | R_narx | 0.9733067265605114 | 1.0269611482462964 | 1.0269611482462964 |
| 271 | 2 | nested | LINEAR_SS | 2.976663859972595 | 4.710716142396448 | 1.9421357104439585 |
| 271 | 2 | nested | R_leaky | 0.9914060009273181 | 1.3345265367251502 | 0.9587913941068147 |
| 271 | 2 | nested | R_gru | 0.35694285558813166 | 0.6956911251376704 | 0.27142925849075716 |
| 271 | 2 | nested | R_narx | 0.46790153933290224 | 1.0299994381726638 | 0.26857386736850675 |
| 811 | 2 | single | LINEAR_SS | 1.136701836097199 | 1.136701836097199 | 1.136701836097199 |
| 811 | 2 | single | R_leaky | 0.8908633119701541 | 0.8908633119701541 | 0.8908633119701541 |
| 811 | 2 | single | R_gru | 0.053119962830130873 | 0.053119962830130873 | 0.053119962830130873 |
| 811 | 2 | single | R_narx | 0.011064162465229455 | 0.011064162465229455 | 0.011064162465229455 |
| 811 | 2 | oscillation | LINEAR_SS | 0.8683356031421086 | 1.3802612048242326 | 1.3330213322367312 |
| 811 | 2 | oscillation | R_leaky | 1.6735417555529333 | 2.4940508082438897 | 2.3189048768722103 |
| 811 | 2 | oscillation | R_gru | 0.253526770158573 | 0.6645686440194836 | 0.1724044620454035 |
| 811 | 2 | oscillation | R_narx | 0.3523352692714825 | 0.8333667215233755 | 0.15510455557474412 |
| 811 | 2 | pause_0 | LINEAR_SS | 1.136701836097199 | 1.136701836097199 | 1.136701836097199 |
| 811 | 2 | pause_0 | R_leaky | 0.8908633119701541 | 0.8908633119701541 | 0.8908633119701541 |
| 811 | 2 | pause_0 | R_gru | 0.053119962830130873 | 0.053119962830130873 | 0.053119962830130873 |
| 811 | 2 | pause_0 | R_narx | 0.011064162465229455 | 0.011064162465229455 | 0.011064162465229455 |
| 811 | 2 | pause_5 | LINEAR_SS | 1.4164590198033453 | 1.960767272259702 | 1.960767272259702 |
| 811 | 2 | pause_5 | R_leaky | 1.3360925925790155 | 1.6726738770852574 | 1.6726738770852574 |
| 811 | 2 | pause_5 | R_gru | 0.3714684644338159 | 0.43020904099861434 | 0.40202138832405687 |
| 811 | 2 | pause_5 | R_narx | 0.6622944067219206 | 0.8568340398593921 | 0.8568340398593921 |
| 811 | 2 | pause_20 | LINEAR_SS | 2.2425678228304577 | 2.6914684237782978 | 2.6914684237782978 |
| 811 | 2 | pause_20 | R_leaky | 2.051480451817525 | 2.567893548313212 | 2.567893548313212 |
| 811 | 2 | pause_20 | R_gru | 0.4739072574216654 | 0.6058633936886335 | 0.6058633936886335 |
| 811 | 2 | pause_20 | R_narx | 0.8920357425721243 | 0.9949686416120256 | 0.9949686416120256 |
| 811 | 2 | pause_80 | LINEAR_SS | 2.6522357473398817 | 2.799131556999515 | 2.799131556999515 |
| 811 | 2 | pause_80 | R_leaky | 2.5994599144087895 | 2.799582902315642 | 2.799582902315642 |
| 811 | 2 | pause_80 | R_gru | 0.6432695061348096 | 0.7086931566121946 | 0.7086931566121946 |
| 811 | 2 | pause_80 | R_narx | 0.9711864665324743 | 0.9975512790259475 | 0.9975512790259475 |
| 811 | 2 | nested | LINEAR_SS | 3.147291435724917 | 5.073403672194398 | 2.1546618742003605 |
| 811 | 2 | nested | R_leaky | 1.0594336060962593 | 1.2495694288766959 | 1.2495694288766959 |
| 811 | 2 | nested | R_gru | 0.26397157846373603 | 0.4868751810855698 | 0.14245364523697646 |
| 811 | 2 | nested | R_narx | 0.3567410268573022 | 0.7366574176461125 | 0.13170515428106588 |
| 101 | 3 | single | LINEAR_SS | 0.6352274293277391 | 0.6352274293277391 | 0.6352274293277391 |
| 101 | 3 | single | R_leaky | 1.3939813480511383 | 1.3939813480511383 | 1.3939813480511383 |
| 101 | 3 | single | R_gru | 0.44287783743840814 | 0.44287783743840814 | 0.44287783743840814 |
| 101 | 3 | single | R_narx | 0.43875445012008285 | 0.43875445012008285 | 0.43875445012008285 |
| 101 | 3 | oscillation | LINEAR_SS | 1.058723392184883 | 1.677938360347956 | 1.6020881574481833 |
| 101 | 3 | oscillation | R_leaky | 1.7003912576815265 | 2.5682861366365985 | 2.4181144366663525 |
| 101 | 3 | oscillation | R_gru | 0.28975266532048527 | 0.7072908645020027 | 0.1756633311095639 |
| 101 | 3 | oscillation | R_narx | 0.3489573910093935 | 0.7691899819503502 | 0.03818017117822281 |
| 101 | 3 | pause_0 | LINEAR_SS | 0.6352274293277391 | 0.6352274293277391 | 0.6352274293277391 |
| 101 | 3 | pause_0 | R_leaky | 1.3939813480511383 | 1.3939813480511383 | 1.3939813480511383 |
| 101 | 3 | pause_0 | R_gru | 0.44287783743840814 | 0.44287783743840814 | 0.44287783743840814 |
| 101 | 3 | pause_0 | R_narx | 0.43875445012008285 | 0.43875445012008285 | 0.43875445012008285 |
| 101 | 3 | pause_5 | LINEAR_SS | 1.9273592085597364 | 2.817773640724586 | 2.817773640724586 |
| 101 | 3 | pause_5 | R_leaky | 2.070940452736442 | 2.584025046210716 | 2.584025046210716 |
| 101 | 3 | pause_5 | R_gru | 1.105551558540474 | 1.2882394454250283 | 1.2882394454250283 |
| 101 | 3 | pause_5 | R_narx | 0.9321137427894118 | 1.0884701475189988 | 1.0884701475189988 |
| 101 | 3 | pause_20 | LINEAR_SS | 3.3591600604357494 | 4.057492464838424 | 4.057492464838424 |
| 101 | 3 | pause_20 | R_leaky | 3.159513676138852 | 3.9466959741182612 | 3.9466959741182612 |
| 101 | 3 | pause_20 | R_gru | 1.3489110092374894 | 1.508466244278357 | 1.508466244278357 |
| 101 | 3 | pause_20 | R_narx | 1.0939013643725914 | 1.1647619387138448 | 1.1647619387138448 |
| 101 | 3 | pause_80 | LINEAR_SS | 3.9500957555108944 | 4.1732721149700645 | 4.1732721149700645 |
| 101 | 3 | pause_80 | R_leaky | 3.99423753226053 | 4.299365109026489 | 4.299365109026489 |
| 101 | 3 | pause_80 | R_gru | 1.4882060922440277 | 1.536716817556874 | 1.536716817556874 |
| 101 | 3 | pause_80 | R_narx | 1.1472514192541332 | 1.1653741352787965 | 1.1653741352787965 |
| 101 | 3 | nested | LINEAR_SS | 3.7772279231835806 | 5.570454858655478 | 2.8853200812267166 |
| 101 | 3 | nested | R_leaky | 1.0366442782033356 | 1.3102789820808634 | 1.1278587962199926 |
| 101 | 3 | nested | R_gru | 0.4688847410104279 | 0.8406037207255155 | 0.23504163997316985 |
| 101 | 3 | nested | R_narx | 0.46303155098204246 | 1.0094839927577022 | 0.36775611432607214 |
| 271 | 3 | single | LINEAR_SS | 0.7443863291383179 | 0.7443863291383179 | 0.7443863291383179 |
| 271 | 3 | single | R_leaky | 1.3911285209504531 | 1.3911285209504531 | 1.3911285209504531 |
| 271 | 3 | single | R_gru | 0.5109696843693712 | 0.5109696843693712 | 0.5109696843693712 |
| 271 | 3 | single | R_narx | 0.014234634617839248 | 0.014234634617839248 | 0.014234634617839248 |
| 271 | 3 | oscillation | LINEAR_SS | 0.8761097583119845 | 1.3990517506272762 | 1.3270607661433518 |
| 271 | 3 | oscillation | R_leaky | 1.709127287112517 | 2.564798654693011 | 2.3958816088240336 |
| 271 | 3 | oscillation | R_gru | 0.24688885702758365 | 0.5648815672926611 | 0.23886011607458357 |
| 271 | 3 | oscillation | R_narx | 0.5548686336130834 | 1.2461774785367057 | 0.12197616834504954 |
| 271 | 3 | pause_0 | LINEAR_SS | 0.7443863291383179 | 0.7443863291383179 | 0.7443863291383179 |
| 271 | 3 | pause_0 | R_leaky | 1.3911285209504531 | 1.3911285209504531 | 1.3911285209504531 |
| 271 | 3 | pause_0 | R_gru | 0.5109696843693712 | 0.5109696843693712 | 0.5109696843693712 |
| 271 | 3 | pause_0 | R_narx | 0.014234634617839248 | 0.014234634617839248 | 0.014234634617839248 |
| 271 | 3 | pause_5 | LINEAR_SS | 2.0292895184343194 | 2.9052480640202756 | 2.9052480640202756 |
| 271 | 3 | pause_5 | R_leaky | 2.06883459173802 | 2.5823404803360326 | 2.5823404803360326 |
| 271 | 3 | pause_5 | R_gru | 0.963198469998253 | 1.3813011396440444 | 1.3813011396440444 |
| 271 | 3 | pause_5 | R_narx | 1.0880127762742597 | 1.4586903096408959 | 1.4586903096408959 |
| 271 | 3 | pause_20 | LINEAR_SS | 3.3220026197280657 | 4.056303943246669 | 4.056303943246669 |
| 271 | 3 | pause_20 | R_leaky | 3.158517032121683 | 3.946349136943234 | 3.946349136943234 |
| 271 | 3 | pause_20 | R_gru | 1.7299744745001089 | 2.0521209458214167 | 2.034152462770665 |
| 271 | 3 | pause_20 | R_narx | 1.697111580879076 | 2.065102871220072 | 2.065102871220072 |
| 271 | 3 | pause_80 | LINEAR_SS | 4.041919794839301 | 4.299658164565371 | 4.299658164565371 |
| 271 | 3 | pause_80 | R_leaky | 3.9939933690220584 | 4.299364485756513 | 4.299364485756513 |
| 271 | 3 | pause_80 | R_gru | 1.948433265210413 | 2.0521209458214167 | 2.018985140992437 |
| 271 | 3 | pause_80 | R_narx | 2.0654636022034927 | 2.202147946867459 | 2.202147946867459 |
| 271 | 3 | nested | LINEAR_SS | 3.768763199371595 | 5.788772658276636 | 2.6767649445658837 |
| 271 | 3 | nested | R_leaky | 1.0113271633418786 | 1.5792365167596696 | 0.8142811569743782 |
| 271 | 3 | nested | R_gru | 0.3517483307527645 | 0.44800022202078527 | 0.2817325265245376 |
| 271 | 3 | nested | R_narx | 0.5907260340333352 | 1.3654394012265678 | 0.19411875978460236 |
| 811 | 3 | single | LINEAR_SS | 0.9241978320254187 | 0.9241978320254187 | 0.9241978320254187 |
| 811 | 3 | single | R_leaky | 0.8575117565728232 | 0.8575117565728232 | 0.8575117565728232 |
| 811 | 3 | single | R_gru | 0.10540098742804016 | 0.10540098742804016 | 0.10540098742804016 |
| 811 | 3 | single | R_narx | 0.14774400426191647 | 0.14774400426191647 | 0.14774400426191647 |
| 811 | 3 | oscillation | LINEAR_SS | 0.9406798608606567 | 1.5533519572601027 | 1.4677751327378876 |
| 811 | 3 | oscillation | R_leaky | 1.7064055349176959 | 2.5554358199129337 | 2.401634810946787 |
| 811 | 3 | oscillation | R_gru | 0.5574381295338502 | 1.2730040718546456 | 0.3423523226382468 |
| 811 | 3 | oscillation | R_narx | 0.4853202689095626 | 0.8916273639849429 | 0.2988008569206628 |
| 811 | 3 | pause_0 | LINEAR_SS | 0.9241978320254187 | 0.9241978320254187 | 0.9241978320254187 |
| 811 | 3 | pause_0 | R_leaky | 0.8575117565728232 | 0.8575117565728232 | 0.8575117565728232 |
| 811 | 3 | pause_0 | R_gru | 0.10540098742804016 | 0.10540098742804016 | 0.10540098742804016 |
| 811 | 3 | pause_0 | R_narx | 0.14774400426191647 | 0.14774400426191647 | 0.14774400426191647 |
| 811 | 3 | pause_5 | LINEAR_SS | 1.8755883016649582 | 2.6523972845543407 | 2.6523972845543407 |
| 811 | 3 | pause_5 | R_leaky | 1.6821471921529447 | 2.267245117138686 | 2.267245117138686 |
| 811 | 3 | pause_5 | R_gru | 1.135182422051801 | 1.4873013577215546 | 1.4873013577215546 |
| 811 | 3 | pause_5 | R_narx | 1.0783486129546895 | 1.3264407011640098 | 1.3264407011640098 |
| 811 | 3 | pause_20 | LINEAR_SS | 3.1679945666634914 | 3.9526323524195597 | 3.9526323524195597 |
| 811 | 3 | pause_20 | R_leaky | 2.97813800204998 | 3.881473795896758 | 3.881473795896758 |
| 811 | 3 | pause_20 | R_gru | 1.5528369249921667 | 1.8049690841279555 | 1.8049690841279555 |
| 811 | 3 | pause_20 | R_narx | 1.3311342300028364 | 1.4364998850344666 | 1.4364998850344666 |
| 811 | 3 | pause_80 | LINEAR_SS | 3.9812839104938527 | 4.294127655053623 | 4.294127655053623 |
| 811 | 3 | pause_80 | R_leaky | 3.950412479369435 | 4.299247904100442 | 4.299247904100442 |
| 811 | 3 | pause_80 | R_gru | 1.8068544682899854 | 1.9011333143559392 | 1.9011333143559392 |
| 811 | 3 | pause_80 | R_narx | 1.4104111331894698 | 1.437152220579763 | 1.437152220579763 |
| 811 | 3 | nested | LINEAR_SS | 3.9979291312472243 | 6.148395664050837 | 3.000770235005982 |
| 811 | 3 | nested | R_leaky | 1.0930685351893452 | 1.312318168457874 | 1.312318168457874 |
| 811 | 3 | nested | R_gru | 0.3872102992954474 | 0.6192891591660861 | 0.27618882388850974 |
| 811 | 3 | nested | R_narx | 0.4339527404760298 | 0.7817051694576472 | 0.2520838781422676 |

## Experimento 3 · retrospective_external_benchmark_uncertified

[Miroslav Frost y colaboradores, 2025, Zenodo, v1](https://doi.org/10.5281/zenodo.15396379), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Se transformaron las columnas NiTi_exp_strain y NiTi_exp_stress del archivo experimental Fig_1-NiTi_experiment.txt sin usar los archivos de simulación. SHA-256 `3db75d507b689284c52bf4d46ff436bd09bbf749ac59b651a5e87bff68d81d6c`. El MD5 40ede8aa260bce6c939d61c83210deeb coincidió con el catálogo. Datos de deformación y tensión en las unidades publicadas, sin conversión. Un único ensayo de 32362 filas, corte en 22653, primer estado cero, continuidad sin reinicio. Mínimos cuadrados con intercepto y pendiente más, en el segundo ajuste, tres memorias de radios [0.0038451995080893615, 0.015380798032357446, 0.038451995080893614]. Reportamos cinco bloques cronológicos consecutivos de prueba.

El VR negativo de ambos modelos indica error cuadrático mayor que la varianza del segmento evaluado. El coeficiente negativo del último stop impide atribuir al ajuste libre la pasividad de M3. La tabla registra un ensayo externo descriptivo de SMA, sin certificación de independencia de velocidad ni datos piezoeléctricos utilizables en esta sesión. [Li](https://data.mendeley.com/datasets/xns2tgk3pw/1) tiene licencia CC BY 4.0 pero la descarga de archivo devolvió 403. Los archivos senoidales de [Dryad](https://doi.org/10.5061/dryad.2bvq83bx3) devolvieron 401. No se sortearon estos controles.

### NiTi · tensión predicha

| model | block_rmse | coefficients | rmse | vr |
|---|---|---|---|---|
| affine | [246.39904829303416, 223.63051728710846, 200.7875028857211, 177.6539174686381, 198.63550911281655] | [345.3132847411458, 2627.171856246271] | 210.7407185353049 | -44.0896820192674 |
| affine_PI | [127.66216296752434, 100.83901919112526, 69.8564475006259, 39.21513472882808, 73.8411692507371] | [184.71614395549935, 7376.522588434918, 15983.361171150049, 20079.012974030848, -10587.181987778053] | 87.56431298468564 | -6.784568577608137 |

## Controles de integridad

Se perturbó el futuro con +999 sin afectar la salida legítima. Al introducir lectura futura apareció BLOCKED_VETA1_FUTURE_LEAK. Presupuestos 129 y 1025 dieron BLOCKED_BUDGET_EXCEEDED. Peso negativo y desplazamiento proximal alterado en 0.01 dieron BLOCKED_PASSIVITY. Ambos ejecutables con -S -B dieron BLOCKED_PYTHON_ENV. Todos esos procesos salieron con 2 y stderr vacío. Los dos modos de selección del ZIP y el SHA de NiTi rechazan sustituciones. Se comprobaron 128 casos de inversión, incluidos empates de quiebres, los dos lados de la regla estricta de VR y el prefijo. Diferencias centrales de paso 1e−6. Se indica max |gradiente−numérico|/(1+|numérico|) por función. Los controles no certifican los datos ni revisan los supuestos de modelización.

### Errores de derivadas

| model | error |
|---|---|
| LINEAR_SS | 1.058821432890357e-10 |
| M3_proximal | 1.8838294474328318e-11 |
| M4_loss | 2.787516885478899e-10 |
| R_gru | 2.1979018734594775e-10 |
| R_leaky | 1.5260630140346503e-10 |
| R_narx | 1.5176606557405691e-10 |

## Índice completo de las declaraciones nuevas

Los enlaces apuntan a cada enunciado. La auditoría individual de las 44 declaraciones se añade a [AuditQICNLeanV2](../../../../lean/AuditQICNLeanV2.lean). Las definiciones auxiliares públicas se distinguen de los 32 resultados demostrados, incluidos los cuatro contraejemplos.

| Módulo | Clase | Declaración |
|---|---|---|
| A1 | Definición | [`weightEstimate`](../../../../lean/QICNLeanV2/NoisyM4Identifiability.lean#L20) |
| A1 | Teorema | [`stencil_error`](../../../../lean/QICNLeanV2/NoisyM4Identifiability.lean#L22) |
| A1 | Teorema | [`stencil_sharp`](../../../../lean/QICNLeanV2/NoisyM4Identifiability.lean#L31) |
| A1 | Teorema | [`branch_noise`](../../../../lean/QICNLeanV2/NoisyM4Identifiability.lean#L37) |
| A1 | Definición | [`separated`](../../../../lean/QICNLeanV2/NoisyM4Identifiability.lean#L91) |
| A1 | Definición | [`load`](../../../../lean/QICNLeanV2/NoisyM4Identifiability.lean#L95) |
| A1 | Teorema | [`gap_formula`](../../../../lean/QICNLeanV2/NoisyM4Identifiability.lean#L97) |
| A1 | Teorema | [`noisy_second_difference_recovers_canonicalWeight`](../../../../lean/QICNLeanV2/NoisyM4Identifiability.lean#L135) |
| A1 | Teorema | [`noisy_zonotope_support_recovers_axisYieldForce`](../../../../lean/QICNLeanV2/NoisyM4Identifiability.lean#L142) |
| A1 | Definición | [`reversePort`](../../../../lean/QICNLeanV2/NoisyM4Identifiability.lean#L161) |
| A1 | Teorema | [`port_residual`](../../../../lean/QICNLeanV2/NoisyM4Identifiability.lean#L164) |
| A1 | Teorema | [`imperfect_reversal`](../../../../lean/QICNLeanV2/NoisyM4Identifiability.lean#L177) |
| A1 | Teorema | [`shortfall`](../../../../lean/QICNLeanV2/NoisyM4Identifiability.lean#L193) |
| A1 | Contraejemplo | [`ce_v1_undersaturated_reversal_biases_loading`](../../../../lean/QICNLeanV2/NoisyM4Identifiability.lean#L200) |
| A1 | Teorema | [`step_optimum`](../../../../lean/QICNLeanV2/NoisyM4Identifiability.lean#L206) |
| A1 | Definición | [`loadA`](../../../../lean/QICNLeanV2/NoisyM4Identifiability.lean#L213) |
| A1 | Definición | [`loadB`](../../../../lean/QICNLeanV2/NoisyM4Identifiability.lean#L216) |
| A1 | Definición | [`weightA`](../../../../lean/QICNLeanV2/NoisyM4Identifiability.lean#L220) |
| A1 | Definición | [`weightB`](../../../../lean/QICNLeanV2/NoisyM4Identifiability.lean#L223) |
| A1 | Teorema | [`uniform_collision`](../../../../lean/QICNLeanV2/NoisyM4Identifiability.lean#L238) |
| A1 | Teorema | [`noisy_m4_minimax_lower_bound`](../../../../lean/QICNLeanV2/NoisyM4Identifiability.lean#L253) |
| A1 | Contraejemplo | [`ce_v1_step_exceeds_gap_merges_thresholds`](../../../../lean/QICNLeanV2/NoisyM4Identifiability.lean#L274) |
| A1 | Teorema | [`raw_branches_lower_bound`](../../../../lean/QICNLeanV2/NoisyM4Identifiability.lean#L283) |
| A2 | Teorema | [`stopRollout_stutter_invariance`](../../../../lean/QICNLeanV2/MultiRateSeparation.lean#L22) |
| A2 | Teorema | [`coupled_stutter_invariance`](../../../../lean/QICNLeanV2/MultiRateSeparation.lean#L33) |
| A2 | Teorema | [`multirate_pause_separation_vs_leaky`](../../../../lean/QICNLeanV2/MultiRateSeparation.lean#L55) |
| A2 | Teorema | [`pause_threshold`](../../../../lean/QICNLeanV2/MultiRateSeparation.lean#L82) |
| A2 | Definición | [`firstPause`](../../../../lean/QICNLeanV2/MultiRateSeparation.lean#L90) |
| A2 | Teorema | [`firstPause_spec`](../../../../lean/QICNLeanV2/MultiRateSeparation.lean#L93) |
| A2 | Teorema | [`two_time_margin`](../../../../lean/QICNLeanV2/MultiRateSeparation.lean#L103) |
| A2 | Contraejemplo | [`ce_v1_single_rate_no_pause_matches_leaky`](../../../../lean/QICNLeanV2/MultiRateSeparation.lean#L111) |
| A2 | Contraejemplo | [`ce_v1_pause_only_evaded_by_persistent_integrator`](../../../../lean/QICNLeanV2/MultiRateSeparation.lean#L115) |
| A2 | Definición | [`down`](../../../../lean/QICNLeanV2/MultiRateSeparation.lean#L123) |
| A2 | Definición | [`nested`](../../../../lean/QICNLeanV2/MultiRateSeparation.lean#L125) |
| A2 | Teorema | [`initialise`](../../../../lean/QICNLeanV2/MultiRateSeparation.lean#L128) |
| A2 | Teorema | [`descending_steps`](../../../../lean/QICNLeanV2/MultiRateSeparation.lean#L137) |
| A2 | Teorema | [`return_point`](../../../../lean/QICNLeanV2/MultiRateSeparation.lean#L147) |
| A2 | Teorema | [`graded_reversal`](../../../../lean/QICNLeanV2/MultiRateSeparation.lean#L163) |
| A2 | Teorema | [`nested_gap`](../../../../lean/QICNLeanV2/MultiRateSeparation.lean#L185) |
| A2 | Teorema | [`static_reversal_margin`](../../../../lean/QICNLeanV2/MultiRateSeparation.lean#L200) |
| A2 | Teorema | [`accumulator_reversal_margin`](../../../../lean/QICNLeanV2/MultiRateSeparation.lean#L214) |
| A2 | Definición | [`rpmMargin`](../../../../lean/QICNLeanV2/MultiRateSeparation.lean#L226) |
| A2 | Teorema | [`rpmMargin_pos`](../../../../lean/QICNLeanV2/MultiRateSeparation.lean#L229) |
| A2 | Teorema | [`selective_erasure_rpm_separation`](../../../../lean/QICNLeanV2/MultiRateSeparation.lean#L236) |

## Comparación descriptiva de los rivales

Mediana sobre las tres semillas del máximo error absoluto por trayectoria. Valores redondeados a seis decimales, en unidades sintéticas de salida. El pulso único coincide con la pausa de longitud cero. Las filas completas, incluidos RMSE y error terminal, constan arriba. Las medianas resumen estos ajustes sin seleccionar la mejor semilla.

| Canales | Protocolo | LINEAR_SS | R_leaky | R_gru | R_narx |
|---|---|---|---|---|---|
| 2 | single | 0.955358 | 1.213238 | 0.053120 | 0.075003 |
| 2 | oscillation | 1.380261 | 2.494051 | 0.664569 | 0.583287 |
| 2 | pause_0 | 0.955358 | 1.213238 | 0.053120 | 0.075003 |
| 2 | pause_5 | 2.078743 | 1.863033 | 0.696839 | 0.780762 |
| 2 | pause_20 | 2.717782 | 2.607087 | 0.971551 | 0.961649 |
| 2 | pause_80 | 2.799132 | 2.799653 | 0.990651 | 0.997551 |
| 2 | nested | 4.710716 | 1.249569 | 0.486875 | 1.029999 |
| 3 | single | 0.744386 | 1.391129 | 0.442878 | 0.147744 |
| 3 | oscillation | 1.553352 | 2.564799 | 0.707291 | 0.891627 |
| 3 | pause_0 | 0.744386 | 1.391129 | 0.442878 | 0.147744 |
| 3 | pause_5 | 2.817774 | 2.582340 | 1.381301 | 1.326441 |
| 3 | pause_20 | 4.056304 | 3.946349 | 1.804969 | 1.436500 |
| 3 | pause_80 | 4.294128 | 4.299364 | 1.901133 | 1.437152 |
| 3 | nested | 5.788773 | 1.312318 | 0.619289 | 1.009484 |

En las reversas anidadas de dos canales, el máximo mediano de R_gru es menor que el piso de 0.5 del stop escalar con lectura afín. La GRU no pertenece a esa familia. Este dato también muestra por qué el margen de un umbral no se debe extender a redes recurrentes arbitrarias.

## Auditoría Lean y conservación

Lean 4.31.0, Mathlib `fabf563a7c95a166b8d7b6efca11c8b4dc9d911f`. Los dos módulos compilaron individualmente con `-j 1 -DwarningAsError=true`, salida vacía y código 0. Una primera pasada integral se interrumpió por una pausa. La pasada que se informa aquí comenzó desde cero, en serie, con `python3 -B scripts/verify-lean.py --kernel-only --packages-dir "$PACKAGES" --receipt-dir "$RECEIPTS"`. Código 0, PASS, sin reutilizar recibos. SHA-256 local de summary.json `3efb835227ced36a62975cc1a3c9976cf4fb71377d8548f51c2e3fa8c9990f4e`. Los tiempos y el uso de memoria son específicos de la ejecución.

| Alcance | Fuentes con agregador | Declaraciones públicas | Símbolos del kernel |
|---|---:|---:|---:|
| QICNLean | 113 | 3096 | 4466 |
| QICNLeanV2 | 19 | 559 | 699 |
| Total | 132 | 3655 | 5165 |
| Dentro de V2, NoisyM4Identifiability | 1 | 23 | 28 |
| Dentro de V2, MultiRateSeparation | 1 | 21 | 23 |

El índice histórico de V2 tiene 548 consultas de axiomas distintas. El inventario de declaraciones públicas también cuenta declaraciones generadas. Cero sorry y cero axiomas adicionales. Solo Classical.choice, Quot.sound y propext. Los 94 imports directos de Mathlib conservan SHA-256 `275abda62fb9403544bacfdd4d99011bcf3b6b722c45cd73082b6016a0cf47a2`. `QICN_VETA1_SUMMARY="$RECEIPTS/summary.json" npm run test:veta1` comprobó cada recibo contra su fuente y dependencias, con 41 rechazos de control. El perfil experimental obtuvo 15. En Linux se cotejaron archivos CRLF escritos por Git y una lectura con finales mixtos simulados en memoria, con idéntico recibo experimental. Queda pendiente la ejecución nativa en Windows.

La verificación de software se limita al alcance indicado. El kernel comprueba las pruebas formalizadas. La correspondencia con una adquisición real, el carácter original de los resultados y la revisión humana permanecen abiertos.

### Compuertas de entrega

Las cuatro primeras filas se ejecutan con Node desde la raíz. Desde el marco, los nombres con dos puntos corresponden a `npm run`. Las filas kernel repiten test:p2-p3-p4, test:veta2-veta3 y test:veta1 con el resumen recién emitido. La fila ctrl corresponde a `python -B scripts/paso4b/test_veta1_research.py`. Los nombres de los dos programas sin extensión corresponden a F10. Las cinco filas siguientes pasan cada argumento a `--negative`. La última ejecuta `node scripts/verify-policy-and-regression.cjs --strict-policy`. Se registran los códigos observados.

~~~text
verify-canonical-integrity 0
verify-claim-registry 0
verify-canonical-release 0
audit-public-release-reproducibility 0
verify:release 0
verify:conservation:postmerge 0
verify:hygiene 0
test:hygiene 0
verify:lean:coverage 0
verify:math 0
verify:prose 0
test:front-d 0
test:phase1a 0
test:phase1b 0
test:phase1c 0
test:phase1d 0
test:phase2a 0
test:fasem:lote1 0
test:fasem:lote2 0
test:fasem:lote3 0
test:fasem:lote4 0
test:p0ab 0
test:p0cd 0
test:p1:paper1-basecore 0
test:lote-ab:validation-sigma1 0
test:paper4-paper10 0
test:p2-p3-p4 0
test:veta2-veta3 0
test:veta1 0
kernel-p234 0
kernel-vetas 0
kernel-veta1 0
ctrl 0
test_veta1_research 2
run_veta1_experiments 2
future 2
params 2
ops 2
alpha 2
prox 2
strict 2
~~~

Canon y registro PASS. Reproducibilidad pública PASS_WITH_TRACKED_GAPS. Se conservan los hallazgos de la distribución preexistente.

- `canon_manifest_has_pdf_only_sources`
- `pdf_release_manifest_has_pdf_only_entries`
- `pdf_release_manifest_has_dropped_entries`
- `pdf_release_manifest_contains_local_build_paths`
- `freeze_manifest_records_dirty_worktree_at_hardening_start`

Perfil de software PASS. LEGACY_EXACT_TUPLE_REGRESSION_PASS, v35 6/6. POSTMERGE_CONSERVATION_PASS, qicn.phase1b.conservation-pins.v11, VERIFIED_ANCESTORS, 420 inmutables, 15 rutas de actualización acumuladas. Las cuatro rutas encadenadas desde 026574c dieron EXACT_DISK_MATCH y cada alteración de un byte produjo CONTENT_MISMATCH. Matriz sin cambios, 250 exactas, 26 finitas o parciales, 170 pendientes de Mathlib y 16 empíricas o limitadas al protocolo. Las 462 correspondencias son un control de inventario. La política sigue bloqueada.

BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false
