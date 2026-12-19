#!/usr/bin/env python3
"""doc_sync_audit: keep the THREE documentation sources in sync.

shAnalysis documents itself in three places, and before v3.1.2 they had
drifted apart without a single gate noticing - all five existing gates
were green while the API reference listed 5 of 12 fetchICGEM options,
eleven help pages were unreachable from the Help browser, the tagged
release reported the previous version, and the workflow guide advertised
a call that threw. Each of those is checked here.

  1. the in-file help text        (help shLowLevel.foo)
  2. html/                        (doc shAnalysis, incl. the generated
                                   apiReference.html)
  3. docs/shAnalysis_workflow_guide.pdf, authored in tools/dev/make_guide.py.
     Since v5.24.1 it is a BUILD OUTPUT, not a committed file: CI builds
     it before this gate runs (SHX_GUIDE_REQUIRED=1 makes a missing guide
     a finding there) and the release workflow attaches it to the GitHub
     release. 112 committed builds had made up 43.5 MB of a 72 MB .git.
     A tracked copy is a finding: it would go stale beside the built one.

Checks, in order of how badly they bite:

  SNIPPET   every call in an html <pre> block or a guide code block must
            match the parsed contract: the function exists, positional
            count in range, option names declared, and option VALUES of
            the declared type (a string literal into a logical option, or
            a value outside a mustBeMember set, is a snippet that throws).
  PROSE     the call forms SNIPPET does not read get the same contract
            check - html <code> spans, the guide's Courier spans, README
            code fences, the Contents.m quick start; no code block calls
            a package function without its namespace; every public
            method is named on its class page; and every error
            identifier a narrative page names is one something raises;
            and each hand-written page opens one head and one body
            (v5.13.1).
  APIREF    every public entity and every one of its name-value options
            appears in html/apiReference.html - i.e. it was regenerated.
  TOC       html/helptoc.xml reaches every page and points at no ghosts.
  VERSION   Contents.m (the single source of truth) agrees with
            CITATION.cff, the top CHANGELOG section and the API
            reference; no "Unreleased" section survives a release.
  HELP      no option is "documented" as a pointer to the code, and every
            documented default matches the arguments block.
  COVERAGE  every public entity is mentioned in at least one narrative
            source, not only in the generated reference.
  SURFACE   the entity set matches the FILESYSTEM, not another parser's
            opinion of it: one entity per +shLowLevel/*.m, named after
            its file, and api_data.py agrees. Four parsers of this fact
            exist in the repo and two were blind the same way (A17).

Stdlib only; run from the repository root. Nonzero exit on any finding.

Developed by Matthias Weigelt with the help of Claude (Opus 5),
2026-08-11 (v3.1.2).
"""
import html as _html
import base64
import fnmatch
import os
import subprocess
import zlib
import re
import sys
import os as _osrc_os, sys as _osrc_sys
_osrc_sys.path.insert(0, _osrc_os.path.join(_osrc_os.path.dirname(_osrc_os.path.abspath(__file__))))
from options_source import read_lines, read_text  # the options as declared (14.0.0)

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PKG = os.path.join(ROOT, "+shLowLevel")
HTML = os.path.join(ROOT, "html")
GUIDE_SRC = os.path.join(ROOT, "tools", "dev", "make_guide.py")
ROOT_FUNCS = ["setup_shAnalysis.m", "runTest_shAnalysis.m", "demo_shAnalysis.m"]
CLASSES = ["shCoefficients.m", "shSeries.m", "shClimatology.m"]

# "Name=Value" is MATLAB's own signature placeholder, not a real option
PLACEHOLDER_OPTS = {"Name=Value", "NameValue"}
# prose in narrative pages writes calls with a literal ellipsis
ELLIPSIS = "..."


# --------------------------------------------------------------- parsing
def join_cont(lines):
    out, buf = [], ""
    for L in lines:
        s = L.rstrip("\n")
        core = s.split("%")[0] if not s.lstrip().startswith("%") else s
        if buf:
            s = buf + " " + s.lstrip()
            core = s.split("%")[0]
            buf = ""
        if core.rstrip().endswith("..."):
            buf = core.rstrip()[:-3].rstrip()
            continue
        out.append(s)
    if buf:
        out.append(buf)
    return out


def parse_arguments(lines, start):
    """Parse one arguments...end block; returns a list of option dicts."""
    args, i = [], start + 1
    while i < len(lines):
        s = lines[i].strip()
        if s == "end":
            break
        if s and not s.startswith("%"):
            s = s.split("%")[0].strip()
            m = re.match(r"([\w.]+)\s*"          # name (may be opts.X)
                         r"(\([^)]*\))?\s*"      # (size)
                         r"([a-zA-Z]\w*)?\s*"    # class
                         r"(\{.*\})?\s*"         # {validators}
                         r"(?:=\s*(.+))?$", s)
            if m:
                name, size, cls, vals, dflt = m.groups()
                nv = name.startswith("opts.")
                members = None
                if vals:
                    mm = re.search(r"mustBeMember\s*\([^,]+,\s*(.+?)\)\s*\}?\s*$",
                                   vals)
                    if mm:
                        # split the list - a '""' member defeats a pair regex
                        inner = mm.group(1).strip().strip("[]{}")
                        members = {t.strip().strip("'\"")
                                   for t in split_args(inner)}
                        members = members or None
                args.append(dict(name=name.split(".", 1)[1] if nv else name,
                                 nv=nv, cls=cls or "",
                                 members=members,
                                 default=(dflt or "").strip()))
        i += 1
    return args


