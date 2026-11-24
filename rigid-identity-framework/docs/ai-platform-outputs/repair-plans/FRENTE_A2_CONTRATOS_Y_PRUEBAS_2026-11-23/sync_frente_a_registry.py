"""Reconcile the A1/A2 extraction against the pre-A2 registry and Lean matrix."""

from collections import Counter, defaultdict
from hashlib import sha256
from pathlib import Path
from sys import argv
import json


MATRIX = Path("docs/ai-platform-outputs/repair-plans/RUTA6_PAQUETE_LEAN_Y_MECANIZACION_2026-11-14")
REGISTRY = Path("registry/theorems.jsonl")
DATE = "2026-11-23"
TARGET_TYPES = {"theorem", "lemma", "proposition", "corollary"}
OBLIGATIONS = {
    "thm:variational-h5-equivalence": ("hilbert-projection", "Prove the normal-cone equivalence for an arbitrary closed convex subset of a real Hilbert space."),
    "thm:variational-quantitative-noncollapse": ("hilbert-projection", "Prove the uniform admissible-pairing distance estimate and the residual bound from a base point."),
    "cor:partial-regime-orthogonal-forcing": ("hilbert-projection", "Construct the normalized transverse admissible vector in a common-radius tube."),
    "prop:normal-cone-collapse-control": ("hilbert-projection", "Check both square examples, their proper constant intersection and the sharp optimizer."),
    "thm:hilbert-compact-spectrum": ("hilbert-projection", "Construct the infinite block operator, prove the complex spectrum, and establish all three radial derivative regimes."),
    "prop:hilbert-compact-spectrum-controls": ("hilbert-projection", "Realize the three radial regimes and verify the finite-rank mean ablation on all nonconstant modes."),
    "thm:c1-irreducible-nonfactorization": ("logical-structural", "Differentiate a common local product conjugacy at its common fixed point and transport invariant subspaces."),
    "prop:c1-jacobian-family-controls": ("logical-structural", "Build the diagonal and cyclic permutation family and exclude common proper invariant subspaces in every finite dimension."),
    "thm:joint-energy-phase-bridge": ("hilbert-projection", "Formalize joint L2 block estimates, small gain, grid-only uniform consistency and the fixed-point error bound."),
    "prop:joint-energy-phase-rational-sector": ("hilbert-projection", "Prove the rational sector bounds, clamp inactivity and the uniform spatial gap in the continuum and meshes."),
    "prop:joint-energy-phase-controls": ("hilbert-projection", "Prove the half-cell obstruction, actual unit-gain failure and the saturated phase control."),
    "thm:sigma-equivariant-tracking": ("projective-topology", "Prove branch compatibility, the geometric tracking error and the separate reconstruction estimate."),
    "thm:sigma-equivariant-tower-realization": ("projective-topology", "Formalize the writable and asymmetric exact prefix models with their metrics and branch gains."),
    "prop:sigma-equivariant-memory-control": ("projective-topology", "Prove the circle covering floor and the omitted-probe two-preparation lower bound."),
    "thm:bilipschitz-rotation-iint-margin": ("certificate-model", "Prove the sharp off-diagonal obstruction under arbitrary invertible charts and the local Taylor reproduction bound."),
    "prop:bilipschitz-rotation-spiral-control": ("certificate-model", "Formalize the spiral conjugacy and uniform smooth approximation on its fixed invariant support."),
    "thm:bridge-bidirectional-small-gain": ("certificate-model", "Prove invariance, fibre contraction with input disturbances, and both cases of the global split-product certificate."),
    "prop:bridge-bidirectional-nonepiphenomenal": ("certificate-model", "Compute the matched pulse, mediated body/world effects and zero-return ablation in the declared causal equations."),
}


def load_jsonl(path):
    return [json.loads(line) for line in path.read_text(encoding="utf-8-sig").splitlines()]


def write_text(path, text):
    path.write_text(text, encoding="utf-8", newline="\n")


