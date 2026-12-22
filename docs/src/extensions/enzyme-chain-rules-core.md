```@meta
CurrentModule = EpiAwareADTools
```

# [ChainRulesCore + Enzyme extension](@id ext-enzyme-chain-rules-core)

`EpiAwareADToolsEnzymeChainRulesCoreExt` loads when `ChainRulesCore` and `Enzyme` are loaded alongside `EpiAwareADTools`.

## What it registers

Enzyme's forward and reverse rules for [`psd_sqrt`](@ref), imported from the ChainRules `frule` and `rrule` of the [ChainRulesCore extension](@ref ext-chain-rules-core):

```julia
Enzyme.@import_frule(typeof(psd_sqrt), AbstractMatrix)
Enzyme.@import_rrule(typeof(psd_sqrt), AbstractMatrix)
```

The rules hold the pivot order and rank of the primal fixed, so the formulas live once in `src/psd_sqrt.jl`.

## What fails without it

`psd_sqrt` calls LAPACK's pivoted Cholesky, `pstrf`, which Enzyme cannot differentiate, so both modes stop with `EnzymeNoDerivativeError`.

## Upstream target

A pivoted Cholesky rule in Enzyme's LinearAlgebra support; this extension goes once Enzyme differentiates `cholesky(::Symmetric, RowMaximum())`.
