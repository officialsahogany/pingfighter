import subprocess, json, re
from pathlib import Path
root=Path(__file__).resolve().parents[2]
commits=['d00438a62','d7f427670','b1f90ecce','f782c17ff']
def git(*args):
    return subprocess.check_output(['git','-C',str(root),*args]).decode('utf-8')
import argparse
parser=argparse.ArgumentParser()
parser.add_argument('--output', required=True)
args=parser.parse_args()
output_root=Path(args.output).resolve()
output_root.mkdir(parents=True, exist_ok=True)
report={}
for commit in commits:
    paths=git('diff','--name-only',commit+'^',commit,'--','godot/scripts').splitlines()
    report[commit]=[]
    for path in paths:
        if not path.endswith('.gd'): continue
        patch=git('diff','--unified=0',commit,commit+'^','--',path)
        if 'deleted file mode' in patch:
            report[commit].append({'path':path,'result':'added module; keep dormant to preserve later dependencies'})
            continue
        current=git('show','91f719e5e:'+path)
        reference=git('show',commit+':'+path).splitlines()
        missing=[]
        changes=[]
        hunks=list(re.finditer(r'^@@ -(\d+)(?:,(\d+))? \+\d+(?:,\d+)? @@[^\n]*\n',patch,re.M))
        for hi in range(len(hunks)-1,-1,-1):
            header=hunks[hi]
            hunk=patch[header.end():hunks[hi+1].start() if hi+1<len(hunks) else len(patch)]
            oldpos=int(header[1])-1
            oldcount=int(header[2]) if header[2] is not None else 1
            old=''.join(line[1:]+'\n' for line in hunk.splitlines() if line.startswith('-'))
            new=''.join(line[1:]+'\n' for line in hunk.splitlines() if line.startswith('+'))
            if commit=='d7f427670' and old=='\t_floor_title_chrome.draw(canvas, view_rect, reveal_visual)\n\n':
                # E placed its overlay immediately after this call. Preserve
                # that later call and replace only D's complete statement.
                old=old.rstrip('\n')+'\n'
            if commit=='d7f427670' and path.endswith('tower_ascent_flow_renderer.gd') and ('const FloorTitleChrome' in old or 'var _floor_title_chrome' in old or old.strip()=='_floor_title_chrome.prewarm_assets()'):
                changes.append({'dependency_retained_for_E_anchors':old})
                continue
            if old and current.count(old)==1:
                changes.append({'old':old,'new':new})
                current=current.replace(old,new,1)
            elif old and current.count(old)>1:
                owner=next((reference[i] for i in range(oldpos,-1,-1) if reference[i].startswith('func ') or reference[i].startswith('static func ')),None)
                if owner and current.count(owner)==1:
                    start=current.index(owner)
                    endmatch=re.search(r'\n(?:static )?func ',current[start+len(owner):])
                    end=start+len(owner)+endmatch.start() if endmatch else len(current)
                    body=current[start:end]
                    if body.count(old)==1:
                        current=current[:start]+body.replace(old,new,1)+current[end:]
                        changes.append({'old':old,'new':new,'owner':owner})
                        continue
                missing.append({'old':old[:200],'count':current.count(old)})
            elif oldcount==0:
                # An insertion uses a unique unchanged suffix from the source
                # revision. Process backwards so earlier hunk offsets stay valid.
                inserted=False
                for width in range(1,15):
                    anchor='\n'.join(reference[oldpos+1:oldpos+1+width])
                    if anchor and current.count(anchor)==1:
                        current=current.replace(anchor,new+anchor,1)
                        changes.append({'insert_before':anchor,'new':new})
                        inserted=True
                        break
                if not inserted: missing.append({'insert_at':oldpos+1})
            else:
                missing.append({'old':old[:200],'count':current.count(old) if old else -1})
        report[commit].append({'path':path,'exact_hunks':len(changes),'conflicts':missing})
        out=output_root/commit/path
        out.parent.mkdir(parents=True,exist_ok=True)
        out.write_text(current,encoding='utf-8')
def functions(source):
    matches=list(re.finditer(r'^(?:static )?func (\w+)\(',source,re.M))
    return {m[1]:source[m.start():matches[i+1].start() if i+1<len(matches) else len(source)] for i,m in enumerate(matches)}

# These commits have repeated identical call arguments. The named production
# functions have no intervening edits at the pinned base: verify that fact and
# restore their exact parent bodies rather than guessing an occurrence.
for commit,path in [('f782c17ff','godot/scripts/tower_ascent/tower_ascent_flow_renderer.gd'),('d7f427670','godot/scripts/characters/runtime_perk_modal_input.gd')]:
    before=functions(git('show',commit+'^:'+path))
    after=functions(git('show',commit+':'+path))
    current=git('show','91f719e5e:'+path)
    heads=functions(current)
    changed=[]
    for name,body in before.items():
        if body==after.get(name): continue
        if name not in heads:
            current += '\n\n'+body
        elif heads[name]==after.get(name):
            current=current.replace(heads[name],body,1)
        else:
            raise RuntimeError('Intervening edit prevents exact function reverse: '+name)
        changed.append(name)
    (output_root/commit/path).write_text(current,encoding='utf-8')
    report[commit]=[row for row in report[commit] if row['path']!=path]
    report[commit].append({'path':path,'exact_parent_functions':changed,'conflicts':[]})
for commit,rows in report.items():
    for row in rows:
        if row.get('conflicts'): raise RuntimeError((commit,row))
(output_root/'audit.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf-8')
print('FB23_R1_REVERSE_FIXTURES_OK commits=4 conflicts=0')
