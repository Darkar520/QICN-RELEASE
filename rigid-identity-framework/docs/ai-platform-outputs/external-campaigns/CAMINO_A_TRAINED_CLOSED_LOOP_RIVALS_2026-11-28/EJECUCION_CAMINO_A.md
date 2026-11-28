# Ejecución de Camino A

La base fijada es `0ac2eb744de52338cccd30d184c06c0754c10900` y el archivo experimental se lee desde `0b8bb37ab6c726d59c28f4ab64b0b9d7b590167d`. Los comparadores estiman respuestas de sistemas dinámicos a entradas observables. El resultado se limita a predicción y estabilidad bajo los respectivos protocolos. Todos los recibos conservan `external_support_certified=false` y `external_holdout_used=false`. [Prerregistro](PRERREGISTRO_ETAPA_0_CAMINO_A.md) · [Inventario previo](SHA256_PRE.json)

## Comparación con la especificación base

| Especificación base del prompt | Solución implementada | Justificación técnica |
| --- | --- | --- |
| Entrenar realimentación y memoria en el recorrido libre | R1 con retención sigmoide aprendida, R2 GRU residual con dos compuertas y R3 NARX saturante, todos sobre la misma planta lineal de referencia. | El gradiente recorre el estado de la planta, la predicción previa, la memoria y la reconstrucción lineal del estado al final del prefijo. Se comprueba por diferencias centrales. Se registran cambios de parámetros recurrentes y de los caminos de realimentación. |
| Igualar canales, datos y presupuesto | Particiones por realización en CubeSpec y por archivo en GVT, con recuento de planta densa, escalas y pesos por modelo. | Para QICN/R1/R2/R3 los recuentos derivados son 1612/1610/1604/1610 en CubeSpec y 226/223/221/222 en GVT. Los canales son respectivamente 3→3 y 1→3. La validación interna agrupa repeticiones de la misma unidad. |
| Proteger la apertura de los bloques y los recorridos largos | Sellos para ambas plataformas con pesos, datos y programas antes del marcador de puntuación. Inicializador de tamaño exacto, registros de bloque con SHA-256 y recuperación bajo el mismo ajuste. | El predictor solo recibe un prefijo de solo lectura y entradas. El puntaje recibe el objetivo completo por otra vía. La memoria y la entrada de realimentación están acotadas. La planta tiene un certificado de Lyapunov. |
| Entrenar un rival de compuerta con el mismo presupuesto civil | El rival usa nueve coeficientes, entre ellos dos logits de retención y una conexión de retorno de la salida propia. Tiene seis estados y canales 2→1. | Se deriva el adjunto de la saturación suave y se fijan sus predicciones por ID opaco antes de leer la reserva. El sexto contraste usa el alfa congelado y las pérdidas de los mismos brazos. |
| Auditar rival en candidato externo sin atestación | Se ejecuta `verifyMemoryContract` antes de devolver el bloqueo de atestación. El motivo encontrado queda incorporado al recibo de auditoría. | La prueba adicional usa un candidato firmado con un parámetro de presupuesto alterado. El veredicto primario mantiene la falta de atestación. |

## Fronteras de la inferencia

La comparación retrospectiva reporta magnitud, dirección y resolución por separado. El *sign-flip* exige simetría de desplazamiento. El intervalo EB post hoc es diagnóstico y la escala de soporte declarada no acredita independencia. Un orden descriptivo favorable no establece una ventaja distintiva. Una ventaja interna tampoco establece una afirmación ontológica sobre identidad o agencia. Un experimento nuevo tendría que prever una intervención que desacople explícitamente la proyección de las demás fuentes de memoria, con rivales calificados, controles negativos y réplica.

Como antecedente archivado, en KUKA el NRMSE de M2 fue 0,351627747875 y el de QICN 0,352085983413, con p bilateral 0,83837890625. La atribución causal de ese rendimiento a RBF y filtros requeriría un diseño factorial que intervenga sobre dichos componentes. [Paso 4B 1B](../PASO_4B_1B_STRONG_MEMORY_RIVAL_2026-11-27/EJECUCION_1B_RIVAL_MEMORIA.md)

