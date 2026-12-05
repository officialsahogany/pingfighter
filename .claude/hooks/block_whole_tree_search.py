"""PreToolUse guard: refuse whole-tree text searches on this repository.

The repo lives on a shared USB exFAT disk (D:). One recursive search over the
repo root, godot/ or docs/ reads 10-135 GB (every PNG, .godot/imported, .git
objects) and saturates the disk that the user's game and every other session
read from. Measured 2026-09-23: while such searches ran, D: was 1.7% idle with
queue 12.5; after they ended, queue 1.8.

Targets
- root: the repo root, a folder that contains a repo, a drive root, or a
  scratch root (D:/tmp, ...). Walkers (grep -r, find, Get-ChildItem -Recurse,
  findstr /s) are refused there even with a file-type filter, because the walk
  itself crosses .git and .godot. git grep (index) and rg (skips hidden and
  ignored folders) may search the root when a filter narrows the file set.
- container: godot/ and docs/. Allowed with a narrowing filter.
- heavy: asset, cache, build and log folders, and every top-level or godot/
  folder that is not on the light allowlist (fail closed). Allowed with a
  narrowing filter.
- light: everything else (godot/scripts, tools, docs/sprites, ...).

A filter narrows only when every alternative ends in a literal non-binary
extension (*.gd, *_smoke.gd, *.{gd,tscn}) or names one file. '*', '*.*',
'*.png' and 'test_*' do not. Unions (git pathspecs, find -o branches, several
--include) narrow only when every member does.

Shell handling: quotes, escapes, line continuations, comments, heredocs and
here-strings (bodies fed to a shell are checked), command substitution (also
inside double quotes), wrappers (timeout, nice, ionice, env, stdbuf, xargs,
...), reserved words (if/then/do/while/!/{), eval, nested shells (bash -c,
powershell -Command and -EncodedCommand, cmd /c and //c, Invoke-Expression),
cd/pushd/Set-Location with subshell scoping and `cd -`, simple and loop
variables, and file lists that find / git ls-files / git ls-tree / rg --files /
fd / ls / echo feed through filters into xargs, while-read loops or $(...)
operands. Walk targets that stay unresolved (unknown variables or
substitutions) are treated as broad.

Escape hatch: an unquoted ALLOW_WHOLE_TREE_SEARCH=1 assignment
(`ALLOW_WHOLE_TREE_SEARCH=1 grep ...`, `export ...`, `$env:ALLOW_WHOLE_TREE_SEARCH=1`),
to be used only when the user explicitly asked for a whole-tree search.
Internal errors allow the call (fail open) unless WHOLE_TREE_HOOK_STRICT=1,
which the regression test sets so parser crashes surface.
The settings.json prefilter must stay a superset of every word checked here;
tools/test_block_whole_tree_search_hook.py runs the real settings command.
"""

import base64
import glob as globmod
import json
import os
import re
import sys

ESCAPE_NAME = "ALLOW_WHOLE_TREE_SEARCH"
STRICT_ENV = "WHOLE_TREE_HOOK_STRICT"
MAX_DEPTH = 6
UNKNOWN = "\x00U\x00"   # value we cannot know (unset variable, opaque substitution)
NARROW = "\x00N\x00"    # file list produced by a search/listing whose own targets were checked
MARK_RE = re.compile("\x00(S\\d+|U|N)\x00")

# Folder classes (repo-relative, lower case). Sizes from `git ls-files --debug`, 2026-10-04.
LIGHT_TOP = frozenset((
    "tools", "scripts", "tests", ".claude", ".github", ".githooks", ".vscode", ".agents", "hooks", "mcp", "config",
    "core", "entities", "managers", "game_logic", "game_mechanics", "game_state", "item_effects", "ui",
    "utils", "ai", "events", "rendering", "network", "tutorial", "migration", "replay", "skills",
    "stages", "achievement", "modes", "deploy", "repositories", "optimization", "services", "soldier",
    "new_features", "steam", "packaging", "data", "localization", "downtown", "effects", "presentation",
))
LIGHT_GODOT = frozenset(("scripts", "scenes", "tests", "tools", "addons", "shaders", "docs", "developtool",
                         "localization", "data", "resources", "i18n"))
# Heavy whether or not they exist in this checkout; other unknown folders are heavy only if they exist.
KNOWN_HEAVY_TOP = frozenset((
    ".git", ".tmp", ".codex", ".codex_tmp", ".local_tools", ".venv_win", ".autocommit", ".pytest_cache",
    "__pycache__", "node_modules", "_work", "art_sources", "images", "bgm", "screenshots", "items", "sounds",
    "fonts", "font", "introstory", "background_remover", "assets", "backgrounds", "chat", "intro", "facecard",
    "stagevideo", "build", "dist", "exports", "trailer_exports", "output", "temp", "tmp", "logs",
    "legacy_backups", "crash_dumps", "replays", "generated_audio", "promo_work", "portfolio",
    "pitch_deck_aicon_2026", "brochure_assets_current", "exhibition", "tmp_smasher_exports", "aibuisnessfull",
    "aibuisnessfull2", "outwork",
))
KNOWN_HEAVY_GODOT = frozenset((".godot", ".tmp", ".codex_tmp", "assets", "builds", "codex_logs", "godot", "logs",
                               "preview_outputs", "test_artifacts", "tmp", "voice", "lingpet"))
HEAVY_DOCS = frozenset(("art_candidates", "qa_evidence", "qa", "references"))
HEAVY_CLAUDE = frozenset(("worktrees",))
SCRATCH_ROOTS = frozenset(("d:/tmp", "d:/codex_tmp", "e:/codex_tmp", "c:/codex_gate_trees", "c:/codex_tmp",
                           "c:/claude_tmp", "c:/tmp"))
HEAVY_SEGMENTS = frozenset((
    ".git", ".godot", ".tmp", "assets", "art_candidates", "qa_evidence", "art_sources", "images",
    "screenshots", "builds", "build", "dist", "exports", "logs", "tmp", "temp", "output", "worktrees", "bgm",
    "sounds", "items", "voice", "preview_outputs", "test_artifacts", "codex_logs",
))
HEAVY_EXTS = frozenset((
    "png", "webp", "jpg", "jpeg", "gif", "bmp", "tga", "tif", "tiff", "exr", "hdr", "psd", "kra",
    "ora", "ico", "ctex", "ctexarray", "stex", "res", "scn", "mesh", "wav", "ogg", "mp3", "flac",
    "m4a", "mp4", "webm", "mov", "avi", "mkv", "zip", "7z", "rar", "gz", "tgz", "xz", "bz2", "tar",
    "pck", "exe", "dll", "so", "pdb", "lib", "obj", "bin", "dat", "npz", "npy", "pt", "pth", "ckpt",
    "safetensors", "onnx", "ttf", "otf", "woff", "woff2", "pdf", "hwp", "hwpx", "docx", "xlsx",
    "pptx", "sqlite", "db", "pack", "idx", "log", "blend", "fbx", "glb", "asd", "pyz",
))

WILDCARD = re.compile(r"[*?\[]")
EXT_RE = re.compile(r"^(?P<stem>.*)\.(?P<ext>[A-Za-z0-9_+-]+)$")
REGEX_EXT_RE = re.compile(r"(?:\\\.|\[\.\]|\.)\(?(?:\?:)?([A-Za-z0-9_|]+)\)?(?:\$|\\b)?$")
ASSIGN_RE = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*=")
REDIR_ONLY_RE = re.compile(r"^(?:\d+|&|\*)?(?:>>?|<)(?:&\d*-?)?$")
REDIR_ATTACHED_RE = re.compile(r"^(?:\d+|&|\*)?(?:>>?|<)\S")
VAR_RE = re.compile(r"\$\{([A-Za-z_][A-Za-z0-9_]*)(\}|[^}]*\})|\$(?:env:)?([A-Za-z_][A-Za-z0-9_]*)", re.I)
CMD_VAR_RE = re.compile(r"%([A-Za-z_][A-Za-z0-9_]*)%")
FINDSTR_OPT = re.compile(r"^(?:/{1,2}|-)([A-Za-z]+)(?::(.*))?$")
# One comparison on a file-name property inside a Where-Object condition, with its whole value list.
PS_COMP_RE = re.compile(
    r"(?:\$_\.|\$psitem\.)?\b(?P<prop>extension|name|fullname|basename)\s*"
    r"-(?P<op>[ci]?(?:eq|ne|in|notin|like|notlike|match|notmatch))\b\s*"
    r"(?P<rhs>(?:'[^']*'|\"[^\"]*\"|[^\s'\",(){}|]+)(?:\s*,\s*(?:'[^']*'|\"[^\"]*\"|[^\s'\",(){}|]+))*)",
    re.I)
PS_ANY_COMP_RE = re.compile(
    r"-[ci]?(?:eq|ne|lt|le|gt|ge|in|notin|like|notlike|match|notmatch|contains|notcontains)\b", re.I)
PS_READERS_TEXT = re.compile(r"readall(?:text|lines|bytes)|\[(?:system\.)?io\.file\]|streamreader")

GREP_WORDS = {"grep", "egrep", "fgrep"}
SEARCH_WORDS = GREP_WORDS | {"rg", "findstr", "select-string", "sls"}
POSIX_SHELLS = {"bash", "sh", "zsh", "dash", "ksh"}
PWSH_WORDS = {"powershell", "pwsh"}
CD_WORDS = {"cd", "pushd", "chdir", "set-location", "sl", "push-location"}
GCI_WORDS = {"get-childitem", "gci", "ls", "dir"}
CONTENT_READERS = {"select-string", "sls", "get-content", "gc", "cat", "type"}
IEX_WORDS = {"invoke-expression", "iex"}
FOREACH_WORDS = {"foreach-object", "%", "foreach"}
PASS_THROUGH = {"sort", "uniq", "head", "tail", "tr", "cat", "sed", "awk", "cut", "tee", "rev", "nl",
                "shuf", "column", "dos2unix", "unix2dos"}
SIMPLE_WRAPPERS = {"nohup", "time", "command", "builtin", "exec", "sudo", "doas", "unbuffer",
                   "winpty", "chronic"}
RESERVED_SKIP = {"if", "then", "else", "elif", "do", "while", "until", "!", "{", "coproc"}
RESERVED_END = {"fi", "done", "esac", "}", "function"}
NAME_PROPS = {"name", "fullname", "basename", "directoryname", "pspath", "pschildname"}

BREAKS = {"bash": set("|;&\n()"), "powershell": set("|;\n(){}"), "cmd": set("|&\n()")}
ESC = {"bash": "\\", "powershell": "`", "cmd": "^"}
STATEMENT_SEPS = {";", "\n", "&&", "||", "&"}

TIMEOUT_ARG = {"-s", "--signal", "-k", "--kill-after"}
NICE_ARG = {"-n", "--adjustment"}
IONICE_ARG = {"-c", "-n", "-p", "-P", "-u", "--class", "--classdata", "--pid", "--pgid", "--uid"}
STDBUF_ARG = {"-i", "-o", "-e", "--input", "--output", "--error"}
XARGS_ARG = {"-a", "-d", "-E", "-I", "-L", "-n", "-P", "-s", "--arg-file", "--delimiter",
             "--max-args", "--max-procs", "--max-chars", "--process-slot-var"}
