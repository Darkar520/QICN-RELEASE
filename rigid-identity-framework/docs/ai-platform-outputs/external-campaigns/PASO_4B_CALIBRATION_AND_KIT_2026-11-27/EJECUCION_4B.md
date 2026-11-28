# Ejecución del Paso 4B

Base `3326bd4d351306f6a6295280a655b843326963ea`. Rama `codex/paso-4b-prospective-pipeline`. Estado científico `PROSPECTIVE_PENDING_HARDWARE_ACQUISITION`, `external_support_certified=false`, `external_holdout_used=false`. El resultado favorable de la simulación se restringe al flujo técnico, con etiqueta `internal_dry_run_not_external_evidence`.

El alcance y el inventario byte a byte se registraron antes de editar el código. Se leyeron los cinco documentos de canon, las instrucciones y el roadmap, el dossier de Paso 5, el protocolo y el esquema v2, y los evaluadores históricos y sus dependencias de estabilidad e inferencia. La retrospectiva de Paso 4A se leyó mediante `git show` de `0b8bb37ab6c726d59c28f4ab64b0b9d7b590167d`. [Prerregistro](PRERREGISTRO_ETAPA_0_4B.md) · [Inventario](SHA256_PRE_4B.json) · [Guía de laboratorio](HARDWARE_HANDOFF_GUIDE.md)

## Comparación con la especificación base

| Especificación base del prompt | Solución implementada | Justificación |
| --- | --- | --- |
| Certificación uniforme en cajas paramétricas | Dominación entrada a entrada y cálculo racional del impulso, la cola y la invariancia de K | `|XY| ≤ |X||Y|` y la monotonía de matrices no negativas dominan simultáneamente todos los productos. El mismo sobre se aplica a los puertos. En el caso positivo, `‖Ā‖∞=83/256` y `γ_G·L_φ ≤ 7889501/181403648 < 1`. El margen inferior es `173514147/181403648`. |
| Evidencia física de reinicio, fase y seguridad | Propagación exacta de extremos de memoria, dos verificaciones por brazo, fase circular y trazas operativas con unidades congeladas | Cada clamp es monótono. Los extremos acotan imágenes de todos los estados iniciales en la caja de memoria. El caso positivo llega a `[0,0]×[0,0]`. El residual teórico es 0 y la tolerancia instrumental de reinicio es 0,001 V. El alcance del resultado depende de la validez del modelo y de los incrementos en hardware. |
| Potencia y control de error familiar de la extensión | Alfa exacto de 0,025 para el kit y cinco asignaciones de 0,005. Potencia conjunta acotada por suma de errores de tipo II | `0,025 + 5·0,005 = 0,05` en racionales. La cota conjunta admite dependencia entre contrastes del mismo bloque. Se reportan selección de extensión y restricción del kit con criterios congelados. |
| Custodia Ed25519 usando el kit existente | Manifiestos SHA-256 de bytes exactos anclados en campos históricos ya firmados, con repetición de la identificación numérica y de la ingesta cruda | El SHA-256 del paquete de congelación entra en `calibration.source_id`. El de la extensión de adquisición entra en `acquisition_receipt_sha256`. La firma del kit cubre esos campos a través de los hashes de sus artefactos. Dos mutaciones de un byte en fase distinta y una mutación en crudo se rechazan por motivos distintos. La huella del evaluador histórico es idéntica. La huella de versión del código nuevo usa UTF-8 con saltos LF canónicos para reproducirse entre sistemas. Los manifiestos de datos preservan bytes exactos. |
| Seis intervenciones, ingesta agnóstica y causa alternativa | Capa separada de telemetría en SI, referencia intacta emparejada, comparaciones de carga y prueba de equivalencia explícita del control fuera del objetivo | La puntuación histórica usa una carpeta sin etiquetas y reproduce sus observaciones desde el crudo. Los nuevos contrastes se atan al orden, a los IDs, al pronóstico comprometido y al registro de independencia firmado. Un deterioro fuera del mecanismo impide la atribución aun cuando el contraste primario sea positivo. |

## Estabilidad, calibración y tamaño muestral

Sobre la caja uniforme, `γ_G ≤ 37391/177152` y `L_φ ≤ 211/1024`. El radio superior del estado siguiente es `926235647/5368709120` por componente frente al radio admisible 0,35. Las salidas se acotan por `1883/10240` frente a 0,25. La cota excluye realimentación algebraica directa y declara memoria inicial y norma pico en las coordenadas congeladas.

