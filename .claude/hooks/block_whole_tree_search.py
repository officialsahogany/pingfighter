"""PreToolUse guard: refuse whole-tree text searches on this repository.

The repo lives on a shared USB exFAT disk. One recursive search over the repo
root, godot/ or docs/ reads 10-135 GB (every PNG, .godot/imported, .git objects)
and stalls the user's game plus every other session (measured 2026-09-23).

Blocks (per shell segment):
- grep -r/-R over the repo root, or over godot/, docs/ or a heavy asset/cache
  dir without --include=...
- rg with --no-ignore/-u/--hidden/-a over the root or a heavy dir without a
  positive -g/-t/--max-filesize filter.
- git grep with no pathspec, or only broad pathspecs without a glob.
- PowerShell Get-ChildItem -Recurse | Select-String over those dirs without
  -Filter/-Include.

Escape hatch: put ALLOW_WHOLE_TREE_SEARCH=1 in the command.
Fails open: any parsing error allows the call.
"""

import json
import os
import re
import shlex
import sys

BROAD_EXACT = {"", "godot", "docs"}
HEAVY_PREFIXES = (
    "godot/assets",
    "godot/.godot",
    "godot/.tmp",
    "godot/godot",
    "docs/art_candidates",
    "docs/qa_evidence",
    "art_sources",
    "images",
    ".git",
    ".tmp",
)
SEGMENT_BREAKS = set("|;&\n()`")
WRAPPERS = {"timeout", "nice", "ionice", "command", "exec", "env", "time", "stdbuf"}
CD_WORDS = {"cd", "pushd", "set-location", "sl", "push-location", "chdir"}

GREP_ARG_SHORT = set("efmABCdD")
GREP_ARG_LONG = {"--regexp", "--file", "--max-count", "--after-context", "--before-context",
                 "--context", "--directories", "--devices", "--label", "--color", "--colour",
                 "--binary-files", "--exclude", "--exclude-from", "--exclude-dir", "--include",
                 "--group-separator"}
RG_ARG_SHORT = set("efgtTmABCMjrEd")
RG_ARG_LONG = {"--regexp", "--file", "--glob", "--iglob", "--type", "--type-not", "--max-count",
               "--after-context", "--before-context", "--context", "--max-columns", "--threads",
               "--replace", "--encoding", "--sort", "--sortr", "--type-add", "--type-clear", "--pre",
               "--pre-glob", "--max-depth", "--color", "--colors", "--context-separator",
               "--path-separator", "--max-filesize", "--ignore-file", "--field-match-separator",
               "--field-context-separator", "--engine", "--dfa-size-limit", "--regex-size-limit"}
RG_UNRESTRICT_LONG = {"--no-ignore", "--no-ignore-vcs", "--no-ignore-dot", "--no-ignore-files",
                      "--no-ignore-global", "--no-ignore-parent", "--hidden", "--text", "--binary",
                      "--unrestricted"}


def norm_path(p):
    p = p.strip().strip("'\"").replace("\\", "/")
    m = re.match(r"^/([a-zA-Z])(/|$)", p)
    if m:
        p = m.group(1) + ":/" + p[3:]
    return p


def resolve(cwd, p):
    p = norm_path(p)
    if not p:
        p = "."
    if re.match(r"^[a-zA-Z]:", p) or p.startswith("/"):
        full = p
    else:
        full = cwd.rstrip("/") + "/" + p
    return os.path.normpath(full).replace("\\", "/")


def find_repo_root(path):
    cur = path
    for _ in range(12):
        if os.path.exists(os.path.join(cur, ".git")):
            return cur
        parent = os.path.dirname(cur)
        if parent == cur:
            return None
        cur = parent
    return None


def classify(cwd, p):
    """Return (is_root, is_heavy, rel) for a search target."""
    full = resolve(cwd, p)
    root = find_repo_root(full)
    if root is None:
        return False, False, None
    rel = os.path.relpath(full, root).replace("\\", "/")
    if rel == ".":
        rel = ""
    if rel.startswith(".."):
        return False, False, None
    rel_l = rel.lower().rstrip("/")
    if rel_l == "":
        return True, True, rel
    if rel_l in BROAD_EXACT:
        return False, True, rel
    for pre in HEAVY_PREFIXES:
        if rel_l == pre or rel_l.startswith(pre + "/"):
            return False, True, rel
    return False, False, rel


