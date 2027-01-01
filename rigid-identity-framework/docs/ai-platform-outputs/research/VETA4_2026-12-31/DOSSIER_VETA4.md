# Veta 4 · Cuándo se pierde memoria y cuánto cuesta leerla

Investigación interna sobre la base `0b493f4567dd195dc41ecbdab7c94173cf4fa8df`. [Prerregistro](PRERREGISTRO_ETAPA_0.md) en `6d2779e`. Geometría en `f69ee71`, lectura e inferencia en `cd627f6` y experimentos en `84ab52f`.

BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false

## Explicación para humanos

Imagine una ficha en una pista convexa. En cada paso se desplaza todo lo que manda la entrada. Si sale de la pista, se coloca en el punto más cercano. Borrar significa que **todas** las fichas posibles terminan exactamente juntas con las mismas órdenes. El primer empujón lleva el estadio a un arco estrecho. El segundo aplana el arco contra el techo. El tercero coloca esa fila entera en la horizontal que desemboca en la punta derecha. En el disco el techo recto desaparece. Un empujón grande puede acercar mucho las fichas, pero ninguna secuencia finita las junta todas.

En una pista unidimensional el sensor diferencial solo cuenta cuánto se movió la ficha. Mientras se mueve libremente, toda una franja de posiciones iniciales da la misma respuesta. Para estrechar esa franja hay que hacer que algunas fichas alcancen el límite y pierdan su separación. Con un sensor absoluto calibrado se puede leer la posición antes de empujar.

El tercer problema se parece a elegir entre dos reglas perpendiculares para describir un punto con una sola coordenada activa. Una elección independiente en cada punto puede cambiar de regla bruscamente. Un código continuo tiene que apagar la primera coordenada antes de encender la segunda. En ese momento reconstruye el origen, aunque el objetivo se mantiene a distancia positiva. Una red que produce puntuaciones continuas puede eludir esta restricción si la última selección admite saltos.

## Mejoras de Frontera sobre la Especificación Base

| Refinamiento formal | Motivo | Ganancia demostrada |
|---|---|---|
| No colinealidad de la primera imagen en Hilbert | Se puede compactar el parámetro de una recta sin compactar el cuerpo. | Excluye cualquier primera imagen contenida en una recta, condición más fuerte que excluir un segundo paso de borrado. Basta suministrar un subespacio de rango finito de dimensión al menos dos, incluso en dimensión ambiente infinita. |
| Coste necesario de compresión horizontal y suavidad por bolas rodantes | La punta queda fija y el contacto encima del centro derecho determina la pérdida de abscisa. | Para todo impulso horizontal d ≥ 0 que deje anchura ≤ 2L, se prueba r³ ≤ 4L(d²+r²). Con el protocolo explícito se obtiene orden óptimo en esta clase para r fijo. La prueba de suavidad vale con cualquier radio positivo en Hilbert. |
| Lectura minimax con perturbación | El último incremento ya sitúa el estado inicial en una traslación de la imagen final. Dos estados elegidos en torno a la fibra elástica admiten la misma traza perturbada. | Se obtiene una equivalencia para cualquier ε y σ, con riesgo exacto min(r,w/2+σ). Un lector de todo el historial no mejora el peor caso del mejor lector del último incremento. La cota inferior de puerto admite ejes dependientes. |
| Contraejemplo a la interpretación literal del diámetro borrado | Dos colas separadas pueden contener los dos extremos del dominio. | La pérdida de diámetro y la suma de longitudes colapsadas son coherentes. El diámetro de la unión daría 2 en un caso donde R=1 y r=1. |
| Caída de soporte de tamaño s en cualquier dominio conexo | El producto de cuadrados dentro del soporte y la energía fuera se igualan en una transición. La esparsidad obliga a que ambos sean cero. | El testigo pierde al menos una coordenada sin ganar aún otra. Para s=1 el código se anula. La prueba no exige parametrización por un intervalo para este paso. |
| Óptimos exactos b y √2 b para 0 < b ≤ 1 | Dos ramas de stop con línea base positiva evitan el cruce barato por el origen. Un error pequeño obliga a activar los extremos correctos. | La brecha (√2−1)b se alcanza. No hace falta presuponer los soportes extremos para la cota uniforme. También se cuantifican la fuga a un segundo eje y el coste de mantener margen tras la selección. |

## Enunciados y alcance de las pruebas

### A · [Geometría en Lean](../../../../lean/QICNLeanV2/C1WipingOutTrichotomy.lean)

El operador es la proyección métrica de `m+d` sobre K. `Smooth` es el criterio geométrico de rayo normal del módulo previo. No se ha formalizado una equivalencia general con cartas diferenciables. `horizon` requiere éxito a T y dos supervivientes para cada tiempo menor, incluido cero.

- `face_normal` propaga la perpendicularidad a todos los puntos de una sección que comparte un normal no nulo. `smooth_image_not_collinear` parametriza la sección compacta por [l,u]. Si solo se activan sus extremos, las dos fibras extremas y la recta trasladada cubren el cuerpo, contra `avoid_lines` y `pull_line`. En otro caso hay un normal activo en un parámetro interior, perpendicular a la recta. Todo residuo es entonces perpendicular a su dirección v. Según el signo del avance en v, el extremo superior o inferior admite v o −v como normal. Esto contradice la perpendicularidad. `smooth_no_one_step_wiping_out` y `smooth_no_two_step_wiping_out` valen para cuerpo cerrado convexo acotado con interior, suavidad y plano testigo.
- `stadiumL` y `stadiumLBody` representan la suma del segmento [−L,L] y el disco de radio r. `rolling_ball_smooth` y `stadiumL_smooth` certifican los normales, incluidos los empalmes. `cap_projection` da la fórmula radial en el casquete derecho. Para `impulse` d = 2L+2r+r√(r/L), `cap_width` sitúa cada abscisa en (r,L+r]. En `protocol`, tras (d,0) se aplica (−r,2r) y luego (2L+r,−r). `stadiumL_three` concluye en (L+r,0). `horizontal_compression_cost` compara la punta y (L,r), de donde d² ≥ r³/(4L)−r² para L>0.
- `stadium_exact_horizon` reutiliza `stadium_two_survive`. `ce_v4_flat_segment_arbitrary_small_still_wipes_in_three` vale para todo L,r positivos. `stadium_zero` identifica el disco. `wiping_out_horizon_trichotomy_2d` exhibe lente estrictamente convexa con esquina (1), estadio (3) y disco (ningún T finito), y excluye 2 en toda la clase suave indicada. El cambio en L=0 es discontinuo para esta familia. En efecto, cada punto del estadio está a distancia ≤ L del disco por la representación como suma, y el disco está contenido en él. Esta última lectura en distancia de Hausdorff es una consecuencia geométrica, sin un lema de convergencia separado en Lean.

