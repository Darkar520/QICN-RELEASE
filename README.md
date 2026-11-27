# QICN-FRAMEWORK

Audit-first mathematical framework for the QICN / Rigid Identity paper family.
The active base layer is **BaseCore**; downstream papers derive from it and do
not automatically promote runtime, synthetic, or interpretive claims into public
theory closure.

## Layout (two tiers)

La copia activa `qicn-framework-ordenado` está en la raíz del Escritorio,
con almacén Git propio, el mismo historial y los remotos `origin` y `gitlab`.
La rama pública es `main`; las ramas de trabajo utilizan el prefijo `codex/`. Las carpetas anteriores
se conservan como respaldo.

El paquete formal autónomo [QICNLean](rigid-identity-framework/lean/README.md)
expone las fuentes Lean 4.31.0, sus instrucciones de reproducción y la
[matriz de cobertura (419 iniciales, 462 activos)](rigid-identity-framework/docs/ai-platform-outputs/repair-plans/RUTA6_PAQUETE_LEAN_Y_MECANIZACION_2026-11-14/COVERAGE_MATRIX_419.md).
La prueba del kernel es evidencia matemática interna bajo hipótesis; no aporta
validación empírica. El CI de gobierno actual no ejecuta Lean.
Etapa 3A añade cinco módulos (40 fuentes incluido el agregado y 348
declaraciones públicas); `codex/desempate-hibrido` eleva el paquete a 42
fuentes y 367 teoremas/lemas; la oleada **Frente B — B0** (`codex/frente-b0-integracion-lean`) integra y elabora
en serie las 23 fuentes de `5fd9d01` (65 fuentes, 570 teoremas/lemas, 1,059
declaraciones públicas); y la oleada **Frente B — B1**
(`codex/frente-b1-mecanizacion-frente-a`) mecaniza los 18 resultados P0 del
Frente A en 7 módulos nuevos (72 fuentes, 799 teoremas/lemas y 1,770
declaraciones públicas); y la mini-oleada **Frente B — B1c**
(`codex/frente-b1c-cierre-exacto-p0`) cierra los 2 últimos objetivos P0 del
Frente A (`18/18` P0 en `EXACT_MATCH`) mediante 3 módulos nuevos
(`QICNPaperVPredicates`, `QICNBridgeTowerSixPredicates`,
`QICNBridgeBidirectionalComplete`), elevando el paquete a **75 fuentes incluido
el agregado, 925 teoremas/lemas públicos y 2,406 declaraciones públicas
auditadas** bajo `{Classical.choice, Quot.sound, propext}`. La cobertura de los
462 objetivos activos comprende **41 `EXACT_MATCH`**,
**62 `FINITE_OR_PARTIAL_KERNEL`**, **343 `PENDING_MATHLIB`** y
**16 `EMPIRICAL_OR_PROTOCOL_BOUNDED`**. La comprobación del paquete está en
[la ejecución de Etapa 3A](rigid-identity-framework/docs/ai-platform-outputs/repair-plans/ETAPA3_MECANIZACION_QICNLEAN_2026-11-15/EJECUCION.md),
[el dossier de desempate híbrido](rigid-identity-framework/docs/ai-platform-outputs/repair-plans/DESEMPATE_HIBRIDO_2026-11-18/EJECUCION.md),
[el dossier de Frente B — B0](rigid-identity-framework/docs/ai-platform-outputs/repair-plans/FRENTE_B_MECANIZACION_LEAN_2026-11-23/B0/EJECUCION.md),
[el dossier de Frente B — B1](rigid-identity-framework/docs/ai-platform-outputs/repair-plans/FRENTE_B_MECANIZACION_LEAN_2026-11-23/B1/EJECUCION.md)
y [el dossier de Frente B — B1c](rigid-identity-framework/docs/ai-platform-outputs/repair-plans/FRENTE_B_MECANIZACION_LEAN_2026-11-23/B1c/EJECUCION.md).

