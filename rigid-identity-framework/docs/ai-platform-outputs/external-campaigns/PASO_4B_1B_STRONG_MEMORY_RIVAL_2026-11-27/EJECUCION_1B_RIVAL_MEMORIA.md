# Ejecución del Paso 4B 1B y del rival fuerte con memoria

Base `eab32a51a061019f0e19b5b9bba3dc64811b4c6f`. Rama `codex/paso-4b-1b-strong-memory-rival`. Las rutas congeladas y los tres manifiestos de la retrospectiva se registraron antes de editar código. Todas las evidencias de esta fase conservan `external_support_certified=false` y `external_holdout_used=false`. [Prerregistro](PRERREGISTRO_ETAPA_0.md) · [Inventario previo](SHA256_PRE.json) · [Guía de operación](GUIA_OPERATIVA_1B.md)

## Comparación con la especificación

| Especificación base del prompt | Solución implementada | Prueba o justificación |
| --- | --- | --- |
| Cegar simétricamente el control fuera del mecanismo y la referencia intacta | Telemetría, pronósticos y puntuación indexados por IDs opacos de 128 bits. La vista ciega contiene una lista cerrada de siete archivos. El compromiso de etiquetas con sal se abre después de firmar las puntuaciones. | Cada hash de artefacto está autenticado por Ed25519 en su fase. La puntuación usa el mismo operador para todos los IDs, queda comprometida antes de abrir y se reproduce durante la verificación. Las invariantes de la cadena se comprueban también al usar el kit histórico. |
| Orden intra-bloque y marcas de tiempo | Permutación por bloque congelada por ID, con reloj UTC para el inicio y el final de cada brazo y controles de roster y duración. | Se rechazan solapamientos, desviaciones del orden congelado y órdenes degenerados. La ocupación de varias posiciones por intervención se comprueba después de abrir. La evidencia física de aleatorización conserva su carga de procedencia. |
| Reinicio realizable con incertidumbre | Cálculo racional del diámetro por sensor y propagación de una caja de incrementos por los clamps. | Si `|d|+δ ≤ 2R`, cada incremento de la caja cabe en el diámetro declarado. Por monotonía el intervalo exacto de salida es `[clip(l+d−δ), clip(u+d+δ)]`. Se compara el residual de ambos extremos con la tolerancia. |
| Seis contrastes y alfa exacto en dos modos | Reparto de `1/40` para el kit y `6 × 1/240` en modo conjunto. En autónomo `6 × 1/120`. Comparación decimal del alfa directamente desde el JSON legado firmado. | Las sumas racionales son exactamente 0,05. La conversión conservadora a la API heredada redondea el alfa hacia abajo. Una diferencia debajo de la resolución binaria produce rechazo sin depender de IEEE-754. |
| Dos rivales fuertes y presupuesto verificable | M1 con memoria saturante continua y M2 con recurrencia Elman. Reentrenamiento determinista y comprobación de sus pronósticos desde las filas congeladas. | Los tres modelos comparten nueve coeficientes libres, seis estados, dos entradas, una salida, nueve muestras de ajuste por trayectoria, 61 operaciones aritméticas y cuatro comparaciones por paso. Cada rival debe superar media y ARX en una validación disjunta y alcanzar varianza predictiva relativa de 0,10. |
| Control científico y comparación contra el rival más competitivo | Se calcula en cada bloque `min(L_M1,L_M2)−L_QICN` después de las cinco decisiones causales. El régimen genérico mantiene las pruebas de intervención y puede atribuir ventaja al rival. | Punto a punto, el contraste es menor o igual que el contraste frente a cualquiera de los dos rivales. Superar el margen con esta definición exige una cota inferior de ventaja frente a ambos. |
| Retrospectiva sobre los archivos reales | Manifiestos, splits, prefijos de inicialización y métrica archivados. La arquitectura alternativa conserva los conteos por plataforma. El sign-flip se invierte por orden de puntos críticos y Empirical Bernstein se reporta como diagnóstico. | El procedimiento suma exactamente todas las permutaciones. Se conserva la calidad frente a media y ARX, incluso si el promedio favorece a QICN. Los archivos de congelación, bloque y pronóstico preservan trazabilidad individual. |

