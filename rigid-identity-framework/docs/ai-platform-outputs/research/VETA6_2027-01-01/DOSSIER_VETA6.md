# Veta 6 · Cuándo es seguro excitar una memoria

BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false

**Evidencia interna.** Todo resultado numérico de este dossier pertenece a `internal_synthetic_controlled_experiment`. Base `c59808f0b0c464135975cd0a99e1d625ebab8d44`. El [prerregistro](PRERREGISTRO_ETAPA_0.md) distingue las predicciones de los diagnósticos añadidos. Las demostraciones se refieren al modelo matemático. Las cifras proceden de una simulación sintética sin datos de terceros.

## Para leer sin las ecuaciones

**D1.** Una garantía de disipación válida hasta cierta velocidad no basta para saber si el siguiente paso caerá dentro del intervalo. Aquí se calcula primero el peor desplazamiento compatible con la energía disponible. Si cabe, se descuenta la disipación y se repite. Para las cuatro señales que escapaban en Veta 5 se obtiene una amplitud suficiente mucho menor que la transición que vimos al simular. Conviene distinguir las dos cifras al diseñar una sonda.

**D2.** Se pueden estabilizar dos ejecuciones por separado y aun así mantenerlas indefinidamente separadas. Construimos dos preparaciones desde reposo y luego aplicamos exactamente la misma fuerza periódica. Al aumentar la ganancia a cinco, los desplazamientos difieren en cada paso del ciclo. La diferencia consume energía cuadrática acumulada sin límite. La ganancia uno de la prueba original se comportó de otra manera en este ensayo.

**D3.** Para pesar una memoria se la prepara en ambos sentidos y se invierte el movimiento. El controlador sólo manda fuerza. Conoce una aproximación de la planta y observa posición y último incremento. Podemos limitar el error que produce la fuerza de reacción desconocida. Una parte de esa holgura protege el tubo y otra mantiene separados los umbrales. La sonda exige más energía que la admitida por el primer certificado. Se autoriza por una segunda desigualdad específica de los dos comandos.

## Mejoras de Frontera sobre la Especificación Base

| Refinamiento formal | Motivo matemático | Ganancia demostrada |
|---|---|---|
| Predictor antes de Huber en Hilbert y suma ponderada de cuadrados en el resonador | El cambio de fuerza se opone al paso | Radio explícito por prefijos, sin suponer la pertenencia futura al tubo |
| Detectabilidad con resto de memoria | Un equilibrio puede almacenar energía sin moverse | Invariancia con fuerza persistente incluso con un término residual positivo |
| Equivalencia FIR con coeficientes reales de ambos signos | Un único residuo diferente aísla cualquier retardo o adelanto | La clase universal queda reducida al término instantáneo |
| Ciclos alcanzables y balance de Popov para toda la semirrecta de ganancias | La desigualdad ordinaria no controla diferencias | Pérdida de ganancia incremental finita con estado inicial común y diferencia de entrada de soporte finito |
| Condición estricta de Schur equivalente y peor esquina simultánea | El margen disminuye al aumentar K y p | Diseño uniforme para una caja completa y raíz única incluso al perder el margen |
| Desplazamiento de la memoria auxiliar durante la reversa | El error de fuerza afecta preparación y lectura | Teorema único de seguridad y error para las doce acciones por umbral |

### Alcance bibliográfico

El [contraste previo](PRERREGISTRO_ETAPA_0.md) sitúa estas pruebas frente a Khalil, Tarbouriech y colaboradores, Megretski–Rantzer, Carrasco–Turner–Heath, Kulkarni–Safonov, Boyd y colaboradores y Dean y colaboradores. El cálculo de subniveles, la monotonía de la proyección, las IQC y la eliminación de Schur son clásicos. La distinción entre positividad e incrementalidad también tiene antecedentes para no linealidades sin memoria. Aquí el grafo instantáneo se recorre con entradas iguales a la diferencia entre el punto deseado y la memoria anterior. La fuerza de varios canales vuelve al mismo espacio por síntesis adjunta. La contribución local consiste en las constantes, los testigos verificables y la composición de esos argumentos para este banco. No se ha establecido prioridad bibliográfica general.

## D1 · Dos certificados para dos tipos de perturbación

Usamos $m_i^+=\operatorname{clip}_{[-r_i,r_i]}(m_i+d)$, $Q=\sum_i\alpha_i m_i$, $v$ el incremento previo y $x^+=x+d$. El paso de Veta 5 satisface

$$
d+3B(Q^+-Q)=p v-Kx-BQ+w,\qquad
V=(Kx^2+pv^2+B\sum_i\alpha_i m_i^2)/2 .
$$

En la cota escalar de energía se suponen pesos, p, K y B no negativos, memoria admisible y $g,D>0$. Por monotonía, $(Q^+-Q)d\ge0$. Aplicar Cauchy ponderado al lado derecho, o completar cuadrados como en `predictor`, da

$$
d^2\le 2L(V+gw^2),\quad L\ge K+p+B\sum_i\alpha_i+1/(2g),\qquad E_{\max}=D^2/(2L).
$$

En Hilbert, con $P$ el puerto del banco tras proyectar y $z=d+(a+b)(P(d)-P(0))$, se obtiene $\|d\|\le\|z\|$. El caso general requiere una cota del puerto libre a partir del presupuesto actual y $\|c_i\|D\le D_i$. No se postula el tamaño del paso resuelto. La realización escalar anterior suministra la cota libre explícita. El marco inferior de la forma regional y el balance de planta siguen siendo hipótesis estructurales.

Escribimos $M=1-K/2-p+B\sum_i\alpha_i\rho_{in}(r_i,D)$, con el coeficiente regional óptimo de Veta 5. Si $4g(M-\eta)\ge1$ y $\eta>0$, una vez autorizado el paso vale

$$
V^++\eta d^2+(p/2)(d-v)^2\le V+gw^2.
$$

Para $V_0+g\sum_{t<T}w_t^2\le E_{\max}$, la no negatividad de cada sumando y el balance del prefijo anterior autorizan el siguiente paso. Resultan el tubo en todo el horizonte y $\sum d_t^2\le(V_0+g\sum w_t^2)/\eta$. Con fuerza nula, esto fuerza $d_t\to0$. No establece atracción del origen de todas las memorias. Con p=K=1, B=2, un canal de radio y peso uno y D=3, el margen es 1/18. Desde cero, w=10 produce d=4. Por ejemplo g=10, η=1/40 y L=5 satisfacen las condiciones, pero el coste es 1000 frente a 0.9. La unicidad de la raíz se mantiene. El mismo banco con K=2 pierde el margen. Para cualquier caja que incluya K=1 y tenga extremo superior inferior a 10/9 con p=1, este segundo valor queda fuera de la caja certificable.

### Fuerzas persistentes

Para K y p positivos, sean $A=9(1-p)^2+2Kp$, $F=9p^2+2Kp$ y $C=\tfrac32(5B\sum\alpha_i r_i)^2+KB\sum\alpha_i r_i^2$. Descomponiendo Kx en los términos de d, v−d, fuerza externa y reacción acotada se obtiene $2KV\le Ad^2+F(d-v)^2+9w^2+C$. Tomar $0<\ell\le\min(\eta/A,p/(2F),1/(2K))$. Para $|w|\le R$,

