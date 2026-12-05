function val = synthesisPoints(C, S, GM, R, latDeg, lonDeg, r, opts)
%SYNTHESISPOINTS Gravity field quantities at arbitrary 3-D points.
%
%   VAL = shLowLevel.synthesisPoints(C, S, GM, R, LATDEG, LONDEG, RGEO)
%   evaluates the spherical harmonic expansion POINTWISE at positions
%   given by equal-length vectors of geocentric latitude [deg],
%   longitude [deg] and geocentric radius [m] - satellite altitudes,
%   scattered stations, profiles - including the upward continuation
%   (R/r)^n that grid synthesis on the sphere cannot provide:
%     potential            T  = GM/r    sum_n (R/r)^n  sum_m Pnm (C cos + S sin)
%     gravity_disturbance  dg = GM/r^2  sum_n (n+1)(R/r)^n ...   ( = -dT/dr )
%     gravity_anomaly      Dg = GM/r^2  sum_n (n-1)(R/r)^n ...
%   Fully normalized coefficients, C(n+1,m+1) layout, geocentric
%   latitudes (house conventions). Python-validated: pinned reference
%   values at the surface and at 450 km altitude, and the radial
%   derivative identity dg = -dT/dr to 3e-10 (tools/validate_sh
%   pointwise block; pins in testCorrectness/testSynthesisPoints).
%
%   On the reference ellipsoid (v5.5.0): this function already takes a
%   radius per point, so it needs no Surface option - pass
%   RGEO = shLowLevel.ellipsoidRadius(LATDEG) + h, the same r(phi) that
%   shLowLevel.shSynthesis uses for Surface = "ellipsoid".
%
%   Two summations, same series (v5.1.0)
%     "direct"    builds Pbar_nm and contracts it against the
%                 coefficients, one point at a time. Pbar is computed for
%                 a CHUNK of points per call to shLowLevel.legendreALF
%                 (which accepts a latitude vector), so the recursion runs
%                 once per chunk instead of once per point. The per-point
%                 reduction is unchanged, so results are BITWISE identical
%                 to v5.0.3 and earlier. Cost grows linearly with the
%                 number of points; memory is bounded by MaxMemGB.
%     "clenshaw"  reorders the same double sum by ORDER, and evaluates
%                 each order's degree sum by Clenshaw summation
%                 (Holmes & Featherstone 2002 - the paper this toolbox
%                 already follows for legendreALF). Pbar is NEVER formed:
%                 memory is O(nmax + P) rather than O(nmax^2) per point,
%                 which is what makes very high degree reachable at all.
%                 The degree sums are carried at the same 1e-280 scale as
%                 Pbar_mm, so neither overflows nor underflows near the
%                 poles: at nmax 2190, lat 60/70/89 deg and r = R and
%                 R + 450 km it agrees with "direct" to 4.5e-15 (potential)
%                 and 6.6e-14 (disturbance) relative to the field RMS.
%                 The recursion is vectorised ACROSS POINTS, so its cost
%                 is nearly independent of the point count.
%     In MATLAB "clenshaw" is the faster of the two at every point count,
%     because "direct" is bounded by shLowLevel.legendreALF, which
%     "clenshaw" never calls; "auto" therefore takes "clenshaw" (see
%     ClenshawFrom).
%
%   Clenshaw is not bitwise, and cannot be: it sums the same terms in a
%   different order. It is validated against the direct path and against
%   a 60-digit reference in tools/dev/validate_points_clenshaw.py; both
%   paths land within a few tens of eps of the truth and neither
%   dominates the other.
%
%   Inputs
%     C, S    (n1,n1) double  fully normalized Stokes coefficients,
%             C(n+1,m+1), equal size
%     GM      (1,1) double    gravitational constant [m^3/s^2]
%     R       (1,1) double    reference radius of the coefficients [m]
%     latDeg  (P,1) double    geocentric latitudes [deg]
%     lonDeg  (P,1) double    longitudes [deg]
%     r       (P,1) double    geocentric radii [m]
%
%   Options
%     Quantity ("potential")  "potential" [m^2/s^2] |
%                             "gravity_disturbance" | "gravity_anomaly"
%                             (both [m/s^2]; multiply by 1e5 for mGal),
%                             the names shLowLevel.kernelFactors uses.
%                             "disturbance" and "anomaly" are DEPRECATED
%                             since 10.5.0: use "gravity_disturbance" and
%                             "gravity_anomaly"; removed in 11.0.0
%     Nmin (2)           first degree included (0 evaluates the
%                             full field including the central term).
%                             shSynthesis defaults to 0; pass Nmin when
%                             comparing
%     Method ("auto")    "auto" | "direct" | "clenshaw" - which
%                             summation to use; "auto" chooses "clenshaw"
%                             once the point count reaches ClenshawFrom
%     ClenshawFrom (1)   point count at or above which "auto" switches to
%                             "clenshaw"; the default 1 means always.
%                             Raise it to force "direct" (the bitwise
%                             path) for short lists
%     MaxMemGB (4)       memory budget for the "direct" path's Legendre
%                             block; the chunk size follows from it and
%                             from nmax. Ignored by "clenshaw", which
%                             never allocates one
%
%   Outputs
%     val        (P,1) double  quantity at each point
%
%   Example
%     % the J2 (C_20) field alone, at two points 450 km above R
%     C = zeros(3); S = zeros(3); C(3,1) = -4.84165e-4;
%     GM = 3.986004415e14; R = 6378136.3;
%     dg = shLowLevel.synthesisPoints(C, S, GM, R, [10; 12], [100; 101], ...
%         (R + 450e3) * [1; 1], Quantity = "gravity_disturbance") * 1e5  % mGal
%
%   Error identifiers
%     shLowLevel:synthesisPoints:sizeMismatch
%         latDeg, lonDeg and r differ in length, or C and S in size
%     shLowLevel:synthesisPoints:deprecatedName
%         warning - Quantity was "disturbance" or "anomaly"; it is used as
%         "gravity_disturbance" or "gravity_anomaly", which replace them
%
%   References
%     Holmes, S.A., Featherstone, W.E. (2002): A unified approach to the
%     Clenshaw summation and the recursive computation of very high
%     degree and order normalised associated Legendre functions.
%     Journal of Geodesy 76, 279-299.
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-10 (v3.0.0); Method option and Clenshaw path 2026-09-09
%   (v5.1.0), developed with the help of Claude.
arguments
    C double
    S double
    GM (1,1) double {mustBePositive}
    R (1,1) double {mustBePositive}
    latDeg (:,1) double {mustBeGreaterThanOrEqual(latDeg, -90), ...
        mustBeLessThanOrEqual(latDeg, 90)}
    lonDeg (:,1) double
    r (:,1) double {mustBePositive}
    opts.Quantity (1,1) string {mustBeMember(opts.Quantity, ...
        ["potential", "gravity_disturbance", "gravity_anomaly", ...
         "disturbance", "anomaly"])} = "potential"
    opts.Nmin (1,1) double {mustBeInteger, mustBeNonnegative} = 2
    opts.Method (1,1) string {mustBeMember(opts.Method, ...
        ["auto", "direct", "clenshaw"])} = "auto"
    opts.ClenshawFrom (1,1) double {mustBeInteger, mustBePositive} = 1
    opts.MaxMemGB (1,1) double {mustBePositive} = 4
