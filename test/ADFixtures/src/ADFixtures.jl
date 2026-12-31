@doc raw"""
    ADFixtures

Shared AD gradient scenarios and backend metadata for EpiAwareADTools. Used by
`test/ad/runtests.jl`. The scenarios differentiate the AD-safe hooks
(`cdf_ad_safe`, `logcdf_ad_safe`, `ccdf_ad_safe`, `logccdf_ad_safe`,
`pdf_ad_safe`) and the internal `_gamma_cdf`/`_beta_cdf`/`_t_cdf` directly with
respect to a Gamma's shape/scale, a Beta's two shape parameters, or a
Student-t's degrees of freedom and location/scale (and, for the internal
functions, the evaluation point), across the ForwardDiff / ReverseDiff /
Enzyme / Mooncake backend matrix. The hook methods the
`SurvivalDistributions` extension adds are covered the same way, differentiated
through a `GeneralizedGamma`'s three parameters. A stock `logpdf(Gamma)`
scenario pinned at `shape == 1` covers the `xlogy`/`xlog1py` Mooncake rules.

The reference gradient is computed with `ForwardDiff`, which propagates its Dual
numbers through the package's own gamma-CDF machinery and matches the reverse
backends (ReverseDiff, Mooncake reverse, Enzyme reverse) to ~1e-6.
""" module ADFixtures

# `__precompile__(false)` keeps this module out of the precompile cache, so
# each process loads it from source: about 2 s on Julia 1.13 and 6 s on 1.12.
# It is there so that the Mooncake and Enzyme load chain cannot break the
# package build on CI.
__precompile__(false)

using EpiAwareADTools
using EpiAwareADTools: primal_distribution, nondifferentiable, fixed_draw,
    forward_differentiated
using EpiAwareADTools: matrix_exp, matrix_exp_scaled, psd_sqrt
using EpiAwareADTools: _gamma_cdf, _beta_cdf, _t_cdf
using Distributions: Distributions, Gamma, Beta, LogNormal, Weibull,
    Exponential, Normal, TDist, Skellam, Binomial, Poisson,
    NegativeBinomial, Erlang, InverseGamma, Chi,
    Chisq, BetaPrime, FDist, AffineDistribution, MixtureModel, truncated,
    censored, Uniform, logcdf, logpdf, pdf, cdf, quantile, LogLogistic,
    Logistic,
    OrderStatistic
# Loads `EpiAwareADToolsSurvivalDistributionsExt`, whose GeneralizedGamma hook
# methods the survival scenarios below differentiate.
import SurvivalDistributions as SD
using ADTypes: ADTypes, AutoForwardDiff, AutoReverseDiff, AutoMooncake,
    AutoMooncakeForward, AutoEnzyme
using DifferentiationInterface: DifferentiationInterface, Constant
import DifferentiationInterfaceTest as DIT
import ForwardDiff, ReverseDiff, Mooncake, Enzyme

export scenarios, backends, broken_scenario_names,
    backend_broken_scenarios, backend_skip_scenarios,
    uninferred_scenarios, infers_concretely

# Five-point central finite-difference gradient. It uses no AD backend, so a
# scenario pinned to it checks every backend against an independent reference
# rather than against ForwardDiff. `contexts` is the `Constant`-wrapped data the
# scenario passes to `f`.
function _fd_gradient(f, θ, contexts)
    data = map(c -> c.data, contexts)
    return map(eachindex(θ)) do i
        h = 1.0e-3 * max(abs(θ[i]), 1.0)
        at(δ) = begin
            θδ = collect(float.(θ))
            θδ[i] += δ
            f(θδ, data...)
        end
        (-at(2h) + 8at(h) - 8at(-h) + at(-2h)) / (12h)
    end
end

# `contexts` is a tuple of `Constant`-wrapped data passed positionally to DI's
# `gradient` and to the differentiated function.
function _reference(f, θ, contexts)
    return DifferentiationInterface.gradient(
        f, AutoForwardDiff(), θ, contexts...
    )
end

@doc raw"""
    backends()

AD backends tested, as `(; name, backend)` named tuples. The `name` is what
`test/ad/scenarios.jl` selects by tag.
"""
function backends()
    return [
        (name = "ForwardDiff", backend = AutoForwardDiff()),
        (
            name = "ReverseDiff (tape)",
            backend = AutoReverseDiff(compile = false),
        ),
        (
            name = "ReverseDiff (compiled)",
            backend = AutoReverseDiff(compile = true),
        ),
        (
            name = "Mooncake reverse",
            backend = AutoMooncake(config = nothing),
        ),
        (name = "Mooncake forward", backend = AutoMooncakeForward()),
        # Strict Enzyme modes: runtime activity would hide activity bugs, so it
        # is off. The `_rt_const` rules in the Enzyme extension are exercised
        # under runtime activity by their own test items in
        # `test/ad/skellam_ad.jl`.
        (
            name = "Enzyme reverse",
            backend = AutoEnzyme(
                mode = Enzyme.Reverse
            ),
        ),
        (
            name = "Enzyme forward",
            backend = AutoEnzyme(
                mode = Enzyme.Forward
            ),
        ),
    ]
end

"Scenario names broken on every backend."
broken_scenario_names() = String[]

"Per-backend broken scenario names (`Dict{String, Set{String}}`)."
backend_broken_scenarios() = Dict{String, Set{String}}()

# The point of an off-window scenario, which is `at` where `θ` is `0.5`. It
# moves with `θ`, so that a replayed tape can also be compared inside the
# window, where the value is finite.
_off_point(at, θ, toward) = at + toward * 8 * (θ - 0.5)

# Scenarios whose value is `-Inf`, where finite differences give `NaN`. Their
# reference differences `exp` of the log hook, which is flat at zero there.
function _off_window_references()
    normal(θ) = truncated_ad_safe(Normal(3.0, exp(θ[1])), 0.0, 6.0)
    upper(θ) = truncated_ad_safe(Gamma(θ[1], θ[2]); upper = 9.5)
    name(rest) = "truncated_ad_safe " * rest
    inside = " below the support, inside the window"
    return (
        name("logcdf below the window") => (θ, x) ->
            exp(logcdf_ad_safe(normal(θ), _off_point(x, θ[2], 1))) + 2 * θ[2],
        name("logccdf above the window") => (θ, x) ->
            exp(logccdf_ad_safe(normal(θ), _off_point(x, θ[2], -1))) +
            2 * θ[2],
        name("logcdf" * inside) => (θ, x) ->
            exp(logcdf_ad_safe(upper(θ), _off_point(x, θ[3], 1))) + 2 * θ[3],
        name("logpdf" * inside) => (θ, x) ->
            exp(logpdf_ad_safe(upper(θ), _off_point(x, θ[3], 1))) + 2 * θ[3],
    )
end

@doc raw"""
    reference_function_overrides()

For a scenario that deliberately holds part of its computation out of
differentiation, or whose value is `-Inf`, a function with the scenario's
signature that the finite-difference reference differentiates instead. A held
value is computed once at the scenario's input, so finite differences see the
same function the strip hooks present to AD.
"""
function reference_function_overrides()
    θ_a = [2.0, 1.5]
    held_square = θ_a[1]^2
    held_sum = sum(θ_a)
    held_draw = θ_a[1]
    θ_b = [1.5, 2.0]
    held_exponential = quantile(truncated(Exponential(θ_b[1]), 0.5, 10.0), 0.9)
    held_normal = quantile(
        truncated(Normal(θ_b[1], θ_b[2]); lower = 0.5), 0.9
    )
    return Dict{String, Function}(
        "nondifferentiable wrapped term" => (θ, _o) -> held_square + θ[2]^2,
        "nondifferentiable array argument" => (θ, _o) -> held_sum + θ[2]^2,
        "nondifferentiable captured value" => (θ, _o) -> held_square + θ[2]^2,
        "primal_distribution truncated window" =>
            (θ, _o) -> held_exponential + θ[2]^2,
        "primal_distribution left-truncated window" =>
            (θ, _o) -> held_normal + θ[3]^2,
        "fixed_draw pinned realisation" => (θ, _o) -> held_draw + θ[2]^2,
        _off_window_references()...,
    )
end

