# Veta 6 · Prerregistro del 1 de enero de 2027

BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false

Base `c59808f0b0c464135975cd0a99e1d625ebab8d44`. Orden de trabajo previsto en cinco commits, prerregistro, dos entregas Lean, experimento y conservación v14. Toda medición lleva la etiqueta `internal_synthetic_controlled_experiment`.

## Posición frente a los antecedentes

Los subniveles invariantes y la estimación de regiones de atracción son clásicos en [Khalil](https://lewisgroup.uta.edu/Lectures/hassan%20Khalil%20Nonlinear%20Systems%20%283rd%20Edition%29.pdf). El control local y global con actuadores saturados cuenta con el desarrollo sistemático de [Tarbouriech, Garcia, Gomes da Silva y Queinnec](https://link.springer.com/book/10.1007/978-0-85729-941-3). Aquí la misma entrada instantánea puede conservar memorias distintas. El recorte opera sobre estado más desplazamiento proyectado, con fuerzas sumadas por la síntesis adjunta en Hilbert. Puede persistir energía en una fibra de equilibrios.

Separamos las IQC de [Megretski y Rantzer](https://services.montefiore.uliege.be/systems/grad04/megretski97.pdf) y la búsqueda convexa O’Shea–Zames–Falb para restricciones de pendiente descrita por [Carrasco, Heath y Turner](https://doi.org/10.1016/j.ejcon.2015.10.003) de su aplicación al residuo de una proyección con historia. [Kulkarni y Safonov](https://doi.org/10.1109/CDC.2001.980064) ya advierten sobre la pérdida de positividad incremental incluso sin memoria. Investigaremos qué pares y filtros sobreviven en este modelo.

Usaremos la eliminación de Schur de [Boyd y colaboradores](https://web.stanford.edu/~boyd/lmibook/lmibook.pdf) y contrastaremos con la exploración segura de reguladores lineales de [Dean y colaboradores](https://arxiv.org/abs/1809.10121). Aquí interesa el peso de un umbral de histéresis con incertidumbre acotada. No se atribuye prioridad mundial.

## Hipótesis y reglas de parada

* D1. Intentar primero una expulsión por fuerza excesiva incluso con raíz única. ¿Cuándo basta el estado actual para autorizar el siguiente paso? Usar monotonicidad antes de acreditar Huber, inducción por prefijos y, bajo contracción, subniveles para entradas persistentes. No inferir convergencia del estado completo de una suma de incrementos.
* D2. Intentar primero dos memorias elásticas estacionarias y dos saturaciones coincidentes con residuos distintos. ¿Es necesario anular todos los retardos y adelantos del FIR universal? Buscar ciclos con memoria distinta y entrada común en la familia de Closed 1 variando la ganancia. Probar por separado el balance incremental pasivo y la contracción con excitación suficiente. Detener toda generalización invalidada por un solo par admisible.
* D3. Intentar primero perder el margen fuera de la caja, confundir un umbral por un comando excesivo y salir del tubo. ¿Qué ganancia da simultáneamente raíz única, margen y radio uniforme? Acotar el comando nominal con realimentación de posición y último incremento medidos, sin conocer la memoria ni los parámetros reales. Reservar espacio para preparación y reversa, y propagar el error hasta la segunda diferencia. Rechazar diseños sin holgura estricta.

## Experimento congelado

CPU de un hilo, float64, NumPy y SciPy. Unidades normalizadas de desplazamiento, fuerza, energía y peso. Reportar máximos y primeras salidas por celda, sin intervalos poblacionales. Tolerancia absoluta de redondeo 1e-11 para balances y cotas. Registrar fallos incluso si invalidan la predicción. Detener ante contaminación de estimador, dependencia nueva de Mathlib o fallo de compuerta obligatoria.

1. D1. Repetir C1 con ρ=0.99, f=3, k=2,4 y H=1,2, 256 pasos desde cero, seno resonante hasta 159 inclusive. Predicción de cuatro salidas con amplitud 0.24 y ninguna al 50% y 100% de la amplitud certificada por energía. Exceso menor que 1e-11. Acotar la transición observada por bisección entre certificado y 0.24 sin asumir monotonía global. Distinguir presupuesto finito e invariancia persistente.
2. D2. Ganancia de diferencias ≤1 en puerto pasivo unitario desde estados iguales. Fibra de radio uno con distancia constante uno. Producto FIR negativo para h₁=1/2. Comparar Closed 1 con ganancia aumentada, 256 pasos o más. Buscar crecimiento de suma de cuadrados por repetición de un ciclo, sin prejuzgar el signo en la planta original.
3. D3. Caja centrada en K=0.1001 y p=0.95, semianchos 1e-5, malla 3×3, semillas 6,16,26, errores de fuerza y lectura ≤1e-4, radios 0.5 y 1, h=0.125, D=4. Seleccionar por margen positivo y menor perturbación entre ganancias factibles. Autovalores mínimos >0, cero salidas, error máximo ≤4 veces el error efectivo de carga dividido por h. Preparaciones de signos opuestos desde estados reiniciados. Separar acceso del simulador y del estimador.
4. Controles de proceso. Exigir código 2 y stderr vacío ante caja violada, Schur inviable, exceso de energía, filtración de planta o memoria, FIR positivo y excesos de parámetros u operaciones. En ambos programas -S -B debe dar BLOCKED_PYTHON_ENV con el mismo código y silencio. Dos ejecuciones consecutivas deben coincidir byte a byte. Mutar contadores en ambas direcciones y un byte de contenido.
