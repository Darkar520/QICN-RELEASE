# QICNLean — formal companion to BaseCore and Papers I–X

This is the only active Lean package. Its mathematical sources are independent
of the runtime and of AI-platform reports. The manuscript remains the source of
the statements being compared; a formal companion does not replace it.

## Reproduction

The package pins **Lean 4.31.0** in `lean-toolchain` and Mathlib to commit
`fabf563a7c95a166b8d7b6efca11c8b4dc9d911f` in `lake-manifest.json`.
Nine dependency revisions are checked by the serial verifier. Install the pinned
toolchain with elan; invoke commands from this package or from the inner framework
as indicated, so a global default toolchain cannot silently replace it.

Native Lake, from this directory:

```sh
lake exe cache get
lake build
```

Full theorem/axiom audit, from `rigid-identity-framework/`:

```sh
python scripts/verify-lean.py
python scripts/verify-lean-coverage.py
```

The verifier rejects admissions, unexpected toolchain revisions, unreachable
modules and axiom dependencies outside `propext`, `Classical.choice`, `Quot.sound`.
It compiles all sources and runs `#print axioms` for every public theorem/lemma.
Successful dependency-cache acquisition alone is not a project proof check.

### Serial reproduction using pinned dependencies

On Windows, an ignored `.lake` directory or junction can point to the pinned local cache.
Never recursively copy/delete it. A fresh installation may use an ordinary
`.lake` directory instead; dependency storage is not part of the Git source.

From the inner framework, with Lean 4.31.0 on PATH:

```powershell
python scripts/verify-lean.py --kernel-only --packages-dir "<LEAN_PACKAGES_DIR>"
```


For Linux or WSL2, keep the package cache and temporary object directory on native ext4.
Select the pinned Lean executable and run the second audit against the same object root.

```sh
QICN_LEAN_EXE="<LEAN_EXE>" python3 scripts/verify-lean.py --kernel-only --packages-dir "<LEAN_PACKAGES_DIR>"
LEAN_PATH="<OBJECT_ROOT>:<PINNED_LEAN_LAKE_PATHS>" "<LEAN_EXE>" --run scripts/audit-lean-public.lean
```

This performs fresh serial elaboration, including imported project modules and
the aggregate, without Lake's native/C build graph. Output and object hashes are
recorded in the ignored repository `.cache/qicn-lean/`. It still uses the Lean
kernel and the checked pinned Mathlib object cache; it is not an untrusted parser.

Route 6's historical Lake native/C build was interrupted after 712 seconds
and remains unverified as a Lake build. This is distinct from the successful
native Windows serial KERNEL elaboration. Etapa 2 verified 35 sources and 271
public declarations. Etapa 3A's fresh all-source receipt is
[LEAN_REPRODUCTION.json](../docs/ai-platform-outputs/repair-plans/ETAPA3_MECANIZACION_QICNLEAN_2026-11-15/LEAN_REPRODUCTION.json).
Neither a WSL installation nor a cached project object is substituted for
that fresh check. Root Docker/CI run governance and release, not Lean.

## Coverage and fidelity

The [coverage matrix (419 initial targets, 462 active)](../docs/ai-platform-outputs/repair-plans/RUTA6_PAQUETE_LEAN_Y_MECANIZACION_2026-11-14/COVERAGE_MATRIX_419.md)
links exact registry IDs to Lean symbols, source hashes, hypotheses, dependencies,
priority and remaining obligations. Its adjacent JSON is checked by
`verify-lean-coverage.py`. Public Lean declarations and manuscript entries have
different denominators: auxiliary lemmas do not count as whole source theorems.

- `EXACT_MATCH`: reviewed equality of mathematical scope under translated hypotheses.
- `FINITE_OR_PARTIAL_KERNEL`: finite instances **or** general analytic components;
  the matrix states which and identifies the missing source conclusion.
- `PENDING_MATHLIB`: no verified source-equivalent statement yet linked.
- `EMPIRICAL_OR_PROTOCOL_BOUNDED`: abstract implications can be formalized;
  calibration, data admissibility and independent replication remain external.

The package includes general real Hilbert projection, Banach contraction,
parametric affine attractors, projective transport and finite certificate kernels.
The matrix, rather than a module filename, determines each result's scope.
H5 non-collapse is conditional on explicit anti-constant hypotheses; contraction
alone supplies no non-collapse. No finite surrogate is promoted to an infinite
statement. The plan's execution report records the current audited totals.