def parse_one(lines, i0):
    """Parse the function starting at/after i0."""
    fre = re.compile(r"^\s*function\s+(?:(\[[^\]]*\]|\w+)\s*=\s*)?"
                     r"(\w+)\s*\(([^)]*)\)")
    i, m, last = i0, None, i0
    while i < len(lines):
        if re.match(r"^\s*function\b", lines[i]):
            # A17: a signature may be continued with "..." (gridHandover).
            # Matching the raw line alone dropped the whole file, and this
            # audit's COVERAGE check then never asked for it. MATLAB skips
            # comment lines inside a continuation, so skip them here too.
            sig, last = lines[i], i
            while (sig.split("%")[0].rstrip().endswith("...")
                   and last + 1 < len(lines)):
                last += 1
                if lines[last].lstrip().startswith("%"):
                    continue
                sig = (sig.split("%")[0].rstrip()[:-3].rstrip()
                       + " " + lines[last].strip())
            m = fre.match(sig)
            if m:
                break
        i += 1
    if m is None:
        return None
    outs = re.findall(r"\w+", m.group(1)) if m.group(1) else []
    ins = [a.strip() for a in m.group(3).split(",") if a.strip()]
    j = last + 1
    help_lines = []
    while j < len(lines) and lines[j].lstrip().startswith("%"):
        help_lines.append(lines[j].lstrip().lstrip("%").rstrip("\n"))
        j += 1
    args = []
    jl = join_cont(lines[j:j + 250])
    for k, L in enumerate(jl):
        if re.match(r"^\s*function\s", L):
            break
        if L.strip() == "arguments":
            args = parse_arguments(jl, k)
            break
    return dict(name=m.group(2), outs=outs, ins=ins,
                help="\n".join(help_lines), args=args)


def entities():
    """All public functions and methods, keyed by qualified name."""
    out = {}
    for f in sorted(os.listdir(PKG)):
        if f.endswith(".m"):
            e = parse_one(read_lines(os.path.join(PKG, f)), 0)
            if e:
                out["shLowLevel." + e["name"]] = e
    for f in ROOT_FUNCS:
        p = os.path.join(ROOT, f)
        if os.path.isfile(p):
            e = parse_one(read_lines(p), 0)
            if e:
                out[e["name"]] = e
    for cls in CLASSES:
        p = os.path.join(ROOT, cls)
        if not os.path.isfile(p):
            continue
        lines = read_lines(p)
        i, seen = 0, set()
        while i < len(lines):
            mb = re.match(r"^(\s*)methods\b(.*)$", lines[i])
            if not mb:
                i += 1
                continue
            ind, attrs = mb.group(1), mb.group(2)
            public = not (re.search(r"Access\s*=\s*'?(private|protected)",
                                    attrs) or "Hidden" in attrs)
            j = i + 1
            endre = re.compile("^" + ind + r"end\b")
            while j < len(lines) and not endre.match(lines[j]):
                if public and re.match(r"^\s*function\s", lines[j]):
                    e = parse_one(lines, j)
                    if e and e["name"] not in seen:
                        seen.add(e["name"])
                        out[cls[:-2] + "." + e["name"]] = e
                j += 1
            i = j + 1
    return out


# -------------------------------------------------------- snippet checks
def split_args(s):
    out, d, cur = [], 0, ""
    for ch in s:
        if ch in "([{":
            d += 1
        if ch in ")]}":
            d -= 1
        if ch == "," and d == 0:
            out.append(cur)
            cur = ""
        else:
            cur += ch
    if cur.strip():
        out.append(cur)
    return [a.strip() for a in out if a.strip()]


def sig_of(e):
    ins = e["ins"]
    varargin = "varargin" in ins
    args = e.get("args", [])
    pos = [a for a in args if not a["nv"] and a["name"] not in ("obj",)]
    nv = {a["name"] for a in args if a["nv"]}
    byname = {a["name"]: a for a in args if a["nv"]}
    if args:
        minp = len([a for a in pos if not a["default"]])
        maxp = 999 if varargin else len(pos)
        return minp, maxp, (None if varargin else nv), byname
    ins2 = [i for i in ins if i not in ("obj", "opts", "varargin")]
    return (1 if ins2 else 0), (999 if varargin else len(ins2)), None, {}


def check_value(fn, opt, spec, where, probs):
    """The class that a name-only check misses: a literal of the wrong TYPE."""
    val = spec.strip()
    a = opt
    # narrative pages list the alternatives: Method="auto"|"rings"|"ls"
    if "|" in val and a["members"]:
        for alt in re.findall(r"['\"]([^'\"]*)['\"]", val):
            if alt not in a["members"]:
                probs.append("%s: %s(..., %s=%s) - not one of {%s}"
                             % (where, fn, a["name"], alt,
                                ", ".join(sorted(a["members"]))))
        return
    lit = re.match(r"^(['\"])(.*)\1$", val)
    if lit:
        text = lit.group(2)
        if a["cls"] == "logical":
            probs.append("%s: %s(..., %s=%s) - %s is a LOGICAL flag, not a "
                         "path/name" % (where, fn, a["name"], val, a["name"]))
        elif a["cls"] == "double":
            probs.append("%s: %s(..., %s=%s) - %s is numeric"
                         % (where, fn, a["name"], val, a["name"]))
        elif a["members"] and text not in a["members"]:
            probs.append("%s: %s(..., %s=%s) - not one of {%s}"
                         % (where, fn, a["name"], val,
                            ", ".join(sorted(a["members"]))))
    elif a["cls"] == "logical" and re.match(r"^[\d.]+e?[-+]?\d*$", val):
        if val not in ("0", "1"):
            probs.append("%s: %s(..., %s=%s) - %s is a logical flag"
                         % (where, fn, a["name"], val, a["name"]))


