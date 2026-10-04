"""PreToolUse guard: refuse whole-tree text searches on this repository.

The repo lives on a shared USB exFAT disk (D:). One recursive search over the
repo root, godot/ or docs/ reads 10-135 GB (every PNG, .godot/imported, .git
objects) and saturates the disk that the user's game and every other session
read from. Measured 2026-09-23: while such searches ran, D: was 1.7% idle with
queue 12.5; after they ended, queue 1.8.

A command is denied when a shell segment reads a broad target (repo root,
godot/, docs/, a heavy asset/cache dir, or a folder that contains the repo)
without a filter that actually narrows the file set:
- grep -r/-R: the repo root always; other broad targets unless every
  --include narrows.
- rg with --no-ignore/-u/--hidden/-a/--binary, unless -g/--iglob or -t narrows.
- git grep: pathspecs are a union, so any broad positive pathspec without a
  narrowing glob blocks; no pathspec means the current directory.
- find ... -exec grep|rg, and find / git ls-files / rg --files piped into
  xargs grep|rg, unless the file list is narrowed.
- Get-ChildItem -Recurse piped to Select-String, and findstr /s.
Wrappers (timeout, nice, env, stdbuf, xargs, ...), nested shells (bash -c,
powershell -Command/-EncodedCommand, cmd /c, Invoke-Expression), cd chains,
simple variables, redirections and heredoc/here-string bodies are handled.

A file-name pattern narrows only when every brace alternative ends in a
literal, non-binary extension (*.gd, *_smoke.gd, *.{gd,tscn}) or is a literal
name. '*', '*.*', '*.png' and 'test_*' do not narrow.

Escape hatch: ALLOW_WHOLE_TREE_SEARCH=1 anywhere in the command.
Internal errors allow the call (fail open) unless WHOLE_TREE_HOOK_STRICT=1,
which the regression test sets so parser crashes surface.
The settings.json prefilter must stay a superset of every word checked here;
tools/test_block_whole_tree_search_hook.py runs the real settings command.
"""

import base64
import json
import os
import re
import sys

ESCAPE_HATCH = "ALLOW_WHOLE_TREE_SEARCH=1"
STRICT_ENV = "WHOLE_TREE_HOOK_STRICT"
MAX_DEPTH = 4

HEAVY_EXACT = {"", "godot", "docs"}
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
HEAVY_EXTS = frozenset((
    "png", "webp", "jpg", "jpeg", "gif", "bmp", "tga", "tif", "tiff", "exr", "hdr", "psd", "kra",
    "ora", "ico", "ctex", "ctexarray", "stex", "res", "scn", "mesh", "wav", "ogg", "mp3", "flac",
    "m4a", "mp4", "webm", "mov", "avi", "mkv", "zip", "7z", "rar", "gz", "tgz", "xz", "bz2", "tar",
    "pck", "exe", "dll", "so", "pdb", "lib", "obj", "bin", "dat", "npz", "npy", "pt", "pth", "ckpt",
    "safetensors", "onnx", "ttf", "otf", "woff", "woff2", "pdf", "hwp", "hwpx", "docx", "xlsx",
    "pptx", "sqlite", "db", "pack", "idx", "log", "blend", "fbx", "glb",
))

WILDCARD = re.compile(r"[*?\[]")
EXT_RE = re.compile(r"^(?P<stem>.*)\.(?P<ext>[A-Za-z0-9_+-]+)$")
ASSIGN_RE = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*=")
PS_ASSIGN_RE = re.compile(r"^\$(?:env:)?([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*)$", re.I | re.S)
REDIR_ONLY_RE = re.compile(r"^(?:\d+|&|\*)?(?:>>?|<)(?:&\d*-?)?$")
REDIR_ATTACHED_RE = re.compile(r"^(?:\d+|&|\*)?(?:>>?|<)\S")
HEREDOC_RE = re.compile(r"(?<!<)<<(?!<)-?\s*(['\"]?)([A-Za-z_][A-Za-z0-9_]*)\1")
VAR_RE = re.compile(r"\$\{([A-Za-z_][A-Za-z0-9_]*)\}|\$(?:env:)?([A-Za-z_][A-Za-z0-9_]*)", re.I)
CMD_VAR_RE = re.compile(r"%([A-Za-z_][A-Za-z0-9_]*)%")
FINDSTR_OPT = re.compile(r"^/{1,2}([A-Za-z]+)(?::(.*))?$")

