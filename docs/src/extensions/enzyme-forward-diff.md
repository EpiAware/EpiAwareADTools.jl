# [Enzyme + ForwardDiff extension](@id ext-enzyme-forward-diff)

`EpiAwareADToolsEnzymeForwardDiffExt` loads when `Enzyme` and `ForwardDiff` are both loaded alongside `EpiAwareADTools`.
It gives `forward_differentiated` an Enzyme reverse rule.

The rule works out `f` and its Jacobian in the law's parameters in one `ForwardDiff` pass, and pulls the cotangent back through it.
It applies to a law whose parameters are scalars.
A law with array parameters, such as a mixture, and a function with captured values are differentiated by Enzyme as usual.
Forward mode is unchanged.