Route 6 adds three modules (21 public theorems/lemmas), reusing the existing
general analytic proofs. Etapa 2 has 35 source files and 271 public
declarations. Etapa 3A adds five modules and 77 public results (40 sources
including the aggregate, 348 public theorems/lemmas). The hybrid-boundary phase
adds two verified modules (`QICNHybridBoundary` and `QICNIrreducibleObservation`,
19 public theorems/lemmas): **42 sources including the aggregate, 367 public
theorems/lemmas audited**. These totals include auxiliaries; the source-target
denominator was 436 in Etapa 3A, 442 in the preceding scientific phase, and 444
in the late-query phase. Five of the eight recent additions now have verified
partial/finite-component witnesses (`FINITE_OR_PARTIAL_KERNEL`), while three
remain `PENDING_MATHLIB`.
Frente A adds 18 manuscript targets in `PENDING_MATHLIB`. Frente B (Oleada B0,
branch `codex/frente-b0-integracion-lean`) integrates the 15 active and 8
`Etapa3B-Cont` modules from `5fd9d01` (fixing the missing `QICNTypedSpectrum`
import and scalar coercion in `QICNStateSpectralBounds.lean`), reaching
**65 sources including the aggregate, 570 public theorems/lemmas audited, and
1,059 public declarations (including definitions and instances) audited under
`{propext, Classical.choice, Quot.sound}`**. Following conservative 1:1 semantic
review of the 462 active targets, coverage comprises **23 `EXACT_MATCH`**,
**62 `FINITE_OR_PARTIAL_KERNEL`**, **361 `PENDING_MATHLIB`**, and
**16 `EMPIRICAL_OR_PROTOCOL_BOUNDED`**. Fresh elaboration and dual axiom audit
receipts live in
[B0/RESUMPTION/LEAN_REPRODUCTION.json](../docs/ai-platform-outputs/repair-plans/FRENTE_B_MECANIZACION_LEAN_2026-11-23/B0/RESUMPTION/LEAN_REPRODUCTION.json).
Frente B (Oleada B1, branch `codex/frente-b1-mecanizacion-frente-a` from `2dd0e9f`)
mechanizes all 18 Frente A P0 results across 7 new modules (`QICNVariationalH5`,
`QICNC1Nonfactorization`, `QICNBridgeEquivariant`, `QICNBridgeBidirectional`,
`QICNHilbertCompactSpectrum`, `QICNJointEnergyPhaseBridge`, `QICNPaperVTaylorSpiral`),
reaching **72 sources including the aggregate, 799 public theorems/lemmas audited,
and 1,770 public declarations (including definitions and instances) audited under
`{propext, Classical.choice, Quot.sound}`**. Conservative 1:1 semantic review of the
18 Frente A targets promotes 16 to `EXACT_MATCH` and 2 (`thm-sigma-equivariant-tower-realization`,
`thm-bridge-bidirectional-small-gain`) to `FINITE_OR_PARTIAL_KERNEL`, bringing the
462 active targets to **39 `EXACT_MATCH`**, **64 `FINITE_OR_PARTIAL_KERNEL`**,
**343 `PENDING_MATHLIB`**, and **16 `EMPIRICAL_OR_PROTOCOL_BOUNDED`**. Fresh elaboration
and dual axiom audit receipts live in
[B1/LEAN_REPRODUCTION.json](../docs/ai-platform-outputs/repair-plans/FRENTE_B_MECANIZACION_LEAN_2026-11-23/B1/LEAN_REPRODUCTION.json)
and [B1/EJECUCION.md](../docs/ai-platform-outputs/repair-plans/FRENTE_B_MECANIZACION_LEAN_2026-11-23/B1/EJECUCION.md).
Frente B (Mini-wave B1c, branch `codex/frente-b1c-cierre-exacto-p0` from `529b0c6`)
closes the remaining 2 Frente A P0 targets (`thm-sigma-equivariant-tower-realization`,
`thm-bridge-bidirectional-small-gain`) to genuine 1:1 `EXACT_MATCH` (`18/18` Frente A P0
in `EXACT_MATCH`) via 3 new modules (`QICNPaperVPredicates`,
`QICNBridgeTowerSixPredicates`, `QICNBridgeBidirectionalComplete`), reaching
**75 sources including the aggregate, 925 public theorems/lemmas audited, and
2,406 public declarations (including definitions and instances) audited under
`{propext, Classical.choice, Quot.sound}`**. Coverage over the 462 active targets
comprises **41 `EXACT_MATCH`**, **62 `FINITE_OR_PARTIAL_KERNEL`**,
**343 `PENDING_MATHLIB`**, and **16 `EMPIRICAL_OR_PROTOCOL_BOUNDED`**. Fresh
unbroken elaboration and dual axiom audit receipts live in
[B1c/LEAN_REPRODUCTION.json](../docs/ai-platform-outputs/repair-plans/FRENTE_B_MECANIZACION_LEAN_2026-11-23/B1c/LEAN_REPRODUCTION.json)
and [B1c/EJECUCION.md](../docs/ai-platform-outputs/repair-plans/FRENTE_B_MECANIZACION_LEAN_2026-11-23/B1c/EJECUCION.md).

| Module | General scope | Main registry anchors |
|---|---|---|
| [QICNAnalyticProjection](QICNLean/QICNAnalyticProjection.lean) | Arbitrary real/complex Hilbert spaces, nonempty closed **real-convex** set, unique minimizer and norm non-expansiveness | BaseCore `thm-projection`, `lem-nonexp` |
| [QICNParametricContraction](QICNLean/QICNParametricContraction.lean) | Complete metric spaces; uniform contraction constant and statewise parameter continuity; compact range requires compact parameters | BaseCore `thm-contraction`, `thm-fixedpoint`, `thm-compactness` |
| [QICNInverseLimitTopology](QICNLean/QICNInverseLimitTopology.lean) | All natural-number stages, product-subspace topology, closed/compact coherent histories, separate nonemptiness, unique continuous cone lift and separation | Paper I `thm-minimal`, universal-property proposition; BaseCore/Paper II canonical-projection endomorphisms; `thm-stone-classification` only partial |

Etapa 3A adds these five modules, with one namespace per source:

