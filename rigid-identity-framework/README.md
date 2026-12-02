# Rigid Identity Framework

> Repositorio del corpus teórico QICN y su infraestructura de validación.

## Status

```text
external_support_certified = false
FULL_COP_MEMBERSHIP: NOT_YET
```

## Layout

```text
rigid-identity-framework/
├── basecore/                              # Capa matemática base (source of truth)
│   ├── BASECORE.tex / .pdf
│   ├── core/sections/01_*..11_*           # Secciones modulares
│   ├── core/canonical_core_references.bib
│   └── core_meta/                         # Auditorías y verificaciones internas
├── canonical_core_legacy/                 # Canonical Core anterior (histórico)
├── paper1/                                # Papers formales (main.tex + main.pdf)
├── paper2/
├── paper3/
├── paper4/
├── paper5_operational_consciousness/
├── paper6_predictions_falsation/
├── paper7_operational_life_subjecthood/   # Paper 7–9: downstream, NO source-of-truth
├── paper8_first_person_subjectivity/
├── paper9_phenomenal_bridge_organization/
├── paper10_external_adjudication/
├── paper_bridge_operational_subjecthood/
├── monolithic/                            # Volumen monolítico ensamblado
│   ├── QICN_MONOLITHIC.tex / .pdf
│   ├── build/sections/                    # Chapters generados por el ensamblador
│   ├── preamble/                          # Preámbulo LaTeX congelado
│   └── compile.ps1
├── lean/                                  # Paquete autónomo Lean4 + Mathlib, toolchain fijado
├── registry/                              # Formal Corpus Registry (JSON/JSONL)
│   ├── schema.json                        # Contrato de esquema
│   ├── theorems.jsonl                     # Registro de teoremas
│   ├── macros.jsonl                       # Registro de macros
│   └── prediction-schema.json / prediction-canon-map.json
├── scripts/                               # Tooling Node.js (CommonJS, sin deps)
│   ├── *.js                               # Gates, audits, extractor, builds
│   ├── lib/                               # Módulos compartidos
│   └── legacy/                            # Gates supersedidos preservados
├── docs/                                  # Documentación no-LaTeX
│   ├── ai-platform-outputs/               # Análisis IA, recibos históricos, simulaciones
│   │   ├── analysis/                      # Decisiones, red-teams, propuestas
│   │   ├── formal/lean/                   # Nota de transición histórica, sin fuentes activas
│   │   ├── reports/                       # Reportes machine-generated
│   │   └── sims/                          # Simulaciones (JS/Python)
│   ├── fixtures/, measurement_specs/, preregistrations/
│   ├── protocols/, reports/, templates/, theory/
│   └── CLAIM_STATUS_POLICY.md, GLOSSARY.md, etc.
├── release/                               # Bibliografía compartida (references.bib)
├── artifacts/                             # Outputs de ejecución de predicciones
├── INSTRUCCIONES.md                       # Gobernanza operativa (español)
├── ROADMAP.md                             # Roadmap activo (español)
├── VERSION.md                             # Versiones + mapping legacy
├── package.json                           # Surface de npm run (sin dependencias)
└── LICENSE
```

## Compilación y validación

Todos los comandos desde la raíz del subproyecto:

```powershell
npm run verify:release                # Perfil Node y regresión legacy aislada
npm run verify:science                # Perfiles disponibles y regresión en JSON
npm run verify:profile:node           # Validadores, sensores, conservación y gobernanza
npm run verify:profile:lean           # Elaboración y auditoría de axiomas
npm run test:phase1c                   # Recibos incrementales y clasificación de fallos
npm run test:phase1d                  # Contrato del CI y guardas de recibos sin red
npm run verify:legacy-regression      # v35 aislado y tupla exacta de v31
npm run verify:policy:strict          # Política cerrada con salida 2 ante bloqueo
npm run verify:conservation:postmerge # Inventario de Ruta A y ancestros
npm run extract:registry   # Extracción del registro formal
npm run build:monolithic   # Ensamblado del volumen monolítico
npm run compile:monolithic # Ensamblado + compilación PDF
```

`verify:release` funciona con Node 20 y conserva los informes históricos del checkout. En una copia de fuentes sin Git, `verify:conservation:postmerge -- --allow-detached-archive` comprueba los hashes y registra que la relación de ancestros queda fuera de esa comprobación.

