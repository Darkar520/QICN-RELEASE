# Frente D · Preregistros prospectivos de predicciones

Versión metodológica 1.0.0. Estado: método especificado, pendiente de calibración y congelación para cada campaña, sin ejecución independiente. La ruta prospectiva figura en el mapa canónico. Las rutas anteriores conservan sus archivos, umbrales y recibos.

## Contrato común

**Diseño y custodia.** Antes de adquirir la reserva, congelar para el ID y la población nombrada: versión de planta, correspondencia matemática, métrica y unidades, intervención y asignación, plan de bloques, tamaño, calendario, ruido instrumental, conjunto de controles, comparadores y recursos, funciones de pérdida, umbrales y regla de exclusión y de análisis. Registrar hashes de ejecutable, insumos y plan. El evaluador recibe etiquetas opacas y congela puntuaciones antes del descegado custodiado. Registrar todos los bloques e incidencias. Separar linajes de adquisición, calibración y evaluación, incluidos donantes, sujetos, semillas y estados iniciales compartidos. Una persona o institución independiente verifica la procedencia externa y las premisas de identificación. Los ensayos internos conservan el rótulo `internal_dry_run_not_external_evidence` y `external_support_certified=false`.

**Unidades y estimación.** Un bloque es una preparación o conglomerado definido antes de la asignación. Puede contener las trayectorias emparejadas de todos los brazos, una malla o múltiples instantes dependientes. Los bloques poblacionales se muestrean independientemente de la población declarada o conforme a un diseño aleatorizado explícito. Para cada resumen elemental \(X_{ij}\in[a_j,b_j]\) congelado, agregar a nivel de bloque y estimar por \(\widehat\mu_j=n^{-1}\sum_i X_{ij}\). Un contraste emparejado se calcula antes de la media, con intervalo de rango que cubra el contraste. Para \(m\) resúmenes planificados simultáneos y bloques independientes, usar

\[
\widehat\mu_j\ \pm\ (b_j-a_j)\sqrt{\log(2m/\alpha)/(2n)}.
\]

La unión de desigualdades de Hoeffding acota el error conjunto por \(\alpha\). Contabilizar en \(m\) brazos, celdas, tiempos, tasas y rivales usados para decidir. El intervalo elemental se reproduce con `independentBlockInterval(values, { range: [a, b], alpha, multiplicity: m })`. Para una sola tasa binaria por bloque iid se permite inversión binomial exacta con asignación de \(\alpha\) congelada. La región se propaga mediante aritmética de intervalos a funciones de medias, y se ensancha por el error instrumental calibrado en sus unidades. Un denominador con cota inferior no positiva queda sin resolver. Estas cotas conservan dependencia arbitraria dentro del bloque. Una única serie temporal aporta un bloque. GLS bajo hipótesis estacionarias de Paper X puede ser un análisis auxiliar congelado. La dependencia entre bloques exige otro análisis identificado previamente. Para un panel finito exhaustivo, reportar sólo el resultado y las cotas de medición del panel. Un mínimo empírico sobre observaciones no identifica un ínfimo universal. Para enunciados uniformes, exigir enumeración exhaustiva del dominio finito o cota analítica y error de cobertura. [Estimación por bloques](../../scripts/lib/operational-measurements.js) · [Paper X](../../paper10_external_adjudication/main.tex)

