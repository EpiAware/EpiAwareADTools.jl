@doc raw"""
    dynamicppl_runtime_activity(mode)

The Enzyme `mode` with runtime activity set, for differentiating the
evaluation of a DynamicPPL model.

This is the one named exception to strict Enzyme. DynamicPPL's `_evaluate!!`
stores the model's constant arguments into the evaluation state, which holds
the differentiable log-density accumulators. Static activity analysis cannot
prove that constant store safe, so strict Enzyme raises an
`EnzymeRuntimeActivityError` in forward and reverse mode. Use this mode for
scenarios that differentiate a DynamicPPL model and nothing else, and keep
every other scenario on plain `Enzyme.Forward` and `Enzyme.Reverse`.

The Enzyme extension adds the method, so this package needs no dependency on
Enzyme. Load Enzyme to use the function.

The upstream report is drafted in the EpiAwareAgentReports repository, in
`ecosystem-triage-2026-12/upstream/dynamicppl-enzyme-runtime-activity.md`.
Delete this function once DynamicPPL differentiates under strict Enzyme.

# Examples
```julia
using ADTypes: AutoEnzyme
using Enzyme: Enzyme
using EpiAwareADTools: dynamicppl_runtime_activity

backend = AutoEnzyme(; mode = dynamicppl_runtime_activity(Enzyme.Reverse))
```
"""
function dynamicppl_runtime_activity end
