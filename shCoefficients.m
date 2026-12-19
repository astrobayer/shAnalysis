classdef shCoefficients
%SHCOEFFICIENTS Spherical harmonic (Stokes) coefficient set - single epoch.
%
%   The single point of access for one gravity field: a GRACE/GRACE-FO
%   monthly solution (GSM), a dealiasing product (GAA/GAB/GAC/GAD), a
%   static model, or any derived field (difference, filtered, climatology
%   component). Immutable value class: every operation returns a NEW
%   object and appends to .history (full provenance).
%
%   Construction
%     g  = shCoefficients.read('GSM-2_2024032-2024060_....gfc');  % gfc/gfct/.gz
%     g  = shCoefficients(C, S, GM=3.986e14, R=6.378e6, Epoch=2024.12);
%     g  = shCoefficients.fromVec(x, idx, like);
%
%   Typical chain
%     d  = gB - gA;                              % monthly change
%     d2 = d.destripe(MinOrder=6).gaussian(300); % fluent filtering
%     [grid, lat, lon] = d2.synthesis(-90:90, 0:359, Quantity="ewh", kn=kn);
%     spec = d.degreeRMS;  N0 = d.crossover;  d.spectrum;  d.triangle;
%
%   GAX handling: productType is parsed from the L2 filename (GSM/GAA/
%   GAB/GAC/GAD); g + gad restores the background product, with epoch
%   matching enforced.
%
%   Properties (read-only)
%     C, S           (nmax+1)x(nmax+1) double  fully normalized coefficients
%     sigmaC, sigmaS same layout or []          formal errors
%     GM             (1,1) double  [m^3/s^2]
%     R              (1,1) double  [m]
%     nmax           (1,1) double  (dependent, from size(C))
%     epoch          (1,1) double  decimal year; for a monthly solution the
%                    mid-point of its span (read takes it from the file
%                    name); NaN if unknown/mixed
%     productType    (1,1) string  "GSM"|"GAA".."GAD"|"static"|"difference"|...
%     tideSystem     (1,1) string  from the file header, "unknown" otherwise;
%                    plus and minus refuse two different stated systems
%     name           (1,1) string
%     header         struct        raw header key:value pairs
%     variableTerms  struct array  gfct time-variable terms (see evalAt)
%     history        string column provenance log
%
%   See also shSeries, shClimatology.
%
%   Claude (Fable 5), 2026-08-07.
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).

properties (SetAccess = private)
    C double
    S double
    sigmaC double = []
    sigmaS double = []
    GM (1,1) double = 3.986004415e14
    R (1,1) double = 6378136.3
    epoch (1,1) double = NaN
    productType (1,1) string = "unknown"
    tideSystem (1,1) string = "unknown"
    name (1,1) string = ""
    header struct = struct()
    variableTerms = []
    history string = string.empty(0,1)
end

properties (Dependent)
    nmax
end

methods
    function obj = set.history(obj, h)
        % normalize to a string column: scalar-seeded (end+1) growth
        % otherwise produces rows and breaks vertcat chains (v2.2 fix)
        h = string(h);                       % chars -> scalar string first
        obj.history = h(:);
    end

    function obj = shCoefficients(varargin)
        %SHCOEFFICIENTS Construct from coefficient matrices.
        %
        %   Inputs
        %     C  (nmax+1 x nmax+1) double  cosine coefficients, C(n+1, m+1) layout
        %     S  (nmax+1 x nmax+1) double  sine coefficients, same layout (S(:,1) = 0)
        %   Outputs
        %     obj        (1 x 1) shCoefficients   immutable coefficient set with GM, R, epoch, sigmas, history
        %
        %   Options
        %     SigmaC ([])  formal 1-sigma of the cosine coefficients, same
        %         layout as C ([]: none attached)
        %     SigmaS ([])  formal 1-sigma of the sine coefficients
        %     GM (3.986004415e14)  gravitational constant times mass
        %         [m^3/s^2] the coefficients refer to (overridable default)
        %     R (6378136.3)  reference radius [m] the coefficients refer to
        %     Epoch (NaN)  decimal year of the solution; required by every
        %         epoch-matched operation (applyTN14, addDegree1, restore)
        %     ProductType ("unknown")  provider product code, e.g. "GSM",
        %         "GAD", "GAA" - arithmetic uses it to catch mixing levels
        %     TideSystem ("unknown")  "tide_free" | "zero_tide" |
        %         "mean_tide" | "unknown"; carried through and written back
        %         out, never converted silently
        %     Name ("")  model label used in displays and plot titles
        %     Header (struct())  parsed gfc header fields, kept verbatim so
        %         writeGFC can round-trip them
        %     VariableTerms ([])  ICGEM 2.0 gfct terms (trend/periodic per
        %         coefficient) evaluated by evalAt
        %     History (string.empty(0,1))  initial processing history; every
        %         operation appends one line
        %
        %   Error identifiers
        %     shCoefficients:shCoefficients:badInput
        %         C and S are not square matrices of equal size, or SigmaC=/SigmaS=
        %         do not match the size of C/S
        %
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs, leading] = shLowLevel.internal.optionsEntry( ...
            "shCoefficients", ["SigmaC" "SigmaS" "Header" "VariableTerms" "History"], varargin, 2);
        [C, S] = leadingArguments_shCoefficients(leading{:});
        data = dataArguments_shCoefficients(dataPairs{:});
        if ~isequal(size(C), size(S)) || size(C,1) ~= size(C,2)
            error('shCoefficients:shCoefficients:badInput', ...
                'C and S must be square matrices of equal size.');
        end
        if ~isempty(data.SigmaC) && ~isequal(size(data.SigmaC), size(C))
            error('shCoefficients:shCoefficients:badInput', 'sigmaC must match size(C).');
        end
        if ~isempty(data.SigmaS) && ~isequal(size(data.SigmaS), size(S))
            error('shCoefficients:shCoefficients:badInput', 'sigmaS must match size(S).');
        end
        obj.C = C; obj.S = S;
        obj.sigmaC = data.SigmaC; obj.sigmaS = data.SigmaS;
        obj.GM = opts.GM; obj.R = opts.R;
        obj.epoch = opts.Epoch;
        obj.productType = opts.ProductType;
        obj.tideSystem = opts.TideSystem;
        obj.name = opts.Name;
        obj.header = data.Header;
        obj.variableTerms = data.VariableTerms;
        obj.history = data.History;
        if isempty(obj.history)
            obj.history = sprintf("created (Nmax=%d)", obj.nmax);
        end
    end

    function n = get.nmax(obj)
        n = size(obj.C, 1) - 1;
    end

    % ---------------------------------------------------------- arithmetic
    function out = plus(a, b)
        %PLUS Coefficient addition (e.g. GSM + GAD background restore).
        %
        %   Inputs
        %     a  (1,1) shCoefficients  left operand
        %     b  (1,1) shCoefficients  right operand (same nmax and GM/R)
        %   Outputs
        %     out        (1 x 1) shCoefficients   sum; epochs must match;
        %                sigmas RSS when BOTH operands carry them, [] when
        %                either has none
        %
        %   Error identifiers
        %     shCoefficients:operands:badInput
        %         the other operand is not an shCoefficients. The `operands`
%         segment marks a check shared by the binary operators, so it
%         stays stable if the private helper behind it is renamed
        %     shCoefficients:operands:constantsMismatch
        %         the operands differ in GM by more than 1e-12 or in R by
        %         more than 1e-9, relative - convert first with
        %         toReference(GM=..., R=...)
        %     shCoefficients:operands:epochMismatch
        %         the operand epochs differ by more than 0.02 yr.
        %         minus does NOT raise this: a difference has no single epoch, so it
        %         sets epoch = NaN instead of checking
        %     shCoefficients:operands:sizeMismatch
        %         the operands differ in nmax - truncate first
        %     shCoefficients:operands:tideMismatch
        %         both operands state a tide system ("tide_free",
        %         "zero_tide", "mean_tide") and they differ: their C20
        %         differ by the permanent tide (IERS 2010 eq. 6.13, 4.2e-9),
        %         which no subtraction removes. Nothing is converted. An
        %         operand whose tideSystem is "unknown" or "" passes; the
        %         result keeps the left operand's tideSystem
        %
        [a, b] = shCoefficients.checkPair(a, b, 'plus');
        shCoefficients.checkEpochs(a, b, 0.02, 'plus');
        out = a.combine(b, +1, ...
            shCoefficients.combinedType(a.productType, b.productType, '+'));
    end

    function out = minus(a, b)
        %MINUS Coefficient difference (e.g. monthly change gB - gA).
        %
        %   Inputs
        %     a  (1,1) shCoefficients  left operand
        %     b  (1,1) shCoefficients  right operand (same nmax and GM/R)
        %   Outputs
        %     out        (1 x 1) shCoefficients   difference; sigmas RSS
        %                when BOTH operands carry them, [] when either
        %                has none
        %
        %   Error identifiers
        %     shCoefficients:operands:badInput
        %         the other operand is not an shCoefficients. The `operands`
