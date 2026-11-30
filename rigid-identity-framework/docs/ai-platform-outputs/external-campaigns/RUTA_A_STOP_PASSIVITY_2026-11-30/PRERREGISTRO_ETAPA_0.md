# Ruta A · Pasividad de bancos stop

Base `36e4f8dbc16185775d044d7dc11fbe3c0b78513f`. `external_support_certified=false` y `external_holdout_used=false`. Se contrasta si un puerto colocado de signo negativo permite fuerzas de orden constante cerca de un polo unitario y cómo cambia el pronóstico retrospectivo.

## Estratificación y conservación

La extensión `formal_lean4_proof` vive en `QICNLeanV2.StopPassivity` y su nota técnica. El inventario Camino 1C protege PDF y fuentes de BaseCore, el registro de teoremas y la cobertura. Alterar un TeX publicado exigiría sincronizar PDF, extractores, cobertura y manifiestos públicos. La fase conserva íntegra esa cadena. Tres archivos de instrumentación del inventario anterior cambian por instrucción explícita: agregador Lean, lista de auditoría y verificador v2. Se sellan sus huellas iniciales separadamente y se preservan los cuatro módulos matemáticos existentes. El resto de las rutas, los scripts y los expedientes cerrados se cotejan byte a byte.

## Definiciones y teoremas Lean

En `QICNLeanV2.StopPassivity`, `stopStep` reutiliza `LureSmallGain.clamp`. `storage`, `bankPort` y `bankEnergy` representan s²/2, Σαᵢmᵢ y Σαᵢmᵢ²/2. Se exigen radios rᵢ≥0, pesos αᵢ≥0 y |mᵢ|≤rᵢ. La suma de desigualdades por bloque da el resultado multipuerto.

