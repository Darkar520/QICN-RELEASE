# Prerregistro de Etapa 0 · Paso 5, ruta A

Fecha 2026-11-27. Base de trabajo `ad1e793e838e9a4e8c52a67c974b93772cc4672f`. Fuente retrospectiva `0b8bb37ab6c726d59c28f4ab64b0b9d7b590167d`. Estado prospectivo del Paso 5. `external_support_certified=false`.

## Alcance y objetivos

| Pilar | Objetivo | Evidencia exigida |
| --- | --- | --- |
| F1 | δ-ISS en conjunto invariante, mezcla en W₁ y pequeña ganancia incremental con memoria | Demostraciones modulares compilables, condiciones comprobables, contraejemplos y controles de frontera |
| F2 | Intervalos bilaterales de Maurer–Pontil y comparación unilateral solo cuando esté declarada en el diseño | Cobertura no asintótica, presupuesto familiar, penalización instrumental, aritmética y cobertura enumerada reproducibles |
| F3 | Biblioteca hermana QICNLeanV2 con cuatro módulos | Elaboración Lake en Lean 4.31.0, auditoría de cada definición y teorema público significativo, sin admisiones ni axiomas extra |
| F4 | Banco de análogos, diagnóstico archivado y contrato de intervención activa | Puerta portable, contraste físico condicionado a instrumento, asignación, poder, cegado y custodia |

### Hipótesis y estimandos

- δ-ISS se formula para $K$ invariante bajo todo control declarado y una métrica en $K$. Con contracción uniforme $q<1$ para control común y ganancia respecto de entrada $L$, iterar $d_{t+1}\le qd_t+L\|u_t-v_t\|$ produce una cota geométrica y un término de entrada en supremo. Para expresar clases estrictas se puede aumentar $q$ a un $\bar q\in(0,1)$ y $L$ a un $\bar L>0$. En ciclos periódicos se usa fase alineada o la aplicación de retorno transversal. Dos fases distintas bajo una rotación conservan su separación.
- La dinámica de leyes emplea W₁ sobre espacios métricos finitos, el coeficiente de Dobrushin respecto de la métrica declarada y núcleos de probabilidad. La estabilidad perturbada acota una distancia de leyes. El análogo de ciclo límite combina un retorno normal contractivo con ruido y una renovación de fase para certificar mezcla del estado completo. Se comprueba también el caso periódico con fase determinista.
- El estado de memoria `s` pertenece a un intervalo y su transición se implementa por proyección. La interconexión causal compara trayectorias con entradas, estado inicial y memoria explícitos. Se elige una cota inducida en ℓ∞ derivada de sumas de respuesta al impulso con una cola geométrica analítica. El coeficiente $L_\phi$ debe aplicar al operador de trayectoria. La aprobación exige margen estrictamente positivo y una hipótesis de decaimiento adicional cuando se solicite sincronización asintótica de memorias distintas.
- Las unidades de los contrastes prospectivos son fracciones NRMSE por bloque independiente. Ordenar bloques requiere información de adquisición y diseño. El valor objetivo es la media de la población declarada o la media media de la secuencia de variables independientes cuando se apliquen las hipótesis del teorema 11. Una cota determinista externa de error por brazo $\hat\varepsilon$ implica error de contraste a lo sumo $2\hat\varepsilon$. Se conserva el soporte previo de la variable observada y se intersecta con un soporte latente solo si ese soporte se certifica por separado.

## Comparación del diseño de referencia con las precisiones adoptadas

| Aspecto | Referencia | Implementación preregistrada y justificación |
| --- | --- | --- |
| Contracción y ciclos | δ-ISS en conjuntos invariantes con órbitas periódicas | Se declara δ-ISS transversal con fase fija. En un ciclo determinista de período mayor que uno, dos fases mantienen separación y por ello refutan una función KL sobre el estado completo. El contraste de fase detecta extrapolaciones inválidas. |
| Ganancia del stop | Proyección 1-Lipschitz y ganancia inducida del lazo | Con $p=y-s$ se obtiene $p_{t+1}=\operatorname{clamp}(p_t,y_{t+1}-r,y_{t+1}+r)$; monotonía y equivariancia por traslación dan $\|\Delta p\|_\infty\le\max(|\Delta p_0|,\|\Delta y\|_\infty)$ y por tanto ganancia $\le2$ del stop para memoria play común. Esta cota vale para toda trayectoria y toda longitud, y una ganancia deducida solo del clamp puntual carece de esa garantía. Un stop puede conservar un desplazamiento de memoria indefinidamente. Se certifican estabilidad incremental entrada-salida y unicidad por estado inicial. El decaimiento completo requiere reinicio sincronizante documentado o una desigualdad de contracción del estado aumentado. |
| Ganancia lineal | H∞ o cota BRL | Se usa una cota inducida exacta en ℓ∞, con normas compatibles en ambos puertos. Para $m$ tal que $\|A^m\|_\infty<1$, la suma finita de normas de $CA^jB$ más la cola geométrica certifica todos los retardos. Frente a un máximo en rejilla finita, esta cota domina en validez porque incluye frecuencias o retardos no muestreados. Frente a BRL exacta es otra norma con un certificado complementario, no una pretensión de margen mayor. |
| Varianza alta | Comparación segura con Hoeffding y Popoviciu | Se usa $V_n$ con denominador $n-1$, de modo que $V_n\le n(b-a)^2/(4(n-1))$. La varianza poblacional sí tiene cota $(b-a)^2/4$. Se conserva EB como intervalo primario. El umbral analítico donde su radio alcanza a Hoeffding y la enumeración binomial delimitan el régimen de alta varianza. Elegir el menor radio después de observar datos con el mismo gasto nominal carecería de prueba de cobertura conjunta. |
| Dependencia temporal | Detectar y bloquear AR(1) entre bloques | La inferencia confirmatoria exige un diseño de independencia auditable y una alarma reproducible de dependencia. Un vector AR(1) no degenerado y un vector i.i.d. gaussiano pueden tener densidades positivas en los mismos conjuntos, incluso tras una transformación monótona a soporte acotado. Ningún detector finito los separa perfectamente. El control especificado debe bloquearse; el silencio de una prueba no certifica independencia. |
| Evidencia física | Comparar 4A y preparar 4B | Los análogos matemáticos y la lectura archivada son ejecutables. Un certificado sobre el rival histórico requiere matrices, coeficientes del puerto y convención de normalización congelados. La falta de estos insumos se registra por separado. El contrato 4B se formula para un banco de ensayo civil independiente. |