Se usaron tres flujos piloto sintéticos de 24 unidades cada uno. La incertidumbre instrumental de la pérdida es `ε_inst = 684741504124031/10^18` en NRMSE. La penalización bilateral es aproximadamente 0,001369483. El simulador conserva el caso histórico de pulsos. La lectura cruda combina su pronóstico determinista, ruido instrumental y una contribución del lazo acoplado de dos canales con stop que se integra por separado. El contrato sintético acota el error por brazo a menos de 0,1 NRMSE. En el término dominante de borrado el cambio de pronóstico aporta 0,25 antes de normalizar. La envolvente del proceso AR(1) aporta a lo sumo `0,014/(1−5/8)` y la contribución de sensor de la planta está acotada por `0,25/128`. La suma dividida entre tres es menor que 0,1. Los demás brazos del estimando tienen diferencias de objetivo menores bajo el generador. En hardware se requiere justificar el soporte poblacional de forma independiente y medir resolución y deriva sobre la escala congelada. Un piloto sin excesos comprueba compatibilidad con la cota.

| Soporte | Desviación | Primer n en malla para potencia ≥ 0,8 | Primer n en malla para ≥ 0,9 |
| --- | ---: | ---: | ---: |
| `[-0.1, 0.1]` | piloto | 70 | 70 |
| `[-0.1, 0.1]` | doble del piloto | 80 | 80 |
| `[-1, 1]` | piloto | 800 | 800 |
| `[-1, 1]` | doble del piloto | 800 | 800 |

Los cuatro tamaños en malla se conservan al deteriorar el centro por una cuantía adicional de `ε_inst`. En el Paso 5 se registraron 326 bloques EB con anchura 2, desviación 0,005, margen efectivo 0,08 y alfa bilateral `0,05/3`. Con anchura 0,2, desviación 0,02 y ese mismo margen se registraron 40. En el Paso 4B, 800 es la primera fila de la malla amplia que satisface la cota familiar para los cinco márgenes predeclarados. La garantía de potencia se refiere al escenario simétrico de dos puntos. El ensayo de tamaño fijo y su cobertura requieren independencia entre unidades y soporte poblacional. La alarma de permutación AR(1) es un control diagnóstico.

Para anchura 2 y alfa por contraste 0,005, la parte fija del radio EB es `(14/3)·ln(800)/(n−1)`. Si el margen efectivo de planificación es 0,145, 0,080 o 0,045, ese término solo requiere como mínimo 217, 391 o 695 bloques, respectivamente, para ser estrictamente menor que el margen. Una desviación positiva y una malla discreta pueden exigir más. Esta cuenta separa el régimen de 217–696+ bloques de los casos estrechos 40–80.

El kit conserva un contraste de equivalencia de pulsos de anchura 2. Su radio de Hoeffding es `sqrt(2 ln(10/α_pulso)/n)`, con `α_pulso=0,005`. Aun con centro cero y sin penalización se requieren al menos 1.521 bloques para radio ≤ 0,10. Con la cota de sesgo de planificación 0,002 se requieren al menos 1.583. Se congelaron 2.048 bloques para coincidir con la primera fila admisible de la reserva reproducible heredada. El límite inferior de potencia del escenario conjunto de la extensión en esa fila es 1. El rango 70–80 describe la extensión y una campaña conjunta con el kit histórico requiere el tamaño superior. [Fundamentos y validación del Paso 5](../../v2-foundations/PASO_5_V2_FOUNDATIONS_2026-11-27/EJECUCION.md)

## Cruce con el archivo retrospectivo del Paso 4A

