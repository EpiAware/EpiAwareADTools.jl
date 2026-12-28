# Unit-level AD coverage for the gamma CDF rules. Complements the scenario
# suite in `scenarios.jl`: those check end-to-end gradient agreement at scenario
# tolerance (~1e-6); these pin the implementation-level guarantees (series
# accuracy, rule dispatch, defensive guards) that no scenario exercises
# directly. Ported from the CensoredDistributions.jl / ConvolvedDistributions.jl
# AD suite alongside the gamma helpers.
#
# Each item is mode-agnostic (it exercises both modes of a backend's rules), so
# it is tagged for a single canonical backend and runs once across the
# per-backend CI jobs; the untagged `task test-ad` run executes every item.

@testitem "_grad_p_a_series matches FiniteDifferences" tags = [
    :ad, :forwarddiff,
] begin
    using SpecialFunctions: gamma_inc
    using FiniteDifferences: central_fdm
    using DifferentiationInterface: AutoFiniteDifferences, derivative
    using EpiAwareADTools: _grad_p_a_series

    fd = AutoFiniteDifferences(; fdm = central_fdm(7, 1))

    # Restrict grid to (a, z) values where ∂P/∂a is large enough that the
    # finite-difference baseline is meaningful (i.e. away from P-saturation).
    # Includes k≪1 cases — the singular regime that breaks naive
    # implementations of the shape-parameter derivative. Lower bound on a is set
    # by the fdm probe radius (`central_fdm(7, 1)` reaches into negative a if
    # started below ~0.1).
    grid = [
        (0.1, 0.1), (0.1, 0.5), (0.1, 1.0),
        (0.3, 0.1), (0.3, 0.5), (0.3, 1.0),
        (0.5, 0.1), (0.5, 0.9), (0.5, 5.0),
        (1.0, 0.1), (1.0, 1.0), (1.0, 5.0),
        (2.3, 0.1), (2.3, 1.0), (2.3, 5.0),
        (10.0, 0.5), (10.0, 9.5), (10.0, 25.0),
        (50.0, 5.0), (50.0, 49.5),
    ]
    for (a, z) in grid
        truth = derivative(a -> first(gamma_inc(a, z)), fd, a)
        series = _grad_p_a_series(a, z)
        @test isapprox(series, truth; atol = 1.0e-10, rtol = 1.0e-10)
    end
end

@testitem "_gamma_cdf passes Mooncake.TestUtils.test_rule" tags = [
    :ad, :mooncake, :mooncake_reverse,
] begin
    # Mooncake's canonical rule test, run for both reverse and forward mode.
    # `@from_chainrules` (default mode) lifts the `rrule` into an `rrule!!` and
    # the `frule` into an `frule!!`, so both interfaces are registered. For each
    # mode, verifies (a) the rule is actually invoked (is_primitive = true
    # asserts this) and (b) primal + derivative match Richardson-extrapolated
    # finite differences.
    using Random: MersenneTwister
    using Mooncake: Mooncake
    using EpiAwareADTools: _gamma_cdf

    cases = [
        (2.3, 1.7, 1.9),
        (0.5, 2.0, 0.3),
        (5.0, 0.4, 1.0),
        (10.0, 1.0, 9.5),
        (0.3, 1.0, 0.5),
    ]
    for mode in (Mooncake.ReverseMode, Mooncake.ForwardMode),
            (k, θ, x) in cases

        Mooncake.TestUtils.test_rule(
            MersenneTwister(20260711),
            _gamma_cdf, k, θ, x;
            is_primitive = true,
            perf_flag = :none,
            mode = mode
        )
    end
end

