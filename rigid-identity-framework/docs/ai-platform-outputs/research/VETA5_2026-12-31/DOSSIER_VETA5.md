# Veta 5 · Cuándo puede una memoria compensar una planta no pasiva

Base `b4d0df6871848e02612a063b24177bf406e8699b`. [Prerregistro](PRERREGISTRO_ETAPA_0.md) en `cfe080b`, IQC en `647cfc8`, lazo en `8bc1d27` y experimento en `02919de`. Esta entrega se limita a los módulos del Frente C y a ensayos sintéticos. Ningún resultado identifica una planta de laboratorio.

BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false

## Explicación para humanos

La memoria es una ficha dentro de una caja. La planta intenta moverla una distancia d. La ficha puede recorrer solo parte de esa distancia al chocar con el límite. Se contabiliza el trabajo de la fuerza final y, por separado, el de su cambio. El segundo es el término de Popov. En una sola trayectoria la ficha no avanza contra el empuje. Esa propiedad da una cota de energía que una prueba basada únicamente en amplitudes desaprovecha.

El coste por paso tras descontar el cambio de energía almacenada incluye el movimiento de la ficha y la parte del desplazamiento perdida en el límite. Huber da un mínimo para la suma. Un empuje pequeño tiene coste cuadrático y uno grande puede tener coste solo lineal. Con una cota de amplitud se puede garantizar suficiente disipación para cubrir una pérdida de margen de la planta. Fuera de ese rango la prueba deja de garantizarlo.

Si dos fichas parten de posiciones distintas, la que ya está en el borde puede quedarse inmóvil bajo el mayor empuje. La otra avanza bajo el menor. Las diferencias de movimiento y de empuje pueden tener signos opuestos. Por eso el control de energía de cada ejecución no establece contracción entre ejecuciones.

En el ejemplo formal, la planta entrega trabajo neto en una prueba desde reposo y amplifica demasiado un impulso para el criterio de pequeña ganancia. Una vez cerrada la realimentación, el término de diferencia coincide con el filtro de la planta. El balance conjunto da una cota uniforme de energía. El ejemplo divergente demuestra que hay lazos cercanos donde la falta de margen tiene consecuencias reales.

## Mejoras de Frontera sobre la Especificación Base

| Avance formal | Razón | Ganancia frente al objetivo mínimo |
|---|---|---|
| FIR sobre el residuo de proyección en Hilbert | El normal admite cualquier punto del cuerpo como comparación. | Una combinación convexa finita de estados admisibles también sirve. Incluye retardos arbitrarios y pesos variables por paso. La entrada del emparejamiento es el residuo, sin atribuir signo al trabajo bruto de cualquier FIR. |
| Equivalencia de Gram | El puerto sintetiza los canales en una dirección común. La suma de normas ignora su geometría. | La mejor constante uniforme de síntesis coincide con la mejor cota de Rayleigh. Incluye G=0. En dos ejes ortogonales unitarios de peso uno permite G=1 donde la traza da 2. No se afirma optimalidad sobre movimientos restringidos por radios nulos. |
| Huber en bolas y criterio necesario y suficiente regional | La identidad radial y la desigualdad triangular bastan. | Se extiende la cota a bolas en cualquier dimensión y se caracteriza el conjunto completo de coeficientes escalares válidos, incluidos radios cero. |
| Balance firmado y resolución implícita | El mismo filtro aparece en la planta y en el trabajo de la memoria. | Hay una identidad para todo paso del resonador con un resto positivo explícito y solución única para todo nivel no negativo, incluso cuando no se acredita estabilidad. Así se separan solvencia algebraica y estabilidad. |

## C1 · [Desigualdades de trayectoria](../../../../lean/QICNLeanV2/PlasticDissipationIQC.lean)

Sea s la proyección de m+d sobre K cerrado, convexo y no vacío en Hilbert real. Se usa el proyector existente. Para la energía con centro en cero se exige además 0∈K.

- `convexStop_lag_iqc` prueba ⟨s−p,s−m⟩ ≤ ⟨s−p,d⟩ para todo p∈K. Con p=m se obtiene `convexStop_difference_iqc`. Con p igual a una mezcla de estados pasados se obtiene `convexStop_fir_residual`, es decir ⟨s−Σwⱼpⱼ,m+d−s⟩ ≥ 0 si wⱼ≥0 y Σwⱼ=1. El signo se obtiene por la desigualdad variacional. Una implementación causal debe usar estados disponibles.
- `convexStop_popov_iqc` da en cada prefijo aΔV+(a/2+b)Σ‖Δm‖² ≤ Σ(a⟨s,d⟩+b⟨Δm,d⟩) para a,b≥0 y V=‖m‖²/2.
- `motion` M es Σαᵢ(Δmᵢ)². `rayBound` expresa ⟨Gram u,u⟩ ≤ G‖u‖² para todo u. `trace_rayBound` toma G=Σαᵢ‖cᵢ‖². `synthesis_iff_rayBound` prueba equivalencia con ‖Σαᵢzᵢcᵢ‖² ≤ GΣαᵢzᵢ² para todo z. Se usa una suma de cuadrados y, en sentido inverso, zᵢ=⟨cᵢ,u⟩. `coupledBank_difference_iqc` concluye M≤⟨Δq,d⟩ y ‖Δq‖²≤GM, sin dividir por cero.
- `huber` es Hᵣ(z)=z²/2 para |z|≤r y r|z|−r²/2 en el exterior. `rhoIn` vale 1/2 si D≤r y r/D−r²/(2D²) en otro caso. `huber_quadratic_lower_bound` prueba igualdad en D>0 y cota para |z|≤D. Por simetría vale también en −D. `huber_sharp` da la equivalencia entre validez uniforme de k z²≤Hᵣ(z) y k≤rhoIn. `ballStop_huber_iqc` usa el balance radial previo para obtener ΔV+Hᵣ(‖d‖)≤⟨s,d⟩.
- `loss` L suma αᵢHᵣᵢ(⟨cᵢ,d⟩). `supply` S suma a⟨q⁺,d⟩+b⟨q⁺−q,d⟩. `hybrid_step` y `coupledBank_popov_huber_iqc` dan Σ(S−bM)≥a(V_T−V₀)+aΣL por la disipación exacta previa y telescopaje. `regional` sustituye cada Huber por su minorante cuadrático. `regional_input_strict_passivity` garantiza que esa forma está por debajo de L en la región. Para obtener un margen estricto sobre toda H hace falta que la forma domine κ‖d‖² con κ>0, lo que puede fallar en el núcleo del banco.
- `ce_v5_no_global_quadratic_input_passivity` elige d=r+r/ν desde m=0, donde la disipación real coincide con Hᵣ(d)<νd² para cualesquiera r,ν>0. `ce_v5_popov_difference_multiplier_fails_incrementally` obtiene Δδm=−1/2 y δd=1/2. El lado cuadrático vale 1/4 y el trabajo −1/4.

## C2 y C3 · [Cierre de lazo](../../../../lean/QICNLeanV2/NonPassiveClosedLoopIQC.lean)

La estructura `Loop` incluye pesos y multiplicadores no negativos, ganancia g≥0, W≥0, estados admisibles, ecuación de actualización y desigualdad de planta ΔW+S+μ‖d‖²≤g‖w‖². La entrada de la planta es la reacción negativa. W puede incluir historia del filtro. La estructura es un contrato sobre trayectorias. Hace falta verificarla para cada realización.

Con `budget` E=W+aV y η=μ+aκ>0, `compensated` demuestra `Stable` en todo T si L≥κ‖d‖² en los pasos realizados.

$$
0\le E_T,\qquad E_T+\eta\sum_{t<T}\|d_t\|^2\le E_0+g\sum_{t<T}\|w_t\|^2.
$$

Por tanto C₀=1/η, C₁=g/η y la ganancia en norma desde energía inicial nula es a lo sumo √(g/η). `iqc_closed_loop_l2_stability` toma κ=0 y μ>0 sin restricción de amplitud. `huber_shortage_compensation_stability` admite μ negativo con cotas por canal y coercividad de la forma regional. Para usar una cota de fuerza w·d, Young permite gastar la mitad del margen combinado y fijar g igual a su inverso dividido por dos. El control de d no garantiza convergencia de todas las coordenadas internas.

La función `plant` implementa x⁺=(1−K)x+p d⁻+B(3u−2v)+w. Con `energy` W=(Kx²+p(d⁻)²)/2, d=x⁺−x, `resonator_balance` da exactamente