GREP_WORDS = {"grep", "egrep", "fgrep"}
POSIX_SHELLS = {"bash", "sh", "zsh", "dash", "ksh"}
PWSH_WORDS = {"powershell", "pwsh"}
CD_WORDS = {"cd", "pushd", "chdir", "set-location", "sl", "push-location"}
GCI_WORDS = {"get-childitem", "gci", "ls", "dir"}
SLS_WORDS = {"select-string", "sls"}
IEX_WORDS = {"invoke-expression", "iex"}
SIMPLE_WRAPPERS = {"nohup", "time", "command", "builtin", "exec", "sudo", "doas", "unbuffer",
                   "winpty", "chronic"}

BREAKS = {"bash": set("|;&\n()`"), "powershell": set("|;\n(){}"), "cmd": set("|&\n()")}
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
GCI_PARAMS = ("-path", "-literalpath", "-filter", "-include", "-exclude", "-recurse", "-depth",
              "-force", "-name", "-attributes", "-directory", "-file", "-hidden", "-readonly",
              "-system", "-followsymlink")
GCI_VALUE = {"-path", "-literalpath", "-filter", "-include", "-exclude", "-depth", "-attributes"}
PS_VALUE_OPTS = {"-executionpolicy", "-ex", "-ep", "-windowstyle", "-w", "-configurationname",
                 "-inputformat", "-if", "-outputformat", "-of", "-version", "-v", "-psconsolefile",
                 "-settingsfile", "-custompipename"}
PS_CWD_OPTS = {"-workingdirectory", "-wd"}
FIND_NAME_PREDS = {"-name", "-iname"}
FIND_PATH_PREDS = {"-path", "-ipath", "-wholename", "-iwholename"}
FIND_REGEX_PREDS = {"-regex", "-iregex"}
FIND_EXEC = {"-exec", "-execdir", "-ok", "-okdir"}
FIND_PAREN = {"(", ")", "!", "\\(", "\\)", "\\!", ","}


class Ctx(object):
    def __init__(self, cwd, shell, variables, known_roots):
        self.cwd = cwd
        self.shell = shell
        self.vars = variables
        self.known_roots = known_roots

    def at(self, cwd):
        return Ctx(cwd, self.shell, self.vars, self.known_roots)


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


def project_root(path):
    """Nearest enclosing git worktree that is this Godot project, else None."""
    cur, seen, root = path, [], None
    for _ in range(32):
        key = cur.lower()
        if key in _ROOT_CACHE:
            root = _ROOT_CACHE[key]
            break
        seen.append(key)
        if os.path.exists(cur + "/.git"):
            root = cur if os.path.isfile(cur + "/godot/project.godot") else None
            break
        parent = os.path.dirname(cur)
        if not parent or parent == cur:
            break
        cur = parent
    for key in seen:
        _ROOT_CACHE[key] = root
    return root


def classify(ctx, p):
    """Return (label, rootlike) when p is a broad search target, else None."""
    full = resolve(ctx.cwd, p)
    if os.path.isfile(full):
        return None
    root = project_root(full)
    if root is None:
        low = full.lower().rstrip("/")
        for known in ctx.known_roots:
            if known.lower().startswith(low + "/"):
                return ("저장소를 품은 상위 폴더 " + full, True)
        return None
    rel = os.path.relpath(full, root).replace("\\", "/")
    rel = "" if rel == "." else rel.lower().rstrip("/")
    if rel == "":
        return ("저장소 루트", True)
    if rel in HEAVY_EXACT or any(rel == pre or rel.startswith(pre + "/") for pre in HEAVY_PREFIXES):
        return (rel, False)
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
    """True when every alternative selects a concrete non-binary file type."""
    pat = pat.strip().replace("\\", "/")
    if not pat:
        return False
    for alt in expand_braces(pat):
        base = alt.rstrip("/").rsplit("/", 1)[-1]
        if not base:
            return False
        m = EXT_RE.match(base)
        if m:
            if m.group("ext").lower() in HEAVY_EXTS:
                return False
            continue
        if WILDCARD.search(base):
            return False
    return True


