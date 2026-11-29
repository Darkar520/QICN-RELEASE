# Ejecución de Opción 1

Base `58d8630bdbfbc160c7fb393d54cb8d3d58a9a202`, rama `codex/opcion-1-rate-independent-stop-protocol`. Las corridas son `synthetic_dry_run` y conservan `external_support_certified=false`, `external_holdout_used=false`. La evidencia se circunscribe a predicción de una señal en un banco civil simulado y a la verificación del protocolo. [Prerregistro](PRERREGISTRO_ETAPA_0_OPCION_1.md) · [Inventario previo](SHA256_PRE.json) · [Transferencia física](ESPECIFICACION_BANCO_FISICO_OPCION_1.md)

## Comparación matemática y operacional

| Pregunta | Contrato ejecutado | Alcance |
| --- | --- | --- |
| Qué se conserva en espera | Proyección dura sobre m con señal conductora y. En tramos interiores, el telescopado de los incrementos conserva m−y. Se verifican los cuatro horizontes con una sola lectura entrenada. | La constancia en m necesita asentamiento del sensor. La incertidumbre real del canal de preparación y lectura requiere calibración independiente. |
| Qué se conserva al variar la velocidad | Mismas entradas extremas, comparación de los extremos reales de y, verificación de monotonía por tramo y registro del tope y del retorno interior. | Una trayectoria de actuador con extremos idénticos puede llevar a trayectorias de sensor distintas. El certificado geométrico del simulador hace visible esa condición. |
| Cuál es el adversario de cada bloque | Mínimo entre leaky, GRU y gated contractivo. Se conservan las series individuales y se muestra el resultado homotópico aunque se alcance la condición de colapso. | La retención de una GRU depende del estado y de la excitación. Una retención libre cercana a uno dificulta la identificación en ventanas finitas. |
| Qué significa la contracción aquí | La actualización de memoria gated tiene factor condicional ≤0,989 en el estado de memoria, con el mismo camino del sensor. El lazo acoplado se verifica en la caja física. | El exponente de retención aislada corresponde a reposo sin excitación, alrededor de un equilibrio. El lazo acoplado puede aportar transitorios o forzamiento. |
| Cómo se acota la inferencia | Soporte universal [−1/3,1/3], alfa total exacto 1/20, cota instrumental, prueba de dependencia y asignación por bloque bajo cinco firmas. | La potencia usa una familia piloto simétrica de dos puntos. Una cota amplia a n realizable puede dejar el protocolo inconcluso aunque las medias difieran. |

La saturación suave y la proyección dura no son idénticas. Sea `softplusτ(x)=τ·log(1+exp(x/τ))`. El error `softplusτ(x)−max(x,0)` pertenece a [0,τ log 2]. Por lo tanto, para la diferencia de dos *softplus* que define la saturación, la discrepancia escalar respecto al clip es ≤τ log 2 antes de realimentar. Para τ=0,003 V la cota de un paso es 0,00207944 V. Lejos de los dos bordes el error decrece exponencialmente. El umbral de homotopía caracteriza proximidad de parámetros. La decisión estadística conserva la pérdida y el intervalo de ese rival.

Para el rival contractivo, el jacobiano de la actualización en la variable m con x, y, p y u fijados tiene norma infinito acotada por `max(α)+r|β|‖wₘ‖₁≤0,989`. La compuerta `tanh` y la saturación suave tienen derivada de módulo ≤1. Dos memorias que reciben el mismo camino del sensor pierden al menos el 93,56 % de su discrepancia inicial entre T=8 y T=256. Esa es una desigualdad condicional. En la planta acoplada, una diferencia de memoria puede cambiar x y el camino posterior de y. La lectura y los otros estados también pueden transportar información. Por eso la desigualdad motiva la intervención D y la comparación observable depende de las trayectorias y los intervalos.

## Registro previo a la reserva

El prerregistro inicial fue `2e6f91bfc44d95c2de3d2273f29a3f74833d9ec8` y el registro posterior de diagnóstico y enmienda `7cbaca34e0963181f26baf6967a985c60b579d8b`. Los intentos de ajuste que motivaron la enmienda quedaron en directorios de entrenamiento fuera del repositorio. Se ejecutó una prueba física de geometría que inspeccionó las cotas del generador y el camino de sensor, sin puntuar el contraste de potencia con rivales.

En la primera validación, C1 rechazó a la GRU con NRMSE 0,000290689383 frente a 0,000254948771 de ARX. S rechazó al gated contractivo a horizonte largo, 0,009429339178 frente a 0,002950763823. C2 calificó esa primera batería. La segunda batería conservó la evaluación larga y añadió competencia corta. Sus bloqueos crudos fueron `BLOCKED_WEAK_MEMORY_RIVAL` en S para GRU, en C1 para gated contractivo y en C2 para gated contractivo. La variante diferencial de C1 también se exploró exclusivamente en ajuste y validación. Quedó registrado un bloqueo inicial de GRU con 0,008591809952 frente a 0,007307656042. La revisión documentó el peso de ajuste y mantuvo intactos los tres umbrales de calidad.

El software de custodia se probó con un espacio de semillas separado. En la prueba de integración sintética C2 se firmaron las cinco fases y se reprodujeron 27 archivos byte a byte. La adjudicación autenticada de ese fixture fue `NO_DISTINCTIVE_ADVANTAGE_OVER_TRAINED_CLOSED_LOOP_RIVAL`, con `RIVAL_MATCHES_OR_EXCEEDS_QICN`. Su resultado tiene SHA-256 `b8f9a48bc7f21e0de2d6ffb2ee80a3f89a296652d22700490e7ff574bcac4d45`. Su espacio de semillas queda fuera de la corrida oficial.

La ponderación adicional de la batería corta también terminó con `BLOCKED_WEAK_MEMORY_RIVAL` en los tres regímenes. La tabla recoge el mejor NRMSE corto entre los arranques convergidos del rival que bloqueó cada régimen.

| Régimen | Rival observado | NRMSE del rival | NRMSE de ARX | Semilla | Peso corto |
| --- | --- | ---: | ---: | ---: | ---: |
| S | `R_gru_closed` | 0,008786767085 | 0,006865404792 | 911 | 16 |
| C1 | `R_gru_closed` | 0,008249122979 | 0,007307656042 | 911 | 16 |
| C2 | `R_gated_contractive` | 0,029658092866 | 0,025690625330 | 911 | 4 |

El commit `26d3897300d7a1841ec0deaedd3beb0fc5e34d28` registra la GRU con peso independiente para el sensor anterior y el retorno a la batería larga original de C2. Se limitó la hipótesis de la enmienda a la capacidad de pronóstico en validación. La comprobación del adjunto con diferencias centrales, incluyendo ambas variantes de la GRU, produjo estos máximos absolutos.

| Familia | Error máximo absoluto |
| --- | ---: |
| `R_leaky_free` | 3,2572391710 × 10⁻¹² |
| `R_gru_closed` | 3,0866420802 × 10⁻¹² |
| `R_gated_contractive` | 2,1172509735 × 10⁻¹² |
| `R_gated_homotopy` | 2,6652638497 × 10⁻¹² |