end
if any(opts.Quantity == ["disturbance", "anomaly"])
    warning('shLowLevel:synthesisPoints:deprecatedName', ...
        ['Quantity "%s" is deprecated since 10.5.0 and will be removed in ' ...
         '11.0.0; pass "gravity_%s" instead.'], opts.Quantity, opts.Quantity);
    opts.Quantity = "gravity_" + opts.Quantity;
end
P = numel(latDeg);
if numel(lonDeg) ~= P || numel(r) ~= P
    error('shLowLevel:synthesisPoints:sizeMismatch', ...
        'latDeg, lonDeg and r must have equal length.');
end
if ~isequal(size(C), size(S))
    error('shLowLevel:synthesisPoints:sizeMismatch', 'C and S must match.');
end
nmax = size(C, 1) - 1;
n0 = min(opts.Nmin, nmax);

method = lower(opts.Method);
if strcmp(method, 'auto')
    if P >= opts.ClenshawFrom
        method = 'clenshaw';
    else
        method = 'direct';
    end
end

if strcmp(method, 'clenshaw')
    val = clenshawSum(C, S, GM, R, latDeg, lonDeg, r, nmax, n0, opts.Quantity);
else
    val = directSum(C, S, GM, R, latDeg, lonDeg, r, nmax, n0, ...
        opts.Quantity, opts.MaxMemGB);