def glob_base(p):
    p = p.replace("\\", "/")
    m = WILDCARD.search(p)
    prefix = p[:m.start()] if m else p
    return prefix.rsplit("/", 1)[0] if "/" in prefix else "."


def target_bases(p):
    return [glob_base(alt) if WILDCARD.search(alt) else alt for alt in expand_braces(p)]


# --- shell text --------------------------------------------------------------

def strip_heredocs(command, shell):
    if "<<" not in command and "@'" not in command and '@"' not in command:
        return command
    out, pending, here_ps = [], [], None
    for line in command.split("\n"):
        if here_ps:
            stripped = line.lstrip()
            if stripped.startswith(here_ps):
                out.append(stripped[len(here_ps):])
                here_ps = None
            continue
        if pending:
            if line.strip() == pending[0]:
                pending.pop(0)
            continue
        tail = line.rstrip()
        if shell == "powershell" and tail.endswith(("@'", '@"')):
            # Keep the statement balanced: `$x = @'` becomes `$x = ''`.
            here_ps = tail[-1] + "@"
            out.append(tail[:-2] + tail[-1] * 2)
            continue
        out.append(line)
        if shell == "bash":
            pending.extend(m.group(2) for m in HEREDOC_RE.finditer(line))
    return "\n".join(out)


def split_segments(command, shell):
    """Return [(text, separator_before)] split on unquoted control operators."""
    breaks, esc = BREAKS[shell], ESC[shell]
    segs, buf, quote, sep = [], [], None, None
    i, n = 0, len(command)
    while i < n:
        ch = command[i]
        if quote:
            buf.append(ch)
            if ch == esc and quote == '"' and shell != "cmd" and i + 1 < n:
                buf.append(command[i + 1])
                i += 2
                continue
            if ch == quote:
                quote = None
            i += 1
            continue
        if ch == esc and i + 1 < n:
            buf.append(ch)
            buf.append(command[i + 1])
            i += 2
            continue
        if ch in "'\"" and not (shell == "cmd" and ch == "'"):
            quote = ch
            buf.append(ch)
            i += 1
            continue
        if ch in breaks:
            if ch == "&" and ((buf and buf[-1] in "<>") or command[i + 1:i + 2] == ">"):
                buf.append(ch)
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
    """Return [(value, was_quoted)] with quotes and escapes removed."""
    esc = ESC[shell]
    toks, buf, quoted, in_tok, quote = [], [], False, False, None
    i, n = 0, len(text)
    while i < n:
        ch = text[i]
        if quote:
            if ch == quote:
                quote = None
                i += 1
                continue
            if quote == '"' and ch == esc and shell != "cmd" and i + 1 < n:
                nxt = text[i + 1]
                if shell == "powershell" or nxt in '"\\$`\n':
                    buf.append(nxt)
                    i += 2
                    continue
            buf.append(ch)
            i += 1
            continue
        if ch.isspace():
            if in_tok:
                toks.append(("".join(buf), quoted))
                buf, quoted, in_tok = [], False, False
            i += 1
            continue
        in_tok = True
        if ch in "'\"" and not (shell == "cmd" and ch == "'"):
            quote, quoted = ch, True
            i += 1
            continue
        if ch == esc and i + 1 < n:
            buf.append(text[i + 1])
            quoted = True
            i += 2
            continue
        buf.append(ch)
        i += 1
    if in_tok:
        toks.append(("".join(buf), quoted))
    return toks


def strip_redirections(toks):
    out, skip = [], False
    for value, quoted in toks:
        if skip:
            skip = False
            continue
        if not quoted:
            if REDIR_ONLY_RE.match(value):
                skip = not re.search(r"&\d*-?$", value)
                continue
            if REDIR_ATTACHED_RE.match(value):
                continue
        out.append((value, quoted))
    return out


def expand_vars(value, ctx):
    if "$" in value:
        def rep(m):
            name = m.group(1) or m.group(2)
            if name.upper() == "PWD":
                return ctx.cwd
            if name in ctx.vars:
                return ctx.vars[name]
            env = os.environ.get(name)
            return env if env is not None else m.group(0)
        value = VAR_RE.sub(rep, value)
    if ctx.shell == "cmd" and "%" in value:
        value = CMD_VAR_RE.sub(lambda m: ctx.vars.get(m.group(1), os.environ.get(m.group(1), m.group(0))), value)
    return value


