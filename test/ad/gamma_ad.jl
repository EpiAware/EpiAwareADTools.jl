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


# AD coverage for `_gamma_logccdf`, the log-space survival companion to
# `_gamma_cdf`. Mirrors the `_gamma_cdf` items above at
# implementation tolerance, plus a tail-specific regression pinning the
# partials' underflow floor that `_gamma_cdf` has no analogue of.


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







