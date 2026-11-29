# Transferencia de Opción 1 a un banco civil

Las magnitudes que siguen especifican una reproducción experimental. Los resultados del simulador conservan `external_support_certified=false` y `external_holdout_used=false`. La implementación física requiere validar qué mecanismo puede preparar e instrumentar la memoria con independencia del modelo que se pretende comparar. [Prerregistro](PRERREGISTRO_ETAPA_0_OPCION_1.md)

| Magnitud | Diseño |
| --- | --- |
| Canal de entrada | Dos actuadores en V. Cota absoluta de 0,20 V por eje. |
| Estado y sensor | Caja absoluta de 0,35 V por estado y 0,25 V por sensor. Radio de proyección de 0,125 V por eje. Lectura auxiliar entre 0 y 1 V. |
| Cadencia | 100 Hz. Periodo nominal de 0,01 s. |
| Preparación | Estado de planta y lectura anterior nulos. En las ramas nominales, memoria inicial s·a·[0,105, 0,081] V, con s∈{−1,+1} y a∈[0,97,1]. Una preparación verificada debe medirse por un canal independiente. |
| D | Pulso de 0,16 s de amplitud s·a·[0,150,0,080] V. Continuar a cero con 0,24 s de asentamiento. Tres muestras a partir de cada horizonte de 0,08, 0,32, 1,28 y 2,56 s. |
| R | Secuencia de extremos s·a·([0,0], [0,195,0,080], [−0,135,−0,075], [0,105,0,060], [0,0]) V. Rampas lineales de 0,03 y 0,12 s y mesetas de 0,24 s. Medir los cuatro extremos de sensor y la lectura correspondiente. |
| Intervenciones | Pulso u₁=0,010·s·a V y modulación u₂=0,003·s·(−1)ᵗ V. Borrado en m=0. Trasplante por inversión de signo. Los brazos off apagan la modulación y off-target suma 0,0004 V al segundo canal. Medir los pasos 2, 3 y 4. |
| Salida conservada | RMS entre observación y pronóstico, con normalización común de 3 V. Cada brazo entrega 12 valores ordenados y un ID opaco. |
| Cadencia ciega mínima | Diez brazos por unidad. Cada ranura ocupa 3,30 s en el expediente para separar adquisición y puntuación por igual. Tiempo de secuencia de 33 s por unidad, más las operaciones físicas de preparación, conmutación, limpieza y control que excedan la ranura. |

La dinámica nominal distingue los extremos de la entrada de los extremos del sensor. La rama R exige comparar ambos por separado. Para atribuir la invariancia a la proyección se comprueba el tope del primer eje, el retorno al interior y la ausencia de excursiones adicionales en el camino del sensor. La rampa y la meseta se miden sobre datos crudos. Durante una espera interior, el estimando mecánico constante es m−y y la constancia de m aparece tras asentamiento.

El reinicio histórico usa incrementos de sensor de +0,4 V y −0,125 V, con radio de incertidumbre 0,00001 V por incremento. Su comprobación aritmética compara amplitud y tolerancia dentro de la caja. La preparación de memoria posterior a ese reinicio es un requisito adicional. En el simulador es una asignación controlada de estado. El laboratorio debe acreditar un actuador de preparación o demostrar que otro procedimiento reproducible alcanza el estado medido con esa misma caja y sin transferir información de la reserva.

Esta condición tiene una justificación cuantitativa. Para las matrices nominales, `‖A+BHC‖∞=332729/1048576`, `‖B‖∞=17/64` y `‖BW‖∞=85/4096`. Desde x=0, la cota geométrica con `‖u‖∞≤1/5` y `‖m‖∞≤1/8` da `‖x‖∞≤292128/3579235` y `‖y‖∞≤27387/650770 ≈0,042084 V`. Si también m₀=p₀=0, antes de la primera saturación la suma telescópica da m=y. Esa cota es menor que 0,125 V, así que el tope es inalcanzable desde esa inicialización usando solo los dos actuadores nominales. La precarga común es, por tanto, una condición de transferencia que debe probarse en el banco físico.