`verify:science` sin `--strict-policy` devuelve código `0` si pasan sus verificaciones, incluso con `policy.verdict: "BLOCKED_POLICY"`. El perfil `--profiles=node` omite `legacy_regression`. Para la verificación de publicación completa, usa `verify:release`. La opción `--strict-policy --v31-report=<archivo>` evalúa el informe suministrado sin autenticar una ejecución de v35.

`verify:profile:lean` usa Lean 4.31.0 y verifica la revisión de Mathlib fijada en `lean/lake-manifest.json`. En ejecución nativa, resuelve `lean` y `lake` desde `PATH` o mediante `QICN_LEAN_EXE` y `QICN_LAKE_EXE`. En Windows se ejecuta mediante `qicn-lean.ps1`. El perfil usa WSL2 por defecto bajo el candado. Las dos variables de ejecutables seleccionan el modo nativo cuando se definen juntas. Si el agregador encuentra Lean en Windows fuera del candado, informa `NOT_RUN` con `LEAN_WRAPPER_REQUIRED`.

`verify-lean.py` comprueba las huellas SHA-256 de los archivos de la copia de trabajo y compila `QICNLean` y `QICNLeanV2` con Lake. `--kernel-only` elabora y audita los módulos en serie. `--libraries=QICNLeanV2` selecciona una biblioteca. En modo serial, `--profile-module <nombre>` vuelve a elaborar ese módulo con el perfilador de Lean. `--resume --receipt-dir <directorio-externo>` activa la elaboración serial incremental. Los recibos se invalidan al cambiar la fuente, las opciones, las dependencias o el objeto compilado. Cada ejecución sin `--resume` parte de una copia limpia. Si se omite el directorio de recibos, el auditor usa una carpeta temporal y la elimina al salir.

En el perfil npm se pasan `--lean-kernel-only`, `--lean-resume` y `--lean-receipt-dir=<directorio-externo>` después de `--`. `test:phase1c` usa un proyecto de dos módulos para comprobar en Lean la invalidación transitiva y el rechazo de una prueba inválida. También comprueba por separado la clasificación de abortos en subprocesos controlados.

El [CI público](../.github/workflows/qicn-ci.yml) ejecuta perfiles independientes de Node, Lean y Python. `test:phase1d` comprueba localmente el contrato del workflow, las guardas de Python y el rechazo de recibos insuficientes. El resumen del CI conserva `BLOCKED_POLICY`, `BLOCKED_FOUNDATION_FIRST_GATES` y `BLOCKED_NO_REGISTERED_HUMAN_REVIEWER`. Un resultado `PASS` acredita la ejecución del protocolo de software. Los campos `external_support_certified`, `external_holdout_used` y `human_review_signed` siguen en `false`.

`python scripts/verify-lean.py --prepare-packages-dir <directorio-externo>` prepara la caché de dependencias de Lean fuera del checkout para los imports transitivos de ambas bibliotecas. Si reutiliza la caché, verifica las revisiones fijadas y la presencia de los objetos requeridos. La auditoría limpia usa `--packages-dir <directorio-externo>` y un directorio de recibos separado. El CI audita con Lake por defecto y permite elaboración serial mediante la opción `lean_kernel_only`.

`python scripts/paso4b/verify_ruta_a_controls.py --profile public --output <directorio-externo>` ejecuta nueve controles y cuatro guardas. El recibo identifica `skipped_due_to_external_data: ["sha256"]`. El perfil `full` es el predeterminado y requiere `--data-dir <directorio-de-datos>` con el `Silverbox.zip` auténtico. Ejecuta diez controles y cuatro guardas, incluida la comparación de la huella del archivo de datos. Cada perfil emite un recibo identificado por nombre.

Para compilar un paper individual, compilar su `main.tex` in situ con
pdflatex+biber+pdflatex (los papers usan `../../release/references.bib` por ruta
relativa al tier raíz del repo git).

## Campaña empírica y preregistros

El Frente D reúne la [guía de campaña](docs/protocols/EXTERNAL_EMPIRICAL_CAMPAIGN_MINIMAL.md),
las [especificaciones de medición](docs/measurement_specs/RUNTIME_BINDING_GAP.md)
y los [14 contratos prospectivos](docs/preregistrations/FRONT_D_PROSPECTIVE_PROTOCOLS_v1.md).
La inferencia de Paper X usa una decisión por bloque independiente. La verificación
del puente certifica H1–H4 sobre un dominio finito declarado y exhaustivo. La
campaña de prueba usa datos sintéticos y mantiene `external_support_certified=false`.
[Ejecución y verificación](docs/ai-platform-outputs/repair-plans/FRENTE_D_FRONTERA_CIENTIFICA_2026-11-24/EJECUCION.md).

