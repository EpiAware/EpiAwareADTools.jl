# A compiled tape records one point and is replayed at others. Each rule is
# recorded at one point and replayed at several, on both sides of the switches
# inside it, and compared with ForwardDiff at each.

@testitem "compiled ReverseDiff tapes replay quantiles" tags = [
    :ad, :reversediff_compiled,
] begin
    using EpiAwareADTools, Distributions, ForwardDiff, ReverseDiff

    mixture(θ) = MixtureModel([Gamma(θ[1], θ[2]), Gamma(2θ[1], θ[2])])
    laws = (
        (θ -> Gamma(θ[1], θ[2]), [[2.0, 1.0], [6.0, 0.5], [0.4, 3.0]]),
        (θ -> Beta(θ[1], θ[2]), [[2.0, 3.0], [8.0, 1.5], [0.6, 0.7]]),
        (θ -> LogNormal(θ[1], θ[2]), [[0.0, 1.0], [2.0, 0.3]]),
        (θ -> Weibull(θ[1], θ[2]), [[1.5, 2.0], [4.0, 0.5]]),
        (θ -> TDist(θ[1]), [[3.0], [12.0]]),
        (mixture, [[2.0, 1.0], [5.0, 0.4]]),
    )
    for (law, points) in laws, p in (0.05, 0.7)
        f = θ -> quantile_ad_safe(law(θ), p)
        tape = ReverseDiff.compile(ReverseDiff.GradientTape(f, first(points)))
        for θ in points
            got = ReverseDiff.gradient!(similar(θ), tape, θ)
            @test got ≈ ForwardDiff.gradient(f, θ) rtol = 1.0e-8
        end
    end
end

# The survival comes from the tail series once it underflows.
@testitem "compiled ReverseDiff tapes replay the underflowed survival" tags = [
    :ad, :reversediff_compiled,
] begin
    using EpiAwareADTools: _gamma_logccdf
    using ForwardDiff, ReverseDiff

    f = θ -> _gamma_logccdf(θ[1], θ[2], θ[3])
    points = [[1.0e4, 1.0e-3, 11.0], [1.0e4, 1.0e-3, 20.0]]
    for recorded in points
        tape = ReverseDiff.compile(ReverseDiff.GradientTape(f, recorded))
        for θ in points
            got = ReverseDiff.gradient!(similar(θ), tape, θ)
            @test got ≈ ForwardDiff.gradient(f, θ) rtol = 1.0e-10
        end
    end
end

# A hook that picks a tail or a series from its values, recorded on one side of
# the switch and replayed on the other.
@testitem "compiled ReverseDiff tapes replay the hooks" tags = [
    :ad, :reversediff_compiled,
] begin
    using EpiAwareADTools, Distributions, ForwardDiff, ReverseDiff

    function truncation(lower, upper)
        return θ -> truncated_ad_safe(Gamma(θ[1], θ[2]), lower, upper)
    end
    # (law, points `[θ..., x]`), the point `x` moving with the parameters.
    laws = (
        (
            θ -> Gamma(θ[1], θ[2]),
            [[2.5, 2.0, 0.5], [2.5, 2.0, 60.0], [60.0, 1.0, 1.0e-6]],
        ),
        (θ -> Beta(θ[1], θ[2]), [[2.0, 3.0, 0.1], [2.0, 3.0, 0.9]]),
        (θ -> Normal(θ[1], θ[2]), [[0.0, 1.0, -30.0], [0.0, 1.0, 30.0]]),
        (θ -> LogNormal(θ[1], θ[2]), [[0.0, 1.0, 1.0e-13], [0.0, 1.0, 1.0e13]]),
        (θ -> TDist(θ[1]), [[5.0, -20.0], [5.0, 2.0e-8], [5.0, 20.0]]),
        (
            truncation(nothing, 200.0),
            [[2.5, 2.0, 3.0], [2.5, 2.0, 150.0], [2.5, 2.0, 0.01]],
        ),
        (truncation(1.0e-6, nothing), [[2.5, 2.0, 1.0e-5], [2.5, 2.0, 150.0]]),
        (truncation(1.0, 400.0), [[2.5, 2.0, 2.0], [2.5, 2.0, 300.0]]),
        (
            θ -> MixtureModel([Gamma(θ[1], 1.0), Gamma(θ[2], 1.0)]),
            [[2.0, 3.0, 1.0], [200.0, 3.0, 1.0], [2.0, 300.0, 1.0]],
        ),
    )
    hooks = (
        cdf_ad_safe, ccdf_ad_safe, logcdf_ad_safe, logccdf_ad_safe,
        logpdf_ad_safe,
    )
    for (law, points) in laws, hook in hooks, recorded in points
        f = θ -> hook(law(θ[1:(end - 1)]), θ[end])
        tape = ReverseDiff.compile(ReverseDiff.GradientTape(f, recorded))
        for θ in points
            want = ForwardDiff.gradient(f, θ)
            all(isfinite, want) || continue
            got = ReverseDiff.gradient!(similar(θ), tape, θ)
            @test got ≈ want rtol = 1.0e-5 atol = 1.0e-10
        end
    end