def audit_snippet(where, src, sig, meth, probs):
    src = clean_matlab(src)
    for mo in re.finditer(r"([\w.]+)\s*\(", src):
        fn = mo.group(1)
        i, d, buf = mo.end(), 1, ""
        while i < len(src) and d:
            ch = src[i]
            if ch == "(":
                d += 1
            if ch == ")":
                d -= 1
            if d:
                buf += ch
            i += 1
        cands = []
        if fn in sig:
            cands = [(fn, sig[fn])]
        else:
            mm = re.match(r"^(\w+)\.(\w+)$", fn)
            if mm and mm.group(1) != "shLowLevel" and mm.group(2) in meth:
                cands = [(fn, s) for s in meth[mm.group(2)]]
        if not cands:
            continue
        trials = []
        for name, (minp, maxp, nvs, byname) in cands:
            local = []
            raw = split_args(buf)
            elided = ELLIPSIS in raw
            args = [a for a in raw if a != ELLIPSIS]
            npos, used = 0, []
            for a in args:
                m = re.match(r"^([A-Za-z]\w*)\s*=\s*([^=].*)$", a, re.S)
                if m and not a.startswith("@"):
                    used.append((m.group(1), m.group(2)))
                elif not used:
                    npos += 1
            if not elided and not (minp <= npos <= maxp):
                local.append("%s: %s(...) uses %d positional args, contract "
                             "allows [%d,%d]" % (where, name, npos, minp, maxp))
            for nm, val in used:
                if nm + "=" + val.strip() in PLACEHOLDER_OPTS:
                    continue
                if nvs is not None and nm not in nvs:
                    local.append("%s: %s(..., %s=...) - option not declared "
                                 "in the arguments block" % (where, name, nm))
                elif nm in byname:
                    check_value(name, byname[nm], val, where, local)
            trials.append(local)
        if all(t for t in trials):        # every candidate rejects it
            probs.extend(trials[0])


def clean_matlab(src):
    """Strip comments and join continuations, honouring string literals.

    Without this a trailing comment on a continued line ("..., ...  % note")
    leaves the NEXT argument glued behind an ellipsis, where the name=value
    regex no longer matches it - so the argument is silently dropped and
    never checked. That defeated the type check in testing.
    """
    out = []
    for line in src.split("\n"):
        q = None          # None | "'" | '"'
        cut = len(line)
        i = 0
        while i < len(line):
            ch = line[i]
            if q:
                if ch == q:
                    if i + 1 < len(line) and line[i + 1] == q:
                        i += 1          # doubled quote inside the literal
                    else:
                        q = None
            elif ch in "'\"":
                # a quote after an operand is a transpose, not a literal
                if ch == "'" and i and (line[i - 1].isalnum()
                                        or line[i - 1] in ")]}._"):
                    pass
                else:
                    q = ch
            elif ch == "%":
                cut = i
                break
            i += 1
        out.append(line[:cut].rstrip())
    joined, buf = [], ""
    for line in out:
        if line.endswith("..."):
            buf += line[:-3].rstrip() + " "
            continue
        joined.append(buf + line.strip() if buf else line)
        buf = ""
    if buf:
        joined.append(buf)
    return "\n".join(joined)


# defaults that are SENTINELS: the help may document the EFFECT instead
# (T0 (mean(tYears)) is better documentation than T0 (NaN))
SENTINELS = {"NaN", "[]", "", "table()", "struct()", "struct([])",
             "string.empty(0,1)", "double.empty(1,0)", "strings(1,0)",
             "true(0,1)"}


def styled_default(help_text, name):
    """The house style is "Name (default)  description".

    Returns the parenthesised default, or None when the help does not use
    the style for this option. Parentheses are matched by depth - a plain
    regex captures "6), Tol (1e-3" out of a line listing two options.
    """
    for m in re.finditer(r"(?:^|\s)" + re.escape(name) + r"\s*\(", help_text):
        i, d = m.end(), 1
        while i < len(help_text) and d:
            if help_text[i] == "(":
                d += 1
            elif help_text[i] == ")":
                d -= 1
            i += 1
        if d:
            continue
        inner = help_text[m.end():i - 1]
        rest = help_text[i:]
        if rest.startswith("  ") or rest.startswith("\n") or rest == "":
            return inner
    return None


def html_text(path):
    s = open(path, encoding="utf-8", errors="replace").read()
    s = re.sub(r"<style.*?</style>", " ", s, flags=re.S)
    return _html.unescape(re.sub(r"<[^>]+>", " ", s))


def html_snippets(path):
    s = open(path, encoding="utf-8", errors="replace").read()
    for blk in re.findall(r"<pre>(.*?)</pre>", s, re.S):
        yield _html.unescape(re.sub(r"<[^>]+>", "", blk))


# The shipped guide PDF carried v3.28.0 while the toolbox was at
# v3.33.0 - five releases, one of them the BREAKING MinDegree -> Nmin
# rename. The VERSION check covered apiReference.html and the overview
# page but not the PDF, because reading a PDF looked like it needed a
# dependency. It does not: reportlab writes ASCII85 + Flate content
# streams that the standard library decodes.
_PDF_TEXT_OP = re.compile(rb"BT\b.*?\bET\b", re.S)


