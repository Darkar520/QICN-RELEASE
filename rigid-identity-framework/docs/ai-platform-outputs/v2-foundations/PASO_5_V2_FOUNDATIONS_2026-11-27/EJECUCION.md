# Ejecución del Paso 5 · Fundamentos v2.0

Base `ad1e793e838e9a4e8c52a67c974b93772cc4672f`. Rama `codex/paso-5-v2-foundations`. `external_support_certified=false`.

| Entrega | Evidencia y alcance |
| --- | --- |
| Etapa 0 | Comparación de hipótesis, controles, criterios de parada y SHA-256 antes de editar código |
| F1 | Manuscrito modular con δ-ISS, perturbación estacionaria en W₁ y pequeña ganancia incremental. Dos pasadas de pdfLaTeX, seis páginas, 217883 bytes, SHA-256 `fe1dc02f32bcc0ea13f516afd76473d0038aad13283ef6b2b810d4463b2324da`. |
| F2 | Intervalo bilateral de Maurer–Pontil, controles de soporte, dependencia y presupuesto, cobertura enumerada y simulada |
| F3 | `lake build QICNLeanV2` y auditoría en Lean 4.31.0 con Mathlib en `fabf563a7c95a166b8d7b6efca11c8b4dc9d911f`. Cero errores en la corrida final, cero admisiones y cero axiomas adicionales. |
| F4 | Cinco diagnósticos de banco, modelo de potencia y contrato de paso a la intervención física |

### Resultados cuantitativos

- Análogo del doble integrador. Valor propio abierto doble en 1. Lazo cerrado nilpotente. Certificado incremental ponderado con q=1/2 y ganancia de entrada 2.
- Análogo estocástico. Norma transversal q=1/2. Coeficiente W₁ de 1/2 con renovación de fase y de 1 bajo rotación determinista. Perturbación estacionaria medida 1/8, cota 3/16.
- Análogo de puerto. La planta de orden 12 queda dentro del margen certificado. El control de orden 4 con polo 0,9992 supera el umbral y es bloqueado antes del rollout. La igualdad también se bloquea. La memoria stop puede persistir en reposo.
- Escenario fijado de baja varianza, soporte de anchura 2, desviación 0,005 y margen efectivo 0,08. Para potencia de planificación 0,8, Empirical Bernstein requiere 326 bloques y Hoeffding 1.501. La relación es 4,604. Para anchura 0,2 y margen 0,08, el escenario de desviación 0,02 da 40 y 17 respectivamente. Los dos escenarios usan el mismo presupuesto bilateral 0,05/3 y decisiones predeclaradas.
- Bajo independencia, las garantías de confianza se refieren al ensayo de tamaño fijo y al presupuesto familiar. La alarma AR(1) es un control diagnóstico. Su silencio no constituye evidencia de independencia ni justifica reinterpretar la cobertura como condicional a la selección.
- Las dos simulaciones fijadas de n=80 cubrieron el valor medio en 20.000/20.000 repeticiones cada una. Para cada simulación, el límite inferior de Hoeffding al 99,9 % para la cobertura Monte Carlo fue 0,986215. La garantía analítica para todo el dominio admisible procede de Maurer–Pontil y la suma de presupuestos. Las tablas enumeradas, las 12 curvas y las 14 evaluaciones de n por curva se conservan en el recibo. [Resultados del banco](RESULTADOS_BANCO.json)

### Archivo de Paso 4A

Lectura retrospectiva de `0b8bb37ab6c726d59c28f4ab64b0b9d7b590167d` mediante `git show`. El banco coteja valores y orden de los bloques con el puente original, recalcula el radio histórico de Hoeffding con los mismos coeficientes bilaterales y aplica la misma penalización instrumental como análisis post hoc. Con n igual a 6, 9 y 17, el término de orden 1/(n−1) hace que Empirical Bernstein sea más ancho en los ocho contrastes admisibles. El bruto del contraste SISO tiene seis valores fuera de [-1,1], con extremos 1,646358 y 7,418051. Se rechaza para ese soporte. La entrada que motivó el control histórico conserva su VR −12,754986 y los polos reportados. El archivo omite las matrices ajustadas y los coeficientes del puerto. La indeterminación es estructural. Multiplicar B por una constante positiva conserva los polos y la contracción de A, mientras que escala la ganancia inducida del puerto. El radio espectral de la planta y la varianza del rollout no fijan el margen histórico.

### Gobernanza y comprobaciones

Se conservan los veredictos `INTERNAL_DIAGNOSTIC_PASS_SYNTHETIC_ONLY` (v26), `BLOCKED_MULTIPLE_GATES` (v27/v28/v30) y `BLOCKED_FOUNDATION_FIRST_GATES` (v31). El recibo de v25 sigue protegido. `cn3_erased_history=false`, H4 −0,45 y 16 `EMPIRICAL_OR_PROTOCOL_BOUNDED`.

Los tres verificadores canónicos y la cadena `verify:v1` pasaron en esta fase. El control SHA-256 previo y posterior se repite sobre la rama de trabajo. Las salidas de compilación con rutas del entorno se guardan en la copia de ejecución y se citan por hash al cerrar el expediente. La independencia de las unidades físicas, la calibración del soporte, las cotas de planta sobre incertidumbre y el dictamen de custodia quedan abiertos antes de adquirir la reserva de 4B.

La puerta `npm run verify:v2` localiza el toolchain anclado desde `lean/`. Para una copia nativa aislada se puede indicar `QICN_V2_LEAN_DIR`. Desde Windows, `QICN_V2_WSL_LEAN_DIR` indica la copia ext4, con `QICN_V2_LAKE` para el binario y, cuando corresponda, `QICN_V2_WSL_DISTRO` y `QICN_V2_WSL_USER`. Se cotejan las fuentes y fijaciones de la copia antes de compilar. La auditoría del módulo agregado exige exactamente las declaraciones enumeradas, con los axiomas estándar como lista permitida.

| Módulo | Declaraciones auditadas | Alcance |
| --- | ---: | --- |
| DeltaISS | 8 | Cota iterada, sector métrico invariante, coordenadas y cota del doble integrador |
| LureSmallGain | 17 | Clamp, traducción entre play y stop, ganancia de trayectoria, recurrencia y unicidad, cierre por pequeña ganancia, contraejemplos |
| WassersteinMarkov | 25 | Métrica dual en el simplex finito, coeficiente de Dobrushin, punto fijo y perturbación |
| EmpiricalBernstein | 9 | Monotonía, comparación estricta, segundo momento y cap muestral, composición de presupuesto, penalización |

Los 59 resultados de `#print axioms` solo contienen `propext`, `Classical.choice` y `Quot.sound`. Las advertencias finales de Lean son de estilo. La desigualdad probabilística de Maurer–Pontil está aplicada en el manuscrito con prueba de reducción. Su formalización en Lean se limita a las propiedades algebraicas pedidas.

Los primeros intentos de elaboración localizaron errores en las pruebas y una importación más amplia de la necesaria. Se corrigieron antes de la corrida final. Los logs no portables de esos intentos se conservaron fuera del árbol versionado.

| Salida conservada | SHA-256 |
| --- | --- |
| Intento inicial nativo | `547e60bcd8f3e82d70557552bd15e36fb0fe80bf57ce4572db6b72919995ee87` |
| Primer intento con Lake en ext4 | `9d8dd07bb8323fdfd43e39c1182163a7d0dded4b8a83acfbd46ecf9281cb0769` |
| Transcripción final de pdfLaTeX | `3f49dc21de9e206ccb045ede0b6fc71b0a8f5dc4d0f4e8e2350e2c42aedf872f` |
| Puerta `verify:v2` completa | `1f0a43c33bd12308430af8c801a9a7fcd897220758cbebb8109041b2420c59d2` |

[Prerregistro](PRERREGISTRO_ETAPA_0_V2.md) · [Protección de archivos](SHA256_PRE.json) · [Contrato de Paso 4B](V2_TO_PASO_4B_SPEC.md)

