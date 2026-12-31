# A differentiable streaming log-sum-exp accumulator over an unbounded
# discrete support. It stops only after a run of consecutive terms has left
# the running total unchanged, rather than at the first negligible term.
#
# The body is plain generic Julia control flow, so every supported AD backend
# differentiates straight through it with no rule of its own. It holds no
# `@warn`/`@info`: those macros lower to try/catch, which breaks Mooncake's
# whole-function IR transform even on an unreached branch. Non-convergence is
# signalled by `error` (a plain `throw`, safe on every backend) or, with
# `strict = false`, by the returned `converged = false` field.

# The total has not moved over the run of stable terms that stopped the sum.
# A replay of a compiled tape keeps the recorded number of terms, so this is
# where one that is no longer enough shows.
function _settled(before, value, slack)
    (value == before || abs(value - before) <= slack) && return value
    return _not_settled()
end

@noinline function _not_settled()
    error(
        "logsumexp_stream: the replayed tape keeps the recorded number of " *
            "terms, and the sum has not settled in them. Record the tape " *
            "again."
    )
end

@doc """
A differentiable streaming log-sum-exp accumulator over an unbounded
discrete support.

`logsumexp_stream(log_term)` computes `log(Σ_{k≥0} exp(log_term(k)))`
without materialising the full term sequence: it adds each `log_term(k)` to the
running total in log space as it arrives, for `k = 0, 1, 2, …`. It stops
only once the running total has been unchanged within `atol` for
`min_stable_terms` CONSECUTIVE further terms — not at the first negligible
term, which would silently truncate a heavy tail that dips low for a term
or two and then recovers. A total that is still `-Inf` does not count as
stable, so a series may start with any number of empty terms. One that is
empty for all `max_terms` terms has the value `-Inf`.

A compiled ReverseDiff tape keeps the number of terms it recorded. Each replay
checks that the total still settles in them, and raises an error to say the
tape should be recorded again if it does not.

This is still a fixed-lookahead rule, not a proof of convergence: a
sequence with a genuine plateau of `min_stable_terms` or more consecutive
negligible terms, followed by a later resurgence, is indistinguishable
from true convergence and will stop early regardless of what comes after.
A caller expecting a distribution with a long flat middle should raise
`min_stable_terms` accordingly.

Returns a `NamedTuple` `(value, terms_used, converged)`: `value` is the
accumulated log-sum (differentiable in whatever `log_term` closes over),
`terms_used` is how many terms were consumed, and `converged` is `true`
unless `max_terms` was reached first. When `max_terms` is reached without
stabilising, the default (`strict = true`) raises a descriptive `error`
rather than silently returning a partial sum; pass `strict = false` to
receive the partial result with `converged = false` instead (the function
itself never logs — a `@warn`/`@info` anywhere in this body would break
Mooncake's whole-function transform even on an unreached branch, so a
caller that wants a warning checks `result.converged` after the call
returns and logs it there).

Every supported AD backend (ForwardDiff, ReverseDiff, Enzyme, Mooncake,
ChainRulesCore) differentiates straight through `value`: the accumulator is
plain generic Julia control flow over whatever real (or AD-wrapped) values
`log_term` returns, calling no non-differentiable primitive, so it needs no
bespoke per-backend rule — the same as a plain `sum(logpdf.(...))` loop.

# Arguments
- `log_term`: a function `k::Int -> Real` returning the log of the `k`-th
  term (`k = 0, 1, 2, …`), possibly carrying a live AD wrapper.

# Keyword Arguments
- `atol`: the per-term change below which a term counts as "stable"
  (default `1e-12`).
- `min_stable_terms`: how many CONSECUTIVE further terms must each leave
  the running total unchanged within `atol` before stopping (default `8`).
- `max_terms`: the hard cap on terms consumed (default `10_000`).
- `strict`: when `true` (default), raise an `error` if `max_terms` is
  reached without stabilising; when `false`, return the partial result
  with `converged = false` instead.

# Examples
```jldoctest
julia> using EpiAwareADTools

julia> result = logsumexp_stream(k -> -Float64(k));

julia> result.value ≈ log(1 / (1 - exp(-1)))
true

julia> result.converged
true
```
"""
function logsumexp_stream(
        log_term; atol::Real = 1.0e-12,
        min_stable_terms::Integer = 8, max_terms::Integer = 10_000,
        strict::Bool = true
    )
    min_stable_terms >= 1 || throw(
        ArgumentError(
            "min_stable_terms must be >= 1, got $min_stable_terms"
        )
    )
    max_terms >= 1 || throw(
        ArgumentError(
            "max_terms must be >= 1, got $max_terms"
        )
    )

    value = float(log_term(0))
    settled = value
    terms_used = 1
    stable_run = 0
    converged = false

    while terms_used < max_terms
        new_value = _logaddexp(value, log_term(terms_used))
        terms_used += 1
        # `new_value == value` first, as `Inf - Inf` is `NaN`.
        stable = primal(new_value) > -Inf &&
            (new_value == value || abs(new_value - value) <= atol)
        stable_run = stable ? stable_run + 1 : 0
        value = new_value
        stable || (settled = value)
        if stable_run >= min_stable_terms
            converged = true
            break
        end
    end
    # A series with no mass in any term has nothing left to settle.
    converged |= primal(value) == -Inf
    if converged
        slack = atol * min_stable_terms
        value = _replayed((a, b) -> _settled(a, b, slack), settled, value)
    end
    if !converged && strict
        error(
            "logsumexp_stream did not stabilise within $max_terms " *
                "term(s): the running total never left $min_stable_terms " *
                "consecutive term(s) unchanged within atol = $atol. The " *
                "partial log-sum-exp at that point was $value. Increase " *
                "max_terms, loosen atol/min_stable_terms, or pass " *
                "strict = false to receive this partial result with " *
                "converged = false instead of an error."
        )
    end

    return (value = value, terms_used = terms_used, converged = converged)
end
