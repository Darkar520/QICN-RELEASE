# Frente A1 · Prerregistro

Fecha local 2026-11-23. Revisión de partida `e3ee6bf`. Rama local `codex/frente-a1-nucleo-matematico`.

La solicitud «PROCEDE CON EL PLAN» inicia la Etapa 0 y el Frente A. La limpieza editorial del Frente C requiere una autorización propia. El Frente B queda condicionado al cierre y la revisión matemática del Frente A.

## Alcance y criterios de decisión

| Bloque | Objetivo formal | Control negativo o de frontera |
| --- | --- | --- |
| A1.1 | Caracterizar el conjunto de puntos fijos constantes mediante el cono normal y derivar una separación cuantitativa a partir de desplazamientos admisibles. | Forzamiento absorbido por una cara activa del conjunto, aun cuando su componente transversal sea no nula. |
| A1.2 | Construir un operador Hilbert–Schmidt inyectivo de rango denso con infinitos autovalores y analizar el proyector de bola en sus tres regímenes. | El operador de rango finito anula todo modo no constante. La derivada en la esfera debe exhibir direcciones opuestas con respuestas no lineales. |
| A1.3 | Probar contracción conjunta de coherencia, energía y fase, identificar el dominio de la consistencia de malla y realizar un sector con separación respecto de las constantes. | Un modo no resuelto por la malla y un subsistema con ganancia al menos unitaria. |
| A1.4 | Probar la obstrucción a productos por invariancia del diferencial y buscar un margen uniforme para la clase bi-Lipschitz declarada. | Una rotación con seno cero admite un producto exacto. El argumento debe cubrir las posibles geometrías locales de los factores o declarar el dominio que alcanza. |

Fuentes previstas en esta ola: secciones `01`, `02`, `06`, `11` de BaseCore, Paper V y controles exactos asociados. La conciliación final del registro, las matrices de cobertura y el monolito se ejecuta en A2, con preservación de los identificadores preexistentes. La rama de revisión conserva el estado de cada ola y los recibos de control.

Las áreas congeladas `release/`, `corpus/`, `artifacts/` y `canonical_core_legacy/` se inventarían por ruta y SHA-256 antes y después. Las compilaciones, reconstrucciones y puertas con escrituras se realizan bajo `E:/QICN-PRESERVACION/2026-11-23-frente-a1/`. No se autoriza publicación ni integración a `main` en este prerregistro.

Los controles exactos son deterministas y sintéticos. Para desigualdades en coordenadas adimensionales, el estimador es la expresión racional indicada en cada prueba y el criterio es el signo exacto de su residuo. No hay muestreo, error de redondeo ni intervalo estadístico en esos controles. La prueba matemática establece el resultado dentro de sus hipótesis. El control ejecutable reproduce instancias y detecta regresiones.

Se detiene la fase ante cualquier fallo de las puertas obligatorias del repositorio, mutación en las áreas congeladas, contradicción matemática sin resolución o prueba que dependa de la propia conclusión. Se registran los veredictos crudos, la situación de CN3 y `external_support_certified` desde los resultados efectivos. Los cambios justificados respecto del diseño inicial se registran antes de editar sus fuentes.

## Anexo previo a la edición matemática

### A1.1 · Proyección y margen

1. **Implementación.** En `01_foundation_from_core.tex` se probarán la caracterización variacional, la cota uniforme con residual normal y el criterio transversal. El testigo positivo será un cubo parcial con un desplazamiento admisible uniforme hacia un vértice.
2. **Motivo.** En una cara activa, una componente transversal por sí sola puede pertenecer al cono normal. En el cubo de $L^2$, una bola transversal plena de radio fijo admite picos que violan el rango.
3. **Mejora.** La prueba de la cota usará el residual del proyector para obtener $M\le \sup_u\|(K-I)z_0+\Gamma(u)\|/(1-\|K\|)$. Se distinguirá la distancia al corte admisible de la distancia al subespacio completo. La segunda tendrá separación uniforme por H4 y cerradura de $\mathcal N$.
4. **Verificación y frontera.** Control racional con empuje positivo de al menos $1/2$, y ablación con forzamiento transversal absorbido en el origen. La bola transversal será una condición suficiente con radio certificado, ejemplificada mediante un cilindro.

