# Ejecución Ruta A · Estado de verificación

Base `36e4f8dbc16185775d044d7dc11fbe3c0b78513f`. Prerregistro `6b58373`, prototipo y controles `e7c6bc0`, ampliación de obligaciones formales `7c8720d`. `external_support_certified=false` y `external_holdout_used=false`.

## Evidencia disponible

| Comprobación | Resultado |
| --- | --- |
| Conservación en árbol y copia aislada | `PRESERVATION_SHA256_EXACT`, 445 rutas protegidas, 432 del inventario de Camino 1C preservadas literalmente y tres excepciones de instrumentación registradas. |
| Raíz | Integridad canónica, registro de afirmaciones y release con código 0 sobre copia aislada. |
| `verify:v1` | Código 0 en la revisión pre-sellado. Incluye release, higiene, matemática, prosa y cobertura. La cobertura registra ID, hash y símbolo. |
| Controles | Dos suites con 10 rechazos reales y cuatro guardas CLI código 2, con `BYTE_IDENTICAL_CONTROLS_REPLAY`. |
| Adjunto | Error máximo del prototipo en fixture de diferencias centrales (5,7113×10⁻¹¹). |
| Fuga | Las predicciones conservaron sus hashes. El NRMSE del modelo pasivo aumentó más de 8.600 veces al sustituir el futuro de la observación en el fixture. |

| Registro | SHA-256 |
| --- | --- |
| Conservación aislada | `0522cbf1918886ad92deb9688592f74557337d8cdcd70caef7503630d917501b` |
| Integridad canónica | `00b165be5cb89f5d1c579f64d65c6680955b863748c135805e6ef78be11c9a01` |
| Registro de afirmaciones | `9575a176f07ddea748aaeefae4a12cd4afd688f9800e7733853631968c83736c` |
| Release canónico | `92014dd9c4a2a21c950e1c9a13d40b130fa64ccdaea0e6ec4c0ba819b1aa3004` |
| `verify:v1` | `323321dbdc957dd99bf32b77f8603fd53bafc99e947ac3ef889b710e6dda87b8` |
| Resumen de controles, cada pasada | `325117893aaa0590655a3bff70000480e0f9dd11145ea8421c9d5831ce0f5dd5` |
| Intento de elaboración nativa auxiliar | `703c51d1dc5489d296256d269708c40758916b73f868ca72d2e2e42888f27b0b` |

Adjudicaciones históricas leídas de la copia aislada.

| Versiones | Veredicto literal | Soporte externo certificado |
| --- | --- | --- |
| v25, v26 | `INTERNAL_DIAGNOSTIC_PASS_SYNTHETIC_ONLY` | false |
| v27, v28, v30 | `BLOCKED_MULTIPLE_GATES` | false |
| v31, v34 | `BLOCKED_FOUNDATION_FIRST_GATES` | false |
| v29, v32, v33 | Sin recibo independiente de adjudicación en la cadena preservada | — |

## Separación calculada del diseño

Para ρ=0,9985, la norma inducida del oscilador de cuarto de vuelta es (7988009/47964≈166,54176). Con margen de pequeña ganancia 0,05, la suma de pesos compatible con ese criterio queda en (227829/79880090≈0,00285214). El banco pasivo tiene suma fija (7/5). Estos números proceden de las ecuaciones declaradas. La autoridad en fuerza requiere el recorrido sintético y sigue pendiente.

## Trabajos de cierre

El nuevo módulo requiere una auditoría completa de kernel en Lean 4.31.0 y un recibo verificable de `verify:v2`. Durante los intentos de elaborar el módulo en WSL se agotó el margen de recursos del host. Los arranques parciales y sus medidas se guardaron por separado. Tras la auditoría formal quedan el ajuste, el sello, la apertura y la reproducción de la corrida oficial. Silverbox, Bouc-Wen y el registro sintético de prueba permanecen cerrados en Ruta A. EMPS conserva el diagnóstico histórico `BLOCKED_EMPS_IN_DISTRIBUTION` de Camino 1C.

El ejecutable nativo auxiliar confirmó Lean 4.31.0 y se detuvo al leer `Mathlib/Tactic/Linter/MinImports.olean`, antes de producir un dictamen del módulo. Los hashes del objeto y sus dos segmentos coinciden con el inventario de la extracción de solo lectura. La causa del fallo del cargador permanece abierta. En la comprobación posterior quedaron aproximadamente 121 MiB libres en el volumen de sistema y el archivo de paginación reportó 6.335 MiB de uso sobre 6.335 MiB asignados. Se conserva el intento como diagnóstico, separado de cualquier futura auditoría oficial.