@testitem "Enzyme direct rule on _gamma_cdf" tags = [
    :ad, :enzyme, :enzyme_reverse,
] begin
    # Pins the `EnzymeRules.@easy_rule` for `_gamma_cdf` in
    # EpiAwareADToolsEnzymeExt (an `Enzyme.@import_rrule` lift returns the
    # wrong ∂P/∂k, ~8% off). The direct rule should match the ForwardDiff
    # reference on both modes at implementation tolerance — scenario grids
    # only agree to ~1e-6, where a wrong shape partial can slip through.
    using ADTypes: AutoEnzyme, AutoForwardDiff
    using DifferentiationInterface: gradient
    using Enzyme: Enzyme
    using ForwardDiff: ForwardDiff
    using EpiAwareADTools: _gamma_cdf

    f(v) = _gamma_cdf(v[1], v[2], v[3])
    cases = [
        [2.3, 1.7, 1.9],
        [0.5, 2.0, 0.3],
        [5.0, 0.4, 1.0],
        [10.0, 1.0, 9.5],
    ]
    for input in cases
        ref = gradient(f, AutoForwardDiff(), input)
        g_rev = gradient(f, AutoEnzyme(mode = Enzyme.Reverse), input)
        g_fwd = gradient(f, AutoEnzyme(mode = Enzyme.Forward), input)
        @test isapprox(g_rev, ref; rtol = 1.0e-10, atol = 1.0e-12)
        @test isapprox(g_fwd, ref; rtol = 1.0e-10, atol = 1.0e-12)
    end
end

@testitem "Enzyme gamma rule" tags = [:ad, :enzyme, :enzyme_reverse] begin
    # Pins the `SpecialFunctions.gamma` rule in EpiAwareADToolsEnzymeExt. With
    # only EnzymeSpecialFunctionsExt loaded, Enzyme mis-lowers `gamma` to the
    # `loggamma` known-op and returns `ψ(x)` instead of `Γ(x) ψ(x)` —
    # silently wrong by a factor of `Γ(x)` in both modes.
    # `_gamma_cdf_value_and_partials` calls `pdf(Gamma(...))`, which uses
    # `gamma` outside the `_gamma_cdf` rule, so this gap would corrupt the
    # shape partial of the whole pipeline.
    using ADTypes: AutoEnzyme, AutoForwardDiff
    using DifferentiationInterface: gradient
    using Enzyme: Enzyme
    using SpecialFunctions: gamma, digamma

    f(v) = gamma(v[1])
    for x in (0.7, 1.5, 2.0, 3.4, 7.0)
        truth = gamma(x) * digamma(x)
        g_rev = gradient(f, AutoEnzyme(mode = Enzyme.Reverse), [x])
        g_fwd = gradient(f, AutoEnzyme(mode = Enzyme.Forward), [x])
        @test isapprox(g_rev[1], truth; rtol = 1.0e-10, atol = 1.0e-12)
        @test isapprox(g_fwd[1], truth; rtol = 1.0e-10, atol = 1.0e-12)
    end
end

@testitem "Enzyme differentiates the stock Gamma CDFs" tags = [
    :ad, :enzyme, :enzyme_reverse,
] begin
    using Distributions, Enzyme

    function fd(f, θ, h = 1.0e-6)
        return map(eachindex(θ)) do i
            e = [j == i ? h : 0.0 for j in eachindex(θ)]
            (f(θ + e) - f(θ - e)) / 2h
        end
    end

    stock = (
        (θ, x) -> cdf(Gamma(θ[1], θ[2]), x),
        (θ, x) -> ccdf(Gamma(θ[1], θ[2]), x),
        (θ, x) -> logcdf(Gamma(θ[1], θ[2]), x),
        (θ, x) -> logpdf(truncated(Gamma(θ[1], θ[2]); upper = x), x / 2),
    )
    # Below, at and far above the mean `a * 2`.
    for f in stock, a in (0.3, 2.5, 40.0), r in (0.5, 1.0, 3.0)
        g = θ -> f(θ, 2a * r)
        θ = [a, 2.0]
        ref = fd(g, θ)
        for mode in (Reverse, Forward)
            grad = Enzyme.gradient(mode, Const(g), θ)[1]
            @test grad ≈ ref rtol = 1.0e-4 atol = 1.0e-6
        end
    end
end

@testitem "_gamma_cdf rrule zero-input guards" tags = [:ad, :forwarddiff] begin
    # Exercise the non-positive-input early-return branch that the scenario
    # suite never hits (all gradient grids use strictly positive x). Without
    # this, the x <= 0 path in `_gamma_cdf_value_and_partials` appears as
    # uncovered defensive code in patch coverage.
    using ChainRulesCore: rrule, NoTangent
    using EpiAwareADTools: _gamma_cdf

    Ω, pb = rrule(_gamma_cdf, 2.0, 1.5, 0.0)
    @test Ω == 0.0
    @test pb(1.0) == (NoTangent(), 0.0, 0.0, 0.0)

    Ω_neg, pb_neg = rrule(_gamma_cdf, 2.0, 1.5, -0.5)
    @test Ω_neg == 0.0
    @test pb_neg(1.0) == (NoTangent(), 0.0, 0.0, 0.0)
