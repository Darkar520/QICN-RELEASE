# Paper II · Alcance de la rama positiva en prop:damage-char

BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false

Se detiene `paper2:proposition:prop-damage-char` en PENDING_MATHLIB.
En la revisión 256de5ad la hipótesis de la línea 655 define la rama positiva
por desplazamiento. La prueba de las líneas 809–811 apela al teorema de
pérdida, que exige además una cota inferior en la línea 785. La frase
“positive branch” de la línea 806 admite ambas lecturas. El contraejemplo
refuta la primera. La segunda es suficiente y concuerda con la prueba.

## Precisión editorial propuesta para la primera oración

> Under the positive-displacement and common-domain lower-bound hypotheses
> of Theorem~\ref{thm:fragmentation}, $\sup_\varepsilon D_\varepsilon(\Phi)>0$.

La condición mínima para obtener positividad es que alguna comparación tenga
imágenes distintas. La versión propuesta conserva las premisas del teorema
citado. La conclusión de la rama de desplazamiento cero queda intacta.

## Testigo y alcance

Cada etapa es el espacio discreto de pares naturales. La proyección de enlace
envía (b,k) a (b,min(n,k)). El espacio común es el límite inverso completo de
esta torre, con topología de subespacio del producto y una métrica compatible.
La lectura real de etapa es cero mientras k ≥ n y vale 2⁻ᵏ cuando k < n.
El incremento está acotado por 2⁻ⁿ en toda trayectoria. El límite existe por
completitud de los reales. Para cada n, las trayectorias de segunda coordenada
min(t,n) y t coinciden en el corte n pero sus límites son 2⁻ⁿ y cero.
Así se cumplen E0, E1 y E2.

La clase de coste finito contiene la identidad y el intercambio de las etiquetas
0 y 1 en todas las etapas. El intercambio mueve la trayectoria (0,t). Ninguna
lectura depende de la etiqueta, por lo que cada distancia de salida es cero.
Lean calcula el supremo iterado en reales no negativos extendidos. El resultado
vale para la métrica compatible elegida sin necesitar su valor numérico.

Python usa una métrica concreta con pesos 2⁻ⁿ y distancias discretas. El
desplazamiento máximo vale uno. Al sumar la etiqueta al límite, el daño máximo
pasa de cero a uno. Las 402 comparaciones racionales y los 65 cortes son
controles finitos. La prueba para toda etapa corresponde a Lean.

## Reproducción desde esta carpeta

Con Lean 4.31.0 y LEAN_PATH apuntando a los paquetes precompilados de la revisión base,
ejecutar en serie

```bash
lean -j 1 -DwarningAsError=true DamageCounterexample.lean
python3 -B damage_control.py
{
  cat DamageCounterexample.lean
  for t in step e0 e1 converges e2 identity_control finite_cost fixed_reading counterexample repaired with_lower_bound
  do
    echo "#print axioms DamageCounterexample.$t"
  done
} | lean -j 1 -DwarningAsError=true --stdin
```

Los tres comandos devolvieron 0. Compilación sin salida. Las once consultas
de axiomas devolvieron exclusivamente [propext, Classical.choice, Quot.sound].
El control imprimió `cuts=65 comparisons=402 displacement=1 damage=0 visible_damage=1`
y la frontera científica. Los archivos quedan aislados del paquete de producción.
No se atribuye al control ningún cierre de la matriz.
