# Unit-level AD coverage for the beta CDF rules. Complements the scenario
# suite in `scenarios.jl`: those check end-to-end gradient agreement at scenario
# tolerance (~1e-6); these pin the implementation-level guarantees (continued-
# fraction accuracy, rule dispatch, defensive guards) that no scenario exercises
# directly. Mirrors `gamma_ad.jl`'s structure for the beta-CDF counterpart.
#
# Each item is mode-agnostic (it exercises both modes of a backend's rules), so
# it is tagged for a single canonical backend and runs once across the
# per-backend CI jobs; the untagged `task test-ad` run executes every item.

@testitem "_rib_value_and_partials matches FiniteDifferences" tags = [
    :ad, :forwarddiff,
] begin
    using SpecialFunctions: beta_inc
    using FiniteDifferences: central_fdm
    using DifferentiationInterface: AutoFiniteDifferences, derivative
    using EpiAwareADTools: _rib_value_and_partials

    fd = AutoFiniteDifferences(; fdm = central_fdm(7, 1))

    # Grid spans the parameter regimes Boik & Robinson-Cox validate against
    # (small/large shapes, x on both sides of the midpoint) plus the small-q
    # regime ScoringRules' LogLogistic/Student-t call sites land in.
    grid = [
        (0.001, 1.5, 11.0), (0.5, 1.5, 11.0),
        (0.2, 2.0, 3.0), (0.3, 4.5, 0.5),
        (0.1, 1.8, 0.4), (0.6, 2.5, 0.7),
        (0.5, 1.0e2, 1.0e2), (0.9, 1.2, 0.6),
    ]
    for (x, p, q) in grid
        # Only valid on the primary branch x <= p/(p+q); every grid point
        # above satisfies this (the caller, _beta_cdf_value_and_partials,
        # handles the reflected regime via symmetry, tested separately below).
        truth_p = derivative(a -> first(beta_inc(a, q, x)), fd, p)
        truth_q = derivative(b -> first(beta_inc(p, b, x)), fd, q)
        _, dp, dq = _rib_value_and_partials(x, p, q)
        @test isapprox(dp, truth_p; atol = 1.0e-8, rtol = 1.0e-6)
        @test isapprox(dq, truth_q; atol = 1.0e-8, rtol = 1.0e-6)
    end
end

@testitem "_rib_value_and_partials disparate-shape regression (#42)" tags = [
    :ad, :forwarddiff,
] begin
    # Boundary-adjacent, wildly disparate p/q regime a plausible
    # Student-t/LogLogistic/Beta `crps` call site can land in (see issue
    # #42): before the continued fraction's A_n/B_n accumulators were
    # rescaled, these overflowed to Inf around n~100, and the final
    # `A * dB_p / B^2` combination produced NaN for both shape partials.
    # Values from a direct check against `SpecialFunctions.beta_inc` and a
    # manual finite-difference ground truth (issue #42's own repro table).
    using SpecialFunctions: beta_inc
    using EpiAwareADTools: _rib_value_and_partials

    cases = [
        (1.0e5, 0.01, 0.999999),
        (1.0e6, 0.001, 0.9999999),
        (1.0e7, 0.0001, 0.99999999),
        (1.0e3, 0.001, 0.9999),
        (50.0, 0.02, 0.999),
    ]
    for (p, q, x) in cases
        Ω, dp, dq = _rib_value_and_partials(x, p, q)
        @test isfinite(Ω)
        @test isfinite(dp)
        @test isfinite(dq)

        true_Ω = first(beta_inc(p, q, x))
        @test isapprox(Ω, true_Ω; rtol = 1.0e-8)
    end
end

@testitem "_rib_value_and_partials converges well under maxiter" tags = [
    :ad, :forwarddiff,
] begin
    # Hitting `maxiter` returns the last iterate with only a `@debug`
    # trace, so pin that the default ceiling has a wide margin: raising
    # `maxiter` well past it must not change the answer, even one step
    # more disparate than the harshest #42 grid point.
    using EpiAwareADTools: _rib_value_and_partials

    cases = [
        (1.0e7, 0.0001, 0.99999999),
        (1.0e8, 1.0e-5, 0.999999999),
    ]
    for (p, q, x) in cases
        res = _rib_value_and_partials(x, p, q)
        res_deep = _rib_value_and_partials(x, p, q; maxiter = 4000)
        @test all(isfinite, res)
        @test all(isapprox.(res, res_deep; rtol = 1.0e-11, atol = 1.0e-13))
        # Convergence within half the default ceiling pins an actual
        # factor-of-two margin, not merely that the ceiling was not hit:
        # this line is the erosion signal if a future change slows the
        # fraction down.
        res_half = _rib_value_and_partials(x, p, q; maxiter = 500)
        @test all(isapprox.(res_half, res_deep; rtol = 1.0e-11, atol = 1.0e-13))
    end
end