Los cuatro controles de software se ejecutaron sobre fixtures aislados y devolvieron código 2. Los controles científicos de C1 y C2 requieren además la cadena firmada y la readjudicación del resultado oficial.

| Control aislado | Veredicto crudo | SHA-256 de la salida |
| --- | --- | --- |
| Presupuesto excedido | `BLOCKED_MEMORY_RIVAL_BUDGET` | `50a19f9288df35175a9ecc02abfc95b10ce3028e7d3fd9d1add8f50b863e0785` |
| Lectura distinta por horizonte | `BLOCKED_HOLDOUT_LEAK_OR_HORIZON_RESCALING` | `7cee2edb8260b62acbadf9c47440ec6c371458d53b5c694d1fa1479d233b04ff` |
| Rival que empata a la planta sin memoria | `BLOCKED_WEAK_MEMORY_RIVAL` | `f0827ffc817e0567a2011239ee78d439f8cb12d46a33197df7019db8a9e43c8a` |
| Alfa excedido | `BLOCKED_ALPHA_FAMILY_OVERFLOW` | `82a660cfe249171ca6f054bedaf3ce28bc500a7c3de4dc2baff8d35d83a4ac2e` |

## Regresión aislada del núcleo y de los pasos previos

La copia aislada conservó los bytes del árbol fuente. Los SHA-256 corresponden a las salidas completas de cada verificador. Las salidas del núcleo y de los bancos conservan `external_support_certified=false`. Camino A y Paso 4B declaran también `external_holdout_used=false`.

| Compuerta | Código | SHA-256 de la salida |
| --- | ---: | --- |
| Conservación SHA-256 | 0 | `4162d3badacb9d1a6d4d2c9e26db9f7a339b51dfffa882e465aacbb411f63a5f` |
| `verify-canonical-integrity.cjs` | 0 | `5c2350918feeb981da4c56442874bde602a389614b8295df26ef3a1b5b265e58` |
| `verify-claim-registry.cjs` | 0 | `656e299fc79937032b34bf36a1c24655fce778f52f0fd6c407068839adb502df` |
| `verify-canonical-release.cjs` | 0 | `3c9639936a2c284e1cc66e2a1f978e22381393151a5185d91570407e13273e0f` |
| `verify:v1` | 0 | `2773b30c2372a6652453fe62ab29be23009ef8e3b2ff8446e0884da5d7b15154` |
| `verify:v2` | 0 | `6388000ec971af8107b97402c861f9a1345642373e66e5014ff66b4d5dc82da8` |
| `verify:hygiene` | 0 | `26ff3f7bdd279e40263a54b6878a040df277ecaec7332302634f5a755522a9a6` |
| `test:hygiene` | 0 | `f1eb2f6caa102701fcbd55ba2e2aec989782f44f78e46cb72bab2466f144ad01` |
| `verify:camino-a` | 0 | `ae80e158e5f21321fa6f32483087707ac530102d12bfad937d4c0ac1ef3a61d7` |
| `verify:paso4b` | 0 | `6670fc1ee5d5cdfadb659b81dbf80d22a2f284c7bfa0ed188fbcb218082ad7d3` |
| `verify:memory-rival` | 0 | `2d0c7059e69e8f90d999efa67e121352846291b27ec7b04ab25cff8ea4568b0c` |

La conservación produjo `PRESERVATION_SHA256_EXACT` en 383 rutas, incluidos 13 archivos del evaluador y tres manifiestos de Paso 4A. `verify:v2` auditó 59 declaraciones de Lean con cero axiomas adicionales. Camino A produjo `PASS` de software con 5/5 rechazos esperados y mantuvo `NO_DISTINCTIVE_ADVANTAGE_OVER_TRAINED_CLOSED_LOOP_RIVAL` en A y A-OOD. Paso 4B produjo `PASS` de software con 24/24 rechazos esperados y la suite de rivales de memoria produjo `PASS` con 27/27.

Paso 4B mantuvo `INTERNAL_DRY_RUN_DISTINCTIVE_VS_MEMORY_RIVAL` en A autónomo y conjunto. La regresión de rivales conservó ese veredicto en A y `INCONCLUSIVE_NO_DISTINCTIVE_ADVANTAGE_OVER_MEMORY_RIVAL` en B autónomo. Los modos conjuntos conservaron `TECHNICAL_GATES_CLEAR_INTERNAL_DRY_RUN` en el kit heredado.

Los veredictos históricos congelados son v26 `INTERNAL_DIAGNOSTIC_PASS_SYNTHETIC_ONLY`, v27/v28/v30 `BLOCKED_MULTIPLE_GATES` y v31 `BLOCKED_FOUNDATION_FIRST_GATES`. Se conservaron `cn3_erased_history=false`, `H4=-0.45` y 16 objetivos `EMPIRICAL_OR_PROTOCOL_BOUNDED`. [Paso 5](../../v2-foundations/PASO_5_V2_FOUNDATIONS_2026-11-27/EJECUCION.md)

## Resultado científico

S obtuvo `NO_DISTINCTIVE_ADVANTAGE_OVER_TRAINED_CLOSED_LOOP_RIVAL` con `QICN_LOWER_MEAN_NRMSE`. El contraste combinado fue 0,00122076429 frente a un margen de 0,004. Separó individualmente en diagnóstico al rival de contracción acotada, con intervalo combinado [0,02646103,0,05766140]. Los otros tres rivales quedaron sin separación individual. La GRU fue el mejor rival de media en D y el leaky libre en R y D+R. En el leaky libre entrenado para S, las retenciones fueron 0,9999971241 y 0,9923242928. Su candidato depende también de la realimentación de la lectura. Por eso esos dos parámetros por sí solos carecen de una garantía de contracción global. La intervención D sí distingue el caso con contracción acotada, pero la retención libre produce una alternativa cercana en el protocolo ensayado.

C1 y C2 produjeron `NO_DISTINCTIVE_ADVANTAGE_OVER_TRAINED_CLOSED_LOOP_RIVAL` con `RIVAL_MATCHES_OR_EXCEEDS_QICN`. Sus intervalos combinados fueron [−0,08903954,0,00335075] y [−0,03196902,−0,00088265]. En C1, el gated contractivo alcanzó NRMSE combinado 0,00000591 frente a 0,04285030 de QICN. En C2, la GRU alcanzó 0,00020512 frente a 0,01663095. El cambio de verdad favoreció a los mecanismos alternativos que el protocolo debía detectar.

El homotópico potencial recibió `HOMOTOPY_CRITERION_NOT_MET` en los tres regímenes y sus pérdidas se conservaron en la adjudicación. En S y C1, al menos uno de los α quedó por debajo de 0,998. En C2 los dos α superaron ese valor, con `|β|=0,0171226463`, superior al umbral 0,010.

Los cinco contrastes de intervención pasaron en S y C2 según sus umbrales operativos. En C1 solo pasaron las dos equivalencias. La intervención sobre la memoria del simulador demuestra sensibilidad a ese estado bajo la ecuación especificada. La evidencia de S apoya una comparación restringida frente a contracción acotada. La atribución única al *stop* frente a mecanismos recurrentes libres sigue sin establecerse, con `external_support_certified=false` y `external_holdout_used=false`.

