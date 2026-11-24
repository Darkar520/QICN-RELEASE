"""Run the preserved finite controls; these do not replace universal Lean proofs."""
from pathlib import Path
import json,subprocess,sys
ROOT=Path(__file__).resolve().parents[1]
TESTS=ROOT/'docs/ai-platform-outputs/repair-plans/CORRECCION_FUNDAMENTOS_2026-11-08'
CACHE=ROOT.parent/'.cache/qicn-math-regressions';CACHE.mkdir(parents=True,exist_ok=True)
results=[]
controls=['check_math.py','check_regime_implementation.py','check_partitions.py','check_null.py','check_bc_met_rig.py','check_bc_ns.py','check_p1_dynamics.py','check_p2_comparators.py','check_p2_diagnostics.py','check_p2_ruptures.py','check_p2_common_support.py','check_p2_legibility.py','check_p3_memory.py','check_p3_followups.py','check_p4_bridge_adjudication.py','check_p4_p5_window_geometry.py','check_unified_tower.py','check_prefix_tower.py','check_paper1_front.py','check_tower_joint_certificate.py','check_informed_reserve.py','check_bridge_transport_burdens.py','check_campaign_front5.py','check_adjudication_front5.py','check_body_world.py','check_nonadditive_body_world.py','check_foundational_sanitation.py','check_unification.py']
controls += ['../OBLIGACIONES_EPISTEMOLOGICAS_2026-11-12/check_atomicity.py']
controls += ['../OBLIGACIONES_EPISTEMOLOGICAS_2026-11-12/check_infinite_interface.py']
controls += ['../RUTA3_NO_VACUIDAD_ESTABILIDAD_2026-11-12/check_wedge_stability.py']
controls += ['../RUTA3_NO_VACUIDAD_ESTABILIDAD_2026-11-12/check_native_subfp.py']
controls += ['../ETAPA1_BASECORE_PAPERS_I_III_2026-11-14/check_etapa1_foundations.py']
controls += ['../ETAPA2_PAPERS_IV_X_BRIDGE_MONOLITH_2026-11-14/check_etapa2_downstream.py']
controls += ['../FASE_CIENTIFICA_ATOMICO_PUENTE_2026-11-17/check_atomic_coupled.py']
controls += ['../DESEMPATE_HIBRIDO_2026-11-18/check_late_transcript.py']
controls += ['../FRENTE_A1_NUCLEO_MATEMATICO_2026-11-23/check_frente_a_math.py']
controls += ['../FRENTE_A2_CONTRATOS_Y_PRUEBAS_2026-11-23/check_frente_a2_math.py']
for name in controls:
    run=subprocess.run([sys.executable,str(TESTS/name)],cwd=ROOT,capture_output=True,text=True,encoding='utf-8',errors='replace')
    (CACHE/(Path(name).name+'.log')).write_text(run.stdout+run.stderr,encoding='utf-8')
    results.append({'script':name,'exit':run.returncode})
    print(name+': '+('PASS' if run.returncode==0 else 'FAIL'),flush=True)
    if run.returncode:
        print(run.stdout+run.stderr)
        break
success=len(results)==len(controls) and all(r['exit']==0 for r in results)
(CACHE/'summary.json').write_text(json.dumps({'passed':success,'results':results,'scope':'Finite controls and source links; not empirical validation or complete theorem formalization.'},indent=2),encoding='utf-8')
sys.exit(0 if success else 1)