El **Frente D** implementa medición operacional para seis invariantes,
adjudicación reproducible en una campaña simulada y contratos causales
prospectivos para 14 predicciones. La elegibilidad de una campaña externa
requiere adquisición independiente, calibración instrumental y revisión
humana. El estado científico es `external_support_certified=false`.
[Protocolo](rigid-identity-framework/docs/protocols/EXTERNAL_EMPIRICAL_CAMPAIGN_MINIMAL.md) ·
[Dossier](rigid-identity-framework/docs/ai-platform-outputs/repair-plans/FRENTE_D_FRONTERA_CIENTIFICA_2026-11-24/EJECUCION.md).

El [plan completo de fortalecimiento](rigid-identity-framework/ROADMAP.md#plan-de-fortalecimiento-completo-2026-11-08)
vive en el roadmap existente. La [verificación Lean](rigid-identity-framework/docs/ai-platform-outputs/reports/REORGANIZACION_QICN_2026-11-08.md#repetir-lean)
documenta la cobertura mecanizada y cómo repetir la comprobación.

The repo has two cooperating tiers; confusing them is the #1 source of wasted cycles:

- **Root `QICN-FRAMEWORK/`** - release governance, canonical doc set (`docs/`), machine-readable manifests (`release/`), frozen PDF corpus (`corpus/`), and root verifiers (`scripts/*.cjs`). No active math source lives here.
- **Inner `rigid-identity-framework/`** - the active framework: `basecore/` (source of truth), `paper1..paper10/`, `monolithic/`, `registry/`, audit tooling (`scripts/`) with its own `package.json`, and `docs/`.

## Quick Verification

Run from the repository root:

```bash
node scripts/verify-canonical-integrity.cjs
node scripts/verify-claim-registry.cjs
node scripts/verify-canonical-release.cjs
```

Expected scientific blockers such as `external_support_certified=false` are not
repository failures. They are explicit claim-boundary safeguards.

## Compile A Paper

Compile the paper's `main.tex` from its own directory with LaTeX plus `biber`.
Typical sequence:

```bash
pdflatex -interaction=nonstopmode main.tex
biber main
pdflatex -interaction=nonstopmode main.tex
pdflatex -interaction=nonstopmode main.tex
```

For BaseCore, use `basecore/BASECORE.tex` and the corresponding job name:

```bash
pdflatex -interaction=nonstopmode BASECORE.tex
biber BASECORE
pdflatex -interaction=nonstopmode BASECORE.tex
pdflatex -interaction=nonstopmode BASECORE.tex
```

## Structure

- `rigid-identity-framework/basecore/` - foundational source of truth.
- `rigid-identity-framework/paper1..paper10/` - downstream papers.
- `rigid-identity-framework/monolithic/` - assembled volume.
- `rigid-identity-framework/registry/` - machine-readable theorem and macro corpus.
- `rigid-identity-framework/scripts/` - verification and audit tooling.
- `rigid-identity-framework/docs/` - policies, ledgers, reports, and process logs.
- `rigid-identity-framework/docs/ai-platform-outputs/recovery-candidates/` - preserved historical variants and recovery inputs; excluded from active theorem extraction.
- `rigid-identity-framework/canonical_core_legacy/` - preserved historical package, not disorder.
- `release/` - root-level canonical release metadata and boundary manifests.
- `corpus/` - frozen PDF corpus material.

## Governance

Operational rules live in:

- `rigid-identity-framework/INSTRUCCIONES.md`
- `rigid-identity-framework/ROADMAP.md`
- `AGENTS.md`

Core constraints:

- work by phases;
- keep claim boundaries explicit;
- do not inflate internal synthetic support into external validation;
- keep ontology, mathematical model, implementation, language, and interpretation separate;
- record process-relevant work in `rigid-identity-framework/docs/ai-platform-outputs/IMPLEMENTATION_TRACE_LEDGER.md`;
- do not mutate `release/`, `corpus/`, or `artifacts/` without explicit approval.

## Source Of Truth

- `docs/CANON_SOURCE_OF_TRUTH.md`
- `docs/CANON_MANIFEST.md`
- `docs/CLAIM_REGISTRY.md`
- `docs/LAYER_BOUNDARIES.md`
- `docs/THEORY_SYSTEM_INTERFACE.md`
- `docs/CANONICAL_RELEASE_NOTES.md`

Machine-readable counterparts:

- `release/release_freeze_manifest.json`
- `release/canon_manifest.v1.json`
- `release/claim_registry.v1.json`
- `release/layer_boundaries.v1.json`
- `release/system_interface_boundary.v1.json`

## Reviewer Feedback Requested

Please prioritize technical criticism over general encouragement. The most useful
feedback is:

- whether the central theorem assumptions are explicit, necessary, and not
  smuggling the desired conclusion;
- whether any claim boundary is still too strong relative to the proved or
  implemented content;
- whether there is circularity between primitives, estimators, gates, and
  interpretation;
- whether BaseCore dependencies are cleanly separated from downstream papers;
- which open gaps should be resolved before external validation;
- which parts are publishable as formal mathematics now, and which should remain
  internal scaffolding or speculative interpretation.

Do not treat internal simulations, AI-output reports, runtime demos, packaging,
or synthetic gates as external validation.

## Non-Goals

- no blind collapse of legacy or mirror material into the active base;
- no external validation claims unless independently sourced;
- no automatic bridge from runtime work to public theory closure;
- no consciousness, phenomenality, human-equivalence, or adjudication claims from
  packaging alone.

---

Copyright (c) 2026 Johnny Andrey Perez Ramirez. All rights reserved.
Private repository for read-only review unless explicit permission is granted.


## Mandatory theorem-to-prose propagation

Every mathematical change must identify its definition/theorem owner, altered hypotheses and conclusions, and affected mentions in abstracts, introductions, tables, predictions, conclusions, appendices and cross-paper contracts. Update sources, preserved-ID registries and compiled volumes together; justify every unaffected surface. Record A01–A37/B01–B15 dispositions in the existing roadmap and ledger, not a parallel claim registry.

Technical names describe demonstrated objects. Historical aliases remain traceable; interpretation is placed at the end of each paper with formal anchors, additional hypotheses, differential tests and evidence obligations. A finite certificate, an open conjecture and a proved global result remain distinct. Automated prose checks assist review and do not certify mathematical coherence.

## Alcance v1.x y trabajo abierto

v1.x reúne el marco contractivo con $q<1$, la proyección en Hilbert y las torres proyectivas. El FCR tiene **952 entradas**, **383 macros** y un monolito de **454 páginas**. B1c registra **75 fuentes Lean 4.31.0**, **925 teoremas y lemas** y **2.406 declaraciones públicas** auditadas. La matriz documenta **18/18 P0** del Frente A y **41/462** objetivos en `EXACT_MATCH`.

El Refuerzo D R1–R6 verificó la reserva sintética v3 de **2.048 bloques**, incluido el rival ARX, y rechazó **36/36 controles adversarios**. Las superficies ejecutables son `test:front-d` y `verify:campaign-schema`. [Refuerzo D](rigid-identity-framework/docs/ai-platform-outputs/repair-plans/FRENTE_D_FRONTERA_CIENTIFICA_2026-11-24/REFUERZO/EJECUCION.md)

El Paso 4 requiere una campaña externa en un sistema de terceros congelado e independiente del autor y después replicación independiente. El horizonte v2.0 comprende multiestabilidad, ciclos límite y medidas invariantes en Wasserstein fuera del régimen de contracción global única, unificación de BaseCore y oleadas Lean B2/B3.

Los veredictos crudos son `INTERNAL_DIAGNOSTIC_PASS_SYNTHETIC_ONLY` (v26), `BLOCKED_MULTIPLE_GATES` (v27/v28/v30) y `BLOCKED_FOUNDATION_FIRST_GATES` (v31). `external_support_certified=false`. [Consolidación v1.x](rigid-identity-framework/docs/ai-platform-outputs/repair-plans/FRENTE_C_CONSOLIDACION_V1_2026-11-27/EJECUCION.md)