%         segment marks a check shared by the binary operators, so it
%         stays stable if the private helper behind it is renamed
        %     shCoefficients:operands:constantsMismatch
        %         the operands differ in GM by more than 1e-12 or in R by
        %         more than 1e-9, relative - convert first with
        %         toReference(GM=..., R=...)
        %     shCoefficients:operands:sizeMismatch
        %         the operands differ in nmax - truncate first
        %     shCoefficients:operands:tideMismatch
        %         both operands state a tide system ("tide_free",
        %         "zero_tide", "mean_tide") and they differ: their C20
        %         differ by the permanent tide (IERS 2010 eq. 6.13, 4.2e-9),
        %         which no subtraction removes. Nothing is converted. An
        %         operand whose tideSystem is "unknown" or "" passes; the
        %         result keeps the left operand's tideSystem
        %
        [a, b] = shCoefficients.checkPair(a, b, 'minus');
        out = a.combine(b, -1, "difference");
        out.epoch = NaN;
        out.history(end) = sprintf("difference: (%s|%.4f) - (%s|%.4f)", ...
            a.name, a.epoch, b.name, b.epoch);
    end

    function out = uminus(a)
        %UMINUS Unary minus: negate all coefficients.
        %
        %   Inputs
        %     a  (1,1) shCoefficients  left operand
        %   Outputs
        %     out        (1 x 1) shCoefficients   negated coefficients (sigmas kept)
        %
        out = a; out.C = -a.C; out.S = -a.S;
        out.history(end+1) = "negated";
    end

    function out = mtimes(a, b)
        %MTIMES Scalar scaling.
        %
        %   Inputs
        %     b  (1,1) double or shCoefficients  scalar factor (either side) - fields cannot be multiplied
        %   Outputs
        %     out        (1 x 1) shCoefficients   scalar-scaled; sigmas scale by |a|
        %
        %   Error identifiers
        %     shCoefficients:mtimes:badInput
        %         mtimes takes a scalar on one side and an shCoefficients on the
        %         other; two coefficient fields cannot be multiplied
        %
        if isa(a, 'shCoefficients') && isnumeric(b) && isscalar(b)
            out = a; f = b;
        elseif isa(b, 'shCoefficients') && isnumeric(a) && isscalar(a)
            out = b; f = a;
        else
            error('shCoefficients:mtimes:badInput', ...
                'mtimes supports scalar * shCoefficients only.');
        end
        out.C = out.C * f; out.S = out.S * f;
        if ~isempty(out.sigmaC), out.sigmaC = out.sigmaC * abs(f); end
        if ~isempty(out.sigmaS), out.sigmaS = out.sigmaS * abs(f); end
        out.history(end+1) = sprintf("scaled by %.6g", f);
    end

    function [rep, h] = compare(obj, other, varargin)
        %COMPARE Full comparison against another solution (v2.6.0).
        %   REP = g.compare(G2, ...) delegates to shLowLevel.compareSolutions
        %   with OBJ as the first solution; the options are that function's
        %   and are forwarded only when given, so its defaults apply
        %   (Plot=true opens a new figure with the four panels).
        %
        %   Inputs
        %     other  (1,1) shCoefficients  solution to compare against OBJ
        %
        %   Options
        %     LatDeg, LonDeg (lane default)  the comparison grid [deg]
        %     Quantity (lane default)  the synthesised quantity
        %     kn (lane default)    load Love numbers k'_n, for "ewh" etc.
        %     Mask (lane default)  region restriction on the grid
        %     Names (lane default)  the two solutions' labels
        %     Plot (lane default)  true opens a new figure
        %
        %   Outputs
        %     rep        (1,1) struct   as returned by
        %                shLowLevel.compareSolutions, which documents
        %                every field
        %     h          (1 x 1) graphics handle   figure (Plot = true)
        %
        arguments
            obj
            other
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shCoefficients_compare", ...
            ["LatDeg" "LonDeg" "Quantity" "kn" "Mask" "Names" "Plot"], varargin);
        data = dataArguments_shCoefficients_compare(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);   % handed on with the options
        end
        args = namedargs2cell(rmfield(opts, "meta"));
        [rep, h] = shLowLevel.compareSolutions(obj, other, args{:});
    end

    function out = times(a, b)
        %TIMES Elementwise scaling .* (scalar or triangle matrix).
        %   W .* G scales every coefficient by the matching entry of the
        %   (nmax+1 x nmax+1) matrix W (per-coefficient weighting or
        %   tapering); a scalar factor delegates to mtimes. Sigmas scale
        %   by |factor| elementwise (v2.5.1).
        %
        %   Inputs
        %     b  (1,1) shCoefficients or double array  elementwise factor
        %   Outputs
        %     out        (1 x 1) shCoefficients   elementwise-scaled coefficients
        %
        %   Error identifiers
        %     shCoefficients:times:badInput
        %         times takes a numeric factor and an shCoefficients, and the factor
        %         must be scalar or the size of C
        %
        if isa(a, 'shCoefficients') && isnumeric(b)
            out = a; f = b;
        elseif isa(b, 'shCoefficients') && isnumeric(a)
            out = b; f = a;
        else
            error('shCoefficients:times:badInput', ...
                'times supports numeric .* shCoefficients only.');
        end
        if isscalar(f)
            out = mtimes(out, f);
            return
        end
        if ~isequal(size(f), size(out.C))
            error('shCoefficients:times:badInput', ...
                'times factor must be scalar or %d x %d.', ...
                size(out.C, 1), size(out.C, 2));
        end
        out.C = f .* out.C; out.S = f .* out.S;
        if ~isempty(out.sigmaC), out.sigmaC = abs(f) .* out.sigmaC; end
        if ~isempty(out.sigmaS), out.sigmaS = abs(f) .* out.sigmaS; end
        out.history(end+1) = "elementwise scaled";
    end

    % ------------------------------------------------------------ editing
    function out = truncate(obj, nmaxNew)
        %TRUNCATE Reduce the maximum degree.
        %
        %   Inputs
        %     nmaxNew  (1,1) double  new maximum degree (must not exceed the current nmax)
        %   Outputs
        %     out        (1 x 1) shCoefficients   truncated to the new nmax
        %
        %   Error identifiers
        %     shCoefficients:truncate:badTruncation
        %         the requested nmax exceeds the field's own - truncate cannot invent
        %         degrees
        %
        arguments
            obj
            nmaxNew (1,1) double {mustBeInteger, mustBeNonnegative}
        end
        if nmaxNew > obj.nmax
            error('shCoefficients:truncate:badTruncation', ...
                'Requested nmax %d exceeds available %d.', nmaxNew, obj.nmax);
        end
        out = obj;
        k = nmaxNew + 1;
        out.C = obj.C(1:k, 1:k); out.S = obj.S(1:k, 1:k);
        if ~isempty(obj.sigmaC), out.sigmaC = obj.sigmaC(1:k, 1:k); end
        if ~isempty(obj.sigmaS), out.sigmaS = obj.sigmaS(1:k, 1:k); end
        out.history(end+1) = sprintf("truncated to nmax=%d", nmaxNew);
    end

    function out = setCoefficient(obj, n, m, Cval, varargin)
        %SETCOEFFICIENT Replace a single (n,m) coefficient pair.
        %
        %   Inputs
        %     n     (1,1) double  degree
        %     m     (1,1) double  order
        %     Cval  (1,1) double  new C(n+1, m+1) value
        %     Sval  (1,1) double  new S(n+1, m+1) value (NaN keeps the current one)
        %   Outputs
        %     out        (1 x 1) shCoefficients   copy with C/S(n+1, m+1) replaced
        %
        %   Options
        %     SigmaC (NaN)  formal 1-sigma for the coefficient being set
        %         (NaN leaves the existing sigma untouched)
        %     SigmaS (NaN)  same for the sine coefficient
        %
        %   Error identifiers
        %     shCoefficients:setCoefficient:badIndex
        %         (n,m) lies outside the triangle: n > nmax, or m > n
        %
        arguments
            obj
            n (1,1) double {mustBeInteger, mustBeNonnegative}
            m (1,1) double {mustBeInteger, mustBeNonnegative}
            Cval (1,1) double
        end
        arguments (Repeating)
            varargin
        end
        [~, dataPairs, leading] = shLowLevel.internal.optionsEntry( ...
            "shCoefficients_setCoefficient", ["SigmaC" "SigmaS"], varargin, 1);
        Sval = leadingArguments_shCoefficients_setCoefficient(leading{:});
        data = dataArguments_shCoefficients_setCoefficient(dataPairs{:});
        if n > obj.nmax || m > n
            error('shCoefficients:setCoefficient:badIndex', ...
                'Invalid (n,m) = (%d,%d) for nmax=%d.', n, m, obj.nmax);
        end
        out = obj;
        out.C(n+1, m+1) = Cval;
        if ~isnan(Sval), out.S(n+1, m+1) = Sval; end
        if ~isnan(data.SigmaC) || ~isnan(data.SigmaS)
            % writing either sigma initializes BOTH stacks full-size:
            % sigmas are paired throughout the toolbox and a partially
            % sigma'd object would break shSeries stacking (v2.5.1)
            if isempty(out.sigmaC), out.sigmaC = nan(obj.nmax + 1); end
            if isempty(out.sigmaS), out.sigmaS = nan(obj.nmax + 1); end
        end
        if ~isnan(data.SigmaC), out.sigmaC(n+1, m+1) = data.SigmaC; end
        if ~isnan(data.SigmaS), out.sigmaS(n+1, m+1) = data.SigmaS; end
        out.history(end+1) = sprintf("set C/S(%d,%d)", n, m);
    end

    function out = applyTN14(obj, tn, varargin)
        %APPLYTN14 Replace C20 (and C30 where provided) from a TN-14 table.
        %   OUT = obj.applyTN14(TN) with TN from shLowLevel.readTN14 (or a
        %   filename). Requires a finite obj.epoch; the nearest TN epoch
        %   within Tolerance is used.
        %
        %   Inputs
        %     tn  (1,1) struct | string  the TN-14 table as returned by
        %         shLowLevel.readTN14, or the name of a TN-14 file. Its
        %         field epochs is read. Removed in 11.0.0: the fallback to
        %         epoch; a struct with only that fails with MATLAB's
        %         unknown-field error
        %   Outputs
        %     out        (1 x 1) shCoefficients   C20 (and C30 when available) replaced by
        %                the SLR values, sigmas updated
        %
        %   Options
        %     Tolerance (0.05) double  maximum |epoch difference| [yr] accepted
        %         when matching a table entry to this epoch
        %     ReplaceC30 ("auto") string  "auto" replaces C30 when the table
        %         has a non-NaN C30 for that month, "always"/"never" force the
        %         choice; with obj.nmax < 3 the C30 step is skipped silently,
        %         whatever the choice
        %
        %   Error identifiers
        %     shCoefficients:applyTN14:epochNotInTable
        %         no TN-14 entry lies within Tolerance of the object's epoch
        %     shCoefficients:applyTN14:noC30
        %         ReplaceC30="always" was asked for but TN-14 carries no C30 for
        %         that month
        %     shCoefficients:applyTN14:noEpoch
        %         the object has no finite epoch; set one through read or the
        %         constructor
        %
        arguments
            obj
            tn
        end
        arguments (Repeating)
            varargin
        end
        opts = shLowLevel.internal.optionsEntry("shCoefficients_applyTN14", string.empty, varargin);
        if ischar(tn) || isstring(tn), tn = shLowLevel.readTN14(tn); end
        if ~isfinite(obj.epoch)
            error('shCoefficients:applyTN14:noEpoch', ...
                'applyTN14 requires a finite epoch (set via read/constructor).');
        end
        tnEpochs = tn.epochs;
        [dmin, k] = min(abs(tnEpochs - obj.epoch));
        if dmin > opts.Tolerance
            error('shCoefficients:applyTN14:epochNotInTable', ...
                'No TN-14 entry within %.3f yr of epoch %.4f.', ...
                opts.Tolerance, obj.epoch);
        end
        out = obj.setCoefficient(2, 0, tn.C20(k), NaN, SigmaC = tn.sigmaC20(k));
        did = "C20";
        wantC30 = (opts.ReplaceC30 == "always") || ...
                  (opts.ReplaceC30 == "auto" && ~isnan(tn.C30(k)));
        if wantC30 && obj.nmax >= 3
            if isnan(tn.C30(k))
                error('shCoefficients:applyTN14:noC30', ...
                    'ReplaceC30="always" but TN-14 has no C30 for this month.');
            end
            out = out.setCoefficient(3, 0, tn.C30(k), NaN, SigmaC = tn.sigmaC30(k));
            did = did + "+C30";
        end
        out.history(end) = sprintf("TN-14 %s replaced (table epoch %.4f)", ...
            did, tnEpochs(k));
    end

    function out = addDegree1(obj, tn, varargin)
        %ADDDEGREE1 Insert TN-13 geocenter (degree-1) coefficients.
        %   OUT = obj.addDegree1(TN) with TN from shLowLevel.readTN13 (or a
        %   filename) sets C10, C11, S11 (with their sigmas) from the
        %   TN-13 record nearest to obj.epoch (within Tolerance). Without
        %   degree 1, EWH/mass grids are systematically biased - this
        %   completes the standard GSM + TN-14 + TN-13 processing chain.
        %
        %   Inputs
        %     tn  (1,1) struct | string  the TN-13 table as returned by
        %         shLowLevel.readTN13 (or shLowLevel.estimateDegree1), or
        %         the name of a TN-13 file. Its fields epochs, sigmaC10,
        %         sigmaC11 and sigmaS11 are read. Removed in 11.0.0: the
        %         fallback to epoch, sigC10, sigC11 and sigS11; a struct
        %         with only those fails with MATLAB's unknown-field error
        %   Outputs
        %     out        (1 x 1) shCoefficients   degree-1 row set from the TN-13 record
        %                nearest to obj.epoch
        %
        %   Options
        %     Tolerance (0.05) double  maximum |epoch difference| [yr] accepted
        %         when matching a table entry to this epoch
        %
        %   Error identifiers
        %     shCoefficients:addDegree1:badIndex
        %         the model has nmax < 1 and cannot hold degree-1 coefficients
        %     shCoefficients:addDegree1:epochNotInTable
        %         no TN-13 entry lies within Tolerance of the object's epoch
        %     shCoefficients:addDegree1:noEpoch
        %         the object has no finite epoch; set one through read or the
        %         constructor
        %
        arguments
            obj
            tn
        end
        arguments (Repeating)
            varargin
        end
        opts = shLowLevel.internal.optionsEntry( ...
            "shCoefficients_addDegree1", string.empty, varargin);
        if ischar(tn) || isstring(tn), tn = shLowLevel.readTN13(tn); end
        if ~isfinite(obj.epoch)
            error('shCoefficients:addDegree1:noEpoch', ...
                'addDegree1 requires a finite epoch (set via read/constructor).');
        end
        if obj.nmax < 1
            error('shCoefficients:addDegree1:badIndex', ...
                'Model has nmax < 1; cannot hold degree-1 coefficients.');
        end
        tnEpochs = tn.epochs;
        [dmin, k] = min(abs(tnEpochs - obj.epoch));
        if dmin > opts.Tolerance
            error('shCoefficients:addDegree1:epochNotInTable', ...
                'No TN-13 entry within %.3f yr of epoch %.4f.', ...
                opts.Tolerance, obj.epoch);
        end
        out = obj.setCoefficient(1, 0, tn.C10(k), NaN, SigmaC = tn.sigmaC10(k));
        out = out.setCoefficient(1, 1, tn.C11(k), tn.S11(k), ...
            SigmaC = tn.sigmaC11(k), SigmaS = tn.sigmaS11(k));
        out.history(end) = sprintf( ...
            "TN-13 degree-1 inserted (table epoch %.4f)", tnEpochs(k));
    end

    % ---------------------------------------------------------- filtering
    function out = destripe(obj, varargin)
        %DESTRIPE Swenson & Wahr (2006) / P3M6 decorrelation.
        %   OUT = obj.destripe(MinOrder=6, PolyOrder=3, WindowLength=[])
        %   Formal errors are passed through UNCHANGED (the destriping
        %   operator is data-dependent; rigorous error propagation is not
        %   defined for it - use the tvANS filter on an shSeries for a
        %   filter with proper covariance semantics).
        %   Options
        %     MinOrder (6)       lowest order the decorrelation touches
        %     PolyOrder (3)      order of the fitted/removed polynomial
        %     WindowLength ([])  sliding-window length; [] fits one
        %                        polynomial over the full degree range
        %                        per order and parity (the original
        %                        Swenson-Wahr form); a value selects the
        %                        moving-window variant (shLowLevel.shDestripe)
        %
        %   Outputs
        %     out        (1 x 1) shCoefficients   Swenson-Wahr decorrelated
        %
        arguments
            obj
        end
        arguments (Repeating)
            varargin
        end
        opts = shLowLevel.internal.optionsEntry("shCoefficients_destripe", string.empty, varargin);
        out = obj;
        [out.C, out.S] = shLowLevel.shDestripe(obj.C, obj.S, ...
            'MinOrder', opts.MinOrder, 'PolyOrder', opts.PolyOrder, ...
            'WindowLength', opts.WindowLength);
        if isempty(opts.WindowLength)
            out.history(end+1) = sprintf("destriped (MinOrder=%d, PolyOrder=%d)", ...
                opts.MinOrder, opts.PolyOrder);
        else
            out.history(end+1) = sprintf(...
                "destriped (MinOrder=%d, PolyOrder=%d, window=%d)", ...
                opts.MinOrder, opts.PolyOrder, opts.WindowLength);
        end
    end

    function out = gaussian(obj, radiusKm)
        %GAUSSIAN Jekeli (1981) isotropic smoothing; sigmas scaled by Wn.
        %   The sphere radius of the weights is the object's R (in km).
        %
        %   Inputs
        %     radiusKm  (1,1) double  Gaussian filter half-response radius [km]
        %   Outputs
        %     out        (1 x 1) shCoefficients   Gaussian-smoothed; sigmas scaled by Wn
        %
        arguments
            obj
            radiusKm (1,1) double {mustBePositive}
        end
        out = obj;
        [out.C, out.S, Wn] = shLowLevel.shGaussianFilter(obj.C, obj.S, radiusKm, ...
            RadiusKm = obj.R / 1e3);
        if ~isempty(obj.sigmaC)
            out.sigmaC = obj.sigmaC .* Wn(:);
        end
        if ~isempty(obj.sigmaS)
            out.sigmaS = obj.sigmaS .* Wn(:);
        end
        out.history(end+1) = sprintf("Gaussian smoothed (%g km)", radiusKm);
    end

    % ----------------------------------------------------------- spectral
    function spec = degreeRMS(obj, varargin)
        %DEGREERMS Degree variance/RMS/amplitude spectrum (+ error spectrum).
        %   Outputs
        %     spec       (1,1) struct   the degree spectrum, including
        %                the formal-error curve, as returned by
        %                shLowLevel.shDegreeRMS
        %
        %   Options
        %     Nmin (0)  first degree included in the spectrum
        %             (renamed from N0 in v4.0.0)
        arguments
            obj
        end
        arguments (Repeating)
            varargin
        end
        opts = shLowLevel.internal.optionsEntry("shCoefficients_degreeRMS", string.empty, varargin);
        args = {'R', obj.R, 'Nmin', opts.Nmin};
        if ~isempty(obj.sigmaC) && ~isempty(obj.sigmaS)
            args = [args, {'SigmaC', obj.sigmaC, 'SigmaS', obj.sigmaS}];
        end
        spec = shLowLevel.shDegreeRMS(obj.C, obj.S, args{:});
    end

    function [n0, nInterp] = crossover(obj, varargin)
        %CROSSOVER Signal-vs-formal-error crossover degree.
        %   Outputs
        %     n0 (2)       (1,1) double  first degree with err >= signal (NaN if none)
        %     nInterp  (1,1) double  interpolated crossing degree
        %
        %   Options
        %     Nmin (2)  first degree searched for the signal/error crossover
        %             (renamed from N0 in v4.0.0)
        %
        %   Error identifiers
        %     shCoefficients:crossover:noSigmas
        %         the field carries no formal errors (sigmaC/sigmaS), which the
        %         crossover degree is defined against
        arguments
            obj
        end
        arguments (Repeating)
            varargin
        end
        opts = shLowLevel.internal.optionsEntry("shCoefficients_crossover", string.empty, varargin);
        if isempty(obj.sigmaC) || isempty(obj.sigmaS)
            error('shCoefficients:crossover:noSigmas', ...
                'crossover requires formal errors (sigmaC/sigmaS).');
        end
        [n0, nInterp] = shLowLevel.shSpectralCrossover(obj.degreeRMS(Nmin = opts.Nmin));
    end

    function h = spectrum(obj, varargin)
        %SPECTRUM Plot the degree-amplitude spectrum. h = obj.spectrum(...)
        %   The options are shLowLevel.plotSHSpectrum's, forwarded only when
        %   given, so its defaults apply.
        %
        %   Options
        %     Names (lane default)     legend label
        %     Units (lane default)     "mm" | "m" for the amplitude axis
        %     Field (lane default)     legacy: the spectrum field to plot
        %     Ax (lane default)        axes to draw into ([] = gca)
        %     Kaula (lane default)     Kaula-rule constant K to overlay
        %     MarkCrossover (lane default)  mark the signal/error crossover
        %     Quantity (lane default)  the spectral quantity to draw
        %
        %   Outputs
        %     h          (1 x 1) graphics handle   spectrum plot
        %
        arguments
            obj
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shCoefficients_spectrum", ...
            ["Names" "Units" "Field" "Ax" "Kaula" "MarkCrossover" "Quantity"], varargin);
        data = dataArguments_shCoefficients_spectrum(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);   % handed on with the options
        end
        args = namedargs2cell(rmfield(opts, "meta"));
        h = shLowLevel.plotSHSpectrum(obj.degreeRMS, args{:});
    end

    function h = triangle(obj, varargin)
        %TRIANGLE Plot the degree/order coefficient triangle. h = obj.triangle(...)
        %   The options are shLowLevel.plotSHCoeffTriangle's, forwarded only
        %   when given, so its defaults apply.
        %
        %   Options
        %     Nmax (lane default)      highest degree shown
        %     CLim (lane default)      colour limits
        %     Ax (lane default)        axes to draw into ([] = gca)
        %     RefC, RefS (lane default)  reference triangles: plot the difference
        %
        %   Outputs
        %     h          (1 x 1) graphics handle   coefficient triangle plot
        %
        arguments
            obj
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shCoefficients_triangle", ["Nmax" "CLim" "Ax" "RefC" "RefS"], varargin);
        data = dataArguments_shCoefficients_triangle(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);   % handed on with the options
        end
        args = namedargs2cell(rmfield(opts, "meta"));
        h = shLowLevel.plotSHCoeffTriangle(obj.C, obj.S, args{:});
    end

    % ------------------------------------------------------------ spatial
    function [grid, lat, lon] = synthesis(obj, latDeg, lonDeg, varargin)
        %SYNTHESIS Spatial synthesis (geoid, gravity, potential, EWH).
        %   [GRID, LAT, LON] = obj.synthesis(LATDEG, LONDEG, Quantity=...,
        %   kn=..., Nmin=..., Nmax=..., UseCache=true).
        %   The Legendre functions are served from a verified process-wide
        %   cache (shLowLevel.legendreCached), so monthly time series on a fixed
        %   grid pay the recursion only once - no manual 'P' passing.
        %   EWH requires explicitly supplied load Love numbers kn (never
        %   hardcoded).
        %   Inputs
        %     latDeg     (1 x nlat) double   latitudes [deg], geocentric
        %                unless LatType = "geodetic"
        %     lonDeg     (1 x nlon) double   longitudes [deg]
        %   Outputs
        %     grid       (nlat x nlon) double   synthesized field
        %     lat        (1 x nlat) double   the latitudes AS GIVEN [deg], in the
        %                convention named by LatType - not the internally
        %                converted ones (changed in v3.31.0)
        %     lon        (1 x nlon) double   longitudes [deg]
        %
        %   Options
        %     Quantity ("geoid")  the quantity synthesized; the full list
        %         and units are in shLowLevel.kernelFactors
        %     kn ([])  load Love numbers, degrees 0..nmax (user-supplied;
        %         required by the mass quantities such as "ewh")
        %     hn ([])  vertical-deformation Love numbers, degrees 0..nmax (user-supplied)
        %     Height (0)  evaluation height [m] above the evaluation
        %         surface; applies the upward continuation (R/r)^p_n
        %     Surface ("sphere")  "sphere" | "ellipsoid": evaluate on the
        %         sphere r = R or on the ellipsoid r(phi), see
        %         shLowLevel.shSynthesis. It is the SAME ellipsoid the
        %         Flattening option describes for LatType
        %     SemiMajorAxis (6378137)  ellipsoid semi-major axis [m], WGS84
        %     Nmin (0)  lowest degree synthesized
        %     Nmax (NaN)  highest degree synthesized; NaN uses obj.nmax
        %     UseCache (true)  serve the Legendre functions from
        %         shLowLevel.legendreCached
        %     RhoEarth (5517)  mean Earth density [kg/m^3] in the EWH kernel
        %     RhoWater (1000)  water density [kg/m^3] in the EWH kernel
        %     Removed in 11.0.0: rho_ave, rho_water (use RhoEarth, RhoWater).
        %     Method ("auto")  "auto" | "direct" | "fft": FFT along
        %         longitude applies to uniform full-circle longitude
        %         vectors and "auto" uses it whenever it is applicable;
        %         neither path is faster on every machine - see the
        %         measurements in shLowLevel.shSynthesis's Method row
        %     LatType ("geocentric")  "geocentric" | "geodetic": how the
        %         latitude inputs are interpreted; geodetic values are
        %         converted with Flattening before evaluation. g.toGrid
        %         and g.map default to "geodetic" instead
        %     Flattening (1/298.257223563)  flattening of the reference
        %         ellipsoid for the geodetic/geocentric conversion and,
        %         with Surface = "ellipsoid", of the evaluation surface
        %         (WGS84; overridable, never silently assumed)
        %     MaxMemGB (4)  memory budget [GB]; above it the synthesis
        %         streams in latitude bands instead of allocating the full
        %         design matrix (this is what makes nmax 2190 tractable)
        arguments
            obj
            latDeg (1,:) double
            lonDeg (1,:) double
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shCoefficients_synthesis", ["kn" "hn"], varargin);
        data = dataArguments_shCoefficients_synthesis(dataPairs{:});
        latOut = latDeg;        % the convention the CALLER asked for
        if opts.LatType == "geodetic"
            % map grids are usually geodetic; SH math needs geocentric
            latDeg = shLowLevel.geodetic2geocentric(latDeg, ...
                Flattening = opts.Flattening);
        end
        nmaxEff = opts.Nmax;
        if isnan(nmaxEff), nmaxEff = obj.nmax; end
        args = {'Quantity', char(opts.Quantity), 'Nmin', opts.Nmin, ...
            'Nmax', nmaxEff, 'RhoEarth', opts.RhoEarth, ...
            'RhoWater', opts.RhoWater, 'Method', char(opts.Method), ...
            'MaxMemGB', opts.MaxMemGB, 'Height', opts.Height, ...
            'Surface', opts.Surface, 'SemiMajorAxis', opts.SemiMajorAxis, ...
            'Flattening', opts.Flattening};
        if ~isempty(data.kn), args = [args, {'kn', data.kn}]; end
        if ~isempty(data.hn), args = [args, {'hn', data.hn}]; end
        % cache only when the full Legendre stack fits the budget;
        % otherwise let shLowLevel.shSynthesis stream latitude bands (v2.2)
        fitsMem = (nmaxEff+1)^2 * numel(latDeg) * 8 <= opts.MaxMemGB * 2^30;
        if opts.UseCache && fitsMem
            P = shLowLevel.legendreCached(nmaxEff, deg2rad(latDeg(:)'));
            args = [args, {'P', P}];
        end
        [grid, ~, lon] = shLowLevel.shSynthesis(obj.C, obj.S, obj.GM, obj.R, ...
            latDeg, lonDeg, args{:});
        % LAT comes back in the convention that was ASKED FOR (v3.31.0).
        % It used to be the converted one, so LatType="geodetic" returned
        % geocentric latitudes - 0.1924 deg = 21.4 km at +-45, measured -
        % and a caller who fed them to a map drew the field against a
        % geodetic coastline it no longer matched. Nothing could notice.
        lat = latOut(:)';
    end

    function out = toReference(obj, varargin)
        %TOREFERENCE Convert to another (GM, R) reference (exact).
        %   OUT = g.toReference(GM=3.986004418e14, R=6378137.0)
        %   re-expresses the coefficients via shLowLevel.rescaleGMR; the
        %   physical field is invariant (Python-validated). Sigmas
        %   rescale identically; GM/R properties are updated.
        %   Outputs
        %     out        (1 x 1) shCoefficients   rescaled to the given GM/R
        %
        %   Options
        %     GM (NaN)  target gravitational constant [m^3/s^2]; NaN keeps
        %         obj.GM
        %     R (NaN)  target reference radius [m]; NaN keeps obj.R
        %
        arguments
            obj
        end
        arguments (Repeating)
            varargin
        end
        opts = shLowLevel.internal.optionsEntry( ...
            "shCoefficients_toReference", string.empty, varargin);
        GM2 = opts.GM; if isnan(GM2), GM2 = obj.GM; end
        R2 = opts.R;   if isnan(R2),  R2 = obj.R;  end
        out = obj;
        [out.C, out.S, sg] = shLowLevel.rescaleGMR(obj.C, obj.S, ...
            obj.GM, obj.R, GM2, R2, obj.sigmaC, obj.sigmaS);
        out.sigmaC = sg.C; out.sigmaS = sg.S;
        out.GM = GM2; out.R = R2;
        out.history(end+1) = sprintf( ...
            "rescaled to GM=%.10e, R=%.4f", GM2, R2);
    end

    function out = subtractNormalField(obj, varargin)
        %SUBTRACTNORMALFIELD Remove the ellipsoidal normal field.
        %   OUT = g.subtractNormalField()            % WGS84
        %   OUT = g.subtractNormalField(System="GRS80")
        %   Computes the even zonals from the DEFINING constants
        %   (shLowLevel.normalFieldCS, Heiskanen-Moritz closed form; validated
        %   against NIMA TR8350.2 to all published digits), rescales
        %   them from the ellipsoid's own (GM, a) to the object's
        %   (GM, R) - the WGS84 GM and a DIFFER from the ICGEM values,
        %   skipping this step costs millimetres - and subtracts them
        %   including the degree-0 GM ratio term. The result is the
        %   disturbing field T: 'geoid' synthesis then yields proper
        %   +-100 m undulations (Bruns).
        %
        %   Permanent tide: the ellipsoid is tide-free by construction;
        %   your model's C20 carries its own convention (ICGEM header
        %   'tide_system', ~4.2e-9 zero-tide vs tide-free). Not
        %   converted silently - noted in history only.
        %   Outputs
        %     out        (1 x 1) shCoefficients   disturbing field (even zonals of the normal field removed)
        %
        %   Options
        %     System ("WGS84")  "WGS84" | "GRS80": the defining constants
        %     GM (NaN)  GM of the normal field [m^3/s^2] (NaN: the System
        %         default)
        %     SemiMajorAxis (NaN)  semi-major axis [m] of the normal field
        %         (NaN: the System default)
        %     Flattening (NaN)  flattening of the normal field (NaN: the
        %         System default; give GM, SemiMajorAxis, Flattening and
        %         AngularVelocity together to define your own)
        %     AngularVelocity (NaN)  angular velocity [rad/s] of the normal
        %         field
        %     Removed in 11.0.0: a, f, omega (use SemiMajorAxis, Flattening,
        %         AngularVelocity). a and f stay declared only to raise
        %         removedName: MATLAB would take them as prefixes of
        %         AngularVelocity and Flattening
        %
        %   Error identifiers
        %     shCoefficients:subtractNormalField:removedName
        %         a or f was given; they were removed in 11.0.0 (use
        %         SemiMajorAxis or Flattening)
        %
        arguments
            obj
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shCoefficients_subtractNormalField", ["a" "f"], varargin);
        data = dataArguments_shCoefficients_subtractNormalField(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);
        end
        if isfield(opts, 'a')
            error('shCoefficients:subtractNormalField:removedName', ...
                'a was removed in 11.0.0; use SemiMajorAxis.');
        end
        if isfield(opts, 'f')
            error('shCoefficients:subtractNormalField:removedName', ...
                'f was removed in 11.0.0; use Flattening.');
        end
        [CnEll, infoN] = shLowLevel.normalFieldCS(obj.nmax, ...
            System = opts.System, GM = opts.GM, ...
            SemiMajorAxis = opts.SemiMajorAxis, ...
            Flattening = opts.Flattening, ...
            AngularVelocity = opts.AngularVelocity);
        % normal field w.r.t. (GM_ell, a_ell) -> object's (GM, R)
        Cell = zeros(obj.nmax + 1); Cell(:, 1) = CnEll;
        Cn = shLowLevel.rescaleGMR(Cell, zeros(obj.nmax + 1), ...
            infoN.GM, infoN.a, obj.GM, obj.R);
        out = obj;
        out.C(:, 1) = obj.C(:, 1) - Cn(:, 1);
        out.history(end+1) = sprintf( ...
            ['normal field subtracted (%s from defining constants, ' ...
             'rescaled GM %.6e->%.6e, a %.1f->%.1f; permanent-tide ' ...
             'convention of the model unchanged)'], opts.System, ...
            infoN.GM, obj.GM, infoN.a, obj.R);
    end

    function H = map(obj, latDeg, lonDeg, varargin)
        %MAP Synthesize and draw in one call, through geoMap.
        %   H = g.map(-89:89, 0:359, Quantity=..., kn=...)
        %   builds the handover struct with g.toGrid and hands it to
        %   geo.map. It draws NOTHING itself.
        %
        %   GEOMAP IS THE SINGLE CARTOGRAPHIC AUTHORITY (v3.32.0). This
        %   toolbox used to carry its own renderer, shLowLevel.plotSHMap,
        %   with its own coastlines, colour limits and two projections,
        %   beside sixteen certified ones next door - one fact with two
        %   implementations, and no instrument comparing them. The
        %   renderer is gone; tools/dev/no_map_renderer.py keeps it gone.
        %
        %   GEOMAP'S OPTIONS ARE NOT RESTATED HERE. CRS picks the
        %   projection, Basemap configures the raster element, and
        %   GeoArgs is forwarded verbatim. Mirroring another toolbox's
        %   option table is how the two renderers drifted apart; geo.map
        %   applies the same rule to its own elements.
        %
        %   Without geoMap on the path this raises
        %   shLowLevel:requireGeoMap:geoMapRequired, whose message shows how to draw
        %   the numbers yourself. g.toGrid needs no geoMap at all.
        %
        %   Inputs
        %     latDeg  (1,:) double  latitudes [deg]
        %     lonDeg  (1,:) double  longitudes [deg]
        %   Outputs
        %     H          (1,1) struct   the graphics handle struct, as
        %                returned by geoMap's map function - this
        %                toolbox draws no map of its own
        %
        %   Options
        %     Quantity ("ewh")  any kernelFactors quantity
        %     kn ([])  load Love numbers k'_n (mass quantities; never hardcoded)
        %     hn ([])  load Love numbers h'_n (deformation_up only)
        %     Nmin (0)  degrees below nmin are zeroed
        %     Nmax (NaN)  truncation degree; NaN uses the object's nmax
        %     Height (0)  evaluation height [m] above the evaluation surface
        %     Surface ("sphere")  "sphere" | "ellipsoid": evaluate on the
        %         sphere r = R or on the ellipsoid r(phi), as g.synthesis
        %     SemiMajorAxis (6378137)  ellipsoid semi-major axis [m], WGS84
        %     RhoEarth (5517)  mean Earth density [kg/m^3]
        %     RhoWater (1000)  water density [kg/m^3]
        %     Removed in 11.0.0: rho_ave, rho_water (use RhoEarth, RhoWater).
        %     LatType ("geodetic")  "geodetic" | "geocentric"; coastlines
        %         are geodetic, so a map wants geodetic
        %     Flattening (1/298.257223563)  ellipsoid flattening (WGS84),
        %         for LatType and for Surface = "ellipsoid"
        %     CRS ("equirectangular")  projection, forwarded to geo.map
        %     Basemap (struct())  forwarded to geo.map's Basemap element;
        %         unless you set them yourself, CLim is inserted - the
        %         symmetric 98th percentile of |Z| for FieldKind "anomaly",
        %         [Zmin, Zmax] otherwise - and Divergent is set true for
        %         "anomaly" only
        %     GeoArgs ({})  name-value pairs forwarded to geo.map verbatim
        %
        %   Example
        %     H = g.map(-89.5:89.5, 0.5:359.5, Quantity = "ewh", kn = kn, ...
        %             CRS = "robinson");
        arguments
            obj
            latDeg (1,:) double
            lonDeg (1,:) double
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shCoefficients_map", ["kn" "hn" "Basemap" "GeoArgs"], varargin);
        data = dataArguments_shCoefficients_map(dataPairs{:});
        shLowLevel.requireGeoMap();
        b = obj.toGrid(latDeg, lonDeg, Quantity = opts.Quantity, ...
            kn = data.kn, hn = data.hn, Nmin = opts.Nmin, ...
            Nmax = opts.Nmax, Height = opts.Height, ...
            RhoEarth = opts.RhoEarth, RhoWater = opts.RhoWater, ...
            LatType = opts.LatType, Flattening = opts.Flattening, ...
            Surface = opts.Surface, SemiMajorAxis = opts.SemiMajorAxis);
        bm = data.Basemap;
        if ~isfield(bm, 'CLim')
            a = shLowLevel.pctile(abs(b.Z(:)), 98);
            if a == 0, a = 1; end
            if b.FieldKind == "anomaly"
                bm.CLim = [-a, a];      % signed field: symmetric about zero
            else
                bm.CLim = [b.Zmin, b.Zmax];
            end
        end
        if ~isfield(bm, 'Divergent')
            bm.Divergent = (b.FieldKind == "anomaly");
        end
        G = geo.grid(b.lon, b.lat, b.Z, Source = b.Source, Units = b.Units);
        % NOT "Basemap = bm, data.GeoArgs{:}": MATLAB requires name=value
        % arguments to come last, so a cell expansion after one is a PARSE
        % error - and a parse error in a classdef takes the whole class
        % down, which is how one line failed forty unrelated tests.
        args = [{'Basemap', bm}, data.GeoArgs];
        H = geo.map(G, opts.CRS, args{:});
    end

    function out = fan(obj, rDegKm, rOrdKm)
        %FAN Han fan filter (degree x order Gaussian) - shLowLevel.shFanFilter.
        %
        %   Inputs
        %     rDegKm  (1,1) double  fan filter degree-direction radius [km]
        %     rOrdKm  (1,1) double  fan filter order-direction radius [km]
        %   Outputs
        %     out        (1 x 1) shCoefficients   fan-filtered; sigmas
        %                scaled by the same weights Wn(n)*Wm(m), as
        %                shSeries.fan does
        %
        arguments
            obj
            rDegKm (1,1) double {mustBePositive}
            rOrdKm (1,1) double {mustBePositive}
        end
        out = obj;
        [out.C, out.S] = shLowLevel.shFanFilter(obj.C, obj.S, rDegKm, ...
            rOrdKm, R = obj.R);
        if ~isempty(obj.sigmaC) || ~isempty(obj.sigmaS)
            Wn = shLowLevel.shGaussianWeights(obj.nmax, rDegKm, RadiusKm = obj.R/1e3);
            Wm = shLowLevel.shGaussianWeights(obj.nmax, rOrdKm, RadiusKm = obj.R/1e3);
            Wmat = Wn(:) .* Wm(:)';
            if ~isempty(obj.sigmaC), out.sigmaC = obj.sigmaC .* Wmat; end
            if ~isempty(obj.sigmaS), out.sigmaS = obj.sigmaS .* Wmat; end
        end
        out.history(end+1) = sprintf( ...
            "fan filtered (deg %g km, ord %g km)", rDegKm, rOrdKm);
    end

    function [up, north, east] = deformation(obj, latDeg, lonDeg, varargin)
        %DEFORMATION Elastic load deformation up/north/east [m].
        %   [UP, NORTH, EAST] = g.deformation(LAT, LON, kn=, hn=, ln=,
        %       Mode="grid"|"points", Nmin=1, LatType="geocentric")
        %   from the object's (residual!) coefficients - remove a mean
        %   field first. Love numbers are always user-supplied; see
        %   shLowLevel.shSynthesisDeformation for formulas and validation.
        %
        %   Inputs
        %     latDeg  (1,:) double  latitudes [deg], in the convention
        %             LatType names
        %     lonDeg  (1,:) double  longitudes [deg]
        %   Outputs
        %     up         (nlat x nlon | npts) double   vertical deformation [m]
        %     north      same size   north component [m]
        %     east       same size   east component [m]
        %
        %   Options
        %     Mode ("grid")  "grid" | "points": LAT x LON grid, or one
        %         station per (LAT(k), LON(k)) pair
        %     Nmin (1)  lowest degree synthesized
        %     LatType ("geocentric")  "geocentric" | "geodetic": how LAT
        %         is read; geodetic values are converted with Flattening
        %     Flattening (1/298.257223563)  ellipsoid flattening for the
        %         geodetic/geocentric conversion of the station latitudes
        arguments
            obj
            latDeg (1,:) double
            lonDeg (1,:) double
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shCoefficients_deformation", ["kn" "hn" "ln"], varargin);
        data = dataArguments_shCoefficients_deformation(dataPairs{:});
        if opts.LatType == "geodetic"
            latDeg = shLowLevel.geodetic2geocentric(latDeg, ...
                Flattening = opts.Flattening);
        end
        [up, north, east] = shLowLevel.shSynthesisDeformation(obj.C, obj.S, ...
            obj.R, latDeg, lonDeg, kn = data.kn, hn = data.hn, ...
            ln = data.ln, Nmin = opts.Nmin, Mode = opts.Mode);
    end

    function [dq, info] = gradient(obj, latDeg, lonDeg, varargin)
        %GRADIENT North/east/up gradient of a synthesized quantity.
        %   [DQ, INFO] = g.gradient(LAT, LON, Quantity=...,
        %       Units=..., Mode=...) is the exact
        %   spatial derivative of what g.synthesis would return under the
        %   SAME options - the vector field to draw over a scalar map, or
        %   to advect tracers through. DQ.up is EMPTY for surface
        %   quantities (ewh, geoid, surface_density, bottom_pressure,
        %   deformation_up, none), which have no radial law; INFO.hasUp
        %   says so. See shLowLevel.shSynthesisGradient for the formulas,
        %   the validation, and why this is NOT g.deformation's horizontal
        %   pair (those carry l'_n, these carry the quantity's own kernel).
        %
        %   Inputs
        %     latDeg  (1,:) double  latitudes [deg]
        %     lonDeg  (1,:) double  longitudes [deg]
        %   Outputs
        %     dq       (1,1) struct   as returned by
        %                shLowLevel.shSynthesisGradient: north, east and
        %                up, each (nlat x nlon) double or (npts x 1) for
        %                Mode="points"; up is [] for surface quantities
        %     info       (1,1) struct   as returned by
        %                shLowLevel.shSynthesisGradient (quantity, units,
        %                r, surface, nmin, nmax, hasUp, lat, lon, latType),
        %                except
        %                that lat and latType are overwritten here when
        %                geodetic input was given, so the convention
        %                travels with the numbers
        %
        %   Options
        %     Quantity ("geoid")  any kernelFactors quantity
        %     kn ([])  load Love numbers k'_n (mass quantities; never hardcoded)
        %     hn ([])  load Love numbers h'_n (deformation_up only)
        %     Nmin (0)  degrees below nmin are zeroed
        %     Nmax (NaN)  truncation degree; NaN uses the object's nmax
        %     Height (0)  evaluation height [m] above the evaluation
        %         surface; surface quantities reject it
        %     Surface ("sphere")  "sphere" | "ellipsoid", see
        %         shLowLevel.shSynthesisGradient; the components stay in
        %         the local spherical frame either way
        %     SemiMajorAxis (6378137)  ellipsoid semi-major axis [m], WGS84
        %     RhoEarth (5517)  mean Earth density [kg/m^3]
        %     RhoWater (1000)  water density [kg/m^3]
        %     Removed in 11.0.0: rho_ave, rho_water (use RhoEarth, RhoWater).
        %     Mode ("grid")  "grid" | "points" (pairwise LAT/LON)
        %     Units ("perMeter")  "perMeter" | "perRadian" (= r x perMeter)
        %     MaxMemGB (4)  Legendre memory budget [GB]
        %     LatType ("geocentric")  "geocentric" | "geodetic": how the
        %         latitude inputs are read. NOTE that only the evaluation
        %         POINT is converted - the components stay in the
        %         geocentric local frame, which differs from the geodetic
        %         one by up to 0.19 deg of meridian convergence. For a map
        %         that is invisible; for a station comparison it is not
        %     Flattening (1/298.257223563)  ellipsoid flattening for that
        %         conversion and for Surface = "ellipsoid" (WGS84;
        %         overridable, never silently assumed)
        %
        %   Example
        %     lat = -89:2:89; lon = 0:2:358;
        %     [dq, info] = g.gradient(lat, lon, Quantity = "ewh", kn = kn);
        %     info.hasUp        % false - EWH is a surface quantity
        arguments
            obj
            latDeg (1,:) double
            lonDeg (1,:) double
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shCoefficients_gradient", ["kn" "hn"], varargin);
        data = dataArguments_shCoefficients_gradient(dataPairs{:});
        latOut = latDeg;        % the convention the CALLER asked for
        if opts.LatType == "geodetic"
            latDeg = shLowLevel.geodetic2geocentric(latDeg, ...
                Flattening = opts.Flattening);
        end
        nmaxEff = opts.Nmax;
        if isnan(nmaxEff), nmaxEff = obj.nmax; end
        [dq, info] = shLowLevel.shSynthesisGradient(obj.C, obj.S, obj.GM, ...
            obj.R, latDeg, lonDeg, Quantity = opts.Quantity, ...
            kn = data.kn, hn = data.hn, Nmin = opts.Nmin, Nmax = nmaxEff, ...
            Height = opts.Height, RhoEarth = opts.RhoEarth, ...
            RhoWater = opts.RhoWater, Mode = opts.Mode, ...
            Units = opts.Units, MaxMemGB = opts.MaxMemGB, ...
            Surface = opts.Surface, SemiMajorAxis = opts.SemiMajorAxis, ...
            Flattening = opts.Flattening);
        % INFO.lat reports what was ASKED FOR, and INFO.latType says which
        % convention that is, so a mismatch can be refused downstream
        % rather than drawn (v3.31.0)
        info.lat = latOut(:)';
        info.latType = opts.LatType;
    end

    function b = toGrid(obj, latDeg, lonDeg, varargin)
        %TOGRID Synthesized field plus the metadata a map needs to draw it.
        %   B = g.toGrid(LAT, LON, Quantity=..., kn=...,
        %       LatType=...) synthesizes exactly as
        %   g.synthesis does (except that LatType defaults to "geodetic",
        %   see below) and returns the values TOGETHER WITH what
        %   they are: units, latitude convention, product type, epoch,
        %   provenance, and whether the field is a full field or an
        %   anomaly.
        %
        %   WHY THIS EXISTS. g.synthesis returns three numeric arrays, and
        %   an array of metres is an array of metres: a static field
        %   expressed as water (1.16e7 m) and a monthly mass anomaly
        %   (+-1.2 m) are indistinguishable to any renderer, and one of
        %   them is unplottable. The interface between this toolbox and a
        %   cartographic one was measured end to end and three things did
        %   not survive the trip - the latitude convention, the units and
        %   the product type - each of which a user had to retype and
        %   could get wrong with nothing noticing.
        %
        %   LATTYPE DEFAULTS TO "geodetic" HERE, unlike g.synthesis, and
        %   that is deliberate: coastlines are geodetic (Natural Earth,
        %   GSHHG), so a map wants geodetic. The convention travels in
        %   B.LatType, so the choice is stated rather than assumed.
        %
        %   FIELDKIND COMES FROM AN IDENTITY, NOT A GUESS. C(1,1) is the
        %   degree-0 coefficient, which is exactly 1 for a field carrying
        %   the total mass and 0 for a residual - so "full" and "anomaly"
        %   are read off, and anything else is reported as "unknown"
        %   rather than decided. Synthesizing a MASS quantity from a full
        %   field warns (shLowLevel:gridHandover:fullFieldAsMass): it is the
        %   static field expressed as water, not a mass change.
        %
        %   Handover into geoMap is then one line:
        %     G = geo.grid(b.lon, b.lat, b.Z, Source = b.Source, ...
        %             Units = b.Units);
        %
        %   Inputs
        %     latDeg  (1,:) double  latitudes [deg], convention per LatType
        %     lonDeg  (1,:) double  longitudes [deg]
        %   Outputs
        %     b          (1,1) struct   the handover bundle, as built by
        %                shLowLevel.gridHandover, which documents every
        %                field: Z (nlat x nlon) double values; lat
        %                (nlat x 1) AS GIVEN; lon (1 x nlon); the string
        %                fields Units, LatType, Quantity, ProductType,
        %                Source, Name and FieldKind; the scalars Epoch,
        %                C00, Zmin, Zmax and Zmean; and History
        %
        %   Options
        %     Quantity ("ewh")  any kernelFactors quantity; the default is
        %         the one a map of a GRACE field almost always wants
        %     kn ([])  load Love numbers k'_n (mass quantities; never hardcoded)
        %     hn ([])  load Love numbers h'_n (deformation_up only)
        %     Nmin (0)  degrees below nmin are zeroed
        %     Nmax (NaN)  truncation degree; NaN uses the object's nmax
        %     Height (0)  evaluation height [m] above the evaluation surface
        %     Surface ("sphere")  "sphere" | "ellipsoid", as g.synthesis
        %     SemiMajorAxis (6378137)  ellipsoid semi-major axis [m], WGS84
        %     RhoEarth (5517)  mean Earth density [kg/m^3]
        %     RhoWater (1000)  water density [kg/m^3]
        %     Removed in 11.0.0: rho_ave, rho_water (use RhoEarth, RhoWater).
        %     LatType ("geodetic")  "geodetic" | "geocentric"
        %     Flattening (1/298.257223563)  ellipsoid flattening (WGS84),
        %         for LatType and for Surface = "ellipsoid"
        %     Method ("auto")  "auto" | "direct" | "fft"
        %     MaxMemGB (4)  synthesis memory budget [GB]
        %
        %   Example
        %     b = g.toGrid(-89.5:89.5, 0.5:359.5, Quantity = "ewh", kn = kn);
        %     b.Units          % "m"
        %     b.FieldKind      % "anomaly" for a residual field
        arguments
            obj
            latDeg (1,:) double
            lonDeg (1,:) double
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shCoefficients_toGrid", ["kn" "hn"], varargin);
        data = dataArguments_shCoefficients_toGrid(dataPairs{:});
        nmaxEff = opts.Nmax;
        if isnan(nmaxEff), nmaxEff = obj.nmax; end
        [Z, lat, lon] = obj.synthesis(latDeg, lonDeg, ...
            Quantity = opts.Quantity, kn = data.kn, hn = data.hn, ...
            Nmin = opts.Nmin, Nmax = nmaxEff, Height = opts.Height, ...
            RhoEarth = opts.RhoEarth, RhoWater = opts.RhoWater, ...
            LatType = opts.LatType, Flattening = opts.Flattening, ...
            Method = opts.Method, MaxMemGB = opts.MaxMemGB, ...
            Surface = opts.Surface, SemiMajorAxis = opts.SemiMajorAxis);
        [~, ~, units] = shLowLevel.kernelFactors(char(opts.Quantity), ...
            nmaxEff, obj.GM, obj.R, kn = data.kn, hn = data.hn, ...
            RhoEarth = opts.RhoEarth, RhoWater = opts.RhoWater);
        meta = struct('units', units, 'latType', opts.LatType, ...
            'quantity', opts.Quantity, 'productType', obj.productType, ...
            'name', obj.name, 'epoch', obj.epoch, 'c00', obj.C(1, 1), ...
            'history', obj.history, 'nmax', nmaxEff, 'nmin', opts.Nmin);
        b = shLowLevel.gridHandover(Z, lat, lon, meta);
    end

    function avg = basinAverage(obj, B)
        %BASINAVERAGE Basin averages of one field from basin kernels.
        %   AVG = g.basinAverage(B) is the naive basin average
        %   B'*x ./ diag(B'*B), one value per basin, with x the coefficient
        %   vector of G. It is the one-epoch case of shSeries.basinAverage
        %   and delegates to it, so the two cannot disagree. The exact
        %   deconvolution (Deconvolve = true) needs the stored operator of
        %   a filtered SERIES, so it stays on shSeries.
        %
        %   Inputs
        %     B    (P x K) double  basin kernels in shLowLevel.shIndex
        %          ordering for this nmax, exactly as shSeries.basinAverage
        %          takes them (from a grid mask with
        %          shLowLevel.synthesisMatrix: b = Y' * (w .* mask))
        %
        %   Outputs
        %     avg  (K x 1) double  basin averages, one per kernel column
        %
        %   A B of the wrong size is refused by the series method this
        %   delegates to, under that method's identifier, which
        %   shSeries.basinAverage documents.
        %
        %   Example
        %     avg = g.basinAverage(B);   % B: P x K, as for ts.basinAverage
        arguments
            obj
            B double
        end
        ts = shSeries(obj);
        avg = ts.basinAverage(B);
    end

    function [sig, latDeg, lonDeg] = errorMap(obj, latDeg, lonDeg, varargin)
        %ERRORMAP Formal-error map of a synthesized quantity.
        %   SIG = g.errorMap(LAT, LON) is the pointwise 1-sigma of what
        %   g.synthesis returns on the grid LAT x LON, propagated from G's
        %   own formal sigmas (sigmaC, sigmaS) taken as a DIAGONAL
        %   covariance. SIG = g.errorMap(LAT, LON, Cov = M, Idx = IDX)
        %   propagates a full P x P covariance in IDX ordering
        %   instead, e.g. from shLowLevel.readSINEX(..., Output =
        %   "covariance"). Either way it is shLowLevel.errorMap with G's GM
        %   and R filled in. Quantity, kn, hn and Height go to
        %   shLowLevel.errorMap only when given, so their defaults live
        %   there and nowhere else: "(lane default)" below means that
        %   function's.
        %
        %   A diagonal covariance leaves out every correlation between
        %   coefficients, and for GRACE those are strong - the north-south
        %   stripes ARE correlated error. A map from formal sigmas alone
        %   shows how the error grows with latitude but not its pattern,
        %   and usually understates it. Pass the full covariance when you
        %   have one.
        %
        %   Inputs
        %     latDeg  (1,:) double  geocentric latitudes [deg]
        %     lonDeg  (1,:) double  longitudes [deg]
        %
        %   Outputs
        %     sig     (nlat x nlon) double  1-sigma of the field, in the unit
        %             of Quantity
        %     latDeg  (1,nlat) double  latitudes used [deg], as passed in
        %     lonDeg  (1,nlon) double  longitudes used [deg], as passed in
        %
        %   Options
        %     Cov ([])  (P x P) double  covariance in Idx ordering; []
        %         builds diag(sigma.^2) from sigmaC and sigmaS
        %     Idx ([])  shLowLevel.shIndex struct Cov is ordered by; []
        %         uses shLowLevel.shIndex(nmax)
        %     Removed in 11.0.0: Covariance, Index (use Cov, Idx).
        %     Quantity (lane default)  the quantity whose error is mapped
        %     kn (lane default)  load Love numbers, for mass quantities
        %     hn (lane default)  vertical-deformation Love numbers
        %     Height (lane default)  evaluation height above R [m]
        %
        %   Error identifiers
        %     shCoefficients:errorMap:noCovariance
        %         Cov is empty and G carries no formal sigmas - there is no
        %         error to propagate
        %
        %   Example
        %     sig = g.errorMap(-89:2:89, 0:2:358, Quantity = "ewh", kn = kn);
        arguments
            obj
            latDeg (1,:) double
            lonDeg (1,:) double
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shCoefficients_errorMap", ["Cov" "Idx" "Quantity" "kn" "hn" "Height"], varargin);
        data = dataArguments_shCoefficients_errorMap(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);
        end
        idx = opts.Idx;
        if isempty(idx), idx = shLowLevel.shIndex(obj.nmax); end
        M = opts.Cov;
        if isempty(M)
            if isempty(obj.sigmaC)
                error('shCoefficients:errorMap:noCovariance', ...
                    ['No Cov was given and G carries no formal ' ...
                     'sigmas - there is no error to propagate.']);
            end
            M = diag(shLowLevel.vecFromCS(obj.sigmaC, obj.sigmaS, idx) .^ 2);
        end
        fwd = [namedargs2cell(rmfield(opts, ["Cov", "Idx", "meta"])), ...
            {'GM', obj.GM, 'R', obj.R}];
        [sig, latDeg, lonDeg] = shLowLevel.errorMap(M, idx, latDeg, ...
            lonDeg, fwd{:});
    end

    function val = synthesisPoints(obj, latDeg, lonDeg, r, varargin)
        %SYNTHESISPOINTS Field values at scattered 3-D points.
        %   VAL = g.synthesisPoints(LAT, LON, RGEO) evaluates G pointwise at
        %   equal-length vectors of geocentric latitude and longitude [deg]
        %   and geocentric radius [m] - stations, satellite positions,
        %   profiles - with the upward continuation (R/r)^n that a grid on
        %   the sphere cannot give. It is shLowLevel.synthesisPoints with
        %   G's coefficients, GM and R; that function documents the
        %   quantities, the two summations and why "auto" means "clenshaw".
        %   Its options go there only when given, so "(lane default)"
        %   below is that function's. For points on the reference
        %   ellipsoid pass RGEO = shLowLevel.ellipsoidRadius(LAT) + h.
        %
        %   Inputs
        %     latDeg  (P,1) double  geocentric latitudes [deg]
        %     lonDeg  (P,1) double  longitudes [deg]
        %     r       (P,1) double  geocentric radii [m]
        %
        %   Outputs
        %     val  (P,1) double  the quantity at each point
        %
        %   Options
        %     Quantity (lane default)  the quantity evaluated
        %     Nmin (lane default)  first degree included
        %     Method (lane default)  which summation
        %     ClenshawFrom (lane default)  point count where "auto" switches
        %     MaxMemGB (lane default)  memory budget of the direct path [GB]
        %
        %   Example
        %     r = shLowLevel.ellipsoidRadius(lat) + 450e3;
        %     dg = g.synthesisPoints(lat, lon, r, Quantity = "gravity_disturbance");
        arguments
            obj
            latDeg (:,1) double
            lonDeg (:,1) double
            r (:,1) double
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shCoefficients_synthesisPoints", ...
            ["Quantity" "Nmin" "Method" "ClenshawFrom" "MaxMemGB"], varargin);
        data = dataArguments_shCoefficients_synthesisPoints(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);   % handed on with the options
        end
        fwd = namedargs2cell(rmfield(opts, "meta"));
        val = shLowLevel.synthesisPoints(obj.C, obj.S, obj.GM, obj.R, ...
            latDeg, lonDeg, r, fwd{:});
    end

    function [comps, info] = gradientTensor(obj, latDeg, lonDeg, varargin)
        %GRADIENTTENSOR Full gravity gradient tensor in the local NEU frame.
        %   [COMPS, INFO] = g.gradientTensor(LAT, LON) synthesizes the six
        %   independent components of the disturbing gravity gradient
        %   tensor - uu, nn, ee, un, ue, ne - the GOCE-style diagnostic.
        %   It is shLowLevel.shSynthesisGradientTensor with G's
        %   coefficients, GM and R; that function documents the formulas,
        %   the Laplace self-check INFO carries, and the validation. Its
        %   options go there only when given, so "(lane default)" below is
        %   that function's - and its Height defaults to a satellite
        %   ALTITUDE, not to the surface.
        %
        %   Inputs
        %     latDeg  (1,:) double  geocentric latitudes [deg]
        %     lonDeg  (1,:) double  longitudes [deg]
        %
        %   Outputs
        %     comps  (1,1) struct  as returned by
        %            shLowLevel.shSynthesisGradientTensor, which documents
        %            every field: the six components, each (nlat x nlon)
        %     info   (1,1) struct  as returned by
        %            shLowLevel.shSynthesisGradientTensor, which documents
        %            every field
        %
        %   Options
        %     Height (lane default)  evaluation altitude above R [m]
        %     Nmin (lane default)  degrees below Nmin are zeroed
        %
        %   Example
        %     [G, info] = g.gradientTensor(-89:89, 0:359, Height = 255e3);
        %     info.maxTraceResidual     % the Laplace self-check
        arguments
            obj
            latDeg (1,:) double
            lonDeg (1,:) double
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shCoefficients_gradientTensor", ["Height" "Nmin"], varargin);
        data = dataArguments_shCoefficients_gradientTensor(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);   % handed on with the options
        end
        fwd = namedargs2cell(rmfield(opts, "meta"));
        [comps, info] = shLowLevel.shSynthesisGradientTensor(obj.C, obj.S, ...
            obj.GM, obj.R, latDeg, lonDeg, fwd{:});
    end

    function [out, info] = vdkApply(obj, N, sigM, varargin)
        %VDKAPPLY Apply the VDK decorrelation filter with a month's normals.
        %   [OUT, INFO] = g.vdkApply(N, SIGM) filters G with its own
        %   monthly normal-equation matrix N, xf = (N + alpha M) \ (N x)
        %   (Horvath et al. 2018), through shLowLevel.vdkApply, which
        %   documents the filter, its relation to tvANS and its cost. G's
        %   coefficients are taken in Idx ordering - by default
        %   shLowLevel.shIndex(nmax, Nmin = 2), the ordering of
        %   shLowLevel.readSINEX(..., Idx = idx) - filtered, and put back.
        %   Coefficients outside Idx pass through unchanged. As with
        %   g.applyDDK the formal sigmas are NOT propagated through the
        %   filter; they become NaN. Alpha goes to shLowLevel.vdkApply only
        %   when given, so "(lane default)" below is that function's.
        %
        %   Inputs
        %     N     (P x P) double  normal-equation matrix in Idx ordering
        %     sigM  (P x 1 | 1 x 2) double  the signal sigma per parameter,
        %           or [a, b] for sigma = a * l^b, as shLowLevel.vdkApply
        %           takes it
        %
        %   Outputs
        %     out   (1 x 1) shCoefficients  the filtered field
        %     info  (1,1) struct  as returned by shLowLevel.vdkApply, which
        %           documents every field
        %
        %   Options
        %     Idx ([])  shLowLevel.shIndex struct N is ordered by; []
        %         uses shLowLevel.shIndex(nmax, Nmin = 2)
        %     Alpha (lane default)  filter strength
        %     Removed in 11.0.0: Index (use Idx).
        %
        %   Example
        %     % a synthetic month: noise sigma growing as n^2, Kaula-type signal
        %     C = 1e-10 * tril(ones(11)); S = C; S(:, 1) = 0;
        %     g = shCoefficients(C, S);
        %     idx = shLowLevel.shIndex(10, Nmin = 2);
        %     N = diag(1 ./ (1e-12 * idx.n.^2).^2);      % normal equations
        %     gf = g.vdkApply(N, [1e-9, -2], Idx = idx, Alpha = 1);
        %     % with real data: snx = shLowLevel.readSINEX(FILE, Idx = idx)
        %     % on a NEQ SINEX (snx.kind 'NEQ'), N = snx.M, and [a, b] the
        %     % month's row of ts.signalVarianceKaula()
        arguments
            obj
            N double
            sigM double
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shCoefficients_vdkApply", ["Idx" "Alpha"], varargin);
        data = dataArguments_shCoefficients_vdkApply(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);
        end
        idx = opts.Idx;
        if isempty(idx), idx = shLowLevel.shIndex(obj.nmax, Nmin = 2); end
        fwd = namedargs2cell(rmfield(opts, ["Idx", "meta"]));
        x = shLowLevel.vecFromCS(obj.C, obj.S, idx);
        [xf, info] = shLowLevel.vdkApply(x, N, idx.n, sigM, fwd{:});
        [cf, sf] = shLowLevel.csFromVec(xf, idx);
        out = obj;
        rows = idx.minDegree + 1 : idx.Lmax + 1;
        out.C(rows, 1:idx.Lmax + 1) = cf(rows, :);
        out.S(rows, 1:idx.Lmax + 1) = sf(rows, :);
        out.sigmaC = nan(size(obj.C)); out.sigmaS = nan(size(obj.S));
        out.history(end+1) = sprintf( ...
            "VDK filter applied (alpha = %g, %d parameters)", info.alpha, info.P);
    end

    function out = applyDDK(obj, W)
        %APPLYDDK Apply a DDK (order-block-diagonal) decorrelation filter.
        %   OUT = obj.applyDDK(W) with W a filter struct, as
        %   shLowLevel.readDDK("DDK3", DDKFolder = F) returns it, or the
        %   absolute path of a file shLowLevel.readDDK reads (a released
        %   binary Wbd filter file, a .mat file, or the documented ASCII
        %   exchange format). Degrees above the
        %   filter's nmax are set to zero, as the reference filterSH does;
        %   degrees up to it that no block covers (n < 2) pass through
        %   unchanged. Sigmas are NOT propagated
        %   through the filter (set to NaN - use shLowLevel.mcPropagate for
        %   filtered uncertainties).
        %   Outputs
        %     out        (1 x 1) shCoefficients   DDK-decorrelated
        %
        arguments
            obj
            W
        end
        W = shLowLevel.readDDK(W);
        out = obj;
        [out.C, out.S] = shLowLevel.applyDDK(obj.C, obj.S, W);
        out.sigmaC = nan(size(obj.C)); out.sigmaS = nan(size(obj.S));
        out.history(end+1) = sprintf("DDK filter applied (%s, Nmax=%d)", ...
            W.name, W.nmax);
    end

    % ---------------------------------------------------------- gfct, I/O
    function out = evalAt(obj, epoch)
        %EVALAT Evaluate gfct time-variable terms at an epoch.
        %   OUT = g.evalAt(EPOCH) is shLowLevel.shEvalGFCT on this model's
        %   constant part and variable terms.
        %
        %   Inputs
        %     epoch  (1,1) double  decimal year, on the same scale as the
        %            model's t0 values (the reader converts yyyymmdd epochs
        %            of the file to decimal years); any instant, not only a
        %            mid-month one
        %   Outputs
        %     out        (1 x 1) shCoefficients   gfct variable terms evaluated at the epoch;
        %                a static model (no variable terms) keeps its C, S,
        %                with warning shLowLevel:shEvalGFCT:staticModel;
        %                out.epoch is set to EPOCH in both cases
        %
        arguments
            obj
            epoch (1,1) double
        end
        model = struct('C', obj.C, 'S', obj.S, ...
            'variableTerms', obj.variableTerms);
        out = obj;
        [out.C, out.S] = shLowLevel.shEvalGFCT(model, epoch);
        out.epoch = epoch;
        out.history(end+1) = sprintf("gfct evaluated at %.4f", epoch);
    end

    function write(obj, filename, varargin)
        %WRITE Export to an ICGEM .gfc file (round-trip tested).
        %
        %
        %   Inputs
        %     filename  char/string  path of the file to read/write (gzipped .gz accepted where documented)
        %   Options
        %     Comment ("")  free-text comment written into the gfc header
        %     Sidecar (true)  also write "<filename>.provenance.json".
        %             Set false when exporting into a folder that will be
        %             read back as a series: the sidecar is metadata, and
        %             a loose read pattern would otherwise pick it up
        %     TideSystem ("")  "tide_free" | "zero_tide" | "mean_tide" |
        %             "unknown": the tide system the header states (v6.5.0).
        %             Omitted, the field's own (g.tideSystem). Given, it
        %             labels a field whose own is "unknown" - one built in
        %             memory, or taken from an shSeries, which carries none;
        %             nothing is converted
        %
        %   Error identifiers
        %     shCoefficients:write:tideSystemConflict
        %         TideSystem names another system than the field states
        %         (g.tideSystem is not "unknown"): a label is not a
        %         conversion
        arguments
            obj
            filename {mustBeTextScalar}
        end
        arguments (Repeating)
            varargin
        end
        opts = shLowLevel.internal.optionsEntry("shCoefficients_write", string.empty, varargin);
        tide = obj.tideSystem;
        if opts.TideSystem ~= ""
            if tide ~= "unknown" && opts.TideSystem ~= tide
                error('shCoefficients:write:tideSystemConflict', ...
                    ['TideSystem = "%s", but the field states "%s"; write ' ...
                     'labels, it does not convert.'], opts.TideSystem, tide);
            end
            tide = opts.TideSystem;
        end
        cmt = strjoin(obj.history, " | ");
        if strlength(opts.Comment) > 0, cmt = opts.Comment + " | " + cmt; end
        nm = obj.name; if strlength(nm) == 0, nm = "shAnalysis_export"; end
        shLowLevel.writeGFC(filename, obj.C, obj.S, obj.GM, obj.R, ...
            SigmaC = obj.sigmaC, SigmaS = obj.sigmaS, ...
            ModelName = nm, TideSystem = tide, Comment = cmt, ...
            Sidecar = opts.Sidecar);
    end

    % ---------------------------------------------------- tvANS interface
    function x = vec(obj, idx)
        %VEC Pack into a coefficient vector in shLowLevel.shIndex ordering.
        %   Outputs
        %     x          (P x 1) double   coefficients in idx ordering
        %
        %   Error identifiers
        %     shCoefficients:vec:badIndex
        %         idx.Lmax exceeds the field's nmax
        %
        arguments
            obj
            idx (1,1) struct
        end
        if idx.Lmax > obj.nmax
            error('shCoefficients:vec:badIndex', ...
                'idx.Lmax=%d exceeds nmax=%d.', idx.Lmax, obj.nmax);
        end
        x = shLowLevel.vecFromCS(obj.C, obj.S, idx);
    end

    function out = poleTideConvert(obj, varargin)
        %POLETIDECONVERT Move C21/S21 to another mean-pole convention.
        %   OUT = g.poleTideConvert(From = "IERS2010", To = "IERS2018") is
        %   shLowLevel.poleTideConvert(g, ...): it moves C21 and S21 from
        %   the mean-pole model the processing centre removed the pole tide
        %   with to another, at the field's own epoch. That function
        %   documents the two models and the adjustment.
        %
        %   Outputs
        %     out  (1,1) shCoefficients  the converted field, history
        %          appended
        %
        %   Options
        %     From (lane default)  the convention of this field
        %     To (lane default)  the convention to move to
        %     Mode (lane default)  the solid tide, the ocean tide, or both
        %     SolidCoef (lane default)  the solid-tide coefficient
        %     OceanCoefC (lane default)  the ocean-tide coefficient of C21
        %     OceanCoefS (lane default)  the ocean-tide coefficient of S21
        %
        %   Example
        %     g18 = g.poleTideConvert(From = "IERS2010", To = "IERS2018");
        arguments
            obj
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shCoefficients_poleTideConvert", ...
            ["From" "To" "Mode" "SolidCoef" "OceanCoefC" "OceanCoefS"], varargin);
        data = dataArguments_shCoefficients_poleTideConvert(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);   % handed on with the options
        end
        args = namedargs2cell(rmfield(opts, "meta"));
        out = shLowLevel.poleTideConvert(obj, args{:});
    end

    function [a, rec] = slepianProject(obj, G, idx)
        %SLEPIANPROJECT Project this field onto a Slepian basis, and back.
        %   [A, REC] = g.slepianProject(G, IDX) is
        %   shLowLevel.slepianProject(g.C, g.S, G, IDX), with the tapers G
        %   and the index IDX of shLowLevel.slepianBasis. A holds the
        %   Slepian coefficients, REC the field rebuilt from them.
        %
        %   Inputs
        %     G    (P,K) double  Slepian tapers, from shLowLevel.slepianBasis
        %     idx  (1,1) struct  the coefficient index they are ordered by
        %
        %   Outputs
        %     a    (K,1) double  the Slepian coefficients
        %     rec  (1,1) struct  as returned by shLowLevel.slepianProject,
        %          which documents every field
        %
        %   Example
        %     G = shLowLevel.slepianBasis(idx, @(la, lo) double(la > 60));
        %     a = g.slepianProject(G, idx);
        arguments
            obj
            G
            idx
        end
        [a, rec] = shLowLevel.slepianProject(obj.C, obj.S, G, idx);
    end

    function B = regionalBasis(obj, varargin)
        %REGIONALBASIS A local basis for a region, at this field's degree.
        %   B = g.regionalBasis(REGION) is
        %   shLowLevel.regionalBasis(shLowLevel.shIndex(g.nmax), REGION):
        %   radial basis functions, Slepian tapers or the SH basis for a
        %   basin or region, built for the degree this field carries, so
        %   that g.regionalProject(B) cannot meet an index of another
        %   size. That function documents the bases and the projector.
        %
        %   Inputs
        %     region  basin name, handle, polygon or mask, as
        %             shLowLevel.regionalBasis takes it ([] for Type "sh")
        %
        %   Outputs
        %     B  (1,1) struct  the basis, as returned by
        %        shLowLevel.regionalBasis, which documents every field
        %
        %   Options
        %     Nmin (shIndex default)  first degree of the index
        %     Type (lane default)  "rbf" | "slepian" | "mascon" | "sh"
        %     BufferKm (lane default)  growth of the region [km]
        %     Grid (lane default)  "icosahedral" | "reuter"
        %     Level (lane default)  rbf grid level
        %     Kernel (lane default)  "kaula" | "shannon" | "amplitude"
        %     DegreeAmplitude (lane default)  sigma_n for Kernel "amplitude"
        %     Threshold (lane default)  slepian concentration cut
        %     NKeep (lane default)  slepian taper count
        %     CapRadiusKm (lane default)  mascon cap radius [km]
        %     Ocean (lane default)  ocean region: land mass with its sea-level
        %         fingerprint in every column (WP9 9h)
        %     hn (lane default)  load Love numbers h'_n, with Ocean
        %     SeaLevelTol (lane default)  sea-level equation convergence
        %     SeaLevelMaxIter (lane default)  its iteration limit
        %     kn (lane default)  load Love numbers, required by "mascon" and Ocean
        %     EigTol (lane default)  rbf projector eigenvalue cut
        %     R (lane default)  sphere radius [m]
        %     OverSample (lane default)  mask quadrature refinement
        %     BasinFile (lane default)  GeoJSON for a basin name
        %
        %   Example
        %     B = g.regionalBasis("Elbe", Type = "slepian");
        %     a = g.regionalProject(B);
        arguments
            obj
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs, leading] = shLowLevel.internal.optionsEntry( ...
            "shCoefficients_regionalBasis", ...
            ["Nmin", "Type", "BufferKm", "Grid", "Level", "Kernel", "DegreeAmplitude", ...
             "Threshold", "NKeep", "CapRadiusKm", "kn", "Ocean", "hn", "SeaLevelTol", ...
             "SeaLevelMaxIter", "EigTol", "R", "OverSample", "BasinFile"], varargin, 1);
        region = leadingArguments_shCoefficients_regionalBasis(leading{:});
        data = dataArguments_shCoefficients_regionalBasis(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);
        end
        if isfield(opts, 'Nmin')
            idx = shLowLevel.shIndex(obj.nmax, Nmin = opts.Nmin);
            opts = rmfield(opts, 'Nmin');
        else
            idx = shLowLevel.shIndex(obj.nmax);
        end
        args = namedargs2cell(rmfield(opts, "meta"));
        B = shLowLevel.regionalBasis(idx, region, args{:});
    end

    function [a, rec] = regionalProject(obj, B)
        %REGIONALPROJECT This field in a regional basis, and back.
        %   [A, REC] = g.regionalProject(B) is
        %   shLowLevel.regionalProject(g.C, g.S, B): A holds the
        %   coefficients in the basis B of g.regionalBasis,
        %   REC the field rebuilt from them.
        %
        %   Inputs
        %     B  (1,1) struct  a basis from regionalBasis
        %
        %   Outputs
        %     a    (K,1) double  basis coefficients
        %     rec  (1,1) struct  as returned by shLowLevel.regionalProject,
        %          which documents every field
        %
        %   Example
        %     B = g.regionalBasis("Elbe");
        %     [a, rec] = g.regionalProject(B);
        arguments
            obj
            B (1,1) struct
        end
        [a, rec] = shLowLevel.regionalProject(obj.C, obj.S, B);
    end

    function [rec, info] = regionalNEQ(obj, B, varargin)
        %REGIONALNEQ This field as an observation in a regional basis.
        %   [REC, INFO] = g.regionalNEQ(B) is shLowLevel.regionalNEQ(B,
        %   "solution", ...) with this field's coefficients in B.idx order
        %   as the data and their formal sigmas, squared, as the diagonal
        %   covariance: one GRACE solution as a normal equation in the
        %   basis B of g.regionalBasis, ready for shLowLevel.neqCombine
        %   and the regional Kalman filter. Cov replaces the formal
        %   sigmas, e.g. with the full covariance of a SINEX file.
        %
        %   Inputs
        %     B  (1,1) struct  a basis from regionalBasis
        %
        %   Outputs
        %     rec   (1,1) struct  as returned by shLowLevel.regionalNEQ,
        %           which documents every field
        %     info  (1,1) struct  as returned by shLowLevel.regionalNEQ,
        %           which documents every field
        %
        %   Options
        %     Cov ([])   (P,P) or (P,1) double  covariance of the
        %                coefficients in B.idx order; [] takes the formal
        %                sigmas
        %     Name (lane default)  label of the contribution
        %
        %   Example
        %     B = g.regionalBasis("Elbe");
        %     rec = g.regionalNEQ(B);
        %
        %   Error identifiers
        %     shCoefficients:regionalNEQ:noSigmas
        %         no Cov was given and the field carries no formal sigmas
        arguments
            obj
            B (1,1) struct
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shCoefficients_regionalNEQ", ["Cov" "Name"], varargin);
        data = dataArguments_shCoefficients_regionalNEQ(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);
        end
        idx = B.idx;
        l = shLowLevel.vecFromCS(obj.C, obj.S, idx);
        cov = opts.Cov;
        if isempty(cov)
            if isempty(obj.sigmaC) || isempty(obj.sigmaS)
                error('shCoefficients:regionalNEQ:noSigmas', ...
                    ['This field carries no formal sigmas: give Cov, the ' ...
                     'covariance of its coefficients in B.idx order.']);
            end
            cov = shLowLevel.vecFromCS(obj.sigmaC, obj.sigmaS, idx) .^ 2;
        end
        opts = rmfield(opts, 'Cov');
        args = namedargs2cell(rmfield(opts, "meta"));
        [rec, info] = shLowLevel.regionalNEQ(B, "solution", "Solution", l, ...
            "Cov", cov, args{:});
    end

    function [b, info] = basinKernel(obj, region, varargin)
        %BASINKERNEL A basin kernel in the index basinAverage reads.
        %   [B, INFO] = g.basinKernel(REGION) is
        %   shLowLevel.basinKernel(shLowLevel.shIndex(g.nmax), REGION): the
        %   band-limited indicator of REGION in the ordering g.basinAverage
        %   and ts.basinAverage require, so a kernel built here cannot meet
        %   them in another. That function documents the quadrature, the
        %   buffer and the taper.
        %
        %   Inputs
        %     region  handle f(latDeg, lonDeg), K x 2 polygon [lat lon] or
        %             mask, as shLowLevel.basinKernel takes it
        %
        %   Outputs
        %     b     (P,1) double  the kernel in shLowLevel.shIndex(g.nmax)
        %           ordering
        %     info  (1,1) struct  as returned by shLowLevel.basinKernel,
        %           which documents every field
        %
        %   Options
        %     BufferKm (lane default)  growth (> 0) or shrinkage of the
        %         region [km]
        %     TaperKm (lane default)  Gaussian taper radius [km]
        %     R (lane default)  sphere radius for the km conversions [m]
        %     OverSample (lane default)  quadrature refinement factor
        %
        %   Example
        %     b = g.basinKernel([-10 100; -10 140; 25 140; 25 100]);
        %     avg = g.basinAverage(b);
        arguments
            obj
            region
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shCoefficients_basinKernel", ["BufferKm" "TaperKm" "R" "OverSample"], varargin);
        data = dataArguments_shCoefficients_basinKernel(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);   % handed on with the options
        end
        args = namedargs2cell(rmfield(opts, "meta"));
        [b, info] = shLowLevel.basinKernel(shLowLevel.shIndex(obj.nmax), ...
            region, args{:});
    end

    function [k, info] = sensitivityKernel(obj, region, varargin)
        %SENSITIVITYKERNEL A tailored basin kernel in basinAverage's index.
        %   [K, INFO] = g.sensitivityKernel(REGION) is
        %   shLowLevel.sensitivityKernel(shLowLevel.shIndex(g.nmax), REGION):
        %   the Swenson-Wahr kernel that trades leakage against noise, in
        %   the ordering g.basinAverage and ts.basinAverage require. That
        %   function documents the trade-off, Alpha and INFO. Noise and
        %   FarField, when given, are in the same shLowLevel.shIndex(g.nmax)
        %   ordering.
        %
        %   Inputs
        %     region  handle f(latDeg, lonDeg), K x 2 polygon [lat lon] or
        %             mask, as shLowLevel.sensitivityKernel takes it
        %
        %   Outputs
        %     k     (P,1) double  the kernel in shLowLevel.shIndex(g.nmax)
        %           ordering
        %     info  (1,1) struct  as returned by shLowLevel.sensitivityKernel,
        %           which documents every field
        %
        %   Options
        %     Alpha (lane default)  weight of the noise against the leakage
        %     Noise (lane default)  error covariance or sigmas, in index
        %         ordering
        %     FarField (lane default)  per-coefficient far-field weight
        %     BufferKm (lane default)  growth of the region [km]
        %     TaperKm (lane default)  Gaussian taper radius [km]
        %     R (lane default)  sphere radius for the km conversions [m]
        %     OverSample (lane default)  quadrature refinement factor
        %
        %   Example
        %     k = g.sensitivityKernel([-10 100; -10 140; 25 140; 25 100], ...
        %         Alpha = 1);
        %     avg = g.basinAverage(k);
        arguments
            obj
            region
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shCoefficients_sensitivityKernel", ...
            ["Alpha" "Noise" "FarField" "BufferKm" "TaperKm" "R" "OverSample"], varargin);
        data = dataArguments_shCoefficients_sensitivityKernel(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);   % handed on with the options
        end
        args = namedargs2cell(rmfield(opts, "meta"));
        [k, info] = shLowLevel.sensitivityKernel( ...
            shLowLevel.shIndex(obj.nmax), region, args{:});
    end

    function [W, info] = designFilter(obj, varargin)
        %DESIGNFILTER A DDK-class filter built from this field's own errors.
        %   [W, INFO] = g.designFilter() is
        %   shLowLevel.designFilter(g.sigmaC, g.sigmaS): the Wiener-type
        %   decorrelation filter from G's formal sigmas, in the block format
        %   g.applyDDK takes. With Noise (and Idx) a full covariance is used
        %   instead and the sigmas are not read. That function documents the
        %   construction. A field without formal sigmas passes NaN, which
        %   the lane refuses unless Noise is given.
        %
        %   Inputs
        %     none beyond the object
        %
        %   Outputs
        %     W     (1,1) struct  the filter, as returned by
        %           shLowLevel.designFilter, which documents every field
        %     info  (1,1) struct  as returned by shLowLevel.designFilter
        %
        %   Options
        %     Alpha (lane default)  regularisation weight
        %     KaulaRMS (lane default)  signal RMS of the Kaula rule
        %     DegVar (lane default)  per-degree signal variance
        %     Noise (lane default)  full noise covariance in Idx ordering
        %     Signal (lane default)  full signal covariance in Idx ordering
        %     Idx (lane default)  shLowLevel.shIndex struct of Noise/Signal
        %     Nmin (lane default)  first filtered degree
        %     Name (lane default)  label stored in W.name
        %     Removed in 11.0.0: Kaula (use KaulaRMS). It stays declared
        %         only to raise removedName: MATLAB would take it as a
        %         prefix of KaulaRMS
        %
        %   Error identifiers
        %     shCoefficients:designFilter:removedName
        %         Kaula was given; it was removed in 11.0.0 (use KaulaRMS)
        %
        %   Example
        %     W = g.designFilter(Alpha = 1);
        %     gF = g.applyDDK(W);
        arguments
            obj
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shCoefficients_designFilter", ...
            ["Alpha" "KaulaRMS" "DegVar" "Noise" "Signal" "Idx" "Nmin" "Name" "Kaula"], varargin);
        data = dataArguments_shCoefficients_designFilter(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);
        end
        if isfield(opts, 'Kaula')
            error('shCoefficients:designFilter:removedName', ...
                'Kaula was removed in 11.0.0; use KaulaRMS.');
        end
        sc = obj.sigmaC; ss = obj.sigmaS;
        if isempty(sc), sc = nan(size(obj.C)); end
        if isempty(ss), ss = nan(size(obj.S)); end
        args = namedargs2cell(rmfield(opts, "meta"));
        [W, info] = shLowLevel.designFilter(sc, ss, args{:});
    end

    function out = mcPropagate(obj, fun, varargin)
        %MCPROPAGATE Monte-Carlo uncertainty of any functional of this field.
        %   OUT = g.mcPropagate(FUN) is shLowLevel.mcPropagate(FUN, g): it
        %   draws samples of G consistent with its formal sigmas (or with
        %   Cov in Idx ordering), pushes each through FUN and returns the
        %   sample mean and sigma. That function documents the sampling
        %   models.
        %
        %   Inputs
        %     fun  function handle  y = fun(gs), gs an shCoefficients
        %          sample, y numeric of a fixed size
        %
        %   Outputs
        %     out  (1,1) struct  as returned by shLowLevel.mcPropagate,
        %          which documents every field
        %
        %   Options
        %     N (lane default)  number of samples
        %     Cov (lane default)  full covariance in Idx ordering
        %     Idx (lane default)  shLowLevel.shIndex struct of Cov
        %     Seed (lane default)  rng seed
        %     KeepSamples (lane default)  also return the samples
        %
        %   Example
        %     b = g.basinKernel([-10 100; -10 140; 25 140; 25 100]);
        %     out = g.mcPropagate(@(gs) gs.basinAverage(b), N = 500, Seed = 1);
        arguments
            obj
            fun (1,1) function_handle
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shCoefficients_mcPropagate", ["N" "Cov" "Idx" "Seed" "KeepSamples"], varargin);
        data = dataArguments_shCoefficients_mcPropagate(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);   % handed on with the options
        end
        args = namedargs2cell(rmfield(opts, "meta"));
        out = shLowLevel.mcPropagate(fun, obj, args{:});
    end

    function disp(obj)
        %DISP Compact display: size, epoch, GM/R, processing history.
        %   disp(G) prints one header line with the model name, one
        %   contract line (nmax, epoch, product type, tide system, GM,
        %   R), whether formal sigmas are attached and how many gfct
        %   variable terms are carried, followed by the processing
        %   history. Called automatically when an shCoefficients object
        %   is shown without a semicolon.
        %
        %   Inputs
        %     obj  (1,1) shCoefficients  the coefficient set to display
        %   Outputs
        %     none - the summary is written to the command window
        %
        %   Example
        %     g = shCoefficients.read("ITSG-Grace2018_n60_2008-04.gfc");
        %     disp(g)                            % degree, epoch, history
        %
        %   Developed by Matthias Weigelt with the help of Claude (Fable 5).
        fprintf('  shCoefficients: %s\n', obj.name);
        fprintf('    nmax=%d | epoch=%.4f | product=%s | tide=%s | GM=%.6e | R=%.1f\n', ...
            obj.nmax, obj.epoch, obj.productType, obj.tideSystem, obj.GM, obj.R);
        fprintf('    sigmas: %s | variableTerms: %d\n', ...
            string(~isempty(obj.sigmaC)), numel(obj.variableTerms));
        fprintf('    history:\n');
        fprintf('      %s\n', obj.history);
    end