| Module | Mechanized scope | Boundary |
|---|---|---|
| [QICNBaseSufficiency](QICNLean/QICNBaseSufficiency.lean) | H1--H4 packaged on the complete real Hilbert domain; actual radial metric projection on the Euclidean disk; zero-family countermodel | Full spectral/Frechet and logarithmic relaxation statements remain partial |
| [QICNWeightedChannels](QICNLean/QICNWeightedChannels.lean) | Two infinite commuting towers, continuous channel, all-stage infimum coercivity, post-readout bounds; SUP tail and separate capped SUM | Does not establish completeness/Polish or equivalence of the weighted metric and product topology |
| [QICNMooreFactorization](QICNLean/QICNMooreFactorization.lean) | Typed controlled Moore systems; word-compatible morphisms; all surjective private product forecasts, finite maximum and infimal sigma/2 gap; hold/swap controls | Fixed calibrated primitive ports; no exclusion of joint decoders, messages or arbitrary simulator families |
| [QICNFourRootContrast](QICNLean/QICNFourRootContrast.lean) | All functions of proper subsets on the four-bit cube and arbitrary finite sums; exact 4*xi4 optimum and absolute-loss lower bound | Full source theorem remains partial: arbitrary random measures/past, raw-reading, plant and cost semantics need their own proof |
| [QICNFiniteAdjudication](QICNLean/QICNFiniteAdjudication.lean) | Actual finite joint laws, separate clean/coupling nulls, fixed coverage floors and selective-leak/abstention controls | Not arbitrary probability spaces or sharp witnesses for every real coverage/leak budget |
| [QICNHybridBoundary](QICNLean/QICNHybridBoundary.lean) | Late parity queries and finite transcript capacity boundary (`card M < 2^m`), five-root contrast on `Bool^5` and `4*eta*xi4` attainment, signed margin readout stability, faithful quotient injectivity | Randomized mean lower bound `G(1 - sqrt(2^(B-m)))`, prefix mean attainment `G(1 - 2^(B-m))`, and full rival-class infimum remain partial |
| [QICNIrreducibleObservation](QICNLean/QICNIrreducibleObservation.lean) | Cyclic orbit linear independence and observation injectivity over an arbitrary field when `deg(minpoly K A) = finrank K V`; product forecast lower bound `sigma/2 <= epsilon` | Converse characteristic-polynomial irreducibility and multi-port Moore control-word packaging remain partial |

B0 formalizes the weighted SUP metric, sector completeness and a compact inverse-limit restriction in `QICNWeightedSupMetric`, `QICNWeightedSupCompleteness` and `QICNCompactInverseLimit`. These are finite or partial coverage witnesses in the matrix. Full manuscript hypotheses, unrestricted SUP finiteness and global product-topology equivalence still carry separate obligations.
The capped SUM is explicitly auxiliary. The channel theorem assumes the source
metric/topology contract; it does not prove that contract by invoking it.
The law-limit theorem's metrizability, clopen point basis, convexity and path
connectivity do not follow merely from compactness of point histories.
A cone-lift proof concerns the declared successor system in sets/topological
spaces, not arbitrary categories.

Full per-target semantic review, unchanged source hashes and Etapa 3B obligations
are in [COVERAGE_DIFF.json](../docs/ai-platform-outputs/repair-plans/ETAPA3_MECANIZACION_QICNLEAN_2026-11-15/COVERAGE_DIFF.json).
A source target is EXACT_MATCH only if all its conclusions are covered on its
actual domains. The v1 register contains 952 entries and 383 macros. The B1c receipt covers the kernel elaboration of the Lean sources.

## Source history and boundaries

The original 32 Lean files and four package/configuration files moved byte for
byte from `docs/ai-platform-outputs/formal/lean/`. Git records the renames and the
Route 6 relocation manifest records SHA-256. Historical receipts remain intact.
In particular, `reproduce_p5.py` extracts a fixed old Git checkpoint: the old
path is correct inside that archive and must not be rewritten there.

Manuscripts, registry IDs, frozen release/corpus/artifacts and legacy sources
were excluded from this relocation. Interpretations, novelty, full BPF class
membership, identification of `(e_i, phi_i)`, calibration and human review are
not kernel conclusions. `external_support_certified=false` remains in force.

## Scientific branch concordance

The Frente A registry contains 952 entries and 383 macros. Frente B Oleada B0
completes the 65-source, 570-theorem/lemma, 1,059-public-declaration checkpoint
(`FRENTE_B_MECANIZACION_LEAN_2026-11-23/B0/RESUMPTION/LEAN_REPRODUCTION.json`),
and Frente B Oleada B1 completes the 72-source, 799-theorem/lemma,
1,770-public-declaration checkpoint
(`FRENTE_B_MECANIZACION_LEAN_2026-11-23/B1/LEAN_REPRODUCTION.json`), and Frente B
Mini-wave B1c completes the **75-source, 925-theorem/lemma, 2,406-public-declaration**
checkpoint closing all 18/18 Frente A P0 results to `EXACT_MATCH`
(`FRENTE_B_MECANIZACION_LEAN_2026-11-23/B1c/LEAN_REPRODUCTION.json`), preserving the
earlier 42-source receipt in
`DESEMPATE_HIBRIDO_2026-11-18/RESUMPTION/LEAN_REPRODUCTION.json`.
B2 and B3 remain outside B1c scope. `external_support_certified=false`.

## Catálogo de 75 fuentes

[QICNLean](QICNLean.lean) reúne el paquete. Cada grupo indica incorporación histórica y dominio del resultado. La matriz fija la relación por teorema.

### Núcleo base

Proyección, contractividad y testigos básicos geométricos, espectrales y operacionales en los dominios declarados.

