"""Regression test for .claude/hooks/block_whole_tree_search.py.

Every case runs twice: through evaluate() directly, and end to end through the
exact command string in .claude/settings.json (Git Bash prefilter + `py -3`).
The second leg is the one that catches prefilter gaps (2026-10-04 review: an
upper-case SELECT-STRING and a quoted 'rg' never reached the checker).
Nothing here runs a search; the hook only parses the command text.
"""

import base64
import importlib.util
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from concurrent.futures import ThreadPoolExecutor
from unittest import mock

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
# Counterproof seam: point at another copy of .claude/ (for example the previous commit's).
HOOK_ROOT = os.environ.get("WHOLE_TREE_HOOK_TEST_ROOT", REPO)
HOOK_PATH = os.path.join(HOOK_ROOT, ".claude", "hooks", "block_whole_tree_search.py")
SETTINGS_PATH = os.path.join(HOOK_ROOT, ".claude", "settings.json")
OUTSIDE = tempfile.gettempdir()


def bash_path(path):
    """Git Bash spelling of an absolute Windows path: C:\\a\\b -> /c/a/b."""
    drive, rest = os.path.splitdrive(path)
    rest = rest.replace("\\", "/")
    return "/" + drive[0].lower() + rest if drive.endswith(":") else rest


# Absolute spellings of this checkout, so the cases follow the repository wherever it lives.
REPO_WIN = REPO.replace("/", "\\")
REPO_BASH = bash_path(REPO)
PARENT_BASH = bash_path(os.path.dirname(REPO))


def load_hook():
    spec = importlib.util.spec_from_file_location("block_whole_tree_search", HOOK_PATH)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def encoded(ps):
    return base64.b64encode(ps.encode("utf-16-le")).decode("ascii")