| Archivo | Evidencia disponible | Requisitos pendientes bajo 4B |
| --- | --- | --- |
| CubeSpec FSM, 9 bloques | Contrastes predictivos retrospectivos en espejo piezoeléctrico | Pilotos disjuntos, soporte congelado con resolución y deriva, aumento del número de preparaciones independientes y ejecución prospectiva de los brazos físicos. |
| KUKA KR300, 17 bloques | Comparación predictiva con segmentos y controles retrospectivos. La dinámica directa en lazo abierto contiene un doble integrador marginal. | Certificado sobre el sector efectivamente controlado, calibración y verificación de márgenes de incertidumbre, reinicio, reserva y controles físicos con carga equiparada. |
| F-16 GVT, 6 bloques | Comparación archivada multicanal. En SISO de orden 4 hay seis contrastes fuera de `[-1,1]` y faltan matrices de puerto. | La certificación rechaza de forma temprana un expediente sin coeficientes congelados y los datos fuera del soporte. La estabilidad de los polos por sí sola deja indeterminada la ganancia inducida. Este archivo se utiliza como diagnóstico retrospectivo. La campaña propuesta corresponde a un banco civil separado. |

En los tres archivos faltan borrado y trasplante activos, sham físico, reinicio medido, un control de conmutación ajeno al mecanismo y una atestación independiente. El Paso 5 encontró intervalos EB más anchos que Hoeffding en los ocho contrastes retrospectivos admisibles. El ensayo futuro necesita una comparación con un rival de memoria bien especificado y equiparado para distinguir la predicción específica frente a histéresis y acoplamiento convencionales.

## Verificación y recibos

Las corridas mutables se situaron en directorios de verificación aislados. Los datos crudos, las firmas de fixture y las salidas de auditoría se conservan por digest. La tabla de verificación documenta la distinción entre el checkout vigente y el expediente de reproducción histórico de Frente D.

El banco interno produjo `INTERNAL_DRY_RUN_ONLY` y el kit devolvió `TECHNICAL_GATES_CLEAR_INTERNAL_DRY_RUN`. El diagnóstico interno de ese fixture devolvió `INTERNAL_DIAGNOSTIC_PASS_SYNTHETIC_ONLY` en los dos adaptadores v30 y v31. El candidato de control sin atestación devolvió `BLOCKED_EXTERNAL_HOLDOUT_ATTESTATION`. Sus cinco intervalos técnicos pasaron. Los dos recorridos consignan `external_support_certified=false` y `external_holdout_used=false`.

| Contraste | Media NRMSE | Intervalo EB bilateral penalizado | Margen congelado |
| --- | ---: | ---: | ---: |
| Borrado | 0,08049072 | [0,07728528, 0,08369617] | > 0,015 |
| Trasplante | 0,08052248 | [0,07731362, 0,08373134] | > 0,015 |
| Borrado con plasticidad apagada | 0,08055029 | [0,07734173, 0,08375885] | > 0,015 |
| Equivalencia de sham | 0,00075011 | [−0,00232447, 0,00382469] | ±0,049 |
| Equivalencia de conmutación fuera del mecanismo | −0,00077637 | [−0,00385095, 0,00229821] | ±0,049 |

La huella del evaluador histórico es `eec1ee3235877992619d3969fe4c933827dabbaa031c4b6a54bc9f793229f7d6`. La extensión tiene huella `00e1a30433d7eec8a232cd9fc2e5f01d5d3075d7d510077fa8d11427ab0353ff`, cotejada entre fuentes LF y CRLF en dos carpetas de prueba. Los commits de `main` y Paso 4A permanecen en sus referencias congeladas.

La suite rechazó 11/11 casos exigidos y 19/19 en total. Cada control devolvió código 2. En el candidato sin atestación, el kit devolvió `BLOCKED_CAMPAIGN_TECHNICAL_GATES`, con `BLOCKED_EXTERNAL_HOLDOUT_ATTESTATION` y `BLOCKED_CIRCULAR_CALIBRATION`. El diagnóstico v31 fue `BLOCKED_FOUNDATION_FIRST_GATES`. En el adaptador v31, el segundo bloqueo corresponde a la falta de un holdout externo utilizable para avalar la genealogía de calibración.