- [Basic](QICNLean/Basic.lean)
- [QICNAttractorCompact](QICNLean/QICNAttractorCompact.lean)
- [QICNAttractorConcrete](QICNLean/QICNAttractorConcrete.lean)
- [QICNBodyWorldDynamics](QICNLean/QICNBodyWorldDynamics.lean)
- [QICNBodyWorldEvaluation](QICNLean/QICNBodyWorldEvaluation.lean)
- [QICNBodyWorldFinite](QICNLean/QICNBodyWorldFinite.lean)
- [QICNContraction](QICNLean/QICNContraction.lean)
- [QICNConvexProjection](QICNLean/QICNConvexProjection.lean)
- [QICNCoupledSplitMargin](QICNLean/QICNCoupledSplitMargin.lean)
- [QICNCoupledSplitMarginUniversal](QICNLean/QICNCoupledSplitMarginUniversal.lean)
- [QICNEpistemicAtomicity](QICNLean/QICNEpistemicAtomicity.lean)
- [QICNEpistemicInterface](QICNLean/QICNEpistemicInterface.lean)
- [QICNEpistemicSubfp](QICNLean/QICNEpistemicSubfp.lean)
- [QICNEpistemicWedgeStability](QICNLean/QICNEpistemicWedgeStability.lean)
- [QICNEpistemicWitness](QICNLean/QICNEpistemicWitness.lean)
- [QICNFiniteFronts](QICNLean/QICNFiniteFronts.lean)
- [QICNFiniteP4](QICNLean/QICNFiniteP4.lean)
- [QICNH5Convex](QICNLean/QICNH5Convex.lean)
- [QICNH5ConvexExclusion](QICNLean/QICNH5ConvexExclusion.lean)
- [QICNH5Derivation](QICNLean/QICNH5Derivation.lean)
- [QICNH5QuotientDisplacement](QICNLean/QICNH5QuotientDisplacement.lean)
- [QICNH5QuotientDynamics](QICNLean/QICNH5QuotientDynamics.lean)
- [QICNH5UnilateralBridge](QICNLean/QICNH5UnilateralBridge.lean)
- [QICNHilbertInstance](QICNLean/QICNHilbertInstance.lean)
- [QICNMetricFronts](QICNLean/QICNMetricFronts.lean)
- [QICNNonCollapse](QICNLean/QICNNonCollapse.lean)
- [QICNObservationBudget](QICNLean/QICNObservationBudget.lean)
- [QICNProjectiveTransport](QICNLean/QICNProjectiveTransport.lean)
- [QICNRotationSpectral](QICNLean/QICNRotationSpectral.lean)
- [QICNSCoupledInstance](QICNLean/QICNSCoupledInstance.lean)
- [QICNSInstance](QICNLean/QICNSInstance.lean)

### Ruta 6

Pruebas analíticas de Hilbert, contracción paramétrica y topología de torres con hipótesis explícitas.

- [QICNAnalyticProjection](QICNLean/QICNAnalyticProjection.lean)
- [QICNInverseLimitTopology](QICNLean/QICNInverseLimitTopology.lean)
- [QICNParametricContraction](QICNLean/QICNParametricContraction.lean)

### Etapa 3A

Lemas auxiliares de suficiencia, canales, Moore, contrastes finitos y adjudicación.

- [QICNBaseSufficiency](QICNLean/QICNBaseSufficiency.lean)
- [QICNFiniteAdjudication](QICNLean/QICNFiniteAdjudication.lean)
- [QICNFourRootContrast](QICNLean/QICNFourRootContrast.lean)
- [QICNMooreFactorization](QICNLean/QICNMooreFactorization.lean)
- [QICNWeightedChannels](QICNLean/QICNWeightedChannels.lean)

### Desempate híbrido

Cotas de consulta tardía y observación irreducible bajo las hipótesis de los modelos.

- [QICNHybridBoundary](QICNLean/QICNHybridBoundary.lean)
- [QICNIrreducibleObservation](QICNLean/QICNIrreducibleObservation.lean)

### B0

SUP ponderado, sectores, dinámica, umbrales y puentes en dominios parciales y testigos acotados.

- [QICNBoundaryObstruction](QICNLean/QICNBoundaryObstruction.lean)
- [QICNBoundaryRadialDerivative](QICNLean/QICNBoundaryRadialDerivative.lean)
- [QICNCompactInverseLimit](QICNLean/QICNCompactInverseLimit.lean)
- [QICNComplexBanachWitness](QICNLean/QICNComplexBanachWitness.lean)
- [QICNComplexProjectionSpectrum](QICNLean/QICNComplexProjectionSpectrum.lean)
- [QICNComplexificationMaps](QICNLean/QICNComplexificationMaps.lean)
- [QICNComplexifiedDerivatives](QICNLean/QICNComplexifiedDerivatives.lean)
- [QICNFrechetRadialDisk](QICNLean/QICNFrechetRadialDisk.lean)
- [QICNGoldenMeanBoundary](QICNLean/QICNGoldenMeanBoundary.lean)
- [QICNGoldenMeanDomain](QICNLean/QICNGoldenMeanDomain.lean)
- [QICNGoldenMeanParameter](QICNLean/QICNGoldenMeanParameter.lean)
- [QICNGoldenMeanRestriction](QICNLean/QICNGoldenMeanRestriction.lean)
- [QICNL2PositiveWitness](QICNLean/QICNL2PositiveWitness.lean)
- [QICNL2SineBall](QICNLean/QICNL2SineBall.lean)
- [QICNProjectionSpectrum](QICNLean/QICNProjectionSpectrum.lean)
- [QICNRealDerivativeNorms](QICNLean/QICNRealDerivativeNorms.lean)
- [QICNRegularEquilibriumDerivatives](QICNLean/QICNRegularEquilibriumDerivatives.lean)
- [QICNStateSpectralBounds](QICNLean/QICNStateSpectralBounds.lean)
- [QICNTypedBanachWitness](QICNLean/QICNTypedBanachWitness.lean)
- [QICNTypedRelaxation](QICNLean/QICNTypedRelaxation.lean)
- [QICNTypedSpectrum](QICNLean/QICNTypedSpectrum.lean)
- [QICNWeightedSupCompleteness](QICNLean/QICNWeightedSupCompleteness.lean)
- [QICNWeightedSupMetric](QICNLean/QICNWeightedSupMetric.lean)

