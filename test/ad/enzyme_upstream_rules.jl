# Plain `Distributions` calls that Enzyme gets wrong without a rule for the
# function underneath, each compared with central differences.

@testitem "Enzyme through stock xlog1py and truncated laws" tags = [
    :ad, :enzyme_reverse, :enzyme_forward,
] begin
    using EpiAwareADTools, Distributions
    using ADTypes, Enzyme
    using LogExpFunctions: xlog1py
    import DifferentiationInterface as DI

    function differences(f, θ)
        h = 1.0e-6
        return map(eachindex(θ)) do i
            step = h .* (eachindex(θ) .== i)
            (f(θ .+ step) - f(θ .- step)) / 2h
        end
    end

    masses(d) = sum((cdf(d, t) - cdf(d, t - 1)) * exp(-t / 10) for t in 1:10)
    cases = (
        (θ -> xlog1py(θ[1], θ[2]), [0.0, 0.5]),
        (θ -> xlog1py(θ[1], θ[2]), [1.0e-12, 0.5]),
        (θ -> logpdf(Beta(θ[1], θ[2]), 0.3), [1.0, 1.0]),
        (θ -> pdf(Beta(θ[1], θ[2]), 0.5), [2.0, 1.0]),
        (θ -> logpdf(Kumaraswamy(θ[1], θ[2]), 0.5), [2.0, 1.0]),
        (θ -> masses(truncated(Gamma(θ[1], θ[2]); upper = 10.0)), [2.5, 2.0]),
        (θ -> masses(truncated(Beta(θ[1], θ[2]); upper = 7.0)), [2.0, 3.0]),
        (
            θ -> logpdf(truncated(Gamma(θ[1], θ[2]); lower = 4.0), 5.0),
            [2.0, 1.5],
        ),
    )
    modes = (Enzyme.Reverse, Enzyme.Forward)
    for (f, θ) in cases, mode in modes
        backend = AutoEnzyme(; mode, function_annotation = Enzyme.Const)
        @test DI.gradient(f, backend, θ) ≈ differences(f, θ) rtol = 1.0e-5
    end
end

# Base builds a float range from fractions where it reads the start and step as
# simple ones, such as 0.05 or 1.2, so the points here are of that kind.
@testitem "Enzyme through a float scaled integer range" tags = [
    :ad, :enzyme_reverse, :enzyme_forward,
] begin
    using EpiAwareADTools, Distributions, ForwardDiff
    using ADTypes, Enzyme
    import DifferentiationInterface as DI

    const weights = collect(range(0.3, 1.7; length = 40))
    total(r) = sum(r .* weights[1:length(r)])
    cases = (
        (θ -> total(θ[1] .* (1:40)), [0.05]),
        (θ -> total(θ[1] .* (0:39)), [0.05]),
        (θ -> total(θ[1] * (1:40)), [0.05]),
        (θ -> total((1:40) .* θ[1]), [0.05]),
        (θ -> total((1:40) ./ θ[1]), [3.0]),
        (θ -> total(θ[1] .* (1:40)), [1.2]),
        (θ -> total(θ[1] .* (1:40)), [1 / 3]),
        (θ -> total((1:40) ./ θ[1]), [1.2]),
        (θ -> total((1:40) ./ θ[1]), [2.7182818284]),
        (θ -> total(exp.(θ[1] .* (1:40) .+ θ[2])), [0.05, 0.2]),
        (θ -> total(θ[1] .* (-5:5)), [0.1]),
        (θ -> total(collect(θ[1] .* (1:40))), [0.05]),
        (θ -> total(θ[1] .* (40:-1:1)), [0.05]),
        (θ -> total(range(θ[1]; step = θ[2], length = 40)), [-1.0, 0.1]),
        (θ -> total(θ[1] .* (1:40)), [0.0512345678912]),
        # `start:stop` ranges, ones that cross zero included.
        (θ -> total(range(θ[1], 2.0; length = 40)), [0.5]),
        (θ -> total(range(θ[1], θ[2]; length = 40)), [-1.0, 2.0]),
        (θ -> total(range(θ[1], θ[2]; length = 40)), [3.0, -2.0]),
        # Forms that are right without a rule.
        (θ -> total(θ[1] .* (1.0:40.0)), [0.05]),
        (θ -> total(θ[1] .* (0:0.5:20)[1:40]), [0.05]),
        (θ -> total((1:40) .- θ[1]), [3.0]),
        (θ -> total(θ[1]:0.5:(θ[1] + 19.5)), [-5.0]),
        # An R trend, delays at scaled days, and a renewal with such an R.
        (θ -> total(1.2 .+ θ[1] .* (1:40)), [0.01]),
        (θ -> sum(logpdf.(Gamma(2.0, 1.5), θ[1] .* (1:10))), [0.5]),
        (
            θ -> begin
                R = exp.(θ[1] .* (1:10))
                infections = foldl(1:10; init = (1.0, 1.0)) do (last, sum), t
                    new = R[t] * (0.6 * last + 0.4 * sum / t)
                    return (new, sum + new)
                end
                return first(infections)
            end, [0.05],
        ),
    )
    modes = (Enzyme.Reverse, Enzyme.Forward)
    for (f, θ) in cases, mode in modes
        backend = AutoEnzyme(; mode, function_annotation = Enzyme.Const)
        @test DI.gradient(f, backend, θ) ≈ ForwardDiff.gradient(f, θ)
    end

    # Several outputs at once take the batched rules.
    scaled(θ) = vcat(θ[1] .* (1:5), range(θ[2], 2.0; length = 5))
    for mode in modes
        backend = AutoEnzyme(; mode, function_annotation = Enzyme.Const)
        @test DI.jacobian(scaled, backend, [0.05, 0.5]) ≈
            ForwardDiff.jacobian(scaled, [0.05, 0.5])
    end
end
