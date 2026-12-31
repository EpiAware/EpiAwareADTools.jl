# Rules for functions of other packages that Enzyme differentiates wrongly with
# no error. Each can go once upstream gets it right.

# `LogExpFunctions.xlog1py(x, y)`, which the `Beta` and `Kumaraswamy` densities
# call. Enzyme follows its `iszero(x)` branch and returns zero for the partial
# in `x` at zero, and returns 1.5 rather than 0.81 for the partial in `β` of a
# `Beta(2, 1)` density at 0.5. It can go once Enzyme has a rule for it, as it
# has for `xlogy`.
EnzymeRules.@easy_rule(
    xlog1py(x::_Plain, y::_Plain),
    (log1p(y), iszero(x) ? zero(x / (1 + y)) : x / (1 + y))
)

# Rule for `SpecialFunctions.gamma_inc`, which the stock `Gamma` CDFs call.
# Enzyme differentiating its series and continued fraction gives a zero shape
# derivative above the mean, with no error. `Q = 1 - P`, and `ind` only picks
# the accuracy. It can go once `SpecialFunctions` has a shape derivative.
EnzymeRules.@easy_rule(
    gamma_inc(a::_Plain, x::_Plain, ind::Integer),
    @setup(
        _vp = _gamma_cdf_value_and_partials(a, one(a), x),
        da = _vp[2],
        dx = _vp[4],
    ),
    (da, dx, @Constant),
    (-da, -dx, @Constant)
)

# Rule for `SpecialFunctions.gamma`, derivative `d/dx Γ(x) = Γ(x) ψ(x)` (`Ω`
# binds to the primal `Γ(x)`). `gamma` calls libm's `tgamma`, whose derivative
# in Enzyme needs a `digamma` symbol that is only there when `loggamma` is
# compiled alongside. Without it Enzyme stops with "Failed to materialize
# symbols".
EnzymeRules.@easy_rule(gamma(x::_Plain), (Ω * digamma(x),))