def stable_key(row):
    return (row["location"]["file"], row["type"], row["label"],
            None if row["label"] else row["title"])


def has_immediate_proof(root, entry):
    location = entry["location"]
    lines = (root / location["file"]).read_text(encoding="utf-8-sig").splitlines()
    following = lines[location["line_end"]:]
    statement = "\n".join(lines[location["line_start"] - 1:location["line_end"]])
    assert statement.strip() == entry["statement_tex"], entry["id"]
    for line in following:
        if line.strip() and not line.lstrip().startswith("%"):
            return line.lstrip().startswith(r"\begin{proof}")
    return False


def reconcile(base, candidate, extracted_path):
    old = load_jsonl(base / REGISTRY)
    fresh = load_jsonl(extracted_path)
    by_key = defaultdict(list)
    for entry in old:
        by_key[stable_key(entry)].append(entry)
    matched = {}
    for entry in fresh:
        candidates = by_key[stable_key(entry)]
        if candidates:
            previous = candidates.pop(0)
            assert previous["location"]["file"] == entry["location"]["file"]
            matched[entry["id"]] = previous
    assert len(matched) == len(old) and not any(by_key.values())
    stable_ids = {entry["id"]: matched.get(entry["id"], entry)["id"] for entry in fresh}
    assert len(set(stable_ids.values())) == len(fresh)

    records, added, restored, completed, changed = [], [], [], [], []
    for current in fresh:
        raw_id = current["id"]
        deps = {stable_ids[dependency] for dependency in current["depends_on"]}
        previous = matched.get(raw_id)
        if previous is None:
            entry = dict(current, depends_on=sorted(deps))
            added.append(entry["id"])
        else:
            entry = dict(previous)
            for field in ("title", "statement", "statement_tex", "location", "refs", "proof"):
                entry[field] = current[field]
            entry["depends_on"] = sorted(deps | set(previous["depends_on"]))
            if entry["statement_tex"] != previous["statement_tex"]:
                changed.append(entry["id"])
            if previous["proof_status"] == "missing":
                assert has_immediate_proof(candidate, current), current["id"]
                status_group = restored if has_immediate_proof(base, previous) else completed
                status_group.append(entry["id"])
                entry["proof_status"] = "present"
                entry["proof"] = "proof_block_present_in_source"
                entry["history"] = [*entry["history"], {
                    "date": DATE,
                    "action": "reconciled_immediate_proof",
                    "reason": "Verified an explicit proof environment after the statement.",
                }]
            if entry["id"] in changed or entry["id"] in restored or entry["id"] in completed:
                entry["registry_version"] = DATE
        records.append(entry)

    assert len(old) == 929 and len(added) == 23
    assert len(restored) == len(completed) == 7
    known = {entry["id"] for entry in records}
    assert {entry["id"] for entry in old} < known
    assert all(set(entry["depends_on"]) <= known for entry in records)
    registry = candidate / REGISTRY
    write_text(registry, "".join(json.dumps(e, ensure_ascii=False, separators=(",", ":")) + "\n"
                                 for e in records))
    return records, {
        "preserved_ids": len(old), "registry_entries": len(records), "added_ids": added,
        "existing_proofs_reconciled": restored, "new_proof_blocks": completed,
        "statement_changes": changed, "registry_sha256": sha256(registry.read_bytes()).hexdigest(),
        "external_support_certified": False,
    }


