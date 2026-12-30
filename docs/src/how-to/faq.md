# [Frequently asked questions](@id faq)

This page answers common questions about EpiAwareADTools.jl.
If your question is not answered here, open a discussion on the [GitHub repository](https://github.com/EpiAware/EpiAwareADTools.jl).

## What is this package for?

It is the EpiAware org's shared home for automatic-differentiation safety machinery.
Rather than each modelling package carrying its own copy of the same AD workaround, the workarounds live here once, each with a documented upstream target and a deletion condition.
See [Charter and status](@ref charter) for the full list and the plan to retire each entry.

## When should I use `cdf_ad_safe` rather than `cdf`?

Use it whenever you evaluate a `Gamma` CDF (or a log-CDF, survival, or density) inside a differentiable computation.
The stock `cdf(::Gamma)` routes through `SpecialFunctions.gamma_inc`, which has no derivative in the shape parameter, so a gradient in the shape errors.
`cdf_ad_safe` routes `Gamma` through an analytic derivative instead:

```@example faq
using EpiAwareADTools, Distributions, ForwardDiff

ForwardDiff.gradient(θ -> cdf_ad_safe(Gamma(θ[1], θ[2]), 3.0), [2.0, 1.0])
```

For any other distribution the hook falls straight through to the stock `Distributions` function, so it is always safe to reach for.

## Why does a compiled ReverseDiff tape give a wrong value for a censored or truncated law?

A compiled tape keeps the branches taken where it was recorded.
`Distributions` picks a formula by value for a censored law at a bound, and for the mass of a truncated law, so a replay elsewhere can give `-Inf` or `NaN`.
`logpdf_ad_safe` and `truncated_ad_safe` choose again on every replay, so use them in place of `logpdf` and `truncated`:

```@example faq
using ReverseDiff

f(t) = logpdf_ad_safe(
    censored(Normal(t[1], t[2]); lower = 0.0, upper = 2.5), 2.5
)
tape = ReverseDiff.compile(ReverseDiff.GradientTape(f, [2.5, 1.0]))
ReverseDiff.gradient!(zeros(2), tape, [0.1, 0.1])
```

## Which backends are supported?

ForwardDiff, ReverseDiff, Enzyme (forward and reverse), and Mooncake (forward and reverse), plus ChainRulesCore for packages that consume its rules.
Each backend's derivative rule ships as a package extension loaded when the backend is present.
The per-backend badges in the [README](https://github.com/EpiAware/EpiAwareADTools.jl#readme) track their status on every CI run.

## Can I run chains on threads with Enzyme?

On Julia 1.12 parallel chains with Enzyme can crash, so use Julia 1.13 or Mooncake there.

## Why does Julia crash during a long fit with Enzyme forward?

In a long fit, Enzyme's forward mode can crash Julia when the model builds small arrays, such as `[a, b, c]` or a `vcat` of numbers.
Its values are right until then.
Fit with Enzyme reverse or Mooncake.

## Why does Julia 1.13 segfault on a sum over an index with Enzyme reverse?

On Julia 1.13, Enzyme reverse can segfault on `sum(i -> ..., eachindex(W))` where the summed function reads a `const` global array `W`.
Write it as a loop, or as a broadcast such as `sum(W .* s .^ 2)`.

## Why is the Hessian of a `Skellam` density wrong with Enzyme reverse over ForwardDiff?

Enzyme reverse over ForwardDiff gives a wrong second derivative of the `Skellam` density, with no error.
Use ForwardDiff for that Hessian.

## [Why is my Enzyme gradient wrong after copying data?](@id enzyme-copied-rows)

Enzyme can return a wrong gradient, with no error, when a model copies an array whose elements hold a decimal beside anything else, such as a whole number, a date, a name or a `missing`.
`copy`, `sort`, `vcat`, `append!`, `table[:]`, `table[2:end]` and `Vector(table)` all do it, and so can `collect`.
Forward and reverse mode can both be wrong.
The array does not have to hold a value being differentiated, as copying data beside one is enough.

Read the array where it is, without copying it, or keep each column as its own `Vector{Float64}`:

```@example enzyme-copied-rows
using Enzyme

se = [0.1i for i in 1:100]
scaled(x, se) = sum(x[1] .* copy(se))

collect(Enzyme.gradient(Forward, Const(scaled), [0.5], Const(se))[1])
```

```@example enzyme-copied-rows
# The page is rebuilt with each release, so check the safe forms. # hide
rows = [(; day = i, se = 0.1i) for i in 1:100] # hide
function read_rows(x, rows) # hide
    total = 0.0 # hide
    for row in rows # hide
        total += x[1] * row.se # hide
    end # hide
    return total # hide
end # hide
for mode in (Forward, Reverse) # hide
    for (f, data) in ((scaled, se), (read_rows, rows)) # hide
        g = Enzyme.gradient(mode, Const(f), [0.5], Const(data))[1] # hide
        @assert collect(g) ≈ [sum(se)] # hide
    end # hide
end # hide
nothing # hide
```

## [Why is my Enzyme gradient wrong with missing values?](@id enzyme-missing)

Enzyme can return a wrong gradient, with no error, when a model copies an array whose element type includes `Missing`.
Forward and reverse mode are both affected.
The array does not have to hold a `missing`, as the element type is enough.
`copy`, `copyto!`, `vcat`, `d[:]`, `filter`, and `collect` or a comprehension over `skipmissing` all copy.
Filling a new array of that type from one, inside the model, can be wrong too, as can summing over `skipmissing`.

Using `coalesce` or a loop on the copy does not make it safe.

Replace the missing values before differentiating, so the model only sees a `Vector{Float64}`, and keep a mask of the observed entries.
Copies of that vector are right.

```@example enzyme-missing
using Enzyme

data = [1.0, missing, 3.0]
observed = .!ismissing.(data)
filled = coalesce.(data, 0.0)

loss(x, filled, observed) = x[1] * sum(filled[observed])

collect(Enzyme.gradient(
    Forward, Const(loss), [2.0], Const(filled), Const(observed))[1])
```

```@example enzyme-missing
# The page is rebuilt with each release, so check the safe form. # hide
for mode in (Forward, Reverse) # hide
    g = Enzyme.gradient( # hide
        mode, Const(loss), [2.0], Const(filled), Const(observed))[1] # hide
    @assert collect(g) ≈ [4.0] # hide
end # hide
nothing # hide
```

## [Why is my Enzyme forward gradient wrong for a mixture?](@id enzyme-union-mixture)

Enzyme forward can return a wrong gradient, with no error, for a `MixtureModel` whose components are put in a `Union` vector inside the model.

- On Julia 1.13, a typed literal such as `Union{typeof(a), typeof(b)}[a, b]`, or filling such a vector by index.
- On Julia 1.12 and 1.13, `collect` of a tuple into that type.

Write the components as a plain literal, `[a, b]`, or use reverse mode, which is right.

```@example enzyme-union-mixture
using Distributions, Enzyme

loss(m) = logpdf(MixtureModel([Normal(m, 1.0), Logistic(m, 1.0)]), 0.3)

Enzyme.gradient(Enzyme.set_runtime_activity(Enzyme.Forward), loss, 0.7)
```

```@example enzyme-union-mixture
# The page is rebuilt with each release, so check the safe forms. # hide
h = 1.0e-6 # hide
right = (loss(0.7 + h) - loss(0.7 - h)) / 2h # hide
for mode in (Enzyme.Forward, Enzyme.Reverse) # hide
    g = Enzyme.gradient(Enzyme.set_runtime_activity(mode), loss, 0.7) # hide
    @assert isapprox(only(g), right; rtol = 1.0e-5) # hide
end # hide
nothing # hide
```

## [Why does Enzyme forward raise an error with a global array?](@id enzyme-globals)

Enzyme forward raises `EnzymeRuntimeActivityError` where a model reads an ordinary global array.
Make the global `const`, or build the function inside another one that takes the array as an argument:

```@example enzyme-globals
using Enzyme

weighted(w) = p -> sum(p[1] .* w) + p[2]

collect(only(Enzyme.gradient(
    Enzyme.Forward, weighted([1.0, 2.0, 3.0]), [1.0, 0.5])))
```

```@example enzyme-globals
# The page is rebuilt with each release, so check the safe form. # hide
g = Enzyme.gradient( # hide
    Enzyme.Forward, weighted([1.0, 2.0, 3.0]), [1.0, 0.5]) # hide
@assert collect(only(g)) ≈ [6.0, 1.0] # hide
nothing # hide
```

## [Why is my Enzyme gradient zero with a scaled integer range?](@id enzyme-ranges)

Without this package loaded, Enzyme gives a zero gradient, with no error, for a fitted number times or divided into an integer range, such as `r .* (1:40)`.
The value matters.
It happens where the number is a simple fraction, such as 0.05 or 1.2, because Base then builds the range from integers.
It does not at 0.0512345678912, so check with a simple fraction, or an awkward value will pass.
`range(start, stop; length)` also has a wrong gradient in `start`.
EpiAwareADTools has a rule for each, so loading it is enough:

```@example faq
using EpiAwareADTools, Enzyme

total(r) = sum(abs2, collect(r[1] .* (1:40)))
Enzyme.gradient(Enzyme.Reverse, total, [0.05])
```

Without the package, write the days as a vector, as in `r .* collect(1:40)`.

## [Why does Enzyme stop on a sum of a float range, or on adding two?](@id enzyme-float-ranges)

Enzyme stops with `EnzymeNoDerivativeError`, in forward and reverse mode, on two things a fitted float range can do.
Both happen without EpiAwareADTools loaded.

- Adding two float ranges, such as `a .* (1:6) .+ (1:6) ./ b`, even where nothing is summed.
- `sum` over one float range, such as `sum(a .* (1:6) .+ 1.0)` or `sum(range(a, b; length = 6))`.

Indexing the range and `sum(abs2, r)` are right.
`collect` the range to do either of the two:

```@example enzyme-float-ranges
using EpiAwareADTools, Enzyme

trend(x) = collect(x[1] .* (1:6)) .+ collect((1:6) ./ x[2])
total(x) = sum(trend(x))

collect(Enzyme.gradient(Forward, Const(total), [0.5, 2.0])[1])
```

```@example enzyme-float-ranges
# The page is rebuilt with each release, so check the safe form. # hide
for mode in (Forward, Reverse) # hide
    g = Enzyme.gradient(mode, Const(total), [0.5, 2.0])[1] # hide
    @assert collect(g) ≈ [21.0, -5.25] # hide
end # hide
nothing # hide
```

## Why does my hand calculation disagree with a package that works in logs?

Check the hand calculation first.
Where a chance is too small to hold, subtracting two nearly equal numbers loses every digit, while a sum in logs keeps them.

```@example faq-logs
using Distributions

d = Gamma(2.0, 1.0)
log(1 - cdf(d, 50.0)), logccdf(d, 50.0)
```

Compare in logs, or in `BigFloat`, before treating a difference as a fault.

```@example faq-logs
@assert log(1 - cdf(d, 50.0)) == -Inf # hide
@assert logccdf(d, 50.0) ≈ log(51) - 50 # hide
nothing # hide
```

## Why is my gradient `NaN` for a law truncated below its start?

A lower bound below the start of a law, such as `lower = 0` for a shifted delay, makes `Distributions` take the log CDF where it is `-Inf`.
`truncated` then gives `NaN` gradients on ForwardDiff, ReverseDiff and Enzyme forward, though the value is right.
`truncated_ad_safe` takes the same arguments and gives the gradient:

```@example faq
using ForwardDiff, Distributions, EpiAwareADTools

stock(θ) = logpdf(truncated(Exponential(θ[1]) + θ[2]; lower = 0.0), 3.0)
safe(θ) = logpdf(
    truncated_ad_safe(Exponential(θ[1]) + θ[2]; lower = 0.0), 3.0
)
x = [2.0, 1.0]
(ForwardDiff.gradient(stock, x), ForwardDiff.gradient(safe, x))
```

## Why is the gradient of my Wren model many times slower than expected?

A `@wren` model that reads a prior or data from a plain global, such as `share = Beta(49.5, 49.5)`, has slow gradients and gives no message.
Declare the global `const`, or pass the value to the model as an argument.

## Why does a list comprehension in my Wren model fail on Enzyme and Mooncake?

A comprehension inside `@wren` that reads a parameter, such as `[a * i for i in 1:n]`, errors on both backends.
Move that line into an ordinary function and call the function from the model.

## Why is my gradient `NaN` in the scale of a shifted or scaled law?

Under Enzyme reverse and ReverseDiff, an infinite `maximum` or `minimum` of `θ * d + c` can give a `NaN` gradient in `θ`, such as inside `convolved`.
Write the law with `affine` from [ModifiedDistributions](https://github.com/EpiAware/ModifiedDistributions.jl) instead.

## What do `primal` and `primal_distribution` do?

They strip an AD wrapper back to its underlying value, so a hyperparameter that should not be differentiated stays off the tape.
`primal` reduces a wrapped scalar; `primal_distribution` rebuilds a distribution from primal parameters:

```@example faq
using EpiAwareADTools, Distributions
using EpiAwareADTools: primal, primal_distribution

primal(3.0), primal_distribution(Gamma(2.0, 1.5))
```

A numeric integration window or a clamp location is a typical use: compute it on primal values so the bound is a non-differentiated constant on every backend.
See [Tape-strip: `primal`](@ref tape-strip) for the backend details.

## Can I add a hook for my own distribution type?

Yes.
The hooks are extension points: add a method of `cdf_ad_safe` (and companions) for your component type in your own package.
The generic fall-through means you only add methods for the types whose stock evaluation is not AD-safe.
See [Adding a workaround](@ref adding-a-tool) for the contract.

## Why does the package exist as a separate package?

So the same fix is not duplicated across ConvolvedDistributions.jl, CensoredDistributions.jl, and other consumers, and so each fix has one documented owner.
When an upstream fix lands, the matching entry is removed here rather than left to rot in several places.

## How do I cite EpiAwareADTools?

See the citation section of the [README](https://github.com/EpiAware/EpiAwareADTools.jl#supporting-and-citing).

## I want to contribute to development

See the [Contributing guide](@ref developer-contributing) and [Developer FAQ](@ref developer-faq) for development-specific questions and guidelines.

## Getting help

Still have questions?

- **Usage questions**: the [Julia Discourse](https://discourse.julialang.org/)
  (the SciML or usage categories) or the
  [epinowcast community forum](https://community.epinowcast.org), our home
  for epidemiological modelling questions
- **Bug reports and feature requests**: [GitHub Issues](https://github.com/EpiAware/EpiAwareADTools.jl/issues)