## Ajustes 4A sellados

CubeSpec seleccionó sobre 30 trayectorias y validó internamente sobre seis, con prefijo de 100 muestras. GVT seleccionó sobre 21 trayectorias y validó sobre siete, con prefijo de 50 muestras. Cada familia evaluó nueve reinicios por plataforma y se reajustó sobre 36 y 28 trayectorias respectivamente. La transacción de apertura `scoring-started.json` vinculó los dos archivos de congelación. Su SHA-256 fue `7741c36ec567aed024f465d576ef00f101b8a31133efded1bd299f2c0314916a`. Los SHA-256 de congelación fueron `b0fed34183d444bf9e65658c2310e06cd5769696b3a63b81198da81fbb3c34c4` para CubeSpec y `c743f5b893d459932c7fb3e9f34658d905b85167092dda5ed430c79073f452dc` para GVT. Los manifiestos archivados verificados tienen respectivamente `69e20a7a0adaf0bddf85d46a6321e86aa9e728ce95751e60849c1094f608b2d9` y `d01f6f4c9f685f63d81ff87f2717a34ff6ad3da7a7936b0ff6c94889bcad9c56`.

| Plataforma · Rival | Semilla | Épocas y pasos aceptados | Pérdida validación inicial → seleccionada | Pérdida final de reajuste | Norma final del gradiente | Desplazamiento recurrente / vía de salida |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| CubeSpec · R1 | 911 | 26 | 0,010109130 → 0,010055031 | 0,009375269 | 0,062302922 | 0,157708457 / 0,082239992 |
| CubeSpec · R2 | 911 | 22 | 0,010108709 → 0,010073734 | 0,007909546 | 0,040553016 | 0,207499939 / 0,114169838 |
| CubeSpec · R3 | 101 | 60 | 0,010167387 → 0,009674497 | 0,009983758 | 0,126081857 | 0,296448086 / 0,201360128 |
| GVT · R1 | 101 | 20 | 0,092485146 → 0,084932955 | 0,413211130 | 0,996882571 | 0,063517815 / 0,054612599 |
| GVT · R2 | 101 | 20 | 0,092530157 → 0,085573907 | 0,415619956 | 0,950666034 | 0,065749340 / 0,047529618 |
| GVT · R3 | 101 | 20 | 0,092768619 → 0,084645572 | 0,413897068 | 1,011043471 | 0,072859166 / 0,047247508 |

Las seis selecciones eligieron tasa 0,003. Las pérdidas son MSE normalizado por la escala estimada en el conjunto correspondiente. Cada archivo de congelación conserva las nueve curvas por familia, la búsqueda de paso y las huellas de la selección. El entrenamiento se detuvo por la regla de validación o el máximo de épocas. Las normas finales estiman el gradiente en una ventana de entrenamiento y dejan abierta la cuestión de estacionariedad. La planta compartida tuvo factor de Lyapunov 0,9981420251868522 en CubeSpec y 0,9999998093617881 en GVT. El certificado de acotación de los rivales usa el límite de la realimentación saturante y el estado de memoria acotado.

## Retrospectiva

### CubeSpec FSM

QICN obtuvo menor NRMSE en los nueve bloques frente a cada rival entrenado. El orden descriptivo es `DESCRIPTIVE_ADVANTAGE_VS_TRAINED_CLOSED_LOOP_RIVALS` y la calificación `RIVALS_QUALIFIED`. M1 y M2 superaron en promedio a las tres familias nuevas. El veredicto fue `NO_DISTINCTIVE_ADVANTAGE_OVER_TRAINED_CLOSED_LOOP_RIVAL`. SHA-256 del informe `77f8051018709a90812e723519ea008e91fd72537eb76a7dc12fed8f916f2531`.

