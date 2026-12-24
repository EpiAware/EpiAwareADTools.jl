# Unit-level AD coverage for Skellam CDF rules and the Enzyme helpers hoisted
# into `EpiAwareADToolsEnzymeExt`. Complements `scenarios.jl`, which sweeps
# `cdf_ad_safe` / `_skellam_cdf` across every working AD backend.

@testitem "_skellam_cdf passes Mooncake.TestUtils.test_rule" tags = [
    :ad, :mooncake, :mooncake_reverse,
] begin
    using Random: MersenneTwister
    using Mooncake: Mooncake
    using EpiAwareADTools: _skellam_cdf

    for T in (Float64, Float32)
        cases = [
            (T(2.3), T(1.7), -3),
            (T(2.3), T(1.7), -1),
            (T(2.3), T(1.7), 0),
            (T(2.3), T(1.7), 2),
            (T(0.4), T(3.1), 1),
        ]
        for mode in (Mooncake.ReverseMode, Mooncake.ForwardMode),
                (μ1, μ2, k) in cases

            Mooncake.TestUtils.test_rule(
                MersenneTwister(20260712),
                _skellam_cdf, μ1, μ2, k;
                is_primitive = true,
                perf_flag = :none,
                mode = mode
            )
        end
    end
end

@testitem "Distributions.cdf(::Skellam, ::Integer) passes Mooncake rule tests" tags = [
    :ad, :mooncake, :mooncake_reverse,
] begin
    using Random: MersenneTwister
    using Distributions: Distributions, Skellam, cdf, ccdf, logcdf, logccdf
    using DifferentiationInterface: AutoFiniteDifferences, AutoMooncake,
        AutoMooncakeForward, gradient
    using FiniteDifferences: central_fdm
    using Mooncake: Mooncake
    using EpiAwareADTools: EpiAwareADTools

    fd = AutoFiniteDifferences(; fdm = central_fdm(7, 1))
    for T in (Float64, Float32), k in (-3, -1, 0, 2)
        d = Skellam(T(2.3), T(1.7))
        for mode in (Mooncake.ReverseMode, Mooncake.ForwardMode)
            Mooncake.TestUtils.test_rule(
                MersenneTwister(20260713),
                Distributions.cdf, d, k;
                is_primitive = true,
                perf_flag = :none,
                mode = mode
            )
        end
    end

    for backend in (
            AutoMooncake(; config = nothing),
            AutoMooncakeForward(),
        )
        for fn in (
                θ -> cdf(Skellam(θ[1], θ[2]), -2),
                θ -> cdf(Skellam(θ[1], θ[2]), 1.7),
                θ -> logcdf(Skellam(θ[1], θ[2]), 1),
                θ -> ccdf(Skellam(θ[1], θ[2]), 0),
                θ -> logccdf(Skellam(θ[1], θ[2]), 2),
            )
            g = gradient(fn, backend, [2.3, 1.7])
            ref = gradient(fn, fd, [2.3, 1.7])
            @test isapprox(g, ref; atol = 1.0e-8, rtol = 1.0e-7)
        end
    end
end

@testitem "Skellam AD-safe hooks under ForwardDiff and Enzyme" tags = [
    :ad, :forwarddiff, :enzyme, :enzyme_reverse, :enzyme_forward,
] begin
    using Distributions: Skellam, pdf
    using DifferentiationInterface: AutoEnzyme, AutoFiniteDifferences,
        AutoForwardDiff, derivative, gradient
    using Enzyme: Enzyme
    using FiniteDifferences: central_fdm
    using ForwardDiff: ForwardDiff
    using EpiAwareADTools

    fd = AutoFiniteDifferences(; fdm = central_fdm(7, 1))
    backends = (
        AutoForwardDiff(),
        AutoEnzyme(; mode = Enzyme.set_runtime_activity(Enzyme.Reverse)),
        AutoEnzyme(; mode = Enzyme.set_runtime_activity(Enzyme.Forward)),
    )

    for b in backends
        for x in (-2, 0, 1.7, 3)
            for fn in (
                    θ -> cdf_ad_safe(Skellam(θ[1], θ[2]), x),
                    θ -> logcdf_ad_safe(Skellam(θ[1], θ[2]), x),
                    θ -> ccdf_ad_safe(Skellam(θ[1], θ[2]), x),
                    θ -> logccdf_ad_safe(Skellam(θ[1], θ[2]), x),
                )
                g = gradient(fn, b, [2.3, 1.7])
                ref = gradient(fn, fd, [2.3, 1.7])
                @test isapprox(g, ref; atol = 1.0e-8, rtol = 1.0e-7)
            end
        end

        # Near-zero rate guard: still positive and finite in both rates
        # (compare against analytic telescoping partials because wide FD
        # stencils step into negative μ1).
        g_small = gradient(
            θ -> cdf_ad_safe(Skellam(θ[1], θ[2]), 0), b, [1.0e-5, 1.2]
        )
        d_small = Skellam(1.0e-5, 1.2)
        @test isapprox(
            g_small, [-pdf(d_small, 0), pdf(d_small, 1)];
            atol = 1.0e-8, rtol = 1.0e-6,
        )
    end

    # Evaluation-point Dual derivative is zero (piecewise constant in u) and
    # boundary values produce zero partials / NaN where expected.
    for fn in (cdf_ad_safe, logcdf_ad_safe, ccdf_ad_safe, logccdf_ad_safe)
        dfn(u) = derivative(v -> fn(Skellam(2.3, 1.7), v), AutoForwardDiff(), u)
        @test dfn(1.3) == 0.0
        @test dfn(Inf) == 0.0
        @test dfn(-Inf) == 0.0
        @test isnan(fn(Skellam(2.3, 1.7), NaN))
    end
