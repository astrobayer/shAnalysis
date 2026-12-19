#!/usr/bin/env python3
"""The source of a MATLAB file as its options were declared - one point of access for the
repository checks that read name-value options out of arguments blocks.

Since 14.0.0 every public function takes its name-value options through the common options
engine (ci-admin docs/OPTIONS_STANDARD.md): the arguments block keeps the positional
arguments and a repeating varargin, the options live in +shLowLevel/private/optionsSchemas.m
and the data in a local dataArguments_<target> function. The checks (doc_sync_audit,
help_audit, nv_casing_audit, check_api, option_values_audit, api_extract, mlint_lite) were
written for the old blocks. Rather than teach each of them the schema, they read files
through read_lines(path), which puts the declarations back where they stood:

  * the signature's varargin becomes the optional leading arguments and opts;
  * the repeating block is dropped, and the positional block gains the leading arguments
    (from leadingArguments_<target>), the options (from the schema, rebuilt as
    opts.Name (size) class {mustBeMember(...)} = default) and the data
    (from dataArguments_<target>, data.X -> opts.X).

A file that calls no optionsEntry is returned unchanged. The restored text is for reading;
nothing writes it back.

    lines = options_source.read_lines(path)        # list of str, line ends kept
    text  = options_source.read_text(path)

Written 2026-12-19 02:40 UTC by Claude Opus 5.5 (Anthropic) for the options engine
(shAnalysis 14.0.0).
"""
import functools
import os
import re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCHEMAS = os.path.join(ROOT, "+shLowLevel", "private", "optionsSchemas.m")
ENTRY = re.compile(r"optionsEntry\(\s*(?:\.\.\.\s*)?\"(\w+)\"\s*,\s*(.*?)\s*,\s*varargin"
                   r"\s*(?:,\s*(\d+))?\s*\)", re.S)
ROW = re.compile(r'^    "(\w+)", (.*?), (\[[^\]]*\]|"\w+"), \[([^\]]*)\], \.\.\.$')


@functools.lru_cache(maxsize=1)
def schemas():
    """{target: [(name, default, classes, size, extras)]} from the schema file."""
    out, cur = {}, None
    if not os.path.isfile(SCHEMAS):
        return out
    lines = open(SCHEMAS, encoding="utf-8").read().split("\n")
    for i, line in enumerate(lines):
        m = re.match(r'S\.name = "(\w+)";', line)
        if m:
            cur = m.group(1)
            out[cur] = []
            continue
        m = ROW.match(line)
        if m and cur:
            extras = lines[i + 2].strip() if i + 2 < len(lines) else ""
            out[cur].append((m.group(1), m.group(2), m.group(3), m.group(4), extras))
    return out


def _size(sz):
    parts = [p.strip() for p in sz.split()]
    if len(parts) != 2 or parts == ["NaN", "NaN"]:
        return ""
    return "(%s)" % ",".join(":" if p == "NaN" else p for p in parts)


def _row(name, default, classes, size, extras):
    cls = classes.strip('"') if classes.startswith('"') else ""
    val = ""
    m = re.search(r'"Allowed",\s*(\[[^\]]*\]|\{[^}]*\})', extras)
    if m:
        val = " {mustBeMember(opts.%s, %s)}" % (name, m.group(1))
    s = "opts.%s" % name
    if _size(size):
        s += " " + _size(size)
    if cls:
        s += " " + cls
    # An option without a default in its old block reads as an empty default that may stay
    # empty (AllowEmpty); it is written back without one, as it was declared.
    if '"AllowEmpty", true' in extras and re.fullmatch(
            r'\[\]|""|\'\'|string\.empty(\(0, ?[01]\))?|strings\(\d, ?\d\)', default.strip()):
        return s + val
    return s + val + " = " + default


def _block(lines, start):
    """(first, last) line index of the arguments block that starts at START."""
    j = start + 1
    while j < len(lines) and lines[j].split("%")[0].strip() != "end":
        j += 1
    return start, j