end

@testitem "compiled ReverseDiff tapes replay the rules" tags = [
    :ad, :reversediff_compiled,
] begin
    using EpiAwareADTools: _gamma_cdf, _gamma_logccdf, _gamma_logcdf,
        _beta_cdf, _beta_logcdf, _beta_logccdf, _skellam_cdf, matrix_exp,
        matrix_expm1, psd_sqrt
    using ForwardDiff, ReverseDiff

    function replays(f, points)
        tape = ReverseDiff.compile(ReverseDiff.GradientTape(f, first(points)))
        for θ in points
            got = ReverseDiff.gradient!(similar(θ), tape, θ)
            want = ForwardDiff.gradient(f, θ)
            @test got ≈ want rtol = 1.0e-10 atol = 1.0e-12
        end
        return nothing
    end

    # (shape, scale, x): below and above the mean, and far into each tail.
    gamma = [
        [2.0, 1.0, 1.5], [4.0, 0.7, 3.0], [2.5, 2.0, 40.0],
        [60.0, 1.0, 1.0e-6], [0.4, 3.0, 0.01],
    ]
    for f in (_gamma_cdf, _gamma_logccdf, _gamma_logcdf)
        replays(θ -> f(θ[1], θ[2], θ[3]), gamma)
    end

    beta = [
        [2.0, 3.0, 0.2], [5.0, 1.5, 0.9], [60.0, 2.0, 1.0e-8],
        [2.0, 60.0, 0.999], [0.5, 0.5, 0.5],
    ]
    for f in (_beta_cdf, _beta_logcdf, _beta_logccdf)
        replays(θ -> f(θ[1], θ[2], θ[3]), beta)
    end

    skellam = [[1.0, 2.0], [6.0, 0.5], [0.3, 9.0]]
    for k in (-2, 0, 3)
        replays(θ -> _skellam_cdf(θ[1], θ[2], k), skellam)
    end

    # Small and large norms take different scaling in the exponential.
    matrices = [
        [0.1, 0.2, -0.3, 0.05], [3.0, -1.0, 2.0, -4.0],
        [12.0, 0.0, 1.0, -9.0],
    ]
    for f in (matrix_exp, matrix_expm1)
        replays(θ -> sum(abs2, f(reshape(θ, 2, 2))), matrices)
    end
    # Full rank and rank deficient.
    function gram_root(θ)
        B = reshape(θ, 2, 2)
        return sum(abs2, psd_sqrt(B * B') * [1.0, 2.0])
    end
    replays(gram_root, [[1.0, 0.2, 0.3, 2.0], [2.0, 1.0, 2.0, 1.0]])
end

# The side of a support edge is chosen again on each replay, whichever side the
# tape was recorded on.
@testitem "compiled ReverseDiff tapes replay support edges" tags = [
    :ad, :reversediff_compiled,
] begin
    using EpiAwareADTools, Distributions, ForwardDiff, ReverseDiff

    laws = (
        (θ -> Gamma(θ[1], θ[2]), [2.0, 1.0]),
        (θ -> Erlang(2, θ[1]), [1.5]),
        (θ -> Chisq(θ[1]), [3.0]),
        (θ -> Chi(θ[1]), [3.0]),
        (θ -> InverseGamma(θ[1], θ[2]), [3.0, 2.0]),
        (θ -> Beta(θ[1], θ[2]), [2.0, 3.0]),
        (θ -> BetaPrime(θ[1], θ[2]), [2.0, 3.0]),
        (θ -> FDist(θ[1], θ[2]), [4.0, 6.0]),
        (θ -> LogNormal(θ[1], θ[2]), [0.0, 1.0]),
        (θ -> Weibull(θ[1], θ[2]), [1.5, 2.0]),
    )
    hooks = (
        cdf_ad_safe, ccdf_ad_safe, logcdf_ad_safe, logccdf_ad_safe,
        pdf_ad_safe, logpdf_ad_safe,
    )
    points = (-1.0, 0.0, 0.4, 3.0, Inf)
    for (law, p) in laws, hook in hooks, recorded in points
        f = θ -> hook(law(θ[1:(end - 1)]), θ[end])
        tape = ReverseDiff.compile(
            ReverseDiff.GradientTape(f, [p; recorded])
        )
        for x in points
            θ = [p; x]
            result = ReverseDiff.DiffResults.GradientResult(θ)
            ReverseDiff.gradient!(result, tape, θ)
            value = ReverseDiff.DiffResults.value(result)
            @test value ≈ f(θ) rtol = 1.0e-8 nans = true
            isfinite(value) || continue
            got = ReverseDiff.DiffResults.gradient(result)
            want = ForwardDiff.gradient(f, θ)
            @test got ≈ want rtol = 1.0e-6 atol = 1.0e-10
        end
    end
end

# The count hooks are Gamma and Beta ones at the count law's parameter, so a
# replay crosses their tail switches.
@testitem "compiled ReverseDiff tapes replay the count hooks" tags = [
    :ad, :reversediff_compiled,
] begin
    using EpiAwareADTools, Distributions, ForwardDiff, ReverseDiff

    # (law, points `[θ..., u]`), the count point `u` moving with the parameters.
    laws = (
        (θ -> Poisson(θ[1]), [[3.0, 2.0], [80.0, 2.0], [0.01, 9.0]]),
        (
            θ -> NegativeBinomial(θ[1], θ[2]),
            [[3.0, 0.4, 2.0], [3.0, 0.95, 2.0], [50.0, 0.05, 20.0]],
        ),
        (
            θ -> Binomial(20, θ[1]),
            [[0.2, 3.0], [0.9, 3.0], [0.05, 17.0], [0.9, 25.0], [0.4, -1.0]],
        ),
    )
    hooks = (cdf_ad_safe, ccdf_ad_safe, logcdf_ad_safe, logccdf_ad_safe)
    for (law, points) in laws, hook in hooks, recorded in points
        f = θ -> hook(law(θ[1:(end - 1)]), θ[end])
        tape = ReverseDiff.compile(ReverseDiff.GradientTape(f, recorded))
        for θ in points
            result = ReverseDiff.DiffResults.GradientResult(θ)
            ReverseDiff.gradient!(result, tape, θ)
            value = ReverseDiff.DiffResults.value(result)
            @test value ≈ f(θ) rtol = 1.0e-8
            isfinite(value) || continue
            got = ReverseDiff.DiffResults.gradient(result)
            @test got ≈ ForwardDiff.gradient(f, θ) rtol = 1.0e-6 atol = 1.0e-10
        end
    end
end

# A point or a bound on the tape can cross the truncation window between
# replays.
@testitem "compiled ReverseDiff tapes replay the truncation window" tags = [
    :ad, :reversediff_compiled,
] begin
    using EpiAwareADTools, Distributions, ForwardDiff, ReverseDiff

    both(θ) = truncated_ad_safe(Gamma(θ[1], θ[2]); lower = 1.0, upper = 9.0)
    cases = (
        (
            both, θ -> θ[3],
            [[2.0, 3.0, x] for x in (-1.0, 0.5, 1.0, 4.0, 9.0, 12.0)],
        ),
        (
            θ -> truncated_ad_safe(
                Gamma(θ[1], θ[2]); lower = θ[3], upper = 9.0
            ),
            θ -> 4.0, [[2.0, 3.0, l] for l in (-1.0, 1.0, 5.0)],
        ),
        (
            θ -> truncated_ad_safe(
                Gamma(θ[1], θ[2]); lower = 1.0, upper = θ[3]
            ),
            θ -> 4.0, [[2.0, 3.0, u] for u in (2.0, 5.0, 30.0)],
        ),
        (
            θ -> truncated_ad_safe(Poisson(θ[1]); lower = 2.0, upper = 8.0),
            θ -> θ[2], [[4.0, x] for x in (0.0, 2.0, 5.0, 8.0, 11.0)],
        ),
    )
    hooks = (cdf_ad_safe, ccdf_ad_safe, logcdf_ad_safe, logccdf_ad_safe)
    for (law, point, points) in cases, hook in hooks, recorded in points
        f = θ -> hook(law(θ), point(θ))
        tape = ReverseDiff.compile(ReverseDiff.GradientTape(f, recorded))
        for θ in points
            result = ReverseDiff.DiffResults.GradientResult(θ)
            ReverseDiff.gradient!(result, tape, θ)
            value = ReverseDiff.DiffResults.value(result)
            @test value ≈ f(θ) rtol = 1.0e-8 atol = 1.0e-12
            isfinite(value) || continue
            got = ReverseDiff.DiffResults.gradient(result)
            @test got ≈ ForwardDiff.gradient(f, θ) rtol = 1.0e-6 atol = 1.0e-10
        end
    end
end

@testitem "hooks have a zero gradient at infinity" tags = [
    :ad, :forwarddiff,
] begin
    using EpiAwareADTools, Distributions, ForwardDiff

    laws = (
        (θ -> Gamma(θ[1], θ[2]), [2.0, 1.0]),
        (θ -> Erlang(2, θ[1]), [1.5]),
        (θ -> Chisq(θ[1]), [3.0]),
        (θ -> Chi(θ[1]), [3.0]),
        (θ -> InverseGamma(θ[1], θ[2]), [3.0, 2.0]),
        (θ -> Beta(θ[1], θ[2]), [2.0, 3.0]),
        (θ -> BetaPrime(θ[1], θ[2]), [2.0, 3.0]),
        (θ -> FDist(θ[1], θ[2]), [4.0, 6.0]),
        (θ -> LogNormal(θ[1], θ[2]), [0.0, 1.0]),
        (θ -> Weibull(θ[1], θ[2]), [1.5, 2.0]),
    )
    hooks = (
        cdf_ad_safe, ccdf_ad_safe, logcdf_ad_safe, logccdf_ad_safe,
        pdf_ad_safe, logpdf_ad_safe,
    )
    for (law, θ) in laws, hook in hooks
        f = v -> hook(law(v[1:(end - 1)]), v[end])
        @test !isnan(f([θ; Inf]))
        @test iszero(ForwardDiff.gradient(f, [θ; Inf]))
    end
end

# Densities recorded on one side of a support or window edge and replayed on
# the other.
@testitem "compiled ReverseDiff tapes replay densities at edges" tags = [
    :ad, :reversediff_compiled,
] begin
    using EpiAwareADTools, Distributions, ForwardDiff, ReverseDiff

    mixture(θ) = MixtureModel([Gamma(θ[1], θ[2]), Gamma(2.0, 1.0)])
    truncation(θ) = truncated_ad_safe(
        Gamma(θ[1], θ[2]); lower = 0.5, upper = 4.0
    )
    cases = (
        (θ -> Gamma(θ[1], θ[2]), [1.0, 2.0], (-1.0, 0.0, 0.7, Inf)),
        (θ -> Weibull(θ[1], θ[2]), [0.5, 2.0], (-1.0, 0.0, 0.7, Inf)),
        (θ -> Beta(θ[1], θ[2]), [1.0, 3.0], (-1.0, 0.0, 0.4, 1.0, 2.0)),
        (mixture, [0.5, 2.0], (-1.0, 0.0, 0.7, Inf)),
        (truncation, [1.5, 1.2], (0.1, 2.5, 9.0)),
    )
    for (law, p, points) in cases, hook in (logpdf_ad_safe, pdf_ad_safe),
            recorded in points

        f = θ -> hook(law(θ[1:(end - 1)]), θ[end])
        tape = ReverseDiff.compile(
            ReverseDiff.GradientTape(f, [p; recorded])
        )
        for x in points
            θ = [p; x]
            result = ReverseDiff.DiffResults.GradientResult(θ)
            ReverseDiff.gradient!(result, tape, θ)
            value = ReverseDiff.DiffResults.value(result)
            @test value ≈ f(θ) rtol = 1.0e-8
            isfinite(value) || continue
            got = ReverseDiff.DiffResults.gradient(result)
            @test got ≈ ForwardDiff.gradient(f, θ) rtol = 1.0e-6 atol = 1.0e-10
        end
    end
end

@testitem "compiled tapes replay matrices written from parameters" tags = [
    :ad, :reversediff_compiled,
] begin
    using EpiAwareADTools: matrix_exp, matrix_expm1, psd_sqrt
    using ForwardDiff, ReverseDiff

    functions = (
        θ -> sum(matrix_exp([-θ[1] θ[1]; 0.0 -θ[2]])),
        θ -> sum(matrix_expm1([-θ[1] θ[1]; 0.0 -θ[2]])),
        θ -> sum(psd_sqrt([θ[1] 0.1; 0.1 θ[2]]) * [1.0, 2.0]),
    )
    for f in functions
        tape = ReverseDiff.compile(ReverseDiff.GradientTape(f, [0.1, 0.2]))
        for θ in ([0.1, 0.2], [30.0, 2.0], [2.0, 30.0])
            got = ReverseDiff.gradient!([0.0, 0.0], tape, θ)
            @test got ≈ ForwardDiff.gradient(f, θ)
        end
    end
end

@testitem "compiled tapes replay logsumexp_stream or say so" tags = [
    :ad, :reversediff_compiled,
] begin
    using EpiAwareADTools: logsumexp_stream
    using ForwardDiff, ReverseDiff

    # The terms of a Poisson series, which sum to the rate.
    f(θ) = logsumexp_stream(
        k -> k * log(θ[1]) - sum(log, 1:k; init = 0.0)
    ).value
    tape = ReverseDiff.compile(ReverseDiff.GradientTape(f, [20.0]))
    for θ in ([20.0], [19.0], [2.0])
        got = ReverseDiff.gradient!([0.0], tape, θ)
        @test got ≈ ForwardDiff.gradient(f, θ)
    end
    # Too large a rate for the recorded number of terms.
    @test_throws "Record the tape again" ReverseDiff.gradient!(
        [0.0], tape, [200.0]
    )
end

# A mixture keeps its components in a `Vector` of an abstract type, which a
# node recorded by `nondifferentiable` rebuilds around the current values.
@testitem "compiled ReverseDiff tapes replay a mixture" tags = [
    :ad, :reversediff_compiled,
] begin
    using EpiAwareADTools, Distributions, ReverseDiff
    using EpiAwareADTools: nondifferentiable, primal_distribution

    seen = Float64[]
    function f(p)
        d = MixtureModel(
            [LogNormal(p[1], p[2]), LogNormal(p[1] + 0.1, 0.4)], [0.5, 0.5]
        )
        nondifferentiable(
            () -> (push!(seen, cdf(primal_distribution(d), 3.0)); nothing)
        )()
        return p[1]
    end
    at(p) = cdf(
        MixtureModel(
            [LogNormal(p[1], p[2]), LogNormal(p[1] + 0.1, 0.4)], [0.5, 0.5]
        ), 3.0
    )
    p, q = [0.5, 0.4], [1.0, 0.7]
    @test ReverseDiff.gradient(f, p) == [1.0, 0.0]
    @test last(seen) ≈ at(p)
    tape = ReverseDiff.compile(ReverseDiff.GradientTape(f, p))
    @test ReverseDiff.gradient!(zeros(2), tape, q) == [1.0, 0.0]
    @test last(seen) ≈ at(q)
end

# The number of squarings depends on the matrix, so a tape of the loop would
# keep that of its recording. A two-stage chain is recorded at each pair of
# rates and replayed at all of them.
@testitem "compiled tapes replay matrix_exp_scaled" tags = [
    :ad, :reversediff_compiled,
] begin
    using EpiAwareADTools, ForwardDiff, ReverseDiff
    using EpiAwareADTools: matrix_exp_scaled

    function logmass(θ)
        a, b = θ
        E, logscale = matrix_exp_scaled([-a a; zero(a) -b] .* 1.7)
        return log(sum([0.7, 0.3] .* (E * [0.2, 1.0]))) + logscale
    end
    # The parts on their own, which a caller may also use.
    parts(θ) = first(matrix_exp_scaled([-θ[1] θ[1]; 0.0 -θ[2]] .* 1.7))
    scale(θ) = last(matrix_exp_scaled([-θ[1] θ[1]; 0.0 -θ[2]] .* 1.7))
    total(θ) = sum(abs2, parts(θ))

    points = [[0.05, 0.06], [4.0, 5.0], [1.0, 0.9], [0.4, 20.0], [300.0, 2.0]]
    for f in (logmass, scale, total), recorded in points
        tape = ReverseDiff.compile(ReverseDiff.GradientTape(f, recorded))
        for θ in points
            @test ReverseDiff.gradient!(zeros(2), tape, θ) ≈
                ForwardDiff.gradient(f, θ) rtol = 1.0e-8 atol = 1.0e-12
            @test ReverseDiff.gradient(f, θ) ≈
                ForwardDiff.gradient(f, θ) rtol = 1.0e-8 atol = 1.0e-12
        end
    end
end