| NRMSE medio | QICN | R1 | R2 | R3 | M1 | M2 | ARX | MEAN |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| CubeSpec completo, 9 bloques | 0,099008124723 | 0,147594234595 | 0,148088162421 | 0,143536599496 | 0,122926489911 | 0,123394700455 | 0,716463645388 | 1,000012119833 |
| 100 mV, 3 bloques | 0,165233831554 | 0,270722006979 | 0,271897455432 | 0,260429279843 | 0,218656614574 | 0,219945531885 | 0,720505239119 | 1,000018976059 |
| 200 mV, 3 bloques | 0,070873612972 | 0,090691972490 | 0,092021247014 | 0,090713634882 | 0,080323116847 | 0,080390909929 | 0,717713693652 | 1,000010424959 |
| 300 mV, 3 bloques | 0,060916929642 | 0,081368724315 | 0,080345784817 | 0,079466883763 | 0,069799738312 | 0,069847659550 | 0,711172003392 | 1,000006958481 |
| Parámetros | 1612 | 1610 | 1604 | 1610 | 1612 | 1612 | 444 | 3 |

| Rival menos QICN | QICN gana | Diferencia media | Intervalo *sign-flip* bilateral | p bilateral / unilateral a favor de QICN | EB diagnóstico |
| --- | ---: | ---: | ---: | ---: | ---: |
| R1 | 9/9 | 0,048586109872 | [0,019139197780, 0,105488175425] | 0,00390625 / 0,001953125 | [−3,229748971779, 3,326921191523] |
| R2 | 9/9 | 0,049080037698 | [0,019034084363, 0,106663623878] | 0,00390625 / 0,001953125 | [−3,229826717017, 3,327986792413] |
| R3 | 9/9 | 0,044528474773 | [0,018094754365, 0,095195448289] | 0,00390625 / 0,001953125 | [−3,228651694041, 3,317708643587] |

Cada p unilateral en el sentido inverso fue 1. La penalización instrumental de referencia en la regla de decisión *sign-flip* es 0,034085861061. Las cotas inferiores de los tres rivales son positivas e inferiores a dicha penalización. Los valores de VR para R1/R2/R3 fueron 0,987643292207/0,987628313933/0,988254118276 y sus cocientes de varianza predictiva 0,990027134262/0,988307517124/0,997781659536.

### GVT

QICN obtuvo menor NRMSE en los seis bloques frente a los tres rivales entrenados. El orden descriptivo es `DESCRIPTIVE_ADVANTAGE_VS_TRAINED_CLOSED_LOOP_RIVALS` y la calificación `RIVALS_QUALIFIED`. M1 y M2 superaron a los tres rivales nuevos en el promedio global. Los tres rivales nuevos superaron a M1 y M2 en el estrato de fuerza medio. El resultado fue `NO_DISTINCTIVE_ADVANTAGE_OVER_TRAINED_CLOSED_LOOP_RIVAL`. SHA-256 del informe `82cf26d102317110132e74d45f12b3238a7010bc9652a21394c60c2e95f54f29`.

| NRMSE medio | QICN | R1 | R2 | R3 | M1 | M2 | ARX | MEAN |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| GVT completo, 6 bloques | 0,364598737794 | 0,479333537844 | 0,478449619068 | 0,477483498030 | 0,470644612819 | 0,471804448793 | 0,733240948377 | 1,000009279838 |
| Multiseno, 3 bloques | 0,367980184615 | 0,462148560898 | 0,461147396873 | 0,461162044183 | 0,452099199653 | 0,451772644240 | 0,728073869567 | 1,000002034658 |
| Barrido *zero-shot*, 3 bloques | 0,361217290972 | 0,496518514790 | 0,495751841263 | 0,493804951877 | 0,489190025985 | 0,491836253347 | 0,738408027187 | 1,000016525018 |
| Fuerza baja-media, 2 bloques | 0,376469140571 | 0,540654754875 | 0,540053906284 | 0,541031676421 | 0,524110071743 | 0,530253709692 | 0,808106399094 | 1,000021732731 |
| Fuerza media, 2 bloques | 0,337591527857 | 0,403109025077 | 0,402269135578 | 0,401045317674 | 0,407339331953 | 0,409064758794 | 0,704033206558 | 1,000004028853 |
| Fuerza alta, 2 bloques | 0,379735544953 | 0,494236833580 | 0,493025815342 | 0,490373499995 | 0,480484434761 | 0,476094877894 | 0,687583239479 | 1,000002077931 |
| Parámetros | 226 | 223 | 221 | 222 | 226 | 226 | 198 | 3 |

