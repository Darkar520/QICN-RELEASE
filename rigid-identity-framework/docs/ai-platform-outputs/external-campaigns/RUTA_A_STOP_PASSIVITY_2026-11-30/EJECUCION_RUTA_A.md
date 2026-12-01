# Ejecución de Ruta A · Pasividad discreta y contraste experimental

La comparación sintética cumplió la hipótesis de autoridad de realimentación. Para $\rho=0{,}9985$, la razón RMS de fuerza de memoria a fuerza de entrada fue **15,236 %** con el acoplamiento pasivo y **0,04653 %** con el brazo limitado por pequeña ganancia. En los registros primarios de Silverbox y Bouc-Wen, el modelo pasivo quedó por detrás de ambos modelos QICN de referencia preregistrados. Los resultados falsan H1 en esos registros. H1 exigía un NRMSE estrictamente menor que el de los dos comparadores. `external_support_certified=false` y `external_holdout_used=false`.

Base `36e4f8dbc16185775d044d7dc11fbe3c0b78513f`. Prerregistro independiente `6b58373`. Primer commit del prototipo y controles `e7c6bc0`. Revisión de código, pruebas y adenda sellada `41e2124f508b886025d33939159ce1e0c5901bf6`. El sello común tiene SHA-256 `d0cd01c030b3bf2de210d9b8f695bd63b862ec095e762170c1c60e358ea0032b`.

## Evidencia formal

`formal_lean4_proof`. `npm run verify:v2` terminó con código 0 en WSL2 y registró `Lake version 5.0.0-src+68218e8 (Lean version 4.31.0)` y `Build completed successfully (1720 jobs).`. Se auditaron 98 declaraciones públicas, 39 del módulo nuevo. El recibo `verify-v2-41e2124.log` conserva `sorry=0`, `extra_axioms=0`, `external_support_certified=false` y `external_holdout_used=false`. El conjunto permitido es `propext`, `Classical.choice` y `Quot.sound`. La compilación configurada por el proyecto emitió 50 avisos de estilo en el módulo nuevo, incluidos espaciamiento, longitud de línea y encabezado.

Los nombres de la tabla pertenecen a `QICNLeanV2.StopPassivity`. El verificador exige que el conjunto de declaraciones públicas del código coincida con las consultas de axiomas del auditor.

| Obligación | Declaraciones auditadas |
| --- | --- |
| Proyección y almacenamiento | `stopStep`, `storage`, `clamp_variational`, `stop_motion`, `stop_storage`, `stop_incremental_storage` |
| Banco ponderado y composición | `bankPort`, `bankEnergy`, `bank_storage`, `bank_incremental_storage`, `passive_blocks` |
| Balance colocado y Lyapunov | `oscillatorEnergy`, `midpoint_balance`, `passive_closed_step`, `closed_unforced_lyapunov`, `passive_closed_incremental` |
| Resolución del puerto | `portEquation`, `port_strong_monotonicity`, `port_unique`, `port_exists`, `port_closed_form` |
| Planta de cuarto de vuelta | `quarterTurn`, `quarter_turn_positive_damping`, `quarter_turn_midpoint`, `quarter_turn_square`, `quarterResponse`, `quarter_turn_next_impulse`, `quarter_turn_impulse`, `quarter_turn_odd_impulse` |
| Norma geométrica y separación | `phaseBlindLower`, `quarter_turn_even_impulse_sum`, `quarter_turn_paired_impulse_sum`, `small_gain_weight_linear`, `gain_separation` |
| Controles negativos y alcance | `negative_weight_counterexample`, `positive_feedback_counterexample`, `wiping_out_up`, `wiping_out_down`, `remanent_equilibrium` |

Para $k>0$, $D\ge0$ y $\alpha_i\ge0$, la energía conjunta decrece en entrada nula. El paso usa el mismo desplazamiento en la planta de punto medio y en la memoria. Su balance resta $D d^2$ y el almacenamiento del incremento de memoria al trabajo externo $f d$. La desigualdad incremental es entre trayectorias con los mismos radios y pesos. El contraejemplo de signo positivo prueba aumento de energía en un paso. Con planta Schur y un banco saturado de fuerza acotada, la cota BIBS excluye divergencia global por ese cambio de signo. La remanencia admite equilibrios no nulos y limita la conclusión de convergencia. Una excursión común de al menos $2r$ borra la memoria de un stop. Durante un prefijo finito arbitrario puede persistir dependencia de la condición inicial. [Nota formal y supuestos](NOTA_FORMAL_STOP_PASSIVITY.md).

