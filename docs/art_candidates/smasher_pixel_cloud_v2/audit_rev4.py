"""Read-only scope/hash audit; collect the completed rev4 seal receipts."""
from datetime import datetime, timezone
import json
from pathlib import Path
import subprocess
from build_candidates import ROOT, digest
from build_rev4 import REV3, baseline_bytes


def audit():
    contract = json.loads((ROOT/'candidate_contract.json').read_text())
    previous = json.loads(baseline_bytes('qa/scope_receipt.json'))
    main_tree = Path('D:/main/bosspong')
    runtime = {p:digest(main_tree/p) for p in previous['main_readonly_paths_sha256']}
    assert runtime == previous['main_readonly_paths_sha256']
    reference_receipts = []
    for record in contract['sheets']:
        assert digest(ROOT/record['candidate']) == record['candidate_sha256']
        assert digest(ROOT/record['cloud_layer']) == record['cloud_layer_sha256']
        reference = record['reference']
        assert (ROOT/reference).read_bytes() == baseline_bytes(reference)
        assert digest(main_tree/'godot/assets/sprites/smasher'/Path(reference).name) == record['reference_sha256']
        mask = 'qa/'+record['motion']+'_protection_masks.png'
        assert (ROOT/mask).read_bytes() == baseline_bytes(mask)
        reference_receipts.append({'path':reference,'main_sha256':record['reference_sha256'],
                                   'main_and_rev3_reference_match':True,'rev3_mask_unchanged':True})
    for path in ['source/cloud_master_rev3_88x34.png','source/autosprite_cloud_rev3b_raw.png']:
        assert (ROOT/path).read_bytes() == baseline_bytes(path)
    sealed = json.loads((ROOT/'qa/rev4_seal_report.json').read_text())
    preflight = json.loads((ROOT/'qa/rev4_preflight.json').read_text())
    negatives = json.loads((ROOT/'qa/rev4_negative_suite.json').read_text())
    assert sealed['status'] == preflight['status'] == 'GREEN'
    assert sealed['inspected_frame_count'] == preflight['inspected_frame_count'] == 56
    assert len(negatives) == 18 and all(r['exit']==2 and r['expected_failure_detected'] for r in negatives)
    repository = ROOT.parents[2]
    changed = subprocess.check_output(['git','diff','HEAD','--name-only'],cwd=repository,text=True).splitlines()
    assert all(p.startswith('docs/art_candidates/smasher_pixel_cloud_v2/') for p in changed)
    receipt = {
        'status':'GREEN','revision':'rev4','parent':REV3,
        'timestamp_utc':datetime.now(timezone.utc).isoformat(),
        'branch':subprocess.check_output(['git','branch','--show-current'],cwd=repository,text=True).strip(),
        'main_readonly_paths_sha256':runtime,'approved_sources':reference_receipts,
        'candidate_and_layer_hashes_match_contract':True,
        'rev3_master_and_autosprite_raw_preserved':True,
        'main_tree_writes':0,'main_index_writes':0,'runtime_path_inset_manifest_writes':0,
        'current_seal':'qa/rev4_seal_report.json','current_seal_sha256':digest(ROOT/'qa/rev4_seal_report.json'),
        'preflight_status':preflight['status'],'negative_controls':negatives,
        'visual_qa':'All 56 candidate cells viewed at 2x; first-frame three-way comparison at 4x; cloud outlines compared on light matte at 8x. Native outline-only diff seals cover all pixels.',
        'godot_runtime_gates_run':False,'runtime_promotion':False,
        'art_approval_and_landing':'control tower; review_pending'}
    (ROOT/'qa/rev4_scope_receipt.json').write_text(json.dumps(receipt,indent=2)+'\n',encoding='utf-8')
    print('NR_ART_1_REV4_AUDIT: GREEN / 5 approved sources and masks unchanged / main-runtime writes=0')


if __name__ == '__main__':
    audit()