def assignment_prefix(raw, ctx):
    """Record pure assignments (returns []); strip `$x =` before a PowerShell command."""
    if ctx.shell == "powershell":
        if raw[0].startswith("$") and not raw[0].lower().startswith("$_"):
            if len(raw) >= 2 and raw[1] == "=":
                name, rhs = raw[0][1:], raw[2:]
            elif raw[0].endswith("=") and len(raw[0]) > 2:
                name, rhs = raw[0][1:-1], raw[1:]
            else:
                return raw
            if name.lower().startswith("env:"):
                name = name[4:]
            looks_literal = len(rhs) <= 1 and (not rhs or re.match(r"^[\$'\"./~\\]|^[A-Za-z]:|^\d", rhs[0]))
            if looks_literal:
                ctx.vars[name] = expand_vars(rhs[0], ctx) if rhs else ""
                return []
            return rhs
        return raw
    words = raw
    if words[0] in ("export", "declare", "local", "typeset", "readonly") or \
            (ctx.shell == "cmd" and words[0].lower() == "set"):
        words = [w for w in words[1:] if not w.startswith("-")]
        if not words:
            return []
    if all(ASSIGN_RE.match(w) for w in words):
        for w in words:
            name, _, val = w.partition("=")
            ctx.vars[name] = expand_vars(val, ctx)
        return []
    return raw


def command_base(token):
    base = norm_path(token).rstrip("/").rsplit("/", 1)[-1].lower()
    return base[:-4] if base.endswith(".exe") else base


def unwrap(values, ctx):
    """Skip env assignments and wrapper commands; return the real command."""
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
        if base == "&":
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
            if a.lower() in ("/c", "/k", "/r"):
                return (" ".join(args[i + 1:]), "cmd")
        return None
    if word in IEX_WORDS:
        rest = [a for a in args if a.lower() not in ("-command", "-c")]
        return (" ".join(rest), "powershell") if rest else None
    return None


def peek_word(text, ctx):
    toks = strip_redirections(tokenize(text, ctx.shell))
    raw = [v for v, _ in toks]
    if not raw:
        return None
    if ctx.shell == "powershell" and raw[0].startswith("$") and len(raw) >= 3 and raw[1] == "=":
        raw = raw[2:]
    un = unwrap(raw, Ctx(ctx.cwd, ctx.shell, dict(ctx.vars), ctx.known_roots))
    return un["word"] if un else None


def cd_target(args, shell):
    rest = [a for a in args if not a.startswith("-") and not (shell == "cmd" and a.lower() == "/d")]
    if not args:
        return "~"
    if rest:
        return rest[0]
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


# --- checks ----------------------------------------------------------------------

def check_grep(ctx, args, from_stdin):
    flags, vals, pos = parse_opts(args, GREP_SHORT_ARG, GREP_LONG, abbrev=True)
    recursive = any(f in ("-r", "-R", "--recursive", "--dereference-recursive") for f in flags)
    has_pat = any(n in ("-e", "-f", "--regexp", "--file") for n, _ in vals)
    operands = pos if has_pat else pos[1:]
    includes = [v for n, v in vals if n == "--include"]
    narrowed = bool(includes) and all(name_pattern_narrows(v) for v in includes)
    if not recursive:
        for op in operands:
            if "**" in op and not name_pattern_narrows(op):
                for base in target_bases(op):
                    hit = classify(ctx, base)
                    if hit:
                        return "grep 에 ** 글롭으로 %s 전체 파일을 넘깁니다" % hit[0]
        return None
    if not operands and not from_stdin:
        operands = ["."]
    for op in operands:
        if WILDCARD.search(op) and name_pattern_narrows(op):
            continue
        for base in target_bases(op):
            hit = classify(ctx, base)
            if not hit:
                continue
            if hit[1]:
                return "grep -r 를 %s 에 돌리면 .git 오브젝트·PNG·.godot 까지 전부 훑습니다" % hit[0]
            if not narrowed:
                return ("grep -r 가 %s 전체를 읽는데 --include 가 구체적인 확장자(예: '*.gd')로 "
                        "좁혀지지 않았습니다" % hit[0])
    return None