### B1

Mecanización P0 de Frente A con certificados variacionales, dinámicos y de puente.

- [QICNBridgeBidirectional](QICNLean/QICNBridgeBidirectional.lean)
- [QICNBridgeEquivariant](QICNLean/QICNBridgeEquivariant.lean)
- [QICNC1Nonfactorization](QICNLean/QICNC1Nonfactorization.lean)
- [QICNHilbertCompactSpectrum](QICNLean/QICNHilbertCompactSpectrum.lean)
- [QICNJointEnergyPhaseBridge](QICNLean/QICNJointEnergyPhaseBridge.lean)
- [QICNPaperVTaylorSpiral](QICNLean/QICNPaperVTaylorSpiral.lean)
- [QICNVariationalH5](QICNLean/QICNVariationalH5.lean)

### B1c

Cierre exacto de los dos P0 restantes y predicados operacionales de Paper V dentro del modelo.

- [QICNBridgeBidirectionalComplete](QICNLean/QICNBridgeBidirectionalComplete.lean)
- [QICNBridgeTowerSixPredicates](QICNLean/QICNBridgeTowerSixPredicates.lean)
- [QICNPaperVPredicates](QICNLean/QICNPaperVPredicates.lean)

### Fase M · Lote formal 1

- [QICNM5ExactMatchBridge](QICNLean/QICNM5ExactMatchBridge.lean) reúne seis resultados de BaseCore y los artículos I y III. Prueba la no expansión y la compacidad del modelo de disco constante, la obstrucción para observaciones canónicas y la completitud en la métrica de supremo ponderado. La continuidad de los enlaces basta para cerrar las ecuaciones de compatibilidad. La cota de error sobre una fibra sirve de puente cuantitativo y queda fuera del recuento de ascensos.
- El módulo de la segunda biblioteca `QICNLeanV2/PureIntegratorStopPassivity.lean` estudia el integrador sin resorte con actualización implícita de los stops. Distingue la ganancia del desplazamiento de la de la velocidad y separa la convergencia libre con banco activo del caso sin capacidad de fricción. Sus teoremas no amplían el denominador de cobertura de la primera biblioteca.

### P0-A y P0-B · BaseCore y artículo I

- [QICNP0A1DiscreteBridgeAndCoupled](QICNLean/QICNP0A1DiscreteBridgeAndCoupled.lean) acota la resonancia dirigida y el error entre las iteraciones discretas y continuas. Incluye la estimación de promedios por celda y el sector de energía y fase.
- [QICNP0A2IrreducibleObservationAndBridgeIdentity](QICNLean/QICNP0A2IrreducibleObservationAndBridgeIdentity.lean) prueba el separador lineal, su recíproco y la cota métrica de los símbolos. Estudia la unicidad en un canal conectado y la reconstrucción por prefijos.
- [QICNP0B1WeightedHistoryAndTopology](QICNLean/QICNP0B1WeightedHistoryAndTopology.lean) caracteriza la finitud del supremo ponderado y el transporte de historias. Incluye un contraejemplo a la inferencia de homeomorfismo, minimización y decaimiento polinómico.
- [QICNP0B2CircleTowersTernaryAndHilbertDissipation](QICNLean/QICNP0B2CircleTowersTernaryAndHilbertDissipation.lean) estudia la lectura ternaria, las torres circulares y la disipación proyectiva. Acota el desplazamiento en el espacio de Hilbert para entradas generales.
- [QICNP0B3WedgeMetricSectorAndResistanceFamily](QICNLean/QICNP0B3WedgeMetricSectorAndResistanceFamily.lean) separa la cuña de los productos bilipschitz y formaliza los testigos de resistencia y su transporte entre sectores.

### P0-C y P0-D · BaseCore y artículos I y III

- [QICNP0C1RigidityStabilityAndPolish](QICNLean/QICNP0C1RigidityStabilityAndPolish.lean) prueba la estabilidad y la rigidez condicionales de historias ponderadas, el transporte coherente y la consistencia en espacios polacos.
- [QICNP0C2AtomicityCantorWedgeAndInfo](QICNLean/QICNP0C2AtomicityCantorWedgeAndInfo.lean) estudia la obstrucción de Cantor, las cotas de separación de la cuña, los casos degenerados y el aislamiento de información.
- [QICNP0D1BudgetPrefixAndForwardObstructions](QICNLean/QICNP0D1BudgetPrefixAndForwardObstructions.lean) acota el error de codificación de prefijos con memoria finita y demuestra las obstrucciones a la recuperación y a la generación progresiva.
- [QICNP0D2RegimeNullAndWitnessClosure](QICNLean/QICNP0D2RegimeNullAndWitnessClosure.lean) separa los regímenes de lectura y transporte y estudia los límites de simulación y el cierre por testigos.
- [QICNP0D3StoneDiracClosureAndGrammar](QICNLean/QICNP0D3StoneDiracClosureAndGrammar.lean) formaliza la clasificación de Stone, la inclusión de Dirac y el transporte de observaciones, predicciones y gramáticas.