def _pdf_inflate(chunk):
    chunk = chunk.strip()
    for load in (lambda c: c,
                 lambda c: base64.a85decode(c, adobe=True),
                 lambda c: base64.a85decode(c.rstrip(b"~>") + b"~>",
                                            adobe=True)):
        try:
            return zlib.decompress(load(chunk))
        except Exception:
            continue
    return None


def pdf_xref_offset_ok(path):
    """(ok, offset): does the PDF's startxref point at its xref table?

    A tool that rewrites line endings - core.autocrlf on a Windows checkout
    is the one that did (A29) - shifts every byte after the first rewritten
    line, so the offset lands in the middle of something else. A reader
    that decodes the streams, as pdf_first_page_text does, does not notice:
    ASCII85 ignores the inserted CR bytes."""
    with open(path, "rb") as fh:
        data = fh.read()
    m = re.search(rb"startxref\s+(\d+)\s+%%EOF\s*$", data)
    if not m:
        return False, None
    n = int(m.group(1))
    return data[n:n + 4] == b"xref", n


GUIDE_REL = "docs/shAnalysis_workflow_guide.pdf"


def guide_tracked(root, relpath=GUIDE_REL):
    """True when git tracks RELPATH in the repository at ROOT. False when it
    does not, or when there is no git to ask - a tarball has no index, and
    the gate must not invent a finding there."""
    try:
        r = subprocess.run(["git", "-C", root, "ls-files", "--error-unmatch",
                            relpath], capture_output=True, text=True)
    except OSError:
        return False
    return r.returncode == 0


def git_ignored(root, relpaths):
    """The subset of RELPATHS that git at ROOT ignores (6.0.1, Matthias
    2026-11-09: the audit skips what git ignores). An install writes into
    the tree - the fetched fixtures in tests/test_data, the help search
    database - and those files are not the repository's, so they are no
    finding. git check-ignore never reports a TRACKED file, so nothing the
    repository ships escapes the audit. Without git (a tarball) nothing is
    skipped."""
    if not relpaths:
        return set()
    try:
        # -z and bytes: NUL-separated both ways, so no newline translation
        # (Windows text mode sent "path\r") and any file name survives
        r = subprocess.run(["git", "-C", root, "check-ignore", "-z", "--stdin"],
                           input=b"\0".join(x.encode("utf-8") for x in relpaths) + b"\0",
                           capture_output=True)
    except OSError:
        return set()
    if r.returncode not in (0, 1):  # 128: not a repository
        return set()
    return {os.path.normpath(x.decode("utf-8")) for x in r.stdout.split(b"\0") if x}


def second_html_copies(root):
    """Every .html file below ROOT outside html/ that git does not ignore,
    as paths relative to ROOT, sorted."""
    found = []
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = [d for d in dirnames
                       if d not in (".git", "html", "node_modules")]
        for fn in filenames:
            if fn.endswith(".html"):
                found.append(os.path.relpath(os.path.join(dirpath, fn), root))
    ignored = git_ignored(root, [f.replace(os.sep, "/") for f in found])
    return sorted(f for f in found if os.path.normpath(f) not in ignored)


def gitattributes_binary(root, relpath):
    """True when .gitattributes keeps RELPATH out of line-ending conversion
    ('binary' or '-text'). As in git, the LAST matching line wins, and a
    pattern without a slash matches the file name at any depth."""
    p = os.path.join(root, ".gitattributes")
    if not os.path.isfile(p):
        return False
    state = False
    with open(p, encoding="utf-8") as fh:
        for ln in fh:
            ln = ln.strip()
            if not ln or ln.startswith("#"):
                continue
            parts = ln.split()
            pat, attrs = parts[0], parts[1:]
            target = relpath if "/" in pat else relpath.rsplit("/", 1)[-1]
            if not fnmatch.fnmatchcase(target, pat.lstrip("/")):
                continue
            for a in attrs:
                if a in ("binary", "-text"):
                    state = True
                elif a == "text" or a.startswith("text="):
                    state = False
    return state


def pdf_first_page_text(path):
    """Text of the first content stream. Standard library only."""
    with open(path, "rb") as fh:
        data = fh.read()
    for m in re.finditer(rb"stream\r?\n", data):
        s = m.end()
        e = data.find(b"endstream", s)
        if e < 0:
            continue
        head = data[max(0, m.start() - 400):m.start()]
        if b"/Image" in head or b"/FontFile" in head:
            continue
        raw = _pdf_inflate(data[s:e])
        if raw is None or b"BT" not in raw or b"Tf" not in raw:
            continue
        frags = []
        for blk in _PDF_TEXT_OP.findall(raw):
            frags += [t.group(0)[1:-1] for t in
                      re.finditer(rb"\((?:\\.|[^\\()])*\)", blk)]
        if frags:
            return b" ".join(frags).decode("latin-1", "replace")
    return ""


def guide_snippets():
    if not os.path.isfile(GUIDE_SRC):
        return
    g = open(GUIDE_SRC, encoding="utf-8").read()
    for blk in re.findall(r'code\(\s*"""(.*?)"""', g, re.S):
        yield blk