En la familia de cuarto de vuelta, $A^2=-\rho^2I$ y el par sucesivo de coeficientes impulsionales en posición es $(-\rho^2)^n(1+\rho^2)/8$. La serie absoluta de los pares da $\gamma=(1+\rho^2)/(4(1-\rho^2))$. Para esa planta y la política suficiente $2\alpha\gamma<1$, el teorema `small_gain_weight_linear` da $\alpha<4(1-\rho)$. El balance pasivo admite un peso total fijo para cada $0<\rho<1$. La razón de fuerzas observada depende también de la excitación y la memoria.

## Diseño ejecutado y procedencia

Tres bloques colocados de dos estados mecánicos y ocho stops cada uno. Prefijo causal de 32 muestras y recorrido libre desde $t=32$. Presupuesto común de 128 parámetros y 1.024 operaciones totales, con `taps_shared=0`. El prototipo usa **95 parámetros**, 466 operaciones aritméticas, 498 comparaciones y selecciones, 964 operaciones totales en recorrido libre y 977 durante el prefijo. El coste discreto incluye la red de ordenación y la proyección. La decodificación de los parámetros se hace fuera del paso. El adjunto del prototipo fue `5.7112557738658865e-11`, con umbral estricto `2e-9`.

Se usaron semillas 101, 271 y 911. El ajuste comparte el optimizador histórico de 250 pasos Adam y hasta 300 de L-BFGS. Los lotes tienen longitud 544, incluidos 32 pasos de prefijo. Se usaron 16 ventanas de entrenamiento en Silverbox y 8 en los otros dos bancos. Se seleccionó por menor error de validación entre los ajustes que cumplieron el criterio de optimización. Los pesos de los comparadores proceden del sello histórico de Camino 1C con el mismo techo, cero retardos FIR y el mismo prefijo. La capacidad concreta de las familias difiere. El contraste entre arquitecturas y ajustes es descriptivo.

| Caso | Entrenamiento | Validación | Semilla | NRMSE validación | VR validación (%) |
| --- | --- | --- | ---: | ---: | ---: |
| Silverbox | SNLS80mV `[40960,106496)` | SNLS80mV `[110592,131072)` | 911 | 0,117269 | 98,309 |
| Bouc-Wen | multisine `[0,5734)` | multisine `[6144,8192)` | 101 | 0,196247 | 95,607 |
| Oscilador | `synthetic-train-80101` | `synthetic-validation-80271` | 911 | 0,106029 | 98,949 |

El `prepare` terminó con código 0. Se verificaron las tres huellas de `freeze.json` contra `seal.json` con el árbol limpio y sin archivos de puntuación. Después se invocó `score`. Un proceso independiente reprodujo los 25 artefactos oficiales byte a byte y emitió `BYTE_IDENTICAL_SCORE_REPLAY`. Los archivos de origen de la tabla se usaron en solo lectura.