La misma cota prueba que el segundo eje permanece interior en la simulación nominal de R. Antes de cualquier primer contacto de ese eje, `|m₂|≤0,081+27387/650770<0,125 V` por el telescopado con `p₀=0`. Esto descarta el primer contacto independientemente de que sature el primer eje. La comprobación de monotonía por tramo se aplica al eje que alcanza el tope. En el segundo, la igualdad de extremos del sensor controla directamente la diferencia de memoria entre velocidades.

El ruido nominal del canal simulado tiene amplitud 0,00002 V. Para cada contraste de ventaja, la penalización instrumental autorizada debe satisfacer `ε < (media prevista − 0.004 − radio EB)/2` con un piloto externo y un soporte justificable. Un numerador no positivo exige un contraste con mayor efecto, un radio estadístico menor o una revisión de viabilidad antes de adquirir. Las firmas de fixture tienen cinco roles de software. La transferencia exige cinco custodios independientes y validación de la asignación, desidentificación, ruido, fase, saturación y recuperación del instrumento.

El máximo de la rejilla es de 768 bloques. A 33 s por bloque, el límite de secuencia es de 7 h 2 min 24 s por régimen y 21 h 7 min 12 s para los tres, más la preparación física. Estos tiempos son cotas de planificación. El término de rango del radio Empirical Bernstein a 768 bloques es `14·log(1920)/(9·767) ≈ 0,01533263`, aun con varianza nula. La media del contraste debe superar `0,01933263` con varianza e instrumento ideales para que el límite inferior exceda el margen de 0,004. Una resolución de voltaje más fina por sí sola no elimina ese término.

## Dictamen con la reserva sintética adjudicada

| Régimen | N congelado | Secuencia física estimada | ε instrumental usado, normalizado |
| --- | ---: | ---: | ---: |
| S | 768 | 7 h 2 min 24 s | 0,000019483668562488983 |
| C1 | 256 | 2 h 20 min 48 s | 0,00001946694764703908 |
| C2 | 768 | 7 h 2 min 24 s | 0,000019323353646962166 |
| Total | 1.792 | 16 h 25 min 36 s | — |

S fue diagnóstico en el techo de recursos. La media combinada del piloto fue 0,00121460638 y la de reserva 0,00122076429, ambas por debajo del margen 0,004. Al mantener el efecto de piloto, incluso el límite ideal de varianza e instrumento nulos carece de tamaño que alcance el margen. A 768 bloques, las tolerancias instrumentales calculadas contra el mejor rival por bloque fueron negativas en D, R y D+R. El protocolo actual carece de una resolución instrumental compatible con la decisión conjunta a ese tamaño.

El rival contractivo sí mostró separación individual de diagnóstico en D, R y D+R. Su límite inferior combinado fue 0,02646103. Manteniendo las medias y varianzas observadas, el requisito más estricto de los tres contrastes individuales es el de R, `ε < 0,00785189545` en la métrica normalizada, que equivale a una cota de error RMS menor que 0,02355568636 V para el presupuesto instrumental. Es una extrapolación aritmética sobre un escenario sintético. La GRU, el leaky libre y el rival homotópico potencial quedaron sin separación estadística individual.

En los 768 bloques de S, el primer eje tocó el tope inicial y volvió al interior según el protocolo. La diferencia máxima entre extremos de sensor de ambas velocidades fue `4,2237047193×10⁻¹⁴ V`. Los máximos absolutos de entrada, estado, sensor y memoria fueron 0,19499726, 0,07375698, 0,03750580 y 0,125 V. La diferencia máxima entre lecturas de las dos velocidades fue 0,00003930783 V con ruido simulado incluido. La precarga y el sensor independientes siguen siendo requisitos previos de un banco físico. [Detalle de resultados](EJECUCION_OPCION_1.md)
