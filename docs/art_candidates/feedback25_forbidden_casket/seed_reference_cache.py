"""Copy only byte-matched pre-existing imports; never materialize an import."""
from pathlib import Path
import hashlib
import json
import re
import shutil

ROOT = Path(__file__).resolve().parent
PROJECT = ROOT.parents[2] / 'godot'
DONORS = [Path('C:/codex_gate_trees/fb24_d_ui_chrome_20260911/godot'),
          Path('D:/main/bosspong/godot')]
PATHS = ['assets/fonts/NanumSquareB.ttf', 'assets/fonts/NanumBrushScript-Regular.ttf',
         'assets/sprites/items/pandora_legacy.png', 'assets/sprites/items/pandora_box.png',
         'assets/sprites/items/wall_icon_hq_v1.png',
         'assets/sprites/items/pokhwatan_icon_imagegen_v1.png',
         'assets/sprites/items/pandora_box_icon_hq_v1.png']


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    assert not Path('D:/tmp/stutter_audit_0902/LANE_BUSY.flag').exists(), 'Measurement lane busy'
    rows = []
    for relative in PATHS:
        target = PROJECT / relative
        sidecar = Path(str(target) + '.import')
        assert target.is_file() and sidecar.is_file(), relative
        source_sha = digest(target)
        import_text = sidecar.read_text(encoding='utf-8-sig')
        row = {'resource':relative,'source_sha256':source_sha,'copied':[],'unavailable':[]}
        for cache_path in sorted(set(re.findall(r'"(res://\.godot/imported/[^"\n]+)"',import_text))):
            cache_relative = cache_path.removeprefix('res://')
            selected = None
            for donor in DONORS:
                origin, origin_import = donor/relative, Path(str(donor/relative)+'.import')
                cache = donor/cache_relative
                if not all(p.is_file() for p in (origin,origin_import,cache)):
                    continue
                if digest(origin) != source_sha or origin_import.read_text(encoding='utf-8-sig') != import_text:
                    continue
                selected=(donor,cache)
                break
            if selected is None:
                row['unavailable'].append(cache_relative)
                continue
            donor,cache=selected
            destination=PROJECT/cache_relative
            assert destination.resolve().is_relative_to((PROJECT/'.godot/imported').resolve())
            assert shutil.disk_usage(PROJECT).free-cache.stat().st_size >= 80*1024**3
            expected=digest(cache)
            if destination.exists():
                assert digest(destination)==expected,'Preserve differing existing cache'
            else:
                destination.parent.mkdir(parents=True,exist_ok=True)
                shutil.copyfile(cache,destination)
            assert digest(cache)==digest(destination)==expected
            row['copied'].append({'path':cache_relative,'donor':str(donor),
                                 'sha256':expected,'bytes':cache.stat().st_size})
        rows.append(row)
    receipt={'mode':'matching existing import copy only; no Godot/editor/headless import process',
             'sources':rows,'copied_files':sum(len(r['copied']) for r in rows),
             'copied_bytes':sum(c['bytes'] for r in rows for c in r['copied']),
             'unavailable_files':sum(len(r['unavailable']) for r in rows),
             'free_bytes_after':shutil.disk_usage(PROJECT).free,
             'note':'C1 reference priming only; C2 needs the full runtime dependency cache after approval.'}
    (ROOT/'qa/reference_cache_seed_receipt.json').write_text(json.dumps(receipt,indent=2)+'\n',encoding='utf-8')
    assert receipt['copied_files']>0
    print('C1_REFERENCE_CACHE_SEED_OK',json.dumps({k:v for k,v in receipt.items() if k!='sources'}))


if __name__=='__main__':
    main()