$$
\Delta W+(1-K/2-p)d^2+\tfrac p2(d-d^-)^2=(w+B(3u-2v))d .
$$

`resonator_step_unique` reduce la incógnita d a la ecuación proximal existente con pesos 3Bαᵢ. Con u=−q⁺, v=−q, B≥0, `resonator_popov_huber` demuestra

$$
\Delta(W+BV)+(1-K/2-p)d^2+\tfrac p2(d-d^-)^2+B(L+2M)\le wd.
$$

La positividad de W requiere K,p≥0. En la especialización escalar se usa cᵢ=1. La autoridad H del ensayo se absorbe en B=bH. Ambos multiplicadores son positivos cuando B>0.

### Separación y divergencia

- `fourWork` calcula el trabajo en cuatro pasos desde reposo. Para p=0, K=B=1 y entradas (1,2,2,1), las posiciones son (3,4,2,−1) y Σud=−2. Un impulso unitario da respuesta 3 en posición y el stop unitario responde con 1. El producto de ganancias es por lo menos 3. El criterio en posición se distingue del suministro en desplazamiento.
- `Closed` impone la realimentación, `closed_step` garantiza una única solución en cada paso y `total` suma x²/2+m²/2. `witness_gain` da E_T+Σd²/4≤E₀+Σw². `strict_three_way_certificate_separation` reúne trabajo negativo, producto mayor que uno, solvencia y estabilidad para el mismo sistema. El trabajo de diferencia lleva coeficiente 2 y el de nivel 1.
- `ce_v5_uncompensated_shortage_instability` cambia K a −1. La planta tampoco es pasiva, con trabajo −2 para (1,0,0,−1). Desde x₀=2, m₀=1 y w=0 se mantiene m=1 y xₜ=1+2ᵗ, dₜ=2ᵗ. El almacenamiento anterior pierde positividad y ningún balance con energía inicial finita y margen positivo puede acotar esa trayectoria.

## Simulación y decisiones

[Ejecutor](../../../../scripts/paso4b/run_veta5_iqc_experiments.py) y [controles](../../../../scripts/paso4b/test_veta5_iqc_research.py). Magnitudes adimensionales, tiempo en muestras, CPU monohilo y float64. Tolerancia absoluta 1e−11. Los máximos describen mallas deterministas o tres semillas, sin intervalos de confianza poblacionales.

### C1 · Autoridad de realimentación

p=ρ², K=f(1−p), f∈{1,3}, cos θ=(1+p−K)/(2ρ), b=sin θ/5. Los polos son ρ exp(±iθ). Se usa un banco colineal de k radios i/k y pesos proporcionales a los radios con suma uno. La fuerza se calcula al final del paso y el término retardado usa la fuerza anterior. Se invierte por tramos d+3Bq(m+d)=p d⁻−Kx+2Bq(m)+w. Cada paso comprueba la ecuación, la admisibilidad, el balance de planta, la disipación exacta del banco, Popov, Huber, la composición y la cota tras Young. El exceso reportado es el máximo de los residuos de desigualdad y los valores absolutos de los errores de identidad.

1. La respuesta de posición previa al filtro tiene núcleo ρⁿ sin((n+1)θ)/sin θ, por la recurrencia de segundo orden. El filtro tiene suma de valores absolutos 5. La elección de b da envolvente de ganancia 1/(1−ρ). El banco tiene cota incremental 2 en posición con igual historia inicial. El criterio estricto 2H/(1−ρ)<1 tiene supremo excluido (1−ρ)/2.
2. Para pasividad ordinaria se aplica uᵢ=sin(πi/256), i=0,…,2047, desde reposo con w=0. Σud<0 excluye el criterio de planta pasiva para todo H positivo. Esto no excluye otras pruebas con almacenamiento aumentado.
3. Sea δ=1−K/2−p. Con f=1 se conserva el margen global δ>0. Con f=3 se exige |d|≤3 y δ+bHκ>0 para κ=ΣαᵢHᵣᵢ(3)/9. El ínfimo de H positivo de este certificado es max(0,−δ/(bκ)). El supremo algebraico es infinito. En el caso regional la condición de amplitud se comprueba por separado y no se infiere para H no ensayado.

Para H en la mitad de la frontera de pequeña ganancia, la propia frontera, 0.1, 0.5, 1, 2, 4, 8 y 16 se comprueban los márgenes. Se simulan solo los que tienen margen positivo. Cada ejecución arranca en cero y toma wᵢ=0.24 sin(θi) durante 160 pasos y cero durante otros 96. El factor de la tabla compara 16 con el supremo de pequeña ganancia. Se trata de una razón entre autoridades certificables dentro del barrido. El cociente de supremos algebraicos sin tope es infinito, condicionado al dominio en el caso regional.

| ρ | k | f | Trabajo ordinario | Ínfimo IQC | Prefijos completos | Margen en 16 | Exceso máximo | Factor en 16 |
|---|---|---|---|---|---|---|---|---|
| 0.95 | 2 | 1 | -0.147125542 | 0 | 9 | 0.04875 | 2.33147e-15 | 640 |
| 0.95 | 2 | 3 | -0.121145019 | 1.94414764 | 4 | 0.352454097 | 4.85723e-17 | 640 |
| 0.95 | 4 | 1 | -0.147125542 | 0 | 9 | 0.04875 | 1.83187e-15 | 640 |
| 0.95 | 4 | 3 | -0.121145019 | 2.13229096 | 3 | 0.317053736 | 3.29597e-17 | 640 |
| 0.99 | 2 | 1 | -0.317612351 | 0 | 9 | 0.00995 | 3.06422e-14 | 3200 |
| 0.99 | 2 | 3 | -0.271004974 | 0.865294905 | 3 | 0.174033517 | 1.66533e-16 | 3200 |
| 0.99 | 4 | 1 | -0.317612351 | 0 | 9 | 0.00995 | 2.39808e-14 | 3200 |
| 0.99 | 4 | 3 | -0.271004974 | 0.949033122 | 3 | 0.157799677 | 2.77556e-16 | 3200 |

**Salidas de dominio conservadas.** Al primer intento el monitor detuvo el barrido de amplitud 0.24. Se registró cada prefijo válido y se excluyó el paso que rebasó D. Con ρ=0.99 y f=3, para H=1 el primer paso exterior fue el índice 43 en ambos bancos. Para H=2 ocurrió en 69 y 57 con k=2 y 4, respectivamente. Se cuenta desde cero. Los cuatro casos no reciben certificado de horizonte completo. Un ensayo de sensibilidad posterior al registro, con amplitud 0.03 y los mismos dos bancos, completó los cinco H con margen positivo en cada uno. El mayor |d| fue 0.131742 redondeado. Se incluyen los dos barridos en el JSON, sin usarlos para sustituir los datos iniciales.

El presupuesto del núcleo es 4+2k parámetros y una cota de 8k²+40k+32 operaciones escalares por paso. Se cuentan coeficientes de planta y filtro, radios y pesos, formación y ordenación de 2k nudos, barrido de pendientes, fuerza y actualización. Para k=2 son 8 y 144, para k=4 son 12 y 320. Es una estimación del algoritmo con ordenación por inserción para estas listas cortas. No cuenta instrucciones de NumPy, monitor, excitador ni identificación.

### C2 · Reversa M4 en el resonador deficitario

ρ=0.95, f=3, H=8, k=4, radios (0.25,0.5,0.75,1) y pesos (0.1,0.2,0.3,0.4). Para cada radio τ y t=τ−h,τ,τ+h con h=1/8 se reinicia el sistema y se aplican dos preparaciones opuestas d=±2 con reversa −2t en sendas réplicas. Se emplea un actuador ideal que calcula la fuerza necesaria con el simulador. La planta con realimentación resuelve después la ecuación implícita y se verifica que realiza el desplazamiento. Este ensayo supone control exacto de posición. El estimador solo recibe la tabla de observaciones y h. El ruido uniforme independiente está en la lectura de fuerza y no en el canal de realimentación.

La media de fuerzas de reversa con signo invertido recupera la carga desde memoria cero. La segunda diferencia centrada con signo invertido dividida por h aísla cada peso. Los errores de la media se acotan por ε y la suma de los valores absolutos del stencil es 4/h, como en los resultados anteriores de identificabilidad. El margen es 0.13415186784, |d| máximo 2.25, trabajo plástico acumulado sin el factor B igual a 33.45 y 48 pasos por fila. La energía se controla en cada réplica desde reposo.