@doc raw"""
    replay_points()

Where a compiled ReverseDiff tape is replayed, for the scenarios whose default
points would ask for something the tape is documented not to follow.
"""
function replay_points()
    points = Dict{String, Vector{Vector{Float64}}}()
    # A change of a scale's sign is an error on a compiled tape.
    for hook in ("cdf", "logcdf", "ccdf", "logccdf")
        points["$(hook)_ad_safe location-scale TDist"] =
            [[0.5, 2.0, 4.0], [-0.4, 0.8, 7.0]]
    end
    # The same for a scaled law. A law of its own also picks its tail outside
    # the hooks, where the tape keeps it.
    for law in (
            "cdf hook", "law of its own, cdf hook",
            "law of its own, truncated", "mixture, cdf hook",
            "Logistic from zero",
        )
        points["truncated_ad_safe of a scaled law, $law"] =
            [[2.5, 1.1], [1.4, 0.5]]
    end
    # A value held out of differentiation stays as recorded, so only the
    # numbers it does not read move.
    points["primal_distribution truncated window"] = [[1.5, 2.4], [1.5, 0.7]]
    points["primal_distribution left-truncated window"] =
        [[1.5, 2.0, 2.4], [1.5, 2.0, 0.7]]
    points["fixed_draw pinned realisation"] = [[2.0, 1.9], [2.0, 0.3]]
    # A truncated law keeps the log mass of the recording.
    for bound in ("lower truncation", "upper truncation")
        points["forward_differentiated on a constant $bound"] =
            [[1.0, 1.5], [1.0, -0.7]]
    end
    # Chosen by holding values constant by hand and seeing which points catch
    # it. A tape keeps the number of terms, so points as far off as `1.5`
    # error. These catch held weights, and a held term up to the twelfth.
    # Later terms are too small for any point the tape allows.
    points["logsumexp_stream geometric"] = [[1.03], [1.06]]
    # The scenario clamps `-Inf` itself, so each time stays on its side of the
    # start of the support.
    points["logcdf_ad_safe AffineDistribution Gamma below support"] =
        [[0.6, 1.9, 2.9, 1.6], [0.4, 1.1, 2.0, 0.9]]
    # The same for the upper end of the support, which is the location here.
    points["logccdf_ad_safe AffineDistribution Binomial - above support"] =
        [[0.8, -1.1, 0.5], [0.1, -2.0, 0.2]]
    # Inside the window, where the off-window scenarios have a finite value.
    for name in ("logcdf below", "logccdf above")
        points["truncated_ad_safe $name the window"] =
            [[0.4, 1.0], [-0.3, 0.9]]
    end
    for hook in ("logcdf", "logpdf")
        name = "truncated_ad_safe $hook below the support, inside the window"
        points[name] = [[1.5, 1.2, 1.0], [2.0, 0.8, 1.2]]
    end
    return points
end

"""
    zero_gradient_scenarios()

The scenarios whose gradient is meant to be zero, with the reason.
"""
function zero_gradient_scenarios()
    reason = "the only whole number on a Beta support is its end"
    return Dict{String, String}(
        "$(hook)_ad_safe Beta at whole numbers" => reason
            for hook in ("cdf", "ccdf", "logcdf", "pdf")
    )
end

"Per-backend scenario names too unstable to run at all."
backend_skip_scenarios() = Dict{String, Set{String}}()

@doc raw"""
    uninferred_scenarios()

The names of the scenarios whose objective does not infer a concrete return
type, from the types of the input and the contexts.

Enzyme forward can return a wrong gradient without an error for an objective
that infers `Any`, so a scenario in this list has no trustworthy Enzyme forward
result. The list is empty, and a new objective that joins it is a bug to fix.
"""
function uninferred_scenarios()
    bad = filter(s -> !infers_concretely(s.f, s.x, s.contexts), scenarios())
    return [s.name for s in bad]
end

@doc raw"""
    infers_concretely(f, x, contexts)

Whether `f(x, unwrapped contexts...)` infers one concrete return type.
"""
function infers_concretely(f, x, contexts)
    unwrap = DifferentiationInterface.unwrap
    args = Tuple{typeof(x), map(c -> typeof(unwrap(c)), contexts)...}
    types = Base.return_types(f, args)
    return length(types) == 1 && isconcretetype(only(types))
end

# A Gamma and a Beta mixture whose component vector has the concrete element
# type `Union{Gamma, Beta}`. A literal `[Gamma(...), Beta(...)]` joins the two
# to an abstract type, so the objective would not infer. The vector is collected
# from a tuple: Enzyme forward on Julia 1.13 adds the primal value to every
# gradient entry when the same vector is built by a literal, `push!` or indexed
# stores.
function _gamma_beta_mixture(θ)
    g = Gamma(θ[1], θ[2])
    b = Beta(θ[3], 2.0)
    components = collect(Union{typeof(g), typeof(b)}, (g, b))
    return MixtureModel(components, [θ[4], 1 - θ[4]])
end

# A mixture of two families with `n` components, held in a `Union` vector. The
# caller takes `n` from the data, so the compiler cannot see it.
function _two_family_mixture(θ, n)
    # Computed values, so that ReverseDiff gives every component one type.
    a, σ = θ[1] + 0, θ[2] + 0
    U = Union{typeof(Gamma(a, σ)), typeof(LogNormal(a, σ))}
    components = Vector{U}(undef, n)
    for i in 1:n
        components[i] = isodd(i) ? Gamma(a + 0.1i, σ) : LogNormal(a - 0.05i, σ)
    end
    return MixtureModel(components, fill(1 / n, n))
end

# A function that leaves each value as it is makes the rebuild copy each
# component, which a scaled rebuild would not.
struct _RebuiltMixture{G}
    g::G
end
function (f::_RebuiltMixture)(θ, o)
    d = EpiAwareADTools.map_params(f.g, _two_family_mixture(θ, length(o)))
    return sum(x -> logpdf(d, x), o)
end

_times_one(x) = 1.0x

# Each law with `*_ad_safe` methods of its own, one parameter fitted, and the
# whole numbers it is evaluated at.
function _whole_number_laws()
    days = [1, 2, 3, 5]
    return (
        ("Gamma", t -> Gamma(2.0, t), days),
        ("Erlang", t -> Erlang(2, t), days),
        ("Exponential", t -> Exponential(t), days),
        ("InverseGamma", t -> InverseGamma(2.0, t), days),
        ("Chi", t -> Chi(t), days),
        ("Chisq", t -> Chisq(t), days),
        # One is the only whole number a `Beta` support reaches, so it is also
        # scaled to hold several.
        ("Beta", t -> Beta(t, 2.0), [1]),
        ("scaled Beta", t -> Beta(t, 2.0) * 8, days),
        ("BetaPrime", t -> BetaPrime(2.0, t), days),
        ("FDist", t -> FDist(t, 6.0), days),
        ("LogNormal", t -> LogNormal(1.0, t), days),
        ("Weibull", t -> Weibull(2.0, t), days),
        ("Normal", t -> Normal(1.0, t), days),
        ("LogLogistic", t -> LogLogistic(t, 2.0), days),
        ("TDist", t -> TDist(t), days),
        ("GeneralizedGamma", t -> SD.GeneralizedGamma(t, 2.0, 1.5), days),
        ("Skellam", t -> Skellam(t, 2.0), days),
        ("Poisson", t -> Poisson(t), days),
        ("Binomial", t -> Binomial(10, t / 10), days),
        ("NegativeBinomial", t -> NegativeBinomial(t, 0.5), days),
        ("truncated Weibull", t -> truncated(Weibull(2.0, t); upper = 9), days),
        ("affine Weibull", t -> Weibull(2.0, t) * 2 + 1, [3, 5, 7]),
        ("affine Poisson", t -> Poisson(t) * 2 + 1, [3, 5, 7]),
        (
            "mixture", t -> MixtureModel([Weibull(2.0, t), Weibull(3.0, t)]),
            days,
        ),
    )
end

# The law and the function are type parameters, so that the loss infers.
struct _AtTimes{L, H}
    law::L
    hook::H
end
(f::_AtTimes)(θ, o) = sum(x -> f.hook(f.law(θ[1]), x), o)

function _whole_number_scenarios(with_reference::Bool)
    hooks = (
        cdf_ad_safe, ccdf_ad_safe, logcdf_ad_safe, logccdf_ad_safe,
        logpdf_ad_safe, pdf_ad_safe,
    )
    θ = [6.0]
    out = DIT.Scenario{:gradient, :out}[]
    for (law_name, law, times) in _whole_number_laws(), hook in hooks
        # The log values are `-Inf` at the end of the support.
        law_name == "Beta" && hook in (logccdf_ad_safe, logpdf_ad_safe) &&
            continue
        f = _AtTimes(law, hook)
        contexts = (Constant(times),)
        name = "$(nameof(hook)) $law_name at whole numbers"
        prep_args = (; x = θ, contexts = contexts)
        push!(
            out,
            with_reference ?
                DIT.Scenario{:gradient, :out}(
                    f, θ, contexts...; res1 = _reference(f, θ, contexts),
                    prep_args = prep_args, name = name
                ) :
                DIT.Scenario{:gradient, :out}(
                    f, θ, contexts...; prep_args = prep_args, name = name
                )
        )
    end
    return out
end

# The law is a type parameter, so that Julia 1.12 infers through it.
function _hooks_at_zero(::Type{L}) where {L}
    return (θ, o) -> sum(o) do x
        d = L(θ[1], θ[2])
        cdf_ad_safe(d, x) + ccdf_ad_safe(d, x) * 2 +
            exp(logcdf_ad_safe(d, x)) * 3 + exp(logccdf_ad_safe(d, x)) * 5
    end
end

# A log value clamped to `-1e6`, so a `-Inf` output below a support edge becomes
# a constant and the scenario stays finite-difference checkable. A `NaN`
# gradient from the guarded point would still reach the sum.
_clamp_log(v) = clamp(v, -1.0e6, 0.0)