### B1 · [Memoria y observaciones en Lean](../../../../lean/QICNLeanV2/DestructiveReadoutAndAmortization.lean)

- `Excursion` y `excursion_exists` expresan extremos relativos alcanzados l y M, incluido el instante inicial. `increments` observa $m_t-m_0$ para una entrada fijada y conocida. `invisible` e `invisible_iff` caracterizan exactamente la traza libre mediante [−r−l,r−M], ya recortada por el dominio porque l ≤ 0 ≤ M. Un contacto justo puede ser elástico. Para R=M−l>2r el intervalo es vacío.
- `width` es w=max(0,2r−R). `erased` resta al ancho inicial la separación final de los dos extremos. `surviving_diameter` e `invisible_ediam` identifican el diámetro de la imagen final y de la fibra elástica con w y la pérdida D con min(2r,R). `collapsed_tails` demuestra el colapso de cada cola y suma sus longitudes antes del borrado completo. `collision_hits_boundary` localiza un contacto común de cada par inicialmente distinto que coincide al final. `irreversible` preserva la coincidencia. `ce_v4_union_diameter` toma x=(0,−1/2,1/2), r=1. Los extremos se fusionan con sus respectivos vecinos ±1/2 y D=1, aunque esos extremos distan 2.
- `Reads` exige error uniforme sobre todo estado y observación compatible hasta T. `noisy_minimax_iff` da el umbral exacto. Para alcanzarlo se resta el incremento observado al centro de la imagen final, o se devuelve cero si conviene la cota r. Para la cota inversa se prolonga un par indistinguible de anchura w hasta separación min(2r,w+2σ). Monotonía y no expansión mantienen los incrementos a distancia ≤2σ en todo instante. Su traza media sirve a ambos. `read_erasure_law` concluye 2ε+D ≥ 2r, D > 2r−2δ si ε<δ y borrado global si ε=0. Con ruido positivo y r>0 la lectura perfecta ya es imposible. `ce_v4_absolute_sensor_breaks_erasure` da error cero y D=0 al dividir la lectura inicial por α≠0.
- `channel_increment` identifica cada coordenada del banco con el stop sobre la proyección de la entrada. `noisy_coupled_bank_floor` fija el resto de canales y transforma un lector del puerto diferencial en lector escalar. Para ruido de puerto de norma ≤η y cualquier σ≥0 con |αᵢ|σ‖cᵢ‖≤η, rige la cota min(rᵢ,wᵢ/2+σ) y la ley de conservación por canal. La alcanzabilidad escalar no implica alcanzabilidad con mezcla singular.

### B2 · Selección continua frente a optimización puntual

- `sparse_support_drop` parte de un soporte completo S de tamaño s y un punto final donde falta un elemento de S. Obtiene un soporte estrictamente contenido en S. `one_sparse_switch` especializa a s=1. Para s>1 no se exige pasar por cero ni por la intersección de los soportes extremos.
- `axes` es la base canónica de dos átomos. `branch`, `continuous_branch` y `stop_bank_branch` dan $x(t)=(b+(1-2t)_+,b+(2t-1)_+)$, t∈[0,1]. Dos canales de radio 1/2 parten de −1/2, con ejes −1,+1 y desplazamiento 2t−1. Se suma 1/2+b al estado final. La curva parametriza una familia de preparaciones. El diccionario permanece fijo.
- `hardTop` y `pointwise_optimum` prueban que conservar la mayor coordenada alcanza el error mínimo b en cada punto. La selección salta en el empate para b>0. `sae_continuous_sparse_amortization_gap` fuerza error ≥√2 b en algún punto para cada código continuo con a lo sumo un activo. Si no cambia de soporte correctamente ya pierde en un extremo. `marginCode` y `sharp_continuous_encoder` realizan el óptimo continuo con las diferencias positivas y residuo (b,b). `ce_v4_single_support_zero_amortization_gap` da un codificador lineal continuo exacto sobre un eje.
- `top_one_ambiguity` exige distancia ≥γ/L entre dos entradas con ganadores opuestos a margen γ>0 y puntuaciones por coordenada L-Lipschitz (L>0). A distancia menor que γ/(2L) de un empate, el margen absoluto es menor que γ. `stop_kink_lipschitz_cost` exige L ≥ γ/(√8 δ) al separar las dos ramas a tiempos 1/2±δ. El precio depende del margen positivo fijo. `soft_switch_gap` da error ≥√2(b−ρ) para transición ordenada de salidas continuas con la menor amplitud absoluta ≤ρ≤b. Supera b si ρ < b(1−1/√2). No se atribuye continuidad a Top-1 duro.

## Experimento sintético preregistrado

El [ejecutor](../../../../scripts/paso4b/run_veta4_experiments.py) y los [controles](../../../../scripts/paso4b/test_veta4_research.py) usan NumPy y biblioteca estándar. CPU monohilo, float64, tolerancia absoluta 1e−10. Todas las distancias se expresan en las unidades del estado o del objetivo sintético. Se reporta el peor error en cada malla. Los rangos entre tres semillas describen variación del ajuste y no son intervalos de confianza poblacionales.

### A · Radio 1

En cada estadio se toman 65×65 puntos de la caja y 32 radios por 129 ángulos por casquete. Se recorren 400 pares ordenados de impulsos candidatos, con repeticiones. Se descartan candidatos solo cuando la extensión de una coordenada ya alcanza el mejor diámetro euclídeo observado. Para los demás se filtran pares mediante la desigualdad triangular y se evalúan las distancias restantes. El certificado racional acota la pérdida de abscisa por 1/(d−2L−1)² < L. Las cuatro raíces del protocolo son enteras. La última imagen queda en la punta sin depender de redondeo. La imposibilidad universal a dos pasos procede de Lean.

| L | d | (d−2L−2)√L | Ancho observado | Cota racional | Mejor diámetro T=2 | T=3 |
|---|---|---|---|---|---|---|
| 1.0 | 5.0 | 1.0 | 0.05719011766848947 | 1/4 | 0.005602200150780607 | 0.0 |
| 0.25 | 4.5 | 1.0 | 0.031752473311681184 | 1/9 | 0.007487035834229749 | 0.0 |
| 0.0625 | 6.125 | 1.0 | 0.013986435127799846 | 1/25 | 0.0030174734915684614 | 0.0 |
| 0.01 | 12.02 | 1.0 | 0.003477937124349628 | 1/121 | 0.0004050493131340157 | 0.0 |

### B1 · Escalar y banco de cuatro ejes

