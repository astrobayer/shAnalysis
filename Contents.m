% shAnalysis - Spherical harmonic analysis toolbox
% Version 14.3.1 (R2026a-compatible) 01-Jan-2027
%
% The line above is what ver('shAnalysis') reports as the product name:
% keep it a SHORT name, not a sentence and not a version string (pinned
% by testVersionMetadataIsConsistent).
%
% Spherical harmonic (Stokes coefficient) analysis for GRACE/GRACE-FO,
% GOCE and static gravity field models: class-based, with time-series
% support, GAX background handling, climatology, and the tvANS
% time-variable anisotropic Wiener filter.
%
% Classes (single point of access)
%   shCoefficients  - One coefficient set: I/O, arithmetic, TN-14 and degree 1,
%                     filters (Gaussian, fan, destripe, DDK, VDK), spectra,
%                     synthesis on the sphere or the ellipsoid, gradients,
%                     deformation, error maps, gfct evaluation, regional
%                     bases.
%   shSeries        - Time series of coefficient sets: mean field, climatology,
%                     GAX restore, low-degree/GIA/pole-tide corrections,
%                     classic and tvANS chains, basin averages with exact
%                     deconvolution, Kalman smoothing, EOFs, leakage
%                     correction, Earth-rotation excitation, gap bridging,
%                     regional bases (RBF, Slepian) for a selectable basin
%                     with Kurtenbach's process model and the regional
%                     Kalman chain in them (a single field becomes a
%                     basis normal equation through g.regionalNEQ).
%   shClimatology   - Bias/trend/annual/semi-annual (+extra periods) model:
%                     evaluate at epochs, extract components with 1-sigma
%                     significance, amplitude/phase maps.
%
% Quick start
%   shLowLevel.downloadData("itsg", 2004:2010);       % into the data pool
%   shLowLevel.downloadData("gax");
%   ts  = shSeries.fromFolder(shLowLevel.dataLocation("SeriesFolder"));
%   gad = fullfile(shLowLevel.dataFolder(), "series", "GAX", ...
%       ["01_GRACE_GFZ_GFZ_Release_06", "01_GRACE_GFZ_GFZ_Release_06.3__GFO_"], "GAD");
%   ts  = ts.restore(shSeries.fromFolder(gad));       % add background
%   dts = ts - ts.mean;                               % anomalies
%   [clim, resid] = dts.climatology;                  % seasonal model
%   tsA = dts.destripe(MinOrder=6).gaussian(300);     % classic chain
%   [tsF, op] = dts.filter("tvANS");                  % optimal chain
%   B   = dts.basinKernel(shLowLevel.readBasin("Elbe"));   % a GravIS basin
%   avg = tsF.basinAverage(B, Deconvolve=true, Op=op);
%
% Setup
%   setup_shAnalysis  - one call does the whole installation: saved path,
%                     docs, and the data catalogue - for every product,
%                     whether it is in the data pool and where it goes
%                     (docs/DATA_POOL.md); it downloads nothing. DryRun=
%                     shows the plan. shLowLevel.dataPool is the pool root.
%   shLowLevel.downloadData - downloads or updates ITSG, ICGEM series,
%                     TN-13/14, DDK, GAX, GravIS, Love numbers and CSR
%                     mascons into the pool, when called; "all" takes
%                     every one. Files stay as downloaded (an ICGEM
%                     series as its .zip).
%   shLowLevel.seriesFiles - the files of a series folder, the members of
%                     its archives included (extracted to the pool's
%                     cache): what shSeries.read/fromFolder list.
%   shLowLevel.optionSet - the options of every function and method:
%                     their table ("-doc"), a completed, checked and
%                     stamped set; one engine for all (v14.0.0).
%
% Internals (package +shLowLevel, stable but not the primary API)
%   The numerical layer the classes delegate to: Legendre recursions and
%   caches, synthesis and analysis operators, filters (Gaussian, fan,
%   destripe, DDK, VDK, tvANS), leakage and basin machinery, low-degree
%   corrections (TN-13/TN-14, degree-1, GIA, pole tide), the Kalman/VAR
%   lane, readers and writers, and the plotting helpers. Every entity is
%   listed with its full signature in html/apiReference.html; the in-file
%   help block of each function is the authority.
%
%   Entry points that see the most direct use:
%     shLowLevel.legendreALF, shLowLevel.legendreCached,
%     shLowLevel.shSynthesis, shLowLevel.shAnalysisGrid,
%     shLowLevel.synthesisPoints, shLowLevel.shSynthesisGradient,
%     shLowLevel.kernelFactors, shLowLevel.shIndex,
%     shLowLevel.tvANSFilter, shLowLevel.applyDDK,
%     shLowLevel.leakageCorrect, shLowLevel.basinDeconvolve,
%     shLowLevel.kalmanFilter, shLowLevel.readLoveNumbers,
%     shLowLevel.shReadGFC, shLowLevel.writeGFC, shLowLevel.writeGrid,
%     shLowLevel.writeSINEX.
%
% Tests and documentation
%   setup_shAnalysis    - the setup: path (saved), help index, and where
%                         to get the data (it downloads and stores nothing).
%   runTest_shAnalysis  - the tests: "fast" (default; no data pool) or
%                         "deep" (adds the realdata and speed tiers).
%   doc shAnalysis  - HTML overview (html/ subfolder on the path).
%   Workflow guide  - the narrative guide (PDF), attached to every GitHub
%                     release; tools/dev/make_guide.py builds it into docs/.
%
% Release history
%   CHANGELOG.md is the authority and the only place a release is
%   described. This file used to repeat it: 74 "New in v..." sections,
%   out of chronological order, printed in full by `help shAnalysis`.
%   They were moved to CHANGELOG.md in v3.33.1 - nothing was lost; the
%   six versions that existed only here (v2.1 to v2.4.2) were written
%   into the changelog in the same commit.
%
% Backward compatibility
%   NONE. v3.0.0 removed the compatibility layer and the v1 legacy suite
%   for good. The v1 function names live on inside the package: call
%   shLowLevel.shReadGFC, shLowLevel.shSynthesis, shLowLevel.shDestripe
%   etc., or use the classes.
%
% Claude (Fable 5), 2026-08-07 (v2.1 through v2.4.1 same day);
%   v3.1.1 documentation sync 2026-08-11 by Claude (Opus 5);
%   release history moved to CHANGELOG.md 2026-09-08 by Claude (Opus 5).
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).