def rg_filters_narrow(vals):
    globs = [v for n, v in vals if n in ("-g", "--glob", "--iglob")]
    positive = [g for g in globs if not g.startswith("!")]
    if positive:
        return all(name_pattern_narrows(g) for g in positive)
    types = [v for n, v in vals if n in ("-t", "--type")]
    if not types or any(t.lower() == "all" for t in types):
        return False
    for added in (v for n, v in vals if n == "--type-add"):
        name, _, spec = added.partition(":")
        if name in types and (spec.startswith("include:") or not name_pattern_narrows(spec)):
            return False
    return True


def check_rg(ctx, args, from_stdin, stdin_piped):
    flags, vals, pos = parse_opts(args, RG_SHORT_ARG, RG_LONG)
    if "--files" in flags or "--type-list" in flags:
        return None
    if not any(f in RG_UNRESTRICT for f in flags) or rg_filters_narrow(vals):
        return None
    has_pat = any(n in ("-e", "-f", "--regexp", "--file") for n, _ in vals)
    operands = pos if has_pat else pos[1:]
    if not operands and not (from_stdin or stdin_piped):
        operands = ["."]
    for op in operands:
        for base in target_bases(op):
            hit = classify(ctx, base)
            if hit:
                return ("rg 무시 해제(--no-ignore/-u/--hidden/-a)가 %s 전체에 걸렸는데 -g/-t 가 "
                        "구체적인 확장자로 좁혀지지 않았습니다" % hit[0])
    return None


def rg_files_scope(ctx, args):
    flags, vals, pos = parse_opts(args, RG_SHORT_ARG, RG_LONG)
    if "--files" not in flags or rg_filters_narrow(vals):
        return None
    for op in pos or ["."]:
        for base in target_bases(op):
            hit = classify(ctx, base)
            if hit:
                return "rg --files 가 %s 전체 목록을 만들어 xargs 검색에 넘깁니다" % hit[0]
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


def pathspec_scope(ctx, specs, literal):
    """Label of the first broad target in a pathspec union, else None."""
    positives = [ps for ps in (parse_pathspec(s, literal) for s in specs) if not ps[0]]
    if not positives:
        positives = [(False, False, False, "")]
    root = project_root(resolve(ctx.cwd, "."))
    for _, top, glob, pattern in positives:
        base_ctx = ctx.at(root) if (top and root) else ctx
        if glob and WILDCARD.search(pattern):
            if name_pattern_narrows(pattern):
                continue
            bases = target_bases(pattern)
        else:
            bases = [pattern or "."]
        for base in bases:
            hit = classify(base_ctx, base)
            if hit:
                return hit[0]
    return None


def check_git(ctx, args, literal):
    """Return (reason, producer_scope) for git grep / git ls-files."""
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
        if "--" in rest:
            k = rest.index("--")
            before, specs = rest[:k], rest[k + 1:]
        else:
            before, specs = rest, None
        _, vals, pos = parse_opts(before, GITGREP_SHORT_ARG, GITGREP_LONG, abbrev=True)
        if specs is None:
            has_pat = any(n in ("-e", "-f") for n, _ in vals)
            cands = pos if has_pat else pos[1:]
            specs = [c for c in cands
                     if WILDCARD.search(c) or c.startswith(":") or os.path.exists(resolve(cwd, c))]
        scope = pathspec_scope(sctx, specs, literal)
        if scope:
            return ("git grep 범위에 %s 가 통째로 들어갑니다(경로 조건은 합집합이라 넓은 경로가 하나라도 "
                    "있으면 전체를 읽습니다)" % scope), None
        return None, None
    if sub == "ls-files":
        _, _, pos = parse_opts(rest, LSFILES_SHORT_ARG, LSFILES_LONG, abbrev=True)
        scope = pathspec_scope(sctx, pos, literal)
        if scope:
            return None, "git ls-files 가 %s 전체 목록을 만들어 xargs 검색에 넘깁니다" % scope
    return None, None


