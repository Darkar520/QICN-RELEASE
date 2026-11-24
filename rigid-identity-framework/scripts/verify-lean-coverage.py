"""Check Route 6 coverage bookkeeping, not semantic equivalence or proof validity.

The Lean verifier separately compiles and audits theorem dependencies. EXACT_MATCH
is a reviewed mathematical annotation, never inferred merely from a symbol name.
"""
from pathlib import Path
from collections import Counter
import hashlib, json, re

ROOT = Path(__file__).resolve().parents[1]
PLAN = ROOT / 'docs/ai-platform-outputs/repair-plans/RUTA6_PAQUETE_LEAN_Y_MECANIZACION_2026-11-14'
REGISTRY = ROOT / 'registry/theorems.jsonl'
TARGET_TYPES = {'proposition', 'theorem', 'lemma', 'corollary'}
BASELINE_TARGET_COUNT = 419
STATES = {'EXACT_MATCH', 'FINITE_OR_PARTIAL_KERNEL', 'PENDING_MATHLIB',
          'EMPIRICAL_OR_PROTOCOL_BOUNDED'}


def theorem_namespace(code):
    """Permit nested type aliases only; never misattribute nested proofs."""
    names=re.findall(r'^namespace\s+([\w.]+)',code,re.M)
    if not names:raise ValueError('Missing namespace')
    for name in names[1:]:
        if name==names[0]:continue
        pattern=r'^namespace\s+'+re.escape(name)+r'\s*\n(.*?)^end\s+'+re.escape(name)+r'\s*$'
        block=re.search(pattern,code,re.M|re.S)
        if block is None:raise ValueError('Unresolved secondary namespace: '+name)
        lines=[line.strip() for line in block.group(1).splitlines() if line.strip()]
        if not lines or not all(re.fullmatch(r'abbrev\s+\w+\s*:=\s*[^\n]+',line) for line in lines):
            raise ValueError('Secondary namespace contains more than type aliases: '+name)
        code=code[:block.start()]+code[block.end():]
    if set(re.findall(r'^namespace\s+([\w.]+)',code,re.M))!={names[0]}:
        raise ValueError('Ambiguous theorem namespace')
    return names[0]


def check():
    records = [json.loads(line) for line in REGISTRY.read_text(encoding='utf8').splitlines()]
    assert len({r['id'] for r in records}) == len(records)
    targets = {r['id']: r for r in records if r['type'] in TARGET_TYPES}
    matrix = json.loads((PLAN / 'COVERAGE_MATRIX_419.json').read_text(encoding='utf8'))
    assert matrix['registry_sha256'] == hashlib.sha256(REGISTRY.read_bytes()).hexdigest()
    rows = matrix['rows']
    assert matrix['baseline_target_count'] == BASELINE_TARGET_COUNT
    assert len(rows) == matrix['target_count'] == len(targets) >= BASELINE_TARGET_COUNT
    assert {r['registry_id'] for r in rows} == targets.keys()
    assert Counter(r['classification'] for r in rows) == matrix['counts']
    assert matrix['external_support_certified'] is False
    declarations = {}
    for file in sorted((ROOT / 'lean/QICNLean').glob('*.lean')):
        code = file.read_text(encoding='utf-8-sig')
        # These sources use non-nested doc comments. This inventory parser is not
        # the admission/axiom checker; verify-lean.py implements that contract.
        code = re.sub(r'/\-.*?\-/', '', code, flags=re.S)
        code = re.sub(r'--[^\n]*', '', code)
        ns = theorem_namespace(code)
        for name in re.findall(r'^(?:(?:@\[[^\]]*\]|protected|noncomputable)\s+)*'
                               r'(?:theorem|lemma)\s+([^\s(:{]+)', code, re.M):
            declarations[ns + '.' + name] = 'QICNLean.' + file.stem
    for row in rows:
        source = targets[row['registry_id']]
        assert row['type'] == source['type'] and row['paper'] == source['paper']
        assert row['classification'] in STATES
        assert row['source_statement_tex'] == source['statement_tex'], row['registry_id']
        assert row['source_statement_sha256'] == hashlib.sha256(source['statement_tex'].encode()).hexdigest()
        assert row['source'] == source['location']
        assert row['fidelity_notes'] and row['priority'] in {0, 1, 2}
        for witness in row['lean_witnesses']:
            assert declarations.get(witness['symbol']) == witness['module'], witness
        for dependency in row['target_dependency_ids']:
            assert dependency in targets
        if row['classification'] == 'EXACT_MATCH':
            assert row['lean_witnesses'] and not row['remaining_obligations']
        else:
            assert row['remaining_obligations']
    md = (PLAN / 'COVERAGE_MATRIX_419.md').read_text(encoding='utf8')
    for rid in targets:
        assert md.count('`' + rid + '`') == 1, rid
    print(json.dumps({'passed': True, 'targets': len(rows), 'counts': matrix['counts'],
                      'public_lean_declarations': len(declarations),
                      'scope': 'ID/hash/symbol bookkeeping; semantic fidelity requires mathematical review',
                      'external_support_certified': False}, indent=2))


if __name__ == '__main__':
    check()
