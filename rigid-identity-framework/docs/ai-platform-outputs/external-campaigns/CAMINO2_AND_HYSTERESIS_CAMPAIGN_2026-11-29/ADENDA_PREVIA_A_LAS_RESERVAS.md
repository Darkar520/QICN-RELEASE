# Adenda previa a la evaluación

## Optimización de las compuertas

El primer ajuste de S produjo `BLOCKED_WEAK_MEMORY_RIVAL`. Las tres GRU con sensor anterior alcanzaron NRMSE de validación 0,10377, 0,09925 y 0,08074 frente a 0,22214 de la mejor base. Sus gradientes finales fueron 0,949, 566,67 y 32823,21. La pérdida de ajuste por sí sola resultó insuficiente para calificar convergencia. Las reservas siguen cerradas.

Se incorpora refinamiento de mínimos cuadrados con región de confianza, jacobiano analítico y escala de columnas para cualquier variante GRU sin candidato convergido. Primero se ajusta sobre las trayectorias cortas de entrenamiento y después sobre el objetivo completo original. Se conservan las tres semillas y todos los parámetros libres. La selección exige el mismo descenso de gradiente, desplazamiento y calidad de predicción en los tres regímenes. La variante de sensor anterior requiere al menos un ajuste calificado por régimen para autorizar el contraste solicitado. Un ajuste previo exitoso puede reutilizarse tras reproducir sus predicciones y métricas. Este procedimiento satisface la regla de superación mediante escalado por sensibilidad, utiliza información exclusiva de entrenamiento y deja como riesgo residual el de mínimos locales y sensibilidades mal condicionadas.

## C · Particiones por registro

Se descargaron los archivos de los autores y se inspeccionaron sus README, nombres y cabeceras. El SHA-256 de EMPS.zip es `f0e575c2aba2cb1e236516eefb17674b7e1e4a28de6bfcdc5b5ad68193ef9f59`, el de SilverboxFiles.zip es `2398dda503ac4c30f46c7a1ba09d8a8864d001cc71bbeb59f207a054cc592d8c` y el de BoucWenFiles.zip es `de16610a9011d1c246690f35eeda0b977e5598d11abb03acfada5c2548433580`. Índices desde cero, fin excluido. Cada serie conserva su cadencia original.

| Banco | Entrada y salida | Ajuste y selección | Prueba sellada |
| --- | --- | --- | --- |
| EMPS físico | vir → qm | DATA_EMPS [0,17500) y [18000,24841) | DATA_EMPS_PULSES íntegro, una adquisición, cambio de excitación con pulsos. |
| Silverbox físico | V1 → V2 | SNLS80mV [40960,106496) y [110592,131072) | Período Schroeder especificado por el autor [10584,11608). Diagnóstico adicional de amplitud en SNLS80mV [0,40000), que comparte adquisición con entrenamiento. |
| Bouc-Wen, simulador de terceros | entrada y salida de los archivos homónimos | Primer 70 % del registro multisine para entrenamiento y último 25 % para selección | Sinesweep completo, una realización simulada. Las señales de este archivo son del simulador publicado por los autores. |

EMPS tiene identificación predictiva condicionada a una excitación medida en lazo cerrado. Silverbox es un circuito no lineal medido. No se atribuye al circuito una ley de histéresis por su nombre o por una puntuación. Para cada registro de prueba se autoriza un prefijo común de 32 muestras para inicializar todas las familias. Se usa NRMSE=RMS(error)/desviación de y de entrenamiento y VR=1−MSE/var(y de prueba), con el mismo sufijo de puntuación. Reportar resultados de hardware por banco, sin sumar ventanas. Un test de signos bilateral con una unidad tiene p=1. El cambio de excitación de fase Schroeder y el de amplitud en SNLS se declaran por separado.

Las familias SISO reciben un presupuesto común de 128 parámetros entrenables y 1024 operaciones escalares por paso. Contar normalización obtenida de train, estados de retardo, pesos activos y costo efectivo por separado. Las bases reportan sus dimensiones efectivas. QICN aprende una planta estable y banco de stops bidireccionales de radios positivos. GRU usa estado, entrada previa y su salida predicha. Leaky usa contracción certificada a entrada fija. NARX usa retardos de entradas y pronósticos. La elección entre semillas se hace solo en selección interna. El SHA de los pesos y la identidad de canales, índices, escalas y programas preceden al acceso de evaluación. Las condiciones generales de la Etapa 0 siguen vigentes.

## Calibración del canal observado en A

El piloto original cerró S con `BLOCKED_OUT_OF_FROZEN_SUPPORT` por la lectura del leaky en R rápida [−0,172404,1,195948] V y C2 por QICN [−0,066825,1,080898] V. La reserva de los tres regímenes sigue cerrada. Para cada familia se congela la proyección del pronóstico final al intervalo instrumental [0,1] V. Para cualquier observación y en ese intervalo, |proy(v)−y|≤|v−y|. Esto mejora el soporte demostrado y conserva o mejora la exactitud de cada rival. Añade dos comparaciones, cero parámetros y mantiene los estados recurrentes y los pesos previamente ajustados. El riesgo residual es la pérdida de información sobre excursiones de la lectura latente; se publicarán conteos y extremos originales. Las mediciones, los márgenes y el presupuesto alfa conservan sus valores. Se usa un piloto disjunto nuevo de 24 unidades con dominio de semilla específico para esta lectura.