def _local_rows(lines, fname, prefix):
    """The declaration lines of local function FNAME's arguments block, PREFIX. -> opts."""
    for i, l in enumerate(lines):
        if re.match(r"^\s*function\s+.*\b%s\s*\(" % re.escape(fname), l):
            k = i + 1
            while k < len(lines) and lines[k].strip() != "arguments":
                if re.match(r"^\s*function\b", lines[k]):
                    return []
                k += 1
            a, b = _block(lines, k)
            out = []
            for x in lines[a + 1:b]:
                if x.strip() and not x.strip().startswith("%"):
                    out.append(re.sub(r"^(\s*)%s\." % prefix, r"\1opts.", x.rstrip("\n"))
                               if prefix else x.rstrip("\n"))
            return out
    return []


def _leading_names(lines, fname):
    for l in lines:
        m = re.match(r"^\s*function\s+.*\b%s\s*\(([^)]*)\)" % re.escape(fname), l)
        if m:
            return [p.strip() for p in m.group(1).split(",") if p.strip()]
    return []


def restore(lines):
    """LINES (with line ends) as they read before the options engine."""
    text = "".join(lines)
    if "optionsEntry(" not in text or os.path.basename(SCHEMAS) in text[:0]:
        return list(lines)
    S = schemas()
    out = list(lines)
    # work from the bottom up so that indices above stay valid
    calls = [m for m in ENTRY.finditer(text)]
    for m in reversed(calls):
        target, data_list, nlead = m.group(1), m.group(2), m.group(3)
        at = text[:m.start()].count("\n")
        # the function this call belongs to, and its signature and blocks
        f = at
        while f >= 0 and not re.match(r"^\s*function\b", out[f]):
            f -= 1
        if f < 0:
            continue
        sig = out[f]
        leading = []
        lead_rows = []
        if nlead:
            lf = "leadingArguments_" + target if ("leadingArguments_" + target) in text \
                else "leadingArguments"
            leading = _leading_names(out, lf)
            lead_rows = _local_rows(out, lf, "")
        df = "dataArguments_" + target if ("dataArguments_" + target) in text else "dataArguments"
        data_rows = _local_rows(out, df, "data") if re.search(r'"\w+"', data_list) else []
        sig = re.sub(r"\bvarargin\b", ", ".join(leading + ["opts"]), sig, count=1)
        out[f] = sig
        # the blocks between the signature and the call
        blocks = []
        k = f + 1
        while k < at:
            s = out[k].split("%")[0].strip()
            if re.match(r"^arguments\b", s):
                a, b = _block(out, k)
                blocks.append((a, b, "Repeating" in s))
                k = b + 1
                continue
            k += 1
        ind = re.match(r"^(\s*)", out[f + 1] if f + 1 < len(out) else "").group(1) or "    "
        rows = []
        for r in lead_rows:
            rows.append(ind + r.strip() + "\n")
        for r in S.get(target, []):
            rows.append(ind + _row(*r) + "\n")
        for r in data_rows:
            # a default that reads a positional argument is filled after the call
            # (if isempty(data.X), data.X = <expr>; end): written back as that expression
            mm = re.match(r"opts\.(\w+)(.*?)=\s*\[\]\s*(%.*)?$", r.strip())
            if mm:
                fill = re.search(r"if isempty\(data\.%s\),\s*data\.%s\s*=\s*(.+?);\s*end"
                                 % (mm.group(1), mm.group(1)), text)
                if fill:
                    r = "opts.%s%s= %s" % (mm.group(1), mm.group(2), fill.group(1))
            rows.append(ind + r.strip() + "\n")
        rep = [b for b in blocks if b[2]]
        pos = [b for b in blocks if not b[2]]
        if rep:
            a, b, _ = rep[0]
            if pos:
                del out[a:b + 1]
                pa, pb, _ = pos[0]
                out[pb:pb] = rows
            else:
                out[a:b + 1] = [ind + "arguments\n"] + rows + [ind + "end\n"]
    return out


def read_lines(path):
    with open(path, encoding="utf-8", errors="replace") as fh:
        lines = fh.readlines()
    if os.path.abspath(path).startswith(os.path.join(ROOT, "+shLowLevel", "private")) or \
            os.path.basename(path) in ("optionsEntry.m", "optionSet.m"):
        return lines
    return restore(lines)


def read_text(path):
    return "".join(read_lines(path))


if __name__ == "__main__":
    import sys
    sys.stdout.write(read_text(sys.argv[1]))
