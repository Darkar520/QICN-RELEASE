# Protocolo de campaña v2

El expediente liga los pronósticos congelados, las lecturas instrumentales y el panel D1 a los mismos bloques. Una corrida simulada lleva `internal_dry_run_not_external_evidence`. El evaluador mantiene `external_support_certified=false`. La procedencia y la validez del instrumento dependen de comprobación humana e independiente.

## Repetición

Ejecutar desde `rigid-identity-framework/`. En Windows, seleccionar un directorio nuevo en E para la verificación aislada.

```text
npm run test:front-d
npm run verify:campaign-schema
node scripts/reproduce-front-d.js --output <directorio-aislado-nuevo>
```

La última orden coteja los bytes, ejecuta todas las puertas y conserva los logs crudos. Para generar solo la campaña usar `node scripts/run-external-campaign-kit.js --self-test --output <directorio-nuevo>`. Para validar el expediente emitido usar `npm run verify:campaign-schema -- <directorio-positivo> <confianza.json>`. El validador interpreta los términos de JSON Schema usados por ambos documentos y aplica las verificaciones cruzadas del kit. [Esquema v2](external-campaign-v2.schema.json) · [Esquema histórico v1](external-campaign-v1.schema.json)

Para reproducir firmas v1 con su huella de evaluador original se usa `72ee8fe`. Un paso a v2 implica una nueva congelación, un recibo de puntuación específico y una reserva inscrita para esa versión.

## Custodia

| Fase | Artefactos firmados |
| --- | --- |
| `freeze` | `design`, `calibration`, `schedule`, `predictions` |
| `acquisition` | `observations_sealed`, `label_commitment`, `acquisition_lineage`, `operational_panel`, `leak_audit` |
| `score` | `blind_scores`, `blind_receipt` |
| `unblind` | `labels` |
| `review` | Decisión y motivación del árbitro |

Cada artefacto se guarda en `.json`. En `trust.json`, la autoridad independiente publica `schema="qicn.external-campaign-trust.v1"`, cinco claves públicas Ed25519 distintas en `role_public_keys` y `freeze_record_sha256`. Cada fase firma los bytes de sus artefactos, la huella del recibo anterior y el instante UTC creciente. La adquisición compromete las etiquetas con JSON ordenado y una sal de 32 bytes. El cotejo al abrir incluye las firmas, el manifiesto de entrada al puntaje, la repetición determinista del puntaje y la cronología. El voto admite `authorize_protocol_review`, `veto` o `request_revision`.

```text
node scripts/run-external-campaign-kit.js --fingerprint
node scripts/run-external-campaign-kit.js --sign-phase <expediente> --phase freeze --key <custodio.pem> --context <congelacion.json>
node scripts/run-external-campaign-kit.js --sign-phase <expediente> --phase acquisition --key <adquisicion.pem>
node scripts/run-external-campaign-kit.js --score-blind <vista-ciega> --trust <confianza.json> --out <blind_scores.json>
node scripts/run-external-campaign-kit.js --sign-phase <expediente> --phase score --key <puntuacion.pem>
node scripts/run-external-campaign-kit.js --sign-phase <expediente> --phase unblind --key <descegado.pem>
node scripts/run-external-campaign-kit.js --sign-phase <expediente> --phase review --key <arbitro.pem> --context <revision.json>
node scripts/run-external-campaign-kit.js --evaluate <expediente> --trust <confianza.json> --out <veredicto.json>
```

El contexto de congelación lleva `campaign_id` y `origin`. El de revisión lleva `decision` y `rationale`. El puntuador produce `blind_receipt.json` junto con los puntajes y rechaza vistas con etiquetas o recibos de apertura. Las claves privadas permanecen con sus titulares. El recibo acredita la declaración firmada del custodio sobre su vista, que requiere corroboración física en campo. Para candidaturas externas se emite `BLOCKED_EXTERNAL_HOLDOUT_ATTESTATION`, con `external_holdout_used=false`. La verificación de una atestación independiente externa es una extensión futura.

## Medición e inferencia

- **Unidad y pronósticos.** Cada bloque reúne cinco brazos CN3, tres controles de pulso y un panel D1. El diseño declara dimensión de F, coordenada nominal, paso de puntuación y unidad. Todos los puntajes son normalizados y la pérdida compara el pronóstico congelado con (Z_{op}) al mismo costo por brazo. F conserva sus lecturas ruidosas. Para aplicación física se documenta la conversión a unidades instrumentales.
- **Rivales.** La campaña admite al menos dos modelos preregistrados. Cada `fit_receipt` vincula fuente, filas de calibración y artefactos de ajuste. Se compromete el pronóstico por ID. El kit vuelve a ajustar y ejecutar el ARX de su gramática local. Para modelos genéricos se comprueba el compromiso y se requiere revisión de ajuste externa. Cada rival debe superar la media calibrada en RSS y alcanzar `variance_ratio >= 0.10`.
- **Panel y puente.** D1 evalúa las seis escalas del panel sellado. El régimen estocástico usa la media y su intervalo con error instrumental. El determinista usa el mínimo del panel. El portador nominal usa los mismos operadores y permite oscilación dentro de cada fibra. H2 y H4 conservan comparaciones diádicas.
- **Pulso y dependencia.** Los contrastes de cuerpo y mundo tienen soportes bilaterales prerregistrados, radios instrumentales y presupuesto de sesgo. Se exigen límites inferiores positivos y equivalencia alrededor de la predicción. Todas las coordenadas instrumentales reciben ruido uniforme independiente en el simulador. El diagnóstico temporal usa rezagos centrados dentro de bloques. Para innovaciones iid centradas y simétricas de longitud (m), la referencia de Durbin–Watson es (2(m-1)/m). La independencia entre bloques es una premisa de diseño. El perfil gaussiano corresponde a un modelo gaussiano. Para innovaciones uniformes se comprueba el soporte declarado.
- **Presupuesto familiar y fuga.** El diseño asigna α a rivales, CN3, pulso, panel D1, riesgo y permutación. La suma se comprueba antes de puntuar. El riesgo divide su parte entre cobertura, error y fuga auditada. Con tope positivo, `leak_audit` certifica documentalmente detector, IDs de auditoría disjuntos y resultados binarios. El límite superior binomial debe quedar dentro del tope inscrito. Su interpretación supone que el detector cubre el mecanismo de fuga.

`bridge_cn3_extension_v1` empareja (P), contexto, insumos y reloj y varía (H) y plasticidad según el diseño. La réplica total a igual costo conserva (R\leq0). El simulador cubre una restricción de Paper IX. La aplicación de campo requiere constructos identificados, reserva real, verificación humana y réplica.