**Regla de decisión y parada.** Para una ventaja \(A\) y un margen mínimo \(\eta>0\), el límite inferior simultáneo debe superar \(\eta\) para apoyo de la implementación. Un límite superior inferior a \(\eta\) contradice la ventaja mínima prevista. Bajo un invariante de aceptación universal, un contraejemplo admisible reproducible, incluido su error instrumental, basta. Para equivalencia, todo el intervalo debe quedar en la región prespecificada. En un control que deba quedar bajo un umbral, el límite superior debe caer por debajo. Intervalos que cruzan fronteras dan inconclusión. Si falla el contrato de insumos, hay fuga, falta identificación, hay daño no selectivo o un control necesario contradice el diseño, el expediente se inadmite o el método se debilita según el primer gate que falla. Una tasa de retención de bloques se reporta aparte. Fijar \(n\) al dimensionar la semiamplitud objetivo \(h>0\), por ejemplo \(n\geq\max_j (b_j-a_j)^2\log(2m/\alpha)/(2h_j^2)\), y parar en el horizonte registrado, por veto de integridad o por seguridad. Los abandonos y exclusiones siguen el plan congelado, sin reponer por resultado. Una lectura de los umbrales históricos sólo conserva el significado de sus ensayos.

En los contratos siguientes, \(C\) es la certificación operacional de Paper V. \(Q\) es el cociente de respuestas \(\mathcal Q_{\rm op}\) en el dominio declarado. \(H\) es el horizonte del experimento. \(I_{\rm id}\) denota la medición de la coordenada cuyo predicado formal es \(I_{\rm ri}\). Cada protocolo requiere un panel positivo, controles y una población especificada. El margen, la tolerancia, las conversiones de unidad y los umbrales instrumentales pendientes quedan ligados al archivo de congelación futuro.

## PRED-01

- **Definición operativa.** La correspondencia primitiva cubre soporte, transiciones, mapas de lectura, protocolo y sector comparador de Paper V. Se comprueba por artefactos de diseño, intervenciones reservadas y una auditoría de mapeo. Las seis decisiones y el cociente son salidas. Probar por separado el caso exacto y el aproximado con cota de radio calibrado. Para geometría aproximada exigir una cota independiente.
- **Causalidad.** La implementación asignada \(A\) fija los mapas físicos, que determinan historial y lectura \(Y\); la comparación usa la correspondencia preespecificada y el mismo input \(U\) en el par. La etiqueta verbal \(L\) se permuta sin modificar \(A\) ni los mapas; se excluye \(L\to Y\) en el evaluador ciego. Las diferencias de fabricación que cambien la correspondencia quedan fuera del contraste de equivalencia.
- **Unidad y dominio.** Par de realizaciones con preparación y programa de intervención comunes por bloque. Desajuste de certificación en \(\{0,1\}\), distancia de geometría del cociente en unidades de la métrica común. Población de pares con correspondencia auditada y al menos una realización de referencia con certificado positivo.
- **Estimador.** Indicador de desacuerdo de \(C\); máxima distorsión de distancias a través de un mapeo de celdas congelado, con celdas desconocidas reportadas por separado. Para exactitud finita enumerar dominios; para muestras estimar tasas de error y distorsión de panel por bloque.
- **Incertidumbre.** Cota de error de lectura y correspondencia; bandas simultáneas de tasa/distorsión al estimar una población. Un ancho muestral no sustituye la cota de distancia de operadores.
- **Decisión.** Equivalencia exige correspondencia, cobertura de celdas y cotas por debajo de tolerancias congeladas. La geometría tiene su propio resultado. El rival materialista queda evaluado sólo para las condiciones probadas.
- **Controles negativos.** Etiquetas de sustrato permutadas, identidad cercana no resoluble, mapa de cociente deliberadamente distorsionado.
- **Falsación.** Con correspondencia confirmada, un desacuerdo de certificado fuera de incertidumbre refuta su conservación en el par declarado. Un desajuste mayor que la cota geométrica refuta exclusivamente esa cota. Correspondencia insuficiente o celda ambigua debilitan el método.

## PRED-02