### P1 · Paper 1

- [QICNP1Paper1WedgeAndEnergy](QICNLean/QICNP1Paper1WedgeAndEnergy.lean) demuestra las dos resistencias para las contracciones de coste mínimo y refuta la extensión al sector que admite el mapa constante a la punta izquierda. También prueba la obstrucción por punto de corte y la separación espectral.
- [QICNP1Paper1SystemsAndInformation](QICNLean/QICNP1Paper1SystemsAndInformation.lean) demuestra el transporte de R0, las propiedades de la entropía condicional y las restricciones de rigidez, identidad y factorización.

### P1 · BaseCore

- [QICNP1BaseCoreNullAndSymbolicWitnesses](QICNLean/QICNP1BaseCoreNullAndSymbolicWitnesses.lean) distingue el complemento del reinicio constante en el espacio simbólico y demuestra las cotas ancladas, la herencia y la factorización sobre la imagen.
- [QICNP1BaseCoreFiniteCodesAndBridge](QICNLean/QICNP1BaseCoreFiniteCodesAndBridge.lean) prueba los límites de codificación, el riesgo minimax, la obstrucción al producto y el control de promedios.
- [QICNP1BaseCoreReadoutsAndStability](QICNLean/QICNP1BaseCoreReadoutsAndStability.lean) estudia los módulos de continuidad, la estabilidad de la pérdida, las ramas de rigidez y las hipótesis necesarias.
- [QICNP1BaseCoreOperationalCertificates](QICNLean/QICNP1BaseCoreOperationalCertificates.lean) prueba las reglas de soporte común, legibilidad, ruptura, compresión y estabilidad de los márgenes.

La matriz registra 103/103 objetivos P0 como coincidencias exactas. Sobre los 462 objetivos hay 250 coincidencias exactas, 26 resultados parciales, 170 pendientes y 16 objetivos empíricos o de protocolo. Quedan dos objetivos P1 pendientes, en Papers V y IX. Paper 1 alcanza 49/49 con precisiones de alcance sobre la cuña y R0. BaseCore alcanza 104/104 formalizables y conserva tres objetivos de carácter empírico o de protocolo. El kernel verifica los enunciados formales. Su correspondencia con los textos requiere revisión matemática. Se mantienen `external_support_certified=false`, `external_holdout_used=false` y `human_review_signed=false`.

### Cobertura del ínfimo y emergencia de Σ1

- [InfimumCoverage](QICNLeanV2/InfimumCoverage.lean) transporta cotas simultáneas del panel al soporte mediante un módulo y un radio de cobertura. El mínimo de legibilidad tiene sensibilidad uno en la carta congelada.
- [QICNBridgeCoverage](QICNLeanV2/QICNBridgeCoverage.lean) estudia las fibras engrosadas, la estabilidad de decisiones y la masa de sectores con deformación positiva.
- [QICNSigma1Emergence](QICNLean/QICNSigma1Emergence.lean) separa los grados de automodelo y prueba la convergencia de la calibración bajo ganancia pequeña y β < 1. La equivariancia condicionada por el control no garantiza conmutación autónoma.

La auditoría abarca 113 archivos de QICNLean (3096 declaraciones públicas y 4466 símbolos del kernel) y 25 de QICNLeanV2 (711 públicas, 878 símbolos y 700 declaraciones históricas auditadas). El inventario sintáctico de teoremas y lemas de la primera biblioteca suma 1612. Se mantienen los 94 imports directos de Mathlib. Los controles sintéticos se reproducen con `npm run test:lote-ab:validation-sigma1` desde el directorio del marco. La correspondencia con el manuscrito sigue sujeta a revisión matemática independiente.

### Papers IV y X · Validación e inferencia por bloques

- [QICNPaper4Validation](QICNLean/QICNPaper4Validation.lean) prueba la exclusión de soporte para los defectos enumerados. La cuarentena por semilla refuta la lectura de rechazo literal. También trata signos independientes, potencia y selección de ventanas.
- [QICNPaper4Concentration](QICNLean/QICNPaper4Concentration.lean) deriva las colas de Hoeffding y las cotas de falsación y potencia con error instrumental.
- [QICNPaper10Adjudication](QICNLean/QICNPaper10Adjudication.lean) formaliza la comparación con una referencia fija, cotas de riesgo y el problema de mínimos cuadrados generalizados.
- [QICNPaper10Leakage](QICNLean/QICNPaper10Leakage.lean) distingue balance en limpio y acoplamiento con semilla común, con ejemplos que alcanzan ambas cotas.
- [QICNPaper10Inference](QICNLean/QICNPaper10Inference.lean) prueba la inversión de colas, la proyección conjunta y el control por permutación de bloques.
- [QICNPaper10Certification](QICNLean/QICNPaper10Certification.lean) conecta bloques ternarios iid con la ley de conteos. El testigo `inward_rounding` conserva el contraejemplo racional del cálculo anterior.
- [QICNPaper10Density](QICNLean/QICNPaper10Density.lean) deriva la densidad estacionaria AR(1) mediante la transformación de innovaciones.

Desde el directorio del marco, `npm run test:paper4-paper10` comprueba los controles sintéticos y los intervalos de JavaScript. Las pruebas formales no certifican el muestreo real ni una campaña externa.

