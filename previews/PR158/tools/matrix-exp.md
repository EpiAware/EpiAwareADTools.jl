# Matrix exponential: `matrix_exp`

## The problem

`LinearAlgebra.exp` has no method for ForwardDiff duals or ReverseDiff tracked values. Differentiating a scaling-and-squaring implementation by tracing is also fragile. Its squaring count and its convergence test depend on the values, so a compiled ReverseDiff tape and the other reverse-mode backends fail or crawl on it.

## The fix

`matrix_exp(A)` is `exp(A)` by scaling and squaring with a Taylor inner series, written with plain `*` and `+`. The series stops once every entry of the next term is below machine precision relative to the matching entry of the running sum, and never runs past 30 terms on the scaled matrix. Stopping on an absolute tolerance would truncate small entries, such as a density at a short time.

The derivative rules differentiate the exponential itself. They use the Fréchet derivative, the upper-right block of `exp([A E; 0 A])`, and never touch the scaling loop. The adjoint is the same routine at `A'`, so one function gives the forward and the reverse rule. Rules exist for ChainRulesCore, Enzyme reverse, Mooncake and ReverseDiff, and ForwardDiff differentiates the series directly. Enzyme forward differentiates the series directly for `matrix_exp`, which is faster than the Fréchet derivative, and has a rule for `matrix_expm1` only.

```julia
using EpiAwareADTools, ForwardDiff

A = [-1.2 0.7; 0.3 -0.9]
ForwardDiff.gradient(v -> sum(matrix_exp(reshape(v, 2, 2))), vec(A))
```

```ansi
4-element Vector{Float64}:
 0.5097385070031412
 0.6599989849149004
 0.4906603354557738
 0.6367424940974864
```

`matrix_expm1(A)` is `exp(A) - I` without the cancellation of subtracting the identity, which keeps the left tail of a phase-type CDF accurate. It has the same derivative as `matrix_exp`. Only `matrix_exp` is exported. `matrix_expm1` and `matrix_exp_frechet` are called as `EpiAwareADTools.matrix_expm1` and `EpiAwareADTools.matrix_exp_frechet`.

>
> Missing docstring for `matrix_exp`. Check Documenter's build log for details.
>

>
> Missing docstring for `EpiAwareADTools.matrix_expm1`. Check Documenter's build log for details.
>

>
> Missing docstring for `EpiAwareADTools.matrix_exp_frechet`. Check Documenter's build log for details.
>

## Upstream target

The family exists because `LinearAlgebra.exp` does not differentiate under ForwardDiff or ReverseDiff. It is deleted once a matrix exponential with those methods and the Fréchet rules ships upstream.