## Operación

Desde la carpeta interna se puede ejecutar la compuerta con un directorio nuevo y aislado. Se usan Python y NumPy con un hilo de BLAS.

```text
npm run verify:opcion1 -- --output <directorio-aislado>
```

El flujo normal entrena, verifica la calificación, calcula la potencia antes de la reserva y ejecuta los tres escenarios. También acepta `--prepared-fits <expediente-verificado>` si el expediente contiene las huellas del modelo y de los programas de entrenamiento, los tres recibos de ajuste y sus códigos de salida. La primera salida formal se compara con una repetición sobre las mismas unidades sintéticas, con fit, calendario y material de fixture idénticos. El segundo pase es una comprobación de reproducibilidad de software. El almacenamiento de custodia se mantiene fuera de la vista ciega.

La implementación utilizada fue el commit `ff9c80f52afbaf90526805e06ca7ed5b76566978`. La corrida oficial usó `--prepared-fits` con el ajuste de ese mismo código en tres procesos aislados del árbol de trabajo. La compuerta cotejó las huellas de programas y modelo y verificó los tres recibos terminales antes de producir planes. Los planes y pesos de los tres regímenes se congelaron antes de generar las reservas. El mapa `reproducibility.json` conserva la huella de cada uno de los 81 archivos que se compararon con la repetición.

| Recibo o programa congelado | SHA-256 |
| --- | --- |
| `SHA256_PRE.json` | `48aa50a1cd9892c717d945954402eb399d7b6e4442de6319d9ef74f78dd47136` |
| Modelo nominal, serialización canónica | `1ac3c3dcc87177c4739098f2b256017c238c72741198ab8f77a83b3a87bb995b` |
| `freeze-before-reserve.json` | `fd7361c7fb7a23ccb9670e05d754a9bf98b7e1833bdd1fe876a906ed28cf71da` |
| Ajuste y plan S | `edc5889fc0943ebdd810f88d7ecc3a52d319170a432f456e01eef4631ddbf31e` |
| Ajuste y plan C1 | `e2f0e48f2ead53d08c636d291324ee6923a561f655d134a4cf92239a28b63537` |
| Ajuste y plan C2 | `dd294537bf6de90254a00bb96d0eac0eec8ff45e43872089d7c8793cca86474f` |
| `suite-summary.json` | `6fb3cafdacfcd0a79a3e7485331420f979458d18ef453f01bee1a77eba5a555d` |
| `reproducibility.json` | `8f8a7dbd60fb1ed185fc9c22ef1b89493a1371e03430a7e4b5cfb4610a00f590` |
| `opcion1_models.py` | `378705a3a42395a242ee3cf0c31ff062648a9693797c38d96f4e817ec6127c37` |
| `opcion1_design.py` | `1bf1d8eb852f71d172dc2eefda4196d6e49bb5cb957363ed1a7bedc2b46319b3` |
| `opcion1_fit.py` | `c092351158bef82fc4baafbb4830ca6becfe700fc3677ba6b17f4f3f71f64a8b` |
| `opcion1_protocol.py` | `052aca5483eff5f12558789ac76ac0b42cf1b2ab30d418ffaea0335e622fd600` |
| `opcion1_campaign.cjs` | `9d5132ec2062054359db09512613908a90abb27f5486dabe630dbf774e8df6d2` |
| `verify_opcion1.cjs` | `12b6903d6cce9ad431f44c3deb9ce42c71b68b08c8b70b3569cd51b876f76a4f` |
| `custody.cjs` | `a5d5d42bf320e7d4f8d62139a4ad637433706f8e923204f34df02c2f9608a037` |
| `memory_rivals.py` | `f5e3c1e0ccf0c6aa94de131961f9f4e16ac8dc9e3cf83085f5e650b3d2343471` |
| `trained_closed_loop_rivals.py` | `cab0d8214e85938d8122a9a91ac943824a199c174538ac6864b7667267f9e088` |
| `analysis.py` | `31d13479798312b47fba9c17479500ce1516db5ec528ce7e6e7bf85a7d4a4956` |
| `empirical_bernstein.py` | `0d2224ce151686698799114d45f437faafa627a559e30a44e55fd1d469b2f1e4` |

## Conservación posterior

La verificación del árbol de trabajo y la de una copia aislada nueva produjeron el mismo recibo `PRESERVATION_SHA256_EXACT`. Coincidieron las 383 rutas, los 13 archivos del evaluador y los tres manifiestos de Paso 4A. SHA-256 del recibo `ca490edb17fce0719e3e59736473299dcca38785fdfed3f5b0ef77f96345506c`. Las referencias comprobadas fueron `main=58d8630bdbfbc160c7fb393d54cb8d3d58a9a202` y `exp/paso-4a-external-benchmarks=0b8bb37ab6c726d59c28f4ab64b0b9d7b590167d`.

Una repetición de la conservación sobre la copia ya usada para la regresión devolvió código 2, `BLOCKED_PRESERVATION_SHA256`, por `docs/reports/SESSION_ZERO_SYNTHETIC_FIXTURE_ADJUDICATION_v31.json`. La suite heredada regeneró ese recibo dentro de la copia de pruebas. SHA-256 de la salida bloqueante `f422c8832e48b10b4e60ba47504969409911d82710118943f48678459b409284`. La copia de regresión queda como evidencia del incidente. La comprobación posterior se hizo desde una copia nueva de los bytes del árbol de trabajo.

## Recibo de la compuerta de Opción 1

Salida del proceso `0`, SHA-256 de la salida `c0906f535d09ee89c34ecedb55ba9c8e84a42de91a28860b375f561b180cf0ca`.
El veredicto de software fue `PASS`. Se reprodujeron 81 archivos byte a byte. SHA-256 del mapa de reproducción `7391677b59c67f77c4411bf73a3ab4f79e1c8b5cac1a9b7da2c4897382b0ebfc`.

| Control | Código | Veredicto crudo | SHA-256 |
| --- | --- | --- | --- |
| nc_o1_budget_exceeded | 2 | BLOCKED_MEMORY_RIVAL_BUDGET | 50a19f9288df35175a9ecc02abfc95b10ce3028e7d3fd9d1add8f50b863e0785 |
| nc_o1_horizon_or_speed_rescaling_leak | 2 | BLOCKED_HOLDOUT_LEAK_OR_HORIZON_RESCALING | 7cee2edb8260b62acbadf9c47440ec6c371458d53b5c694d1fa1479d233b04ff |
| nc_o1_weak_rival_fails_linear_no_memory | 2 | BLOCKED_WEAK_MEMORY_RIVAL | 2e92705a9edf337403935dc1432c9386ce4a1d51293de3448be70a9045a474a0 |
| nc_o1_alpha_family_overflow | 2 | BLOCKED_ALPHA_FAMILY_OVERFLOW | 82a660cfe249171ca6f054bedaf3ce28bc500a7c3de4dc2baff8d35d83a4ac2e |
| nc_o1_regime_c1_leaky_truth_blocks_qicn | 2 | NO_DISTINCTIVE_ADVANTAGE_OVER_TRAINED_CLOSED_LOOP_RIVAL | ea782a1ba821326e871c7872ca73759aa878097aca436af180192e9f56e1d6f4 |
| nc_o1_regime_c2_gru_truth_blocks_qicn | 2 | NO_DISTINCTIVE_ADVANTAGE_OVER_TRAINED_CLOSED_LOOP_RIVAL | 5271515d326f08579ad8ecd75437908773ac8e69555221bd2c2cd52e5d3f909a |