| ε | Semilla | Error máximo de peso | 4ε/h | Exceso máximo |
|---|---|---|---|---|
| 0.0 | 11 | 1.4432899320127035e-15 | 0.0 | 3.552713678800501e-15 |
| 0.0 | 29 | 1.4432899320127035e-15 | 0.0 | 3.552713678800501e-15 |
| 0.0 | 47 | 1.4432899320127035e-15 | 0.0 | 3.552713678800501e-15 |
| 0.001 | 11 | 0.01647877136871917 | 0.032 | 3.552713678800501e-15 |
| 0.001 | 29 | 0.013251447635661495 | 0.032 | 3.552713678800501e-15 |
| 0.001 | 47 | 0.013162094773700866 | 0.032 | 3.552713678800501e-15 |
| 0.01 | 11 | 0.16478771368718165 | 0.32 | 3.552713678800501e-15 |
| 0.01 | 29 | 0.132514476356629 | 0.32 | 3.552713678800501e-15 |
| 0.01 | 47 | 0.13162094773699548 | 0.32 | 3.552713678800501e-15 |

### C3 · Controles

Los lados de la comparación incremental fueron +0.25 y −0.25. Para ν=0.1, 0.01 y 0.001, las razones H₁(d)/d² fueron 0.08677685950413223, 0.009851975296539556 y 0.0009985019975029966. El lazo adverso resolvió 32 pasos por inversión del puerto con d₃₁=2147483648 y x₃₂=4294967297.

### Reproducción y salidas crudas

Desde el directorio interior se ejecutan los comandos siguientes.

```sh
python -B scripts/paso4b/run_veta5_iqc_experiments.py
python -B scripts/paso4b/test_veta5_iqc_research.py
```

Las dos ejecuciones sucesivas en cada entorno dieron bytes idénticos. El campo de versión de NumPy distingue los JSON. Los demás campos coincidieron exactamente en esta máquina. El hash incluye el salto de línea.

- NumPy 2.3.5 · `ef55eb1e55f07ad9f6d1006deed80e43322693c2c51ddd3871a357dd2c21fedb`
- NumPy 2.2.6 · `688aa76d453b613a9fc0c3c0d86e033542ebf0ff620011f573d668342522c2bb`

<details>
<summary>JSON íntegro de C1, sensibilidad, C2 y C3 con NumPy 2.3.5</summary>

