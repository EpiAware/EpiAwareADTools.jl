module EpiAwareADToolsEnzymeChainRulesCoreExt

using EpiAwareADTools: psd_sqrt
using ChainRulesCore: ChainRulesCore
using Enzyme: Enzyme

# `psd_sqrt` calls LAPACK's pivoted Cholesky, `pstrf`, which Enzyme cannot
# differentiate. These import the ChainRules `frule` and `rrule` defined in
# `EpiAwareADToolsChainRulesCoreExt` as Enzyme's forward and reverse rules;
# their formulas live in `src/psd_sqrt.jl`.
Enzyme.@import_frule(typeof(psd_sqrt), AbstractMatrix)
Enzyme.@import_rrule(typeof(psd_sqrt), AbstractMatrix)

end