end

# AD coverage for `_gamma_logccdf`, the log-space survival companion to
# `_gamma_cdf`. Mirrors the `_gamma_cdf` items above at
# implementation tolerance, plus a tail-specific regression pinning the
# partials' underflow floor that `_gamma_cdf` has no analogue of.

@testitem "_gamma_logccdf matches FiniteDifferences away from the tail" tags = [
    :ad, :forwarddiff,
] begin
    # Pins that the log-space survival's OWN gradient (not just its value)
    # is correct where the naive `log1p(-F)` formula holds up, following the
    # same finite-difference discipline as
    # `_grad_p_a_series matches FiniteDifferences`.
    using FiniteDifferences: central_fdm
    using DifferentiationInterface: AutoFiniteDifferences, gradient
    using ForwardDiff: ForwardDiff
    using EpiAwareADTools: _gamma_logccdf

    fd = AutoFiniteDifferences(; fdm = central_fdm(5, 1))
    cases = [(2.3, 1.7, 1.9), (0.5, 2.0, 0.3), (5.0, 0.4, 1.0)]
    for (k, θ, x) in cases
        f(v) = _gamma_logccdf(v[1], v[2], v[3])
        truth = gradient(f, fd, [k, θ, x])
        got = ForwardDiff.gradient(f, [k, θ, x])
        @test isapprox(got, truth; atol = 1.0e-6, rtol = 1.0e-6)
    end
end

@testitem "_gamma_logccdf passes Mooncake.TestUtils.test_rule" tags = [
    :ad, :mooncake, :mooncake_reverse,
] begin
    # Mirrors `_gamma_cdf passes Mooncake.TestUtils.test_rule` for the
    # log-space survival rule.
    using Random: MersenneTwister
    using Mooncake: Mooncake
    using EpiAwareADTools: _gamma_logccdf

    cases = [
        (2.3, 1.7, 1.9),
        (0.5, 2.0, 0.3),
        (5.0, 0.4, 1.0),
        (10.0, 1.0, 9.5),
        (0.3, 1.0, 0.5),
    ]
    for mode in (Mooncake.ReverseMode, Mooncake.ForwardMode),
            (k, θ, x) in cases

        Mooncake.TestUtils.test_rule(
            MersenneTwister(20260711),
            _gamma_logccdf, k, θ, x;
            is_primitive = true,
            perf_flag = :none,
            mode = mode
        )
    end
end

@testitem "Enzyme direct rule on _gamma_logccdf" tags = [
    :ad, :enzyme, :enzyme_reverse,
] begin
    # Mirrors `Enzyme direct rule on _gamma_cdf` for the log-space survival
    # rule.
    using ADTypes: AutoEnzyme, AutoForwardDiff
    using DifferentiationInterface: gradient
    using Enzyme: Enzyme
    using ForwardDiff: ForwardDiff
    using EpiAwareADTools: _gamma_logccdf

    f(v) = _gamma_logccdf(v[1], v[2], v[3])
    cases = [
        [2.3, 1.7, 1.9],
        [0.5, 2.0, 0.3],
        [5.0, 0.4, 1.0],
        [10.0, 1.0, 9.5],
    ]
    for input in cases
        ref = gradient(f, AutoForwardDiff(), input)
        g_rev = gradient(f, AutoEnzyme(mode = Enzyme.Reverse), input)
        g_fwd = gradient(f, AutoEnzyme(mode = Enzyme.Forward), input)
        @test isapprox(g_rev, ref; rtol = 1.0e-10, atol = 1.0e-12)
        @test isapprox(g_fwd, ref; rtol = 1.0e-10, atol = 1.0e-12)
    end
end