## Salidas crudas de los verificadores

Ejecución con QICN_GOVERNANCE_BLINDED=true. Cada comando listado devolvió código 0.

### node scripts/verify-canonical-integrity.cjs

```text
{
  "output": "_build\\canonical_hardening\\canonical_integrity_check.json",
  "artifact_role": "canonical_integrity_check",
  "checked_at": "2026-11-27T22:05:32.349Z",
  "status": "PASS",
  "checks": {
    "zip_sha256_match": true,
    "manifest_sha256_match": true,
    "canonical_pdf_count": 25,
    "index_count": 25,
    "freeze_tag_listed_in_audit": true,
    "freeze_snapshot_commit_listed_in_audit": true,
    "claim_registry_entries": 17,
    "layer_count": 6,
    "interface_count": 8,
    "non_canonical_material_physically_separated": true,
    "upstream_pin_status": "resolved"
  },
  "failures": [],
  "warnings": [],
  "provenance_notes": [
    "working_tree_not_clean_at_hardening_start"
  ]
}
```

### node scripts/verify-claim-registry.cjs

```text
{
  "output": "_build\\canonical_hardening\\claim_registry_check.json",
  "artifact_role": "claim_registry_check",
  "checked_at": "2026-11-27T22:05:34.118Z",
  "status": "PASS",
  "counts": {
    "entries": 17,
    "unique_ids": 17,
    "allowed_classes": 6
  },
  "failures": [],
  "warnings": []
}
```

### node scripts/verify-canonical-release.cjs

```text
{
  "output": "_build\\canonical_hardening\\canonical_release_check.json",
  "artifact_role": "canonical_release_check",
  "checked_at": "2026-11-27T22:05:34.989Z",
  "status": "PASS",
  "bundle": {
    "bundleDir": "_build/canonical_release_bundle_2026-11-27T22-05-34-854Z",
    "manifestPath": "_build/canonical_release_bundle_2026-11-27T22-05-34-854Z/canonical_release_manifest.json"
  },
  "failures": [],
  "warnings": []
}
```

### npm run verify:v1

```text

> qicn-rigid-identity-framework@0.0.0-fcr verify:v1
> npm run verify:release && npm run verify:v1:node && npm run verify:v1:python


> qicn-rigid-identity-framework@0.0.0-fcr verify:release
> npm run verify:all-legacy


> qicn-rigid-identity-framework@0.0.0-fcr verify:all-legacy
> node scripts/legacy/run-all-legacy-verifications.js

V35 all legacy verification: PASS; passed=6/6

> qicn-rigid-identity-framework@0.0.0-fcr verify:v1:node
> npm run verify:corpus-registry && npm run verify:macro-registry && npm run verify:prediction-registry && npm run verify:preregistration-coverage && npm run lint:nonclaims && npm run verify:campaign-schema && npm run test:front-d && npm run test:hygiene && npm run verify:hygiene


> qicn-rigid-identity-framework@0.0.0-fcr verify:corpus-registry
> node scripts/validate-corpus.js

# FCR Validation Report

- Formal entries: 952
- Macro entries: 383
- Theorem entries: 169
- Hypothesis entries: 22
- Conjecture entries: 0
- Audit-overlaid entries: 21
- False-status entries: 0
- Proved-status entries: 386
- Conditional-status entries: 410
- Heuristic-status entries: 156
- Active macro-collision entries: 0
- Active macro-collision groups: 0

## Blockers

None.

## Warnings

None.


> qicn-rigid-identity-framework@0.0.0-fcr verify:macro-registry
> node scripts/validate-macros.js

# FCR Macro Validation

- Macro entries: 383
- Canonical macro entries: 40
- Blockers: 0
- Warnings: 0

## Blockers
None.

## Warnings
None.

> qicn-rigid-identity-framework@0.0.0-fcr verify:prediction-registry
> node scripts/validate-prediction-registry.js

Validated 14 predictions, 0 errors.
Prediction canon map: 11 LaTeX rows, 1 registry extension(s).

> qicn-rigid-identity-framework@0.0.0-fcr verify:preregistration-coverage
> node scripts/validate-preregistration-coverage.js

[PASS] 14/14 predictions have preregistration coverage.
[PASS] 14 prospective protocols contain all 8 sections.

> qicn-rigid-identity-framework@0.0.0-fcr lint:nonclaims
> node scripts/lint-nonclaims.js

Non-claim lint: 0 violations.

> qicn-rigid-identity-framework@0.0.0-fcr verify:campaign-schema
> node scripts/validate-campaign-schema.js

{"schemas":2,"rejected_shape_mutations":5}

> qicn-rigid-identity-framework@0.0.0-fcr test:front-d
> node --test scripts/test-operational-measurements.js scripts/test-independent-block-inference.js scripts/test-prospective-preregistration.js scripts/test-campaign-refuerzo.js

✔ the family budget closes over the inferential permutation gate (5.7575ms)
✔ forecast scoring allows a noisy observable and a different step and feature dimension (2.0135ms)
✔ scalar ARX fits an independent drive and propagates its state beyond the stimulus (1.7049ms)
✔ binomial interval endpoints match closed forms and the middle binomial tail (8.3722ms)
✔ Paper X sharp leakage floors distinguish clean-stratum balance and label-dependent coupling (1.0457ms)
✔ the coverage and risk gate rejects abstention, guessing, and unjustified leakage budgets (5.734ms)
✔ whole-block permutation includes ties, respects strata and counts abstentions once (2.1709ms)
D1 operational measurement and finite bridge controls PASS; external_support_certified=false
✔ scripts\test-operational-measurements.js (437.4488ms)
✔ all active prediction IDs have one complete prospective protocol (24.0193ms)
✔ prospective integrity checks reject six ways to misrepresent coverage (11.6447ms)
ℹ tests 10
ℹ suites 0
ℹ pass 10
ℹ fail 0
ℹ cancelled 0
ℹ skipped 0
ℹ todo 0
ℹ duration_ms 535.7427

> qicn-rigid-identity-framework@0.0.0-fcr test:hygiene
> node scripts/verify-repo-hygiene.js --self-test

{
  "pass": true,
  "negative_controls": [
    "machine_path",
    "broken_link",
    "stale_count_or_orphan_module"
  ]
}

> qicn-rigid-identity-framework@0.0.0-fcr verify:hygiene
> node scripts/verify-repo-hygiene.js

{
  "pass": true,
  "errors": [],
  "totals": {
    "portable_files": 157,
    "link_documents": 16,
    "fcr": 952,
    "theorems": 169,
    "proved": 386,
    "lean": 75
  }
}

> qicn-rigid-identity-framework@0.0.0-fcr verify:v1:python
> npm run verify:math && npm run verify:prose && npm run verify:lean:coverage


> qicn-rigid-identity-framework@0.0.0-fcr verify:math
> python scripts/verify-math-regressions.py

check_math.py: PASS
check_regime_implementation.py: PASS
check_partitions.py: PASS
check_null.py: PASS
check_bc_met_rig.py: PASS
check_bc_ns.py: PASS
check_p1_dynamics.py: PASS
check_p2_comparators.py: PASS
check_p2_diagnostics.py: PASS
check_p2_ruptures.py: PASS
check_p2_common_support.py: PASS
check_p2_legibility.py: PASS
check_p3_memory.py: PASS
check_p3_followups.py: PASS
check_p4_bridge_adjudication.py: PASS
check_p4_p5_window_geometry.py: PASS
check_unified_tower.py: PASS
check_prefix_tower.py: PASS
check_paper1_front.py: PASS
check_tower_joint_certificate.py: PASS
check_informed_reserve.py: PASS
check_bridge_transport_burdens.py: PASS
check_campaign_front5.py: PASS
check_adjudication_front5.py: PASS
check_body_world.py: PASS
check_nonadditive_body_world.py: PASS
check_foundational_sanitation.py: PASS
check_unification.py: PASS
../OBLIGACIONES_EPISTEMOLOGICAS_2026-11-12/check_atomicity.py: PASS
../OBLIGACIONES_EPISTEMOLOGICAS_2026-11-12/check_infinite_interface.py: PASS
../RUTA3_NO_VACUIDAD_ESTABILIDAD_2026-11-12/check_wedge_stability.py: PASS
../RUTA3_NO_VACUIDAD_ESTABILIDAD_2026-11-12/check_native_subfp.py: PASS
../ETAPA1_BASECORE_PAPERS_I_III_2026-11-14/check_etapa1_foundations.py: PASS
../ETAPA2_PAPERS_IV_X_BRIDGE_MONOLITH_2026-11-14/check_etapa2_downstream.py: PASS
../FASE_CIENTIFICA_ATOMICO_PUENTE_2026-11-17/check_atomic_coupled.py: PASS
../DESEMPATE_HIBRIDO_2026-11-18/check_late_transcript.py: PASS
../FRENTE_A1_NUCLEO_MATEMATICO_2026-11-23/check_frente_a_math.py: PASS
../FRENTE_A2_CONTRATOS_Y_PRUEBAS_2026-11-23/check_frente_a2_math.py: PASS

> qicn-rigid-identity-framework@0.0.0-fcr verify:prose
> python scripts/verify-prose-sync.py

{
  "passed": true,
  "units": [
    {
      "source": "basecore/BASECORE.tex",
      "labels": 169
    },
    {
      "source": "paper1/main.tex",
      "labels": 74
    },
    {
      "source": "paper10_external_adjudication/main.tex",
      "labels": 10
    },
    {
      "source": "paper2/main.tex",
      "labels": 48
    },
    {
      "source": "paper3/main.tex",
      "labels": 36
    },
    {
      "source": "paper4/main.tex",
      "labels": 7
    },
    {
      "source": "paper5_operational_consciousness/main.tex",
      "labels": 115
    },
    {
      "source": "paper6_predictions_falsation/main.tex",
      "labels": 12
    },
    {
      "source": "paper7_operational_life_subjecthood/main.tex",
      "labels": 30
    },
    {
      "source": "paper8_first_person_subjectivity/main.tex",
      "labels": 38
    },
    {
      "source": "paper9_phenomenal_bridge_organization/main.tex",
      "labels": 47
    },
    {
      "source": "paper_bridge_operational_subjecthood/main.tex",
      "labels": 61
    }
  ],
  "errors": [],
  "manual_reference_review": [],
  "scope": "Encoding, stale assertion snippets, local refs and interpretation sections only; mathematical review remains required.",
  "external_support_certified": false
}

> qicn-rigid-identity-framework@0.0.0-fcr verify:lean:coverage
> python scripts/verify-lean-coverage.py

{
  "passed": true,
  "targets": 462,
  "counts": {
    "EXACT_MATCH": 41,
    "FINITE_OR_PARTIAL_KERNEL": 62,
    "PENDING_MATHLIB": 343,
    "EMPIRICAL_OR_PROTOCOL_BOUNDED": 16
  },
  "public_lean_declarations": 925,
  "scope": "ID/hash/symbol bookkeeping; semantic fidelity requires mathematical review",
  "external_support_certified": false
}
```