## Límites de interpretación

El régimen A es un testigo generado por una planta civil con memoria proyectada y reposo. El régimen B es un control generado por una memoria saturante genérica. El piloto, el soporte y la reserva proceden de los respectivos sistemas dinámicos y de fuentes separadas de perturbación. Las ventanas de puntuación difieren entre regímenes y se congelan antes de adquirir la reserva. La interpretación se limita a la discriminación dentro de cada régimen. La comparación con modulación apagada conserva el mismo presupuesto entre brazos y su alcance es el canal de excitación implementado.

El score es NRMSE de una salida normalizada en una ventana de tres lecturas. El soporte estrecho es el dominio prospectivo declarado para ese estimando y se controla también por pérdida de brazo. El código bloquea un exceso y conserva su motivo. Una campaña física requiere justificar el soporte poblacional y la incertidumbre instrumental con una calibración independiente. La alarma de dependencia aporta un control diagnóstico. Los tamaños congelados que figuran en los recibos corresponden al banco simulado.

La retrospectiva compara dos familias concretas con memoria sobre los archivos históricos. Su prueba exacta requiere simetría de desplazamiento, y la validez confirmatoria requeriría unidades y adquisición independientes. Un promedio menor por sí solo no permite adjudicar una predicción distintiva. La interpretación de identidad personal o fenomenalidad permanece fuera del alcance del ensayo.

## Banco simulado firmado

Los cortes de los tres efectos son superiores a 0,015. Las dos equivalencias exigen el intervalo completo dentro de ±0,049. Para el sexto contraste la cota inferior debe superar 0,004. Cada pérdida se expresa en NRMSE de la salida normalizada. Por bloque, la pérdida de cada modelo para el sexto contraste es la media de sus pérdidas en los siete brazos. Los siguientes intervalos bilaterales de Empirical Bernstein incluyen la penalización instrumental `2ε`. Las cifras de la tabla se redondean para lectura. Los recibos conservan la precisión computada.

| Contraste | A autónomo, n=100 | B autónomo, n=480 | A conjunto, n=2048 |
| --- | ---: | ---: | ---: |
| `erasure_drop` | [0,0270720975, 0,0931184382] | [0,0223378675, 0,0380049396] | [0,0592967393, 0,0651453585] |
| `transplant_gain` | [0,0270731984, 0,0931179693] | [0,0223801642, 0,0379945435] | [0,0592965193, 0,0651452387] |
| `plasticity_off_erasure_drop` | [0,0270732753, 0,0931187887] | [0,0223407452, 0,0380072559] | [0,0592958219, 0,0651447164] |
| `sham_equivalence` | [−0,0296847999, 0,0296802736] | [−0,0066014792, 0,0065992811] | [−0,0021400013, 0,0021400187] |
| `off_target_equivalence` | [−0,0296822920, 0,0296825397] | [−0,0065989572, 0,0066027137] | [−0,0021390800, 0,0021410085] |
| `qicn_vs_strong_memory_rival` | [0,0065783281, 0,0698407150] | [−0,0152325758, −0,0018024428] | [0,0367191031, 0,0419463538] |

| Corrida | Decisión cruda | SHA-256 del recibo | SHA-256 de sus entradas de contraste |
| --- | --- | --- | --- |
| A autónomo | `INTERNAL_DRY_RUN_DISTINCTIVE_VS_MEMORY_RIVAL`, `MEMORY_RIVAL_MARGIN_EXCEEDED` | `02a29804276bc1896949ec38864a6024ebc538b7ef69fb3516d25d699f986e3e` | `2ff417b1a08da83acd27f186c55c17b0c72cb5b16844c7395921a46cab1213e9` |
| B autónomo | `INCONCLUSIVE_NO_DISTINCTIVE_ADVANTAGE_OVER_MEMORY_RIVAL`, `RIVAL_MATCHES_OR_EXCEEDS_QICN` | `615c8e492a29d5fcfc7b945b8baf4fa0431712e31749fffcc71bcc8e4231d9cf` | `72050bd82225407529aa26ff852bbb138d3c629142d4bdf2d57641ff57da246f` |
| A conjunto | `INTERNAL_DRY_RUN_DISTINCTIVE_VS_MEMORY_RIVAL`, `MEMORY_RIVAL_MARGIN_EXCEEDED`. Kit `TECHNICAL_GATES_CLEAR_INTERNAL_DRY_RUN` | `713efb68e922d1f1949a0c3c2620544967851d9b6cec61ab4d8f27eaf1598efa` | `f5145103782038cccea6e5c29bbe954f21c0682b8c06a745617a0957a4326aa1` |

