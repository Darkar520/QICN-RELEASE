# Índice de reportes v1.x

Inventario de los 104 artefactos de partida de `docs/reports/` y los planes de procedencia. Hay 11 salidas activas, 58 recibos legacy y 35 artefactos históricos en ese directorio. Los scripts mencionan literalmente 63 de los 104 archivos, distribuidos entre las tres categorías. Los nombres y ubicaciones preservan los contratos de la cadena histórica.

## 1. Reportes activos regenerables v1.x

- [`CLAIM_LEDGER_SNAPSHOT.json`](CLAIM_LEDGER_SNAPSHOT.json) · `npm run extract:claim-ledger`.
- [`CORPUS_HEALTH_REPORT.md`](CORPUS_HEALTH_REPORT.md) · `npm run report:corpus-health`.
- [`DEPENDENCY_GRAPH.dot`](DEPENDENCY_GRAPH.dot) · `npm run report:corpus-health`.
- [`EPISTEMIC_RISK_HEATMAP.md`](EPISTEMIC_RISK_HEATMAP.md) · `npm run report:corpus-health`.
- [`EXTRACTOR_REPRODUCIBILITY_AUDIT.md`](EXTRACTOR_REPRODUCIBILITY_AUDIT.md) · `npm run audit:extractor-reproducibility`.
- [`MACRO_COLLISION_REPORT.md`](MACRO_COLLISION_REPORT.md) · `npm run report:corpus-health`.
- [`MONOLITHIC_BUILD_REPORT.md`](MONOLITHIC_BUILD_REPORT.md) · `scripts/build-monolithic-volume.js --compile (recibo 2026-11-24 saneado)`.
- [`PREREGISTRATION_COVERAGE_MATRIX.md`](PREREGISTRATION_COVERAGE_MATRIX.md) · `node scripts/report-preregistration-coverage.js`.
- [`THEOREM_ATLAS.md`](THEOREM_ATLAS.md) · `npm run report:corpus-health`.
- [`THEORY_DEPENDENCY_GRAPH_v1_REPORT.md`](THEORY_DEPENDENCY_GRAPH_v1_REPORT.md) · `npm run build:theory-dependency-graph`.
- [`V35_ALL_LEGACY_VERIFICATION.json`](V35_ALL_LEGACY_VERIFICATION.json) · `npm run verify:release`.
- [Auditoría semántica](../SEMANTIC_INFLATION_AUDIT_v40.md) · `npm run audit:semantic-inflation`.
- [Datos del grafo](../theory_dependency_graph.v1.json) · `npm run build:theory-dependency-graph`.

## 2. Recibos legacy referenciados por la cadena v25–v35