```json
{"C1": [{"amplitude": 0.24, "b": 0.06244997998398407, "certified": [{"H": 0.012500000000000011, "balance": 1.609823385706477e-15, "d2": 424.7464734365338, "excess": 1.609823385706477e-15, "margin": 0.04874999999999996, "max_d": 2.4707040917804877, "plastic": 175.28829836863238, "steps": 256, "w2": 4.561469521111647}, {"H": 0.025000000000000022, "balance": 2.3314683517128287e-15, "d2": 421.1773080860962, "excess": 2.3314683517128287e-15, "margin": 0.04874999999999996, "max_d": 2.461381529071859, "plastic": 174.35201567876948, "steps": 256, "w2": 4.561469521111647}, {"H": 0.1, "balance": 1.7763568394002505e-15, "d2": 400.0907318644773, "excess": 1.7763568394002505e-15, "margin": 0.04874999999999996, "max_d": 2.40490462448292, "plastic": 168.7227791400977, "steps": 256, "w2": 4.561469521111647}, {"H": 0.5, "balance": 9.992007221626409e-16, "d2": 296.7087556644089, "excess": 9.992007221626409e-16, "margin": 0.04874999999999996, "max_d": 2.0964823431115174, "plastic": 139.82390324687657, "steps": 256, "w2": 4.561469521111647}, {"H": 1.0, "balance": 4.996003610813204e-16, "d2": 188.9029217681784, "excess": 4.996003610813204e-16, "margin": 0.04874999999999996, "max_d": 1.6857155935417305, "plastic": 105.47479791931532, "steps": 256, "w2": 4.561469521111647}, {"H": 2.0, "balance": 1.6653345369377348e-16, "d2": 50.18256048816275, "excess": 1.6653345369377348e-16, "margin": 0.04874999999999996, "max_d": 0.8568967895502202, "plastic": 43.21085091687632, "steps": 256, "w2": 4.561469521111647}, {"H": 4.0, "balance": 4.85722573273506e-17, "d2": 4.632079815169217, "excess": 5.551115123125783e-17, "margin": 0.04874999999999996, "max_d": 0.23024482575007732, "plastic": 1.4449025831256552, "steps": 256, "w2": 4.561469521111647}, {"H": 8.0, "balance": 2.6020852139652106e-17, "d2": 1.0400865397742527, "excess": 2.7755575615628914e-17, "margin": 0.04874999999999996, "max_d": 0.11562853205576995, "plastic": 0.0, "steps": 256, "w2": 4.561469521111647}, {"H": 16.0, "balance": 2.6020852139652106e-17, "d2": 0.2703000963449941, "excess": 2.6020852139652106e-17, "margin": 0.04874999999999996, "max_d": 0.05896239356174002, "plastic": 0.0, "steps": 256, "w2": 4.561469521111647}], "credit": 0.2361111111111111, "delta": 0.04874999999999996, "exits": [], "factor": 1, "factor_at_16": 639.9999999999994, "grid": [0.012500000000000011, 0.025000000000000022, 0.1, 0.5, 1.0, 2.0, 4.0, 8.0, 16.0], "iqc_inf": 0.0, "iqc_sup": "infinity", "k": 2, "ops": 144, "ordinary_work": -0.14712554238227607, "params": 8, "passive_positive_H": false, "rho": 0.95, "sg_sup": 0.025000000000000022}, {"amplitude": 0.24, "b": 0.10620108455242257, "certified": [{"H": 2.0, "balance": 4.163336342344337e-17, "d2": 8.752920783003345, "excess": 4.85722573273506e-17, "margin": 0.0014005121497551384, "max_d": 0.33250930474159957, "plastic": 0.8964145992783494, "steps": 256, "w2": 4.580626368936332}, {"H": 4.0, "balance": 3.122502256758253e-17, "d2": 2.3623998102709036, "excess": 3.469446951953614e-17, "margin": 0.05155102429951024, "max_d": 0.17341053918038019, "plastic": 0.0, "steps": 256, "w2": 4.580626368936332}, {"H": 8.0, "balance": 2.42861286636753e-17, "d2": 0.6336947915223498, "excess": 2.7755575615628914e-17, "margin": 0.15185204859902043, "max_d": 0.08962471157302083, "plastic": 0.0, "steps": 256, "w2": 4.580626368936332}, {"H": 16.0, "balance": 2.949029909160572e-17, "d2": 0.16428900532979115, "excess": 2.949029909160572e-17, "margin": 0.3524540971980408, "max_d": 0.04558091964940275, "plastic": 0.0, "steps": 256, "w2": 4.580626368936332}], "credit": 0.2361111111111111, "delta": -0.04874999999999996, "exits": [], "factor": 3, "factor_at_16": 639.9999999999994, "grid": [0.012500000000000011, 0.025000000000000022, 0.1, 0.5, 1.0, 2.0, 4.0, 8.0, 16.0], "iqc_inf": 1.9441476431756848, "iqc_sup": "infinity", "k": 2, "ops": 144, "ordinary_work": -0.121145019381455, "params": 8, "passive_positive_H": false, "rho": 0.95, "sg_sup": 0.025000000000000022}, {"amplitude": 0.24, "b": 0.06244997998398407, "certified": [{"H": 0.012500000000000011, "balance": 1.8318679906315083e-15, "d2": 425.12470499992406, "excess": 1.8318679906315083e-15, "margin": 0.04874999999999996, "max_d": 2.471705243256125, "plastic": 159.82975439573917, "steps": 256, "w2": 4.561469521111647}, {"H": 0.025000000000000022, "balance": 1.2212453270876722e-15, "d2": 421.9304632334734, "excess": 1.2212453270876722e-15, "margin": 0.04874999999999996, "max_d": 2.46338888632256, "plastic": 159.06297441937284, "steps": 256, "w2": 4.561469521111647}, {"H": 0.1, "balance": 1.609823385706477e-15, "d2": 403.024356025107, "excess": 1.609823385706477e-15, "margin": 0.04874999999999996, "max_d": 2.413034518395694, "plastic": 154.50903610149373, "steps": 256, "w2": 4.561469521111647}, {"H": 0.5, "balance": 1.4432899320127035e-15, "d2": 309.39524282186113, "excess": 1.4432899320127035e-15, "margin": 0.04874999999999996, "max_d": 2.1383989369027874, "plastic": 131.0062612511605, "steps": 256, "w2": 4.561469521111647}, {"H": 1.0, "balance": 8.881784197001252e-16, "d2": 209.26766982177833, "excess": 8.881784197001252e-16, "margin": 0.04874999999999996, "max_d": 1.7759534925338034, "plastic": 102.9295609787827, "steps": 256, "w2": 4.561469521111647}, {"H": 2.0, "balance": 3.3306690738754696e-16, "d2": 69.47476902932958, "excess": 3.3306690738754696e-16, "margin": 0.04874999999999996, "max_d": 1.0287378610361229, "plastic": 50.835826985056904, "steps": 256, "w2": 4.561469521111647}, {"H": 4.0, "balance": 4.163336342344337e-17, "d2": 5.09070064546514, "excess": 4.85722573273506e-17, "margin": 0.04874999999999996, "max_d": 0.2462974735448065, "plastic": 1.9049740365039538, "steps": 256, "w2": 4.561469521111647}, {"H": 8.0, "balance": 2.7755575615628914e-17, "d2": 1.098025083152971, "excess": 2.7755575615628914e-17, "margin": 0.04874999999999996, "max_d": 0.11604228048109132, "plastic": 0.09760800350673947, "steps": 256, "w2": 4.561469521111647}, {"H": 16.0, "balance": 2.6020852139652106e-17, "d2": 0.2703000963449942, "excess": 2.6020852139652106e-17, "margin": 0.04874999999999996, "max_d": 0.05896239356174009, "plastic": 0.0, "steps": 256, "w2": 4.561469521111647}], "credit": 0.2152777777777778, "delta": 0.04874999999999996, "exits": [], "factor": 1, "factor_at_16": 639.9999999999994, "grid": [0.012500000000000011, 0.025000000000000022, 0.1, 0.5, 1.0, 2.0, 4.0, 8.0, 16.0], "iqc_inf": 0.0, "iqc_sup": "infinity", "k": 4, "ops": 320, "ordinary_work": -0.14712554238227607, "params": 12, "passive_positive_H": false, "rho": 0.95, "sg_sup": 0.025000000000000022}, {"amplitude": 0.24, "b": 0.10620108455242257, "certified": [{"H": 4.0, "balance": 3.2959746043559335e-17, "d2": 2.425922879869722, "excess": 3.2959746043559335e-17, "margin": 0.042700933920141695, "max_d": 0.1744757627705778, "plastic": 0.088405954631867, "steps": 256, "w2": 4.580626368936332}, {"H": 8.0, "balance": 2.0816681711721685e-17, "d2": 0.6336947915223494, "excess": 2.0816681711721685e-17, "margin": 0.13415186784028335, "max_d": 0.0896247115730208, "plastic": 0.0, "steps": 256, "w2": 4.580626368936332}, {"H": 16.0, "balance": 2.0816681711721685e-17, "d2": 0.16428900532979113, "excess": 2.0816681711721685e-17, "margin": 0.31705373568056666, "max_d": 0.0455809196494028, "plastic": 0.0, "steps": 256, "w2": 4.580626368936332}], "credit": 0.2152777777777778, "delta": -0.04874999999999996, "exits": [], "factor": 3, "factor_at_16": 639.9999999999994, "grid": [0.012500000000000011, 0.025000000000000022, 0.1, 0.5, 1.0, 2.0, 4.0, 8.0, 16.0], "iqc_inf": 2.132290963483009, "iqc_sup": "infinity", "k": 4, "ops": 320, "ordinary_work": -0.121145019381455, "params": 12, "passive_positive_H": false, "rho": 0.95, "sg_sup": 0.025000000000000022}, {"amplitude": 0.24, "b": 0.02821347195933178, "certified": [{"H": 0.0025000000000000022, "balance": 3.064215547965432e-14, "d2": 5336.6988070420375, "excess": 3.064215547965432e-14, "margin": 0.009950000000000014, "max_d": 9.224257918483623, "plastic": 799.5346048082115, "steps": 256, "w2": 4.499658863014701}, {"H": 0.0050000000000000044, "balance": 2.1316282072803006e-14, "d2": 5332.506001680272, "excess": 2.1316282072803006e-14, "margin": 0.009950000000000014, "max_d": 9.221399944801902, "plastic": 799.1917540831452, "steps": 256, "w2": 4.499658863014701}, {"H": 0.1, "balance": 1.9095836023552692e-14, "d2": 5174.562036712173, "excess": 1.9095836023552692e-14, "margin": 0.009950000000000014, "max_d": 9.112706712861232, "plastic": 786.1618868872005, "steps": 256, "w2": 4.499658863014701}, {"H": 0.5, "balance": 2.042810365310288e-14, "d2": 4539.061559072631, "excess": 2.042810365310288e-14, "margin": 0.009950000000000014, "max_d": 8.653212029430183, "plastic": 731.2713520636556, "steps": 256, "w2": 4.499658863014701}, {"H": 1.0, "balance": 9.547918011776346e-15, "d2": 3812.1242094844197, "excess": 9.547918011776346e-15, "margin": 0.009950000000000014, "max_d": 8.074816695052593, "plastic": 662.8368287124517, "steps": 256, "w2": 4.499658863014701}, {"H": 2.0, "balance": 8.659739592076221e-15, "d2": 2580.4618004109307, "excess": 8.659739592076221e-15, "margin": 0.009950000000000014, "max_d": 6.899534101974191, "plastic": 526.8514994230984, "steps": 256, "w2": 4.499658863014701}, {"H": 4.0, "balance": 6.217248937900877e-15, "d2": 963.5488743536296, "excess": 6.217248937900877e-15, "margin": 0.009950000000000014, "max_d": 4.5496047470910534, "plastic": 288.03315571422854, "steps": 256, "w2": 4.499658863014701}, {"H": 8.0, "balance": 5.551115123125783e-17, "d2": 8.688420925416281, "excess": 1.1102230246251565e-16, "margin": 0.009950000000000014, "max_d": 0.3999264696200006, "plastic": 17.54101511483165, "steps": 256, "w2": 4.499658863014701}, {"H": 16.0, "balance": 1.5612511283791264e-17, "d2": 0.39689056356360297, "excess": 3.436920886779049e-17, "margin": 0.009950000000000014, "max_d": 0.0708648062089243, "plastic": 0.001757342396231709, "steps": 256, "w2": 4.499658863014701}], "credit": 0.2361111111111111, "delta": 0.009950000000000014, "exits": [], "factor": 1, "factor_at_16": 3199.9999999999973, "grid": [0.0025000000000000022, 0.0050000000000000044, 0.1, 0.5, 1.0, 2.0, 4.0, 8.0, 16.0], "iqc_inf": 0.0, "iqc_sup": "infinity", "k": 2, "ops": 144, "ordinary_work": -0.31761235141271027, "params": 8, "passive_positive_H": false, "rho": 0.99, "sg_sup": 0.0050000000000000044}, {"amplitude": 0.24, "b": 0.04870151923417554, "certified": [{"H": 4.0, "balance": 1.6653345369377348e-16, "d2": 25.788247145038007, "excess": 1.6653345369377348e-16, "margin": 0.03604587927672133, "max_d": 0.6673037309894032, "plastic": 29.769703108757746, "steps": 256, "w2": 4.5893470005860335}, {"H": 8.0, "balance": 3.122502256758253e-17, "d2": 1.3528694966176018, "excess": 3.344763702117781e-17, "margin": 0.08204175855344267, "max_d": 0.1291745939772522, "plastic": 0.10876246214986621, "steps": 256, "w2": 4.5893470005860335}, {"H": 16.0, "balance": 2.949029909160572e-17, "d2": 0.3370002205429154, "excess": 2.949029909160572e-17, "margin": 0.17403351710688536, "max_d": 0.06455077800699532, "plastic": 0.0, "steps": 256, "w2": 4.5893470005860335}], "credit": 0.2361111111111111, "delta": -0.009950000000000014, "exits": [{"H": 1.0, "balance": 1.2212453270876722e-15, "d2": 74.37640261657916, "excess": 1.2212453270876722e-15, "first_outside": 43, "margin": 0.0015489698191803215, "max_d": 2.6394580522125395, "plastic": 32.544457727315745, "steps": 43, "w2": 1.1717671822322264}, {"H": 2.0, "balance": 1.2607102861661446e-15, "d2": 127.75642017630369, "excess": 1.2607102861661446e-15, "first_outside": 69, "margin": 0.013047939638360657, "max_d": 2.8391960165669525, "plastic": 54.93236668633273, "steps": 69, "w2": 1.9280552260760195}], "factor": 3, "factor_at_16": 3199.9999999999973, "grid": [0.0025000000000000022, 0.0050000000000000044, 0.1, 0.5, 1.0, 2.0, 4.0, 8.0, 16.0], "iqc_inf": 0.8652949052360644, "iqc_sup": "infinity", "k": 2, "ops": 144, "ordinary_work": -0.2710049739787461, "params": 8, "passive_positive_H": false, "rho": 0.99, "sg_sup": 0.0050000000000000044}, {"amplitude": 0.24, "b": 0.02821347195933178, "certified": [{"H": 0.0025000000000000022, "balance": 2.398081733190338e-14, "d2": 5337.122208935548, "excess": 2.398081733190338e-14, "margin": 0.009950000000000014, "max_d": 9.22454879656786, "plastic": 720.7621014737427, "steps": 256, "w2": 4.499658863014701}, {"H": 0.0050000000000000044, "balance": 1.887379141862766e-14, "d2": 5333.3524471195715, "excess": 1.887379141862766e-14, "margin": 0.009950000000000014, "max_d": 9.221981716765745, "plastic": 720.4844933791076, "steps": 256, "w2": 4.499658863014701}, {"H": 0.1, "balance": 1.554312234475219e-14, "d2": 5191.217113454002, "excess": 1.554312234475219e-14, "margin": 0.009950000000000014, "max_d": 9.124353909477842, "plastic": 709.9340723551759, "steps": 256, "w2": 4.499658863014701}, {"H": 0.5, "balance": 1.532107773982716e-14, "d2": 4616.60100117984, "excess": 1.532107773982716e-14, "margin": 0.009950000000000014, "max_d": 8.711690529402269, "plastic": 665.4858799242999, "steps": 256, "w2": 4.499658863014701}, {"H": 1.0, "balance": 2.020605904817785e-14, "d2": 3952.766838831486, "excess": 2.020605904817785e-14, "margin": 0.009950000000000014, "max_d": 8.192550744135376, "plastic": 610.0319105876815, "steps": 256, "w2": 4.499658863014701}, {"H": 2.0, "balance": 6.430836765880521e-15, "d2": 2805.112048105396, "excess": 6.430836765880521e-15, "margin": 0.009950000000000014, "max_d": 7.139892937848336, "plastic": 499.64272237746087, "steps": 256, "w2": 4.499658863014701}, {"H": 4.0, "balance": 6.439293542825908e-15, "d2": 1208.6194599217622, "excess": 6.439293542825908e-15, "margin": 0.009950000000000014, "max_d": 5.025325413218765, "plastic": 298.4874959281505, "steps": 256, "w2": 4.499658863014701}, {"H": 8.0, "balance": 2.3592239273284576e-16, "d2": 39.32731789793211, "excess": 2.3592239273284576e-16, "margin": 0.009950000000000014, "max_d": 0.9740707266276742, "plastic": 41.37617036959364, "steps": 256, "w2": 4.499658863014701}, {"H": 16.0, "balance": 1.734723475976807e-17, "d2": 0.4448006555082518, "excess": 2.2985086056692694e-17, "margin": 0.009950000000000014, "max_d": 0.07606795407113194, "plastic": 0.1452652046286234, "steps": 256, "w2": 4.499658863014701}], "credit": 0.2152777777777778, "delta": 0.009950000000000014, "exits": [], "factor": 1, "factor_at_16": 3199.9999999999973, "grid": [0.0025000000000000022, 0.0050000000000000044, 0.1, 0.5, 1.0, 2.0, 4.0, 8.0, 16.0], "iqc_inf": 0.0, "iqc_sup": "infinity", "k": 4, "ops": 320, "ordinary_work": -0.31761235141271027, "params": 12, "passive_positive_H": false, "rho": 0.99, "sg_sup": 0.0050000000000000044}, {"amplitude": 0.24, "b": 0.04870151923417554, "certified": [{"H": 4.0, "balance": 2.7755575615628914e-16, "d2": 82.62756066653156, "excess": 2.7755575615628914e-16, "margin": 0.03198741934054004, "max_d": 1.3567651377501164, "plastic": 59.23865133360117, "steps": 256, "w2": 4.5893470005860335}, {"H": 8.0, "balance": 1.734723475976807e-17, "d2": 1.5308982736336858, "excess": 2.949029909160572e-17, "margin": 0.07392483868108009, "max_d": 0.1368483142223727, "plastic": 0.3488429455939959, "steps": 256, "w2": 4.5893470005860335}, {"H": 16.0, "balance": 1.3986208025063007e-17, "d2": 0.33817505469474, "excess": 1.3986208025063007e-17, "margin": 0.1577996773621602, "max_d": 0.06457587392403141, "plastic": 0.007834974259520176, "steps": 256, "w2": 4.5893470005860335}], "credit": 0.2152777777777778, "delta": -0.009950000000000014, "exits": [{"H": 1.0, "balance": 1.5543122344752192e-15, "d2": 79.1683282490782, "excess": 1.5543122344752192e-15, "first_outside": 43, "margin": 0.0005343548351349984, "max_d": 2.732180332013128, "plastic": 30.66294327368497, "steps": 43, "w2": 1.1717671822322264}, {"H": 2.0, "balance": 1.1657341758564144e-15, "d2": 94.34689368702293, "excess": 1.1657341758564144e-15, "first_outside": 57, "margin": 0.011018709670270011, "max_d": 2.787659659253598, "plastic": 38.46432468826836, "steps": 57, "w2": 1.5999701287441188}], "factor": 3, "factor_at_16": 3199.9999999999973, "grid": [0.0025000000000000022, 0.0050000000000000044, 0.1, 0.5, 1.0, 2.0, 4.0, 8.0, 16.0], "iqc_inf": 0.9490331218718127, "iqc_sup": "infinity", "k": 4, "ops": 320, "ordinary_work": -0.2710049739787461, "params": 12, "passive_positive_H": false, "rho": 0.99, "sg_sup": 0.0050000000000000044}], "C2": [{"balance": 3.552713678800501e-15, "bound": 0.0, "d2": 142.0, "eps": 0.0, "error": 1.4432899320127035e-15, "estimate": [0.10000000000000098, 0.19999999999999973, 0.3000000000000007, 0.3999999999999986], "excess": 3.552713678800501e-15, "h": 0.125, "margin": 0.13415186784028335, "max_d": 2.25, "plastic": 33.45, "seed": 11, "steps": 48, "w2": 649.0858151261176}, {"balance": 3.552713678800501e-15, "bound": 0.0, "d2": 142.0, "eps": 0.0, "error": 1.4432899320127035e-15, "estimate": [0.10000000000000098, 0.19999999999999973, 0.3000000000000007, 0.3999999999999986], "excess": 3.552713678800501e-15, "h": 0.125, "margin": 0.13415186784028335, "max_d": 2.25, "plastic": 33.45, "seed": 29, "steps": 48, "w2": 649.0858151261176}, {"balance": 3.552713678800501e-15, "bound": 0.0, "d2": 142.0, "eps": 0.0, "error": 1.4432899320127035e-15, "estimate": [0.10000000000000098, 0.19999999999999973, 0.3000000000000007, 0.3999999999999986], "excess": 3.552713678800501e-15, "h": 0.125, "margin": 0.13415186784028335, "max_d": 2.25, "plastic": 33.45, "seed": 47, "steps": 48, "w2": 649.0858151261176}, {"balance": 3.552713678800501e-15, "bound": 0.032, "d2": 142.0, "eps": 0.001, "error": 0.01647877136871917, "estimate": [0.1035488835260534, 0.18352122863128084, 0.30215103464897375, 0.40025856450698516], "excess": 3.552713678800501e-15, "h": 0.125, "margin": 0.13415186784028335, "max_d": 2.25, "plastic": 33.45, "seed": 11, "steps": 48, "w2": 649.0858151261176}, {"balance": 3.552713678800501e-15, "bound": 0.032, "d2": 142.0, "eps": 0.001, "error": 0.013251447635661495, "estimate": [0.0930995796737637, 0.2132514476356615, 0.31176968037352903, 0.39372518445055604], "excess": 3.552713678800501e-15, "h": 0.125, "margin": 0.13415186784028335, "max_d": 2.25, "plastic": 33.45, "seed": 29, "steps": 48, "w2": 649.0858151261176}, {"balance": 3.552713678800501e-15, "bound": 0.032, "d2": 142.0, "eps": 0.001, "error": 0.013162094773700866, "estimate": [0.11316209477370087, 0.20973408996915222, 0.30248965587223076, 0.4033272057057511], "excess": 3.552713678800501e-15, "h": 0.125, "margin": 0.13415186784028335, "max_d": 2.25, "plastic": 33.45, "seed": 47, "steps": 48, "w2": 649.0858151261176}, {"balance": 3.552713678800501e-15, "bound": 0.32, "d2": 142.0, "eps": 0.01, "error": 0.16478771368718165, "estimate": [0.13548883526052324, 0.035212286312818364, 0.32151034648973376, 0.4025856450698857], "excess": 3.552713678800501e-15, "h": 0.125, "margin": 0.13415186784028335, "max_d": 2.25, "plastic": 33.45, "seed": 11, "steps": 48, "w2": 649.0858151261176}, {"balance": 3.552713678800501e-15, "bound": 0.32, "d2": 142.0, "eps": 0.01, "error": 0.132514476356629, "estimate": [0.030995796737630865, 0.332514476356629, 0.4176968037352937, 0.33725184450556434], "excess": 3.552713678800501e-15, "h": 0.125, "margin": 0.13415186784028335, "max_d": 2.25, "plastic": 33.45, "seed": 29, "steps": 48, "w2": 649.0858151261176}, {"balance": 3.552713678800501e-15, "bound": 0.32, "d2": 142.0, "eps": 0.01, "error": 0.13162094773699548, "estimate": [0.23162094773699549, 0.29734089969153565, 0.3248965587223127, 0.43327205705753613], "excess": 3.552713678800501e-15, "h": 0.125, "margin": 0.13415186784028335, "max_d": 2.25, "plastic": 33.45, "seed": 47, "steps": 48, "w2": 649.0858151261176}], "C3": {"d31": 2147483648.0, "lhs": 0.25, "ratios": [0.08677685950413223, 0.009851975296539556, 0.0009985019975029966], "rhs": -0.25, "x32": 4294967297.0}, "external_holdout_used": false, "external_support_certified": false, "fixture": "synthetic_popov_resonator", "human_review_signed": false, "low_drive": [{"amplitude": 0.03, "b": 0.04870151923417554, "certified": [{"H": 1.0, "balance": 5.637851296924623e-18, "d2": 1.2119226835797166, "excess": 1.8133281334820062e-17, "margin": 0.0015489698191803215, "max_d": 0.12697914715093137, "plastic": 0.0061058480320547726, "steps": 256, "w2": 0.07170854688415677}, {"H": 2.0, "balance": 4.553649124439119e-18, "d2": 0.32077675191115723, "excess": 1.0584523708889737e-17, "margin": 0.013047939638360657, "max_d": 0.06428942378847428, "plastic": 0.0, "steps": 256, "w2": 0.07170854688415677}, {"H": 4.0, "balance": 3.469446951953614e-18, "d2": 0.08242644675374093, "excess": 3.469446951953614e-18, "margin": 0.03604587927672133, "max_d": 0.032303532421250586, "plastic": 0.0, "steps": 256, "w2": 0.07170854688415677}, {"H": 8.0, "balance": 3.2526065174565133e-18, "d2": 0.020898070889642135, "excess": 3.3068166260807885e-18, "margin": 0.08204175855344267, "max_d": 0.01609664427362312, "plastic": 0.0, "steps": 256, "w2": 0.07170854688415677}, {"H": 16.0, "balance": 2.7647155398380363e-18, "d2": 0.005265628445983052, "excess": 2.7647155398380363e-18, "margin": 0.17403351710688536, "max_d": 0.008068847250874398, "plastic": 0.0, "steps": 256, "w2": 0.07170854688415677}], "credit": 0.2361111111111111, "delta": -0.009950000000000014, "exits": [], "factor": 3, "factor_at_16": 3199.9999999999973, "grid": [0.0025000000000000022, 0.0050000000000000044, 0.1, 0.5, 1.0, 2.0, 4.0, 8.0, 16.0], "iqc_inf": 0.8652949052360644, "iqc_sup": "infinity", "k": 2, "ops": 144, "ordinary_work": -0.2710049739787461, "params": 8, "passive_positive_H": false, "rho": 0.99, "sg_sup": 0.0050000000000000044}, {"amplitude": 0.03, "b": 0.04870151923417554, "certified": [{"H": 1.0, "balance": 5.637851296924623e-18, "d2": 1.3252845010472545, "excess": 2.5153490401663703e-17, "margin": 0.0005343548351349984, "max_d": 0.1317414920244892, "plastic": 0.21707585614542077, "steps": 256, "w2": 0.07170854688415677}, {"H": 2.0, "balance": 2.168404344971009e-18, "d2": 0.3210910790190632, "excess": 8.239936510889834e-18, "margin": 0.011018709670270011, "max_d": 0.06432357440452026, "plastic": 0.0035373511604865956, "steps": 256, "w2": 0.07170854688415677}, {"H": 4.0, "balance": 1.2468324983583301e-18, "d2": 0.08242644675374095, "excess": 2.4801124695605914e-18, "margin": 0.03198741934054004, "max_d": 0.03230353242125057, "plastic": 0.0, "steps": 256, "w2": 0.07170854688415677}, {"H": 8.0, "balance": 1.7618285302889447e-18, "d2": 0.020898070889642135, "excess": 1.7618285302889447e-18, "margin": 0.07392483868108009, "max_d": 0.01609664427362313, "plastic": 0.0, "steps": 256, "w2": 0.07170854688415677}, {"H": 16.0, "balance": 1.4094628242311558e-18, "d2": 0.00526562844598306, "excess": 1.4094628242311558e-18, "margin": 0.1577996773621602, "max_d": 0.008068847250874442, "plastic": 0.0, "steps": 256, "w2": 0.07170854688415677}], "credit": 0.2152777777777778, "delta": -0.009950000000000014, "exits": [], "factor": 3, "factor_at_16": 3199.9999999999973, "grid": [0.0025000000000000022, 0.0050000000000000044, 0.1, 0.5, 1.0, 2.0, 4.0, 8.0, 16.0], "iqc_inf": 0.9490331218718127, "iqc_sup": "infinity", "k": 4, "ops": 320, "ordinary_work": -0.2710049739787461, "params": 12, "passive_positive_H": false, "rho": 0.99, "sg_sup": 0.0050000000000000044}], "numpy": "2.3.5", "policy": "BLOCKED_POLICY \u00b7 BLOCKED_FOUNDATION_FIRST_GATES \u00b7 BLOCKED_NO_REGISTERED_HUMAN_REVIEWER \u00b7 external_support_certified=false \u00b7 external_holdout_used=false \u00b7 human_review_signed=false"}
```