| Rival menos QICN | QICN gana | Diferencia media | Intervalo *sign-flip* bilateral | p bilateral / unilateral a favor de QICN | EB diagnóstico |
| --- | ---: | ---: | ---: | ---: | ---: |
| R1 | 6/6 | 0,114734800050 | (−∞, +∞) | 0,03125 / 0,015625 | [−5,131989103500, 5,361458703601] |
| R2 | 6/6 | 0,113850881274 | (−∞, +∞) | 0,03125 / 0,015625 | [−5,132936422339, 5,360638184888] |
| R3 | 6/6 | 0,112884760236 | (−∞, +∞) | 0,03125 / 0,015625 | [−5,134228157698, 5,359997678171] |

Cada p unilateral inverso fue 1. Con seis bloques, 2/64 es el mínimo p bilateral posible y supera el alfa 1/60. Los valores de VR para R1/R2/R3 fueron 0,772237981257/0,773197765929/0,774782975702 y sus cocientes de varianza predictiva 1,013118803140/1,004612606816/1,008564058337.

Los barridos *zero-shot* tienen 108.477, 116.736 y 108.477 muestras totales. Tras el prefijo de 50, los recorridos libres fueron de 108.427, 116.686 y 108.427 pasos, todos finitos. Los mayores valores absolutos de la memoria adimensional fueron 0,8005738342, 0,5144482082 y 0,6986726489 para R1, R2 y R3. El resumen de la única evaluación archivada de las dos plataformas tiene SHA-256 `707351448b669c9c313b361b86288dd9ed491b2258d39b010583de3c39ad9907`. El log de ejecución terminó en código 0, SHA-256 `6c18fbfbdaa376ec9417d4470860fd3f8791e2d7f553c52278d33913c9ab5d1b`.

La reproducción por `--resume` verificó 21 artefactos sin cambiar ningún byte y registró cero eventos nuevos de puntuación. Resultado `CAMINO_A_RESUME_EXACT_NO_RESCORING`, log SHA-256 `6ef02efe5136186775ef81f67b46ee29d5c9556e4966dd01345400c8bb28218d`. En un directorio de entrada vacío se verificó el recorrido de excepción `4A_HARDWARE_DATASETS_NOT_PRESENT_IN_SESSION` con `CAMINO_A_TYPED_FIXTURE_PASS`. SHA-256 del resumen de ese control `803fa925b3677e0c59dd6362cedbbd667c980e7719c16ffb9600b17050bd65aa`. El resultado archivado anterior procede de los dos datasets presentes y verificados por manifiesto.

## Banco civil

Se ajustaron los nueve coeficientes de `R_gated` en 36 épocas con semilla 911, tasa 0,003 y 36 pasos aceptados. El MSE del diagnóstico interno de selección pasó de 0,001188243899 a 0,001127919064. La pérdida final de reajuste fue 0,000988532578, la norma final de gradiente 0,000665829776 y el desplazamiento conjunto de parámetros de recurrencia y realimentación 0,126530990170. La diferencia central máxima del adjunto fue 5,6890950284×10⁻¹². La retención salió en `[0.9808399998235392, 0.9777993001491379]` y el retorno aprendido fue 0,052180069832. El reinicio elegido comenzó con retención 0,98 y los dos logits se ajustaron. La validación disjunta dio NRMSE 0,010116264830 frente a 0,018379806839 de ARX y 0,064260246141 de la media. La varianza predictiva relativa fue 0,989332856238 y VR fue 0,973370432915.