La potencia familiar proyectada para el piloto de dos puntos fue 0,9333946904 en A autónomo. Para B, la curva con n=480 usa como objetivo resolver el control en su margen 0,049. La cifra 0,999999999999761 describe ese objetivo bajo el piloto de dos puntos. En A conjunto, el piso del kit fija n=2048 y ese modelo piloto devuelve 1. Son proyecciones condicionales a cada piloto. El tamaño para una adquisición física queda pendiente de su propia calibración.

Los tres ajustes usan 32 bloques de entrenamiento con dos trayectorias por bloque y nueve lecturas de cada trayectoria. La verificación del rival usa otros 32 bloques con dos trayectorias y tres lecturas por trayectoria. QICN, M1 y M2 tienen 9 parámetros aprendidos, estado 6, canales 2→1, 61 operaciones aritméticas y 4 comparaciones por paso. M1 y M2 tienen norma recurrente 0,90625 y cota superior certificada de 0,9759765625 para la recurrencia acoplada.

| Régimen | Varianza predictiva relativa M1 / M2 | NRMSE en diagnóstico M1 / M2 | Media / ARX |
| --- | ---: | ---: | ---: |
| A en ambos modos | 0,6820357406 / 0,7124403032 | 0,0138792245 / 0,0126941094 | 0,0642602461 / 0,0183798068 |
| B autónomo | 0,9997264348 / 1,0282204389 | 0,0000505117 / 0,0027772411 | 0,0402050202 / 0,0126525260 |

Una auditoría adicional del soporte recalculó la trayectoria nominal de cada brazo a partir de las entradas, estados iniciales, parámetros del generador y pronósticos congelados. Para cada ventana (W) y predictor (p), evaluó la cota racional `sum((abs(y_nom[t]−p[t])+0.000300000001)^2)/(9·|W|)` para el NRMSE al cuadrado. El margen de redondeo añadido es 10⁻¹². Los máximos en los 700, 3360 y 14336 brazos fueron respectivamente 0,077432240, 0,055924504 y 0,077795705 en NRMSE, todos bajo 0,10. Se usaron exclusivamente el calendario congelado y la cota de ruido del simulador. El recibo `FROZEN_SIMULATOR_SUPPORT_BOUND` tiene SHA-256 `63ad20b0eb7b645642e61b9ab85dec710969a74e1ae935a114338b7d213057b5`. Esta cota cubre el calendario fijado y el ruido declarado del simulador. Su extensión a un dominio físico requerirá cotas independientes.

Como diagnóstico posterior de B, se sustituyó el pronóstico contrafactual de QICN por M1 con el mismo mapeo de brazos, las mismas lecturas y los pronósticos ya congelados. Las medias de borrado, trasplante y borrado con modulación apagada fueron 0,050872596, 0,050875929 y 0,050877226 para M1, con medias de equivalencia de 0,000003647 y −0,000001261. En los 480 bloques, la desviación máxima absoluta de M1 respecto al contraste QICN fue 0,029201479 para cualquiera de los cinco, dentro de 0,049. Este cálculo describe la semejanza por intervención y conserva el contraste familiar original. Recibo `DIAGNOSTIC_REPLAY_FROZEN_COUNTERFACTUALS`, SHA-256 `50a30b13ccd27fd14792e0d52da0ae079806833ce384d9aa4290f0666214492f`.

## Retrospectiva de Paso 4A