### Régimen S

Piloto disjunto de 24 bloques con `RESOURCE_CEILING_DIAGNOSTIC`. Tamaño congelado **768**. Secuencia física de 7:02:24 más preparación. Cota instrumental normalizada `1.9483668562488983e-05`.

| Protocolo | Media piloto | Desviación máxima | n mínima con varianza cero | Potencia en n congelada |
| --- | --- | --- | --- | --- |
| D | 0.00012338789134742157 | 0.0002122230572635878 | — | 0 |
| R | 0.0019347116373979432 | 0.00023276191825554924 | — | 0 |
| D_plus_R | 0.0012146063801617341 | 0.00028742224031837356 | — | 0 |

| Modelo | Ley | Semilla | Peso corto | Pasos | Objetivo inicial | Objetivo final | Gradiente final ∞ | Movimiento recurrente | Retención | Realimentación β | NRMSE de calificación | NRMSE largo interno | VR | Razón de varianzas | ARX | MEAN | Planta sin memoria | Costo aritmética/comparación/elementales |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| QICN | QICN | 101 | 1 | 0 | — | — | — | 0 | 1 | — | 3.879887466342367e-06 | 3.750521089154345e-06 | 0.9999999942352564 | 1.0000006664207537 | 0.0068654047917259455 | 0.04561338467344348 | 0.04531868488298999 | 80/8/0 |
| R_leaky_free | R_leaky_free | 101 | 1 | 121 | 0.006506854097128094 | 4.3133794829486416e-05 | 1.550502421238853e-06 | 11.41618147780236 | [0.9999971241101571, 0.992324292815918] | — | 0.002548541817820371 | 0.0006992753011433986 | 0.996349259533352 | 0.9948321377476641 | 0.0068654047917259455 | 0.04561338467344348 | 0.04531868488298999 | 140/8/4 |
| R_gru_closed | GRU_WITH_PREVIOUS_SENSOR | 911 | 1 | 99 | 0.0026666724862450236 | 0.0002983067514219149 | 7.70732315301765e-06 | 12.511652008228378 | 0.3812631581273702 | — | 0.006856819963061672 | 0.0021593445676525136 | 0.978244837203678 | 0.9850995274060692 | 0.0068654047917259455 | 0.04561338467344348 | 0.04531868488298999 | 175/8/6 |
| R_gated_contractive | R_gated_contractive | 271 | 1 | 30 | 0.003808799801931167 | 0.0022999048439072208 | 3.667550123400193e-05 | 31.759907822686987 | [0.9849999999839956, 0.9849996001875463] | 0.012691837283372477 | 0.0029572954354365314 | 0.014987056865907362 | 0.9962635166353612 | 1.0290963354144653 | 0.0068654047917259455 | 0.04561338467344348 | 0.04531868488298999 | 180/8/10 |
| R_gated_homotopy | R_gated_homotopy | 271 | 1 | 140 | 0.003863707077443938 | 8.272103825294716e-06 | 1.3937742582046865e-06 | 0.15288193239383835 | [0.9780323644766162, 0.9810009834469716] | 0.07479340765167125 | 0.0008229596586541218 | 0.0006235329595493007 | 0.999332570157518 | 1.0028884367634634 | 0.0068654047917259455 | 0.04561338467344348 | 0.04531868488298999 | 160/8/7 |

Veredicto `NO_DISTINCTIVE_ADVANTAGE_OVER_TRAINED_CLOSED_LOOP_RIVAL`. Ranking `QICN_LOWER_MEAN_NRMSE`. Rivales con media combinada igual o menor `[]`. Clasificación del rival H `HOMOTOPY_CRITERION_NOT_MET`.
SHA-256 del resultado `5aea8003ba63c76dfc2dd18f338085b0419d5713d1c26017ec857d32023584ae` y de la cabeza Ed25519 `204650416d023dd22c0dc97bd3d132c3f86ae772c79460346eb9a128594ae3db`.

| Modelo | D | R | D_plus_R | D 8 | D 32 | D 128 | D 256 | R 1x | R 4x |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| QICN | 3.8057343373526124e-06 | 3.7808761924606658e-06 | 3.7933052649066393e-06 | 3.6800127310605777e-06 | 3.690887996540588e-06 | 3.709746384714762e-06 | 3.6693706555717023e-06 | 3.8068908374631335e-06 | 3.7548615474581976e-06 |
| R_leaky_free | 0.0005186710889757955 | 0.0019304441037055354 | 0.0012245575963406655 | 0.0005708627879052288 | 0.0005265444121814771 | 0.0004363691850098465 | 0.00040793440412803284 | 0.0019895165970816244 | 0.0018713716103294466 |
| R_gru_closed | 0.0001579774827972441 | 0.005428891437797617 | 0.00279343446029743 | 0.00015880772238735538 | 0.00015776879875848202 | 0.00015750735121413883 | 0.00015765500742711115 | 0.005531344530908105 | 0.005326438344687128 |
| R_gated_contractive | 0.048869206752080875 | 0.03526081577024008 | 0.042065011261160475 | 0.026346282009333172 | 0.036188876285994986 | 0.05717341948664503 | 0.06541729466052425 | 0.0324276451770368 | 0.03809398636344336 |
| R_gated_homotopy | 0.0015780925040621656 | 0.0013924567151322473 | 0.0014852746095972062 | 0.0018164049566168291 | 0.0014865015955897118 | 0.00012689393299467508 | 0.0020956158718716633 | 0.0018169534706731398 | 0.0009679599595913546 |
| ARX | 0.02581898121783624 | 0.01609553644074938 | 0.020957258829292807 | 0.004584222969226877 | 0.0029066846659327856 | 0.02583629806923167 | 0.04436150020015301 | 0.014441127848148452 | 0.017749945033350305 |
| LINEAR_NO_MEMORY | 0.06741206619304298 | 0.06081105187459392 | 0.06411155903381845 | 0.0674120351118763 | 0.06741212962263458 | 0.06741192953159245 | 0.06741217039244203 | 0.06081104185510955 | 0.06081106189407829 |
| MEAN | 0.06734064115408113 | 0.06994603730843171 | 0.06864333923125641 | 0.06734061007272558 | 0.06734070458355754 | 0.06734050449249251 | 0.06734074535327313 | 0.06994607784926289 | 0.06994599676760054 |

Intervalos confirmatorios con alfa exacto individual 1/480.

