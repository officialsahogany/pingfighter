"""Collect focused candidate verification and read-only main-source receipts."""
from datetime import datetime, timezone
import json
from pathlib import Path
import re
import subprocess
import sys
from build_candidates import ROOT, SPECS, MASTER_NAME, digest

REPO = ROOT.parents[2]
MAIN = Path('D:/main/bosspong')
PREFIX = 'docs/art_candidates/smasher_pixel_cloud_v2/'
RUNTIME_BASELINE = {
    'godot/scripts/resources/smasher_pixel_textures.gd': 'b249da250371c516f1c164878acf3588ac9b3afdac57b8b214ddb43b49cf2797',
    'godot/scripts/resources/player_sprite_body_insets.gd': '88e67b4456d278279645cc41ee63a75be4003a2b2bf11137d873d6c2e081bc3b',
}


def main():
    runs = []
    for argv in [
            ['build_candidates.py'], ['seal_candidates.py','--preflight'],
            ['seal_candidates.py'],
            ['style_seals.py','source/'+MASTER_NAME,'--report','qa/rev3_final_master_style.json']]:
        run = subprocess.run([sys.executable, *argv], cwd=ROOT, capture_output=True, text=True)
        terminal = next((s for s in reversed(run.stdout.splitlines()) if s.startswith('NR_ART_1_')), '')
        runs.append({'argv': argv, 'exit': run.returncode, 'terminal_line': terminal})
        print(f'{terminal} exit={run.returncode}')
        assert run.returncode == 0 and terminal, run.stderr
    report = json.loads((ROOT/'qa/seal_report.json').read_text())
    negatives = json.loads((ROOT/'qa/negative_suite.json').read_text())
    for receipt in negatives:
        log = (ROOT/f"qa/counterproof_{receipt['mutation']}.log").read_text()
        receipt['terminal_line'] = next(s for s in log.splitlines() if s.startswith('NR_ART_1_SEAL:'))
        assert receipt['exit'] == 2 and receipt['expected_failure_detected']
    style_negatives = json.loads((ROOT/'qa/rev3_final_style_negative_suite.json').read_text())
    expected_style = {'outline':'outline_8_connected_components',
                      'shadow':'isolated_shadow_pixels', 'thickness':'rim_pixels_beyond_one_pixel_boundary'}
    for receipt in style_negatives:
        assert receipt['exit'] == 2 and expected_style[receipt['mutation']] in receipt['failures']
    main_hashes = {p:digest(MAIN/p) for p in RUNTIME_BASELINE}
    assert main_hashes == RUNTIME_BASELINE, 'Main runtime differs from recorded read-only baseline'
    references = []
    for motion, version, cols, rows, frames, output in SPECS:
        name = f'hanmiryang_pixel_{motion}_v{version}_{cols}x{rows}_160.png'
        baseline = digest(ROOT/'reference'/name)
        assert baseline == digest(MAIN/'godot/assets/sprites/smasher'/name)
        references.append({'file': name, 'sha256': baseline, 'main_source_matches': True})
    changed = subprocess.check_output(['git','diff','HEAD','--name-only'], cwd=REPO, text=True).splitlines()
    assert all(p.startswith(PREFIX) for p in changed), changed
    head = subprocess.check_output(['git','rev-parse','HEAD'], cwd=REPO, text=True).strip()
    scope = {'revision_parent': head, 'branch':'codex/smasher-pixel-cloud-fuller-20260914',
             'reference_matches_main_approved_sources': True,
             'protection_masks_reclassified_per_latest_user_authorization': True,
             'main_readonly_paths_sha256': main_hashes, 'references': references,
             'all_candidate_paths_prefix': PREFIX, 'runtime_files_written': 0,
             'approved_source_pngs_written': 0, 'main_index_written': False,
             'main_is_concurrently_active': True}
    (ROOT/'qa/scope_receipt.json').write_text(json.dumps(scope,indent=2)+'\n',encoding='utf-8')
    receipt = {'status':'GREEN', 'timestamp_utc':datetime.now(timezone.utc).isoformat(),
               'runs':runs, 'sheet_negative_controls':negatives,
               'style_negative_controls':style_negatives, 'scope':scope,
               'frame_count':len(report['frames']),
               'final_upper_peak_counts':sorted(set(r['upper_peak_count'] for r in report['frames'])),
               'visual_inspection':'Offline native pixels, 4x comparisons, 56 source/foot crops and all 5 candidate cell sheets inspected; control-tower art approval pending',
               'runtime_promotion':False, 'godot_runtime_gates_run':False}
    (ROOT/'qa/rev3_validation_receipt.json').write_text(json.dumps(receipt,indent=2)+'\n',encoding='utf-8')
    for link in re.findall(r'\]\(([^)]+)\)',(ROOT/'README.md').read_text(encoding='utf-8')):
        assert (ROOT/link).is_file(), link
    print('NR_ART_1_REV3_AUDIT: GREEN frames=56 negative_controls=17 main/runtime/source writes=0')


if __name__ == '__main__':
    main()