### npm run verify:v2

```text

> qicn-rigid-identity-framework@0.0.0-fcr verify:v2
> node scripts/v2/verify-v2.cjs

{
  "schema": "qicn.paso5.v2.validation.v1",
  "external_support_certified": false,
  "double_integrator": {
    "classification": "SYNTHETIC_ANALOGUE",
    "open_eigenvalues": [
      1,
      1
    ],
    "closed_eigenvalues": [
      0,
      0
    ],
    "weighted_contraction": "1/2",
    "input_gain": "2",
    "observed_worst_fraction_of_bound": "13/17"
  },
  "oscillator": {
    "classification": "SYNTHETIC_ANALOGUE",
    "period": 4,
    "transverse_contraction": "1/2",
    "q_W": "1/2",
    "q_W_deterministic_phase": "1",
    "row_defect_W1": "3/32",
    "stationary_W1": "1/8",
    "stationary_bound": "3/16"
  },
  "closed_loop_gain": {
    "classification": "SYNTHETIC_ANALOGUE",
    "permitted": {
      "approved": true,
      "reason": "STRICT_MARGIN",
      "power": 1,
      "q_power": "1/2",
      "finite_impulse_sum": "65328059/32768000",
      "omitted_tail_bound": "25611/3276800",
      "gamma_G_upper": "65584169/32768000",
      "L_phi_upper": "1/8",
      "gain_product_upper": "65584169/262144000",
      "margin_lower": "196559831/262144000",
      "scope": "INCREMENTAL_PEAK_GAIN_WITH_EXPLICIT_INITIAL_MEMORY"
    },
    "excessive": {
      "approved": false,
      "reason": "SMALL_GAIN_MARGIN_VIOLATED",
      "power": 1,
      "q_power": "1249/1250",
      "finite_impulse_sum": "77910505840619265645087327/9765625000000000000000000",
      "omitted_tail_bound": "6064565119142611891225307899/4882812500000000000000000",
      "gamma_G_upper": "40960031857/32768000",
      "L_phi_upper": "1/50",
      "gain_product_upper": "40960031857/1638400000",
      "margin_lower": "-39321631857/1638400000",
      "scope": "INCREMENTAL_PEAK_GAIN_WITH_EXPLICIT_INITIAL_MEMORY"
    },
    "equality": {
      "approved": false,
      "reason": "SMALL_GAIN_MARGIN_VIOLATED",
      "power": 1,
      "q_power": "0",
      "finite_impulse_sum": "1",
      "omitted_tail_bound": "0",
      "gamma_G_upper": "1",
      "L_phi_upper": "1",
      "gain_product_upper": "1",
      "margin_lower": "0",
      "scope": "INCREMENTAL_PEAK_GAIN_WITH_EXPLICIT_INITIAL_MEMORY"
    },
    "memory_persistence": [
      "-1/2",
      "1/2"
    ]
  },
  "statistical_validation": {
    "binomial_coverage": [
      {
        "n": 6,
        "symmetric_deviation": 0.0,
        "eb_coverage": 1.0,
        "hoeffding_coverage": 1.0,
        "maximum_variance_neighborhood_mass": 0.0
      },
      {
        "n": 6,
        "symmetric_deviation": 0.005,
        "eb_coverage": 1.0,
        "hoeffding_coverage": 1.0,
        "maximum_variance_neighborhood_mass": 0.0
      },
      {
        "n": 6,
        "symmetric_deviation": 1.0,
        "eb_coverage": 1.0,
        "hoeffding_coverage": 1.0,
        "maximum_variance_neighborhood_mass": 0.78125
      },
      {
        "n": 9,
        "symmetric_deviation": 0.0,
        "eb_coverage": 1.0,
        "hoeffding_coverage": 1.0,
        "maximum_variance_neighborhood_mass": 0.0
      },
      {
        "n": 9,
        "symmetric_deviation": 0.005,
        "eb_coverage": 1.0,
        "hoeffding_coverage": 1.0,
        "maximum_variance_neighborhood_mass": 0.0
      },
      {
        "n": 9,
        "symmetric_deviation": 1.0,
        "eb_coverage": 1.0,
        "hoeffding_coverage": 1.0,
        "maximum_variance_neighborhood_mass": 0.8203125
      },
      {
        "n": 17,
        "symmetric_deviation": 0.0,
        "eb_coverage": 1.0,
        "hoeffding_coverage": 1.0,
        "maximum_variance_neighborhood_mass": 0.0
      },
      {
        "n": 17,
        "symmetric_deviation": 0.005,
        "eb_coverage": 1.0,
        "hoeffding_coverage": 1.0,
        "maximum_variance_neighborhood_mass": 0.0
      },
      {
        "n": 17,
        "symmetric_deviation": 1.0,
        "eb_coverage": 1.0,
        "hoeffding_coverage": 0.997650146484375,
        "maximum_variance_neighborhood_mass": 0.667694091796875
      },
      {
        "n": 40,
        "symmetric_deviation": 0.0,
        "eb_coverage": 1.0,
        "hoeffding_coverage": 1.0,
        "maximum_variance_neighborhood_mass": 0.0
      },
      {
        "n": 40,
        "symmetric_deviation": 0.005,
        "eb_coverage": 1.0,
        "hoeffding_coverage": 1.0,
        "maximum_variance_neighborhood_mass": 0.0
      },
      {
        "n": 40,
        "symmetric_deviation": 1.0,
        "eb_coverage": 0.9999999985066097,
        "hoeffding_coverage": 0.9977785662267706,
        "maximum_variance_neighborhood_mass": 0.7318127489452309
      },
      {
        "n": 80,
        "symmetric_deviation": 0.0,
        "eb_coverage": 1.0,
        "hoeffding_coverage": 1.0,
        "maximum_variance_neighborhood_mass": 0.0
      },
      {
        "n": 80,
        "symmetric_deviation": 0.005,
        "eb_coverage": 1.0,
        "hoeffding_coverage": 1.0,
        "maximum_variance_neighborhood_mass": 0.0
      },
      {
        "n": 80,
        "symmetric_deviation": 1.0,
        "eb_coverage": 0.9999999858853316,
        "hoeffding_coverage": 0.9976754587119113,
        "maximum_variance_neighborhood_mass": 0.685693420136063
      },
      {
        "n": 160,
        "symmetric_deviation": 0.0,
        "eb_coverage": 1.0,
        "hoeffding_coverage": 1.0,
        "maximum_variance_neighborhood_mass": 0.0
      },
      {
        "n": 160,
        "symmetric_deviation": 0.005,
        "eb_coverage": 1.0,
        "hoeffding_coverage": 1.0,
        "maximum_variance_neighborhood_mass": 0.0
      },
      {
        "n": 160,
        "symmetric_deviation": 1.0,
        "eb_coverage": 0.9999998123088482,
        "hoeffding_coverage": 0.9980462719659356,
        "maximum_variance_neighborhood_mass": 0.6959401222845889
      },
      {
        "n": 320,
        "symmetric_deviation": 0.0,
        "eb_coverage": 1.0,
        "hoeffding_coverage": 1.0,
        "maximum_variance_neighborhood_mass": 0.0
      },
      {
        "n": 320,
        "symmetric_deviation": 0.005,
        "eb_coverage": 1.0,
        "hoeffding_coverage": 1.0,
        "maximum_variance_neighborhood_mass": 0.0
      },
      {
        "n": 320,
        "symmetric_deviation": 1.0,
        "eb_coverage": 0.9999969178696195,
        "hoeffding_coverage": 0.9979399369358879,
        "maximum_variance_neighborhood_mass": 0.6580421294508588
      },
      {
        "n": 1000,
        "symmetric_deviation": 0.0,
        "eb_coverage": 1.0,
        "hoeffding_coverage": 1.0,
        "maximum_variance_neighborhood_mass": 0.0
      },
      {
        "n": 1000,
        "symmetric_deviation": 0.005,
        "eb_coverage": 1.0,
        "hoeffding_coverage": 1.0,
        "maximum_variance_neighborhood_mass": 0.0
      },
      {
        "n": 1000,
        "symmetric_deviation": 1.0,
        "eb_coverage": 0.999955863817409,
        "hoeffding_coverage": 0.9978562999021526,
        "maximum_variance_neighborhood_mass": 0.6730633175684045
      }
    ],
    "coverage_simulations": [
      {
        "seed": 271828,
        "independent_draws": 20000,
        "blocks_per_draw": 80,
        "symmetric_deviation": 0.005,
        "successful_intervals": 20000,
        "observed_eb_coverage": 1.0,
        "mc_hoeffding_lower_99_9pct": 0.9862151328809976
      },
      {
        "seed": 271828,
        "independent_draws": 20000,
        "blocks_per_draw": 80,
        "symmetric_deviation": 1.0,
        "successful_intervals": 20000,
        "observed_eb_coverage": 1.0,
        "mc_hoeffding_lower_99_9pct": 0.9862151328809976
      }
    ],
    "controls": [
      "ar1",
      "missing_design",
      "alpha",
      "support"
    ],
    "low_variance_reduction": {
      "eb_n": 326,
      "hoeffding_n": 1501,
      "factor": 4.604294478527607
    }
  },
  "historical_diagnostics": {
    "classification": "POST_HOC_DIAGNOSTIC_ONLY",
    "commit": "0b8bb37ab6c726d59c28f4ab64b0b9d7b590167d",
    "campaigns": [
      {
        "campaign": "PASO_4A_1_CUBESPEC_FSM_2026-11-27",
        "input": {
          "path": "rigid-identity-framework/docs/ai-platform-outputs/external-campaigns/PASO_4A_1_CUBESPEC_FSM_2026-11-27/INFERENCE_NODE_INPUT_4A_1.json",
          "sha256": "9fc5dcb0cc0fda6493522775a3682a98b8ebea26d270969f056bf6435f8c3ab8"
        },
        "report": {
          "path": "rigid-identity-framework/docs/ai-platform-outputs/external-campaigns/PASO_4A_1_CUBESPEC_FSM_2026-11-27/RESULTADOS_4A_1_CUBESPEC_FSM.json",
          "sha256": "782566501b5ad54361e3e529b3dda8e7c13ff07b485b7aba500f579fee3a981d"
        },
        "contrasts": [
          {
            "id": "H1_I_int_vs_best_bipartition",
            "n": 9,
            "support": [
              -1.0,
              1.0
            ],
            "block_ids": [
              "100mV_R1",
              "100mV_R2",
              "100mV_R3",
              "200mV_R1",
              "200mV_R2",
              "200mV_R3",
              "300mV_R1",
              "300mV_R2",
              "300mV_R3"
            ],
            "archive_sign_flip_p": 0.001953125,
            "archive_raw_verdict": "SUPPORTS_WITHIN_BENCHMARK_SCOPE_EXACT_SIGN_HOEFFDING_UNDERPOWERED",
            "archive_hoeffding_radius": 1.011618086256764,
            "mean": 0.5651133553977203,
            "variance": 0.0015073497166159567,
            "radius_bernstein": 3.13281302354496,
            "radius_hoeffding": 1.0116180862567643,
            "instrumental_penalty": 0.03408586106153395,
            "lower_bernstein": -2.6017855292087733,
            "upper_bernstein": 3.732012240004214,
            "lower_hoeffding": -0.4805905919205779,
            "upper_hoeffding": 1.6108173027160186,
            "interval_status": "POST_HOC_DIAGNOSTIC_ONLY"
          },
          {
            "id": "H2a_nonlinear_vs_linear_pooled",
            "n": 9,
            "support": [
              -1.0,
              1.0
            ],
            "block_ids": [
              "100mV_R1",
              "100mV_R2",
              "100mV_R3",
              "200mV_R1",
              "200mV_R2",
              "200mV_R3",
              "300mV_R1",
              "300mV_R2",
              "300mV_R3"
            ],
            "archive_sign_flip_p": 0.001953125,
            "archive_raw_verdict": "SUPPORTS_WITHIN_BENCHMARK_SCOPE_EXACT_SIGN_HOEFFDING_UNDERPOWERED",
            "archive_hoeffding_radius": 1.0427370243141496,
            "mean": 0.04868162014166558,
            "variance": 0.0018540981728342734,
            "radius_bernstein": 3.306474183003437,
            "radius_hoeffding": 1.0427370243141496,
            "instrumental_penalty": 0.03408586106153395,
            "lower_bernstein": -3.291878423923305,
            "upper_bernstein": 3.3892416642066365,
            "lower_hoeffding": -1.028141265234018,
            "upper_hoeffding": 1.1255045055173492,
            "interval_status": "POST_HOC_DIAGNOSTIC_ONLY"
          },
          {
            "id": "H2b_nonlinear_vs_linear_balanced",
            "n": 9,
            "support": [
              -1.0,
              1.0
            ],
            "block_ids": [
              "100mV_R1",
              "100mV_R2",
              "100mV_R3",
              "200mV_R1",
              "200mV_R2",
              "200mV_R3",
              "300mV_R1",
              "300mV_R2",
              "300mV_R3"
            ],
            "archive_sign_flip_p": 0.037109375,
            "archive_raw_verdict": "INCONCLUSIVE_UNDERPOWERED_OR_NOISE_BOUNDED",
            "archive_hoeffding_radius": 1.0427370243141496,
            "mean": 0.03634800962297899,
            "variance": 0.0025565250067620497,
            "radius_bernstein": 3.314833493760726,
            "radius_hoeffding": 1.0427370243141496,
            "instrumental_penalty": 0.03408586106153395,
            "lower_bernstein": -3.3125713451992804,
            "upper_bernstein": 3.3852673644452387,
            "lower_hoeffding": -1.0404748757527047,
            "upper_hoeffding": 1.1131708949986625,
            "interval_status": "POST_HOC_DIAGNOSTIC_ONLY"
          }
        ]
      },
      {
        "campaign": "PASO_4A_2_KUKA_KR300_2026-11-27",
        "input": {
          "path": "rigid-identity-framework/docs/ai-platform-outputs/external-campaigns/PASO_4A_2_KUKA_KR300_2026-11-27/INFERENCE_NODE_INPUT_4A_2.json",
          "sha256": "d6b2d9ad5524a27f6bdf2cee62ea8eaaa225219ea2bd812cb95a8a328d7a0ed7"
        },
        "report": {
          "path": "rigid-identity-framework/docs/ai-platform-outputs/external-campaigns/PASO_4A_2_KUKA_KR300_2026-11-27/RESULTADOS_4A_2_KUKA_KR300.json",
          "sha256": "ee90d07a490ac07c9ca540be014146c5303a0f692c0d46f3b4f485e50bce15ee"
        },
        "contrasts": [
          {
            "id": "H1a_I_int_vs_BASE_WRIST",
            "n": 17,
            "support": [
              -1.0,
              1.0
            ],
            "block_ids": [
              "ARCHIVE_PAIR_01_R36_39",
              "ARCHIVE_PAIR_02_R37_40",
              "ARCHIVE_PAIR_03_R38_41",
              "ARCHIVE_PAIR_04_R42_45",
              "ARCHIVE_PAIR_05_R43_46",
              "ARCHIVE_PAIR_06_R44_47",
              "ARCHIVE_PAIR_07_R48_51",
              "ARCHIVE_PAIR_08_R49_52",
              "ARCHIVE_PAIR_09_R50_53",
              "ARCHIVE_PAIR_10_R54_57",
              "ARCHIVE_PAIR_11_R55_58",
              "ARCHIVE_PAIR_12_R56_59",
              "ARCHIVE_PAIR_13_R60_63",
              "ARCHIVE_PAIR_14_R61_64",
              "OFFICIAL_TEST_PAIR_01_R0_3",
              "OFFICIAL_TEST_PAIR_02_R1_4",
              "OFFICIAL_TEST_PAIR_03_R2_5"
            ],
            "archive_sign_flip_p": 7.62939453125e-06,
            "archive_raw_verdict": "INCONCLUSIVE_UNDERPOWERED_OR_NOISE_BOUNDED",
            "archive_hoeffding_radius": 0.7587026278216746,
            "mean": 0.018749949139988568,
            "variance": 0.00017974830515376502,
            "radius_bernstein": 1.6401184308062329,
            "radius_hoeffding": 0.7587026278216746,
            "instrumental_penalty": 0.09353180065754459,
            "lower_bernstein": -1.7149002823237889,
            "upper_bernstein": 1.752400180603766,
            "lower_hoeffding": -0.8334844793392306,
            "upper_hoeffding": 0.8709843776192079,
            "interval_status": "POST_HOC_DIAGNOSTIC_ONLY"
          },
          {
            "id": "H1b_I_int_vs_CHAIN_CUTS_MIN",
            "n": 17,
            "support": [
              -1.0,
              1.0
            ],
            "block_ids": [
              "ARCHIVE_PAIR_01_R36_39",
              "ARCHIVE_PAIR_02_R37_40",
              "ARCHIVE_PAIR_03_R38_41",
              "ARCHIVE_PAIR_04_R42_45",
              "ARCHIVE_PAIR_05_R43_46",
              "ARCHIVE_PAIR_06_R44_47",
              "ARCHIVE_PAIR_07_R48_51",
              "ARCHIVE_PAIR_08_R49_52",
              "ARCHIVE_PAIR_09_R50_53",
              "ARCHIVE_PAIR_10_R54_57",
              "ARCHIVE_PAIR_11_R55_58",
              "ARCHIVE_PAIR_12_R56_59",
              "ARCHIVE_PAIR_13_R60_63",
              "ARCHIVE_PAIR_14_R61_64",
              "OFFICIAL_TEST_PAIR_01_R0_3",
              "OFFICIAL_TEST_PAIR_02_R1_4",
              "OFFICIAL_TEST_PAIR_03_R2_5"
            ],
            "archive_sign_flip_p": 7.62939453125e-06,
            "archive_raw_verdict": "SUPPORTS_WITHIN_BENCHMARK_SCOPE_EXACT_SIGN_HOEFFDING_UNDERPOWERED",
            "archive_hoeffding_radius": 0.7587026278216746,
            "mean": 0.12954811435822508,
            "variance": 0.0002579285482464533,
            "radius_bernstein": 1.6422692279113154,
            "radius_hoeffding": 0.7587026278216746,
            "instrumental_penalty": 0.09353180065754459,
            "lower_bernstein": -1.6062529142106348,
            "upper_bernstein": 1.865349142927085,
            "lower_hoeffding": -0.7226863141209942,
            "upper_hoeffding": 0.9817825428374444,
            "interval_status": "POST_HOC_DIAGNOSTIC_ONLY"
          },
          {
            "id": "H2_nonlinear_vs_linear_coupled",
            "n": 17,
            "support": [
              -1.0,
              1.0
            ],
            "block_ids": [
              "ARCHIVE_PAIR_01_R36_39",
              "ARCHIVE_PAIR_02_R37_40",
              "ARCHIVE_PAIR_03_R38_41",
              "ARCHIVE_PAIR_04_R42_45",
              "ARCHIVE_PAIR_05_R43_46",
              "ARCHIVE_PAIR_06_R44_47",
              "ARCHIVE_PAIR_07_R48_51",
              "ARCHIVE_PAIR_08_R49_52",
              "ARCHIVE_PAIR_09_R50_53",
              "ARCHIVE_PAIR_10_R54_57",
              "ARCHIVE_PAIR_11_R55_58",
              "ARCHIVE_PAIR_12_R56_59",
              "ARCHIVE_PAIR_13_R60_63",
              "ARCHIVE_PAIR_14_R61_64",
              "OFFICIAL_TEST_PAIR_01_R0_3",
              "OFFICIAL_TEST_PAIR_02_R1_4",
              "OFFICIAL_TEST_PAIR_03_R2_5"
            ],
            "archive_sign_flip_p": 7.62939453125e-06,
            "archive_raw_verdict": "SUPPORTS_WITHIN_BENCHMARK_SCOPE_EXACT_SIGN_HOEFFDING_UNDERPOWERED",
            "archive_hoeffding_radius": 0.7360602745450299,
            "mean": 0.21196973153857632,
            "variance": 0.0016842501036107025,
            "radius_bernstein": 1.57774389341779,
            "radius_hoeffding": 0.73606027454503,
            "instrumental_penalty": 0.09353180065754459,
            "lower_bernstein": -1.4593059625367584,
            "upper_bernstein": 1.8832454256139108,
            "lower_hoeffding": -0.6176223436639983,
            "upper_hoeffding": 1.041561806741151,
            "interval_status": "POST_HOC_DIAGNOSTIC_ONLY"
          }
        ]
      },
      {
        "campaign": "PASO_4A_3_F16_GVT_2026-11-27",
        "input": {
          "path": "rigid-identity-framework/docs/ai-platform-outputs/external-campaigns/PASO_4A_3_F16_GVT_2026-11-27/INFERENCE_NODE_INPUT_4A_3.json",
          "sha256": "403e5de1c532e3aad9ee71c9e2d55e56c929ba4a729ed80505a00e4170d51fa5"
        },
        "report": {
          "path": "rigid-identity-framework/docs/ai-platform-outputs/external-campaigns/PASO_4A_3_F16_GVT_2026-11-27/RESULTADOS_4A_3_F16_GVT.json",
          "sha256": "fa06067100a28be06debd929afc461c88a37dac83aaaa2a0ce4a089042d12374"
        },
        "contrasts": [
          {
            "id": "H2a_nonlinear_vs_linear_pooled",
            "n": 6,
            "support": [
              -1.0,
              1.0
            ],
            "block_ids": [
              "FullMSine_L2_Val",
              "FullMSine_L4_Val",
              "FullMSine_L6_Val",
              "SineSw_L2_Val",
              "SineSw_L4_Val",
              "SineSw_L6_Val"
            ],
            "archive_sign_flip_p": 0.015625,
            "archive_raw_verdict": "SUPPORTS_WITHIN_BENCHMARK_SCOPE_EXACT_SIGN_HOEFFDING_UNDERPOWERED",
            "archive_hoeffding_radius": 1.260646542517749,
            "mean": 0.12262478758033674,
            "variance": 0.00926435490436993,
            "radius_bernstein": 5.226640885294589,
            "radius_hoeffding": 1.260646542517749,
            "instrumental_penalty": 0.057608768555986636,
            "lower_bernstein": -5.161624866270239,
            "upper_bernstein": 5.406874441430913,
            "lower_hoeffding": -1.195630523493399,
            "upper_hoeffding": 1.4408800986540726,
            "interval_status": "POST_HOC_DIAGNOSTIC_ONLY"
          },
          {
            "id": "H2b_nonlinear_vs_linear_balanced",
            "n": 6,
            "support": [
              -1.0,
              1.0
            ],
            "block_ids": [
              "FullMSine_L2_Val",
              "FullMSine_L4_Val",
              "FullMSine_L6_Val",
              "SineSw_L2_Val",
              "SineSw_L4_Val",
              "SineSw_L6_Val"
            ],
            "archive_sign_flip_p": 0.015625,
            "archive_raw_verdict": "SUPPORTS_WITHIN_BENCHMARK_SCOPE_EXACT_SIGN_HOEFFDING_UNDERPOWERED",
            "archive_hoeffding_radius": 1.260646542517749,
            "mean": 0.12055539353714835,
            "variance": 0.002571247236345157,
            "radius_bernstein": 5.165193895070403,
            "radius_hoeffding": 1.260646542517749,
            "instrumental_penalty": 0.057608768555986636,
            "lower_bernstein": -5.102247270089242,
            "upper_bernstein": 5.343358057163538,
            "lower_hoeffding": -1.1976999175365874,
            "upper_hoeffding": 1.4388107046108842,
            "interval_status": "POST_HOC_DIAGNOSTIC_ONLY"
          },
          {
            "id": "H1_coupled_sensors_vs_independent_siso",
            "n": 6,
            "support": [
              -1.0,
              1.0
            ],
            "block_ids": [
              "FullMSine_L2_Val",
              "FullMSine_L4_Val",
              "FullMSine_L6_Val",
              "SineSw_L2_Val",
              "SineSw_L4_Val",
              "SineSw_L6_Val"
            ],
            "archive_sign_flip_p": 0.015625,
            "archive_raw_verdict": "SUPPORTS_WITHIN_BENCHMARK_SCOPE_EXACT_SIGN_HOEFFDING_UNDERPOWERED",
            "archive_hoeffding_radius": 1.2686362411795198,
            "interval_status": "REJECTED_SUPPORT",
            "raw_range": [
              1.6463584687247212,
              7.418050841514499
            ],
            "bounded_comparator_clipped_blocks": 6
          }
        ],
        "original_port_certificate": "UNAVAILABLE_FROZEN_COEFFICIENTS",
        "original_siso_backbone_diagnostics": [
          {
            "nx": 4,
            "rho": "0.9991999999999986",
            "strictly_contractive": true,
            "q_lyapunov": "0.9999950249650587",
            "lyapunov_cond": "554.9926548420921",
            "lyapunov_residual_rel": "1.4484609738002541E-16"
          },
          {
            "nx": 4,
            "rho": "0.9988918369653412",
            "strictly_contractive": true,
            "q_lyapunov": "0.999994315908105",
            "lyapunov_cond": "457.88333803416384",
            "lyapunov_residual_rel": "1.7269240359886972E-16"
          },
          {
            "nx": 4,
            "rho": "0.99900663559058",
            "strictly_contractive": true,
            "q_lyapunov": "0.9999953650351747",
            "lyapunov_cond": "514.6822396434779",
            "lyapunov_residual_rel": "1.3826680115479875E-16"
          }
        ],
        "original_siso_variance_ratio": "-12.754986229456115"
      }
    ]
  },
  "prospective_curves": {
    "classification": "PROSPECTIVE_TWO_POINT_SCENARIOS",
    "method_order": [
      "EB",
      "Hoeffding"
    ],
    "alpha": 0.016666666666666666,
    "rows": [
      {
        "support_width": 0.2,
        "deviation": 0.005,
        "effective_margin": 0.04,
        "n_min_power_80pct": [
          70,
          62
        ],
        "n_min_power_90pct": [
          70,
          63
        ],
        "power_by_n": {
          "20": [
            0.0,
            0.0
          ],
          "40": [
            0.0,
            0.0
          ],
          "60": [
            3.126925801621994e-14,
            0.5512890865042848
          ],
          "80": [
            1.0,
            1.0
          ],
          "120": [
            1.0,
            1.0
          ],
          "160": [
            1.0,
            1.0
          ],
          "240": [
            1.0,
            1.0
          ],
          "320": [
            1.0,
            1.0
          ],
          "480": [
            1.0,
            1.0
          ],
          "640": [
            1.0,
            1.0
          ],
          "1000": [
            1.0,
            1.0
          ],
          "1600": [
            1.0,
            1.0
          ],
          "3200": [
            1.0,
            1.0
          ],
          "6400": [
            1.0,
            1.0
          ]
        }
      },
      {
        "support_width": 0.2,
        "deviation": 0.005,
        "effective_margin": 0.08,
        "n_min_power_80pct": [
          35,
          16
        ],
        "n_min_power_90pct": [
          35,
          16
        ],
        "power_by_n": {
          "20": [
            0.0,
            1.0
          ],
          "40": [
            1.0,
            1.0
          ],
          "60": [
            1.0,
            1.0
          ],
          "80": [
            1.0,
            1.0
          ],
          "120": [
            1.0,
            1.0
          ],
          "160": [
            1.0,
            1.0
          ],
          "240": [
            1.0,
            1.0
          ],
          "320": [
            1.0,
            1.0
          ],
          "480": [
            1.0,
            1.0
          ],
          "640": [
            1.0,
            1.0
          ],
          "1000": [
            1.0,
            1.0
          ],
          "1600": [
            1.0,
            1.0
          ],
          "3200": [
            1.0,
            1.0
          ],
          "6400": [
            1.0,
            1.0
          ]
        }
      },
      {
        "support_width": 0.2,
        "deviation": 0.005,
        "effective_margin": 0.12,
        "n_min_power_80pct": [
          24,
          7
        ],
        "n_min_power_90pct": [
          24,
          7
        ],
        "power_by_n": {
          "20": [
            0.0,
            1.0
          ],
          "40": [
            1.0,
            1.0
          ],
          "60": [
            1.0,
            1.0
          ],
          "80": [
            1.0,
            1.0
          ],
          "120": [
            1.0,
            1.0
          ],
          "160": [
            1.0,
            1.0
          ],
          "240": [
            1.0,
            1.0
          ],
          "320": [
            1.0,
            1.0
          ],
          "480": [
            1.0,
            1.0
          ],
          "640": [
            1.0,
            1.0
          ],
          "1000": [
            1.0,
            1.0
          ],
          "1600": [
            1.0,
            1.0
          ],
          "3200": [
            1.0,
            1.0
          ],
          "6400": [
            1.0,
            1.0
          ]
        }
      },
      {
        "support_width": 0.2,
        "deviation": 0.02,
        "effective_margin": 0.04,
        "n_min_power_80pct": [
          84,
          66
        ],
        "n_min_power_90pct": [
          86,
          70
        ],
        "power_by_n": {
          "20": [
            0.0,
            0.0
          ],
          "40": [
            0.0,
            0.003213288047845707
          ],
          "60": [
            2.1118522811339895e-05,
            0.5512890865042848
          ],
          "80": [
            0.5444639393869537,
            0.990841951241542
          ],
          "120": [
            0.9999999999999998,
            0.9999999999891888
          ],
          "160": [
            1.0,
            1.0
          ],
          "240": [
            1.0,
            1.0
          ],
          "320": [
            1.0,
            1.0
          ],
          "480": [
            1.0,
            1.0
          ],
          "640": [
            1.0,
            1.0
          ],
          "1000": [
            1.0,
            1.0
          ],
          "1600": [
            1.0,
            1.0
          ],
          "3200": [
            1.0,
            1.0
          ],
          "6400": [
            1.0,
            1.0
          ]
        }
      },
      {
        "support_width": 0.2,
        "deviation": 0.02,
        "effective_margin": 0.08,
        "n_min_power_80pct": [
          40,
          17
        ],
        "n_min_power_90pct": [
          40,
          18
        ],
        "power_by_n": {
          "20": [
            0.0,
            0.994091033935547
          ],
          "40": [
            0.923070027918584,
            1.0
          ],
          "60": [
            1.0,
            1.0
          ],
          "80": [
            1.0,
            1.0
          ],
          "120": [
            1.0,
            1.0
          ],
          "160": [
            1.0,
            1.0
          ],
          "240": [
            1.0,
            1.0
          ],
          "320": [
            1.0,
            1.0
          ],
          "480": [
            1.0,
            1.0
          ],
          "640": [
            1.0,
            1.0
          ],
          "1000": [
            1.0,
            1.0
          ],
          "1600": [
            1.0,
            1.0
          ],
          "3200": [
            1.0,
            1.0
          ],
          "6400": [
            1.0,
            1.0
          ]
        }
      },
      {
        "support_width": 0.2,
        "deviation": 0.02,
        "effective_margin": 0.12,
        "n_min_power_80pct": [
          26,
          8
        ],
        "n_min_power_90pct": [
          26,
          8
        ],
        "power_by_n": {
          "20": [
            9.536743164062499e-07,
            1.0
          ],
          "40": [
            1.0,
            1.0
          ],
          "60": [
            1.0,
            1.0
          ],
          "80": [
            1.0,
            1.0
          ],
          "120": [
            1.0,
            1.0
          ],
          "160": [
            1.0,
            1.0
          ],
          "240": [
            1.0,
            1.0
          ],
          "320": [
            1.0,
            1.0
          ],
          "480": [
            1.0,
            1.0
          ],
          "640": [
            1.0,
            1.0
          ],
          "1000": [
            1.0,
            1.0
          ],
          "1600": [
            1.0,
            1.0
          ],
          "3200": [
            1.0,
            1.0
          ],
          "6400": [
            1.0,
            1.0
          ]
        }
      },
      {
        "support_width": 2.0,
        "deviation": 0.005,
        "effective_margin": 0.04,
        "n_min_power_80pct": [
          654,
          6001
        ],
        "n_min_power_90pct": [
          656,
          6010
        ],
        "power_by_n": {
          "20": [
            0.0,
            0.0
          ],
          "40": [
            0.0,
            0.0
          ],
          "60": [
            0.0,
            0.0
          ],
          "80": [
            0.0,
            0.0
          ],
          "120": [
            0.0,
            0.0
          ],
          "160": [
            0.0,
            0.0
          ],
          "240": [
            0.0,
            0.0
          ],
          "320": [
            0.0,
            0.0
          ],
          "480": [
            0.0,
            0.0
          ],
          "640": [
            0.00028673909430508636,
            0.0
          ],
          "1000": [
            1.0,
            0.0
          ],
          "1600": [
            1.0,
            0.0
          ],
          "3200": [
            1.0,
            0.0
          ],
          "6400": [
            1.0,
            1.0
          ]
        }
      },
      {
        "support_width": 2.0,
        "deviation": 0.005,
        "effective_margin": 0.08,
        "n_min_power_80pct": [
          326,
          1501
        ],
        "n_min_power_90pct": [
          326,
          1503
        ],
        "power_by_n": {
          "20": [
            0.0,
            0.0
          ],
          "40": [
            0.0,
            0.0
          ],
          "60": [
            0.0,
            0.0
          ],
          "80": [
            0.0,
            0.0
          ],
          "120": [
            0.0,
            0.0
          ],
          "160": [
            0.0,
            0.0
          ],
          "240": [
            0.0,
            0.0
          ],
          "320": [
            5.410671775414486e-05,
            0.0
          ],
          "480": [
            1.0,
            0.0
          ],
          "640": [
            1.0,
            0.0
          ],
          "1000": [
            1.0,
            0.0
          ],
          "1600": [
            1.0,
            1.0
          ],
          "3200": [
            1.0,
            1.0
          ],
          "6400": [
            1.0,
            1.0
          ]
        }
      },
      {
        "support_width": 2.0,
        "deviation": 0.005,
        "effective_margin": 0.12,
        "n_min_power_80pct": [
          217,
          667
        ],
        "n_min_power_90pct": [
          217,
          668
        ],
        "power_by_n": {
          "20": [
            0.0,
            0.0
          ],
          "40": [
            0.0,
            0.0
          ],
          "60": [
            0.0,
            0.0
          ],
          "80": [
            0.0,
            0.0
          ],
          "120": [
            0.0,
            0.0
          ],
          "160": [
            0.0,
            0.0
          ],
          "240": [
            1.0,
            0.0
          ],
          "320": [
            1.0,
            0.0
          ],
          "480": [
            1.0,
            0.0
          ],
          "640": [
            1.0,
            2.6338268499450384e-33
          ],
          "1000": [
            1.0,
            1.0
          ],
          "1600": [
            1.0,
            1.0
          ],
          "3200": [
            1.0,
            1.0
          ],
          "6400": [
            1.0,
            1.0
          ]
        }
      },
      {
        "support_width": 2.0,
        "deviation": 0.02,
        "effective_margin": 0.04,
        "n_min_power_80pct": [
          696,
          6051
        ],
        "n_min_power_90pct": [
          701,
          6083
        ],
        "power_by_n": {
          "20": [
            0.0,
            0.0
          ],
          "40": [
            0.0,
            0.0
          ],
          "60": [
            0.0,
            0.0
          ],
          "80": [
            0.0,
            0.0
          ],
          "120": [
            0.0,
            0.0
          ],
          "160": [
            0.0,
            0.0
          ],
          "240": [
            0.0,
            0.0
          ],
          "320": [
            0.0,
            0.0
          ],
          "480": [
            3.407859282056708e-72,
            0.0
          ],
          "640": [
            0.0005098041234939881,
            0.0
          ],
          "1000": [
            0.9999999999999999,
            0.0
          ],
          "1600": [
            1.0,
            0.0
          ],
          "3200": [
            1.0,
            0.0
          ],
          "6400": [
            1.0,
            0.9999999386270871
          ]
        }
      },
      {
        "support_width": 2.0,
        "deviation": 0.02,
        "effective_margin": 0.08,
        "n_min_power_80pct": [
          340,
          1513
        ],
        "n_min_power_90pct": [
          342,
          1521
        ],
        "power_by_n": {
          "20": [
            0.0,
            0.0
          ],
          "40": [
            0.0,
            0.0
          ],
          "60": [
            0.0,
            0.0
          ],
          "80": [
            0.0,
            0.0
          ],
          "120": [
            0.0,
            0.0
          ],
          "160": [
            0.0,
            0.0
          ],
          "240": [
            0.0,
            0.0
          ],
          "320": [
            0.00031360451102056564,
            0.0
          ],
          "480": [
            1.0,
            0.0
          ],
          "640": [
            1.0,
            0.0
          ],
          "1000": [
            1.0,
            5.68617831338555e-213
          ],
          "1600": [
            1.0,
            0.9999999362546161
          ],
          "3200": [
            1.0,
            1.0
          ],
          "6400": [
            1.0,
            1.0
          ]
        }
      },
      {
        "support_width": 2.0,
        "deviation": 0.02,
        "effective_margin": 0.12,
        "n_min_power_80pct": [
          225,
          673
        ],
        "n_min_power_90pct": [
          226,
          677
        ],
        "power_by_n": {
          "20": [
            0.0,
            0.0
          ],
          "40": [
            0.0,
            0.0
          ],
          "60": [
            0.0,
            0.0
          ],
          "80": [
            0.0,
            0.0
          ],
          "120": [
            0.0,
            0.0
          ],
          "160": [
            0.0,
            0.0
          ],
          "240": [
            0.9999999999998574,
            0.0
          ],
          "320": [
            1.0,
            0.0
          ],
          "480": [
            1.0,
            0.0
          ],
          "640": [
            1.0,
            0.001500396210308883
          ],
          "1000": [
            1.0,
            1.0
          ],
          "1600": [
            1.0,
            1.0
          ],
          "3200": [
            1.0,
            1.0
          ],
          "6400": [
            1.0,
            1.0
          ]
        }
      }
    ]
  }
}
Lake version 5.0.0-src+68218e8 (Lean version 4.31.0)
⚠ [1242/1253] Built QICNLeanV2.LureSmallGain (7.8s)
warning: QICNLeanV2/LureSmallGain.lean:1:1: * '-/':
Copyright too short!


Note: This linter can be disabled with `set_option linter.style.header false`
⚠ [1272/1292] Built QICNLeanV2.DeltaISS (6.2s)
warning: QICNLeanV2/DeltaISS.lean:1:1: * '-/':
Copyright too short!


Note: This linter can be disabled with `set_option linter.style.header false`
⚠ [1715/1718] Built QICNLeanV2.EmpiricalBernstein (9.5s)
warning: QICNLeanV2/EmpiricalBernstein.lean:1:1: * '-/':
Copyright too short!


Note: This linter can be disabled with `set_option linter.style.header false`
⚠ [1716/1718] Built QICNLeanV2.WassersteinMarkov (10s)
warning: QICNLeanV2/WassersteinMarkov.lean:1:1: * '-/':
Copyright too short!


Note: This linter can be disabled with `set_option linter.style.header false`
warning: QICNLeanV2/WassersteinMarkov.lean:65:40: try 'simp' instead of 'simpa'

Note: This linter can be disabled with `set_option linter.unnecessarySimpa false`
warning: QICNLeanV2/WassersteinMarkov.lean:82:27: Used `tac1 <;> tac2` where `(tac1; tac2)` would suffice

Note: This linter can be disabled with `set_option linter.unnecessarySeqFocus false`
warning: QICNLeanV2/WassersteinMarkov.lean:139:8: try 'simp' instead of 'simpa'

Note: This linter can be disabled with `set_option linter.unnecessarySimpa false`
✔ [1717/1718] Built QICNLeanV2 (4.6s)
Build completed successfully (1718 jobs).
'QICNLeanV2.DeltaISS.recurrence_bound' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.DeltaISS.trajectory' does not depend on any axioms
'QICNLeanV2.DeltaISS.invariant_sector_bound' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.DeltaISS.integratorStep' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.DeltaISS.integratorDistance' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.DeltaISS.integrator_feedback_coordinates' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.DeltaISS.integrator_weighted_step' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.DeltaISS.integrator_bound' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.EmpiricalBernstein.radius' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.EmpiricalBernstein.radius_monotone' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.EmpiricalBernstein.radius_strictly_below_hoeffding' depends on axioms: [propext,
 Classical.choice,
 Quot.sound]
'QICNLeanV2.EmpiricalBernstein.sample_variance_cap' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.EmpiricalBernstein.bounded_observation_moment' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.EmpiricalBernstein.bounded_empirical_second_moment' depends on axioms: [propext,
 Classical.choice,
 Quot.sound]
'QICNLeanV2.EmpiricalBernstein.radius_at_sample_variance_cap' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.EmpiricalBernstein.family_budget' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.EmpiricalBernstein.instrument_penalty' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.LureSmallGain.clamp' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.LureSmallGain.clamp_monotone' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.LureSmallGain.clamp_translate' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.LureSmallGain.clamp_joint' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.LureSmallGain.stop_projection_nonexpansive' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.LureSmallGain.stop_play_update' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.LureSmallGain.play' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.LureSmallGain.play_bound' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.LureSmallGain.stop_trajectory_bound' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.LureSmallGain.port' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.LureSmallGain.port_incremental_gain' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.LureSmallGain.closedTrajectory' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.LureSmallGain.causal_trajectory_unique' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.LureSmallGain.closed_loop_bound' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.LureSmallGain.closed_loop_unique' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.LureSmallGain.violated_margin_counterexample' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.LureSmallGain.unit_margin_oscillation' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.WassersteinMarkov.Law' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.WassersteinMarkov.Ground' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.WassersteinMarkov.test' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.WassersteinMarkov.expectation' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.WassersteinMarkov.w1' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.WassersteinMarkov.expectation_difference' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.WassersteinMarkov.anchored_term' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.WassersteinMarkov.zero_test' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.WassersteinMarkov.dual_bounded' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.WassersteinMarkov.centered_expectation' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.WassersteinMarkov.test_le_w1' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.WassersteinMarkov.w1_nonneg' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.WassersteinMarkov.w1_self' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.WassersteinMarkov.w1_symm' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.WassersteinMarkov.w1_triangle' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.WassersteinMarkov.w1_upper' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.WassersteinMarkov.w1_lower' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.WassersteinMarkov.lawMetric' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.WassersteinMarkov.Kernel' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.WassersteinMarkov.evolve' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.WassersteinMarkov.expectation_evolve' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.WassersteinMarkov.dobrushin' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.WassersteinMarkov.invariant_exists_unique' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.WassersteinMarkov.row_defect_bound' depends on axioms: [propext, Classical.choice, Quot.sound]
'QICNLeanV2.WassersteinMarkov.stationary_perturbation' depends on axioms: [propext, Classical.choice, Quot.sound]
{"lean_audited":59,"extra_axioms":0,"external_support_certified":false}
```

### node scripts/v2/verify-v2.cjs --conservation

```text
{
  "result": "PASS",
  "external_support_certified": false,
  "protection_counts": {
    "frozen": 82,
    "active_tex_pdf": 51,
    "all_tracked_tex_pdf_lean": 168,
    "lean_sources": 75,
    "lean_pins": 2,
    "front_d": 82,
    "frozen_paths": 82,
    "registry": 5,
    "historical_scripts": 16
  }
}
```