# ------------------------------------------------------ prose (v5.13.1)
# SNIPPET reads <pre> blocks and guide code() blocks. A call written
# anywhere else went unchecked - an html <code> span, a Courier span in
# the guide's prose, a README code fence, the quick start in Contents.m -
# and the README's own quick start called clim.amplitudeMap with five
# positional arguments where the contract takes three. Two html pages
# called package functions without their namespace for ten releases
# after v3.0.0 moved them, and the class pages lacked 28 public methods.
# A documentation audit found all of it with every gate green; these are
# the rules from that audit which fire on defects and not on history.
README = os.path.join(ROOT, "README.md")
CONTENTS = os.path.join(ROOT, "Contents.m")
BARE_OK = {"version"}          # a package function that shares a MATLAB name
IDLIT = re.compile(r"[\"']((?:shLowLevel|shCoefficients|shSeries|shClimatology"
                   r"|shAnalysis):[\w:]+)[\"'](\s*\+)?")
IDREF = re.compile(r"\b(?:shLowLevel|shCoefficients|shSeries|shClimatology"
                   r"|shAnalysis):[A-Za-z0-9_]+(?::[A-Za-z0-9_]+)*")


def readme_snippets():
    if os.path.isfile(README):
        md = open(README, encoding="utf-8").read()
        for blk in re.findall(r"```matlab\n(.*?)```", md, re.S):
            yield "README.md", blk


def prose_snippets():
    """(where, source) for every call form SNIPPET does not read."""
    for f in sorted(os.listdir(HTML)):
        if f.endswith(".html") and f != "apiReference.html":
            s = open(os.path.join(HTML, f), encoding="utf-8",
                     errors="replace").read()
            for blk in re.findall(r"<code[^>]*>(.*?)</code>", s, re.S):
                yield ("html/%s <code>" % f,
                       _html.unescape(re.sub(r"<[^>]+>", "", blk)))
    if os.path.isfile(GUIDE_SRC):
        g = open(GUIDE_SRC, encoding="utf-8").read()
        for blk in re.findall(r"<font face='Courier'>(.*?)</font>", g, re.S):
            blk = re.sub(r'"\s*\n\s*"', "", blk).replace('\\"', '"')
            yield "guide <font>", _html.unescape(blk)
    for where, blk in readme_snippets():
        yield where, blk
    if os.path.isfile(CONTENTS):
        cm = open(CONTENTS, encoding="utf-8").read()
        yield "Contents.m", "\n".join(ln.lstrip("%") for ln in cm.split("\n"))


def bare_calls(src, names):
    """Package functions called WITHOUT shLowLevel. in a code block."""
    c = clean_matlab(src)
    c = re.sub(r'"[^"\n]*"', '""', c)            # a name inside a string
    return sorted({m.group(1)
                   for m in re.finditer(r"(?<![\w.])(\w+)\s*\(", c)
                   if m.group(1) in names})


def class_page_missing(page_text, methods):
    """Public methods a class page never names (as a whole word)."""
    return [m for m in methods
            if not re.search(r"\b%s\b" % re.escape(m), page_text)]


def raised_identifiers():
    """Identifier literals the toolbox raises, and the prefixes it builds
    identifiers from ("shAnalysis:setup:no" + name)."""
    whole, prefix = set(), set()
    for d in (PKG, os.path.join(PKG, "private"), ROOT):
        if not os.path.isdir(d):
            continue
        for f in os.listdir(d):
            if not f.endswith(".m"):
                continue
            src = open(os.path.join(d, f), encoding="utf-8",
                       errors="replace").read()
            code = "\n".join(ln for ln in src.split("\n")
                             if not ln.strip().startswith("%"))
            for m in IDLIT.finditer(code):
                (prefix if m.group(2) else whole).add(m.group(1))
    if os.path.isfile(os.path.join(PKG, "private", "optionsEngine.m")):
        # 14.0.0: the options engine raises shLowLevel:options:<kind> under the prefix the
        # entry hands it (ci-admin docs/OPTIONS_STANDARD.md)
        prefix.add("shLowLevel:options:")
    return whole, prefix


def unraised(text, whole, prefix):
    """Identifiers a text names that nothing raises."""
    return sorted({i for i in IDREF.findall(text)
                   if i not in whole and not any(i.startswith(p)
                                                 for p in prefix)})


def page_structure(src):
    """A hand-written page opens one head and one body. Six pages carried
    their <body><div class="content"> line twice and one closed </head>
    twice - invisible in a browser, which forgives both."""
    return ["%s appears %d times" % (tag, src.count(tag))
            for tag in ("<head>", "</head>", "<body", "</body>")
            if src.count(tag) != 1]


def prose_audit(ent, sig, meth, pages):
    probs = []
    for f in pages:
        if f != "apiReference.html":
            src = open(os.path.join(HTML, f), encoding="utf-8",
                       errors="replace").read()
            for p in page_structure(src):
                probs.append("html/%s: %s - a page opens one head and "
                             "one body" % (f, p))
    for where, blk in prose_snippets():
        audit_snippet(where, blk, sig, meth, probs)
    roots = {k for k in ent if "." not in k}
    bare = ({k.split(".", 1)[1] for k in ent if k.startswith("shLowLevel.")}
            - roots - BARE_OK)
    blocks = [("html/" + f, b) for f in pages if f != "apiReference.html"
              for b in html_snippets(os.path.join(HTML, f))]
    blocks += [("guide", b) for b in guide_snippets()]
    blocks += list(readme_snippets())
    for where, blk in blocks:
        for n in bare_calls(blk, bare):
            probs.append("%s: %s(...) is called without shLowLevel. - it "
                         "lives in the package since v3.0.0, and no root "
                         "function has that name" % (where, n))
    for cls in CLASSES:
        c = cls[:-2]
        page = os.path.join(HTML, c + ".html")
        if not os.path.isfile(page):
            continue
        meths = sorted({k.split(".", 1)[1] for k in ent
                        if k.startswith(c + ".")} - {c})
        for m in class_page_missing(html_text(page), meths):
            probs.append("html/%s.html: the public method %s is not named "
                         "on its class page" % (c, m))
    whole, prefix = raised_identifiers()
    texts = [("html/" + f, html_text(os.path.join(HTML, f)))
             for f in pages if f != "apiReference.html"]
    for path in (GUIDE_SRC, README, CONTENTS):
        if os.path.isfile(path):
            texts.append((os.path.relpath(path, ROOT).replace(os.sep, "/"),
                          _html.unescape(open(path, encoding="utf-8").read())))
    for where, text in texts:
        for i in unraised(text, whole, prefix):
            probs.append("%s: names the error identifier %s, which nothing "
                         "raises" % (where, i))
    return probs