B, A = True, False
# (blocked?, tool, cwd relative to the repo or absolute, command)
CASES = [
    # 2026-10-04 review findings, verbatim.
    (B, "Bash", "", "git grep -n needle -- godot tools"),
    (B, "PowerShell", "", "Get-ChildItem godot -Recurse | SELECT-STRING needle"),
    (B, "Bash", "", "'rg' --no-ignore -n needle ."),
    (B, "Bash", "", "rg --no-ignore needle -g '*' ."),
    (B, "Bash", "", "grep -rn needle godot --include='*'"),
    (B, "Bash", "", "timeout --signal TERM 120 grep -rn needle godot"),
    # 2026-09-23 commands that saturated D:.
    (B, "Bash", "", "grep -rln character_select_live2d_touch_cursor_qa godot/ docs/ .github/"),
    (B, "Bash", "", "rg -l --no-ignore -S foo --glob '!*.import' --glob '!.godot/**' ."),
    (B, "Bash", "", "git grep -n -i -I foo"),
    # grep -r
    (B, "Bash", "", "grep -rn UI-008 --include=*.md ."),
    (B, "Bash", "", "GREP -RN needle godot"),
    (B, "Bash", "", "grep --recursive needle docs"),
    (B, "Bash", "", "grep --rec needle docs"),
    (B, "Bash", "", "grep -rn needle godot --include='*.png'"),
    (B, "Bash", "", "grep -rn needle godot --include='*.gd' --include='*'"),
    (B, "Bash", "", "grep -rn needle godot --include='*.{gd,png}'"),
    (B, "Bash", "", "grep -rn needle godot --include='*.*'"),
    (B, "Bash", "", "grep -rn needle godot --include='test_*'"),
    (B, "Bash", "", "grep -rn needle godot/assets/ui/character_live2d"),
    (B, "Bash", "", "grep -rn needle godot/scripts godot"),
    (B, "Bash", "", "grep -rn needle {godot,tools}"),
    (B, "Bash", "", "grep -r needle " + REPO_BASH),
    (B, "Bash", "", "grep -r needle " + PARENT_BASH),
    (B, "Bash", "C:/", "grep -r needle '%s\\godot'" % REPO_WIN),
    (B, "Bash", "", "\"C:\\Program Files\\Git\\usr\\bin\\grep.exe\" -rln needle godot/ docs/"),
    (B, "Bash", "", "grep -r needle > out.txt"),
    (B, "Bash", "", "grep -rn needle godot 2>&1 | head -5"),
    (B, "Bash", "", "x=$(grep -r needle .); echo $x"),
    (B, "Bash", "", "ls | grep x; grep -r \"a|b\" ."),
    (B, "Bash", "", "grep -n needle godot/**/*"),
    (B, "Bash", "", "git commit -m '한글 메시지' && grep -rn needle godot"),
    # wrappers, cd chains, variables
    (B, "Bash", "", "timeout -k 5 120 grep -rn needle godot"),
    (B, "Bash", "", "timeout --kill-after=5 120 grep -rn needle godot"),
    (B, "Bash", "", "timeout -s TERM 120 rg --no-ignore needle ."),
    (B, "Bash", "", "nice -n 10 grep -rn needle godot"),
    (B, "Bash", "", "ionice -c 3 grep -rn needle godot"),
    (B, "Bash", "", "env FOO=1 grep -rn needle godot"),
    (B, "Bash", "", "env -C godot grep -rn needle ."),
    (B, "Bash", "", "stdbuf -oL grep -rn needle godot"),
    (B, "Bash", "", "nohup grep -rn needle godot"),
    (B, "Bash", "", "cd godot && grep -rn needle ."),
    (B, "Bash", "", "cd %s && grep -rn needle docs" % REPO_BASH),
    (B, "Bash", "", "R=%s; grep -rn needle \"$R/godot\"" % REPO_BASH),
    (B, "Bash", "", "export R=%s; rg --no-ignore needle \"${R}\"" % REPO_BASH),
    (B, "Bash", "", "grep -rn needle \"$CLAUDE_PROJECT_DIR/godot\""),
    # rg
    (B, "Bash", "", "rg -uu needle"),
    (B, "Bash", "", "rg -n --hidden needle"),
    (B, "Bash", "", "rg -a needle godot"),
    (B, "Bash", "", "rg --binary needle docs"),
    (B, "Bash", "", "rg --no-ignore -t all needle ."),
    (B, "Bash", "", "rg --no-ignore -g '*.gd' -g '*' needle ."),
    (B, "Bash", "", "rg --no-ignore -g '!*.png' needle godot"),
    (B, "Bash", "", "rg --no-ignore --max-filesize 100G needle ."),
    (B, "Bash", "", "rg --no-ignore --type-add 'x:*' -t x needle ."),
    (B, "Bash", "", "RG --no-ignore needle ."),
    # git grep / ls-files
    (B, "Bash", "", "git grep needle -- '*'"),
    (B, "Bash", "", "git grep needle -- 'godot/*'"),
    (B, "Bash", "", "git grep needle -- ':!*.png'"),
    (B, "Bash", "", "git grep needle -- '*.gd' godot"),
    (B, "Bash", "", "git grep needle -- ':/'"),
    (B, "Bash", "godot/scripts", "git grep needle -- ':(top)docs'"),
    (B, "Bash", "", "git -C godot grep needle"),
    (B, "Bash", "", "cd godot && git grep needle"),
    (B, "Bash", "", "git --no-pager grep -nI needle"),
    (B, "Bash", "", "git grep --untracked -n needle -- docs"),
    (B, "Bash", "", "git ls-files | xargs grep -l needle"),
    (B, "Bash", "", "git ls-files -o --exclude-standard -z -- docs | xargs -0 rg needle"),
    (B, "Bash", "", "git ls-files -- '*.png' | xargs grep -l needle"),
    # find
    (B, "Bash", "", "find godot -type f -exec grep -l needle {} +"),
    (B, "Bash", "", "find . -name '*' -exec grep needle {} \\;"),
    (B, "Bash", "", "find godot -type f | xargs grep -l needle"),
    (B, "Bash", "", "find godot -name '*.gd' -o -name '*.png' | xargs grep -l needle"),
    (B, "Bash", "", "find docs -type f -exec sh -c 'grep needle \"$1\"' _ {} \\;"),
    (B, "Bash", "", "rg --files godot | xargs grep -l needle"),
    # nested shells
    (B, "Bash", "", "bash -c \"grep -rn needle godot\""),
    (B, "Bash", "", "bash -lc 'rg --no-ignore needle .'"),
    (B, "Bash", "", "bash -euo pipefail -c 'grep -rn needle docs'"),
    (B, "Bash", "", "sh -c 'cd godot && grep -rn needle .'"),
    (B, "Bash", "", "powershell -NoProfile -Command \"Get-ChildItem -Recurse | Select-String needle\""),
    (B, "Bash", "", "pwsh -c \"gci -r godot | sls needle\""),
    (B, "Bash", "", "powershell -EncodedCommand " + encoded("Get-ChildItem -Recurse | Select-String needle")),
    (B, "Bash", "", "powershell.exe -ExecutionPolicy Bypass -Command \"Get-ChildItem godot -Recurse | Select-String x\""),
    (B, "Bash", "", "cmd /c \"findstr /s needle *\""),
    (B, "Bash", "", "env -S 'grep -rn needle godot'"),
    # PowerShell
    (B, "PowerShell", "", "Get-ChildItem -Recurse -File | Select-String -Pattern needle"),
    (B, "PowerShell", "", "Set-Location godot; Get-ChildItem -Recurse | Select-String needle"),
    (B, "PowerShell", "", "Get-ChildItem -Path godot -Recurse -Filter * | Select-String needle"),
    (B, "PowerShell", "", "Get-ChildItem godot -Recurse -Include *.png,*.gd | Select-String needle"),
    (B, "PowerShell", "", "gci godot -Rec | sls needle"),
    (B, "PowerShell", "", "Get-ChildItem godot -Depth 9 | Select-String needle"),
    (B, "PowerShell", "", "Get-ChildItem -Recurse godot | ForEach-Object { Select-String -Path $_.FullName -Pattern x }"),
    (B, "PowerShell", "", "$hits = Get-ChildItem -Recurse docs | Select-String needle"),
    (B, "PowerShell", "", "$r = '%s'; Get-ChildItem \"$r\\godot\" -Recurse | Select-String x" % REPO_WIN),
    (B, "PowerShell", "", "Get-ChildItem %s\\godot -Recurse | Select-String needle" % REPO_WIN),
    (B, "PowerShell", "", "iex \"Get-ChildItem -Recurse | Select-String needle\""),
    (B, "PowerShell", "", "& 'C:\\tools\\rg.exe' --no-ignore needle ."),
    (B, "PowerShell", "", "findstr /s /i needle *.*"),
    (B, "PowerShell", "", "findstr /s needle *.png"),
    (B, "PowerShell", "", "findstr /s \"/d:godot;docs\" needle *"),
    (B, "PowerShell", "", "bash -c 'grep -rn needle godot'"),
    # 2026-10-04 adversarial review: reserved words, eval
    (B, "Bash", "", "for p in foo bar; do grep -rln \"$p\" godot docs; done"),
    (B, "Bash", "", "if grep -rqn needle godot; then echo found; fi"),
    (B, "Bash", "", "if [ -d godot ]; then rg --no-ignore needle .; else echo no; fi"),
    (B, "Bash", "", "for r in a b; do git grep -n \"$r\"; done"),
    (B, "Bash", "", "for pat in foo bar; do find godot -type f -exec grep -l \"$pat\" {} +; done"),
    (B, "Bash", "", "{ grep -rn needle godot; } 2>&1 | head"),
    (B, "Bash", "", "! grep -rqn needle godot"),
    (B, "Bash", "", "until grep -rq needle godot; do sleep 1; done"),
    (B, "Bash", "", "if true; then :; else grep -rn needle godot; fi"),
    (B, "Bash", "", "if false; then :; elif grep -rqn needle godot; then echo y; fi"),
    (B, "Bash", "", "time { grep -rn needle godot; }"),
    (B, "Bash", "", "eval \"grep -rn needle godot\""),
    (B, "Bash", "", "bash -c 'for p in a b; do grep -rln \"$p\" godot; done'"),
    # find -prune and -o branches
    (B, "Bash", "", "find . -path ./.git -prune -o -type f -exec grep -l needle {} +"),
    (B, "Bash", "", "find . -name .git -prune -o -type f -print | xargs grep -l needle"),
    (B, "Bash", "", "find . -type d \\( -name .git -o -name .godot \\) -prune -o -type f -exec grep -Il needle {} +"),
    (B, "Bash", "", "find . -path ./godot/assets -prune -o -type f -exec grep -l needle {} +"),
    (B, "Bash", "", "find godot -name '*.gd' -o -type f -exec grep -l needle {} +"),
    (B, "Bash", "", "find godot -path godot/scripts -prune -o -type f -exec grep -l needle {} +"),
    # PowerShell common parameters, aliases, arrays, continuations
    (B, "PowerShell", "", "Get-ChildItem -Recurse -File -ErrorAction SilentlyContinue | Select-String -Pattern needle"),
    (B, "PowerShell", "", "Get-ChildItem godot -Recurse -ErrorAction SilentlyContinue | Select-String needle"),
    (B, "PowerShell", "", "Get-ChildItem godot -Recurse -ea 0 | Select-String needle"),
    (B, "PowerShell", "", "gci -r -ea SilentlyContinue | sls needle"),
    (B, "PowerShell", "", "Get-ChildItem godot -Recurse -OutVariable files | Select-String needle"),
    (B, "PowerShell", "", "dir -s godot | Select-String needle"),
    (B, "PowerShell", "", "Get-ChildItem godot -s -File | Select-String needle"),
    (B, "PowerShell", "", "gci -s | sls needle"),
    (B, "PowerShell", "", "Get-ChildItem -Path godot/scripts, docs -Recurse | Select-String needle"),
    (B, "PowerShell", "", "Get-ChildItem godot -Recurse -Include *.gd, *.png | Select-String needle"),
    (B, "PowerShell", "", "Get-ChildItem godot\\scripts, godot -Recurse | Select-String needle"),
    (B, "PowerShell", "", "Get-ChildItem `\n  godot -Recurse | Select-String needle"),
    (B, "PowerShell", "", "Get-ChildItem godot -Recurse |\n  Select-String needle"),
    (B, "PowerShell", "", "Get-ChildItem -Recurse -File |\n    Select-String -Pattern needle"),
    (B, "Bash", "", "find godot -type f |\n  xargs grep -l needle"),
    # command substitution, also inside double quotes
    (B, "Bash", "", "if [ -n \"$(grep -rl needle godot)\" ]; then echo hit; fi"),
    (B, "Bash", "", "n=\"$(grep -rl needle godot | wc -l)\"; echo \"$n\""),
    (B, "Bash", "", "echo \"Found: $(grep -rc needle godot)\""),
    (B, "Bash", "", "echo \"`grep -rn needle godot`\""),
    (B, "PowerShell", "", "Write-Output \"hits: $((Get-ChildItem godot -Recurse | Select-String needle).Count)\""),
    # file lists from substitutions and variables, unresolved targets
    (B, "Bash", "", "grep -n needle $(git ls-files)"),
    (B, "Bash", "", "grep -l needle $(find godot -type f)"),
    (B, "Bash", "", "grep -l needle `git ls-files`"),
    (B, "Bash", "", "files=\"$(git ls-files)\"; grep -l needle $files"),
    (B, "Bash", "", "for f in $(git ls-files); do grep -l needle \"$f\"; done"),
    (B, "Bash", "", "ROOT=$(git rev-parse --show-toplevel); grep -rn needle \"$ROOT/godot\""),
    (B, "Bash", "", "rg --no-ignore needle \"$(git rev-parse --show-toplevel)\""),
    (B, "Bash", "godot/scripts", "cd \"$(git rev-parse --show-toplevel)\" && grep -rn needle ."),
    (B, "Bash", "godot/scripts", "grep -rn needle \"$(git rev-parse --show-toplevel)\""),
    (B, "Bash", "", "grep -rn needle \"$UNSET_DIR_VAR_XYZ\""),
    (B, "PowerShell", "godot/scripts", "$root = git rev-parse --show-toplevel; Get-ChildItem $root -Recurse | Select-String needle"),
    (B, "PowerShell", "", "$p = Join-Path $PWD 'godot'; Get-ChildItem $p -Recurse | Select-String needle"),
    (B, "PowerShell", "", "$Root = '%s'; Get-ChildItem $root -Recurse | Select-String needle" % REPO_WIN),
    (B, "PowerShell", "", "foreach ($d in 'godot','docs') { Get-ChildItem $d -Recurse | Select-String needle }"),
    (B, "PowerShell", "", "'godot','docs' | ForEach-Object { Get-ChildItem $_ -Recurse | Select-String needle }"),
    # findstr switch forms and cmd //c from Git Bash
    (B, "PowerShell", "", "findstr /spin needle *.*"),
    (B, "PowerShell", "", "findstr /sinp /c:\"needle\" *"),
    (B, "PowerShell", "", "findstr /SPIN /C:\"needle\" *.*"),
    (B, "PowerShell", "", "findstr -s -i needle *.*"),
    (B, "PowerShell", "", "findstr -spin needle *.*"),
    (B, "PowerShell", "", "findstr /s needle *.gd"),
    (B, "Bash", "", "findstr //spin needle '*.*'"),
    (B, "Bash", "", "cmd //c \"findstr /s /i needle *.*\""),
    (B, "Bash", "", "cmd.exe //C \"findstr /s needle *\""),
    (B, "PowerShell", "", "cmd /c powershell -c \"gci -r | sls x\""),
    # PowerShell searches split across statements or without Select-String
    (B, "PowerShell", "", "$files = Get-ChildItem godot -Recurse -File; $files | Select-String needle"),
    (B, "PowerShell", "", "$files = Get-ChildItem -Recurse -File godot; Select-String -Path $files.FullName -Pattern needle"),
    (B, "PowerShell", "", "Get-ChildItem godot -Recurse -File | ForEach-Object { $c = Get-Content $_.FullName; $c | Select-String needle }"),
    (B, "PowerShell", "", "Get-ChildItem godot -Recurse -File | Where-Object { (Get-Content $_.FullName -Raw) -match 'needle' }"),
    (B, "PowerShell", "", "Get-ChildItem godot -Recurse -File | Get-Content | Where-Object { $_ -match 'needle' }"),
    (B, "PowerShell", "", "foreach ($f in Get-ChildItem godot -Recurse -File) { [IO.File]::ReadAllText($f.FullName) }"),
    (B, "PowerShell", "", "Get-ChildItem -Recurse -Filter *.gd | Select-String needle"),
    # rg naming an ignored or heavy folder; folders outside the old denylist
    (B, "Bash", "", "rg -n needle godot/.godot"),
    (B, "Bash", "", "rg -n needle art_sources"),
    (B, "Bash", "", "rg -n needle godot/assets"),
    (B, "Bash", "", "rg --hidden -g '*.gd' needle"),
    (B, "Bash", "", "grep -rn needle sounds stagevideo trailer_exports legacy_backups"),
    (B, "Bash", "", "grep -rn needle godot/builds"),
    (B, "Bash", "", "grep -rn needle assets"),
    (B, "Bash", "", "rg -uu needle build dist"),
    (B, "Bash", "", "grep -rn needle /d/tmp"),
    (B, "Bash", "", "grep -rn needle /c/tmp"),
    (B, "Bash", "", "grep -rn needle .claude/worktrees"),
    # replayed from real sessions (2026-09/10 transcripts): broad searches agents actually ran
    (B, "Bash", "", "git grep -l \"x_smoke\" -- ':!godot/tests/*' ':!docs/*'"),
    (B, "Bash", "", "git ls-files --others --exclude-standard -- docs | xargs -I{} grep -l -E 'x|y' {}"),
    (B, "Bash", "", "grep -rln -i \"rear cloud\" docs images 2>/dev/null | head -10"),
    (B, "Bash", "", "grep -rln \"x_smoke\" --exclude-dir=.git --exclude-dir=.godot . 2>/dev/null | head"),
    (B, "Bash", "", "grep -rln \"muhon_visual_geometry\" godot/ | head -30"),
    (B, "Bash", "", "git grep -n \"viper_qinggong_float\" -- 'godot/*' 'docs/*' 'tools/*'"),
    (B, "Bash", "", "rg -n \"x\" godot/scripts godot/assets godot/resources --glob '!*.png'"),
    (B, "Bash", "", "grep -rln \"x\" docs | head; grep -rn \"x\" docs --include=*.md | head -20"),
    # producers further up a pipeline, other consumers
    (B, "Bash", "", "find godot -type f | sort | xargs grep -l needle"),
    (B, "Bash", "", "git ls-files | grep -v '\\.png$' | xargs grep -l needle"),
    (B, "Bash", "", "git ls-files | tr '\\n' '\\0' | xargs -0 grep -l needle"),
    (B, "Bash", "", "git ls-files | head -n 100000 | xargs grep -l needle"),
    (B, "Bash", "", "find godot -type f -print0 | grep -zv '\\.png$' | xargs -0 grep -l needle"),
    (B, "Bash", "", "git ls-tree -r --name-only HEAD | xargs grep -l needle"),
    (B, "Bash", "", "ls | xargs grep -rl needle"),
    (B, "Bash", "", "echo godot docs | xargs grep -rln needle"),
    (B, "Bash", "", "git ls-files | xargs -0 sh -c 'grep -l needle \"$@\"' _"),
    (B, "Bash", "", "find godot -type f | while read -r f; do grep -l needle \"$f\"; done"),
    (B, "Bash", "", "find . -name '*.gd' -exec grep -l needle {} +"),
    # directory globs, exec wrappers, rg types, grep -d recurse, cd scoping, heredocs, hatch in quotes
    (B, "Bash", "", "grep -rn needle */assets"),
    (B, "Bash", "", "grep -rn needle */.godot"),
    (B, "Bash", "", "grep -rn needle g*/assets"),
    (B, "Bash", "", "find godot -type f -exec timeout 5 grep -l needle {} +"),
    (B, "Bash", "", "find godot -type f -exec nice grep -l needle {} +"),
    (B, "Bash", "", "rg --no-ignore -t log ERROR ."),
    (B, "Bash", "", "grep -d recurse -n needle godot"),
    (B, "Bash", "", "grep --directories=recurse -n needle godot"),
    (B, "Bash", "", "(cd tools && ls) && grep -rn needle ."),
    (B, "Bash", "", "cd godot/scripts && ls && cd - && grep -rn needle ."),
    (B, "Bash", "", "bash <<'EOF'\ngrep -rn needle godot\nEOF"),
    (B, "Bash", "", "cat <<EOF\n$(grep -rn needle godot)\nEOF"),
    (B, "Bash", "", "echo \"a <<EOF\"\ngrep -rn needle godot"),
    (B, "Bash", "", "git commit -m \"docs: explain ALLOW_WHOLE_TREE_SEARCH=1\" && grep -rn needle godot"),
    # --- allowed: narrow targets and the forms the deny message recommends ---
    (A, "Bash", "", "grep -rnI needle godot --include='*.gd'"),
    (A, "Bash", "", "grep -rn needle godot --include=*.gd --include=*.tscn"),
    (A, "Bash", "", "grep -rn needle godot --include='*.{gd,tscn}'"),
    (A, "Bash", "", "grep -rn needle godot/scripts"),
    (A, "Bash", "", "grep -rn victory_highlight_frame_lane_revival\\|prewarm_victory_highlight godot --include=*.gd"),
    (A, "Bash", "", "grep -rn 'WIDE_PLAYFIELD_WIDTH\\s*:\\?=' godot/scripts"),
    (A, "Bash", "", "grep -rn needle godot/scripts godot/tests"),
    (A, "Bash", "", "grep -rn needle docs/sprites"),
    (A, "Bash", "", "grep -rn needle docs/*.md"),
    (A, "Bash", "", "grep -n needle godot/project.godot"),
    (A, "Bash", "", "grep -rn needle godot/assets/ui --include=*.tres"),
    (A, "Bash", "godot", "grep -rln muhon_waiver tests"),
    (A, "Bash", "", "cd godot/scripts && grep -rn needle ."),
    (A, "Bash", "", "timeout 120 grep -rn needle godot/scripts"),
    (A, "Bash", "", "timeout --signal TERM 120 grep -rn needle godot/scripts"),
    (A, "Bash", "", "grep -v ^./godot/.godot"),
    (A, "Bash", "", "grep -rn \"a|b;c\" godot/scripts"),
    (A, "Bash", "", "grep -rn needle godot/scripts 2>&1 | head -5"),
    (A, "Bash", OUTSIDE, "grep -r needle ."),
    (A, "Bash", "", "rg -n needle godot/scripts"),
    (A, "Bash", "", "timeout 120 rg -n needle godot/scripts"),
    (A, "Bash", "", "rg -n needle"),
    (A, "Bash", "", "rg needle docs"),
    (A, "Bash", "", "rg -g '*.gd' needle"),
    (A, "Bash", "", "rg --no-ignore -n needle -g '*.gd' godot"),
    (A, "Bash", "", "rg --no-ignore -g '*.gd' -g '!*_old.gd' needle ."),
    (A, "Bash", "", "rg -uu needle tools"),
    (A, "Bash", "", "rg -n --hidden needle .github"),
    (A, "Bash", "", "rg --no-ignore -t gd needle ."),
    (A, "Bash", "", "rg --files --no-ignore godot | head -5"),
    (A, "Bash", "", "git show HEAD:AGENTS.md | rg -a needle"),
    (A, "Bash", "", "git grep -nI needle -- '*.gd' '*.md'"),
    (A, "Bash", "", "git grep -n needle -- godot/scripts"),
    (A, "Bash", "", "git grep -nI needle godot/scripts"),
    (A, "Bash", "", "git grep -n needle -- 'godot/*.gd'"),
    (A, "Bash", "", "git grep -n needle -- '*.gd' ':!godot/addons'"),
    (A, "Bash", "godot/scripts", "git grep -n needle"),
    (A, "Bash", "", "git -C godot/scripts grep -n needle"),
    (A, "Bash", "", "git log --grep=needle -n 5"),
    (A, "Bash", "", "git status --porcelain"),
    (A, "Bash", "", "git diff --name-only | xargs grep -l needle"),
    (A, "Bash", "", "git ls-files godot/scripts | xargs grep -l needle"),
    (A, "Bash", "", "git ls-files '*.gd' | xargs grep -l needle"),
    (A, "Bash", "", "git ls-files -o --exclude-standard -z -- godot/scripts | xargs -0 rg needle"),
    (A, "Bash", "", "find godot -name '*.gd' -exec grep -l needle {} +"),
    (A, "Bash", "", "find godot -name '*.gd' | xargs grep -l needle"),
    (A, "Bash", "", "find godot/scripts -type f | xargs grep -l needle"),
    (A, "Bash", "", "find godot -name '*.gd' -path '*scripts*' -exec grep -l needle {} +"),
    (A, "Bash", "", "find godot -name '*.png' | head"),
    (A, "Bash", "", "echo \"grep -r needle .\""),
    (A, "Bash", "", "ls | grep x"),
    (A, "Bash", "", "ls -R godot | grep needle"),
    (A, "Bash", "", "git commit -m 'grep -r needle . 금지 규칙'"),
    (A, "Bash", "", "py -3 - <<'PYEOF'\nimport os\ngrep -rn needle godot\nPYEOF\necho done"),
    (A, "Bash", "", "cat > note.md <<EOF\nrg --no-ignore needle .\nEOF"),
    (A, "Bash", "", "ALLOW_WHOLE_TREE_SEARCH=1 grep -rn needle ."),
    (A, "Bash", "", "bash -c 'grep -rn needle godot/scripts'"),
    (A, "Bash", "", "bash scripts/run.sh grep -r"),
    (A, "Bash", "", "powershell -NoProfile -File tools/x.ps1 -Recurse"),
    (A, "Bash", "", "command -v grep"),
    (A, "PowerShell", "", "Get-ChildItem godot/scripts -Recurse -Filter *.gd | Select-String needle"),
    (A, "PowerShell", "", "Get-ChildItem godot -Recurse -Filter *.gd | Select-String needle"),
    (A, "PowerShell", "", "Get-ChildItem godot -Recurse -Include *.gd,*.tscn | Select-String needle"),
    (A, "PowerShell", "", "Get-ChildItem -Recurse godot/scripts | Select-String needle"),
    (A, "PowerShell", "", "Get-ChildItem -Recurse -File godot | Measure-Object"),
    (A, "PowerShell", "", "Select-String -Path godot\\scripts\\*.gd -Pattern needle"),
    (A, "PowerShell", "", "Get-ChildItem godot | Select-String needle"),
    (A, "PowerShell", "", "Get-Process git"),
    (A, "PowerShell", "godot/scripts", "findstr /s /i needle *.gd"),
    (A, "PowerShell", "", "findstr needle AGENTS.md"),
    (A, "PowerShell", "", "$text = @'\nGet-ChildItem -Recurse | Select-String needle\n'@\nSet-Content x.txt $text"),
    # 2026-10-04 adversarial review: line continuations, comments, narrowing idioms
    (A, "Bash", "", "timeout 120 grep -rn needle \\\n  godot/scripts \\\n  godot/tests"),
    (A, "Bash", "", "grep -rn needle \\\n  godot/scripts"),
    (A, "Bash", "", "grep -rn needle \\\n  godot --include='*.gd'"),
    (A, "Bash", "", "rg -uu needle \\\n  tools"),
    (A, "Bash", "", "find \\\n  godot/scripts -type f -exec grep -l needle {} +"),
    (A, "Bash", "", "git grep -n needle \\\n  godot/scripts"),
    (A, "Bash", "", "git grep -n needle -- \\\n  '*.gd'"),
    (A, "PowerShell", "", "Get-ChildItem `\n  godot/scripts -Recurse | Select-String needle"),
    (A, "Bash", "", "grep -rln needle godot/scripts  # docs too?"),
    (A, "Bash", "", "grep -rln needle godot/scripts # search scripts, not ."),
    (A, "Bash", "", "grep -rn $(cat pat.txt) godot/scripts"),
    (A, "Bash", "", "find godot -maxdepth 1 -type f -exec grep -l needle {} +"),
    (A, "Bash", "", "find godot -regex '.*\\.gd$' -exec grep -l needle {} +"),
    (A, "Bash", "", "find godot -path '*/scripts/*' -type f -exec grep -l needle {} +"),
    (A, "Bash", "", "find godot -path godot/assets -prune -o -name '*.gd' -exec grep -l needle {} +"),
    (A, "Bash", "", "grep -rn needle godot/scripts*"),
    (A, "Bash", "", "for d in godot/scripts godot/tests; do grep -rn needle \"$d\"; done"),
    (A, "Bash", "", "if [ -d godot/scripts ]; then grep -rn needle godot/scripts; fi"),
    (A, "Bash", "", "find godot/scripts -name '*.gd' | while read -r f; do grep -l needle \"$f\"; done"),
    (A, "Bash", "", "for f in godot/scripts/*.gd; do grep -n needle \"$f\"; done"),
    (A, "Bash", "", "git ls-files | grep '\\.gd$' | xargs grep -l needle"),
    (A, "Bash", "", "git ls-files godot/scripts | grep '\\.gd$' | xargs grep -l needle"),
    (A, "Bash", "", "echo \"$(git rev-parse --show-toplevel)\""),
    (A, "Bash", "", "cd \"$(git rev-parse --show-toplevel)/godot/scripts\" && grep -rn needle ."),
    (A, "Bash", "", "export ALLOW_WHOLE_TREE_SEARCH=1; grep -rn needle godot"),
    (A, "Bash", "", "rg -n needle .claude/skills"),
    (A, "Bash", "", "grep -rn needle .claude"),
    # replayed from real sessions: narrow searches the first rev3 draft blocked by mistake
    (A, "Bash", "", "timeout 120 git grep -n -F \"x_smoke\" HEAD -- .github/workflows/godot-ci.yml 'godot/tools/*.ps1' "
                    "'godot/tools/*.json' 'tools/*.ps1' '.githooks/*' 2>/dev/null | head"),
    (A, "Bash", "", "timeout 60 git grep -n -I -e \"rabbit\" -- 'godot/scripts/stages/common/*.gd' "
                    "'godot/localization/*' 'godot/scripts/core/*.gd' | head -8"),
    (A, "Bash", "", "timeout 120 git grep -n -I \"v1.5\" -- 'docs/*.md' 'godot/*.gd' '.claude/*' | head"),
    (A, "Bash", "", "B=db17f0962; q=abc; git grep -l -F -- \"$q\" $B -- 'godot/tests/*.gd' 2>/dev/null"),
    (A, "Bash", "", "grep -rn -i \"rear cloud\" docs/*.md docs/**/*.md .claude 2>/dev/null | head -5"),
    (A, "Bash", "godot", "f=$(grep -rln \"^class_name X\" scripts/stages scripts/core 2>/dev/null | head -3); "
                         "grep -rn \"func start\" $f | head"),
    (A, "Bash", "", "rg -n \"x_smoke\" .github/workflows/godot-ci.yml .githooks 2>/dev/null | head"),
    (A, "Bash", "", "git grep -n \"x\" HEAD -- 'godot/scripts/*.gd' 'godot/data/*' 'godot/resources/*'"),
    (A, "Bash", "", "timeout 60 grep -rl \"x\" godot/localization godot/data 2>/dev/null | head"),
    (A, "Bash", "", "grep -n needle $(git ls-files godot/scripts)"),
    (A, "Bash", "", "git grep -n \"OVERTIME_LABEL_TEXT\" HEAD -- godot | head"),
    # 2026-10-04 review of e61305a3f: four regressions, plus neighbours on both sides
    (B, "PowerShell", "", "Get-ChildItem godot -Recurse -File |\n  Where-Object { $_.Extension -in '.gd','.png' } |\n"
                          "  Select-String needle"),
    (B, "PowerShell", "", "Get-ChildItem godot -Recurse -File | Select-String \"Extension -eq gd\""),
    (B, "PowerShell", "", "Get-ChildItem godot -Recurse -File |\n  Select-Object -ExpandProperty FullName |\n"
                          "  ForEach-Object { Get-Content -LiteralPath $_ } |\n  Select-String needle"),
    (B, "Bash", "", "p=godot/scripts; x=$(grep -r needle \"$p\")\np=godot; x=$(grep -r needle \"$p\")"),
    (B, "PowerShell", "", "Get-ChildItem . -Recurse -File |\n  Select-String -Pattern needle -Include *.gd"),
    (B, "PowerShell", "", "Get-ChildItem . -Recurse -File | Where-Object Extension -eq '.gd' | Select-String needle"),
    (B, "PowerShell", "", "Get-ChildItem godot -Recurse -File | Where-Object Extension -in '.gd','.png' | Select-String x"),
    (B, "PowerShell", "", "Get-ChildItem godot -Recurse -File | Where-Object { $_.Extension -eq '.gd' -or "
                          "$_.Length -lt 100 } | Select-String needle"),
    (B, "PowerShell", "", "Get-ChildItem godot -Recurse -File | Where-Object { -not ($_.Extension -eq '.png') } | "
                          "Select-String needle"),
    (B, "PowerShell", "", "Get-ChildItem godot -Recurse -File | Where-Object { $_.Extension -ne '.png' } | "
                          "Select-String needle"),
    (B, "PowerShell", "", "Get-ChildItem godot -Recurse -File | ForEach-Object FullName | ForEach-Object { "
                          "Select-String -Path $_ -Pattern needle }"),
    (B, "PowerShell", "", "$names = (Get-ChildItem godot -Recurse -File).FullName; $names | ForEach-Object { Get-Content $_ }"),
    (A, "PowerShell", "", "Get-ChildItem godot -Recurse -File | Where-Object { $_.Extension -in '.gd','.tscn' } | "
                          "Select-String needle"),
    (A, "PowerShell", "", "Get-ChildItem godot -Recurse -File | Where-Object { $_.Extension -eq '.gd' -and "
                          "$_.Length -lt 100000 } | Select-String needle"),
    (A, "PowerShell", "", "Get-ChildItem godot -Recurse -File | Where-Object { -not $_.PSIsContainer -and "
                          "$_.Extension -eq '.gd' } | Select-String needle"),
    (A, "PowerShell", "", "Get-ChildItem godot -Recurse -File | Where-Object { $_.Extension -eq '.gd' -or "
                          "$_.Extension -eq '.tscn' } | Select-String needle"),
    (A, "PowerShell", "", "Get-ChildItem godot -Recurse -File | Where-Object Name -like '*_smoke.gd' | Select-String x"),
    (A, "PowerShell", "", "Get-ChildItem godot -Recurse | Select-String -Include *.gd -Pattern needle"),
    (A, "PowerShell", "", "$names = (Get-ChildItem godot -Recurse).FullName; $names | Select-String needle"),
    (A, "Bash", "", "p=godot/scripts; x=$(grep -r needle \"$p\")\np=godot/tests; x=$(grep -r needle \"$p\")"),
    (A, "PowerShell", "", "$orph = Get-Content 'D:\\tmp\\orphans.txt'; foreach ($d in $orph) { $p = Join-Path "
                          "'D:\\codex_tmp' $d; (Get-ChildItem $p -Recurse -File -Force | Measure-Object -Property "
                          "Length -Sum).Sum }"),
    (A, "PowerShell", "", "Get-Content notes.txt; Get-ChildItem godot -Recurse | Measure-Object"),
    (A, "PowerShell", "", "$p=\"$env:APPDATA\\Godot\\app_userdata\\pingfighter\"; Get-ChildItem $p -Recurse -File "
                          "-Include *.log | Select-String error"),
    (B, "PowerShell", "", "$t='%s'; Get-ChildItem \"$t\\godot\" -Recurse | Select-String needle" % REPO_WIN),
    (A, "Bash", "godot", "grep -rln \"x_qa\" tools docs .github 2>/dev/null | head -5"),
    (A, "Bash", "", "f=$(find godot/.godot -maxdepth 3 -name \"stage2_2400x1500.log\" | head -1); grep -n x \"$f\""),
    (A, "Bash", "", "rg -n needle godot/assets/ui/foo.tres"),
    (A, "Bash", "", "grep -rn needle godot/assets/ui/foo.tres"),
    (A, "Bash", "", "git grep -n --cached needle -- godot/assets"),
    (B, "Bash", "", "git grep -n needle HEAD -- docs"),
    (B, "Bash", "", "git grep -n needle HEAD"),
    (B, "Bash", "", "git grep -n needle -- godot"),
    (A, "PowerShell", "", "$env:ALLOW_WHOLE_TREE_SEARCH=1; Get-ChildItem -Recurse | Select-String x"),
    (A, "PowerShell", "", "Get-ChildItem godot/scripts -Recurse -ErrorAction SilentlyContinue | Select-String needle"),
    (A, "PowerShell", "", "Get-ChildItem godot -Recurse -File | Where-Object Extension -eq '.gd' | Select-String needle"),
    (A, "PowerShell", "", "Get-ChildItem godot -Recurse -File | Where-Object { $_.Extension -eq '.gd' } | Select-String needle"),
    (A, "PowerShell", "", "Get-ChildItem 'godot\\*.gd' -Recurse | Select-String needle"),
    (A, "PowerShell", "", "Get-ChildItem -Path godot\\*.gd -Recurse | Select-String needle"),
    (A, "PowerShell", "", "Get-ChildItem godot -Recurse | Select-String -Pattern needle -Include *.gd"),
    (A, "PowerShell", "", "Get-ChildItem -Recurse -Name | Select-String needle"),
    (A, "PowerShell", "", "(Get-ChildItem godot -Recurse).FullName | Select-String 'needle'"),
    (A, "PowerShell", "", "Get-ChildItem godot -Recurse | Select-Object -ExpandProperty FullName | Select-String needle"),
    (A, "PowerShell", "", "Get-ChildItem godot -Depth 0 | Select-String needle"),
    (A, "PowerShell", "", "Get-ChildItem godot -Recurse:$false | Select-String needle"),
    (A, "PowerShell", "", "foreach ($d in 'godot/scripts','godot/tests') { Get-ChildItem $d -Recurse | Select-String needle }"),
]


