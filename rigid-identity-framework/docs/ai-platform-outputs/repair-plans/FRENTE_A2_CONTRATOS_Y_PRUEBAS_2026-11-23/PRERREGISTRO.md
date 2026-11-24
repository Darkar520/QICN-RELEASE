# Frente A2 · Prerregistro

Fecha local 2026-11-23. Base A1 `3eeca4b`. Rama local `codex/frente-a2-contratos-y-pruebas`. Se aplican las fronteras de canon y la conservación declaradas en el plan y en A1. Cierre orientado a revisión matemática humana.

## Alcance y criterios de decisión

| Bloque | Resultado y condición de aceptación | Controles |
| --- | --- | --- |
| A2.1 · Bridge | Contrato de modelo condicionado por comando, seguimiento no asintótico y realización constructiva en cortes de cinta. Actualizar la jerarquía con tolerancias y capacidad declaradas. | Defecto ambiente positivo frente a defecto inducido cero. Obstrucciones por cobertura finita, persistencia sin contracción y pérdida de un bit activamente leído. |
| A2.2 · Paper IX | Añadir las dos flechas de retorno, probar invariancia, pequeña ganancia sobre fibras y margen de `C_op` mediante los siete canales y las comparaciones declaradas. | Pulso y sham emparejados, corte exacto de las flechas, y contraste de la vía mediada separado del camino directo por los puertos. |
| A2.3 · Pruebas | Siete demostraciones explícitas en Papers III, IV, VI, VIII y X. Desambiguar condiciones matemáticas que la prueba requiera. | Preservar IDs y la distinción entre inferencia interna, condición de habilitación y resultado observado. |
| A2.4 · Conciliación | Preservar todos los 929 IDs, corregir estados de prueba comprobados en fuente y reconciliar los nuevos enunciados con cobertura Lean pendiente. Recompilar fuentes y monolito. | Auditoría de concordancia, 0 errores finales, referencias indefinidas y etiquetas duplicadas. Contabilizar desbordes de línea frente a la línea base y mantener separada la deuda editorial previa. |

Las compilaciones y herramientas que escriben reportes se ejecutan en una copia byte a byte bajo `E:/QICN-PRESERVACION/2026-11-23-frente-a2/`. Se mantienen congelados los mismos directorios de A1 y se releva su SHA-256 antes y después. Frente B requiere la revisión del usuario una vez presentado el Frente A.

## Superación documentada antes de editar

### A2.1 · Cociente exacto y prueba del coste de memoria

1. **Implementación.** En `paper_bridge_operational_subjecthood/main.tex` se añadirá una familia $\Psi_c$ entre fibras de un modelo interno y se usará el máximo de métricas con ultramétrica de primer desacuerdo en cinta. Se conservará el contrato autónomo original y se añadirá una ruta equivariante con umbrales explícitos.
2. **Motivo.** El defecto $2\cdot3^{-(d+1)}$ compara dos composiciones en el espacio ambiente. Aplicar el mismo corte al codominio puede anularlo exactamente. El mapa de recorte no tiene por qué ser no expansivo en la distancia euclídea de la codificación ternaria.
3. **Mejora.** Se probará la factorización exacta por la cinta retenida en cada profundidad $d\ge7$, y la compatibilidad cofinal. Para la planta asimétrica se retendrá el estado Hilbert completo y la cinta hasta al menos el último bit leído. La contracción se certificará para épocas de paso D básico con inversión de bit opcional, bajo la fibra de prefijo común.
4. **Verificación y frontera.** Contraste de defecto en la cinta ambiente con equivariancia en el cociente, contraejemplo de truncar antes de un bit leído y cota $1/(2k)$ de error de reconstrucción con $k$ estados internos y fase circular. Registrar que conservar fase y memoria continua no equivale a realizarlas con memoria total finita. La contracción del reloj por épocas no se atribuye al comando aislado de inversión.

**Precisión antes de ampliar la prueba.** La realización de la jerarquía requiere un testigo conjunto de las seis cláusulas y equivariancia. Se verificarán las seis sobre el reloj por épocas D de la planta asimétrica, con el observable y las alternativas originales. La cota de fragmentación en ese reloj será $5/4$ por época porque una inversión seguida por D puede cambiar el código en más que la cota de un paso nativo. En la operación previa se conserva su reloj por primitivas y su propia cota.

### A2.2 · Estabilidad y margen con ambas flechas activas

1. **Implementación.** En `paper9_phenomenal_bridge_organization/main.tex` se añadirá retorno $\varepsilon_{\rm fb}\sigma w_1$ a fase, retorno acotado de $b_1$ a una coordenada Hilbert y lectura $\eta_\theta\sin(2\pi\theta)$ a cuerpo. Se preservará un corte de ambas flechas para las pruebas nativas y un corte sólo de retorno para la ablación.
2. **Motivo.** La cota de contracción de la planta previa es de fibras, y la adición de una perturbación global sin estructura podría consumir el margen de integración. Plantillas de entrada endógena y transiciones de control discretas no están cubiertas por una cota de Lipschitz continua sin hipótesis propias.
3. **Mejora.** Se probará un factor conjunto inferior a $7/8$ con fase y ganancia finales definidas en las mismas unidades. El uso de dos signos del comando de fase cancelará el retorno de mundo en la prueba de separación de factores. La fase añadida al puerto se acotará durante el contraste de seis pasos, dejando positivo el margen global incluso en modo de retorno activo.
4. **Verificación y frontera.** Cubos, filas de ganancia, margen de comparación, cronología de perturbación de fase en $t+2$, cuerpo en $t+3$ y mundo en $t+4$, con intervención que aísla la vía mediada. Criterio determinista y cota explícita sobre error de lectura de fase. El resultado corresponde a las ecuaciones de la planta, con las premisas de control declaradas.

## Reglas de parada

Detener integración ante fallo de puerta obligatoria, deriva de un área congelada o pérdida de una hipótesis necesaria para los resultados. Los controles nuevos son sintéticos y reproducibles en aritmética racional. Los veredictos v26, v27/v28/v30 y v31, el estado CN3 y el déficit histórico H4 se registran con su procedencia. La aprobación científica del Frente A sigue el protocolo de revisión del plan.
