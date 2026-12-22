# [ForwardDiff + Mooncake extension](@id ext-mooncake-forward-diff)

`EpiAwareADToolsMooncakeForwardDiffExt` loads when `ForwardDiff` and `Mooncake` are both loaded alongside `EpiAwareADTools`.
It gives `forward_differentiated` a Mooncake reverse rule.

The rule works out `f` and its Jacobian in the law's parameters in one `ForwardDiff` pass, and pulls the cotangent back through it.
It applies to a law whose parameters are scalars, with up to three arguments that are numbers, `nothing` or integer arrays.
A float array argument, a law with array parameters and a function with captured values are differentiated by Mooncake as usual.
So pass days or other indices as integers or a range.
