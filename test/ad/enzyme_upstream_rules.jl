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