| Banco | Archivo | SHA-256 | Procedencia |
| --- | --- | --- | --- |
| Silverbox | `Silverbox.zip` | `2398dda503ac4c30f46c7a1ba09d8a8864d001cc71bbeb59f207a054cc592d8c` | Hardware físico. Sin licencia publicada en el catálogo registrado. [Fuente](https://www.nonlinearbenchmark.org/benchmarks/silverbox) |
| Bouc-Wen | `BoucWenFiles.zip` | `de16610a9011d1c246690f35eeda0b977e5598d11abb03acfada5c2548433580` | Simulador de terceros v1, CC BY-SA 4.0. [Fuente](https://www.nonlinearbenchmark.org/benchmarks/bouc-wen) |
| EMPS | `EMPS.zip` | `f0e575c2aba2cb1e236516eefb17674b7e1e4a28de6bfcdc5b5ad68193ef9f59` | Procedencia histórica. Sin licencia publicada en el catálogo registrado. [Fuente](https://www.nonlinearbenchmark.org/benchmarks/emps) |

El NRMSE es el RMS del error en el tramo libre dividido por la desviación estándar de salida de entrenamiento. La VR es $1-\operatorname{MSE}/\operatorname{Var}(y_\text{prueba})$ en el mismo tramo. En cada registro primario hay una adquisición independiente. Se conserva el veredicto `DESCRIPTIVE_ONLY_SINGLE_ACQUISITION`, $p_\mathrm{bilat}=1{,}0$ e intervalo sin extremos finitos. SNLS80mV es un diagnóstico de otra ventana de la adquisición de entrenamiento y cuenta con cero adquisiciones independientes añadidas.

Para reproducir desde la revisión sellada, se usan las dependencias fijadas para Camino 2, Lean 4.31.0 y un directorio de evidencia externo al repositorio. Desde el directorio interno del proyecto, con `OPENBLAS_NUM_THREADS=1`, las etapas son las siguientes. `EVIDENCE`, `DATA`, `REFERENCE` y `LEAN_RECEIPT` representan el directorio de evidencia, el de archivos de origen, la corrida oficial de Camino 1C y el recibo de Lean, respectivamente.

```sh
npm run verify:v2
npm run verify:ruta-a:controls -- --output "$EVIDENCE/controls-01"
npm run verify:ruta-a:controls -- --output "$EVIDENCE/controls-02"
npm run verify:ruta-a -- --output "$EVIDENCE/official" --data-dir "$DATA" --reference-dir "$REFERENCE" --lean-receipt "$LEAN_RECEIPT" --phase prepare
npm run verify:ruta-a -- --output "$EVIDENCE/official" --data-dir "$DATA" --reference-dir "$REFERENCE" --lean-receipt "$LEAN_RECEIPT" --phase score
```

En Windows, se cierran las compilaciones WSL antes de los ajustes JAX. Al completar `prepare`, se cotejan las huellas de los congelados con `seal.json`. Se invoca `score` de nuevo en un proceso independiente, sobre la misma revisión, y se cotejan los hashes antes y después. La suite de controles recibe el directorio de datos en `QICN_RUTA_A_DATA_DIR`.

## Tabla 1 · Silverbox

`retrospective_external_benchmark_uncertified`. Registro primario Schroeder80mV `[10584,11608)` con 992 pasos libres. Veredicto crudo `RIVAL_MATCHES_OR_EXCEEDS_QICN`, `h1=false`. Los tres rivales recurrentes obtuvieron menor NRMSE.

| Modelo | NRMSE | VR (%) |
| --- | ---: | ---: |
| `QICN_stop_passive` | 0,729901 | 50,108 |
| `QICN_stop_passive_H0` | 2,720428 | −593,073 |
| `QICN_stop_cl` | 0,558887 | 70,748 |
| `QICN_stop_ff` | 0,568307 | 69,754 |
| `QICN_stop_ff_matched` | 0,552572 | 71,405 |
| `LINEAR_SS` | 0,728880 | 50,247 |
| `R_gru` | 0,218230 | 95,540 |
| `R_leaky` | 0,389366 | 85,802 |
| `R_narx` | 0,186678 | 96,736 |
| `ARX` | 0,733117 | 49,667 |

### Diagnóstico de amplitud SNLS80mV

Ventana `[0,40000)` con 39.968 pasos libres. Veredicto crudo `RIVAL_MATCHES_OR_EXCEEDS_QICN`, `h1=false`. La ventaja frente a la referencia lineal fue pequeña y los tres rivales conservaron menor NRMSE.

| Modelo | NRMSE | VR (%) |
| --- | ---: | ---: |
| `QICN_stop_passive` | 0,248902 | 93,412 |
| `QICN_stop_passive_H0` | 1,990763 | −321,460 |
| `QICN_stop_cl` | 0,184477 | 96,381 |
| `QICN_stop_ff` | 0,187243 | 96,272 |
| `QICN_stop_ff_matched` | 0,183336 | 96,426 |
| `LINEAR_SS` | 0,251006 | 93,300 |
| `R_gru` | 0,089001 | 99,158 |
| `R_leaky` | 0,144255 | 97,787 |
| `R_narx` | 0,149135 | 97,635 |
| `ARX` | 0,255411 | 93,063 |

## Tabla 2 · Bouc-Wen

`third_party_simulator_uncertified`. Registro `sinesweep` con 152.968 pasos libres. Veredicto crudo `RIVAL_MATCHES_OR_EXCEEDS_QICN`, `h1=false`. El modelo pasivo superó a `R_narx`. `R_gru` y `R_leaky` conservaron menor NRMSE.

| Modelo | NRMSE | VR (%) |
| --- | ---: | ---: |
| `QICN_stop_passive` | 0,304782 | 90,357 |
| `QICN_stop_passive_H0` | 0,984934 | −0,704 |
| `QICN_stop_cl` | 0,194479 | 96,074 |
| `QICN_stop_ff` | 0,119641 | 98,514 |
| `QICN_stop_ff_matched` | 0,117694 | 98,562 |
| `LINEAR_SS` | 0,249059 | 93,561 |
| `R_gru` | 0,072359 | 99,456 |
| `R_leaky` | 0,074467 | 99,424 |
| `R_narx` | 0,976910 | 0,930 |
| `ARX` | 0,253208 | 93,344 |

La intervención `QICN_stop_passive_H0` pone a cero el puerto de fuerza de memoria y mantiene fijos los demás pesos aprendidos, la secuencia de entrada y el prefijo observacional. Se aplica al recorrido completo del algoritmo con su calibración, que también puede cambiar de trayectoria. El aumento de error en las tres ventanas cuantifica la dependencia de estas predicciones del puerto en el modelo congelado. Aislar el puerto de un modelo aprendido y comparar familias entrenadas por separado responden a preguntas diferentes. La alta autoridad por bloque puede coexistir con error predictivo superior.

## Sección 3 · EMPS

`retrospective_external_benchmark_uncertified`. El artefacto dedicado conserva `historical_verdict=BLOCKED_EMPS_IN_DISTRIBUTION` y `current_scope=NO_POSITION_INTEGRATOR_CERTIFIED`. Ruta A reutilizó las métricas históricas de EMPS y `DATA_EMPS_PULSES` sigue cerrado. La energía con $k=0$ controla velocidad y memoria. La posición puede acumular desplazamiento. La posición cuasi-integradora queda fuera del certificado aplicado a los tres bloques Schur.

VR histórica (%) en validación sin pulsos `DATA_EMPS [18000,24841)`. La regla de Camino 1C requería VR integrada estrictamente superior a 50 % para las siete familias. El fallo previo al cambio de excitación impide atribuir el resultado a pulsos. [Dossier de Camino 1C](../CAMINO1C_CLOSED_LOOP_STOP_2026-11-30/EJECUCION_CAMINO1C.md#diagnóstico-emps).

| Familia de Camino 1C | VR directa (%) | VR integrada (%) |
| --- | ---: | ---: |
| `QICN_stop_cl` | 22,716 | 77,897 |
| `QICN_stop_ff` | 58,787 | 79,176 |
| `QICN_stop_ff_matched` | 49,139 | 93,024 |
| `LINEAR_SS` | 70,683 | 98,655 |
| `R_gru` | 87,024 | −48,805 |
| `R_leaky` | 94,331 | 97,328 |
| `R_narx` | 22,516 | 27,695 |

## Sección 4 · Oscilador sintético

`synthetic_control_or_oscillator`. Veredicto crudo de autoridad `SYNTHETIC_AUTHORITY_CRITERION_MET`. Se mantuvieron planta, radios, proporciones de pesos y excitación en el contraste de cada polo. El brazo pequeño usa realimentación explícita causal y la cota $2\alpha\gamma=19/20$. El acoplamiento pasivo resuelve implícitamente el puerto colocado en el punto medio y mantiene $\alpha=7/5$. La autoridad es $\operatorname{RMS}(q)/\operatorname{RMS}(f)$ sobre el sufijo libre.

| $\rho$ | $\gamma$ exacta | Escala exacta de pesos del brazo pequeño | Autoridad pasiva (%) | Autoridad pequeña ganancia (%) | Error absoluto máximo contra bisección |
| ---: | --- | --- | ---: | ---: | ---: |
| 0,90 | `181/76` | `361/2534` | 13,2811 | 2,58854 | 2,9143×10⁻¹⁶ |
| 0,99 | `19801/796` | `3781/277214` | 14,9152 | 0,311504 | 5,8287×10⁻¹⁶ |
| 0,9985 | `7988009/47964` | `32547/15976018` | 15,2360 | 0,0465280 | 5,2736×10⁻¹⁶ |
| 0,9999 | `199980001/79996` | `54283/399960002` | 15,2936 | 0,00309970 | 5,5511×10⁻¹⁶ |

En el polo primario, el máximo peso total permitido por el brazo pequeño fue `227829/79880090`. La razón de autoridades fue aproximadamente 327,5. El mayor residuo energético positivo de la cuadrícula fue `8.890457814381136e-17`. Para el polo primario, H0 requería al menos 10 % de autoridad pasiva, menos de 1 % bajo pequeña ganancia y error contra el oráculo inferior a $10^{-9}$. En los cuatro polos requería residuo energético inferior a $10^{-9}$. Esta prueba con parámetros conocidos compara un paso de producción con un oráculo independiente de bisección. El criterio experimental mide el contraste de esas dos realizaciones. La separación de escalas de la cota se apoya en la prueba formal.

La corrida aprendida usa otro estimando. En `synthetic-test-80911`, con 4.064 pasos libres, obtuvo `SYNTHETIC_LEARNED_ROLLOUT`. NRMSE de `QICN_stop_passive` 0,065348 y VR 99,553 %. Al cortar el puerto, NRMSE 4,323382 y VR −1.858,270 %. La semilla 271 tuvo MSE normalizado de validación 23,67778. La dispersión entre semillas limita las conclusiones sobre la robustez del ajuste.

## Certificados racionales y comprobación independiente

`EXACT_RATIONAL_CERTIFICATES_AND_SEALED_ARTIFACTS_VERIFIED`. Se reconstruyeron con aritmética racional las nueve matrices de planta aprendidas, sus nueve matrices $P$ y los respectivos residuos, además de los cuatro certificados de la cuadrícula sintética. Para cada bloque se comprobó $k,D>0$, $r_i>0$, $\alpha_i\ge0$, $\det P>0$, $P_{11}>0$ y $P-A^\mathsf{T}PA=I$. Las matrices vinculadas al sello por SHA-256 se encuentran en los `freeze.json` y `authority-study.json`. Los decimales siguientes son resúmenes.

| Caso | Bloque | $\rho(A)$ | $k$ | $D$ | $\det P$ | Cota de contracción al cuadrado | Cota de fuerza de memoria |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Silverbox | 1 | 0,952986 | 0,015450 | 0,096608 | 1997,003 | 0,997150 | 0,423291 |
| Silverbox | 2 | 0,984044 | 0,475128 | 0,035988 | 1143,089 | 0,986155 | 0,138837 |
| Silverbox | 3 | 0,714282 | 0,264349 | 0,691527 | 8,187 | 0,858272 | 0,089987 |
| Bouc-Wen | 1 | 0,994839 | 0,014446 | 0,010386 | 168028,050 | 0,999710 | 0,191805 |
| Bouc-Wen | 2 | 0,973535 | 0,109414 | 0,055097 | 1033,461 | 0,990578 | 0,005735 |
| Bouc-Wen | 3 | 0,182401 | 2,489552 | 3,035820 | 2,299 | 0,696617 | 0,140684 |
| Oscilador | 1 | 0,960155 | 0,008484 | 0,081450 | 4945,189 | 0,998655 | 0,129623 |
| Oscilador | 2 | 0,507929 | 4,491754 | 2,504366 | 3,683 | 0,774658 | 0,238711 |
| Oscilador | 3 | 0,999565 | 3,819423 | 0,001702 | 2007130,401 | 0,999714 | 0,128525 |

La cota de fuerza es $\sum_i \alpha_i r_i$ en unidades internas. Para $\sigma=\sqrt{1-1/\operatorname{tr}(P)}$, en recorrido libre se tiene $\lVert x_t\rVert_P\le \sigma^t\lVert x_0\rVert_P+\lVert B\rVert_P(\sup |f|+\sum_i\alpha_i r_i)/(1-\sigma)$, con $x_0$ el estado al terminar el prefijo. La cota usa el modelo racional del paso. Se comprobaron también los residuos de la trayectoria en coma flotante. El máximo fue 5,567×10⁻¹⁸ en Schroeder, 1,035×10⁻¹⁶ en SNLS, 2,487×10⁻¹³ en Bouc-Wen y 3,155×10⁻¹⁷ en el registro sintético aprendido. Las razones por bloque en esos registros están en `scored-*.json`. Algunas superan uno cuando la fuerza exógena del bloque es pequeña.

## Regla de Superación Documentada

| Decisión anterior al sello | Evidencia y efecto sobre el experimento |
| --- | --- |
| Puerto colocado de punto medio y extensión formal en documento dedicado | Preserva archivos activos de BaseCore y el registro de teoremas. La energía conjunta cancela el trabajo de memoria con exactamente el mismo desplazamiento. Los contraejemplos prueban necesidad del signo en el balance. |
| Solución exacta por quiebres ordenados | La red de 24 comparadores por bloque y sumas prefijas implementa la misma rama afín. La existencia y unicidad del escalar y la fórmula condicional de rama se verificaron en Lean. El oráculo usa bisección independiente. |
| Cota geométrica de pequeña ganancia con norma inducida exacta | Concede al brazo de pequeña ganancia el margen que corresponde a la norma, sin degradarlo por una sobrecota. El módulo prueba las series par e impar y la cota lineal de peso. Se mantuvieron $\rho$, radios, entrada, proporciones y umbral de criterio. |
| Reutilización de comparadores congelados | Las métricas proceden del sello histórico y se valida la huella del registro puntuado. Se conserva el alcance retrospectivo y se evita reoptimizar con conocimiento de los registros. |
| Exclusión de pulsos EMPS | El prerregistro exige estabilidad de posición o diagnóstico validado de integrador parcial antes de abrir pulsos. El prototipo certificado es Schur y se informa solo del diagnóstico histórico. |

La adenda y su última modificación están comprometidas antes del sello. Durante la recuperación de la auditoría se aisló una entrada inválida de caché de Lake y se reanudó en WSL. La verificación nativa auxiliar había terminado en un error de lectura de dependencias. Conserva valor de diagnóstico del entorno y está separada del recibo oficial.

## Límites científicos

H0 identifica una ventaja certificable de autoridad para el acoplamiento colocado y la familia analizada. H1 falló en ambos bancos primarios pese a la dependencia funcional del puerto intervenido. El resultado limita la hipótesis de transferencia predictiva de esta arquitectura a esos dos registros y presupuestos. La comparación histórica cambia parametrización y entrenamiento efectivo, y el contraste sintético combina discretización del puerto y amplitud de realimentación. El balance energético y la existencia del paso establecen propiedades del modelo. Identificar la dinámica observada requiere evidencia predictiva adicional. Los bancos externos son retrospectivos, el hardware y el simulador se mantienen separados y la validación externa certificada sigue abierta.

## Controles y compuertas

Se ejecutaron los 10 controles y las cuatro guardas en procesos aislados en dos pasadas. Ambas conservan los mismos resultados y las mismas huellas de los logs por control. La comprobación emitió `BYTE_IDENTICAL_CONTROLS_REPLAY`.

### Veredictos crudos de los controles

| Control | Código | Veredicto | SHA-256 del log en cada pasada |
| --- | --- | --- | --- |
| `adjoint` | 2 | `BLOCKED_ADJOINT` | `c1fc1ae55200bfed570a1caf31b30453cd90a5007440d2b7f39eb85886b914bc` |
| `budget` | 2 | `BLOCKED_HYSTERESIS_BUDGET` | `3f0bca520447a9f87446eb0505388188fd758dc1949cbeda416c20ee0f99d377` |
| `kyp_or_energy` | 2 | `BLOCKED_PASSIVITY_CERTIFICATE` | `7268a859850728b1207f35c991af7a1d3fc77fc4812ba31931c2bdabb8c4f1f3` |
| `label_separation` | 2 | `BLOCKED_SIMULATOR_MIXED_WITH_HARDWARE` | `73e1752202a9778c3399a9e07ec6621303ca4ec91ab7d57e0b6d9bfb3eea7cde` |
| `leak_future_y` | 2 | `BLOCKED_HOLDOUT_LEAK_OR_TEACHER_FORCING` | `22fe3ceb2be5ecfd083f0a033065110b94f31377556e19e5283e39468660825c` |
| `ops` | 2 | `BLOCKED_HYSTERESIS_OPS_BUDGET` | `0161ed55f7335698aa83f1d145ec43644dfc017fcd550fcc47a890d7e572020d` |
| `passivity_sign` | 2 | `BLOCKED_PASSIVITY_CERTIFICATE` | `7268a859850728b1207f35c991af7a1d3fc77fc4812ba31931c2bdabb8c4f1f3` |
| `replay_tamper` | 2 | `BLOCKED_HYSTERESIS_REPLAY` | `2c1e3f778cf4573139f42b13f9e95f10485b53fd92422db63cc194e7aefabbc9` |
| `sha256` | 2 | `BLOCKED_EXTERNAL_DATA_SHA256` | `de559f505d1f9c70e0290169898b2176f56d97e820487d6c90772fb08756e0de` |
| `taps_symmetry` | 2 | `BLOCKED_ASYMMETRIC_TAPS` | `734a98ff06b9416bdcd1c1c63f0df073ae7e261e313590b58d9f93c2bc1626c7` |
| Guarda `BLOCKED_OUTPUT_INSIDE_REPOSITORY` | 2 | `BLOCKED_OUTPUT_INSIDE_REPOSITORY` | En resumen de controles |
| Guarda `BLOCKED_OUTPUT_NOT_DIRECTORY` | 2 | `BLOCKED_OUTPUT_NOT_DIRECTORY` | En resumen de controles |
| Guarda `BLOCKED_OUTPUT_REQUIRED` | 2 | `BLOCKED_OUTPUT_REQUIRED` | En resumen de controles |
| Guarda `BLOCKED_PYTHON_ENV` | 2 | `BLOCKED_PYTHON_ENV` | En resumen de controles |

Conservación en árbol y copia aislada. `PRESERVATION_SHA256_EXACT` sobre 445 rutas, 432 de Camino 1C conservadas literalmente y tres excepciones autorizadas de instrumentación. Se preservaron los programas congelados y los dossiers cerrados.

Las tres compuertas de raíz y `verify:v1` terminaron con código 0 en copia aislada en la revisión de la campaña. `verify:release` emitió `V35 all legacy verification: PASS; passed=6/6`. Pasaron matemática, prosa y cobertura Lean. `test:hygiene` terminó con código 0 y `verify:hygiene` reportó cero errores. Las compuertas de integridad, registro y release emitieron `PASS`. Integridad anotó `working_tree_not_clean_at_hardening_start` para la copia aislada. El árbol fuente estaba limpio durante la corrida.

### Adjudicaciones preservadas

| Versión | Veredicto crudo | Soporte externo certificado | SHA-256 del JSON en la copia aislada |
| --- | --- | --- | --- |
| v25 | `INTERNAL_DIAGNOSTIC_PASS_SYNTHETIC_ONLY` | `false` | `9fb20802039040fe5549b5426959051900e3fbbae4c543a61626d524b3257402` |
| v26 | `INTERNAL_DIAGNOSTIC_PASS_SYNTHETIC_ONLY` | `false` | `0214f4686b4fb2fb6bb36af0270125f6626b2e83c60ee11b18392e0d88d518b7` |
| v27 | `BLOCKED_MULTIPLE_GATES` | `false` | `a399310559da01db3797b5f3fa872a104cea08cc548423633597f9390908de4e` |
| v28 | `BLOCKED_MULTIPLE_GATES` | `false` | `fc7094d066d2b9b6e5dc18e9cf233ab4bd8c621a5e3d7804937aeb813ace3120` |
| v29 | Sin recibo de adjudicación independiente | — | — |
| v30 | `BLOCKED_MULTIPLE_GATES` | `false` | `62986937e1258a277acb28e69e71bc89b783f964004dd0af6ff2d5cc52d39f12` |
| v31 | `BLOCKED_FOUNDATION_FIRST_GATES` | `false` | `ca70e7affba395a5294067fda3ea2233147bcf5e1c45955b482960e6418bc3cc` |
| v32 | Sin recibo de adjudicación independiente | — | — |
| v33 | Sin recibo de adjudicación independiente | — | — |
| v34 | `BLOCKED_FOUNDATION_FIRST_GATES` | `false` | `035a7a249376d43aa8c9a81ee5071f78cf32f87c492a207792a378a31234bb43` |

`verify:v1` ejecuta la cadena v25, v26, v27, v28, v30 y v31. v34 figura como recibo conservado. Los estados de adjudicación sintética mantienen `external_support_certified=false`.

## Inventario SHA-256 de la corrida oficial

| Artefacto en el directorio de evidencia | SHA-256 |
| --- | --- |
| `official/BoucWen/freeze.json` | `02696933a0894094d9763b93998aeb978404b79d8c89f54c0ee2690fb064f385` |
| `official/BoucWen/inputs.json` | `6b89adaa8ebd904687c1d61cbed44c07ff7c6c0baa23bc3bad51dcb8c6f81eeb` |
| `official/BoucWen/scored-00.json` | `bbe84d5f755bfffee7c2e8603652be8f44415e7e0a3dc18a99453b56ccef8767` |
| `official/BoucWen/seed-101.json` | `3dc71c7039a7e14ea7bf8b1275e0f5f9762a96e8650b33a4ba452d85f573213f` |
| `official/BoucWen/seed-271.json` | `56be645e1ef2fe847eff9ad447e891f64b603aa25fce303215ce3385bbb9ae98` |
| `official/BoucWen/seed-911.json` | `acbdc3cbcfc2f60b35e9e0d0eff0d8fea7ad0cdc9340e96dab4a60c01b2fb639` |
| `official/Oscillator/freeze.json` | `79d34ade0ce56da09f1c36d94982a15784e2300a81fc7668e5a9118a65d1da96` |
| `official/Oscillator/inputs.json` | `33b2195e18f374f23b2509f3f2ee2f99166a4ec3a7210895de5f0ea7fbe69fec` |
| `official/Oscillator/scored-00.json` | `625c383083efd0717a0bce023e421a99e51fb2d6fa69d268fb9582ba1112c0d7` |
| `official/Oscillator/seed-101.json` | `eb1f95d3a6a46549d27210d043a961e893a1e0003268b2132f1208835ae1db3b` |
| `official/Oscillator/seed-271.json` | `587cc64bcf87eccb567fbd3d092e78553bcf87f48ced958f4f7d8be962751d62` |
| `official/Oscillator/seed-911.json` | `97aacfee245c4b346631e24fc0ca38179344c67f133d8a3651e1de4676218874` |
| `official/Silverbox/freeze.json` | `a2822f3aad5b4b33b14a0ec4bd814184f363bb55a9aa91a13140b47271b28ce5` |
| `official/Silverbox/inputs.json` | `ab844be255fd7d4248d614b8f066cef81d3dfa079921f8dce31359755667389d` |
| `official/Silverbox/scored-00.json` | `34020f1f9fa2d5862a354a7c6065e3270850121aafe227a610f4d96b6396892b` |
| `official/Silverbox/scored-01.json` | `ff77c2236b18cc95e0fdc0d7408cab1ce7001f7bb6a50e6b2408654709597033` |
| `official/Silverbox/seed-101.json` | `bb24a198428fe0d058e3879df624563bb1565bd23f505a864a50f588dc66cbcd` |
| `official/Silverbox/seed-271.json` | `b2d61386b13d4485ce036ee01f91040d830bea1745f3c9ac9adee882b44082e6` |
| `official/Silverbox/seed-911.json` | `4ab6b1d951658c8701e2442eaae58e9b88e57725521a1002b12b420c7f9de58e` |
| `official/authority-study.json` | `376b3b6982c6516f5eed2b77ae5bab0e787e83d392c62f84c72d036e5649b6a3` |
| `official/emps-diagnostic.json` | `53aead14e8bb741b85ffab1b2a2e88128dc84b7c9403e890ed21a510f0df2925` |
| `official/hardware-scores.json` | `2a76f74df56c7f3da588d1fe8c69574b757a82b96dffceddb9a4d48ff57a6d89` |
| `official/seal.json` | `d0cd01c030b3bf2de210d9b8f695bd63b862ec095e762170c1c60e358ea0032b` |
| `official/simulator-scores.json` | `d56a3154569378dc81d1c72686bdee27795fa823670159288b8a301b81fe270c` |
| `official/synthetic-scores.json` | `5654c826ede92489e1636d17d9dcfec16129026925b7f4fa331d8a26ba589e36` |

### Recibos de la corrida y las verificaciones

| Recibo en el directorio de evidencia | SHA-256 |
| --- | --- |
| `official-prepare.log` | `331e402cc5b6268053dcd7da4b30072fb8133bae6dadcf8ad4abb096d61ff9ef` |
| `official-seal-verified.log` | `7c5a8085ccd2cbef2a387802ef0027ac1ffb5cacbbdd9eeb976b986f3e846cb7` |
| `official-score.log` | `a72619d163c6101c7b6d9b2be0673656e3e5e8e370e64fc004f078333977003a` |
| `official-replay.log` | `a72619d163c6101c7b6d9b2be0673656e3e5e8e370e64fc004f078333977003a` |
| `official-independent-replay.log` | `98b45934f1e18fa86b2ec6c573e32832f4be5130e5374b842f19a983199c238b` |
| `official-rational-audit.log` | `dfc5868e91063b9e4264f0b8f0c960456abc1513c580897e33d869c60882eacf` |
| `official-replay-before.json` | `ccca27a73d0ad963629db9e3a30678346726c2d25570363d1d1d8371a5cac02a` |
| `official-replay-after.json` | `ccca27a73d0ad963629db9e3a30678346726c2d25570363d1d1d8371a5cac02a` |
| `verify-v2-41e2124.log` | `41db2349ddfeeb2943f603b06154f7516403580f50746eaabcc489b9be3b887b` |
| `formal-build-artifact-hashes.json` | `5b2b3aa0f746fe4334703c16b3e6b6e0b52f52c58003c84dfd7eba7828639171` |
| `lean-build/lib/lean/QICNLeanV2/StopPassivity.olean` | `18126c44a2899376e17d01db1e1c634589ef7667215ac1786ad4c76b15714ba9` |
| `lean-build/lib/lean/QICNLeanV2.olean` | `1837b1f31b28a888954f083d6bf4a1a5217fa99d4da6ca3fe463f3ed5eb7d6fd` |
| `conservation-41e2124.log` | `0522cbf1918886ad92deb9688592f74557337d8cdcd70caef7503630d917501b` |
| `isolated-copy-final.log` | `c71e86e114f1666422f6c38dbf66bf49937c339a5d6344995429e79777c14f7e` |
| `isolated-gates-final.jsonl` | `b1f8d7b8b6e0844c4d8a5a08b412f03d2ebf58e611ce216c351fe8e1f0f76d5f` |
| `final-conservation-isolated.log` | `0522cbf1918886ad92deb9688592f74557337d8cdcd70caef7503630d917501b` |
| `final-canonical-integrity.log` | `1851aaa6c715e205cc8a81e7547231a04b71970915cfdcab5755a6431ab88dbf` |
| `final-claim-registry.log` | `0d2576f8b6cc4dccb49e1dc71608c732c54bfc8cecbb959858d3d9ab96045a29` |
| `final-canonical-release.log` | `2249f83699067ef69b49955f545477698be731fca12abf6e58fca4c36624395d` |
| `final-verify-v1.log` | `95307c918ec421ee3680212273d352773be9bafed851d4590ea7bf6366b5adde` |
| `controls-final-01.log` | `e4c9db801b5b470d3a6d3219e064b73b9a49a778fdeab131ebae282f13de5670` |
| `controls-final-02.log` | `26ce16349ca1043da0061505f7cc741f76c3b15073f66913afdec9a63274664e` |
| `controls-final-replay.log` | `9e127876c1cd40ff1fb05390da5ad77b8a0f024503a66e48411b34ab0630974f` |
| `controls-final-01/controls-e2e-summary.json` | `325117893aaa0590655a3bff70000480e0f9dd11145ea8421c9d5831ce0f5dd5` |
| `controls-final-02/controls-e2e-summary.json` | `325117893aaa0590655a3bff70000480e0f9dd11145ea8421c9d5831ce0f5dd5` |

### Diagnósticos previos de entorno

| Registro auxiliar | SHA-256 |
| --- | --- |
| `lean-native-check-01.log` | `703c51d1dc5489d296256d269708c40758916b73f868ca72d2e2e42888f27b0b` |
| `lean-windows-restart.json` | `5b347c14d6fcd43ffc4b4405a207286d0634464cbe68c1d59ca24c2d5bf7d47e` |
| `lake-interrupted-config.trace` | `10b2a66888c58a54b277fe2e68fb6e87150c3cd2c537b7f6a2d84559017438c7` |
| `lean-watch-04.log` | `762a65a381075f7cf67c727a268d1b15d5846f81cf31a69738d919c9e65aee0c` |