r=1. Con q=R/2, la entrada proyectada toma valores (0,−q/2,−q,0,q). El banco usa la matriz ortogonal de Hadamard dividida por dos y pesos (1,2,1/2,3/2). Cada lectura de puerto mezcla las cuatro memorias. Se aprende con 512 estados uniformes, sin reservar observaciones absolutas para los lectores diferenciales. La evaluación interna usa otros 512 estados y 257 valores por eje, fijados los demás a cero. Incluye la pareja ±(1−q), indistinguible en cada canal. El sensor absoluto usa la inversa conocida al inicio.

Ridge centrado usa penalización 1e−5. El MLP tiene 24 unidades ReLU y salida lineal. Adam de lote completo con paso 0.012 durante 260 iteraciones. El estimador analítico desmezcla el último incremento. Si supera q, el estado final es −1+2q. Si es menor, el estado final es 1. En ambos casos se resta el incremento. En igualdad se usa el centro de la fibra. La tabla muestra los máximos entre canales para cada semilla en orden 11, 29, 47. Las cifras individuales sin redondear figuran en la salida JSON.

| N | q | D | Minimax | Máx. analítico | Ridge | MLP |
|---|---|---|---|---|---|---|
| 1 | 0 | 0.0 | 1 | 1.0 | 1.03201 / 1.00583 / 1.0276 | 1.03201 / 1.00583 / 1.0276 |
| 1 | 0.25 | 0.5 | 0.75 | 0.75 | 0.759675 / 0.786873 / 0.777538 | 0.76199 / 0.785277 / 0.769942 |
| 1 | 0.5 | 1.0 | 0.5 | 0.5 | 0.50869 / 0.507588 / 0.526323 | 0.514622 / 0.502872 / 0.522637 |
| 1 | 0.75 | 1.5 | 0.25 | 0.25 | 0.259884 / 0.272189 / 0.263003 | 0.27123 / 0.298095 / 0.274544 |
| 1 | 1 | 2.0 | 0 | 0.0 | 2.03141e-07 / 1.8458e-07 / 1.74705e-07 | 0.0396951 / 0.00208789 / 0.0294861 |
| 4 | 0 | 0.0 | 1 | 1.0 | 1.03779 / 1.02214 / 1.06061 | 1.03779 / 1.02214 / 1.06061 |
| 4 | 0.25 | 0.5 | 0.75 | 0.75 | 0.899254 / 0.963104 / 0.979356 | 1.05522 / 1.08973 / 1.03597 |
| 4 | 0.5 | 1.0 | 0.5 | 0.5 | 0.60156 / 0.572684 / 0.577013 | 0.653517 / 0.667385 / 0.800107 |
| 4 | 0.75 | 1.5 | 0.25 | 0.25 | 0.311922 / 0.301019 / 0.304425 | 0.364956 / 0.362498 / 0.336292 |
| 4 | 1 | 2.0 | 0 | 8.881784197001252e-16 | 9.19029e-07 / 8.48932e-07 / 6.99411e-07 | 0.252295 / 0.15227 / 0.220441 |

Holgura mínima de 2ε+D−2 sobre las 30 filas y todos los lectores y canales igual a 0. El error absoluto máximo en T=0 fue 5.551115123125783e−16 y D=0. El estimador analítico alcanza el minimax dentro de la tolerancia. El MLP del banco conserva un error de hasta 0.2522954 aun con borrado completo. La ley impone una condición necesaria y no garantiza el éxito del ajuste.

### B2 · Dos ramas y diccionario identidad

b=1/64. Entrenamiento independiente por semilla sobre 512 t uniformes. Dos redes de 24 unidades ocultas ReLU, Adam de lote completo con paso 0.012 y 600 iteraciones. La primera rectifica un escalar y su negativo. La segunda rectifica dos puntuaciones y conserva el exceso de la ganadora sobre la otra, cero en empate. Ambas optimizan reconstrucción sobre el diccionario fijo. Se evalúan 4097 puntos y los dos lados de una conmutación localizada con 52 bisecciones. Se compara contra el mínimo de dos problemas de mínimos cuadrados unidimensionales. El error puntual exacto y el de selección dura son 0.015625. Las diferencias positivas dan 0.02209708691207961. La brecha óptima continua es 0.00647208691207961. Un único eje da 0.

| Semilla | Salida | Tiempo de empate | Error máximo observado | Brecha observada | Residuo del empate |
|---|---|---|---|---|---|
| 11 | relu | 0.501359371265528 | 0.024096338208235347 | 0.008471338208235347 | 2.498001805406602e-16 |
| 11 | top1 | 0.4983728853022278 | 0.024506446653270588 | 0.008881446653270588 | 2.220446049250313e-16 |
| 29 | relu | 0.4973510924636655 | 0.02611330725061653 | 0.01048830725061653 | 5.412337245047638e-16 |
| 29 | top1 | 0.496719850825005 | 0.02713536599860165 | 0.01151036599860165 | 2.220446049250313e-16 |
| 47 | relu | 0.5012666974983606 | 0.023955540775714955 | 0.008330540775714955 | 2.3700659490533127e-16 |
| 47 | top1 | 0.501622621070795 | 0.024499523739906392 | 0.008874523739906392 | 1.1102230246251565e-16 |

La malla puede subestimar el supremo de una red. Ningún ajuste se usa para demostrar el óptimo. La ganancia de la selección dura muestra el coste de exigir continuidad al código. La esparsidad sola permite obtener aquí el óptimo puntual.

### Reproducción y salidas crudas

Desde el directorio interior ejecutar `python -B scripts/paso4b/run_veta4_experiments.py` y `python -B scripts/paso4b/test_veta4_research.py`. El SHA-256 incluye el salto de línea. Dos ejecuciones por entorno produjeron bytes idénticos. En Python 3.14 con NumPy 2.3.5 el hash fue `fe8ff0c269b56f8231c570a499dc50bd28bb70fff220ed40f645a048fa46391e`. En Python 3.11 con NumPy 2.2.6 fue `86a7d859fbc792a710c37bc8ab48c266a9fc7d5af7d36e2d3792e98d54d44f23`. El JSON incluye la versión. Las mayores diferencias numéricas entre ambos entornos fueron 0 en A, 3.3064662119386412e−12 en B1 y 1.1102230246251565e−16 en B2. Los controles adicionales comparan el cálculo de diámetros con pares exhaustivos y verifican trazas adversarias en reversión, sobreexcursión y horizonte nulo.

<details>
<summary>JSON completo de NumPy 2.3.5 y salida del verificador</summary>

