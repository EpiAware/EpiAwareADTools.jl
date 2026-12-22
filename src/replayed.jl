# A compiled ReverseDiff tape keeps the branches taken where it was recorded.
# A function that picks a tail or a series from its values is called through
# `_replayed`, which the ReverseDiff extension records as one node, so the
# choice is made again on every replay.
_replayed(f::F, args...) where {F} = f(args...)

# Whether `x` is a number on a ReverseDiff tape.
_is_taped(x) = false

# `f(v, p...)` for `v > 0` and the constant `below` otherwise, with the side
# chosen again on every replay.
function _on_support(f::F, below, v::Real, p::Vararg{Real, N}) where {F, N}
    function call(x, q...)
        x <= 0 && return oftype(float(+(x, q...)), below)
        return f(x, q...)
    end
    return _replayed(call, v, p...)
end
