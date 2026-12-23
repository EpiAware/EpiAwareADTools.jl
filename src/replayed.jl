# A compiled ReverseDiff tape keeps the branches taken where it was recorded.
# A function that picks a tail or a series from its values is called through
# `_replayed`, which the ReverseDiff extension records as one node, so the
# choice is made again on every replay.
_replayed(f::F, args...) where {F} = f(args...)

# Whether `x` is a number on a ReverseDiff tape.
_is_taped(x) = false

# `f(v, p...)` for a finite `v`, with the constants `below` and `above` at
# minus and plus infinity.
function _on_line(
        f::F, below, above, v::Real, p::Vararg{Real, N}
    ) where {F, N}
    function call(x, q...)
        isinf(primal(x)) || return f(x, q...)
        return oftype(float(+(q...)), primal(x) < 0 ? below : above)
    end
    return _replayed(call, v, p...)
end

# `f(v, p...)` for a finite `v > 0`, the constant `below` for `v <= 0` and
# `above` at infinity, with the choice made again on every replay. The
# constants carry no derivative, where `f` would often give `Inf` times `0`.
function _on_support(
        f::F, below, above, v::Real, p::Vararg{Real, N}
    ) where {F, N}
    function call(x, q...)
        primal(x) <= 0 && return oftype(float(+(x, q...)), below)
        primal(x) == Inf && return oftype(float(+(q...)), above)
        return f(x, q...)
    end
    return _replayed(call, v, p...)
end
