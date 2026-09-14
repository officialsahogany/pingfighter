"""Reuse all rev3 geometry/mask legs; add source-anchored ink and strict diff legs."""
import argparse
import json
import subprocess
import sys
import numpy as np
from PIL import Image
import seal_candidates as geometry
from build_candidates import ROOT, SPECS, digest, cell_from_sheet
from build_rev4 import REV3, MASTER, OUTLINE, PALETTE, baseline, baseline_bytes, protected, source_outline
from style_seals import assess, inner_boundary

ORIGINAL_MUTATE = geometry.mutate
ORIGINAL_READ = geometry.read
REDIRECT = {ROOT/f'qa/{s[0]}_cloud_layer.png':ROOT/f'qa/{s[0]}_rev4_cloud_layer.png' for s in SPECS}


def mutate(name, candidate, original):
    result = candidate.copy()
    if name == 'outline_color':
        result[96,56] = (206,167,101,255)
    elif name == 'old_navy':
        rim = inner_boundary(baseline('qa/idle_cloud_layer.png')[:,:,3]>0)
        result[rim & ~protected('idle')] = (27,30,62,255)
    elif name == 'layer_color':
        pass  # The layer read is mutated instead of the final PNG.
    elif name == 'non_outline':
        result[114,52] = (206,167,101,255)
    else:
        result = ORIGINAL_MUTATE(name,candidate,original)
        if name == 'final_thickness':
            result[97,56] = OUTLINE
    return result


def inspect(counterproof=None, preflight=False):
    def current_read(path):
        image = ORIGINAL_READ(REDIRECT.get(path,path))
        if counterproof == 'layer_color' and path == ROOT/'qa/idle_cloud_layer.png':
            image[96,56] = (206,167,101,255)
        return image
    # Explicitly configure the unchanged geometry/foot/occlusion verifier for
    # the versioned donor and sampled v1 outline. Rev3 default callers stay valid.
    geometry.MASTER_NAME = MASTER
    geometry.CLOUD_PALETTE = PALETTE
    geometry.assess = lambda rgba: assess(rgba,OUTLINE)
    geometry.read = current_read
    geometry.mutate = mutate
    report = geometry.inspect(counterproof,preflight)
    failures = report['failures']
    sample = source_outline()
    assert tuple(sample['rgba']) == OUTLINE
    contract = json.loads((ROOT/'candidate_contract.json').read_text())
    prior_contract = json.loads(baseline_bytes('candidate_contract.json'))
    if contract['cloud_palette_rgba'] != PALETTE.tolist():
        failures.append('palette_snap_allowlist')
    if contract['seals']['outline_color_equals_v1'] != sample:
        failures.append('v1_outline_color_contract')
    master3 = baseline('source/cloud_master_rev3_88x34.png')
    master4 = ORIGINAL_READ(ROOT/'source'/MASTER)
    boundary3 = inner_boundary(master3[:,:,3]>0)
    if geometry.changed(master3,master4,~boundary3):
        failures.append('master:rev3_non_outline_diff')
    if not np.array_equal(master3[:,:,3],master4[:,:,3]):
        failures.append('master:rev3_alpha_diff')
    ink_only = []
    for record, previous, spec in zip(contract['sheets'],prior_contract['sheets'],SPECS,strict=True):
        motion, version, cols, rows, frames, name = spec
        old = baseline(name)
        new = ORIGINAL_READ(ROOT/name)
        v1 = ORIGINAL_READ(ROOT/record['reference'])
        if counterproof and motion == 'idle':
            new = mutate(counterproof,new,v1)
        if new.shape != old.shape:
            continue  # The geometry grid leg already reports this failure.
        layer3 = baseline(f'qa/{motion}_cloud_layer.png')
        layer4 = current_read(ROOT/f'qa/{motion}_cloud_layer.png')
        edge = inner_boundary(layer3[:,:,3]>0)
        char = protected(motion)
        visible_edge = edge & ~char
        alpha_diff = int(np.count_nonzero(new[:,:,3] != old[:,:,3]))
        non_outline_diff = geometry.changed(old,new,~visible_edge)
        color_mismatch = int(np.count_nonzero(~np.all(new[visible_edge] == OUTLINE,1)))
        layer_non_outline_diff = geometry.changed(layer3,layer4,~edge)
        row = {'motion':motion,'alpha_diff_vs_rev3':alpha_diff,
               'non_outline_diff_vs_rev3':non_outline_diff,
               'outline_color_mismatch_pixels':color_mismatch,
               'layer_non_outline_diff_vs_rev3':layer_non_outline_diff,
               'visible_outline_pixel_count':int(visible_edge.sum()),
               'changed_pixel_count':int(np.any(old != new,2).sum())}
        ink_only.append(row)
        for label, count in [('rev3_alpha_diff',alpha_diff),
                             ('rev3_non_outline_diff',non_outline_diff),
                             ('outline_color_mismatch_pixels',color_mismatch),
                             ('layer_rev3_non_outline_diff',layer_non_outline_diff)]:
            if count:
                failures.append(motion+':'+label)
        if record['frames'] != previous['frames'] or record['grid'] != previous['grid']:
            failures.append(motion+':rev3_frame_contract_diff')
        if (ROOT/f'qa/{motion}_protection_masks.png').read_bytes() != baseline_bytes(f'qa/{motion}_protection_masks.png'):
            failures.append(motion+':rev3_mask_changed')
        if not counterproof and digest(ROOT/record['cloud_layer']) != record['cloud_layer_sha256']:
            failures.append(motion+':layer_hash')
    report.update({'status':'RED' if failures else 'GREEN', 'revision':'rev4',
                   'outline_reference':sample, 'palette_snap_allowed':PALETTE.tolist(),
                   'preserved_revision':REV3, 'strict_outline_only_diff':ink_only,
                   'inspected_frame_count':len(report['frames'])})
    return report


