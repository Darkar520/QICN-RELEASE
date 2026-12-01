# Almacenamiento y puerto colocado en tiempo discreto

Etiqueta `formal_lean4_proof` reservada a las declaraciones que pasen la auditoría del kernel. `external_support_certified=false` y `external_holdout_used=false`. Esta extensión se registra en `QICNLeanV2.StopPassivity`. Sus resultados conciernen a un modelo mecánico discreto y a sus puertos.

## Stop y banco ponderado

Sea $s^+=P_{[-r,r]}(s+d)$ con $r\ge0$. Para $v\in[-r,r]$ la proyección satisface $(s^+-s-d)(v-s^+)\ge0$. Al elegir $v=s$ para un estado admisible se obtiene $(s^+-s)d\ge(s^+-s)^2$. Al elegir $v=0$ y usar $V(s)=s^2/2$ resulta

$$
s^+d\;\ge\;V(s^+)-V(s)+V(s^+-s).
$$

Para dos trayectorias con radio común se aplica la desigualdad variacional a cada proyección tomando la otra proyección como punto de comparación. Si (e=s_1-s_2), (e^+=s_1^+-s_2^+), (\delta d=d_1-d_2), el resultado es

$$
e^+\delta d\;\ge\;V(e^+)-V(e)+V(e^+-e).
$$

Multiplicar por (\alpha_i\ge0) y sumar conserva ambas desigualdades para el puerto (q(m)=\sum_i\alpha_i m_i). Un peso negativo cambia la orientación de la desigualdad en un paso saturado con almacenamiento constante y trabajo positivo.

## Acoplamiento de punto medio

Con masa y paso unitarios, (d=x^+-x=(v+v^+)/2) y (v^+-v=f-k(x+x^+)/2-Dd-q(m^+)). El mismo desplazamiento aparece en la planta y la memoria. La polarización de la energía cuadrática (V_p=(v^2+kx^2)/2) da un balance exacto,

$$
\Delta V_p=(f-q(m^+))d-Dd^2.
$$

Con (k>0), (D\ge0) se obtiene (\Delta (V_p+V_{PI})\le fd-Dd^2-V_{PI}(m^+-m)). En entrada nula, la suma es no creciente para cualquier conjunto de pesos no negativos. La desigualdad incremental se obtiene restando las ecuaciones y usando (e=m_1-m_2) para las coordenadas de memoria. Los bloques independientes se componen por suma. El certificado racional de la implementación añade, por bloque, (P\succ0) y (P-A^\top PA=I) para (k,D>0). Puesto que (P\preceq\operatorname{tr}(P)I), (A) contrae en la norma (P) con factor cuadrático acotado por (1-1/\operatorname{tr}P). Una fuerza de memoria acotada y una entrada acotada producen un estado mecánico acotado por suma geométrica. La corrección de observación termina en el paso 31 y deja una condición inicial finita para este certificado.

Con realimentación positiva puede aumentar la energía en un solo paso aun con fuerzas de entrada nulas. Para un banco saturante con (k,D>0), el acotamiento de la fuerza de memoria y la estabilidad lineal abierta también descartan crecimiento ilimitado global. Con (k=0) la energía controla velocidad y memoria, y queda abierta la posición bajo fuerzas persistentes. La remanencia permite equilibrios no nulos para (k>0), por lo que la conclusión dinámica es disipación y BIBS con los supuestos indicados. Una excursión común de al menos (2r) borra el estado de un stop. No se deduce borrado de estado conjunto a partir de un prefijo finito de lecturas.

## Paso proximal y contraste con pequeña ganancia

La ecuación (a d+\sum_i\alpha_i P_{[-r_i,r_i]}(m_i+d)=b), (a=2+D+k/2>0), es continua, estrictamente creciente y divergente en ambos sentidos. Existe una única raíz. Cada región entre puntos de quiebre es afín. Al ordenar las holguras orientadas se obtiene la pendiente activa y la contribución ya saturada mediante sumas prefijas. La igualdad exacta de rama en Lean y la comparación numérica con bisección son evidencias distintas.

Con $k=4$ y $D=4(1-\rho^2)/(1+\rho^2)$, se obtiene $A^2=-\rho^2I$ y $B_x=(1+\rho^2)/8$. Los coeficientes impulsionales en posición de índices $2n$ y $2n+1$ son $(-\rho^2)^nB_x$. La serie de sus valores absolutos suma $\gamma=2B_x/(1-\rho^2)$. En cada horizonte finito, la desigualdad triangular acota la convolución por la suma parcial de esos valores, y una entrada unitaria con signos alineados con la respuesta impulsional invertida alcanza la cota en el último instante. El supremo sobre horizontes da la norma inducida. La condición $2\alpha\gamma<1$ implica $\alpha<4(1-\rho)$ para $\alpha\ge0$. El balance pasivo permite pesos fijos en toda la familia. La autoridad de fuerza en una adquisición concreta depende de excitación y saturación y se evalúa por separado.

## Alcance

La formulación usa una colocación específica y un paso implícito en el puerto interno. Generalizarla a otros acoplamientos exige una identidad de trabajo compatible o una condición KYP para el sistema discreto que se ejecute. Los trabajos de punto medio con energía cuadrática y los análisis variacionales del stop dan antecedentes sobre las piezas del argumento. [Hairer y Lubich, integración con disipación de energía](https://doi.org/10.1093/imanum/drt031) · [Análisis variacional del stop y play](https://dml.cz/handle/10338.dmlcz/134031)