</details>

## Límites y prioridades

1. La estabilidad regional requiere un control de amplitud independiente. Sería necesario probar invariancia para una clase de perturbaciones antes de garantizarla a priori. La memoria de una sola trayectoria no proporciona por sí misma una contracción incremental.
2. La simulación utiliza bancos colineales y un filtro elegido para el balance. La identificación M4 reutiliza la teoría de reversa en una prueba de lazo cerrado con actuación ideal. Quedan abiertos el diseño de excitadores sin conocimiento de la planta y la robustez al ruido dentro del lazo.
3. Corresponde revisar independientemente la prioridad bibliográfica y las constantes antes de cualquier transferencia a ensayos reales. [Antecedentes y delimitación](PRERREGISTRO_ETAPA_0.md). No se modifican BaseCore, papers, textos, predicciones, contratos, A01–A37/B01–B15, registros, matriz ni volumen. El resultado se limita a los módulos añadidos y a su instrumentación.

## Verificación de integración

Se usó una copia Git temporal con historia de la base y árbol idéntico al índice preparado antes de incorporar esta sección y el cierre del ledger. Las primeras ejecuciones detectaron tres problemas que se registran para hacer reproducible la secuencia de revisión.

- La primera copia aún no incluía el dossier enlazado en la guía de Lean. Se detuvo la cadena al salir 1 de `verify:release`. El diagnóstico de higiene señaló únicamente ese destino ausente. Al completar el dossier pasó la misma prueba.
- El lector de fase 2a contó inicialmente 641 nombres explícitos. El kernel atribuye al código fuente otros nueve, el constructor `Loop.mk` y las proyecciones `Loop.weights`, `Loop.level`, `Loop.diff`, `Loop.gain`, `Loop.energy`, `Loop.mem`, `Loop.step` y `Loop.plant`. La extracción independiente lee ahora los campos de la estructura y exige la lista exacta con controles por omisión y duplicación. Se mantienen las 650 entradas.
- P0AB esperaba aún el esquema anterior. Se corrigió la igualdad a v13. Se repitió la secuencia completa desde la raíz sin omitir controles.

