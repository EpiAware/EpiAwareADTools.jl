module EpiAwareADToolsEnzymeChainRulesCoreExt

using EpiAwareADTools: psd_sqrt
using ChainRulesCore: ChainRulesCore
using Enzyme: Enzyme

# These import the ChainRules `frule` and `rrule` of `psd_sqrt`, defined in
# `EpiAwareADToolsChainRulesCoreExt`, as Enzyme's forward and reverse rules, so
# that Enzyme does not differentiate the factorisation loop. Their formulas
# live in `src/psd_sqrt.jl`.
Enzyme.@import_frule(typeof(psd_sqrt), AbstractMatrix)
Enzyme.@import_rrule(typeof(psd_sqrt), AbstractMatrix)

end
