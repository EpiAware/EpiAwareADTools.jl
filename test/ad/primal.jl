# Unit coverage for the tape-strip pair. `primal` must (a) reduce each backend's
# AD wrapper to its underlying value and (b) carry no gradient, so a quantity
# routed through it is a non-differentiated constant on every backend. These
# pin the per-backend strip methods and non-differentiability marks the
# extensions install.

@testitem "primal strips a ForwardDiff Dual" tags = [:ad, :forwarddiff] begin
    using ForwardDiff: ForwardDiff, Dual
    using EpiAwareADTools: primal

    d = Dual{:tag}(3.0, 1.0)
    @test primal(d) === 3.0
    # Nested Dual reduces all the way to the scalar value.
    d2 = Dual{:outer}(Dual{:inner}(2.5, 1.0), Dual{:inner}(0.0, 0.0))
    @test primal(d2) === 2.5
end

@testitem "primal strips a ReverseDiff TrackedReal" tags = [
    :ad, :reversediff,
] begin
    using ReverseDiff: ReverseDiff, TrackedReal
    using EpiAwareADTools: primal

    tape = ReverseDiff.InstructionTape()
    t = TrackedReal(4.2, 0.0, tape)
    @test primal(t) === 4.2
end

@testitem "primal_distribution strips Dual params" tags = [
    :ad, :forwarddiff,
] begin
    using ForwardDiff: Dual
    using Distributions: Gamma, params
    using EpiAwareADTools: primal_distribution

    d = Gamma(Dual{:t}(2.0, 1.0), Dual{:t}(1.5, 0.0))
    p = primal_distribution(d)
    @test p isa Gamma{Float64}
    @test params(p) === (2.0, 1.5)
end

@testitem "primal_distribution strips Dual params from a Truncated" tags = [
    :ad, :forwarddiff,
] begin
    using ForwardDiff: Dual
    using Distributions: Normal, Exponential, Truncated, truncated, params
    using EpiAwareADTools: primal_distribution

    d = truncated(Exponential(Dual{:t}(1.5, 1.0)), 0.5, 10.0)
    p = primal_distribution(d)
    @test p isa Truncated{Exponential{Float64}}
    @test params(p) === (1.5, 0.5, 10.0)

    # One-sided: the `nothing` bound survives the strip.
    o = truncated(Normal(Dual{:t}(2.0, 1.0), Dual{:t}(1.5, 0.0)); lower = 0.5)
    @test primal_distribution(o) isa Truncated{Normal{Float64}}
    @test primal_distribution(o).upper === nothing
end

@testitem "primal carries no gradient (ForwardDiff)" tags = [
    :ad, :forwarddiff,
] begin
    using ADTypes: AutoForwardDiff
    using DifferentiationInterface: gradient
    using EpiAwareADTools: primal

    g(v) = 2 * v[1] + 3 * primal(v[1])
    @test gradient(g, AutoForwardDiff(), [1.5]) ≈ [2.0]
end

@testitem "primal carries no gradient (ReverseDiff)" tags = [
    :ad, :reversediff,
] begin
    using ADTypes: AutoReverseDiff
    using DifferentiationInterface: gradient
    # As for Mooncake below, the item loads its backend itself.
    using ReverseDiff: ReverseDiff
    using EpiAwareADTools: primal

    g(v) = 2 * v[1] + 3 * primal(v[1])
    @test gradient(g, AutoReverseDiff(compile = false), [1.5]) ≈ [2.0]
end

@testitem "primal carries no gradient (Mooncake)" tags = [
    :ad, :mooncake, :mooncake_reverse,
] begin
    using ADTypes: AutoMooncake
    using DifferentiationInterface: gradient
    # DI dispatches AutoMooncake through its Mooncake extension, so the item
    # must load Mooncake itself rather than rely on another item having done so.
    using Mooncake: Mooncake
    using EpiAwareADTools: primal

    g(v) = 2 * v[1] + 3 * primal(v[1])
    @test gradient(g, AutoMooncake(config = nothing), [1.5]) ≈ [2.0]
end

@testitem "primal carries no gradient (Enzyme)" tags = [
    :ad, :enzyme, :enzyme_reverse,
] begin
    using ADTypes: AutoEnzyme
    using DifferentiationInterface: gradient
    using Enzyme: Enzyme
    using EpiAwareADTools: primal

    g(v) = 2 * v[1] + 3 * primal(v[1])
    @test gradient(
        g, AutoEnzyme(mode = Enzyme.set_runtime_activity(Enzyme.Reverse)),
        [1.5]
    ) ≈ [2.0]
end

@testitem "a guard on primal is right after a call under Enzyme" tags = [
    :ad, :enzyme, :enzyme_reverse, :enzyme_forward,
] begin
    using EpiAwareADTools: primal
    using Enzyme: Enzyme

    # Without `primal`, Enzyme takes the wrong branch in these, with no error,
    # as the guard tests an infinite value from a call it did not inline.
    @noinline top(r) = r[1] > 0 ? Inf : r[1]
    function vector(r)
        x = top(r)
        return isfinite(primal(x)) ? x + r[1] : 2 * r[1] + r[2]
    end
    @noinline upper(r) = r > 0 ? Inf : r
    function number(r)
        x = upper(r)
        return isfinite(primal(x)) ? x + r : 2r
    end

    for mode in (Enzyme.Reverse, Enzyme.Forward)
        with_value = Enzyme.WithPrimal(mode)
        g, value = Enzyme.gradient(with_value, Enzyme.Const(vector), [1.5, 0.5])
        @test value == 3.5
        @test collect(g[1]) == [2.0, 1.0]
    end
    reverse = Enzyme.autodiff(
        Enzyme.ReverseWithPrimal, Enzyme.Const(number), Enzyme.Active,
        Enzyme.Active(1.5)
    )
    @test reverse == (((2.0,), 3.0))
    forward = Enzyme.autodiff(
        Enzyme.ForwardWithPrimal, Enzyme.Const(number),
        Enzyme.Duplicated(1.5, 1.0)
    )
    @test forward == (2.0, 3.0)
end
