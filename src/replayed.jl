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

# `f(v, p...)` for a finite `v`, with the constants `below` and `above` at
# minus and plus infinity.
function _on_line(
        f::F, below, above, v::Real, p::Vararg{Real, N}
    ) where {F, N}
    function call(x, q::Vararg{Real, M}) where {M}
        isinf(primal(x)) || return f(x, q...)
        # Two returns, as `below` and `above` may differ in type, and Enzyme
        # cannot analyse the union of the two.
        T = typeof(float(+(q...)))
        primal(x) < 0 && return convert(T, below)::T
        return convert(T, above)::T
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
        # `f` comes before the branch, at `1` off the support, as Enzyme pays
        # for a branch that decides whether to work it out.
        inside = !(primal(x) <= 0) & (primal(x) != Inf)
        y = f(ifelse(inside, x, one(x)), q...)
        inside && return y
        primal(x) <= 0 && return oftype(y, below)
        return oftype(y, above)
    end
    return _replayed(call, v, p...)
end