def split_segments(command):
    """Split on unquoted | ; & newline ( ) and backticks."""
    segments, buf, quote, escaped = [], [], None, False
    for ch in command:
        if escaped:
            buf.append(ch)
            escaped = False
            continue
        if ch == "\\" and quote != "'":
            buf.append(ch)
            escaped = True
            continue
        if quote:
            buf.append(ch)
            if ch == quote:
                quote = None
            continue
        if ch in ("'", '"'):
            quote = ch
            buf.append(ch)
            continue
        if ch in SEGMENT_BREAKS:
            segments.append("".join(buf))
            buf = []
            continue
        buf.append(ch)
    segments.append("".join(buf))
    return [s[1:] if s.startswith("$") else s for s in segments]


def tokenize(segment):
    lex = shlex.shlex(segment, posix=True)
    lex.whitespace_split = True
    lex.escape = ""
    lex.commenters = ""
    return list(lex)


def command_word(tokens):
    i = 0
    while i < len(tokens):
        t = tokens[i]
        if re.match(r"^[A-Za-z_][A-Za-z0-9_]*=", t):
            i += 1
            continue
        base = os.path.basename(norm_path(t)).lower()
        if base.endswith(".exe"):
            base = base[:-4]
        if base in WRAPPERS:
            i += 1
            if base == "timeout":
                while i < len(tokens) and tokens[i].startswith("-"):
                    i += 1
                i += 1  # duration
            continue
        return base, tokens[i + 1:]
    return None, []


def parse_opts(args, arg_short, arg_long):
    """Split into (flags, values_by_flag, positionals)."""
    flags, values, pos = [], [], []
    i = 0
    end_opts = False
    while i < len(args):
        a = args[i]
        if end_opts or a == "-" or not a.startswith("-"):
            pos.append(a)
            i += 1
            continue
        if a == "--":
            end_opts = True
            i += 1
            continue
        if a.startswith("--"):
            name, eq, val = a.partition("=")
            flags.append(name)
            if eq:
                values.append((name, val))
            elif name in arg_long and i + 1 < len(args):
                values.append((name, args[i + 1]))
                i += 1
            i += 1
            continue
        cluster = a[1:]
        j = 0
        while j < len(cluster):
            c = cluster[j]
            flags.append("-" + c)
            if c in arg_short:
                rest = cluster[j + 1:]
                if rest:
                    values.append(("-" + c, rest))
                elif i + 1 < len(args):
                    values.append(("-" + c, args[i + 1]))
                    i += 1
                break
            j += 1
        i += 1
    return flags, values, pos


def check_grep(cwd, args):
    flags, values, pos = parse_opts(args, GREP_ARG_SHORT, GREP_ARG_LONG)
    if not any(f in ("-r", "-R", "--recursive", "--dereference-recursive") for f in flags):
        return None
    has_pattern_opt = any(n in ("-e", "-f", "--regexp", "--file") for n, _ in values)
    paths = pos if has_pattern_opt else pos[1:]
    if not paths:
        paths = ["."]
    has_include = any(n == "--include" for n, _ in values)
    for p in paths:
        is_root, heavy, rel = classify(cwd, p)
        if is_root:
            return "grep -r 를 저장소 루트(%s)에 돌리면 .git 오브젝트·PNG·.godot 까지 전부 읽습니다" % p
        if heavy and not has_include:
            return "grep -r 를 %s 전체에 --include 없이 돌리면 PNG/임포트 캐시를 통째로 읽습니다" % (rel or p)
    return None


def check_rg(cwd, args):
    flags, values, pos = parse_opts(args, RG_ARG_SHORT, RG_ARG_LONG)
    unrestricted = any(f in RG_UNRESTRICT_LONG for f in flags) or any(f in ("-u", "-a", "-.") for f in flags)
    if not unrestricted:
        return None
    positive_filter = False
    for n, v in values:
        if n in ("-g", "--glob", "--iglob") and not v.startswith("!"):
            positive_filter = True
        if n in ("-t", "--type", "--max-filesize"):
            positive_filter = True
    if positive_filter:
        return None
    has_pattern_opt = any(n in ("-e", "-f", "--regexp", "--file") for n, _ in values)
    paths = pos if has_pattern_opt else pos[1:]
    if not paths:
        paths = ["."]
    for p in paths:
        _, heavy, rel = classify(cwd, p)
        if heavy:
            return "rg --no-ignore/-u/--hidden/-a 를 %s 전체에 양성 필터(-g '*.gd', -t, --max-filesize) 없이 돌리면 무시된 대용량 파일까지 읽습니다" % (rel if rel else "저장소 루트")
    return None