SUDO_ARG = {"-u", "-g", "-C", "-D", "-h", "-p", "-r", "-t", "-U"}

# GNU grep long options (all of them, so abbreviations resolve like getopt): name -> takes arg.
GREP_SHORT_ARG = set("efmABCdD")
GREP_LONG = {
    "--extended-regexp": False, "--fixed-strings": False, "--basic-regexp": False,
    "--perl-regexp": False, "--regexp": True, "--file": True, "--ignore-case": False,
    "--no-ignore-case": False, "--word-regexp": False, "--line-regexp": False, "--null-data": False,
    "--no-messages": False, "--invert-match": False, "--version": False, "--help": False,
    "--max-count": True, "--byte-offset": False, "--line-number": False, "--line-buffered": False,
    "--with-filename": False, "--no-filename": False, "--label": True, "--only-matching": False,
    "--quiet": False, "--silent": False, "--binary-files": True, "--text": False,
    "--directories": True, "--devices": True, "--recursive": False,
    "--dereference-recursive": False, "--include": True, "--exclude": True,
    "--exclude-from": True, "--exclude-dir": True, "--files-without-match": False,
    "--files-with-matches": False, "--count": False, "--initial-tab": False, "--null": False,
    "--before-context": True, "--after-context": True, "--context": True, "--color": False,
    "--colour": False, "--binary": False, "--group-separator": True, "--no-group-separator": False,
}
RG_SHORT_ARG = set("efgtTmABCMjrEd")
RG_LONG = {name: True for name in (
    "--regexp", "--file", "--glob", "--iglob", "--type", "--type-not", "--max-count",
    "--after-context", "--before-context", "--context", "--max-columns", "--threads", "--replace",
    "--encoding", "--sort", "--sortr", "--type-add", "--type-clear", "--pre", "--pre-glob",
    "--max-depth", "--color", "--colors", "--context-separator", "--path-separator",
    "--max-filesize", "--ignore-file", "--field-match-separator", "--field-context-separator",
    "--engine", "--dfa-size-limit", "--regex-size-limit", "--hyperlink-format")}
RG_UNRESTRICT = {"--no-ignore", "--no-ignore-vcs", "--no-ignore-dot", "--no-ignore-files",
                 "--no-ignore-global", "--no-ignore-parent", "--no-ignore-exclude", "--hidden",
                 "--text", "--binary", "--unrestricted", "-u", "-a", "-."}
GITGREP_SHORT_ARG = set("efmABC")
GITGREP_LONG = {
    "--cached": False, "--untracked": False, "--no-index": False, "--no-exclude-standard": False,
    "--exclude-standard": False, "--recurse-submodules": False, "--text": False,
    "--textconv": False, "--no-textconv": False, "--ignore-case": False, "--max-depth": True,
    "--word-regexp": False, "--invert-match": False, "--full-name": False,
    "--extended-regexp": False, "--basic-regexp": False, "--perl-regexp": False,
    "--fixed-strings": False, "--line-number": False, "--column": False,
    "--files-with-matches": False, "--name-only": False, "--files-without-match": False,
    "--open-files-in-pager": False, "--null": False, "--only-matching": False, "--count": False,
    "--color": False, "--no-color": False, "--break": False, "--heading": False,
    "--show-function": False, "--function-context": False, "--threads": True,
    "--after-context": True, "--before-context": True, "--context": True, "--max-count": True,
    "--quiet": False, "--all-match": False, "--and": False, "--or": False, "--not": False,
}
LSFILES_SHORT_ARG = set("xX")
LSFILES_LONG = {
    "--cached": False, "--deleted": False, "--modified": False, "--others": False,
    "--ignored": False, "--stage": False, "--killed": False, "--directory": False,
    "--no-empty-directory": False, "--unmerged": False, "--resolve-undo": False, "--eol": False,
    "--exclude": True, "--exclude-from": True, "--exclude-per-directory": True,
    "--exclude-standard": False, "--error-unmatch": False, "--with-tree": True, "--full-name": False,
    "--recurse-submodules": False, "--abbrev": False, "--debug": False, "--deduplicate": False,
    "--sparse": False, "--format": False,
}
LSTREE_LONG = {"--name-only": False, "--name-status": False, "--full-name": False, "--full-tree": False,
               "--abbrev": False, "--format": False, "--long": False, "--object-only": False}
FD_SHORT_ARG = set("edtEcjxXS")
FD_LONG = {name: True for name in ("--extension", "--max-depth", "--type", "--exclude", "--size",
                                    "--changed-within", "--changed-before", "--owner", "--exec",
                                    "--exec-batch", "--threads", "--max-results", "--glob-pattern")}
GCI_PARAMS = ("-path", "-literalpath", "-filter", "-include", "-exclude", "-recurse", "-depth",
              "-force", "-name", "-attributes", "-directory", "-file", "-hidden", "-readonly",
              "-system", "-followsymlink", "-erroraction", "-warningaction", "-informationaction",
              "-errorvariable", "-warningvariable", "-informationvariable", "-outvariable", "-outbuffer",
              "-pipelinevariable", "-verbose", "-debug")
GCI_ALIASES = {"-r": "-recurse", "-s": "-recurse", "-rec": "-recurse", "-ad": "-directory",
               "-d": "-directory", "-af": "-file", "-ah": "-hidden", "-h": "-hidden", "-ar": "-readonly",
               "-as": "-system", "-ea": "-erroraction", "-wa": "-warningaction",
               "-infa": "-informationaction", "-ev": "-errorvariable", "-wv": "-warningvariable",
               "-iv": "-informationvariable", "-ov": "-outvariable", "-ob": "-outbuffer",
               "-pv": "-pipelinevariable", "-vb": "-verbose", "-db": "-debug", "-lp": "-literalpath",
               "-pspath": "-literalpath"}
GCI_VALUE = {"-path", "-literalpath", "-filter", "-include", "-exclude", "-depth", "-attributes",
             "-erroraction", "-warningaction", "-informationaction", "-errorvariable", "-warningvariable",
             "-informationvariable", "-outvariable", "-outbuffer", "-pipelinevariable"}
PS_VALUE_OPTS = {"-executionpolicy", "-ex", "-ep", "-windowstyle", "-w", "-configurationname",
                 "-inputformat", "-if", "-outputformat", "-of", "-version", "-v", "-psconsolefile",
                 "-settingsfile", "-custompipename"}
PS_CWD_OPTS = {"-workingdirectory", "-wd"}
FIND_TESTS_1 = {"-name", "-iname", "-path", "-ipath", "-wholename", "-iwholename", "-regex", "-iregex",
                "-lname", "-ilname", "-type", "-xtype", "-size", "-mtime", "-mmin", "-atime", "-amin",
                "-ctime", "-cmin", "-newer", "-anewer", "-cnewer", "-perm", "-user", "-group", "-uid",
                "-gid", "-links", "-inum", "-samefile", "-used", "-maxdepth", "-mindepth", "-fstype",
                "-context", "-printf", "-fprint", "-fprint0", "-fls", "-regextype", "-files0-from",
                "-newerXY"}
FIND_OUTPUT = {"-print", "-print0", "-printf", "-fprint", "-fprint0", "-fprintf", "-ls", "-fls"}
FIND_EXEC = {"-exec", "-execdir", "-ok", "-okdir"}


class Ctx(object):
    def __init__(self, cwd, shell, variables, known_roots, scopes, cache):
        self.cwd = cwd
        self.shell = shell
        self.vars = variables
        self.known_roots = known_roots
        self.scopes = scopes
        self.cache = cache
        self.oldpwd = cwd
        self.cwd_stack = []
        self.loop_scope = None

    def at(self, cwd):
        other = Ctx(cwd, self.shell, self.vars, self.known_roots, self.scopes, self.cache)
        other.loop_scope = self.loop_scope
        return other

    def key(self, name):
        return name.lower() if self.shell == "powershell" else name

    def mark(self, scope):
        tag = "S%d" % len(self.scopes)
        self.scopes[tag] = scope
        return "\x00%s\x00" % tag


class Analysis(object):
    def __init__(self):
        self.reason = None
        self.out_scope = None


# --- paths -----------------------------------------------------------------

def norm_path(p):
    p = p.strip().replace("\\", "/")
    if p.startswith("~"):
        p = os.path.expanduser("~").replace("\\", "/") + p[1:]
    m = re.match(r"^/(?:mnt/|cygdrive/)?([a-zA-Z])(?=/|$)", p)
    if m:
        p = m.group(1) + ":" + (p[m.end():] or "/")
    return p


def resolve(cwd, p):
    p = norm_path(p) or "."
    if re.match(r"^[a-zA-Z]:", p):
        full = p if len(p) > 2 else p + "/"
    elif p.startswith("/"):
        full = p
    else:
        full = cwd.rstrip("/") + "/" + p
    return os.path.normpath(full).replace("\\", "/")


_ROOT_CACHE = {}


def git_root(path):
    """Nearest folder holding .git, with whether it is this Godot project."""
    cur, seen, found = path, [], (None, False)
    for _ in range(32):
        key = cur.lower()
        if key in _ROOT_CACHE:
            found = _ROOT_CACHE[key]
            break
        seen.append(key)
        if os.path.exists(cur + "/.git"):
            found = (cur, os.path.isfile(cur + "/godot/project.godot"))
            break
        parent = os.path.dirname(cur)
        if not parent or parent == cur:
            break
        cur = parent
    for key in seen:
        _ROOT_CACHE[key] = found
    return found


def project_root(path):
    root, is_project = git_root(path)
    return root if is_project else None


def classify(ctx, p):
    """Return (label, kind) for a broad search target, kind in root/container/heavy; else None."""
    if "\x00" in p:
        return None   # callers handled scope/unknown markers first; what is left is a NARROW list
    full = resolve(ctx.cwd, p)
    if os.path.isfile(full):
        return None
    leaf = EXT_RE.match(full.rsplit("/", 1)[-1])
    if leaf and leaf.group("stem") and not os.path.isdir(full):
        return None   # names one file (maybe not created yet), not a folder
    low = full.lower().rstrip("/")
    if re.match(r"^[a-z]:$", low) or low in SCRATCH_ROOTS:
        return (full, "root")
    root = project_root(full)
    if root is None:
        for known in ctx.known_roots:
            if known.lower().startswith(low + "/"):
                return ("저장소를 품은 상위 폴더 " + full, "root")
        return None
    rel = os.path.relpath(full, root).replace("\\", "/")
    rel = "" if rel == "." else rel.lower().rstrip("/")
    if rel == "":
        return ("저장소 루트", "root")
    parts = rel.split("/")
    top = parts[0]
    if top in ("godot", "docs"):
        if len(parts) == 1:
            return (rel, "container")
        sub = parts[1]
        if top == "docs":
            return (rel, "heavy") if sub in HEAVY_DOCS else None
        if sub in LIGHT_GODOT:
            return None
        if sub in KNOWN_HEAVY_GODOT or os.path.isdir(root + "/godot/" + sub):
            return (rel, "heavy")
        return None
    if top == ".claude":
        return (rel, "heavy") if len(parts) > 1 and parts[1] in HEAVY_CLAUDE else None
    if top in LIGHT_TOP:
        return None
    if top in KNOWN_HEAVY_TOP or os.path.isdir(root + "/" + top):
        return (rel, "heavy")
    return None