### Auditoría de Lean 4.31.0

Se ejecutó en serie desde el marco interior con un directorio de recibos nuevo y las dependencias fijadas. Código 0, sin reanudación ni aciertos de caché para los módulos del proyecto.

```sh
python3 -B scripts/verify-lean.py --packages-dir "$CACHE" --receipt-dir "$RECEIPTS" --kernel-only
```

| Biblioteca o módulo | Archivos | Declaraciones públicas | Símbolos |
|---|---:|---:|---:|
| QICNLean | 113 | 3096 | 4466 |
| QICNLeanV2 | 23 | 661 | 819 |
| Total | 136 | 3757 | 5285 |
| ↳ PlasticDissipationIQC | 1 | 22 | 25 |
| ↳ NonPassiveClosedLoopIQC | 1 | 27 | 32 |

La variación consiste en 25 teoremas, 14 definiciones, una estructura y sus nueve nombres derivados. Ambos módulos se recompilaron individualmente con los objetos recién auditados, `lean -j 1 -DwarningAsError=true` y las opciones del proyecto. Código 0 y cero bytes de salida en cada caso. `lean -j 1 -DwarningAsError=true AuditQICNLeanV2.lean` resolvió los 650 nombres. Los 94 imports directos mantienen la huella `275abda62fb9403544bacfdd4d99011bcf3b6b722c45cd73082b6016a0cf47a2`. Se verificaron los 136 recibos, sus dependencias y los cambios ±1 en los recuentos. No se exige ausencia de avisos de estilo en los módulos históricos.

