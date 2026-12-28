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
