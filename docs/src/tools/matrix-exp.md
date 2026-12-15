# [Matrix exponential: `matrix_exp`](@id matrix-exp)

## The problem

`LinearAlgebra.exp` has no method for ForwardDiff duals or ReverseDiff tracked values.
Differentiating a scaling-and-squaring implementation by tracing is also fragile.
Its squaring count and its convergence test depend on the values, so a compiled ReverseDiff tape and the other reverse-mode backends fail or crawl on it.

## The fix

`matrix_exp(A)` is `exp(A)` by scaling and squaring with a Taylor inner series, written with plain `*` and `+`.
The series runs to its full 30 terms on the scaled matrix.
Stopping on an absolute tolerance would truncate small entries, such as a density at a short time.

The derivative rules differentiate the exponential itself.
They use the Fréchet derivative, the upper-right block of `exp([A E; 0 A])`, and never touch the scaling loop.
The adjoint is the same routine at `A'`, so one function gives the forward and the reverse rule.
Rules exist for ChainRulesCore, Enzyme (forward, batched forward and reverse), Mooncake and ReverseDiff, and ForwardDiff differentiates the series directly.

```@example matrix-exp
using EpiAwareADTools, ForwardDiff

A = [-1.2 0.7; 0.3 -0.9]
ForwardDiff.gradient(v -> sum(matrix_exp(reshape(v, 2, 2))), vec(A))
```

`matrix_expm1(A)` is `exp(A) - I` without the cancellation of subtracting the identity, which keeps the left tail of a phase-type CDF accurate.
It has the same derivative as `matrix_exp`.
Only `matrix_exp` is exported.
`matrix_expm1` and `matrix_exp_frechet` are called as `EpiAwareADTools.matrix_expm1` and `EpiAwareADTools.matrix_exp_frechet`.

```@docs
matrix_exp
EpiAwareADTools.matrix_expm1
EpiAwareADTools.matrix_exp_frechet
```

## Upstream target

The family exists because `LinearAlgebra.exp` does not differentiate under ForwardDiff or ReverseDiff.
It is deleted once a matrix exponential with those methods and the Fréchet rules ships upstream.