SHA-256 del resumen local `36c3404ea465a1d1bb0e9914ca5548a6c32a0167dc0df5ea4afa438f95b2aba2`. Siguen los campos globales y las dos filas nuevas. La memoria y las duraciones dependen de la máquina.

```json
{
  "external_holdout_used": false,
  "external_support_certified": false,
  "extra_axioms": 0,
  "historical_v2_declarations_audited": 650,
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
      "kernel_symbols_audited": 819,
      "modules": 22,
      "public_declarations": 661,
      "source_files": 23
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
    "kernel_symbols_audited": 25,
    "library": "QICNLeanV2",
    "module": "QICNLeanV2.PlasticDissipationIQC",
    "peak_rss_kb": 2825004,
    "public_declarations": 22,
    "receipt_sha256": "7a22350485fa240058fedb67a5f7f2778eab588d2b148f1cf62a29b6abd3f25e"
  },
  {
    "axioms": [
      "Classical.choice",
      "Quot.sound",
      "propext"
    ],
    "cache_hit": false,
    "kernel_symbols_audited": 32,
    "library": "QICNLeanV2",
    "module": "QICNLeanV2.NonPassiveClosedLoopIQC",
    "peak_rss_kb": 2829228,
    "public_declarations": 27,
    "receipt_sha256": "9f7dfd7d9bb368c4564489e0d9157c7d76f719b939f4be7ee883d91010dbfcba"
  }
]
```

### Conservación, higiene y controles

Se cotejaron las cuatro huellas previas con los blobs de la base y las nuevas con los archivos en disco. Permanecen intactos 113 archivos de QICNLean, los 20 módulos previos de QICNLeanV2, 77 archivos de paso4b, 42 TeX, los directorios protegidos y los inventarios. Git produjo CRLF en los cuatro archivos pineados en una copia Linux con core.autocrlf=true. Una segunda prueba introdujo finales mixtos en QICNObservationBudget y los dos índices en copia aislada. Ambos recibos de Veta 5 coincidieron. Los archivos nuevos rechazan mezcla de finales y mutación de contenido. No se ejecutó Windows nativo.

La comprobación de raíz mantiene las observaciones de reproducibilidad heredadas. Las salidas siguientes contienen la auditoría de reproducibilidad, los campos de conservación relevantes para v13, los cuatro rechazos de un byte y la matriz.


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

```json
{
  "verdict": "POSTMERGE_CONSERVATION_PASS",
  "schema": "qicn.phase1b.conservation-pins.v13",
  "policy_boundary": "BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false",
  "veta4_revision": "b4d0df6871848e02612a063b24177bf406e8699b",
  "authorized_veta5_upgrades": [
    {
      "path": "rigid-identity-framework/lean/README.md",
      "status": "EXACT_DISK_MATCH",
      "previous_disk_sha256": "219d9cce3520920cf433d4048470517308d09828dbbf1918bf84029740208c6c",
      "previous_git_sha256": "219d9cce3520920cf433d4048470517308d09828dbbf1918bf84029740208c6c",
      "approved_disk_sha256": "6057f748fd0d90c2063728d300de9d2aa047f64a025b418f587599a1a4f4e5a7",
      "approved_git_sha256": "6057f748fd0d90c2063728d300de9d2aa047f64a025b418f587599a1a4f4e5a7"
    },
    {
      "path": "rigid-identity-framework/scripts/verify-repo-hygiene.js",
      "status": "EXACT_DISK_MATCH",
      "previous_disk_sha256": "2ed69fe1949098b3115699dc85c318222c38c58342c9e230c6ecb3d61e7f469f",
      "previous_git_sha256": "2ed69fe1949098b3115699dc85c318222c38c58342c9e230c6ecb3d61e7f469f",
      "approved_disk_sha256": "6aa445c19e6414fc98fb657db204b8f59230c42fcfd21313e3e418d4f8e4cf33",
      "approved_git_sha256": "6aa445c19e6414fc98fb657db204b8f59230c42fcfd21313e3e418d4f8e4cf33"
    },
    {
      "path": "rigid-identity-framework/lean/QICNLeanV2.lean",
      "status": "EXACT_DISK_MATCH",
      "previous_disk_sha256": "2436a96fcd3d6a39a55e53617cb8f70ea49bdc1094bb054e7e8fa868ffd046d3",
      "previous_git_sha256": "2436a96fcd3d6a39a55e53617cb8f70ea49bdc1094bb054e7e8fa868ffd046d3",
      "approved_disk_sha256": "77fde801d9abe66d9221ecd0d7bd1cd855cd9934b92dce13715057cd709efb2d",
      "approved_git_sha256": "77fde801d9abe66d9221ecd0d7bd1cd855cd9934b92dce13715057cd709efb2d"
    },
    {
      "path": "rigid-identity-framework/lean/AuditQICNLeanV2.lean",
      "status": "EXACT_DISK_MATCH",
      "previous_disk_sha256": "07f938314a7e5282d5d461abdbba7b2ec9a37ad7c85f4e185d65ac67c25c521c",
      "previous_git_sha256": "07f938314a7e5282d5d461abdbba7b2ec9a37ad7c85f4e185d65ac67c25c521c",
      "approved_disk_sha256": "fae4d461e1d7ff9128d00d6a71b09ca20e4b8b857efd66b222b5d8bfef075849",
      "approved_git_sha256": "fae4d461e1d7ff9128d00d6a71b09ca20e4b8b857efd66b222b5d8bfef075849"
    }
  ],
  "veta1_revision": "0b493f4567dd195dc41ecbdab7c94173cf4fa8df",
  "veta2_veta3_revision": "026574caa479f7593b3b6743b3610d605bcf26c3",
  "ancestry": "VERIFIED_ANCESTORS",
  "tracked_immutable": 420,
  "authorized_upgrades": 15,
  "exact_disk_matches": 202,
  "lf_normalized_matches": 233,
  "untracked_monolithic_verified": 0,
  "untracked_monolithic_not_present": 12,
  "failures": [],
  "external_support_certified": false,
  "external_holdout_used": false,
  "human_review_signed": false
}
```

```json
[
  {
    "name": "veta5_byte_change_0",
    "exit": 1,
    "verdict": "POSTMERGE_CONSERVATION_FAIL",
    "reason": "CONTENT_MISMATCH"
  },
  {
    "name": "veta5_byte_change_1",
    "exit": 1,
    "verdict": "POSTMERGE_CONSERVATION_FAIL",
    "reason": "CONTENT_MISMATCH"
  },
  {
    "name": "veta5_byte_change_2",
    "exit": 1,
    "verdict": "POSTMERGE_CONSERVATION_FAIL",
    "reason": "CONTENT_MISMATCH"
  },
  {
    "name": "veta5_byte_change_3",
    "exit": 1,
    "verdict": "POSTMERGE_CONSERVATION_FAIL",
    "reason": "CONTENT_MISMATCH"
  }
]
```

