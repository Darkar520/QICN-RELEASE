# Contrato de transición del Paso 5 al Paso 4B

Estado `PROSPECTIVE_PENDING_CALIBRATION_AND_INDEPENDENT_REVIEW`. Banco civil de control con actuadores acoplados, fuente externa congelada y capacidad de reconfigurar una arista de señal de forma reversible bajo supervisión del laboratorio. `external_support_certified=false`.

## Calibración y tamaño muestral

El ensayo usa un bloque por preparación física independiente. Dentro de un bloque se emparejan trazas de `sham`, `erase`, `transplant`, `sham_off` y `erase_off`. Una ráfaga de lecturas de una misma preparación cuenta como un solo bloque. El estimando principal es la media del contraste de pérdida predictiva NRMSE por bloque bajo el proceso de muestreo congelado. Los efectos primarios se ordenan por adelantado. Para proteger la familia se reserva un total de 0,05 y se divide por escrito entre todas las comparaciones confirmatorias, incluidos CN-3 y sus exigencias de equivalencia. El escenario de planificación de tres contrastes usa 0,05/3 por contraste y no asigna los demás objetivos del kit.

La calibración usa bloques excluidos de la reserva, un límite determinista por brazo `epsilon` en unidades NRMSE, la resolución instrumental y soporte bilateral del contraste. Un supuesto de normalidad de ruido no sustituye ese límite determinista. Una cota determinista de 0,1 puede justificarse por el propio diseño del score si se limita cada contraste a un soporte estrecho antes de adquirir la reserva y el estimando se define sobre ese score. Se comprueba con una auditoría disjunta que el recorte no borre el efecto mínimo relevante. Cualquier soporte más estrecho requiere esta justificación. Los datos fuera del soporte previsto provocan fallo de admisibilidad. El método no ajusta el soporte para acomodar valores vistos.

El radio se decide para una sola evaluación en n bloques, con presupuesto bilateral y penalización de `2*epsilon`. Se selecciona n con la primera fila válida de la curva preregistrada para el margen físico menos el umbral y la penalización. Se exige potencia de planificación de al menos 0,8 bajo el modelo declarado y se reporta sensibilidad a 0,9, amplitud y soporte. Un escenario discreto de baja varianza con soporte ancho requiere cientos de bloques por Empirical Bernstein. El rango 40–80 es admisible únicamente si la calibración previa y su análisis de sensibilidad lo sustentan. El tamaño se congela antes de adquirir la reserva y no se aumenta sobre la base de resultados intermedios. El analista aplica los controles de soporte, dependencia y gasto familiar de `empirical_bernstein.confirmatory_family`. Los modelos de potencia son escenarios de planificación, no evidencia de cobertura de una campaña física.

## Puerta de estabilidad y diseño causal

Se congela por cada intervención la planta, el puerto no lineal, las unidades y el mapa de sensores, junto con la matriz de incertidumbre o intervalos de identificación y el conjunto invariante declarado. Un certificado sobre un ajuste puntual acredita ese ajuste. Para autorizar un sector físico se requiere una cota uniforme sobre los parámetros compatibles con la incertidumbre declarada, verificada antes del ensayo. En el modelo Lur'e sin realimentación algebraica directa se exige margen computado positivo en `gamma_G * L_phi < 1` con `small_gain.certify`. Una etiqueta de estabilidad lineal por sí sola no aprueba el lazo. La fase debe coincidir si se invoca δ-ISS transversal. Si el experimento necesita perder dependencia de la memoria previa se incluye evidencia de reinicio sincronizante y se comprueba cada reinicio antes de puntuar. El equipo verifica los límites operativos aplicables al instrumento.