- **Definición operativa.** Cortar una arista registrada del mecanismo de integración \(I_{\rm int}\) en un sistema de referencia certificado. Verificar pérdida del predicado con el testigo de producto en el sector registrado, además del descenso del margen medido.
- **Causalidad.** Asignación ciega \(A\to\) intervención sobre el mecanismo \(\to I_{\rm int},Y\to C\). Un sham mantiene arista y carga. Auditar que las otras aristas, entradas, mediciones y presupuesto permanecen comparables. La pérdida de certificación se induce por el predicado observado y no por un indicador de brazo.
- **Unidad y dominio.** Preparación reiniciada con brazos referencia, corte, sham y corte fuera de objetivo. Márgenes en unidades de pérdida del sector y salida \(C\in\{0,1,\bot\}\). \(\bot\) indica criterio no evaluable en el protocolo.
- **Estimador.** Por bloque, margen antes/después, indicador de fallo confirmado y transición de certificado. Cuantificar \(Q\) aparte si su dominio se conserva, con su escala fijada.
- **Incertidumbre.** Propagar la envolvente de pérdidas y la de cada contraste emparejado. Si la holgura inicial o el estado final cruzan el umbral, clasificar como ambiguo.
- **Decisión.** Apoyo cuando la referencia certifica con holgura congelada, el corte causa fallo confirmado y se pierde la certificación, con controles específicos. El histórico `delta_amb=0.05` y `rho_rupture=0.5` permanecen vinculados al simulador v2.
- **Controles negativos.** Sham de ablación, corte fuera de objetivo, degradación global sólo por ruido.
- **Falsación.** Certificación que permanece positiva tras fallo selectivo verificado y fuera de la ambigüedad contradice la regla de ruptura aplicada. Una cota inferior igual a cero o daño global por sí solos no establecen fallo de integración.

## PRED-03

- **Definición operativa.** Comparar un sistema con certificado conjunto, uno de igual o mayor capacidad con integración ausente, y la misma familia de actividad y reporte sin acoplamiento efectivo. Complejidad grafal, recursos observables y riqueza del reporte se definen antes de evaluar.
- **Causalidad.** Diseño factorial \(A_{\rm actividad},A_{\rm acoplamiento}\to\) dinámica \(\to\) testigos \(\to C\); reporte controlado separado. Igualar capacidad e instrumentación por diseño antes de aplicar las intervenciones. Excluir ventajas de observabilidad o peor implementación del comparador como vías alternativas.
- **Unidad y dominio.** Familia emparejada de plantas y preparaciones con igual presupuesto máximo por bloque. Actividad en transiciones por unidad de tiempo, coste en la unidad declarada por plataforma, certificación binaria condicionada a admisibilidad.
- **Estimador.** Diferencia de tasas \(C\) certificado entre referencia y control, vector de diferencias de actividad/recursos y fallo de testigo. Registrar respuesta no evaluable como categoría separada.
- **Incertidumbre.** Bandas simultáneas sobre diferencias y ventana de equivalencia de capacidad, sin seleccionar sólo pares de resultados favorables.
- **Decisión.** Una ventaja al fallar el predicado necesario discrimina al rival que sólo usa complejidad si el control iguala o domina en capacidad y actividad según el criterio congelado.
- **Controles negativos.** Complejidad aislada, alta actividad con producto causal, reporte rico sin paquete de testigos. Cada control conserva la posibilidad de ejecutar la tarea.
- **Falsación.** Un control admisible con fallo necesario demostrado y certificado positivo contradice la regla de suficiencia aplicada. Una peor implementación o presupuesto desbalanceado debilitan la comparación.

## PRED-04a