## Lean4

El paquete autónomo está en [lean/](lean/README.md), con toolchain Lean 4.31.0,
Mathlib fijado y una sola ubicación de fuentes. La guía distingue la compilación
nativa y la verificación serial del kernel usada en Windows. Los recibos por
checkpoint conservan su ruta histórica.

Desde este directorio:

```powershell
python scripts/verify-lean.py --kernel-only --packages-dir "<LEAN_PACKAGES_DIR>"
python scripts/verify-lean-coverage.py
```

La matriz conserva 419 enunciados iniciales, 436 tras Etapa 2, 442 en la fase
científica anterior, 444 tras la frontera de comunicación y 462 tras el
Frente A. Véanse las hipótesis,
brechas y límites en la guía del paquete y en la matriz enlazada allí.
Etapa 3A: 40 fuentes con agregado y 348 declaraciones públicas; la rama
`codex/desempate-hibrido` añade dos módulos verificados (`QICNHybridBoundary` y
`QICNIrreducibleObservation`) para 42 fuentes y 367 teoremas/lemas; la oleada
**Frente B — B0** (`codex/frente-b0-integracion-lean`) integra y elabora en
serie las 23 fuentes de `5fd9d01` para un total de 65 fuentes con agregado,
570 teoremas/lemas públicos y 1,059 declaraciones públicas auditadas; y la oleada
**Frente B — B1** (`codex/frente-b1-mecanizacion-frente-a`) mecaniza los 18
resultados P0 del Frente A en 7 módulos nuevos (72 fuentes, 799 teoremas/lemas y
1,770 declaraciones públicas); y la mini-oleada **Frente B — B1c**
(`codex/frente-b1c-cierre-exacto-p0`) cierra los 2 últimos objetivos P0 del
Frente A (`18/18` P0 en `EXACT_MATCH`) en 3 módulos nuevos para un total de
**75 fuentes con agregado, 925 teoremas/lemas públicos y 2,406 declaraciones
públicas auditadas** bajo `{Classical.choice, Quot.sound, propext}`. La
cobertura sobre 462 objetivos comprende **41 `EXACT_MATCH`**,
**62 `FINITE_OR_PARTIAL_KERNEL`**, **343 `PENDING_MATHLIB`** y
**16 `EMPIRICAL_OR_PROTOCOL_BOUNDED`**. La comprobación fresca y los límites se
registran en
[Etapa 3A](docs/ai-platform-outputs/repair-plans/ETAPA3_MECANIZACION_QICNLEAN_2026-11-15/EJECUCION.md),
[Desempate Híbrido](docs/ai-platform-outputs/repair-plans/DESEMPATE_HIBRIDO_2026-11-18/EJECUCION.md),
[Frente B — B0](docs/ai-platform-outputs/repair-plans/FRENTE_B_MECANIZACION_LEAN_2026-11-23/B0/EJECUCION.md),
[Frente B — B1](docs/ai-platform-outputs/repair-plans/FRENTE_B_MECANIZACION_LEAN_2026-11-23/B1/EJECUCION.md)
y [Frente B — B1c](docs/ai-platform-outputs/repair-plans/FRENTE_B_MECANIZACION_LEAN_2026-11-23/B1c/EJECUCION.md).

## Tier raíz (repositorio git)

El `.git` y los gates canónicos `.cjs` están en el directorio padre
(`QICN-FRAMEWORK/`), no aquí. Los papers referencian
`../../release/references.bib` (en ese tier). No mover sin re-pathing.

## Gobernanza

Leer `INSTRUCCIONES.md` antes de cualquier cambio. Reglas clave: no inflación de
claims, no destructivo, trazabilidad en
`docs/ai-platform-outputs/IMPLEMENTATION_TRACE_LEDGER.md`, AI-output bajo
`docs/ai-platform-outputs/`.


## Shared mathematical types