| Control | Veredicto crudo | SHA-256 del log |
| --- | --- | --- |
| `nc_01_point_pass_uncertainty_fail` | `BLOCKED_ROBUST_SMALL_GAIN_MARGIN_VIOLATED` | `1dc40566c01696a7797151442389ee560dcdf2b2dab405d0dfcc7ba7e02c3e94` |
| `nc_02_reset_residual_memory` | `BLOCKED_RESET_RESIDUAL_MEMORY` | `8b716b5e1c8bbb60c9ba73827f86d4708fb926918d39c3423ec21c9eb1cb1a76` |
| `nc_03_relay_load_or_sensor_artifact` | `BLOCKED_RELAY_OR_SENSOR_ARTIFACT` | `e59a220c2a0ae35564ade37d13f5aaf4b2fbddd3cbde7782fb9b5bda4f6df62a` |
| `nc_04_off_target_switch_deterioration` | `BLOCKED_OFF_TARGET_SWITCH_DETERIORATION` | `505d16bfceca48d04e0b572bf98fdd7f7de2fc011ffcadc80c711a6e5c160141` |
| `nc_05_out_of_frozen_support` | `BLOCKED_OUT_OF_FROZEN_SUPPORT` | `3aca1caf3fc16ae1087d80abb5ff75c6bcdf2bfc488dc4b58d276140f531e3a9` |
| `nc_06_sample_size_or_order_mismatch` | `BLOCKED_FROZEN_SAMPLE_SIZE_OR_ORDER` | `e7b05e5cb838acf3ad3dd23fa853bb624caab086fef4494ac849c09731523f27` |
| `nc_07_ar1_serial_dependence` | `BLOCKED_SERIAL_DEPENDENCE` | `171c848b79beec15d66227efa2ccd7a0954d4817e8671bc0cd1307da0dc4d9e1` |
| `nc_08_circular_pilot_leakage` | `BLOCKED_CIRCULAR_PILOT_LEAKAGE` | `fb0185d14681c5798be931ee376fc9c050b61a4c704f49ab107b3b475f94bf30` |
| `nc_09_alpha_family_overflow` | `BLOCKED_ALPHA_FAMILY_OVERFLOW` | `82a660cfe249171ca6f054bedaf3ce28bc500a7c3de4dc2baff8d35d83a4ac2e` |
| `nc_10_eb_extension_tamper_post_freeze` | `BLOCKED_EXTENSION_FREEZE_SHA256` | `ff9efa73db9da03dbf429fb192680453af2858dc2e33634fce53612b5f57b024` |
| `nc_11_external_unattested` | `BLOCKED_EXTERNAL_HOLDOUT_ATTESTATION` | `c0d8c6fff6a4ddda443ea73079154e2de2b0cd9c8972c223ae5b2f48de445a28` |
| `nc_12_missing_frozen_coefficients` | `BLOCKED_MISSING_FROZEN_COEFFICIENTS` | `43af9f47228a61380e63f2ec0596702a79758404fc0a7b9e2d1f6f61117ad822` |
| `nc_13_phase_mismatch` | `BLOCKED_PHASE_ALIGNMENT` | `4eb1468456644d676ee233ba194167a6905cfc6bc9a906d02843cb30398d24e1` |
| `nc_14_wrong_units` | `BLOCKED_PHYSICAL_TELEMETRY_UNITS` | `d9f25d605943bb6bca1d0e77b8620d1765f4e1f30cf7966dc816b6b5f6e30464` |
| `nc_15_extension_schema` | `BLOCKED_EXTENSION_SCHEMA` | `4981bd050ad5685bfa4c2321b426f06ec60f8881bf6cb85a606b7bf525dcf181` |
| `nc_16_duplicate_custodian_keys` | `BLOCKED_CAMPAIGN_SCHEMA` | `fda5aff554c36faa1b45d72d08c665480692bde0964332bbc4765a2c9227a1e1` |
| `nc_17_tampered_chronology` | `BLOCKED_BLINDING_QUARANTINE` | `d0b2c57693b6419457e02d680ebf8c421abe854484854bb19bdbf120ae71f560` |
| `nc_18_acquisition_tamper` | `BLOCKED_EXTENSION_ACQUISITION_SHA256` | `83edc00c22815e9fa96518595989fbc845ea5bfbb8262c46a6e991c8401b542d` |
| `nc_19_raw_acquisition_tamper` | `BLOCKED_RAW_ACQUISITION_SHA256` | `97b301c6c38ce09281dfd9a278ae67a79d55db8109ab504938189d7e9422a66e` |

La invocación de `prepare.cjs` emitió `READY_FOR_FREEZE_SIGNATURE` y reprodujo el digest de congelación `69d485ab3abb8a202e5a3d53fcbb502a8be2ea570e2bf6150c01c7a61aed3627`. La invocación de `ingest_bench_run` emitió `INGESTED_PENDING_ACQUISITION_SIGNATURE` con el mismo digest comprometido en la adquisición firmada. La invocación de `evaluate` con crudo reprodujo por bytes ambos entregables de la suite. Los archivos crudos del caso interno y del candidato sin atestación coinciden byte a byte tras sustituir la etiqueta de evidencia.

