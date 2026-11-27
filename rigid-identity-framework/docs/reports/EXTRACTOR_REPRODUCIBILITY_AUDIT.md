# Extractor Reproducibility Audit v1

Status: REPRODUCIBLE
Source location and statement/proof mismatches: 0
Macro signature mismatches: 0

## Boundary

This audit checks whether the current global extractor can reproduce the committed FCR registries from the primary `.tex` files currently present in this checkout. It does not certify theorem truth, empirical validation, consciousness, phenomenality, or monolithic LaTeX compilation.

## Command

```powershell
npm run audit:extractor-reproducibility
```

## Count Comparison

| Surface | Committed registry | Fresh global extraction | Registry minus extraction |
| --- | --- | --- | --- |
| Formal registry entries | 952 | 952 | 0 |
| Macro registry entries | 383 | 383 | 0 |

## Macro Owner Comparison

| Owner | Committed macros | Fresh extracted macros | Delta |
| --- | --- | --- | --- |
| basecore | 58 | 58 | 0 |
| bridge | 43 | 43 | 0 |
| paper1 | 10 | 10 | 0 |
| paper10 | 9 | 9 | 0 |
| paper2 | 9 | 9 | 0 |
| paper3 | 21 | 21 | 0 |
| paper4 | 10 | 10 | 0 |
| paper5 | 35 | 35 | 0 |
| paper6 | 46 | 46 | 0 |
| paper7 | 48 | 48 | 0 |
| paper8 | 38 | 38 | 0 |
| paper9 | 56 | 56 | 0 |

## Registry Paths Missing From Current Checkout

None.

## Interpretation

The current extractor reproduces the registry counts and formal source locations, statements and proof markers. Curated IDs and epistemic statuses have independent provenance.