def check_find(ctx, args):
    """Return (runs_search_command, scope_reason)."""
    i, n = 0, len(args)
    while i < n and args[i] in ("-H", "-L", "-P"):
        i += 1
    if i < n and args[i] == "-D":
        i += 2
    if i < n and args[i].startswith("-O"):
        i += 1
    starts = []
    while i < n and not args[i].startswith("-") and args[i] not in FIND_PAREN:
        starts.append(args[i])
        i += 1
    expr = args[i:]
    pats, has_or, has_regex, exec_cmd, negate = [], False, False, None, False
    j = 0
    while j < len(expr):
        t = expr[j]
        if t in ("!", "\\!", "-not"):
            negate = True
            j += 1
            continue
        if t in ("-o", "-or"):
            has_or, negate = True, False
            j += 1
            continue
        if (t in FIND_NAME_PREDS or t in FIND_PATH_PREDS or t in FIND_REGEX_PREDS) and j + 1 < len(expr):
            if not negate:
                if t in FIND_REGEX_PREDS:
                    has_regex = True
                else:
                    pats.append(expr[j + 1])
            negate = False
            j += 2
            continue
        if t in FIND_EXEC:
            k, cmd = j + 1, []
            while k < len(expr) and expr[k] not in (";", "\\;", "+"):
                cmd.append(expr[k])
                k += 1
            if exec_cmd is None and cmd:
                exec_cmd = cmd
            negate = False
            j = k + 1
            continue
        negate = False
        j += 1
    if has_or:
        narrowed = bool(pats) and not has_regex and all(name_pattern_narrows(p) for p in pats)
    else:
        narrowed = any(name_pattern_narrows(p) for p in pats)
    scope = None
    if not narrowed:
        for start in starts or ["."]:
            hit = next((h for h in (classify(ctx, b) for b in target_bases(start)) if h), None)
            if hit:
                scope = ("find 가 %s 전체를 확장자 조건(-name '*.gd' 등) 없이 검색 명령에 넘깁니다" % hit[0])
                break
    runs_search = False
    if exec_cmd:
        b = command_base(exec_cmd[0])
        runs_search = (b in GREP_WORDS or b in ("rg", "findstr") or
                       (b in POSIX_SHELLS and re.search(r"\b(e|f)?grep\b|\brg\b", " ".join(exec_cmd)) is not None))
    return runs_search, scope


def canon_ps_param(token, params):
    name, colon, val = token.partition(":")
    low = name.lower()
    if low in ("-r", "-rec", "-recu", "-recur", "-recurs"):
        low = "-recurse"
    elif low not in params:
        cands = [p for p in params if p.startswith(low)]
        if len(cands) == 1:
            low = cands[0]
    return low, (val if colon else None)


def split_ps_list(value):
    return [x.strip().strip("'\"") for x in value.split(",") if x.strip()]


def check_gci(ctx, args):
    paths, filters, includes, pos, recurse = [], [], [], [], False
    i = 0
    while i < len(args):
        a = args[i]
        if a.startswith("-") and len(a) > 1 and not re.match(r"^-\d", a):
            name, attached = canon_ps_param(a, GCI_PARAMS)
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
                    recurse = True
                continue
            if name == "-recurse":
                recurse = attached is None or attached.strip().lower() not in ("$false", "0", "false")
            i += 1
            continue
        pos.append(a)
        i += 1
    if pos:
        if not paths:
            paths = split_ps_list(pos[0])
        if len(pos) > 1 and not filters:
            filters.append(pos[1])
    if not recurse:
        return None
    if (filters and all(name_pattern_narrows(f) for f in filters)) or \
            (includes and all(name_pattern_narrows(x) for x in includes)):
        return None
    for p in paths or ["."]:
        for base in target_bases(p):
            hit = classify(ctx, base)
            if hit:
                return ("Get-ChildItem -Recurse | Select-String 이 %s 전체를 읽는데 -Filter/-Include 가 "
                        "구체적인 확장자로 좁혀지지 않았습니다" % hit[0])
    return None


def check_findstr(ctx, args):
    recursive, search_given, dirs, files = False, False, None, []
    for a in args:
        m = FINDSTR_OPT.match(a)
        if m:
            letters, val = m.group(1).lower(), m.group(2)
            if letters in ("c", "g"):
                search_given = True
            elif letters == "d" and val is not None:
                dirs = [d for d in val.split(";") if d]
            elif letters == "f":
                return None
            elif "s" in letters and len(letters) <= 3:
                recursive = True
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
        if name_pattern_narrows(name):
            continue
        for d in dirs or ["."]:
            hit = classify(ctx, resolve(resolve(ctx.cwd, d), dpart))
            if hit:
                return ("findstr /s 가 %s 전체를 읽는데 파일 마스크가 구체적인 확장자로 "
                        "좁혀지지 않았습니다" % hit[0])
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