| Contraste | Media | Varianza | Radio EB | Penalización | Inferior EB | Superior EB | p serial |
| --- | --- | --- | --- | --- | --- | --- | --- |
| D | 0.00014694078179463966 | 8.313294829688072e-09 | 0.015345420684687878 | 3.8967337124977966e-05 | -0.015237447240018217 | 0.015531328803607495 | 0.61 |
| D_plus_R | 0.0012207642910757588 | 1.6547165738206414e-08 | 0.015350676597607998 | 3.8967337124977966e-05 | -0.014168879643657218 | 0.016610408225808736 | 0.744 |
| R | 0.001926663227513075 | 1.1033152502776616e-08 | 0.015347365637940749 | 3.8967337124977966e-05 | -0.013459669747552652 | 0.0173129962025788 | 0.626 |
| erasure_drop | 0.07180404420045217 | 3.861485479264266e-07 | 0.015419818968067368 | 3.8967337124977966e-05 | 0.05634525789525983 | 0.08726283050564451 | 0.83 |
| off_target_equivalence | 1.9957696463595453e-05 | 6.175911818834836e-12 | 0.01533297603437681 | 3.8967337124977966e-05 | -0.015351985675038192 | 0.015391901067965385 | 0.175 |
| plasticity_off_erasure_drop | 0.07180388469874745 | 3.862180583525388e-07 | 0.015419826815377307 | 3.8967337124977966e-05 | 0.05634509054624517 | 0.08726267885124973 | 0.828 |
| sham_equivalence | 9.782815390305534e-09 | 2.2852150148365285e-12 | 0.01533283944742758 | 3.8967337124977966e-05 | -0.015371797001737167 | 0.01537181656736795 | 0.795 |
| transplant_gain | 0.07180407083208018 | 3.8606195512752176e-07 | 0.01541980919127201 | 3.8967337124977966e-05 | 0.056345294303683194 | 0.08726284736047717 | 0.827 |

Intervalos diagnósticos de diferencias individuales.

| Contraste | Media | Varianza | Radio EB | Penalización | Inferior EB | Superior EB | p serial |
| --- | --- | --- | --- | --- | --- | --- | --- |
| D · R_gated_contractive | 0.048865401017743525 | 2.843018666159703e-06 | 0.015569212471642307 | 3.8967337124977966e-05 | 0.03325722120897624 | 0.06447358082651082 | — |
| D · R_gated_homotopy | 0.001574286769724813 | 1.2627204836975127e-09 | 0.01533761332521144 | 3.8967337124977966e-05 | -0.013802293892611605 | 0.016950867432061232 | — |
| D · R_gru_closed | 0.00015417174845989146 | 9.485059887520984e-09 | 0.015346292589135698 | 3.8967337124977966e-05 | -0.015231088177800785 | 0.015539431674720567 | — |
| D · R_leaky_free | 0.0005148653546384429 | 7.17419613454015e-08 | 0.015370209712253776 | 3.8967337124977966e-05 | -0.01489431169474031 | 0.015924042404017198 | — |
| D_plus_R · R_gated_contractive | 0.042061217955895576 | 2.654085019507844e-06 | 0.015561216171303752 | 3.8967337124977966e-05 | 0.026461034447466846 | 0.0576614014643243 | — |
| D_plus_R · R_gated_homotopy | 0.0014814813043322998 | 5.265479680966454e-10 | 0.015335847046031963 | 3.8967337124977966e-05 | -0.01389333307882464 | 0.01685629568748924 | — |
| D_plus_R · R_gru_closed | 0.0027896411550325235 | 1.2312535856857393e-08 | 0.01534819671859376 | 3.8967337124977966e-05 | -0.012597522900686215 | 0.01817680521075126 | — |
| D_plus_R · R_leaky_free | 0.0012207642910757588 | 1.6547165738206414e-08 | 0.015350676597607998 | 3.8967337124977966e-05 | -0.014168879643657218 | 0.016610408225808736 | — |
| R · R_gated_contractive | 0.03525703489404762 | 2.4721873547977283e-06 | 0.015553243988166288 | 3.8967337124977966e-05 | 0.019664823568756356 | 0.05084924621933888 | — |
| R · R_gated_homotopy | 0.0013886758389397866 | 4.287672692933597e-09 | 0.015341815071354617 | 3.8967337124977966e-05 | -0.013992106569539808 | 0.01676945824741938 | — |
| R · R_gru_closed | 0.005425110561605156 | 2.5512424062048015e-08 | 0.015355038968224655 | 3.8967337124977966e-05 | -0.009968895743744478 | 0.020819116866954788 | — |
| R · R_leaky_free | 0.001926663227513075 | 1.1033152502776616e-08 | 0.015347365637940749 | 3.8967337124977966e-05 | -0.013459669747552652 | 0.0173129962025788 | — |

| Protocolo | ε máxima compatible con ventaja | Equivalente en RMS V | ε usada |
| --- | --- | --- | --- |
| D | -0.009599239951446618 | -0.028797719854339855 | 1.9483668562488983e-05 |
| R | -0.008710351205213837 | -0.02613105361564151 | 1.9483668562488983e-05 |
| D_plus_R | -0.00906495615326612 | -0.027194868459798356 | 1.9483668562488983e-05 |

### Régimen C1

Piloto disjunto de 24 bloques con `POWER_TARGET_ON_GRID`. Tamaño congelado **256**. Secuencia física de 2:20:48 más preparación. Cota instrumental normalizada `1.946694764703908e-05`.

| Protocolo | Media piloto | Desviación máxima | n mínima con varianza cero | Potencia en n congelada |
| --- | --- | --- | --- | --- |
| D | -0.04651347503287374 | 0.0002369453776829844 | 234 | 1 |
| R | -0.03920631905258272 | 0.00018233243218770262 | 274 | 0 |
| D_plus_R | -0.042859897042728225 | 0.00020515788328918233 | 253 | 1 |

