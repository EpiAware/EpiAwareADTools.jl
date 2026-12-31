# Getting started

`EpiAwareADTools` hosts the EpiAware org's AD-safety machinery. Two families make up the surface: the tape-strip pair [`primal`](/lib/public#EpiAwareADTools.primal)/[`primal_distribution`](/lib/public#EpiAwareADTools.primal_distribution), and the AD-safe evaluation hooks [`cdf_ad_safe`](/lib/public#EpiAwareADTools.cdf_ad_safe) and companions. The [Charter and status](/tools/index#charter) page explains why each entry is here and when it gets deleted. This page is the quickstart.

See [Installation](/tutorials/getting-started/installation#installation) to add the package, then load it:

```julia
using EpiAwareADTools
```

## AD-safe Gamma evaluation

The hooks evaluate a distribution the way `Distributions.jl` does, but the `Gamma` methods stay differentiable in the shape and scale. Load a backend and the matching extension supplies the derivative. The Gamma distribution here comes from [Distributions.jl](https://github.com/JuliaStats/Distributions.jl).

```julia
using EpiAwareADTools, Distributions

d = Gamma(2.0, 1.0)
cdf_ad_safe(d, 3.0), logccdf_ad_safe(d, 3.0)
```

```ansi
(0.8008517265285442, -1.6137056388801094)
```

The gradient of a Gamma CDF in its parameters is available on every supported backend:

The backend in this example is [ForwardDiff.jl](https://github.com/JuliaDiff/ForwardDiff.jl).

```julia
using ForwardDiff

ForwardDiff.gradient(θ -> cdf_ad_safe(Gamma(θ[1], θ[2]), 3.0), [2.0, 1.0])
```

```ansi
2-element Vector{Float64}:
 -0.19742541957920146
 -0.44808361531077556
```

The stock `cdf(::Gamma)` has no shape derivative, so this gradient would otherwise error; see [AD-safe evaluation hooks](/tools/ad-safe-hooks#ad-safe-hooks).

## Stripping an AD wrapper

[`primal`](/lib/public#EpiAwareADTools.primal) reduces an AD-wrapped scalar to its underlying value, and [`primal_distribution`](/lib/public#EpiAwareADTools.primal_distribution) rebuilds a distribution from primal parameters. Use them to keep a non-differentiable hyperparameter off the AD path.

```julia
using EpiAwareADTools: primal, primal_distribution

primal(3.0), primal_distribution(Gamma(2.0, 1.5))
```

```ansi
(3.0, Gamma(2.0, 1.5))
```

See [Tape-strip: `primal`](/tools/tape-strip#tape-strip) for the backend details.

## Learning more
- The [Differentiating a Gamma CDF and quantile](/tutorials/gamma-gradients#gamma-gradients) tutorial runs a Gamma CDF and quantile gradient on every supported backend.

- The [Charter and status](/tools/index#charter) page lists every entry, its upstream target, and its deletion condition.

- The [Public API](/lib/public#public-api) has the full interface.

- Open an issue or start a discussion on the [GitHub repository](https://github.com/EpiAware/EpiAwareADTools.jl).
