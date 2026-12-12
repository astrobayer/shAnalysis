function varargout = poleTideConvert(varargin)
%POLETIDECONVERT Convert C21/S21 between mean-pole (pole tide) conventions.
%
%   G2 = shLowLevel.poleTideConvert(G, From="IERS2010", To="IERS2018") adjusts
%   the C21/S21 coefficients of an shCoefficients object (epoch taken
%   from G) from one mean-pole convention to another. Processing centers
%   remove the (solid + ocean) pole tide using a MEAN POLE MODEL, and
%   the IERS 2010 conventional model (cubic until 2010.0, linear after)
%   differs from the 2018 secular-pole update (linear, adopted for
%   GRACE/GRACE-FO RL06) by up to ~1e-10 in C21/S21 with a strong TREND
%   component - silently mixing conventions between solutions biases
%   C21/S21 trend studies at the mm-EWH level. This function makes the
%   conversion explicit.
%
%   [C2, S2] = shLowLevel.poleTideConvert(C, S, EPOCH, ...) is the raw form on
%   coefficient triangles (only the (3,2) = C21/S21 entries change).
%
%   Mean-pole models [mas], dt = t - 2000:
%     IERS2010  t<2010: xm = 55.974+1.8243 dt+0.18413 dt^2+0.007024 dt^3
%                       ym = 346.346+1.7896 dt-0.10729 dt^2-0.000908 dt^3
%               t>=2010: xm = 23.513+7.6141 dt ; ym = 358.891-0.6287 dt
%     IERS2018  xm = 55.0+1.677 dt ; ym = 320.5+3.460 dt (secular pole)
%   Adjustment (published solution A -> convention B), with
%   dm1 = xmB - xmA, dm2 = ymA - ymB [arcsec]:
%     solid (IERS 2010 sect. 6.4, from eq. 6.22):
%                    dC21 = -1.333e-9 (dm1 + 0.0115 dm2)
%                    dS21 = -1.333e-9 (dm2 - 0.0115 dm1)
%     ocean (IERS 2010 eq. 6.24, Desai 2002):
%                    dC21 = -2.1778e-10 (dm1 - 0.01724 dm2)
%                    dS21 = -1.7232e-10 (dm2 - 0.03365 dm1)
%   The ocean C21 and S21 terms have different constants (OceanCoefC and
%   OceanCoefS). Validated against the IERS 2010 text: the deltas at
%   2005.0 and 2015.0 are pinned from eqs. 6.22/6.24 in
%   testCorrectness/testPoleTideConvert, and tests/oracles/validate_poletide.py
%   checks A->A = 0, A->B = -(B->A) and the dominant-term dS21 trend.
%   Magnitudes 1e-11..1e-10 over 2005-2020.
%
%   Inputs
%     G      (1,1) shCoefficients  solution with a finite epoch, which
%            is the time t of the mean-pole models
%     C, S   (nmax+1 x nmax+1) double  coefficient triangles, nmax >= 2
%     EPOCH  (1,1) double  decimal year of the solution (for a monthly
%            solution its mid-month epoch); the models take it as t, the
%            time scale does not matter at their precision
%
%   Options
%     From (1,1) string = "IERS2010"   convention of the input solution
%     To (1,1) string = "IERS2018"     target convention
%     Mode (1,1) string = "both"       "solid" | "ocean" | "both"
%     SolidCoef (1,1) double = -1.333e-9    solid-tide constant, C21 and S21
%     OceanCoefC (1,1) double = -2.1778e-10 ocean-tide constant of C21
%     OceanCoefS (1,1) double = -1.7232e-10 ocean-tide constant of S21
%   Both call forms are validated by the arguments block of the local
%   function doConvert, so an invalid option or EPOCH raises MATLAB's
%   validation error naming `doConvert`, not poleTideConvert.
%
%   Outputs
%     G2         (1,1) shCoefficients  converted object (object input;
%                                      history appended)
%     C2, S2     (nmax+1 x nmax+1) double  converted triangles (raw input)
%
%   Example
%     g18 = shLowLevel.poleTideConvert(g, From = "IERS2010", To = "IERS2018");
%     dC21 = g18.C(3, 2) - g.C(3, 2)     % ~1e-10 level, trend-like in t
%
%   Error identifiers
%     shLowLevel:poleTideConvert:badSize
%         C and S are not equal-size triangles with nmax >= 2
%     shLowLevel:poleTideConvert:noEpoch
%         the shCoefficients object has no finite epoch; use the
%         (C, S, EPOCH) form
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-10 (v2.7.0).
if nargin >= 1 && isa(varargin{1}, 'shCoefficients')
    g = varargin{1};
    if ~isfinite(g.epoch)
        error('shLowLevel:poleTideConvert:noEpoch', ...
            'Object has no finite epoch; use the (C, S, EPOCH) form.');
    end
    [C2, S2] = doConvert(g.C, g.S, g.epoch, varargin{2:end});
    % mutate through the class API (properties are SetAccess = private);
    % setCoefficient also appends the history entry
    varargout{1} = g.setCoefficient(2, 1, C2(3, 2), S2(3, 2));
