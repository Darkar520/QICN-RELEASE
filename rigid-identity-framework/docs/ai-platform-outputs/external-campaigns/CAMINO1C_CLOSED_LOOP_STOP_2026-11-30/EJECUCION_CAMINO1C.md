# Ejecución Camino 1C · Stop SISO en lazo cerrado

Base `7f84d53918a179a90080444e126ea74a9da2f9d1`. Evidencia retrospectiva. `external_support_certified=false` y `external_holdout_used=false`.

La intervención `QICN_stop_cl_H0` reutiliza los pesos de CL y elimina únicamente la realimentación de memoria durante todo el recorrido, incluido el prefijo. `QICN_stop_ff` reajusta el modelo anidado con 30 stops y `QICN_stop_ff_matched` usa 48 para igualar los 128 parámetros libres de CL.

## Procedencia y secuencia

El preregistro `cf17e87` precedió al código `fddb3df`. La adenda `20fba63` conservó las ventanas históricas y antecedió a todos los ajustes oficiales. El sello común tiene SHA-256 `ef7124d3d1d9cef4885200bf7022877708dbb3b96bf9562643d90c83bb3b6185` y fija el código `20fba63b88a97bc004834b11955861b9d7ae6da6`. La evaluación reprodujo los bytes de las filas y resúmenes, además de las huellas de cada serie predicha.