| Régimen | n | QICN | R_gated | M1 | M2 | Diferencia R_gated−QICN | Intervalo EB bilateral |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| A | 100 | 0,000055967883 | 0,004316805476 | 0,039909182553 | 0,040375301909 | 0,004260837592 | [−0,025818139979, 0,034339815163] |
| A-OOD | 100 | 0,000056454102 | 0,004513410479 | 0,040631441246 | 0,041722552502 | 0,004456956377 | [−0,025528205592, 0,034442118345] |

En ambas corridas QICN tuvo menor NRMSE en 100/100 bloques y el contraste conservó `QICN_LOWER_MEAN_NRMSE`. Los cinco contrastes de intervención pasaron. En ambas, la cota EB quedó bajo el margen 0,004 y el resultado fue `NO_DISTINCTIVE_ADVANTAGE_OVER_TRAINED_CLOSED_LOOP_RIVAL`. En A la brecha media se redujo alrededor de 89 % respecto al sexto contraste contra el mejor rival fijo de 1B. Aun con radio estadístico nulo, la media menos la penalización instrumental sería 0,003688213891 en A y 0,003884332676 en A-OOD. Ambas quedarían bajo 0,004 si se mantuvieran esas medias y la cota instrumental. La contribución específica de la retención se puede aislar con una ablación que entrene la misma celda con la compuerta fijada en 0,875, conservando las demás coordenadas, datos y presupuesto.

El banco A–OOD reusa sin reajuste los pesos de A, con dos tramos de reversión y trasplante de polaridad alterna. La ventana permanece en `[20,21,22]`. Los recibos de A y A-OOD tienen SHA-256 `24af93f09d640b8e207e4a6c20adfa0c5a5161845bf9bd6cc4f2ba3f98ec8b3f` y `9586ad951ec53769aa025dc54e8dc10832d5d6dd333a1d48c2ba72873e28d7d6`. El archivo de congelación del banco tiene SHA-256 `3cbe367075aa1db4f6cb2eae492e6627b43002656ad1c346d9d42be8201a2de1`. Se conserva el rechazo anterior, en el que el modelo crudo usaba números y el modelo firmado usaba cadenas decimales equivalentes. El flujo final congela la representación firmada. La huella de pesos fue idéntica, `907aaf88141f46092728d48bb1a42670384206883c564641f072e6818b29a2f3`, y el intento anterior se detuvo antes de adquirir.

## Controles de Camino A

`verify:camino-a` devolvió `PASS`, con 5/5 controles rechazados con código 2. El máximo error absoluto entre gradientes analíticos y diferencias centrales en los seis casos de 4A fue 1,1413885620×10⁻¹⁰. El candidato firmado con rival inválido devolvió `BLOCKED_EXTERNAL_HOLDOUT_ATTESTATION`, con `BLOCKED_MEMORY_RIVAL_BUDGET` en su auditoría de rival. El recibo auditable del candidato tiene SHA-256 `de8c50bd4d9b18ba2445f50952e8e9f7b010bb41741222c005657d08e0439c6d`. El resumen de la suite tiene SHA-256 `d9620e3b340d99d5eec997f2b67fc440d3636fe975bdb3d0496dc8b1d15d109c`.

| Control | Veredicto crudo | SHA-256 |
| --- | --- | --- |
| `nc_a1_budget_exceeded` | `BLOCKED_MEMORY_RIVAL_BUDGET` | `2bc47ecbd758677546e98f09cf2dfcf73dac126c1e6d68157fedaa515dfb9af2` |
| `nc_a2_holdout_leak_or_teacher_forcing` | `BLOCKED_HOLDOUT_LEAK_OR_TEACHER_FORCING` | `99b3a615e845e223854fe125bf03a6368d110ecb207376c04ead1e9e610ed1dc` |
| `nc_a3_unstable_rollout` | `BLOCKED_MEMORY_RIVAL_STABILITY` | `4f75de88b10e8c9f99a45e5650501d366a8bec3ba418c4e9ac8cddff8dce89ce` |
| `nc_a4_undertrained_weak_rival` | `BLOCKED_WEAK_MEMORY_RIVAL` | `ca90c5378256fcc49fda51ba78967973b9906a34586e1497dc8b3cd72ac5e82a` |
| `nc_a5_trained_rival_matches_qicn_blocks_claim` | `NO_DISTINCTIVE_ADVANTAGE_OVER_TRAINED_CLOSED_LOOP_RIVAL` | `7eafb892fed8e0167004c3f73935f03be4df9044fb198fd3976ad06da202e3eb` |

