# CLAUDE.md — shAnalysis

**`HANDOVER.md` is the single point of truth** (what the toolbox is, the conventions of §2,
the session protocol of §3, findings, work packages, decisions and the verification board);
this file points, it does not restate. Where they disagree, `HANDOVER.md` is right.
`docs/dev/RECORD.md` is the append-only history behind it, `CHANGELOG.md` what changed per
version, `docs/DATA_POOL.md` the data convention and this toolbox's products.

## Commands

```matlab
setup_shAnalysis(Save = false, Docs = false)               % THE setup, this session only
runTest_shAnalysis                                         % THE test entry point: fast tier
runTest_shAnalysis("deep", DataPool = "E:/DATAPOOL")       % plus realdata and speed
```

```bash
python3 tools/help_audit.py && python3 tools/doc_sync_audit.py   # and the rest of HANDOVER §3.4
python3 tools/dev/count_tests.py                                  # predict the test count
python3 tools/dev/api_extract.py && python3 tools/dev/make_apiref.py \
  && python3 tools/dev/make_refpages.py && python3 tools/dev/make_demos.py   # regenerate the docs
for t in tools/tests/test_*.py; do python3 $t; done              # the gates' own tests
```

## Layout

The common layout of every astrobayer toolbox (ci-admin `docs/REPO_LAYOUT.md`):

```
shCoefficients.m  shSeries.m  shClimatology.m   the classes (at the root by design)
+shLowLevel/        numerical internals; private/ helpers
setup_shAnalysis.m  runTest_shAnalysis.m  demo_shAnalysis.m  Contents.m  demos.xml  info.xml
README.md  CHANGELOG.md  HANDOVER.md  CLAUDE.md  LICENSE  THIRD_PARTY_NOTICES.md  CITATION.cff
data/gravis/        frozen GravIS correction tables
docs/               DATA_POOL.md, apiExamples.json; src/guide_assets; dev/ (RECORD.md, reviews)
html/               doc pages; html/ref/ one generated page per entity
tests/              the five suites and helpers; data/excerpts; oracles/ (validate_*.py)
tools/              CI gates; tools/dev/ generators and repository checks; tools/tests/
```

## Rules a session breaks first

- Declare the tier (A: MATLAB reachable; B: static + Python) in the first line.
- Every gate of HANDOVER §3.4 at zero findings before a push; predict the test count.
- Never widen a tolerance to pass. Public repository: no data beyond the committed
  excerpts, no credentials. Matthias alone merges.