def refresh_coverage(base, candidate, records, receipt):
    matrix_path = MATRIX / "COVERAGE_MATRIX_419.json"
    matrix = json.loads((base / matrix_path).read_text(encoding="utf-8"))
    existing = {row["registry_id"]: row for row in matrix["rows"]}
    targets = {e["id"]: e for e in records if e["type"] in TARGET_TYPES}
    formal_labels = {e["label"] for e in records}
    rows = []
    for entry in targets.values():
        rid = entry["id"]
        row = dict(existing.get(rid, {}))
        if not row:
            topic, obligation = OBLIGATIONS[entry["label"]]
            row.update(
                registry_id=rid, classification="PENDING_MATHLIB",
                kernel_kind="not_yet_connected_to_a_verified_Lean_statement",
                lean_witnesses=[], fidelity_notes="Manuscript proof with synthetic controls in Frente A.",
                candidate_mathlib_modules=[], topic=topic, priority=0,
                remaining_obligations=[obligation], empirical_or_external_obligations=[],
            )
        row.update(
            type=entry["type"], paper=entry["paper"], title=entry["title"], label=entry["label"],
            source=entry["location"], source_statement_tex=entry["statement_tex"],
            source_statement_sha256=sha256(entry["statement_tex"].encode("utf-8")).hexdigest(),
            source_epistemic_status=entry["epistemic_status"],
            target_dependency_ids=[d for d in entry["depends_on"] if d in targets],
            other_registry_dependency_ids=[d for d in entry["depends_on"] if d not in targets],
            source_refs_outside_formal_registry=[r for r in entry["refs"] if r not in formal_labels],
        )
        rows.append(row)

    counts = dict(Counter(row["classification"] for row in rows))
    assert existing.keys() <= targets.keys() and len(rows) - len(existing) == len(OBLIGATIONS)
    assert counts == {"EXACT_MATCH": 14, "FINITE_OR_PARTIAL_KERNEL": 61,
                      "PENDING_MATHLIB": 371, "EMPIRICAL_OR_PROTOCOL_BOUNDED": 16}
    matrix.update(scope="462 active source targets after Frente A.", target_count=len(rows),
                  source_revision="Frente A from e3ee6bf, before Lean integration.",
                  registry_sha256=receipt["registry_sha256"], counts=counts, rows=rows)
    write_text(candidate / matrix_path, json.dumps(matrix, ensure_ascii=False, indent=2) + "\n")

    display_path = MATRIX / "COVERAGE_MATRIX_419.md"
    display_before = (base / display_path).read_text(encoding="utf-8")
    old_lines = {line.split("`")[1]: line for line in display_before.splitlines() if line.startswith("| `")}
    display = [
        "# Matriz de cobertura — 419 iniciales, 462 activos",
        "",
        "El Frente A amplía de 444 a 462 los objetivos del corpus. Los 18 resultados añadidos quedan en modo PENDING_MATHLIB. El paquete verificado en Desempate conserva 42 archivos Lean con el agregado y 367 teoremas y lemas públicos. Las pruebas manuscritas y los controles sintéticos representan evidencia distinta.",
        "",
        "**Estados:** EXACT_MATCH: 14, FINITE_OR_PARTIAL_KERNEL: 61, PENDING_MATHLIB: 371, EMPIRICAL_OR_PROTOCOL_BOUNDED: 16. external_support_certified=false.",
    ]
    for paper in sorted({row["paper"] for row in rows}):
        display.extend(["", f"## {paper}", "", "| ID | Resultado | Estado | Prioridad | Testigo y obligación |",
                        "|---|---|---|---|---|"])
        for row in rows:
            if row["paper"] != paper:
                continue
            rid = row["registry_id"]
            if rid in old_lines and row["title"] == existing[rid]["title"]:
                display.append(old_lines[rid])
            elif rid in old_lines:
                display.append(old_lines[rid].replace(existing[rid]["title"], row["title"], 1))
            else:
                display.append(f"| `{rid}` | {row['title']} | PENDING_MATHLIB | P0 | {row['remaining_obligations'][0]} |")
    write_text(candidate / display_path, "\n".join(display) + "\n")
    receipt["coverage_targets"] = len(rows)
    receipt["coverage_counts"] = counts


if __name__ == "__main__":
    baseline, candidate, extracted, receipt_path = map(Path, argv[1:])
    records, receipt = reconcile(baseline, candidate, extracted)
    refresh_coverage(baseline, candidate, records, receipt)
    write_text(receipt_path, json.dumps(receipt, ensure_ascii=False, indent=2) + "\n")
    print(json.dumps(receipt, ensure_ascii=False, indent=2))
