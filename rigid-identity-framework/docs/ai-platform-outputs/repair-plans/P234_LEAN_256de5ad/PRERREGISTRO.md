# Prerregistro de Papers II, III y IV · 256de5ad · 2026-12-30

BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false

Alcance de prueba interna en Lean 4.31.0, en serie. Preservar fuentes, anclajes y V2.
Antes de promover, contrastar los cuantificadores con el texto íntegro. Las dependencias
de registro son mínimas. Explicitar en cada firma las hipótesis condicionales.
Orden previsto IV, II, III. Separar la construcción ternaria antes de usarla en E2,
minimalidad y simulación. Separar pérdida antes de daño y protección, y presupuesto
y espectro antes de aproximación robusta. Ninguna dependencia pendiente sirve de axioma.

Importaciones directas previstas de Mathlib dentro del conjunto de 94, por necesidad
de cada módulo, sin añadir entradas a CI.

- Analysis.SpecificLimits.Basic, Topology.Constructions, Topology.MetricSpace.Basic
- Topology.MetricSpace.HausdorffDistance, Topology.MetricSpace.Lipschitz, Topology.Algebra.InfiniteSum.Real
- Analysis.InnerProductSpace.PiL2, Tactic.Linarith, Tactic.NormNum, Tactic.Ring

IV reutiliza QICNPaper4Validation y QICNFiniteP4 con un único contrato para ambos brazos.
II usa el límite inverso en asignaciones y ramas, III usa la continuidad y el minimax de II.
Comparar diámetros extendidos con Metric.ediam. Mantener la frontera de interpretación.

|Control sintético|Predicción y criterio exacto|
|---|---|
|IV, retirar cada control o fallar un umbral congelado|Producto cero o escalado imposible|
|II, prefijos y colas opuestas, igualdad exacta en E1|Error minimax de media cola, E1 exacta fuerza factorización|
|II, permutar un bit invisible con coste uno|Desplazamiento positivo y daño cero incluso con E0–E2. Contrastar con lectura que ve el bit|
|II, transporte y experiencia|Invariancia de conjunto permite cambio puntual. Dos interpretaciones externas del mismo dato impiden identificar una sola|
|III, colisión y simulación|Error al menos media separación, cota de prefijo decreciente|
|III, ruido y ancla|En igualdad con cuatro radios se admite doble aceptación|
|Infraestructura|Rechazar mutaciones de un byte, imports nuevos y entorno Python incompleto|

Sin muestreo ni incertidumbre estadística. Comparar distancias en unidades del espacio
respectivo y costes en unidades de intervención. Primero comprobar la lectura literal
de prop-damage-char en un módulo aislado DamageCounterexample y un control Python.
Ante una premisa ausente o falsedad reproducida, detener la promoción y documentar
la corrección antes de continuar. Ante un import nuevo inevitable, detener sin cambiar CI.
Sólo tras cierre íntegro proceder a matriz, v9, auditoría completa y publicación.

Mapa de 6 parciales (P) y 61 pendientes (M). Líneas del SHA base.

## QICNPaper4BaseCoreBridge

|ID|Línea|Estado|Epistémico|Dependencias del registro|
|---|---|---|---|---|
|paper4:proposition:integrity-first-inference-l229|256|P|conditional|—|
|paper4:corollary:corollary-l273|311|P|conditional|—|

## QICNPaper2InverseSystem

|ID|Línea|Estado|Epistémico|Dependencias del registro|
|---|---|---|---|---|
|paper2:proposition:prop-protected-ternary-family|451|P|proved|—|
|paper2:theorem:thm-multiscale-e2-protection|440|P|proved|—|
|paper2:lemma:phenomenology-inherits-rigidity-l1022|1025|M|proved|—|
|paper2:proposition:prop-exact-e1-obstruction|374|M|proved|—|
|paper2:proposition:prop-transport-control|497|M|proved|—|
|paper2:theorem:thm-e1-necessary|289|M|proved|paper2:proposition:prop-unique-phi|
|paper2:theorem:thm-e2-necessary|299|M|proved|paper2:theorem:thm-ternary-regime-realization|
|paper2:theorem:thm-uniform-e2-obstruction|433|M|proved|—|

## QICNPaper2AssignmentAndContinuity

|ID|Línea|Estado|Epistémico|Dependencias del registro|
|---|---|---|---|---|
|paper2:theorem:thm-e0-necessary|279|M|proved|—|
|paper2:proposition:prop-complete-necessary|537|M|proved|—|
|paper2:proposition:prop-unique-phi|254|M|proved|paper2:axiom:ax-e1|
|paper2:proposition:prop-metric-compat|594|M|proved|—|
|paper2:proposition:prop-readout-continuity-control|485|M|proved|—|
|paper2:theorem:thm-forced-continuity|686|M|proved|paper2:proposition:prop-metric-compat, paper2:hypothesis:hyp-audited-comparison|
|paper2:theorem:thm-minimality|309|M|proved|paper2:theorem:thm-ternary-regime-realization|
|paper2:corollary:no-structural-continuity-guarantee-for-finite-mass-l620|676|M|proved|—|

## QICNPaper2BranchesAndDichotomy

