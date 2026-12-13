"""
    EpiAwareADTools

The EpiAware org's shared home for automatic-differentiation safety machinery
and AD workarounds. Every entry is a fix hosted here while the real fix is
pursued upstream, so each is documented with the upstream package or issue it
stands in for and deleted once that lands.

Five families make up the current surface. The tape-strip pair [`primal`](@ref)
and [`primal_distribution`](@ref) reduce an AD-wrapped scalar or distribution to
its underlying primal, keeping a non-differentiable hyperparameter (an
integration window, a clamp location) off the AD path. The AD-safe evaluation
hooks [`cdf_ad_safe`](@ref), [`logcdf_ad_safe`](@ref), [`ccdf_ad_safe`](@ref),
[`logccdf_ad_safe`](@ref), [`pdf_ad_safe`](@ref), and [`quantile_ad_safe`](@ref)
are extension points a wrapper package overloads for its own component types;
their `Gamma` methods route through an analytic gamma-CDF derivative that stands
in for the differentiability `SpecialFunctions.gamma_inc` leaves unimplemented,
and their `Beta` methods do the same for `SpecialFunctions.beta_inc`'s missing
shape-parameter derivatives. The scalar Gamma CDF they share is public as
[`gamma_cdf_ad_safe`](@ref). Derived incomplete-Gamma and incomplete-Beta
families (`Erlang`, `InverseGamma`, `Chi`, `Chisq`, `BetaPrime`, `FDist`),
`TDist`, `Distributions.AffineDistribution`, and `UnivariateMixture` compose
over that same machinery, with [`quantile_ad_safe`](@ref) recovering exact
first- and second-order AD derivatives via two log/CDF Newton implicit-function
steps from a `nondifferentiable` primal quantile.
[`nondifferentiable`](@ref) generalises
`primal`'s own discipline to an arbitrary user-supplied function: a
deliberate, user-facing opt-out from differentiation, never a hidden default.
[`logsumexp_stream`](@ref) is the shared
streaming log-sum-exp accumulator for an infinite series over an unbounded
discrete support, stopping only after a run of consecutive terms has left
the total unchanged rather than at the first negligible term. The
reparameterisation-trick pair [`fixed_draw`](@ref) and [`ad_eltype`](@ref)
is the mirror image of the tape-strip pair: [`fixed_draw`](@ref) pins a
random draw as a constant realisation the parameters vary against, and
[`ad_eltype`](@ref) resolves the type a parameter-dependent accumulator
combined with such a draw should be seeded at, so its derivative is not
silently severed.

Per-backend behaviour (ForwardDiff, ReverseDiff, Enzyme, Mooncake,
ChainRulesCore) is supplied by package extensions loaded when each backend is
present.

# Examples
```jldoctest
julia> using EpiAwareADTools, Distributions

julia> round(cdf_ad_safe(Gamma(2.0, 1.0), 3.0); digits = 6)
0.800852

julia> primal(3.0)
3.0
```
"""
module EpiAwareADTools

# Functions whose AD-safe companions wrap them, and the distribution
# introspection the tape-strip and gamma methods need. All module-scope
# using/import live in this file (kit #105); the extensions import the
# package's own internals from here.
using Distributions: Distributions, Gamma, Beta,
    LogNormal, Weibull, TDist, Skellam, Erlang, InverseGamma, Chi, Chisq,
    BetaPrime, FDist, LocationScale, Continuous, Truncated,
    UnivariateMixture, MixtureModel, Categorical, components, probs, params,
    partype, shape, scale, pdf, logpdf, cdf, logcdf, ccdf, logccdf, quantile,
    truncated, censored

using SpecialFunctions: gamma_inc, loggamma, digamma, beta_inc, logbeta

# DocStringExtensions symbols for the @template conventions registered by
# src/docstrings.jl.
using DocStringExtensions: @template, DOCSTRING, EXPORTS, IMPORTS, TYPEDEF,
    TYPEDFIELDS, TYPEDSIGNATURES

# Register the standard EpiAware docstring conventions before any docstrings
# are defined (see src/docstrings.jl).
include("docstrings.jl")

# The tape-strip pair, the AD-safe evaluation hooks, and the user-facing
# differentiation opt-out are the sanctioned public surface downstream
# packages build on.
export primal, primal_distribution
export cdf_ad_safe, logcdf_ad_safe, ccdf_ad_safe, logccdf_ad_safe, pdf_ad_safe,
    quantile_ad_safe
export nondifferentiable
export logsumexp_stream
export fixed_draw, ad_eltype
# The AD-safe scalar Gamma CDF `P(k, x/θ)`, public so downstream packages stop
# reaching into internals (CensoredDistributions).
export gamma_cdf_ad_safe
export cdf_bracket_quantile
# Shared generic-function vocabulary, so wrapper packages add methods to one
# function instead of each defining their own (which clash when co-loaded).
export occurrence_probability, get_dist, get_dist_recursive

# Tape-strip helpers: reduce an AD-wrapped scalar/distribution to its primal.
include("primal.jl")
# Gamma-CDF analytic derivative machinery: the series shape partial, the
# public AD-safe `gamma_cdf_ad_safe`, and the (internal) shared
# value-and-partials helper the per-backend extensions consume.
include("gamma_ad.jl")
# Beta-CDF analytic derivative machinery (internal): the continued-fraction
# shape partials, the AD-safe `_beta_cdf`, and the shared value-and-partials
# helper the per-backend extensions consume.
include("beta_ad.jl")
# Student-t CDF machinery (internal): `_t_cdf` and its log/survival
# companions, composed over `_beta_cdf` so they inherit its per-backend rules
# rather than carrying their own.
include("t_ad.jl")
# Skellam CDF machinery (internal): `_skellam_cdf` and exact Poisson
# telescoping parameter partials across backends.
include("skellam_ad.jl")
# The AD-safe evaluation hooks wrapping cdf/logcdf/ccdf/logccdf/pdf.
include("ad_safe.jl")
# The cdf-bracketing quantile for components without a usable `quantile`.
include("cdf_bracket_quantile.jl")
# Shared generic stubs with trivial fallbacks.
include("vocabulary.jl")
# The user-facing differentiation opt-out: NonDifferentiable/nondifferentiable.
include("nondifferentiable.jl")
# The streaming log-sum-exp accumulator over an unbounded discrete support.
include("logsumexp_stream.jl")
# The reparameterisation-trick pair: fixed_draw/ad_eltype.
include("reparameterise.jl")

end # module EpiAwareADTools