end

methods (Static)
    function obj = read(filename, varargin)
        %READ Read an ICGEM .gfc/.gfct/.gfc.gz file into an shCoefficients.
        %   G = shCoefficients.read(FILE) parses product type and mid-epoch
        %   from standard GRACE L2 filenames (GSM/GAA/GAB/GAC/GAD-2_...);
        %   override with Epoch=..., ProductType=... when needed.
        %
        %   Inputs
        %     filename  char/string  path of the file to read/write (gzipped .gz accepted where documented)
        %   Outputs
        %     obj        (1 x 1) shCoefficients   parsed gfc/gfct(.gz) with GM, R, sigmas, variable terms, Epoch= as given
        %
        %   Options
        %     Epoch (NaN)  decimal year; NaN takes it from the file name
        %     ProductType ("")  product code; "" takes it from the file
        %         name ("static" for a file without epoch or time terms)
        %
        arguments
            filename {mustBeTextScalar}
        end
        arguments (Repeating)
            varargin
        end
        opts = shLowLevel.internal.optionsEntry("shCoefficients_read", string.empty, varargin);
        m = shLowLevel.shReadGFC(char(filename));
        meta = shLowLevel.parseGraceFilename(filename);
        ep = opts.Epoch;
        if isnan(ep), ep = meta.epoch; end
        pt = opts.ProductType;
        if strlength(pt) == 0
            pt = meta.productType;
            if pt == "unknown" && isempty(m.variableTerms) ...
                    && ~isfinite(ep)
                pt = "static";
            end
        end
        ts = "unknown"; nm = "";
        if isfield(m.header, 'tide_system'), ts = string(m.header.tide_system); end
        if isfield(m.header, 'modelname'),   nm = string(m.header.modelname); end
        [~, base, ext] = fileparts(char(filename));
        if strlength(nm) == 0
            % headers without modelname (COST-G GSM among them) used to
            % leave the name empty all the way into shSeries.names; the
            % filename stem is always available and always identifying
            nm = string(base);
        end
        obj = shCoefficients(m.C, m.S, SigmaC = m.sigmaC, SigmaS = m.sigmaS, ...
            GM = m.GM, R = m.R, Epoch = ep, ProductType = pt, ...
            TideSystem = ts, Name = nm, Header = m.header, ...
            VariableTerms = m.variableTerms, ...
            History = sprintf("read %s%s (Nmax=%d)", base, ext, m.nmax));
    end

    function obj = fromVec(x, idx, like)
        %FROMVEC Unpack a shLowLevel.shIndex-ordered vector into an shCoefficients.
        %   G = shCoefficients.fromVec(X, IDX, LIKE) copies GM/R and other
        %   metadata from the template LIKE (an shCoefficients).
        %   Inputs
        %     like  template shCoefficients supplying GM, R and metadata
        %
        %   Outputs
        %     obj        (1 x 1) shCoefficients   rebuilt from x; the size comes from
        %                IDX; GM, R, epoch, productType, tideSystem, name
        %                (+ "_fromVec") and history come from LIKE; its
        %                sigmas, header and
        %                variableTerms are NOT copied
        %
        arguments
            x (:,1) double
            idx (1,1) struct
            like (1,1) shCoefficients
        end
        [cnm, snm] = shLowLevel.csFromVec(x, idx);
        obj = shCoefficients(cnm, snm, GM = like.GM, R = like.R, ...
            Epoch = like.epoch, ProductType = like.productType, ...
            TideSystem = like.tideSystem, Name = like.name + "_fromVec", ...
            History = [like.history; "rebuilt from vector"]);
    end

    function [obj, info] = analysis(grid, latDeg, lonDeg, nmax, varargin)
        %ANALYSIS Spherical harmonic analysis: gridded/scattered data ->
        %   Stokes coefficients (the inverse of synthesis).
        %
        %   [OBJ, INFO] = shCoefficients.analysis(GRID, LAT, LON, NMAX,
        %       Quantity=..., Method=..., Weights=..., Kaula=..., ...)
        %   estimates an shCoefficients object from a ring grid
        %   (GRID nlat x nlon, uniform full-circle LON: exact fast
        %   per-order solver) or from scattered points (equal-length
        %   GRID/LAT/LON vectors: full least squares). See
        %   shLowLevel.shAnalysisGrid for the estimation options, the Kaula
        %   regularization needed for under-determined sampling, and the
        %   exactness guarantees. GM/R/Epoch/Name flow into the object.
        %
        %   Inputs
        %     grid    (nlat x nlon) or (P,1) double  the values to analyse
        %     latDeg  (1,nlat) or (P,1) double  latitudes [deg, geocentric]
        %     lonDeg  (1,nlon) or (P,1) double  longitudes [deg]
        %     nmax    (1,1) double  maximum degree of the result
        %   Options
        %     Quantity ("geoid")  physical quantity of the grid values;
        %         its kernel is divided out, see shLowLevel.kernelFactors
        %     Method ("auto")  "auto" | "rings" | "ls", see shAnalysisGrid
        %     Weights ("none") ("none" | "coslat") latitude weighting
        %     Kaula (0)     (1 x 1) Kaula regularization for "ls"
        %     NoiseSigma ([])  (1 x 1) data sigma in the units of GRID that
        %         the Kaula prior is weighed against; [] implies 1 grid
        %         unit. See shLowLevel.shAnalysisGrid
        %     kn ([])  load Love numbers, degrees 0..nmax, required for
        %         Quantity="ewh" (user-supplied, never hardcoded)
        %     hn ([])  vertical-deformation Love numbers, degrees 0..nmax
        %     RhoEarth (5517)  mean Earth density [kg/m^3] in the EWH kernel
        %     RhoWater (1000)  water density [kg/m^3] in the EWH kernel
        %     Removed in 11.0.0: rho_ave, rho_water (use RhoEarth, RhoWater).
        %     LatType ("geocentric")  "geocentric" | "geodetic": how latDeg
        %         is interpreted; geodetic values are converted with
        %         Flattening before evaluation
        %     Flattening (1/298.257223563)  flattening of the reference
        %         ellipsoid for that conversion (WGS84; overridable,
        %         never silently assumed)
        %     GM (3.986004415e14), R (6378136.3), Epoch (NaN)  stored on
        %         the returned object
        %     Name ("analysis")  (1 x 1) string stored as the object name
        %     Fill (NaN)  the value that replaces NaN in GRID - e.g. 0 where a
        %         land-only grid has no ocean value. NaN, the default,
        %         refuses a grid that holds NaN: what the gaps mean is the
        %         caller's call, and NaN would otherwise reach every
        %         coefficient without an error (v5.8.0)
        %
        %   Outputs
        %     obj        (1 x 1) shCoefficients   Stokes coefficients estimated from the grid (exact on ring grids; Kaula for scattered points)
        %     info       (1,1) struct   the estimation diagnostics, as
        %                returned by shLowLevel.shAnalysisGrid
        %
        %   Error identifiers
        %     shCoefficients:analysis:nanInGrid
        %         GRID holds NaN and no Fill was given
        %
        arguments
            grid double
            latDeg double
            lonDeg double
            nmax (1,1) double
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shCoefficients_analysis", ["NoiseSigma" "kn" "hn"], varargin);
        data = dataArguments_shCoefficients_analysis(dataPairs{:});
        nNaN = nnz(isnan(grid));
        if nNaN > 0
            if isnan(opts.Fill)
                error('shCoefficients:analysis:nanInGrid', ...
                    ['GRID holds %d NaN value(s) - a land-only or masked ' ...
                     'grid. analysis will not decide what they mean: pass ' ...
                     'Fill = value (0 for "no mass there").'], nNaN);
            end
            grid(isnan(grid)) = opts.Fill;
        end
        if opts.LatType == "geodetic"
            latDeg = shLowLevel.geodetic2geocentric(latDeg, ...
                Flattening = opts.Flattening);
        end
        [C, S, info] = shLowLevel.shAnalysisGrid(grid, latDeg, lonDeg, nmax, ...
            Method = opts.Method, Quantity = char(opts.Quantity), ...
            GM = opts.GM, R = opts.R, kn = data.kn, hn = data.hn, ...
            RhoEarth = opts.RhoEarth, RhoWater = opts.RhoWater, ...
            Weights = opts.Weights, Kaula = opts.Kaula, ...
            NoiseSigma = data.NoiseSigma);
        obj = shCoefficients(C, S, GM = opts.GM, R = opts.R, ...
            Epoch = opts.Epoch, Name = opts.Name, ProductType = "analysis", ...
            History = sprintf("SH analysis (%s, %d points, residRMS %.3g)", ...
                info.method, info.nPoints, info.residRMS));
    end