# --- file-name patterns ------------------------------------------------------

def expand_braces(pat, limit=64):
    out = [pat]
    for _ in range(8):
        nxt, changed = [], False
        for p in out:
            m = re.search(r"\{([^{}]*)\}", p)
            if m and "," in m.group(1):
                changed = True
                nxt.extend(p[:m.start()] + alt + p[m.end():] for alt in m.group(1).split(","))
            else:
                nxt.append(p)
        out = nxt[:limit]
        if not changed:
            break
    return out


def name_pattern_narrows(pat):
    """True when every alternative selects a concrete non-binary file type or one name."""
    pat = pat.strip().replace("\\", "/")
    if not pat or "\x00" in pat:
        return False
    for alt in expand_braces(pat):
        base = alt.rstrip("/").rsplit("/", 1)[-1]
        if not base:
            return False
        if not WILDCARD.search(base):
            continue   # one literal name, whatever its extension
        m = EXT_RE.match(base)
        if not m or m.group("ext").lower() in HEAVY_EXTS:
            return False
    return True


def file_glob_narrows(op):
    """A shell glob operand that only names files of a concrete type (`dir/*.gd`), not folders."""
    if not WILDCARD.search(op) or "\x00" in op:
        return False
    for alt in expand_braces(op.replace("\\", "/")):
        m = EXT_RE.match(alt.rstrip("/").rsplit("/", 1)[-1])
        if not m or not m.group("stem") or m.group("ext").lower() in HEAVY_EXTS:
            return False
    return True


def regex_narrows(rx):
    m = REGEX_EXT_RE.search(rx.strip().strip("'\""))
    if not m:
        return False
    exts = [e for e in m.group(1).split("|") if e]
    return bool(exts) and all(e.lower() not in HEAVY_EXTS for e in exts)


def glob_base(p):
    p = p.replace("\\", "/")
    m = WILDCARD.search(p)
    prefix = p[:m.start()] if m else p
    return prefix.rsplit("/", 1)[0] if "/" in prefix else "."


def target_bases(p):
    return [glob_base(alt) if WILDCARD.search(alt) else alt for alt in expand_braces(p)]


def expanded_bases(ctx, p):
    """Like target_bases, but expands directory globs (`*/assets`) the way the shell would."""
    out = []
    for alt in expand_braces(p):
        if not WILDCARD.search(alt) or "\x00" in alt:
            out.append(alt if not WILDCARD.search(alt) else glob_base(alt))
            continue
        norm = alt.replace("\\", "/").replace("**", "*")
        if sum(1 for seg in norm.split("/") if WILDCARD.search(seg)) <= 2:
            pattern = norm if re.match(r"^[a-zA-Z]:|^/", norm) else ctx.cwd.rstrip("/") + "/" + norm
            try:
                matches = []
                for hit in globmod.iglob(norm_path(pattern)):
                    matches.append(hit.replace("\\", "/"))
                    if len(matches) >= 256:
                        break
            except Exception:
                matches = []
            if matches:
                out.extend(matches)
                continue
        out.append(glob_base(alt))
    return out


def path_pattern_narrows(ctx, pat):
    """find -path / -wholename: an extension, a light literal prefix, or a light literal folder."""
    if name_pattern_narrows(pat):
        return True
    p = pat.replace("\\", "/")
    m = WILDCARD.search(p)
    prefix = p[:m.start()] if m else p
    if "/" in prefix:
        base = prefix.rsplit("/", 1)[0]
        if base not in ("", ".") and classify(ctx, base) is None:
            return True
    rest = p[m.start():] if m else ""
    return any(seg and not WILDCARD.search(seg) and seg.lower() not in HEAVY_SEGMENTS
               for seg in rest.split("/")[1:])


def marker_info(ctx, s):
    """(scope_reason, unresolved) carried by substitution / variable markers in an operand."""
    scope, unresolved = None, False
    for m in MARK_RE.finditer(s):
        if m.group(1) == "U":
            unresolved = True
        elif scope is None:
            scope = ctx.scopes.get(m.group(1))
    if unresolved and scope is None and ctx.loop_scope:
        scope = ctx.loop_scope
    return scope, unresolved


def clean(s):
    return MARK_RE.sub("$(...)", s)


# --- shell text --------------------------------------------------------------

def scan_substitution(text, i, shell):
    """text[i:] starts with `$(` or `@(`; return the index just past the matching `)`."""
    esc, depth, quote, j, n = ESC[shell], 0, None, i + 1, len(text)
    while j < n:
        ch = text[j]
        if quote:
            if ch == esc and quote == '"' and j + 1 < n:
                j += 2
                continue
            if ch == quote:
                quote = None
        elif ch in "'\"":
            quote = ch
        elif ch == esc and j + 1 < n:
            j += 2
            continue
        elif ch == "(":
            depth += 1
        elif ch == ")":
            depth -= 1
            if depth == 0:
                return j + 1
        j += 1
    return n


def scan_backtick(text, i):
    j, n = i + 1, len(text)
    while j < n:
        if text[j] == "\\" and j + 1 < n:
            j += 2
            continue
        if text[j] == "`":
            return j + 1
        j += 1
    return n


def substitutions(text, shell):
    """Inner commands of $(...) (and backticks in bash) outside single quotes."""
    if shell == "cmd":
        return []
    out, quote, i, n = [], None, 0, len(text)
    while i < n:
        ch = text[i]
        if quote == "'":
            if ch == "'":
                quote = None
            i += 1
            continue
        if ch == ESC[shell] and i + 1 < n:
            i += 2
            continue
        if ch == '"':
            quote = None if quote == '"' else '"'
            i += 1
            continue
        if ch == "'" and quote is None:
            quote = "'"
            i += 1
            continue
        if text.startswith("$(", i) or (shell == "powershell" and text.startswith("@(", i)):
            j = scan_substitution(text, i, shell)
            out.append(text[i + 2:j - 1])
            i = j
            continue
        if shell == "bash" and ch == "`":
            j = scan_backtick(text, i)
            out.append(text[i + 1:j - 1])
            i = j
            continue
        i += 1
    return out


def find_heredocs(line):
    """Quote-aware `<<DELIM` operators in a bash line: [(delimiter, quoted)]."""
    res, quote, i, n = [], None, 0, len(line)
    while i < n:
        ch = line[i]
        if quote:
            if ch == "\\" and quote == '"' and i + 1 < n:
                i += 2
                continue
            if ch == quote:
                quote = None
            i += 1
            continue
        if ch == "\\" and i + 1 < n:
            i += 2
            continue
        if ch in "'\"":
            quote = ch
            i += 1
            continue
        if line.startswith("<<", i) and not line.startswith("<<<", i) and (i == 0 or line[i - 1] != "<"):
            j = i + 2
            if j < n and line[j] == "-":
                j += 1
            while j < n and line[j] in " \t":
                j += 1
            m = re.match(r"(['\"])([^'\"]+)\1|\\?([A-Za-z_][A-Za-z0-9_]*)", line[j:])
            if m:
                res.append((m.group(2) or m.group(3), bool(m.group(1)) or line[j:j + 1] == "\\"))
                i = j + m.end()
                continue
        i += 1
    return res


def strip_heredocs(command, shell):
    """Remove heredoc / here-string bodies; return (text, [(owner_line, quoted, body)])."""
    if shell == "cmd" or ("<<" not in command and "@'" not in command and '@"' not in command):
        return command, []
    out, bodies, pending, here_ps, cur = [], [], [], None, None
    for line in command.split("\n"):
        if here_ps:
            stripped = line.lstrip()
            if stripped.startswith(here_ps):
                bodies.append(cur)
                cur, here_ps = None, None
                out.append(stripped[2:])
            else:
                cur[2].append(line)
            continue
        if pending:
            if line.strip() == pending[0][0]:
                pending.pop(0)
                bodies.append(cur)
                cur = (pending[0][2], pending[0][1], []) if pending else None
            else:
                cur[2].append(line)
            continue
        tail = line.rstrip()
        if shell == "powershell" and tail.endswith(("@'", '@"')):
            here_ps = tail[-1] + "@"
            cur = (None, tail[-1] == "'", [])
            out.append(tail[:-2] + tail[-1] * 2)
            continue
        out.append(line)
        if shell == "bash":
            for delim, quoted in find_heredocs(line):
                pending.append((delim, quoted, line))
            if pending:
                cur = (pending[0][2], pending[0][1], [])
    if cur is not None:
        bodies.append(cur)
    return "\n".join(out), [(owner, quoted, "\n".join(lines)) for owner, quoted, lines in bodies]


def split_segments(command, shell):
    """Return [(text, separator_before)] split on unquoted control operators."""
    breaks, esc = BREAKS[shell], ESC[shell]
    segs, buf, quote, sep = [], [], None, None
    i, n = 0, len(command)
    while i < n:
        ch = command[i]
        if quote == "'":
            buf.append(ch)
            if ch == "'":
                quote = None
            i += 1
            continue
        if quote == '"':
            if ch == esc and shell != "cmd" and i + 1 < n:
                buf.append(command[i:i + 2])
                i += 2
                continue
            if ch == '"':
                quote = None
            elif command.startswith("$(", i) and shell != "cmd":
                j = scan_substitution(command, i, shell)
                buf.append(command[i:j])
                i = j
                continue
            elif ch == "`" and shell == "bash":
                j = scan_backtick(command, i)
                buf.append(command[i:j])
                i = j
                continue
            buf.append(ch)
            i += 1
            continue
        if ch == esc and i + 1 < n:
            buf.append(command[i:i + 2])
            i += 2
            continue
        if ch in "'\"" and not (shell == "cmd" and ch == "'"):
            quote = ch
            buf.append(ch)
            i += 1
            continue
        if shell != "cmd" and (command.startswith("$(", i) or (shell == "powershell" and command.startswith("@(", i))):
            j = scan_substitution(command, i, shell)
            buf.append(command[i:j])
            i = j
            continue
        if shell == "bash" and ch == "`":
            j = scan_backtick(command, i)
            buf.append(command[i:j])
            i = j
            continue
        last = buf[-1][-1] if buf else " "
        if ch == "#" and shell != "cmd" and last.isspace():
            nl = command.find("\n", i)
            i = n if nl < 0 else nl
            continue
        if ch in breaks:
            if ch == "&" and (last in "<>" or command[i + 1:i + 2] == ">"):
                buf.append(ch)
                i += 1
                continue
            if ch == "\n" and not "".join(buf).strip():
                i += 1
                continue
            op = command[i:i + 2] if command[i:i + 2] in ("||", "&&") else ch
            segs.append(("".join(buf), sep))
            buf, sep = [], op
            i += len(op)
            continue
        buf.append(ch)
        i += 1
    segs.append(("".join(buf), sep))
    return segs


def statement_ids(segs):
    ids, sid = [], 0
    for _, sep in segs:
        if sep in STATEMENT_SEPS:
            sid += 1
        ids.append(sid)
    return ids


