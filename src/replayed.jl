# A compiled ReverseDiff tape keeps the branches taken where it was recorded.
# A function that picks a tail or a series from its values is called through
# `_replayed`, which the ReverseDiff extension records as one node, so the
# choice is made again on every replay.

# Every splat here and in the closures below names its length, as Julia does not
# otherwise specialise on arguments it only passes on, and Enzyme is then left
# with a dynamic call.

_replayed(f::F, args::Vararg{Any, N}) where {F, N} = f(args...)

# Whether `x` is a number on a ReverseDiff tape.
_is_taped(x) = false

# The constant off the support. Both are converted and then selected, as Enzyme
# cannot analyse a union of their types, and pays for a second branch.
@inline function _off(::Type{T}, is_below, below, above) where {T}
    return ifelse(is_below, convert(T, below), convert(T, above))::T
end

# `f(v, p...)` for a finite `v`, with the constants `below` and `above` at
# minus and plus infinity.
function _on_line(
        f::F, below, above, v::Real, p::Vararg{Real, N}
    ) where {F, N}
    function call(x, q::Vararg{Real, M}) where {M}
        isinf(_plain(x)) || return f(x, q...)
        T = typeof(float(+(q...)))
        return _off(T, _plain(x) < 0, below, above)
    end
    return _replayed(call, v, p...)
end

# `f(v, p...)` for a finite `v > 0`, the constant `below` for `v <= 0` and
# `above` at infinity, with the choice made again on every replay. The
# constants carry no derivative, where `f` would often give `Inf` times `0`.
function _on_support(
        f::F, below, above, v::Real, p::Vararg{Real, N}
    ) where {F, N}
    function call(x, q::Vararg{Real, M}) where {M}
        _plain(x) <= 0 || _plain(x) == Inf || return f(x, q...)
        T = typeof(float(x + +(q...)))
        return _off(T, _plain(x) <= 0, below, above)
    end
    return _replayed(call, v, p...)
end