- [`ADVERSARIAL_NEGATIVE_CONTROL_DECISION_RECORD.json`](ADVERSARIAL_NEGATIVE_CONTROL_DECISION_RECORD.json) · `run-adversarial-negative-controls.js`.
- [`ADVERSARIAL_NEGATIVE_CONTROL_REPORT.md`](ADVERSARIAL_NEGATIVE_CONTROL_REPORT.md) · `run-adversarial-negative-controls.js`.
- [`AR1_CORRECTION_CLINICAL_SUMMARY_v28.json`](AR1_CORRECTION_CLINICAL_SUMMARY_v28.json) · `ar1-correction-clinical-summary-v28.js`, `audit-operational-term-promotions-v28.js`.
- [`AUDIT_v27.json`](AUDIT_v27.json) · `audit-operational-term-promotions-v27.js`, `audit-v27-superior-gaps.js`.
- [`EXTRACTOR_REPRODUCIBILITY_DIAGNOSTIC.md`](EXTRACTOR_REPRODUCIBILITY_DIAGNOSTIC.md) · `verify-registry-reproducibility.js`.
- [`FCR_DOWNGRADE_DRY_RUN_v26.json`](FCR_DOWNGRADE_DRY_RUN_v26.json) · `propose-fcr-downgrades-from-adjudication.js`.
- [`FCR_DOWNGRADE_DRY_RUN_v26.md`](FCR_DOWNGRADE_DRY_RUN_v26.md) · `propose-fcr-downgrades-from-adjudication.js`.
- [`FINAL_EXECUTIVE_REPORT_v27.md`](FINAL_EXECUTIVE_REPORT_v27.md) · `audit-operational-term-promotions-v28.js`.
- [`FINITE_SEPARATOR_COMPLETE_PACKAGE_v22_AUDIT.json`](FINITE_SEPARATOR_COMPLETE_PACKAGE_v22_AUDIT.json) · `audit-finite-separator-package.js`, `evaluate-framework-progress.js`.
- [`FINITE_SEPARATOR_COMPLETE_PACKAGE_v22_REPORT.md`](FINITE_SEPARATOR_COMPLETE_PACKAGE_v22_REPORT.md) · `audit-finite-separator-package.js`.
- [`GAP_CLOSURE_STATUS_v31.json`](GAP_CLOSURE_STATUS_v31.json) · `audit-operational-term-promotions-v28.js`, `external-session-zero-adjudicator-v31.js`.
- [`HUMAN_VETO_SIGNATURE_SELF_TEST_v26.json`](HUMAN_VETO_SIGNATURE_SELF_TEST_v26.json) · `audit-v26-superior-gaps.js`, `verify-human-veto-signature.js`.
- [`HUMAN_VETO_SIGNATURE_SELF_TEST_v27.json`](HUMAN_VETO_SIGNATURE_SELF_TEST_v27.json) · `audit-v27-superior-gaps.js`, `verify-human-veto-signature-v27.js`.
- [`HUMAN_VETO_SIGNATURE_SELF_TEST_v28.json`](HUMAN_VETO_SIGNATURE_SELF_TEST_v28.json) · `audit-operational-term-promotions-v28.js`, `verify-human-veto-signature-v28.js`.
- [`I_INT_CURATION_OVERLAY_v1.json`](I_INT_CURATION_OVERLAY_v1.json) · `verify-curation-overlays.js`.
- [`I_INT_FORMAL_BURDEN_REVIEW.md`](I_INT_FORMAL_BURDEN_REVIEW.md) · `registry-lib.js`.
- [`MONOLITHIC_COMPILE_RISK_AUDIT.md`](MONOLITHIC_COMPILE_RISK_AUDIT.md) · `verify-monolithic-risk.js`.
- [`NEGATIVE_CONTROL_SUITE_v30.json`](NEGATIVE_CONTROL_SUITE_v30.json) · `audit-operational-term-promotions-v28.js`, `negative-control-suite.js`.
- [`OPERATIONAL_TERM_PROMOTION_AUDIT_v26.json`](OPERATIONAL_TERM_PROMOTION_AUDIT_v26.json) · `audit-operational-term-promotions.js`, `audit-v26-superior-gaps.js`.
- [`OPERATIONAL_TERM_PROMOTION_AUDIT_v26.md`](OPERATIONAL_TERM_PROMOTION_AUDIT_v26.md) · `audit-operational-term-promotions.js`.
- [`OPERATIONAL_TERM_PROMOTION_AUDIT_v27.json`](OPERATIONAL_TERM_PROMOTION_AUDIT_v27.json) · `audit-operational-term-promotions-v27.js`, `audit-v27-superior-gaps.js`.
- [`OPERATIONAL_TERM_PROMOTION_AUDIT_v28.json`](OPERATIONAL_TERM_PROMOTION_AUDIT_v28.json) · `audit-operational-term-promotions-v28.js`.
- [`PAPER8_COORDINATE_CONSTRUCTIVE_SPEC.md`](PAPER8_COORDINATE_CONSTRUCTIVE_SPEC.md) · `verify-coordinate-specs.js`.
- [`PRED_02_INTERNAL_EXECUTION_DECISION_RECORD.json`](PRED_02_INTERNAL_EXECUTION_DECISION_RECORD.json) · `run-pred-02-execution.js`.
- [`PRED_04C_INTERNAL_EXECUTION_DECISION_RECORD.json`](PRED_04C_INTERNAL_EXECUTION_DECISION_RECORD.json) · `run-pred-04c-execution.js`.
- [`PRED_11_INTERNAL_EXECUTION_DECISION_RECORD.json`](PRED_11_INTERNAL_EXECUTION_DECISION_RECORD.json) · `run-pred-11-execution.js`.
- [`PRED_EXT_01_CLEANROOM_DECISION_RECORD.json`](PRED_EXT_01_CLEANROOM_DECISION_RECORD.json) · `cleanroom-reviewer-quarantine.js`, `run-pred-ext-01-cleanroom.js`.
- [`PRED_EXT_01_INTERNAL_PILOT_DECISION_RECORD.json`](PRED_EXT_01_INTERNAL_PILOT_DECISION_RECORD.json) · `run-pred-ext-01-pilot.js`.
- [`PROMOTION_RULE_VALIDATION_v30.json`](PROMOTION_RULE_VALIDATION_v30.json) · `audit-operational-term-promotions-v28.js`, `validate-promotion-rules.js`.
- [`REGISTRY_CURATION_BATCH_002_HUMAN_REVIEW.md`](REGISTRY_CURATION_BATCH_002_HUMAN_REVIEW.md) · `generate-curation-batch.js`.
- [`REGISTRY_CURATION_BATCH_002_INDEX.json`](REGISTRY_CURATION_BATCH_002_INDEX.json) · `generate-curation-batch.js`.
- [`REGISTRY_CURATION_BATCH_003_HUMAN_REVIEW_SCAFFOLD.md`](REGISTRY_CURATION_BATCH_003_HUMAN_REVIEW_SCAFFOLD.md) · `evaluate-framework-progress.js`.
- [`SESSION_ZERO_SYNTHETIC_FIXTURE_ADJUDICATION_v25.json`](SESSION_ZERO_SYNTHETIC_FIXTURE_ADJUDICATION_v25.json) · `audit-v25-superior-gaps.js`.
- [`SESSION_ZERO_SYNTHETIC_FIXTURE_ADJUDICATION_v25.md`](SESSION_ZERO_SYNTHETIC_FIXTURE_ADJUDICATION_v25.md) · familia de recibos versionados.
- [`SESSION_ZERO_SYNTHETIC_FIXTURE_ADJUDICATION_v26.json`](SESSION_ZERO_SYNTHETIC_FIXTURE_ADJUDICATION_v26.json) · `audit-operational-term-promotions-v27.js`, `audit-operational-term-promotions-v28.js`, `audit-operational-term-promotions.js`, `audit-v26-superior-gaps.js`, `external-session-zero-adjudicator.js`, `propose-fcr-downgrades-from-adjudication.js`.
- [`SESSION_ZERO_SYNTHETIC_FIXTURE_ADJUDICATION_v26.md`](SESSION_ZERO_SYNTHETIC_FIXTURE_ADJUDICATION_v26.md) · `external-session-zero-adjudicator.js`.
- [`SESSION_ZERO_SYNTHETIC_FIXTURE_ADJUDICATION_v27.json`](SESSION_ZERO_SYNTHETIC_FIXTURE_ADJUDICATION_v27.json) · `audit-operational-term-promotions-v27.js`, `audit-operational-term-promotions-v28.js`, `audit-v27-superior-gaps.js`, `external-session-zero-adjudicator-v27.js`.
- [`SESSION_ZERO_SYNTHETIC_FIXTURE_ADJUDICATION_v27.md`](SESSION_ZERO_SYNTHETIC_FIXTURE_ADJUDICATION_v27.md) · familia de recibos versionados.
- [`SESSION_ZERO_SYNTHETIC_FIXTURE_ADJUDICATION_v28.json`](SESSION_ZERO_SYNTHETIC_FIXTURE_ADJUDICATION_v28.json) · `audit-operational-term-promotions-v28.js`, `external-session-zero-adjudicator-v28.js`.
- [`SESSION_ZERO_SYNTHETIC_FIXTURE_ADJUDICATION_v28.md`](SESSION_ZERO_SYNTHETIC_FIXTURE_ADJUDICATION_v28.md) · familia de recibos versionados.
- [`SESSION_ZERO_SYNTHETIC_FIXTURE_ADJUDICATION_v30.json`](SESSION_ZERO_SYNTHETIC_FIXTURE_ADJUDICATION_v30.json) · `audit-operational-term-promotions-v28.js`, `external-session-zero-adjudicator-v30.js`, `compare-v30-v31.js`.
- [`SESSION_ZERO_SYNTHETIC_FIXTURE_ADJUDICATION_v30.md`](SESSION_ZERO_SYNTHETIC_FIXTURE_ADJUDICATION_v30.md) · familia de recibos versionados.
- [`SESSION_ZERO_SYNTHETIC_FIXTURE_ADJUDICATION_v31.json`](SESSION_ZERO_SYNTHETIC_FIXTURE_ADJUDICATION_v31.json) · `audit-operational-term-promotions-v28.js`, `external-session-zero-adjudicator-v31.js`, `compare-v30-v31.js`.
- [`SESSION_ZERO_SYNTHETIC_FIXTURE_ADJUDICATION_v31.md`](SESSION_ZERO_SYNTHETIC_FIXTURE_ADJUDICATION_v31.md) · familia de recibos versionados.
- [`SESSION_ZERO_SYNTHETIC_FIXTURE_ADJUDICATION_v34.json`](SESSION_ZERO_SYNTHETIC_FIXTURE_ADJUDICATION_v34.json) · familia de recibos versionados.
- [`SESSION_ZERO_SYNTHETIC_FIXTURE_ADJUDICATION_v34.md`](SESSION_ZERO_SYNTHETIC_FIXTURE_ADJUDICATION_v34.md) · familia de recibos versionados.
- [`SUPERIOR_GAP_AUDIT_CURRENT.json`](SUPERIOR_GAP_AUDIT_CURRENT.json) · `audit-superior-gaps.js`.
- [`THRESHOLD_NULL_CALIBRATION_v26.json`](THRESHOLD_NULL_CALIBRATION_v26.json) · `audit-operational-term-promotions-v27.js`, `audit-operational-term-promotions-v28.js`, `audit-operational-term-promotions.js`, `audit-v26-superior-gaps.js`, `calibrate-session-zero-thresholds-v26.js`.
- [`THRESHOLD_NULL_CALIBRATION_v27.json`](THRESHOLD_NULL_CALIBRATION_v27.json) · `audit-operational-term-promotions-v27.js`, `audit-operational-term-promotions-v28.js`, `audit-v27-superior-gaps.js`, `calibrate-session-zero-thresholds-v27.js`.
- [`V25_SUPERIOR_GAP_AUDIT.json`](V25_SUPERIOR_GAP_AUDIT.json) · `audit-v25-superior-gaps.js`.
- [`V25_SUPERIOR_GAP_AUDIT.md`](V25_SUPERIOR_GAP_AUDIT.md) · `audit-v25-superior-gaps.js`.
- [`V26_FORMAL_SCORE.json`](V26_FORMAL_SCORE.json) · familia de recibos versionados.
- [`V26_SUPERIOR_GAP_AUDIT.json`](V26_SUPERIOR_GAP_AUDIT.json) · `audit-v26-superior-gaps.js`.
- [`V26_SUPERIOR_GAP_AUDIT.md`](V26_SUPERIOR_GAP_AUDIT.md) · `audit-v26-superior-gaps.js`.
- [`V27_SUPERIOR_GAP_AUDIT.json`](V27_SUPERIOR_GAP_AUDIT.json) · `audit-v27-superior-gaps.js`.
- [`V27_SUPERIOR_GAP_AUDIT.md`](V27_SUPERIOR_GAP_AUDIT.md) · familia de recibos versionados.
- [`V35_V30_V31_PARITY_CHECK.json`](V35_V30_V31_PARITY_CHECK.json) · `compare-v30-v31.js`.
- [`V35_VERSIONED_ARTIFACT_MANIFEST.json`](V35_VERSIONED_ARTIFACT_MANIFEST.json) · `generate-versioned-artifact-manifest.js`.