@testitem "_gamma_logccdf_value_and_partials deep-tail gradients" tags = [
    :ad, :forwarddiff,
] begin
    # The partials of a *log* survival
    # converge to finite, non-zero limits in the deep tail — `-dx` is the
    # hazard rate, which tends to `1/θ` — so they must stay accurate past
    # the point where `Q` itself underflows, not floor to `0`. For
    # `Gamma(2, 1)`, `Q(2, z) = (1 + z)exp(-z)` gives closed forms
    # `dx = -z/(1 + z)` and `dθ = z^2/(1 + z)`; the shape partial is
    # checked against finite differences of the stock `logccdf`, which
    # stays finite and accurate here.
    using EpiAwareADTools: _gamma_logccdf_value_and_partials
    using Distributions: Gamma, logccdf
    using FiniteDifferences: central_fdm

    fd = central_fdm(5, 1)

    x = 1000.0
    Ω, dk, dθ, dx = _gamma_logccdf_value_and_partials(2.0, 1.0, x)
    @test Ω ≈ logccdf(Gamma(2.0, 1.0), x)
    @test dx ≈ -x / (1 + x) rtol = 1.0e-12
    @test dθ ≈ x^2 / (1 + x) rtol = 1.0e-12
    # `Q < √eps` here, so `dk` comes from `_dlogQ_da_tail_series`, whose
    # optimal-truncation error is far below the test tolerance.
    @test dk ≈ fd(k -> logccdf(Gamma(k, 1.0), x), 2.0) rtol = 1.0e-6

    # `Q ≈ 1.7e-16` at `x = 40`: the naive `∂P/∂a / Q` quotient has the
    # WRONG SIGN here (series rounding error amplified by the tiny `Q`),
    # so this point pins the tail-series path in the mid-tail too.
    x2 = 40.0
    Ω2, dk2, dθ2, dx2 = _gamma_logccdf_value_and_partials(2.0, 1.0, x2)
    @test Ω2 ≈ logccdf(Gamma(2.0, 1.0), x2)
    @test dx2 ≈ -x2 / (1 + x2) rtol = 1.0e-10
    @test dθ2 ≈ x2^2 / (1 + x2) rtol = 1.0e-10
    @test dk2 ≈ fd(k -> logccdf(Gamma(k, 1.0), x2), 2.0) rtol = 1.0e-6

    # `Q ≈ 7e-7` at `x = 17` stays on the exact `∂P/∂a / Q` path, which
    # is still accurate this side of the `√eps` switchover.
    x4 = 17.0
    Ω4, dk4, dθ4, dx4 = _gamma_logccdf_value_and_partials(2.0, 1.0, x4)
    @test dk4 ≈ fd(k -> logccdf(Gamma(k, 1.0), x4), 2.0) rtol = 1.0e-6

    # No NaN/Inf far beyond the underflow boundary either.
    Ω3, dk3, dθ3, dx3 = _gamma_logccdf_value_and_partials(2.0, 1.0, 1.0e6)
    @test all(isfinite, (Ω3, dk3, dθ3, dx3))
end

@testitem "_gamma_logccdf rrule zero-input guards" tags = [
    :ad, :forwarddiff,
] begin
    # Mirrors `_gamma_cdf rrule zero-input guards` for the log-space survival
    # rule.
    using ChainRulesCore: rrule, NoTangent
    using EpiAwareADTools: _gamma_logccdf

    Ω, pb = rrule(_gamma_logccdf, 2.0, 1.5, 0.0)
    @test Ω == 0.0
    @test pb(1.0) == (NoTangent(), 0.0, 0.0, 0.0)

    Ω_neg, pb_neg = rrule(_gamma_logccdf, 2.0, 1.5, -0.5)
    @test Ω_neg == 0.0
    @test pb_neg(1.0) == (NoTangent(), 0.0, 0.0, 0.0)
end

# Accuracy of `_grad_p_a_series` at large shape. The
# items above bound the series against finite differences of `gamma_inc`,
# which is itself only good to ~1e-10, and stop at shape 50. These pin the
# whole shape range against a BigFloat evaluation instead, so the accuracy
# the series actually delivers is recorded rather than assumed.

@testsnippet GammaSeriesReference begin
    using EpiAwareADTools: _grad_p_a_series

    # Ground truth: the same series at 512 bits, where the cancellation that
    # costs Float64 several of its 16 digits costs a few of 154. `rtol` and
    # `maxiters` are set explicitly so the reference is a no-expense-spared
    # evaluation independent of whatever defaults the Float64 path carries.
    # `_grad_p_a_series BigFloat reference is independent` pins it against a
    # construction sharing none of the differentiated algebra.
    ref_grad_p_a(a::Real, z::Real) = setprecision(BigFloat, 512) do
        _grad_p_a_series(
            BigFloat(a), BigFloat(z);
            rtol = BigFloat(1.0e-50), maxiters = 2_000_000
        )
    end

    # Relative error of the default Float64 path against that reference.
    function series_relerr(a::Real, z::Real)
        truth = ref_grad_p_a(a, z)
        return Float64(abs(_grad_p_a_series(a, z) - truth) / abs(truth))
    end