| Modelo | Ley | Semilla | Peso corto | Pasos | Objetivo inicial | Objetivo final | Gradiente final ∞ | Movimiento recurrente | Retención | Realimentación β | NRMSE de calificación | NRMSE largo interno | VR | Razón de varianzas | ARX | MEAN | Planta sin memoria | Costo aritmética/comparación/elementales |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| QICN | QICN | 101 | 16 | 0 | — | — | — | 0 | 1 | — | 0.0025930337372150336 | 0.01658446029802013 | 0.9948293841954146 | 0.9852660975718961 | 0.0073076560415226005 | 0.03428186833702136 | 0.03305609968601693 | 80/8/0 |
| R_leaky_free | R_leaky_free | 101 | 1 | 89 | 0.0016355449792231182 | 2.4143496601915906e-05 | 1.5582635172791654e-06 | 2.0663045494352654 | [0.9805087905525598, 0.9698271580977734] | — | 0.0023451147018577496 | 0.00029757335707802896 | 0.995787008270935 | 0.9936262588887844 | 0.0073076560415226005 | 0.03428186833702136 | 0.03305609968601693 | 140/8/4 |
| R_gru_closed | GRU_WITH_PREVIOUS_SENSOR | 911 | 1 | 276 | 0.003150939574495563 | 0.00017762095780615426 | 2.8033381461066084e-06 | 13.147588373954648 | 0.8075427150832042 | — | 0.004941348369918207 | 0.0025704218254922876 | 0.9811292065882405 | 0.8655218393585852 | 0.0073076560415226005 | 0.03428186833702136 | 0.03305609968601693 | 175/8/6 |
| R_gated_contractive | R_gated_contractive | 101 | 1 | 59 | 0.0008141887259499502 | 3.060604390873604e-09 | 6.93493458799588e-07 | 2.998925356611743 | [0.9790272024598752, 0.9789842668334534] | 0.003509561249253262 | 2.3431263540676078e-05 | 4.675765700574082e-06 | 0.9999988708143508 | 1.000097510267357 | 0.0073076560415226005 | 0.03428186833702136 | 0.03305609968601693 | 180/8/10 |
| R_gated_homotopy | R_gated_homotopy | 271 | 1 | 17 | 4.1225822192775097e-07 | 1.1462871444994466e-08 | 9.738162521057605e-07 | 0.0020172583326509377 | [0.9796853980858611, 0.9789149682775699] | 0.0019867569314227173 | 4.821994465978155e-05 | 5.950911147277033e-06 | 0.9999979098217292 | 1.0002597880611452 | 0.0073076560415226005 | 0.03428186833702136 | 0.03305609968601693 | 160/8/7 |

Veredicto `NO_DISTINCTIVE_ADVANTAGE_OVER_TRAINED_CLOSED_LOOP_RIVAL`. Ranking `RIVAL_MATCHES_OR_EXCEEDS_QICN`. Rivales con media combinada igual o menor `['R_leaky_free', 'R_gru_closed', 'R_gated_contractive', 'R_gated_homotopy']`. Clasificación del rival H `HOMOTOPY_CRITERION_NOT_MET`.
SHA-256 del resultado `e7b4c7307737ca8d055afbf4bf8b7dd3b25aaa47653da975abb9e03a5ce53188` y de la cabeza Ed25519 `5199c8ba935dc5f0ecca59a4a2e28a87defc0c4334bc1cf67186c781b5e658b7`.

| Modelo | D | R | D_plus_R | D 8 | D 32 | D 128 | D 256 | R 1x | R 4x |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| QICN | 0.04649956858818254 | 0.039201032826877716 | 0.042850300707530126 | 0.032662873369844164 | 0.04142215157585711 | 0.05326192735650531 | 0.05503946389010141 | 0.036742893920537756 | 0.04165917173321767 |
| R_leaky_free | 9.772702909372334e-05 | 0.0008215888723537933 | 0.0004596579507237583 | 0.00011680303170006213 | 6.413626610050305e-05 | 0.00012408602575692958 | 3.637717366591472e-05 | 0.0007711117150006837 | 0.0008720660297069031 |
| R_gru_closed | 0.002091717729547613 | 0.0038598409159452574 | 0.0029757793227464355 | 0.0005541538843688488 | 0.0026999374262731118 | 0.0029906825837410157 | 0.0009052636274058273 | 0.003495220683741474 | 0.0042244611481490404 |
| R_gated_contractive | 4.080973574108489e-06 | 7.732060781725978e-06 | 5.906517177917233e-06 | 3.747058840391757e-06 | 4.23125982367196e-06 | 3.88578065225503e-06 | 3.82309951685391e-06 | 6.458614529658074e-06 | 9.00550703379388e-06 |
| R_gated_homotopy | 5.7913944063800175e-06 | 1.4249087618282001e-05 | 1.0020241012331009e-05 | 8.021449626326226e-06 | 5.5251848905405486e-06 | 3.932518167618391e-06 | 3.737565568985074e-06 | 1.4527967840706236e-05 | 1.3970207395857768e-05 |
| ARX | 0.0024095900167114418 | 0.012082263576940892 | 0.0072459267968261664 | 0.0019274370405216019 | 0.004165125875638541 | 0.00145731943179199 | 0.00012191972591834064 | 0.011013100623939127 | 0.013151426529942657 |
| LINEAR_NO_MEMORY | 0.013269073484778945 | 0.017530527496509546 | 0.015399800490644246 | 0.022566872703094192 | 0.013804822709543927 | 0.0019627696996148236 | 0.0005513787305810844 | 0.01936129557141392 | 0.01569975942160517 |
| MEAN | 0.013296574650208207 | 0.027010180555712936 | 0.02015337760296057 | 0.0225939659562041 | 0.013831917764461316 | 0.0019899026594809217 | 0.0008666524569691852 | 0.02907106633483186 | 0.024949294776594008 |

Intervalos confirmatorios con alfa exacto individual 1/480.

| Contraste | Media | Varianza | Radio EB | Penalización | Inferior EB | Superior EB | p serial |
| --- | --- | --- | --- | --- | --- | --- | --- |
| D | -0.046495487614608436 | 2.5972379872602348e-08 | 0.04615730435287287 | 3.893389529407816e-05 | -0.09269172586277538 | -0.0002992493664414845 | 0.418 |
| D_plus_R | -0.04284439419035221 | 2.4541963380046138e-08 | 0.046156210542788935 | 3.893389529407816e-05 | -0.08903953862843522 | 0.003350750247730806 | 0.422 |
| R | -0.039193300766095986 | 2.379758380422907e-08 | 0.04615562870856934 | 3.893389529407816e-05 | -0.0853878633699594 | 0.007001261837767432 | 0.42 |
| erasure_drop | 0.05003325816645678 | 2.89097943644645e-07 | 0.04624880936753259 | 3.893389529407816e-05 | 0.0037455149036301153 | 0.09632100142928346 | 0.428 |
| off_target_equivalence | 1.92185460225141e-06 | 4.948795090843337e-10 | 0.046123544310318385 | 3.893389529407816e-05 | -0.04616055635101021 | 0.046164400060214716 | 0.522 |
| plasticity_off_erasure_drop | 0.05003490650421901 | 2.8943925554722614e-07 | 0.04624888648078744 | 3.893389529407816e-05 | 0.003747086128137492 | 0.09632272688030052 | 0.42 |
| sham_equivalence | 4.5469562793938535e-08 | 9.42247494612378e-12 | 0.046118883916237696 | 3.893389529407816e-05 | -0.04615777234196898 | 0.04615786328109457 | 0.436 |
| transplant_gain | 0.05001378147383875 | 1.81845031753857e-07 | 0.04622177350774953 | 3.893389529407816e-05 | 0.0037530740707951444 | 0.09627448887688236 | 0.557 |

Intervalos diagnósticos de diferencias individuales.