Los cuatro archivos de datos se verificaron por tamaño y SHA-256. Se cotejaron los tres manifiestos y sus 18 entradas sobre `0b8bb37ab6c726d59c28f4ab64b0b9d7b590167d`. Se puntuaron 9 bloques de CubeSpec, 17 de KUKA y 6 de GVT bajo el código y los splits archivados. En los tres casos `RIVALS_QUALIFIED` y `NO_DISTINCTIVE_ADVANTAGE_OVER_MEMORY_RIVAL`. NRMSE es adimensional y la tabla promedia la pérdida de cada bloque calculada con la escala original. Las reglas de calificación y los intervalos se aplicaron a todos los bloques prescritos. Los estratos se muestran como descripción secundaria.

| Plataforma | QICN | M1 | M2 | ARX | Media | Posición cruda |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| CubeSpec FSM | 0,099008124723 | 0,122926489911 | 0,123394700455 | 0,716463645388 | 1,000012119834 | `QICN_LOWER_MEAN_NRMSE` |
| KUKA KR300 | 0,352085983413 | 0,359155776786 | 0,351627747875 | 0,573601126555 | 1,009064629091 | `RIVAL_MATCHES_OR_EXCEEDS_QICN` (M2) |
| F-16 GVT | 0,364598737794 | 0,470644612819 | 0,471804448793 | 0,733240948377 | 1,000009279838 | `QICN_LOWER_MEAN_NRMSE` |
| GVT, barrido zero-shot, 3 de 6 | 0,361217290972 | 0,489190025985 | 0,491836253347 | 0,738408027187 | 1,000016525018 | Descriptivo |

| Plataforma | Parámetros por modelo | Estado | Canales entrada→salida | Aritmética por paso | Varianza predictiva relativa M1 / M2 |
| --- | ---: | ---: | ---: | ---: | ---: |
| CubeSpec | 1612 | 55 | 3→3 | 3240 | 0,9883066341 / 0,9894765087 |
| KUKA | 52668 | 174 | 18→6 | 110219 | 0,9684540710 / 0,9677004283 |
| GVT | 226 | 31 | 1→3 | 492 | 0,8383841499 / 0,8310947520 |

Cada fila de inferencia contrasta la pérdida del rival menos la de QICN. El sign-flip se invirtió con todas las permutaciones y alfa bilateral 0,025 por rival. Empirical Bernstein conserva el soporte diagnóstico [−1,1] y la penalización del instrumento archivado. Un intervalo sin extremos finitos se representa con dos nulos en JSON. En GVT, el mínimo valor *p* bilateral posible es 2/64 = 0,03125, por encima del alfa fijado.

| Plataforma y rival | Intervalo sign-flip | p bilateral exacto | Intervalo EB diagnóstico |
| --- | ---: | ---: | ---: |
| CubeSpec M1 | [0,0084716266, 0,0520363128] | 0,00390625 | [−2,9942776191, 3,0421143495] |
| CubeSpec M2 | [0,0085603917, 0,0534933389] | 0,00390625 | [−2,9944714998, 3,0432446513] |
| KUKA M1 | [−0,0003675430, 0,0140187683] | 0,03106689453125 | [−1,5761545310, 1,5902941178] |
| KUKA M2 | [−0,0059994248, 0,0049646653] | 0,83837890625 | [−1,5812837005, 1,5803672295] |
| GVT M1 | (−∞, +∞) | 0,03125 | [−4,7528977287, 4,9649894788] |
| GVT M2 | (−∞, +∞) | 0,03125 | [−4,7527067266, 4,9671181486] |

La ejecución inicial terminó CubeSpec y se interrumpió después de congelar KUKA y de comenzar su puntuación. El primer resultado se conservó por hash. Antes de recuperar KUKA se reprodujeron exactamente las tres huellas de ajuste y las dependencias científicas. Se partió del congelamiento `d51bd88a23330173383ad8974f23c2f1376ee21bf7e6e4e73e28bba2804984e8` y de cero bloques persistidos. Los bloques que hayan sido calculados sin persistir pudieron computarse de nuevo bajo el mismo ajuste. La ejecución recuperada dejó 17 registros de KUKA y 6 de GVT. GVT se abrió por primera vez en esa ejecución. El cambio agregaba persistencia por bloque y verificación de recuperación. El código de ajuste, métrica e inferencia quedó intacto. El recibo de recuperación tiene SHA-256 `305d794d6207891788ac88a229bf36665342e8fc190a80c571884649d3b6fa7e`.