def tokenize(text, shell):
    """Return [(value, quoted, single_quoted_only)]; $(...) and backticks stay inside the value."""
    esc = ESC[shell]
    toks, buf, quoted, in_tok, quote, unsingle = [], [], False, False, None, False
    i, n = 0, len(text)

    def push():
        toks.append(("".join(buf), quoted, quoted and not unsingle))

    while i < n:
        ch = text[i]
        if quote == "'":
            if ch == "'":
                quote = None
            else:
                buf.append(ch)
            i += 1
            continue
        if quote == '"':
            unsingle = True
            if ch == '"':
                quote = None
                i += 1
                continue
            if shell != "cmd" and text.startswith("$(", i):
                j = scan_substitution(text, i, shell)
                buf.append(text[i:j])
                i = j
                continue
            if shell == "bash" and ch == "`":
                j = scan_backtick(text, i)
                buf.append(text[i:j])
                i = j
                continue
            if ch == esc and shell != "cmd" and i + 1 < n:
                nxt = text[i + 1]
                if nxt == "\n":
                    i += 2
                    continue
                if shell == "powershell" or nxt in '"\\$`':
                    buf.append(nxt)
                    i += 2
                    continue
            buf.append(ch)
            i += 1
            continue
        if ch == esc and i + 1 < n:
            nxt = text[i + 1]
            if nxt == "\n":
                i += 2
                continue
            if nxt == "\r" and text[i + 2:i + 3] == "\n":
                i += 3
                continue
            buf.append(nxt)
            in_tok, quoted, unsingle = True, True, True
            i += 2
            continue
        if ch.isspace():
            if in_tok:
                push()
                buf, quoted, in_tok, unsingle = [], False, False, False
            i += 1
            continue
        if ch == "#" and not in_tok and shell != "cmd":
            break
        in_tok = True
        if ch in "'\"" and not (shell == "cmd" and ch == "'"):
            quote, quoted = ch, True
            i += 1
            continue
        unsingle = True
        if shell != "cmd" and (text.startswith("$(", i) or (shell == "powershell" and text.startswith("@(", i))):
            j = scan_substitution(text, i, shell)
            buf.append(text[i:j])
            i = j
            continue
        if shell == "bash" and ch == "`":
            j = scan_backtick(text, i)
            buf.append(text[i:j])
            i = j
            continue
        buf.append(ch)
        i += 1
    if in_tok:
        push()
    return toks


def strip_redirections(toks):
    out, skip = [], False
    for tok in toks:
        value, quoted = tok[0], tok[1]
        if skip:
            skip = False
            continue
        if not quoted:
            if REDIR_ONLY_RE.match(value):
                skip = not re.search(r"&\d*-?$", value)
                continue
            if REDIR_ATTACHED_RE.match(value):
                continue
        out.append(tok)
    return out


def command_base(token):
    base = norm_path(token).rstrip("/").rsplit("/", 1)[-1].lower()
    return base[:-4] if base.endswith(".exe") else base


def known_command_value(tokens, ctx):
    """Values of a few commands agents use to name folders (repo root, cwd, joined paths)."""
    t = [x.lower() for x in tokens]
    if len(t) >= 3 and t[0] == "git" and t[-2:] == ["rev-parse", "--show-toplevel"]:
        cwd = ctx.cwd
        if len(t) == 5 and tokens[1] == "-C":
            cwd = resolve(cwd, tokens[2])
        root, _ = git_root(resolve(cwd, "."))
        return root or UNKNOWN
    if t in (["pwd"], ["get-location"], ["(get-location).path"], ["$pwd.path"]):
        return ctx.cwd
    if t and t[0] == "join-path" and len(tokens) >= 3:
        args = [a for a in tokens[1:] if not a.startswith("-")]
        if len(args) >= 2:
            return resolve(resolve(ctx.cwd, expand_value(args[0], ctx)), expand_value(args[1], ctx))
    if t and t[0] in ("resolve-path", "convert-path", "realpath") and len(tokens) == 2:
        return resolve(ctx.cwd, expand_value(tokens[1], ctx))
    return None


LIST_WORDS = GREP_WORDS | {"rg", "find", "git", "fd", "fdfind"}


def substitution_value(inner, ctx, depth):
    """Value of $(inner): a known path, a broad file-list scope marker, NARROW or UNKNOWN."""
    toks = [v for v, _, _ in tokenize(inner.strip(), ctx.shell)]
    if toks:
        known = known_command_value(toks, ctx)
        if known is not None:
            return known
    sub = analyze(inner, ctx.cwd, ctx.shell, depth + 1, ctx)
    if sub.out_scope:
        return ctx.mark(sub.out_scope)
    segs = [s for s in split_segments(inner, ctx.shell) if s[0].strip()]
    word, args = None, []
    for text, _ in reversed(segs):
        word, args = peek(text, ctx)
        if word not in PASS_THROUGH:
            break
    if word in LIST_WORDS and not sub.reason:
        return NARROW   # its own targets were checked: the list it prints is narrow
    if word in ("ls", "echo", "printf") and len(segs) == 1:
        ops = [a for a in args if not a.startswith("-")]
        if word == "printf" and ops:
            ops = ops[1:]
        ops = [expand_value(o, ctx, depth) for o in ops] or (["."] if word == "ls" else [])
        if ops and ctx.shell == "bash":
            return ops[0] if len(ops) == 1 else "{%s}" % ",".join(ops)
    return UNKNOWN


def expand_value(value, ctx, depth=0, single=False):
    """Expand substitutions and variables; unknown parts become markers."""
    if single or ("$" not in value and "`" not in value and "%" not in value):
        return value
    out, i, n = [], 0, len(value)
    while i < n:
        if value.startswith("$(", i) or (ctx.shell == "powershell" and value.startswith("@(", i)):
            j = scan_substitution(value, i, ctx.shell)
            out.append(substitution_value(value[i + 2:j - 1], ctx, depth))
            i = j
            continue
        if ctx.shell == "bash" and value[i] == "`":
            j = scan_backtick(value, i)
            out.append(substitution_value(value[i + 1:j - 1], ctx, depth))
            i = j
            continue
        m = VAR_RE.match(value, i)
        if m:
            name = m.group(1) or m.group(3)
            key = ctx.key(name)
            if ctx.shell == "powershell" and name.lower() in ("true", "false", "null"):
                out.append(m.group(0))
            elif m.group(1) and m.group(2) != "}":
                out.append(UNKNOWN)   # ${name:0:40}, ${name%x}, ... : not worth emulating
            elif key in ctx.vars:
                out.append(ctx.vars[key])
            elif name.upper() == "PWD":
                out.append(ctx.cwd)
            elif os.environ.get(name) is not None:
                out.append(os.environ[name])
            else:
                out.append(UNKNOWN)
            i = m.end()
            continue
        out.append(value[i])
        i += 1
    text = "".join(out)
    if ctx.shell == "cmd" and "%" in text:
        text = CMD_VAR_RE.sub(lambda mm: ctx.vars.get(mm.group(1), os.environ.get(mm.group(1), UNKNOWN)), text)
    return text


def record_assignment(name, raw_value, ctx, depth):
    if name.lower().startswith("env:"):
        name = name[4:]
    ctx.vars[ctx.key(name)] = expand_value(raw_value, ctx, depth)


def assignment_prefix(toks, ctx, depth):
    """Record pure assignments (returns []); strip `$x =` before a PowerShell command."""
    raw = [t[0] for t in toks]
    if ctx.shell == "powershell":
        single = re.match(r"^\$([A-Za-z_][\w:]*)=(.+)$", raw[0], re.S)
        if single and len(raw) == 1:
            record_assignment(single.group(1), single.group(2), ctx, depth)   # $t='C:\x' (no spaces)
            return []
        if raw[0].startswith("$") and not raw[0].lower().startswith("$_"):
            if len(raw) >= 2 and raw[1] == "=":
                name, rhs = raw[0][1:], toks[2:]
            elif raw[0].endswith("=") and len(raw[0]) > 2:
                name, rhs = raw[0][1:-1], toks[1:]
            else:
                return toks
            rhs_raw = [t[0] for t in rhs]
            known = known_command_value(rhs_raw, ctx) if rhs_raw else None
            if known is not None:
                ctx.vars[ctx.key(name.split(":")[-1])] = known
                return []
            literal = not rhs or (len(rhs) == 1 and (rhs[0][1] or re.match(r"^[\$./~\\]|^[A-Za-z]:|^\d", rhs_raw[0])))
            if literal:
                record_assignment(name, rhs_raw[0] if rhs_raw else "", ctx, depth)
                return []
            ctx.vars[ctx.key(name.split(":")[-1])] = UNKNOWN
            return rhs
        return toks
    words = toks
    if raw[0] in ("export", "declare", "local", "typeset", "readonly") or \
            (ctx.shell == "cmd" and raw[0].lower() == "set"):
        words = [t for t in toks[1:] if not t[0].startswith("-")]
        if not words:
            return []
    if all(ASSIGN_RE.match(t[0]) for t in words):
        for t in words:
            name, _, val = t[0].partition("=")
            record_assignment(name, val, ctx, depth)
        return []
    return toks


def hatch_requested(segs, shell):
    for text, _ in segs:
        toks = tokenize(text, shell)
        if shell == "powershell":
            joined = " ".join(t[0] for t in toks[:3])
            if re.match(r"^\$env:%s\s*=\s*1$" % ESCAPE_NAME, joined, re.I):
                return True
            continue
        i = 0
        while i < len(toks):
            value, quoted = toks[i][0], toks[i][1]
            if value in ("export", "env", "set") and not quoted:
                i += 1
                continue
            if not quoted and ASSIGN_RE.match(value):
                if value == ESCAPE_NAME + "=1":
                    return True
                i += 1
                continue
            break
    return False