El replay de un paquete firmado reproduce sus bytes derivados. Una corrida nueva usa claves y sal de fixture recién generadas. Sus digests de custodia cambian, mientras el escenario y los contrastes numéricos reproducen el mismo resultado.

| Artefacto bruto de la corrida | SHA-256 |
| --- | --- |
| `suite-summary.json` | `7e055dc749f9a19e62b240b27914a520a5fa24319dca19c49d950391a1bc27de` |
| `eb_contrasts_input.json` | `c800e8349cad0e70522db9a5e5d7c906a461f6b3e2b8413d3a7ba1f8085bfc54` |
| `eb_extension_receipt.json` | `af49a03d505f6b1e3a5ebb03d1a33ae9ec67c71ffd02028ce197c92cc681a5c9` |
| `calibration_4b_plan.json`, malla de potencia y reserva | `4268ccc3321083f92d12758a893698fee50f4e696bd635e7bafe89a1543f262d` |
| `plant_uncertainty_cert.json` | `eab8ecc6c60df43ff9e933c2f2f38e92421a4078d664d037d7c8b9f299996d0f` |
| `internal-raw.json` | `426e533074a35bd05acf944dce3bc9bd015b112ad696c6a3ff9d91c1ccb7f005` |
| `independence_record.json` | `3ede18135a8aa909e370f698d8a61bc3f2094d3c2c7e36c0fc7a25835304220e` |
| `bench_physical_telemetry.json` | `dd0507b46b1677ac512811b6e7f367a1090fdc37dc5d9cddaeaa4519bbc08f67` |
| Log de `npm run verify:paso4b` | `d171226bcaa0e9a218405ef0aa23531752530d5c46ae452a9b1529412980e661` |

| Verificador de la base actual, ejecutado sobre copia aislada | Resultado | SHA-256 del log |
| --- | --- | --- |
| `node scripts/verify-canonical-integrity.cjs` | `PASS`, código 0 | `a0711c089d8f881f7e7a0e5da9b4ea3694ac9032e86fa26f66ace51f2a7e9cdc` |
| `node scripts/verify-claim-registry.cjs` | `PASS`, código 0 | `ae80f1cc7beff75ed1c443013458057068738953d299cb2eef8d1f299473e38c` |
| `node scripts/verify-canonical-release.cjs` | `PASS`, código 0 | `e1b55c1df1fbfb78047ff64b15974c9cb53ed261235f3a17877e47774560d930` |
| `npm run verify:v1` | Código 0, release 6/6, cadena Node 9/9, matemáticas 38/38, prosa y cobertura Lean aprobadas | `2f59ea554cf488e3072a787f415a0976424350d6e85fe9b165524ab096e26fc2` |
| `npm run verify:v2` | Código 0, banco Python, `QICNLeanV2` en Lean 4.31.0, 59 declaraciones auditadas, cero admisiones, cero axiomas extra | `f55387cba0a335c3a6a2e03d053d875e7baef19cf7f5af55b620d8ad663f0b9c` |

La higiene del checkout vigente reportó 0 errores. Los ocho enlaces relativos del dossier resolvieron y el escaneo de los archivos añadidos encontró cero rutas locales.

El primer intento de v2 rechazó la copia WSL de una fase anterior porque su `lakefile.toml` tenía otros saltos de línea. Se repitió con una copia WSL nueva de los bytes del checkout actual y se conservó el log del intento anterior con SHA-256 `80e55ff32f4ef63dd4be0b9fabd7dbff0a00c36170927d45c9471296c9408814`. El verificador comparó los nueve archivos Lean y de configuración antes de construir.

### Conservación histórica

Los veredictos crudos de v1.0.0 preservados son v26 `INTERNAL_DIAGNOSTIC_PASS_SYNTHETIC_ONLY`, v27, v28 y v30 `BLOCKED_MULTIPLE_GATES` y v31 `BLOCKED_FOUNDATION_FIRST_GATES`. Permanecen `cn3_erased_history=false`, H4 −0,45 y los 16 objetivos `EMPIRICAL_OR_PROTOCOL_BOUNDED`. La cobertura actual registra 41 correspondencias exactas, 62 parciales o finitas, 343 pendientes y 16 empíricas o de protocolo sobre 462 objetivos.