## Verificación canónica y de regresión

La primera copia Git aislada hizo que `verify-canonical-integrity.cjs` se detuviera con `manifest_sha256_mismatch`. Su log tiene SHA-256 `9ede6a5a10fe745cb9bfeaa6396725727000ddc43710860e545740d214a92ca4`. Se detectaron 160 diferencias de fin de línea y 12 archivos de compilación del inventario que Git omite en un clon. La segunda copia se hizo byte a byte desde el checkout. Antes de arrancar la nueva verificación, coincidieron las 380 rutas del inventario. Los verificadores y los archivos protegidos conservaron sus bytes.

El primer `verify:v2` en la copia exacta detuvo la secuencia al recibir código 128 de Git para Windows al consultar un recibo archivado, con motivo `Filename too long`. El log tiene SHA-256 `9f5627f2df10a73db3592cd5ccb2e58cf6f4359d42ed622965c2fa63c2cbfb16`. El mismo `git show` funcionó con `core.longpaths=true`. Se reanudó en la copia exacta con esa configuración limitada al proceso y sus hijos.

| Comando | Resultado | SHA-256 del log |
| --- | --- | --- |
| `node scripts/verify-canonical-integrity.cjs` | PASS | `d3dfc5df2eda2acf464657e0736c29f8878bd6f8dbb3b598646af569b17dcf98` |
| `node scripts/verify-claim-registry.cjs` | PASS | `fb5745f5286d6e630ea81e026f2857627c9f11f7f4e57b66be67577b730d9793` |
| `node scripts/verify-canonical-release.cjs` | PASS | `b3814aed71c8c1096ad38a9328c94e58df25c0ed8c1455a251c0ef5bc859453f` |
| `npm run verify:v1` | PASS, higiene 0, matemáticas 38/38, prosa y cobertura Lean | `d0ff1dd712a3e963c2d926dbb67070f371c1dceebe4015c48607c8ad65e595d8` |
| `npm run verify:v2` | PASS, banco Python, Lean 4.31.0, 59 declaraciones, 0 `sorry`, 0 axiomas extra | `cab74bf704cfb2aa349a5287ad9804aff56357a98bd839ef6192f25df1659b36` |
| `npm run verify:paso4b -- --output <directorio-aislado>` | PASS con 24/24 controles | `07bf4a5c3c00a020818992763c74c54ccaf039e056dcd7039c8930f9dad1b331` |
| `npm run verify:memory-rival -- --output <directorio-aislado>` | PASS con 27/27 controles | `d70d4e21622519a15da6283f721b3579f974e53fc0c2965c62a258e3cd995266` |
| `npm run verify:camino-a -- --output <directorio-aislado>` | PASS con 5/5 controles y auditoría de atestación | `3cf13d77ab80de3e5de814338d4c001c16df116f7f14ac1f2a614b04054723d4` |

En la regresión 4B, el candidato sin atestación con presupuesto válido devolvió `BLOCKED_EXTERNAL_HOLDOUT_ATTESTATION` con `MEMORY_CONTRACT_VERIFIED` en la auditoría interna. Los dos indicadores de soporte y uso externo continuaron en falso. El resumen de la regresión 4B tiene SHA-256 `1a0edd4871426ad8c5f0fbe3c90f4602ee2ad9d22dfbfd693ec07501596fb1b2`.