Se mantiene Maurer–Pontil como método principal. Esta fase no incorpora apuestas martingala ni parada adaptativa. Referencias primarias: [Maurer y Pontil, teoremas 4 y 11](https://arxiv.org/pdf/0907.3740), [Rudolf y Schweizer, perturbación en Wasserstein](https://doi.org/10.3150/17-BEJ938), [Krejčí et al., cotas del stop](https://users.math.cas.cz/~krejci/clamp.pdf).

## Controles, decisiones y parada

| Control | Resultado esperado | Criterio |
| --- | --- | --- |
| Doble integrador abierto y estabilizado | Abierto rechazado, cerrado certificado | Raíz doble unitaria abierta y norma ponderada estricta cerrada, con respuesta acotada |
| Oscilador periódico con ruido transversal | W₁ contractivo bajo la renovación declarada | Cota positiva de fase con renovación, igualdad unitaria posible con rotación determinista |
| Ganancia de realimentación | Caso admisible aprobado, igualdad y sobre-ganancia bloqueadas antes del rollout | Comparación exacta $\gamma_G L_\phi<1$, caso negativo de memoria no sincronizada |
| Cobertura i.i.d. | Cobertura al menos $1-\alpha$ | Teorema de concentración y enumeración binomial en $p=1/2$, usando muestras constantes y de baja amplitud como casos complementarios |
| Reducción de bloques | Factor 4–8 en al menos un escenario predefinido de baja varianza | Relación entre tamaños para potencia de 0,8 con soporte $[-1,1]$, una asignación bilateral $\alpha=0,05/3$, y margen efectivo de 0,08 NRMSE. Alternativa simétrica con desviaciones $\pm0,005$. La reducción vale solo para el escenario. |
| Diseños prospectivos | Evaluar si 40–80 bloques bastan | Soportes de anchura 0,2 y 2 NRMSE, desviaciones $\pm0,005$ y $\pm0,02$, márgenes efectivos 0,04, 0,08 y 0,12, potencia 0,8 y 0,9. La calibración independiente debe justificar todo soporte estrecho. |
| Dependencia, presupuesto, soporte | Tres rechazos | Fixture AR(1) acotado y ensayo sin atestación, exceso de $\sum_k\alpha_k$, valor fuera de soporte. Ejecución de suma en aritmética decimal exacta. |
| Historial y evidencia | Diagnósticos reproducibles sin promoción | Bloques de 4A en orden y valores originales verificados por Git. Los insuficientes o inadmisibles conservan ese estado. |

Se detiene la liberación si falla un verificador canónico, cambia un hash protegido, aparecen admisiones o axiomas adicionales, se excede el presupuesto familiar o el certificado se fundamenta en hipótesis no verificadas. La aprobación de software y la revisión empírica externa conservan sus estados propios. Los veredictos de v1.0.0 son `INTERNAL_DIAGNOSTIC_PASS_SYNTHETIC_ONLY` (v26), `BLOCKED_MULTIPLE_GATES` (v27/v28/v30), `BLOCKED_FOUNDATION_FIRST_GATES` (v31), `cn3_erased_history=false`, H4 −0,45 y 16 objetivos `EMPIRICAL_OR_PROTOCOL_BOUNDED`.

## Rutas protegidas

El inventario previo contiene cada ruta y su SHA-256. Los conjuntos se solapan. Las diferencias de finales de línea respecto del recibo anterior se verifican contra el blob de Git y la copia preservada. La comparación posterior usa los bytes de esta apertura. [SHA256_PRE.json](SHA256_PRE.json)

| Conjunto | Evidencia |
| --- | --- |
| release, corpus, artifacts y cualquier paquete legacy rastreado | Grupos frozen y frozen_paths |
| 51 superficies TeX/PDF y todo TeX/PDF/Lean rastreado | Grupos active_tex_pdf y all_tracked_tex_pdf_lean |
| 75 fuentes Lean v1 y dos fijaciones de versión | Grupos lean_sources y lean_pins |
| Registro, históricos v25–v31, higiene y Frente D | Grupos registry, historical_scripts y front_d |
