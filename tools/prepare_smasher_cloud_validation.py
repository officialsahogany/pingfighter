"""Bounded, hash-matched cache hydration; never imports or writes the donor."""
from pathlib import Path
import hashlib
import json
import re
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
PROJECT = ROOT / 'godot'
DONOR = Path('D:/main/bosspong/godot')
RECEIPT = PROJECT / '.godot/nr_art1_hydration.json'
BUDGET = 6 * 1024**3


def digest(path):
    with path.open('rb') as handle:
        return hashlib.file_digest(handle, 'sha256').hexdigest()


def main():
    receipt = json.loads(RECEIPT.read_text()) if RECEIPT.exists() else {'files': {}, 'bytes': 0}
    worktrees = subprocess.check_output(['git', '-C', str(ROOT), 'worktree', 'list', '--porcelain'], text=True)
    donors = [DONOR] + [Path(line[9:]) / 'godot' for line in worktrees.splitlines() if line.startswith('worktree ')]
    paths = set()
    if '--preloads' in sys.argv:
        for script in PROJECT.rglob('*.gd'):
            if '.godot' in script.parts:
                continue
            text = script.read_text(encoding='utf-8-sig')
            paths.update(re.findall(r'preload\(\s*"res://([^"\n]+\.(?:png|webp|jpg|ttf|otf|wav|ogg|mp3))"', text))
    for arg in sys.argv[1:]:
        if arg.startswith('--'):
            continue
        raw_log = Path(arg).read_bytes()
        log = raw_log.decode('utf-16' if raw_log.startswith(b'\xff\xfe') else 'utf-8-sig', errors='replace')
        log = log.replace('\r', '').replace('\n', '')
        paths.update(re.findall(r'res://((?:assets|audio|fonts)/[^"\n\r\)]+?\.(?:png|webp|jpg|jpeg|ttf|otf|wav|ogg|mp3))', log))
        for match in re.findall(r"res://((?:assets|audio|fonts)/[^'\"\)]+?\.(?:png|webp|jpg|jpeg|ttf|otf|wav|ogg|mp3))", log):
            paths.add(match.replace('\r', '').replace('\n', ''))
        # Source-image fallback errors print absolute paths; PowerShell may
        # wrap those paths in its captured text, unlike Godot's native log.
        for match in re.findall(re.escape(PROJECT.as_posix()) + r"/((?:assets|audio|fonts)/[^'\"]+?\.(?:png|webp|jpg|jpeg|ttf|otf|wav|ogg|mp3))", log):
            paths.add(match.replace('\r', '').replace('\n', ''))
    if '--audio' in sys.argv:
        for source in (PROJECT / 'assets/bgm').glob('*.ogg'):
            paths.add(source.relative_to(PROJECT).as_posix())
    if '--selection-audio' in sys.argv:
        for relative in ['scripts/ui/character_select_data.gd', 'scripts/audio/main_menu_audio_controller.gd']:
            data = (PROJECT / relative).read_text(encoding='utf-8')
            paths.update(re.findall(r'res://([^"\n]+\.(?:mp3|ogg|wav))', data))
    if '--stage1-result' in sys.argv or '--result-audio' in sys.argv:
        data = (PROJECT / 'scripts/ui/stage_clear_result_asset_loader.gd').read_text(encoding='utf-8')
        for name, path in re.findall(r'const (\w+) := "res://([^"]+)"', data):
            if '--result-audio' in sys.argv and name == 'DALJI_CLICK_VOICE_PATH':
                paths.add(path)
            if '--stage1-result' in sys.argv and name in {
                'STAGE1_BACKGROUND_PATH', 'DALJI_DEFEAT_SHEET_PATH', 'DALJI_CLICK_REACTION_SHEET_PATH',
                'SMASHER_VICTORY_SHEET_PATH', 'SMASHER_CLICK_REACTION_SHEET_PATH', 'RESULT_SCROLL_PANEL_PATH',
                'RESULT_BOX_SHEET_COMMON_PATH', 'RESULT_BOX_SHEET_GUARANTEED_MYTHIC_PATH',
            }:
                paths.add(path)
    copied = 0
    planned = []
    unresolved = []
    for relative in sorted(paths):
        target = (PROJECT / relative).resolve()
        assert target.is_relative_to(PROJECT.resolve())
        source = DONOR / relative
        if not target.exists() or not source.exists():
            unresolved.append(relative)
            continue
        raw = target.read_bytes() if target.stat().st_size < 256 else b''
        oid = re.search(rb'oid sha256:([0-9a-f]{64})', raw)
        expected = oid.group(1).decode() if oid else digest(target)
        sidecar = Path(str(target) + '.import')
        active_donor = DONOR
        if digest(source) != expected or not Path(str(source) + '.import').exists() or (sidecar.exists() and sidecar.read_bytes() != Path(str(source) + '.import').read_bytes()):
            expected_size = int(re.search(rb'size (\d+)', raw).group(1)) if oid else target.stat().st_size
            found = False
            for donor in donors:
                if donor.resolve() == PROJECT.resolve():
                    continue
                candidate = donor / relative
                candidate_import = Path(str(candidate) + '.import')
                if not candidate.exists() or candidate.stat().st_size != expected_size or not candidate_import.exists() or not sidecar.exists():
                    continue
                if candidate_import.read_bytes() != sidecar.read_bytes() or digest(candidate) != expected:
                    continue
                artifacts = re.findall(r'res://(\.godot/imported/[^"\n]+)', sidecar.read_text())
                if not all((donor / artifact).exists() for artifact in artifacts):
                    continue
                source, active_donor, found = candidate, donor, True
                break
            if not found:
                unresolved.append(relative + ': no hash-compatible registered donor')
                continue
        if digest(source) != expected:
            unresolved.append(relative + ': donor source mismatch')
            continue
        # Runtime reads imported resources. Hydrate raw pointers only for
        # explicit source-image tests, not every large cut-in encountered.
        pairs = [(source, target)] if oid and '--sources' in sys.argv else []
        donor_sidecar = Path(str(source) + '.import')
        if not sidecar.exists() or not donor_sidecar.exists() or sidecar.read_bytes() != donor_sidecar.read_bytes():
            if '--sources' not in sys.argv:
                unresolved.append(relative + ': import settings mismatch/missing')
                continue
            artifacts = []  # Raw WAV/OGG loaders need no editor sidecar.
        else:
            artifacts = set(re.findall(r'res://(\.godot/imported/[^"\n]+)', sidecar.read_text()))
        for artifact in artifacts:
            a = active_donor / artifact
            if not a.exists():
                unresolved.append(artifact)
                continue
            pairs.extend([(a, PROJECT / artifact), (a.with_suffix('.md5'), (PROJECT / artifact).with_suffix('.md5'))])
        for src, dst in pairs:
            if not src.exists():
                continue
            key = str(dst.relative_to(PROJECT)).replace('\\', '/')
            sha = digest(src)
            if dst.exists() and digest(dst) == sha:
                continue
            size = src.stat().st_size
            if '--preview' in sys.argv:
                planned.append({'path': key, 'bytes': size})
                continue
            assert receipt['bytes'] + size <= BUDGET, 'Declared 6 GiB hydration limit exceeded'
            assert shutil.disk_usage(PROJECT).free > size + 4 * 1024**3, 'Insufficient bounded validation space'
            dst.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(src, dst)
            assert digest(dst) == sha
            receipt['files'][key] = {'sha256': sha, 'bytes': size, 'source': str(src)}
            receipt['bytes'] += size
            copied += 1
            RECEIPT.parent.mkdir(parents=True, exist_ok=True)
            RECEIPT.write_text(json.dumps(receipt, indent=2) + '\n')
    if '--preview' in sys.argv:
        print(json.dumps({'planned_bytes': sum(p['bytes'] for p in planned), 'planned_files': len(planned), 'largest': sorted(planned, key=lambda p: p['bytes'], reverse=True)[:8], 'unresolved': unresolved[:40]}, indent=2))
        return
    RECEIPT.parent.mkdir(parents=True, exist_ok=True)
    RECEIPT.write_text(json.dumps(receipt, indent=2) + '\n')
    print(json.dumps({'requested': len(paths), 'copied': copied, 'cumulative_bytes': receipt['bytes'], 'unresolved': unresolved[:40]}, indent=2))


if __name__ == '__main__':
    main()