# ------------------------------------------------------------- the audit
def main():
    ent = entities()
    probs = []
    sig = {k: sig_of(e) for k, e in ent.items()}
    meth = {}
    for k, e in ent.items():
        if "." in k and not k.startswith("shLowLevel."):
            meth.setdefault(k.split(".", 1)[1], []).append(sig_of(e))

    # --- SNIPPET
    pages = sorted(f for f in os.listdir(HTML) if f.endswith(".html"))
    for f in pages:
        if f == "apiReference.html":
            continue
        for blk in html_snippets(os.path.join(HTML, f)):
            audit_snippet("html/" + f, blk, sig, meth, probs)
    for blk in guide_snippets():
        audit_snippet("guide", blk, sig, meth, probs)

    # --- PROSE (v5.13.1): the call forms and names SNIPPET does not read
    probs.extend(prose_audit(ent, sig, meth, pages))

    # --- APIREF: the generated reference must know every option
    apath = os.path.join(HTML, "apiReference.html")
    api = open(apath, encoding="utf-8", errors="replace").read()
    for k, e in sorted(ent.items()):
        if 'id="%s"' % k not in api:
            probs.append("apiReference.html: no entry for %s - regenerate "
                         "with tools/dev/make_apiref.py" % k)
            continue
        blk = api.split('id="%s"' % k, 1)[1].split("</div>", 1)[0]
        for a in e["args"]:
            if a["nv"] and "<code>%s</code>" % a["name"] not in blk:
                probs.append("apiReference.html: %s is missing option '%s' - "
                             "the page is stale" % (k, a["name"]))

    # --- TOC
    # A target may name a page in a subfolder: html/ref/ holds one
    # generated page per entity (WP6) and appears in the TOC as its index,
    # so resolve targets against html/ rather than matching bare names.
    # The generated pages are gated by tools/dev/refpages_audit.py.
    with open(os.path.join(HTML, "helptoc.xml"), encoding="utf-8") as fh:
        toc = fh.read()
    targets = set(re.findall(r'target="([^"]+)"', toc))
    for f in set(pages) - targets:
        probs.append("helptoc.xml: %s is unreachable from the Help browser" % f)
    for f in sorted(targets):
        if not os.path.isfile(os.path.join(HTML, f)):
            probs.append("helptoc.xml: target %s does not exist" % f)

    # --- VERSION
    cm = open(os.path.join(ROOT, "Contents.m"), encoding="utf-8").read()
    mv = re.search(r"^%\s*Version\s+(\S+)", cm, re.M)
    if not mv:
        probs.append("Contents.m: no Version line")
    else:
        ver = mv.group(1)
        cff = open(os.path.join(ROOT, "CITATION.cff"), encoding="utf-8").read()
        mc = re.search(r'version:\s*"([^"]+)"', cff)
        if not mc or mc.group(1) != ver:
            probs.append("CITATION.cff: version %s != Contents.m %s"
                         % (mc.group(1) if mc else "?", ver))
        chg = open(os.path.join(ROOT, "CHANGELOG.md"), encoding="utf-8").read()
        mh = re.search(r"^##\s*\[([^\]]+)\]", chg, re.M)
        if not mh or mh.group(1) != ver:
            probs.append("CHANGELOG.md: top section [%s] != Contents.m %s"
                         % (mh.group(1) if mh else "?", ver))
        for openhdr in re.findall(r"^##\s*\[[^\]]+\]\s*-\s*Unreleased.*$",
                                  chg, re.M):
            probs.append("CHANGELOG.md: %s - a tagged release leaves no "
                         "Unreleased section" % openhdr.strip())
        pdf = os.path.join(ROOT, *GUIDE_REL.split("/"))
        if guide_tracked(ROOT):
            probs.append("%s is tracked by git - since v5.24.1 the guide is "
                         "built by CI and attached to the GitHub release; "
                         "remove it with git rm --cached" % GUIDE_REL)
        if not os.path.isfile(pdf):
            # Locally the guide is optional: it needs reportlab and
            # matplotlib, and its stamp is checked wherever it is built.
            # CI sets SHX_GUIDE_REQUIRED after building it, so there a
            # missing guide means the build step did not run.
            if os.environ.get("SHX_GUIDE_REQUIRED"):
                probs.append("%s is missing - CI builds it with "
                             "tools/dev/make_guide.py before this gate"
                             % GUIDE_REL)
        else:
            page1 = pdf_first_page_text(pdf)
            mp = re.search(r"shAnalysis v(\S+?) - Workflow", page1)
            if not mp:
                probs.append("workflow guide PDF: no version in the page-1 "
                             "running head - did the title page change?")
            elif mp.group(1) != ver:
                probs.append("workflow guide PDF: stamped v%s, Contents.m "
                             "says %s - rebuild it with "
                             "tools/dev/make_guide.py" % (mp.group(1), ver))
            # A29: the guide is pure ASCII, so git took it for text and a
            # Windows checkout rewrote its line endings. The stamp check
            # above cannot see that - it decodes streams, and ASCII85
            # ignores the inserted bytes - but the xref offsets can.
            xok, xoff = pdf_xref_offset_ok(pdf)
            if not xok:
                probs.append("workflow guide PDF: its startxref (%s) does not "
                             "point at its xref table - the file was rewritten "
                             "after it was built (a CRLF checkout inserts a byte "
                             "per line; A29). Rebuild it with "
                             "tools/dev/make_guide.py" % xoff)
        # .gitattributes still marks *.pdf binary (A29): should a PDF be
        # committed anywhere again, a Windows checkout must not rewrite it.
        if not gitattributes_binary(ROOT, GUIDE_REL):
            probs.append(".gitattributes does not mark *.pdf binary - pure-"
                         "ASCII PDFs are taken for text and core.autocrlf "
                         "rewrites them on a Windows checkout (A29)")
        if "API reference (v%s)" % ver not in api:
            probs.append("apiReference.html: title is not v%s - regenerate it"
                         % ver)
        # The overview page is where a user lands from `doc shAnalysis`.
        # It carried "v3.0.0" for eight releases because nothing checked
        # it: the gate only looked at pages that already had a version.
        ov = os.path.join(ROOT, "html", "shAnalysis.html")
        if os.path.isfile(ov):
            ot = open(ov, encoding="utf-8").read()
            mo = re.search(r'class="ver">\s*Version\s+(\S+?)\s', ot)
            if not mo:
                probs.append("shAnalysis.html: no version stamp - the "
                             "overview page must state the version so it "
                             "cannot silently go stale")
            elif mo.group(1) != ver:
                probs.append("shAnalysis.html: version %s != Contents.m %s"
                             % (mo.group(1), ver))
        # demos.xml is generated from the demo registry AND stamped with
        # the toolbox version, so a bump alone makes it stale. It was
        # regenerated by neither §3.4's gate list nor §3.9's list because
        # make_demos appeared in neither: CI caught it, this session did
        # not. Version agreement is this check's job, so it owns this one
        # too - make_demos --check stays the content check.
        dx = os.path.join(ROOT, "demos.xml")
        if os.path.isfile(dx):
            dt = open(dx, encoding="utf-8").read()
            md = re.search(r"\(v(\d+\.\d+\.\d+)\)", dt)
            if not md:
                probs.append("demos.xml: no version stamp - it is generated "
                             "with one and must keep it")
            elif md.group(1) != ver:
                probs.append("demos.xml: version %s != Contents.m %s - "
                             "rerun tools/dev/make_demos.py"
                             % (md.group(1), ver))
        # the first Contents.m line is what ver() shows as the product NAME
        first = cm.split("\n", 1)[0].lstrip("% ").strip()
        if len(first) >= 60 or re.search(r"\d+\.\d+", first):
            probs.append("Contents.m: line 1 is shown by ver() as the product "
                         "name - keep it short and version-free (%r)" % first)

    # --- HELP
    for k, e in sorted(ent.items()):
        for a in e["args"]:
            if not a["nv"]:
                continue
            segs = re.findall(r"^.*\b" + re.escape(a["name"]) + r"\b.*$",
                              e["help"], re.M)
            if not segs:
                continue
            if any("see arguments block" in s.lower() for s in segs):
                probs.append("%s: option '%s' is documented as a pointer to "
                             "the code" % (k, a["name"]))
                continue
            d = re.sub(r"[\s'\"]+", "", a["default"])
            if not d:
                continue
            # house style is "Name (default)  description" - when the help
            # uses it, compare the parenthesised value EXACTLY. A lenient
            # substring test cannot catch a drifted one-character default
            # like (2) -> (7), because "2" occurs in almost any line.
            styled = styled_default(e["help"], a["name"])
            if styled is not None:
                if (re.sub(r"[\s'\"]+", "", styled) != d
                        and d not in SENTINELS):
                    probs.append("%s: help says %s (%s) but the arguments "
                                 "block says %s"
                                 % (k, a["name"], styled, a["default"]))
            elif not any(d[:20] in re.sub(r"[\s'\"]+", "", s)
                         for s in segs):
                probs.append("%s: option '%s' documented without its "
                             "arguments-block default (%s)"
                             % (k, a["name"], a["default"]))

    # --- COVERAGE: narrative sources, not just the generated reference
    blob = "\n".join(html_text(os.path.join(HTML, f))
                     for f in pages if f != "apiReference.html")
    if os.path.isfile(GUIDE_SRC):
        blob += "\n" + open(GUIDE_SRC, encoding="utf-8").read()
    for k in sorted(ent):
        short = k.split(".")[-1]
        if not re.search(r"\b" + re.escape(short) + r"\b", blob):
            probs.append("%s is documented ONLY in the generated API "
                         "reference - no narrative page or guide section" % k)

    # --- SURFACE: ground truth is the filesystem. MATLAB requires a file
    # to define the function it is named after, so every +shLowLevel/X.m
    # owes exactly one entity "shLowLevel.X". Comparing two parsers to
    # each other would not have caught A17 - api_extract and this audit
    # were blind in the SAME way, agreed with each other, and both
    # dropped gridHandover along with its reference page.
    for f in sorted(os.listdir(PKG)):
        if not f.endswith(".m"):
            continue
        want = "shLowLevel." + f[:-2]
        if want not in ent:
            probs.append("%s: the file exists but this audit parsed no "
                         "entity from it (continued signature?)" % want)
    try:
        sys.path.insert(0, os.path.join(ROOT, "tools", "dev"))
        from api_data import API as _API
        seen = {"shLowLevel." + e["name"] for e in _API["shLowLevel"]}
        seen |= {e["name"] for e in _API["root"]}
        seen |= {c["name"] + "." + m["name"]
                 for c in _API["classes"] for m in c["methods"]}
        for k in sorted(set(ent) - seen):
            probs.append("%s: missing from api_data.py - regenerate with "
                         "tools/dev/api_extract.py" % k)
        for k in sorted(seen - set(ent)):
            probs.append("%s: in api_data.py but not parsed here - the "
                         "two readers of the public surface disagree" % k)
    except ImportError:
        probs.append("tools/dev/api_data.py is missing - regenerate it")

    # --- DEMOS: the Examples tab is derived from the registry inside
    # demo_shAnalysis.m, so a case cannot exist in one and not the other.
    dx = os.path.join(ROOT, "demos.xml")
    if not os.path.isfile(dx):
        probs.append("demos.xml is missing - run tools/dev/make_demos.py")
    else:
        try:
            import xml.etree.ElementTree as ET
            root_el = ET.parse(dx).getroot()
            labels = [it.findtext("label") or ""
                      for it in root_el.findall(".//demoitem")]
        except Exception as exc:                       # noqa: BLE001
            probs.append("demos.xml does not parse: %s" % exc)
            labels = []
        with open(os.path.join(ROOT, "demo_shAnalysis.m"),
                  encoding="utf-8") as fh:
            ids = re.findall(r'^\s*mk\("(D\d+)"', fh.read(), re.M)
        for cid in ids:
            if not any(x.startswith(cid) for x in labels):
                probs.append("demos.xml: no entry for demo case %s - run "
                             "tools/dev/make_demos.py" % cid)
        for lab in labels:
            cid = lab.split()[0]
            if cid not in ids:
                probs.append("demos.xml: entry %s is not in the "
                             "demo_shAnalysis registry" % cid)

    # --- ONE LOOK, ONE VOCABULARY (A8). Fifty pages each carried the
    # SAME inline <style> block - one stylesheet copied fifty times - and
    # the same section went by "See also"/"See Also", "Example"/
    # "Examples", "Outputs"/"Output Arguments"/"Inputs / Outputs".
    # Page-specific narrative headings stay free; only the structural
    # ones are pinned, and only to their canonical spelling.
    CANON = {"see also": "See Also", "example": "Examples",
             "examples": "Examples", "outputs": "Output Arguments",
             "inputs": "Input Arguments",
             "inputs / outputs": "Arguments", "inputs/outputs": "Arguments",
             "output arguments": "Output Arguments",
             "input arguments": "Input Arguments", "arguments": "Arguments",
             "syntax": "Syntax", "description": "Description",
             "options": "Options"}
    css = os.path.join(ROOT, "html", "shAnalysis.css")
    if not os.path.isfile(css):
        probs.append("html/shAnalysis.css is missing - it is the one "
                     "authority for the look of every page")
    for fn in sorted(os.listdir(HTML)):
        if not fn.endswith(".html"):
            continue
        with open(os.path.join(HTML, fn), encoding="utf-8") as fh:
            d = fh.read()
        if "<style" in d:
            probs.append("%s: inline <style> - link html/shAnalysis.css "
                         "instead; fifty copies of one stylesheet is what "
                         "A8 found" % fn)
        if 'href="shAnalysis.css"' not in d:
            probs.append("%s: does not link the shared stylesheet" % fn)
        for m in re.finditer(r"<(h[23])[^>]*>(.*?)</\1>", d, re.S):
            raw = re.sub(r"<[^>]+>", "", m.group(2)).strip()
            canon = CANON.get(raw.lower())
            if canon and canon != raw:
                probs.append("%s: heading '%s' - the house spelling is "
                             "'%s'" % (fn, raw, canon))

    # --- ONE LOCATION: html/ is the only page authority. docs/ carried a
    # byte-identical copy of the generated apiReference.html for months;
    # nothing wrote it, nothing read it, and nothing compared the two, so
    # it simply aged. A second copy of a generated page is never right.
    for rel in second_html_copies(ROOT):
        probs.append("%s: HTML pages live in html/ only - this is a "
                     "second copy that nothing regenerates" % rel)

    # structural (audit F-6): content after </html> renders by browser
    # error recovery and passes every text-presence check above
    for fn in sorted(os.listdir(HTML)):
        if not fn.endswith(".html"):
            continue
        d = open(os.path.join(HTML, fn), encoding="utf-8").read()
        i = d.rfind("</html>")
        if i < 0:
            probs.append("%s: no closing </html>" % fn)
        elif d[i + 7:].strip():
            probs.append("%s: %d bytes after </html>" % (fn, len(d[i + 7:].strip())))
        if d.count("</html>") > 1:
            probs.append("%s: multiple </html>" % fn)

    if probs:
        print("doc_sync_audit: %d finding(s)" % len(probs))
        for p in probs:
            print("  -", p)
        sys.exit(1)
    print("doc_sync_audit: 0 findings - help, html and guide agree "
          "(%d public entities, %d help pages)" % (len(ent), len(pages)))


if __name__ == "__main__":
    main()