# Scalar losses of a 3×3 matrix held as a vector, for the matrix exponential
# scenarios. Top-level functions keep the closures the AD backends see simple.
_matrix_exp_loss(θ) = sum(abs2, matrix_exp(reshape(θ, 3, 3)))
function _matrix_exp_scaled_loss(θ)
    E, logscale = matrix_exp_scaled(reshape(θ, 3, 3))
    return sum(abs2, E) + logscale
end
function _matrix_expm1_loss(θ)
    return sum(abs2, EpiAwareADTools.matrix_expm1(reshape(θ, 3, 3)))
end

# A law of another package's kind: `map_params` rebuilds it, and it is not one
# of Distributions'.
struct _OwnLaw{D <: Distributions.UnivariateDistribution} <:
    Distributions.ContinuousUnivariateDistribution
    d::D
end
Base.minimum(w::_OwnLaw) = minimum(w.d)
Base.maximum(w::_OwnLaw) = maximum(w.d)
Distributions.insupport(w::_OwnLaw, x::Real) = Distributions.insupport(w.d, x)
Distributions.logpdf(w::_OwnLaw, x::Real) = logpdf(w.d, x)
Distributions.cdf(w::_OwnLaw, x::Real) = cdf(w.d, x)
Distributions.logcdf(w::_OwnLaw, x::Real) = logcdf(w.d, x)
function EpiAwareADTools.map_params(g::G, w::_OwnLaw) where {G}
    return _OwnLaw(EpiAwareADTools.map_params(g, w.d))
end

