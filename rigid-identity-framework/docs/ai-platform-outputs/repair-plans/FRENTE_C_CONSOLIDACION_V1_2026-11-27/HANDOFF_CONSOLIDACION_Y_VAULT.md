# Handoff de consolidación y Archivo Vivo

Lista informativa para ejecutar después de auditoría y autorización explícita del usuario. El ancla de entrega es `codex/frente-c-consolidacion-v1`.

## Consolidación local

1. Identificar la revisión final de la rama y cotejarla con el recibo. Comprobar árbol limpio y `git merge-base --is-ancestor main codex/frente-c-consolidacion-v1`.
2. Con autorización, ejecutar `git switch main` y `git merge --ff-only codex/frente-c-consolidacion-v1`. Cotejar que `main` y la rama apuntan a la misma revisión y registrar `git status --short`.
3. El inventario describe la relación con la base y se aplica al cierre mientras la historia siga lineal. Conservar las ramas divergentes como respaldo. Conservar las ramas ancestrales como trazabilidad hasta una autorización separada.

| Rama previa | Base | Relación |
| --- | --- | --- |
| `codex-backup-pre-cleanup-20260523-framework` | `4407652` | Respaldo con historial divergente |
| `codex/desempate-hibrido` | `e3ee6bf` | Ancestro |
| `codex/etapa1-base-papers1-3` | `f985470` | Ancestro |
| `codex/etapa2-papers4-10-bridge-monolith` | `5aa5da2` | Ancestro |
| `codex/etapa3-lean` | `5769ecf` | Ancestro |
| `codex/etapa3b-lean` | `5fd9d01` | Respaldo con historial divergente |
| `codex/fase-cientifica-atomic-puente` | `361f792` | Ancestro |
| `codex/frente-a1-nucleo-matematico` | `3eeca4b` | Ancestro |
| `codex/frente-a2-contratos-y-pruebas` | `44160ad` | Ancestro |
| `codex/frente-b0-integracion-lean` | `2dd0e9f` | Ancestro |
| `codex/frente-b1-mecanizacion-frente-a` | `ea50e33` | Ancestro |
| `codex/frente-b1c-cierre-exacto-p0` | `a74ee80` | Ancestro |
| `codex/frente-d-frontera-cientifica` | `72ee8fe` | Ancestro |
| `codex/frente-d-refuerzo-cientifico` | `529b0c6` | Ancestro |
| `codex/qicn-framework-ordenado` | `05f8e55` | Ancestro |
| `codex/ruta6-lean` | `f7171e7` | Ancestro |
| `main` | `e3ee6bf` | Ancestro |

## Archivo Vivo de QICN-SYSTEM

1. Desde la copia de QICN-SYSTEM, verificar que el framework local apunta a la revisión final autorizada. Revisar el árbol y registrar el `frameworkHead` de entrada `529b0c6d73a5`.
2. Ejecutar `npm run sync:knowledge-vault` y `npm run verify:knowledge-vault`. Cotejar `frameworkHead` con el SHA final consolidado y comprobar que los hashes del índice coinciden.
3. Ejecutar `npm run verify:source-of-truth`, `npm run verify:claim-surface-boundaries`, `npm run verify:repro-bridge` y `npm run bridge:verify` como verificación simbiótica de procedencia, interfaz y deriva. Registrar salida cruda, estatus y diff de los archivos autorizados. Mantener `external_support_certified=false`.