| Informe | SHA-256 |
| --- | --- |
| CubeSpec | `18b581e1f54492b4f62199c7906b66adcca27925aa967138bd1b3fe889bbb5c6` |
| KUKA | `4462e5d188c8d3d03bb2d3ff05f3f156949e05c2169530f016c31b0f9c4463a4` |
| GVT | `5058fc35d64eb6e1109976c8405bee1fec49a1267d5fb8470049327a25e92ad0` |
| Resumen retrospectivo | `ddf97793f44c69bebf51d5c0b3c281fa1b15342038476eb44d37acd6767c98ce` |

## Verificación aislada y controles

Los siete comandos terminaron con código 0 en una copia aislada. El resultado de software conserva `external_support_certified=false` y `external_holdout_used=false`. Cada SHA-256 identifica el log completo de su comando.

| Comando | Resultado | SHA-256 |
| --- | --- | --- |
| `node scripts/verify-canonical-integrity.cjs` | PASS | `b2887fef75352f187b0d52e5e310915d7a63a3db6b61606593da925fcfe382e1` |
| `node scripts/verify-claim-registry.cjs` | PASS | `a65b1e5cc1336ed7ea7e295db65a7cb452fd73d9781fbdf17b0855d38810f6c0` |
| `node scripts/verify-canonical-release.cjs` | PASS | `807e902cffb1085614caa06bc36789ccd153c8f394ad160b0d17d9f2f138cfc2` |
| `npm run verify:v1` | PASS, release 6/6, Node 9/9, higiene 0 errores, matemáticas 38/38, prosa y cobertura Lean | `adcfe9019ff8f55dde04655cea9b0054999e04e8f2ac01c7cd09bf41f0ec8a1d` |
| `npm run verify:v2` | PASS, banco Python, Lean 4.31.0, 59 declaraciones, 0 `sorry`, 0 axiomas extra | `f0023d2218771bb211fce089302234f9a7b9b2f2fb33560512c070f4aeb83c6c` |
| `npm run verify:paso4b -- --output <directorio-aislado-1>` | PASS, 24/24 controles y cinco rechazos de forma histórica | `ea162d44b8026d60f05197188b131e1c7b18221d6545a10ceee164bcf3efc362` |
| `npm run verify:memory-rival -- --output <directorio-aislado-2>` | PASS, 27/27 controles y cinco rechazos de forma histórica | `6f2049295a7d00b017b298e9525fba962bf5aabe73ce41b29b7ca75ee604ff82` |

Los resúmenes exactos `suite-summary.json` de ambos comandos tienen SHA-256 `40d27df5e8e4f8b8b1f8189e1575416dfdba503b57e3fa2d49ac7c3d2b2a183c` y `11b3b2450085067dfe58c17227abeb08e5ff0cb75940ed9888bfe9715902798b`. En el CLI se reprodujeron la adquisición opaca byte a byte, una vista ciega de siete archivos, 700 puntuaciones opacas y los recibos A y B. El CLI devuelve 0 en A y 2 en B. Se reprodujeron los siete archivos de preparación y se verificó su firma de prueba Ed25519. Las rutas posicionales antiguas devuelven 2 antes de escribir. SHA-256 de los recibos `PORTABLE_CLI_REPLAY_EXACT` y `PORTABLE_PREPARATION_AND_SIGNATURE_EXACT` respectivamente `52ebce79e2dd7c06b373853834e6ae457199da65a245a120c0a2a0ef276551aa` y `9ab5f6fa4a36c9fe157951750a636d05b8f5b4ac1d9e7ef6d4a1f226df352920`.