@doc raw"""
    scenarios(; with_reference::Bool = false, category::Symbol = :marginal)

The AD gradient scenarios. Each is a `DIT.Scenario{:gradient, :out}` whose
`res1` carries a ForwardDiff reference when `with_reference = true`. All
`category = :whole_number` gives every law with a method of its own, with each
`*_ad_safe` function at `Int` times.
"""
function scenarios(; with_reference::Bool = false, category::Symbol = :marginal)
    category === :whole_number && return _whole_number_scenarios(with_reference)
    obs = [0.5, 1.2, 2.5, 3.8, 5.1]

    out = DIT.Scenario{:gradient, :out}[]

    # `reference` pins the expected gradient instead of computing it with
    # ForwardDiff. Use it where the property under test is the VALUE of the
    # gradient rather than agreement between backends: a self-computed
    # reference moves with any regression ForwardDiff itself is subject to,
    # so the check would stay green while the answer went wrong.
    function _push!(name, f, θ₀, contexts; reference = nothing)
        res1 = if !with_reference
            nothing
        elseif reference === nothing
            _reference(f, θ₀, contexts)
        else
            reference
        end
        prep_args = (; x = θ₀, contexts = contexts)
        return push!(
            out,
            res1 === nothing ?
                DIT.Scenario{:gradient, :out}(
                    f, θ₀, contexts...; prep_args = prep_args, name = name
                ) :
                DIT.Scenario{:gradient, :out}(
                    f, θ₀, contexts...;
                    res1 = res1, prep_args = prep_args, name = name
                )
        )
    end

    # Like `_push!`, but pins the reference to the finite-difference gradient.
    function _push_fd!(name, f, θ₀, contexts)
        ref = with_reference ? _fd_gradient(f, θ₀, contexts) : nothing
        return _push!(name, f, θ₀, contexts; reference = ref)
    end

    # A point equal to a constant of the law, such as a bound, which the
    # reverse rules of `forward_differentiated` must not differentiate.
    for (name, law, x) in (
            ("lower bound", θ -> Uniform(0.5, θ[1] + 1.0), 0.5),
            ("upper bound", θ -> Uniform(θ[1] - 0.5, 2.0), 2.0),
            (
                "computed upper bound",
                θ -> Uniform(θ[1] - 0.5, 0.5 + 1.0), 1.5,
            ),
            (
                "lower truncation",
                θ -> truncated(LogNormal(θ[1], 1.0), 0.5, 6.0), 0.5,
            ),
            (
                "upper truncation",
                θ -> truncated(LogNormal(θ[1], 1.0), 0.5, 6.0), 6.0,
            ),
        )
        _push_fd!(
            "forward_differentiated on a constant $name",
            (θ, o) -> sum(y -> forward_differentiated(pdf, law(θ), y), o) +
                θ[2]^2,
            [1.0, 0.5], (Constant([x]),)
        )
    end

    # `psd_sqrt` of `B B'`, for a full-rank `B` and a rank-deficient one, so
    # the pivoted Cholesky rules run with every pivot and with a singular
    # covariance. The weights make every entry of the factor count.
    for (name, n, r) in (("full rank", 3, 3), ("rank deficient", 4, 2))
        weights = [0.3 * i - 0.2 * j for i in 1:n, j in 1:n]
        _push_fd!(
            "psd_sqrt $name",
            (θ, w) -> begin
                B = reshape(θ, n, r)
                sum(w .* psd_sqrt(B * permutedims(B)))
            end,
            [0.1 * (i + 1) * (-1)^i + 0.5 * (i % 3) for i in 1:(n * r)],
            (Constant(weights),)
        )
    end

    # Each hook, differentiated through a Gamma's shape/scale. The `Gamma`
    # methods route through `_gamma_cdf`, so these exercise the reverse-mode
    # rrule (ReverseDiff, Mooncake reverse, Enzyme reverse), the forward frule
    # (Mooncake forward), and the ForwardDiff Dual methods end to end.
    _push!(
        "cdf_ad_safe Gamma",
        (θ, obs) -> sum(x -> cdf_ad_safe(Gamma(θ[1], θ[2]), x), obs),
        [2.0, 1.0], (Constant(obs),)
    )
    _push!(
        "logcdf_ad_safe Gamma",
        (θ, obs) -> sum(x -> logcdf_ad_safe(Gamma(θ[1], θ[2]), x), obs),
        [2.0, 1.0], (Constant(obs),)
    )
    _push!(
        "ccdf_ad_safe Gamma",
        (θ, obs) -> sum(x -> ccdf_ad_safe(Gamma(θ[1], θ[2]), x), obs),
        [2.0, 1.0], (Constant(obs),)
    )
    _push!(
        "logccdf_ad_safe Gamma",
        (θ, obs) -> sum(x -> logccdf_ad_safe(Gamma(θ[1], θ[2]), x), obs),
        [2.0, 1.0], (Constant(obs),)
    )
    # The limit of the density at zero, where the shape makes it finite.
    _push_fd!(
        "logpdf_ad_safe Gamma at zero",
        (θ, o) -> sum(x -> logpdf_ad_safe(Gamma(1.0, θ[1]), x), o),
        [2.0], (Constant([0.0, 1.0]),)
    )
    _push!(
        "logpdf_ad_safe truncated Gamma",
        (θ, o) -> sum(
            x -> logpdf_ad_safe(
                truncated_ad_safe(Gamma(θ[1], θ[2]); upper = 12.0), x
            ),
            o
        ),
        [2.5, 2.0], (Constant([1.0, 3.0]),)
    )
    # An observation at the lower edge of the support, where the hooks return
    # constants.
    for (name, law) in (
            "LogNormal" => LogNormal, "Weibull" => Weibull,
            "InverseGamma" => InverseGamma,
        )
        _push!(
            "CDF hooks $name at zero", _hooks_at_zero(law),
            [1.5, 0.75], (Constant([0.0, 2.0]),)
        )
    end
    # A large shape on both sides of the point where the survival underflows.
    _push!(
        "logccdf_ad_safe Gamma large shape",
        (θ, o) -> sum(x -> logccdf_ad_safe(Gamma(θ[1], θ[2]), x), o),
        [1.0e4, 1.0e-2], (Constant([120.0, 140.0, 200.0]),)
    )
    # `pdf_ad_safe` on a Gamma differentiates through `pdf(Gamma)`, whose shape
    # partial calls `SpecialFunctions.gamma`; on Enzyme this exercises the
    # `gamma` rule in `EpiAwareADToolsEnzymeExt` (Enzyme's own lowering is wrong
    # by a factor of Γ(x)).
    _push!(
        "pdf_ad_safe Gamma",
        (θ, obs) -> sum(x -> pdf_ad_safe(Gamma(θ[1], θ[2]), x), obs),
        [2.0, 1.0], (Constant(obs),)
    )

    # Stock `logpdf(Gamma)` at shape EXACTLY 1.0, where `gammalogpdf`'s
    # `xlogy(shape - 1, x / scale)` hits `xlogy` at a zero first argument. The
    # `xlogy`/`xlog1py` primitives Mooncake registers from 0.5.58 are what
    # keep the two Mooncake modes agreeing with the reference here; below
    # that floor both return `-digamma(1)` for the shape component.
    _push!(
        "logpdf Gamma at shape 1",
        (θ, obs) -> sum(x -> logpdf(Gamma(θ[1], θ[2]), x), obs),
        [1.0, 2.0], (Constant(obs),)
    )

    # The internal `_gamma_cdf(k, θ, x)` differentiated in all three arguments,
    # exercising the dk / dθ / dx partials of the shared rule directly.
    _push!(
        "_gamma_cdf direct",
        (θ, _obs) -> _gamma_cdf(θ[1], θ[2], θ[3]),
        [2.3, 1.7, 1.9], (Constant(obs),)
    )

    # Beta support is (0,1); `obs_beta` spans both sides of the α/(α+β)
    # reflection threshold `_beta_cdf_value_and_partials` switches branches
    # on, so both the direct and reflected continued-fraction paths get
    # exercised end to end.
    obs_beta = [0.05, 0.2, 0.4, 0.6, 0.8, 0.95]

    _push!(
        "cdf_ad_safe Beta",
        (θ, obs) -> sum(x -> cdf_ad_safe(Beta(θ[1], θ[2]), x), obs),
        [2.0, 1.0], (Constant(obs_beta),)
    )
    _push!(
        "logcdf_ad_safe Beta",
        (θ, obs) -> sum(x -> logcdf_ad_safe(Beta(θ[1], θ[2]), x), obs),
        [2.0, 1.0], (Constant(obs_beta),)
    )
    _push!(
        "ccdf_ad_safe Beta",
        (θ, obs) -> sum(x -> ccdf_ad_safe(Beta(θ[1], θ[2]), x), obs),
        [2.0, 1.0], (Constant(obs_beta),)
    )
    _push!(
        "logccdf_ad_safe Beta",
        (θ, obs) -> sum(x -> logccdf_ad_safe(Beta(θ[1], θ[2]), x), obs),
        [2.0, 1.0], (Constant(obs_beta),)
    )
    # Underflow regimes: the stock CDF underflows to zero, so `log(cdf)` is
    # `-Inf` with NaN gradients. Each reference is the leading-term gradient
    # of log P ~ k log z - loggamma(k + 1) (and the Beta analogue), exact to
    # O(1e-8) at these points.
    _ψ = Distributions.SpecialFunctions.digamma
    _push!(
        "logcdf_ad_safe Gamma underflow",
        (θ, obs) -> sum(x -> logcdf_ad_safe(Gamma(θ[1], θ[2]), x), obs),
        [60.0, 1.0], (Constant([1.0e-8]),);
        reference = [log(1.0e-8) - _ψ(61.0), -60.0]
    )
    _push!(
        "logcdf_ad_safe Beta underflow",
        (θ, obs) -> sum(x -> logcdf_ad_safe(Beta(θ[1], θ[2]), x), obs),
        [60.0, 2.0], (Constant([1.0e-8]),);
        reference = [
            log(1.0e-8) - 1 / 60.0 - (_ψ(60.0) - _ψ(62.0)),
            -(_ψ(2.0) - _ψ(62.0)),
        ]
    )
    _push!(
        "logccdf_ad_safe Beta underflow",
        (θ, obs) -> sum(x -> logccdf_ad_safe(Beta(θ[1], θ[2]), x), obs),
        [2.0, 60.0], (Constant([1 - 1.0e-8]),);
        reference = [
            -(_ψ(2.0) - _ψ(62.0)),
            log(1.0e-8) - 1 / 60.0 - (_ψ(60.0) - _ψ(62.0)),
        ]
    )
    _push!(
        "pdf_ad_safe Beta",
        (θ, obs) -> sum(x -> pdf_ad_safe(Beta(θ[1], θ[2]), x), obs),
        [2.0, 1.0], (Constant(obs_beta),)
    )

    # The internal `_beta_cdf(α, β, x)` differentiated in all three
    # arguments, exercising the dα / dβ / dx partials of the shared rule
    # directly, at a point on the reflected branch (x > α/(α+β)).
    _push!(
        "_beta_cdf direct",
        (θ, _obs) -> _beta_cdf(θ[1], θ[2], θ[3]),
        [1.7, 2.3, 0.85], (Constant(obs_beta),)
    )

    # Student-t. `_t_cdf` composes over `_beta_cdf`
    # rather than carrying rules of its own, so these sweep the whole matrix
    # to confirm the inherited coverage is real. `obs_t` straddles the sign
    # branch and includes the `x == 0` guard, where the beta argument sits at
    # 1 and the composition alone would return a zero x-partial.
    obs_t = [-3.0, -0.7, 0.0, 0.7, 3.0]

    _push!(
        "cdf_ad_safe TDist",
        (θ, obs) -> sum(x -> cdf_ad_safe(TDist(θ[1]), x), obs),
        [5.0], (Constant(obs_t),)
    )
    _push!(
        "logcdf_ad_safe TDist",
        (θ, obs) -> sum(x -> logcdf_ad_safe(TDist(θ[1]), x), obs),
        [5.0], (Constant(obs_t),)
    )
    _push!(
        "ccdf_ad_safe TDist",
        (θ, obs) -> sum(x -> ccdf_ad_safe(TDist(θ[1]), x), obs),
        [5.0], (Constant(obs_t),)
    )
    _push!(
        "logccdf_ad_safe TDist",
        (θ, obs) -> sum(x -> logccdf_ad_safe(TDist(θ[1]), x), obs),
        [5.0], (Constant(obs_t),)
    )

    # The location-scale wrapper `μ + σ * TDist(ν)`, differentiated in all
    # three parameters at once: this is the type a downstream call site
    # builds, and the one whose stock `logcdf` promotes an untouched `ν` to
    # the AD type on the way into `beta_inc`.
    _push!(
        "cdf_ad_safe location-scale TDist",
        (θ, obs) -> sum(
            x -> cdf_ad_safe(θ[1] + θ[2] * TDist(θ[3]), x), obs
        ),
        [0.3, 1.4, 5.0], (Constant(obs_t),)
    )
    _push!(
        "logcdf_ad_safe location-scale TDist",
        (θ, obs) -> sum(
            x -> logcdf_ad_safe(θ[1] + θ[2] * TDist(θ[3]), x), obs
        ),
        [0.3, 1.4, 5.0], (Constant(obs_t),)
    )
    _push!(
        "ccdf_ad_safe location-scale TDist",
        (θ, obs) -> sum(
            x -> ccdf_ad_safe(θ[1] + θ[2] * TDist(θ[3]), x), obs
        ),
        [0.3, 1.4, 5.0], (Constant(obs_t),)
    )
    _push!(
        "logccdf_ad_safe location-scale TDist",
        (θ, obs) -> sum(
            x -> logccdf_ad_safe(θ[1] + θ[2] * TDist(θ[3]), x), obs
        ),
        [0.3, 1.4, 5.0], (Constant(obs_t),)
    )

    # The internal `_t_cdf(ν, x)` differentiated in both arguments, on the
    # negative branch where the small tail is returned directly.
    _push!(
        "_t_cdf direct",
        (θ, _obs) -> _t_cdf(θ[1], θ[2]),
        [4.3, -1.6], (Constant(obs_t),)
    )

    # LogNormal/Weibull support is (0, ∞); `obs_below_support` leads with a
    # point below it so every scenario exercises the `u <= 0` boundary guard
    # added to each hook, not just the interior stock evaluation
    # (a finite primal at the boundary came
    # back with a NaN gradient under every backend, because the stock
    # evaluator still routes the fixed boundary value through an expression
    # that carries the Dual shape/scale parameters).
    obs_below_support = [-0.5, 0.3, 1.2, 2.5, 5.1]
    # `logcdf` is `-Inf` below the support, so finite differences are `NaN`
    # there. The `logcdf` scenarios use the in-support points, and a guard
    # scenario clamps the output so the below-support point stays finite.
    obs_in_support = obs_below_support[2:end]

    _push!(
        "cdf_ad_safe LogNormal",
        (θ, obs) -> sum(x -> cdf_ad_safe(LogNormal(θ[1], θ[2]), x), obs),
        [1.0, 0.75], (Constant(obs_below_support),)
    )
    _push!(
        "logcdf_ad_safe LogNormal",
        (θ, obs) -> sum(x -> logcdf_ad_safe(LogNormal(θ[1], θ[2]), x), obs),
        [1.0, 0.75], (Constant(obs_in_support),)
    )
    _push!(
        "logcdf_ad_safe LogNormal below support",
        (θ, obs) -> sum(
            x -> _clamp_log(logcdf_ad_safe(LogNormal(θ[1], θ[2]), x)), obs
        ),
        [1.0, 0.75], (Constant(obs_below_support),)
    )
    _push!(
        "ccdf_ad_safe LogNormal",
        (θ, obs) -> sum(x -> ccdf_ad_safe(LogNormal(θ[1], θ[2]), x), obs),
        [1.0, 0.75], (Constant(obs_below_support),)
    )
    _push!(
        "logccdf_ad_safe LogNormal",
        (θ, obs) -> sum(x -> logccdf_ad_safe(LogNormal(θ[1], θ[2]), x), obs),
        [1.0, 0.75], (Constant(obs_below_support),)
    )
    _push!(
        "pdf_ad_safe LogNormal",
        (θ, obs) -> sum(x -> pdf_ad_safe(LogNormal(θ[1], θ[2]), x), obs),
        [1.0, 0.75], (Constant(obs_below_support),)
    )

    _push!(
        "cdf_ad_safe Weibull",
        (θ, obs) -> sum(x -> cdf_ad_safe(Weibull(θ[1], θ[2]), x), obs),
        [2.0, 1.5], (Constant(obs_below_support),)
    )
    _push!(
        "logcdf_ad_safe Weibull",
        (θ, obs) -> sum(x -> logcdf_ad_safe(Weibull(θ[1], θ[2]), x), obs),
        [2.0, 1.5], (Constant(obs_in_support),)
    )
    _push!(
        "logcdf_ad_safe Weibull below support",
        (θ, obs) -> sum(
            x -> _clamp_log(logcdf_ad_safe(Weibull(θ[1], θ[2]), x)), obs
        ),
        [2.0, 1.5], (Constant(obs_below_support),)
    )
    _push!(
        "ccdf_ad_safe Weibull",
        (θ, obs) -> sum(x -> ccdf_ad_safe(Weibull(θ[1], θ[2]), x), obs),
        [2.0, 1.5], (Constant(obs_below_support),)
    )
    _push!(
        "logccdf_ad_safe Weibull",
        (θ, obs) -> sum(x -> logccdf_ad_safe(Weibull(θ[1], θ[2]), x), obs),
        [2.0, 1.5], (Constant(obs_below_support),)
    )
    _push!(
        "pdf_ad_safe Weibull",
        (θ, obs) -> sum(x -> pdf_ad_safe(Weibull(θ[1], θ[2]), x), obs),
        [2.0, 1.5], (Constant(obs_below_support),)
    )

    # `nondifferentiable`: `θ[1]` flows only through the
    # wrapped term, `θ[2]` only through the plain one, so the reference
    # gradient's first component is EXACTLY zero regardless of backend —
    # this scenario's whole point is confirming every backend agrees on
    # that, not just that the numbers happen to match.
    _push!(
        "nondifferentiable wrapped term",
        (θ, _obs) -> nondifferentiable(x -> x^2)(θ[1]) + θ[2]^2,
        [2.0, 1.5], (Constant(obs),)
    )
    # The same, with the whole live parameter VECTOR as the argument, so
    # `primal(::AbstractArray)` is swept on every backend. Both components
    # reach the wrapped term and neither derivative survives it, leaving the
    # plain term as the only contribution: the gradient is `[0, 2θ[2]]`.
    _push!(
        "nondifferentiable array argument",
        (θ, _obs) -> nondifferentiable(sum)(θ) + θ[2]^2,
        [2.0, 1.5], (Constant(obs),)
    )
    # A CAPTURED value rather than an argument: `θ[1]` reaches the wrapped
    # function by closure, so the argument-strip never sees it and only the
    # wrapper's RESULT-strip (plus the `inactive` / `@zero_derivative` marks
    # the backends without one rely on) drives its contribution to zero. That
    # makes this the scenario that pins the result-strip in place; the two
    # above pass on argument-stripping alone. The reference is written out
    # rather than taken from ForwardDiff precisely because ForwardDiff is one
    # of the backends that reads the captured value through the body: drop the
    # result-strip and its reference would go wrong alongside its gradient,
    # and the scenario would keep passing. Gradient is `[0, 2θ[2]]`.
    _push!(
        "nondifferentiable captured value",
        (θ, _obs) -> nondifferentiable(() -> θ[1]^2)() + θ[2]^2,
        [2.0, 1.5], (Constant(obs),); reference = [0.0, 3.0]
    )
    # `primal_distribution` on a `Truncated`: the
    # window quantile of a pre-truncated component must be a constant. `θ[1]`
    # reaches the result ONLY through the strip and `θ[2]` only through the
    # plain term, so the first gradient component is EXACTLY zero. The
    # reference is written out for the same reason as the captured-value
    # scenario above: a ForwardDiff self-reference would move with the very
    # regression this pins. `Exponential`/`Normal` rather than `Gamma` —
    # `truncated(Gamma{Dual}, l, u)` cannot be built at all, since
    # `_logcdf_noninclusive` reaches `gamma_inc` on a `Dual`.
    _push!(
        "primal_distribution truncated window",
        (θ, _obs) -> quantile(
            primal_distribution(truncated(Exponential(θ[1]), 0.5, 10.0)),
            0.9
        ) + θ[2]^2,
        [1.5, 2.0], (Constant(obs),); reference = [0.0, 4.0]
    )
    # The same for a one-sided truncation, which routes the absent bound
    # through `primal(::Nothing)` on every backend.
    _push!(
        "primal_distribution left-truncated window",
        (θ, _obs) -> quantile(
            primal_distribution(truncated(Normal(θ[1], θ[2]); lower = 0.5)),
            0.9
        ) + θ[3]^2,
        [1.5, 2.0, 2.0], (Constant(obs),); reference = [0.0, 0.0, 4.0]
    )
    # `logsumexp_stream`: a parameterised geometric
    # series Σ_{k≥0} exp(-k·θ), differentiated in θ. Plain generic control
    # flow with no non-differentiable primitive, so this needs no bespoke
    # per-backend rule — the scenario exists to confirm every backend
    # differentiates straight through the accumulator's loop.
    _push!(
        "logsumexp_stream geometric",
        (θ, _obs) -> EpiAwareADTools.logsumexp_stream(
            k -> -k * θ[1]
        ).value,
        [1.0], (Constant(obs),)
    )
    # `fixed_draw`: `θ[1]` reaches the result only
    # through the pinned draw, so its derivative is EXACTLY zero regardless
    # of backend — the reparameterisation-trick complement of the
    # `nondifferentiable` scenarios above, pinned the same way. `θ[2]`
    # reaches the plain term, giving gradient `[0, 2θ[2]]`.
    _push!(
        "fixed_draw pinned realisation",
        (θ, _obs) -> fixed_draw(θ[1]) + θ[2]^2,
        [2.0, 1.5], (Constant(obs),)
    )
    # `ad_eltype`: a `Vector{Float64}` buffer errors
    # the moment a `Dual`/`TrackedReal` term is written into it (see
    # `test/unit/reparameterise.jl`'s direct demonstration), so this
    # scenario seeds the buffer at `ad_eltype(θ)` instead and checks the
    # gradient survives on every backend — including Enzyme and Mooncake,
    # which never surface a wrapper type to the primal computation at all,
    # so `ad_eltype` is a harmless `Float64` no-op there and the buffer
    # never risked the footgun in the first place.
    _push!(
        "ad_eltype seeds a differentiable buffer",
        (θ, obs) -> begin
            T = EpiAwareADTools.ad_eltype(θ)
            buf = Vector{T}(undef, length(obs))
            for (i, x) in enumerate(obs)
                buf[i] = θ[1] * x + θ[2]
            end
            sum(buf)
        end,
        [2.0, 1.5], (Constant(obs),)
    )
    # Each hook on a `SurvivalDistributions.GeneralizedGamma`, differentiated
    # in all three of its parameters, which the constructor takes in the order
    # `(sigma, nu, gamma)`. The methods live in
    # `EpiAwareADToolsSurvivalDistributionsExt` and route the inner
    # `Gamma(nu/gamma, sigma^gamma)` through `cdf_ad_safe` at the transformed
    # point `x^gamma`, so these check the gradient survives both the parameter
    # transform and the shared `_gamma_cdf` rule. Without the extension the
    # stock path reaches `StatsFuns._gammalogccdf` and errors on every backend.
    θ_gg = [1.5, 2.0, 1.3]

    _push!(
        "cdf_ad_safe GeneralizedGamma",
        (θ, obs) -> sum(
            x -> cdf_ad_safe(SD.GeneralizedGamma(θ[1], θ[2], θ[3]), x), obs
        ),
        θ_gg, (Constant(obs),)
    )
    _push!(
        "logcdf_ad_safe GeneralizedGamma",
        (θ, obs) -> sum(
            x -> logcdf_ad_safe(SD.GeneralizedGamma(θ[1], θ[2], θ[3]), x),
            obs
        ),
        θ_gg, (Constant(obs),)
    )
    _push!(
        "ccdf_ad_safe GeneralizedGamma",
        (θ, obs) -> sum(
            x -> ccdf_ad_safe(SD.GeneralizedGamma(θ[1], θ[2], θ[3]), x), obs
        ),
        θ_gg, (Constant(obs),)
    )
    _push!(
        "logccdf_ad_safe GeneralizedGamma",
        (θ, obs) -> sum(
            x -> logccdf_ad_safe(SD.GeneralizedGamma(θ[1], θ[2], θ[3]), x),
            obs
        ),
        θ_gg, (Constant(obs),)
    )
    # `pdf_ad_safe` needs no bespoke GeneralizedGamma method — `logpdf(GG)` is
    # elementary bar `loggamma` — but it is the half of a survival likelihood
    # the CDF hooks do not supply, and `loggamma` is exactly what the package's
    # bespoke Enzyme `gamma` rule exists for. Swept here so the fallthrough is
    # pinned across the matrix rather than assumed.
    _push!(
        "pdf_ad_safe GeneralizedGamma",
        (θ, obs) -> sum(
            x -> pdf_ad_safe(SD.GeneralizedGamma(θ[1], θ[2], θ[3]), x), obs
        ),
        θ_gg, (Constant(obs),)
    )
    # The public `logcdf` method the extension adds: `SurvivalDistributions`
    # leaves `logcdf` unclaimed, so this pins that a bare `logcdf` call on a
    # GeneralizedGamma differentiates rather than falling through to the
    # generic `log(cdf(d, x))`, which reaches `StatsFuns._gammalogccdf` via
    # `SurvivalDistributions`' survival-defined `cdf`.
    _push!(
        "logcdf GeneralizedGamma",
        (θ, obs) -> sum(
            x -> logcdf(SD.GeneralizedGamma(θ[1], θ[2], θ[3]), x), obs
        ),
        θ_gg, (Constant(obs),)
    )

    obs_skellam = [-3, -1, 0, 1, 4, 2.7]
    θ_skellam = [2.3, 1.7]

    _push!(
        "cdf_ad_safe Skellam",
        (θ, obs) -> sum(x -> cdf_ad_safe(Skellam(θ[1], θ[2]), x), obs),
        θ_skellam, (Constant(obs_skellam),)
    )
    _push!(
        "logcdf_ad_safe Skellam",
        (θ, obs) -> sum(x -> logcdf_ad_safe(Skellam(θ[1], θ[2]), x), obs),
        θ_skellam, (Constant(obs_skellam),)
    )
    _push!(
        "ccdf_ad_safe Skellam",
        (θ, obs) -> sum(x -> ccdf_ad_safe(Skellam(θ[1], θ[2]), x), obs),
        θ_skellam, (Constant(obs_skellam),)
    )
    _push!(
        "logccdf_ad_safe Skellam",
        (θ, obs) -> sum(x -> logccdf_ad_safe(Skellam(θ[1], θ[2]), x), obs),
        θ_skellam, (Constant(obs_skellam),)
    )
    _push!(
        "pdf_ad_safe Skellam",
        (θ, obs) -> sum(x -> pdf_ad_safe(Skellam(θ[1], θ[2]), x), obs),
        θ_skellam, (Constant(obs_skellam),)
    )
    obs_disc_off = [-1.45, -0.25, 1.35, 3.25]
    _push!(
        "cdf_ad_safe AffineDistribution Skellam",
        (θ, obs) -> sum(
            x -> cdf_ad_safe(
                AffineDistribution(θ[1], θ[2], Skellam(θ[3], θ[4])), x
            ),
            obs,
        ),
        [0.5, 1.5, 2.3, 1.7], (Constant(obs_disc_off),)
    )
    _push!(
        "logcdf_ad_safe AffineDistribution Skellam -",
        (θ, obs) -> sum(
            x -> logcdf_ad_safe(
                AffineDistribution(θ[1], θ[2], Skellam(θ[3], θ[4])), x
            ),
            obs,
        ),
        [0.5, -1.5, 2.3, 1.7], (Constant(obs_disc_off),)
    )
    _push!(
        "logccdf_ad_safe AffineDistribution Binomial -",
        (θ, obs) -> sum(
            x -> logccdf_ad_safe(
                AffineDistribution(θ[1], θ[2], Binomial(5, θ[3])), x
            ),
            obs,
        ),
        [0.5, -1.5, 0.3], (Constant(obs_disc_off[1:2]),)
    )
    _push!(
        "logccdf_ad_safe AffineDistribution Binomial - above support",
        (θ, obs) -> sum(
            x -> _clamp_log(
                logccdf_ad_safe(
                    AffineDistribution(θ[1], θ[2], Binomial(5, θ[3])), x
                )
            ),
            obs,
        ),
        [0.5, -1.5, 0.3], (Constant(obs_disc_off),)
    )
    _push!(
        "_skellam_cdf direct (k < 0)",
        (θ, _obs) -> EpiAwareADTools._skellam_cdf(θ[1], θ[2], -2),
        θ_skellam, (Constant(obs_skellam),)
    )
    _push!(
        "_skellam_cdf direct (k >= 0)",
        (θ, _obs) -> EpiAwareADTools._skellam_cdf(θ[1], θ[2], 2),
        θ_skellam, (Constant(obs_skellam),)
    )

    # Derived incomplete-Gamma and incomplete-Beta families, AffineDistribution,
    # and MixtureModel across all 5 evaluation hooks + `quantile_ad_safe`.
    obs_pos = [0.2, 0.8, 1.8, 3.5]
    # The affine Gamma starts at its location `0.5`, so `obs_pos` leads with a
    # point below its support, where `logcdf` is `-Inf`.
    obs_pos_affine = obs_pos[2:end]
    for (label, ctor, θ₀) in (
            ("Erlang", θ -> Erlang(3, θ[1]), [1.5]),
            ("InverseGamma", θ -> InverseGamma(θ[1], θ[2]), [3.5, 2.0]),
            ("Chi", θ -> Chi(θ[1]), [4.0]),
            ("Chisq", θ -> Chisq(θ[1]), [4.0]),
            ("BetaPrime", θ -> BetaPrime(θ[1], θ[2]), [2.0, 3.0]),
            ("FDist", θ -> FDist(θ[1], θ[2]), [4.0, 6.0]),
            (
                "AffineDistribution Gamma",
                θ -> AffineDistribution(θ[1], θ[2], Gamma(θ[3], θ[4])),
                [0.5, 1.5, 2.5, 1.2],
            ),
            (
                "MixtureModel Gamma+Beta",
                _gamma_beta_mixture,
                [2.0, 1.2, 2.5, 0.4],
            ),
        )
        _push!(
            "cdf_ad_safe $label",
            (θ, o) -> sum(x -> cdf_ad_safe(ctor(θ), x), o),
            θ₀, (Constant(obs_pos),)
        )
        is_affine = label == "AffineDistribution Gamma"
        obs_logcdf = is_affine ? obs_pos_affine : obs_pos
        _push!(
            "logcdf_ad_safe $label",
            (θ, o) -> sum(x -> logcdf_ad_safe(ctor(θ), x), o),
            θ₀, (Constant(obs_logcdf),)
        )
        _push!(
            "ccdf_ad_safe $label",
            (θ, o) -> sum(x -> ccdf_ad_safe(ctor(θ), x), o),
            θ₀, (Constant(obs_pos),)
        )
        _push!(
            "logccdf_ad_safe $label",
            (θ, o) -> sum(x -> logccdf_ad_safe(ctor(θ), x), o),
            θ₀, (Constant(obs_pos),)
        )
        _push!(
            "pdf_ad_safe $label",
            (θ, o) -> sum(x -> pdf_ad_safe(ctor(θ), x), o),
            θ₀, (Constant(obs_pos),)
        )
    end

    _affine_gamma(θ) = AffineDistribution(θ[1], θ[2], Gamma(θ[3], θ[4]))
    _push!(
        "logcdf_ad_safe AffineDistribution Gamma below support",
        (θ, o) -> sum(
            x -> _clamp_log(logcdf_ad_safe(_affine_gamma(θ), x)), o
        ),
        [0.5, 1.5, 2.5, 1.2], (Constant(obs_pos),)
    )

    # The matrix exponentials, checked against finite differences. The large
    # norm case needs several squarings; the small one is where `expm1` keeps
    # its relative precision.
    A₀ = [-1.2, 0.3, 0.0, 0.7, -0.9, 0.5, 0.1, 0.2, -0.4]
    _push_fd!("matrix_exp", _matrix_exp_loss, A₀, ())
    _push_fd!("matrix_exp large norm", _matrix_exp_loss, 3 .* A₀, ())
    _push_fd!("matrix_exp_scaled", _matrix_exp_scaled_loss, A₀, ())
    _push_fd!(
        "matrix_exp_scaled large norm", _matrix_exp_scaled_loss, 6 .* A₀, ()
    )
    _push_fd!("matrix_expm1", _matrix_expm1_loss, A₀, ())
    _push_fd!("matrix_expm1 small", _matrix_expm1_loss, 1.0e-3 .* A₀, ())

    # `quantile_ad_safe` across incomplete-Gamma/Beta families, TDist,
    # AffineDistribution, MixtureModel, and deep left/right tails,
    # differentiated in both distribution parameters and probability `p`.
    _push_fd!(
        "quantile_ad_safe Gamma",
        (θ, _o) -> quantile_ad_safe(Gamma(θ[1], θ[2]), θ[3]),
        [2.5, 1.5, 0.4], (Constant(obs),)
    )
    _push_fd!(
        "quantile_ad_safe Gamma left tail",
        (θ, _o) -> quantile_ad_safe(Gamma(θ[1], θ[2]), 1.0e-12),
        [2.5, 1.5], (Constant(obs),)
    )
    _push_fd!(
        "quantile_ad_safe Gamma right tail",
        (θ, _o) -> quantile_ad_safe(Gamma(θ[1], θ[2]), 1.0 - 1.0e-12),
        [2.5, 1.5], (Constant(obs),)
    )
    _push_fd!(
        "quantile_ad_safe Beta",
        (θ, _o) -> quantile_ad_safe(Beta(θ[1], θ[2]), θ[3]),
        [2.0, 3.0, 0.4], (Constant(obs),)
    )
    _push_fd!(
        "quantile_ad_safe Erlang",
        (θ, _o) -> quantile_ad_safe(Erlang(3, θ[1]), θ[2]),
        [1.5, 0.4], (Constant(obs),)
    )
    _push_fd!(
        "quantile_ad_safe InverseGamma",
        (θ, _o) -> quantile_ad_safe(InverseGamma(θ[1], θ[2]), θ[3]),
        [3.5, 2.0, 0.4], (Constant(obs),)
    )
    # Enzyme reverse once returned a wrong gradient for this quantile, and the
    # fault depended on how the hooks were inlined, so it is checked at several
    # points.
    for θ in ([3.0, 2.0, 0.6], [2.0, 1.0, 0.1], [6.0, 5.0, 0.9])
        _push_fd!(
            "quantile_ad_safe InverseGamma $θ",
            (θ, _o) -> quantile_ad_safe(InverseGamma(θ[1], θ[2]), θ[3]),
            θ, (Constant(obs),)
        )
    end
    _push_fd!(
        "quantile_ad_safe Chi",
        (θ, _o) -> quantile_ad_safe(Chi(θ[1]), θ[2]),
        [4.0, 0.4], (Constant(obs),)
    )
    _push_fd!(
        "quantile_ad_safe Chisq",
        (θ, _o) -> quantile_ad_safe(Chisq(θ[1]), θ[2]),
        [4.0, 0.4], (Constant(obs),)
    )
    _push_fd!(
        "quantile_ad_safe BetaPrime",
        (θ, _o) -> quantile_ad_safe(BetaPrime(θ[1], θ[2]), θ[3]),
        [2.0, 3.0, 0.4], (Constant(obs),)
    )
    _push_fd!(
        "quantile_ad_safe FDist",
        (θ, _o) -> quantile_ad_safe(FDist(θ[1], θ[2]), θ[3]),
        [4.0, 6.0, 0.4], (Constant(obs),)
    )
    _push_fd!(
        "quantile_ad_safe TDist",
        (θ, _o) -> quantile_ad_safe(TDist(θ[1]), θ[2]),
        [5.0, 0.2], (Constant(obs),)
    )
    _push_fd!(
        "quantile_ad_safe AffineDistribution",
        (θ, _o) -> quantile_ad_safe(
            AffineDistribution(θ[1], θ[2], Gamma(θ[3], θ[4])), θ[5]
        ),
        [0.5, 1.5, 2.5, 1.2, 0.4], (Constant(obs),)
    )
    _push_fd!(
        "quantile_ad_safe MixtureModel",
        (θ, _o) -> quantile_ad_safe(_gamma_beta_mixture(θ), θ[5]),
        [2.0, 1.2, 2.5, 0.4, 0.55], (Constant(obs),)
    )


    # `truncated_ad_safe` at the support edge: the stock `truncated` stores the
    # boundary CDF there with `NaN` partials, so these scenarios pin the value
    # of the gradient against the analytic gradient of the untruncated density
    # (a bound at the edge truncates nothing), not against another backend.
    obs_trunc = obs
    exp_ref = [
        sum(-1 / 2.0 + x / 2.0^2 for x in obs_trunc),
    ]
    ln_μ, ln_σ = 0.3, 0.8
    ln_ref = [
        sum((log(x) - ln_μ) / ln_σ^2 for x in obs_trunc),
        sum((log(x) - ln_μ)^2 / ln_σ^3 - 1 / ln_σ for x in obs_trunc),
    ]
    _push!(
        "truncated_ad_safe Exponential at lower = 0",
        (θ, o) -> sum(
            x -> logpdf(truncated_ad_safe(Exponential(θ[1]); lower = 0.0), x),
            o
        ),
        [2.0], (Constant(obs_trunc),); reference = exp_ref
    )
    _push!(
        "truncated_ad_safe LogNormal at upper = Inf",
        (θ, o) -> sum(
            x -> logpdf(
                truncated_ad_safe(LogNormal(θ[1], θ[2]); upper = Inf), x
            ),
            o
        ),
        [ln_μ, ln_σ], (Constant(obs_trunc),); reference = ln_ref
    )
    _push!(
        "truncated_ad_safe LogNormal at both edges",
        (θ, o) -> sum(
            x -> logpdf(
                truncated_ad_safe(
                    LogNormal(θ[1], θ[2]); lower = 0.0, upper = Inf
                ),
                x
            ), o
        ),
        [ln_μ, ln_σ], (Constant(obs_trunc),); reference = ln_ref
    )
    _push!(
        "truncated_ad_safe Weibull at upper = Inf",
        (θ, o) -> sum(
            x -> logpdf(
                truncated_ad_safe(Weibull(θ[1], θ[2]); upper = Inf), x
            ),
            o
        ),
        [1.5, 2.0], (Constant(obs_trunc),)
    )
    _push!(
        "truncated_ad_safe Normal at lower = -Inf, interior upper",
        (θ, o) -> sum(
            x -> logpdf(
                truncated_ad_safe(
                    Normal(θ[1], θ[2]); lower = -Inf, upper = 6.0
                ),
                x
            ),
            o
        ),
        [1.0, 1.5], (Constant(obs_trunc),)
    )
    _push!(
        "truncated_ad_safe Exponential interior bounds cdf",
        (θ, o) -> sum(
            x -> cdf(
                truncated_ad_safe(Exponential(θ[1]); lower = 0.5, upper = 4.0),
                x
            ),
            o
        ),
        [2.0], (Constant(obs_trunc),)
    )

    # A scaled law has an infinite end, which the edge checks must not read
    # from the law being differentiated. Each case truncates one.
    scaled(θ) = θ[2] * Gamma(θ[1], 1.0)
    shifted(θ) = scaled(θ) + θ[1]
    for (name, f, at) in (
            (
                "upper",
                (θ, x) -> logpdf(
                    truncated_ad_safe(scaled(θ), nothing, 6.0), x
                ),
                2.0,
            ),
            (
                "lower",
                (θ, x) -> logpdf(
                    truncated_ad_safe(scaled(θ), 0.5, nothing), x
                ),
                2.0,
            ),
            (
                "shifted",
                (θ, x) -> logpdf(
                    truncated_ad_safe(shifted(θ), nothing, 9.0), x
                ),
                4.0,
            ),
            (
                "negative scale",
                (θ, x) -> logpdf(
                    truncated_ad_safe(
                        -θ[2] * Gamma(θ[1], 1.0), -6.0, nothing
                    ), x
                ),
                -2.0,
            ),
            (
                "mixture",
                (θ, x) -> logpdf(
                    truncated_ad_safe(
                        MixtureModel([scaled(θ), scaled(θ)]), nothing, 6.0
                    ), x
                ),
                2.0,
            ),
            (
                "nested",
                (θ, x) -> logpdf(
                    truncated_ad_safe(
                        truncated_ad_safe(scaled(θ), nothing, 8.0),
                        nothing, 6.0
                    ), x
                ),
                2.0,
            ),
            (
                "cdf hook",
                (θ, x) -> cdf_ad_safe(
                    truncated_ad_safe(scaled(θ), nothing, 6.0), x
                ),
                2.0,
            ),
            (
                "logpdf hook",
                (θ, x) -> logpdf_ad_safe(
                    truncated_ad_safe(scaled(θ), nothing, 6.0), x
                ),
                2.0,
            ),
            (
                "law of its own, cdf hook",
                (θ, x) -> logcdf_ad_safe(
                    _OwnLaw(θ[1] + θ[2] * Logistic(0.0, 1.0)), x
                ),
                2.0,
            ),
            (
                "law of its own, truncated",
                (θ, x) -> logpdf(
                    truncated_ad_safe(
                        _OwnLaw(θ[1] + θ[2] * Logistic(0.0, 1.0)), 0.0,
                        nothing
                    ), x
                ),
                2.0,
            ),
            (
                "mixture, cdf hook",
                (θ, x) -> cdf_ad_safe(
                    MixtureModel([scaled(θ), scaled(θ)]), x
                ),
                2.0,
            ),
            (
                "censored, cdf hook",
                (θ, x) -> cdf_ad_safe(
                    censored(θ[1] + θ[2] * Logistic(0.0, 1.0); upper = 6.0), x
                ),
                2.0,
            ),
            (
                "censored, logpdf hook",
                (θ, x) -> logpdf_ad_safe(
                    censored(θ[1] + θ[2] * Logistic(0.0, 1.0); upper = 6.0), x
                ),
                2.0,
            ),
            (
                "GeneralizedGamma",
                (θ, x) -> logpdf(
                    truncated_ad_safe(
                        θ[2] * SD.GeneralizedGamma(θ[1], 2.0, 1.5), 0.0, 6.0
                    ), x
                ),
                2.0,
            ),
            (
                "order statistic, logpdf hook",
                (θ, x) -> logpdf_ad_safe(
                    OrderStatistic(θ[1] + θ[2] * Logistic(0.0, 1.0), 3, 2), x
                ),
                2.0,
            ),
            (
                "Logistic from zero",
                (θ, x) -> logpdf(
                    truncated_ad_safe(
                        θ[1] + θ[2] * Logistic(0.0, 1.0), 0.0, nothing
                    ), x
                ),
                2.0,
            ),
        )
        _push!(
            "truncated_ad_safe of a scaled law, $name", f, [2.0, 0.8],
            (Constant(at),)
        )
    end

    # Off the window the value is `-Inf` and the law has no slope in it. The
    # second parameter keeps the gradient from being zero.
    for (name, hook, at, toward) in (
            ("logcdf below", logcdf_ad_safe, -1.0, 1),
            ("logccdf above", logccdf_ad_safe, 7.0, -1),
        )
        _push!(
            "truncated_ad_safe $name the window",
            (θ, x) -> hook(
                truncated_ad_safe(Normal(3.0, exp(θ[1])), 0.0, 6.0),
                _off_point(x, θ[2], toward)
            ) + 2 * θ[2],
            [0.2, 0.5], (Constant(at),)
        )
    end
    # Inside the window but below the support, with no lower bound to stop it.
    for (name, hook) in (
            ("logcdf", logcdf_ad_safe), ("logpdf", logpdf_ad_safe),
        )
        _push!(
            "truncated_ad_safe $name below the support, inside the window",
            (θ, x) -> hook(
                truncated_ad_safe(Gamma(θ[1], θ[2]); upper = 9.5),
                _off_point(x, θ[3], 1)
            ) + 2 * θ[3],
            [1.5, 1.2, 0.5], (Constant(-2.0),)
        )
    end

    # Bounds where the truncation mass is built from the log-space tail rules:
    # a bound deep in the left tail, where the probability underflows, and two
    # bounds in the right tail. Checked against finite differences.
    obs_deep = [2.0e-9, 5.0e-9, 8.0e-9]
    obs_right = [32.0, 35.0, 38.0]
    _push_fd!(
        "truncated_ad_safe Gamma deep upper",
        (θ, o) -> sum(
            x -> logpdf(
                truncated_ad_safe(Gamma(θ[1], θ[2]); upper = 1.0e-8), x
            ),
            o
        ),
        [60.0, 1.0], (Constant(obs_deep),)
    )
    _push_fd!(
        "truncated_ad_safe Beta deep upper",
        (θ, o) -> sum(
            x -> logpdf(
                truncated_ad_safe(Beta(θ[1], θ[2]); upper = 1.0e-8), x
            ),
            o
        ),
        [60.0, 2.0], (Constant(obs_deep),)
    )
    _push_fd!(
        "truncated_ad_safe Gamma right tail",
        (θ, o) -> sum(
            x -> logpdf(
                truncated_ad_safe(
                    Gamma(θ[1], θ[2]); lower = 30.0, upper = 40.0
                ),
                x
            ),
            o
        ),
        [3.0, 1.0], (Constant(obs_right),)
    )
    # Tracked parameters with a single bound: the mass fields come from the
    # parameters and the bound is a plain number.
    # The CDF hooks of a truncated Gamma, whose `Distributions` methods call a
    # CDF that is not differentiable.
    for (name, hook) in (
            "cdf_ad_safe" => cdf_ad_safe, "ccdf_ad_safe" => ccdf_ad_safe,
            "logcdf_ad_safe" => logcdf_ad_safe,
            "logccdf_ad_safe" => logccdf_ad_safe,
        )
        _push_fd!(
            "$name truncated Gamma",
            (θ, o) -> sum(
                x -> hook(
                    truncated_ad_safe(Gamma(θ[1], θ[2]); upper = 12.0), x
                ),
                o
            ),
            [2.5, 2.0], (Constant(obs_trunc),)
        )
    end
    # Bounds far in a tail, where the masses `Truncated` stores round to 1.
    for (name, hook) in (
            "cdf_ad_safe" => cdf_ad_safe, "ccdf_ad_safe" => ccdf_ad_safe,
            "logcdf_ad_safe" => logcdf_ad_safe,
            "logccdf_ad_safe" => logccdf_ad_safe,
        )
        for (where, lower, upper, x) in (
                ("far upper bound", nothing, 200.0, 3.0),
                ("near a far upper bound", nothing, 152.0, 150.0),
                ("far lower bound", 150.0, nothing, 151.0),
            )
            _push_fd!(
                "$name truncated Gamma $where",
                (θ, o) -> sum(
                    y -> hook(
                        truncated_ad_safe(Gamma(θ[1], θ[2]), lower, upper), y
                    ),
                    o
                ),
                [2.5, 2.0], (Constant([x]),)
            )
        end
    end
    # Each count CDF through its Gamma or Beta equivalent, in the parameter.
    counts = (
        ("Poisson", θ -> Poisson(θ[1]), [3.0]),
        ("NegativeBinomial", θ -> NegativeBinomial(θ[1], θ[2]), [2.5, 0.4]),
        ("Binomial", θ -> Binomial(12, θ[1]), [0.3]),
    )
    for (law, make, θ₀) in counts, (name, hook) in (
                "cdf_ad_safe" => cdf_ad_safe, "ccdf_ad_safe" => ccdf_ad_safe,
                "logcdf_ad_safe" => logcdf_ad_safe,
                "logccdf_ad_safe" => logccdf_ad_safe,
            )
        _push_fd!(
            "$name $law",
            (θ, o) -> sum(x -> hook(make(θ), x), o),
            θ₀, (Constant(obs_trunc),)
        )
    end

    # Constant counts, so the support is a mixed `(Int, Float64)` tuple.
    for (law, make, θ₀) in counts
        _push_fd!(
            "logpdf_ad_safe $law",
            (θ, o) -> sum(x -> logpdf_ad_safe(make(θ), x), o),
            θ₀, (Constant([1.0, 2.0, 5.0]),)
        )
    end

    # The Gamma survival where the CDF rounds to 1.
    _push_fd!(
        "ccdf_ad_safe Gamma upper tail",
        (θ, o) -> sum(x -> log(ccdf_ad_safe(Gamma(θ[1], θ[2]), x)), o),
        [2.0, 1.0], (Constant([45.0, 60.0]),)
    )

    # Truncated counts, which need the count hooks under the truncated ones.
    # The points lie inside the bounds, where every hook is finite.
    for (law, make, θ₀) in counts, (name, hook) in (
                "cdf_ad_safe" => cdf_ad_safe, "ccdf_ad_safe" => ccdf_ad_safe,
                "logcdf_ad_safe" => logcdf_ad_safe,
                "logccdf_ad_safe" => logccdf_ad_safe,
            )
        _push_fd!(
            "$name truncated $law",
            (θ, o) -> sum(
                x -> hook(truncated_ad_safe(make(θ), 1.0, 8.0), x), o
            ),
            θ₀, (Constant(obs_trunc[2:end]),)
        )
    end

    _push_fd!(
        "truncated_ad_safe Gamma parameters with an upper bound only",
        (θ, o) -> sum(
            x -> logpdf(truncated_ad_safe(Gamma(θ[1], θ[2]), nothing, 10.0), x),
            o
        ),
        [2.0, 1.5], (Constant(obs_trunc),)
    )
    _push_fd!(
        "truncated_ad_safe Gamma parameters with a lower bound only",
        (θ, o) -> sum(
            x -> logpdf(truncated_ad_safe(Gamma(θ[1], θ[2]), 0.5, nothing), x),
            o
        ),
        [2.0, 1.5], (Constant(obs_trunc),)
    )
    _push_fd!(
        "truncated_ad_safe Exponential edge lower and kept upper",
        (θ, o) -> sum(
            x -> logpdf(
                truncated_ad_safe(Exponential(θ[1]); lower = 0.0, upper = 6.0),
                x
            ),
            o
        ),
        [2.0], (Constant(obs_trunc),)
    )

    for (name, g) in (
            "identity" => identity, "float" => float, "times one" => _times_one,
        )
        _push!(
            "map_params $name two-family mixture", _RebuiltMixture(g),
            [2.0, 1.5], (Constant(collect(0.5:0.5:6.0)),)
        )
    end

    # A number times or divided into an integer range. Base builds the range
    # from fractions where the number is a simple one, such as these, and only
    # then is Enzyme wrong. A value such as 0.0512345678912 passes without the
    # rules, so it would test nothing.
    for (name, f, θ₀) in (
            ("broadcast times", θ -> sum(abs2, θ[1] .* (1:20)), [0.05]),
            ("times", θ -> sum(abs2, θ[1] * (1:20)), [0.05]),
            ("broadcast divides", θ -> sum(abs2, (1:20) ./ θ[1]), [3.0]),
        )
        _push!("integer range $name a number", f, θ₀, ())
    end

    return out
end

end # module ADFixtures