```json
{"A": [{"L": 1.0, "best_pair": [[-5.0, -5.0], [-5.0, 5.0]], "certified_d3": 0, "d2": 0.005602200150780607, "d3": 0.0, "impulses": [[5.0, 0], [-1, 2], [3.0, -1]], "points": 12481, "rational_upper": "1/4", "scaled": 1.0, "trials": 400, "width": 0.05719011766848947}, {"L": 0.25, "best_pair": [[-4.5, -4.5], [-4.5, 4.5]], "certified_d3": 0, "d2": 0.007487035834229749, "d3": 0.0, "impulses": [[4.5, 0], [-1, 2], [1.5, -1]], "points": 12481, "rational_upper": "1/9", "scaled": 1.0, "trials": 400, "width": 0.031752473311681184}, {"L": 0.0625, "best_pair": [[-6.125, -6.125], [-6.125, 6.125]], "certified_d3": 0, "d2": 0.0030174734915684614, "d3": 0.0, "impulses": [[6.125, 0], [-1, 2], [1.125, -1]], "points": 12481, "rational_upper": "1/25", "scaled": 1.0, "trials": 400, "width": 0.013986435127799846}, {"L": 0.01, "best_pair": [[-12.02, -12.02], [-12.02, 12.02]], "certified_d3": 0, "d2": 0.0004050493131340157, "d3": 0.0, "impulses": [[12.02, 0], [-1, 2], [1.02, -1]], "points": 12481, "rational_upper": "1/121", "scaled": 1.0, "trials": 400, "width": 0.003477937124349628}], "B1": [{"absolute_erased": [0.0], "absolute_error": 0.0, "erased": [0.0], "errors": {"analytic": [1.0], "mlp": [1.0320109640401476], "ridge": [1.0320108842289961]}, "min_slack": 0.0, "n": 1, "ratio": 0.0, "seed": 11}, {"absolute_erased": [0.0], "absolute_error": 0.0, "erased": [0.0], "errors": {"analytic": [1.0], "mlp": [1.0058274504473583], "ridge": [1.0058275111329849]}, "min_slack": 0.0, "n": 1, "ratio": 0.0, "seed": 29}, {"absolute_erased": [0.0], "absolute_error": 0.0, "erased": [0.0], "errors": {"analytic": [1.0], "mlp": [1.0276042796166962], "ridge": [1.0276043327084186]}, "min_slack": 0.0, "n": 1, "ratio": 0.0, "seed": 47}, {"absolute_erased": [0.0], "absolute_error": 0.0, "erased": [0.5], "errors": {"analytic": [0.75], "mlp": [0.761989628548586], "ridge": [0.7596753598735083]}, "min_slack": 0.0, "n": 1, "ratio": 0.25, "seed": 11}, {"absolute_erased": [0.0], "absolute_error": 0.0, "erased": [0.5], "errors": {"analytic": [0.75], "mlp": [0.7852770364628021], "ridge": [0.7868732827799514]}, "min_slack": 0.0, "n": 1, "ratio": 0.25, "seed": 29}, {"absolute_erased": [0.0], "absolute_error": 0.0, "erased": [0.5], "errors": {"analytic": [0.75], "mlp": [0.7699422493340398], "ridge": [0.7775383876220738]}, "min_slack": 0.0, "n": 1, "ratio": 0.25, "seed": 47}, {"absolute_erased": [0.0], "absolute_error": 0.0, "erased": [1.0], "errors": {"analytic": [0.5], "mlp": [0.5146224868602711], "ridge": [0.5086901137229132]}, "min_slack": 0.0, "n": 1, "ratio": 0.5, "seed": 11}, {"absolute_erased": [0.0], "absolute_error": 0.0, "erased": [1.0], "errors": {"analytic": [0.5], "mlp": [0.5028721129918304], "ridge": [0.507587906317921]}, "min_slack": 0.0, "n": 1, "ratio": 0.5, "seed": 29}, {"absolute_erased": [0.0], "absolute_error": 0.0, "erased": [1.0], "errors": {"analytic": [0.5], "mlp": [0.5226371289802163], "ridge": [0.5263226338808555]}, "min_slack": 0.0, "n": 1, "ratio": 0.5, "seed": 47}, {"absolute_erased": [0.0], "absolute_error": 0.0, "erased": [1.5], "errors": {"analytic": [0.25], "mlp": [0.2712297310826777], "ridge": [0.25988449105824646]}, "min_slack": 0.0, "n": 1, "ratio": 0.75, "seed": 11}, {"absolute_erased": [0.0], "absolute_error": 0.0, "erased": [1.5], "errors": {"analytic": [0.25], "mlp": [0.2980947621470102], "ridge": [0.2721886228256346]}, "min_slack": 0.0, "n": 1, "ratio": 0.75, "seed": 29}, {"absolute_erased": [0.0], "absolute_error": 0.0, "erased": [1.5], "errors": {"analytic": [0.25], "mlp": [0.2745444013946717], "ridge": [0.2630034283974908]}, "min_slack": 0.0, "n": 1, "ratio": 0.75, "seed": 47}, {"absolute_erased": [0.0], "absolute_error": 0.0, "erased": [2.0], "errors": {"analytic": [0.0], "mlp": [0.03969513093027721], "ridge": [2.0314116444541952e-07]}, "min_slack": 0.0, "n": 1, "ratio": 1.0, "seed": 11}, {"absolute_erased": [0.0], "absolute_error": 0.0, "erased": [2.0], "errors": {"analytic": [0.0], "mlp": [0.002087891920927218], "ridge": [1.845804263878037e-07]}, "min_slack": 0.0, "n": 1, "ratio": 1.0, "seed": 29}, {"absolute_erased": [0.0], "absolute_error": 0.0, "erased": [2.0], "errors": {"analytic": [0.0], "mlp": [0.029486074655719507], "ridge": [1.7470488455906263e-07]}, "min_slack": 0.0, "n": 1, "ratio": 1.0, "seed": 47}, {"absolute_erased": [0.0, 0.0, 0.0, 0.0], "absolute_error": 4.440892098500626e-16, "erased": [0.0, 0.0, 0.0, 0.0], "errors": {"analytic": [1.0, 1.0, 1.0, 1.0], "mlp": [1.0377930391499008, 1.0057748749662065, 1.019720168298951, 1.032345803006783], "ridge": [1.0377931012996662, 1.0057749028764094, 1.019720157513818, 1.0323458041656322]}, "min_slack": 0.0, "n": 4, "ratio": 0.0, "seed": 11}, {"absolute_erased": [0.0, 0.0, 0.0, 0.0], "absolute_error": 5.551115123125783e-16, "erased": [0.0, 0.0, 0.0, 0.0], "errors": {"analytic": [1.0, 1.0, 1.0, 1.0], "mlp": [1.003703175375519, 1.010895322796476, 1.022137253839608, 1.0065741663029553], "ridge": [1.0037031216905106, 1.010895339226235, 1.022137193256651, 1.0065742675762108]}, "min_slack": 0.0, "n": 4, "ratio": 0.0, "seed": 29}, {"absolute_erased": [0.0, 0.0, 0.0, 0.0], "absolute_error": 4.440892098500626e-16, "erased": [0.0, 0.0, 0.0, 0.0], "errors": {"analytic": [1.0, 1.0, 1.0, 1.0], "mlp": [1.0309472076267592, 1.0606101843878086, 1.0538712427167576, 1.0175707847962314], "ridge": [1.0309472214490536, 1.0606102130987347, 1.053871106625549, 1.0175708757680724]}, "min_slack": 0.0, "n": 4, "ratio": 0.0, "seed": 47}, {"absolute_erased": [0.0, 0.0, 0.0, 0.0], "absolute_error": 4.440892098500626e-16, "erased": [0.5, 0.5, 0.5, 0.5], "errors": {"analytic": [0.75, 0.75, 0.75, 0.75], "mlp": [0.8850306043147347, 0.9609853472430574, 1.0552205002364112, 0.8733889583884503], "ridge": [0.880584893328595, 0.8992535341174495, 0.8748884884293857, 0.8287883744884429]}, "min_slack": 0.0, "n": 4, "ratio": 0.25, "seed": 11}, {"absolute_erased": [0.0, 0.0, 0.0, 0.0], "absolute_error": 5.551115123125783e-16, "erased": [0.5, 0.5, 0.5, 0.5], "errors": {"analytic": [0.75, 0.75, 0.75, 0.75], "mlp": [1.0772549817423835, 0.8842182908565024, 1.0897299445641415, 0.990195813846851], "ridge": [0.9631041644301588, 0.868907832626919, 0.8893117295818209, 0.9180368243734414]}, "min_slack": 0.0, "n": 4, "ratio": 0.25, "seed": 29}, {"absolute_erased": [0.0, 0.0, 0.0, 0.0], "absolute_error": 4.440892098500626e-16, "erased": [0.5, 0.5, 0.5, 0.5], "errors": {"analytic": [0.75, 0.75, 0.75, 0.75], "mlp": [0.8865416318058296, 0.9063367119709105, 1.0359748209780701, 0.8724071907568192], "ridge": [0.8465748584592381, 0.8544766466570305, 0.9793555658285598, 0.9489852721903657]}, "min_slack": 0.0, "n": 4, "ratio": 0.25, "seed": 47}, {"absolute_erased": [0.0, 0.0, 0.0, 0.0], "absolute_error": 4.440892098500626e-16, "erased": [1.0, 1.0, 1.0, 1.0], "errors": {"analytic": [0.5, 0.5, 0.5, 0.5], "mlp": [0.6044825192088825, 0.6535168752594566, 0.6421151834028108, 0.6160793307016702], "ridge": [0.6015598647527967, 0.601231014331477, 0.5436187673473624, 0.5604104719225794]}, "min_slack": 0.0, "n": 4, "ratio": 0.5, "seed": 11}, {"absolute_erased": [0.0, 0.0, 0.0, 0.0], "absolute_error": 5.551115123125783e-16, "erased": [1.0, 1.0, 1.0, 1.0], "errors": {"analytic": [0.5, 0.5, 0.5, 0.5], "mlp": [0.6337880795806998, 0.627615456281552, 0.6673850518555376, 0.5913928094928141], "ridge": [0.5726839600357414, 0.5530241713910071, 0.5596796950931429, 0.5570404995928822]}, "min_slack": 0.0, "n": 4, "ratio": 0.5, "seed": 29}, {"absolute_erased": [0.0, 0.0, 0.0, 0.0], "absolute_error": 4.440892098500626e-16, "erased": [1.0, 1.0, 1.0, 1.0], "errors": {"analytic": [0.5, 0.5, 0.5, 0.5], "mlp": [0.5714585602726192, 0.5907854147836697, 0.8001068317380062, 0.6570313017167665], "ridge": [0.5568799017018654, 0.5638054610760445, 0.5770125293916621, 0.5758190117109696]}, "min_slack": 0.0, "n": 4, "ratio": 0.5, "seed": 47}, {"absolute_erased": [0.0, 0.0, 0.0, 0.0], "absolute_error": 4.440892098500626e-16, "erased": [1.5, 1.5, 1.5, 1.5], "errors": {"analytic": [0.25, 0.25, 0.25, 0.25], "mlp": [0.3649557959408633, 0.3012192350673861, 0.35755849301312065, 0.3137444273145192], "ridge": [0.31192210829751804, 0.28430276733905474, 0.28354277676712225, 0.3029833174502477]}, "min_slack": 0.0, "n": 4, "ratio": 0.75, "seed": 11}, {"absolute_erased": [0.0, 0.0, 0.0, 0.0], "absolute_error": 5.551115123125783e-16, "erased": [1.5, 1.5, 1.5, 1.5], "errors": {"analytic": [0.25, 0.25, 0.25, 0.25], "mlp": [0.308705928468829, 0.362498327088945, 0.30858098545675056, 0.315697166634441], "ridge": [0.29620730996442557, 0.28447137060797223, 0.277299814121536, 0.3010193407121633]}, "min_slack": 0.0, "n": 4, "ratio": 0.75, "seed": 29}, {"absolute_erased": [0.0, 0.0, 0.0, 0.0], "absolute_error": 4.440892098500626e-16, "erased": [1.5, 1.5, 1.5, 1.5], "errors": {"analytic": [0.25, 0.25, 0.25, 0.25], "mlp": [0.33629210296619894, 0.31072636007272686, 0.32928036412368206, 0.31604180173413177], "ridge": [0.2908722476281332, 0.304424614360621, 0.29473184793336304, 0.2880350017580767]}, "min_slack": 0.0, "n": 4, "ratio": 0.75, "seed": 47}, {"absolute_erased": [0.0, 0.0, 0.0, 0.0], "absolute_error": 4.440892098500626e-16, "erased": [2.0, 2.0, 2.0, 2.0], "errors": {"analytic": [4.440892098500626e-16, 4.440892098500626e-16, 8.881784197001252e-16, 4.440892098500626e-16], "mlp": [0.1416626445221723, 0.15072763501069897, 0.252295443073294, 0.1094063908402948], "ridge": [2.428749472649372e-07, 5.090331089974143e-08, 9.190292459271276e-07, 1.0235927261348365e-07]}, "min_slack": 8.881784197001252e-16, "n": 4, "ratio": 1.0, "seed": 11}, {"absolute_erased": [0.0, 0.0, 0.0, 0.0], "absolute_error": 5.551115123125783e-16, "erased": [2.0, 2.0, 2.0, 2.0], "errors": {"analytic": [5.551115123125783e-16, 4.440892098500626e-16, 8.881784197001252e-16, 4.440892098500626e-16], "mlp": [0.10674367963381015, 0.08092580150554252, 0.1522704527001909, 0.08201594278286162], "ridge": [2.1444490427846574e-07, 5.58170918374401e-08, 8.489322995686166e-07, 9.076904161631205e-08]}, "min_slack": 8.881784197001252e-16, "n": 4, "ratio": 1.0, "seed": 29}, {"absolute_erased": [0.0, 0.0, 0.0, 0.0], "absolute_error": 4.440892098500626e-16, "erased": [2.0, 2.0, 2.0, 2.0], "errors": {"analytic": [4.440892098500626e-16, 2.220446049250313e-16, 8.881784197001252e-16, 4.440892098500626e-16], "mlp": [0.172852640369502, 0.11046163727825487, 0.22044067503585507, 0.1411580681899035], "ridge": [2.1337709965596474e-07, 4.7192147190067146e-08, 6.994110905989004e-07, 9.173148707297685e-08]}, "min_slack": 4.440892098500626e-16, "n": 4, "ratio": 1.0, "seed": 47}], "B2": [{"hard": 0.015625, "optimal": 0.015625, "relu": {"error": 0.024096338208235347, "gap": 0.008471338208235347, "switch": 0.501359371265528, "tie_residual": 2.498001805406602e-16}, "seed": 11, "sharp": 0.02209708691207961, "single": 0.0, "top1": {"error": 0.024506446653270588, "gap": 0.008881446653270588, "switch": 0.4983728853022278, "tie_residual": 2.220446049250313e-16}}, {"hard": 0.015625, "optimal": 0.015625, "relu": {"error": 0.02611330725061653, "gap": 0.01048830725061653, "switch": 0.4973510924636655, "tie_residual": 5.412337245047638e-16}, "seed": 29, "sharp": 0.02209708691207961, "single": 0.0, "top1": {"error": 0.02713536599860165, "gap": 0.01151036599860165, "switch": 0.496719850825005, "tie_residual": 2.220446049250313e-16}}, {"hard": 0.015625, "optimal": 0.015625, "relu": {"error": 0.023955540775714955, "gap": 0.008330540775714955, "switch": 0.5012666974983606, "tie_residual": 2.3700659490533127e-16}, "seed": 47, "sharp": 0.02209708691207961, "single": 0.0, "top1": {"error": 0.024499523739906392, "gap": 0.008874523739906392, "switch": 0.501622621070795, "tie_residual": 1.1102230246251565e-16}}], "external_holdout_used": false, "external_support_certified": false, "fixture": "synthetic_stop_bank", "human_review_signed": false, "numpy": "2.3.5", "policy": "BLOCKED_POLICY \u00b7 BLOCKED_FOUNDATION_FIRST_GATES \u00b7 BLOCKED_NO_REGISTERED_HUMAN_REVIEWER \u00b7 external_support_certified=false \u00b7 external_holdout_used=false \u00b7 human_review_signed=false"}
```