def unwrap(values, ctx):
    """Skip env assignments, reserved words and wrappers; return the real command."""
    i, n = 0, len(values)
    from_stdin, cwd, literal = False, ctx.cwd, False

    def skip_opts(j, argset):
        while j < n and values[j].startswith("-") and values[j] not in ("-", "--"):
            j += 2 if values[j] in argset else 1
        if j < n and values[j] == "--":
            j += 1
        return j

    def result(word, args, nested=None):
        return {"word": word, "args": args, "from_stdin": from_stdin, "cwd": cwd,
                "literal": literal, "nested": nested}

    while i < n:
        t = values[i]
        if ASSIGN_RE.match(t):
            name, _, val = t.partition("=")
            if name == "GIT_LITERAL_PATHSPECS" and val not in ("", "0"):
                literal = True
            i += 1
            continue
        base = command_base(t)
        if ctx.shell == "bash" and t in RESERVED_SKIP:
            i += 1
        elif ctx.shell == "bash" and t in RESERVED_END:
            return None
        elif base == "&":
            i += 1
        elif base == "timeout":
            i = skip_opts(i + 1, TIMEOUT_ARG) + 1
        elif base == "nice":
            i = skip_opts(i + 1, NICE_ARG)
        elif base == "ionice":
            i = skip_opts(i + 1, IONICE_ARG)
        elif base == "stdbuf":
            i = skip_opts(i + 1, STDBUF_ARG)
        elif base == "xargs":
            from_stdin = True
            i = skip_opts(i + 1, XARGS_ARG)
        elif base == "eval" and ctx.shell == "bash":
            return result("eval", [], (" ".join(values[i + 1:]), "bash"))
        elif base == "env":
            j = i + 1
            while j < n:
                o = values[j]
                if o in ("-u", "--unset"):
                    j += 2
                elif o in ("-C", "--chdir") and j + 1 < n:
                    cwd = resolve(cwd, values[j + 1])
                    j += 2
                elif o.startswith("--chdir="):
                    cwd = resolve(cwd, o.split("=", 1)[1])
                    j += 1
                elif o in ("-S", "--split-string") and j + 1 < n:
                    return result("env", [], (" ".join(values[j + 1:]), "bash"))
                elif o.startswith("--split-string="):
                    return result("env", [], (" ".join([o.split("=", 1)[1]] + values[j + 1:]), "bash"))
                elif (o.startswith("-") and o != "-") or ASSIGN_RE.match(o):
                    j += 1
                else:
                    break
            i = j
        elif base in SIMPLE_WRAPPERS:
            if base == "command" and i + 1 < n and values[i + 1] in ("-v", "-V"):
                return None
            argset = {"-a"} if base == "exec" else (SUDO_ARG if base in ("sudo", "doas") else set())
            i = skip_opts(i + 1, argset)
        else:
            return result(base, values[i + 1:])
    return None


def join_for_cmd(args):
    if len(args) == 1:
        return args[0]
    return " ".join('"%s"' % a if re.search(r"[\s|&<>()^]", a) else a for a in args)


def nested_command(word, args):
    """Return (inner_command, shell) for bash -c, powershell -Command, cmd /c, iex."""
    if word in POSIX_SHELLS:
        i = 0
        while i < len(args):
            a = args[i]
            if a == "--" or not a.startswith(("-", "+")):
                return None
            if a.startswith("-") and not a.startswith("--") and "c" in a[1:]:
                return (args[i + 1], "bash") if i + 1 < len(args) else None
            takes = a in ("-o", "+o", "-O", "+O") or (not a.startswith("--") and a[-1] in "oO")
            i += 2 if takes else 1
        return None
    if word in PWSH_WORDS:
        i = 0
        while i < len(args):
            a = args[i]
            name = a.lower().split(":", 1)[0]
            if not name.startswith("-"):
                return None if word == "pwsh" else (" ".join(args[i:]), "powershell")
            if name == "-c" or (name.startswith("-com") and "-command".startswith(name)):
                return (" ".join(args[i + 1:]), "powershell")
            if name in ("-e", "-ec") or (name.startswith("-en") and "-encodedcommand".startswith(name)):
                if i + 1 >= len(args):
                    return None
                try:
                    return (base64.b64decode(args[i + 1]).decode("utf-16-le"), "powershell")
                except Exception:
                    return None
            if name == "-f" or (name.startswith("-fi") and "-file".startswith(name)):
                return None
            i += 2 if (name in PS_VALUE_OPTS or name in PS_CWD_OPTS) else 1
        return None
    if word == "cmd":
        for i, a in enumerate(args):
            if re.match(r"^/{1,2}[ckr]$", a.lower()):
                return (join_for_cmd(args[i + 1:]), "cmd")
        return None
    if word in IEX_WORDS:
        rest = [a for a in args if a.lower() not in ("-command", "-c")]
        return (" ".join(rest), "powershell") if rest else None
    return None


def peek(text, ctx):
    """(word, args) of a segment without side effects."""
    toks = strip_redirections(tokenize(text, ctx.shell))
    raw = [t[0] for t in toks]
    if not raw:
        return None, []
    if ctx.shell == "powershell" and raw[0].startswith("$") and len(raw) >= 3 and raw[1] == "=":
        raw = raw[2:]
    un = unwrap(raw, ctx.at(ctx.cwd))
    return (un["word"], un["args"]) if un else (None, [])


def cd_target(args, shell):
    if not args:
        return "~"
    rest = [a for a in args if not a.startswith("-") and not (shell == "cmd" and a.lower() == "/d")]
    if rest:
        return rest[0]
    if args == ["-"]:
        return "-"
    for i, a in enumerate(args):
        if a.lower() in ("-path", "-literalpath") and i + 1 < len(args):
            return args[i + 1]
    return None


# --- option parsing ------------------------------------------------------------

def canon_long(name, table):
    if name in table:
        return name
    cands = [k for k in table if k.startswith(name)]
    return cands[0] if len(cands) == 1 else name


def parse_opts(args, short_arg, long_table, abbrev=False):
    """Return (flags, [(option, value)], positionals)."""
    flags, values, pos = [], [], []
    i, n, ended = 0, len(args), False
    while i < n:
        a = args[i]
        if ended or a == "-" or not a.startswith("-"):
            pos.append(a)
            i += 1
            continue
        if a == "--":
            ended = True
            i += 1
            continue
        if a.startswith("--"):
            name, eq, val = a.partition("=")
            if abbrev:
                name = canon_long(name, long_table)
            flags.append(name)
            if eq:
                values.append((name, val))
            elif long_table.get(name) and i + 1 < n:
                values.append((name, args[i + 1]))
                i += 1
            i += 1
            continue
        if re.match(r"^-\d+$", a):
            flags.append(a)
            i += 1
            continue
        cluster = a[1:]
        for j, c in enumerate(cluster):
            flags.append("-" + c)
            if c in short_arg:
                rest = cluster[j + 1:]
                if rest:
                    values.append(("-" + c, rest))
                elif i + 1 < n:
                    values.append(("-" + c, args[i + 1]))
                    i += 1
                break
        i += 1
    return flags, values, pos


# --- reasons -----------------------------------------------------------------

def root_walk_reason(tool, label):
    return ("%s 가 %s 를 훑으면 확장자를 좁혀도 .git·.godot 까지 디렉터리를 전부 돕니다; 루트에서는 "
            "`git grep -nI <pat> -- '*.gd'` 나 `rg -g '*.gd' <pat>` 를 쓰세요" % (tool, label))


def broad_reason(tool, label, how):
    return "%s 가 %s 전체를 읽는데 %s 가 구체적인 확장자(예: '*.gd')로 좁혀지지 않았습니다" % (tool, label, how)


def unresolved_reason(tool, operand):
    return ("%s 의 검색 대상 %r 를 정적으로 알 수 없습니다(변수·명령 치환); 경로를 직접 쓰거나 "
            "좁은 하위 폴더로 바꾸세요" % (tool, clean(operand)))


# --- checks ----------------------------------------------------------------------

def check_grep(ctx, args, from_stdin, extra=()):
    flags, vals, pos = parse_opts(args, GREP_SHORT_ARG, GREP_LONG, abbrev=True)
    recursive = any(f in ("-r", "-R", "--recursive", "--dereference-recursive") for f in flags) or \
        any(n in ("-d", "--directories") and v == "recurse" for n, v in vals)
    has_pat = any(n in ("-e", "-f", "--regexp", "--file") for n, _ in vals)
    operands = (pos if has_pat else pos[1:]) + list(extra)
    includes = [v for n, v in vals if n == "--include"]
    narrowed = bool(includes) and all(name_pattern_narrows(v) for v in includes)
    if not recursive:
        for op in operands:
            scope, _ = marker_info(ctx, op)
            if scope:
                return scope
            if "**" in op and not name_pattern_narrows(op):
                for base in target_bases(op):
                    hit = classify(ctx, base)
                    if hit:
                        return "grep 에 ** 글롭으로 %s 전체 파일을 넘깁니다" % hit[0]
        return None
    if not operands and not from_stdin:
        operands = ["."]
    for op in operands:
        scope, unresolved = marker_info(ctx, op)
        if scope:
            return scope
        if unresolved:
            return unresolved_reason("grep -r", op)
        if file_glob_narrows(op):
            continue
        for base in expanded_bases(ctx, op):
            hit = classify(ctx, base)
            if not hit:
                continue
            if hit[1] == "root":
                return root_walk_reason("grep -r", hit[0])
            if not narrowed:
                return broad_reason("grep -r", hit[0], "--include")
    return None


def rg_filters_narrow(vals):
    globs = [v for n, v in vals if n in ("-g", "--glob", "--iglob")]
    positive = [g for g in globs if not g.startswith("!")]
    if positive:
        return all(name_pattern_narrows(g) for g in positive)
    types = [v for n, v in vals if n in ("-t", "--type")]
    if not types or any(t.lower() == "all" or t.lower() in HEAVY_EXTS for t in types):
        return False
    for added in (v for n, v in vals if n == "--type-add"):
        name, _, spec = added.partition(":")
        if name in types and (spec.startswith("include:") or not name_pattern_narrows(spec)):
            return False
    return True


def check_rg(ctx, args, from_stdin, stdin_piped, extra=()):
    flags, vals, pos = parse_opts(args, RG_SHORT_ARG, RG_LONG)
    if "--files" in flags or "--type-list" in flags:
        return None
    unrestricted = any(f in RG_UNRESTRICT for f in flags)
    hidden = "--hidden" in flags or "-." in flags or flags.count("-u") >= 2 or flags.count("--unrestricted") >= 2
    narrowed = rg_filters_narrow(vals)
    skips_git = any(n in ("-g", "--glob", "--iglob") and re.match(r"^!(\*\*/)?\.git(/\*\*|/)?$", v)
                    for n, v in vals)
    has_pat = any(n in ("-e", "-f", "--regexp", "--file") for n, _ in vals)
    operands = (pos if has_pat else pos[1:]) + list(extra)
    if not operands and not (from_stdin or stdin_piped):
        operands = ["."]
    for op in operands:
        scope, unresolved = marker_info(ctx, op)
        if scope:
            return scope
        if unresolved:
            if unrestricted and not narrowed:
                return unresolved_reason("rg", op)
            continue
        for base in expanded_bases(ctx, op):
            hit = classify(ctx, base)
            if not hit:
                continue
            if hit[1] == "root" and hidden and not skips_git:
                return "rg --hidden 이 %s 에서 .git 까지 훑습니다(-g '!.git' 로 빼세요)" % hit[0]
            if unrestricted and not narrowed:
                return broad_reason("rg 무시 해제(--no-ignore/-u/--hidden/-a)", hit[0], "-g/-t")
            if hit[1] == "heavy" and not narrowed:
                return ("rg 가 %s 를 직접 지정해서 .gitignore 와 상관없이 읽습니다; -g '*.gd' 처럼 "
                        "확장자로 좁히세요" % hit[0])
    return None


def rg_files_scope(ctx, args):
    flags, vals, pos = parse_opts(args, RG_SHORT_ARG, RG_LONG)
    if "--files" not in flags or rg_filters_narrow(vals):
        return None
    for op in pos or ["."]:
        scope, unresolved = marker_info(ctx, op)
        if scope:
            return scope
        for base in target_bases(op):
            hit = classify(ctx, base)
            if hit:
                return "rg --files 가 %s 전체 목록을 만들어 검색 명령에 넘깁니다" % hit[0]
    return None