end

@testitem "_grad_p_a_series BigFloat reference is independent" tags = [
    :ad, :forwarddiff,
] setup = [GammaSeriesReference] begin
    # The accuracy item below measures `_grad_p_a_series` against itself in
    # BigFloat, which is only a fair ground truth if the BigFloat evaluation
    # is limited by nothing but its own precision. Check it against a central
    # difference of the Tricomi series for `P(a, z)` itself: that shares the
    # series but none of the term-by-term differentiation, the digamma
    # recurrence or the final subtraction, so agreement rules out an error in
    # the differentiated form as well as in the arithmetic.
    using SpecialFunctions: loggamma
    using EpiAwareADTools: _grad_p_a_series

    # `P(a, z)` from the Tricomi series alone. Every term is positive, so
    # this is accurate to working precision with no cancellation at all.
    function tricomi_P(a::BigFloat, z::BigFloat)
        term = exp(a * log(z) - z - loggamma(a + 1))
        P = term
        for n in 1:2_000_000
            term *= z / (a + n)
            P += term
            term <= eps(BigFloat) * P && break
        end
        return P
    end

    for (a, z) in [(2.3, 1.9), (50.0, 49.5), (1.0e5, 101_581.0)]
        got, truth = setprecision(BigFloat, 512) do
            A, Z = BigFloat(a), BigFloat(z)
            h = A * BigFloat(2)^-60
            fd = (tricomi_P(A + h, Z) - tricomi_P(A - h, Z)) / (2h)
            series = _grad_p_a_series(
                A, Z; rtol = BigFloat(1.0e-50), maxiters = 2_000_000
            )
            (series, fd)
        end
        @test abs(got - truth) <= 1.0e-25 * abs(truth)
    end
end

@testitem "_grad_p_a_series accuracy across shape" tags = [
    :ad, :forwarddiff,
] setup = [GammaSeriesReference] begin
    # Moderate shapes, where the series is limited only by rounding.
    for (a, z) in [
            (0.1, 0.5), (0.5, 5.0), (1.0, 5.0), (2.3, 1.0),
            (10.0, 9.5), (10.0, 25.0), (50.0, 5.0), (50.0, 49.5),
        ]
        @test series_relerr(a, z) <= 1.0e-10
    end

    # Large shapes, probed at `z = k + t√k` so `t` fixes the survival
    # regardless of `k`: `t = 0` sits at the median, `t = 3` at `Q ≈ 1e-3`
    # and `t = 5` at `Q ≈ 3e-7`. Accuracy falls off in both `k` and `t` —
    # the summands carry a factor `log(z)` that the answer does not, so the
    # final subtraction cancels away roughly `0.15/Q` of the working
    # precision, and the rounding of the `Θ(√k)` terms accumulates on top.
    # The bounds below are the measured error surface with two decades of
    # headroom, not a target: they exist so the next change to this function
    # inherits a measurement.
    for (k, t, bound) in [
            (1.0e3, 0.0, 1.0e-11), (1.0e3, 3.0, 1.0e-9),
            (1.0e3, 5.0, 1.0e-6),
            (1.0e5, 0.0, 1.0e-10), (1.0e5, 3.0, 1.0e-8),
            (1.0e5, 5.0, 1.0e-4),
            (1.0e7, 0.0, 1.0e-8), (1.0e7, 3.0, 1.0e-5),
            (1.0e7, 5.0, 1.0e-2),
        ]
        @test series_relerr(k, k + t * sqrt(k)) <= bound
    end
end

