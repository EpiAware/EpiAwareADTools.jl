@doc raw"""
    track_rrule(f, args...)

Record one call of `f` on a ReverseDiff tape, differentiated by
`ChainRulesCore.rrule(f, args...)`.

Both the value and the derivative are worked out again each time a compiled
tape is replayed.
`ReverseDiff.@grad_from_chainrules` keeps the derivative of the recording, so a
replayed tape returns the gradient at the first point.

Only what happens inside `f` is redone.
A branch that the calling code takes from a tracked value is fixed on the tape
when it is recorded, as for any compiled tape.

Use it in a method of `f` for tracked arguments.
The method exists once `ReverseDiff` is loaded.

# Arguments
- `f`: a function with an `rrule` for the values of `args`.
- `args`: the arguments of `f`, at least one of them tracked by ReverseDiff.

# Examples

```julia
using EpiAwareADTools: track_rrule
using ReverseDiff: TrackedReal

square(x::Real) = x^2
# `ChainRulesCore.rrule(::typeof(square), x)` is defined as usual.
square(x::TrackedReal) = track_rrule(square, x)
```
"""
function track_rrule end