| Banco | Archivo SHA-256 | Procedencia y licencia |
| --- | --- | --- |
| Silverbox | `Silverbox.zip` · `2398dda503ac4c30f46c7a1ba09d8a8864d001cc71bbeb59f207a054cc592d8c` | Wigren y Schoukens (2013). Sin licencia explícita publicada. [Fuente](https://www.nonlinearbenchmark.org/benchmarks/silverbox) |
| BoucWen | `BoucWenFiles.zip` · `de16610a9011d1c246690f35eeda0b977e5598d11abb03acfada5c2548433580` | Noël y Schoukens, 4TU v1. CC BY-SA 4.0. [Fuente](https://doi.org/10.4121/12967592.v1) |
| EMPS | `EMPS.zip` · `f0e575c2aba2cb1e236516eefb17674b7e1e4a28de6bfcdc5b5ad68193ef9f59` | Janot, Gautier y Brunot (2019). Sin licencia explícita publicada. [Fuente](https://www.nonlinearbenchmark.org/benchmarks/emps) |

## Tabla 1 · Hardware Silverbox

`retrospective_external_benchmark_uncertified`. NRMSE con escala de entrenamiento y VR sobre el sufijo libre. Una adquisición independiente por prueba primaria, `DESCRIPTIVE_ONLY_SINGLE_ACQUISITION`, p bilateral = 1 e IC invertido no acotado.

### Schroeder80mV:10584:11608 · 992 pasos libres

`RIVAL_MATCHES_OR_EXCEEDS_QICN`. H1 frente a FF y LINEAR_SS, **sí**. CL mejora al FF de presupuesto igual, **no**. CL mejora al corte H=0 congelado, **no**. Rivales que igualan o superan a CL: R_gru, R_leaky, R_narx.

| Modelo | NRMSE | VR (%) | RMSE en unidad archivada | Δ NRMSE respecto a CL | NRMSE histórico |
| --- | ---: | ---: | ---: | ---: | ---: |
| `QICN_stop_cl` | 0.558887 | 70.748 | 0.03051166 | — | 0.58830 |
| `QICN_stop_ff` | 0.568307 | 69.754 | 0.03102591 | +0.009419 | — |
| `QICN_stop_ff_matched` | 0.552572 | 71.405 | 0.03016691 | -0.006315 | — |
| `QICN_stop_cl_H0` | 0.537535 | 72.941 | 0.02934598 | -0.021352 | — |
| `LINEAR_SS` | 0.728880 | 50.247 | 0.03979218 | +0.169993 | 0.72878 |
| `R_gru` | 0.218230 | 95.540 | 0.01191394 | -0.340658 | 0.16719 |
| `R_leaky` | 0.389366 | 85.802 | 0.02125687 | -0.169522 | 0.71216 |
| `R_narx` | 0.186678 | 96.736 | 0.01019143 | -0.372209 | 0.66148 |
| `ARX` | 0.733117 | 49.667 | 0.04002351 | +0.174230 | — |
| `MEAN` | 1.033361 | -0.002 | 0.0564149 | +0.474474 | — |

### SNLS80mV:0:40000 · 39 968 pasos libres

`RIVAL_MATCHES_OR_EXCEEDS_QICN`. H1 frente a FF y LINEAR_SS, **sí**. CL mejora al FF de presupuesto igual, **no**. CL mejora al corte H=0 congelado, **no**. Rivales que igualan o superan a CL: R_gru, R_leaky, R_narx.

SNLS comparte adquisición con entrenamiento. Este registro es un diagnóstico de amplitud y aporta cero unidades independientes adicionales.

| Modelo | NRMSE | VR (%) | RMSE en unidad archivada | Δ NRMSE respecto a CL | NRMSE histórico |
| --- | ---: | ---: | ---: | ---: | ---: |
| `QICN_stop_cl` | 0.184477 | 96.381 | 0.01007125 | — | 0.20204 |
| `QICN_stop_ff` | 0.187243 | 96.272 | 0.01022227 | +0.002766 | — |
| `QICN_stop_ff_matched` | 0.183336 | 96.426 | 0.01000898 | -0.001141 | — |
| `QICN_stop_cl_H0` | 0.175246 | 96.734 | 0.009567298 | -0.009231 | — |
| `LINEAR_SS` | 0.251006 | 93.300 | 0.01370334 | +0.066529 | 0.25108 |
| `R_gru` | 0.089001 | 99.158 | 0.004858889 | -0.095476 | 0.14347 |
| `R_leaky` | 0.144255 | 97.787 | 0.007875403 | -0.040222 | 0.64010 |
| `R_narx` | 0.149135 | 97.635 | 0.008141833 | -0.035342 | 0.60233 |
| `ARX` | 0.255411 | 93.063 | 0.01394382 | +0.070934 | — |
| `MEAN` | 0.969710 | -0.000 | 0.05293995 | +0.785233 | — |

Silverbox es un circuito Duffing medido. Los resultados permiten contrastar la predicción de sus señales con un banco stop. La identificación de un mecanismo físico de histéresis requeriría intervenciones y mediciones de estado independientes. [Descripción del banco](https://www.nonlinearbenchmark.org/benchmarks/silverbox)

## Tabla 2 · Simulador Bouc-Wen

`third_party_simulator_uncertified`. NRMSE con escala de entrenamiento y VR sobre el sufijo libre. Una adquisición independiente por prueba primaria, `DESCRIPTIVE_ONLY_SINGLE_ACQUISITION`, p bilateral = 1 e IC invertido no acotado.

### sinesweep · 152 968 pasos libres

`RIVAL_MATCHES_OR_EXCEEDS_QICN`. H1 frente a FF y LINEAR_SS, **no**. CL mejora al FF de presupuesto igual, **no**. CL mejora al corte H=0 congelado, **sí**. Rivales que igualan o superan a CL: R_gru, R_leaky.

| Modelo | NRMSE | VR (%) | RMSE en unidad archivada | Δ NRMSE respecto a CL | NRMSE histórico |
| --- | ---: | ---: | ---: | ---: | ---: |
| `QICN_stop_cl` | 0.194479 | 96.074 | 0.0001315264 | — | 0.20685 |
| `QICN_stop_ff` | 0.119641 | 98.514 | 8.091351e-05 | -0.074838 | — |
| `QICN_stop_ff_matched` | 0.117694 | 98.562 | 7.959621e-05 | -0.076786 | — |
| `QICN_stop_cl_H0` | 1.097129 | -24.953 | 0.0007419888 | +0.902650 | — |
| `LINEAR_SS` | 0.249059 | 93.561 | 0.0001684388 | +0.054580 | 0.25486 |
| `R_gru` | 0.072359 | 99.456 | 4.893642e-05 | -0.122120 | 0.06830 |
| `R_leaky` | 0.074467 | 99.424 | 5.036212e-05 | -0.120012 | 0.56594 |
| `R_narx` | 0.976910 | 0.930 | 0.0006606849 | +0.782431 | 0.68313 |
| `ARX` | 0.253208 | 93.344 | 0.0001712447 | +0.058729 | — |
| `MEAN` | 0.981490 | -0.001 | 0.0006637819 | +0.787010 | — |

## Resultado de las hipótesis

El patrón conjunto refuta H1 en el simulador y H2 en ambos registros primarios bajo los criterios preregistrados. En Schroeder, CL mejora a FF de 30 stops y a LINEAR_SS. Tanto FF de igual presupuesto como la intervención H=0 mejoran a CL. En Bouc-Wen, aislar H empeora fuertemente el modelo congelado mientras los dos FF reajustados lo mejoran. El uso funcional de H y la ventaja predictiva entre clases son estimandos distintos.

El NRMSE de CL baja frente al stop histórico en Schroeder y en Bouc-Wen. La brecha con la GRU continúa en cada banco con cero FIR compartido. La diferencia histórica es descriptiva porque cambiaron simultáneamente la arquitectura, el entrenamiento y los retardos.

## Diagnóstico EMPS

`retrospective_external_benchmark_uncertified`. Regla previa a pulsos `VR > 0,50` para las siete formulaciones integradas. Decisión `BLOCKED_EMPS_IN_DISTRIBUTION`.

| Modelo | NRMSE directa | VR directa (%) | NRMSE integrada | VR integrada (%) | Error final integrado | Sesgo incremento | RMS incremento integrado |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `QICN_stop_cl` | 0.907646 | 22.716 | 0.485402 | 77.897 | +0.0487384 | +7.1528e-06 | 5.46865e-05 |
| `QICN_stop_ff` | 0.662807 | 58.787 | 0.471146 | 79.176 | +0.0476317 | +6.99008e-06 | 5.38292e-05 |
| `QICN_stop_ff_matched` | 0.736316 | 49.139 | 0.272684 | 93.024 | -0.00703176 | -1.04676e-06 | 5.57821e-05 |
| `LINEAR_SS` | 0.559027 | 70.683 | 0.119729 | 98.655 | +0.00303317 | +4.91969e-07 | 0.000522566 |
| `R_gru` | 0.371909 | 87.024 | 1.259447 | -48.805 | +0.240712 | +3.53445e-05 | 9.85769e-05 |
| `R_leaky` | 0.245832 | 94.331 | 0.168769 | 97.328 | +0.00507467 | +7.41135e-07 | 4.62357e-05 |
| `R_narx` | 0.908820 | 22.516 | 0.877917 | 27.695 | +0.0928933 | +1.36105e-05 | 0.000103465 |

El registro DATA_EMPS_PULSES quedó cerrado para esta corrida. La validación sin pulsos localiza cualquier incumplimiento antes del cambio de excitación. El error final y el error de incremento cuantifican su acumulación. Los datos adquiridos en lazo cerrado no identifican por sí solos la fuente física del error.

La integración recuperó parte del rendimiento de varias familias sin pulsos. La GRU integrada acumuló un error terminal de +0,241 en la unidad archivada frente a +0,00303 en la planta lineal integrada. El deterioro ocurrió dentro de la validación prevista y coexistió con errores de ajuste bajos en ventanas cortas. La prueba localiza el fallo en la transferencia a recorridos de validación largos bajo este protocolo. El archivo cerrado no permite atribuirlo a la excitación por pulsos ni a una causa física única.

Histórico sin pulsos, VR de QICN stop 25,40 %, GRU −17,46 %, leaky −53,89 %, NARX −11,25 %, LINEAR_SS 89,84 % y ARX 69,75 %. La comparación histórica cambia arquitectura y reparto de retardos. El contraste integrado/directo de esta corrida conserva la arquitectura y el protocolo de ajuste para cada familia.

## Presupuesto, adjuntos y certificados

Los modelos usan `taps_shared=0`. Se cuentan las normalizaciones en operaciones y como cuatro constantes de entrenamiento aparte de los parámetros ajustables. El pseudocódigo de coste usa el producto escalar de n términos con n multiplicaciones y n−1 sumas. La variante integrada añade una suma por paso.

| Modelo | Parámetros libres | Aritm. | Comparaciones clip | Sigmoid | Tanh | Total |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `LINEAR_SS` | 26 | 49 | 0 | 0 | 0 | 49 |
| `QICN_stop_cl` | 128 | 222 | 60 | 0 | 0 | 282 |
| `QICN_stop_ff` | 92 | 151 | 60 | 0 | 0 | 211 |
| `QICN_stop_ff_matched` | 128 | 205 | 96 | 0 | 0 | 301 |
| `R_gru` | 127 | 252 | 0 | 10 | 5 | 267 |
| `R_leaky` | 128 | 250 | 0 | 0 | 9 | 259 |
| `R_narx` | 128 | 217 | 0 | 0 | 21 | 238 |

La auditoría de las normas y márgenes usa fracciones sobre coeficientes binarios efectivos. El sello contiene las fracciones exactas de cada certificado y las semillas guardan las curvas íntegras y los gradientes. La cota BIBS del cuadro usa el segmento completo de validación como dominio de amplitud. Cada fila puntuada conserva la cota para su propio prefijo y amplitud.

| Banco y modo | Modelo | ρ máximo (cota) | γL | Margen | Cota BIBS bloques normalizados | Error adjunto | Semilla | Grad. final |
| --- | --- | ---: | ---: | ---: | --- | ---: | ---: | ---: |
| Silverbox direct | `LINEAR_SS` | 0.9940737824 | 0 | 1 | 45.27252, 26.84546, 0.07517341 | 9.767e-12 | 101 | 3.135e-03 |
| Silverbox direct | `QICN_stop_cl` | 0.9985461164 | 0.6145073595 | 0.3854926405 | 90.72642, 65.50527, 14.81504 | 1.399e-11 | 271 | 4.624e-02 |
| Silverbox direct | `QICN_stop_ff` | 0.998453492 | 0 | 1 | 1.584219, 59.89047, 10.85046 | 4.975e-12 | 271 | 1.382e-02 |
| Silverbox direct | `QICN_stop_ff_matched` | 0.9985926549 | 0 | 1 | 7.363686, 61.50752, 12.2748 | 7.484e-12 | 271 | 1.001e-02 |
| Silverbox direct | `R_gru` | — | — | — | — | 1.183e-12 | 271 | 5.801e-02 |
| Silverbox direct | `R_leaky` | — | — | — | — | 5.086e-13 | 911 | 2.713e-01 |
| Silverbox direct | `R_narx` | — | — | — | — | 4.335e-13 | 271 | 6.846e-02 |
| BoucWen direct | `LINEAR_SS` | 0.9803788377 | 0 | 1 | 46.33686, 7.254312, 3.277281 | 9.767e-12 | 101 | 1.122e-02 |
| BoucWen direct | `QICN_stop_cl` | 0.9758929727 | 0.4743651961 | 0.5256348039 | 84.82164, 31.95274, 1.702832 | 1.399e-11 | 911 | 5.069e-01 |
| BoucWen direct | `QICN_stop_ff` | 0.9988487305 | 0 | 1 | 309.2699, 5.057236, 6.603266 | 4.975e-12 | 271 | 1.404e-01 |
| BoucWen direct | `QICN_stop_ff_matched` | 0.998831618 | 0 | 1 | 373.2286, 6.352536, 6.545987 | 7.484e-12 | 271 | 1.326e-01 |
| BoucWen direct | `R_gru` | — | — | — | — | 1.183e-12 | 271 | 3.920e-02 |
| BoucWen direct | `R_leaky` | — | — | — | — | 5.086e-13 | 271 | 4.699e-01 |
| BoucWen direct | `R_narx` | — | — | — | — | 4.335e-13 | 911 | 5.862e-01 |
| EMPS direct | `LINEAR_SS` | 0.9990708861 | 0 | 1 | 1846.203, 16.86244, 6.338705 | 9.767e-12 | 271 | 1.145e+03 |
| EMPS direct | `QICN_stop_cl` | 0.9989477365 | 0.7099820586 | 0.2900179414 | 228.7991, 14.48191, 6.739107 | 1.399e-11 | 271 | 6.491e+00 |
| EMPS direct | `QICN_stop_ff` | 0.9965382436 | 0 | 1 | 135.7412, 8.151937, 1.73392 | 4.975e-12 | 101 | 1.572e+00 |
| EMPS direct | `QICN_stop_ff_matched` | 0.9956913874 | 0 | 1 | 151.7303, 6.817542, 1.466983 | 7.484e-12 | 101 | 5.445e+00 |
| EMPS direct | `R_gru` | — | — | — | — | 1.183e-12 | 101 | 6.570e+00 |
| EMPS direct | `R_leaky` | — | — | — | — | 5.086e-13 | 911 | 4.678e+01 |
| EMPS direct | `R_narx` | — | — | — | — | 4.335e-13 | 101 | 1.602e-01 |
| EMPS integrated | `LINEAR_SS` | 0.9960006209 | 0 | 1 | 106.6748, 3.497342, 1.263643 | 1.385e-10 | 101 | 5.585e+01 |
| EMPS integrated | `QICN_stop_cl` | 0.9750720141 | 0.1266279085 | 0.8733720915 | 8.626185, 3.930796, 1.947383 | 3.528e-10 | 911 | 4.860e-02 |
| EMPS integrated | `QICN_stop_ff` | 0.9750549349 | 0 | 1 | 8.065475, 3.815812, 1.875732 | 1.279e-10 | 911 | 7.617e-02 |
| EMPS integrated | `QICN_stop_ff_matched` | 0.9749780693 | 0 | 1 | 8.019865, 3.740322, 1.880897 | 2.820e-11 | 911 | 1.228e-01 |
| EMPS integrated | `R_gru` | — | — | — | — | 3.045e-11 | 271 | 3.525e-01 |
| EMPS integrated | `R_leaky` | — | — | — | — | 1.837e-11 | 271 | 3.692e+00 |
| EMPS integrated | `R_narx` | — | — | — | — | 7.496e-12 | 101 | 2.602e+01 |

### Fracciones exactas de CL

- Silverbox direct · ρ ≤ `1097913065853/1099511627776` · γL ≤ `769035424381092806920285738564357684555414027860186606775097/1251466581243298211446689360634799006288675635153536909574144` · margen ≥ `482431156862205404526403622070441321733261607293350302799047/1251466581243298211446689360634799006288675635153536909574144` · BIBS `385560664695482204883901761222782348707840448493/4249706522094742024364666816605449089026359296, 106593178750047668823523209244183319577827137714983/1627245759592069616916783407234793391761488084992, 2304766783407613349437682006269248159375918140523/155569344620480116553257644845995420276372799488`.
- BoucWen direct · ρ ≤ `1073005670965/1099511627776` · γL ≤ `311480516619546786092134862999948054231466474519241878732405575/656625990267195158666656945848682585856285733582098300045099008` · margen ≥ `345145473647648372574522082848734531624819259062856421312693433/656625990267195158666656945848682585856285733582098300045099008` · BIBS `5976950108670159681280837688185823631688547250331/70464919696494140344913350194535373767308214272, 1955940964826378941354798000894791823684547134041/61213554155143203452962574870181023888961437696, 720376380253567928549213890128599729118867492537/423046048739736195946651438397538083544630296576`.
- EMPS direct · ρ ≤ `1098354651833/1099511627776` · γL ≤ `598610709472954787409443796072229931904056312870249522075289/843134981027583324334092192829362980651181266676855357833216` · margen ≥ `244524271554628536924648396757133048747124953806605835757927/843134981027583324334092192829362980651181266676855357833216` · BIBS `2814932846716281438445349855520507583020655009561/12303078511082024537828402574863276081460281344, 4732282815752572296933073817269187879360746644517/326771917954177775428095184420089984946410618880, 2513685946796975559289714529083206152400335606497/372999879318996181276535409021572694880957759488`.
- EMPS integrated · ρ ≤ `268025754355/274877906944` · γL ≤ `7979740712628725763344000475983369348990627957013564547856521/63017235340683281288100702717540449998553245995866633806020608` · margen ≥ `55037494628054555524756702241557080649562618038853069258164087/63017235340683281288100702717540449998553245995866633806020608` · BIBS `104757233931841443104530037569583487560760048627/12144097403585189847553355328075256203000676352, 517078169122786143996385670382057969356190090087/131545399974663307288617261857785505855265832960, 11118819949958609991776840443252792557316138733/5709621793111821379063277829683264931189751808`.

## Regla de Superación Documentada

| Cambio | Justificación | Invariantes | Riesgo residual |
| --- | --- | --- | --- |
| Puerto de rango uno y suma geométrica por bloque | Lleva la cota temporal ℓ∞ al certificado racional por norma euclídea efectiva, con una separación estricta de cero en el margen. | Causalidad estricta, radios positivos y supuestos de play inicial. | Una cota suficiente puede ser conservadora. Los estados stop admiten remanencia. |
| Cero FIR y comparación doble con FF | Retira el reparto histórico de 26 retardos en GRU frente a 4 en QICN. El FF anidado conserva la arquitectura y su versión ampliada controla capacidad. | Datos, prefijo, techo de operaciones, semilla y optimizador comunes. | Eliminar el FIR cambia el sesgo de todos los modelos. GRU usa 127 grados activos, 1 por debajo del techo discreto de ancho denso. |
| Integración exacta en diagnóstico EMPS | Hace explícito el sesgo de un integrador y compara la acumulación de errores en el nivel. | Mismo registro, misma longitud, ajuste y umbral para todos. | El nivel integrado puede derivar y queda fuera de la cota BIBS del bloque Schur. |
| Adenda de ventanas | Conserva las coberturas de Camino 1B y la exposición a transitorios largos. | Mismos comienzos para todos los comparadores de cada banco. | La independencia corresponde a adquisiciones, sin recuento adicional por ventana. |

## Verificación y huellas

- `conservation-camino1c-isolated` código `0` · `c8c19baecef372ac45606c21374ad0a9b105bd879cad159a1a2729300c993af3`.
- `conservation-camino2-isolated` código `0` · `19ced7a6c09ef53a543e3f43ec188d336a5bcd6e2bb4ca93cc8be96f7040c0cc`.
- `canonical-integrity` código `0` · `221c1d42794cf3c8a2202d6709e3865faa9dcb0e40ad82cdc13dee62856a6d32`.
- `claim-registry` código `0` · `0eeb024d8750747295468a57255367ec0d942f3f623e885769dd4316d1eecbd7`.
- `canonical-release` código `0` · `1db318c5bd34d337a200782989c50dc67c46cf47613432038c8836f83ac3cdac`.
- `test-hygiene` código `0` · `f1eb2f6caa102701fcbd55ba2e2aec989782f44f78e46cb72bab2466f144ad01`.
- `verify-hygiene` código `0` · `9352ac3de05c939c805a7927067347606f0934acf68c87cbf36c2198579a2c52`.
- `verify-v1` código `0` · `945d4ca8b49c6c072bd88597ebbe0d3d04970408aa91706156f3441f8d9fbb7c`.

- adjudicación v25 · `INTERNAL_DIAGNOSTIC_PASS_SYNTHETIC_ONLY` · external_support_certified=`false` · SHA-256 `9fb20802039040fe5549b5426959051900e3fbbae4c543a61626d524b3257402`.
- adjudicación v26 · `INTERNAL_DIAGNOSTIC_PASS_SYNTHETIC_ONLY` · external_support_certified=`false` · SHA-256 `0214f4686b4fb2fb6bb36af0270125f6626b2e83c60ee11b18392e0d88d518b7`.
- adjudicación v27 · `BLOCKED_MULTIPLE_GATES` · external_support_certified=`false` · SHA-256 `a399310559da01db3797b5f3fa872a104cea08cc548423633597f9390908de4e`.
- adjudicación v28 · `BLOCKED_MULTIPLE_GATES` · external_support_certified=`false` · SHA-256 `fc7094d066d2b9b6e5dc18e9cf233ab4bd8c621a5e3d7804937aeb813ace3120`.
- v29 sin recibo de adjudicación independiente en la cadena preservada.
- adjudicación v30 · `BLOCKED_MULTIPLE_GATES` · external_support_certified=`false` · SHA-256 `62986937e1258a277acb28e69e71bc89b783f964004dd0af6ff2d5cc52d39f12`.
- adjudicación v31 · `BLOCKED_FOUNDATION_FIRST_GATES` · external_support_certified=`false` · SHA-256 `ca70e7affba395a5294067fda3ea2233147bcf5e1c45955b482960e6418bc3cc`.
- v32 sin recibo de adjudicación independiente en la cadena preservada.
- v33 sin recibo de adjudicación independiente en la cadena preservada.
- adjudicación v34 · `BLOCKED_FOUNDATION_FIRST_GATES` · external_support_certified=`false` · SHA-256 `035a7a249376d43aa8c9a81ee5071f78cf32f87c492a207792a378a31234bb43`.

Conservación `PRESERVATION_SHA256_EXACT` con 435 rutas, 420 del inventario anterior y 32 entradas de código histórico. Las entradas históricas con LF se cotejaron exactamente en esa representación cuando Git materializó CRLF. La compuerta histórica se ejecutó en la copia aislada con su referencia de main archivada y se restauró después al main de esta campaña.

El primer intento aislado devolvió `BLOCKED_EXTENSION_INPUT` porque faltaban 12 secciones generadas protegidas que Git no rastrea. Se copiaron sus bytes con validación individual previa contra el inventario. SHA-256 del intento `8bb241daf8aec9a28c5988ff4bf3c9ed0756b3476e06d23476baebbd1385fbdb` y de la lista de rutas relativa `8e4a439f963a137fd8b6503f4795274b6fae6b0b2874f17277950b47a970f36e`.

Controles reproducidos byte a byte en dos suites completas tras la adenda. Los diez casos de producción y las cuatro guardas CLI devolvieron código 2 y sus veredictos registrados. Los controles usan fixtures explícitos y el de SHA-256 altera una copia del ZIP auténtico.

<details>
<summary>SHA-256 de la corrida oficial y de controles</summary>

- `canonical-gates.jsonl` · `6d6186278f11efef12d36555c88a30a8e6380c4705c149eb8d588e36e56b3fdd`
- `conservation-worktree.json` · `c8c19baecef372ac45606c21374ad0a9b105bd879cad159a1a2729300c993af3`
- `controls-2/adjoint.log` · `c1fc1ae55200bfed570a1caf31b30453cd90a5007440d2b7f39eb85886b914bc`
- `controls-2/budget_cl.log` · `3f0bca520447a9f87446eb0505388188fd758dc1949cbeda416c20ee0f99d377`
- `controls-2/budget_gru.log` · `3f0bca520447a9f87446eb0505388188fd758dc1949cbeda416c20ee0f99d377`
- `controls-2/controls-e2e-summary.json` · `087b84c2e078b73c2a2b7558e8663ab2c5ea2240c4a14905bfd0ddf70efea60d`
- `controls-2/label_separation.log` · `73e1752202a9778c3399a9e07ec6621303ca4ec91ab7d57e0b6d9bfb3eea7cde`
- `controls-2/leak_future_y.log` · `7333775899d86210f8d49db4c5623415be3cdab373984c6408bab487a9611659`
- `controls-2/ops.log` · `0161ed55f7335698aa83f1d145ec43644dfc017fcd550fcc47a890d7e572020d`
- `controls-2/replay_tamper.log` · `1df24903c641bef632d00558811cacc1b6898f3441698a2c3cc1e8a09defdea4`
- `controls-2/sha256.log` · `de559f505d1f9c70e0290169898b2176f56d97e820487d6c90772fb08756e0de`
- `controls-2/small_gain.log` · `88b3681dd79effc3a8a5278f069d1f067f2538e68419995edcfec9d50e21805f`
- `controls-2/taps_symmetry.log` · `734a98ff06b9416bdcd1c1c63f0df073ae7e261e313590b58d9f93c2bc1626c7`
- `controls-2.log` · `88089aaa092b91710621e4e11c940673bd351a95469cfb12e1c6246b691198ab`
- `controls-3/adjoint.log` · `c1fc1ae55200bfed570a1caf31b30453cd90a5007440d2b7f39eb85886b914bc`
- `controls-3/budget_cl.log` · `3f0bca520447a9f87446eb0505388188fd758dc1949cbeda416c20ee0f99d377`
- `controls-3/budget_gru.log` · `3f0bca520447a9f87446eb0505388188fd758dc1949cbeda416c20ee0f99d377`
- `controls-3/controls-e2e-summary.json` · `087b84c2e078b73c2a2b7558e8663ab2c5ea2240c4a14905bfd0ddf70efea60d`
- `controls-3/label_separation.log` · `73e1752202a9778c3399a9e07ec6621303ca4ec91ab7d57e0b6d9bfb3eea7cde`
- `controls-3/leak_future_y.log` · `7333775899d86210f8d49db4c5623415be3cdab373984c6408bab487a9611659`
- `controls-3/ops.log` · `0161ed55f7335698aa83f1d145ec43644dfc017fcd550fcc47a890d7e572020d`
- `controls-3/replay_tamper.log` · `1df24903c641bef632d00558811cacc1b6898f3441698a2c3cc1e8a09defdea4`
- `controls-3/sha256.log` · `de559f505d1f9c70e0290169898b2176f56d97e820487d6c90772fb08756e0de`
- `controls-3/small_gain.log` · `88b3681dd79effc3a8a5278f069d1f067f2538e68419995edcfec9d50e21805f`
- `controls-3/taps_symmetry.log` · `734a98ff06b9416bdcd1c1c63f0df073ae7e261e313590b58d9f93c2bc1626c7`
- `controls-3.log` · `f3b898572f3ac34e7e1fd132e9ef3775b650e339c254803570e605d2d88e9a17`
- `isolated-copy.log` · `f44c4244284f920f5eb24d3906d75d32cf003c8c64fccdb33a0653b42fc78c30`
- `official/BoucWen/direct-LINEAR_SS-101.json` · `ba1562f9cc4611dfedcf35d2142cf4a531722a86a3fec86e1cc02d6031cc14ce`
- `official/BoucWen/direct-LINEAR_SS-271.json` · `187a4f409af2bc4e3ac0b501a614ed7b3758747634ec684fde6530bfb63fc59d`
- `official/BoucWen/direct-LINEAR_SS-911.json` · `95754796cc1762e1be472189cbb3e8d915c63f76021c1baa3148cc9cc62dd55b`
- `official/BoucWen/direct-QICN_stop_cl-101.json` · `dc1f371b6682b888a9d796d9289a8d7263cc63fc67c58a3d27188f9ca83e5493`
- `official/BoucWen/direct-QICN_stop_cl-271.json` · `30d5e4874486e52b65208bb294b6fe208ac2f61c10b40e76b8d756d3d7fd9f7d`
- `official/BoucWen/direct-QICN_stop_cl-911.json` · `f224b5d46be5d81eb69bd67b2bafa4729dea64d6bde165638201a14a908ff9ce`
- `official/BoucWen/direct-QICN_stop_ff-101.json` · `1b24a6adf4cf6da6465706f357b964e43153a147c2d6fe0e7ea93f6ccfe0dc71`
- `official/BoucWen/direct-QICN_stop_ff-271.json` · `04beabc5931f282e747d5b4ffbe78a6e3aabf81519d1a45ade5cc7c4ee6a9d73`
- `official/BoucWen/direct-QICN_stop_ff-911.json` · `9130e7eaa09f6b648e2818527b6eb366e3605bd3fbfd8a687ebca3c4bdf4d966`
- `official/BoucWen/direct-QICN_stop_ff_matched-101.json` · `4f7a5bb1241d1bdaca6da55e24811da4bc281699ecf6ecdaa463e7e7425b8c56`
- `official/BoucWen/direct-QICN_stop_ff_matched-271.json` · `ea204f2b5e935e919c327b1dc27b890fde1516b565ce3db996226c8a711e303e`
- `official/BoucWen/direct-QICN_stop_ff_matched-911.json` · `b7f93c4ceeabc27d1e7d72dab612d8d8a90cf7583beb76ac2f2585c4e39bde96`
- `official/BoucWen/direct-R_gru-101.json` · `6954f8daa33ea420a531e27d6b090e15412165889828d8848ae3c9f5542f9f1c`
- `official/BoucWen/direct-R_gru-271.json` · `b1abfdf19221038f6b37414f3e10d02696f4e515cc64fe99d9b7e9f7b511a35b`
- `official/BoucWen/direct-R_gru-911.json` · `507900a4a2fc9750017e81032222e952963976e1ae84811182c77bfdda376ec6`
- `official/BoucWen/direct-R_leaky-101.json` · `becca2abec5f1c07e6f4cd281c98d35eab6a8feba495d5fb910cf71b40fb037d`
- `official/BoucWen/direct-R_leaky-271.json` · `5221c3c256e490f3ddc67599329ccb420ab5128eed5015915bd7d3fa83183456`
- `official/BoucWen/direct-R_leaky-911.json` · `6c5c2782477142aa822bbe5a803a542590afc4f511506ce93e57c5ae703044ce`
- `official/BoucWen/direct-R_narx-101.json` · `6d72c8a2c0990c677db2b1d7e3701fd3ca45dcdd8e424667dad8f3a9d8362ae6`
- `official/BoucWen/direct-R_narx-271.json` · `f054d8b6acd84693804927a624d4b311996c4505e38f404dcab0257c2ed2fd5e`
- `official/BoucWen/direct-R_narx-911.json` · `f021fe28b67fc9bd6e366356d98fee660df2499d4f5c9f8e5aa140ca18968e9d`
- `official/BoucWen/freeze.json` · `75beb954e0ddb5ab460994cc3c169955c46b1774d25ca39fcd2955116d065e74`
- `official/BoucWen/inputs.json` · `f4d37c9c6cb40a24976338e50a328d0488cddc333a13a0fa00424bc7592ffcde`
- `official/BoucWen/scored-00.json` · `1db40299170caa0841e316e48c98c1f00ff411bceccb69044c2ef0fe85506eda`
- `official/EMPS/direct-LINEAR_SS-101.json` · `4831a60807c5a38e6b22f4a349e39873d7bd19dfcf83521eff90bab2a2489272`
- `official/EMPS/direct-LINEAR_SS-271.json` · `4bc09fccbe37070b8ddecd7c080276057cd6f4c62fb48917f07c7d7394e8a197`
- `official/EMPS/direct-LINEAR_SS-911.json` · `02dee45cf0e71744c30b9ee8cb747f60c10f1309484323baa6e69ed3208b8b90`
- `official/EMPS/direct-QICN_stop_cl-101.json` · `28eb2786f5a6a844ae575b965c0fc1b78d35d78d8b23232a479cdfc629b6f4b0`
- `official/EMPS/direct-QICN_stop_cl-271.json` · `52a171a8025b11038a8d23d1ac24fae5bd5464a90183c7ba9db1197e40d1180c`
- `official/EMPS/direct-QICN_stop_cl-911.json` · `8300ee151c3111e2c824f027277d45c920fc1d51f835b7b5b2f0537885d9f8e0`
- `official/EMPS/direct-QICN_stop_ff-101.json` · `5e9ca342dd763f5a70738176d5817c48b9741f5596672d12a75f66843efd2c33`
- `official/EMPS/direct-QICN_stop_ff-271.json` · `d47511f7b4c77b285ce01ac27aeeead42626a03854b118ce5fe8e11dc72e6bea`
- `official/EMPS/direct-QICN_stop_ff-911.json` · `4e3a54460974ce64ab33767ecff2dfe2d98dc281e5b4350b6f00f6f568e6d212`
- `official/EMPS/direct-QICN_stop_ff_matched-101.json` · `2ba5e2b3ef07ef5c1c1c9d7fc7737a08b6f79b4f8e3f6038fb67d1c779205839`
- `official/EMPS/direct-QICN_stop_ff_matched-271.json` · `8d15192c1462e952c2f9121dcbdaef560ff3b38b344cdca131fb2d0418af9fa9`
- `official/EMPS/direct-QICN_stop_ff_matched-911.json` · `64653ed22652bcdf340a9ecbd641124ab6be745d1e99ab178a51de3812c77a9f`
- `official/EMPS/direct-R_gru-101.json` · `35d03ceb4b4cb1066131bb419fd9e453d944d80caf2ac9a786ffe0e6c341651a`
- `official/EMPS/direct-R_gru-271.json` · `36be80fe82f8e34074c6aee5d1fbdc010883b4686a970adc65f2e1409bbdf720`
- `official/EMPS/direct-R_gru-911.json` · `b9c8300f0f9f5b41acaae6558831add9550b8272ad9233e166ef6f1c12d168a9`
- `official/EMPS/direct-R_leaky-101.json` · `ee16cf64a7ed0da2a5cef3063384cb9227c75c5de2094cd6df0a3f16b2fcd755`
- `official/EMPS/direct-R_leaky-271.json` · `d775ad7cacd8feab87947836ba04406fcc73ee50882c07948e7d4f4aed000f7d`
- `official/EMPS/direct-R_leaky-911.json` · `7527d5d6dcad1bd92fbca1cd5cb6b1644b009832f1087b95bee680cf268b477a`
- `official/EMPS/direct-R_narx-101.json` · `c4024489ee7ac5d14e5f441f744609f329fcb469e49f920b36215a056cd702eb`
- `official/EMPS/direct-R_narx-271.json` · `501ddaf897d4026c9a6dc16dfc07e1b29c386c586d31dc5bd3e276d9ff387052`
- `official/EMPS/direct-R_narx-911.json` · `80815902170a5ddc6c8899aa0755fc9edac1516dd02d62426208d8351d14b59f`
- `official/EMPS/freeze.json` · `406caa1c86f077b732aa34383942d17abe5a7d442811afc41932076fd1b2e307`
- `official/EMPS/inputs.json` · `04a4d48efcef1dbfd63d50b440b45edb7699b6c499290bf6c7e00fc27d47ee1a`
- `official/EMPS/integrated-LINEAR_SS-101.json` · `8ad313268bc1f0d1b4063ab1f4d42e90035ffde0bf6622292c0bb76ae410b728`
- `official/EMPS/integrated-LINEAR_SS-271.json` · `b1c08d0b1c695ae1f2a8e8bca7768d53626ee358c63247bca6c92a0a0f6d17d2`
- `official/EMPS/integrated-LINEAR_SS-911.json` · `f168d8819972648806d399c6641af08ce7de91087890c83d0d5414ddef885ea8`
- `official/EMPS/integrated-QICN_stop_cl-101.json` · `a33feb3bf59f22f7be0ab01d66dae01f454c6ab715ba85b05fbfc6c9350645bc`
- `official/EMPS/integrated-QICN_stop_cl-271.json` · `c4898c0cba59fdd42e22f4f5072957961559d093dbf60c2a67ec5ea00db923e4`
- `official/EMPS/integrated-QICN_stop_cl-911.json` · `f5488f489d35a518bfddcac10f382910c9b50914bb9176ecd1f2b8b3524e3008`
- `official/EMPS/integrated-QICN_stop_ff-101.json` · `00f5f7059dc0070970767535f03f62ca183353c8092604fe01439cca21336c4d`
- `official/EMPS/integrated-QICN_stop_ff-271.json` · `be0f66e92497b0e5126777ead768a37f1653499674f700723834bc55a812d7b0`
- `official/EMPS/integrated-QICN_stop_ff-911.json` · `8e7889366ff1a42375dafffb2dae423067a93a5390dcce97bda4a6fb2dddaa52`
- `official/EMPS/integrated-QICN_stop_ff_matched-101.json` · `dcb92d7be3b7d02d8ad4e9cad0ff17612116bfece7bc993704c5c6b4b1f85ad0`
- `official/EMPS/integrated-QICN_stop_ff_matched-271.json` · `4013b5f67d2387ff24492fd01c804acf71f553ab60f4a2cae78d4ec78097c161`
- `official/EMPS/integrated-QICN_stop_ff_matched-911.json` · `ecc3ed99dfb2fa4b0281f6a956a9073815c3e7462e5948ae3513463fc6cf51c5`
- `official/EMPS/integrated-R_gru-101.json` · `c0eb435f4c73f8c4a7f6c496bb1ff392350dbf65c63a9222ed4cf42e03a78c3b`
- `official/EMPS/integrated-R_gru-271.json` · `38f961ff21e4563ca882134ae37435f45fb1b286d0d0c83910cb904cc0389472`
- `official/EMPS/integrated-R_gru-911.json` · `b650d5664804f9fe97bf3af3fa19b0fa18b2a3b60df66c6841ba69d4d84f647c`
- `official/EMPS/integrated-R_leaky-101.json` · `2e81593bca71d17541b99750d566e0dcf26696e1397dc4ee52d340056ca21c27`
- `official/EMPS/integrated-R_leaky-271.json` · `adaf6be6d0d199699be0bc172c244aae2fd4144cd19947887037fd50c70c782e`
- `official/EMPS/integrated-R_leaky-911.json` · `ace410165a783f2b4c3a4e63156a0899f302feaa117ad3b533633e378d2b70be`
- `official/EMPS/integrated-R_narx-101.json` · `de443a4624d339179ae969546d4dd93e9175d2e9604534f36774c1b3e41096b1`
- `official/EMPS/integrated-R_narx-271.json` · `3a89376645f2f784906a30649dbfcfb906742a42429aa07560a6b62bed2f433c`
- `official/EMPS/integrated-R_narx-911.json` · `53aec1f853302925bbefe19f81472203422ce6715720938b6a3133fd2c1b7de9`
- `official/emps-scores.json` · `3932db038d447f090ac5dd3a1be11ba390bf0a1e41a7ccff1ea31e93c1355641`
- `official/hardware-scores.json` · `63c451e9077e518ef5abc8a2372c608572105e1e118e09e8d1bb9ff7aab6749e`
- `official/seal.json` · `ef7124d3d1d9cef4885200bf7022877708dbb3b96bf9562643d90c83bb3b6185`
- `official/Silverbox/direct-LINEAR_SS-101.json` · `c630a15c9f84f697150835e01b556ade5d92893f907ed383e5708ab8d8a28853`
- `official/Silverbox/direct-LINEAR_SS-271.json` · `b6a5df5bdd552cddfd9aac080454df022a0bee1da0389799f68b040cec1b3946`
- `official/Silverbox/direct-LINEAR_SS-911.json` · `75a6e77c21e7a7f2f4da563bea7af646f46fc198b8304179dec7330cbe89b08b`
- `official/Silverbox/direct-QICN_stop_cl-101.json` · `3f97a5282145cf445faa0eff9d1ea2671e07448007ac08bc703c143c0adba3e9`
- `official/Silverbox/direct-QICN_stop_cl-271.json` · `edcb7e5f4e751e0624b88da56ee5676f37602f2b104110637ebea1140ca9c3af`
- `official/Silverbox/direct-QICN_stop_cl-911.json` · `7c6be31ce17b2a2828b5f72fb9a51ebb2cf399b6fd8d4eae1f94694c33688080`
- `official/Silverbox/direct-QICN_stop_ff-101.json` · `d2459d845fad668f9e84b6ec725f2887439b4c0886e358190d75fc7a158de9b5`
- `official/Silverbox/direct-QICN_stop_ff-271.json` · `839715d9694933ae44b3f914a1ff69a2babb7e6ab4ed5f93ad1542b5cb66c90b`
- `official/Silverbox/direct-QICN_stop_ff-911.json` · `cd5e4a330c312ce538cec5c1436ef3ce936cdb42ef2d700272f2cd9597c6a007`
- `official/Silverbox/direct-QICN_stop_ff_matched-101.json` · `619f5d0dd70d61f228a3a807d217c9260e59af251b720c67233e1b1ea275e86f`
- `official/Silverbox/direct-QICN_stop_ff_matched-271.json` · `62caa504380d11a62d68e26308819593935272cd78c4aa6e6104ec0de9382daa`
- `official/Silverbox/direct-QICN_stop_ff_matched-911.json` · `f091acb878ce93d595cbf3c06beeeaa84b4a889c08195b1edd1b625712f0a88e`
- `official/Silverbox/direct-R_gru-101.json` · `f64ca54032112fc7fa75518f82d47b9686163b8ef512eeb944fa182592bf4967`
- `official/Silverbox/direct-R_gru-271.json` · `583ac5f05f6597b122ad48477bc28d1fd47bba3ff5e271e4c9084d51628cb6bb`
- `official/Silverbox/direct-R_gru-911.json` · `e19fbea333ed6cfdf88cea26d5f58fba2ada62873cd47549c03b959bfa1fdb2c`
- `official/Silverbox/direct-R_leaky-101.json` · `fbe03b34d9c3845f0ed9b142db14875698b3d7fe174cd76aa84b6d9be08af9ce`
- `official/Silverbox/direct-R_leaky-271.json` · `5217139dc747fca005e7002dda4f313a89db6f6ab5b6ecd3af06b868d7db1b73`
- `official/Silverbox/direct-R_leaky-911.json` · `a83082cc2245a1240f6a755058e369e3f1164b2a3a77b71d3e436ad17e6c0da4`
- `official/Silverbox/direct-R_narx-101.json` · `b66ab343438e371fde39d3585f441447d59e88c3438ddef9178ba54ef05c3c80`
- `official/Silverbox/direct-R_narx-271.json` · `eb642184d69836d46cb18631cd64419a1cf784ac6f567636c34b69e8e565d5e2`
- `official/Silverbox/direct-R_narx-911.json` · `aa262a0f338bfce5a5b7950c0a09f6eb1816a9539a8488443836aad12ccf41b9`
- `official/Silverbox/freeze.json` · `2f9856519af988f68d85b833be18bae0739408ac2d035aca1ce9024aaa367e88`
- `official/Silverbox/inputs.json` · `4113a6cea145890d6ff5c896d7790759193d595ef5b63b1c22bddda1e10d31ca`
- `official/Silverbox/scored-00.json` · `9c5802de9949fd6cacfd0b6445774e54c3fbc6798c2ac665213edc7ac3748211`
- `official/Silverbox/scored-01.json` · `6e54c5d79877b78c30507916ab8e01fb0b9798bc03f397a62041a3327f041135`
- `official/simulator-scores.json` · `59868ed07594d037f77c8b3a7b1b88ac5db3e05f43c6b88c81f4cb2d082d6fbd`
- `official-prepare.log` · `8b01855f1c32b98e7dffe1dd9e00d7f86e3e1cc21ae639b3f27d4ca362a3a0c5`
- `official-score.log` · `75998ca753f46d8567fa9eadae023f0913a28c0145a426bf481cf48bfaed6138`

</details>

La evaluación permite ordenar predictores con este protocolo. La evidencia confirmatoria requeriría nuevas adquisiciones independientes con variación de velocidad y amplitud, un margen prospectivo y revisión del método de selección.

## Repetición desde la revisión sellada

La revisión del protocolo fijada en el sello es `20fba63b88a97bc004834b11955861b9d7ae6da6`. La copia byte a byte de esa revisión reprodujo otra vez las puntuaciones oficiales con el comando `npm run verify:camino1c -- --phase score --output <directorio-oficial> --data-dir <directorio-de-archivos>`. El código de salida fue 0 y el veredicto fue `BYTE_IDENTICAL_SCORE_REPLAY`. El log tiene SHA-256 `45dcdaebc9bb9b4828afa8fa9622408dfdd037c751382574ac2485ddf852fb82`. La comprobación posterior al primer commit de cierre tiene SHA-256 `c8c19baecef372ac45606c21374ad0a9b105bd879cad159a1a2729300c993af3`.