|ID|Línea|Estado|Epistémico|Dependencias del registro|
|---|---|---|---|---|
|paper2:theorem:thm-fragmentation|664|M|proved|paper2:hypothesis:hyp-audited-comparison|
|paper2:proposition:prop-damage-char|805|M|proved|paper2:theorem:thm-loss, paper2:definition:def-damage|
|paper2:corollary:ccr-phenomenology-is-invariant-l653|699|M|proved|paper2:theorem:thm-forced-continuity|
|paper2:proposition:deformable-identity-admits-only-fragmentable-phenomenology-l704|750|M|proved|paper2:theorem:thm-fragmentation|
|paper2:proposition:null-identity-excludes-persistent-phenomenology-l696|742|M|proved|—|
|paper2:proposition:rigid-identity-forces-continuous-phenomenology-l712|758|M|proved|paper2:theorem:thm-forced-continuity|
|paper2:theorem:thm-dichotomy|709|M|proved|paper2:theorem:thm-forced-continuity, paper2:theorem:thm-fragmentation|
|paper2:corollary:cor-protection|893|M|conditional|paper2:theorem:thm-dichotomy, paper2:theorem:thm-loss|
|paper2:theorem:thm-asymmetry|908|M|conditional|paper2:theorem:thm-dichotomy, paper2:theorem:thm-loss, paper2:definition:def-protection|
|paper2:proposition:prop-no-experience-identification|138|M|proved|—|

## QICNPaper2MinimaxAndTernary

|ID|Línea|Estado|Epistémico|Dependencias del registro|
|---|---|---|---|---|
|paper2:theorem:thm-finite-cut-minimax|410|M|proved|—|
|paper2:proposition:prop-ternary-arbitrary-code|426|M|proved|—|
|paper2:theorem:thm-ternary-regime-realization|384|M|proved|—|
|paper2:theorem:thm-joint-transport-readout|460|M|proved|—|

## QICNPaper2LossAndStability

|ID|Línea|Estado|Epistémico|Dependencias del registro|
|---|---|---|---|---|
|paper2:theorem:thm-readout-loss-stability|827|M|conditional|—|
|paper2:theorem:thm-h3-necessary|527|M|proved|—|
|paper2:theorem:thm-loss|784|M|proved|paper2:theorem:thm-dichotomy, paper2:theorem:thm-fragmentation, paper2:hypothesis:hyp-audited-comparison|
|paper2:corollary:cor-loss-possibility|926|M|conditional|paper2:theorem:thm-loss|

## QICNPaper3C3AndObstructions

|ID|Línea|Estado|Epistémico|Dependencias del registro|
|---|---|---|---|---|
|paper3:lemma:well-posedness-of-c3-l264|352|M|proved|—|
|paper3:lemma:lem-bridge|430|M|proved|—|
|paper3:proposition:null-fiber-exclusion-on-detected-pairs-l615|794|M|proved|—|
|paper3:corollary:diameter-obstruction-l623|802|M|proved|—|
|paper3:proposition:quotient-obstruction-l635|814|M|proved|—|
|paper3:proposition:minimum-over-a-finite-witness-ledger-l648|827|M|proved|—|
|paper3:proposition:strict-margin-persistence-l664|843|M|proved|—|
|paper3:proposition:prop-noise-margin|712|M|proved|—|
|paper3:proposition:certificate-sufficiency-l497|672|M|proved|—|

## QICNPaper3ProfiniteAndSymbolic

|ID|Línea|Estado|Epistémico|Dependencias del registro|
|---|---|---|---|---|
|paper3:theorem:thm-bound|607|P|proved|paper3:theorem:thm-instability|
|paper3:proposition:conditional-profinite-bound-l448|623|M|conditional|paper3:theorem:thm-bound|
|paper3:proposition:conditional-symbolic-bound-l459|634|M|proved|paper3:theorem:thm-bound|
|paper3:proposition:proposition-l811|1025|M|proved|—|
|paper3:theorem:certified-profinite-witness-bound-l829|1043|M|proved|—|
|paper3:proposition:proposition-l882|1099|M|proved|—|
|paper3:theorem:certified-symbolic-witness-bound-l900|1117|M|proved|—|

## QICNPaper3ClosureAndMinimality

|ID|Línea|Estado|Epistémico|Dependencias del registro|
|---|---|---|---|---|
|paper3:lemma:lem-no-collapse|564|M|proved|paper3:theorem:thm-instability|
|paper3:corollary:cor-forced|538|M|proved|paper3:theorem:thm-instability|
|paper3:corollary:cor-intensity|592|M|proved|—|
|paper3:theorem:thm-minimal|574|M|proved|—|
|paper3:theorem:thm-closure|747|M|proved|paper3:corollary:cor-intensity, paper3:theorem:thm-bound, paper3:theorem:thm-instability, paper3:theorem:thm-minimal|
|paper3:theorem:thm-cont|280|M|conditional|—|
|paper3:corollary:cor-robust-approximation-null-separation|471|M|conditional|paper3:theorem:thm-channel-projection-detectability, paper3:theorem:thm-cont, paper3:theorem:thm-instability, paper3:theorem:thm-nonsim, paper3:theorem:thm-spectral|
|paper3:theorem:thm-instability|454|M|conditional|—|

## QICNPaper3SpectralAndBudget

|ID|Línea|Estado|Epistémico|Dependencias del registro|
|---|---|---|---|---|
|paper3:theorem:thm-nonsim|264|P|conditional|—|
|paper3:theorem:thm-spectral|272|M|conditional|—|
|paper3:theorem:thm-sim-cond|1172|M|conditional|—|

## QICNPaper3UniversalityAndRigidity

|ID|Línea|Estado|Epistémico|Dependencias del registro|
|---|---|---|---|---|
|paper3:theorem:rigidity-inheritance-l920|1137|M|proved|—|
|paper3:theorem:categorical-universality-l941|1150|M|proved|—|
|paper3:corollary:corollary-l980|1184|M|conditional|paper3:theorem:thm-sim-cond|
|paper3:theorem:closure-by-non-alternatives-l989|1203|M|conditional|—|