```json
{"controls": {"absolute": "BLOCKED_VETA4_TARGET_LEAK", "dense": "BLOCKED_VETA4_SPARSITY_VIOLATION", "m0": "BLOCKED_VETA4_TARGET_LEAK"}, "deterministic": true, "direct_runs": 2, "external_holdout_used": false, "external_support_certified": false, "f10": 2, "fixture": "synthetic_stop_bank", "human_review_signed": false, "json_sha256": "fe8ff0c269b56f8231c570a499dc50bd28bb70fff220ed40f645a048fa46391e", "policy": "BLOCKED_POLICY \u00b7 BLOCKED_FOUNDATION_FIRST_GATES \u00b7 BLOCKED_NO_REGISTERED_HUMAN_REVIEWER \u00b7 external_support_certified=false \u00b7 external_holdout_used=false \u00b7 human_review_signed=false", "rows": [4, 30, 3], "verdict": "VETA4_CONTROLS_PASS"}
```

</details>

## Límites y prioridades

1. La lista de horizontes exhibe tres regímenes. Quedan abiertos la clasificación completa de cuerpos suaves, la posibilidad de otros horizontes, las construcciones con facetas en dimensión superior y el coste óptimo entre impulsos arbitrarios.
2. El modelo prescribe entradas comunes y un offset desconocido eliminado por diferencias. Otros sensores, compensación de precarga, lazo cerrado y ruido estocástico requieren contratos propios. Para puertos no inyectivos queda abierta la alcanzabilidad de la cota del banco.
3. El ejemplo SAE es de baja dimensión. Extender las constantes a diccionarios aprendidos y códigos con múltiples soportes requiere hipótesis adicionales. Se necesita revisión matemática y bibliográfica independiente antes de reivindicar prioridad. Los antecedentes se distinguen en el [prerregistro](PRERREGISTRO_ETAPA_0.md), en especial la [estabilización poliédrica](https://doi.org/10.1137/20M1388796) y las [limitaciones previas de inferencia amortizada](https://proceedings.mlr.press/v267/o-neill25a.html).
4. Los resultados son locales a estos módulos Lean y ensayos sintéticos. No se modifica ningún enunciado de BaseCore ni de los papers o el monolito. No cambian hipótesis, conclusiones, resúmenes, predicciones, etiquetas, contratos, A01–A37/B01–B15 ni correspondencias de la matriz. No hay datos externos, certificación, puente automático al runtime ni validación fenomenológica.

## Verificaciones de integración

Se verificó una copia Git local del árbol preparado, incluido el historial de la base. El primer intento de `test:phase1b` salió 1 al heredar Lean en PATH durante el perfil Node y buscar un directorio de paquetes interno ausente. Se repitió la cadena completa con el entorno normal de Node de CI y la herramienta de Lean habilitada en la fase 1c y su auditoría dedicada con paquetes externos. No se modificó esa aserción. Las cuatro verificaciones de raíz, la puerta de release y la segunda ejecución de la suite dieron los códigos que siguen.

En la raíz, las tres primeras verificaciones dieron PASS. Integridad registró 25 PDF, el registro 17 entradas con 17 identificadores únicos y seis clases permitidas. La auditoría de reproducibilidad devolvió código 0 y el siguiente estado con deuda histórica en los manifiestos protegidos.

```json
{
  "output_json": "_build/canonical_hardening/public_release_reproducibility_audit.json",
  "output_markdown": "_build/canonical_hardening/public_release_reproducibility_audit.md",
  "status": "PASS_WITH_TRACKED_GAPS",
  "findings": [
    "canon_manifest_has_pdf_only_sources",
    "pdf_release_manifest_has_pdf_only_entries",
    "pdf_release_manifest_has_dropped_entries",
    "pdf_release_manifest_contains_local_build_paths",
    "freeze_manifest_records_dirty_worktree_at_hardening_start"
  ]
}
```

En el directorio interior, la cadena v12 quedó anclada a la base con `VERIFIED_ANCESTORS` y `POSTMERGE_CONSERVATION_PASS`. El recuento incluye 420 inmutables y 15 actualizaciones históricas autorizadas, 202 coincidencias en disco y 233 normalizadas. Las 12 secciones generadas estaban ausentes en el archivo exportado. Se compararon los cuatro predecesores contra los blobs de la base. Solo cambian los dos índices V2, la guía de Lean y el control de higiene dentro de la superficie protegida. El control de 1b alteró un byte de cada ruta en copia aislada.

```jsonl
{"name":"veta4_byte_change_0","exit":1,"verdict":"POSTMERGE_CONSERVATION_FAIL","reason":"CONTENT_MISMATCH"}
{"name":"veta4_byte_change_1","exit":1,"verdict":"POSTMERGE_CONSERVATION_FAIL","reason":"CONTENT_MISMATCH"}
{"name":"veta4_byte_change_2","exit":1,"verdict":"POSTMERGE_CONSERVATION_FAIL","reason":"CONTENT_MISMATCH"}
{"name":"veta4_byte_change_3","exit":1,"verdict":"POSTMERGE_CONSERVATION_FAIL","reason":"CONTENT_MISMATCH"}
```

La cobertura conserva 250 EXACT_MATCH, 26 FINITE_OR_PARTIAL_KERNEL, 170 PENDING_MATHLIB y 16 EMPIRICAL_OR_PROTOCOL_BOUNDED para 462 objetivos y 1612 teoremas o lemas sintácticos de la primera biblioteca. Se obtuvieron 38/38 comprobaciones matemáticas y 10/10 de Frente D. La prosa pasó en 12 unidades con revisión semántica independiente pendiente. Los 113 archivos de QICNLean y los 18 módulos V2 previos están intactos. No se modificó ningún script previo de paso4b.

En los dos perfiles de `test:veta4`, se comprueban los cuatro archivos fuente nuevos mediante LF estricto y CRLF generado por `git init`, `core.autocrlf=true` y `checkout-index`. Se rechazan finales mixtos en los archivos nuevos. Se ensayó también una copia completa CRLF en Linux y, por separado, una lectura mixta simulada en memoria de QICNObservationBudget. Ambas dieron VETA4_PASS. Esto no equivale a ejecutar Windows nativo.

### Registro de comandos y códigos

Los cuatro primeros comandos parten de la raíz. Los demás parten del marco interior. Los rechazos de los dos scripts sin paquetes y de las tres mutaciones devolvieron 2 con stderr vacío.

```text
0  node scripts/verify-canonical-integrity.cjs
0  node scripts/verify-claim-registry.cjs
0  node scripts/verify-canonical-release.cjs
0  node scripts/audit-public-release-reproducibility.cjs
0  npm run --silent verify:release
0  npm run --silent verify:conservation:postmerge
0  npm run --silent verify:hygiene
0  npm run --silent test:hygiene
0  npm run --silent verify:lean:coverage
0  npm run --silent verify:math
0  npm run --silent verify:prose
0  npm run --silent test:front-d
0  npm run --silent test:phase1a  PHASE_1A_SENSORS_PASS checks=77
0  npm run --silent test:phase1b  PHASE_1B_GATES_PASS checks=53
0  npm run --silent test:phase1c  PHASE_1C_LEAN_PASS checks=22
0  npm run --silent test:phase1d  PHASE_1D_CI_PASS checks=17
0  npm run --silent test:phase2a  PHASE_2A_MATH_BRIDGE_PASS
0  npm run --silent test:fasem:lote1  FASEM_LOTE1_PASS
0  npm run --silent test:fasem:lote2  FASEM_LOTE2_M1_PASS
0  npm run --silent test:fasem:lote3  FASEM_LOTE3_M2_PASS
0  npm run --silent test:fasem:lote4  FASEM_LOTE4_M4_PASS
0  npm run --silent test:p0ab  P0_AB_FOUNDATIONS_PASS
0  npm run --silent test:p0cd  P0_CD_FOUNDATIONS_PASS
0  npm run --silent test:p1:paper1-basecore  P1_PAPER1_BASECORE_PASS
0  npm run --silent test:lote-ab:validation-sigma1  LOTE_AB_VALIDATION_SIGMA1_PASS
0  npm run --silent test:paper4-paper10  PAPER4_PAPER10_VALIDATION_PASS
0  npm run --silent test:p2-p3-p4  P234_CONTROLS_PASS
0  npm run --silent test:veta2-veta3  VETA2_VETA3_PASS
0  npm run --silent test:veta1  VETA1_PASS
0  npm run --silent test:veta4  VETA4_PASS
0  python -B scripts/paso4b/test_veta4_research.py  VETA4_CONTROLS_PASS
2  python -S -B scripts/paso4b/test_veta4_research.py  BLOCKED_PYTHON_ENV
2  python -S -B scripts/paso4b/run_veta4_experiments.py  BLOCKED_PYTHON_ENV
2  python -B scripts/paso4b/run_veta4_experiments.py --negative m0  BLOCKED_VETA4_TARGET_LEAK
2  python -B scripts/paso4b/run_veta4_experiments.py --negative absolute  BLOCKED_VETA4_TARGET_LEAK
2  python -B scripts/paso4b/run_veta4_experiments.py --negative dense  BLOCKED_VETA4_SPARSITY_VIOLATION
2  node scripts/verify-policy-and-regression.cjs --strict-policy  BLOCKED_POLICY
```

### Veredictos brutos de regresión y de política

```json
{"mode":"legacy_exact_tuple_regression","verdict":"LEGACY_EXACT_TUPLE_REGRESSION_PASS","v35_passed":"6/6","v35_verdict":"V35 all legacy verification: PASS; passed=6/6","source":"isolated_legacy_run","restored_line_endings":[],"v31_verdict":"BLOCKED_FOUNDATION_FIRST_GATES","input_manifest":"docs/fixtures/EXTERNAL_SESSION_ZERO_SYNTHETIC_FIXTURE_v27.json","manifest_sha256":"e00b315df688934186ca148dd043b0d9495957be586a7477457219028d832f6a","blocking_reasons":["BLOCKED_AFFINE_LEAKAGE","BLOCKED_MI_LEAKAGE_MILLER_MADOW","BLOCKED_STRAW_MAN_RIVAL","BLOCKED_TEMPORAL_DEPENDENCE_STRICT","BLOCKED_TYPE_CONFUSION","BLOCKED_CIRCULAR_CALIBRATION","BLOCKED_BRIDGE_HYPOTHESES_UNVERIFIED","BLOCKED_ESTIMATOR_UNVERIFIED","BLOCKED_STRAW_MAN_RIVAL_VARIANCE"],"failures":[],"external_support_certified":false,"external_holdout_used":false,"human_review_signed":false}
```

```json
{"mode":"strict_policy","verdict":"BLOCKED_POLICY","source":"isolated_legacy_run","v31_verdict":"BLOCKED_FOUNDATION_FIRST_GATES","governance_verdict":"BLOCKED_NO_REGISTERED_HUMAN_REVIEWER","v31_blocking_reasons":["BLOCKED_AFFINE_LEAKAGE","BLOCKED_MI_LEAKAGE_MILLER_MADOW","BLOCKED_STRAW_MAN_RIVAL","BLOCKED_TEMPORAL_DEPENDENCE_STRICT","BLOCKED_TYPE_CONFUSION","BLOCKED_CIRCULAR_CALIBRATION","BLOCKED_BRIDGE_HYPOTHESES_UNVERIFIED","BLOCKED_ESTIMATOR_UNVERIFIED","BLOCKED_STRAW_MAN_RIVAL_VARIANCE"],"policy_blocking_reasons":["BLOCKED_FOUNDATION_FIRST_GATES","BLOCKED_NO_REGISTERED_HUMAN_REVIEWER"],"external_support_certified":false,"external_holdout_used":false,"human_review_signed":false}
```

### Auditoría Lean 4.31.0 e integración de los recibos

Desde el marco interior, con los paquetes de Mathlib fijados por el manifiesto, se ejecutó en serie el comando siguiente. El directorio de recibos era nuevo. No se solicitó reanudación.

```sh
python3 -B scripts/verify-lean.py --packages-dir "$CACHE" --receipt-dir "$RECEIPTS" --kernel-only
```

Código 0. Los 134 archivos se auditaron sin reutilización de recibos. Cada biblioteca incluye un archivo agregado. Las 53 declaraciones públicas nuevas corresponden a 38 teoremas y 15 definiciones. Los recuentos del kernel incluyen también símbolos auxiliares.

| Biblioteca o módulo | Archivos | Declaraciones públicas | Símbolos auditados |
|---|---:|---:|---:|
| QICNLean | 113 | 3096 | 4466 |
| QICNLeanV2 | 21 | 612 | 762 |
| Total | 134 | 3708 | 5228 |
| ↳ C1WipingOutTrichotomy | 1 | 19 | 22 |
| ↳ DestructiveReadoutAndAmortization | 1 | 34 | 41 |

Ambos módulos se recompilaron individualmente con los objetos recién generados, `lean -j 1 -DwarningAsError=true` y opciones del proyecto. Cada uno salió 0 con cero bytes de salida. La exigencia de salida vacía se aplica a los dos módulos nuevos. El proyecto histórico conserva avisos de estilo. La ejecución separada de `lean -j 1 -DwarningAsError=true AuditQICNLeanV2.lean` resolvió los 601 nombres. Se conservan los 94 imports directos de Mathlib, SHA-256 `275abda62fb9403544bacfdd4d99011bcf3b6b722c45cd73082b6016a0cf47a2`.

Campos globales de la salida y filas completas de los dos módulos nuevos. La huella identifica esta ejecución local. Las duraciones y la memoria de los recibos pueden cambiar al reproducirla.

SHA-256 de `summary.json` igual a `0d1f562a7be0fefe96ce10d499711c914e1c937e30b099355bb7dd437833f3e4`.

```json
{
  "external_holdout_used": false,
  "external_support_certified": false,
  "extra_axioms": 0,
  "historical_v2_declarations_audited": 601,
  "human_review_signed": false,
  "lean_version": "Lean (version 4.31.0, x86_64-unknown-linux-gnu, commit 68218e876d2a38b1985b8590fff244a83c321783, Release)",
  "libraries": {
    "QICNLean": {
      "aggregate_audited": true,
      "axioms": [
        "Classical.choice",
        "Quot.sound",
        "propext"
      ],
      "kernel_symbols_audited": 4466,
      "modules": 112,
      "public_declarations": 3096,
      "source_files": 113
    },
    "QICNLeanV2": {
      "aggregate_audited": true,
      "axioms": [
        "Classical.choice",
        "Quot.sound",
        "propext"
      ],
      "kernel_symbols_audited": 762,
      "modules": 20,
      "public_declarations": 612,
      "source_files": 21
    }
  },
  "mode": "kernel-only",
  "sorry": 0,
  "verdict": "PASS"
}
```

```json
[
  {
    "axioms": [
      "Classical.choice",
      "Quot.sound",
      "propext"
    ],
    "cache_hit": false,
    "kernel_symbols_audited": 22,
    "library": "QICNLeanV2",
    "module": "QICNLeanV2.C1WipingOutTrichotomy",
    "peak_rss_kb": 2836204,
    "public_declarations": 19,
    "receipt_sha256": "30221ecb141a243b60c54866743c6f18e7827e230cd60adf0d813356851289fc"
  },
  {
    "axioms": [
      "Classical.choice",
      "Quot.sound",
      "propext"
    ],
    "cache_hit": false,
    "kernel_symbols_audited": 41,
    "library": "QICNLeanV2",
    "module": "QICNLeanV2.DestructiveReadoutAndAmortization",
    "peak_rss_kb": 2935664,
    "public_declarations": 34,
    "receipt_sha256": "781c2ddfcd8a239b8376874641fe01e24c104b695e5ae540367673760689b937"
  }
]
```

Se repitieron los consumidores de los recibos completos. Se contrastaron fuentes y dependencias, huellas y axiomas por declaración, con controles de mutación y perturbaciones ±1. Los dos últimos comandos ensamblan recibos públicos locales a partir de salidas reales en un directorio temporal. Los estados de GitHub Actions se informan aparte.

```text
0  QICN_P234_SUMMARY="$RECEIPTS/summary.json" npm run --silent test:p2-p3-p4
0  QICN_VETAS_SUMMARY="$RECEIPTS/summary.json" npm run --silent test:veta2-veta3
0  QICN_VETA1_SUMMARY="$RECEIPTS/summary.json" npm run --silent test:veta1
0  QICN_VETA4_SUMMARY="$RECEIPTS/summary.json" npm run --silent test:veta4
0  node scripts/ci-public-receipts.cjs node-canon "$LOCAL_CI"
0  node scripts/ci-public-receipts.cjs lean-formal "$LOCAL_CI"
```

```json
{
  "verdict": "VETA4_PASS",
  "direct_mathlib": 94,
  "files": 134,
  "audited": 601,
  "checked_kernel": true,
  "checked_experiment": false,
  "crlf": true,
  "rejected": 37,
  "experiment": null,
  "boundary": "BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false",
  "external_support_certified": false,
  "external_holdout_used": false,
  "human_review_signed": false
}
```

El PASS de software conserva la frontera de adjudicación y de gobernanza.

BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false
