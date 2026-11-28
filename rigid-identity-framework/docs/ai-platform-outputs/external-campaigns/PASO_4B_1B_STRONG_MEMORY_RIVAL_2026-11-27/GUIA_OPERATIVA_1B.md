# Operación del Paso 4B 1B

Estado `PROSPECTIVE_PENDING_HARDWARE_ACQUISITION`. Las verificaciones incluidas conservan `external_support_certified=false` y `external_holdout_used=false`.

## Verificación repetible

Desde la carpeta interna del repositorio, el separador `--` de npm reenvía al programa la opción `--output`. Escoja un directorio nuevo fuera del repositorio para cada comando. Python 3 con NumPy es necesario para los rivales y puede seleccionarse con `QICN_4B_PYTHON`.

```text
npm run verify:paso4b -- --output <directorio-aislado-1>
npm run verify:memory-rival -- --output <directorio-aislado-2>
python -B scripts/paso4b/run_retrospective_memory_rival_4a.py --data-dir <raiz-datos-congelados-4a> --output <directorio-retrospectivo>
python -B scripts/paso4b/run_retrospective_memory_rival_4a.py --self-test --output <directorio-de-fixtures>
```

La retrospectiva acepta `QICN_EXTERNAL_DATA_DIR` como alternativa a `--data-dir`. Usa exclusivamente los manifiestos de la referencia congelada del Paso 4A y escribe una marca antes de abrir la reserva de cada plataforma. El informe conserva la calificación de los rivales, la posición descriptiva de cada uno y las dos inferencias diagnósticas.

Tras una interrupción, conserve el expediente y los bytes del runner usados en la congelación. Repita el comando con el mismo `--output` y añada `--resume --prior-runner <copia-exacta-del-runner-previo>`. La recuperación comprueba el recibo original del ajuste, valida los bloques ya escritos y conserva los informes terminados. La salida distingue la recuperación de la primera evaluación de una plataforma.

## Contrato antes de firmar

El documento de preparación incluye `context`, `model`, `specification`, `config`, `execution_order`, `opaque_forecasts`, `label_commitment` y `memory_rival_fit`. El calendario contiene exclusivamente IDs opacos. El custodio de apertura conserva en su expediente la relación de esos IDs con las intervenciones y la sal del compromiso. El laboratorio verifica por diseño el sorteo intra-bloque, la igualdad de condiciones físico-instrumentales, la justificación de las cotas, la independencia y la referencia de fase. El certificado de reinicio requiere unidades homogéneas y tolerancias de incremento por sensor.

El modo `joint_with_legacy_kit` reserva 2.048 bloques y comprueba ambas cadenas con los mismos custodios. El modo `eb_standalone_physical_bench` congela el tamaño determinado por la calibración y mantiene las cinco firmas y los seis contrastes. El piloto real debe justificar el soporte poblacional y el margen de transferencia instrumental antes de reservar la muestra. [Esquema v2](../../../protocols/paso4b-extension-v2.schema.json) · [Protocolo histórico de custodia](../../../protocols/EXTERNAL_EMPIRICAL_CAMPAIGN_MINIMAL.md)

## Flujo de archivos v2

```text
node scripts/paso4b/pipeline.cjs prepare_v2 --input <freeze-input.json> --output <nuevo-expediente>
node scripts/paso4b/pipeline.cjs sign_phase --phase freeze --key <clave-privada.pem> --context <contexto.json> --issued-at <utc-iso> --output <expediente>
node scripts/paso4b/pipeline.cjs ingest_bench_run --bundle <expediente> --trust <confianza-fuera-de-banda.json> --raw <lecturas-crudas.json> --acquisition-at <utc-iso> --output <nueva-adquisicion>
node scripts/paso4b/pipeline.cjs make_blind_view --bundle <expediente> --trust <confianza-fuera-de-banda.json> --output <nueva-vista-ciega>
node scripts/paso4b/pipeline.cjs score_blind --bundle <vista-ciega> --trust <confianza-fuera-de-banda.json> --output <nueva-puntuacion>
node scripts/paso4b/pipeline.cjs evaluate --bundle <expediente> --trust <confianza-fuera-de-banda.json> --raw <lecturas-crudas.json> --output <nueva-evaluacion>
```

El documento de confianza usa `qicn.paso4b.trust.v2`, `freeze_record_sha256`, cinco `role_public_keys` Ed25519 y `legacy_freeze_sha256`. El último valor es nulo en modo autónomo. En modo conjunto, el contexto de cada firma contiene el SHA-256 del registro homólogo del kit histórico. Cada custodio conserva su clave privada e incorpora los artefactos de su fase antes de firmarla. Se firma en orden `freeze → acquisition → score → unblind → review`. El expediente de puntuación recibe solo configuración pública, orden, pronósticos opacos, lecturas opacas, registro de independencia y recibos de las dos fases anteriores. El resultado de `score_blind` se firma antes de incorporar `opened_assignment.json`. El expediente revisado conserva los artefactos de ambas cadenas cuando corresponde.

La preparación y la ingesta activas usan los comandos con opciones anteriores. La sintaxis posicional heredada se rechaza con código 2 antes de escribir una adquisición. La reproducción del Paso 4B original está fijada en la referencia histórica del dossier cerrado.

La entrada de ingesta usa `qicn.paso4b.raw-bench.v2` y lista brazos por orden de ejecución. Cada entrada declara el ID opaco, `started_at`, `ended_at`, los tiempos relativos, la señal, las características y la telemetría. El horario se expresa en UTC con milisegundos. Las ventanas de ejecución deben estar separadas y durar al menos el horizonte medido. La equivalencia de carga y la identificación de vías alternativas se revisan tras abrir la relación de IDs. La evidencia física y la atestación independiente siguen a cargo de un laboratorio y revisores independientes.