def fd_scope(ctx, args):
    flags, vals, pos = parse_opts(args, FD_SHORT_ARG, FD_LONG)
    exts = [v for n, v in vals if n in ("-e", "--extension")]
    if exts and all(e.lower().lstrip(".") not in HEAVY_EXTS and not WILDCARD.search(e) for e in exts):
        return None
    if ("-g" in flags or "--glob" in flags) and pos and name_pattern_narrows(pos[0]):
        return None
    for op in pos[1:] or ["."]:
        for base in target_bases(op):
            hit = classify(ctx, base)
            if hit:
                return "fd 가 %s 전체 목록을 만들어 검색 명령에 넘깁니다" % hit[0]
    return None


def parse_pathspec(spec, literal):
    """Return (exclude, top, glob, pattern) for one git pathspec."""
    exclude, top, glob, pattern = False, False, not literal, spec
    if spec.startswith(":("):
        end = spec.find(")")
        if end > 0:
            for magic in (m.strip().lower() for m in spec[2:end].split(",")):
                if magic == "exclude":
                    exclude = True
                elif magic == "top":
                    top = True
                elif magic == "literal":
                    glob = False
                elif magic == "glob":
                    glob = True
            pattern = spec[end + 1:]
    elif spec.startswith(":") and len(spec) > 1:
        j = 1
        while j < len(spec) and spec[j] in "!^/":
            exclude = exclude or spec[j] in "!^"
            top = top or spec[j] == "/"
            j += 1
        if j < len(spec) and spec[j] == ":":
            j += 1
        pattern = spec[j:]
    elif spec == ":":
        top, pattern = True, ""
    return exclude, top, glob, pattern


def pathspec_scope(ctx, specs, literal, object_store=False):
    """Label of the first broad target in a pathspec union, else None."""
    positives = [ps for ps in (parse_pathspec(s, literal) for s in specs) if not ps[0]]
    if not positives:
        positives = [(False, False, False, "")]
    root = project_root(resolve(ctx.cwd, "."))
    for _, top, glob, pattern in positives:
        scope, unresolved = marker_info(ctx, pattern)
        if scope:
            return scope
        if unresolved:
            return "정적으로 알 수 없는 경로 %r" % clean(pattern)
        base_ctx = ctx.at(root) if (top and root) else ctx
        if glob and WILDCARD.search(pattern):
            if name_pattern_narrows(pattern):
                continue
            bases = target_bases(pattern)
        else:
            bases = [pattern or "."]
        for base in bases:
            hit = classify(base_ctx, base)
            if hit and object_store and hit[1] != "root" and (hit[0] == "godot" or hit[0].startswith("godot/")):
                continue
            if hit:
                return hit[0]
    return None


def check_git(ctx, args, literal):
    """Return (reason, producer_scope) for git grep / ls-files / ls-tree."""
    cwd, i, n = ctx.cwd, 0, len(args)
    while i < n:
        a = args[i]
        if a == "-C" and i + 1 < n:
            cwd = resolve(cwd, args[i + 1])
            i += 2
        elif a in ("-c", "--git-dir", "--work-tree", "--namespace", "--super-prefix") and i + 1 < n:
            i += 2
        elif a in ("--literal-pathspecs", "--noglob-pathspecs"):
            literal = True
            i += 1
        elif a.startswith("-"):
            i += 1
        else:
            break
    if i >= n:
        return None, None
    sub, rest, sctx = args[i], args[i + 1:], ctx.at(cwd)
    if sub == "grep":
        before, specs = rest, None
        if "--" in rest:
            k = rest.index("--")
            _, head_vals, head_pos = parse_opts(rest[:k], GITGREP_SHORT_ARG, GITGREP_LONG, abbrev=True)
            if not head_pos and not any(n in ("-e", "-f") for n, _ in head_vals) and k + 1 < len(rest):
                # `--` only ended the options before the pattern; a later `--` starts the pathspecs.
                tail = rest[k + 2:]
                before = rest[:k] + ["-e", rest[k + 1]]
                if "--" in tail:
                    k2 = tail.index("--")
                    before, specs = before + tail[:k2], tail[k2 + 1:]
                else:
                    before = before + tail
            else:
                before, specs = rest[:k], rest[k + 1:]
        gflags, vals, pos = parse_opts(before, GITGREP_SHORT_ARG, GITGREP_LONG, abbrev=True)
        has_pat = any(n in ("-e", "-f") for n, _ in vals)
        cands = pos if has_pat else pos[1:]
        if specs is None:
            specs = [c for c in cands if WILDCARD.search(c) or c.startswith(":") or "\x00" in c
                     or os.path.exists(resolve(cwd, c))]
            revs = [c for c in cands if c not in specs]
        else:
            revs = cands
        # A revision or --cached reads blobs from the object store, where godot/'s big files are
        # small LFS pointers; docs/ and other folders keep real image blobs.
        object_store = "--cached" in gflags or bool(revs)
        scope = pathspec_scope(sctx, specs, literal, object_store)
        if scope:
            return ("git grep 범위에 %s 가 통째로 들어갑니다(경로 조건은 합집합이라 넓은 경로가 하나라도 "
                    "있으면 전체를 읽습니다)" % scope), None
        return None, None
    if sub == "ls-files":
        _, _, pos = parse_opts(rest, LSFILES_SHORT_ARG, LSFILES_LONG, abbrev=True)
        scope = pathspec_scope(sctx, pos, literal)
        return None, ("git ls-files 가 %s 전체 목록을 만들어 검색 명령에 넘깁니다" % scope) if scope else None
    if sub == "ls-tree":
        flags, _, pos = parse_opts(rest, set(), LSTREE_LONG, abbrev=True)
        if "-r" not in flags and "-t" not in flags:
            return None, None
        scope = pathspec_scope(sctx, pos[1:], literal)
        return None, ("git ls-tree 가 %s 전체 목록을 만들어 검색 명령에 넘깁니다" % scope) if scope else None
    return None, None


def parse_find_expr(tokens):
    """Parse a find expression into ('or'|'and'|'not'|'prim', ...) nodes."""
    pos = [0]

    def peek_tok():
        return tokens[pos[0]] if pos[0] < len(tokens) else None

    def take():
        tok = tokens[pos[0]]
        pos[0] += 1
        return tok

    def parse_or():
        items = [parse_and()]
        while peek_tok() in ("-o", "-or", ","):
            take()
            items.append(parse_and())
        return ("or", items) if len(items) > 1 else items[0]

    def parse_and():
        items = []
        while True:
            tok = peek_tok()
            if tok is None or tok in ("-o", "-or", ",", ")", "\\)"):
                break
            if tok in ("-a", "-and"):
                take()
                continue
            items.append(parse_unary())
        return ("and", items) if len(items) != 1 else items[0]

    def parse_unary():
        tok = take()
        if tok in ("!", "\\!", "-not"):
            return ("not", parse_unary() if peek_tok() is not None else ("prim", "-true", []))
        if tok in ("(", "\\("):
            inner = parse_or()
            if peek_tok() in (")", "\\)"):
                take()
            return inner
        if tok in FIND_EXEC:
            cmd = []
            while peek_tok() is not None and peek_tok() not in (";", "\\;", "+"):
                cmd.append(take())
            if peek_tok() is not None:
                take()
            return ("prim", tok, cmd)
        if tok == "-fprintf":
            return ("prim", tok, [take(), take()] if pos[0] + 1 < len(tokens) else [])
        if tok in FIND_TESTS_1 and peek_tok() is not None:
            return ("prim", tok, [take()])
        return ("prim", tok, [])

    tree = parse_or()
    while pos[0] < len(tokens):
        take()
    return tree


def find_branches(node, limit=64):
    """DNF: list of branches, each a list of (primitive, positive)."""
    kind = node[0]
    if kind == "prim":
        return [[(node, True)]]
    if kind == "not":
        inner = node[1]
        return [[(inner, False)]] if inner[0] == "prim" else [[(("prim", "-opaque", []), False)]]
    if kind == "or":
        out = []
        for child in node[1]:
            out.extend(find_branches(child, limit))
        return out[:limit]
    branches = [[]]
    for child in node[1]:
        branches = [b + c for b in branches for c in find_branches(child, limit)][:limit]
    return branches


def exec_runs_search(cmd):
    if not cmd:
        return False
    un = unwrap(cmd, Ctx(".", "bash", {}, set(), {}, {}))
    if not un:
        return False
    word = un["word"]
    if word in SEARCH_WORDS:
        return True
    return word in POSIX_SHELLS and re.search(r"\b(e|f)?grep\b|\brg\b", " ".join(un["args"])) is not None


def check_find(ctx, args):
    """Return (reason when find itself drives a search, producer scope)."""
    i, n = 0, len(args)
    while i < n and args[i] in ("-H", "-L", "-P"):
        i += 1
    if i < n and args[i] == "-D":
        i += 2
    if i < n and re.match(r"^-O\d?$", args[i]):
        i += 1
    starts = []
    while i < n and not args[i].startswith("-") and args[i] not in ("(", ")", "!", "\\(", "\\)", "\\!", ","):
        starts.append(args[i])
        i += 1
    tree = parse_find_expr(args[i:]) if i < n else ("and", [])
    branches = find_branches(tree)
    prims = [p for b in branches for p, _ in b]
    shallow = any(p[1] == "-maxdepth" and p[2] and p[2][0].isdigit() and int(p[2][0]) <= 1 for p in prims)
    has_action = any(p[1] in FIND_EXEC or p[1] in FIND_OUTPUT or p[1] == "-delete" for p in prims)

    def branch_narrowed(branch):
        for prim, positive in branch:
            if not positive:
                continue
            name, pargs = prim[1], prim[2]
            if name in ("-name", "-iname") and pargs and name_pattern_narrows(pargs[0]):
                return True
            if name in ("-path", "-ipath", "-wholename", "-iwholename") and pargs and \
                    path_pattern_narrows(ctx, pargs[0]):
                return True
            if name in ("-regex", "-iregex") and pargs and regex_narrows(pargs[0]):
                return True
        return False

    def relevant(predicate):
        out = []
        for b in branches:
            names = [p[1] for p, _ in b]
            if "-prune" in names and not any(predicate(p) for p, _ in b):
                continue
            if any(predicate(p) for p, _ in b):
                out.append(b)
        return out

    def scope_for(rel_branches, tool):
        if shallow or (rel_branches and all(branch_narrowed(b) for b in rel_branches)):
            narrowed = True
        else:
            narrowed = False
        for start in starts or ["."]:
            scope, unresolved = marker_info(ctx, start)
            if scope:
                return scope
            if unresolved:
                return unresolved_reason(tool, start)
            for base in expanded_bases(ctx, start):
                hit = classify(ctx, base)
                if not hit:
                    continue
                if hit[1] == "root" and not shallow:
                    return root_walk_reason(tool, hit[0])
                if not narrowed:
                    return broad_reason(tool, hit[0], "-name")
        return None

    search_branches = relevant(lambda p: p[1] in FIND_EXEC and exec_runs_search(p[2]))
    reason = scope_for(search_branches, "find -exec 검색") if search_branches else None
    if has_action:
        out_branches = relevant(lambda p: p[1] in FIND_OUTPUT)
    else:
        out_branches = [b for b in branches if "-prune" not in [p[1] for p, _ in b]]
    out_scope = scope_for(out_branches, "find 목록") if (out_branches or not has_action) else None
    return reason, out_scope