def check_git(cwd, args):
    i = 0
    while i < len(args) and args[i].startswith("-"):
        if args[i] in ("-C", "-c", "--git-dir", "--work-tree") and i + 1 < len(args):
            if args[i] == "-C":
                cwd = resolve(cwd, args[i + 1])
            i += 2
            continue
        i += 1
    if i >= len(args) or args[i] != "grep":
        return None
    rest = args[i + 1:]
    if "--" in rest:
        k = rest.index("--")
        pathspecs = rest[k + 1:]
    else:
        flags, values, pos = parse_opts(rest, set("efmABCO"), {"--regexp", "--file", "--max-count",
                                                                "--after-context", "--before-context",
                                                                "--context", "--threads", "--max-depth",
                                                                "--open-files-in-pager"})
        has_pattern_opt = any(n in ("-e", "-f", "--regexp", "--file") for n, _ in values)
        cands = pos if has_pattern_opt else pos[1:]
        pathspecs = [c for c in cands if os.path.exists(resolve(cwd, c))]
    if not pathspecs:
        return "git grep 을 경로 지정 없이 돌리면 추적 파일 전체(LFS PNG 포함)를 읽습니다"
    for ps in pathspecs:
        if any(ch in ps for ch in "*?[") or ps.startswith(":"):
            return None
        _, heavy, _ = classify(cwd, ps)
        if not heavy:
            return None
    return "git grep 경로가 전부 넓은 루트(%s)입니다" % " ".join(pathspecs)


def check_powershell(cwd, segment_text, whole_text):
    low = whole_text.lower()
    if "select-string" not in low and not re.search(r"\bsls\b", low):
        return None
    toks = tokenize(segment_text)
    if not toks:
        return None
    word = toks[0].lower()
    if word not in ("get-childitem", "gci", "ls", "dir"):
        return None
    lowered = [t.lower() for t in toks[1:]]
    if not any(t in ("-recurse", "-r", "-rec") for t in lowered):
        return None
    if any(t.startswith("-filter") or t.startswith("-include") for t in lowered):
        return None
    path = "."
    rest = toks[1:]
    for j, t in enumerate(rest):
        tl = t.lower()
        if tl in ("-path", "-literalpath") and j + 1 < len(rest):
            path = rest[j + 1]
            break
        if not t.startswith("-"):
            path = t
            break
    _, heavy, rel = classify(cwd, path)
    if heavy:
        return "Get-ChildItem -Recurse | Select-String 을 %s 전체에 -Filter/-Include 없이 돌리면 모든 파일을 읽습니다" % (rel if rel else "저장소 루트")
    return None


def evaluate(command, cwd):
    if "ALLOW_WHOLE_TREE_SEARCH=1" in command:
        return None
    cwd = norm_path(cwd or os.getcwd())
    for seg in split_segments(command):
        seg = seg.strip()
        if not seg:
            continue
        try:
            toks = tokenize(seg)
        except ValueError:
            toks = seg.split()
        if not toks:
            continue
        word, args = command_word(toks)
        if word is None:
            continue
        if word in CD_WORDS:
            target = next((a for a in args if not a.startswith("-")), None)
            if target:
                cwd = resolve(cwd, target)
            continue
        reason = None
        if word in ("grep", "egrep", "fgrep"):
            reason = check_grep(cwd, args)
        elif word == "rg":
            reason = check_rg(cwd, args)
        elif word == "git":
            reason = check_git(cwd, args)
        elif word in ("get-childitem", "gci", "ls", "dir"):
            reason = check_powershell(cwd, seg, command)
        if reason:
            return reason
    return None


def main():
    try:
        data = json.loads(sys.stdin.read() or "{}")
        command = (data.get("tool_input") or {}).get("command") or ""
        reason = evaluate(command, data.get("cwd") or "")
    except Exception:
        return 0
    if not reason:
        return 0
    message = (
        "전체 트리 텍스트 검색 차단: " + reason + ". "
        "이 저장소는 사용자 게임과 공유하는 USB 디스크(D:)에 있고, 이런 검색 1건이 10~135GB를 읽어 "
        "게임과 다른 세션을 멈춥니다(2026-09-23 실측). 대신: 좁은 하위 경로(godot/scripts, godot/scenes, "
        "godot/tests, godot/tools, docs/<폴더>)를 지정하거나, `grep -rnI <pat> godot --include='*.gd'`, "
        "`rg -n <pat> godot/scripts`, `rg -g '*.gd' ...`, `git grep -nI <pat> -- '*.gd' '*.md'` 처럼 "
        "파일 형식을 좁히고 `timeout 120` 으로 감싸세요. 정말 전체가 필요하면(사용자가 플레이 중이 아닐 때만) "
        "명령에 ALLOW_WHOLE_TREE_SEARCH=1 을 넣으세요."
    )
    # ASCII-escaped JSON: the hook's stdout code page (cp949) must not mangle Korean.
    sys.stdout.write(json.dumps({
        "hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "permissionDecision": "deny",
            "permissionDecisionReason": message,
        }
    }, ensure_ascii=True))
    return 0


if __name__ == "__main__":
    sys.exit(main())
