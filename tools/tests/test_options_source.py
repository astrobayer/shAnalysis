#!/usr/bin/env python3
"""Unit tests for tools/options_source.py (14.0.0).

The checks that read arguments blocks see the options through options_source.read_lines.
These tests hold the restored declarations to what the engine actually takes: for every
function that enters the engine, the restored opts.* names are exactly the target's schema
rows plus the data names its entry call lists, and the signature names the optional leading
arguments and opts in place of varargin. A restore that dropped or invented a name would let
every downstream check pass on the wrong surface.

Run: python3 tools/tests/test_options_source.py

Written 2026-12-19 03:05 UTC by Claude Opus 5.5 (Anthropic) for the options engine.
"""
import glob
import os
import re
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import options_source as osrc  # noqa: E402

ROOT = osrc.ROOT


def converted_files():
    files = sorted(glob.glob(os.path.join(ROOT, "+shLowLevel", "*.m")))
    files += [os.path.join(ROOT, f) for f in ("shCoefficients.m", "shSeries.m",
                                                "shClimatology.m")]
    return [f for f in files if "optionsEntry(" in open(f, encoding="utf-8").read()
            and not f.endswith("optionSet.m")]


def restored_blocks(lines):
    """{function name: (signature params, set of opts.* names)} of the restored text."""
    out, cur, inargs = {}, None, False
    for line in lines:
        s = line.split("%")[0].strip()
        m = re.match(r"function\s+(?:\[?[^=(]*\]?\s*=\s*)?(\w+)\s*\(([^)]*)\)", s)
        if m:
            cur = m.group(1)
            out[cur] = ([p.strip() for p in m.group(2).split(",") if p.strip()], set())
            inargs = False
            continue
        if cur is None:
            continue
        if re.match(r"^arguments\b", s):
            inargs = True
            continue
        if inargs and s == "end":
            inargs = False
            continue
        if inargs:
            mm = re.match(r"opts\.(\w+)", s)
            if mm:
                out[cur][1].add(mm.group(1))
    return out


class RestoreMatchesTheEngine(unittest.TestCase):

    def test_every_converted_function_restores_its_schema_and_data(self):
        S = osrc.schemas()
        checked = 0
        for f in converted_files():
            text = open(f, encoding="utf-8").read()
            blocks = restored_blocks(osrc.read_lines(f))
            for m in osrc.ENTRY.finditer(text):
                target, data_list = m.group(1), m.group(2)
                want = {r[0] for r in S.get(target, [])} | set(re.findall(r'"(\w+)"', data_list))
                # the function that makes this call
                head = text[:m.start()]
                fn = re.findall(r"^\s*function\s+(?:\[?[^=(\n]*\]?\s*=\s*)?(\w+)\s*\(",
                                head, re.M)[-1]
                sig, got = blocks[fn]
                self.assertEqual(got, want, "%s %s: restored %s, engine takes %s"
                                 % (os.path.basename(f), fn, sorted(got), sorted(want)))
                self.assertIn("opts", sig, "%s %s: signature %s" % (f, fn, sig))
                self.assertNotIn("varargin", sig, "%s %s: signature %s" % (f, fn, sig))
                checked += 1
        self.assertGreater(checked, 150, "too few converted functions found: %d" % checked)

    def test_a_file_without_the_engine_is_returned_unchanged(self):
        p = os.path.join(ROOT, "+shLowLevel", "optionSet.m")
        self.assertEqual(osrc.read_lines(p), open(p, encoding="utf-8").readlines())

    def test_an_optional_option_is_written_back_without_a_default(self):
        row = ("GM", "[]", '"double"', "1 1", '{"AllowEmpty", true, "AllowNaN", true}')
        self.assertEqual(osrc._row(*row), "opts.GM (1,1) double")

    def test_admitted_values_come_back_as_mustBeMember(self):
        row = ("Units", '"hPa"', '"string"', "1 1", '{"Allowed", ["hPa", "cm"]}')
        self.assertEqual(osrc._row(*row),
                         'opts.Units (1,1) string {mustBeMember(opts.Units, ["hPa", "cm"])}'
                         ' = "hPa"')


if __name__ == "__main__":
    unittest.main()
