# [ForwardDiff + Mooncake extension](@id ext-mooncake-forward-diff)

`EpiAwareADToolsMooncakeForwardDiffExt` loads when `ForwardDiff` and `Mooncake` are both loaded alongside `EpiAwareADTools`.
It gives `forward_differentiated` a Mooncake reverse rule.

The rule works out `f` and its Jacobian in the floating point fields of the law in one `ForwardDiff` pass, and pulls the cotangent back through it.
It applies to a law held in plain bits, with arguments that are numbers, `nothing`, integer arrays or `EpiAwareADTools.Constant`.
An unmarked float array argument, a law with array parameters and a function with captured values are differentiated by Mooncake as usual.
So wrap float data, such as a vector of days, in `Constant`.