| Control | Veredicto crudo | Código | SHA-256 del log |
| --- | --- | ---: | --- |
| `nc_01_point_pass_uncertainty_fail` | `BLOCKED_ROBUST_SMALL_GAIN_MARGIN_VIOLATED` | 2 | `1dc40566c01696a7797151442389ee560dcdf2b2dab405d0dfcc7ba7e02c3e94` |
| `nc_02_reset_residual_memory` | `BLOCKED_RESET_RESIDUAL_MEMORY` | 2 | `dbf9b6118ff505f3228606296c626fa0dbb7289367e669f4164b740cb21422c0` |
| `nc_03_relay_load_or_sensor_artifact` | `BLOCKED_RELAY_OR_SENSOR_ARTIFACT` | 2 | `5aa83e1e05173631960781e26a75fea7422a9da82ac0e40081f6a3064795b864` |
| `nc_04_off_target_switch_deterioration` | `BLOCKED_OFF_TARGET_SWITCH_DETERIORATION` | 2 | `a057e063e900bc4cbe2e83a7dc963c5a55b7ddcdadbfe3575f52f511386f1f79` |
| `nc_05_out_of_frozen_support` | `BLOCKED_OUT_OF_FROZEN_SUPPORT` | 2 | `3aca1caf3fc16ae1087d80abb5ff75c6bcdf2bfc488dc4b58d276140f531e3a9` |
| `nc_06_sample_size_or_order_mismatch` | `BLOCKED_FROZEN_SAMPLE_SIZE_OR_ORDER` | 2 | `e7b05e5cb838acf3ad3dd23fa853bb624caab086fef4494ac849c09731523f27` |
| `nc_07_ar1_serial_dependence` | `BLOCKED_SERIAL_DEPENDENCE` | 2 | `d27a4574c987b6cae62c9678b7310514f8c67fc3d1453ae9ff41bc1ef0cd1d6f` |
| `nc_08_circular_pilot_leakage` | `BLOCKED_CIRCULAR_PILOT_LEAKAGE` | 2 | `fb0185d14681c5798be931ee376fc9c050b61a4c704f49ab107b3b475f94bf30` |
| `nc_09_alpha_family_overflow` | `BLOCKED_ALPHA_FAMILY_OVERFLOW` | 2 | `82a660cfe249171ca6f054bedaf3ce28bc500a7c3de4dc2baff8d35d83a4ac2e` |
| `nc_10_eb_extension_tamper_post_freeze` | `BLOCKED_EXTENSION_FREEZE_SHA256` | 2 | `ff9efa73db9da03dbf429fb192680453af2858dc2e33634fce53612b5f57b024` |
| `nc_11_external_unattested` | `BLOCKED_EXTERNAL_HOLDOUT_ATTESTATION` | 2 | `e3a98d2fb26ae9b6094126c9702db0fb833516b770fac5adb9fc17fb49f64a37` |
| `nc_12_missing_frozen_coefficients` | `BLOCKED_MISSING_FROZEN_COEFFICIENTS` | 2 | `43af9f47228a61380e63f2ec0596702a79758404fc0a7b9e2d1f6f61117ad822` |
| `nc_13_phase_mismatch` | `BLOCKED_PHASE_ALIGNMENT` | 2 | `7889d4bc10e7e99122efa1c85eee12782366fc94391997b74aa13cd5aaf31f34` |
| `nc_14_wrong_units` | `BLOCKED_PHYSICAL_TELEMETRY_UNITS` | 2 | `81f4e3f8d251490e2a0972d7528445d82c2fadbbfa5f43cc83c43bbbbc4ec636` |
| `nc_15_extension_schema` | `BLOCKED_EXTENSION_SCHEMA` | 2 | `4981bd050ad5685bfa4c2321b426f06ec60f8881bf6cb85a606b7bf525dcf181` |
| `nc_16_duplicate_custodian_keys` | `BLOCKED_CUSTODIAN_KEYS` | 2 | `1a9096371a0d42ddf9f58fb00a425adfbfcc9ed4d67bad85eaf74710831aa6d5` |
| `nc_17_tampered_chronology` | `BLOCKED_BLINDING_QUARANTINE` | 2 | `64852094df6f832c32e71735b2b507874c6b03130712551a34172cb75d3effbe` |
| `nc_18_acquisition_tamper` | `BLOCKED_EXTENSION_ACQUISITION_SHA256` | 2 | `83edc00c22815e9fa96518595989fbc845ea5bfbb8262c46a6e991c8401b542d` |
| `nc_19_raw_acquisition_tamper` | `BLOCKED_RAW_ACQUISITION_SHA256` | 2 | `97b301c6c38ce09281dfd9a278ae67a79d55db8109ab504938189d7e9422a66e` |
| `nc_20_reset_increment_unphysical` | `BLOCKED_RESET_INCREMENT_UNPHYSICAL` | 2 | `5a733222a685641063f70b7253be1ac8808998931b4bbfce659bba15ed64217e` |
| `nc_21_intrablock_order_or_arm_time_violation` | `BLOCKED_INTRA_BLOCK_ORDER_OR_ARM_TIME` | 2 | `1fe2b77e8bb8af86b25d025a642c53ffdd6a94282dbe77f3235984e769f153f0` |
| `nc_22_acquisition_label_leak` | `BLOCKED_ACQUISITION_LABEL_LEAK` | 2 | `d19e249588383d47b16637795e57c6161bf581f85c354f0bfa73cbf72f73657b` |
| `nc_23_weak_memory_rival_rejected` | `BLOCKED_WEAK_MEMORY_RIVAL` | 2 | `b40837491a165291f75cb2ee8905a2504831a16a39540fbf257ab86a37ad5bed` |
| `nc_24_memory_rival_budget_exceeded` | `BLOCKED_MEMORY_RIVAL_BUDGET` | 2 | `d402c45c05ce2d5fd5974215b779cb4445c78c46e0a28fd63970cab686d19472` |
| `nc_25_regime_b_blocks_distinctive_claim` | `INCONCLUSIVE_NO_DISTINCTIVE_ADVANTAGE_OVER_MEMORY_RIVAL` | 2 | `f2654930061f58726b9e3ef41e15fe294fa94e8f5aa84f832f42f329717928f4` |
| `nc_26_legacy_alpha_rounded_overflow` | `BLOCKED_JOINT_FAMILY_CONTRACT` | 2 | `dbe9c1a5d3d1a2f02d846e4905e0a010c6cb419fb2b7d3b18ab3117a82d8212d` |
| `nc_27_reset_increment_uncertainty` | `BLOCKED_RESET_UNCERTAINTY` | 2 | `9f1b5d29760e0ccab38e924b8e1b964c87c459c0f394c00106afb297dc9608b9` |

