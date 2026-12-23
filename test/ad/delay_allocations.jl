@testitem "the Enzyme gradient of a delay model does not allocate" tags = [
    :ad, :enzyme_reverse,
] begin
    using EpiAwareADTools, Distributions, Enzyme

    function loglik(p, rows)
        lp = zero(eltype(p))
        for (y, D) in rows
            d = truncated_ad_safe(LogNormal(p[1], p[2]); upper = D)
            lp += log(cdf_ad_safe(d, y + 1) - cdf_ad_safe(d, y))
        end
        return lp
    end
    function gradient!(dp, p, rows)
        fill!(dp, 0)
        autodiff(Reverse, Const(loglik), Active, Duplicated(p, dp), Const(rows))
        return nothing
    end

    rows = [(Float64(i % 7), Float64(8 + i % 40)) for i in 1:100]
    p, dp = [1.3, 0.55], zeros(2)
    gradient!(dp, p, rows)
    @test (@allocated gradient!(dp, p, rows)) == 0
    @test all(isfinite, dp) && !iszero(dp)
end