def evaluate(command, cwd, shell="bash", depth=0, variables=None, known=None):
    """Return a deny reason for the command, or None to allow it."""
    if ESCAPE_HATCH in command or depth > MAX_DEPTH:
        return None
    cwd = resolve(norm_path(cwd or os.getcwd()), ".")
    if known is None:
        known = known_project_roots(cwd)
    ctx = Ctx(cwd, shell, dict(variables or {}), known)
    segs = split_segments(strip_heredocs(command, shell), shell)
    sids = statement_ids(segs)
    infos = [None] * len(segs)
    for idx, (text, sep) in enumerate(segs):
        raw = [v for v, _ in strip_redirections(tokenize(text, shell))]
        if not raw:
            continue
        raw = assignment_prefix(raw, ctx)
        if not raw:
            continue
        un = unwrap([expand_vars(v, ctx) for v in raw], ctx)
        if un is None:
            continue
        word, args, sctx = un["word"], un["args"], ctx.at(un["cwd"])
        info = {"scope": None}
        infos[idx] = info
        nested = un["nested"] or nested_command(word, args)
        if nested:
            reason = evaluate(nested[0], sctx.cwd, nested[1], depth + 1, ctx.vars, known)
            if reason:
                return reason
            continue
        if word in CD_WORDS:
            target = cd_target(args, shell)
            if target is not None:
                ctx.cwd = resolve(ctx.cwd, target)
            continue
        piped = sep == "|"
        prev = infos[idx - 1] if piped and idx > 0 else None
        reason = None
        if word in GREP_WORDS:
            reason = check_grep(sctx, args, un["from_stdin"])
        elif word == "rg":
            info["scope"] = rg_files_scope(sctx, args)
            reason = check_rg(sctx, args, un["from_stdin"], piped)
        elif word == "git":
            reason, info["scope"] = check_git(sctx, args, un["literal"])
        elif word == "find":
            runs_search, info["scope"] = check_find(sctx, args)
            if runs_search:
                reason = info["scope"]
        elif word in GCI_WORDS:
            if any(sids[j] == sids[idx] and peek_word(segs[j][0], ctx) in SLS_WORDS
                   for j in range(len(segs)) if j != idx):
                reason = check_gci(sctx, args)
        elif word == "findstr":
            reason = check_findstr(sctx, args)
        if not reason and un["from_stdin"] and (word in GREP_WORDS or word == "rg") and prev:
            reason = prev["scope"]
        if reason:
            return reason
    return None


def deny_message(reason):
    return (
        "전체 트리 텍스트 검색 차단: " + reason + ". "
        "저장소가 있는 D:는 사용자 게임·다른 세션과 같이 쓰는 USB 디스크라, 이런 검색 1건이 10~135GB를 "
        "읽어 디스크를 포화시킵니다(2026-09-23 실측: 검색 중 D: 유휴 1.7%·큐 12.5, 끝난 뒤 큐 1.8). "
        "좁은 하위 경로(godot/scripts, godot/scenes, godot/tests, godot/tools, docs/<폴더>)를 주거나 "
        "구체적인 확장자로 좁히세요: `grep -rnI <pat> godot --include='*.gd'`, `rg -n <pat> godot/scripts`, "
        "`rg -g '*.gd' <pat>`, `git grep -nI <pat> -- '*.gd' '*.md'`, "
        "`find godot -name '*.gd' -exec grep -l <pat> {} +`, "
        "`Get-ChildItem godot -Recurse -Filter *.gd | Select-String <pat>`. "
        "'*', '*.*', '*.png' 같은 패턴은 좁힌 것으로 치지 않습니다. 오래 걸릴 검색은 `timeout 120` 으로 "
        "감싸세요. 정말 전체가 필요하면(사용자가 플레이 중이 아닐 때만) 명령에 "
        "ALLOW_WHOLE_TREE_SEARCH=1 을 넣으세요."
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
