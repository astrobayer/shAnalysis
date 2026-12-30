#!/usr/bin/env python3
"""Unit tests for tools/dev/count_tests.py.

The tool exists because two hand counts were wrong the same way. These
tests pin the three things the grep got wrong: the script-based entry
point is not a test, bench* methods are, and a parameterised method runs
once per parameter value.

Run: python3 tools/tests/test_count_tests.py

Developed by Matthias Weigelt with the help of Claude (Opus 5), 2026-09-08.
"""
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(
    os.path.abspath(__file__))), "dev"))
import count_tests as ct  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(
    os.path.abspath(__file__))))

SCRIPT_SUITE = """\
function tests = testThing
tests = functiontests(localfunctions);
end

function testOne(tc)
end

function testTwo(tc)
end
"""

CLASS_SUITE = """\
classdef testPerf < matlab.unittest.TestCase
properties (TestParameter)
    nmaxP = struct('n60', 60, 'n120', 120);
end
methods (Test)
    function benchThing(tc, nmaxP)
    end
    function testPlain(tc)
    end
end
end
"""


class TestCounting(unittest.TestCase):
    def count(self, name, src):
        d = tempfile.mkdtemp()
        p = os.path.join(d, name)
        with open(p, "w", encoding="utf-8") as fh:
            fh.write(src)
        return ct.count_file(p)

    def test_entry_point_is_not_a_test(self):
        c = self.count("testThing.m", SCRIPT_SUITE)
        self.assertEqual(c["methods"], 2)
        self.assertTrue(c["entry"])

    def test_bench_methods_count(self):
        c = self.count("testPerf.m", CLASS_SUITE)
        self.assertEqual(c["methods"], 2)

    def test_parameterised_method_runs_once_per_value(self):
        c = self.count("testPerf.m", CLASS_SUITE)
        self.assertEqual(c["params"], {"nmaxP": 2})
        self.assertEqual(c["runs"], 3)      # benchThing x2 + testPlain

    def test_a_char_valued_parameter_counts_its_fields_not_its_literals(self):
        """The v5.0.2 regression: values that are char vectors.

        The old rule counted every quoted word followed by a comma, so a
        parameter whose VALUES are also quoted counted roughly twice.
        testPerformance's budgetCase read 19 where the runner runs 10 -
        which --executed would have caught only on the runner, a full CI
        round later (A16 again).
        """
        src = CLASS_SUITE.replace(
            "    nmaxP = struct('n60', 60, 'n120', 120);",
            "    nmaxP = struct('n60', 60, 'n120', 120);\n"
            "    caseP = struct( ...\n"
            "        'alpha', 'alpha', ...\n"
            "        'beta',  'beta', ...\n"
            "        'gamma', 'gamma');").replace(
            "    function testPlain(tc)",
            "    function testCase(tc, caseP)\n    end\n"
            "    function testPlain(tc)")
        c = self.count("testPerf.m", src)
        self.assertEqual(c["params"]["caseP"], 3)
        self.assertEqual(c["params"]["nmaxP"], 2)
        self.assertEqual(c["runs"], 2 + 3 + 1)

    def test_a_nested_call_in_a_value_is_not_a_field(self):
        # struct('a', string(datetime('now','Format','x')), 'b', 2) is two
        # fields; the shared splitter skips anything below depth 0
        src = CLASS_SUITE.replace(
            "    nmaxP = struct('n60', 60, 'n120', 120);",
            "    nmaxP = struct('n60', func('x', 'y'), 'n120', 120);")
        c = self.count("testPerf.m", src)
        self.assertEqual(c["params"]["nmaxP"], 2)

    def test_unparameterised_runs_equal_methods(self):
        c = self.count("testThing.m", SCRIPT_SUITE)
        self.assertEqual(c["runs"], c["methods"])