| Contraste | Media | Varianza | Radio EB | Penalización | Inferior EB | Superior EB | p serial |
| --- | --- | --- | --- | --- | --- | --- | --- |
| D · R_gated_contractive | -0.046495487614608436 | 2.5972379872602348e-08 | 0.04615730435287287 | 3.893389529407816e-05 | -0.09269172586277538 | -0.0002992493664414845 | — |
| D · R_gated_homotopy | -0.04649377719377616 | 2.5760707424062294e-08 | 0.04615714442495972 | 3.893389529407816e-05 | -0.09268985551402996 | -0.0002976988735223663 | — |
| D · R_gru_closed | -0.044407850858634926 | 1.253785002524042e-08 | 0.04614535049553316 | 3.893389529407816e-05 | -0.09059213524946216 | 0.0017764335321923102 | — |
| D · R_leaky_free | -0.046401841559088816 | 2.345493325821905e-08 | 0.046155357823520496 | 3.893389529407816e-05 | -0.09259613327790339 | -0.0002075498402742421 | — |
| D_plus_R · R_gated_contractive | -0.04284439419035221 | 2.4541963380046138e-08 | 0.046156210542788935 | 3.893389529407816e-05 | -0.08903953862843522 | 0.003350750247730806 | — |
| D_plus_R · R_gated_homotopy | -0.0428402804665178 | 2.437808383965857e-08 | 0.0461560832144308 | 3.893389529407816e-05 | -0.08903529757624268 | 0.00335473664320708 | — |
| D_plus_R · R_gru_closed | -0.039874521384783694 | 1.5580157184506545e-10 | 0.04612117141398093 | 3.893389529407816e-05 | -0.0860346266940587 | 0.0062855839244913125 | — |
| D_plus_R · R_leaky_free | -0.04239064275680637 | 2.3791273223980593e-08 | 0.04615562373738481 | 3.893389529407816e-05 | -0.08858520038948525 | 0.003803914875872524 | — |
| R · R_gated_contractive | -0.039193300766095986 | 2.379758380422907e-08 | 0.04615562870856934 | 3.893389529407816e-05 | -0.0853878633699594 | 0.007001261837767432 | — |
| R · R_gated_homotopy | -0.039186783739259434 | 2.366935132768514e-08 | 0.04615552756318782 | 3.893389529407816e-05 | -0.08538124519774133 | 0.0070076777192224615 | — |
| R · R_gru_closed | -0.035341191910932455 | 1.13354269404556e-08 | 0.04614401272273515 | 3.893389529407816e-05 | -0.08152413852896168 | 0.01084175470709677 | — |
| R · R_leaky_free | -0.03837944395452392 | 2.5926853382507096e-08 | 0.04615727001076355 | 3.893389529407816e-05 | -0.08457564786058155 | 0.00781675995153371 | — |

| Protocolo | ε máxima compatible con ventaja | Equivalente en RMS V | ε usada |
| --- | --- | --- | --- |
| D | -0.04832639598374065 | -0.14497918795122194 | 1.946694764703908e-05 |
| R | -0.044674464737332664 | -0.134023394211998 | 1.946694764703908e-05 |
| D_plus_R | -0.04650030236657057 | -0.13950090709971172 | 1.946694764703908e-05 |

### Régimen C2

Piloto disjunto de 24 bloques con `POWER_TARGET_ON_GRID`. Tamaño congelado **768**. Secuencia física de 7:02:24 más preparación. Cota instrumental normalizada `1.9323353646962166e-05`.

| Protocolo | Media piloto | Desviación máxima | n mínima con varianza cero | Potencia en n congelada |
| --- | --- | --- | --- | --- |
| D | -0.019997092182154348 | 0.0067467430368493495 | 492 | 1 |
| R | -0.011929900939896371 | 0.00227933546496659 | 742 | 0.9982790323987686 |
| D_plus_R | -0.01596349656102536 | 0.002530528732381243 | 592 | 1 |

| Modelo | Ley | Semilla | Peso corto | Pasos | Objetivo inicial | Objetivo final | Gradiente final ∞ | Movimiento recurrente | Retención | Realimentación β | NRMSE de calificación | NRMSE largo interno | VR | Razón de varianzas | ARX | MEAN | Planta sin memoria | Costo aritmética/comparación/elementales |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| QICN | QICN | 101 | 1 | 0 | — | — | — | 0 | 1 | — | 0.007466862806272049 | 0.007466862806272049 | 0.9716203347703385 | 0.9677385473350736 | 0.008926739155464622 | 0.049580292948293504 | 0.04325400772239378 | 80/8/0 |
| R_leaky_free | R_leaky_free | 101 | 1 | 158 | 0.003163657149883929 | 2.4690254593588144e-05 | 1.893044545808593e-06 | 10.884321425370409 | [0.9878129567701349, 0.9947634006397588] | — | 0.001276103474781392 | 0.001276103474781392 | 0.999136146127378 | 0.9996802721344699 | 0.008926739155464622 | 0.049580292948293504 | 0.04325400772239378 | 140/8/4 |
| R_gru_closed | R_gru_closed | 101 | 1 | 71 | 0.0007462889813410043 | 1.0714859191304143e-07 | 6.469355394923085e-07 | 1.1328877498416707 | 0.9961144485706146 | — | 6.369648166453356e-05 | 6.369648166453356e-05 | 0.9999965517635786 | 0.9999264007380859 | 0.008926739155464622 | 0.049580292948293504 | 0.04325400772239378 | 170/8/6 |
| R_gated_contractive | R_gated_contractive | 271 | 1 | 103 | 0.0026743470193612137 | 0.0022863080306738492 | 2.770557751099568e-05 | 106.60726487432373 | [2.0075257250427533e-21, 0.985] | 0.011897847152686188 | 0.008698759989881876 | 0.008698759989881876 | 0.91580015056463 | 0.9142231771181613 | 0.008926739155464622 | 0.049580292948293504 | 0.04325400772239378 | 180/8/10 |
| R_gated_homotopy | R_gated_homotopy | 271 | 1 | 195 | 0.0027279924792059417 | 0.0008707301542965013 | 2.291992715046334e-05 | 11.0300682723914 | [0.9999438155626232, 0.999998054874451] | 0.017122646264460528 | 0.007711182164627159 | 0.007711182164627159 | 0.9679734084913253 | 0.9676309722973083 | 0.008926739155464622 | 0.049580292948293504 | 0.04325400772239378 | 160/8/7 |

Veredicto `NO_DISTINCTIVE_ADVANTAGE_OVER_TRAINED_CLOSED_LOOP_RIVAL`. Ranking `RIVAL_MATCHES_OR_EXCEEDS_QICN`. Rivales con media combinada igual o menor `['R_leaky_free', 'R_gru_closed']`. Clasificación del rival H `HOMOTOPY_CRITERION_NOT_MET`.
SHA-256 del resultado `e0387886a1f1e654a48b4fb805f5a6c65b8c5b27af168536eb359a02d2a14492` y de la cabeza Ed25519 `39310b1aa2df6d158bf74a15ceed590757f7e7bab6112dfca38652f9955a937b`.