def negative_suite():
    cases = {'grid':':grid','character':':character','foot':':foot',
             'center':':center','height':':height','width':':width',
             'upper_peaks':':upper_peaks','bottom':':bottom','margin':':margin',
             'palette':':palette','temporal':':temporal',
             'final_outline':':final_outline_8_connected_components',
             'final_thickness':':final_rim_pixels_beyond_one_pixel_boundary',
             'final_shadow':':final_isolated_shadow_pixels',
             'outline_color':':outline_color_mismatch_pixels',
             'old_navy':':outline_color_mismatch_pixels',
             'layer_color':':layer_outline_color_mismatch_pixels',
             'non_outline':':rev3_non_outline_diff'}
    receipts = []
    for case, leg in cases.items():
        run = subprocess.run([sys.executable,__file__,'--counterproof',case],capture_output=True,text=True)
        result = json.loads((ROOT/f'qa/rev4_counterproof_{case}.json').read_text())
        detected = run.returncode == 2 and any(f.endswith(leg) for f in result['failures'])
        terminal = next((s for s in run.stdout.splitlines() if s.startswith('NR_ART_1_REV4_SEAL:')),'')
        receipts.append({'mutation':case,'exit':run.returncode,'terminal_line':terminal,
                         'expected_leg':leg,'expected_failure_detected':detected})
        print(f'NR_ART_1_REV4_NEGATIVE: {case} exit={run.returncode} detected={detected}',flush=True)
    (ROOT/'qa/rev4_negative_suite.json').write_text(json.dumps(receipts,indent=2)+'\n',encoding='utf-8')
    success = all(r['expected_failure_detected'] for r in receipts)
    print('NR_ART_1_REV4_NEGATIVE_SUITE:', 'GREEN' if success else 'RED')
    return 0 if success else 2


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--counterproof')
    parser.add_argument('--preflight',action='store_true')
    parser.add_argument('--negative-suite',action='store_true')
    args = parser.parse_args()
    if args.negative_suite:
        raise SystemExit(negative_suite())
    result = inspect(args.counterproof,args.preflight)
    if args.counterproof:
        result['frames'] = [r for r in result['frames'] if r['motion']=='idle' and r['frame']<2]
    name = f'rev4_counterproof_{args.counterproof}.json' if args.counterproof else ('rev4_preflight.json' if args.preflight else 'rev4_seal_report.json')
    (ROOT/'qa'/name).write_text(json.dumps(result,indent=2)+'\n',encoding='utf-8')
    print(f"NR_ART_1_REV4_SEAL: {result['status']} frames={result['inspected_frame_count']} failures={len(result['failures'])}")
    for failure in result['failures'][:15]:
        print(failure)
    raise SystemExit(2 if result['failures'] else 0)