### A1.2 · Operador compacto

1. **Implementación.** En `02_model_and_spectral_extensions.tex` se usará una base trigonométrica escalar con coeficientes vectoriales de dimensión dos. Se distinguirán el espectro complejificado, la cota de contracción y los regímenes del proyector.
2. **Motivo.** El modo constante tiene multiplicidad real dos. El rango denso del operador permite resolver la no linealidad del límite en la esfera. Un subdiferencial de Clarke en Hilbert requeriría especificar qué construcción se está usando.
3. **Mejora.** Se dará la familia explícita $\Gamma(t)=tv-KP_{B_1}(tv)$ que realiza los tres regímenes, y se probará el carácter Hadamard del límite mediante incrementos convergentes.
4. **Verificación y frontera.** Pruebas de rango denso, espectro exacto y raíz de la no diferenciabilidad. Una ablación de rango finito anulará todos los modos de media cero. La prueba analítica sostendrá los resultados infinitos.

### A1.3 · Consistencia de malla conjunta

1. **Implementación.** En `11_discrete_bridge.tex` se usará la norma máximo ponderada de las tres normas $L^2$. Se probará consistencia uniforme en el espacio de malla y convergencia de equilibrios $O(1/N)$ sin exigir regularidad de esos equilibrios.
2. **Motivo.** Los términos de memoria local preservan modos que el promediador elimina. Una cota uniforme $O(1/N)$ sobre toda la caja $L^2$ falla.
3. **Mejora.** Se obtendrá además el error puntual para toda entrada $L^2$ y el orden $O(1/N)$ para perfiles Lipschitz. En el sector racional se ajustarán las ganancias de energía y fase para probar que los clamps están inactivos en toda la caja y que las tres coordenadas evolucionan.
4. **Verificación y frontera.** Se reproducirán las tres cotas de fila, los límites de la caja y la separación uniforme. Un perfil alternante en medias celdas refuta la consistencia uniforme global. Una memoria local igual a la identidad exhibe ausencia real de contracción. Una matriz de mayorantes con radio espectral grande por sí sola sólo decide el certificado.

### A1.4 · Obstrucción y margen de factorización

1. **Implementación.** En `06_structural_classes_and_dynamics.tex` se probará la obstrucción para una familia de Jacobianos con punto fijo común y un testigo en toda dimensión finita $d\ge2$. Paper V dará el margen explícito para cartas con primer orden controlado en el punto fijo, más el producto exacto mediante una espiral logarítmica.
2. **Motivo.** La conjugación $H(z)=z\exp(i\theta\log|z|/\log\rho)$ transforma la contracción radial en la rotación contractiva y es bi-Lipschitz. Por tanto, la cota universal bajo regularidad bi-Lipschitz sola es falsa en el sector propuesto.
3. **Mejora.** Para cualquier cambio de base invertible, el producto de los dos términos fuera de la diagonal de $S^{-1}JS$ es $-1-a^2$, donde $a$ es su primer término diagonal y $J$ el cuarto de vuelta. El déficit de bloque diagonal es al menos $\rho|\sin\theta|$ sin penalización por número de condición. El margen utilizará un módulo local de Taylor de la carta. Los mapas de cada factor podrán ser arbitrarios.
4. **Verificación y frontera.** Control racional del margen, producto diagonal exacto en el caso escalar y conjugación exacta sin diferencial en el origen para la clase bi-Lipschitz. Se suavizará el giro radial en discos decrecientes para verificar que incluso cartas suaves de distorsión uniformemente acotada pueden aproximar la factorización con error arbitrariamente pequeño si carecen de un módulo de Taylor común. Enlazar el antecedente del método de espiral con Kawan y Stender (2009), DOI `10.1112/jlms/jdp034`. La conclusión para $I_{\mathrm{int}}$ se restringe a la familia comparadora y al readout identificados.