$$
V^+\le qV+(g+9\ell)R^2+\ell C,\quad q=1-2K\ell.
$$

Basta imponer $V_{\max}+gR^2\le E_{\max}$ y $(g+9\ell)R^2+\ell C\le(1-q)V_{\max}$. Aplicar `safe_step`, `persistent_decay` y `persistent_tube` en ese orden. El límite con R=0 conserva un resto de memoria. Para C1 elegimos η=M/2, g=1/(2M), L mínimo, ℓ al 99 % del mínimo de las dos primeras restricciones, verificando q positivo. Vmax es el punto medio entre C/(2K) y Emax. R es la mayor amplitud permitida por las dos desigualdades para esa elección.

## D2 · Qué cambia al restar trayectorias

Para dos proyecciones sobre el mismo convexo cerrado no vacío de Hilbert, sean u la diferencia anterior, s la nueva, d la diferencia de excitaciones y P=u+d−s la diferencia de residuos. Entonces

$$
\langle s,d\rangle=\tfrac12(\|s\|^2-\|u\|^2+\|s-u\|^2)+\langle P,s\rangle,
\qquad \langle P,s\rangle\ge0 .
$$

La suma ponderada por canales da el balance exacto del banco. En `incremental_gain` se conserva incluso la energía del movimiento relativo. Con almacenamiento de planta W no negativo, μ positivo, g no negativo y balance incremental de planta como en el enunciado, se obtiene ganancia de norma a lo sumo √(g/μ) desde estados iguales con almacenamiento incremental inicial cero. El término de Popov sobre la diferencia exige exactamente $(s-u)P\ge0$ en escalares. En elasticidad P=0. Con excitación cero cualquier memoria admisible permanece fija, lo que impide sincronización universal en todo banco con al menos dos memorias admisibles. El caso degenerado de una sola memoria queda excluido.

Una entrada común ≥2r borra la diferencia escalar en un paso. Para una proyección curva, si los dos normales aportan al menos a y b veces la distancia cuadrática en sus respectivas direcciones, el factor es 1/(1+a+b) para a+b positivo. En la bola de radio r cada aporte puede tomarse como la longitud del normal dividida por 2r. Para el elipsoide con espectro entre α y β y radio exterior R, los normales λQz aportan al menos λα/2. Con pasos de norma ≥L>2R, ambas λ son ≥(L−2R)/(βR). Se recupera el factor por paso de `ellipsoid_stop_exponential_synchronization` y su potencia bajo entrada común. La conversión geométrica usa las pruebas previas de [elipsoides](../../../../lean/QICNLeanV2/EllipsoidSynchronization.lean) y [bolas](../../../../lean/QICNLeanV2/WipingOutAndSynchronization.lean). El lema nuevo admite entradas distintas y controla la distancia por la de los puntos antes de proyectar.

**FIR.** Para taps no actuales en tiempos distintos, escoger puntos de proyección (1,0) en un único tap y (0,0) en los demás. En el instante evaluado usar (2,1) o (1,2). Ambos saturan a uno y la diferencia de residuos es ±1. Los productos son −h y h. La entrada que prescribe cada punto existe por resta de la memoria. Incluso con inicialización común y suma temporal se puede aislar el único residuo distinto, antes o después del tap. Esto clasifica la forma indicada en el encargo con término actual unitario y sin condiciones adicionales. No descarta multiplicadores matriciales que mezclen otros puertos o IQC restringidas a una planta.

**Ciclo.** Para K=1, p=0, radio y peso uno, el almacenamiento ordinario es $(x^2+Bm^2)/2$. Para todo B≥0, su incremento más $d^2/4$ queda acotado por $w^2$. El test de trabajo de cuatro pasos de Veta 5 se escala linealmente en B y sigue siendo negativo para B positivo. Con B=5, desde reposo aplicar (−35,−17) o (−241/8,−161/8). Se llega a (−39/2,−1/2) y (−121/8,−1). Luego repetir (40,9,27,−40,−9,−27). Las diferencias de paso se repiten cada seis instantes. `forced_cycle` comprueba cada transición y `incremental_energy_growth` da al menos 25T/256 en T pasos comunes y exactamente 11275T/64 en 6T pasos. El mínimo por paso se alcanza y la suma por período se prueba en Lean. La energía de entrada diferencial total es 33.53125. Incluso truncando la fuerza común tras cualquier número de períodos se excluye una ganancia incremental uniforme finita sobre horizontes arbitrarios. La continuación periódica tiene energía individual infinita. No se afirma que los ciclos sean atractores ni que B=5 sea el umbral mínimo.

## D3 · De la caja de incertidumbre al peso

Para $g>0$, la positividad estricta de la forma de matriz

$$
\begin{pmatrix} M-\eta & -1/2\\ -1/2 & g \end{pmatrix}
$$

equivale a $4g(M-\eta)>1$. El margen mínimo y el mayor L necesario coinciden en la esquina superior (K,p). Con parámetros no negativos, η positivo y L elegido allí, `robust_design` da a la vez unicidad, margen, radio positivo e invariancia con energía acotada. Aplica `resonator_invariance` con la misma constante L para toda la caja. El cálculo es algebraico. El autovalor numérico es una comprobación adicional. La síntesis discreta prueba B en orden creciente de perturbación sobre {0.0001, 0.0005, 0.001, 0.002, 0.004}. Usa sólo radios y masa total uno. Se sustituye el crédito medio por el mínimo sobre canales. La búsqueda se detiene en el primer diseño factible, sin reivindicar optimalidad continua.

El controlador manda $w=t+K_0 x-p_0v+\delta u$. Si los dos errores paramétricos están acotados por δ y $|x|,|v|\le D$, la ecuación implícita y el soporte del banco dan

$$
|d-t|\le\xi=2\delta D+\varepsilon_u+5B\sum_i\alpha_i r_i .
$$

La simulación usa la cota pública $\sum\alpha_i r_i\le1$. Cada rama sale de reposo con memoria desconocida, común en ambas preparaciones. Se manda ±A, luego −2s, con s en {τ−h,τ,τ+h}. Si |A| y 2(τ+h) dejan ξ de holgura, el primer paso también garantiza las dos cotas cinemáticas del segundo. En los ensayos A=2. La lectura de posición e incremento se supone exacta. Sólo el puerto de fuerza leído lleva ruido.

En preparación ideal se exige |A|≥2r por canal. Con A≥2r+ξ el lema `reset_slack` usa `shortfall` para asegurar borrado exacto positivo. En el borde, por no expansividad, el error de memoria es ≤ξ. Absorber el desplazamiento errado del segundo comando en la memoria previa a la reversa cuesta otro ξ. La memoria auxiliar de `branch_safe` sólo representa el argumento de la proyección. `imperfect_reversal` admite ese argumento desplazado. La perturbación equivalente de la abscisa de cada quiebre es ≤ξ porque la reversa multiplica por dos. Si h+ξ<Δ, `separated_actual` impide cruzar un vecino, además de la separación geométrica de M4. Para h>0 y h≤τ se obtiene por `noisy_second_difference_recovers_canonicalWeight`