| Object | Domain and owner |
|---|---|
| State x_t and trajectory h | Controlled state domain X; physical time t |
| Cut S_n, p_n | Projective diagram; depth n (legacy bound t in tower formulas only) |
| Inverse-limit object I_inv | BaseCore projective part and Paper I |
| Projection set C_proj | Closed convex subset of a Hilbert space; BaseCore projection part |
| Support A | Declared invariant subset, with controls specified |
| Observable map C_obs | States or histories to the declared readout domain |
| Experiment model | Plant, controls, observations, laws and provenance |
| Energy component C_alpha | Histories mutually reachable by finite-cost admissible chains |
| Certificate Cert_op(S,tau;P) | Evidence relative to protocol P and finite windows; not global membership by itself |

Domains, codomains, units and quantifiers must be stated before transporting a result. Coincident notation does not identify objects. Historical macros and labels are retained; aliases never transfer convexity, causal assumptions or temporal guarantees.


## Mandatory theorem-to-prose propagation

Every mathematical change must identify its definition/theorem owner, altered hypotheses and conclusions, and affected mentions in abstracts, introductions, tables, predictions, conclusions, appendices and cross-paper contracts. Update sources, preserved-ID registries and compiled volumes together; justify every unaffected surface. Record A01–A37/B01–B15 dispositions in the existing roadmap and ledger, not a parallel claim registry.

Technical names describe demonstrated objects. Historical aliases remain traceable; interpretation is placed at the end of each paper with formal anchors, additional hypotheses, differential tests and evidence obligations. A finite certificate, an open conjecture and a proved global result remain distinct. Automated prose checks assist review and do not certify mathematical coherence.

El registro del Frente A contiene 952 entradas y 383 macros. Tras las oleadas
B1 y B1c del Frente B, sus 18 resultados P0 quedan cerrados al 100% en
`EXACT_MATCH` (`18/18` P0), elevando el paquete activo a **75 fuentes con
agregado, 925 teoremas/lemas públicos y 2,406 declaraciones públicas auditadas**
(`41` exactos, `62` parciales, `343` pendientes y `16` de protocolo sobre `462`
objetivos). B2 y B3 quedan fuera de esta oleada. `cn3_erased_history=false` es
el resultado histórico. `external_support_certified=false`.

## Alcance v1.x y trabajo abierto

v1.x reúne el marco contractivo con $q<1$, la proyección en Hilbert y las torres proyectivas. El FCR tiene **952 entradas**, **383 macros** y un monolito de **454 páginas**. B1c registra **75 fuentes Lean 4.31.0**, **925 teoremas y lemas** y **2.406 declaraciones públicas** auditadas. La matriz documenta **18/18 P0** del Frente A y **41/462** objetivos en `EXACT_MATCH`.

El Refuerzo D R1–R6 verificó la reserva sintética v3 de **2.048 bloques**, incluido el rival ARX, y rechazó **36/36 controles adversarios**. Las superficies ejecutables son `test:front-d` y `verify:campaign-schema`. [Refuerzo D](docs/ai-platform-outputs/repair-plans/FRENTE_D_FRONTERA_CIENTIFICA_2026-11-24/REFUERZO/EJECUCION.md)

El Paso 4 requiere una campaña externa en un sistema de terceros congelado e independiente del autor y después replicación independiente. El horizonte v2.0 comprende multiestabilidad, ciclos límite y medidas invariantes en Wasserstein fuera del régimen de contracción global única, unificación de BaseCore y oleadas Lean B2/B3.

Los veredictos crudos son `INTERNAL_DIAGNOSTIC_PASS_SYNTHETIC_ONLY` (v26), `BLOCKED_MULTIPLE_GATES` (v27/v28/v30) y `BLOCKED_FOUNDATION_FIRST_GATES` (v31). `external_support_certified=false`. [Consolidación v1.x](docs/ai-platform-outputs/repair-plans/FRENTE_C_CONSOLIDACION_V1_2026-11-27/EJECUCION.md)

| Comando npm | Comprobación |
| --- | --- |
| `npm run verify:v1` | Release histórico, Node y Python |
| `npm run verify:hygiene` | Portabilidad, enlaces y concordancia |
| `npm run test:front-d` | Pruebas focalizadas del Frente D |
| `npm run verify:campaign-schema` | Esquemas de campaña |
| `npm run verify:math` | Regresiones matemáticas |
| `npm run verify:prose` | Concordancia estructural de prosa |
| `npm run verify:lean:coverage` | Cobertura y hashes del FCR |