```json
{
  "passed": true,
  "targets": 462,
  "counts": {
    "EXACT_MATCH": 250,
    "FINITE_OR_PARTIAL_KERNEL": 26,
    "PENDING_MATHLIB": 170,
    "EMPIRICAL_OR_PROTOCOL_BOUNDED": 16
  },
  "public_lean_declarations": 1612,
  "scope": "ID/hash/symbol bookkeeping; semantic fidelity requires mathematical review",
  "external_support_certified": false
}
```

Se obtuvieron 38 pruebas matemáticas correctas, 12 unidades de prosa sin errores y diez pruebas del Frente D. La revisión matemática independiente sigue pendiente. El verificador de Veta 5 recibió los JSON completos, reprodujo los cinco rechazos E2E y ambos F10 con stderr vacío. Se muestran la salida Python, el control del kernel y los veredictos de regresión y política.

```json
{"controls": {"kyp": "BLOCKED_VETA5_IQC_CERTIFICATE", "ops": "BLOCKED_VETA5_BUDGET", "params": "BLOCKED_VETA5_BUDGET", "shortage": "BLOCKED_VETA5_UNCOMPENSATED_SHORTAGE", "weight": "BLOCKED_VETA5_IQC_CERTIFICATE"}, "deterministic": true, "direct_runs": 2, "external_holdout_used": false, "external_support_certified": false, "f10": 2, "fixture": "synthetic_popov_resonator", "human_review_signed": false, "json_sha256": "ef55eb1e55f07ad9f6d1006deed80e43322693c2c51ddd3871a357dd2c21fedb", "policy": "BLOCKED_POLICY \u00b7 BLOCKED_FOUNDATION_FIRST_GATES \u00b7 BLOCKED_NO_REGISTERED_HUMAN_REVIEWER \u00b7 external_support_certified=false \u00b7 external_holdout_used=false \u00b7 human_review_signed=false", "rows": [8, 2, 9], "verdict": "VETA5_CONTROLS_PASS"}
```

```json
{"verdict":"VETA5_PASS","direct_mathlib":94,"files":136,"audited":650,"checked_kernel":true,"checked_experiment":false,"crlf":true,"rejected":37,"experiment":null,"boundary":"BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false","external_support_certified":false,"external_holdout_used":false,"human_review_signed":false}
```

```json
{"mode":"legacy_exact_tuple_regression","verdict":"LEGACY_EXACT_TUPLE_REGRESSION_PASS","v35_passed":"6/6","v35_verdict":"V35 all legacy verification: PASS; passed=6/6","source":"isolated_legacy_run","restored_line_endings":[],"v31_verdict":"BLOCKED_FOUNDATION_FIRST_GATES","input_manifest":"docs/fixtures/EXTERNAL_SESSION_ZERO_SYNTHETIC_FIXTURE_v27.json","manifest_sha256":"e00b315df688934186ca148dd043b0d9495957be586a7477457219028d832f6a","blocking_reasons":["BLOCKED_AFFINE_LEAKAGE","BLOCKED_MI_LEAKAGE_MILLER_MADOW","BLOCKED_STRAW_MAN_RIVAL","BLOCKED_TEMPORAL_DEPENDENCE_STRICT","BLOCKED_TYPE_CONFUSION","BLOCKED_CIRCULAR_CALIBRATION","BLOCKED_BRIDGE_HYPOTHESES_UNVERIFIED","BLOCKED_ESTIMATOR_UNVERIFIED","BLOCKED_STRAW_MAN_RIVAL_VARIANCE"],"failures":[],"external_support_certified":false,"external_holdout_used":false,"human_review_signed":false}
```

```json
{"mode":"strict_policy","verdict":"BLOCKED_POLICY","source":"isolated_legacy_run","v31_verdict":"BLOCKED_FOUNDATION_FIRST_GATES","governance_verdict":"BLOCKED_NO_REGISTERED_HUMAN_REVIEWER","v31_blocking_reasons":["BLOCKED_AFFINE_LEAKAGE","BLOCKED_MI_LEAKAGE_MILLER_MADOW","BLOCKED_STRAW_MAN_RIVAL","BLOCKED_TEMPORAL_DEPENDENCE_STRICT","BLOCKED_TYPE_CONFUSION","BLOCKED_CIRCULAR_CALIBRATION","BLOCKED_BRIDGE_HYPOTHESES_UNVERIFIED","BLOCKED_ESTIMATOR_UNVERIFIED","BLOCKED_STRAW_MAN_RIVAL_VARIANCE"],"policy_blocking_reasons":["BLOCKED_FOUNDATION_FIRST_GATES","BLOCKED_NO_REGISTERED_HUMAN_REVIEWER"],"external_support_certified":false,"external_holdout_used":false,"human_review_signed":false}
```

### Comandos y salidas

Los cuatro primeros comandos parten de la raíz y los demás del marco interior. Los perfiles de Node y Lean se ejecutan por separado. La variable QICN_LOTE_PYTHON apunta al entorno con dependencias históricas. Las dos últimas comprobaciones validan recibos locales con salidas reales. El estado remoto se informa en la entrega.

```text
0  node scripts/verify-canonical-integrity.cjs
0  node scripts/verify-claim-registry.cjs
0  node scripts/verify-canonical-release.cjs
0  node scripts/audit-public-release-reproducibility.cjs
0  npm run --silent verify:release  LEGACY_EXACT_TUPLE_REGRESSION_PASS
0  npm run --silent verify:conservation:postmerge  POSTMERGE_CONSERVATION_PASS
0  npm run --silent verify:hygiene
0  npm run --silent test:hygiene
0  npm run --silent verify:lean:coverage
0  npm run --silent verify:math
0  npm run --silent verify:prose
0  npm run --silent test:front-d
0  npm run --silent test:phase1a  PHASE_1A_SENSORS_PASS checks=77
0  npm run --silent test:phase1b  PHASE_1B_GATES_PASS checks=57
0  npm run --silent test:phase1c  PHASE_1C_LEAN_PASS checks=22
0  npm run --silent test:phase1d  PHASE_1D_CI_PASS checks=18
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
0  npm run --silent test:veta5  VETA5_PASS
0  python -B scripts/paso4b/test_veta5_iqc_research.py  VETA5_CONTROLS_PASS
2  python -S -B scripts/paso4b/test_veta5_iqc_research.py  BLOCKED_PYTHON_ENV
2  python -S -B scripts/paso4b/run_veta5_iqc_experiments.py  BLOCKED_PYTHON_ENV
2  python -B scripts/paso4b/run_veta5_iqc_experiments.py --negative weight  BLOCKED_VETA5_IQC_CERTIFICATE
2  python -B scripts/paso4b/run_veta5_iqc_experiments.py --negative kyp  BLOCKED_VETA5_IQC_CERTIFICATE
2  python -B scripts/paso4b/run_veta5_iqc_experiments.py --negative params  BLOCKED_VETA5_BUDGET
2  python -B scripts/paso4b/run_veta5_iqc_experiments.py --negative ops  BLOCKED_VETA5_BUDGET
2  python -B scripts/paso4b/run_veta5_iqc_experiments.py --negative shortage  BLOCKED_VETA5_UNCOMPENSATED_SHORTAGE
2  node scripts/verify-policy-and-regression.cjs --strict-policy  BLOCKED_POLICY
0  QICN_P234_SUMMARY="$RECEIPTS/summary.json" npm run --silent test:p2-p3-p4  P234_CONTROLS_PASS
0  QICN_VETAS_SUMMARY="$RECEIPTS/summary.json" npm run --silent test:veta2-veta3  VETA2_VETA3_PASS
0  QICN_VETA1_SUMMARY="$RECEIPTS/summary.json" npm run --silent test:veta1  VETA1_PASS
0  QICN_VETA4_SUMMARY="$RECEIPTS/summary.json" npm run --silent test:veta4  VETA4_PASS
0  QICN_VETA5_SUMMARY="$RECEIPTS/summary.json" npm run --silent test:veta5  VETA5_PASS
0  node scripts/ci-public-receipts.cjs node-canon "$LOCAL_CI"  PASS
0  node scripts/ci-public-receipts.cjs lean-formal "$LOCAL_CI"  PASS
```

BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false