Se asigna el orden de los brazos dentro de cada bloque por aleatorización registrada. El supervisor controla una conmutación reversible de señal entre subsistemas en `erase`. La ruta se restaura al terminar el brazo. El `sham` repite la actuación del relé, la carga equivalente, el tiempo, la excitación y la secuencia de adquisición sin cambiar la conectividad efectiva. La lectura del estado del relé se registra aparte de las señales entregadas al evaluador. `transplant` sustituye solo la historia por la de un donante disjunto compatible. Los brazos `sham_off` y `erase_off` congelan el componente adaptativo con la misma arquitectura y presupuesto. Inclúyase una conmutación de señal fuera del mecanismo objetivo para auditar especificidad. Se miden deriva, ruido, saturación, desbalance y tiempo de recuperación. Un relé que cambie carga, afecte sensores o deje memoria residual impide atribuir el efecto a la historia.

Se asume que la asignación determina el brazo y no altera el entorno fuera de los mecanismos declarados. El camino principal es asignación → conectividad e historia → respuesta observada → pérdida congelada. La calibración y el sham controlan el camino alternativo asignación → artefacto eléctrico o instrumental → respuesta. Se prescriben márgenes separados para deterioro por borrado, recuperación por trasplante, comparación a igual presupuesto y equivalencia del sham. Un sham no equivalente, deterioro equivalente fuera del objetivo o violación de independencia impide adjudicar. La restauración, la latencia y la estabilidad son controles medidos. Los resultados se reportan aunque el veredicto sea inconcluso.

## Custodia compatible con la cadena Ed25519

Se conserva el esquema `qicn.external-campaign.v1` para recibos, `qicn.campaign-design.v2` para los espacios de artefactos y `qicn.external-campaign-trust.v1` para confianza. Cinco custodios publican por canal independiente las claves Ed25519 distintas y el hash del recibo `freeze`. Las claves privadas quedan en custodia de sus titulares. Se congelan código, calendario, costeo, asignación, soporte, diseño de independencia, evidencias de ruido, certificados y pronósticos. Se registra adicionalmente la huella SHA-256 del paquete de inferencia v2 mediante un documento de diseño comprometido dentro del expediente de congelación. El evaluador estándar conserva su propia huella y su gramática histórica. La extensión EB identifica por hash sus insumos firmados y su versión.

| Fase firmada | Compromiso mínimo |
| --- | --- |
| `freeze` | Diseño, calibración, calendario y pronósticos, con acta del identificador de la extensión |
| `acquisition` | Lecturas selladas, compromiso salado de etiquetas, linaje, panel operativo y auditoría de fuga |
| `score` | Puntajes ciegos, recibo del manifiesto y huella de la salida |
| `unblind` | Etiquetas y sal, compatibles con el compromiso |
| `review` | Veredicto y fundamento del árbitro |

El repositorio conserva el verificador y el firmador existentes del kit. La fase ciega no recibe etiquetas ni claves de apertura. Las firmas comprueban procedencia digital y orden de los recibos. El origen físico, la independencia, la suficiencia de la calibración y la ejecución del mecanismo requieren corroboración. Se repite el puntaje y se archiva su salida. Un cambio de algoritmo, tamaño, soporte o medición exige una congelación nueva. [Esquema, custodia y comandos del kit](../../../protocols/EXTERNAL_EMPIRICAL_CAMPAIGN_MINIMAL.md)

## Ejecución local

Desde `rigid-identity-framework/`:

```text
python -B scripts/v2/run_bank.py
python -B scripts/v2/small_gain.py <planta-congelada.json>
python -B scripts/v2/empirical_bernstein.py <contrastes-verificados.json>
```

El archivo de planta contiene matrices rectangulares `A`, `B`, `C`, `direct` para H y `stop_weights` para la concatenación horizontal de J por stop. Los decimales se calculan como racionales exactos. El resultado de rechazo devuelve código 2. El archivo de contrastes se extrae de los artefactos ya verificados por custodia y lleva `planned_blocks`, `family_alpha`, `instrumental_epsilon`, `block_ids`, `independence_record_sha256` y `contrasts` con `id`, `deltas`, `range` y `alpha` por fila. Un diseño admisible representa los IDs en el orden de adquisición. La procedencia del recibo de independencia se verifica con los archivos firmados.
