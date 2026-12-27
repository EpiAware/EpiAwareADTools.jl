# Unit-level AD coverage for the beta CDF rules. Complements the scenario
# suite in `scenarios.jl`: those check end-to-end gradient agreement at scenario
# tolerance (~1e-6); these pin the implementation-level guarantees (continued-
# fraction accuracy, rule dispatch, defensive guards) that no scenario exercises
# directly. Mirrors `gamma_ad.jl`'s structure for the beta-CDF counterpart.
#
# Each item is mode-agnostic (it exercises both modes of a backend's rules), so
# it is tagged for a single canonical backend and runs once across the
# per-backend CI jobs; the untagged `task test-ad` run executes every item.







@testitem "_beta_cdf passes Mooncake.TestUtils.test_rule" tags = [
    :ad, :mooncake, :mooncake_reverse,
] begin
    # Mooncake's canonical rule test, run for both reverse and forward mode.
    using Random: MersenneTwister
    using Mooncake: Mooncake
    using EpiAwareADTools: _beta_cdf

    cases = [
        (2.3, 1.7, 0.3),
        (0.5, 2.0, 0.2),
        (5.0, 0.4, 0.8),
        (1.5, 11.0, 0.001),
        (0.3, 1.0, 0.5),
    ]
    for mode in (Mooncake.ReverseMode, Mooncake.ForwardMode),
            (α, β, x) in cases

        Mooncake.TestUtils.test_rule(
            MersenneTwister(20260720),
            _beta_cdf, α, β, x;
            is_primitive = true,
            perf_flag = :none,
            mode = mode
        )
    end
end

@testitem "Enzyme direct rule on _beta_cdf" tags = [
    :ad, :enzyme, :enzyme_reverse,
] begin
    # Pins the `EnzymeRules.@easy_rule` for `_beta_cdf` in
    # EpiAwareADToolsEnzymeExt. The direct rule should match the ForwardDiff
    # reference on both modes at implementation tolerance.
    using ADTypes: AutoEnzyme, AutoForwardDiff
    using DifferentiationInterface: gradient
    using Enzyme: Enzyme
    using ForwardDiff: ForwardDiff
    using EpiAwareADTools: _beta_cdf

    f(v) = _beta_cdf(v[1], v[2], v[3])
    cases = [
        [2.3, 1.7, 0.3],
        [0.5, 2.0, 0.2],
        [5.0, 0.4, 0.8],
        [1.5, 11.0, 0.001],
    ]
    for input in cases
        ref = gradient(f, AutoForwardDiff(), input)
        g_rev = gradient(f, AutoEnzyme(mode = Enzyme.Reverse), input)
        g_fwd = gradient(f, AutoEnzyme(mode = Enzyme.Forward), input)
        @test isapprox(g_rev, ref; rtol = 1.0e-10, atol = 1.0e-12)
        @test isapprox(g_fwd, ref; rtol = 1.0e-10, atol = 1.0e-12)
    end
end

@testitem "Enzyme pdf_ad_safe Beta rule" tags = [
    :ad, :enzyme, :enzyme_reverse,
] begin
    # Pins the `pdf_ad_safe(::Beta)` override in `ad_safe.jl`. Enzyme's own
    # derivative of `LogExpFunctions.xlog1py`'s first argument is wrong
    # (confirmed directly against ForwardDiff/a plain-log formulation: the
    # stock `pdf(::Beta)` — which calls `xlogy`/`xlog1py` via
    # `StatsFuns.betapdf` — gives 1.5 for the β-partial where the correct
    # value is ≈0.807 at `Beta(2,1)`, `x=0.5`). The override routes around
    # both by using `log`/`log1p` directly; this pins that it matches the
    # ForwardDiff reference on both Enzyme modes, where the scenario suite's
    # ~1e-6 gradient tolerance would not catch this (the wrong value is not
    # subtly off, but a different scenario mix could mask it).
    using ADTypes: AutoEnzyme, AutoForwardDiff
    using DifferentiationInterface: gradient
    using Enzyme: Enzyme
    using ForwardDiff: ForwardDiff
    using EpiAwareADTools: pdf_ad_safe
    using Distributions: Beta

    f(v) = pdf_ad_safe(Beta(v[1], v[2]), v[3])
    cases = [
        [2.0, 1.0, 0.5],
        [2.3, 1.7, 0.3],
        [0.5, 2.0, 0.2],
        [5.0, 0.4, 0.8],
    ]
    for input in cases
        ref = gradient(f, AutoForwardDiff(), input)
        g_rev = gradient(f, AutoEnzyme(mode = Enzyme.Reverse), input)
        g_fwd = gradient(f, AutoEnzyme(mode = Enzyme.Forward), input)
        @test isapprox(g_rev, ref; rtol = 1.0e-10, atol = 1.0e-12)
        @test isapprox(g_fwd, ref; rtol = 1.0e-10, atol = 1.0e-12)
    end
