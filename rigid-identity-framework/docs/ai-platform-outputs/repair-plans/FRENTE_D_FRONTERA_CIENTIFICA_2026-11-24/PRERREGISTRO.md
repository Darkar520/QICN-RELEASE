# Frente D · Prerregistro técnico

Base aprobada ea50e33. Se ejecuta en codex/frente-d-frontera-cientifica. Las operaciones que escriben artefactos de ensayo quedan en E:/QICN-PRESERVACION, con directorio temporal y caché npm en tmp-d. La copia de release se construye byte a byte sin copiar lean/.lake.

## Preguntas y criterios congelados de la fase

- D1 mide seis coordenadas operacionales en unidades y dominios declarados. La medición exige una unidad experimental explícita, error observacional separado de incertidumbre poblacional, y cotas H2/H4 trazables. Cuando no se pueda certificar un dominio o un margen uniforme, se devuelve insuficiencia. Un catálogo finito debe identificar su cobertura.
- D2 separa congelación, calibración, reserva, predicción, descegado y adjudicación. La compatibilidad de las nueve puertas se probará en la dinámica sintética y con holdout independiente dentro de la simulación, más un control aislado para cada bloqueo. El etiquetado obligatorio es internal_dry_run_not_external_evidence y external_support_certified=false. Claves de prueba no confieren autoridad humana ni procedencia externa.
- D3 expresa supuestos causales, contraste, incertidumbre, control y regla de falsación por predicción. Un resultado nulo con intervalo amplio se considera inconcluso. Desviaciones de protocolo se ponen en cuarentena. Se preservan preregistros congelados e IDs y se excluye promover los 16 objetivos ligados a protocolo o datos.
- Se exige rechazo de los controles del plan, una corrida positiva con cero bloqueos técnicos, las puertas de raíz 3/3, release 6/6, validadores internos y conservación SHA-256. Los veredictos históricos se comprueban literal y separadamente. Cualquier fallo obligatorio sin recuperación limpia detiene el cierre.

## Diseño de alcance

Los contratos ejecutables pertenecen a código, especificaciones y protocolos. Paper X ya enuncia el modelo por bloques independientes, los pisos nulos con fuga y el GLS AR(1). Paper IX define la planta y las intervenciones. La capa de ejecución hace verificables sus interfaces sin alterar los enunciados del manuscrito. Lean conserva su cobertura de partida porque la obligación nueva es adquisición y calibración, no un lema abstracto adicional.

## Frontera

El alcance es el máximo cierre metodológico y de ingeniería del Frente D. La hipótesis empírica requiere adquisición independiente, acreditación humana, validación de instrumentos y réplica. Los resultados históricos cn3_erased_history=false y H4=-0.45 se preservan como controles. Las conclusiones se limitan a las variables operacionales y a los dominios de sus protocolos.

## Anexo de ingeniería antes de la corrida final

La corrida de desarrollo `d2-run-01` con 640 bloques quedó inconclusa en los contrastes de pulso y CN3. Se conserva su recibo. Para la demostración constructiva, se fijan 2 048 bloques de una nueva partición sintética y se mantienen los mínimos de margen predictivo `0.004`, pulso `0.15` y CN3 `0.006`. El tamaño parte de la ley del pulso de Paper IX, que da `0.25` en la escala del instrumento. Para un contraste de ancho `2`, tres comparaciones y presupuesto `0.0125`, se necesitan al menos `ceil(2 log(6/0.0125)/0.10²) = 1235` bloques para radio ≤ `0.10`. Con 2 048 bloques el radio es ≤ `0.078`. La caída del margen CN3 se estima con contrastes emparejados por rival y se controla la familia de inferencias antes de seleccionar su mínimo.

Se reparte `alpha=0.05` en cuatro familias de tamaño `0.0125` cada una, para rivales, CN3, pulso y riesgo/cobertura. Los controles de pulso incluyen ausencia de entrada y corte de retorno, con equivalencia de margen `0.10` para el contraste nulo. Se añade una decisión por bloque en el ensayo interno de etiquetas, con coste de abstención `0.75`, cobertura mínima `0.80`, margen `0.10`, presupuesto de fuga nulo solo bajo la construcción sintética y permutación de bloques. La reserva utiliza un flujo nuevo y separado por bloque y rol. La comparación por permutación es un control diagnóstico con su propio presupuesto, sin afectar el límite simultáneo de las cuatro familias.

El diseño firmado fija la huella del evaluador, la calibración, todos los IDs, pronósticos y predicciones seriales antes de que los puntajes se expongan al descegado. La adquisición acredita registros con (P,H,E) y el compromiso de etiquetas salado. La fase ciega rechaza directorios con etiquetas o recibos de descegado. Para pruebas externas la cronología y separación de custodios requieren corroboración fuera del paquete. La prueba sintética de firmas no sustituye esa corroboración.