| Declaraciones | Obligación |
| --- | --- |
| `clamp_variational`, `stop_motion`, `stop_storage`, `stop_incremental_storage` | Variacional de proyección, firmeza, disipación s'Δz ≥ V(s')−V(s)+(s'−s)²/2 y forma incremental. |
| `bank_storage`, `bank_incremental_storage` | Sumas absolutas e incrementales con pesos no negativos. |
| `oscillatorEnergy`, `midpoint_balance`, `passive_closed_step`, `passive_closed_incremental`, `passive_blocks` | Balance mecánico exacto, cancelación del puerto, energía conjunta incremental y suma multipuerto. |
| `portEquation`, `port_strong_monotonicity`, `port_unique`, `port_closed_form` | Ecuación escalar con raíz única y recuperación cerrada en una región de saturación. |
| `phaseBlindLower`, `quarter_turn_square`, `quarter_turn_impulse`, `gain_separation` | Oscilador abierto con A²=−ρ²I, subsecuencia impulsional par y cota geométrica que diverge contra α fija. |
| `negative_weight_counterexample`, `positive_feedback_counterexample`, `wiping_out_up`, `wiping_out_down`, `remanent_equilibrium` | Contraejemplos de signo y unicidad de equilibrio, borrado exacto del stop por excursión de dos radios. |

Con h=1, masa unitaria, k>0 y D≥0, el desplazamiento d=x'−x es (v+v')/2 y v'−v=f−k(x+x')/2−D d−q(m'). El balance de V=(v²+kx²)/2 es ΔV=(f−q(m'))d−D d². Cada memoria se actualiza como clip(m+d,−r,r). La fuerza de memoria resta trabajo de la planta. Así Δ(V+V_PI)≤f d−D d²−Σαᵢ(mᵢ'−mᵢ)²/2 para ganancias arbitrarias. Las diferencias de trayectorias satisfacen la versión incremental con parámetros iguales. La disipación no implica convergencia a un único estado remanente. Con k,D>0 la planta lineal abierta de punto medio es Schur y recibe una fuerza de memoria acotada por Σαᵢrᵢ. El certificado racional comprueba A, P positiva y P−AᵀPA=I, lo que junto con la fuerza acotada da BIBS. Con k=0 la energía no controla posición. EMPS queda como diagnóstico histórico separado de esta ejecución.

Con a=2+D+k/2, b=2v−kx+f, el puerto satisface a d+q(clip(m+d))=b. El signo de d es el de b−q(m). Para t=|d|, lᵢ=rᵢ−sign(d)mᵢ y R=|b−q(m)|, la ecuación es a t+Σαᵢmin(lᵢ,t)=R. Se evalúa su lado izquierdo en cada lᵢ y se toma el máximo quiebre factible, con cero como opción. Se resta la contribución constante de las coordenadas saturadas y se divide por la pendiente de las restantes más a. Los empates se consideran saturados. Se verifica con un oráculo separado por bisección. Para signo positivo se verifica aumento de energía en el interior. Un banco de fuerza acotada sobre una planta Schur conserva BIBS con signo positivo, lo que excluye divergencia global en ese caso particular. Borrado del stop exige la misma excursión impuesta y no garantiza olvido de estado conjunto a partir del prefijo de salida.

Para k=4 y D=4(1−ρ²)/(1+ρ²), la planta abierta satisface A²=−ρ²I y su coeficiente impulsional inicial fuerza→posición es Bₓ=(1+ρ²)/8. El subtotal par de magnitudes es Bₓ/(1−ρ²), cota inferior de ganancia inducida ℓ∞. Por tanto, 2αγ<1 exige α=O(1−ρ). La identidad pasiva admite α fija y la autoridad medida depende de la excitación y saturación.

## Arquitectura y evaluación

Tres bloques de punto medio, cada uno con ocho stops. Se entrenan dos coordenadas espectrales para k,D positivos vía Cayley, entrada, dos ganancias de observación del prefijo, ocho radios y ocho pesos por bloque. La lectura afín usa estados, memoria, entrada y sesgo. Total 95 parámetros. Se computan todas las operaciones escalares, comparaciones, selecciones de rama, divisiones y normalización. Techos 128 y 1.024, `taps_shared=0`. Ablación con H=0 y mismos pesos, y comparación con FF reajustado de 128 de Camino 1C. La diferencia de 33 parámetros se declara como consecuencia de la cuenta del paso proximal y tres puertos, sin añadir coordenadas inactivas. Se comprueban también adjuntos de comparadores históricos.

Datos, escala de entrenamiento, prefijo observado de 32 muestras, estados corregidos exclusivamente durante prefijo y pérdida en recorrido libre. Ventanas de Silverbox 16×512, Bouc-Wen 8×512 y sintético 8×512. Semillas 101, 271, 911, inicio Ridge, 250 pasos Adam con recorte y hasta 300 L-BFGS-B según el procedimiento de Camino 1C. Selección por MSE de validación completa con la misma regla de aptitud. Rivales y ablaciones históricos se leen de recibos autenticados de Camino 1C y se informa su carácter retrospectivo.

| Caso | Etiqueta | Datos y criterio |
| --- | --- | --- |
| Oscilador PI sintético | `synthetic_control_or_oscillator` | ρ∈{0,90,0,99,0,9985,0,9999}, k=4, radios (0,05,0,12,0,22), pesos (0,7,0,45,0,25). Fuerza suave de frecuencia múltiple y mesetas. Inicialización cero, tres semillas disjuntas según fase. H0 a ρ=0,9985 exige autoridad RMS de fuerza memoria/entrada ≥0,1, brazo causal restringido por 2αγ≤0,95 con autoridad <0,01 y discrepancia de trayectoria contra oráculo <10⁻⁹. Se publican saturaciones y residuos de energía. El ajuste aprendido se informa aparte. |
| Silverbox | `retrospective_external_benchmark_uncertified` | V1→V2, SNLS [40960,106496) ajuste, [110592,131072) selección, Schroeder [10584,11608) primario y SNLS [0,40000) diagnóstico de la misma adquisición. |
| Bouc-Wen | `third_party_simulator_uncertified` | Multisine primer 70 % ajuste y último 25 % selección y sinesweep completo prueba. |
| EMPS | `retrospective_external_benchmark_uncertified` | Diagnóstico histórico por falta de certificado de posición para integrador libre. Se conserva `BLOCKED_EMPS_IN_DISTRIBUTION` como veredicto histórico y VR >0,50 para futura extensión con pulsos. |

Identificadores y huellas de datos como en Camino 1C. NRMSE=RMSE/sd(y ajuste), VR=1−MSE/var(y de prueba), RMSE en unidad archivada. H1 exige NRMSE menor que CL y FF_matched en cada banco. `RIVAL_MATCHES_OR_EXCEEDS_QICN` si algún rival recurrente iguala o mejora. Pruebas retrospectivas de una adquisición con p bilateral=1 e intervalo sin cota. Silverbox se evalúa como circuito no lineal. Los bancos se conservan separados.

## Custodia y controles

Secuencia antes de prueba: congelar código y versiones, datos y splits, semillas, calibración, pesos, k,D,A,P racionales y recibos comparadores. Sello común y reproducción byte a byte en la revisión sellada. Una violación de conservación, procedencia, certificado, calibración o adjunto detiene la etapa afectada. La compuerta Lean completa se ejecuta antes de entrenar. Los controles autoritativos y sus cuatro guardas CLI se ejecutan dos veces en subprocesos aislados, con veredicto literal y código 2.

1. `passivity_sign` inyecta α<0 y lazo positivo en el certificado, prepare y score. `BLOCKED_PASSIVITY_CERTIFICATE`.
2. `kyp_or_energy` viola amortiguamiento o identidad de Lyapunov de planta. `BLOCKED_PASSIVITY_CERTIFICATE`.
3. `budget` excede 128 en fábrica y prepare. `BLOCKED_HYSTERESIS_BUDGET`.
4. `taps_symmetry` añade un retardo dentro de presupuesto. `BLOCKED_ASYMMETRIC_TAPS`.
5. `ops` excede 1.024 con transición real de subpasos en fábrica y prepare. `BLOCKED_HYSTERESIS_OPS_BUDGET`.
6. `adjoint` verifica todas las arquitecturas por diferencias centrales <2×10⁻⁹ y perturba una coordenada +10⁻⁴. `BLOCKED_ADJOINT`.
7. `sha256` cambia un bit en una copia del ZIP auténtico Silverbox. `BLOCKED_EXTERNAL_DATA_SHA256`.
8. `leak_future_y` exige hash de predicción idéntico al cambiar −y[32:]+999, NRMSE >100× y rechazo de splits solapados. `BLOCKED_HOLDOUT_LEAK_OR_TEACHER_FORCING`.
9. `label_separation` mezcla Bouc-Wen en hardware pasando por main. `BLOCKED_SIMULATOR_MIXED_WITH_HARDWARE` sin resumen mezclado.
10. `replay_tamper` altera semilla, certificado, fila y peso sellado, y realiza repetición positiva. `BLOCKED_HYSTERESIS_REPLAY`.

Guardas `BLOCKED_OUTPUT_REQUIRED`, `BLOCKED_OUTPUT_INSIDE_REPOSITORY`, `BLOCKED_OUTPUT_NOT_DIRECTORY` y `BLOCKED_PYTHON_ENV`. Se conservan los logs de cada caso, el código de salida y las huellas.
