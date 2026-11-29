#!/usr/bin/env python3
"""network_call_audit: nothing downloads, and the excerpts stay small (v1.0.0).

PLAN_USER_DATA_LEAN_CI (approved 2026-11-29), D1: no toolbox fetches data.
shAnalysis 8.0.0 deleted its fetch*, httpFetch, webFetch, listICGEM and
listITSG; this gate keeps them gone. It replaces fixture_tag_audit.py,
whose subject - the fixture tag CI checked out - is gone with them.

Two rules:

* NETWORK. No .m file in the repository (shipped code, setup, tests,
  tools) calls websave, webread, webwrite, urlread, urlwrite, weboptions,
  ftp( or the matlab.net.http package, and no workflow under
  .github/workflows fetches with curl, wget or Invoke-WebRequest, nor
  checks a fixture tag out. Comments and string literals are blanked
  first (mlint_lite.strip_tokens, the one MATLAB scanner of the tools),
  so help text may name what the toolbox does not do. Installing the
  gate's own Python tooling (pip) and checking the repository out are
  not data downloads and are not matched.
* EXCERPTS (D4). tests/data/excerpts holds at most 5 MB, no file above
  1 MB, and every file there but README.md is recorded in
  tests/data/SOURCES.json, and every recorded file is there.

Detection is by name, so a shadowing local would be reported; that is
the intended trade. testContract/testFixtureFolderHoldsEveryListedFile
checks the same folder's digests in MATLAB; this gate needs no licence.

Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
2026-11-29 (shAnalysis v8.0.0).
"""
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools", "dev"))
from mlint_lite import strip_tokens  # noqa: E402

SKIP_DIRS = {".git", "html", "docs", "test_data", "excerpts"}
MATLAB_CALLS = re.compile(
    r"\b(websave|webread|webwrite|urlread|urlwrite|weboptions)\b"
    r"|\bftp\s*\(|\bmatlab\.net\.http\b")
WORKFLOW_CALLS = re.compile(
    r"\b(curl|wget|Invoke-WebRequest|iwr)\b|\bref:\s*fixtures-|fixtures-\d{4}-\d{2}")
EXCERPTS = os.path.join("tests", "data", "excerpts")
LIMIT_TOTAL = 5e6
LIMIT_FILE = 1e6


def matlab_findings(root):
    out = []
    for dirpath, dirs, files in os.walk(root):
        dirs[:] = [d for d in dirs if d not in SKIP_DIRS]
        for f in files:
            if not f.endswith(".m"):
                continue
            p = os.path.join(dirpath, f)
            with open(p, encoding="utf-8", errors="replace") as fh:
                code = strip_tokens(fh.read())
            for k, line in enumerate(code.split("\n"), 1):
                m = MATLAB_CALLS.search(line)
                if m:
                    out.append("%s:%d: network call '%s'"
                               % (os.path.relpath(p, root), k, m.group(0)))
    return out


def workflow_findings(root):
    out = []
    wf = os.path.join(root, ".github", "workflows")
    if not os.path.isdir(wf):
        return out
    for f in sorted(os.listdir(wf)):
        if not f.endswith((".yml", ".yaml")):
            continue
        p = os.path.join(wf, f)
        with open(p, encoding="utf-8") as fh:
            for k, line in enumerate(fh, 1):
                body = line.split("#", 1)[0]          # YAML comments are prose
                m = WORKFLOW_CALLS.search(body)
                if m:
                    out.append("%s:%d: download in a workflow '%s'"
                               % (os.path.relpath(p, root), k, m.group(0)))
    return out


def excerpt_findings(root):
    out = []
    d = os.path.join(root, EXCERPTS)
    if not os.path.isdir(d):
        return ["%s is missing" % EXCERPTS]
    with open(os.path.join(root, "tests", "data", "SOURCES.json"),
              encoding="utf-8") as fh:
        rec = {r["file"] for r in json.load(fh).get("files", [])}
    have = {f for f in os.listdir(d) if os.path.isfile(os.path.join(d, f))}
    total = 0
    for f in sorted(have):
        b = os.path.getsize(os.path.join(d, f))
        total += b
        if b > LIMIT_FILE:
            out.append("%s/%s: %d bytes, above the 1 MB a file (D4)"
                       % (EXCERPTS, f, b))
    if total > LIMIT_TOTAL:
        out.append("%s: %d bytes in all, above 5 MB (D4)" % (EXCERPTS, total))
    for f in sorted(have - rec - {"README.md"}):
        out.append("%s/%s: not recorded in tests/data/SOURCES.json"
                   % (EXCERPTS, f))
    for f in sorted(rec - have):
        out.append("%s/%s: recorded but absent" % (EXCERPTS, f))
    return out, total


def main(root=ROOT):
    findings = matlab_findings(root) + workflow_findings(root)
    ex = excerpt_findings(root)
    if isinstance(ex, tuple):
        exf, total = ex
    else:
        exf, total = ex, 0
    findings += exf
    for f in findings:
        print("  - " + f)
    if findings:
        print("network_call_audit: %d finding(s)" % len(findings))
        return 1
    print("network_call_audit: 0 findings - no download in the .m files or "
          "workflows; excerpts %.2f MB, each file <= 1 MB, all recorded"
          % (total / 1e6))
    return 0


if __name__ == "__main__":
    sys.exit(main())