### Papers II, III y IV · Comparaciones y límites de inferencia

Las 67 correspondencias nuevas cubren 34 objetivos de II, 31 de III y dos de IV.
Paper II alcanza 35/35, Paper III 34/34 y Paper IV 7/7. La torre suma 236/236.
Para `prop-damage-char` se adopta la lectura editorial autorizada del
[dictamen](../docs/ai-platform-outputs/repair-plans/P234_LEAN_256de5ad/DICTAMEN.md).

> Under the positive-displacement and common-domain lower-bound hypotheses of Theorem~\ref{thm:fragmentation}, $\sup_\varepsilon D_\varepsilon(\Phi)>0$.

El texto y su hash se conservan hasta la Subfase 2B. La rama fija se mantiene intacta.
Un desplazamiento positivo por sí solo puede conservar el valor observado incluso bajo E0–E2.

- [QICNPaper2DamageChar](QICNLean/QICNPaper2DamageChar.lean) prueba ambas ramas y refuta la lectura literal con una torre inversa de etiqueta oculta.
- [QICNPaper4BaseCoreBridge](QICNLean/QICNPaper4BaseCoreBridge.lean) deriva la autorización de cada control y aplica el contraste a dos brazos de un sistema certificado.
- [QICNPaper2InverseSystem](QICNLean/QICNPaper2InverseSystem.lean) identifica la cinta con las historias coherentes y distingue control uniforme y control Lipschitz.
- [QICNPaper2AssignmentAndContinuity](QICNLean/QICNPaper2AssignmentAndContinuity.lean) prueba la continuidad en el subespacio producto y separa las condiciones E0–E2.
- [QICNPaper2LossAndStability](QICNLean/QICNPaper2LossAndStability.lean) trata el supremo extendido y la estabilidad sobre productos compactos.
- [QICNPaper2BranchesAndDichotomy](QICNLean/QICNPaper2BranchesAndDichotomy.lean) separa desplazamiento, invariancia, etiquetas de masa e interpretación externa.
- [QICNPaper2MinimaxAndTernary](QICNLean/QICNPaper2MinimaxAndTernary.lean) prueba el minimax y construye el transporte entre torres circulares.
- [QICNPaper2JointTowers](QICNLean/QICNPaper2JointTowers.lean) reconstruye las fases y los prefijos a toda profundidad y calcula la distancia y el coste.
- [QICNPaper3C3AndObstructions](QICNLean/QICNPaper3C3AndObstructions.lean) prueba exclusión por pares, márgenes de ruido y obstrucciones de cociente.
- [QICNPaper3ProfiniteAndSymbolic](QICNLean/QICNPaper3ProfiniteAndSymbolic.lean) especializa la detección al límite profinito y al subshift bilateral.
- [QICNPaper3SpectralAndBudget](QICNLean/QICNPaper3SpectralAndBudget.lean) deriva el presupuesto cardinal, la ganancia singular y el error de prefijo.
- [QICNPaper3ClosureAndMinimality](QICNLean/QICNPaper3ClosureAndMinimality.lean) prueba minimalidad relativa y transferencia a lecturas aproximadas.
- [QICNPaper3UniversalityAndRigidity](QICNLean/QICNPaper3UniversalityAndRigidity.lean) separa factorización en la imagen, herencia métrica y herencia de resistencia.

Ejecutar `npm run test:p2-p3-p4` y `python3 -B scripts/paso4b/test_p2_p3_p4_complete.py`
desde el marco. Los ensayos sintéticos cubren las fronteras de decisión.
El kernel y estos controles no aportan validación externa.

BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false

## Borrado, sincronización y límites de identificación

- [ConvexWipingOutGeometry](QICNLeanV2/ConvexWipingOutGeometry.lean) caracteriza el borrado en un paso por el interior del cono normal. El factor R/ε es suficiente. La lente da un ejemplo estrictamente convexo con borrado. Para cuerpos suaves y estrictamente convexos, cada fibra queda cubierta por hasta 3^T rectas. Para el estadio se distingue el colapso de un rectángulo del borrado global en los dos primeros pasos. Veta 4 determina el horizonte exacto de esta familia.
- [EllipsoidSynchronization](QICNLeanV2/EllipsoidSynchronization.lean) da una contracción por paso de factor 1/(1 + a(L − 2R)/(bR)) bajo cotas a, b del operador y una amplitud mínima L > 2R. La distancia puede tender a cero sin anularse en ningún horizonte finito.
- [InvasivenessDualityAndNonlinearProbing](QICNLeanV2/InvasivenessDualityAndNonlinearProbing.lean) parte de reposo en equilibrio, pesos positivos, holgura y núcleo no trivial. La separación sobre la fibra importa para el error minimax y la masa condicional importa para el riesgo cuadrático. Las reversas identifican el estado reiniciado y, con la familia de consultas, los pesos canónicos. La cota esparsa limita incluso al mejor código posible.

Véanse el [prerregistro](../docs/ai-platform-outputs/research/VETA2_VETA3_2026-12-30/PRERREGISTRO_ETAPA_0.md) y el [dossier con resultados](../docs/ai-platform-outputs/research/VETA2_VETA3_2026-12-30/DOSSIER_VETA2_VETA3.md). Desde el directorio del marco, `npm run test:veta2-veta3` reproduce los controles NumPy. Para validar el kernel en serie, ejecutar `python3 -B scripts/verify-lean.py --kernel-only --packages-dir "$PACKAGES" --receipt-dir "$RECEIPTS"` con dependencias preparadas y directorio de recibos externo vacío. Luego ejecutar `QICN_VETAS_SUMMARY="$RECEIPTS/summary.json" npm run test:veta2-veta3`. Cada perfil verifica por separado las fuentes LF y CRLF y la guarda sin paquetes.

BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false · internal_synthetic_controlled_experiment

## Veta 1 · Identificación con ruido y separación temporal

[NoisyM4Identifiability](QICNLeanV2/NoisyM4Identifiability.lean) precisa cuándo una segunda diferencia aísla un peso canónico, incluyendo el contacto con el quiebre vecino. En la carga combinada con error por lectura ε, la pérdida máxima de la plantilla es 4ε/h. Dos curvas a distancia ≤2ε dan un piso de 4ε/Δ para la sonda combinada en la clase construida. Para ramas crudas se demuestra aparte un piso de ε/(2Δ).

[MultiRateSeparation](QICNLeanV2/MultiRateSeparation.lean) conserva la memoria en pausas, acota el error del rival contractivo y separa lecturas estáticas, acumuladores y un stop de umbral libre mediante reversas anidadas. Las restricciones del rival importan. Un integrador persistente reproduce una pausa.

El [prerregistro](../docs/ai-platform-outputs/research/VETA1_2026-12-31/PRERREGISTRO_ETAPA_0.md) y el [dossier](../docs/ai-platform-outputs/research/VETA1_2026-12-31/DOSSIER_VETA1.md) distinguen el ensayo sintético M3, la custodia de EMPS y las mediciones NiTi. Desde el marco, `npm run test:veta1` usa Python con NumPy y SciPy. Tras la auditoría completa de ambas bibliotecas, `QICN_VETA1_SUMMARY="$RECEIPTS/summary.json" npm run test:veta1` verifica las fuentes y los recibos. En ambos perfiles se rechazan mutaciones y se comprueba CRLF generado por Git.

## Veta 4 · Horizonte, lectura del estado inicial y amortización

- [C1WipingOutTrichotomy](QICNLeanV2/C1WipingOutTrichotomy.lean) excluye imágenes colineales de cuerpos suaves después de una traslación y proyección en Hilbert con dos direcciones independientes. El estadio con tramo plano positivo borra en tres pasos. Se acota el coste de comprimirlo horizontalmente. El disco no borra en tiempo finito.
- [DestructiveReadoutAndAmortization](QICNLeanV2/DestructiveReadoutAndAmortization.lean) identifica el riesgo minimax de lectura diferencial con ruido acotado y da una cota para el puerto acoplado. En una curva de dos stops, separa el óptimo puntual del continuo con un solo activo. La continuidad se exige al código después de seleccionar.

Desde el marco, `npm run test:veta4` ejecuta los controles sintéticos con NumPy. Tras la auditoría serial fresca, `QICN_VETA4_SUMMARY="$RECEIPTS/summary.json" npm run test:veta4` comprueba sus recibos. Véanse el [prerregistro](../docs/ai-platform-outputs/research/VETA4_2026-12-31/PRERREGISTRO_ETAPA_0.md) y el [dossier](../docs/ai-platform-outputs/research/VETA4_2026-12-31/DOSSIER_VETA4.md).

BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false

## Veta 5 · Disipación plástica y criterios temporales

- [PlasticDissipationIQC](QICNLeanV2/PlasticDissipationIQC.lean) establece la desigualdad de diferencias, la condición equivalente de Gram, una prueba FIR sobre el residuo de proyección y la cota regional óptima de Huber. La desigualdad de diferencias puede fallar entre dos trayectorias.
- [NonPassiveClosedLoopIQC](QICNLeanV2/NonPassiveClosedLoopIQC.lean) compone el balance con la planta, obtiene ganancia de energía bajo margen positivo y verifica un ejemplo no pasivo, una separación de certificados y una trayectoria divergente.

Desde el marco, `npm run test:veta5` comprueba el experimento NumPy. Con `QICN_VETA5_SUMMARY="$RECEIPTS/summary.json" npm run test:veta5` verifica la auditoría serial recién generada. [Prerregistro](../docs/ai-platform-outputs/research/VETA5_2026-12-31/PRERREGISTRO_ETAPA_0.md) y [dossier](../docs/ai-platform-outputs/research/VETA5_2026-12-31/DOSSIER_VETA5.md).

BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false

## Veta 6 · Invariancia, incrementos y control por fuerza

- [RegionalIncrementalStop](QICNLeanV2/RegionalIncrementalStop.lean) deduce el tubo por prefijos, distingue el balance entre pares de la estabilidad ordinaria y exhibe dos ciclos alcanzables con fuerza común.
- [RobustForceSynthesis](QICNLeanV2/RobustForceSynthesis.lean) aplica el criterio de Schur al resonador, acota el almacenamiento con perturbaciones persistentes y enlaza el comando nominal con la recuperación de pesos M4.

Desde el marco se ejecuta `npm run test:veta6` con NumPy y SciPy. Para verificar recibos nuevos se usa `QICN_VETA6_SUMMARY="$RECEIPTS/summary.json" npm run test:veta6`. Véanse el [prerregistro](../docs/ai-platform-outputs/research/VETA6_2027-01-01/PRERREGISTRO_ETAPA_0.md) y el [dossier](../docs/ai-platform-outputs/research/VETA6_2027-01-01/DOSSIER_VETA6.md).

BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false · internal_synthetic_controlled_experiment