@testitem "_gamma_logccdf shape partial at large shape" tags = [
    :ad, :forwarddiff,
] setup = [GammaSeriesReference] begin
    # The quotient `-∂P/∂a / Q` carries an absolute rounding error from the
    # series that `Q` does not dilute, so at large shape it is the less
    # accurate path well above the `√eps` switchover. `dk` is chosen between
    # the quotient and `_dlogQ_da_tail_series` by which is more accurate, so
    # it holds `1e-11` at these points, measured against a 512-bit reference.
    using SpecialFunctions: gamma_inc
    using EpiAwareADTools: _gamma_logccdf_value_and_partials

    for (k, t) in [(1.0e3, 3.0), (1.0e3, 5.0), (1.0e5, 3.0), (1.0e5, 5.0)]
        z = k + t * sqrt(k)
        truth = setprecision(BigFloat, 512) do
            -ref_grad_p_a(k, z) / last(gamma_inc(BigFloat(k), BigFloat(z)))
        end
        _, dk, _, _ = _gamma_logccdf_value_and_partials(k, 1.0, z)
        @test isfinite(dk) && dk > 0
        @test abs(dk - Float64(truth)) <= 1.0e-11 * abs(truth)
    end
end

@testitem "_use_dlogQ_tail picks the more accurate shape partial" tags = [
    :ad, :forwarddiff,
] begin
    using EpiAwareADTools: _use_dlogQ_tail

    # Small shape at `Q = 1e-3`: `z - a` is only `5.9`, so the quotient wins.
    @test !_use_dlogQ_tail(1.0, 6.9, 1.0e-3)
    # Large shape at the same `Q`: `z - a ≈ 98`, so the series wins.
    @test _use_dlogQ_tail(1.0e3, 1098.0, 1.0e-3)
    # Below `√eps` the quotient is never used, at any shape.
    @test _use_dlogQ_tail(1.0, 20.0, 1.0e-9)
    @test _use_dlogQ_tail(1.0e5, 1.0e5 + 3000.0, 1.0e-12)
    # `Float32` has its own `√eps`.
    @test _use_dlogQ_tail(1.0f0, 12.0f0, 1.0f-4)
end

@testitem "_dlogQ_da_tail_series budget grows with the shape" tags = [
    :ad, :forwarddiff,
] begin
    using EpiAwareADTools: _dlogQ_da_tail_series, _dlogQ_da_maxiters

    @test _dlogQ_da_maxiters(10.0, 30.0) == 2500
    @test _dlogQ_da_maxiters(1.0e6, 1.0e6 + 5000.0) > 2500
    @test _dlogQ_da_maxiters(NaN, 1.0) == 2500

    # Above shape `~2e5` a fixed `2500` terms truncated the sum. The sized
    # budget agrees with a budget far larger than needed.
    a = 1.0e6
    z = a + 4 * sqrt(a)
    sized = _dlogQ_da_tail_series(a, z)
    ample = _dlogQ_da_tail_series(a, z; maxiters = 1_000_000)
    @test sized ≈ ample rtol = 1.0e-13
end