end

@testitem "Enzyme deepcopy(::AbstractArray{Union{Missing, T}}) inactive rule" tags = [
    :ad, :enzyme, :enzyme_reverse, :enzyme_forward,
] begin
    using DifferentiationInterface: AutoEnzyme, Constant, gradient, jacobian
    using Enzyme: Enzyme
    using EpiAwareADTools

    obs = Union{Missing, Float64}[1.0, missing, 3.0]
    obs32 = Union{Missing, Float32}[1.0f0, missing, 3.0f0]
    struct _MissingCarrier
        data::Vector{Union{Missing, Float64}}
    end
    carrier = _MissingCarrier(obs)

    function loss_vec(θ, y)
        copy_y = deepcopy(y)
        acc = zero(eltype(θ))
        for v in copy_y
            acc += ismissing(v) ? θ[2] : θ[1] * v
        end
        return acc
    end

    function loss_nested(θ, c)
        copy_y = deepcopy(c.data)
        return sum(v -> ismissing(v) ? θ[2] : θ[1] * v, copy_y)
    end

    for mode in (
            Enzyme.set_runtime_activity(Enzyme.Reverse),
            Enzyme.set_runtime_activity(Enzyme.Forward),
        )
        b = AutoEnzyme(; mode = mode)
        @test gradient(loss_vec, b, [2.0, 0.5], Constant(obs)) ≈ [4.0, 1.0]
        g32 = gradient(loss_vec, b, [2.0f0, 0.5f0], Constant(obs32))
        @test g32 ≈ [4.0f0, 1.0f0]
        g_nested = gradient(loss_nested, b, [2.0, 0.5], Constant(carrier))
        @test g_nested ≈ [4.0, 1.0]
    end

    # Batched forward mode exercises `BatchDuplicated` / multiple directions.
    b_fwd = AutoEnzyme(; mode = Enzyme.set_runtime_activity(Enzyme.Forward))
    J = jacobian(
        (θ, y, c) -> [loss_vec(θ, y), loss_nested(θ, c)],
        b_fwd, [2.0, 0.5], Constant(obs), Constant(carrier),
    )
    @test J ≈ [4.0 1.0; 4.0 1.0]
end

@testitem "Enzyme forward LinearAlgebra.dot rules (unbatched and batched)" tags = [
    :ad, :enzyme, :enzyme_forward, :enzyme_reverse,
] begin
    using DifferentiationInterface: AutoEnzyme, AutoForwardDiff, Constant,
        gradient, jacobian
    using Enzyme: Enzyme
    using ForwardDiff: ForwardDiff
    using LinearAlgebra: dot
    using EpiAwareADTools

    x0 = [1.5, -2.0, 0.5]
    y0 = [3.0, 0.25, -1.0]
    fd = AutoForwardDiff()

    for mode in (
            Enzyme.set_runtime_activity(Enzyme.Forward),
            Enzyme.set_runtime_activity(Enzyme.Reverse),
        )
        b = AutoEnzyme(; mode = mode)
        @test gradient((x, y) -> dot(x, y), b, x0, Constant(y0)) ≈ y0
        @test gradient((y, x) -> dot(x, y), b, y0, Constant(x0)) ≈ x0
        @test gradient(v -> dot(v[1:3], v[4:6]), b, vcat(x0, y0)) ≈ vcat(y0, x0)
    end

    # Multi-direction batched forward mode (`jacobian` makes a
    # `BatchDuplicated`).
    b_fwd = AutoEnzyme(; mode = Enzyme.set_runtime_activity(Enzyme.Forward))
    f_batched(v, x, y) = [dot(v[1:3], y), dot(x, v[4:6]), dot(v[1:3], v[4:6])]
    @test jacobian(f_batched, b_fwd, vcat(x0, y0), Constant(x0), Constant(y0)) ≈
        jacobian(f_batched, fd, vcat(x0, y0), Constant(x0), Constant(y0))

    # A discarded `dot` result gives a `Const` return with batched arguments.
    function discarded(p)
        dot(p[1:3], p[4:6])
        return [p[1], 2 * p[5]]
    end
    @test jacobian(discarded, b_fwd, vcat(x0, y0)) ≈
        jacobian(discarded, fd, vcat(x0, y0))

    # Width greater than the vector length, a Rayleigh quotient with both
    # arguments active, and array (matrix) arguments.
    A0 = [2.0 0.3 0.1; 0.2 1.5 0.4; 0.1 0.2 1.0]
    function rayleigh(p)
        x = p[1:3]
        return dot(x, reshape(p[4:12], 3, 3) * x) / dot(x, x)
    end
    p0 = vcat(x0, vec(A0))
    @test gradient(rayleigh, b_fwd, p0) ≈ gradient(rayleigh, fd, p0)
    frobenius(p) = dot(reshape(p[1:9], 3, 3), reshape(p[10:18], 3, 3))
    q0 = vcat(vec(A0), vec(A0'))
    @test gradient(frobenius, b_fwd, q0) ≈ gradient(frobenius, fd, q0)
end
