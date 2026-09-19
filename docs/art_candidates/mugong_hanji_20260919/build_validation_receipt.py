"""Collect exact validation evidence without treating baseline import RED as green."""
import json, hashlib, subprocess, shutil
from pathlib import Path
import numpy as np
from PIL import Image
HERE=Path(__file__).resolve().parent; ROOT=HERE.parents[2]
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
out=HERE/'validation'; out.mkdir(exist_ok=True)
logs={
 'smoke_initial':HERE/'smoke_gate.log',
 'smoke_catalog_refresh':HERE/'smoke_count_refresh.log',
 'warning_final':HERE/'warning_gate_final.log',
 'headless':HERE/'headless_gate.log',
 'editor_import_baseline_red':ROOT/'godot/.godot/codex_logs/mugong_hanji_Import_34456_20260919062319407.log',
 'vulkan_1920x1080':ROOT/'godot/.godot/codex_logs/mugong_hanji_Visual_42944_20260919063345925.log',
 'vulkan_2020x1246':ROOT/'godot/.godot/codex_logs/mugong_hanji_Visual_31668_20260919063508408.log'}
for label,p in logs.items():
    shutil.copyfile(p,out/(label+'.txt'))
baseline=[]
for path in ['godot/tests/support/tower_ascent_resume_entry_fixture.gd','godot/tests/smasher_cloud_rev4_windowed_qa.gd','godot/tests/smasher_void_phantom_smoke.gd','godot/tests/tower_ascent_run_settlement_smoke.gd','godot/scripts/ai/boss_ai_state.gd']:
    base=subprocess.check_output(['git','show','HEAD:'+path],cwd=ROOT).replace(b'\r\n',b'\n')
    current=(ROOT/path).read_bytes().replace(b'\r\n',b'\n')
    assert base==current,path
    baseline.append({'path':path,'head_equal_lf':True,'sha256_lf':hashlib.sha256(base).hexdigest()})
checks=[]
for e in json.loads((HERE/'final_manifest.json').read_text(encoding='utf-8'))['entries']:
    still=np.array(Image.open(HERE/e['static']).convert('RGBA')); n=still.shape[0]
    y,x=np.mgrid[:n,:n]; radius=np.sqrt((x-(n-1)/2)**2+(y-(n-1)/2)**2)/(n/2)
    # The complete cell border is empty, including RGB under alpha zero.
    assert not np.any(still[0]) and not np.any(still[-1]) and not np.any(still[:,0]) and not np.any(still[:,-1])
    assert not np.any(still[still[:,:,3]==0])
    assert still[n//2,n//2,3]>=243
    row={'id':e['id'],'static_sha256':sha(HERE/e['static']),'edge_rgba_zero':True,'center_alpha':int(still[n//2,n//2,3])}
    if e.get('sheet'):
        sheet=np.array(Image.open(HERE/e['sheet']).convert('RGBA')); frames=[sheet[:,i*n:(i+1)*n] for i in range(8)]
        assert np.array_equal(frames[0],still)
        # Actual gold/paper perimeter is near r=0.97. At r=0.92 some approved
        # blue strokes still occupy the disc; Lanczos can vary 1 LSB there.
        fixed=(radius>0.96)|((x>n*0.76)&(y>n*0.73))
        for f in frames:
            assert np.array_equal(f[:,:,3],still[:,:,3])
            if not np.array_equal(f[fixed],still[fixed]):
                changed=np.any(f!=still,axis=2)&fixed
                print('FIXED_REGION_DIFF',e['id'],int(changed.sum()),np.argwhere(changed).tolist()[:10],int(np.abs(f.astype(int)-still.astype(int))[changed].max()))
            assert np.array_equal(f[fixed],still[fixed]),e['id']
        seam=float(np.abs(frames[-1][:,:,:3].astype(float)-frames[0][:,:,:3]).mean())
        row.update(frame0_exact=True,all_frame_alpha_exact=True,fixed_outer_and_seal_exact=True,seam_mean_rgb_delta=seam)
    checks.append(row)
receipt={'base':subprocess.check_output(['git','rev-parse','HEAD'],cwd=ROOT,text=True).strip(),
 'scope':'19 static + 9 animated perk assets; no main landing',
 'focused_smokes':{'pass':4,'initial_stale_catalog_count_red':'21 expected vs 23 current; refreshed exact count, rerun passed'},
 'warnings':{'paths':3,'warnings':0},'headless':'pass graceful shutdown wrapper exit 0',
 'vulkan':{'resolutions':[[1920,1080],[2020,1246]],'pages_per_resolution':10,'fixture':'production owners and consumers; not interactive live gameplay'},
 'editor_import':{'engine_exit':0,'wrapper_exit':1,'error_lines':11,'scope_import_barrier':'28/28 source MD5 current','unchanged_baseline_files':baseline},
 'nightly':'not run','asset_checks':checks,
 'logs':{k:{'path':'validation/'+k+'.txt','sha256':sha(out/(k+'.txt'))} for k in logs}}
(HERE/'validation_receipt.json').write_text(json.dumps(receipt,indent=2)+'\n')
print('HANJI_VALIDATION_RECEIPT: ok assets=19 frames=72 fixed_outer_alpha_and_fallback=exact baseline_files=5')