def resolve_cwd(rel):
    return rel if os.path.isabs(rel) else os.path.join(REPO, rel)


def find_git_bash():
    candidates = []
    for env in ("ProgramFiles", "ProgramW6432", "ProgramFiles(x86)"):
        base = os.environ.get(env)
        if base:
            candidates.append(os.path.join(base, "Git", "bin", "bash.exe"))
    git = shutil.which("git")
    if git:
        candidates.append(os.path.join(os.path.dirname(os.path.dirname(git)), "bin", "bash.exe"))
    for cand in candidates:
        if os.path.isfile(cand):
            return cand
    return None if os.name == "nt" else shutil.which("bash")


class WholeTreeSearchHookTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.hook = load_hook()

    def test_checker_matrix(self):
        failures = []
        for blocked, tool, cwd, command in CASES:
            shell = "powershell" if tool == "PowerShell" else "bash"
            with mock.patch.dict(os.environ, {"CLAUDE_PROJECT_DIR": REPO}):
                reason = self.hook.evaluate(command, resolve_cwd(cwd), shell)
            if (reason is not None) != blocked:
                failures.append("%s %s [%s] %r -> %r" % ("BLOCK expected" if blocked else "ALLOW expected",
                                                         tool, cwd or ".", command, reason))
        self.assertEqual(failures, [], "\n".join(failures))

    def test_settings_hook_end_to_end(self):
        bash = find_git_bash()
        if bash is None:
            self.fail("Git Bash not found; the hook command runs in Git Bash")
        with open(SETTINGS_PATH, encoding="utf-8") as handle:
            settings = json.load(handle)
        hooks = [h for entry in settings["hooks"]["PreToolUse"] if entry.get("matcher") == "Bash|PowerShell"
                 for h in entry["hooks"]]
        self.assertEqual(len(hooks), 1, "expected exactly one Bash|PowerShell hook")
        command = hooks[0]["command"]
        self.assertIn(".claude/hooks/block_whole_tree_search.py", command)
        env = dict(os.environ, CLAUDE_PROJECT_DIR=HOOK_ROOT, WHOLE_TREE_HOOK_STRICT="1")
        env.pop("PYTHONIOENCODING", None)
        shim_dir = None
        if shutil.which("py") is None:
            # CI images may lack the py launcher; forward `py -3 x` to this interpreter.
            shim_dir = tempfile.mkdtemp(prefix="hook_py_shim_")
            with open(os.path.join(shim_dir, "py"), "w", newline="\n") as shim:
                shim.write('#!/bin/sh\nshift\nexec "%s" "$@"\n' % sys.executable.replace("\\", "/"))
            env["PATH"] = shim_dir + os.pathsep + env.get("PATH", "")

        def run(case):
            blocked, tool, cwd, text = case
            payload = json.dumps({"session_id": "test", "hook_event_name": "PreToolUse", "tool_name": tool,
                                  "tool_input": {"command": text}, "cwd": resolve_cwd(cwd)})
            proc = subprocess.run([bash, "-c", command], input=payload.encode("utf-8"),
                                  capture_output=True, env=env, timeout=60)
            out = proc.stdout.decode("ascii", "strict").strip()
            denied = bool(out) and json.loads(out)["hookSpecificOutput"]["permissionDecision"] == "deny"
            problems = []
            if proc.returncode != 0 or proc.stderr.strip():
                problems.append("exit=%d stderr=%s" % (proc.returncode, proc.stderr.decode("utf-8", "replace")[-400:]))
            if denied != blocked:
                problems.append("BLOCK expected" if blocked else "ALLOW expected")
            return ("%s [%s] %r: %s" % (tool, cwd or ".", text, "; ".join(problems))) if problems else None

        try:
            with ThreadPoolExecutor(max_workers=8) as pool:
                failures = [r for r in pool.map(run, CASES) if r]
        finally:
            if shim_dir:
                shutil.rmtree(shim_dir, ignore_errors=True)
        self.assertEqual(failures, [], "\n".join(failures))

    def test_matrix_covers_both_tools_and_outcomes(self):
        kinds = {(tool, blocked) for blocked, tool, _, _ in CASES}
        self.assertEqual(kinds, {("Bash", True), ("Bash", False), ("PowerShell", True), ("PowerShell", False)})


if __name__ == "__main__":
    unittest.main()
