# A compiled tape records one point and is replayed at others. Each rule is
# recorded at one point and replayed at several, on both sides of the switches
# inside it, and compared with ForwardDiff at each.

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