EXPECTED_RUNS = 752          # 14.3.0: 749 + testWriteSINEXHasTheLayoutOfITSG, testWriteSINEXRoundTrip, testWriteSINEXRefusesBrokenEquations (Correctness); 14.1.0: 737 + tOptionsConformance 3 (R8) + tLogbook 7 (the carried logbook); 14.0.0: 689 + tOptionsEngine 42 + tOptionsConformance 6 (the carried suites of the options standard); 13.0.0: 686 + testReadersTakeAbsolutePathsOnly, testDownloadDataNeedsADataPool, testRunTestIsTheOneTestEntryPoint (Contract); 12.3.2: 684 + testEveryTierPrefixMatchesATest, testSharedStateWritersRunSerially (Contract); 12.3.1: 683 + testDownloadCheckICGEMWholeCatalogue (Robustness); 12.3.0: 680 + testDownloadCheckFixedNames, testDownloadCheckICGEMSeries, testDownloadCheckITSGFolders (Robustness); 12.2.1: 679 + testDownloadICGEMSeriesByName (Robustness); 12.2.0: 677 - testDownloadGAXFromAFileList + testDownloadGAXPerReleaseSeries, testDownloadICGEMSeriesUpdateNew, testSeriesFilesSingleFileWinsOverMember (Robustness); 12.1.0: 676 + testDownloadITSGProducts (Robustness); 12.0.0: 674 + testFromFolderReadsSeveralFoldersFirstWins (Contract) + testDownloadITSGIntoTheServerLayout (Robustness); 11.0.0: 659 + 15 testContract testV11* (removed names: physics 7, data 2, classes 5; gridHandover badMeta 1); 10.7.0: 647 + 12 testU107* (C-018 4, C-019 5, C-021 3); 10.6.1: 646 + testKalmanChainFilterOnlyStoresAnyWay; WP28: 617 + 29 testContract testWP28* (misc 7, series 8 + 1 integration, chains 6, valid 7); WP27: 594 + 23 testContract testWP27* (opts 9, fields 8, classes 6)
                             # WP21: 577 + 11 testCorrectness (21a-21e 1 each,
                             #   21f 1, Low N 5)
                             # WP20: 553 + 24 (16 testContract: 20a 9, 20b 5,
                             #   20c 2; 7 testCorrectness: 20a 2, 20b 2, 20c 2,
                             #   20d 1; 1 testRobustness: 20c, realdata)
                             # WP19: 541 + 12 (6 testCorrectness, 3 testContract,
                             #   2 testRobustness, 1 testPerformance)
                             # WP18: 530 + 11 testCorrectness (18a 2, 18b 1, 18c 1,
                             #   18d 4, 18e 2, 18f 1)
                             # WP17: 525 + 2 testCorrectness (17a, 17d) + 3 testContract
                             #   (17d RNG, 17c two tide-system tests)
                             # WP16: 515 + 1 (16a) + 4 (16d) + 5 (16e)
                             # v9.3.0: 514 + testSeriesFilesReadsArchivesAsDownloaded
                             #   (1 robustness), offline on a temporary pool
                             # v9.2.0: 510 + GravIS, Love numbers, mascons,
                             #   "all" (4 robustness), offline on local mirrors
                             # v9.1.0: 503 + the downloadData tests (6 robustness,
                             #   1 contract), all offline on local mirrors
                             # v8.0.0: 521 - 21 network tests + the GROOPS,
                             #   full-file DDK and catalogue-vs-DATA_POOL tests
                             # v7.0.0: 520 + testSetupPutsTheTestDataInThePool
                             # v6.2.0: 510 + the two leakage-operator tests (WP10)
                             # v6.1.2: 509 + the captured-shAnalysisGrid test (WP10)
                             # v6.0.0: 497 + the data-pool resolution and TN-folder tests
                             # (5 correctness, 4 contract, 2 robustness)



class TestRepository(unittest.TestCase):
    def test_this_repository_counts(self):
        """The tripwire: bump EXPECTED_RUNS with any test added or removed.

        It is deliberately an absolute number - the whole point of A16 is
        that the prediction is checked against what the runner executed.
        """
        tests = os.path.join(ROOT, "tests")
        total = sum(ct.count_file(os.path.join(tests, f))["runs"]
                    for f in os.listdir(tests)
                    if (f.startswith("test") or f.startswith("tOptions")
                        or f.startswith("tLogbook")) and f.endswith(".m"))
        self.assertEqual(total, EXPECTED_RUNS)

    def test_mismatch_is_a_finding(self):
        self.assertEqual(ct.main(["--executed", "1"]), 1)

    def test_match_is_not(self):
        # one authority for the number, even inside this file
        self.assertEqual(ct.main(["--executed", str(EXPECTED_RUNS)]), 0)


if __name__ == "__main__":
    unittest.main(verbosity=2)