Los veredictos históricos de la v1.0.0 siguen siendo `INTERNAL_DIAGNOSTIC_PASS_SYNTHETIC_ONLY` para v26, `BLOCKED_MULTIPLE_GATES` para v27/v28/v30 y `BLOCKED_FOUNDATION_FIRST_GATES` para v31, con `cn3_erased_history=false`, `H4=-0.45` y 16 objetivos `EMPIRICAL_OR_PROTOCOL_BOUNDED`. [Acta congelada de Paso 5](../../v2-foundations/PASO_5_V2_FOUNDATIONS_2026-11-27/EJECUCION.md)

## Conservación posterior al commit

Se verificó el commit local de implementación `f0ce19d9978a34dc04e4bd5313ce9840e1285346` contra `SHA256_PRE.json`, con código 0 y veredicto `PRESERVATION_SHA256_EXACT`. Coincidieron 375/375 rutas únicas, incluidos los 13/13 archivos del evaluador, y los tres manifiestos históricos de Paso 4A. La huella LF del evaluador fue `a0d145ff98970adac3ad5c529a2b6a9db8ff022e264b5f837b84c8da2f824efb`. La huella sobre los bytes del checkout fue `eec1ee3235877992619d3969fe4c933827dabbaa031c4b6a54bc9f793229f7d6`. El recibo de conservación tiene SHA-256 `4084a97da561d187ae86fe88d13811672cb744f66f664bc7a0ecdb9127551c7f`. La entrega se registró localmente, sin publicación remota.

La comparación retrospectiva deja una señal descriptiva en CubeSpec y GVT y una ventaja descriptiva de M2 en KUKA. El siguiente paso científico es una adquisición civil autónoma con calibración externa de soporte e instrumento, intervenciones y ablaciones congeladas, y un conjunto independiente de bloques. Antes de adquirir, se fijan la población de excitaciones, el horizonte, el margen de relevancia, los rivales a igual presupuesto, el control con memoria genérica, la vía alternativa y la réplica.
