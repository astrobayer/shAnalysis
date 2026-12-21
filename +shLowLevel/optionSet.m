function varargout = optionSet(target, varargin)
%OPTIONSET Complete, check and stamp the options of a function.
%
%   TARGETS = SHLOWLEVEL.OPTIONSET() lists the targets: one per function of
%   the toolbox that takes name-value options (a class method:
%   Class_method, e.g. "shSeries_filter").
%
%   OPTS = SHLOWLEVEL.OPTIONSET(TARGET, Name, Value, ...) returns every
%   option of TARGET as a field, with its default where none was given,
%   checked against the target's schema, and a stamp OPTS.meta with a
%   SHA-256 of the content for a run record. Every function completes and
%   checks its options in the same way on entry (ci-admin's options
%   standard, docs/OPTIONS_STANDARD.md); this function is needed only to
%   prepare, inspect, save or reuse them. A struct may stand before the
%   pairs (OPTIONSET(TARGET, PARTIAL, Name, Value, ...)); pairs win.
%
%   T = SHLOWLEVEL.OPTIONSET(TARGET, "-doc") returns the table of the
%   options (printed when no output is asked for). The flags "-save" FILE,
%   "-load" FILE, "-preset" NAME and "-check" "static"|"resources" are
%   described in the engine (private/optionsEngine.m).
%
%   What a function takes as data (series, coefficient matrices, masks,
%   handles, the names a class method hands on to the function it calls)
%   is no option and is not in OPTS; it is passed as before.
%
%   Inputs
%     target   (1,1) string  a target; omitted: the list of targets
%     partial  (1,1) struct  options given so far (may be a stamped result)
%     Name     (1,1) string  an option of the target, exact and
%                            case-sensitive, or a flag
%     Value    any           its value
%
%   Outputs
%     opts     (1,1) struct  every option in the schema's order, and .meta
%                            (.target, .schemaVersion, .engine, .level,
%                            .assumed, .hash)
%     targets  (1,n) string  the targets
%     T        (n,6) table   Name, Class, Size, Default, Kind, Description
%
%   Example
%     o = shLowLevel.optionSet("shSynthesis", Quantity = "ewh");
%     shLowLevel.optionSet("shSynthesis", "-doc")
%
%   Error identifiers
%     shLowLevel:options:unknownTarget
%         TARGET is not a target of the toolbox
%     shLowLevel:options:unknownName
%         a name is no option of the target (the nearest name is named)
%     shLowLevel:options:badType
%         a value of a class the option does not take
%     shLowLevel:options:badSize
%         a value of a size the option does not take
%     shLowLevel:options:badRange
%         a value outside the option's range
%     shLowLevel:options:notAllowed
%         a value outside the option's admitted values
%     shLowLevel:options:badValue
%         a value refused by the option's own check
%     Several problems of one call are ONE error; each is a cause
%     (ME.cause{k}).
%
%   See also shLowLevel.internal.optionsEntry
%
%   The engine is the common one of the astrobayer toolboxes, carried word
%   for word (private/optionsEngine.m; its version in opts.meta.engine).
%   Generated 2026-12-19 00:50 UTC by convertToEngine.py; house style
%   2026-12-19 02:55 UTC, Claude (Opus 5.5).
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).
if nargin < 1
    target = "";
end
out = optionsEngine(optionsSchemas(), "shLowLevel", target, varargin{:});
if nargout == 0 && istable(out)
    shLowLevel.internal.logbook(formattedDisplayText(out));   % R8
else
    varargout{1} = out;
end
end