| Modelo | D | R | D_plus_R | D 8 | D 32 | D 128 | D 256 | R 1x | R 4x |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| QICN | 0.02172742262516418 | 0.011534487185955193 | 0.01663095490555969 | 0.029359207308685815 | 0.026563820584413506 | 0.016532583407797414 | 0.005949993237346939 | 0.011148678525744395 | 0.011920295846165994 |
| R_leaky_free | 0.0023002563111455595 | 0.0024184819964228033 | 0.002359369153784181 | 0.0019945991455885014 | 0.0012829554319745656 | 0.002146649439152262 | 0.0026760771712954546 | 0.0031269008743770774 | 0.0017100631184685288 |
| R_gru_closed | 0.00027296279092691025 | 0.00013727639778350086 | 0.00020511959435520557 | 0.00027698824159003176 | 0.00027308491224726193 | 0.0002113768566385906 | 0.00025395309667969757 | 0.00013413398762051698 | 0.00014041880794648476 |
| R_gated_contractive | 0.042879825741979634 | 0.019762701022205228 | 0.031321263382092436 | 0.03280719575331483 | 0.03955020914719583 | 0.04996397418898099 | 0.0470847229832654 | 0.02191873201339255 | 0.017606670031017905 |
| R_gated_homotopy | 0.023195167897510163 | 0.012424344226790139 | 0.01780975606215015 | 0.032312780881886084 | 0.02744307014084006 | 0.017528999020153795 | 0.00654917152932965 | 0.01239636127931554 | 0.01245232717426474 |
| ARX | 0.013445560612636282 | 0.03470780219340511 | 0.024076681403020692 | 0.010160213146415182 | 0.004624827635910775 | 0.011132759145603329 | 0.021267973001593696 | 0.03663141449972356 | 0.03278418988708665 |
| LINEAR_NO_MEMORY | 0.06486527028575666 | 0.02156484237157354 | 0.0432150563286651 | 0.07393846823046742 | 0.07114307534047644 | 0.06111179453559249 | 0.05011220252926361 | 0.02144561987279942 | 0.02168406487034766 |
| MEAN | 0.06505920714862166 | 0.046659309873113404 | 0.05585925851086754 | 0.07407819353252346 | 0.07128280076706346 | 0.061251520507482414 | 0.05025192985651867 | 0.046570741969450984 | 0.046747877776775824 |

Intervalos confirmatorios con alfa exacto individual 1/480.

| Contraste | Media | Varianza | Radio EB | Penalización | Inferior EB | Superior EB | p serial |
| --- | --- | --- | --- | --- | --- | --- | --- |
| D | -0.02145445983423727 | 1.1658179244019474e-05 | 0.01581171276485982 | 3.864670729392433e-05 | -0.03730481930639101 | -0.005604100362083527 | 0.564 |
| D_plus_R | -0.016425835311204482 | 1.5010311960249229e-06 | 0.015504533899857448 | 3.864670729392433e-05 | -0.03196901591835585 | -0.0008826547040531096 | 0.948 |
| R | -0.011397210788171692 | 1.410553022709836e-06 | 0.015499272343983612 | 3.864670729392433e-05 | -0.02693512983944923 | 0.004140708263105844 | 0.15 |
| erasure_drop | 0.06859724191258673 | 5.004616814595759e-07 | 0.015431889335311352 | 3.864670729392433e-05 | 0.05312670586998146 | 0.084067777955192 | 0.896 |
| off_target_equivalence | -2.198577438901429e-07 | 1.0866300017325912e-11 | 0.015333089865874621 | 3.864670729392433e-05 | -0.015371956430912437 | 0.015371516715424655 | 0.077 |
| plasticity_off_erasure_drop | 0.06869923132743387 | 4.857973937518133e-07 | 0.015430424259602027 | 3.864670729392433e-05 | 0.053230160360537924 | 0.08416830229432982 | 0.922 |
| sham_equivalence | -5.477477399546393e-08 | 9.356885377861327e-12 | 0.015333056540930482 | 3.864670729392433e-05 | -0.015371758022998403 | 0.01537164847345041 | 0.067 |
| transplant_gain | 0.06976128323335336 | 3.5877729430857105e-07 | 0.015416671987242387 | 3.864670729392433e-05 | 0.05430596453881705 | 0.08521660192788967 | 0.4 |

Intervalos diagnósticos de diferencias individuales.

| Contraste | Media | Varianza | Radio EB | Penalización | Inferior EB | Superior EB | p serial |
| --- | --- | --- | --- | --- | --- | --- | --- |
| D · R_gated_contractive | 0.021152403116815457 | 1.6443012096107548e-05 | 0.015901595918448638 | 3.864670729392433e-05 | 0.0052121604910728946 | 0.037092645742558016 | — |
| D · R_gated_homotopy | 0.0014677452723459775 | 4.9566206213096476e-06 | 0.015645012527725807 | 3.864670729392433e-05 | -0.014215913962673755 | 0.01715140450736571 | — |
| D · R_gru_closed | -0.02145445983423727 | 1.1658179244019474e-05 | 0.01581171276485982 | 3.864670729392433e-05 | -0.03730481930639101 | -0.005604100362083527 | — |
| D · R_leaky_free | -0.019427166314018623 | 1.0842383764735382e-05 | 0.01579464649540049 | 3.864670729392433e-05 | -0.035260459516713034 | -0.003593873111324208 | — |
| D_plus_R · R_gated_contractive | 0.014690308476532746 | 7.142283407465546e-07 | 0.015451208618085287 | 3.864670729392433e-05 | -0.000799546848846465 | 0.03018016380191196 | — |
| D_plus_R · R_gated_homotopy | 0.0011788011565904619 | 2.8533410573276634e-07 | 0.015407577821066384 | 3.864670729392433e-05 | -0.014267423371769847 | 0.01662502568495077 | — |
| D_plus_R · R_gru_closed | -0.016425835311204482 | 1.5010311960249229e-06 | 0.015504533899857448 | 3.864670729392433e-05 | -0.03196901591835585 | -0.0008826547040531096 | — |
| D_plus_R · R_leaky_free | -0.014271585751775506 | 1.295137785364186e-06 | 0.015492309197825443 | 3.864670729392433e-05 | -0.029802541656894874 | 0.001259370153343861 | — |
| R · R_gated_contractive | 0.008228213836250034 | 6.1527648540873515e-06 | 0.015680670218903632 | 3.864670729392433e-05 | -0.007491103089947522 | 0.02394753076244759 | — |
| R · R_gated_homotopy | 0.0008898570408349462 | 1.692659420695548e-06 | 0.015515177568965087 | 3.864670729392433e-05 | -0.014663967235424066 | 0.016443681317093957 | — |
| R · R_gru_closed | -0.011397210788171692 | 1.410553022709836e-06 | 0.015499272343983612 | 3.864670729392433e-05 | -0.02693512983944923 | 0.004140708263105844 | — |
| R · R_leaky_free | -0.009116005189532391 | 1.1721117428710436e-06 | 0.015484535847883816 | 3.864670729392433e-05 | -0.02463918774471013 | 0.006407177365645349 | — |

| Protocolo | ε máxima compatible con ventaja | Equivalente en RMS V | ε usada |
| --- | --- | --- | --- |
| D | -0.020633086299548548 | -0.06189925889864564 | 1.9323353646962166e-05 |
| R | -0.015448241566077651 | -0.046344724698232954 | 1.9323353646962166e-05 |
| D_plus_R | -0.017965184605530964 | -0.05389555381659289 | 1.9323353646962166e-05 |