$$
|\widehat W_h-W|\le 4(\varepsilon_y+2\xi\sum_i|\alpha_i|)/h .
$$

La cota de detección controla el error absoluto. No garantiza que todo peso pequeño se distinga de cero. El teorema conjunto `safe_identification` emplea únicamente tres pares de lecturas. La extensión por la carga ideal fuera de esos puntos es un artificio de prueba. El estimador sólo recibe lecturas y h. En el control de ruptura, sobre el ejemplo de Veta 1 con umbrales 1 y 3, un error de reversa −4(s−2) transforma una semianchura 1/2 en 3/2 y el peso aparente en 2 pasa de cero a diez. Lean verifica también las fuerzas perturbadas en las dos ramas. Con K=0.1001, p=0.95, B=0.01, pesos 6 y 4, A=6 y D=8 el margen sigue siendo positivo. La perturbación suma al desvío de desplazamiento la reacción $B(3Q^+-2Q)$ evaluada en el paso alterado. Cuesta como máximo 2+0.9, dentro del límite 3. Todos los pasos permanecen dentro del tubo y aun así falla la identificación. Esta construcción adversaria es independiente de la malla numérica de D3. Es sesgo forzado del estimador de segunda diferencia para ese error, sin conclusión minimax para todos los estimadores.

## Índice de declaraciones

Las dos fuentes se importan desde el agregado. Cada fila identifica una declaración pública nueva y su línea. Los símbolos auxiliares generados por Lean también pasan por el auditor.

### RegionalIncrementalStop