end


@testitem "_beta_cdf nested Dual Hessian and mixed-tag derivatives" tags = [
    :ad, :forwarddiff,
] begin
    using Distributions: Beta, TDist, logcdf, logccdf
    using FiniteDifferences: central_fdm
    using ForwardDiff: ForwardDiff
    using EpiAwareADTools: _beta_cdf, cdf_ad_safe, logcdf_ad_safe,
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

    f(v) = _beta_cdf(v[1], v[2], v[3])
    # Covers the direct branch (x <= α/(α+β)) and the reflected branch
    # (x > α/(α+β)).
    for x0 in ([2.3, 1.7, 0.3], [2.3, 1.7, 0.8])
        H_ad = ForwardDiff.hessian(f, x0)
        H_fd = fd_hessian(f, x0)
        @test all(isfinite, H_ad)
        @test isapprox(H_ad, H_ad'; atol = 1.0e-12, rtol = 1.0e-12)
        @test isapprox(H_ad, H_fd; atol = 1.0e-10, rtol = 1.0e-8)

        H_jac = ForwardDiff.jacobian(v -> ForwardDiff.gradient(f, v), x0)
        @test isapprox(H_jac, H_ad; atol = 1.0e-12, rtol = 1.0e-12)
    end

    # Mixed-tag nested derivatives (both tag orderings): peeling every Dual
    # unconditionally under the first argument's tag silently returns 0.0 here.
    x0 = [2.3, 1.7, 0.3]
    H0 = ForwardDiff.hessian(f, x0)
    d2_αβ = ForwardDiff.derivative(
        α -> ForwardDiff.derivative(β -> _beta_cdf(α, β, x0[3]), x0[2]),
        x0[1]
    )
    d2_βα = ForwardDiff.derivative(
        β -> ForwardDiff.derivative(α -> _beta_cdf(α, β, x0[3]), x0[1]),
        x0[2]
    )
    @test isapprox(d2_αβ, H0[1, 2]; atol = 1.0e-12, rtol = 1.0e-12)
    @test isapprox(d2_βα, H0[1, 2]; atol = 1.0e-12, rtol = 1.0e-12)

    # Boundary guards return exact zero Hessians under nested Duals.
    @test ForwardDiff.hessian(f, [2.3, 1.7, -0.5]) == zeros(3, 3)
    @test ForwardDiff.hessian(f, [2.3, 1.7, 1.5]) == zeros(3, 3)

    # Disparate shape Hessian stays finite and symmetric through rescaling.
    H_disp = ForwardDiff.hessian(f, [1.0e4, 1.0e-3, 0.9995])
    @test all(isfinite, H_disp)
    @test isapprox(H_disp, H_disp'; atol = 1.0e-10, rtol = 1.0e-8)

    # Public hooks and Distributions.logcdf/logccdf methods on Beta and TDist.
    for (fn, pt) in [
            (v -> cdf_ad_safe(Beta(v[1], v[2]), v[3]), x0),
            (v -> logcdf_ad_safe(Beta(v[1], v[2]), v[3]), x0),
            (v -> logccdf_ad_safe(Beta(v[1], v[2]), v[3]), x0),
            (v -> logcdf(Beta(v[1], v[2]), v[3]), x0),
            (v -> logccdf(Beta(v[1], v[2]), v[3]), x0),
            (v -> cdf_ad_safe(TDist(v[1]), v[2]), [5.0, 1.2]),
            (v -> logcdf(TDist(v[1]), v[2]), [5.0, 1.2]),
            (v -> logccdf(TDist(v[1]), v[2]), [5.0, 1.2]),
        ]
        H_ad = ForwardDiff.hessian(fn, pt)
        H_fd = fd_hessian(fn, pt)
        @test all(isfinite, H_ad)
        @test isapprox(H_ad, H_fd; atol = 1.0e-9, rtol = 1.0e-8)
    end
end