def canon_ps_param(token, params, aliases):
    name, colon, val = token.partition(":")
    low = name.lower()
    if low in aliases:
        low = aliases[low]
    elif low not in params:
        cands = [p for p in params if p.startswith(low)]
        if len(cands) == 1:
            low = cands[0]
    return low, (val if colon else None)


def merge_ps_commas(args):
    """`-Path a, b` / `a ,b` arrive as several tokens; PowerShell binds them as one array."""
    out = []
    for a in args:
        if out and (out[-1].endswith(",") or a.startswith(",")):
            out[-1] = out[-1] + a
        else:
            out.append(a)
    return out


def split_ps_list(value):
    return [x.strip().strip("'\"") for x in value.split(",") if x.strip()]


def gci_parse(args):
    paths, filters, includes, pos = [], [], [], []
    recurse, names_only = False, False
    args = merge_ps_commas(args)
    i = 0
    while i < len(args):
        a = args[i]
        if a.startswith("-") and len(a) > 1 and not re.match(r"^-\d", a):
            name, attached = canon_ps_param(a, GCI_PARAMS, GCI_ALIASES)
            if name in GCI_VALUE:
                if attached is not None:
                    val = attached
                    i += 1
                else:
                    val = args[i + 1] if i + 1 < len(args) else ""
                    i += 2
                if name in ("-path", "-literalpath"):
                    paths.extend(split_ps_list(val))
                elif name == "-filter":
                    filters.append(val)
                elif name == "-include":
                    includes.extend(split_ps_list(val))
                elif name == "-depth":
                    recurse = not val.strip().isdigit() or int(val.strip()) > 0
                continue
            if name == "-recurse":
                recurse = attached is None or attached.strip().lower() not in ("$false", "0", "false")
            elif name == "-name":
                names_only = attached is None or attached.strip().lower() not in ("$false", "0", "false")
            i += 1
            continue
        pos.append(a)
        i += 1
    if pos:
        if not paths:
            paths = split_ps_list(pos[0])
        if len(pos) > 1 and not filters:
            filters.append(pos[1])
    return paths, filters, includes, recurse, names_only


def ps_values(rhs):
    return [a or b or c for a, b, c in re.findall(r"'([^']*)'|\"([^\"]*)\"|([^\s'\",]+)", rhs)]


def ps_ext_value_narrows(op, value):
    v = value.strip()
    if op.endswith("match"):
        if regex_narrows(v):
            return True
        v = re.sub(r"^\^|\$$", "", v).lstrip("\\")
    elif op.endswith("like"):
        v = v.lstrip("*")
    v = v.lstrip(".")
    return bool(re.match(r"^[A-Za-z0-9_+-]+$", v)) and v.lower() not in HEAVY_EXTS


def ps_name_value_narrows(op, value):
    if op.endswith("match"):
        return regex_narrows(value)
    return name_pattern_narrows(value)


def ps_condition_narrows(text):
    """Does a Where-Object condition keep only concrete non-binary file types?

    Every comparison on Extension/Name counts with its whole value list (`-in '.gd','.png'` does
    not narrow). Under -and one positive narrowing test is enough; under -or/-xor every
    alternative must be one, and negations are not allowed.
    """
    comps = list(PS_COMP_RE.finditer(text))
    if not comps:
        return False
    low = text.lower()
    has_or = re.search(r"-x?or\b", low) is not None
    negated_any = re.search(r"-not\b", low) is not None or re.search(r"(?<![!=<>])!(?!=)", text) is not None
    results = []
    for c in comps:
        op = c.group("op").lower()
        if op[0] in "ci" and op[1:] in ("eq", "ne", "in", "notin", "like", "notlike", "match", "notmatch"):
            op = op[1:]
        before = text[:c.start()].rstrip().rstrip("(").rstrip().lower()
        negated = op.startswith("n") or before.endswith("-not") or before.endswith("!")
        values = ps_values(c.group("rhs"))
        if c.group("prop").lower() == "extension":
            ok = bool(values) and all(ps_ext_value_narrows(op, v) for v in values)
        else:
            ok = bool(values) and all(ps_name_value_narrows(op, v) for v in values)
        results.append(ok and not negated)
    if has_or:
        return (not negated_any and all(results) and
                len(PS_ANY_COMP_RE.findall(text)) == len(comps))
    return any(results)


def sls_include_narrows(sargs):
    lowered = [a.lower() for a in sargs]
    for k, a in enumerate(lowered):
        if a.startswith("-inc") and k + 1 < len(sargs):
            values = split_ps_list(merge_ps_commas(sargs[k + 1:])[0])
            if values and all(name_pattern_narrows(v) for v in values):
                return True
    return False


def sls_reads_by_path(lowered):
    return any(a.startswith("-pa") or a.startswith("-li") or a == "-lp" for a in lowered)


def name_conversion(text, word, lowered):
    low = text.strip().lower()
    props = "|".join(NAME_PROPS)
    if re.match(r"^\.(%s)\b" % props, low) or re.match(r"^\$(_|psitem)\.(%s)\s*$" % props, low):
        return True
    if word == "select-object" and any(a.startswith("-exp") for a in lowered) and any(a in NAME_PROPS for a in lowered):
        return True
    return word in FOREACH_WORDS and any(a in NAME_PROPS for a in lowered)


def gci_pipeline(segs, sids, idx, ctx, names_start):
    """Follow Get-ChildItem's output through its own pipeline, in order.

    Returns (reads_content, narrowed_by_a_later_filter, ends_as_names). FileInfo objects become
    plain names after `.FullName`, `Select-Object -ExpandProperty Name`, `% FullName`, ...;
    Select-String on names only searches the names, but Get-Content, [IO.File]::ReadAll* or
    Select-String -Path read the files again.
    """
    state = "names" if names_start else "files"
    reads, narrowed = False, False
    order = [j for j in range(idx + 1, len(segs)) if sids[j] == sids[idx]]

    def reader(text, word, lowered):
        if PS_READERS_TEXT.search(text.lower()) or word in ("get-content", "gc", "cat", "type"):
            return True
        return word in ("select-string", "sls") and (state == "files" or sls_reads_by_path(lowered))

    k = 0
    while k < len(order):
        text = segs[order[k]][0]
        k += 1
        if not text.strip():
            continue
        word, sargs = peek(text, ctx)
        lowered = [a.lower() for a in sargs]
        if reader(text, word, lowered):
            reads = True
            if word in ("select-string", "sls") and sls_include_narrows(sargs):
                narrowed = True
            continue
        if name_conversion(text, word, lowered):
            state = "names"
            continue
        if word in ("where-object", "?", "where"):
            condition, depth = [" ".join(sargs)], 0
            while k < len(order) and segs[order[k]][1] in ("{", "}", "(", ")") and (depth > 0 or segs[order[k]][1] == "{"):
                sep = segs[order[k]][1]
                depth += 1 if sep == "{" else (-1 if sep == "}" else 0)
                if depth <= 0 and sep == "}":
                    break
                inner = segs[order[k]][0]
                iword, iargs = peek(inner, ctx)
                if reader(inner, iword, [a.lower() for a in iargs]):
                    reads = True
                condition.append(inner)
                k += 1
            if ps_condition_narrows(" ".join(condition)):
                narrowed = True
    return reads, narrowed, state == "names"


def later_statement_use(segs, sids, idx, ctx):
    """How later statements read `$v` assigned from this Get-ChildItem: 'content', 'strings' or None."""
    sid = sids[idx]
    first = next((text for j, (text, _) in enumerate(segs) if sids[j] == sid and text.strip()), "")
    m = re.match(r"^\s*\$([A-Za-z_]\w*)\s*=", first)
    if not m:
        return None
    var = re.compile(r"\$%s\b" % re.escape(m.group(1)), re.I)
    using = {sids[j] for j, (text, _) in enumerate(segs) if sids[j] > sid and var.search(text)}
    use = None
    for j, (text, _) in enumerate(segs):
        if sids[j] not in using:
            continue
        word, sargs = peek(text, ctx)
        lowered = [a.lower() for a in sargs]
        if PS_READERS_TEXT.search(text.lower()) or word in ("get-content", "gc", "cat", "type") or \
                (word in ("select-string", "sls") and sls_reads_by_path(lowered)):
            return "content"
        if word in ("select-string", "sls"):
            use = "strings"
    return use


def check_gci(ctx, args, segs, sids, idx):
    paths, filters, includes, recurse, names_only = gci_parse(args)
    if not recurse:
        return None
    reads, later_narrowed, ends_as_names = gci_pipeline(segs, sids, idx, ctx, names_only)
    if not reads:
        use = later_statement_use(segs, sids, idx, ctx)
        reads = use == "content" or (use == "strings" and not ends_as_names)
    if not reads:
        return None   # a listing or a search over names only: no file contents are read
    leaf_narrow = paths and all(WILDCARD.search(p.replace("\\", "/").rsplit("/", 1)[-1]) and
                                name_pattern_narrows(p) for p in paths)
    narrowed = later_narrowed or leaf_narrow or (filters and all(name_pattern_narrows(f) for f in filters)) or \
        (includes and all(name_pattern_narrows(x) for x in includes))
    # The root check comes first: a narrowing filter does not stop the walk through .git/.godot.
    for p in paths or ["."]:
        scope, unresolved = marker_info(ctx, p)
        if scope:
            return scope
        if unresolved:
            return unresolved_reason("Get-ChildItem -Recurse", p)
        for base in target_bases(p):
            hit = classify(ctx, base)
            if not hit:
                continue
            if hit[1] == "root":
                return root_walk_reason("Get-ChildItem -Recurse", hit[0])
            if not narrowed:
                return broad_reason("Get-ChildItem -Recurse 후 내용 읽기", hit[0], "-Filter/-Include")
    return None


def check_sls(ctx, args):
    """Select-String -Path fed from a broad file list ($_ from a producer, $(...) operand)."""
    for a in args:
        scope, _ = marker_info(ctx, a)
        if scope:
            return scope
    return None


def check_findstr(ctx, args):
    recursive, search_given, dirs, files = False, False, None, []
    for a in args:
        m = FINDSTR_OPT.match(a)
        if m:
            letters, val = m.group(1).lower(), m.group(2)
            if val is not None:
                if letters in ("c", "g"):
                    search_given = True
                elif letters == "d":
                    dirs = [d for d in val.split(";") if d]
                elif letters == "f":
                    return None
                continue
            if set(letters) <= set("belrsixvnmop"):
                if "s" in letters:
                    recursive = True
                continue
            if letters in ("offline", "off"):
                continue
        if not search_given:
            search_given = True
            continue
        files.append(a)
    if not recursive:
        return None
    for f in files:
        f2 = f.replace("\\", "/")
        name = f2.rsplit("/", 1)[-1]
        dpart = f2.rsplit("/", 1)[0] if "/" in f2 else "."
        for d in dirs or ["."]:
            hit = classify(ctx, resolve(resolve(ctx.cwd, d), dpart))
            if not hit:
                continue
            if hit[1] == "root":
                return root_walk_reason("findstr /s", hit[0])
            if not name_pattern_narrows(name):
                return broad_reason("findstr /s", hit[0], "파일 마스크")
    return None


