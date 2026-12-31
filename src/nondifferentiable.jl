# A user-facing, deliberate opt-out from differentiation. It applies the
# tape-strip discipline of `primal` to an arbitrary user-supplied function,
# so a caller does not thread `primal` through their own code by hand.

@doc """
A callable wrapper holding a function out of differentiation.

`_NonDifferentiable(f)` (built via [`nondifferentiable`](@ref); use that, not
this type, as the public entry point) strips every argument to its primal
via [`primal`](@ref) before calling `f`, and also strips `f`'s RESULT the
same way, so the call contributes no derivative on any supported backend
regardless of what `f` itself does internally — see [`nondifferentiable`](@ref)
for the full contract.
"""
struct _NonDifferentiable{F, A}
    f::F
    accept::A
end

function (nd::_NonDifferentiable)(args...)
    _holds_tape((nd.f, args)) && return _held_on_tape(nd.f, nd.accept, args)
    return primal(nd.f(map(primal, args)...))
end

# The ReverseDiff extension adds a more specific method.
_held_on_tape(args...) = error("a ReverseDiff value without ReverseDiff loaded")

@doc """
Hold a function out of differentiation: a deliberate, user-facing opt-out.

`nondifferentiable(f)` returns a callable that strips every argument to its
primal via [`primal`](@ref), calls `f` on the stripped arguments, and strips
the RESULT the same way — so the call contributes exactly zero derivative on
every supported backend (ForwardDiff, ReverseDiff, Enzyme, Mooncake,
ChainRulesCore-consuming backends), regardless of what `f` computes
internally. This generalises the discipline [`primal`](@ref) already applies
to itself (the per-backend `@non_differentiable`/`inactive`/`@zero_derivative`
rules) to an arbitrary function the caller names, written once here rather
than threaded by hand through downstream code.

Because differentiation stays the norm and this is an explicit opt-out, every
argument AND `f`'s result must be something [`primal`](@ref) can strip — a
`Real`, a `Tuple` or `AbstractArray` of such (nested to any depth), or a type a
`primal` method already covers. Anything else raises a `MethodError` naming the
missing `primal` method, a loud failure rather than a silently wrong
derivative; add a `primal` method for that type (the same pattern
[`primal_distribution`](@ref) follows for a distribution's parameters) to cover
it. A STRUCT's constructor is itself callable, so wrapping it the same way —
`nondifferentiable(QuadratureGrid)` — holds construction out of
differentiation too, once the struct's own type has a `primal` method (there
is deliberately no generic reflection-based `primal` fallback for an
arbitrary struct: `isstructtype` is `true` for `Dict`, `Module` and every
concrete function type — a closure, or `typeof(sin)` — as well as a user's
own type, so a blanket fallback over every struct type would silently
mishandle values this package was never asked to touch).

CAUTION — a captured value, not just an explicit argument, is also held
constant: if `f` is a closure over a live differentiated value (rather than
receiving it as an argument), that captured contribution is silently
dropped too, consistently across every backend (confirmed directly: a
closure capturing a component of the vector being differentiated reports
the SAME reduced gradient under ForwardDiff, ReverseDiff, Enzyme, and
Mooncake alike). This is the correct, deliberate consequence of "everything
in this call is a constant" — never close over a value you still want
differentiated.

A compiled ReverseDiff tape is replayed at new values. A float, an array of
floats, or those in a tuple, is then worked out again, still with no
derivative, whether the values `f` reads are arguments or captured. Anything
else, such as a count or a flag that picks a branch, is fixed in the tape. A
replay that gives a new one throws an `ArgumentError`, unless
`accept(recorded, new)` is `true`, when the recorded one is kept. For a count
that only sizes a buffer, `accept = >=` lets it get smaller.

# Arguments
- `f`: the function (or callable, including a struct's own constructor) to
  hold out of differentiation.

# Keyword Arguments
- `accept`: whether a replay may keep the recorded count or flag, given the
  new one.

# Examples
```jldoctest
julia> using EpiAwareADTools: nondifferentiable

julia> window_midpoint(lo, hi) = (lo + hi) / 2;

julia> frozen_midpoint = nondifferentiable(window_midpoint);

julia> frozen_midpoint(0.0, 1.0)
0.5

julia> lags = nondifferentiable(x -> ceil(Int, x); accept = >=);

julia> lags(2.4)
3
```
"""
nondifferentiable(f; accept = isequal) = _NonDifferentiable(f, accept)
