"""Attribution sweep (v2.4.2): append
    Developed by Matthias Weigelt with the help of Claude (Fable 5).
to (a) the MAIN help block of every .m file in the toolbox and (b) the
footer of every html/ doc page. Existing dated provenance stamps stay
(version history); files already containing the statement are skipped.
Idempotent. Claude (Fable 5), 2026-08-07.
"""
import glob
import os
import re
import sys

import os as _os
_HERE = _os.path.dirname(_os.path.abspath(__file__))
ROOT = _os.environ.get("SHX_ROOT",
                       _os.path.dirname(_os.path.dirname(_HERE)))
STMT = "Developed by Matthias Weigelt with the help of Claude (Fable 5)."


def find_help_block(lines):
    """Return (insert_at, indent) for the end of the main help block, or None.
    Main help block: contiguous %-lines directly after the first
    function/classdef statement (incl. ... continuations), or the leading
    %-block for pure comment/script files (Contents.m)."""
    i = 0
    n = len(lines)
    first = lines[0].lstrip() if n else ""
    if re.match(r"(function|classdef)\b", first):
        # skip the (possibly continued) declaration
        while i < n and lines[i].rstrip().endswith("..."):
            i += 1
        i += 1
    elif first.startswith("%"):
        i = 0
    else:
        return None
    if i >= n or not lines[i].lstrip().startswith("%"):
        return None
    start = i
    while i < n and lines[i].lstrip().startswith("%"):
        i += 1
    indent = re.match(r"\s*", lines[start]).group(0)
    return i, indent


def process_m(path):
    with open(path, encoding="utf-8") as f:
        src = f.read()
    if "Developed by Matthias Weigelt" in src:   # incl. wrapped variants
        return "skip (present)"
    lines = src.split("\n")
    hb = find_help_block(lines)
    if hb is None:
        return "SKIP (no help block)"
    end, indent = hb
    lines.insert(end, f"{indent}%   {STMT}")
    with open(path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines))
    return "ok"


def process_html(path):
    with open(path, encoding="utf-8") as f:
        src = f.read()
    if "Developed by Matthias Weigelt" in src:
        return "skip (present)"
    foot = f'<p class="provenance">{STMT}</p>\n'
    if "</body>" in src:
        src = src.replace("</body>", foot + "</body>", 1)
    else:
        src = src.rstrip() + "\n" + foot
    with open(path, "w", encoding="utf-8") as f:
        f.write(src)
    return "ok"


def main():
    counts = {}
    skipped = []
    # the options standard's carried files are pinned word for word (SHA-256): never edited
    carried = {os.path.join("+shLowLevel", "private", "optionsEngine.m"),
               os.path.join("+shLowLevel", "+internal", "optionsEntry.m"),
               os.path.join("tests", "tOptionsEngine.m"),
               os.path.join("tests", "tOptionsConformance.m"),
               os.path.join("+shLowLevel", "+internal", "logbook.m"),
               os.path.join("tests", "tLogbook.m")}
    for p in sorted(glob.glob(os.path.join(ROOT, "**", "*.m"),
                              recursive=True)):
        if os.path.relpath(p, ROOT) in carried:
            continue
        r = process_m(p)
        counts[r] = counts.get(r, 0) + 1
        if r.startswith("SKIP"):
            skipped.append(os.path.relpath(p, ROOT))
    # html/ref/ holds the generated reference pages (WP6). They were
    # outside this glob when they first appeared, so the sweep kept
    # reporting 50 pages while 199 more existed - an instrument silent
    # about what it does not look at.
    for p in sorted(glob.glob(os.path.join(ROOT, "html", "**", "*.html"),
                              recursive=True)):
        r = "html " + process_html(p)
        counts[r] = counts.get(r, 0) + 1
    print(counts)
    for s in skipped:
        print("  no help block:", s)


if __name__ == "__main__":
    sys.exit(main())
