# [Reactant extension](@id ext-reactant)

`EpiAwareADToolsReactantExt` loads when `Reactant` is loaded alongside `EpiAwareADTools`.
It adds a method rather than an AD rule: gradients of a compiled program are Enzyme under Reactant, which differentiates the method itself.

## What it registers

One `psd_sqrt` method for a matrix of traced numbers.
The pivot tests of the ordinary method branch on values, which a traced program cannot do.
This method computes every column and picks each one with `ifelse`, so it takes singular matrices too.

No error can be thrown from a compiled program.
A matrix that is not positive semi-definite, or has an entry that is not finite, gives a matrix of `NaN`.
So can a nearly singular matrix that the ordinary method accepts.

## What fails without it

`psd_sqrt` stops with a `MethodError` when Reactant compiles it.
