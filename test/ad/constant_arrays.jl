# With runtime activity, Enzyme passes a constant array as its own shadow. A
# rule must neither write into it nor read it as a derivative.
@testitem "Enzyme rules leave a constant array alone" tags = [
    :ad, :enzyme_reverse, :enzyme_forward,
] begin
    using EpiAwareADTools, Distributions, Enzyme, ForwardDiff
    using EpiAwareADTools: forward_differentiated, matrix_exp, matrix_expm1,
        psd_sqrt
    using LinearAlgebra: dot

    densities(d, x) = [logpdf(d, t) for t in x]
    total(s, x) = sum(forward_differentiated(densities, Gamma(s, 1.0), x))
    exp_total(s, M) = s * sum(matrix_exp(M))
    expm1_total(s, M) = s * sum(matrix_expm1(M))
    dot_total(s, x) = s * dot(x, x)
    psd_total(s, M) = s * sum(psd_sqrt(M))
    M = [-0.5 0.3; 0.2 -0.4]
    forward = Enzyme.set_runtime_activity(Enzyme.Forward)
    reverse = Enzyme.set_runtime_activity(Enzyme.Reverse)

    for (f, a) in (
            (total, [1.0, 2.0, 3.0]), (dot_total, [1.0, 2.0]), (exp_total, M),
            (expm1_total, M), (psd_total, [2.0 0.3; 0.3 1.0]),
        )
        ds = ForwardDiff.derivative(s -> f(s, a), 2.0)
        da = ForwardDiff.gradient(y -> f(2.0, y), a)

        x = copy(a)
        out = Enzyme.autodiff(
            reverse, Enzyme.Const(f), Enzyme.Active, Enzyme.Active(2.0),
            Enzyme.Duplicated(x, x)
        )
        @test out[1][1] ≈ ds
        @test x == a

        out = Enzyme.autodiff(
            forward, Enzyme.Const(f), Enzyme.Duplicated,
            Enzyme.Duplicated(2.0, 1.0), Enzyme.Duplicated(x, x)
        )
        @test out[1] ≈ ds
        @test x == a

        out = Enzyme.autodiff(
            forward, Enzyme.Const(f), Enzyme.BatchDuplicated,
            Enzyme.BatchDuplicated(2.0, (1.0, 2.0)),
            Enzyme.BatchDuplicated(x, (x, x))
        )
        @test collect(values(out[1])) ≈ [ds, 2ds]
        @test x == a

        # Without runtime activity an array passed as its own shadow is a
        # shadow like any other.
        out = Enzyme.autodiff(
            Enzyme.Forward, Enzyme.Const(f), Enzyme.Duplicated,
            Enzyme.Duplicated(2.0, 1.0), Enzyme.Duplicated(x, x)
        )
        @test out[1] ≈ ds + sum(da .* a)
        out = Enzyme.autodiff(
            Enzyme.Forward, Enzyme.Const(f), Enzyme.BatchDuplicated,
            Enzyme.BatchDuplicated(2.0, (1.0, 2.0)),
            Enzyme.BatchDuplicated(x, (x, x))
        )
        @test collect(values(out[1])) ≈ [ds, 2ds] .+ sum(da .* a)
        @test x == a
        # `dot` has no reverse rule here, and Enzyme's reads the array as it
        # adds to it.
        f === dot_total && continue
        Enzyme.autodiff(
            Enzyme.Reverse, Enzyme.Const(f), Enzyme.Active,
            Enzyme.Active(2.0), Enzyme.Duplicated(x, x)
        )
        @test x ≈ a .+ da
    end
end

# Two models leave Enzyme to find out at run time that what reaches the rule is
# the data, so the rule gets the data as its own shadow.
@testitem "a model's data are unchanged by a gradient" tags = [
    :ad, :enzyme_reverse,
] begin
    using EpiAwareADTools, Distributions, Enzyme, ForwardDiff
    using ADTypes: AutoEnzyme
    import DifferentiationInterface
    using DynamicPPL: DynamicPPL, @model, @addlogprob!
    using LogDensityProblems: logdensity_and_gradient
    using EpiAwareADTools: forward_differentiated

    densities(d, x) = [logpdf(d, t) for t in x]
    total(s, x) = sum(forward_differentiated(densities, Gamma(s, 1.0), x))
    struct Both
        data::Matrix{Float64}
        parameter::Vector{Float64}
    end
    @noinline hold(y, s) = Both(y, [s])
    @model function branched(y)
        s ~ LogNormal(0.0, 1.0)
        d = s < 0 ? s .* y : y
        @addlogprob! total(s, d)
    end
    @model function structured(y)
        s ~ LogNormal(0.0, 1.0)
        held = hold(y, s)
        @addlogprob! total(held.parameter[1], held.data)
    end

    y0 = [1.0 3.0; 2.0 4.0]
    expected = ForwardDiff.derivative(
        s -> logpdf(LogNormal(0.0, 1.0), s) + total(s, y0), 2.0
    )
    mode = Enzyme.set_runtime_activity(Enzyme.Reverse)
    adtype = AutoEnzyme(; mode, function_annotation = Enzyme.Const)
    for model in (branched, structured)
        y = copy(y0)
        density = DynamicPPL.LogDensityFunction(
            model(y), DynamicPPL.getlogjoint_internal; adtype
        )
        # The density takes `s` itself.
        _, gradient = logdensity_and_gradient(density, [2.0])
        @test gradient[1] ≈ expected
        @test y == y0
    end
end