La ejecución directa de `reproduce-front-d.js` contra el checkout vigente sale con código 1 en la matriz de cobertura histórica. El manifiesto congelado de Frente D abarca 237 rutas. El cotejo previo detectó 31 diferencias solo de CRLF y 6 de contenido respecto al expediente histórico. Estas 6 corresponden a las dos superficies de cobertura, el agregado y el README de Lean, la configuración de Lake y el registro de teoremas. Son diferencias de la base posterior a Frente D. El Paso 4B coteja por separado su propia base actual y usa la copia histórica íntegra para reproducir Frente D. El adjunto de ejecución conserva ambos estados.

| Reproducción | Resultado | SHA-256 |
| --- | --- | --- |
| `reproduce-front-d.js` sobre el checkout vigente | Código 1. El primer rechazo es `Protected bytes changed` sobre `COVERAGE_MATRIX_419.json`. | `76671e2b836f3f3e3e40f7d67ab28e846e0b45f00f674387285775fefd7205e8` |
| `reproduce-front-d.js` sobre el expediente histórico de `529b0c6` | `PASS`, código 0. 237/237 rutas protegidas, 38/38 regresiones y 36/36 controles negativos. | Log `eafbfece73bb276b2b11e96d93fa26a84d564f533d708bd26170bf8ff3e8e681` |
| `VERIFICACION_FINAL.json` de la reproducción | `TECHNICAL_GATES_CLEAR_INTERNAL_DRY_RUN` sobre 2.048 bloques. 13 controles con su bloqueo v31 designado, 19 con algún bloqueo v31. | `195897481e4b56e3a943dc3402dc48a153e6cd2c81cd30ef49b3c86cbec5ef2e` |

El archivo histórico de Frente D y su repetición devolvieron la misma huella `a0d145ff98970adac3ad5c529a2b6a9db8ff022e264b5f837b84c8da2f824efb` del evaluador legado. La huella de los blobs Git de los 13 archivos en `3326bd4` también tiene ese valor. La diferencia con la huella del checkout de Windows congelado en 4B corresponde únicamente a saltos de línea en nueve archivos. La suite de 4B verifica el contenido del evaluador legado con LF canónico para admitir clones portables. Los paquetes firmados conservan su huella de bytes reales y la conservación de 4B verifica los 13 archivos del checkout contra sus bytes congelados.

La repetición final de `verify:paso4b` con esa comprobación portable devolvió código 0, los mismos veredictos y 19/19 rechazos. Los contrastes conservaron exactamente el SHA-256 de la tabla anterior. El nuevo log tiene SHA-256 `cfffc30fa204ad7d117530d59e0158f72b149c8c68abf78950a4fc7063008531`. Su resumen tiene `0888c2d2b716398aa2e74a14b4bdeecd01f377b15c7590ffd53b22fce13799b7` y su recibo firmado `ffff93342eb8d226a3c56dff1821bf35020a577debbbae8e4ff36afab497e33f`.

### Conservación posterior al commit

Tras el commit local de implementación `28d778db1c8be98dc3d7a46606d5178300c2fcb4`, `node rigid-identity-framework/scripts/paso4b/conservation.cjs` devolvió código 0 y `PRESERVATION_SHA256_EXACT`. Coincidieron las 371 rutas únicas del inventario, incluidos 13/13 archivos del evaluador, y las dos referencias de ramas congeladas. El log bruto tiene SHA-256 `9fd1aa7e53d71b6fbb1a50bce9d21ac69d2896b850fc89e79351c5c7bb49e4fe`. El árbol estaba limpio tras el commit. La entrega es exclusivamente local.

## Deuda residual

Faltan identificación física de incertidumbre, verificación de las cotas poblacionales de soporte, calibración instrumental real, justificación y auditoría externa de independencia, rival fuerte de memoria a igualdad de presupuesto, adquisición, revisión independiente y replicación. La extensión preserva el límite del adjudicador histórico para candidaturas externas. Ninguna decisión local permite afirmar eficacia de una intervención sobre hardware, identidad personal ni fenomenalidad.