end

methods (Static, Access = private)
    function [a, b] = checkPair(a, b, opname)
        if ~isa(a, 'shCoefficients') || ~isa(b, 'shCoefficients')
            error('shCoefficients:operands:badInput', ...
                '%s requires two shCoefficients objects.', opname);
        end
        if a.nmax ~= b.nmax
            error('shCoefficients:operands:sizeMismatch', ...
                'nmax differs (%d vs %d) - use truncate() first.', ...
                a.nmax, b.nmax);
        end
        % GM to 1e-12 relative: 3.986004415e14 against ...418e14 (7.5e-10)
        % moves C00 by 7.5e-10 under the exact rescale - 4.8 mm of geoid
        if abs(a.GM - b.GM) > 1e-12 * a.GM || abs(a.R - b.R) > 1e-9 * a.R
            error('shCoefficients:operands:constantsMismatch', ...
                ['GM/R differ between operands - convert first with ' ...
                 'toReference(GM=..., R=...) (exact spectral rescaling).']);
        end
        % two STATED tide systems must agree (IERS 2010 eq. 6.13: the
        % permanent tide differs C20 by 4.2e-9); "unknown" or "" passes
        ta = lower(strtrim(a.tideSystem)); tb = lower(strtrim(b.tideSystem));
        if ~any(ta == ["", "unknown"]) && ~any(tb == ["", "unknown"]) && ta ~= tb
            error('shCoefficients:operands:tideMismatch', ...
                ['%s: the operands are "%s" and "%s"; their C20 differ by ' ...
                 'the permanent tide (IERS 2010 eq. 6.13). Convert one ' ...
                 'first; nothing is converted silently.'], ...
                opname, a.tideSystem, b.tideSystem);
        end
    end

    function checkEpochs(a, b, tol, opname)
        if isfinite(a.epoch) && isfinite(b.epoch) && abs(a.epoch - b.epoch) > tol
            error('shCoefficients:operands:epochMismatch', ...
                '%s: epochs %.4f and %.4f differ by more than %.3f yr.', ...
                opname, a.epoch, b.epoch, tol);
        end
    end

    function t = combinedType(ta, tb, sym)
        gax = ["GAA","GAB","GAC","GAD"];
        if ta == "GSM" && any(tb == gax)
            t = "GSM" + sym + tb;
        elseif tb == "GSM" && any(ta == gax)
            t = "GSM" + sym + ta;
        elseif ta == tb
            t = ta;
        else
            t = "combined";
        end
    end

