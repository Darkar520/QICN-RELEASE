# Runtime Binding Gap Map v1

## Refuerzo v2 del expediente

`evaluateMeasurements` distingue `deterministic_panel` y `stochastic_blocks`. El primero aplica el presupuesto instrumental al mínimo finito. El segundo aplica los intervalos simultáneos a la media esperada por bloque y registra los extremos como diagnósticos. Una incompatibilidad estructural de continuidad puede falsar ambos regímenes. Una brecha individual de integración queda como diagnóstico en el régimen estocástico.

`operational_panel.json` liga por ID los bloques del expediente con sus seis trayectorias e intervenciones de calibración internas. El kit contrasta los IDs con la asignación y evalúa el panel firmado. En el simulador, los mismos operadores sobre estímulos nominales definen el portador finito, con variación de cola dentro de cada fibra. El enlace entre canales y constructos externos requiere medición y revisión independientes. [Protocolo v2](../protocols/EXTERNAL_EMPIRICAL_CAMPAIGN_MINIMAL.md)

## Frente D · Measurement and admissibility contract

`scripts/lib/operational-measurements.js` evaluates the six normalized
margins `I_per`, `I_id`, `I_cont`, `I_diff`, `I_int` and `I_leg`.
The individual specifications define the observable, matching assumptions,
and falsification controls. The earlier candidate runtime fields below are
retained as an inventory of the unbound inputs.

### Freeze before scoring

| Field | Meaning |
| --- | --- |
| `dimension`, `horizon` | Frozen chart dimension and number of post-initial steps. Vectors are in the normalized unit cube. Trajectories have exactly `horizon+1` observations at aligned times. |
| `safe`, `collapse`, `nullSet` | One safe box and nonempty lists of collapse and null boxes. Their lower and upper coordinates are baseline material commitments. |
| `perturbations`, `identityAlternatives`, `continuityTrials`, `rivals` | Exact key sets for the admitted comparisons. All declared entries are included per block. Exclusions require a frozen rule and separate recorded lineage. |
| `maximumStep`, `legibility` | Maximum chart step and decoder/quantizer cuts and required bounded perturbation size. |
| `thresholds`, `instrumentRadius` | Required margin for each invariant and simultaneous deterministic calibration error for all numeric readings, in normalized chart units. |
| `independence` | `independent_blocks`. One block ID per independently initialized preparation, intervention unit or prespecified independent grouping. Arbitrary within-block serial dependence is allowed. |

The acquisition record states chart transformation, physical units, clock
and reset semantics, access and history matching, treatment assignment,
sensor uncertainty, and all exclusion decisions. A shared preparation
or temporal history cannot become two independent units just by assigning
two IDs. Groups that share histories or noise require aggregation into
their true independent unit or a new statistical model. The library checks
IDs and declared contract. Establishing the sampling assumptions requires
the acquisition and preregistration records.

### Executable block records

`evaluateMeasurements({ blocks, design, alpha })` accepts a fixed list of
records with the fields below. Each field has its own origin in the
acquisition record.

| Field | Input binding |
| --- | --- |
| `id` | Unique independent unit ID. |
| `persistence` | Frozen perturbation ID to complete trajectory. |
| `identity` | `reference`, `matched`, and `alternatives` keyed by frozen candidate IDs. |
| `continuity` | Frozen trial ID to complete `states` and typed `identityPreserved`/ `incompatible` flags from a frozen matching rule. |
| `differentiation` | `left` and `right` trajectories on matched null challenges. |
| `integration` | `observed`, `referencePrediction` and `rivalPredictions` keyed by all frozen rival IDs. |
| `legibility` | Matched trials with binary `expected` initial label, scalar `before` reading, and scalar `target` and `sham` windows. |

The estimator averages one score per block. For $n$ independent
bounded block scores in $[a,b]$, a two-sided Hoeffding interval has
radius $(b-a)\sqrt{\log(2m/\alpha)/(2n)}$. Apply the union bound over
the $m=6$ invariant scores, without independence between different
invariants of the same block. This covers the average block expectation
conditional on the fixed design, allowing distinct block distributions.
Add the maximum deterministic instrument error in score units. The
respective sensitivity factors are $1,4,2,2,4,2$ in the order of the list
above. Clipping confines the reports to the known score range. The
finite-panel minimum is reported separately with only its deterministic
instrument allowance. A lower bound strictly above the frozen floor for
both targets is required for the operational screen. An upper bound at
or below the floor defeats that scoped claim. Unresolved cases remain
inconclusive. A declared incompatibility veto or robust signed
replica/rival tie also defeats the corresponding finite-panel witness.
The outputs carry `internal_dry_run_not_external_evidence` and
`external_support_certified=false`.

