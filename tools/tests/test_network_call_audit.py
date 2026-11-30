#!/usr/bin/env python3
"""Unit tests for tools/network_call_audit.py: every rule fires on a
defect and stays silent on the legal shape next to it.

Run: python3 tools/tests/test_network_call_audit.py

Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
2026-11-29 (shAnalysis v8.0.0); the LANE rule 2026-11-30 (v8.1.0).
"""
import json
import os
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import network_call_audit as nca  # noqa: E402


def tree(files, excerpts=None, record=None):
    d = tempfile.mkdtemp()
    for rel, txt in files.items():
        p = os.path.join(d, rel)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        with open(p, "w", encoding="utf-8") as fh:
            fh.write(txt)
    ex = os.path.join(d, "tests", "data", "excerpts")
    os.makedirs(ex, exist_ok=True)
    excerpts = excerpts if excerpts is not None else {"a.gfc": 10}
    for f, n in excerpts.items():
        with open(os.path.join(ex, f), "wb") as fh:
            fh.write(b"x" * n)
    rec = record if record is not None else list(excerpts)
    with open(os.path.join(d, "tests", "data", "SOURCES.json"), "w") as fh:
        json.dump({"schema": 2, "files": [{"file": f} for f in rec]}, fh)
    return d


class Network(unittest.TestCase):
    def test_call_fires(self):
        for call in ["websave(f, u);", "x = webread(u);", "urlwrite(u, f);",
                     "o = weboptions('Timeout', 5);", "f = ftp('h');",
                     "r = matlab.net.http.RequestMessage;"]:
            d = tree({"+p/f.m": "function f\n%F\n" + call + "\nend\n"})
            self.assertTrue(nca.matlab_findings(d), call)

    def test_comment_and_string_are_silent(self):
        d = tree({"+p/f.m": "function f\n% this toolbox never calls websave\n"
                            "error('p:f:x', 'no webread here');\nend\n"})
        self.assertEqual(nca.matlab_findings(d), [])

    def test_workflow_download_fires(self):
        for line in ["        run: curl -L https://x/y.gfc -o y.gfc\n",
                     "          ref: fixtures-2026-08\n",
                     "      run: wget https://x\n"]:
            d = tree({".github/workflows/ci.yml": "jobs:\n" + line})
            self.assertTrue(nca.workflow_findings(d), line)

    def test_workflow_tooling_is_silent(self):
        d = tree({".github/workflows/ci.yml":
                  "jobs:\n  # we no longer curl anything\n"
                  "      - uses: actions/checkout@v6\n"
                  "        run: pip install -r req.txt\n"})
        self.assertEqual(nca.workflow_findings(d), [])


LANE_FILES = {os.path.join(nca.PRIV, f + ".m"): "function %s\n%%X\nend\n" % f
              for f in nca.LANE}


class Lane(unittest.TestCase):
    """v2.0.0: the network sits behind shLowLevel.downloadData."""

    def test_lane_file_may_call_the_network(self):
        files = dict(LANE_FILES)
        files[os.path.join(nca.PRIV, "httpFetch.m")] = (
            "function httpFetch\n%X\nwebsave(f, u);\nend\n")
        self.assertEqual(nca.matlab_findings(tree(files)), [])

    def test_lane_file_without_network_right_fires(self):
        files = dict(LANE_FILES)
        files[os.path.join(nca.PRIV, "fetchTN.m")] = (
            "function fetchTN\n%X\nwebsave(f, u);\nend\n")
        self.assertTrue(nca.matlab_findings(tree(files)))

    def test_other_private_file_fires(self):
        files = dict(LANE_FILES)
        files[os.path.join(nca.PRIV, "other.m")] = (
            "function other\n%X\nx = webread(u);\nend\n")
        self.assertTrue(nca.matlab_findings(tree(files)))

    def test_entry_may_call_the_lane(self):
        files = dict(LANE_FILES)
        files[nca.ENTRY] = "function downloadData\n%X\nfetchTN(1);\nend\n"
        self.assertEqual(nca.lane_findings(tree(files)), [])

    def test_other_caller_fires(self):
        for rel in [os.path.join("+shLowLevel", "readDDK.m"),
                    "setup_shAnalysis.m",
                    os.path.join(nca.PRIV, "sleSolve.m"),
                    os.path.join("tests", "testContract.m")]:
            files = dict(LANE_FILES)
            files[rel] = "function f\n%X\nshLowLevel.fetchDDK(3);\nend\n"
            self.assertTrue(nca.lane_findings(tree(files)), rel)

    def test_named_in_comment_or_string_is_silent(self):
        files = dict(LANE_FILES)
        files["setup_shAnalysis.m"] = ("function f\n% calls fetchTN( never\n"
                                       "disp('fetchTN(x)');\nend\n")
        self.assertEqual(nca.lane_findings(tree(files)), [])

    def test_missing_lane_file_fires(self):
        files = dict(LANE_FILES)
        del files[os.path.join(nca.PRIV, "webFetch.m")]
        self.assertTrue(any("missing" in x for x in nca.lane_findings(tree(files))))


class Excerpts(unittest.TestCase):
    def test_clean(self):
        f, total = nca.excerpt_findings(tree({}))
        self.assertEqual(f, [])
        self.assertEqual(total, 10)

    def test_file_above_one_mb(self):
        f, _ = nca.excerpt_findings(tree({}, {"big.gfc": 1_000_001}))
        self.assertTrue(any("1 MB" in x for x in f))

    def test_total_above_five_mb(self):
        ex = {"p%d" % k: 900_000 for k in range(6)}
        f, _ = nca.excerpt_findings(tree({}, ex))
        self.assertTrue(any("5 MB" in x for x in f))

    def test_unrecorded_and_absent(self):
        f, _ = nca.excerpt_findings(tree({}, {"a.gfc": 1, "README.md": 1},
                                         record=["b.gfc"]))
        self.assertTrue(any("a.gfc: not recorded" in x for x in f))
        self.assertTrue(any("b.gfc: recorded but absent" in x for x in f))
        self.assertFalse(any("README.md" in x for x in f))


class Tree(unittest.TestCase):
    def test_this_tree_is_clean(self):
        self.assertEqual(nca.main(), 0)


if __name__ == "__main__":
    unittest.main()