@testitem "_rib_value_and_partials rescale guards Float32" tags = [
    :ad, :forwarddiff,
] begin
    # The rescale threshold is `sqrt(floatmax(T))`, not a Float64
    # literal: Float32 accumulators overflow at ~3.4e38, which a fixed
    # 1e100 trigger could never see, reproducing #42's NaN untouched.
    using EpiAwareADTools: _rib_value_and_partials

    p, q, x = 1.0f5, 0.01f0, 0.999999f0
    res32 = _rib_value_and_partials(x, p, q)
    @test all(isfinite, res32)
    res64 = _rib_value_and_partials(Float64(x), Float64(p), Float64(q))
    @test all(isapprox.(res32, res64; rtol = 1.0e-3, atol = 1.0e-6))
end

@testitem "_beta_cdf_value_and_partials vs Distributions.jl (disparate)" tags = [
    :ad, :forwarddiff,
] begin
    # Property check (issue #42): the AD-traced primal comes from
    # `_beta_cdf_value_and_partials`'s continued fraction, not directly
    # from `SpecialFunctions.beta_inc` (see `_beta_cdf` vs. the ChainRules
    # extension's `rrule`/`frule`), so it must independently agree with
    # Distributions.jl's own `Beta` CDF/PDF — not merely avoid NaN — across
    # a spread of shape-ratio magnitudes and boundary-adjacent `x`,
    # covering both the direct and reflected continued-fraction branches.
    using Distributions: Beta, cdf, pdf
    using EpiAwareADTools: _beta_cdf_value_and_partials

    grid = [
        (1.0e5, 0.01, 0.999999), (1.0e6, 0.001, 0.9999999),
        (1.0e7, 0.0001, 0.99999999), (1.0e3, 0.001, 0.9999),
        (50.0, 0.02, 0.999), (0.01, 1.0e5, 0.000001),
        (0.001, 1.0e6, 1.0e-7), (1.0e4, 1.0e-3, 0.9995),
        (2.0, 1.0e5, 0.00005), (1.0e5, 2.0, 0.99998),
    ]
    for (α, β, x) in grid
        Ω, dα, dβ, dx = _beta_cdf_value_and_partials(α, β, x)
        @test all(isfinite, (Ω, dα, dβ, dx))
        @test isapprox(Ω, cdf(Beta(α, β), x); rtol = 1.0e-9)
        @test isapprox(dx, pdf(Beta(α, β), x); rtol = 1.0e-9)
    end
end

@testitem "_beta_cdf_value_and_partials reflection symmetry matches direct computation" tags = [
    :ad, :forwarddiff,
] begin
    using EpiAwareADTools: _beta_cdf_value_and_partials

    # Cases where x > α/(α+β), forcing the reflected branch, checked against
    # the same quantity computed directly on the swapped, non-reflected call
    # (I_x(α,β) = 1 - I_{1-x}(β,α); differentiating both sides gives the
    # dα/dβ swap-and-negate the implementation applies).
    cases = [(0.9, 1.5, 11.0), (0.7, 2.0, 3.0), (0.99, 1.0, 5.0)]
    for (x, α, β) in cases
        Ω, dα, dβ, dx = _beta_cdf_value_and_partials(α, β, x)
        Ω_ref, d_at_β, d_at_α, dx_ref = _beta_cdf_value_and_partials(
            β, α, 1 - x
        )
        # These 1e-12 tolerances sit one order above the continued
        # fraction's 1e-13 exit tolerances (`_rib_value_and_partials`),
        # which both calls reach independently — tighten those first if
        # ever tightening these.
        @test isapprox(Ω, 1 - Ω_ref; atol = 1.0e-12, rtol = 1.0e-12)
        @test isapprox(dα, -d_at_α; atol = 1.0e-12, rtol = 1.0e-12)
        @test isapprox(dβ, -d_at_β; atol = 1.0e-12, rtol = 1.0e-12)
    end
end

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

@testitem "Enzyme pdf_ad_safe Beta rule" tags = [:ad, :enzyme, :enzyme_reverse] begin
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

@testitem "_beta_cdf rrule zero/one-input guards" tags = [:ad, :forwarddiff] begin
    # Exercise the x <= 0 and x >= 1 early-return branches that the scenario
    # suite never hits (all gradient grids use strictly interior x).
    using ChainRulesCore: rrule, NoTangent
    using EpiAwareADTools: _beta_cdf

    Ω, pb = rrule(_beta_cdf, 2.0, 1.5, 0.0)
    @test Ω == 0.0
    @test pb(1.0) == (NoTangent(), 0.0, 0.0, 0.0)

    Ω_neg, pb_neg = rrule(_beta_cdf, 2.0, 1.5, -0.5)
    @test Ω_neg == 0.0
    @test pb_neg(1.0) == (NoTangent(), 0.0, 0.0, 0.0)

    Ω_one, pb_one = rrule(_beta_cdf, 2.0, 1.5, 1.0)
    @test Ω_one == 1.0
    @test pb_one(1.0) == (NoTangent(), 0.0, 0.0, 0.0)

    Ω_above, pb_above = rrule(_beta_cdf, 2.0, 1.5, 1.5)
    @test Ω_above == 1.0
    @test pb_above(1.0) == (NoTangent(), 0.0, 0.0, 0.0)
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
    # Covers direct branch (x <= α/(α+β)) and reflected branch (x > α/(α+β)).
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