- **Definición operativa.** Región de éxito del modelo nulo de Paper III, en una presentación calibrada y un sector de intervención fijo. Probar un punto interior cuya distancia al complemento se acota independientemente del observador de la reserva.
- **Causalidad.** Asignar perturbación \(U\) dentro de una bola centrada en la preparación \(X\), con dirección y orden aleatorios o enumerados. \(U\to X'\to\) trayectoria de régimen y lectura. Descartar deriva del decodificador o cambios de elegibilidad provocados por \(U\).
- **Unidad y dominio.** Reinicio con la malla congelada de perturbaciones por bloque. Radio en unidades de la métrica de presentación y desviación de respuesta en la escala de régimen.
- **Estimador.** Máximo desvío y cuenta de cruces a fallo por bloque, frente a referencia y cota de distancia al complemento. El margen formal controla los puntos no muestreados sólo cuando se certifica.
- **Incertidumbre.** Envolvente de medición y de cobertura del panel. Si se estima frecuencia, intervalo binomial del indicador «algún cruce» por bloque iid.
- **Decisión.** La respuesta queda dentro de la tolerancia congelada en todo el panel y el radio de cada perturbación queda estrictamente bajo la distancia inferior certificada al complemento.
- **Controles negativos.** Punto cercano al borde, microperturbación aleatoria con misma energía, falso cruce inducido sólo en el instrumento.
- **Falsación.** Cruce dentro de la bola interior confirmada o desvío que excede la tolerancia bajo las premisas registradas. Sin radio certificado sólo se prueba estabilidad local del panel.

## PRED-04b

- **Definición operativa.** Región de fallo del modelo nulo, con una cota positiva independiente de la distancia a éxito. Se prueba permanencia fuera del éxito para el alcance declarado, sin convertirla en una afirmación global de estabilidad de un atractor.
- **Causalidad.** \(U\to X'\to\) trayectoria de régimen \(\to Y\). Mantener restauración, instrumento y etiqueta de preparación separados de \(U\). Verificar exclusión de input oculto que lleve al éxito.
- **Unidad y dominio.** Reinicio auditado con panel pareado desde una preparación en fallo. Distancia al éxito en unidades de presentación y margen de respuesta en la métrica común.
- **Estimador.** Mínima distancia a respuesta de éxito y cuenta de entradas en éxito dentro de \(H\) en el panel.
- **Incertidumbre.** Acotar error de lectura, cobertura y perturbación. Para tasa de entrada usar el indicador por bloque, con independencia entre reinicios cuando hay inferencia de población.
- **Decisión.** Una distancia inferior a éxito estrictamente positiva durante el panel y perturbaciones menores que la distancia inferior al conjunto de éxito apoyan la persistencia local del fallo.
- **Controles negativos.** Preparación próxima al límite de fallo, microperturbaciones de dirección aleatoria, control de rescate fuera del radio prerregistrado.
- **Falsación.** Entrada confirmada en éxito bajo perturbación dentro de la bola certificada. Cambio debido a calibración o a otro horizonte implica debilitamiento de esa prueba.

## PRED-04c

- **Definición operativa.** Predicción adicional de banda ambigua en un intervalo de parámetro \([a,b]\) declarado. Éxito y fallo se definen por umbrales \(u_+>u_-\) de una respuesta continua calibrada, con la región intermedia etiquetada ambigua. La cota porcentual corresponde a la sección y escala congeladas.
- **Causalidad.** Intervenir en el parámetro \(U\) tras reiniciar la preparación. \(U\to Y\to\) clase de régimen; aleatorizar el orden y medir histéresis por pasadas inversas. Si \(U\) sólo covaría con un cambio de planta, la curva no identifica el efecto.
- **Unidad y dominio.** Bloque con malla completa, orden congelado o contrabalanceado. Ancho en unidades de \(U\), normalizado por \(b-a>0\). Respuesta media \(\mu(u)\) en unidades del observable.
- **Estimador.** Si existe cota verificable \(L\) de variación de \(\mu\), extender cada intervalo nodal a su celda por \(L\) multiplicado por el radio de celda. Sumar longitudes de celdas seguramente ambiguas para la cota inferior del ancho y de celdas no descartadas como ambiguas para la superior. Exigir evidencia de ambas regiones a lados declarados. Una malla sin control de interpolación identifica una fracción de puntos, distinta de un ancho continuo.
- **Incertidumbre.** Bandas simultáneas nodales, más error instrumental e interpolación. Sin \(L\) justificado, registrar sólo la fracción de puntos ambigua en la malla y mantener la afirmación continua abierta.
- **Decisión.** Apoyo a la hipótesis local de banda estrecha si su cota superior es estrictamente menor que \(0.10\) y ambas regiones requeridas se verifican. Una sección sin transición distinguible es inconclusa salvo exclusión en todo el intervalo por cota analítica.
- **Controles negativos.** Malla gruesa, pasada inversa/orden aleatorio y control de auditoría que desplaza ex post los extremos, que se inadmite. Comprobar un control con banda ancha anticipada.
- **Falsación.** Cota inferior \(\geq0.10\) o ausencia certificada de una de las regiones requeridas contradice la hipótesis de esa sección. El registro histórico v3 ensayó equivalencia entre sustratos. Ese recibo no aporta estimación de ancho.

## PRED-05

- **Definición operativa.** Fragmentación es un salto de régimen incompatible en trayectoria de coste finito con preservación de identidad según Papers II y V. Comparar régimen rígido con deformable manteniendo observable y unidades.
- **Causalidad.** Brazo de régimen asignado dentro de un emparejamiento estructural. \(A\to\) mapa de compatibilidad y respuesta; disturbio \(U\to X_t\) se asigna en ambos. El transporte de instrumentos se verifica ciego y por separado.
- **Unidad y dominio.** Par de trayectorias bajo el mismo calendario de inputs por bloque. \(H\) en pasos o tiempo calibrado. Resultado de fragmentación binario y primer cruce en unidades del horizonte.
- **Estimador.** Diferencia emparejada de incidencias deformable menos rígido; conservar un indicador separado de continuidad no evaluable y censura en \(H\).
- **Incertidumbre.** Ventana de error de coste, identidad y salto; combinar intervalos simultáneos para incidencia y controles. Los cruces compatibles o ambiguos no cuentan como fragmentación probada.
- **Decisión.** Límite inferior positivo por encima de la diferencia mínima congelada y exposición equivalente de ambos brazos. Analizar por separado estado final y cruce dentro del horizonte.
- **Controles negativos.** Deformable emparejado, ruido igualado sin choque incompatibilizante y decodificador ciego a la historia.
- **Falsación.** Fragmentación confirmada en un régimen cubierto por la premisa rígida bajo intervención admisible contradice su predicción local. Una cota superior de diferencia menor que el mínimo previsto rechaza el diferencial empírico del diseño.

## PRED-06

- **Definición operativa.** Integridad forense significa rechazo o cuarentena ante corrupción material de hash, estructura o política y aceptación del sham permitido según la canonicalización congelada. Vincular todas las decisiones al expediente real de revisión.
- **Causalidad.** Asignación \(A\to\) mutación de bytes/campos \(\to\) validación \(\to\) disposición. La ordenación y etiquetas no entran como predictores. El sham conserva la semántica validada; el protocolo distingue bytes firmados de notas externas permitidas.
- **Unidad y dominio.** Una versión independiente de expediente y sus mutantes en un bloque. Resultados binarios por control, cuenta de expedientes y métrica de gravedad de política fijada. El panel v1 de 120 casos conserva su propio universo.
- **Estimador.** Recuento de aceptación por clase de mutación y rechazo indebido por clase sham. Al evaluar una población, un indicador de mutante alguna vez promovido por bloque; casos de un mismo archivo no son bloques distintos.
- **Incertidumbre.** Enumeración exacta para suite determinista; intervalo binomial para tasa de expedientes en reserva independiente iid si corresponde. Una mezcla de pruebas de simulación no demuestra probabilidad cero de fuga.
- **Decisión.** Rechazar todos los corruptos de la suite y conservar los shams admitidos. Auditar también el uso del resultado en reglas posteriores y la igualdad de los bytes verificados y los analizados.
- **Controles negativos.** Hash válido, nota sham admisible, log malformado y manifiesto sustituido tras la verificación.
- **Falsación.** Una promoción reproducible de un artefacto con mutación prohibida refuta la regla del arnés. Rechazo del sham muestra que el gate o la versión de canonicalización no separa la alteración pretendida.

## PRED-07

- **Definición operativa.** Estabilidad dentro del radio calibrado de Paper V, definido por una distancia a los conjuntos de fallo del criterio en espacio de presentaciones. El contrato de geometría requiere transporte separado.
- **Causalidad.** Perturbación asignada \(U\to\) primitivas de la presentación \(\to\) testigos y \(C\). Verificar que no cambia catálogo de estados, de observaciones y de comparadores. Perturbar la planta o su instrumento según brazos separados.
- **Unidad y dominio.** Sistema de referencia con radio inferior positivo y perturbaciones en la misma métrica de operadores por bloque. Cotas de supremo en unidades calibradas y escape de certificado binario.
- **Estimador.** Distancia superior a la presentación de referencia usando una cota en todo el dominio. Estimar frecuencia de flips por bloque y, si procede, distorsión de cociente en familia de correspondencias congelada.
- **Incertidumbre.** Incluir error de cobertura del espacio y de instrumento. La cota superior de perturbación debe quedar por debajo de la cota inferior del radio. El límite de error de lectura se aplica por separado.
- **Decisión.** Clasificar sólo perturbaciones estrictamente dentro del radio con las premisas completas. Registrar estabilidad del certificado y de geometría como dos decisiones separadas.
- **Controles negativos.** Ruido subcrítico, control cercano al margen que puede quedar indeciso y orden aleatorio. Incluir cambio de catálogo no admisible para comprobar el gate.
- **Falsación.** Flip válido dentro del radio con catálogo preservado contradice la estabilidad aplicada. Una observación al borde o más allá no la refuta.

## PRED-08

- **Definición operativa.** Un \(Q\) bien definido se construye a partir de un dominio admisible no vacío y una relación de equivalencia certificada. Una afirmación de no trivialidad exige, además, dos respuestas separadas mediante testigo independiente y visible al decodificador.
- **Causalidad.** Preparación/control \(U\to\) dinámica \(\to\) respuestas \(\to Q\). El decodificador se fija antes de la reserva. La información auxiliar usada para adjudicar separación no entra en el decodificador. Comparar instrumentos y etiquetas permutadas sin alterar \(U\).
- **Unidad y dominio.** Panel de clases y pares preparados por bloque, con casos admisibles de referencia. Cardinalidad de clases en unidades de conteo, distancia en unidades de respuesta y fallo de equivalencia como indicador.
- **Estimador.** Verificar no vacuidad y reflexividad, simetría y transitividad en el dominio registrado por prueba o enumeración. Si se reclama no trivialidad, estimar la separación del par y comprobar preservación de ambas respuestas al decodificar y comprimir.
- **Incertidumbre.** La prueba de equivalencia es lógica o exhaustiva. La separación empírica requiere banda emparejada y error de instrumento. Clasificaciones incompletas se registran como tales.
- **Decisión.** \(Q\neq\varnothing\) y equivalencia bien definida para la afirmación base. Exigir una cota inferior positiva de separación y dos imágenes distinguibles sólo para la afirmación adicional.
- **Controles negativos.** Decodificador que inventa clases de etiquetas, caso nulo, partición trivial y fuga de la etiqueta de preparación.
- **Falsación.** Certificar con dominio vacío o relación no equivalente refuta la afirmación base en la instancia. Fracaso de un testigo de separación refuta su fuerza para la afirmación adicional. Una clase única no refuta no vacuidad.

## PRED-09

- **Definición operativa.** Violación de un límite de latencia, cómputo o admisibilidad congelado produce la invalidación o degradación prescrita de la afirmación correspondiente.
- **Causalidad.** Carga asignada \(U\to\) exposición en cómputo \(\to\) traza de presupuesto \(\to\) acción del gate, con sham de igual programa e instrumentación. La carga no puede cambiar la política de decisión ni introducir un reporte alternativo.
- **Unidad y dominio.** Ejecución emparejada por plataforma y carga, con temporizadores versionados. Latencia en ms, recursos en la unidad congelada, exceso y promoción como indicadores. El presupuesto declara la ventana y si aplica máximo, cuantil o media.
- **Estimador.** Estadístico de presupuesto fijado por ejecución, frecuencia de violaciones y tasa de promociones indebidas. Con un límite de máximo, una superación observada y calibrada es testigo en esa ejecución.
- **Incertidumbre.** Ajustar por precisión del reloj, cadencia y medición de recursos. Replicar entre bloques si se estima frecuencia poblacional. Cuantiles no inferidos tomando ticks dependientes como independientes.
- **Decisión.** Cada exceso confirmado activa la salida congelada que le corresponde y un control con margen dentro de presupuesto permanece elegible.
- **Controles negativos.** Dentro del presupuesto, sham de estrés, log incoherente, control cercano al límite.
- **Falsación.** Una decisión auditada que mantiene una afirmación fuerte tras vulneración inequívoca del presupuesto aplicable contradice la regla de invalidación. Si el reloj o registro es incoherente, el expediente se invalida.

## PRED-10

- **Definición operativa.** Legibilidad de Paper V es un testigo conjunto L1–L6 con observación, perturbación y compresión definidas. La ventaja predictiva adicional se refiere a la degradación diferencial por brazo. Una familia fallida de decodificadores no prueba ausencia fuera del conjunto registrado.
- **Causalidad.** Asignación factorial ruido \(A_n\), compresión \(A_c\), target/sham \(A_u\). Las dos primeras intervienen sobre la observación y \(A_u\) sobre la planta. Igualar calibración y capacidad de decodificador. Probar si el cambio de código contamina la asignación.
- **Unidad y dominio.** Paquete por preparación con ventanas, brazos y ruido común cuando se empareja. Separación en unidades de lectura, pérdidas en fracción, duración en pasos, compresión en bits, distorsión en unidades del cociente.
- **Estimador.** Vector \(L_1,\ldots,L_6\) por protocolo, usando separación inferior, robustez, duración, error de intervención, falsos positivos sham y distorsión. No usar promedio compensatorio de cláusulas. Para la comparación usar respuestas niveladas, con Ileg calibrado en una adquisición separada.
- **Incertidumbre.** Intervalos simultáneos de seis cláusulas y brazos, además de cota de ruido instrumental. Extremos uniformes necesitan adversarios finitos exhaustivos o cota matemática. Un estimador que reutiliza el mismo umbral de salida para definir pérdida y respuesta no identifica dependencia predictiva.
- **Decisión.** Verificar cada umbral para el testigo positivo, fallo específico del brazo predesignado y separación de la referencia genérica bajo igual observabilidad.
- **Controles negativos.** Sólo ruido, sólo compresión, decoder frágil, sham de intervención y decodificador alternativo fijo.
- **Falsación.** El certificado positivo con ausencia demostrada de todo testigo admisible contradice la cláusula. Estabilidad de la respuesta reservada fuera de la banda prevista contradice la hipótesis diferencial; el fallo de un decoder aislado debilita sólo esa implementación.

## PRED-11

- **Definición operativa.** Romper la integración mediante una intervención que realiza un producto sin comunicación según el sector de Paper V. Mantener capacidad computacional y actividad dentro de las bandas predefinidas. La medida primaria es que la certificación de la planta falle, no sólo que cambie una métrica de integración.
- **Causalidad.** \(A\to\) supresión de la arista entre factores \(\to\) factorización/observable \(\to C\). Igualar gasto con cálculo placebo fuera de los puertos y auditar que éste no reintroduce comunicación. Bloquear caminos por pérdida de sensores, actividad global o fuga de brazo.
- **Unidad y dominio.** Réplicas emparejadas intacta, corte, sham y restauración, con actividad normalizada en una escala congelada y coste en unidades de plataforma. Margen de predicción en la pérdida registrada.
- **Estimador.** Contraste de certificación, diferencia en actividad/recursos y verificación constructiva del testigo producto. Si se cuantifica brecha, usa rivales declarados con información y coste homologados.
- **Incertidumbre.** Intervalos simultáneos de actividad, coste y contraste más error de observación. La versión sintética v2 usa \(0.5\) para su caída de integración y \(0.02\) de tolerancia de complejidad; una realización física necesita calibración propia.
- **Decisión.** Verificar preservación de complejidad/actividad y pérdida identificada del predicado, luego exigir fallo del certificado tras el corte con sham adecuado. Restauración distingue lesión específica de daño irreversible.
- **Controles negativos.** Corte manteniendo actividad, corte manteniendo complejidad, colapso global, sham y restauración.
- **Falsación.** Certificación que sobrevive con producto verificado y invariantes no objetivo bajo control contradice la predicción operacional aplicada. Un descenso por colapso global es evidencia de un fallo diferente.

## PRED-EXT-01

- **Definición operativa.** Medir selectividad del canal de transición bajo una ablación física homologada, frente a sham y fuera de objetivo, con comparación predictiva sobre las mismas trayectorias. Fijar alfabeto, mapa de observación, longitud, normalización, comparación del coste y distancia TV.
- **Causalidad.** Asignación \(A\to\) canal destino \(\to X_{t+1}\to Y_{t+1}\), con aristas de condición inicial, input común y ruido de instrumento. Ciego el evaluador ante \(A\); el custodio conserva la clave. Controlar la rama fuera de objetivo con igual actividad y entropía. Modularidad y ausencia de interferencia entre bloques son premisas verificables por protocolo y negativas externas.
- **Unidad y dominio.** Preparación independiente con trazas emparejadas por brazo, todas en la misma unidad de tiempo o de transición. TV y beneficio de pérdida normalizada adimensionales, costes registrados en recursos homologados.
- **Estimador.** Histograma normalizado de pares \((Y_t,Y_{t+1})\) por bloque. TV entre leyes medias de pares de los brazos como \(\tfrac12\sum|p-q|\). Calcular selectividad \(T/\max(S,O)\) para las distancias tratada, sham y fuera de objetivo respecto de la referencia. Usar decisión equivalente \(T>\rho_0\max(S,O)\) con cota positiva para \(T\), y reportar el cociente sólo si su denominador queda separado de cero. Comparar pérdida predictiva penalizada pareada por bloque entre candidato y todos los rivales congelados, informados por igual.
- **Incertidumbre.** Bandas simultáneas de masas de transición por bloque, propagadas a TV y a la diferencia de selectividad. Separar incertidumbre de calibraje. Bajo dependencia AR(1) dentro de la trayectoria, la unidad inferencial sigue siendo el bloque según Paper X. No tratar una semilla reservada interna como adquisición independiente externa.
- **Decisión.** Límite inferior positivo del exceso de selectividad, efecto mínimo de transición, controles bajo sus propias cotas y límite inferior de ventaja penalizada por encima del margen congelado. Exigir réplica independiente, procedencia externa y revisión humana para una decisión externa. V3 preserva \(\rho_0=2\), penalización \(0.05\) y suelo de rival \(0.05\) en su celda sintética.
- **Controles negativos.** Sham, fuera de objetivo, memoria/entropía pareada, aleatorio con alfabeto igual y permutación de etiquetas por bloque sólo cuando corresponda al diseño ciego. Una réplica total de igual coste debe poder empatar y bloquear la ventaja.
- **Falsación.** Efecto selectivo con cota superior por debajo del mínimo previsto o un rival validado que empate/venza por un margen resuelto contradicen la ventaja declarada. Una ventaja no significativa permanece inconclusa. Fuga, manipulación de hashes o ruptura del cegamiento se inadmiten.