El resumen de la regresión de rivales tiene SHA-256 `2e0455f6545dab9c9a98f4acd85413e6a3ff383991a081292ea41657b44193a1`. Contra los rivales fijos de 1B, el A autónomo y conjunto conservaron `INTERNAL_DRY_RUN_DISTINCTIVE_VS_MEMORY_RIVAL` y el B autónomo conservó `INCONCLUSIVE_NO_DISTINCTIVE_ADVANTAGE_OVER_MEMORY_RIVAL`. El kit conjunto devolvió `TECHNICAL_GATES_CLEAR_INTERNAL_DRY_RUN`.

Se conservan los veredictos históricos de v1.0.0. v26 mantiene `INTERNAL_DIAGNOSTIC_PASS_SYNTHETIC_ONLY`, v27/v28/v30 mantienen `BLOCKED_MULTIPLE_GATES` y v31 mantiene `BLOCKED_FOUNDATION_FIRST_GATES`. También se conservan `cn3_erased_history=false`, `H4=-0.45` y 16 objetivos `EMPIRICAL_OR_PROTOCOL_BOUNDED`. [Acta congelada de Paso 5](../../v2-foundations/PASO_5_V2_FOUNDATIONS_2026-11-27/EJECUCION.md)

## Conservación después del commit

El commit de implementación `082cafe389cb3fb1cb01b664fa387c9fea2b2706` pasó `node scripts/paso4b/conservation.cjs --camino-a` desde la raíz, con veredicto `PRESERVATION_SHA256_EXACT`. Coincidieron 380/380 rutas, incluidos los 13 archivos del evaluador, y los tres manifiestos de Paso 4A. La huella LF del evaluador fue `a0d145ff98970adac3ad5c529a2b6a9db8ff022e264b5f837b84c8da2f824efb`. La huella en el checkout fue `eec1ee3235877992619d3969fe4c933827dabbaa031c4b6a54bc9f793229f7d6`. SHA-256 del recibo `3e982a43868e071d967dc69d8177b6d90f2db29d8c46d0e8a1f7a53390e84dac`. La entrega se registró en una rama local sin publicación remota.

## Juicio científico

La ventaja descriptiva en ambos archivos sobrevivió al entrenamiento recurrente de estas tres familias. El criterio distintivo preespecificado quedó sin satisfacer. En CubeSpec las cotas *sign-flip* quedaron por debajo de la penalización. En GVT, seis unidades dejan el intervalo bilateral sin extremos finitos al alfa familiar asignado. La calificación frente a ARX y MEAN se cumplió y los rivales 1B siguen siendo los más competitivos en promedio en los dos archivos. Los ajustes nuevos se seleccionaron sobre ventanas de hasta 256 pasos de entrenamiento y 512 de validación. Los barridos completos verifican acotación y error fuera de esa ventana, y dejan abierta la comparación con otros entrenamientos de horizonte más largo.

La prueba siguiente es una adquisición civil independiente con una intervención factorial sobre retención y proyección, una excitación reversa preespecificada, un rival recurrente de horizonte calibrado antes de la reserva y una cota instrumental validada en un piloto disjunto. La potencia debe referirse a un efecto que exceda el margen operativo más la penalización, y debe calcularse sobre realizaciones independientes.

## Reproducción

Ejecute desde la carpeta interna y use directorios distintos fuera del repositorio.

```text
npm run verify:camino-a -- --output <directorio-aislado-de-verificacion>
python -B scripts/paso4b/run_camino_a_trained_rivals_4a.py --data-dir <raiz-datos-4a> --output <directorio-retrospectivo>
python -B scripts/paso4b/run_camino_a_trained_rivals_4a.py --output <directorio-de-fixtures> --self-test
node scripts/paso4b/conservation.cjs --camino-a
```

La variable `QICN_EXTERNAL_DATA_DIR` también puede indicar los datos. Si se interrumpe la puntuación, repita el comando de archivo sobre el mismo expediente añadiendo `--resume`. La recuperación comprueba el programa, los pesos, las entradas y las huellas de bloques ya puntuados antes de continuar. Un registro de bloqueo anterior se conserva como evidencia del intento correspondiente.