The sampling unit is compatible with Paper X
`thm:independent-block-risk-intervals`. The bounded-score interval here
is distinct from that theorem's binomial inversion for risk and coverage.
Neither a panel minimum nor a confidence interval for a mean estimates an
infimum over all possible states without a separate coverage theorem.

### Material finite bridge interface

`certifyFiniteBridge({ states, epsilon, decision })` is for an exhaustive,
explicitly finite mathematical carrier. Supply each latent state's
`id`, distinct normalized `latent` vector, `observationId`, six normalized
`invariants` from their material model or instrument definitions, and
separately measured binary `target`. Supply a frozen error budget
`epsilon` per invariant and a fixed affine decision with six `weights`
and a `threshold`. Finite carriers and observation images have
discrete compact topology here. In particular H1 concerns this explicit
observation image.

For H2, enumerate all distinct latent pairs. The supremum of their
absolute coordinate differences divided by latent maximum distance is
the smallest Lipschitz constant on the carrier. Partition the states
by observed value and compute each scalar fibre's minimum and maximum.
The largest width is $\omega_i$. The midpoint gives uniform error
exactly $\omega_i/2$ in the worst fibre, achieving the lower bound
from the triangle inequality. This is Paper IX
`thm:measurable-fibre-centres` restricted to scalar observables
on the complete finite model. It permits zero Lipschitz constant for
a genuinely constant invariant. H2 checks $\omega_i\le2\varepsilon_i$
without assuming diameter controls the radius in arbitrary metric
codomains or that upper Lipschitz constants give inverse-distance bounds.

H3 checks equal-invariant fibres for target constancy and checks the
predeclared affine decision against every target. A label computed
from the tested decision does not furnish an independent target.
For H4, $\Delta^*$ is the minimum signed correct-class margin over
the entire model and $L_h=\|w\|_\infty$ is the Lipschitz constant
of the affine score in the invariant $\ell_1$ metric. Require strictly
$\Delta^*>L_h\sum_i\varepsilon_i$. Keeping losing and tied rows in
this minimum prevents winner-selection bias. Decisions at the H2
and H4 boundaries use exact dyadic arithmetic on the supplied binary64
values. `K_iExact` and `midpointExact` expose the exact ratio and real
midpoint. Numeric summaries are rounded displays. A machine midpoint can
exceed a tight error budget even when the real midpoint attains the H2
bound. A caller executing binary64 midpoints must also require
`roundedEstimatorMeetsBudget`.

An empirical study must independently establish the physical observation
map, calibration and scope of the target, and justify transfer from the
model carrier to the measured domain. The finite certificate cannot do
that. The six `I_*` keys refer to operational scores. The v31 legacy
channel IDs name a different proxy family and receive no implicit
equivalence. Historical H4 deficit $-0.45$ and the historical CN3 result
retain their original source.

Status: gap map between QICN-FRAMEWORK measurement slots and QICN-SYSTEM-style
runtime fields.  
Boundary: candidate runtime bindings are not validation. They are routing hints
for future engineering work.

| Runtime field | Classification | Measurement slot | Binding status |
|---|---|---|---|
| `metrics.pmia` | `derived_proxy` | `delta_per(S)` candidate | Partial: usable only after trace/support semantics are mapped to `I_per_spec_v1.md`. |
| `metrics.stasis_index` | `direct_signal` | `delta_cont(S)` candidate | Unbound: the continuity specification requires aligned state trajectories and a frozen compatibility rule. |
| `ticks.tick` | `direct_signal` | perturbation-panel window index | Partial: tick semantics must be frozen per preregistration. |
| `flags.io_partial` | `direct_signal` | `I_leg` noise robustness candidate | Not bound: needs noise manifest and decoder-output schema. |
| `summary.metrics.cog` | `derived_proxy` | none | Explicitly excluded as direct evidence. |
| `summary.metrics.phen` | `derived_proxy` | none | Explicitly excluded as direct evidence. |
| `summary.metrics.subj` | `derived_proxy` | none | Explicitly excluded as direct evidence. |

## Minimum Runtime Version For Valid Binding

A runtime can feed this dictionary only if it exposes:

1. versioned trace schema;
2. perturbation panel manifest;
3. frozen decoder output schema;
4. negative-control manifest;
5. run verdict and hash manifest;
6. explicit claim-boundary text stating internal support is not external validation.

Until those conditions are met, runtime fields remain candidate inputs, not
evidence-bearing measurements.
