# Prerregistro de Etapa 0 · Paso 4B

Fecha 2026-11-27. Base `3326bd4d351306f6a6295280a655b843326963ea`. Lectura retrospectiva de `0b8bb37ab6c726d59c28f4ab64b0b9d7b590167d`. Estado `PROSPECTIVE_PENDING_HARDWARE_ACQUISITION`. El banco civil simulado tiene etiqueta `internal_dry_run_not_external_evidence` y `external_support_certified=false`.

## Contratos antes de adquirir

La extensión opera sobre los archivos firmados del kit legado. Cada intervalo escalar está centrado en el modelo nominal con radio no negativo. Para entradas matriciales, `|M| ≤ |M₀| + ΔM = M̄` componente a componente. Por inducción, `|A^m| ≤ Ā^m`. La suma de picos de impulso y su cola se evalúan racionalmente sobre estas matrices no negativas con la misma norma inducida y la cota de ganancia 2 de cada stop del Paso 5. Se exigen `q_m < 1`, producto de lazo menor que uno, una caja K invariante por balance de intervalos, y márgenes de entrada y salida físicos. La matriz `direct` es el operador lineal del puerto H, sin lazo algebraico directo. Si se usa δ-ISS transversal se declara fase de referencia y se acota su diferencia circular en radianes. El teorema de reinicio propaga ambos extremos de cada intervalo de memoria por una secuencia congelada de clamps monótonos. La distancia máxima al objetivo, junto con dos mediciones de inicializaciones opuestas por brazo, queda acotada antes de la puntuación.

Se preregistran tres flujos disjuntos por identidad y huella de contenido. El piloto instrumental coteja los dos valores repetidos frente a la referencia para obtener el máximo residual. La cota por brazo es ese máximo más una envolvente determinista declarada de transferencia, que incluye sesgo común, resolución y deriva de interpolación. La evidencia física futura tendrá que justificar dicha envolvente sobre todo el dominio. La penalización por contraste es (2ε_{inst}). El piloto de diseño estima centro y dispersión y una subauditoría adicional comprueba soporte y preservación del efecto mínimo en preparaciones distintas de la reserva. Se comparan `[-1,1]` y `[-0.1,0.1]` con las mismas pérdidas y umbrales. Para el soporte estrecho se usa un contrato de residuo admisible, con pérdida por brazo acotada por 0,1 en la escala NRMSE congelada. Se verifica cada residuo y se rechaza cualquier exceso. El contraste se calcula sobre el score acotado por el dominio y conserva sus valores originales. Se cotejan efectos y distancias al límite en la subauditoría. El error instrumental debe caber dentro del soporte bilateral.

El contraste mide diferencias de precisión NRMSE en una ventana congelada. Para el borrado y el borrado con adaptación apagada se conserva el pronóstico objetivo del brazo intacto emparejado. El trasplante se evalúa contra su pronóstico de donante, congelado a igual capacidad. La equivalencia del sham usa una lectura intacta emparejada en el mismo bloque. La sexta intervención, fuera del mecanismo objetivo, usa el objetivo intacto congelado. En las tres diferencias direccionales se exige límite inferior mayor que el margen. En las dos equivalencias se exige que el intervalo bilateral quede dentro del margen simétrico. El grafo causal declarado es asignación → conmutación e historia → lectura → pérdida. Deriva, carga, saturación, ruido, desbalance, contaminación y memoria residual son vías alternativas que se examinan antes de atribuir. El protocolo físico requiere corroboración independiente.

## Alfa, potencia y parada

El presupuesto total es 0,05 exacto. Se reservan 0,025 para todas las puertas heredadas y 0,005 para cada uno de cinco contrastes de la extensión. Se valida la suma con racionales y se llama a `empirical_bernstein.confirmatory_family`. La alarma de dependencia usa el umbral diagnóstico 0,01 congelado. La prueba no acredita independencia por ausencia de alarma.

El escenario de planificación es una ley de dos puntos simétricos con centro y desviación de piloto, con margen de diseño fijado antes de adquirir. Se enumera la masa binomial de aceptación de cada contraste: inferior corregido para direcciones y ambos extremos corregidos para equivalencias. Se informa sensibilidad al 80 y 90 %, a soporte ancho y estrecho y a desviación y margen modificados. Para escoger n se utiliza la primera fila admisible de la malla prospectiva `40, 50, 60, 70, 80, 100, 120, 160, 240, 320, 480, 640, 800, 1024, 1382, 1521, 1600, 2048, 3072, 4096, 8192`, con un límite inferior de potencia conjunta obtenido por suma de errores de tipo II. La malla incluye tamaños diagnósticos hasta 8192. La reserva del banco simulado conserva el diseño legado reproducible de 2048 bloques. Se exige el umbral del protocolo de pulsos legado y la fila compatible con esa reserva. El umbral del caso limpio proviene de (\sqrt{2\log(10/\alpha_{pulso})/n}\) más la tolerancia de calibración. Se informa por separado el primer n que alcanza potencia para la extensión sola. El tamaño de ambos ensayos se firma antes de adquirir. Se bloquea la adquisición si la puerta de planta o el plan no son admisibles. El tamaño no se renegocia con la reserva abierta.

La congelación compromete la configuración, el certificado robusto y la calibración mediante el SHA-256 de un manifiesto en el identificador de origen de calibración firmado por el kit. La adquisición compromete el manifiesto de telemetría y el registro de independencia mediante `acquisition_receipt_sha256`. Las firmas y el recibo ciego permanecen en la gramática de cinco fases. El scorer recibe únicamente el expediente ciego del kit. Los insumos de la sexta intervención se congelan o sellan por fase y se abren para la atribución después de firmar la puntuación. Las claves privadas de los fixtures se conservan en memoria. La extensión exige ancla de confianza proporcionada por separado. Un candidato externo sin atestación queda en `BLOCKED_EXTERNAL_HOLDOUT_ATTESTATION`.

## Controles obligatorios

| Control | Salida esperada |
| --- | --- |
| nc_01_point_pass_uncertainty_fail | Rechazo antes de adquirir con margen robusto insuficiente |
| nc_02_reset_residual_memory | Rechazo de memoria residual |
| nc_03_relay_load_or_sensor_artifact | Bloqueo de atribución por artefacto |
| nc_04_off_target_switch_deterioration | Bloqueo aun con diferencia en pérdida primaria |
| nc_05_out_of_frozen_support | Rechazo de un solo bloque fuera del soporte |
| nc_06_sample_size_or_order_mismatch | Rechazo de n distinto o de permutación respecto de adquisición |
| nc_07_ar1_serial_dependence | Bloqueo por alarma de dependencia |
| nc_08_circular_pilot_leakage | Bloqueo por id o hash repetido |
| nc_09_alpha_family_overflow | Rechazo racional de un exceso mínimo |
| nc_10_eb_extension_tamper_post_freeze | Rechazo de mutación de bytes después de firmar |
| nc_11_external_unattested | Bloqueo por falta de atestación externa |

Se incluyen controles de coeficientes ausentes, fase, esquema, cronología, llaves y validación de unidades. Todo bloqueo devuelve código distinto de cero y motivo registrado. Se detiene la fase si falla una puerta de canon o aparece un cambio protegido. El recibo post-commit coteja bytes y referencias contra [inventario previo](SHA256_PRE_4B.json).