| Línea | Tipo | Nombre |
|---:|---|---|
| [18](../../../../lean/QICNLeanV2/RegionalIncrementalStop.lean#L18) | theorem | `ce_v6_exit` |
| [24](../../../../lean/QICNLeanV2/RegionalIncrementalStop.lean#L24) | theorem | `elastic_fibre` |
| [33](../../../../lean/QICNLeanV2/RegionalIncrementalStop.lean#L33) | theorem | `prescribe_graph` |
| [38](../../../../lean/QICNLeanV2/RegionalIncrementalStop.lean#L38) | def | `sat` |
| [42](../../../../lean/QICNLeanV2/RegionalIncrementalStop.lean#L42) | theorem | `fir_iff_zero` |
| [64](../../../../lean/QICNLeanV2/RegionalIncrementalStop.lean#L64) | theorem | `popov_exact` |
| [68](../../../../lean/QICNLeanV2/RegionalIncrementalStop.lean#L68) | theorem | `joint_reset` |
| [74](../../../../lean/QICNLeanV2/RegionalIncrementalStop.lean#L74) | def | `orbit` |
| [79](../../../../lean/QICNLeanV2/RegionalIncrementalStop.lean#L79) | def | `drive` |
| [81](../../../../lean/QICNLeanV2/RegionalIncrementalStop.lean#L81) | def | `travel` |
| [85](../../../../lean/QICNLeanV2/RegionalIncrementalStop.lean#L85) | theorem | `forced_cycle` |
| [97](../../../../lean/QICNLeanV2/RegionalIncrementalStop.lean#L97) | theorem | `incremental_energy_growth` |
| [119](../../../../lean/QICNLeanV2/RegionalIncrementalStop.lean#L119) | theorem | `convex_exact` |
| [135](../../../../lean/QICNLeanV2/RegionalIncrementalStop.lean#L135) | theorem | `incremental_gain` |
| [159](../../../../lean/QICNLeanV2/RegionalIncrementalStop.lean#L159) | theorem | `hilbert_predictor` |
| [171](../../../../lean/QICNLeanV2/RegionalIncrementalStop.lean#L171) | theorem | `energy_tube` |
| [188](../../../../lean/QICNLeanV2/RegionalIncrementalStop.lean#L188) | theorem | `persistent_tube` |
| [199](../../../../lean/QICNLeanV2/RegionalIncrementalStop.lean#L199) | theorem | `cycle_reachable` |
| [210](../../../../lean/QICNLeanV2/RegionalIncrementalStop.lean#L210) | theorem | `family_popov` |
| [223](../../../../lean/QICNLeanV2/RegionalIncrementalStop.lean#L223) | theorem | `curved_contraction` |
| [238](../../../../lean/QICNLeanV2/RegionalIncrementalStop.lean#L238) | theorem | `hilbert_invariance` |
| [267](../../../../lean/QICNLeanV2/RegionalIncrementalStop.lean#L267) | theorem | `bank_exact` |

### RobustForceSynthesis

| Línea | Tipo | Nombre |
|---:|---|---|
| [19](../../../../lean/QICNLeanV2/RobustForceSynthesis.lean#L19) | def | `margin` |
| [22](../../../../lean/QICNLeanV2/RobustForceSynthesis.lean#L22) | def | `V` |
| [25](../../../../lean/QICNLeanV2/RobustForceSynthesis.lean#L25) | def | `step` |
| [29](../../../../lean/QICNLeanV2/RobustForceSynthesis.lean#L29) | theorem | `ce_margin` |
| [34](../../../../lean/QICNLeanV2/RobustForceSynthesis.lean#L34) | theorem | `schur_iff` |
| [53](../../../../lean/QICNLeanV2/RobustForceSynthesis.lean#L53) | theorem | `predictor` |
| [86](../../../../lean/QICNLeanV2/RobustForceSynthesis.lean#L86) | theorem | `regional_decay` |
| [108](../../../../lean/QICNLeanV2/RobustForceSynthesis.lean#L108) | theorem | `safe_step` |
| [115](../../../../lean/QICNLeanV2/RobustForceSynthesis.lean#L115) | theorem | `resonator_invariance` |
| [134](../../../../lean/QICNLeanV2/RobustForceSynthesis.lean#L134) | theorem | `robust_design` |
| [161](../../../../lean/QICNLeanV2/RobustForceSynthesis.lean#L161) | theorem | `port_cap` |
| [167](../../../../lean/QICNLeanV2/RobustForceSynthesis.lean#L167) | theorem | `feedback_cap` |
| [180](../../../../lean/QICNLeanV2/RobustForceSynthesis.lean#L180) | theorem | `split_force` |
| [186](../../../../lean/QICNLeanV2/RobustForceSynthesis.lean#L186) | theorem | `detect` |
| [212](../../../../lean/QICNLeanV2/RobustForceSynthesis.lean#L212) | theorem | `persistent_decay` |
| [229](../../../../lean/QICNLeanV2/RobustForceSynthesis.lean#L229) | def | `drift` |
| [232](../../../../lean/QICNLeanV2/RobustForceSynthesis.lean#L232) | def | `command` |
| [236](../../../../lean/QICNLeanV2/RobustForceSynthesis.lean#L236) | theorem | `track` |
| [252](../../../../lean/QICNLeanV2/RobustForceSynthesis.lean#L252) | def | `branch` |
| [257](../../../../lean/QICNLeanV2/RobustForceSynthesis.lean#L257) | theorem | `branch_safe` |
| [287](../../../../lean/QICNLeanV2/RobustForceSynthesis.lean#L287) | def | `readError` |
| [290](../../../../lean/QICNLeanV2/RobustForceSynthesis.lean#L290) | theorem | `safe_pair` |
| [316](../../../../lean/QICNLeanV2/RobustForceSynthesis.lean#L316) | theorem | `robust_stencil` |
| [336](../../../../lean/QICNLeanV2/RobustForceSynthesis.lean#L336) | theorem | `separated_actual` |
| [348](../../../../lean/QICNLeanV2/RobustForceSynthesis.lean#L348) | theorem | `reset_slack` |
| [354](../../../../lean/QICNLeanV2/RobustForceSynthesis.lean#L354) | theorem | `ce_probe` |
| [363](../../../../lean/QICNLeanV2/RobustForceSynthesis.lean#L363) | theorem | `ce_command_alias` |
| [426](../../../../lean/QICNLeanV2/RobustForceSynthesis.lean#L426) | theorem | `safe_identification` |

## Tablas de medición

**internal_synthetic_controlled_experiment**. Una CPU con un hilo, float64, Python 3.12, NumPy 2.2.6 y SciPy 1.15.3. Las magnitudes se expresan en unidades normalizadas del modelo. Las tablas redondean para facilitar lectura. Se incluyen todos los decimales emitidos en el JSON. El dominio estadístico es la malla fija. Se usan extremos observados, sin inferencia poblacional. La tolerancia absoluta 1e−11 controla balances en estas entradas, sin constituir aritmética de intervalos.

### D1 · Celdas heredadas

ρ=0.99, p=ρ², K=3(1−p), θ=acos((1+p−K)/(2ρ)), B=H sen(θ)/5. Radios i/k, pesos proporcionales al radio. Desde reposo, fuerza de amplitud 0.24 por sen(θt) durante 160 pasos y 96 de cola libre. Se detiene al primer paso fuera del tubo de radio 3 y se conserva ese paso, con índice inicial cero. La bisección de 26 iteraciones sólo encierra una transición local entre un ensayo sin salida y otro con salida. La amplitud segura es √(Emax/(g Σ sen²(θt))) sobre los primeros 160 instantes.

| k | H | M | Emax | Vmax | R | A segura | Intervalo observado | A alta / segura | t | d de salida |
|---:|---:|---:|---:|---:|---:|---:|---|---:|---:|---:|
| 2 | 1 | 0.00154896982 | 4.12824915 | 2.33191027 | 0.00205525758 | 0.0126693758 | [0.13253231817, 0.13253232156] | 10.460841 | 43 | -3.06503655 |
| 2 | 2 | 0.0130479396 | 3.91218967 | 3.00897456 | 0.0122008664 | 0.0357957703 | [0.19133278356, 0.19133278660] | 5.345123 | 69 | -3.00875677 |
| 4 | 1 | 0.000534354835 | 4.13209528 | 2.28316713 | 0.000719370859 | 0.00744476215 | [0.12659867821, 0.12659868168] | 17.005067 | 43 | -3.16779348 |
| 4 | 2 | 0.0110187097 | 3.91910361 | 2.81281052 | 0.0114233685 | 0.0329237681 | [0.17963943176, 0.17963943485] | 5.456223 | 57 | 3.03311078 |

| k | H | Pico al 50 % | Pico al 100 % | Pico persistente | Máximo exceso | Salidas |
|---:|---:|---:|---:|---:|---:|---:|
| 2 | 1 | 0.026815241 | 0.053630483 | 0.00870007 | 1.51762e-34 | 0 |
| 2 | 2 | 0.038354824 | 0.076709648 | 0.026146222 | 4.91424e-34 | 0 |
| 4 | 1 | 0.015757137 | 0.031514275 | 0.0030451545 | 0 | 0 |
| 4 | 2 | 0.035277501 | 0.070731142 | 0.024480059 | 0 | 0 |

Las doce corridas autorizadas suman 3072 pasos. El seno persistente dura los 256 pasos a amplitud R. La prueba cubre cualquier duración. El exceso toma la parte positiva máxima de los residuos de predictor, balance acumulado, disipación por paso y, cuando corresponde, decaimiento y subnivel. El seno resonante sobrepasa ampliamente el presupuesto antes de las cuatro salidas. Cruzar la cota suficiente por sí solo no prueba que haya escape.

### D2 · Pares

Para el puerto pasivo d+s=w se usaron 384 pares de entradas uniformes en [−4,4] con semilla 6. La norma de salida diferencial dividida por la de entrada fue **0.6897020876389469** y el exceso máximo de energía con movimiento fue cero. En la fibra elástica [−0.5,0.5] la distancia se mantuvo en uno. El FIR con h₁=0.5 dio −0.5.

| B | Energía diferencial de preparación | Suma a 6 | A 96 | A 384 | Últimos seis incrementos diferenciales |
|---:|---:|---:|---:|---:|---|
| 1.0 | 33.53125 | 9.765625 | 9.765625 | 9.765625 | [0.0, 0.0, 0.0, 0.0, 0.0, 0.0] |
| 5.0 | 33.53125 | 176.171875 | 2818.75 | 11275.0 | [9.375, -0.3125, -0.3125, -9.375, 0.3125, 0.3125] |

### D3 · Identificación por fuerza

Caja con centro (0.1001, 0.95) y semianchos 1e−5. Los índices i,j multiplican estos semianchos y el redondeo de los extremos se dirige un valor representable hacia el centro. Semillas 6, 16 y 26 para memoria inicial uniforme admisible y errores uniformes de fuerza y lectura en ±1e−4. Las mismas semillas se reutilizan para comparar plantas. D=4, h=0.125, Δ=0.5, pesos verdaderos (0.375,0.625) ocultos al estimador. El diseño seleccionó B=0.001, margen conservador 5.21875e-05, η=2.609375e-05, g=19161.67665, Emax=7.61074036. Los autovalores del Schur de peor caso fueron 1.304687499e-05 y 19161.67666. El desvío permitido es 0.00518 y el error de peso permitido es 0.33472.

| i | j | Semilla | Pico de paso | Desvío máximo | Peso 0.5 | Peso 1 | Error máximo | Trabajo abierto |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| -1 | -1 | 6 | 2.24911011 | 0.00415659783 | 0.3708 | 0.614166835 | 0.0108331645 | -0.00306907546 |
| -1 | -1 | 16 | 2.24912711 | 0.00413603071 | 0.371241269 | 0.613278999 | 0.0117210007 | -0.00306907546 |
| -1 | -1 | 26 | 2.24916225 | 0.00410509941 | 0.369509069 | 0.613751347 | 0.0112486535 | -0.00306907546 |
| -1 | 0 | 6 | 2.24913009 | 0.0041765699 | 0.370770182 | 0.614117 | 0.0108830005 | -0.00306923005 |
| -1 | 0 | 16 | 2.24914709 | 0.00415600605 | 0.371211444 | 0.613229156 | 0.0117708445 | -0.00306923005 |
| -1 | 0 | 26 | 2.24918223 | 0.00412506909 | 0.369479266 | 0.613701522 | 0.0112984778 | -0.00306923005 |
| -1 | 1 | 6 | 2.24915007 | 0.00419654197 | 0.370740363 | 0.614067164 | 0.0109328364 | -0.00306938464 |
| -1 | 1 | 16 | 2.24916707 | 0.0041759814 | 0.371181619 | 0.613179312 | 0.0118206883 | -0.00306938464 |
| -1 | 1 | 26 | 2.24920221 | 0.00414503877 | 0.369449463 | 0.613651698 | 0.0113483021 | -0.00306938464 |
| 0 | -1 | 6 | 2.24909013 | 0.00413662576 | 0.370829819 | 0.614216671 | 0.0107833286 | -0.00306884725 |
| 0 | -1 | 16 | 2.24910714 | 0.00411605537 | 0.371271093 | 0.613328843 | 0.0116711568 | -0.00306884725 |
| 0 | -1 | 26 | 2.24914226 | 0.00408512973 | 0.369538872 | 0.613801171 | 0.0111988292 | -0.00306884725 |
| 0 | 0 | 6 | 2.24911011 | 0.00415659783 | 0.3708 | 0.614166835 | 0.0108331645 | -0.00306900181 |
| 0 | 0 | 16 | 2.24912711 | 0.00413603071 | 0.371241269 | 0.613278999 | 0.0117210007 | -0.00306900181 |
| 0 | 0 | 26 | 2.24916225 | 0.00410509941 | 0.369509069 | 0.613751347 | 0.0112486535 | -0.00306900181 |
| 0 | 1 | 6 | 2.24913009 | 0.0041765699 | 0.370770182 | 0.614117 | 0.0108830005 | -0.00306915637 |
| 0 | 1 | 16 | 2.24914709 | 0.00415600605 | 0.371211444 | 0.613229156 | 0.0117708445 | -0.00306915637 |
| 0 | 1 | 26 | 2.24918223 | 0.00412506909 | 0.369479266 | 0.613701522 | 0.0112984778 | -0.00306915637 |
| 1 | -1 | 6 | 2.24907015 | 0.00411665369 | 0.370859637 | 0.614266507 | 0.0107334926 | -0.00306861907 |
| 1 | -1 | 16 | 2.24908716 | 0.00409608002 | 0.371300918 | 0.613378687 | 0.011621313 | -0.00306861907 |
| 1 | -1 | 26 | 2.24912228 | 0.00406516005 | 0.369568676 | 0.613850995 | 0.0111490049 | -0.00306861907 |
| 1 | 0 | 6 | 2.24909013 | 0.00413662576 | 0.370829819 | 0.614216671 | 0.0107833286 | -0.00306877359 |
| 1 | 0 | 16 | 2.24910714 | 0.00411605537 | 0.371271093 | 0.613328843 | 0.0116711568 | -0.00306877359 |
| 1 | 0 | 26 | 2.24914226 | 0.00408512973 | 0.369538872 | 0.613801171 | 0.0111988292 | -0.00306877359 |
| 1 | 1 | 6 | 2.24911011 | 0.00415659783 | 0.3708 | 0.614166835 | 0.0108331645 | -0.00306892812 |
| 1 | 1 | 16 | 2.24912711 | 0.00413603071 | 0.371241269 | 0.613278999 | 0.0117210007 | -0.00306892812 |
| 1 | 1 | 26 | 2.24916225 | 0.00410509941 | 0.369509069 | 0.613751347 | 0.0112486535 | -0.00306892812 |

Ninguna salida en 27 × 24 pasos. Los máximos de paso, desvío y error fueron 2.249202212, 0.004196541973 y 0.01182068828. El campo spent es el mayor coste de una rama, con V inicial y g veces la energía de la fuerza. En todas las celdas excedió Emax. El certificado aplicable es safe_identification. Se añadió tras el prerregistro el trabajo abierto Σ u d de 2048 muestras, con u=sen(πt/256) como en C1. Su signo negativo diagnostica la pérdida de pasividad en ese puerto. No equivale a inestabilidad de lazo.

## Reproducción y controles

Desde rigid-identity-framework con el entorno seleccionado en QICN_LOTE_PYTHON se ejecutan los comandos siguientes.

```sh
"$QICN_LOTE_PYTHON" -B scripts/paso4b/run_veta6_control_synthesis.py
"$QICN_LOTE_PYTHON" -B scripts/paso4b/test_veta6_control_synthesis.py
npm run test:veta6
python3 -B scripts/verify-lean.py --packages-dir "$CACHE" --receipt-dir "$RECEIPTS" --kernel-only
QICN_VETA6_SUMMARY="$RECEIPTS/summary.json" npm run test:veta6
```

El [simulador](../../../../scripts/paso4b/run_veta6_control_synthesis.py) reutiliza el inversor afín por tramos de Veta 5. El [control independiente de procesos](../../../../scripts/paso4b/test_veta6_control_synthesis.py) vuelve a calcular cotas y compara bytes. El presupuesto es un modelo sintético por paso con 10+2k parámetros y 8k²+40k+64 operaciones de referencia. Los máximos son 128 y 1024. No se midieron ciclos de CPU. El coste de búsqueda y validación fuera de línea queda fuera del modelo.

| Mutación | stdout | Código | stderr |
|---|---|---:|---|
| --negative box | BLOCKED_VETA6_BOX | 2 | vacío |
| --negative energy | BLOCKED_VETA6_ENERGY | 2 | vacío |
| --negative fir | BLOCKED_VETA6_FIR | 2 | vacío |
| --negative m0 | BLOCKED_VETA6_LEAK | 2 | vacío |
| --negative ops | BLOCKED_VETA6_BUDGET | 2 | vacío |
| --negative params | BLOCKED_VETA6_BUDGET | 2 | vacío |
| --negative plant | BLOCKED_VETA6_LEAK | 2 | vacío |
| --negative schur | BLOCKED_VETA6_SCHUR | 2 | vacío |
| run con -S -B | BLOCKED_PYTHON_ENV | 2 | vacío |
| test con -S -B | BLOCKED_PYTHON_ENV | 2 | vacío |

### JSON crudo de D1–D3

```json
{"D1": [{"B": 0.04870151923417554, "Emax": 4.1282491455125, "H": 1, "R": 0.0020552575789394988, "Vmax": 2.3319102698863334, "below": [{"excess": 1.5176230997304643e-34, "first": null, "paid": 1.032062286378125, "peak": 0.026815241462195567}, {"excess": 1.5176230997304643e-34, "first": null, "paid": 4.1282491455125, "peak": 0.05363048292439109}], "bracket": [0.13253231817115863, 0.1325323215586489], "ell": 0.0063583430336680855, "exit": {"first": 43, "step": -3.0650365522572507}, "k": 2, "margin": 0.0015489698191803215, "persistent": {"excess": 1.5176230997304643e-34, "first": null, "paid": 0.1741435258318286, "peak": 0.00870006999538998}, "q": 0.99924081384178, "ratio": 10.460840641929725, "resources": [14, 176], "safe": 0.012669375826969916}, {"B": 0.09740303846835108, "Emax": 3.9121896748194054, "H": 2, "R": 0.01220086637193621, "Vmax": 3.008974556217285, "below": [{"excess": 4.914236357099149e-34, "first": null, "paid": 0.9780474187048508, "peak": 0.03835482408746807}, {"excess": 4.914236357099149e-34, "first": null, "paid": 3.912189674819403, "peak": 0.07670964817493613}], "bracket": [0.191332783560082, 0.19133278660296213], "ell": 0.05356029218645098, "exit": {"first": 69, "step": -3.0087567720320303}, "k": 2, "margin": 0.013047939638360657, "persistent": {"excess": 4.914236357099149e-34, "first": null, "paid": 0.7285463297009682, "peak": 0.026146222292398387}, "q": 0.9936049011129378, "ratio": 5.345122764955587, "resources": [14, 176], "safe": 0.03579577027816908}, {"B": 0.04870151923417554, "Emax": 4.132095284598129, "H": 1, "R": 0.0007193708591645394, "Vmax": 2.283167126121137, "below": [{"excess": 0.0, "first": null, "paid": 1.0330238211495317, "peak": 0.015757137318873796}, {"excess": 0.0, "first": null, "paid": 4.132095284598127, "peak": 0.031514274637747614}], "bracket": [0.12659867821172546, 0.12659868167706856], "ell": 0.002193465167246068, "exit": {"first": 43, "step": -3.16779347866661}, "k": 4, "margin": 0.0005343548351349984, "persistent": {"excess": 0.0, "first": null, "paid": 0.06184345027244316, "peak": 0.003045154481612349}, "q": 0.9997381002590309, "ratio": 17.005067340754547, "resources": [18, 352], "safe": 0.007444762148848458}, {"B": 0.09740303846835108, "Emax": 3.9191036115584263, "H": 2, "R": 0.01142336847435468, "Vmax": 2.8128105163066497, "below": [{"excess": 0.0, "first": null, "paid": 0.9797759028896064, "peak": 0.03527750135226506}, {"excess": 0.0, "first": null, "paid": 3.9191036115584255, "peak": 0.07073114188813162}], "bracket": [0.1796394317636001, 0.1796394348492764], "ell": 0.045230536453606945, "exit": {"first": 57, "step": 3.0331107758019193}, "k": 4, "margin": 0.011018709670270011, "persistent": {"excess": 0.0, "first": null, "paid": 0.7562674413843795, "peak": 0.02448005923132281}, "q": 0.9945994739474393, "ratio": 5.456223425437142, "resources": [18, 352], "safe": 0.032923768116201006}], "D2": {"cycles": [{"B": 1.0, "first6": [-3.125, 0.0, 0.0, 0.0, 0.0, 0.0], "input2": 33.53125, "last6": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0], "tail2": [9.765625, 9.765625, 9.765625]}, {"B": 5.0, "first6": [9.375, -0.3125, -0.3125, -9.375, 0.3125, 0.3125], "input2": 33.53125, "last6": [9.375, -0.3125, -0.3125, -9.375, 0.3125, 0.3125], "tail2": [176.171875, 2818.75, 11275.0]}], "difference": 1.0, "excess": 0.0, "fir": -0.5, "gain": 0.6897020876389469}, "D3": [{"drift": 0.004156597830428765, "error": 0.010833164528558648, "i": -1, "j": -1, "peak": 2.2491101071018345, "seed": 6, "spent": 375213.6691922033, "steps": 24, "weights": [0.3708000001318674, 0.6141668354714414], "work": -0.0030690754631873297}, {"drift": 0.004136030709517513, "error": 0.011721000657956893, "i": -1, "j": -1, "peak": 2.2491271134509994, "seed": 16, "spent": 375265.5347173301, "steps": 24, "weights": [0.3712412687494022, 0.6132789993420431], "work": -0.0030690754631873297}, {"drift": 0.004105099412771818, "error": 0.011248653492244465, "i": -1, "j": -1, "peak": 2.2491622455205054, "seed": 26, "spent": 375195.93644349906, "steps": 24, "weights": [0.36950906911362713, 0.6137513465077555], "work": -0.0030690754631873297}, {"drift": 0.004176569901926719, "error": 0.010883000478900229, "i": -1, "j": 0, "peak": 2.2491300865227215, "seed": 6, "spent": 375213.6691922033, "steps": 24, "weights": [0.37077018165843034, 0.6141169995210998], "work": -0.00306923005235445}, {"drift": 0.004156006053995576, "error": 0.011770844471218567, "i": -1, "j": 0, "peak": 2.249147089957567, "seed": 16, "spent": 375265.5347173301, "steps": 24, "weights": [0.3712114440624035, 0.6132291555287814], "work": -0.00306923005235445}, {"drift": 0.004125069093504852, "error": 0.011298477771280346, "i": -1, "j": 0, "peak": 2.2491822287187873, "seed": 26, "spent": 375195.93644349906, "steps": 24, "weights": [0.36947926585560964, 0.6137015222287197], "work": -0.00306923005235445}, {"drift": 0.004196541973425116, "error": 0.010932836429239146, "i": -1, "j": 1, "peak": 2.2491500659436086, "seed": 6, "spent": 375213.6691922033, "steps": 24, "weights": [0.3707403631849928, 0.6140671635707609], "work": -0.003069384641551931}, {"drift": 0.004175981398473638, "error": 0.01182068828448024, "i": -1, "j": 1, "peak": 2.2491670664641346, "seed": 16, "spent": 375265.5347173301, "steps": 24, "weights": [0.37118161937540517, 0.6131793117155198], "work": -0.003069384641551931}, {"drift": 0.004145038774237886, "error": 0.011348302050314452, "i": -1, "j": 1, "peak": 2.249202211917069, "seed": 26, "spent": 375195.93644349906, "steps": 24, "weights": [0.36944946259759526, 0.6136516979496855], "work": -0.003069384641551931}, {"drift": 0.004136625758929924, "error": 0.01078332857821529, "i": 0, "j": -1, "peak": 2.2490901276809474, "seed": 6, "spent": 375213.6691922033, "steps": 24, "weights": [0.3708298186053036, 0.6142166714217847], "work": -0.0030688472503436646}, {"drift": 0.0041160553650394505, "error": 0.011671156844695219, "i": 0, "j": -1, "peak": 2.2491071369444313, "seed": 16, "spent": 375265.5347173301, "steps": 24, "weights": [0.37127109343640097, 0.6133288431553048], "work": -0.0030688472503436646}, {"drift": 0.0040851297320383395, "error": 0.011198829213209471, "i": 0, "j": -1, "peak": 2.2491422623222235, "seed": 26, "spent": 375195.93644349906, "steps": 24, "weights": [0.36953887237164285, 0.6138011707867905], "work": -0.0030688472503436646}, {"drift": 0.004156597830428765, "error": 0.010833164528555983, "i": 0, "j": 0, "peak": 2.2491101071018345, "seed": 6, "spent": 375213.6691922033, "steps": 24, "weights": [0.37080000013186654, 0.614166835471444], "work": -0.0030690018085940715}, {"drift": 0.004136030709517513, "error": 0.011721000657955116, "i": 0, "j": 0, "peak": 2.249127113450999, "seed": 16, "spent": 375265.5347173301, "steps": 24, "weights": [0.37124126874940133, 0.6132789993420449], "work": -0.0030690018085940715}, {"drift": 0.004105099412771374, "error": 0.011248653492243577, "i": 0, "j": 0, "peak": 2.2491622455205054, "seed": 26, "spent": 375195.93644349906, "steps": 24, "weights": [0.369509069113628, 0.6137513465077564], "work": -0.0030690018085940715}, {"drift": 0.004176569901926719, "error": 0.010883000478897564, "i": 0, "j": 1, "peak": 2.249130086522721, "seed": 6, "spent": 375213.6691922033, "steps": 24, "weights": [0.37077018165842945, 0.6141169995211024], "work": -0.0030691563668746973}, {"drift": 0.0041560060539951316, "error": 0.01177084447121679, "i": 0, "j": 1, "peak": 2.2491470899575665, "seed": 16, "spent": 375265.5347173301, "steps": 24, "weights": [0.37121144406240525, 0.6132291555287832], "work": -0.0030691563668746973}, {"drift": 0.004125069093504408, "error": 0.011298477771279458, "i": 0, "j": 1, "peak": 2.2491822287187873, "seed": 26, "spent": 375195.93644349906, "steps": 24, "weights": [0.3694792658556114, 0.6137015222287205], "work": -0.0030691563668746973}, {"drift": 0.004116653687431526, "error": 0.010733492627874597, "i": 1, "j": -1, "peak": 2.2490701482600604, "seed": 6, "spent": 375213.6691922033, "steps": 24, "weights": [0.37085963707874203, 0.6142665073721254], "work": -0.0030686190673938846}, {"drift": 0.004096080020561388, "error": 0.011621313031431768, "i": 1, "j": -1, "peak": 2.2490871604378633, "seed": 16, "spent": 375265.5347173301, "steps": 24, "weights": [0.3713009181233997, 0.6133786869685682], "work": -0.0030686190673938846}, {"drift": 0.0040651600513053054, "error": 0.011149004934171813, "i": 1, "j": -1, "peak": 2.249122279123941, "seed": 26, "spent": 375195.93644349906, "steps": 24, "weights": [0.36956867562965856, 0.6138509950658282], "work": -0.0030686190673938846}, {"drift": 0.004136625758929924, "error": 0.01078332857821529, "i": 1, "j": 0, "peak": 2.2490901276809474, "seed": 6, "spent": 375213.6691922033, "steps": 24, "weights": [0.3708298186053054, 0.6142166714217847], "work": -0.0030687735947366825}, {"drift": 0.0041160553650394505, "error": 0.011671156844695219, "i": 1, "j": 0, "peak": 2.2491071369444313, "seed": 16, "spent": 375265.5347173301, "steps": 24, "weights": [0.3712710934364001, 0.6133288431553048], "work": -0.0030687735947366825}, {"drift": 0.0040851297320383395, "error": 0.011198829213207695, "i": 1, "j": 0, "peak": 2.249142262322223, "seed": 26, "spent": 375195.93644349906, "steps": 24, "weights": [0.36953887237164285, 0.6138011707867923], "work": -0.0030687735947366825}, {"drift": 0.004156597830427877, "error": 0.010833164528556871, "i": 1, "j": 1, "peak": 2.249110107101834, "seed": 6, "spent": 375213.6691922033, "steps": 24, "weights": [0.3708000001318683, 0.6141668354714431], "work": -0.0030689281221098507}, {"drift": 0.004136030709517069, "error": 0.011721000657956004, "i": 1, "j": 1, "peak": 2.2491271134509985, "seed": 16, "spent": 375265.5347173301, "steps": 24, "weights": [0.3712412687494049, 0.613278999342044], "work": -0.0030689281221098507}, {"drift": 0.004105099412771374, "error": 0.011248653492242688, "i": 1, "j": 1, "peak": 2.249162245520505, "seed": 26, "spent": 375195.93644349906, "steps": 24, "weights": [0.36950906911362713, 0.6137513465077573], "work": -0.0030689281221098507}], "design": {"B": 0.001, "Emax": 7.61074036003856, "ceiling": 0.33471999999999996, "eig": [1.3046874991148916e-05, 19161.67665970599], "eta": 2.609375000006464e-05, "g": 19161.676646659118, "margin": 5.218750000012928e-05, "xi": 0.00518}, "evidence": "internal_synthetic_controlled_experiment", "external_holdout_used": false, "external_support_certified": false, "fixture": "uncertain_force_bank", "human_review_signed": false, "policy": "BLOCKED_POLICY \u00b7 BLOCKED_FOUNDATION_FIRST_GATES \u00b7 BLOCKED_NO_REGISTERED_HUMAN_REVIEWER \u00b7 external_support_certified=false \u00b7 external_holdout_used=false \u00b7 human_review_signed=false"}
```

### Recibo de determinismo y controles

```json
{"controls": {"box": "BLOCKED_VETA6_BOX", "energy": "BLOCKED_VETA6_ENERGY", "fir": "BLOCKED_VETA6_FIR", "m0": "BLOCKED_VETA6_LEAK", "ops": "BLOCKED_VETA6_BUDGET", "params": "BLOCKED_VETA6_BUDGET", "plant": "BLOCKED_VETA6_LEAK", "schur": "BLOCKED_VETA6_SCHUR"}, "deterministic": true, "direct_runs": 2, "evidence": "internal_synthetic_controlled_experiment", "external_holdout_used": false, "external_support_certified": false, "f10": 2, "fixture": "uncertain_force_bank", "human_review_signed": false, "json_sha256": "c6316cd674ad4e3121e8ec13180d2c0e3ae93287ba73c682e98b323bd57733a3", "policy": "BLOCKED_POLICY \u00b7 BLOCKED_FOUNDATION_FIRST_GATES \u00b7 BLOCKED_NO_REGISTERED_HUMAN_REVIEWER \u00b7 external_support_certified=false \u00b7 external_holdout_used=false \u00b7 human_review_signed=false", "rows": [4, 2, 27], "verdict": "VETA6_CONTROLS_PASS"}
```

## Límites y siguientes preguntas

1. ¿Cuál es el mayor conjunto invariante para estas señales y qué almacenamiento reduce la distancia al borde medido? Los límites son suficientes y la bisección depende de horizonte y forma de onda.
2. ¿Dónde empieza la pérdida incremental al variar B? La prueba cubre el contraejemplo B=5. La observación para B=1 no es un teorema universal de ganancia.
3. ¿Cómo se extiende la sonda a deriva entre reinicios, ruido de posición o velocidad, umbrales desconocidos y acoplos vectoriales inciertos? La identificación aquí es escalar y supone una lista de radios. El ruido de lectura no afecta la realimentación cinemática.
4. La verificación de software y la comprobación formal permanecen separadas de adecuación física, revisión independiente y replicación externa. No cambian el canon ni el estado del puente.

## Integración y evidencia de software

La auditoría de Lean 4.31.0 se ejecutó en serie con un directorio vacío, sin reanudar recibos. La comprobación de paquetes externos devolvió REUSED_VERIFIED para los 94 imports directos de Mathlib. El hash SHA-256 del conjunto ordenado sigue siendo `275abda62fb9403544bacfdd4d99011bcf3b6b722c45cd73082b6016a0cf47a2`. Reutilizar dependencias no reutiliza pruebas de los módulos del proyecto. La fase 1C también prueba la reanudación exclusivamente en un proyecto de control aislado.

| Biblioteca | Archivos incluido agregado | Declaraciones públicas | Símbolos auditados |
|---|---:|---:|---:|
| QICNLean | 113 | 3096 | 4466 |
| QICNLeanV2 | 25 | 711 | 878 |
| Total | 138 | 3807 | 5344 |

Las fuentes nuevas aportan 39 teoremas y 11 definiciones, con 59 símbolos de kernel. Se compilaron individualmente con `lean -j 1 -DwarningAsError=true` y las opciones del paquete. Ambas dieron código 0 y salida de 0 bytes. El agregado de auditoría tiene 700 entradas explícitas. El auditor no reutilizó ningún recibo de proyecto. Resultado PASS, cero omisiones, cero axiomas adicionales y conjunto exacto {Classical.choice, Quot.sound, propext} en ambas bibliotecas.

### Conservación

Los 113 archivos de la primera biblioteca y los 22 módulos previos de la segunda siguen intactos. La cadena v14 toma las huellas anteriores de los blobs de `c59808f0b0c464135975cd0a99e1d625ebab8d44` y conserva todas las revisiones anteriores. Los cuatro ensayos de cambio de un byte devolvieron CONTENT_MISMATCH. Se comprobaron variaciones de una unidad a ambos lados de los contadores y se rechazaron. Las pruebas de Veta 4, 5 y 6 pasaron en Linux con CRLF simulado por Git y CP1252 en el entorno padre. El hijo usa UTF-8 y comprueba el carácter de código 183. Queda pendiente probarlo en un sistema Windows nativo.

| Archivo dentro del marco | SHA-256 anterior | SHA-256 aprobado |
|---|---|---|
| lean/README.md | 6057f748fd0d90c2063728d300de9d2aa047f64a025b418f587599a1a4f4e5a7 | 2bd1f6aed7e7970f559c8fb8c2e67bc8d6ba1ef802953a3ebce92e27f2b05aaf |
| scripts/verify-repo-hygiene.js | 6aa445c19e6414fc98fb657db204b8f59230c42fcfd21313e3e418d4f8e4cf33 | 07db78b7680c4b6f677dee36b9e1aa581f408335cd94aa83e8e04a92e487e02d |
| lean/QICNLeanV2.lean | 77fde801d9abe66d9221ecd0d7bd1cd855cd9934b92dce13715057cd709efb2d | 7cf5722f253b7a3de02fbb379848a0317cd998e8a9e47f01b22e31a20fc6cc27 |
| lean/AuditQICNLeanV2.lean | fae4d461e1d7ff9128d00d6a71b09ca20e4b8b857efd66b222b5d8bfef075849 | a7e6fb8c564e5894db495e6ceb283c774df7058ec08f4892887162ab1d5821f8 |

### Resultados locales

Las tres verificaciones de raíz dieron PASS. La auditoría de reproducibilidad dio PASS_WITH_TRACKED_GAPS. Mantiene los cinco hallazgos heredados sobre fuentes sólo PDF, entradas sólo PDF, entradas descartadas, rutas de compilación del manifiesto histórico y árbol sin limpiar al iniciar la congelación. La regresión devolvió LEGACY_EXACT_TUPLE_REGRESSION_PASS y 6/6 para v35. El verificador de cobertura cuenta 1612 declaraciones sintácticas del primer conjunto y 462 objetivos con distribución 250/26/170/16. No mide fidelidad semántica de los artículos.

La tabla registra las compuertas locales de la integración v14. La segunda auditoría integral vuelve a construir desde cero tras reforzar la ley por período, el teorema uniforme y el contraejemplo de fuerza. Los comandos sin prefijo de raíz se ejecutan desde el marco. La salida estricta de código 2 es la decisión de política prevista. Los controles de código 2 se cotejaron también por stdout exacto y stderr vacío.

| Comando o grupo | Salida |
|---|---|
| node scripts/verify-canonical-integrity.cjs, verify-claim-registry.cjs, verify-canonical-release.cjs y audit-public-release-reproducibility.cjs en raíz | 0 en los cuatro |
| npm run verify:release, verify:conservation:postmerge, verify:hygiene, test:hygiene, verify:lean:coverage | 0 |
| npm run verify:math, verify:prose y test:front-d | 0, con 38 pruebas, 12 unidades y 10 pruebas respectivamente |
| npm run test:phase1a, test:phase1b, test:phase1c, test:phase1d, test:phase2a | 0 |
| npm run test:fasem:lote1 a lote4, test:p0ab, test:p0cd, test:p1:paper1-basecore | 0 |
| npm run test:lote-ab:validation-sigma1, test:paper4-paper10, test:p2-p3-p4 | 0 |
| npm run test:veta2-veta3, test:veta1, test:veta4, test:veta5, test:veta6 | 0, con experimento y con recibo |
| python3 -S -B en los 20 programas del flujo público | 2 en cada uno, BLOCKED_PYTHON_ENV |
| npm run verify:policy:strict | 2, BLOCKED_POLICY |

### Recibo de la compuerta de kernel

```json
{"verdict":"VETA6_PASS","direct_mathlib":94,"files":138,"audited":700,"checked_kernel":true,"checked_experiment":false,"crlf":true,"rejected":37,"experiment":null,"boundary":"BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false","external_support_certified":false,"external_holdout_used":false,"human_review_signed":false}
```

### Adjudicación y gobernanza

```json
{"mode":"strict_policy","verdict":"BLOCKED_POLICY","source":"isolated_legacy_run","v31_verdict":"BLOCKED_FOUNDATION_FIRST_GATES","governance_verdict":"BLOCKED_NO_REGISTERED_HUMAN_REVIEWER","v31_blocking_reasons":["BLOCKED_AFFINE_LEAKAGE","BLOCKED_MI_LEAKAGE_MILLER_MADOW","BLOCKED_STRAW_MAN_RIVAL","BLOCKED_TEMPORAL_DEPENDENCE_STRICT","BLOCKED_TYPE_CONFUSION","BLOCKED_CIRCULAR_CALIBRATION","BLOCKED_BRIDGE_HYPOTHESES_UNVERIFIED","BLOCKED_ESTIMATOR_UNVERIFIED","BLOCKED_STRAW_MAN_RIVAL_VARIANCE"],"policy_blocking_reasons":["BLOCKED_FOUNDATION_FIRST_GATES","BLOCKED_NO_REGISTERED_HUMAN_REVIEWER"],"external_support_certified":false,"external_holdout_used":false,"human_review_signed":false}
```

BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false