end
end


function val = directSum(C, S, GM, R, latDeg, lonDeg, r, nmax, n0, ...
    quantity, maxMemGB)
%DIRECTSUM Pbar built per CHUNK of points, contracted one point at a time.
%   The per-point reduction is byte-for-byte what v3.0.0..v5.0.3 did;
%   only the shLowLevel.legendreALF call moved out of the loop. The
%   recursion is elementwise in latitude, so batching cannot change a
%   single bit of Pbar - which is why this path is the bitwise reference.
P = numel(latDeg);
val = zeros(P, 1);
mvec = 0:nmax;
% one Legendre block is 8*(nmax+1)^2 bytes per point; keep it under budget
chunk = floor(maxMemGB * 2^30 / (8 * (nmax + 1)^2));
chunk = max(1, min(chunk, P));
for s = 1:chunk:P
    e = min(s + chunk - 1, P);
    Pblk = shLowLevel.legendreALF(nmax, deg2rad(latDeg(s:e)));  % radians in!
    for k = s:e
        Pnm = Pblk(:, :, k - s + 1);
        cm = cosd(mvec * lonDeg(k));
        sm = sind(mvec * lonDeg(k));
        q = (R / r(k)) .^ (0:nmax)';
        switch quantity
            case "potential"
                f = GM / r(k) .* q;
            case "gravity_disturbance"
                f = GM / r(k)^2 .* ((0:nmax)' + 1) .* q;
            case "gravity_anomaly"
                f = GM / r(k)^2 .* ((0:nmax)' - 1) .* q;
        end
        inner = sum(Pnm .* (C .* cm + S .* sm), 2);  % per-degree sums
        val(k) = f(n0+1:end)' * inner(n0+1:end);
    end
end
end


function val = clenshawSum(C, S, GM, R, latDeg, lonDeg, r, nmax, n0, quantity)
%CLENSHAWSUM Per-ORDER lumped coefficients, Clenshaw summation over degree.
%   For each order m the two degree sums
%       A_m = sum_n f_n C_nm Pbar_nm ,  B_m = sum_n f_n S_nm Pbar_nm
%   are evaluated by the Clenshaw recurrence for Pbar_nm, so no Pbar is
%   ever stored. Both recurrences run vectorised over ALL points at once,
%   which is what makes the cost nearly independent of the point count.
%
%   Scaling (derivation; cf. Holmes & Featherstone 2002, sect. 3).
%   Write Pbar_nm = Pbar_mm * R_nm(t), with Pbar_mm = p_m * u^m, where
%   p_m = sqrt(3) * prod_{k=2..m} sqrt((2k+1)/(2k)) is latitude-free and
%   R_nm(t) is the polynomial in t = sin(lat) that the Clenshaw recurrence
%   of Pbar_nm / Pbar_mm generates (R_mm = 1). Then A_m = Pbar_mm * s_m
%   with s_m = sum_n f_n C_nm R_nm(t). Neither factor is representable on
%   its own near the poles at high degree: at lat 89 deg u^m falls below
%   1e-588 from m = 335 (it underflows), while R_nm grows like Pbar_nm /
%   Pbar_mm, so s_m reaches 1e457 at the pole for nmax 2190 (R_nm(1) =
%   sqrt((2n+1)/(2m+1) * (n+m)!/((n-m)!(2m)!)), largest at m = n/sqrt(5));
%   it overflows.
%   Their product A_m is of the size of the field.
%   Introduce sigma = 1e-280 (legendreALF's scale) and split it between
%   the two factors:
%       s'_m   = sigma * s_m        (Clenshaw run on sigma-scaled C, S)
%       rho_m  = u^m / sigma        (accumulated as u * rho_{m-1})
%       A_m    = s'_m * (p_m * rho_m)   exactly, since sigma cancels.
%   s'_m stays finite: |s'_m| <= 1e-280 * 1e457 * max|f C| for nmax 2190.
%   rho_m <= 1e280 never overflows; where it underflows to 0 the true
%   A_m is below 1e-588 * 1e457 * max|f C|, so 0 is the right answer and
%   the product never forms Inf*0.
%   To keep s'_m clear of the subnormal range for any coefficient units,
%   C and S are first divided by cpow, the power of two at or above
%   max(|C|,|S|) (exact), and the sum is multiplied back by cpow at the
%   end (exact).
P = numel(latDeg);
t = sind(latDeg(:)');                       % 1 x P, sin(geocentric lat)
u = cosd(latDeg(:)');
lam = deg2rad(lonDeg(:)');
rr = r(:)';

nvec = (0:nmax)';
q = (R ./ rr) .^ nvec;                      % (nmax+1) x P
switch quantity
    case "potential"
        f = (GM ./ rr) .* q;
    case "gravity_disturbance"
        f = (GM ./ rr.^2) .* (nvec + 1) .* q;
    case "gravity_anomaly"
        f = (GM ./ rr.^2) .* (nvec - 1) .* q;
end
f(1:n0, :) = 0;                             % Nmin truncation

scalef = 1e-280;                            % sigma, as in legendreALF
cmax = max([max(abs(C(:))), max(abs(S(:))), realmin]);
cpow = pow2(nextpow2(cmax));                % exact power of two
Cs = (C / cpow) * scalef;                   % sigma-scaled coefficients
Ss = (S / cpow) * scalef;

val = zeros(1, P);
pm = 1;                                     % p_m, latitude-free part
rho = (1 / scalef) * ones(1, P);            % u^m / sigma, accumulated
for m = 0:nmax
    if m >= 1
        rho = rho .* u;
        if m == 1
            pm = pm * sqrt(3);
        else
            pm = pm * sqrt((2*m + 1) / (2*m));
        end
    end
    bc1 = zeros(1, P); bc2 = zeros(1, P);
    bs1 = zeros(1, P); bs2 = zeros(1, P);
    for n = nmax:-1:m
        if n + 1 <= nmax
            np = n + 1;
            a1 = sqrt((2*np - 1) * (2*np + 1) / ((np - m) * (np + m)));
        else
            a1 = 0;
        end
        if n + 2 <= nmax
            nq = n + 2;
            b2 = sqrt((2*nq + 1) * (nq + m - 1) * (nq - m - 1) ...
                / ((nq - m) * (nq + m) * (2*nq - 3)));
        else
            b2 = 0;
        end
        bcn = f(n+1, :) * Cs(n+1, m+1) + a1 * t .* bc1 - b2 * bc2;
        bsn = f(n+1, :) * Ss(n+1, m+1) + a1 * t .* bs1 - b2 * bs2;
        bc2 = bc1; bc1 = bcn;
        bs2 = bs1; bs1 = bsn;
    end
    pbarmm = pm * rho;                      % Pbar_mm / sigma, <= 1e281
    val = val + cos(m * lam) .* (bc1 .* pbarmm) ...
              + sin(m * lam) .* (bs1 .* pbarmm);
end
val = cpow * val(:);
end