end

methods (Access = private)
    function out = combine(a, b, sgn, newType)
        out = a;
        out.C = a.C + sgn * b.C;
        out.S = a.S + sgn * b.S;
        if ~isempty(a.sigmaC) && ~isempty(b.sigmaC)
            out.sigmaC = sqrt(a.sigmaC.^2 + b.sigmaC.^2);
        else
            out.sigmaC = [];
        end
        if ~isempty(a.sigmaS) && ~isempty(b.sigmaS)
            out.sigmaS = sqrt(a.sigmaS.^2 + b.sigmaS.^2);
        else
            out.sigmaS = [];
        end
        out.productType = newType;
        out.variableTerms = [];
        if sgn > 0
            out.history(end+1) = sprintf("plus: %s + %s -> %s", ...
                a.productType, b.productType, newType);
        else
            out.history(end+1) = "minus";
        end
    end
end
end

function [C, S] = leadingArguments_shCoefficients(C, S)
% The optional positional arguments, as the arguments block declared them.
arguments
    C double = 0
    S double = 0
end
end

function data = dataArguments_shCoefficients(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.SigmaC double = []
    data.SigmaS double = []
    data.Header struct = struct()
    data.VariableTerms = []
    data.History string = string.empty(0,1)
end
end

function data = dataArguments_shCoefficients_compare(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.LatDeg
    data.LonDeg
    data.Quantity
    data.kn
    data.Mask
    data.Names
    data.Plot
end
end

function Sval = leadingArguments_shCoefficients_setCoefficient(Sval)
% The optional positional arguments, as the arguments block declared them.
arguments
    Sval (1,1) double = NaN
end
end

function data = dataArguments_shCoefficients_setCoefficient(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.SigmaC (1,1) double = NaN
    data.SigmaS (1,1) double = NaN
end
end

function data = dataArguments_shCoefficients_spectrum(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Names
    data.Units
    data.Field
    data.Ax
    data.Kaula
    data.MarkCrossover
    data.Quantity
end
end

function data = dataArguments_shCoefficients_triangle(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Nmax
    data.CLim
    data.Ax
    data.RefC
    data.RefS
end
end

function data = dataArguments_shCoefficients_synthesis(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.kn double = []
    data.hn double = []
end
end

function data = dataArguments_shCoefficients_subtractNormalField(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.a
    data.f
end
end

function data = dataArguments_shCoefficients_map(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.kn double = []
    data.hn double = []
    data.Basemap (1,1) struct = struct()
    data.GeoArgs cell = {}
end
end

function data = dataArguments_shCoefficients_deformation(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.kn double
    data.hn double
    data.ln double
end
end

function data = dataArguments_shCoefficients_gradient(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.kn double = []
    data.hn double = []
end
end

function data = dataArguments_shCoefficients_toGrid(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.kn double = []
    data.hn double = []
end
end

function data = dataArguments_shCoefficients_errorMap(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Cov double = []
    data.Idx = []
    data.Quantity
    data.kn
    data.hn
    data.Height
end
end

function data = dataArguments_shCoefficients_synthesisPoints(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Quantity
    data.Nmin
    data.Method
    data.ClenshawFrom
    data.MaxMemGB
end
end

function data = dataArguments_shCoefficients_gradientTensor(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Height
    data.Nmin
end
end

function data = dataArguments_shCoefficients_vdkApply(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Idx = []
    data.Alpha
end
end

function data = dataArguments_shCoefficients_poleTideConvert(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.From
    data.To
    data.Mode
    data.SolidCoef
    data.OceanCoefC
    data.OceanCoefS
end
end

function region = leadingArguments_shCoefficients_regionalBasis(region)
% The optional positional arguments, as the arguments block declared them.
arguments
    region = []
end
end

function data = dataArguments_shCoefficients_regionalBasis(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Nmin
    data.Type
    data.BufferKm
    data.Grid
    data.Level
    data.Kernel
    data.DegreeAmplitude
    data.Threshold
    data.NKeep
    data.CapRadiusKm
    data.kn
    data.Ocean
    data.hn
    data.SeaLevelTol
    data.SeaLevelMaxIter
    data.EigTol
    data.R
    data.OverSample
    data.BasinFile
end
end

function data = dataArguments_shCoefficients_regionalNEQ(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Cov double = []
    data.Name
end
end

function data = dataArguments_shCoefficients_basinKernel(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.BufferKm
    data.TaperKm
    data.R
    data.OverSample
end
end

function data = dataArguments_shCoefficients_sensitivityKernel(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Alpha
    data.Noise
    data.FarField
    data.BufferKm
    data.TaperKm
    data.R
    data.OverSample
end
end

function data = dataArguments_shCoefficients_designFilter(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Alpha
    data.KaulaRMS
    data.DegVar
    data.Noise
    data.Signal
    data.Idx
    data.Nmin
    data.Name
    data.Kaula
end
end

function data = dataArguments_shCoefficients_mcPropagate(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.N
    data.Cov
    data.Idx
    data.Seed
    data.KeepSamples
end
end

function data = dataArguments_shCoefficients_analysis(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.NoiseSigma double = []
    data.kn double = []
    data.hn double = []
end
end