def pipe_filter_scope(word, args, prev):
    """Scope that flows through a pipeline stage that only filters names."""
    if prev is None:
        return None
    if word in PASS_THROUGH:
        return prev
    if word in GREP_WORDS or word in ("rg", "findstr"):
        lowered = [a.lower() for a in args]
        if any(a in ("-v", "--invert-match", "/v", "//v") or (a.startswith("-") and not a.startswith("--")
                                                                 and "v" in a[1:]) for a in lowered):
            return prev
        pats = [a for a in args if not a.startswith(("-", "/"))]
        if pats and pats[0] in ("", ".", ".*", "^", "$"):
            return prev
        return None
    return None


# --- driver ----------------------------------------------------------------------

def known_project_roots(cwd):
    roots = set()
    for cand in (os.environ.get("CLAUDE_PROJECT_DIR"), cwd):
        if cand:
            root = project_root(resolve(norm_path(cand), "."))
            if root:
                roots.add(root)
    return roots


def analyze(command, cwd, shell, depth=0, parent=None):
    res = Analysis()
    if depth > MAX_DEPTH:
        return res
    cwd = resolve(norm_path(cwd or os.getcwd()), ".")
    if parent is None:
        ctx = Ctx(cwd, shell, {}, known_project_roots(cwd), {}, {})
    else:
        ctx = Ctx(cwd, shell, dict(parent.vars), parent.known_roots, parent.scopes, parent.cache)
        ctx.loop_scope = parent.loop_scope
    # Variables and the loop scope are part of the key: `p=godot/scripts; $(grep -r x "$p")` must
    # not answer for a later `p=godot; $(grep -r x "$p")`.
    key = (command, cwd, shell, frozenset(ctx.vars.items()), ctx.loop_scope)
    if key in ctx.cache:
        return ctx.cache[key]
    ctx.cache[key] = res
    text, bodies = strip_heredocs(command, shell)
    segs = split_segments(text, shell)
    if depth == 0 and hatch_requested(segs, shell):
        return res
    sids = statement_ids(segs)
    infos = [None] * len(segs)
    for idx, (seg, sep) in enumerate(segs):
        if shell == "bash":
            if sep == "(":
                ctx.cwd_stack.append(ctx.cwd)
            elif sep == ")" and ctx.cwd_stack:
                ctx.cwd = ctx.cwd_stack.pop()
        piped = sep == "|"
        prev = infos[idx - 1] if (piped and idx > 0) else None
        info = {"scope": None, "operands": None}
        infos[idx] = info
        for inner in substitutions(seg, shell):
            sub = analyze(inner, ctx.cwd, shell, depth + 1, ctx)
            if sub.reason:
                res.reason = sub.reason
                return res
        toks = strip_redirections(tokenize(seg, shell))
        if not toks:
            if prev:
                info.update(prev)
            continue
        raw = [t[0] for t in toks]
        # Loop headers bind their variables; while-read loops inherit a piped file list.
        if shell == "bash" and raw[0] in ("for", "select") and len(raw) >= 3 and raw[2] == "in":
            items = [expand_value(t[0], ctx, depth, t[2]) for t in toks[3:]]
            ctx.vars[raw[1]] = items[0] if len(items) == 1 else "{%s}" % ",".join(items)
            continue
        if shell == "bash" and raw[0] == "while" and len(raw) > 1 and raw[1] == "read" and prev:
            ctx.loop_scope = prev["scope"]
            continue
        if shell == "bash" and raw[0] == "done":
            ctx.loop_scope = None
        if shell == "powershell" and len(raw) >= 3 and raw[0].startswith("$") and raw[1].lower() == "in":
            items = split_ps_list(" ".join(merge_ps_commas(raw[2:])))
            first = command_base(raw[2]) if raw[2:] else ""
            if items and not (first in GCI_WORDS or ("-" in first and not toks[2][1])):
                ctx.vars[ctx.key(raw[0][1:])] = ",".join(expand_value(x, ctx, depth) for x in items)
                continue
            toks = toks[2:]
            raw = raw[2:]
        if shell == "powershell" and len(toks) == 1 and (toks[0][1] or "," in raw[0]) and \
                idx + 1 < len(segs) and segs[idx + 1][1] == "|":
            items = split_ps_list(raw[0])
            info["operands"] = items
            info["items"] = items
            continue
        toks = assignment_prefix(toks, ctx, depth)
        if not toks:
            continue
        values = [expand_value(t[0], ctx, depth, t[2]) for t in toks]
        un = unwrap(values, ctx)
        if un is None:
            continue
        word, args, sctx = un["word"], un["args"], ctx.at(un["cwd"])
        from_stdin = un["from_stdin"]
        if word in FOREACH_WORDS and prev and shell == "powershell":
            if prev.get("items"):
                ctx.vars["_"] = ",".join(prev["items"])
            elif prev["scope"]:
                ctx.vars["_"] = ctx.mark(prev["scope"])
            continue
        nested = un["nested"] or nested_command(word, args)
        if nested:
            if from_stdin and prev and prev["scope"] and re.search(
                    r"\b(e|f)?grep\b|\brg\b|findstr|select-string", nested[0], re.I):
                res.reason = prev["scope"]
                return res
            sub = analyze(nested[0], sctx.cwd, nested[1], depth + 1, ctx)
            if sub.reason:
                res.reason = sub.reason
                return res
            continue
        if word in CD_WORDS:
            target = cd_target(args, shell)
            if target == "-":
                ctx.cwd, ctx.oldpwd = ctx.oldpwd, ctx.cwd
            elif target is not None and "\x00" not in target:
                ctx.oldpwd, ctx.cwd = ctx.cwd, resolve(ctx.cwd, target)
            continue
        extra = tuple(prev["operands"] or ()) if (from_stdin and prev) else ()
        reason = None
        if word in GREP_WORDS:
            reason = check_grep(sctx, args, from_stdin, extra)
            info["scope"] = pipe_filter_scope(word, args, prev["scope"] if prev else None)
        elif word == "rg":
            reason = check_rg(sctx, args, from_stdin, piped and not from_stdin, extra)
            info["scope"] = rg_files_scope(sctx, args) or pipe_filter_scope(word, args, prev["scope"] if prev else None)
        elif word == "git":
            reason, info["scope"] = check_git(sctx, args, un["literal"])
        elif word == "find":
            reason, info["scope"] = check_find(sctx, args)
        elif word in ("fd", "fdfind"):
            info["scope"] = fd_scope(sctx, args)
        elif word in GCI_WORDS and shell == "powershell":
            reason = check_gci(sctx, args, segs, sids, idx)
        elif word in ("select-string", "sls"):
            reason = check_sls(sctx, args)
        elif word == "findstr":
            reason = check_findstr(sctx, args)
            info["scope"] = pipe_filter_scope(word, args, prev["scope"] if prev else None)
        elif word in ("echo", "printf", "ls") and shell == "bash":
            ops = [a for a in args if not a.startswith("-")]
            if word == "printf" and ops:
                ops = ops[1:]
            info["operands"] = ops or (["."] if word == "ls" else [])
        elif word in PASS_THROUGH and prev:
            info["scope"] = prev["scope"]
            info["operands"] = prev["operands"]
        if not reason and from_stdin and prev and prev["scope"] and word in SEARCH_WORDS:
            reason = prev["scope"]
        if reason:
            res.reason = reason
            return res
    last = infos[-1] if infos else None
    res.out_scope = last["scope"] if last else None
    for owner, quoted, body in bodies:
        if owner is not None:
            word, oargs = None, []
            for seg_text, _ in split_segments(owner, "bash"):
                if "<<" in seg_text:
                    word, oargs = peek(seg_text, ctx)
                    break
            oargs = [a for a in oargs if not a.startswith("<<")]
            if word in POSIX_SHELLS and nested_command(word, oargs) is None and \
                    not [a for a in oargs if not a.startswith("-")]:
                sub = analyze(body, ctx.cwd, "bash", depth + 1, ctx)
                if sub.reason:
                    res.reason = sub.reason
                    return res
        if not quoted:
            for inner in substitutions(body, shell):
                sub = analyze(inner, ctx.cwd, shell, depth + 1, ctx)
                if sub.reason:
                    res.reason = sub.reason
                    return res
    return res


def evaluate(command, cwd, shell="bash"):
    """Return a deny reason for the command, or None to allow it."""
    return analyze(command, cwd, shell).reason


def deny_message(reason):
    return (
        "전체 트리 텍스트 검색 차단: " + reason + ". "
        "저장소가 있는 D:는 사용자 게임·다른 세션과 같이 쓰는 USB 디스크라, 이런 검색 1건이 10~135GB를 "
        "읽어 디스크를 포화시킵니다(2026-09-23 실측: 검색 중 D: 유휴 1.7%·큐 12.5, 끝난 뒤 큐 1.8). "
        "좁은 하위 경로(godot/scripts, godot/scenes, godot/tests, godot/tools, tools, docs/<폴더>)를 주거나 "
        "구체적인 확장자로 좁히세요: `grep -rnI <pat> godot --include='*.gd'`, `rg -n <pat> godot/scripts`, "
        "`find godot -name '*.gd' -exec grep -l <pat> {} +`, "
        "`Get-ChildItem godot -Recurse -Filter *.gd | Select-String <pat>`. 저장소 루트 전체는 .git·.godot 를 "
        "훑지 않는 `git grep -nI <pat> -- '*.gd' '*.md'` 나 `rg -g '*.gd' <pat>` 로 보세요(grep -r·find·"
        "Get-ChildItem·findstr 로 루트를 훑는 것은 확장자를 좁혀도 막습니다). '*', '*.*', '*.png' 같은 패턴은 "
        "좁힌 것으로 치지 않습니다. 오래 걸릴 검색은 `timeout 120` 으로 감싸세요. 사용자가 전체 검색을 "
        "명시적으로 요청한 경우에만 명령 앞에 ALLOW_WHOLE_TREE_SEARCH=1 을 붙이세요."
    )


def main():
    strict = os.environ.get(STRICT_ENV) == "1"
    try:
        # Claude Code sends UTF-8; the console code page (cp949) must not decide.
        data = json.loads(sys.stdin.buffer.read().decode("utf-8", "replace") or "{}")
        command = (data.get("tool_input") or {}).get("command") or ""
        shell = "powershell" if data.get("tool_name") == "PowerShell" else "bash"
        reason = evaluate(command, data.get("cwd") or "", shell)
    except Exception:
        if strict:
            raise
        return 0
    if reason:
        # ASCII-escaped JSON: the hook's stdout code page (cp949) must not mangle Korean.
        sys.stdout.write(json.dumps({
            "hookSpecificOutput": {
                "hookEventName": "PreToolUse",
                "permissionDecision": "deny",
                "permissionDecisionReason": deny_message(reason),
            }
        }, ensure_ascii=True))
    return 0


if __name__ == "__main__":
    sys.exit(main())