@testitem "_gamma_cdf nested Dual Hessian and mixed-tag derivatives" tags = [
    :ad, :forwarddiff,
] begin
    using Distributions: Gamma, logcdf, logccdf
    using FiniteDifferences: central_fdm
    using ForwardDiff: ForwardDiff
    using EpiAwareADTools: _gamma_cdf, cdf_ad_safe, logcdf_ad_safe,
        logccdf_ad_safe

    fdm = central_fdm(5, 1)
    function fd_hessian(f, x0)
        n = length(x0)
        return hcat(
            [
                fdm(
                    t -> ForwardDiff.gradient(
                        f, x0 .+ t .* [i == j ? 1.0 : 0.0 for j in 1:n]
                    ),
                    0.0
                ) for i in 1:n
            ]...
        )
    end

    f(v) = _gamma_cdf(v[1], v[2], v[3])
    for (x0, rtol) in [
            ([0.3, 1.0, 0.5], 1.0e-8),
            ([2.5, 2.4, 3.0], 1.0e-8),
            ([50.0, 1.0, 49.5], 1.0e-7),
        ]
        H_ad = ForwardDiff.hessian(f, x0)
        H_fd = fd_hessian(f, x0)
        @test all(isfinite, H_ad)
        @test isapprox(H_ad, H_ad'; atol = 1.0e-12, rtol = 1.0e-10)
        @test isapprox(H_ad, H_fd; atol = 1.0e-10, rtol = rtol)

        H_jac = ForwardDiff.jacobian(v -> ForwardDiff.gradient(f, v), x0)
        @test isapprox(H_jac, H_ad; atol = 1.0e-12, rtol = 1.0e-12)
    end

    # Mixed-tag nested derivatives (both tag orderings) must agree with the
    # same-tag Hessian off-diagonal rather than collapsing tags.
    x0 = [2.5, 2.4, 3.0]
    H0 = ForwardDiff.hessian(f, x0)
    d2_kθ = ForwardDiff.derivative(
        k -> ForwardDiff.derivative(θ -> _gamma_cdf(k, θ, x0[3]), x0[2]),
        x0[1]
    )
    d2_θk = ForwardDiff.derivative(
        θ -> ForwardDiff.derivative(k -> _gamma_cdf(k, θ, x0[3]), x0[1]),
        x0[2]
    )
    @test isapprox(d2_kθ, H0[1, 2]; atol = 1.0e-12, rtol = 1.0e-12)
    @test isapprox(d2_θk, H0[1, 2]; atol = 1.0e-12, rtol = 1.0e-12)

    # Third-order derivative exercises triple-nested Dual peeling.
    d3 = ForwardDiff.derivative(
        k -> ForwardDiff.derivative(
            k2 -> ForwardDiff.derivative(
                k3 -> _gamma_cdf(k3, 2.4, 3.0), k2
            ), k
        ),
        2.5
    )
    d3_fd = fdm(
        k -> ForwardDiff.hessian(v -> _gamma_cdf(v[1], 2.4, 3.0), [k])[1, 1],
        2.5
    )
    @test isapprox(d3, d3_fd; rtol = 1.0e-7)

    # Non-positive x guard returns exact zero Hessian under nested Duals.
    @test ForwardDiff.hessian(f, [2.5, 2.4, -1.0]) == zeros(3, 3)

    # Shape >= 1e6 pushes `_grad_p_a_maxiters` above its 10_000 floor and
    # exercises `ceil(Int, n)` with `Dual` inputs stripped to primals.
    H_huge = ForwardDiff.hessian(
        v -> _gamma_cdf(v[1], v[2], 1.0e6), [1.0e6, 1.0]
    )
    @test all(isfinite, H_huge)
    @test isapprox(H_huge, H_huge'; atol = 1.0e-9, rtol = 1.0e-6)

    # Float32 precision is preserved through nested Dual evaluation.
    H32 = ForwardDiff.hessian(f, Float32[2.5, 2.4, 3.0])
    @test eltype(H32) === Float32
    @test isapprox(H32, H0; rtol = 1.0e-5, atol = 1.0e-6)

    # Public hooks and Distributions.logcdf/logccdf methods on Gamma.
    for fn in (
            v -> cdf_ad_safe(Gamma(v[1], v[2]), v[3]),
            v -> logcdf_ad_safe(Gamma(v[1], v[2]), v[3]),
            v -> logccdf_ad_safe(Gamma(v[1], v[2]), v[3]),
            v -> logcdf(Gamma(v[1], v[2]), v[3]),
            v -> logccdf(Gamma(v[1], v[2]), v[3]),
        )
        H_ad = ForwardDiff.hessian(fn, x0)
        H_fd = fd_hessian(fn, x0)
        @test all(isfinite, H_ad)
        @test isapprox(H_ad, H_fd; atol = 1.0e-9, rtol = 1.0e-8)
    end
end

@testitem "_gamma_logccdf nested Dual Hessian and mixed-tag derivatives" tags = [
    :ad, :forwarddiff,
] begin
    using FiniteDifferences: central_fdm
    using ForwardDiff: ForwardDiff
    using EpiAwareADTools: _gamma_logccdf

    fdm = central_fdm(5, 1)
    function fd_hessian(f, x0)
        n = length(x0)
        return hcat(
            [
                fdm(
                    t -> ForwardDiff.gradient(
                        f, x0 .+ t .* [i == j ? 1.0 : 0.0 for j in 1:n]
                    ),
                    0.0
                ) for i in 1:n
            ]...
        )
    end

    f(v) = _gamma_logccdf(v[1], v[2], v[3])
    # Covers mid domain (exact quotient branch), mid-tail and integer-shape
    # tail (asymptotic `_dlogQ_da_tail_series` branch), and deep tail.
    for (x0, rtol) in [
            ([2.5, 2.4, 6.0], 1.0e-8),
            ([2.0, 1.0, 40.0], 1.0e-8),
            ([3.0, 1.0, 40.0], 1.0e-8),
            ([2.0, 1.0, 1000.0], 1.0e-7),
        ]
        H_ad = ForwardDiff.hessian(f, x0)
        H_fd = fd_hessian(f, x0)
        @test all(isfinite, H_ad)
        @test isapprox(H_ad, H_ad'; atol = 1.0e-10, rtol = 1.0e-10)
        @test isapprox(H_ad, H_fd; atol = 1.0e-9, rtol = rtol)

        H_jac = ForwardDiff.jacobian(v -> ForwardDiff.gradient(f, v), x0)
        @test isapprox(H_jac, H_ad; atol = 1.0e-12, rtol = 1.0e-12)
    end

    # Mixed-tag nested derivatives (both tag orderings).
    x0 = [2.5, 2.4, 6.0]
    H0 = ForwardDiff.hessian(f, x0)
    d2_kθ = ForwardDiff.derivative(
        k -> ForwardDiff.derivative(θ -> _gamma_logccdf(k, θ, x0[3]), x0[2]),
        x0[1]
    )
    d2_θk = ForwardDiff.derivative(
        θ -> ForwardDiff.derivative(k -> _gamma_logccdf(k, θ, x0[3]), x0[1]),
        x0[2]
    )
    @test isapprox(d2_kθ, H0[1, 2]; atol = 1.0e-12, rtol = 1.0e-12)
    @test isapprox(d2_θk, H0[1, 2]; atol = 1.0e-12, rtol = 1.0e-12)

    # Non-positive x guard returns exact zero Hessian under nested Duals.
    @test ForwardDiff.hessian(f, [2.5, 2.4, -1.0]) == zeros(3, 3)
end

@testitem "Hessians by Mooncake reverse over ForwardDiff" tags = [
    :ad, :mooncake, :mooncake_reverse,
] begin
    using EpiAwareADTools, Distributions
    using ADTypes: AutoForwardDiff, AutoMooncake
    using ForwardDiff: ForwardDiff
    using Mooncake: Mooncake
    import DifferentiationInterface as DI

    backend = DI.SecondOrder(
        AutoMooncake(; config = nothing), AutoForwardDiff()
    )
    hooks = (cdf_ad_safe, ccdf_ad_safe, logcdf_ad_safe, logccdf_ad_safe)
    cases = ((Gamma, [2.0, 1.5, 0.7]), (Beta, [2.0, 3.0, 0.4]))
    for (law, p) in cases, hook in hooks
        f = q -> hook(law(q[1], q[2]), q[3])
        want = ForwardDiff.hessian(f, p)
        @test DI.hessian(f, backend, p) ≈ want rtol = 1.0e-8
    end
end

@testitem "second derivatives by Enzyme reverse over ForwardDiff" tags = [
    :ad, :enzyme_reverse,
] begin
    using EpiAwareADTools, Distributions
    using ADTypes: AutoEnzyme, AutoForwardDiff
    using Enzyme: Enzyme
    using ForwardDiff: ForwardDiff
    import DifferentiationInterface as DI

    enzyme = AutoEnzyme(;
        mode = Enzyme.Reverse, function_annotation = Enzyme.Const
    )
    backend = DI.SecondOrder(enzyme, AutoForwardDiff())
    hooks = (cdf_ad_safe, ccdf_ad_safe, logcdf_ad_safe, logccdf_ad_safe)
    cases = (
        ((h, q -> Gamma(q[1], q[2]), [1.4, 0.6], 0.7) for h in hooks)...,
        ((h, q -> Beta(q[1], q[2]), [2.0, 3.0], 0.4) for h in hooks)...,
        ((h, q -> Skellam(q[1], q[2]), [2.0, 3.0], 1.0) for h in hooks)...,
        (logpdf_ad_safe, q -> NegativeBinomial(q[1], q[2]), [2.0, 0.4], 1.0),
        (logpdf_ad_safe, q -> Beta(q[1], q[2]), [2.0, 3.0], 0.4),
    )
    for (hook, law, p, x) in cases
        f = q -> hook(law(q), x)
        want = ForwardDiff.hessian(f, p)
        @test DI.hessian(f, backend, p) ≈ want rtol = 1.0e-7
    end
end
