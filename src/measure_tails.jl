# The tails of a Gamma and a Beta, from MeasureBase, which has their values and
# their derivatives for ForwardDiff, Mooncake and Enzyme. It has none for
# ReverseDiff, where `_replayed` makes the call one node.
for (family, D) in ((:gamma, :Gamma), (:beta, :Beta)),
        (name, tail, other, log_tail) in (
            (:cdf, :smf, :csmf, :logsmf), (:ccdf, :csmf, :smf, :logcsmf),
        )

    f, g = Symbol(:_, family, :_, name), Symbol(:_, family, :_log, name)
    value, log_value = Symbol(f, :_value), Symbol(g, :_value)
    @eval begin
        $value(a::Real, b::Real, x::Real) =
            $tail($D(a, b; check_args = false), x)
        # `logsmf` and `logcsmf` always work out both tails, so they are kept for
        # a probability that underflows.
        function $log_value(a::Real, b::Real, x::Real)
            d = $D(a, b; check_args = false)
            p = $tail(d, x)
            _plain(p) > 1.0e-30 || return $log_tail(d, x)
            return _plain(p) < 0.9 ? log(p) : log1p(-$other(d, x))
        end
        $f(a::Real, b::Real, x::Real) = _replayed($value, a, b, x)
        $g(a::Real, b::Real, x::Real) = _replayed($log_value, a, b, x)
    end
end

# Whether `x / θ` overflows, as at an infinite `x` or a scale that has
# underflowed. The law is then all below `x`, and no partial is left.
# `== Inf` rather than `isinf`, which costs Mooncake more.
_beyond_scale(θ::Real, x::Real) = _plain(x) > 0 && _plain(x) / _plain(θ) == Inf