## 3. Artefactos históricos de procedencia

El log local ignorado de 435 páginas corresponde a una compilación anterior. El monolito rastreado de 454 páginas conserva el recibo saneado del 24 de noviembre. Los controles y planes históricos son de solo lectura; algunos conservan referencias operacionales de compatibilidad y rutas de procedencia.

- [`AR1_CORRECTION_CLINICAL_SUMMARY_v28.md`](AR1_CORRECTION_CLINICAL_SUMMARY_v28.md).
- [`ATOMIC_SEPARATOR_LEMMA_ATTEMPT.md`](ATOMIC_SEPARATOR_LEMMA_ATTEMPT.md).
- [`AUDIT_DEPLOYMENT_v26.json`](AUDIT_DEPLOYMENT_v26.json).
- [`AXIOM_RESOLUTION_DECISION.md`](AXIOM_RESOLUTION_DECISION.md).
- [`DEPLOYMENT_LOG_v26.json`](DEPLOYMENT_LOG_v26.json).
- [`EXTERNAL_PREDICTION_CANDIDATES.md`](EXTERNAL_PREDICTION_CANDIDATES.md).
- [`FORMAL_METHODS_REVIEW_PROTOCOL.md`](FORMAL_METHODS_REVIEW_PROTOCOL.md).
- [`GENERATOR_INDEPENDENCE_AUDIT.md`](GENERATOR_INDEPENDENCE_AUDIT.md).
- [`HUMAN_VETO_SIGNATURE_SELF_TEST_v27.md`](HUMAN_VETO_SIGNATURE_SELF_TEST_v27.md).
- [`HUMAN_VETO_SIGNATURE_SELF_TEST_v28.md`](HUMAN_VETO_SIGNATURE_SELF_TEST_v28.md).
- [`HYBRID_V26_AUDIT_IMPLEMENTATION_REPORT.md`](HYBRID_V26_AUDIT_IMPLEMENTATION_REPORT.md) · consultado por `audit-operational-term-promotions.js`.
- [`HYBRID_V26_V27_ULTRATHINK_PLAN.md`](HYBRID_V26_V27_ULTRATHINK_PLAN.md) · consultado por `audit-operational-term-promotions-v28.js`.
- [`HYBRID_V26_VERIFICATION.json`](HYBRID_V26_VERIFICATION.json).
- [`IMPLEMENTATION_LOG_v27.json`](IMPLEMENTATION_LOG_v27.json).
- [`INITIAL_STATE_AUDIT_v26_v27.json`](INITIAL_STATE_AUDIT_v26_v27.json).
- [`I_INT_FACTORIZATION_CATEGORY_SPEC.md`](I_INT_FACTORIZATION_CATEGORY_SPEC.md).
- [`I_INT_FACTORIZATION_LEMMA_DRAFT.tex`](I_INT_FACTORIZATION_LEMMA_DRAFT.tex).
- [`I_INT_STATUS_UPDATE.md`](I_INT_STATUS_UPDATE.md).
- [`MONOLITHIC_BUILD_QUALITY_GATE_v20.json`](MONOLITHIC_BUILD_QUALITY_GATE_v20.json) · consultado por `audit-monolithic-build-quality.js`, `evaluate-framework-progress.js`.
- [`MONOLITHIC_PDF_POLISH_EVIDENCE.json`](MONOLITHIC_PDF_POLISH_EVIDENCE.json).
- [`NEGATIVE_CONTROL_SUITE_v30.md`](NEGATIVE_CONTROL_SUITE_v30.md).
- [`OPERATIONAL_TERM_PROMOTION_AUDIT_v27.md`](OPERATIONAL_TERM_PROMOTION_AUDIT_v27.md).
- [`OPERATIONAL_TERM_PROMOTION_AUDIT_v28.md`](OPERATIONAL_TERM_PROMOTION_AUDIT_v28.md).
- [`PAPER9_BRIDGE_BURDEN_NARROWING.md`](PAPER9_BRIDGE_BURDEN_NARROWING.md).
- [`POST_PATCH_VERIFICATION_REPORT.md`](POST_PATCH_VERIFICATION_REPORT.md).
- [`PREDICTION_CANON_RECONCILIATION.md`](PREDICTION_CANON_RECONCILIATION.md).
- [`PROMOTION_RULE_VALIDATION_v30.md`](PROMOTION_RULE_VALIDATION_v30.md).
- [`QICN_GLOBAL_ROADMAP_v40.md`](QICN_GLOBAL_ROADMAP_v40.md).
- [`QICN_THEORY_FALSIFIABILITY_ROADMAP.md`](QICN_THEORY_FALSIFIABILITY_ROADMAP.md).
- [`REGISTRY_CURATION_BATCH_001.md`](REGISTRY_CURATION_BATCH_001.md).
- [`REGISTRY_CURATION_BATCH_002_SUPERSEDED_NOTE.md`](REGISTRY_CURATION_BATCH_002_SUPERSEDED_NOTE.md).
- [`REGISTRY_CURATION_BATCH_003_INDEX.json`](REGISTRY_CURATION_BATCH_003_INDEX.json).
- [`REGISTRY_CURATION_PROTOCOL.md`](REGISTRY_CURATION_PROTOCOL.md).
- [`THRESHOLD_NULL_CALIBRATION_v26.md`](THRESHOLD_NULL_CALIBRATION_v26.md).
- [`THRESHOLD_NULL_CALIBRATION_v27.md`](THRESHOLD_NULL_CALIBRATION_v27.md).
- [`../superpowers/plans/2026-05-29-ULTRATHINK-foundation-first-gap-closure.md`](../superpowers/plans/2026-05-29-ULTRATHINK-foundation-first-gap-closure.md).
- [`../superpowers/plans/2026-05-29-ULTRATHINK-v30-v31-hybrid-executed-plan.md`](../superpowers/plans/2026-05-29-ULTRATHINK-v30-v31-hybrid-executed-plan.md).
- [`../superpowers/plans/2026-05-29-qicn-gap-closure-foundation-first.md`](../superpowers/plans/2026-05-29-qicn-gap-closure-foundation-first.md).
- [`../superpowers/plans/2026-05-31-CODEX-v33-PHI-CONSISTENCY-FOUNDATION-CLOSURE.md`](../superpowers/plans/2026-05-31-CODEX-v33-PHI-CONSISTENCY-FOUNDATION-CLOSURE.md).
- [`../superpowers/plans/2026-05-31-CODEX-v34-L4-ESTIMATOR-CLOSURE.md`](../superpowers/plans/2026-05-31-CODEX-v34-L4-ESTIMATOR-CLOSURE.md).
- [`../superpowers/plans/2026-05-31-CODEX-v35-VERSION-CENTRALIZATION.md`](../superpowers/plans/2026-05-31-CODEX-v35-VERSION-CENTRALIZATION.md).
