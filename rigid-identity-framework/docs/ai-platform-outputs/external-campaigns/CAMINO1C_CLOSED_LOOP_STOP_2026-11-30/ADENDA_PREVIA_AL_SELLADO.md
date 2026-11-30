# Cobertura temporal y trazabilidad antes del sellado

La implementación inicial proponía ocho ventanas de 512 pasos para cada banco. La auditoría de los recibos de Camino 1B encontró 16 ventanas de 512 para Silverbox, ocho de 512 para Bouc-Wen y seis de 2.048 para EMPS. Camino 1C adopta esas cantidades y horizontes antes de generar ajustes oficiales, sellar o resolver los registros de prueba.

| Cambio | Justificación | Invariantes | Riesgo residual |
| --- | --- | --- | --- |
| Silverbox usa 16 inicios equiespaciados. | Conserva cobertura de ajuste histórica de 8.192 pasos libres, el doble de la propuesta inicial. | Todas las familias y semillas reciben ventanas, prefijo, presupuestos y optimizador comunes. | Sigue siendo una selección de tramos de una sola adquisición. |
| EMPS usa seis ventanas de 2.048 pasos en ambas formulaciones. | La estimación previa de un ciclo de unas 5.833 muestras hace de 512 un horizonte demasiado corto para probar alineación y deriva de posición. Se cuadruplica el recorrido por ventana y se conserva la cobertura histórica de 12.288 pasos. | Misma selección para ajuste directo e integrado y todas las familias. Se conserva validación libre de registro completo y VR > 0,50. | Las ventanas cubren fracciones de ciclo. Validación larga y error terminal siguen siendo indispensables. |

La paridad histórica se verifica sobre los bytes directos y, para programas materializados por Git con finales CRLF cuya ejecución archivada fijó LF, sobre la representación LF comprobada por SHA-256. El inventario de 435 rutas conserva los bytes actuales del checkout y el verificador histórico de Camino 2 se invoca sobre su propio ancestro de main dentro de una copia aislada. Esta compatibilidad de representaciones se registró antes de los ajustes oficiales.