else
    [varargout{1:2}] = doConvert(varargin{:});
end
end

function [C2, S2] = doConvert(C, S, epoch, opts)
arguments
    C double
    S double
    epoch (1,1) double {mustBeFinite}
    opts.From (1,1) string {mustBeMember(opts.From, ...
        ["IERS2010", "IERS2018"])} = "IERS2010"
    opts.To (1,1) string {mustBeMember(opts.To, ...
        ["IERS2010", "IERS2018"])} = "IERS2018"
    opts.Mode (1,1) string {mustBeMember(opts.Mode, ...
        ["solid", "ocean", "both"])} = "both"
    opts.SolidCoef (1,1) double = -1.333e-9
    opts.OceanCoefC (1,1) double = -2.1778e-10
    opts.OceanCoefS (1,1) double = -1.7232e-10
end
if size(C, 1) < 3 || ~isequal(size(C), size(S))
    error('shLowLevel:poleTideConvert:badSize', ...
        'C and S must be equal-size triangles with nmax >= 2.');
end
[xmA, ymA] = meanPole(opts.From, epoch);
[xmB, ymB] = meanPole(opts.To, epoch);
dm1 = xmB - xmA;                          % m1A - m1B  [arcsec]
dm2 = ymA - ymB;                          % m2A - m2B  [arcsec]
dC = 0; dS = 0;
if opts.Mode == "solid" || opts.Mode == "both"
    dC = dC + opts.SolidCoef * (dm1 + 0.0115 * dm2);
    dS = dS + opts.SolidCoef * (dm2 - 0.0115 * dm1);
end
if opts.Mode == "ocean" || opts.Mode == "both"
    dC = dC + opts.OceanCoefC * (dm1 - 0.01724 * dm2);
    dS = dS + opts.OceanCoefS * (dm2 - 0.03365 * dm1);
end
C2 = C; S2 = S;
C2(3, 2) = C(3, 2) + dC;
S2(3, 2) = S(3, 2) + dS;
end

function [xm, ym] = meanPole(model, t)
% mean/secular pole [arcsec]
dt = t - 2000.0;
switch model
    case "IERS2010"
        if t < 2010.0
            xm = 55.974 + 1.8243*dt + 0.18413*dt^2 + 0.007024*dt^3;
            ym = 346.346 + 1.7896*dt - 0.10729*dt^2 - 0.000908*dt^3;
        else
            xm = 23.513 + 7.6141*dt;
            ym = 358.891 - 0.6287*dt;
        end
    case "IERS2018"
        xm = 55.0 + 1.677*dt;
        ym = 320.5 + 3.460*dt;
end
xm = xm * 1e-3; ym = ym * 1e-3;           % mas -> arcsec
end
